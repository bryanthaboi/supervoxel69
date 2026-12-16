local V = ...

local Models = V.gen3("Models")

local ModelTex = {}

ModelTex.FORMAT = 1
ModelTex.ROOT = "gen3pages"
ModelTex.INDEX = "gen3pages/index.txt"
ModelTex.MAX_BYTES = 24 * 1024 * 1024
ModelTex.KEEP = 4
ModelTex.BUDGET = 0.004
ModelTex.PRIMARY_TILES = 512
ModelTex.PRIMARY_PALS = 6

local byte, floor = string.byte, math.floor

local ffi
do
  local ok, mod = pcall(require, "ffi")
  if ok and type(mod) == "table" and mod.cast then ffi = mod end
end

local clock = (love and love.timer and love.timer.getTime) or os.clock

local function md5(s)
  return love.data.encode("string", "hex", love.data.hash("md5", s))
end

local function varint(s, o)
  local n, shift = 0, 1
  while true do
    local b = byte(s, o + 1)
    o = o + 1
    n = n + (b % 128) * shift
    if b < 128 then return n, o end
    shift = shift * 128
  end
end

local function colours(pals)
  local out = {}
  for p = 0, 15 do
    local row = {}
    for c = 0, 15 do
      local o = p * 32 + c * 2
      local a, b = byte(pals, o + 1, o + 2)
      local v = (a or 0) + (b or 0) * 256
      row[c] = { floor((v % 32) * 255 / 31 + 0.5), floor((floor(v / 32) % 32) * 255 / 31 + 0.5),
        floor((floor(v / 1024) % 32) * 255 / 31 + 0.5) }
    end
    out[p] = row
  end
  return out
end

-- include/fieldmap.h:6
ModelTex.FRLG = { tiles = 640, pals = 7 }

function ModelTex.split()
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  local v = ok and GameVersion.get and GameVersion.get()
  if v == "firered" or v == "leafgreen" then return ModelTex.FRLG end
  return nil
end

local rsClear

local function rse()
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  local v = ok and GameVersion.get and GameVersion.get()
  return v == "ruby" or v == "sapphire"
end

function ModelTex.pageBlob(key)
  if not rse() then return Models.blob(key) end
  local raw = V.read("gen3/e3ds/" .. key .. ".rspage.bin")
  local ok, out = pcall(love.data.decompress, "string", "zlib", raw or "")
  return ok and type(out) == "string" and out:sub(1, 4) == "SV3M" and out or nil
end

local rsHide

function ModelTex.hideFor(key)
  if key == "e26dbc1e6524c4f006df55e65e36d948" then return { [26] = true } end
  if key == "1295a76f0318a5800bb4aa81857952b3" then return { [19] = true } end
  if not rse() then return nil end
  if not rsHide then
    rsHide = {}
    for line in (V.read("gen3/e3ds/rs_hide.txt") or ""):gmatch("[^\n]+") do
      local k, rest = line:match("^(%x+)%s+(.*)$")
      if k then
        local set = {}
        for i in rest:gmatch("%d+") do set[tonumber(i)] = true end
        rsHide[k] = set
      end
    end
  end
  return rsHide[key]
end

function ModelTex.clearFor(key)
  if not rse() then return nil end
  if not rsClear then
    rsClear = {}
    for line in (V.read("gen3/e3ds/rs_clear.txt") or ""):gmatch("[^\n]+") do
      local k, rest = line:match("^(%x+)%s+(.*)$")
      if k then
        local set = {}
        for x, y, n in rest:gmatch("(%d+),(%d+),(%d+)") do
          for i = 0, tonumber(n) - 1 do set[tonumber(y) * 65536 + tonumber(x) + i] = true end
        end
        rsClear[k] = set
      end
    end
  end
  return rsClear[key]
end

function ModelTex.source(primaryTiles, secondaryTiles, primaryPals, secondaryPals, split)
  if not (primaryTiles and secondaryTiles and primaryPals and secondaryPals) then return nil end
  local P, S = colours(primaryPals), colours(secondaryPals)
  local tiles, pals = split and split.tiles or ModelTex.PRIMARY_TILES, split and split.pals or ModelTex.PRIMARY_PALS
  local pal = {}
  for p = 0, 15 do pal[p] = p < pals and P[p] or S[p] end
  return { tiles = { primaryTiles, secondaryTiles }, pal = pal, primaryTiles = tiles,
    hash = md5(tiles .. "|" .. pals .. "|" .. primaryTiles .. "|" .. secondaryTiles .. "|" .. primaryPals .. "|" .. secondaryPals) }
