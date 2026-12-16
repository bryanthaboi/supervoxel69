local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
package.path = "./?.lua;./?/init.lua;" .. package.path

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local okFfi, ffi = pcall(require, "ffi")
local zlib
if okFfi then
  ffi.cdef("int uncompress(unsigned char *dest, unsigned long *destLen, const unsigned char *source, unsigned long sourceLen);")
  for _, name in ipairs({ "z", "libz.so.1" }) do
    local ok, lib = pcall(ffi.load, name)
    if ok and not zlib then zlib = lib end
  end
end
if not zlib then
  print("[skip] gen3 models: no zlib for ffi")
  os.exit(0)
end

local function inflate(raw)
  local size = #raw * 8
  while size < 64 * 1024 * 1024 do
    local buf = ffi.new("unsigned char[?]", size)
    local len = ffi.new("unsigned long[1]", size)
    local rc = zlib.uncompress(buf, len, raw, #raw)
    if rc == 0 then return ffi.string(buf, len[0]) end
    if rc ~= -5 then return nil end
    size = size * 4
  end
end

love = {
  data = {
    decompress = function(_, _, raw) return inflate(raw) end,
    hash = function() return "" end,
    encode = function() return "" end,
  },
}

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local loaded = {}
local V = {}
function V.require() return { TREE_TIER = "full" } end
function V.read(rel) return readFile(ROOT .. "/" .. rel) end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
local Models = V.gen3("Models")
local ModelTex = V.gen3("ModelTex")

local keys = {}
local p = io.popen('ls "' .. ROOT .. '/gen3/e3ds"')
for name in p:lines() do
  local key = name:match("^(%x+)%.models%.bin$")
  if key then keys[#keys + 1] = key end
end
p:close()
table.sort(keys)
check(#keys >= 200, "models files shipped: " .. #keys)
local frlg = {}
for key in (readFile(ROOT .. "/gen3/e3ds/frlg_models.txt") or ""):gmatch("(%x+) LAYOUT_") do frlg[key] = true end

local index = {}
do
  local text = readFile(ROOT .. "/tools/e3ds_layouts.json") or ""
  for name, key in text:gmatch('"(LAYOUT_[%w_]+)": "(%x+)"') do index[name] = key end
end

local bad, places, quads = 0, 0, 0
for _, key in ipairs(keys) do
  local blob = Models.blob(key)
  local M = blob and Models.parse(blob)
  if not M then
    bad = bad + 1
  else
    local w, h, at, stop = Models.pageOf(blob)
    local ok = w and h and w > 0 and h > 0 and at <= stop
    for _, m in ipairs(M.models) do
      local mesh = m.mesh
      for q = 0, mesh.nq * 4 - 1 do
        if Models.u16(blob, mesh.quads + q * 2) >= mesh.nv then ok = false end
      end
      for t = 0, mesh.nt * 3 - 1 do
        if Models.u16(blob, mesh.tris + t * 2) >= mesh.nv then ok = false end
      end
      quads = quads + mesh.nq + mesh.nt
    end
    for _, pl in ipairs(M.places) do
      if not pl.model then ok = false end
      places = places + 1
    end
    local px, py = 0, 0
    local o = at
    local okOps = true
    while ok and o < stop do
      local op = blob:byte(o + 1)
      if op == 0 or op == 3 then
        o = o + 1
        repeat local b = blob:byte(o + 1) o = o + 1 until b < 128
      elseif op == 1 then
        o = o + 6
      elseif op == 2 then
        o = o + 3
        repeat local b = blob:byte(o + 1) o = o + 1 until b < 128
      else
        okOps = false
        break
      end
    end
    if not (ok and okOps) then bad = bad + 1 end
  end
end
check(bad == 0, ("every models file parses, in bounds, page ops are refs only (%d bad)"):format(bad))
print(("[info] %d placements, %d model quads"):format(places, quads))

local fortree = index.LAYOUT_FORTREE_CITY
check(fortree ~= nil, "Fortree layout key known")
do
  local blob = fortree and Models.blob(fortree)
  local M = blob and Models.parse(blob)
  local W, H, R = 40, 20, 0
  local mids = {}
  for i = 0, W * H - 1 do mids[i] = 1 end
  local snap = { W = W, H = H, R = R, w = W, h = H, mids = mids, models = blob, key = fortree, modelTier = "full" }
  local n = 0
  local B = { sinks = { vox = {} }, sink = nil, lift = 0, shift = 0 }
  function B.quad() if B.sink == B.sinks.vox then n = n + 1 end end
  function B.tri() if B.sink == B.sinks.vox then n = n + 1 end end
  function B.metatileUV() return 0, 0, 1, 1 end
  function B.extraUV() return 0, 0, 1, 1 end
  local api = Models.bind and Models.bind(B, snap, {})
  check(api ~= nil, "Fortree binds models")
  if api then
    api.emitAll()
    check(n > 1000, "Fortree emits model faces: " .. n)
    local p1 = M.places[1]
    check(api.cellAt(p1.x, p1.y + p1.model.h - 1) or api.cellAt(p1.x, p1.y), "a placement covers its cells")
    check(api.page() and api.page().w == M.pageW, "page handed to the scene")
    local stack = Models.bind(B, { W = W, H = H, R = R, w = W, h = H, mids = mids, models = blob,
      key = fortree, modelTier = "stack" }, {})
    local before = n
    stack.emitAll()
    check(n - before <= before, "stack tier emits no more than full")
  end
end

do
  local blob = fortree and Models.blob(fortree)
  local M = blob and Models.parse(blob)
  local p1 = M and M.places[1]
  if p1 then
    local W, H = 64, 64
    local mids = {}
    for i = 0, W * H - 1 do mids[i] = 1 end
    local foot = p1.y + p1.model.h - 1
    local cells = {}
    for y = 0, H - 1 do
      for x = 0, W - 1 do
        local inside = x >= p1.x and x < p1.x + p1.model.w and y >= p1.y and y <= foot
        cells[#cells + 1] = string.char(inside and (x ~= p1.x + 1 or y ~= foot) and 16 or 0)
      end
    end
    local lifts = {}
    local B = { sinks = { vox = {} }, lift = 0, shift = 0 }
    function B.quad() if B.sink == B.sinks.vox then lifts[B.lift] = true end end
    function B.tri() end
    function B.metatileUV() return 0, 0, 1, 1 end
    function B.extraUV() return 0, 0, 1, 1 end
    function B.cell(x, y)
      local g = {}
      local raised = x >= p1.x and x < p1.x + p1.model.w and y >= p1.y and y <= foot and (x ~= p1.x + 1 or y ~= foot)
      g[13] = raised and 16 or 0
      return g
    end
    local snap = { W = W, H = H, R = 0, w = W, h = H, mids = mids, models = blob, key = fortree, modelTier = "full",
      cellBits = table.concat(cells) }
    local api = Models.bind(B, snap, {})
    api.emitAll()
    check(lifts[0] and not lifts[1], "on derived relief a model stands on the walkable cell under its door")
    check(api.base(p1.x, foot) == 0, "a derived model's raised cells lay their ground at its door")
    local plain = Models.bind(B, { W = W, H = H, R = 0, w = W, h = H, mids = mids, models = blob, key = fortree,
      modelTier = "full" }, {})
    check(plain.base(p1.x, foot) == nil, "exported relief keeps the bottom-left rule")
  end
end

local r110 = index.LAYOUT_ROUTE110
do
  local M = r110 and Models.parse(Models.blob(r110))
  local found, hidden = false, true
  for k in pairs(M and M.decks or {}) do
    local x, y = k % 256, math.floor(k / 256)
    local lift = Models.deckAt(r110, x + 0.5, y + 0.5, 0) or Models.deckAt(r110, x + 0.5, y + 0.5, 4)
    if lift and lift > 0 then found = true end
    local undrawn = { key = r110, models = nil }
    if Models.deckAt(r110, x + 0.5, y + 0.5, 0, undrawn) or Models.deckAt(r110, x + 0.5, y + 0.5, 4, undrawn) then
      hidden = false
    end
  end
  check(found, "Route 110 cycling road has a deck to stand on")
  check(hidden, "no deck to stand on where the models are not drawn")
end

local function countEmit(snap)
  local n = 0
  local B = { sinks = { vox = {} }, lift = 0, shift = 0 }
  function B.quad() if B.sink == B.sinks.vox then n = n + 1 end end
  function B.tri() if B.sink == B.sinks.vox then n = n + 1 end end
  function B.metatileUV() return 0, 0, 1, 1 end
  function B.extraUV() return 0, 0, 1, 1 end
  local api = Models.bind(B, snap, {})
  if api then api.emitAll() end
  return n
end

local function flatSnap(key, W, H, extra)
  local mids = {}
  for i = 0, W * H - 1 do mids[i] = 1 end
  local snap = { W = W, H = H, R = 0, w = W, h = H, mids = mids, models = Models.blob(key), key = key, modelTier = "full" }
  for k, v in pairs(extra or {}) do snap[k] = v end
  return snap
end

do
  local house
  for k, name in (readFile(ROOT .. "/gen3/e3ds/frlg_models.txt") or ""):gmatch("(%x+) (LAYOUT_[%w_]+)") do
    if name == "LAYOUT_HOUSE3" then house = k end
  end
  local M = house and Models.parse(Models.blob(house))
  local hit
  for _, p in ipairs(M and M.places or {}) do
    local m = p.model
    for c = 0, m.w * m.h - 1 do
      if not hit and p.ground ~= Models.OWN_GROUND and p.when == Models.NONE and M.blob:byte(m.heights + c + 1) ~= 255 then
        hit = { p.x + c % m.w, p.y + math.floor(c / m.w) }
      end
    end
  end
  check(hit ~= nil, "HOUSE3 has a model cell laid on a room ground")
  if hit then
    local B = { sinks = { vox = {} }, lift = 0, shift = 0 }
    function B.metatileUV() return 0, 0, 1, 1 end
    function B.extraUV() return 0, 0, 1, 1 end
    local VOID = 8
    local floorSnap = flatSnap(house, M.w, M.h, { indoor = true, voidMids = { [VOID] = true } })
    local laid = Models.bind(B, floorSnap, {}).ground(hit[1], hit[2])
    check(laid ~= nil and laid ~= VOID, "a model cell on the room floor keeps the laid ground")
    local voidSnap = flatSnap(house, M.w, M.h, { indoor = true, voidMids = { [VOID] = true } })
    voidSnap.mids[hit[2] * M.w + hit[1]] = VOID
    check(Models.bind(B, voidSnap, {}).ground(hit[1], hit[2]) == VOID,
      "a model cell on the void lays the void's own art, not the room floor")
  end
end

local mauville = index.LAYOUT_MAUVILLE_CITY
do
  local cells = Models.rsCells and mauville and Models.rsCells(mauville)
  check(cells ~= nil, "Ruby/Sapphire diff cells known for Mauville")
  local M = mauville and Models.parse(Models.blob(mauville))
  local skip = cells and Models.skipFor(M, cells)
  local list = {}
  for i in pairs(skip or {}) do list[#list + 1] = i end
  table.sort(list)
  check(table.concat(list, ",") == "3,4,5,7", "Ruby/Sapphire skip the Mauville placements over RS-only art: " .. table.concat(list, ","))
  if skip then
    local full = countEmit(flatSnap(mauville, 40, 20))
    local rs = countEmit(flatSnap(mauville, 40, 20, { modelSkip = skip }))
    check(rs < full, ("skipped placements are not drawn: %d < %d"):format(rs, full))
  end
end

do
  local header, alt = "169a2c8108cb72be3bbcea035b8889a1", "2440ef1a4571c5b4cfe7f5b5c8fb78ba"
  local swaps = Models.swapsOf and Models.swapsOf(header)
  check(swaps and swaps[1] and swaps[1].key == alt, "Route 111 swaps to the layout without the Mirage Tower")
  local H, A = Models.parse(Models.blob(header)), Models.parse(Models.blob(alt))
  local tower
  for _, p in ipairs(H.places) do
    local twin = false
    for _, q in ipairs(A.places) do
      if q.x == p.x and q.y == p.y and q.model.w == p.model.w and q.model.h == p.model.h then twin = true end
    end
    if not twin and (not tower or p.model.w * p.model.h > tower.model.w * tower.model.h) then tower = p end
  end
  local W, Hh = 40, 140
  local cells = {}
  for y = 0, Hh - 1 do
    for x = 0, W - 1 do cells[y * W + x + 1] = { mid = 1 } end
  end
  local altCells, diff = {}, {}
  for i = 1, W * Hh do altCells[i] = { mid = 1 } end
  for c = 0, tower.model.w * tower.model.h - 1 do
    local x, y = tower.x + c % tower.model.w, tower.y + math.floor(c / tower.model.w)
    altCells[y * W + x + 1] = { mid = 2 }
    diff[#diff + 1] = y * 1024 + x
  end
  local E3 = V.gen3("E3ds")
  local key0 = E3.key
  E3.key = function(L) return L.fakeKey end
  package.preload["src.core.game3.dataset"] = function()
    return { cache = function() return { read = function(_, path)
      if path:match("layout_files%.lua$") then return "return { [392] = 'alt392' }" end
      if path:match("alt392%.mid$") then return "MID" end
    end } end }
  end
  package.preload["src.import.gba.extract_island1"] = function() return { NATIVE_ROOT = "native" } end
  package.preload["src.import.gba.native_pack"] = function()
    return { decodeMidLayout = function() return { width = W, height = Hh, cells = altCells, fakeKey = alt } end }
  end
  local function choose(overrides)
    local L = { width = W, height = Hh, cells = cells, overrides = overrides }
    local snap = flatSnap(header, W, Hh)
    snap.mids = {}
    for i = 0, W * Hh - 1 do snap.mids[i] = 1 end
    Models.prepare(snap, L, "EM_ROUTE111")
    return snap.modelKey
  end
  if Models.prepare then
    check(choose({}) == header, "Mirage Tower shown: the header layout's models stand")
    local hidden = {}
    for _, k in ipairs(diff) do hidden[k] = { mid = 2 } end
    check(choose(hidden) == alt, "Mirage Tower hidden: the swapped-in layout's models stand")
    local partly = {}
    for i, k in ipairs(diff) do if i % 3 == 0 then partly[k] = { mid = 2 } end end
    check(choose(partly) == header, "tower painted back over the swapped layout: the header's models stand")
  else
    check(false, "Models.prepare exists")
  end
  E3.key = key0
  for _, name in ipairs({ "src.core.game3.dataset", "src.import.gba.extract_island1", "src.import.gba.native_pack" }) do
    package.preload[name], package.loaded[name] = nil, nil
  end
end

do
  local runs = ModelTex.animOf and ModelTex.animOf(Models.blob("8ee7d21050e1283e0f5db1b98ebba3c8"))
  local lives = 0
  for _, r in ipairs(runs or {}) do lives = lives + #r.lives end
  check(runs and #runs == 2 and lives == 90, "Rustboro fountain jet ships two animated runs, 90 live texels")
end

local Cache = require("tests.game3_cache")
Cache.use("emerald")
local root = Cache.root("map_tree/census.json")
if not root then
  print("[skip] gen3 models texel proof: no Emerald cache")
else
  local tree = root .. "/map_tree"
  local census = readFile(tree .. "/census.json") or ""
  local byLayout = {}
  for body in census:gmatch("{([^{}]*)}") do
    local slot = body:match('"slot":"([%d_]+)"')
    local id = body:match('"id":"([%w_]+)"')
    local h = slot and (id and readFile(tree .. "/maps/" .. id .. "/header.json")
      or readFile(tree .. "/maps/" .. slot .. "/header.json")) or ""
    local lid = tonumber(h:match('"layoutId":(%d+)'))
    local pt, st = h:match('"primaryTileset":"([%w_]+)"'), h:match('"secondaryTileset":"([%w_]+)"')
    if lid and pt and st and not byLayout[lid] then byLayout[lid] = { pt, st } end
  end
  local srcs = {}
  local function srcFor(pair)
    local id = pair[1] .. "|" .. pair[2]
    if srcs[id] == nil then
      local function ts(t, f) return readFile(tree .. "/tilesets/" .. t .. "/" .. f) end
      local function tiles(t)
        local meta = ts(t, "meta.json")
        return ts(t, "tiles.4bpp") or ModelTex.tilesFromPng(ts(t, "tiles.png"),
          meta and tonumber(meta:match('"tiles_bytes"%s*:%s*(%d+)')))
      end
      srcs[id] = ModelTex.source(tiles(pair[1]), tiles(pair[2]),
        ts(pair[1], "palettes.bin"), ts(pair[2], "palettes.bin")) or false
    end
    return srcs[id] or nil
  end
  local vxb = readFile(ROOT .. "/../../.bazinga/voxel/e3ds_tree/3ds_port/romfs/voxel/buildings.bin")
  local truth = {}
  if vxb then
    local u16, u32 = Models.u16, function(s, o)
      local a, b, c, d = s:byte(o + 1, o + 4)
      return a + b * 256 + c * 65536 + d * 16777216
    end
    local np, nm, npm, npl = u16(vxb, 4), u16(vxb, 6), u16(vxb, 8), u16(vxb, 10)
    local pmAt = 28 + 8 * np + 16 * nm
    local plAt = pmAt + 8 * npm
    for i = 0, npl - 1 do
      local lid = u16(vxb, plAt + 16 * i)
      local page = u16(vxb, pmAt + 8 * u16(vxb, plAt + 16 * i + 2) + 2)
      if not truth[lid] then
        local at = 28 + 8 * page
        truth[lid] = { w = u16(vxb, at), h = u16(vxb, at + 2) % 32768, off = u32(vxb, at + 4) }
      end
    end
  end
  local AXIS = { [0] = 0, 1, 4, 5, 16, 17, 20, 21 }
  local resolved, unresolved, mism, compared, missingSrc, failures = 0, 0, 0, 0, 0, {}
  for _, key in ipairs(keys) do
    local blob = Models.blob(key)
    local lid = Models.u16(blob, 6)
    local pair = not frlg[key] and byLayout[lid] or nil
    local src = pair and srcFor(pair)
    if not src then
      missingSrc = missingSrc + 1
    else
      local got = {}
      local w, err, stats = ModelTex.decode(blob, src, function()
        return function(x, y, r, g, b, a) got[y * 65536 + x] = { r, g, b, a } end
      end)
      if stats then
        resolved = resolved + stats.tile + stats.palette
        unresolved = unresolved + stats.missing + stats.bad + (stats.clear or 0)
      else
        failures[#failures + 1] = key:sub(1, 8) .. " " .. tostring(err)
      end
      local t = truth[lid]
      if t and w then
        for k, px in pairs(got) do
          local x, y = k % 65536, math.floor(k / 65536)
          local o = t.off + 2 * (((math.floor(y / 8)) * (t.w / 8) + math.floor(x / 8)) * 64 + (AXIS[x % 8] + AXIS[y % 8] * 2))
          local v = Models.u16(vxb, o)
          local function c5(c) return math.floor(c * 31 / 255 + 0.5) end
          local want = c5(px[1]) * 2048 + c5(px[2]) * 64 + c5(px[3]) * 2 + (px[4] > 0 and 1 or 0)
          compared = compared + 1
          if want ~= v then mism = mism + 1 end
        end
      end
    end
  end
  print(("[info] texels resolved %d, unresolved %d, layouts without tilesets %d"):format(resolved, unresolved, missingSrc))
  check(resolved > 1000000, "page texels resolve against the cache tilesets")
  check(unresolved == 0, "every page texel resolves in the Emerald tilesets: " .. unresolved .. " unresolved")
  check(#failures == 0, "no page reads a tile outside the Emerald tilesets" ..
    (#failures > 0 and (": " .. table.concat(failures, "; ")) or ""))
  if vxb then
    print(("[info] pixel compare against buildings.bin: %d texels, %d differ"):format(compared, mism))
    check(compared > 0 and mism == 0, "rebuilt pages match the 3DS pages texel for texel")
  else
    print("[skip] buildings.bin not present, pixel compare skipped")
  end
end

if failed > 0 then
  print(("gen3_models_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_models_test: all passed")
