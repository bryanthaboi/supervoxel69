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

local fronts, cells, decks, deckSnap = {}, {}, {}, "unset"
local Models = { SUNK = 4 / 16 }
function Models.frontAt(_, x, y, x0, x1)
  local f = fronts[y * 256 + x]
  if f and f[1] < x1 and f[2] > x0 then return f[3] end
  return nil
end
function Models.cellAt(_, x, y) return cells[y * 256 + x] == true end
function Models.deckAt(_, fx, fz, _, snap)
  deckSnap = snap
  return decks[math.floor(fz) * 256 + math.floor(fx)]
end

local parts, tufts, tier = {}, {}, "full"
local Trees = { GRASS = 5 }
function Trees.table()
  return { part = function(m) return parts[m] or -1 end, tuft = function(m) return tufts[m] end,
    ground = function(m) return m end }
end
function Trees.tierOf() return tier end

local E3ds = { LEAN = 0.75 }
for _, name in ipairs({ "capture", "draw", "invalidate" }) do E3ds[name] = function() end end
function E3ds.cell(P, x, y) return P.slope(x, y) and { 0, 1 } or { 0, 0 } end
function E3ds.isSlope(g) return g ~= nil and g[1] ~= g[2] end
function E3ds.liftAt(P, fx, fz, base) return base + P.lift(fx, fz) end

local V = {}
local libs = {}
function V.require(name) libs[name] = libs[name] or {} return libs[name] end
function E3ds.rse() return false end
function V.gen3(name)
  if name == "Models" then return Models end
  if name == "Trees" then return Trees end
  return E3ds
end
local chunk = loadfile(ROOT .. "/gen3/Actors.lua")
check(chunk ~= nil, "gen3/Actors.lua loads")
if not chunk then os.exit(1) end
local Actors = chunk(V)

check(type(Actors.modelPush) == "function", "Actors.modelPush exists")
check(type(Actors.grassLay) == "function", "Actors.grassLay exists")
if failed > 0 then os.exit(1) end

local snap = { key = "k", models = "blob", R = 0, w = 16, mids = {} }
local near = 1e-9

fronts[10 * 256 + 5] = { 4.8, 6.2, 11.0 }
check(math.abs(Actors.modelPush(snap, 5.5, 10.5, 0.5) - (0.5 + 1 / 16)) < near,
  "a model face half a tile ahead pushes the card a pixel past it")

fronts[10 * 256 + 5] = { 4.8, 6.2, 12.0 }
check(Actors.modelPush(snap, 5.5, 10.5, 0.5) == 0, "a face past the walker's own cell does not push")
cells[10 * 256 + 5] = true
check(math.abs(Actors.modelPush(snap, 5.5, 10.5, 0.5) - 1 / 16) < near, "inside a model cell without a face the card clears by a pixel")

fronts[10 * 256 + 5] = { 4.8, 6.2, 10.0 }
cells[10 * 256 + 5] = nil
check(Actors.modelPush(snap, 5.5, 10.5, 0.5) == 0, "a face behind the walker does not push")

fronts[10 * 256 + 5] = { 4.8, 6.2, 11.0 }
check(Actors.modelPush({ key = "k", models = nil }, 5.5, 10.5, 0.5) == 0, "no push where no model is drawn")

decks[3 * 256 + 2] = 2.5
local d = Actors.deck({ snap = snap }, nil, 2.5, 3.5, 4)
check(d == 2.5 and deckSnap == snap, "deck asks Models.deckAt with the map's snapshot")

local pool = { key = "k", indoor = true, W = 4, H = 4, R = 1, w = 6, mids = {}, water = { [0x2c4] = true } }
pool.mids[(2 + 1) * 6 + 1 + 1] = 0x2c4
pool.mids[(2 + 1) * 6 + 2 + 1] = 0x281
check(Actors.deck({ snap = pool }, nil, 1.5, 2.5, 0) == -4 / 16, "a swimmer in a room's pool stands on the sunken water")
check(Actors.deck({ snap = pool }, nil, 2.5, 2.5, 0) == nil, "a walker on the room's floor stays at floor level")

snap.mids[1 * 16 + 1], snap.mids[1 * 16 + 2], snap.mids[1 * 16 + 3] = 0x15, 0x0d, 0x01
parts[0x15], tufts[0x0d] = 5, 1
check(Actors.grassLay(snap, 1, 1) == false, "long grass standing in 3D drops its rustle")
check(Actors.grassLay(snap, 2, 1) == Actors.TUFT_HEIGHT, "tall grass with a tuft lays its rustle on the tuft")
check(Actors.grassLay(snap, 3, 1) == 0, "other grass lays its rustle flat")
tier = "stack"
check(Actors.grassLay(snap, 1, 1) == 0, "long grass without 3D tufts keeps its rustle")

