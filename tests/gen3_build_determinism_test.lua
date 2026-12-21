package.path = "./?.lua;./?/init.lua;" .. package.path
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "mods/supervoxel69"

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local Image = {}
Image.__index = Image
local function newImageData(w, h, _, data)
  local img = setmetatable({ w = w, h = h, px = {} }, Image)
  for i = 0, w * h * 4 - 1 do img.px[i] = data and data:byte(i + 1) or 0 end
  return img
end
local function byte(v) return math.floor(v * 255 + 0.5) end
function Image:getPixel(x, y)
  local o = (y * self.w + x) * 4
  local p = self.px
  return p[o] / 255, p[o + 1] / 255, p[o + 2] / 255, p[o + 3] / 255
end
function Image:setPixel(x, y, r, g, b, a)
  local o = (y * self.w + x) * 4
  local p = self.px
  p[o], p[o + 1], p[o + 2], p[o + 3] = byte(r), byte(g), byte(b), byte(a or 1)
end
function Image:getString()
  local out = {}
  for i = 0, self.w * self.h * 4 - 1 do out[i + 1] = string.char(self.px[i]) end
  return table.concat(out)
end
function Image:release() end

_G.love = {
  image = { newImageData = newImageData },
  data = { compress = function(_, _, s) return s end, newByteData = function() end },
}

local V = {}
local loaded = {}
function V.require(name)
  if name == "GeometryStream" then return { SLOTS = {} } end
  return {}
end
function V.gen3(name)
  if loaded[name] == nil then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end

local ModuleBlob = assert(loadfile(ROOT .. "/lib/ModuleBlob.lua"))(V)

local function decisions(pad)
  local extras = {}
  local list = {
    { kind = "cut", mid = 7, rows = "abc" },
    { kind = "tuft", mid = 4, floor = 8, clear = { [0] = true, [17] = true, [255] = true } },
    { kind = "solid", rgb = { 1, 2, 3 } },
  }
  for i, ex in ipairs(list) do
    local t = {}
    for k = 1, pad do t["pad" .. k] = k end
    for k, v in pairs(ex) do t[k] = v end
    for k = 1, pad do t["pad" .. k] = nil end
    extras[i] = t
  end
  local d = {}
  for k = 1, pad do d["junk" .. k] = true end
  d.extras, d.texH, d.strip, d.page, d.flag = extras, 752, "strip-bytes", "pageKey", false
  d[3], d[1.5], d[true] = "three", "half", "yes"
  for k = 1, pad do d["junk" .. k] = nil end
  return { decisions = d, figures = {} }
end

local base = ModuleBlob.encode(decisions(0))
check(type(base) == "string" and #base > 0, "module blob encodes a decisions table")
local same = true
for _, pad in ipairs({ 5, 33, 200, 1000 }) do
  if ModuleBlob.encode(decisions(pad)) ~= base then same = false end
end
check(same, "module blob bytes do not depend on table insertion history")

local Pack = require("src.import.gba.native_pack")
local cols, rows = 2, 1
local pixels = {}
for i = 0, 255 do
  local x, y = i % 16, math.floor(i / 16)
  pixels[i + 1] = ((x + y) % 3 == 0) and 0x11 or ((x * y) % 5 == 0 and 0x12 or 0x13)
  pixels[256 + i + 1] = 0x11
end
local idxBlob = Pack.encodeIdx({ midCount = 2, atlasCols = cols, atlasRows = rows, midIds = { 4, 8 }, pixels = pixels })
local bgr = {}
for p = 0, 15 do
  bgr[p] = {}
  for c = 0, 15 do bgr[p][c] = (p * 977 + c * 131) % 32768 end
end
local function liveTileset()
  local idx = assert(Pack.decodeIdx(idxBlob))
  local rgba = Pack.bakeRgba(idx, Pack.palsToRgb8(bgr), { transparentZero = false })
  return { pair = "test_pair", cols = cols, rows = rows, midToSlot = { [4] = 0, [8] = 1 },
           idxBlob = idxBlob, bgr = bgr, imageData = newImageData(cols * 16, rows * 16, "rgba8", rgba) }
end
local function animate(ts, shift)
  local img = ts.imageData
  local copy = newImageData(img.w, img.h, "rgba8", img:getString())
  for y = 0, 15 do
    for x = 0, 15 do img:setPixel(x, y, copy:getPixel((x + shift) % 16, y)) end
  end
end

local Snapshot = V.gen3("Snapshot")
local ExtraAtlas = V.gen3("ExtraAtlas")
local snap = { cols = cols }
local extras = { { kind = "tuft", mid = 4, floor = 8 } }

local a, b = liveTileset(), liveTileset()
animate(b, 2)
check(ExtraAtlas(a, snap, extras):getString() ~= ExtraAtlas(b, snap, extras):getString(),
  "a different flower frame in the live atlas changes the strip")
check(type(Snapshot.pristine) == "function", "Snapshot.pristine exists")
if type(Snapshot.pristine) == "function" then
  local stripA = ExtraAtlas(Snapshot.pristine(a), snap, extras):getString()
  local stripB = ExtraAtlas(Snapshot.pristine(b), snap, extras):getString()
  check(stripA == stripB, "strips baked from the pristine atlas match across animation frames")
  check(stripA == ExtraAtlas(liveTileset(), snap, extras):getString(),
    "the pristine atlas equals the atlas as uploaded")
  animate(a, 3)
  check(ExtraAtlas(Snapshot.pristine(a), snap, extras):getString() == stripA,
    "a cached pristine atlas ignores later animation pastes")
end

if failed > 0 then
  print("[test] FAILED " .. failed)
  os.exit(1)
end
print("[test] all passed")
