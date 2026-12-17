local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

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
  print("[skip] gen3 warp arrow floor: no zlib for ffi")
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

love = { data = { decompress = function(_, _, raw) return inflate(raw) end } }

local loaded = {}
local V = {}
function V.require() return {} end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
local Models = V.gen3("Models")
local Actors = V.gen3("Actors")

local KEY = "14b18939619d15486239a1aa994f26c1"
local M = Models.parse(Models.blob(KEY))
check(M ~= nil, "Pallet Town player's house 1F model blob loads")
if not M then os.exit(1) end

local plate = nil
for _, p in ipairs(M.places) do
  local m = p.model
  if p.y == 9 and m.h == 1 and p.x <= 4 and p.x + m.w > 4 then
    local blob, u16, Q = M.blob, Models.u16, Models.POS_Q
    local function s16(o)
      local v = u16(blob, o)
      return (v >= 32768 and v - 65536 or v) / Q
    end
    for q = 0, m.mesh.nq - 1 do
      local o = m.mesh.quads + q * 8
      local ys = {}
      for k = 0, 3 do ys[k] = s16(m.mesh.verts + u16(blob, o + k * 2) * 11 + 2) end
      if ys[0] == ys[1] and ys[1] == ys[2] and ys[2] == ys[3] and ys[0] > 0 and ys[0] < 0.25 then
        plate = math.max(plate or 0, ys[0])
      end
    end
  end
end
check(plate ~= nil and plate > Actors.DECAL_LIFT, "the exit row's wall model has a floor plate above the decal lift")

check(type(Actors.modelFloor) == "function", "Actors.modelFloor exists")
if type(Actors.modelFloor) ~= "function" then
  print(("gen3_warp_arrow_floor_test: %d failed"):format(failed))
  os.exit(1)
end

local snap = { key = KEY, models = "blob", W = 13, H = 10, R = 0, w = 13, mids = {} }
local function snapAt(wx, wz) return snap, math.floor(wx / 16), math.floor(wz / 16) end
local exit = Actors.modelFloor(snapAt, 4 * 16 + 8, 9 * 16 + 8)
check(plate ~= nil and math.abs(exit - plate * 16) < 1e-9, "the exit cell (4,9) floor is the plate's height")
check(exit + Actors.DECAL_LIFT * 16 > (plate or 0) * 16, "the warp arrow lies above the plate")
check(Actors.modelFloor(snapAt, 4 * 16 + 8, 8 * 16 + 8) == 0, "the door mat cell (4,8) has no model floor")
check(Actors.modelFloor(snapAt, 4 * 16 + 8, 3 * 16 + 8) == 0, "open floor at (4,3) has no model floor")

if failed > 0 then
  print(("gen3_warp_arrow_floor_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_warp_arrow_floor_test: all passed")
