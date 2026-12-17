local root = arg[0]:match("^(.*)/tests/") or "."
local function noop() end
local function canvas() return { setFilter = noop } end
local calls, mode, depth, write = {}
local g = setmetatable({
  newCanvas = canvas,
  newShader = function() return { send = noop } end,
  newMesh = function(_, vertices)
    return {
      vertices = vertices,
      setVertexMap = function(self, indices) self.indices = indices end,
      setTexture = function(self, texture) self.texture = texture end,
    }
  end,
  setMeshCullMode = function(m) mode = m end,
  setDepthMode = function(m, w) depth, write = m, w end,
  draw = function(mesh)
    assert(depth == "lequal" and write)
    calls[#calls + 1] = { mesh = mesh, mode = mode }
  end,
}, { __index = function() return noop end })
love = { graphics = g }
local libs = {
  Mat4 = dofile(root .. "/lib/Mat4.lua"),
  StackGuard = dofile(root .. "/lib/StackGuard.lua"),
  VoxelState = { angle = 0.6, FOCAL = 1 },
  PixelCanvas = { new = function() return true, canvas() end },
  Water = { enabled = noop }, GlassMask = { blank = noop }, Sky = {}, DayNight = {},
}
local V = { require = function(name) return assert(libs[name]) end }
local view = assert(loadfile(root .. "/lib/Voxel3D.lua"))(V)
libs.Voxel3D = view
assert(view.beginScene(64, 48, 0, 0, 64, 48))
local function check(r, u, v)
  assert(#calls == 2 and calls[1].mode == "none" and calls[2].mode == "front" and mode == "none")
  local body, hull = calls[1].mesh, calls[2].mesh
  assert(body.texture and hull.texture == body.texture and body ~= hull)
  local steps = r > 3 and 16 or 12
  local outer = r + (r > 3 and 0.85 or 0.45)
  if V.generation == 3 then
    assert(#hull.vertices == steps * 12 and #hull.indices == steps * 11 * 6)
  else
    local columns = r > 3 and 10 or 6
    assert(#hull.vertices == columns * 4 and #hull.indices == columns * 6)
    assert(#body.indices + #hull.indices <= (r > 3 and 1200 or 800))
    local y, z = math.cos(math.rad(35)), math.sin(math.rad(35))
    local function height(p) return z * (p[2] - r) - y * p[3] end
    for i = 0, columns - 1 do
      local a, b, c, d = unpack(hull.vertices, 4*i+1, 4*i+4)
      assert(math.abs(a[1] - outer * (2*i/columns - 1)) < 1e-6)
      assert(math.abs(c[1] - a[1] - 2*outer/columns) < 1e-6)
      assert(height(a) < 0 and height(b) > 0 and height(b) == height(c) and height(a) == height(d))
    end
    for _, p in ipairs(body.vertices) do
      local column = math.max(0, math.ceil(math.abs(p[1]) * columns / (2*r) - 1e-6) - 1)
      local rim = hull.vertices[(columns/2 + column)*4 + 2]
      assert(height(rim) >= math.abs(height(p)) * outer / r - 1e-6)
    end
  end
  local base = math.huge
  for _, p in ipairs(hull.vertices) do
    base = math.min(base, p[2])
    if V.generation == 3 then
      local d = math.sqrt(p[1]^2 + (p[2]-r)^2 + p[3]^2)
      assert(p[2] == 0.1 or math.abs(d - outer) < 1e-5)
    end
    assert(p[4] == u and p[5] == v and p[6] == (r > 3 and 1 or 0.2))
  end
  if V.generation == 3 then assert(base == 0.1) else assert(base >= 0.1) end
  for _, i in ipairs(hull.indices) do assert(hull.vertices[i]) end
  calls = {}
end
for gen = 1, 3 do
  V.generation = gen
  local ball = assert(loadfile(root .. "/lib/FieldBall.lua"))(V)
  libs.FieldBall = ball
  if gen < 3 then
    for _, mesh in ipairs({ ball.field(), ball.small() }) do
      assert(ball.outline and ball.outline(mesh), "missing ball outline")
      view.draw(mesh, {}, libs.Mat4.identity(), 0, ball.outline(mesh))
      if mesh == ball.field() then check(5.75, 7.5/16, 2.5/16)
      elseif gen == 1 then check(2.45, 4.5/16, 9.5/24)
      else check(2.65, 4.5/16, 8.5/24) end
    end
  else
    package.loaded["src.core.game3.ow_sprites"] = {
      getDraw = function() return { image = { getDimensions = function() return 16, 16 end } } end,
    }
    function V.gen3(name)
      if name == "Snapshot" then return { rse = noop } end
      return { machine = function() return 1, 1 end }
    end
    local balls = assert(loadfile(root .. "/gen3/Balls.lua"))(V)
    balls.field(1, 2, 3)
    check(5, 8.5/16, 9.5/16)
    local fx = { state = 0, placed = 1, monitorX = 0, monitorY = 0, balls = { { x = 0, y = 0 } } }
    balls.prepare({ _fx = fx, drawMonitor = noop, drawBalls = noop }, {})({ drawCalls = 0, vertices = 0 })
    check(2.55, 3.5/32, 17.5/32)
  end
end
view.endScene()
print("PASS ball outlines")