local flat = { slope = function() return false end, lift = function() return 0 end }
check(Actors.cardPush(flat, 5.5, 10.5, 0.5, 2, 0) == 0, "flat ground does not push the card")
local wall = { slope = function() return true end, lift = function(_, fz) return fz < 10 and 3 or 0 end }
local push = Actors.cardPush(wall, 5.5, 10.5, 0.5, 2, 0)
check(push > 0.1, "a rise behind the feet pushes the card towards the camera")
local stairs = { slope = function() return true end, lift = function(_, fz) return 10.5 - fz end }
check(Actors.cardPush(stairs, 5.5, 10.5, 0.5, 2, 0) < 1 / 16, "stairs at one pixel per pixel push the card under a pixel")
local far = { slope = function() return true end, lift = function(_, fz) return fz < 8 and 12 or 0 end }
check(Actors.cardPush(far, 5.5, 10.5, 0.5, 2, 0) == 0, "a person's card does not reach a rise three tiles back")
check(Actors.cardPush(far, 5.5, 10.5, 2, 4, 0) > 0.1, "a 64x64 card reaches the same rise and is pushed")

local function image(w, h, solidRows)
  return { getPixel = function(_, _, y) return 0, 0, 0, y < solidRows and 1 or 0 end }, w, h
end
check(Actors.footPad(image(16, 32, 30)) == 2, "empty rows under the feet are the foot pad")
check(Actors.footPad(image(16, 32, 32)) == 0, "a sprite drawn to its last row has no foot pad")
local sheets = {
  [1] = { width = 16, height = 32, imageData = (image(16, 32, 31)) },
  [2] = { width = 64, height = 64, imageData = (image(64, 64, 64)) },
  [3] = { width = 96, height = 40 },
}
package.loaded["src.core.game3.ow_sprites"] = { peekDraw = function(gid) return sheets[gid] end }
local w1, h1 = Actors.spriteSize(1)
local w2, h2 = Actors.spriteSize(2)
local w3, h3 = Actors.spriteSize(3)
check(w1 == 16 and h1 == 31, "a person's card is 16 wide and its visible rows tall")
check(w2 == 64 and h2 == 64, "a 64x64 overworld sprite keeps its full size")
check(w3 == 96 and h3 == 40, "the ship's card is 96x40")
check(Actors.spriteSize(nil) == nil and Actors.spriteSize(9) == nil, "unknown sprites fall back to the default card")
check(Actors.SLOT_W >= 96 and Actors.FOOT_Y >= 64, "the widest and tallest overworld sprites fit a slot")

libs.Voxel3D.pushQuad = function() end
libs.Voxel3D.eye = { 200, 160, 140 }
libs.VoxelState.angle = 0.61
local mesh = { setVertexMap = function() end, setDrawRange = function() end }
function mesh.setVertices(_, v, first, n) mesh.v, mesh.n = v, n end
_G.love = { graphics = {
  newCanvas = function() return { setFilter = function() end } end,
  newMesh = function() return mesh end,
  push = function() end, pop = function() end, setCanvas = function() end, clear = function() end,
  origin = function() end, setShader = function() end,
} }
local Tilt = {}
package.loaded["src.render.Tilt"] = Tilt
package.loaded["src.core.game3.field_view"] = { draw = function() Tilt.groundPoint(200, 200) end }
local stubPlayer, stubObjects = {}, {}
package.loaded["src.core.game3.player"] = stubPlayer
package.loaded["src.core.game3.objects"] = stubObjects
package.loaded["src.core.game3.collision"] = {}
Actors.capture({}, 240, 160, 0, 0)
local list = Actors.records()
list[1].gy, list[1].gz = 24, 24
Actors.build()
local v, n = mesh.v, mesh.n
local function collinear(k)
  local p, q = v[k], v[n - 4 + (k == 1 and 4 or 3)]
  for i = 0, n / 4 - 1 do
    for _, c in ipairs(k == 1 and { 1, 4 } or { 2, 3 }) do
      local r = v[i * 4 + c]
      local cross = (q[1] - p[1]) * (r[2] - p[2]) - (q[2] - p[2]) * (r[1] - p[1])
      if math.abs(cross) > 1e-6 or math.abs(r[3] - p[3]) > 1e-9 then return false end
    end
  end
  return true
