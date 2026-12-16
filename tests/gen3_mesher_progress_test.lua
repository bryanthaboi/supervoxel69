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

local GS = { SLOTS = { "body", "ring", "bodyWater", "ringWater", "vox", "ringVox", "grass", "flowers" } }
function GS.newSink()
  local s = { n = 0 }
  function s.pushRaw() s.n = s.n + 1 end
  function s.finish() return { quads = s.n } end
  return s
end

local V = {}
local loaded = {}
function V.require(name)
  if name == "GeometryStream" then return GS end
  return {}
end
function V.gen3(name)
  if loaded[name] == nil then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local Mesher = V.gen3("Mesher")

local W, H, R = 24, 24, 2
local w = W + 2 * R
local mids, ring = {}, {}
for y = -R, H + R - 1 do
  for x = -R, W + R - 1 do
    local i = (y + R) * w + (x + R)
    mids[i] = 1
    ring[i] = x < 0 or y < 0 or x >= W or y >= H
  end
end
local snap = { W = W, H = H, R = R, w = w, mids = mids, ringMask = ring, water = {}, midToSlot = { [1] = 0 },
  cols = 8, atlasW = 128, atlasH = 16, outdoor = true, rse = true, treeTier = "full", sun = { 0.85, 0.55, 0 } }

local Lighting = V.gen3("Lighting")
local CANCEL_BEFORE = 0.7
local inFlush = false
local begin = Lighting.begin
Lighting.begin = function(...)
  local L = begin(...)
  if L then
    local flush = L.flush
    L.flush = function(...)
      inFlush = true
      flush(...)
      inFlush = false
    end
  end
  return L
end

local rows, bake = {}, {}
local ok, rec = pcall(Mesher.build, snap, {}, function(f)
  local t = inFlush and bake or rows
  t[#t + 1] = f
end)
inFlush = false
check(ok and type(rec) == "table" and rec.body.quads > 0, "an outdoor build runs headless")
local rowsTop, bakeLow, rising, last = 0, 2, true, -1
for _, f in ipairs(rows) do
  if f < 1 and f > rowsTop then rowsTop = f end
end
for _, f in ipairs(bake) do
  if f < bakeLow then bakeLow = f end
  if f < last or f < rowsTop or f >= 1 then rising = false end
  last = f
end
check(#bake >= 1, "the build reports progress from inside the shadow bake")
check(rising, "bake progress rises past the row phase and stays under 1")
check(bakeLow < CANCEL_BEFORE, "the bake reports progress early enough for a cancel to be taken")
check(rows[#rows] == 1, "the build still ends at full progress")

local stop = {}
local pushed = 0
local newSink = GS.newSink
GS.newSink = function(...)
  local s = newSink(...)
  local raw = s.pushRaw
  s.pushRaw = function(...)
    pushed = pushed + 1
    return raw(...)
  end
  return s
end
local landed = false
local ok2, err2 = pcall(Mesher.build, snap, {}, function(f)
  if inFlush and f < CANCEL_BEFORE then
    landed = true
    error(stop)
  end
end)
inFlush = false
GS.newSink = newSink
check(not ok2 and err2 == stop and landed, "a cancel under the worker's cutoff lands mid-lighting and ends the build")
check(pushed < rec.body.quads, "the cancelled build stops before the bake emits its quads")

if failed > 0 then
  print(("[FAIL] %d gen3 mesher progress checks failed"):format(failed))
  os.exit(1)
end
print("[ok] gen3 mesher progress")
