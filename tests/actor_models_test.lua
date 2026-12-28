local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local ACTOR_CARDS = os.getenv("SV69_ACTOR_CARDS") or ROOT .. "/lib/ActorCards.lua"
local VOXEL_SCENE = os.getenv("SV69_VOXEL_SCENE") or ROOT .. "/lib/VoxelScene.lua"
local GEN3_ACTORS = os.getenv("SV69_GEN3_ACTORS") or ROOT .. "/gen3/Actors.lua"

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end
local function noop() end
local function up(fn, key)
  for i = 1, 80 do
    local name, value = debug.getupvalue(fn, i)
    if name == key then return value end
    if not name then break end
  end
  error("missing " .. key)
end

local renderer = "OpenGL"
local log = {}
local function note(s) log[#log + 1] = s end
love = {
  graphics = {
    getRendererInfo = function() return renderer, "4.1 Metal - 89.4", "Apple", "Apple M1" end,
    setMeshCullMode = function(m) note("cull:" .. m) end,
    setFrontFaceWinding = function(w) note("wind:" .. w) end,
    push = noop, pop = noop, setCanvas = noop, clear = noop, origin = noop, setShader = noop,
    translate = noop,
    newCanvas = function(w, h) return { w = w, h = h, setFilter = noop, release = noop } end,
    newMesh = function(_, v)
      local m = { size = type(v) == "table" and #v or v }
      function m.setVertexMap() end
      function m.setVertices() end
      function m.setDrawRange(self, a, b) self.range = a and { a, b } or nil end
      function m.setTexture() end
      return m
    end,
  },
  timer = { getTime = function() return 12.5 end, getDelta = function() return 1 / 60 end },
}

local Mat4 = dofile(ROOT .. "/lib/Mat4.lua")
local draws = {}
local Voxel3D = {
  FORMAT = { { "VertexPosition", "float", 3 } }, BLOB_EPS = 0.25, BLOB_PULL = 6,
  glass = noop, boxVisible = function() return true end,
  beginBlobs = noop, endBlobs = noop, endGhost = function() note("endGhost") end,
  beginGhost = function() note("beginGhost") end,
  blobPosition = function(x, z) return x, z end,
}
local function realCull()
  local V3 = os.getenv("SV69_VOXEL3D") or ROOT .. "/lib/Voxel3D.lua"
  return assert(loadfile(V3))({ require = function(n) return n == "Mat4" and Mat4 or {} end }).cull
end
Voxel3D.cull = realCull()
function Voxel3D.newMesh(verts, map) return { verts = verts, map = map } end
function Voxel3D.pushQuad(map, n)
  local b = n * 4
  for _, k in ipairs({ 1, 2, 3, 1, 3, 4 }) do map[#map + 1] = b + k end
end
function Voxel3D.draw(mesh, tex, model, pull, outline)
  if mesh == "BOOM" then error("draw broke") end
  note("draw")
  draws[#draws + 1] = { mesh = mesh, tex = tex, model = model and { unpack(model) }, pull = pull,
    outline = outline }
end
function Voxel3D.drawRanges(_, _, mesh, tex, model, pull)
  note("draw")
  draws[#draws + 1] = { mesh = mesh, tex = tex, model = model, pull = pull }
end

local warned = {}
local blobs = {}
local SB = {
  mesh = function(def) return def.broken and error("bad sprite " .. def.id) or { billboard = def.id } end,
  blobBegin = function() blobs = {} end,
  blobAdd = function(x, y, z) blobs[#blobs + 1] = { x, y, z } end,
  blobMesh = function() return nil end,
}
local modules = {
  Mat4 = Mat4,
  Voxel3D = Voxel3D,
  VoxelState = { angle = 0.61 },
  ChunkMesher = { setPaged = noop, figures = noop },
  TileShape = { groundAt = function() return 3 end },
  SpriteBillboards = SB,
  FieldBall = { matches = function() return false end },
  VoxAssets = { forSprite = noop },
  TerrainAtlas = { forSprite = function(s) return "tex:" .. s.def.id end },
  Diag = { report = function(_, msg) warned[#warned + 1] = msg end, cut = noop },
  RuntimeHooks = { isOutdoor = noop },
}
package.loaded["src.render.SpriteRenderer"] = { WALK = { down = 3 }, STAND = { down = 0, up = 1 } }
local V = { generation = 1 }
function V.require(name) return modules[name] or {} end
local ActorCards = assert(loadfile(ACTOR_CARDS))(V)
modules.ActorCards = ActorCards
local exports = ActorCards.exports()

check(exports.api == 2, "the exports say version 2 (" .. tostring(exports.api) .. ")")
check(type(exports.models) == "function" and exports.models(function() end) == true,
  "models(fn) registers a provider")
check(exports.models(42) == false and exports.models(nil) == true and ActorCards.modeler == nil,
  "models rejects a non-function and nil removes the provider")
check(exports.Mat4 == Mat4 and exports.FORMAT == Voxel3D.FORMAT,
  "the exports carry Mat4 and the vertex FORMAT")
local nm = exports.newMesh({ { 0, 0, 0, 0, 0, 1 } }, { 1 })
check(nm and nm.verts and nm.map, "newMesh builds a mesh in sv69's format")

local scene = assert(loadfile(VOXEL_SCENE))(V)
local collect = up(scene.render, "collectPoses")
local drawScene = up(scene.render, "drawScene")
local cast = up(drawScene, "drawCast")
local ghost = up(drawScene, "ghostPass")
local decal = up(drawScene, "decalPass")
up(collect, "cur").info = { spriteColors = { "colors" } }

local function sprite(id) return { def = { id = id, frames = 1 } } end
local red = { px = 64, py = 96, cellX = 4, cellY = 6, sprite = sprite("SPRITE_RED"), fishing = true }
function red:pose() return self.sprite, self.px, self.py - 4, "down", 0, false end
local girl = { px = 128, py = 32, cellX = 8, cellY = 2, sprite = sprite("SPRITE_GIRL") }
function girl:pose() return self.sprite, self.px, self.py, "up", 0, false end
local state = { entities = { red, girl }, player = red, map = { id = "PALLET_TOWN" } }

local seen = {}
local shared = { { mesh = "M", texture = "T", model = Mat4.identity() } }
exports.models(function(p)
  seen[#seen + 1] = { id = p.id, def = p.def, facing = p.facing, x = p.x, y = p.y, z = p.z,
    isPlayer = p.isPlayer, entity = p.entity, colors = p.colors, gen = p.gen, kind = p.kind,
    frame = p.frame, mirror = p.mirror, time = p.time }
  if p.id == "SPRITE_GIRL" then return nil end
  Mat4.translateInPlace(shared[1].model, p.x, p.y, p.z)
  shared.xray = nil
  return shared
end)

local function frame()
  draws, log, blobs = {}, {}, {}
  collect(state)
  cast(state)
end

frame()
local s = seen[1]
check(#seen == 2 and s.id == "SPRITE_RED" and s.def == red.sprite.def and s.facing == "down",
  "the provider gets each actor's sprite id, def and facing")
check(s.x == 72 and s.z == 104 and s.y == 7, string.format("feet are at px + 8, ground + lift, py + 8 (%s, %s, %s)",
  tostring(s.x), tostring(s.y), tostring(s.z)))
check(s.isPlayer == true and s.kind == "player" and s.entity == red and s.gen == 1 and s.frame == 0
  and s.mirror == false and s.time == 12.5 and s.colors and s.colors[1] == "colors",
  "the pose carries player flag, entity, frame, mirror, colors and time")
check(seen[2].isPlayer == false and seen[2].kind == "npc", "an NPC is posed as an npc")
check(#draws == 2 and draws[1].mesh == "M" and draws[1].tex == "T" and draws[1].pull == 0,
  "the claimed actor draws its model with pull 0")
check(draws[1].model[4] == 72 and draws[1].model[8] == 7 and draws[1].model[12] == 104,
  "the model is drawn where the provider put it")
check(draws[2].mesh.billboard == "SPRITE_GIRL", "an actor the provider declines stays a card")
check(log[1] == "cull:back" and log[2] == "draw" and log[3] == "cull:none",
  "models draw with back faces culled and culling is restored (" .. table.concat(log, ",") .. ")")

girl.sprite = sprite("SPRITE_RED")
frame()
check(#draws == 2 and draws[1].model[4] == 72 and draws[2].model[4] == 136,
  "a provider that reuses one list still draws each actor at its own place")
girl.sprite = sprite("SPRITE_GIRL")

draws, log = {}, {}
ghost()
check(#draws == 2 and draws[1].mesh == "M" and draws[1].pull == 16,
  "the x-ray draws the model pulled 16 toward the eye (" .. tostring(draws[1] and draws[1].pull) .. ")")
check(log[1] == "beginGhost" and log[2] == "cull:back", "the x-ray copy is back-face culled too")

blobs = {}
decal()
check(#blobs == 2, "a model casts a blob shadow by default")

exports.models(function(p)
  if p.id ~= "SPRITE_RED" then return nil end
  return { { mesh = "M", model = Mat4.translate(p.x, p.y, p.z) }, shadow = false, xray = 24 }
end)
frame()
blobs = {}
decal()
check(#blobs == 1, "shadow = false drops the model's blob")
draws = {}
ghost()
check(draws[1] and draws[1].pull == 24, "xray sets the x-ray pull")

exports.models(function(p)
  if p.id == "SPRITE_RED" then error("provider broke") end
  return { { mesh = "M" } }
end)
frame()
check(#draws == 2 and draws[1].mesh.billboard == "SPRITE_RED" and draws[2].mesh.billboard == "SPRITE_GIRL",
  "a provider that errors or returns a draw without a matrix leaves the cards")
local saw = false
for _, w in ipairs(warned) do saw = saw or w:find("provider broke", 1, true) ~= nil end
check(saw, "a failing provider is reported")

exports.models(function(p)
  return { { mesh = "M", model = { 1, 0, 0, 0 / 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 } } }
end)
frame()
check(#draws == 2 and draws[1].mesh.billboard, "a matrix with NaN in it leaves the card")

local outlined = { mesh = "M", texture = "T", outline = "O" }
exports.models(function(p)
  if p.id ~= "SPRITE_RED" then return nil end
  outlined.model = Mat4.translate(p.x, p.y, p.z)
  return { outlined, { mesh = "N", model = Mat4.translate(p.x, p.y, p.z) } }
end)
frame()
check(draws[1].outline == "O" and draws[2].mesh == "N", "a draw's outline is passed on")
check(table.concat(log, ",", 1, 5) == "cull:back,draw,cull:back,draw,cull:none",
  "back culling is set again for every draw (" .. table.concat(log, ",") .. ")")

renderer = "Metal"
Voxel3D.cull = realCull()
local AC2 = assert(loadfile(ACTOR_CARDS))(V)
log = {}
AC2.drawModels(AC2.draws({ { mesh = "M", model = Mat4.identity() } }, {}), 0)
check(table.concat(log, ",") == "wind:cw,cull:back,draw,wind:ccw,cull:none",
  "on Metal the winding flips around culled draws (" .. table.concat(log, ",") .. ")")
renderer = "OpenGL"
Voxel3D.cull = realCull()
local AC3 = assert(loadfile(ACTOR_CARDS))(V)
log = {}
AC3.drawModels(AC3.draws({ { mesh = "M", model = Mat4.identity() } }, {}), 0)
check(table.concat(log, ",") == "cull:back,draw,cull:none",
  "OpenGL over Metal keeps the default winding (" .. table.concat(log, ",") .. ")")
log = {}
local okBad = pcall(AC3.drawModels, { n = 1, { mesh = "BOOM" } }, 0)
check(not okBad and log[#log] == "cull:none", "a draw that fails still restores culling")

exports.models(nil)
local extraCtx
exports.extra(function(c)
  extraCtx = c
  return { { mesh = "BIRD", model = Mat4.translate(1, 2, 3) }, xray = 12 }
end)
frame()
check(extraCtx and extraCtx.state == state and extraCtx.player == red and extraCtx.gen == 1,
  "extra gets the scene state and player once per scene")
check(draws[3] and draws[3].mesh == "BIRD", "extra draws come after the actors")
draws = {}
ghost()
check(draws[3] and draws[3].mesh == "BIRD" and draws[3].pull == 12, "extra draws show in the x-ray")
check(extraCtx.x == 72 and extraCtx.z == 104 and extraCtx.y == 3 and extraCtx.ground == 3
  and extraCtx.map == state.map and extraCtx.flying == false and extraCtx.fishing == false,
  "extra gets the player's feet, ground height and Fly/fishing state")
exports.extra(nil)

local function anchor(project) return project(72, 112) end
local function project(wx, wy) return wx, wy end
exports.models(function(p)
  if not p.isPlayer then return nil end
  return { hide = true, fly = true }
end)
frame()
check(#draws == 1 and draws[1].mesh.billboard == "SPRITE_GIRL", "hide draws nothing of the actor")
blobs = {}
decal()
check(#blobs == 1, "a hidden actor casts no blob")
draws = {}
ghost()
check(#draws == 1, "a hidden actor has no x-ray")
state.flyAnim = { phase = "flap" }
local fp = ActorCards.fxProject(project, state)
check(anchor(fp) == nil and fp(80, 112) == 80, "fly = true hides the 2D bird at the player's foot only")
state.flyAnim, state.fishing = nil, { facing = "down" }
check(anchor(ActorCards.fxProject(project, state)) == 72, "fly = true leaves the fishing rod")
exports.models(function(p)
  if not p.isPlayer then return nil end
  return { { mesh = "M", model = Mat4.translate(p.x, p.y, p.z) }, rod = true }
end)
frame()
check(anchor(ActorCards.fxProject(project, state)) == nil, "rod = true hides the 2D rod")
exports.models(nil)
frame()
check(anchor(ActorCards.fxProject(project, state)) == 72, "without a claim the rod draws")
exports.extra(function() return { fly = true, hide = true } end)
state.fishing, state.flyAnim = nil, { phase = "path1" }
frame()
check(anchor(ActorCards.fxProject(project, state)) == nil, "extra can claim the Fly bird")
state.flyAnim = nil
exports.extra(nil)

local G3 = {
  Voxel3D = Voxel3D, SpriteBillboards = SB, VoxelState = { angle = 0.61 }, VoxelScene = {},
  ActorCards = ActorCards,
}
local V3 = { generation = 3 }
function V3.require(name) return G3[name] or {} end
local Snap = { rse = function() return false end }
for _, name in ipairs({ "capture", "draw", "invalidate" }) do Snap[name] = function() end end
function V3.gen3() return Snap end
local Actors = assert(loadfile(GEN3_ACTORS))(V3)

local Tilt = {}
package.loaded["src.render.Tilt"] = Tilt
package.loaded["src.core.game3.player"] = { px = 96, py = 96, elevation = 3, facing = "down" }
package.loaded["src.core.game3.objects"] = { forDraw = function()
  return { { px = 160, py = 96, graphicsId = 7, elevation = 3 } }
end }
package.loaded["src.core.game3.collision"] = false
local sheetDraws = 0
local ow = {
  getDraw = function(gid) return { gid = gid } end,
  pose = function(_, facing) return facing == "down" and 1 or 2, facing == "right" end,
  playerGraphicsId = function() return 0 end,
}
function ow.draw() sheetDraws = sheetDraws + 1 return true end
package.loaded["src.core.game3.ow_sprites"] = ow
local CAM_X, CAM_Y = 16, 32
package.loaded["src.core.game3.field_view"] = { draw = function()
  for _, a in ipairs({ { 0, 96, 96, "down" }, { 7, 160, 96, "left" } }) do
    Tilt.groundPoint(a[2] + 8 - CAM_X, a[3] + 16 - CAM_Y)
    ow.draw(a[1], a[2], a[3], CAM_X, CAM_Y, a[4], 0, false, {})
    ow.draw(a[1], a[2], a[3], CAM_X, CAM_Y, a[4], 0, false, {})
  end
end }

local g3seen = {}
exports.models(function(p)
  g3seen[#g3seen + 1] = { id = p.id, x = p.x, y = p.y, z = p.z, isPlayer = p.isPlayer, gen = p.gen,
    frame = p.frame, facing = p.facing }
  if p.id ~= 0 then return nil end
  return { { mesh = "G3", model = Mat4.translate(p.x, p.y, p.z) } }
end)
Actors.capture({}, 240, 160, CAM_X, CAM_Y)
Actors.place(function() return 2, 2 end)
local list, count = Actors.records()
local pr = list[1]
check(count == 2 and pr.kind == "player" and pr.models ~= nil and list[2].models == nil,
  "Gen 3: a claimed gid gives a model record, a declined one keeps its sprite")
check(#g3seen == 2 and g3seen[1].id == 0 and g3seen[1].isPlayer and g3seen[1].gen == 3 and g3seen[1].frame == 1
  and g3seen[1].facing == "down" and g3seen[2].isPlayer == false,
  "Gen 3: the provider gets the graphics id, frame, facing and player flag")
check(g3seen[1].x == 104 and g3seen[1].y == 2 and g3seen[1].z == 104 + 2,
  string.format("Gen 3: feet are placed on the ground (%s, %s, %s)", tostring(g3seen[1].x),
    tostring(g3seen[1].y), tostring(g3seen[1].z)))
check(sheetDraws == 4, "Gen 3: the sprite still reaches the sheet so a declined model costs nothing")
draws, log = {}, {}
Actors.draw(0)
local sheet, model = 0, nil
for _, d in ipairs(draws) do
  if d.mesh == "G3" then model = d else sheet = sheet + 1 end
end
check(model and model.pull == 0 and model.model[4] == 104 and sheet == 1,
  "Gen 3: the model is drawn and the sheet draws only the other actor")
check(Actors.quads() == list[2].qn and pr.qn == 0, "Gen 3: a model record takes no sheet quads")
draws = {}
local calls = Actors.drawGhost(0)
local gm
for _, d in ipairs(draws) do if d.mesh == "G3" then gm = d end end
check(calls == 2 and gm and gm.pull == 16, "Gen 3: the x-ray shows the model pulled 16 and the NPC from the sheet")
blobs = {}
Actors.blobs()
check(#blobs == 2, "Gen 3: the model casts a blob")
package.loaded["src.core.game3.player"].flyRide = true
g3seen = {}
Actors.capture({}, 240, 160, CAM_X, CAM_Y)
Actors.place(function() return 2, 2 end)
list = Actors.records()
check(list[1].kind == "player" and list[1].models == nil and #g3seen == 1,
  "Gen 3: a player hidden on a Fly ride is not posed")
package.loaded["src.core.game3.player"].flyRide = nil

exports.models(nil)
Actors.capture({}, 240, 160, CAM_X, CAM_Y)
Actors.place(function() return 2, 2 end)
list = Actors.records()
check(list[1].models == nil and list[1].gid == nil, "Gen 3: with no provider nothing is posed")

if failed > 0 then
  print(failed .. " failed")
  os.exit(1)
end
print("all passed")