end

local function tileIndex(src, t, r, c)
  local split = src.primaryTiles or ModelTex.PRIMARY_TILES
  local data = src.tiles[t < split and 1 or 2]
  local o = (t < split and t or t - split) * 32 + r * 4 + floor(c / 2)
  local b = byte(data, o + 1)
  if not b then return nil end
  if c % 2 == 0 then return b % 16 end
  return floor(b / 16)
end

-- 3ds_port/src/voxel/voxel_building.c:869
function ModelTex.decode(blob, src, out, yieldEvery, clear)
  local w, h, at, stop = Models.pageOf(blob)
  if not w then return nil end
  local stats = { tile = 0, palette = 0, missing = 0, skip = 0, bad = 0, clear = 0 }
  local put = out(w, h)
  local x, y = 0, 0
  local o = at
  local function advance(n)
    x = x + n
    while x >= w do
      x = x - w
      y = y + 1
      if yieldEvery and y % yieldEvery == 0 then coroutine.yield() end
    end
  end
  while o < stop and y < h do
    local op = byte(blob, o + 1)
    o = o + 1
    if op == 0 then
      local n
      n, o = varint(blob, o)
      stats.skip = stats.skip + n
      advance(n)
    elseif op == 1 then
      local f, rc, p = byte(blob, o + 1, o + 3)
      local t = Models.u16(blob, o + 3)
      o = o + 5
      local k = f % 8 + 1
      local left = floor(f / 8) % 2 == 1
      local a = floor(f / 16) % 2 == 1 and 0 or 255
      local r, c0 = rc % 8, floor(rc / 8)
      local row = src.pal[p]
      for i = 0, k - 1 do
        local c = c0 + i
        local ix = tileIndex(src, t, r, left and 7 - c or c)
        local col = row and ix and ix > 0 and row[ix]
        if col then
          put(x, y, col[1], col[2], col[3], a)
          stats.tile = stats.tile + 1
        elseif ix then
          stats.bad = stats.bad + 1
        else
          return nil, ("model page reads tile %d outside the tileset at %d,%d"):format(t, x, y)
        end
        advance(1)
      end
    elseif op == 2 then
      local p, f = byte(blob, o + 1, o + 2)
      local n
      n, o = varint(blob, o + 2)
      local col = src.pal[p] and src.pal[p][f % 16]
      local a = floor(f / 16) % 2 == 1 and 0 or 255
      for _ = 1, n do
        if col then put(x, y, col[1], col[2], col[3], a) end
        advance(1)
      end
      stats.palette = stats.palette + n
    elseif op == 3 then
      local n
      n, o = varint(blob, o)
      for _ = 1, n do
        if not (clear and clear[y * 65536 + x]) then
          return nil, ("model page is missing %d texels at %d,%d"):format(n, x, y)
        end
        stats.clear = stats.clear + 1
        advance(1)
      end
    else
      return nil, "bad page op " .. tostring(op)
    end
  end
  return w, h, stats
end

local function imageWriter(data)
  if ffi and data.getFFIPointer then
    local ptr = ffi.cast("uint8_t*", data:getFFIPointer())
    local w = data:getWidth()
    return function(x, y, r, g, b, a)
      local i = (y * w + x) * 4
      ptr[i], ptr[i + 1], ptr[i + 2], ptr[i + 3] = r, g, b, a
    end
  end
  return function(x, y, r, g, b, a) data:setPixel(x, y, r / 255, g / 255, b / 255, a / 255) end
end

local function store()
  local cache = V.mod and V.mod.cache
  if type(cache) == "table" and type(cache.read) == "function" and type(cache.write) == "function" then
    return cache
  end
  return nil
end

local index = nil

