local V = ...
local Voxel3D = V.require("Voxel3D")
local Mat4 = V.require("Mat4")
local FieldBall = V.require("FieldBall")
local HealMachine = {}
local model = Mat4.identity()
local count, hall, x0, z0
local texture, mesh, mapId, anchorX, anchorY

local function matches(map, tiles, x, z)
  for j, row in ipairs(tiles) do
    for i, tile in ipairs(row) do
      if map:tileAt(x + i - 1, z + j - 1) ~= tile then return false end
    end
  end
  return true
end

function HealMachine.locate(map)
  local list = V.data("voxel_heights").buildings[map.tileset.id]
  for _, t in ipairs(list or {}) do
    if t.id == "gen2_center_healer" or t.id == "gen2_lab_healer" or t.id == "gen2_hall_healer" then
      for z = 0, map.height * 4 - #t.tiles do
        for x = 0, map.width * 4 - #t.tiles[1] do
          if matches(map, t.tiles, x, z) then return x * 8, z * 8 end
        end
      end
    end
  end
end

local function display()
  local red = V.generation == 1
  local indices = {}
  Voxel3D.pushQuad(indices, 0)
  if red then
    return Voxel3D.newMesh({
      { 12, 17, 16.1, 4/16, 8/24, 1 }, { 20, 17, 16.1, 12/16, 8/24, 1 },
      { 20, 25, 16.1, 12/16, 0, 1 }, { 12, 25, 16.1, 4/16, 0, 1 },
    }, indices)
  end
  return Voxel3D.newMesh({
    { 8, 11, 8.1, 0, 9 / 24, 1 }, { 24, 11, 8.1, 1, 9 / 24, 1 },
    { 24, 20, 8.1, 1, 0, 1 }, { 8, 20, 8.1, 0, 0, 1 },
  }, indices)
end

local function draw()
  if not hall then
    Voxel3D.draw(mesh, texture, Mat4.translateInPlace(model, x0, 0, z0), 0)
  end
  for i = 1, count do
    local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
    local x, y, z
    if V.generation == 1 then
      x, y, z = 12 + column * 8, 10, 19 + row * 5
    elseif hall then
      x, y, z = 32 + (column * 2 - 1) * (2.8 + row * 5.6), 11, 17 - row * 2
    else
      x, y, z = 12 + column * 8, 10, 11.5 + row * 6.5
    end
    Mat4.translateInPlace(model, x0 + x, y, z0 + z)
    local ball = FieldBall.small()
    Voxel3D.draw(ball, texture, model, 0, FieldBall.outline(ball))
  end
end

-- engine/events/heal_machine_anim.asm:136
function HealMachine.prepare(ctx)
  local ha = ctx.state.healAnim
  if not ha then return end
  local cam = ctx.state.camera
  local sx, sy
  if V.generation == 1 then
    -- engine/overworld/healing_machine.asm:68
    x0, z0 = ha.px - 32, ha.py - 48
    count, hall = ha.lit, false
    anchorX, anchorY = ha.px + 8, ha.py + 16
    sx, sy = ha.px - 24 - math.floor(cam.x), ha.py - 44 - math.floor(cam.y)
  else
    if ctx.state.map.id ~= mapId then
      x0, z0 = HealMachine.locate(ctx.state.map)
      mapId = ctx.state.map.id
    end
    if not x0 then return end
    count, hall = ha.lit, ha.hof
    local anchor = (ha.layout.machine or ha.layout.balls)[1]
    sx = math.floor(ha.px - 64 + anchor[1] - cam.x) - (hall and 0 or 2)
    sy = math.floor(ha.py - 64 + anchor[2] - cam.y) - (hall and 6 or 0)
    anchorX, anchorY = sx + (hall and 4 or 6) + cam.x, sy + (hall and 14 or 8) + cam.y
  end
  if not hall and not mesh then mesh = display() end
  local G = love.graphics
  if not texture then
    texture = G.newCanvas(16, 24, { dpiscale = 1 })
    texture:setFilter("nearest", "nearest")
  end
  G.push("all")
  G.setCanvas(texture)
  G.origin()
  G.setScissor()
  G.setShader()
  G.setBlendMode("alpha")
  G.clear(0, 0, 0, 0)
  G.translate(-sx, -sy)
  local ok, err = pcall(ctx.fx.heal)
  G.pop()
  if not ok then error(err, 0) end
  return draw
end

function HealMachine.projectOther(project)
  return function(x, y)
    if x == anchorX and y == anchorY then return end
    return project(x, y)
  end
end

return HealMachine
