local root = arg[0]:match("^(.*)/tests/") or "."
local C = assert(loadfile(root .. "/lib/Occlusion.lua"))()
local eye = { 32, 100, 128 }
local tower = { x0 = 0, x1 = 64, y0 = 0, y1 = 96, z0 = 16, z1 = 112 }
tower.baseZ, tower.frontZ = 18, 108
local beside = { x0 = 64, x1 = 128, y0 = 0, y1 = 96, z0 = 16, z1 = 112 }
local boxes = { tower, beside }

local function tick(x, z)
  eye[1] = x
  C.count = 0
  C.visit(boxes, 0, 0, 0, eye, x, 0, z, false, 1 / 60)
  return C.out[1]
end

local a = 1
for _ = 1, 15 do
  local b = tick(32, 0)
  assert(C.count == 1 and b.alpha < a and b.alpha > 0)
  a = b.alpha
end
assert(math.abs(a - C.OPACITY) < 1e-6 and C.out[1].tint < 1e-6)
assert(C.out[1].back == 18 and C.out[1].front == 108 and C.out[1].left == 0 and C.out[1].right == 64)
assert(C.intersects(2, 40, 12, 50) and not C.intersects(72, 40, 82, 50))
for i = 1, 20 do
  tick(57 + i % 2, 0)
  assert(tower.fade == 1 and not beside.fade)
end
tick(65, 0)
assert(C.count == 2 and tower.fade == 1 and beside.fade < 1)
for _ = 1, 18 do tick(96, 0) end
assert(not tower.fade and beside.fade == 1)
for _ = 1, 18 do
  local b = tick(96, 120)
  if C.count > 0 then assert(b.alpha >= a) a = b.alpha end
end
assert(C.count == 0)
eye[3] = 0
tick(32, 0)
assert(C.count == 0)
eye[3] = -100
tick(32, 128)
assert(C.count == 1)
print("PASS occluder bounds, black fade, seam, release, overhead and reverse cameras")
