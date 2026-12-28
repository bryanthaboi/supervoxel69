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
for _, name in ipairs({ "capture", "draw", "invalidate" }) do E3ds[name] = function() end end
function E3ds.rse() return false end
local gen3 = { E3ds = E3ds, Trees = { table = function() return nil end }, Snapshot = { rse = function() return false end } }
local V = {}
local libs = {
  Voxel3D = { FORMAT = {}, eye = { 200, 160, 140 }, pushQuad = function() end },
  VoxelState = { angle = 0.61 },
}
function V.require(name)
  libs[name] = libs[name] or {}
  return libs[name]
end
function V.gen3(name) return gen3[name] or E3ds end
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
local Player = { px = 96, py = 96, facing = "down", elevation = 3, spriteYOffset = 0 }
package.loaded["src.core.game3.player"] = Player
package.loaded["src.core.game3.objects"] = {}
package.loaded["src.core.game3.collision"] = {}

local drawn = {}
local function mark(tag, x, y) drawn[#drawn + 1] = { tag = tag, x = x + tx, y = y + ty } end
local ripple = { kind = "ripple", cx = 4, cy = 7 }
local track = { kind = "tracks", cx = 6, cy = 7, visible = true }
local hidden = { kind = "tracks", cx = 8, cy = 7, visible = false }
local far = { kind = "ripple", cx = 60, cy = 7 }
local leaves = { kind = "cut_grass_scatter", cx = 3, cy = 3 }
local bike = { layer = "behind", x = 2 * 16 + 8, y = 9 * 16 + 8, sheet = { fw = 16, fh = 16 } }
local npcGrass = { layer = "front", x = Player.px + 8, y = Player.py + 8, sheet = { fw = 16, fh = 16 } }
local Rse = { _list = { bike, npcGrass } }
function Rse.drawEntry(e, camX, camY) mark(e == bike and "bike" or "front", e.x - 8 - camX, e.y - 8 - camY) end
local rseOn = false
local FE = {
  _anims = { ripple, track, hidden, far, leaves },
  rse = function() return rseOn and Rse or nil end,
}
function FE.drawGroundAnim(anim, camX, camY)
  mark(anim.kind, anim.cx * 16 - camX, anim.cy * 16 - camY)
  return true
end
function FE.drawFrontAnim(anim, camX, camY)
  mark("leaves", anim.cx * 16 + 4 - camX, anim.cy * 16 + 4 - camY)
  return true
end
package.loaded["src.core.game3.field_effects"] = FE
local arrow = { _state = { visible = true, seq = { { 0, 32 } }, cx = 7, cy = 2 } }
function arrow.draw(camX, camY) mark("arrow", arrow._state.cx * 16 - camX, arrow._state.cy * 16 - camY) end
package.loaded["src.core.game3.warp_arrow"] = arrow
package.loaded["src.core.game3.field_view"] = { draw = function()
  Tilt.groundPoint(Player.px + 8 - 16, Player.py + 16 - 32)
end }

local WATER_MID = 7
local snap = { R = 0, w = 30, W = 30, H = 30, mids = {}, water = { [WATER_MID] = true } }
snap.mids[7 * 30 + 4] = WATER_MID
local function snapAt(wx, wz) return snap, math.floor(wx / 16), math.floor(wz / 16) end

local function capture()
  drawn = {}
  Actors.capture({}, 240, 160, 16, 32)
  Actors.place(function() return 0, 0 end, snapAt)
  Actors.build()
  local list, n = Actors.records()
  return list, n
end

local function verts(r)
  local out = {}
  for q = r.q0, r.q0 + r.qn - 1 do
    for c = 1, 4 do out[#out + 1] = mesh.v[q * 4 + c] end
  end
  return out
end

local TH = Actors.ROWS * Actors.SLOT_H
local function rowAt(r, row)
  for _, p in ipairs(verts(r)) do
    if math.abs(p[5] - row / TH) < 1e-9 then return p[3], p[2] end
  end
end

local function byTag(tag)
  for _, d in ipairs(drawn) do if d.tag == tag then return d end end
end

local function slotOf(d)
  return d and math.floor(d.x / Actors.SLOT_W) + math.floor(d.y / Actors.SLOT_H) * Actors.COLS + 1
end

local function onCellFoot(d)
  return d and d.x % Actors.SLOT_W == Actors.FOOT_X - 8 and d.y % Actors.SLOT_H == Actors.FOOT_Y - 16
end

local list, n = capture()
local kinds = {}
for i = 1, n do kinds[list[i].kind or "card"] = (kinds[list[i].kind or "card"] or 0) + 1 end
check(byTag("ripple") and byTag("tracks") and byTag("arrow"),
  "ripples, footprints and the warp arrow are drawn into the capture sheet")
check(onCellFoot(byTag("ripple")) and onCellFoot(byTag("tracks")) and onCellFoot(byTag("arrow")),
  "each ground effect's cell sits on its slot's foot point")
local hiddenOrFar = 0
for _, d in ipairs(drawn) do
  if d.tag == "tracks" or d.tag == "ripple" then hiddenOrFar = hiddenOrFar + 1 end
end
check(hiddenOrFar == 2, ("hidden footprints and effects outside the view are skipped (%d drawn)"):format(hiddenOrFar))
check(kinds.decal == 3 and kinds.player == 1,
  ("ground effects are their own records and the player is still paired (decal %s, player %s)")
    :format(tostring(kinds.decal), tostring(kinds.player)))

local rec = {}
for i = 1, n do
  local r = list[i]
  if r.kind == "decal" then rec[#rec + 1] = r end
end
local flat = #rec == 3
for _, r in ipairs(rec) do
  local y0 = nil
  for _, p in ipairs(verts(r)) do
    y0 = y0 or p[2]
    if math.abs(p[2] - y0) > 1e-9 then flat = false end
  end
  if r.lay ~= 0 then flat = false end
end
check(flat, "ground effects lie flat on the ground")

local rippleRec, trackRec
for i = 1, n do
  local r = list[i]
  if r.kind == "decal" and r.sx == ripple.cx * 16 + 8 and r.sz == ripple.cy * 16 + 8 then rippleRec = r end
  if r.kind == "decal" and r.sx == track.cx * 16 + 8 then trackRec = r end
end
local zSouth, ySouth = nil, nil
if rippleRec then zSouth, ySouth = rowAt(rippleRec, Actors.FOOT_Y) end
local zNorth = rippleRec and rowAt(rippleRec, Actors.FOOT_Y - 16)
check(zSouth == ripple.cy * 16 + 16 and zNorth == ripple.cy * 16, "a ripple decal covers its own cell")
check(ySouth and math.abs(ySouth - Actors.DECAL_LIFT * 16) < 1e-9, "a ripple lies on the water")
local yTrack = nil
if trackRec then yTrack = select(2, rowAt(trackRec, Actors.FOOT_Y)) end
check(yTrack and math.abs(yTrack - Actors.DECAL_LIFT * 16) < 1e-9, "footprints on dry ground sit on the ground")

local leaf = byTag("leaves")
check(leaf and leaf.x % Actors.SLOT_W == Actors.FOOT_X - 4 and leaf.y % Actors.SLOT_H == Actors.FOOT_Y - 12,
  "cut grass leaves stand on their cell's foot point")
local cards = kinds.card or 0
check(cards == 1, ("the cut grass leaves are a standing card of their own (%d)"):format(cards))

rseOn = true
list, n = capture()
local front, bikeD = byTag("front"), byTag("bike")
local playerSlot
for i = 1, n do if list[i].kind == "player" then playerSlot = i end end
check(bikeD and onCellFoot(bikeD), "a bike tire track is a ground decal on its cell")
check(front and playerSlot and slotOf(front) == playerSlot,
  "a front effect at an actor's feet draws into that actor's card, over it")
rseOn = false

FE._anims, arrow._state.visible = {}, false
list, n = capture()
check(n == 1 and list[1].kind == "player", "no effects, no extra records")

print(("gen3 field effects: %s"):format(failed == 0 and "PASS" or ("FAIL " .. failed)))
os.exit(failed == 0 and 0 or 1)