end
check(collinear(1) and collinear(2), "a standing card's edges stay straight lines on one base plane")
check(n / 4 >= 16, "a standing card is cut fine enough that its strips do not zigzag")
local feet
for i = 1, n do if math.abs(v[i][5] - Actors.FOOT_Y / (Actors.ROWS * Actors.SLOT_H)) < 1e-9 then feet = v[i] end end
check(feet ~= nil and math.abs(feet[2] - 24) < 1e-9, "the card's feet row sits on its base height")
list[1].kind = "player"
local ghostColor, ghostAlpha, ghostRange
libs.Voxel3D.beginGhost = function(c, a) ghostColor, ghostAlpha = c, a end
libs.Voxel3D.endGhost = function() end
libs.Voxel3D.draw = function() end
mesh.setDrawRange = function(_, first, n) ghostRange = ghostRange or { first, n } end
Actors.drawGhost(0)
check(ghostColor and math.abs(ghostColor[1] - 0xF0 / 255) < 1e-9 and math.abs(ghostAlpha - 0xA0 / 255) < 1e-9,
  "the player's x-ray through models is his pale silhouette")
check(ghostRange and ghostRange[2] == n / 4 * 6, "the x-ray draws the player's whole card")

if jit then jit.off() end
local realRequire = require
local requires = 0
package.loaded["svp.probe"] = {}
_G.require = function(name)
  requires = requires + 1
  return realRequire(name)
end
for _ = 1, 100 do Actors.module("svp.probe") end
_G.require = realRequire
check(requires == 1, "a hundred module lookups require once (" .. requires .. ")")

local npcs = {}
for k = 1, 12 do npcs[k] = { px = 32 * k, py = 64, graphicsId = 1 } end
stubPlayer.px, stubPlayer.py = 96, 96
stubObjects.forDraw = function() return npcs end
package.loaded["src.core.game3.field_view"].draw = function()
  Tilt.groundPoint(96 + 8, 96 + 16)
  for k = 1, #npcs do Tilt.groundPoint(npcs[k].px + 8, npcs[k].py + 16) end
end
local layout = { width = 8, height = 8, cells = {} }
local liveMaps = { data = { maps = { M = { midLayout = layout } } } }
Actors.capture(liveMaps, 240, 160, 0, 0)
local recs, nrec = Actors.records()
local kinds = 0
for i = 1, nrec do if recs[i].kind then kinds = kinds + 1 end end
check(nrec == 13 and kinds == 13 and recs[1].kind == "player", "the player and twelve people are matched to their cards")

collectgarbage("collect")
collectgarbage("stop")
local k0 = collectgarbage("count")
for _ = 1, 100 do Actors.capture(liveMaps, 240, 160, 0, 0) end
local spent = collectgarbage("count") - k0
collectgarbage("restart")
check(spent < 4, string.format("a hundred captures with thirteen actors allocate under 4 KB (%.1f KB)", spent))

E3ds.cut = function() return nil end
local deckJob = { snap = { key = "k", mapId = "M" } }
local P = { w = 8, h = 8, under = {} }
Actors.deck(deckJob, P, 2.5, 2.5, 3)
collectgarbage("collect")
collectgarbage("stop")
k0 = collectgarbage("count")
for _ = 1, 100 do Actors.deck(deckJob, P, 2.5, 2.5, 3) end
spent = collectgarbage("count") - k0
collectgarbage("restart")
check(spent < 2, string.format("a hundred deck lookups on a map with a layout allocate under 2 KB (%.1f KB)", spent))

npcs[1].graphicsId = 92
Actors.capture(liveMaps, 240, 160, 0, 0)
check(recs[2].kind == "ball" and recs[3].kind == "npc", "only the item ball changes shape")
for _, c in ipairs({
  { "02b6d52993efccf9a2f12fba5aab1a8b", 8, 4, 6, 10 },
  { "2360b3e26643d16590ca37780f1884c4", 10, 4, 8, 9 },
  { "e4da0476e46ab528f157125657430dd4", 7, 3, 6, 5.5 },
  { "a054ffb84f534532f534533901a437f5", 4, 3, 8, 6 },
  { "a054ffb84f534532f534533901a437f5", 5, 3, 8, 6 },
  { "field", 8, 4, 16, 16 },
}) do
  Actors.place(function() return 16, 16 end, function() return { modelKey = c[1] }, c[2], c[3] end)
  check(recs[2].lay == false and recs[2].gy == c[4] and recs[2].gz == c[5], "ball rests on " .. c[1])
end

local cutAt = {}
E3ds.THIN_DECK = 1
E3ds.cut = function(_, x, z) return cutAt[z * 256 + x] end
E3ds.cell = function(_, x, z) return { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, (x == 2 and z == 2) and 32 or 0 } end
E3ds.sample = function() return 0 end
cutAt[2 * 256 + 2] = { sides = 1, ground = 0, foot = 0 }
for y = 0, 7 do for x = 0, 7 do layout.cells[y * 8 + x + 1] = { elev = (x == 2 and y < 3) and 15 or 3 } end end
check(Actors.deck(deckJob, P, 2.5, 2.5, 3) == -2, "a walker under a thin deck reads the layout's elevations through the deck")

if failed > 0 then
  print(failed .. " failed")
  os.exit(1)
end
print("all passed")
