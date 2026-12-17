local V = ...
local Ball = V.require("FieldBall")
local Mat4 = V.require("Mat4")
local Voxel3D = V.require("Voxel3D")
local Balls = {}
local mat = Mat4.identity()
local field, small, panel, canvas
local x, z, count, monitor

function Balls.field(wx, wy, wz)
  local gid = V.gen3("Snapshot").rse() and 59 or 92
  local image = require("src.core.game3.ow_sprites").getDraw(gid).image
  if not field then
    local w, h = image:getDimensions()
    field = Ball.sampled(5, 16, 8.5/w, 8.5/h, 13.5/h, 9.5/h)
  end
  Voxel3D.draw(field, image, Mat4.translateInPlace(mat, wx, wy, wz), 0, Ball.outline(field))
end

local function screen(width)
  local indices = {}
  Voxel3D.pushQuad(indices, 0)
  return Voxel3D.newMesh({
    { 32, 0, 0, 0, 0.5, 1 }, { 32+width, 0, 0, width/32, 0.5, 1 },
    { 32+width, 16, 0, width/32, 0, 1 }, { 32, 16, 0, 0, 0, 1 },
  }, indices)
end

local function draw(stats)
  if monitor then
    Voxel3D.draw(panel, canvas, Mat4.translateInPlace(mat, x, 8, z+0.5), 0)
    stats.drawCalls, stats.vertices = stats.drawCalls+1, stats.vertices+4
  end
  for i = 0, count-1 do
    local m = Mat4.translateInPlace(mat, x+13+i%2*6, 14, z+7+math.floor(i/2)*5.5)
    Voxel3D.draw(small, canvas, m, 0, Ball.outline(small))
  end
  stats.drawCalls, stats.vertices = stats.drawCalls+count*2, stats.vertices+count*(672+144)
end

-- src/field_effect.c:891
function Balls.prepare(heal, snap)
  local cx, cy = V.gen3("RoomFixtures").machine(snap)
  if not cx then return end
  x, z = cx*16, (cy+1)*16
  local fx = heal._fx
  monitor, count = fx.monitorVisible, fx.state < 5 and fx.placed or 0
  local G = love.graphics
  if not canvas then
    canvas = G.newCanvas(32, 32, { dpiscale = 1 })
    canvas:setFilter("nearest", "nearest")
    panel = screen(V.gen3("Snapshot").rse() and 24 or 32)
    small = Ball.sampled(2.55, 12, 3.5/32, 19.5/32, 20.5/32, 17.5/32)
  end
  V.require("StackGuard").fenced(function()
    G.setCanvas(canvas)
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.clear(0, 0, 0, 0)
    G.translate(-fx.monitorX, -fx.monitorY)
    heal.drawMonitor()
    if count > 0 then
      G.origin()
      G.translate(-fx.balls[1].x, 16-fx.balls[1].y)
      heal.drawBalls()
    end
  end)
  return draw
end

return Balls
