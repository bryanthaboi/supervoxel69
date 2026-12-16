local root = arg[0]:match("^(.*)/tests/") or "."
local C = dofile(root .. "/lib/Occlusion.lua")
local M = dofile(root .. "/lib/Mat4.lua")
local D = assert(loadfile(root .. "/lib/Voxel3D.lua"))({ require = function(name) return name == "Mat4" and M or {} end })
local eye = { 32, 100, 128 }
local boxes = { { x0 = 0, x1 = 64, y0 = 0, y1 = 96, z0 = 16, z1 = 112 } }

C.visit(boxes, 0, 0, 0, eye, 32, 0, 0, false, 1)
assert(C.out[1].alpha > 0.94, "a stalled frame must start near solid")
boxes[1].fade = nil

local function step(x, dt)
  C.beginFrame()
  eye[1] = x or 32
  C.visit(boxes, 0, 0, 0, eye, x, 0, 0, false, dt or C.FADE_TIME / 8)
  local b = C.out[1]
  if C.count == 0 then return 0 end
  local mix = (1 - b.alpha) / (1 - C.OPACITY)
  assert(math.abs(b.tint * b.alpha - (1 - mix)) < 1e-6)
  return mix
end

local easing = { 11, 40, 81, 128, 175, 216, 245, 256 }
for _, v in ipairs(easing) do assert(math.abs(step(32) * 256 - v) < 1e-5) end
assert(math.abs(step(nil) * 256 - 245) < 1e-5)
assert(step(32) == 1)
for i = 7, 0, -1 do assert(math.abs(step(128) * 256 - (easing[i] or 0)) < 1e-5) end
assert(step(32, 1) < 0.08)
for _ = 1, 8 do step(32) end
C.beginFrame()
assert(step(128) == 0)
assert(step(32, 1 / 60) < 0.02)

boxes[2] = { x0 = 64, x1 = 128, y0 = 0, y1 = 96, z0 = 16, z1 = 112 }
boxes[3] = { x0 = 128, x1 = 192, y0 = 0, y1 = 96, z0 = 16, z1 = 112 }
for _ = 1, 8 do step(64) end
for _ = 1, 6 do
  step(160)
  assert(C.count == 2 and not boxes[3].fade, "a queued blocker must not fade offscreen")
end
step(160)
step(160)
assert(C.count == 1 and C.out[1].alpha > 0.94)

for scale = 1, 8 do
  local width, pitch, phase = D.cutStyle(scale, 0)
  assert(width == math.max(1, math.min(3, math.floor(scale * 0.5 + 0.5))) + 1)
  assert(pitch >= 4 * width and phase == 0)
  local _, _, nextPhase = D.cutStyle(scale, 0.25)
  local _, _, wrapped = D.cutStyle(scale, 2)
  assert(nextPhase == 0.125 and wrapped == 0)
end
print("PASS eased cutaway, absent player, return to map, dash thickness and motion")
