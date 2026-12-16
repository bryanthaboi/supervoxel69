local V = ...
local Mat4 = V.require("Mat4")
local Voxel3D = V.require("Voxel3D")
local Models = V.gen3("Models")
local Door = {}
local model = Mat4.identity()
local panels = {}
local canvas, mesh

local function panel(w, h)
  local indices = {}
  Voxel3D.pushQuad(indices, 0)
  return Voxel3D.newMesh({
    { 0, 0, 0, 0, h/32, 1 }, { w, 0, 0, w/32, h/32, 1 },
    { w, h, 0, w/32, 0, 1 }, { 0, h, 0, 0, 0, 1 },
  }, indices)
end

local function draw(stats)
  Voxel3D.draw(mesh, canvas, model, 0)
  stats.drawCalls, stats.vertices = stats.drawCalls + 1, stats.vertices + 4
end

-- src/field_door.c:323
function Door.prepare(doors, anim, snap, placeAt, player)
  if not anim.tile then return end
  local w = anim.size == "2x2" and 32 or 16
  local h = anim.size == "1x1" and 16 or 24
  local x, y = anim.x, anim.y
  local lift, shift = placeAt(x*16+8, y*16+8)
  local front = Models.frontAt(snap.key, x, y, x, x+w/16, 0.5, snap)
  local z = (front or y+1)*16 + shift
  Mat4.translateInPlace(model, x*16, lift, z + 0.25)
  if player and player.wx >= x*16 and player.wx < x*16+w then
    local feet = player.wz - 8
    local push = z + 1 - (feet + player.gz)
    if feet >= y*16 and feet < (y+1)*16 and push > 0 then
      player.gy, player.gz = player.gy + push, player.gz + push
    end
  end
  local G = love.graphics
  if not canvas then
    canvas = G.newCanvas(32, 32, { dpiscale = 1 })
    canvas:setFilter("nearest", "nearest")
  end
  if not panels[anim.size] then panels[anim.size] = panel(w, h) end
  mesh = panels[anim.size]
  G.push("all")
  G.setCanvas(canvas)
  G.origin()
  G.setScissor()
  G.setShader()
  G.setBlendMode("alpha")
  G.clear(0, 0, 0, 0)
  local ok, err = pcall(doors.draw, x*16, (y+1)*16-h, w, h)
  G.pop()
  if not ok then error(err, 0) end
  return draw
end

return Door
