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
  print("[skip] gen3 model patch shadow: no zlib for ffi")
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
local Models, Lighting = V.gen3("Models"), V.gen3("Lighting")

local KEY = "8fc7a2c670d1a6503afcb14bc1fe4a7b"
local blob = Models.blob(KEY)
check(blob ~= nil, "Route 8 models blob loads")
if not blob then os.exit(1) end

local function newSink()
  local s = { quads = {} }
  function s.pushRaw(...) s.quads[#s.quads + 1] = { ... } end
  return s
end

local sinks = { body = newSink(), vox = newSink() }
local B = { sink = sinks.body, lift = 0, shift = 0 }
local L = Lighting.begin(B, { outdoor = true }, sinks)
B.sinks = sinks
local function quad(x1, y1, z1, u1, v1, s1, x2, y2, z2, u2, v2, s2, x3, y3, z3, u3, v3, s3, x4, y4, z4, u4, v4, s4)
  local lb, sh = B.lift, B.shift
  L.push(B.sink, x1, y1 + lb, z1 + sh, z1, u1, v1, s1, x2, y2 + lb, z2 + sh, z2, u2, v2, s2,
    x3, y3 + lb, z3 + sh, z3, u3, v3, s3, x4, y4 + lb, z4 + sh, z4, u4, v4, s4)
end
B.quad = quad
B.tri = function(a1, a2, a3, a4, a5, a6, b1, b2, b3, b4, b5, b6, c1, c2, c3, c4, c5, c6)
  quad(a1, a2, a3, a4, a5, a6, b1, b2, b3, b4, b5, b6, c1, c2, c3, c4, c5, c6, c1, c2, c3, c4, c5, c6)
end
B.metatileUV = function() return 0, 0, 1, 1 end
B.extraUV = B.metatileUV

for z = 0, 19 do
  for x = 0, 20 do
    quad(x, 0, z, 0, 0, 1, x + 1, 0, z, 0, 0, 1, x + 1, 0, z + 1, 0, 0, 1, x, 0, z + 1, 0, 0, 1)
  end
end
local W, H = 72, 20
local mids = {}
for i = 0, W * H - 1 do mids[i] = 1 end
local api = assert(Models.bind(B, { W = W, H = H, R = 0, w = W, h = H, mids = mids, models = blob, key = KEY,
  modelTier = "full" }, {}))
api.emitAll()
L.flush()

local function level(q, y)
  return q[2] == q[5] and q[2] == q[8] and q[2] == q[11] and math.abs(q[2] / 16 - y) < 0.002
end

local terrain = {}
for _, q in ipairs(sinks.body.quads) do
  if level(q, 0) then
    for c = 0, 3 do
      terrain[("%d,%d"):format(math.floor(q[1 + c * 3] / 16 + 0.5), math.floor(q[3 + c * 3] / 16 + 0.5))] =
        Lighting.unpack(q[21 + c], 1)
    end
  end
end

local strip, rows = {}, {}
for _, q in ipairs(sinks.vox.quads) do
  local cx, cz = (q[1] + q[7]) / 32, (q[3] + q[9]) / 32
  if level(q, 0.01) and cx > 7 and cx < 8 then
    strip[#strip + 1] = q
    rows[math.floor(cz)] = true
  end
end
check(#strip == 4 and rows[8] and rows[9] and rows[10] and rows[11],
  "Route 8 gate's door-side ground patch is four cells at x=7, rows 8-11")

local dark, match = true, true
for _, q in ipairs(strip) do
  local cz = math.floor((q[3] + q[9]) / 32)
  if cz >= 9 and Lighting.unpack(q[21], 1) >= 0.8 then dark = false end
  for c = 0, 3 do
    local t = terrain[("%d,%d"):format(math.floor(q[1 + c * 3] / 16 + 0.5), math.floor(q[3 + c * 3] / 16 + 0.5))]
    if not t or math.abs(Lighting.unpack(q[21 + c], 1) - t) > 0.02 then match = false end
  end
end
check(#strip > 0 and dark, "ground patch in the gate's shadow is shaded, not lit")
check(#strip > 0 and match, "ground patch takes the light of the terrain it lies on")

local roof, roofLit = 0, true
for _, q in ipairs(sinks.vox.quads) do
  if q[2] == q[5] and q[2] == q[8] and q[2] == q[11] and q[2] / 16 > 1 then
    roof = roof + 1
    if Lighting.unpack(q[21], 1) < 0.95 then roofLit = false end
  end
end
check(roof > 0 and roofLit, "the gate's own roof keeps its model face light")

if failed > 0 then
  print(("gen3_model_patch_shadow_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_model_patch_shadow_test: all passed")
