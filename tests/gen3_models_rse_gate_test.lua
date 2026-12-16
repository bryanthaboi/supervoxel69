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

local V = {}
local loaded = {}
function V.require() return {} end
function V.read() return nil end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
local Models = V.gen3("Models")

local function u16(n) return string.char(n % 256, math.floor(n / 256) % 256) end
local function u32(n) return u16(n % 65536) .. u16(math.floor(n / 65536)) end
local function section(tag, body) return tag .. u32(#body) .. body end
local function vert(x, y, z) return u16(x) .. u16(y) .. u16(z) .. u16(0) .. u16(0) .. string.char(255) end

local GROUND, OWN, Q = 7, 5, 1
local function blobOf(decal)
  local verts = vert(0, 0, 0) .. vert(512, 0, 0) .. vert(0, 512, 0)
  local quads = u16(0)
  if decal then
    verts = verts .. vert(0, 16, 512) .. vert(512, 16, 512) .. vert(512, 16, 1024) .. vert(0, 16, 1024)
    quads = u16(1) .. u16(3) .. u16(4) .. u16(5) .. u16(6)
  end
  local mesh = u16(decal and 7 or 3) .. verts .. quads .. u16(1) .. u16(0) .. u16(1) .. u16(2)
  local model = string.char(1, 2) .. u16(GROUND) .. string.char(0)
    .. string.char(16, 0) .. u16(0xFFFF) .. u16(0xFFFF) .. string.char(Q, 0) .. mesh
  local place = u16(0) .. u16(0) .. u16(0) .. u16(1) .. u16(0) .. u16(GROUND) .. u16(0xFFFF) .. string.char(0, 0)
    .. u16(0) .. u16(0) .. u16(0)
  return "SV3M" .. u16(Models.FORMAT) .. u16(1) .. u16(3) .. u16(3)
    .. section("MODL", u16(1) .. model) .. section("PLAC", u16(1) .. place)
    .. section("VARI", u16(1) .. u16(OWN) .. string.char(Q))
end

local function bound(rse, indoor, decal)
  local mids = {}
  for i = 0, 8 do mids[i] = OWN end
  local snap = { W = 3, H = 3, R = 0, w = 3, h = 3, mids = mids, models = blobOf(decal ~= false),
    modelTier = "full", rse = rse, indoor = indoor }
  local B = {}
  function B.cell(_, y)
    local g = {}
    for i = 1, 25 do g[i] = y == 0 and 48 or 0 end
    return g
  end
  function B.extraUV() return 0, 0, 1, 1 end
  function B.metatileUV() return 0, 0, 1, 1 end
  return Models.bind(B, snap, { ["mvar" .. OWN .. "_" .. Q] = 1 })
end

local hoenn, frlg = bound(true), bound(false)
check(hoenn ~= nil and frlg ~= nil, "synthetic model binds")
if hoenn and frlg then
  check(hoenn.base(1, 0) == nil, "Hoenn: a topped cell under higher relief keeps its ground at the relief")
  check(frlg.base(1, 0) == 0, "FRLG: a topped cell under higher relief lays its ground at the model's base")
  check(hoenn.bareVariant(1, 0) == nil, "Hoenn: a topped cell draws no per-quarter variant")
  check(frlg.bareVariant(1, 0) ~= nil, "FRLG: a topped cell draws its per-quarter variant")
  check(hoenn.ground(1, 0) == GROUND, "Hoenn: a topped cell's ground is the placement's")
end

local frlgIn, hoennIn, bare = bound(false, true), bound(true, true), bound(false, true, false)
if frlgIn and hoennIn and bare then
  check(frlgIn.ground(1, 1) == OWN, "FRLG indoor: a flat decal cell lays its own metatile under the decal")
  check(frlg.ground(1, 1) == GROUND, "FRLG outdoor: a flat decal cell keeps the placement ground")
  check(hoennIn.ground(1, 1) == GROUND, "Hoenn indoor: a flat decal cell keeps the placement ground")
  check(frlgIn.ground(1, 0) ~= OWN, "FRLG indoor: a topped cell keeps its ground")
  check(bare.ground(1, 1) == GROUND, "FRLG indoor: a flat cell with no floor decal (a cleared plant foot) keeps the placement ground")
end

if failed > 0 then
  print(("gen3_models_rse_gate_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_models_rse_gate_test: all passed")
