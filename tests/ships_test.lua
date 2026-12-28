local root = arg[0]:match("^(.*)/tests/") or "."
local V = {}
local function load(name)
  return assert(loadfile(root .. "/" .. name .. ".lua"))(V)
end
local libs = {}
function V.require(name)
  return libs[name] or {}
end
function V.gen3()
  return {
    rse = function()
      return false
    end,
    capture = function() end,
    draw = function() end,
    invalidate = function() end,
  }
end
local function noop() end
local function texture()
  return 128, 576
end
local spr = { image = { getDimensions = texture }, drawOffX = 32, drawOffY = 16 }
local cards = 0
local function card()
  cards = cards + 1
end
local ow = {
  getDraw = function()
    return spr
  end,
  draw = card,
  pose = function()
    return 0, false
  end,
}
package.loaded["src.core.game3.ow_sprites"] = ow
package.loaded["src.core.game3.player"] = {}
package.loaded["src.core.game3.objects"] = {}
package.loaded["src.core.game3.collision"] = {}
package.loaded["src.render.Tilt"] = {}
local field = {
  draw = function()
    ow.draw(151, 480, 256, 0, 0, "down")
  end,
}
package.loaded["src.core.game3.field_view"] = field
_G.love = {
  graphics = {
    newCanvas = function()
      return { setFilter = noop }
    end,
    push = noop,
    pop = noop,
    clear = noop,
    origin = noop,
    setCanvas = noop,
    setShader = noop,
  },
}
local actors = load("gen3/Actors")
actors.capture({}, 240, 160, 0, 0)
assert(cards == 0, "128px Anne drawn into a 96px actor slot")
assert(ow.draw == card)
package.loaded["src.core.game3.map"] = { current = "FR_CINNABAR_ISLAND" }
local center
libs.Ships = { place = function(boats)
  center = boats[1].x
end }
for _, cell in ipairs({ 23, 25, 30 }) do
  field.draw = function()
    ow.draw(108, cell * 16, 128, 0, 0, "left")
  end
  actors.capture({}, 240, 160, 0, 0)
  actors.place()
  assert(center == math.max(25, cell) * 16 + 8 + spr.drawOffX)
end
field.draw = function()
  error("abort capture")
end
assert(not pcall(actors.capture, {}, 240, 160, 0, 0) and ow.draw == card)

local ports = load("lib/ShipPorts")
local port = ports.VERMILION_DOCK
local map = {
  id = "VERMILION_DOCK",
  blockAt = function()
    return 4
  end,
}
assert(ports.offset(port, map) == 0)
map.blockAt = function()
  return 1
end
assert(ports.offset(port, map) == nil)
assert(ports.offset(port, map, { off = 64 }) == -64)
assert(ports.offset(port, map, { gone = true }) == nil)

libs.ShipPorts = ports
libs.Mat4 = load("lib/Mat4")
libs.Occlusion = load("lib/Occlusion")
local view = load("lib/Voxel3D")
libs.Voxel3D = view
local meshes = {}
view.newMesh = function(vertices)
  return vertices
end
local scale
view.draw = function(mesh, _, transform)
  scale = transform[6]
  meshes[#meshes + 1] = mesh
end
local ships = load("lib/Ships")
ships.port({ map = map }, spr.image)
assert(#meshes == 0, "departed ship emitted geometry")
for _, kind in ipairs({ "liner", "launch", "tidal", "ferry", "anne", "aqua" }) do
  meshes = {}
  local fleet = { { kind = kind, x = 0, y = 0, z = 0, dx = 1, dz = 0, texture = spr.image } }
  ships.place(fleet)
  ships.actors(fleet)
  assert(#meshes == 2, kind)
  local lo, hi, beam, height = 0, 0, 0, 0
  for _, v in ipairs(meshes[1]) do
    lo, hi = math.min(lo, v[1]), math.max(hi, v[1])
    beam, height = math.max(beam, math.abs(v[3])), math.max(height, v[2])
    assert(v[4] > 0 and v[4] < 1 and v[5] > 0 and v[5] < 1)
  end
  assert(hi == -lo and height >= 5 and beam >= 9)
  if kind == "liner" then
    assert(hi - lo == 128)
  end
  for _, v in ipairs(meshes[1]) do
    if v[1] == lo then
      assert(math.abs(v[3]) < beam * 0.8, "square bow")
    end
  end
  local p = { wx = 0, wz = fleet[1].center + 8, gy = 0, gz = 0 }
  ships.place(fleet, p)
  assert(p.gy > 0)
  view.eye = { 0, 100, 100 }
  meshes = {}
  ships.actors(fleet, p)
  assert(#meshes == 1 and scale == 1, "cabin left in sightline: " .. kind)
  p.wz, p.gy = fleet[1].center + 8 - beam - 1, 0
  view.eye = { 0, 12, 100 }
  meshes = {}
  ships.actors(fleet, p)
  assert(#meshes == 1 and scale < 1, "hull blocks player: " .. kind)
  view.eye = { 0, 12, -100 }
  meshes = {}
  ships.actors(fleet, p)
  assert(#meshes == 2 and scale == 1, "cut persists behind camera: " .. kind)
end
print("PASS ship capture, departure, hulls and cabin cutouts")
