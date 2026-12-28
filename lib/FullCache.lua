local V = ...
local GameVersion = require("src.core.GameVersion")
local Pipelines = require("src.render.Pipelines")
local Pool = V.require("WorkerPool")
local Mesh = V.require("ChunkMesher")
local Cache = V.require("MeshCache")
local Quality = V.require("QualityMode")
local DayNight = V.require("DayNight")
local Shape = V.require("TileShape")
local Policy = V.require("MeshPrefetchPolicy")
local clock = love.timer and love.timer.getTime or os.clock
local gba = V.generation == 3
local full = { ready = false, done = 0, total = 0, hits = 0, misses = 0, ramHits = 0, prefetched = 0 }
local pending, ram, original = {}, {}, {}
local task, profile, maps, last, queue, resident, arriving
local seen = {}
local dependencies, targets
local function names(csv)
  local set = {}
  for token in (csv or ""):gmatch("[^,%s]+") do set[token] = true end
  return set
end

function full.target(ids, tilesets, force)
  assert(not task, "select maps before the first cache step")
  local byId, bySet = names(ids), names(tilesets)
  assert(next(byId) or next(bySet), "empty cache selection")
  targets = { ids = byId, tilesets = bySet, force = force }
end

local function selectMaps(mapsById)
  local ids, matched = {}, {}
  full.selected = {}
  for id, def in pairs(mapsById) do
    local set = gba and def.pair or def.tileset
    if not targets or targets.ids[id] or targets.tilesets[set] then
      ids[#ids + 1] = id
      full.selected[id] = true
      if set then matched[set] = true end
    end
  end
  if targets then
    for id in pairs(targets.ids) do assert(mapsById[id], "unknown map " .. id) end
    for set in pairs(targets.tilesets) do assert(matched[set], "unknown tileset " .. set) end
  end
  table.sort(ids)
  return ids
end
local function unpackImage(raw)
  local w, h, pos = raw:match("^(%d+) (%d+) ()")
  return love.image.newImageData(tonumber(w), tonumber(h), "rgba8",
    love.data.decompress("string", "zlib", raw:sub(pos)))
end

function full.readImage(kind, id)
  local raw = full.store.read(kind, id)
  if raw then return unpackImage(raw) end
end

local function image(kind, id, build)
  local hit = full.readImage(kind, id)
  if hit then return hit end
  if full.ready then full.misses = full.misses + 1 end
  local data = assert(build(), "atlas unavailable " .. id)
  local w, h = data:getDimensions()
  full.store.write(kind, id, w .. " " .. h .. " " .. love.data.compress("string", "zlib", data:getString(), 3))
  return data
end
full.image = image
local function variant(map)
  if gba then return 0 end
  if Shape.canopyVox(map.tileset, "day") ~= Shape.canopyVox(map.tileset, "night") then
    return DayNight.voxelPeriod()
  end
  return "day"
end

local function name(id, v) return id .. "/" .. v end

local function blockKey(id, blocks)
  local value = table.concat(blocks, ",")
  return value == original[id] and "" or "/" .. V.require("CacheIdentity").md5(value)
end

local scripts
local function sheets(id, def, visit)
  if V.generation ~= 2 then return end
  local variants = V.require("BlockVariants")
  if id == "PLAYERS_HOUSE_2F" then
    variants.bedroom(def, require("src.core.gen2.Decorations"), visit)
  elseif scripts and def.callbacks and #def.callbacks > 0 then
    variants.shutters(def, scripts, visit)
  end
end

local function blocksOverlay(map, key)
  local def, ts = map.def, map.tileset
  local base = {}
  for n in original[map.id]:gmatch("%d+") do base[#base + 1] = tonumber(n) end
  local cols = ts.tilesPerRow or 16
  local patch = { size = 8, cols = cols, width = ts.imageWidth or cols * 8,
    height = ts.imageHeight or 48, tiles = {}, sources = {}, owners = {} }
  local chosen = {}
  sheets(map.id, { blocks = base, width = def.width, height = def.height,
    callbacks = def.callbacks, bgEvents = def.bgEvents }, function(blocks, suffix)
    for i, block in ipairs(blocks) do
      if block ~= base[i] and block == def.blocks[i] then
        if not patch.sources[suffix] then
          patch.sources[suffix] = assert(full.store.read("mesh", key .. suffix))
        end
        chosen[i] = suffix
        if suffix == "/shutters" then
          local x, y = (i - 1) % def.width, math.floor((i - 1) / def.width)
          for dy = -1, 4 do
            for dx = -1, 4 do
              local neighbor = (y + math.floor(dy / 4)) * def.width + x + math.floor(dx / 4) + 1
              if blocks[neighbor] == def.blocks[neighbor] then
                patch.owners[(y * 4 + dy) * 65536 + x * 4 + dx] = suffix
              end
            end
          end
        end
      end
    end
  end)
  local Ports = V.require("ShipPorts")
  local port = Ports[map.id]
  for i, block in ipairs(def.blocks) do
    if block ~= base[i] and not (port and Ports.waterTile(port, map,
        (i - 1) % def.width * 4, math.floor((i - 1) / def.width) * 4)) then
      local x, y = (i - 1) % def.width, math.floor((i - 1) / def.width)
      local old, new = ts.blocks[base[i] + 1], ts.blocks[block + 1]
      for j = 0, 15 do
        local k = (y * 4 + math.floor(j / 4)) * 65536 + x * 4 + j % 4
        if chosen[i] then
          patch.owners[k] = chosen[i]
        elseif old[j + 1] ~= new[j + 1] then
          patch.tiles[k] = assert(new[j + 1])
        end
      end
    end
  end
  return patch
end

local function layoutGrid(snap)
  local rows = {}
  for y = 0, snap.H - 1 do
    for x = 0, snap.W - 1 do
      local mid = snap.mids[(y + snap.R) * snap.w + x + snap.R]
      rows[#rows + 1] = string.char(mid % 256, math.floor(mid / 256))
    end
  end
  return table.concat(rows)
end

local function layoutOverlay(snap)
  local grid = assert(full.store.read("grid", snap.mapId))
  local tiles, previous = {}, {}
  for y = 0, snap.H - 1 do
    for x = 0, snap.W - 1 do
      local i = (y * snap.W + x) * 2 + 1
      local lo, hi = grid:byte(i, i + 1)
      local mid = snap.mids[(y + snap.R) * snap.w + x + snap.R]
      if not hi or mid ~= lo + hi * 256 then
        local k = y * 65536 + x
        tiles[k] = assert(snap.midToSlot[mid], "unmapped metatile " .. mid)
        previous[k] = hi and snap.midToSlot[lo + hi * 256]
      end
    end
  end
  return { size = 16, cols = snap.cols, width = snap.atlasW, height = snap.atlasH,
    tiles = tiles, previous = previous, sources = {}, owners = {} }
end

function full.lookup(map)
  local id = map.mapId or map.id
  if not full.selected[id] then return nil end
  local suffix = gba and V.gen3("LayoutVariants").key(maps[id].midLayout) or blockKey(id, map.def.blocks)
  local key, patch = name(id, variant(map))
  if gba and not maps[id].midLayout._workerSource then
    patch = layoutOverlay(map.snap)
    if not next(patch.tiles) then patch = nil end
  elseif suffix ~= "" then
    if full.store.has("mesh", key .. suffix) then
      key = key .. suffix
    else
      patch = gba and layoutOverlay(map.snap) or blocksOverlay(map, key)
    end
  end
  local blob = ram[key] or (arriving and arriving[key])
  if blob then full.ramHits = full.ramHits + 1 else blob = full.store.read("mesh", key) end
  if not blob then
    print("SuperVoxel69: missing mesh " .. key)
    full.misses = full.misses + 1
    local Diag = V.require("Diag")
    Diag.count("missing_meshes")
    Diag.note("last_missing_mesh", key)
    return nil
  end
  full.hits = full.hits + 1
  return { mapId = map.id, module = gba and Mesh.MODULE or nil, cached = blob,
    cacheOnly = true, paged = Mesh.PAGED, overlay = patch }
end

local function poll()
  local results, lost = Pool.poll()
  for _, res in ipairs(results) do
    local job = pending[res.gen]
    if job and res.kind == "done" then
      full.store.write(job.kind, job.key, assert(res.blob, "encode failed " .. res.mapId))
      pending[res.gen] = nil
    elseif job and (res.kind == "error" or res.kind == "cancelled") then
      error(res.mapId .. " " .. tostring(res.error or res.kind))
    elseif res.records then
      V.require("GeometryStream").releaseRecords(res.records)
    end
  end
  if (lost and next(lost)) or not (Pool.working() or (not next(pending) and Mesh.threaded())) then
    error("geometry workers stopped: " .. tostring(Pool.lastError() or "shut down"))
  end
end

local function wait(all)
  poll()
  while Pool.capacity() <= 0 or (all and next(pending)) do
    coroutine.yield("waiting")
    poll()
  end
end

local function submit(cmd, kind, key, atlasDef)
  wait(false)
  if atlasDef then
    local Snapshot = V.gen3("Snapshot")
    local ts = Snapshot.pristine(assert(Snapshot.tileset(atlasDef), "missing tileset " .. cmd.mapId))
    cmd.atlas = { midToSlot = ts.midToSlot, imageData = ts.imageData, overImageData = ts.overImageData }
  end
  cmd.warm, cmd.wantBlob, cmd.key = true, true, key
  pending[assert(Pool.submit(cmd))] = { kind = kind, key = key }
end

function full.prefetch(game)
  if full.editing then return end
  local world = game.world or game.overworld
  local id = gba and require("src.core.game3.map").current or world and world.map and world.map.id
  local def = maps[id]
  if not def then return end
  if last ~= id then
    arriving = {}
    resident = 0
    for key, blob in pairs(ram) do
      if key:sub(1, #id + 1) == id .. "/" then
        arriving[key], resident = blob, resident + #blob
      end
    end
    ram, last, queue = {}, id, Policy.warpTargets(def, maps)
    for _, c in pairs(def.connections or {}) do
      if type(c) == "table" then queue[#queue + 1] = c.map or c.mapId or c.id end
    end
  end
  if #queue == 0 then return end
  local target = table.remove(queue)
  if not full.selected[target] then return end
  if gba and maps[target].pair then
    require("src.core.game3.tileset_native").prefetch(maps[target].pair, 5)
  end
  local v = "day"
  if gba then
    v = 0
  elseif DayNight.voxelPeriod() == "night" then
    local t = (game.data.gen2Tilesets or game.data.tilesets)[maps[target].tileset]
    if Shape.canopyVox(t, "day") ~= Shape.canopyVox(t, "night") then v = "night" end
  end
  local key = name(target, v)
  local blob = full.store.read("mesh", key)
  if blob and not ram[key] and resident + #blob <= (Pool.constrained() and 4 or 16) * 1048576 then
    ram[key], resident = blob, resident + #blob
    full.prefetched = full.prefetched + 1
  end
end

local function atlas(game, map)
  local terrain = V.require("TerrainAtlas")
  if V.generation == 2 then
    local world = { game = game, roofs = game.data.gen2Roofs, tilesets = game.data.gen2Tilesets, atlasCache = {} }
    local raw = assert(require("src.world.gen2.World").atlasFor(world, map.def))
    local gold = V.require("GoldAtlas")
    local want = assert(gold.want(world, map, raw))
    if seen[want.key] then return end
    seen[want.key] = true
    local img, pixels = gold.bake(want)
    map.renderer = { image = img, atlasData = pixels, gbcAtlas = true, data = game.data }
  else
    map.renderer = { image = require("src.render.Assets").image(map.tileset.image), data = game.data }
    local key = terrain.key(map)
    if seen[key] then return end
    seen[key] = true
  end
  terrain.prewarm(map)
end

local function installMesh(cmd, key, def)
  if dependencies then full.store.bind("mesh", key, dependencies.mesh(cmd)) end
  if not (targets and targets.force) and full.store.read("mesh", key) then return end
  if not full.rebuilt[cmd.mapId] then
    full.rebuilt[cmd.mapId] = true
    full.rebuiltMaps = full.rebuiltMaps + 1
  end
  full.rebuiltMeshes = full.rebuiltMeshes + 1
  submit(cmd, "mesh", key, def)
end

local function blockVariants(id, def, data, visit)
  local doors = V.generation == 1
    and require("src.world.FieldDefaults").fieldValue(data, "cardKeyDoors", "closedDoors")
  local spec = { width = def.width, height = def.height, blocks = def.blocks, callbacks = def.callbacks,
    bgEvents = def.bgEvents }
  V.require("BlockVariants").each(spec, doors and doors[id], data.gen2Scripts, visit)
  sheets(id, spec, visit)
end

local function buildGB(game, id)
  local data = game.data
  local def = (data.gen2Maps or data.maps)[id]
  local gen2 = V.generation == 2
  local tilesets = gen2 and data.gen2Tilesets or data.tilesets
  local Map = require(gen2 and "src.world.gen2.Map" or "src.world.Map")
  local map = Map.new(def, assert(tilesets[def.tileset], id))
  atlas(game, map)
  local periods = { "day" }
  if Shape.canopyVox(map.tileset, "day") ~= Shape.canopyVox(map.tileset, "night") then periods[2] = "night" end
  local function bake(blocks, slot)
    local suffix = slot or blockKey(id, blocks)
    def.blocks = blocks
    local source = Map.new(def, map.tileset)
    for _, period in ipairs(periods) do
      local key = name(id, period) .. suffix
      local cmd = Mesh.prepare({ warm = true, install = true }, source)
      cmd.period = period
      installMesh(cmd, key)
    end
  end
  local base = def.blocks
  bake(base)
  blockVariants(id, def, data, bake)
  def.blocks = base
end

local function buildGBA(game, id, relief)
  local Snapshot = V.gen3("Snapshot")
  local def = game.data.maps[id]
  if relief and Snapshot.indoor(def) then return end
  require("src.core.game3.map").ensureMidLayout(game, id, def)
  local R = math.max(4, Mesh.borderRadius())
  local function bake(suffix)
    local snap = assert(Snapshot.build(game, id, R), "missing layout " .. id)
    local model = V.gen3("ModelTex")
    model.drain()
    if snap.models then
      local page = model.imageData(snap.modelKey, id)
      if page then V.gen3("Windows").prewarm(snap.modelKey, id, page) end
    end
    if not seen[snap.pair] then
      seen[snap.pair] = true
      local ts = assert(Snapshot.tileset(def), "missing tileset " .. id)
      if dependencies then full.store.bind("tree", snap.pair, snap.art.hash) end
      image("tree", snap.pair, function() return V.gen3("Trees").imageData(Snapshot.pristine(ts)) end):release()
    end
    local cmd = V.gen3("Scene").source.prepare({ id = id, snap = snap })
    if relief then
      if snap.derive then
        full.store.bind("relief", snap.deriveKey, snap.art.hash)
        if full.store.read("relief", snap.deriveKey) then return end
        cmd.relief = true
        submit(cmd, "relief", snap.deriveKey)
      end
      return
    end
    assert(not snap.derive, "missing relief " .. id)
    if suffix == "" then
      local grid = layoutGrid(snap)
      if full.store.read("grid", id) ~= grid then full.store.write("grid", id, grid) end
      if snap.deriveKey and full.store.read("base", id) ~= snap.deriveKey then
        full.store.write("base", id, snap.deriveKey)
      end
    end
    local key = name(id, 0) .. suffix
    installMesh(cmd, key, def)
  end
  bake("")
  V.gen3("LayoutVariants").each(id, def.midLayout, bake)
  local Native = require("src.core.game3.tileset_native")
  local Map = require("src.core.game3.map")
  Native.trim(Map.pinnedPairs, 6)
end

local function baseBlocks(game, id, def)
  local edits = game.world and game.world.blockEdits and game.world.blockEdits[id]
  if not edits then return def.blocks end
  local blocks = {}
  for i, block in ipairs(def.blocks) do blocks[i] = edits[i] or block end
  return blocks
end

local function detached(game)
  local defs, data = {}, {}
  for k, v in pairs(game.data) do data[k] = v end
  for id, def in pairs(maps) do
    local copy = {}
    for k, v in pairs(def) do copy[k] = v end
    if gba then
      if copy.midLayout and copy.midLayout._workerSource then copy.midLayout = nil end
    else
      copy.blocks = baseBlocks(game, id, def)
      copy.connections = V.require("GeometrySnapshot").copy(def.connections or {})
    end
    defs[id] = copy
  end
  if V.generation == 2 then data.gen2Maps = defs else data.maps = defs end
  return { data = data }, defs
end

local function reliefMaps(game, ids)
  if not (gba and targets) then return ids end
  local snapshot = V.gen3("Snapshot")
  local list, visited = {}, {}
  local function add(id)
    if not visited[id] then
      visited[id] = true
      list[#list + 1] = id
    end
  end
  for _, id in ipairs(ids) do
    add(id)
    if not snapshot.indoor(game.data.maps[id]) then
      for _, e in ipairs(snapshot.world(game, id, math.max(4, Mesh.borderRadius()))) do add(e.id) end
    end
  end
  table.sort(list)
  return list
end

local function layoutCatalog(source, ids)
  local snapshot = V.gen3("Snapshot")
  local Map = require("src.core.game3.map")
  local Native = require("src.core.game3.tileset_native")
  local canonical = V.require("GeometrySnapshot").canonical
  local md5 = V.require("CacheIdentity").md5
  local parts, sheets = { dependencies.catalog }, {}
  for _, id in ipairs(ids) do
    local def = source.data.maps[id]
    local layout = assert(Map.ensureMidLayout(source, id, def), "missing layout " .. id)
    local pair = snapshot.pairOf(def)
    if not sheets[pair] then
      local ts = assert(snapshot.tileset(def), "missing tileset " .. tostring(pair))
      sheets[pair] = snapshot.artOf(ts).hash
      Native.trim(Map.pinnedPairs, 6)
    end
    local grid = layout._workerSource and layout._workerSource.blob or canonical(layout)
    parts[#parts + 1] = md5(canonical({ id, def.mapType, def.kind, def.connections,
      def.warps, def.bgEvents, pair, sheets[pair], md5(grid) }))
    if layout._workerSource then def.midLayout = nil end
    coroutine.yield()
  end
  return table.concat(parts)
end

local function blockCatalog(source, ids)
  local data = source.data
  local gen2 = V.generation == 2
  local defs = gen2 and data.gen2Maps or data.maps
  local tilesets = gen2 and data.gen2Tilesets or data.tilesets
  local Map = require(gen2 and "src.world.gen2.Map" or "src.world.Map")
  local Assets = require("src.render.Assets")
  local Snapshot = V.require("GeometrySnapshot")
  local canonical = Snapshot.canonical
  local md5 = V.require("CacheIdentity").md5
  local function sheet(path) return md5(Assets.imageData(path):getString()) end
  local parts = { dependencies.catalog, require("src.core.Version").engine }
  if gen2 then
    local roofs = data.gen2Roofs or {}
    parts[#parts + 1] = md5(canonical(roofs))
    local names = {}
    for roof in pairs(roofs.roofs or {}) do names[#names + 1] = roof end
    table.sort(names)
    for _, roof in ipairs(names) do
      if roofs.roofs[roof].image then parts[#parts + 1] = sheet(roofs.roofs[roof].image) end
    end
  else
    parts[#parts + 1] = md5(canonical(require("src.render.PaletteFX").TILE_ALIASES or {}))
  end
  local art = {}
  for _, id in ipairs(ids) do
    local def = defs[id]
    local ts = assert(tilesets[def.tileset], id)
    if not art[ts] then art[ts] = md5(canonical(Snapshot.copy(ts))) .. sheet(ts.image) end
    local own = Snapshot.copy(def)
    own.source, own.sram = nil, nil
    local variants = {}
    blockVariants(id, def, data, function(blocks, slot)
      variants[#variants + 1] = (slot or "") .. table.concat(blocks, ",")
    end)
    parts[#parts + 1] = md5(canonical({ id, own, art[ts], variants,
      Snapshot.derived(Map.new(def, ts)), Policy.masks(maps, id, V.generation) or {} }))
    coroutine.yield()
  end
  return table.concat(parts)
end

local function install(game)
  full.current = "Checking files"
  if not Mesh.threaded() then error("geometry workers unavailable: " .. tostring(Pool.lastError() or "no threads")) end
  local version = GameVersion.get()
  maps = V.generation == 2 and game.data.gen2Maps or game.data.maps
  scripts = game.data.gen2Scripts
  local ids = selectMaps(maps)
  assert(#ids > 0, "empty map catalog")
  full.rebuilt, full.rebuiltMaps, full.rebuiltMeshes = {}, 0, 0
  if not gba then
    for _, id in ipairs(ids) do original[id] = table.concat(baseBlocks(game, id, maps[id]), ",") end
  end
  full.maps = #ids
  full.total = #ids * (gba and 2 or 1)
  local rev = gba and require("src.import.gba.versions").CACHE_VERSION
    or require("src.import.CacheContract").formatFor(version)
  local dirs = Cache.moduleDirs("gen" .. V.generation .. "/main")
  local tree, why
  repeat
    tree, why, dependencies = Cache.treeHash(dirs, true)
    if why == "pending" then coroutine.yield() end
  until why ~= "pending"
  local source, defs, catalog
  if dependencies and not targets then
    source, defs = detached(game)
    catalog = (gba and layoutCatalog or blockCatalog)(source, ids)
  end
  local manifest = assert(V.read("manifest.json"), "cannot read manifest.json")
  local main = assert(V.read("main.lua"), "cannot read main.lua")
  assert(tree, "missing source hash")
  local pool = Cache.POOLS[version] or version
  local siblings = {}
  for other, name in pairs(Cache.POOLS) do
    if name == pool then siblings[#siblings + 1] = other end
  end
  table.sort(siblings)
  full.store = V.require("FullStore").open(V.mod.cache, version, table.concat({
    manifest, main, tree, version, rev, profile }, "|"), catalog or table.concat(ids, ","), {
    pool = pool, siblings = siblings, kinds = { mesh = true, relief = true, tree = true },
    strip = gba and "^%u%u_" or nil,
    revision = table.concat({ manifest, main, tree, tostring(profile), pool,
      gba and tostring(rev) or "" }, "|") })
  full.store.migrate(coroutine.yield)
  local restored = not targets and full.store.restore(function(seen, count)
    full.done, full.total = seen, count
    coroutine.yield()
  end)
  if not restored then
    full.done, full.total, full.building = 0, #ids * (gba and 2 or 1), true
    if gba then
      V.gen3("Derive").resetCache()
      V.gen3("Windows").resetMasks()
      V.gen3("ModelTex").resetPages()
    end
    if not source then source, defs = detached(game) end
    local relief = reliefMaps(source, ids)
    if gba then full.total = #relief + #ids end
    for pass = gba and 1 or 2, 2 do
      for _, id in ipairs(pass == 1 and relief or ids) do
        full.current = id
        if gba then
          buildGBA(source, id, pass == 1)
          if full.done % 24 == 0 then
            for _, d in pairs(defs) do
              if d.midLayout and d.midLayout._workerSource then d.midLayout = nil end
            end
          end
        else
          buildGB(source, id)
        end
        full.done = full.done + 1
        coroutine.yield()
      end
      wait(true)
    end
    full.store.finish(targets ~= nil)
  end
  seen = {}
  V.require("TerrainAtlas").invalidate()
  full.done, full.ready = full.total, true
end

local function settings()
  local fill = gba and require("src.core.game3.void_fill").mode
    or V.generation == 2 and require("src.world.gen2.BorderFill").voidFill
    or require("src.render.TileRenderer").voidFill
  local s = V.require("Structures")
  return table.concat({ Mesh.borderRadius(), Mesh.treeTier(), tostring(fill),
    tostring(s.ROUND_RING), tostring(s.HULL_BILLBOARDS), tostring(s.BILLBOARD_CROSS), "indexed/1" }, "|")
end

function full.step(game)
  local level = Pipelines.level("supervoxel69")
  local Diag = V.require("Diag")
  Diag.note("level", level)
  Diag.note("world_pipeline", tostring(Pipelines.worldPipeline and Pipelines.worldPipeline()))
  Diag.note("cache_ready", full.ready == true)
  Diag.note("cache_maps", full.maps)
  Diag.note("cache_rebuilt_meshes", full.rebuiltMeshes)
  Diag.note("cache_pool_hits", full.store and full.store.poolHits)
  Diag.note("cache_error", full.error)
  Diag.note("mesh_hits", full.hits)
  Diag.note("mesh_misses", full.misses)
  Diag.flush(clock())
  if level <= 0 or game.arena then return false end
  if not Diag.blocked and love.graphics and love.graphics.newShader then
    local Voxel3D = V.require("Voxel3D")
    if not Voxel3D.available() then Diag.report("unavailable", Voxel3D.diagnostics(), true) end
  end
  if Diag.blocked then return false end
  local settingsFeature = V.require("SettingsFeature")
  full.editing = settingsFeature.isOpen and settingsFeature.isOpen(game)
  if full.editing then return false end
  if full.paused or full.error then return true end
  Quality.onLevel(level, game)
  if Mesh.applyPending then Mesh.applyPending() end
  local sig = settings()
  if profile ~= sig then
    Mesh.invalidate()
    if gba then V.gen3("Scene").reset() end
    arriving = nil
    V.require("TerrainAtlas").invalidate()
    profile, pending, ram, seen, last = sig, {}, {}, {}, nil
    full.ready, full.store, full.done, full.building = false, nil, 0, false
    task = coroutine.create(install)
  end
  if full.ready then return false end
  local stop = clock() + 0.008
  repeat
    local ok, err = coroutine.resume(task, game)
    if not ok then
      full.error = tostring(err)
      print("SuperVoxel69: " .. full.error)
      Diag.report("cache", { error = full.error, stage = full.current or "start",
        done = full.done, total = full.total }, false, true)
      return true
    end
    if err == "waiting" or Pool.capacity() == 0 then break end
  until full.ready or clock() >= stop
  return true
end

function full.toggle()
  if full.error then
    profile, full.error = nil, nil
    Pool.retry()
  else
    full.paused = not full.paused
  end
end

local function coverScreen(g, game)
  g.origin()
  g.setShader()
  g.setScissor()
  local w, h = g.getDimensions()
  local ctx = { state = game.world or game.overworld }
  local screen = V.require("VoxelLoading").draw(w, h, ctx, false, full)
  if not screen then return end
  g.setColor(1, 1, 1, 1)
  g.draw(screen, 0, 0)
end

function full.draw(game)
  local g = love.graphics
  local Guard = V.require("StackGuard")
  local depth = Guard.depth()
  g.push("all")
  local ok, err = pcall(coverScreen, g, game)
  Guard.leave(depth)
  if ok then return end
  local Diag = V.require("Diag")
  Diag.report("cover", tostring(err), false, true)
  Guard.call(Diag.drawNotice)
end

return full
