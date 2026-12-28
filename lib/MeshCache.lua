local V = ...

local GeometryStream = V.require("GeometryStream")
local CacheIdentity = V.require("CacheIdentity")

local MeshCache = {}

MeshCache.FORMAT = GeometryStream.FORMAT
MeshCache.ROOT = "geometry"
MeshCache.INDEX = "geometry/index.txt"
MeshCache.MAX_BYTES = 32 * 1024 * 1024
MeshCache.GEN3_MAX_BYTES = 32 * 1024 * 1024
MeshCache.FLUSH_SECONDS = 10
MeshCache.GEN3_GAMES = { firered = true, leafgreen = true, ruby = true, sapphire = true, emerald = true }
MeshCache.MODULE_TREES = { "lib", "workers", "data", "assets/vox" }

local Identity = CacheIdentity.new({ format = MeshCache.FORMAT })
local clock = (love and love.timer and love.timer.getTime) or os.clock
MeshCache.identity = Identity

local index = nil
local indexDirty = 0
local totals = {}
local clockSeq = 0
local lastFlush = nil
local trees = {}
local stats = { hits = 0, misses = 0, writes = 0, writeBytes = 0, evictions = 0 }

local function store()
  local mod = V.mod
  local cache = mod and mod.cache
  if type(cache) == "table" and type(cache.read) == "function"
     and type(cache.write) == "function" then
    return cache
  end
  return nil
end

function MeshCache.available()
  return store() ~= nil
end

local function pathFor(key)
  return MeshCache.ROOT .. "/" .. MeshCache.FORMAT .. "/" .. key:sub(1, 2)
         .. "/" .. key .. ".bin"
end
MeshCache.pathFor = pathFor

local function gameTag()
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  return ok and GameVersion and GameVersion.get and tostring(GameVersion.get()) or "?"
end

local function poolOf(game)
  return MeshCache.GEN3_GAMES[game] and "gen3" or "gen12"
end
MeshCache.poolOf = poolOf

function MeshCache.budget(pool)
  pool = pool or poolOf(gameTag())
  return pool == "gen3" and MeshCache.GEN3_MAX_BYTES or MeshCache.MAX_BYTES
end

local function grow(e, by)
  local pool = poolOf(e.game)
  totals[pool] = (totals[pool] or 0) + by
end

