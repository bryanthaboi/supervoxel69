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
  print("[skip] gen3 frlg models: no zlib for ffi")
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
    hash = function(_, s) return s end,
    encode = function(_, _, s) return s end,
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
ModelTex.sourceFor = function() return true end
ModelTex.imageData = function() end

local function s16(s, o)
  local v = s:byte(o + 1) + s:byte(o + 2) * 256
  return v >= 32768 and v - 65536 or v
end

local Rooms = assert(loadfile(ROOT .. "/gen3/RoomFixtures.lua"))()
local function benchDepth(key, columns)
  local sink = { pushRaw = function() end }
  local B = { snap = { key = key, indoor = true, W = 15, H = 11 }, sinks = { vox = sink, body = sink, cards = sink },
    sink = sink }
  function B.midAt(x, y) if x >= 0 and y >= 0 and x < 15 and y < 11 then return 0x081 end end
  local function uv() return 0, 0, 1, 1 end
  B.metatileUV, B.tileUV, B.extraUV = uv, uv, uv
  local near, far, faces = math.huge, -math.huge, 0
  local function box(...)
    local x0, x1, top, z0, z1 = math.huge, -math.huge, -math.huge, math.huge, -math.huge
    for i = 1, select("#", ...) do
      local p = select(i, ...)
      x0, x1, top = math.min(x0, p[1]), math.max(x1, p[1]), math.max(top, p[2])
      z0, z1 = math.min(z0, p[3]), math.max(z1, p[3])
    end
    if top <= 1 / 16 then return end
    for _, c in ipairs(columns) do
      if x0 >= c and x1 <= c + 2 then
        near, far, faces = math.min(near, z0), math.max(far, z1), faces + 1
        return
      end
    end
  end
  B.vquad = box
  local function quad(x1, y1, z1, _, _, _, x2, y2, z2, _, _, _, x3, y3, z3, _, _, _, x4, y4, z4)
    box({ x1, y1, z1 }, { x2, y2, z2 }, { x3, y3, z3 }, { x4, y4, z4 })
  end
  local fn = Rooms.bind(B, function() end, quad)
  if type(fn) == "function" then
    for y = 0, 10 do for x = 0, 14 do fn(x, y, 0, 0, 1, 1) end end
  end
  return near, far, faces
end

local _, far, faces = benchDepth("41284580a2185d060b27abc2aac89a61", { 2, 7 })
check(faces > 0 and far == 7, ("research bench fronts stop at the top of row 7 (z %.3f)"):format(far))
local near
near, far, faces = benchDepth("e3a9c4cbc8ddfbe8e8bff7edae2ee38a", { 7 })
check(faces > 0 and near >= 4 and far == 7, ("experiment bench covers rows 4-6 (z %.3f..%.3f)"):format(near, far))

local function prepared(key)
  local snap = { key = key, indoor = true }
  Models.prepare(snap, {}, "room")
  return Models.parse(snap.models)
end
local function extent(M, index)
  local mesh = M.places[index].model.mesh
  local x0, x1, high = math.huge, -math.huge, 0
  for i = 0, mesh.nv - 1 do
    local o = mesh.verts + i * 11
    local x, y = s16(M.blob, o) * 16 / Models.POS_Q, s16(M.blob, o + 2) * 16 / Models.POS_Q
    x0, x1, high = math.min(x0, x), math.max(x1, x), math.max(high, y)
  end
  return x0, x1, high
end

local gym = prepared("b1a8efa60cf85d1d9dad9e631c0e9bff")
local wl, wr, wh = extent(gym, 17)
local el, er, eh = extent(gym, 18)
check(gym.places[17].x == 0 and gym.places[18].x == 29, "gym edge partitions are places 17 and 18")
check(wh == 20 and eh == 20, ("gym edge partitions stand at wall height (%g, %g)"):format(wh, eh))
check(wl == 0 and wr == 16 and el == 0 and er == 16, ("gym edge partitions are full 1-wide walls (%g..%g, %g..%g)"):format(wl, wr, el, er))
check(gym.places[17].model.top == 20 / 16 and gym.places[18].model.top == 20 / 16, "gym edge partitions keep their wall heights")
check(gym.places[17].model.mesh.nq == 120 and gym.places[18].model.mesh.nq == 120, "gym edge partitions keep every face")
local _, _, inner = extent(gym, 19)
check(inner == 20 and gym.places[19].model.top == 20 / 16, "inner partition stays a full block")

local list = readFile(ROOT .. "/gen3/e3ds/frlg_models.txt") or ""
local pewter = list:match("(%x+) LAYOUT_PEWTER_CITY_GYM")
if pewter then
  local M = prepared(pewter)
  local _, _, a = extent(M, 18)
  local _, _, b = extent(M, 19)
  check(a <= 1 and b <= 1 and M.places[19].model.top == 0, "Pewter side strips stay flattened")
end

if failed > 0 then
  print(failed .. " check(s) failed")
  os.exit(1)
end
print("all checks passed")