local function loadIndex(cache)
  if index then return index end
  index = { list = {}, bytes = 0 }
  local ok, text = pcall(cache.read, cache, ModelTex.INDEX)
  if ok and type(text) == "string" then
    for line in text:gmatch("[^\n]+") do
      local key, size, used = line:match("^(%x+) (%d+) (%d+)$")
      if key then
        index.list[#index.list + 1] = { key = key, size = tonumber(size), used = tonumber(used) }
        index.bytes = index.bytes + tonumber(size)
      end
    end
  end
  return index
end

local function pathFor(key) return ModelTex.ROOT .. "/" .. key .. ".bin" end

local function saveIndex(cache)
  local lines = {}
  for _, e in ipairs(index.list) do lines[#lines + 1] = ("%s %d %d"):format(e.key, e.size, e.used) end
  pcall(cache.write, cache, ModelTex.INDEX, table.concat(lines, "\n") .. "\n")
end

local function touch(cache, key, size)
  local idx = loadIndex(cache)
  local now = os.time()
  local found = false
  for _, e in ipairs(idx.list) do
    if e.key == key then
      e.used, found = now, true
      if size then idx.bytes, e.size = idx.bytes - e.size + size, size end
    end
  end
  if not found and size then
    idx.list[#idx.list + 1] = { key = key, size = size, used = now }
    idx.bytes = idx.bytes + size
  end
  table.sort(idx.list, function(a, b) return a.used > b.used end)
  while idx.bytes > ModelTex.MAX_BYTES and #idx.list > 1 do
    local e = table.remove(idx.list)
    idx.bytes = idx.bytes - e.size
    pcall(cache.delete, cache, pathFor(e.key))
  end
  saveIndex(cache)
end

local function readCached(key, w, h, kind)
  local cache = store()
  if not cache then return nil end
  local ok, raw
  if V.full and V.full.store then
    ok, raw = true, V.full.store.read(kind or "page", key)
  else
    ok, raw = pcall(cache.read, cache, pathFor(key))
  end
  if not ok or type(raw) ~= "string" then return nil end
  local okD, rgba = pcall(love.data.decompress, "string", "zlib", raw)
  if not okD or type(rgba) ~= "string" or #rgba ~= w * h * 4 then return nil end
  if not (V.full and V.full.store) then touch(cache, key) end
  return love.image.newImageData(w, h, "rgba8", rgba)
end

local function writeCached(key, data, kind)
  local cache = store()
  if not cache then return end
  local raw = love.data.compress("string", "zlib", data:getString(), 6)
  if V.full and V.full.store then
    V.full.store.write(kind or "page", key, raw)
    return
  end
  pcall(cache.write, cache, pathFor(key), raw)
  touch(cache, key, #raw)
end

local function readGame(rel)
  local ok, Dataset = pcall(require, "src.core.game3.dataset")
  if not ok then return nil end
  local cache = Dataset.cache()
  local okR, bytes = pcall(cache.read, cache, rel)
  return okR and type(bytes) == "string" and bytes or nil
end

local sources = {}

local mapRoot = nil
local function MAP_ROOT()
  if not mapRoot then
    local okX, Extract = pcall(require, "src.import.gba.extract_island1")
    mapRoot = (okX and Extract.CACHE_ROOT or "") .. "/map_tree/"
  end
  return mapRoot
end

local function folderOf(slot)
  local ok, MapTree = pcall(require, "src.import.gba.map_tree")
  if not (ok and type(MapTree) == "table" and MapTree.folder) then return nil end
  local okF, folder = pcall(MapTree.folder, slot)
  return okF and folder or nil
end

local function headerOf(slot)
  if not slot then return nil end
  local folder = folderOf(slot)
  local header = (folder and readGame(MAP_ROOT() .. "maps/" .. folder .. "/header.json"))
    or readGame(MAP_ROOT() .. "maps/" .. slot .. "/header.json")
  local okJ, Json = pcall(require, "src.link.Json")
  local h = header and okJ and Json and Json.decode and select(2, pcall(Json.decode, header))
  return type(h) == "table" and h or nil
end

function ModelTex.tilesFromPng(png, tilesBytes)
  local okP, Png = pcall(require, "src.core.game3.indexed_png")
  local okB, Blob = pcall(require, "src.import.CacheBlob")
  if not (png and okP and okB) then return nil end
  local okD, sheet = pcall(Png.decode, png, Blob.inflate)
  if not okD or type(sheet) ~= "table" or sheet.w ~= 128 then return nil end
  local count = sheet.h / 8 * 16
  if tilesBytes then count = math.min(count, math.floor(tilesBytes / 32)) end
  local idx, out = sheet.index, {}
  for tile = 0, count - 1 do
    local start = math.floor(tile / 16) * 1024 + tile % 16 * 8
    for row = 0, 7 do
      for col = 1, 8, 2 do
        local i = start + row * 128 + col
        out[#out + 1] = string.char(idx[i] % 16 + idx[i + 1] % 16 * 16)
      end
    end
  end
  return table.concat(out)
end

local function tilesOf(id)
  local dir = MAP_ROOT() .. "tilesets/" .. id .. "/"
  local raw = readGame(dir .. "tiles.4bpp")
  if raw then return raw end
  local meta = readGame(dir .. "meta.json")
  return ModelTex.tilesFromPng(readGame(dir .. "tiles.png"),
    meta and tonumber(meta:match('"tiles_bytes"%s*:%s*(%d+)')))
end

local function sourceForSlot(slot)
  local hit = sources[slot]
  if hit ~= nil then return hit or nil end
  local src = false
  local h = headerOf(slot)
  if h and h.primaryTileset and h.secondaryTileset then
    local function ts(id, file) return readGame(MAP_ROOT() .. "tilesets/" .. id .. "/" .. file) end
    src = ModelTex.source(tilesOf(h.primaryTileset), tilesOf(h.secondaryTileset),
      ts(h.primaryTileset, "palettes.bin"), ts(h.secondaryTileset, "palettes.bin"), ModelTex.split()) or false
    if src then src.tilesets, src.layoutId = { h.primaryTileset, h.secondaryTileset }, h.layoutId end
  end
  sources[slot] = src
  return src or nil
end

function ModelTex.sourceFor(mapId)
  local okC, MapCatalog = pcall(require, "src.import.gba.map_catalog")
  local slot = okC and MapCatalog.slotKeyFor and MapCatalog.slotKeyFor(mapId)
  return slot and sourceForSlot(slot) or nil
end

local layoutSlots

local function slotOfLayout(lid)
  if not layoutSlots then
    layoutSlots = {}
    for id, slot in (V.read("gen3/e3ds/frlg_layout_slots.txt") or ""):gmatch("(%d+) (%d+_%d+)") do
      layoutSlots[tonumber(id)] = slot
    end
  end
  return layoutSlots[lid]
end

function ModelTex.pageSource(blob, mapId)
  local src = ModelTex.sourceFor(mapId)
  if not (src and ModelTex.split() and type(blob) == "string") then return src end
  local lid = Models.u16(blob, 6)
  if src.layoutId == lid then return src end
  local slot = slotOfLayout(lid)
  return slot and sourceForSlot(slot) or src
end

local pages, pageOrder, failures = {}, {}, {}
local pending = nil

local function keep(key, data)
  pages[key] = data
  pageOrder[#pageOrder + 1] = key
  while #pageOrder > ModelTex.KEEP do pages[table.remove(pageOrder, 1)] = nil end
end

local function start(key, mapId)
  local blob = Models.blob(key)
  local w, h = Models.pageOf(blob)
  local src = w and ModelTex.pageSource(blob, mapId)
  if not src then
    pages[key] = false
    return
  end
  local page = ModelTex.pageBlob(key)
  if not page then error("supervoxel69: " .. key .. ": no Ruby/Sapphire model page", 0) end
  local _, _, at, stop = Models.pageOf(page)
  w, h = Models.pageOf(page)
  local id = md5(table.concat({ "gen3page", ModelTex.FORMAT, page:sub(at + 1, stop), src.hash }, "|"))
  local data = readCached(id, w, h)
  if data then
    keep(key, data)
    return
  end
  local co = coroutine.create(function()
    local d = love.image.newImageData(w, h)
    local okW, err = ModelTex.decode(page, src, function() return imageWriter(d) end, 8, ModelTex.clearFor(key))
    if not okW and err then error("supervoxel69: " .. key .. ": " .. err, 0) end
    if okW then writeCached(id, d) end
    return okW and d or false
  end)
  pending = { key = key, co = co }
end

local window, spent = -1, 0

function ModelTex.resetPages()
  pages, pageOrder, failures, pending = {}, {}, {}, nil
end

function ModelTex.drain()
  while pending do
    spent = 0
    ModelTex.step()
  end
end

function ModelTex.step()
  if not pending then return end
  local now = clock()
  if now - window >= 1 / 60 then window, spent = now, 0 end
  if spent >= ModelTex.BUDGET then return end
  local deadline = now + ModelTex.BUDGET - spent
  repeat
    local ok, out = coroutine.resume(pending.co)
    if not ok then
      pages[pending.key], failures[pending.key], pending = false, out, nil
      error(out, 0)
    end
    if coroutine.status(pending.co) == "dead" then
      if ok and out then keep(pending.key, out) else pages[pending.key] = false end
      pending = nil
      break
    end
  until clock() > deadline
  spent = spent + (clock() - now)
end

function ModelTex.imageData(key, mapId)
  if failures[key] then error(failures[key], 0) end
  local hit = pages[key]
  if hit ~= nil then return hit or nil end
  if not pending then start(key, mapId) end
  ModelTex.step()
  return pages[key] or nil
end

ModelTex.readCached, ModelTex.writeCached = readCached, writeCached

function ModelTex.image(key, mapId)
  local data = ModelTex.imageData(key, mapId)
  if not data then return nil end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  return img
end

local function u16(s, o)
  local a, b = byte(s, o + 1, o + 2)
  return (a or 0) + (b or 0) * 256
end

function ModelTex.animOf(blob)
  if type(blob) ~= "string" then return nil end
  local o = 12
  while o + 8 <= #blob do
    local len = u16(blob, o + 4) + u16(blob, o + 6) * 65536
    if blob:sub(o + 1, o + 4) == "ANIM" then
      local count = u16(blob, o + 8)
      local at = o + 10
      local runs = {}
      for r = 1, count do
        local run = { start = u16(blob, at) + u16(blob, at + 2) * 65536, blocks = u16(blob, at + 4), lives = {} }
        local n = u16(blob, at + 6)
        at = at + 8
        for k = 1, n do
          run.lives[k] = { texel = u16(blob, at), tile = u16(blob, at + 2), pixel = byte(blob, at + 5),
            slot = byte(blob, at + 6), clear = u16(blob, at + 6) }
          at = at + 8
        end
        runs[r] = run
      end
      return runs
    end
    o = o + 8 + len
  end
  return nil
end

-- 3ds_port/src/voxel/voxel_building.c:924
local function tileUses(mt, attr, banks)
  local uses = {}
  for bi, bank in ipairs(banks) do
    local row = bank and bank.row
    if row and row.kind == "tiles" then
      for _, layer in ipairs({ { row.mids or {}, false }, { row.overMids or {}, true } }) do
        for j, mid in ipairs(layer[1]) do
          local s, m = mid < 512 and 1 or 2, mid % 512
          local base = m * 16
          local lt = floor(u16(attr[s] or "", m * 2) / 4096) % 16
          for k = 0, 7 do
            local e = u16(mt[s] or "", base + k * 2)
            local t = e % 1024
            uses[t] = uses[t] or {}
            table.insert(uses[t], { bi = bi, over = layer[2], j = j, n = #layer[1], k = k, e = e, lt = lt,
              top = u16(mt[s] or "", base + (4 + k % 4) * 2) })
          end
        end
      end
    end
  end
  return uses
end

local function resolveLive(live, src, uses)
  local r, c = floor(live.pixel / 8), live.pixel % 8
  local best, bestScore
  for _, u in ipairs(uses[live.tile] or {}) do
    local e, k, lt = u.e, u.k, u.lt
    local hf, vf = floor(e / 1024) % 2 == 1, floor(e / 2048) % 2 == 1
    local q = k % 4
    local x = (q % 2) * 8 + (hf and 7 - c or c)
    local y = floor(q / 2) * 8 + (vf and 7 - r or r)
    local score
    if k < 4 and not u.over then
      if lt ~= 1 then
        score = 2
      else
        local te = u.top
        local tr = floor(te / 2048) % 2 == 1 and 7 - y % 8 or y % 8
        local tc = floor(te / 1024) % 2 == 1 and 7 - x % 8 or x % 8
        if tileIndex(src, te % 1024, tr, tc) == 0 then score = 1 end
      end
    elseif k >= 4 and u.over and lt ~= 1 then
      score = 2
    elseif k >= 4 and not u.over and lt == 1 then
      score = 0
    end
    local slot = floor(e / 4096)
    if score and slot == live.slot then score = score + 10 end
    if score and (not bestScore or score > bestScore) then
      bestScore = score
      best = { bank = u.bi, over = u.over, j = u.j, n = u.n, at = y * 16 + x, slot = slot }
    end
  end
  return best
end

local anims = {}

local function animFor(key, mapId, pair)
  local id = key .. "|" .. tostring(pair)
  local hit = anims[id]
  if hit ~= nil then return hit or nil end
  anims[id] = false
  local runs = ModelTex.animOf(Models.blob(key))
  local okT, TA = pcall(require, "src.core.game3.tileset_anim")
  local entry = runs and okT and TA._pairs and TA._pairs[pair]
  local src = ModelTex.sourceFor(mapId)
  if not (entry and entry.rse and src and src.tilesets) then
    if runs then anims[id] = nil end
    return nil
  end
  local root = MAP_ROOT() .. "tilesets/"
  local mt = { readGame(root .. src.tilesets[1] .. "/metatiles.bin"), readGame(root .. src.tilesets[2] .. "/metatiles.bin") }
  local attr = { readGame(root .. src.tilesets[1] .. "/attributes.bin"), readGame(root .. src.tilesets[2] .. "/attributes.bin") }
  local unresolved = 0
  local uses = tileUses(mt, attr, entry.banks)
  for _, run in ipairs(runs) do
    local seen = {}
    run.banks = {}
    for _, live in ipairs(run.lives) do
      live.at = resolveLive(live, src, uses)
      if not live.at then
        unresolved = unresolved + 1
      elseif not seen[live.at.bank] then
        seen[live.at.bank] = true
        run.banks[#run.banks + 1] = live.at.bank
      end
    end
    table.sort(run.banks)
  end
  local out = { runs = runs, entry = entry, src = src, unresolved = unresolved }
  anims[id] = out
  return out
end

ModelTex.animFor = animFor

local function morton(i)
  local x = i % 2 + floor(i / 4) % 2 * 2 + floor(i / 16) % 2 * 4
  local y = floor(i / 2) % 2 + floor(i / 8) % 2 * 2 + floor(i / 32) % 2 * 4
  return x, y
end

-- 3ds_port/src/voxel/voxel_building.c:907
function ModelTex.animate(job, key, mapId, pair)
  local img = job.pageImage
  if not img then return false end
  local A = animFor(key, mapId, pair)
  if not A then return false end
  local data = pages[key]
  if not data then return false end
  local w = data:getWidth()
  job.animFrames = job.animFrames or {}
  local changed = false
  for r, run in ipairs(A.runs) do
    local s = ""
    for _, b in ipairs(run.banks) do
      local bank = A.entry.banks[b]
      s = s .. b .. ":" .. tostring(bank and bank.frame) .. ","
    end
    if job.animFrames[r] ~= s then
      job.animFrames[r] = s
      local block0 = floor(run.start / 64)
      local bx, by = block0 % floor(w / 8), floor(block0 / floor(w / 8))
      local rw = run.blocks * 8
      if not run.data then
        run.data = love.image.newImageData(rw, 8)
        run.put = imageWriter(run.data)
      end
      run.data:paste(data, 0, 0, bx * 8, by * 8, rw, 8)
      local put = run.put
      for _, live in ipairs(run.lives) do
        local at = live.at
        local bank = at and A.entry.banks[at.bank]
        local blob = bank and (at.over and bank.over or bank.under)
        if blob and bank.frame then
          local b = byte(blob, (bank.frame * at.n + at.j - 1) * 256 + at.at + 1)
          if b then
            local idx = b % 16
            if not live.tx then
              live.tx, live.ty = morton(live.texel % 64)
              live.tx = live.tx + floor(live.texel / 64) * 8
            end
            if idx == 0 or floor(live.clear / 2 ^ idx) % 2 == 1 then
              put(live.tx, live.ty, 0, 0, 0, 0)
            else
              local col = A.src.pal[at.slot][idx]
              put(live.tx, live.ty, col[1], col[2], col[3], 255)
            end
          end
        end
      end
      img:replacePixels(run.data, nil, nil, bx * 8, by * 8)
      changed = true
    end
  end
  return changed
end

return ModelTex
