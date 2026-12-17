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

local E3ds = { LEAN = 0.75 }
function E3ds.rse() return false end
local V = {}
local libs = {
  Voxel3D = { FORMAT = {}, eye = { 200, 160, 140 }, pushQuad = function() end },
  VoxelState = { angle = 0.61 },
}
function V.require(name)
  libs[name] = libs[name] or {}
  return libs[name]
end
function V.gen3() return E3ds end
local Actors = assert(loadfile(ROOT .. "/gen3/Actors.lua"))(V)

local mesh = { setVertexMap = function() end, setDrawRange = function() end }
function mesh.setVertices(_, v, _, n) mesh.v, mesh.n = v, n end
local tx, ty = 0, 0
_G.love = { graphics = {
  newCanvas = function() return { setFilter = function() end } end,
  newMesh = function() return mesh end,
  push = function() end, pop = function() tx, ty = 0, 0 end,
  translate = function(x, y) tx, ty = tx + x, ty + y end,
  setCanvas = function() end, clear = function() end, origin = function() end, setShader = function() end,
} }

local Tilt = {}
package.loaded["src.render.Tilt"] = Tilt
local bob, drawn = 0, {}
local Player = { px = 96, py = 96, surfing = true, spriteYOffset = 0, facing = "down", elevation = 1 }
package.loaded["src.core.game3.player"] = Player
package.loaded["src.core.game3.objects"] = {}
package.loaded["src.core.game3.collision"] = {}
package.loaded["src.core.game3.field_effects"] = {
  surfBlobWorldPos = function() return Player.px - 8, Player.py - 8 + bob end,
  surfBlobY2 = function() return bob end,
  drawSurfBlob = function(x, y) drawn[#drawn + 1] = { x + tx, y + ty } end,
}
package.loaded["src.core.game3.field_view"] = { draw = function()
  Tilt.groundPoint(Player.px + 8, Player.py + 16 + (Player.spriteYOffset or 0))
end }

local push = 0
local function capture()
  drawn = {}
  Actors.capture({}, 240, 160, 0, 0)
  Actors.place(function(_, _, _, halfW) return halfW and push or 0, halfW and push or 0 end)
  Actors.build()
  local list, n = Actors.records()
  local surf, player
  for i = 1, n do
    if list[i].kind == "surf" then surf = list[i] end
    if list[i].kind == "player" then player = list[i] end
  end
  return surf, player, n
end

local function verts(r)
  local out = {}
  for q = r.q0, r.q0 + r.qn - 1 do
    for c = 1, 4 do out[#out + 1] = mesh.v[q * 4 + c] end
  end
  return out
end

local TH = Actors.ROWS * Actors.SLOT_H
local function rowZ(r, row)
  for _, p in ipairs(verts(r)) do
    if math.abs(p[5] - row / TH) < 1e-9 then return p[3], p[2] end
  end
  return nil
end

local surf, player, n = capture()
check(#drawn == 1, "the surf blob is drawn into the capture sheet once (" .. #drawn .. ")")
check(n == 2 and surf ~= nil and player ~= nil, "the capture holds a surf record and the player")
check(drawn[1] and drawn[1][1] == Actors.FOOT_X - 16 and drawn[1][2] == Actors.FOOT_Y - 32,
  "the blob sits centred on its slot's foot point")
check(surf and surf.lay == 0, "the blob lies flat on the water")
if surf then
  local ys, ok = nil, true
  for _, p in ipairs(verts(surf)) do
    ys = ys or p[2]
    if p[2] ~= ys then ok = false end
  end
  check(ok and ys and ys >= 0, "every corner of the blob decal sits at one height over the water")
  local zBottom = rowZ(surf, Actors.FOOT_Y)
  local zTop = rowZ(surf, Actors.FOOT_Y - 32)
  check(zBottom and zTop and (zBottom + zTop) / 2 == Player.py,
    "the blob's middle sits 8 px north of the rider's feet")
end
local baseZ, feetY0 = nil, nil
if player then baseZ, feetY0 = rowZ(player, Actors.FOOT_Y) end
check(feetY0 and math.abs(feetY0 - Actors.SURF_SEAT) < 1e-9, "the rider sits on the blob's back")

Player.spriteYOffset = -3
surf, player = capture()
local z3, y3 = nil, nil
if player then z3, y3 = rowZ(player, Actors.FOOT_Y) end
check(y3 and math.abs(y3 - (3 + Actors.SURF_SEAT)) < 1e-9, "a sprite bob of 3 px lifts the rider 3 px")
check(z3 and baseZ and math.abs(z3 - baseZ) < 1e-9, "a sprite bob does not slide the rider north")
Player.spriteYOffset = 0

bob = -2
surf = capture()
check(drawn[1] and drawn[1][1] == Actors.FOOT_X - 16 and drawn[1][2] == Actors.FOOT_Y - 32,
  "a bobbing blob keeps its slot place")
check(surf and surf.rise == 2, "the blob's bob becomes height")
bob = 0

push = 3
surf, player = capture()
local pushedFeet = player and rowZ(player, Actors.FOOT_Y)
local top, bottom = surf and rowZ(surf, Actors.FOOT_Y - 32), surf and rowZ(surf, Actors.FOOT_Y)
check(pushedFeet and top and bottom and pushedFeet - (top + bottom) / 2 == 8,
  "a rider pushed off a wall keeps the blob 8 px north of his feet")
push = 0

Actors.waveLift = 5
surf, player = capture()
local liftOk = surf ~= nil
if surf then
  for _, p in ipairs(verts(surf)) do
    if math.abs(p[2] - (5 + Actors.DECAL_LIFT * 16)) > 1e-9 then liftOk = false end
  end
end
check(liftOk, "over waving water the blob floats over the highest crest")
local _, liftY = rowZ(player, Actors.FOOT_Y)
check(liftY and math.abs(liftY - (5 + Actors.SURF_SEAT)) < 1e-9, "the rider stays seated on the lifted blob")
Actors.waveLift = 0

Player.flyRide = true
surf, player = capture()
check(player and player.lay == false, "the rider's card hides while he rides the Fly bird")
Player.flyRide = nil

Player.surfing = false
package.loaded["src.core.game3.field_effects"].surfBlobWorldPos = function() return nil end
surf, player, n = capture()
check(surf == nil and n == 1 and #drawn == 0, "no blob when not surfing")
local _, y0 = rowZ(player, Actors.FOOT_Y)
check(y0 == 0, "a walker stands on the ground")

print(("gen3 actors surf: %s"):format(failed == 0 and "PASS" or ("FAIL " .. failed)))
os.exit(failed == 0 and 0 or 1)
