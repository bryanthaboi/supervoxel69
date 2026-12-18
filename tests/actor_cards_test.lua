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
local function near(a, b) return a ~= nil and b ~= nil and math.abs(a - b) < 1e-6 end

local meshes = {}
local function newMeshStub(fmt, v)
  local m = { size = type(v) == "table" and #v or v, uploads = {} }
  function m.setVertexMap(self, map) self.map = map end
  function m.setVertices(self, vs, first, n) self.uploads[#self.uploads + 1] = { vs, first or 1, n or #vs } end
  function m.setDrawRange(self, first, n) self.range = { first, n } end
  function m.setTexture() end
  function m.release(self) self.released = true end
  meshes[#meshes + 1] = m
  return m
end
_G.love = {
  graphics = {
    newCanvas = function(w, h)
      return { w = w, h = h, setFilter = function() end, release = function() end }
    end,
    newMesh = newMeshStub,
    push = function() end, pop = function() end, setCanvas = function() end, clear = function() end,
    origin = function() end, setShader = function() end, translate = function() end,
  },
}

local Voxel3D = { FORMAT = {}, BLOB_EPS = 0.01 }
function Voxel3D.pushQuad(map, n)
  local b = n * 4
  for _, k in ipairs({ 1, 2, 3, 1, 3, 4 }) do map[#map + 1] = b + k end
end
function Voxel3D.blobPosition(x, z) return x, z end
local drawn = {}
function Voxel3D.draw(m, tex) drawn[#drawn + 1] = { tex = tex, range = m.range and { m.range[1], m.range[2] } } end
function Voxel3D.drawRanges(ranges, n, m, tex)
  for i = 1, n * 2, 2 do drawn[#drawn + 1] = { tex = tex, range = { ranges[i], ranges[i + 1] } } end
  m:setDrawRange()
end
local ghosting = 0
function Voxel3D.beginGhost() ghosting = ghosting + 1 end
function Voxel3D.endGhost() end
local VoxelState = { angle = 0.61 }
local VoxelScene = {}
local blobs = 0
local SB = {
  blobBegin = function() blobs = 0 end,
  blobAdd = function() blobs = blobs + 1 end,
  blobMesh = function() return nil end,
}

local V = {}
local ActorCards
function V.require(name)
  if name == "Voxel3D" then return Voxel3D end
  if name == "VoxelState" then return VoxelState end
  if name == "VoxelScene" then return VoxelScene end
  if name == "SpriteBillboards" then return SB end
  if name == "ActorCards" then return ActorCards end
  return {}
end
local E3ds = { LEAN = 0.75 }
function E3ds.rse() return false end
function V.gen3() return E3ds end

ActorCards = assert(loadfile(ROOT .. "/lib/ActorCards.lua"))(V)
local exports = ActorCards.exports()
local Actors = assert(loadfile(ROOT .. "/gen3/Actors.lua"))(V)

-- art: a 256 x 128 sheet; a 64 x 64 frame at (64, 0), feet at (32, 60), half size
local function image(w, h) return { getDimensions = function() return w, h end } end
local function quad(x, y, w, h) return { getViewport = function() return x, y, w, h end } end
local art = image(256, 128)
local spec = { image = art, quad = quad(64, 0, 64, 64), ox = 32, oy = 60, scale = 0.5 }

check(exports.api == 1, "the exports say which version of the hook they are")
check(exports.capturing() == false and exports.card({ image = art, x = 0, y = 0 }) == false,
  "outside a capture nothing is capturing and no card is taken")

local Tilt = {}
package.loaded["src.render.Tilt"] = Tilt
package.loaded["src.core.game3.player"] = { px = 96, py = 96, elevation = 3 }
package.loaded["src.core.game3.objects"] = false
package.loaded["src.core.game3.collision"] = false
package.loaded["src.core.game3.ow_sprites"] = false

-- the field: the player, then a mod's actor at map (128, 96): its billboard point first, as
-- the engine's pushBillboard does, then its draw hands over the card
local CAM_X, CAM_Y = 16, 32
local actor = { x = 128, y = 96 }
local during, taken, bad, offView
local noImage, farAway = { x = 40, y = 40 }, { image = art, x = 4000, y = 4000 }
package.loaded["src.core.game3.field_view"] = { draw = function()
  Tilt.groundPoint(96 + 8 - CAM_X, 96 + 16 - CAM_Y)
  Tilt.groundPoint(actor.x + 8 - CAM_X, actor.y + 16 - CAM_Y)
  during = exports.capturing()
  spec.x, spec.y = actor.x + 8, actor.y + 16
  taken = exports.card(spec)
  bad = exports.card(noImage)
  offView = exports.card(farAway)
end }

Actors.capture({}, 240, 160, CAM_X, CAM_Y)
local list, count = Actors.records()
check(during == true and exports.capturing() == false, "capturing() is true only while the actors are captured")
check(taken == true and bad == false, "a card is taken; one with no image is not")
check(offView == true and count == 2, "a card far off view is taken and dropped, and the actor's own point is reused")
local r = list[2]
check(r.kind == "card" and r.wx == 136 and r.wz == 112 and r.sx == 136 and r.sz == 104,
  "the card stands on its feet in map pixels (" .. tostring(r.wx) .. ", " .. tostring(r.wz) .. ")")
check(r.elevation == 3, "a card without an elevation takes the player's")
local c = r.card
check(c and c.image == art and near(c.u0, 0.25) and near(c.u1, 0.5) and near(c.v0, 0) and near(c.v1, 0.5),
  "the card samples its frame from the art")
check(c and c.left == 16 and c.right == 16 and c.up == 30 and c.down == 2, "the card is sized by its scale about its feet")

local pushed
Actors.place(function(_, _, _, halfW, height)
  pushed = pushed or {}
  pushed[#pushed + 1] = { halfW, height }
  return 0, 0
end)
check(pushed and pushed[2] and pushed[2][1] == 1 and pushed[2][2] == 30 / 16,
  "placement pushes the card clear of slopes and models by its own size")

Actors.upright = false
local m = Actors.build()
local up = m.uploads[#m.uploads]
local verts = up and up[1]
local a = VoxelState.angle
local uy, uz = math.sin(a), -math.cos(a)
local q0, qn = r.q0, r.qn
local top = verts and verts[q0 * 4 + 1]
local bottom = verts and verts[(q0 + qn - 1) * 4 + 3]
local bz = r.wz - 8
check(qn == 8, "a 32 px card is drawn in eight strips (" .. tostring(qn) .. ")")
check(top and near(top[1], 136 - 16) and near(top[2], uy * 30) and near(top[3], bz + uz * 30)
  and near(top[4], 0.25) and near(top[5], 0),
  "the card's top left corner is its frame's, 30 px above its feet")
check(bottom and near(bottom[1], 136 + 16) and near(bottom[2], -uy * 2) and near(bottom[3], bz - uz * 2)
  and near(bottom[4], 0.5) and near(bottom[5], 0.5),
  "the card's bottom right corner is its frame's, 2 px below its feet")

local uploads = #m.uploads
Actors.capture({}, 240, 160, CAM_X, CAM_Y)
Actors.place(function() return 0, 0 end)
Actors.build()
check(#m.uploads == uploads, "an unchanged card does not rebuild the mesh")
spec.quad = quad(128, 0, 64, 64)
Actors.capture({}, 240, 160, CAM_X, CAM_Y)
Actors.place(function() return 0, 0 end)
Actors.build()
check(#m.uploads == uploads + 1, "a card's next frame rebuilds the mesh")

spec.flip = true
Actors.capture({}, 240, 160, CAM_X, CAM_Y)
Actors.place(function() return 0, 0 end)
spec.ox = 24
Actors.capture({}, 240, 160, CAM_X, CAM_Y)
Actors.place(function() return 0, 0 end)
list = Actors.records()
c = list[2].card
check(c and near(c.u0, 0.75) and near(c.u1, 0.5) and c.left == 20 and c.right == 12,
  "a flipped card mirrors its frame and its feet")
spec.flip, spec.ox = nil, 32

drawn = {}
Actors.upright = true
local n = Actors.draw(0)
check(n == 2 and #drawn == 2, "the sheet's actors and the card are drawn in two calls (" .. #drawn .. ")")
check(drawn[1] and drawn[1].tex ~= art and drawn[1].range[1] == 1 and drawn[1].range[2] == list[1].qn * 6,
  "the sheet's actors are drawn from the sheet without the card")
check(drawn[2] and drawn[2].tex == art and drawn[2].range[1] == list[2].q0 * 6 + 1
  and drawn[2].range[2] == list[2].qn * 6, "the card is drawn from its own art")
check(m.range and m.range[1] == 1 and m.range[2] == Actors.quads() * 6, "drawing restores the full draw range")

drawn = {}
list[1].kind = "player"
local calls = Actors.drawGhost(0)
check(calls == 2 and drawn[2] and drawn[2].tex == art, "the x-ray shows the card through walls from its own art")

Actors.blobs()
check(blobs == 2, "the card casts a shadow")
spec.shadow = false
Actors.capture({}, 240, 160, CAM_X, CAM_Y)
Actors.blobs()
check(blobs == 1, "a card with shadow = false casts none")
spec.shadow = nil

-- (with LuaJIT's compiler off: the traces it records count as allocated memory too)
local function captures(k)
  local jitOn = jit and jit.status()
  if jitOn then jit.off() end
  collectgarbage("collect")
  collectgarbage("stop")
  local k0 = collectgarbage("count")
  for _ = 1, k do Actors.capture({}, 240, 160, CAM_X, CAM_Y) end
  local spent = collectgarbage("count") - k0
  collectgarbage("restart")
  if jitOn then jit.on() end
  return spent
end
captures(5)
local withCard = captures(100)
package.loaded["src.core.game3.field_view"].draw = function()
  Tilt.groundPoint(96 + 8 - CAM_X, 96 + 16 - CAM_Y)
  Tilt.groundPoint(actor.x + 8 - CAM_X, actor.y + 16 - CAM_Y)
end
captures(5)
local without = captures(100)
check(withCard - without < 1, string.format("a card adds no garbage per capture (%.2f KB vs %.2f KB over 100)",
  withCard, without))

package.loaded["src.core.game3.field_view"].draw = function()
  error("a mod's draw broke")
end
local okErr = pcall(Actors.capture, {}, 240, 160, CAM_X, CAM_Y)
check(not okErr and exports.capturing() == false, "a capture that fails still ends capturing")

-- Gen 1 and 2: an entity's voxelCard
local e = { voxelCard = function(self) return { image = art, quad = quad(0, 64, 32, 32), scale = 2 } end }
local ec = ActorCards.of(e, {})
check(ec and ec.left == 32 and ec.right == 32 and ec.up == 64 and ec.down == 0 and near(ec.v0, 0.5),
  "an entity's voxelCard method gives its card")
check(ActorCards.of({}, {}) == nil and ActorCards.of({ voxelCard = function() error("x") end }, {}) == nil
  and ActorCards.of({ voxelCard = { image = art, scale = -1 } }, {}) == nil,
  "an entity with no card, a failing one or a bad one is drawn as usual")
local guarded = setmetatable({}, { __index = function() error("strict") end })
check(ActorCards.of(guarded, {}) == nil, "an entity that errors on unknown fields is drawn as usual")
local bm = ActorCards.billboard(1, ec)
local bv = bm and bm.uploads[#bm.uploads][1]
check(bv and bv[1][1] == 8 - 32 and bv[1][2] == 0 and bv[3][1] == 8 + 32 and bv[3][2] == 64
  and near(bv[1][5], 0.75) and near(bv[3][5], 0.5),
  "its billboard spans the card about the cell's middle, feet on the ground")
check(ActorCards.billboard(1, ec) == bm, "the billboard mesh is kept and refilled")

if failed > 0 then
  print(failed .. " failed")
  os.exit(1)
end
print("all passed")