-- index line: key size lastUsed game format
local function loadIndex()
  if index then return index end
  index = {}
  totals = {}
  local cache = store()
  if not cache then return index end
  local ok, text = pcall(cache.read, cache, MeshCache.INDEX)
  if not ok or type(text) ~= "string" then return index end
  local stale = {}
  for line in text:gmatch("[^\n]+") do
    local key, size, used, game, format = line:match("^(%x+) (%d+) (%d+) (%S+) (%d+)$")
    if key then
      if tonumber(format) == MeshCache.FORMAT then
        local e = { size = tonumber(size), used = tonumber(used), game = game }
        index[key] = e
        grow(e, e.size)
        clockSeq = math.max(clockSeq, tonumber(used))
      else
        stale[#stale + 1] = { key = key, format = format }
      end
    end
  end
  for _, s in ipairs(stale) do
    pcall(cache.delete, cache, MeshCache.ROOT .. "/" .. s.format .. "/"
          .. s.key:sub(1, 2) .. "/" .. s.key .. ".bin")
    indexDirty = indexDirty + 1
  end
  return index
end

function MeshCache.flush()
  local cache = store()
  if not (cache and index) or indexDirty == 0 then return false end
  local lines = {}
  for key, e in pairs(index) do
    lines[#lines + 1] = ("%s %d %d %s %d"):format(key, e.size, e.used, e.game,
                                                 MeshCache.FORMAT)
  end
  table.sort(lines)
  local ok = pcall(cache.write, cache, MeshCache.INDEX, table.concat(lines, "\n") .. "\n")
  if ok then indexDirty = 0 end
  return ok
end

function MeshCache.tick(now)
  if not index or indexDirty == 0 then return false end
  lastFlush = lastFlush or now
  if now - lastFlush < MeshCache.FLUSH_SECONDS then return false end
  lastFlush = now
  return MeshCache.flush()
end

local function touch(key, size)
  clockSeq = clockSeq + 1
  local e = index[key]
  if e then
    e.used = clockSeq
  else
    e = { size = size or 0, used = clockSeq, game = gameTag() }
    index[key] = e
    grow(e, e.size)
  end
  indexDirty = indexDirty + 1
end

local function drop(key)
  local e = index[key]
  if not e then return end
  grow(e, -e.size)
  index[key] = nil
  indexDirty = indexDirty + 1
end

local function evict(pool)
  local limit = MeshCache.budget(pool)
  if (totals[pool] or 0) <= limit then return end
  local cache = store()
  local keys = {}
  for key, e in pairs(index) do
    if poolOf(e.game) == pool then keys[#keys + 1] = key end
  end
  table.sort(keys, function(a, b) return index[a].used < index[b].used end)
  for _, key in ipairs(keys) do
    if (totals[pool] or 0) <= limit * 0.9 then break end
    pcall(cache.delete, cache, pathFor(key))
    drop(key)
    stats.evictions = stats.evictions + 1
  end
end

function MeshCache.key(snapshot, params, pixels)
  return Identity.key(snapshot, params, pixels)
end

function MeshCache.has(key)
  local cache = store()
  if not cache then return false end
  loadIndex()
  if index[key] then return true end
  if type(cache.exists) == "function" then
    local ok, there = pcall(cache.exists, cache, pathFor(key))
    if ok and there then
      local okI, info = pcall(cache.info, cache, pathFor(key))
      touch(key, okI and info and info.size or 0)
      return true
    end
  end
  return false
end

function MeshCache.read(key)
  local cache = store()
  if not cache then return nil end
  loadIndex()
  local ok, bytes = pcall(cache.read, cache, pathFor(key))
  if ok and type(bytes) == "string" and #bytes > 0 then
    stats.hits = stats.hits + 1
    touch(key, #bytes)
    return bytes
  end
  stats.misses = stats.misses + 1
  drop(key)
  return nil
end

function MeshCache.write(key, blob)
  local cache = store()
  if not (cache and type(blob) == "string") then return false end
  loadIndex()
  local ok, written = pcall(cache.write, cache, pathFor(key), blob)
  if not (ok and written) then return false end
  drop(key)
  touch(key, #blob)
  stats.writes = stats.writes + 1
  stats.writeBytes = stats.writeBytes + #blob
  evict(poolOf(index[key].game))
  return true
end

function MeshCache.forget(key)
  local cache = store()
  if not cache then return false end
  loadIndex()
  pcall(cache.delete, cache, pathFor(key))
  drop(key)
  return true
end

function MeshCache.bytes(pool)
  loadIndex()
  return totals[pool or poolOf(gameTag())] or 0
end

local function md5(s)
  return love.data.encode("string", "hex", love.data.hash("md5", s))
end

local function walk(mod, rel, out)
  local okL, names = pcall(mod.list, mod, rel)
  if not (okL and type(names) == "table") then return false, rel .. " (unlisted)" end
  local sorted = {}
  for i, name in ipairs(names) do sorted[i] = name end
  table.sort(sorted)
  for _, name in ipairs(sorted) do
    local path = rel .. "/" .. name
    local okI, info = pcall(mod.info, mod, path)
    if okI and info and info.type == "directory" then
      local ok, bad = walk(mod, path, out)
      if not ok then return false, bad end
    elseif okI and info and info.type == "file" then
      local src = V.read(path)
      if type(src) ~= "string" then return false, path .. " (unreadable)" end
      out[#out + 1] = path .. "=" .. md5(src)
    else
      return false, path .. " (" .. tostring(okI and info and info.type or "missing") .. ")"
    end
  end
  return true
end

MeshCache.TREE_WAIT = 10
MeshCache.TREE_WORKER = "workers/tree_hash.lua"

local function walkSync(dirs)
  local mod = V.mod
  local parts = {}
  if not (type(mod) == "table" and type(mod.list) == "function"
          and type(mod.info) == "function" and V.read ~= nil) then
    return false
  end
  for _, dir in ipairs(dirs) do
    if not walk(mod, dir, parts) then return false end
  end
  return #parts > 0 and md5(table.concat(parts, "|")) or false
end

local hashThreads = {}

local function startThread(id, dirs)
  local okT, api = pcall(function() return love and love.thread end)
  local path = V.mod and V.mod.path
  if not (okT and api and api.newThread and api.getChannel and type(path) == "string") then
    return nil
  end
  local name = "sv69_tree_" .. md5(id)
  local okN, thread = pcall(api.newThread, path .. "/" .. MeshCache.TREE_WORKER)
  if not (okN and thread) then
    local source = V.read(MeshCache.TREE_WORKER)
    if type(source) ~= "string" then return nil end
    okN, thread = pcall(api.newThread, source)
    if not (okN and thread) then return nil end
  end
  local ch = api.getChannel(name)
  ch:clear()
  local list = {}
  for i, d in ipairs(dirs) do list[i] = d end
  if not pcall(thread.start, thread, path, list, name) then return nil end
  hashThreads[#hashThreads + 1] = thread
  if not hashThreads.registered then
    hashThreads.registered = true
    local okL, Lifecycle = pcall(require, "src.core.SessionLifecycle")
    if okL and type(Lifecycle) == "table" and Lifecycle.registerProcessShutdown then
      Lifecycle.registerProcessShutdown(MeshCache.joinThreads)
    end
  end
  return { thread = thread, ch = ch, at = clock() }
end

function MeshCache.joinThreads()
  for i = #hashThreads, 1, -1 do
    local thread = hashThreads[i]
    local ok, live = pcall(thread.isRunning, thread)
    if ok and live then pcall(thread.wait, thread) end
    hashThreads[i] = nil
  end
end

MeshCache.POOLS = {
  red = "gen1", blue = "gen1", yellow = "gen1", gold = "gen2", silver = "gen2", crystal = "gen2",
  firered = "frlg", leafgreen = "frlg", ruby = "rs", sapphire = "rs", emerald = "emerald",
}

local gbOnly = {
  Buildings = true, Gen12Trees = true, GeometryBuilder = true, VegetationBuilder = true,
  BookcaseBuilder = true, StairBuilder = true, StructureMatcher = true, BlockVariants = true,
  GoldAtlas = true, TileShape = true, VoxAssets = true, MagicaVoxel = true,
}

local function fullRevision(dirs)
  local parts, common, scoped = {}, {}, {}
  local gba = V.generation == 3
  for _, dir in ipairs(dirs) do
    if not (gba and dir == "assets/vox") then
      local ok, bad = walk(V.mod, dir, parts)
      assert(ok, "cannot hash " .. tostring(bad or dir))
    end
  end
  for _, part in ipairs(parts) do
    local path, digest = part:match("^(.*)=(%x+)$")
    local lib = path:match("^lib/(%w+)%.lua$")
    if path == "lib/Gen12Trees.lua" or path == "gen3/RoomFixtures.lua" or path == "data/voxel_heights.lua" then
      scoped[path] = digest
    elseif not (gba and gbOnly[lib]) then
      common[#common + 1] = part
    end
  end
  local canonical = V.require("GeometrySnapshot").canonical
  local deps = {}
  if gba then
    deps.catalog = assert(scoped["gen3/RoomFixtures.lua"], "missing gen3/RoomFixtures.lua")
    function deps.mesh(cmd)
      local s = cmd.snapshot
      return md5(canonical({ s.hash, s.pair, s.midToSlot, s.cols, s.atlasW, s.atlasH,
        s.water, s.counter, s.furniture, s.treeTier, s.rse, cmd.faceShade, cmd.paged,
        s.indoor and deps.catalog, s.ladder, ((s.mapId or ""):gsub("^%u%u_", "")) }))
    end
  else
    deps.catalog = assert(scoped["lib/Gen12Trees.lua"], "missing lib/Gen12Trees.lua")
      .. assert(scoped["data/voxel_heights.lua"], "missing data/voxel_heights.lua")
    local heights = V.data("voxel_heights")
    local shared, frames, sheets = {}, {}, {}
    for key, value in pairs(heights) do
      if key ~= "tilesets" and key ~= "buildings" then shared[key] = value end
    end
    for key, t in pairs(heights.tilesets) do
      if t.canopy_vox then frames[key] = { t.canopy_vox, t.canopy_vox_pitch, t.canopy_vox_rotation } end
    end
    common[#common + 1] = md5(canonical({ shared, frames }))
    function deps.mesh(cmd)
      local snap = cmd.snapshot
      local ts = snap.tileset
      local key = V.require("TileShape").key(ts)
      if not sheets[key] then
        local entry = heights.tilesets[key]
        sheets[key] = md5(canonical({ entry, heights.tilesets[ts.id], heights.buildings[key],
          heights.buildings[ts.id], entry and entry.trees and assert(scoped["lib/Gen12Trees.lua"]) }))
      end
      local pixels = cmd.pixels and md5(cmd.pixels:getString()) or "-"
      return md5(sheets[key] .. pixels .. canonical({ snap.map, ts, snap.derived, cmd.masks,
        cmd.border, cmd.period, cmd.profile, cmd.faceShade, cmd.faceCorners, cmd.paged, cmd.modelQuads }))
    end
  end
  return md5(table.concat(common, "|")), nil, deps
end

function MeshCache.treeHash(dirs, full)
  if full then return fullRevision(dirs) end
  local id = table.concat(dirs, ",")
  local hit = trees[id]
  if hit == nil then
    hit = startThread(id, dirs) or walkSync(dirs)
    trees[id] = hit
  end
  if type(hit) == "table" then
    local value = hit.ch:pop()
    if value == nil then
      local okE, err = pcall(hit.thread.getError, hit.thread)
      if (okE and err) or clock() - hit.at > MeshCache.TREE_WAIT then
        trees[id] = false
        return nil
      end
      return nil, "pending"
    end
    trees[id] = (type(value) == "string") and value or false
    hit = trees[id]
  end
  return hit or nil
end

function MeshCache.moduleDirs(module)
  local dirs = { module:match("^(.*)/[^/]+$") or module }
  for _, d in ipairs(MeshCache.MODULE_TREES) do dirs[#dirs + 1] = d end
  return dirs
end

local function scalars(snap)
  local out = {}
  for k, v in pairs(snap or {}) do
    local t = type(v)
    if t == "table" then
      local n, flat = 0, true
      for _, x in pairs(v) do
        n = n + 1
        if type(x) == "table" or n > 16 then flat = false break end
      end
      if flat then out[k] = v end
    elseif t == "string" and #v > 256 then
      out[k] = "md5:" .. md5(v)
    elseif t == "string" or t == "number" or t == "boolean" then
      out[k] = v
    end
  end
  return out
end

function MeshCache.moduleKey(cmd)
  if not (cmd and cmd.key and cmd.module) then return nil end
  local tree, why = MeshCache.treeHash(MeshCache.moduleDirs(cmd.module))
  if not tree then return nil, why end
  local GeometrySnapshot = V.require("GeometrySnapshot")
  return md5(table.concat({
    "module", tostring(MeshCache.FORMAT), cmd.module, tostring(cmd.key), tree, gameTag(),
    GeometrySnapshot.canonical(scalars(cmd.snapshot)),
    GeometrySnapshot.canonical({ faceShade = cmd.faceShade, faceCorners = cmd.faceCorners,
                                 paged = cmd.paged and true or false }),
  }, "|"))
end

function MeshCache.stats()
  loadIndex()
  local byGame, entries, bytes = {}, 0, 0
  for _, e in pairs(index) do
    entries = entries + 1
    bytes = bytes + e.size
    byGame[e.game] = (byGame[e.game] or 0) + e.size
  end
  return { entries = entries, bytes = bytes, byGame = byGame,
           byPool = { gen12 = totals.gen12 or 0, gen3 = totals.gen3 or 0 },
           hits = stats.hits, misses = stats.misses, writes = stats.writes,
           writeBytes = stats.writeBytes, evictions = stats.evictions }
end

function MeshCache._resetForTests()
  index, indexDirty, totals, clockSeq, lastFlush, trees = nil, 0, {}, 0, nil, {}
  stats = { hits = 0, misses = 0, writes = 0, writeBytes = 0, evictions = 0 }
  Identity.reset()
end

return MeshCache
