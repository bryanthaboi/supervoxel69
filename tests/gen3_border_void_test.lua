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
local function near(a, b) return a ~= nil and b ~= nil and math.abs(a - b) < 0.004 end

local noop = function() end
love = { data = { encode = function(_, _, v) return v end, hash = function(_, v) return v end } }
local SKY, BLACK, ROCK, FLOOR = 0x357, 0x8, 0x291, 0x1
local COLORS = { [0] = { 0.5, 0.5, 0.5 }, { 156 / 255, 213 / 255, 1 }, { 0, 0, 0 }, { 0.8, 0.69, 0.6 } }
local ts = {
  idxBlob = "idx", cols = 8, rows = 1,
  midToSlot = { [FLOOR] = 0, [SKY] = 1, [BLACK] = 2, [ROCK] = 3 },
  imageData = { getPixel = function(_, x) local c = COLORS[math.floor(x / 16)] return c[1], c[2], c[3], 1 end },
}
local VoidFill = { mode = "map", PRIMARY = "general" }
function VoidFill.primaryFor() return "building" end
function VoidFill.borderFor() return nil end
package.loaded["src.core.game3.void_fill"] = VoidFill
package.loaded["src.core.game3.tileset_native"] = { _pairs = { p = ts }, ready = function() return true end,
  get = function() return ts end, prefetch = noop }
package.loaded["src.core.game3.map"] = { ensureMidLayout = noop, computeWorld = function() return {} end }
package.loaded["src.core.game3.mb"] = { nameOf = function() return nil end }
package.loaded["src.core.CollPermissions"] = {}
package.loaded["src.core.game3.scripting.interaction_scripts"] = { behaviors = {} }
package.loaded["src.core.game3.connections"] = { each = function() return {} end }
package.loaded["src.core.GameVersion"] = { get = function() return "firered" end }

local gen3 = {
  E3ds = { key = function() return "k" end, resolve = function() return "k", "none" end,
    blob = function() return nil end, variant = function() return nil end },
  Derive = { cached = function() return nil end, dryWater = function() return {} end },
  Models = { prepare = function() return "" end },
  ModelTex = { hideFor = function() return nil end },
  Props = { attach = function() return "" end },
}
local V = {}
function V.gen3(name) return gen3[name] or {} end
local Snapshot = assert(loadfile(ROOT .. "/gen3/Snapshot.lua"))(V)
function Snapshot.deriveFor() return { key = "derived" } end

local function layout(border)
  local L = { width = 4, height = 3, borderMids = { border, border, border, border }, borderWidth = 2, borderHeight = 2 }
  function L.cellAt() return { mid = FLOOR } end
  function L.midAt() return border end
  return L
end
local function mapOf(mapType, border)
  return { mapType = mapType, pair = "p", midLayout = layout(border) }
end

local roof, house, cave = mapOf(8, SKY), mapOf(8, BLACK), mapOf(4, ROCK)
local game = { data = { maps = { ROOF = roof, HOUSE = house, CAVE = cave } } }

local r, g, b = Snapshot.edgeColor(roof, ts)
check(near(r, 156 / 255) and near(g, 213 / 255) and near(b, 1), "an indoor map with a sky border gets the sky edge colour")
r, g, b = Snapshot.edgeColor(house, ts)
check(r == 0 and g == 0 and b == 0, "an indoor map with a black border keeps a black edge")
r, g, b = Snapshot.edgeColor(cave, ts)
check(near(r, 0.8) and near(g, 0.69) and near(b, 0.6), "a cave edge is its rock border colour")

local function ringCells(snap)
  local n, mid = 0, nil
  for k in pairs(snap.ringMask) do
    n = n + 1
    mid = mid or snap.mids[k]
  end
  return n, mid
end

local snap = Snapshot.build(game, "ROOF", 4)
local n, mid = ringCells(snap)
check(snap.R == 4 and n == (4 + 8) * (3 + 8) - 4 * 3 and mid == SKY,
  ("an indoor sky border builds a ring of border tiles (R %d, %d cells)"):format(snap.R, n))
check(snap.mids[0] == SKY, "the ring corner repeats the border metatile")

snap = Snapshot.build(game, "HOUSE", 4)
n = ringCells(snap)
check(snap.R == 1 and n == 0, ("a black indoor border builds no ring (R %d, %d cells)"):format(snap.R, n))

snap = Snapshot.build(game, "CAVE", 4)
n, mid = ringCells(snap)
check(snap.R == 4 and n > 0 and mid == ROCK, "a cave keeps its rock border ring")

VoidFill.mode = "black"
r, g, b = Snapshot.edgeColor(roof, ts)
check(r == 0 and g == 0 and b == 0, "the black void fill setting blacks out the roof edge")
snap = Snapshot.build(game, "ROOF", 4)
check(snap.R == 1 and ringCells(snap) == 0, "the black void fill setting builds no roof ring")
VoidFill.mode = "map"

local Voxel3D = { edgeColor = { 0, 0, 0, 0 } }
local Voxel = { angle = 0.5 }
local outdoorDefs = {}
local Sky = { haze = function() return nil end, dress = function(s) s.bands = { 1 } return s end }
local libs = {
  Voxel3D = Voxel3D, VoxelState = Voxel, Sky = Sky,
  ChunkMesher = { setPaged = noop }, Mat4 = assert(loadfile(ROOT .. "/lib/Mat4.lua"))(),
  RuntimeHooks = { isOutdoor = function(def) return outdoorDefs[def] == true end },
}
local caveDef, townDef = {}, {}
outdoorDefs[townDef] = true
local ec = Voxel3D.edgeColor
for _, gen in ipairs({ 1, 2, 3 }) do
  local VoxelScene = assert(loadfile(ROOT .. "/lib/VoxelScene.lua"))({
    generation = gen, require = function(name) return libs[name] or {} end,
  })
  local skyFor = VoxelScene._skyFor
  local tag = " (gen " .. gen .. ")"
  ec[1], ec[2], ec[3], ec[4] = 0.7, 0.6, 0.5, 1
  local sky = skyFor({ def = caveDef })
  check(sky ~= nil and sky[4] == 1 and sky.bands == nil and near(sky[1], 0.7) and near(sky[2], 0.6) and near(sky[3], 0.5),
    "a map without sky clears opaque to its border colour past the ring" .. tag)
  ec[1], ec[2], ec[3] = 0, 0, 0
  check(skyFor({ def = caveDef }) == nil, "a black border keeps the transparent black clear" .. tag)
  ec[1], ec[2], ec[3], ec[4] = 0.7, 0.6, 0.5, 0
  check(skyFor({ def = caveDef }) == nil, "no edge colour keeps the transparent clear" .. tag)
  ec[4] = 1
  Voxel.angle = 0
  check(skyFor({ def = townDef }) == nil, "an exterior at a flat angle still has no clear colour" .. tag)
  Voxel.angle = 0.5
  sky = skyFor({ def = townDef })
  check(sky ~= nil and sky.bands ~= nil, "an exterior keeps its dressed sky" .. tag)
end

local Lighting = { GRADE = 1.3 }
local edges, bodyModels = {}, {}
local Scene3D = setmetatable({}, { __index = function() return noop end })
function Scene3D.setEdge(r2, g2, b2) edges[#edges + 1] = { r2, g2, b2 } end
function Scene3D.beginScene() return true end
function Scene3D.endScene() return "out" end
function Scene3D.draw(mesh, _, model) if mesh.getVertexCount then bodyModels[#bodyModels + 1] = model or false end end
local stub = setmetatable({}, { __index = function() return noop end })
local Snap3 = {}
local edge = { 156 / 255, 213 / 255, 1 }
function Snap3.world() return {} end
function Snap3.indoor() return true end
function Snap3.outdoor() return false end
local function image(w, h)
  return { getDimensions = function() return w, h end, getWidth = function() return w end,
    getHeight = function() return h end, setFilter = noop, release = noop }
end
local sceneTs = { image = image(128, 16), imageData = ts.imageData, pair = "p" }
function Snap3.tileset() return sceneTs end
function Snap3.edgeColor() return edge[1], edge[2], edge[3] end
function Snap3.palette() return nil end
function Snap3.rse() return false end
function Snap3.build(_, id) return { hash = id, W = 4, H = 3, mapId = id, atlasH = 16, cols = 8 } end
local ChunkMesher = { record = function() return { built = true, decisions = { extras = {}, texH = 16 } } end,
  pages = function(_, slot) return slot == "body" and { { mesh = { getVertexCount = function() return 4 end } } } or nil end,
  request = noop, release = noop, refresh = noop, demote = noop }
local sceneLibs = {
  ChunkMesher = ChunkMesher, MeshPrefetchPolicy = { CURRENT_BODY = 100, DIRECT = 50 },
  Structures = { TREE_TIER = 1 }, Voxel3D = Scene3D, Mat4 = assert(loadfile(ROOT .. "/lib/Mat4.lua"))(),
  DayNight = setmetatable({ windowLight = function() return 0 end, tint = function() return false end },
    { __index = function() return noop end }),
  VoidBlend = { update = function(_, _, a, b2, c) return a, b2, c end },
  VoxelScene = { _skyFor = function() return nil end },
}
local sceneGen3 = { Snapshot = Snap3, E3ds = { LEAN = 0.75, seamStep = function() return 0 end },
  Actors = setmetatable({ draw = function() return 0 end, quads = function() return 0 end,
    player = function() return nil end, module = function() return nil end, CARD_HEIGHT = 2 },
    { __index = function() return noop end }),
  Cutaway = { update = function() return 0 end }, ModelTex = { imageData = function() return nil end },
  Lighting = Lighting, Trees = { texture = function() return nil end } }
love.timer = { getTime = function() return 0 end, getDelta = function() return 1 / 60 end }
love.graphics = setmetatable({ newCanvas = function(w, h) return image(w, h) end }, { __index = function() return noop end })
love.image = { newImageData = function() return { setPixel = noop } end }
local V3 = {}
function V3.require(name)
  if name == "VoxelState" then
    sceneLibs[name] = sceneLibs[name] or assert(loadfile(ROOT .. "/lib/VoxelState.lua"))()
  end
  return sceneLibs[name] or stub
end
function V3.gen3(name) return sceneGen3[name] or stub end
function V3.read() return nil end
local Scene = assert(loadfile(ROOT .. "/gen3/Scene.lua"))(V3)
local sceneGame = { data = { maps = { ROOF = { midLayout = { width = 4, height = 3 } } } } }
local state = { game = sceneGame, camX = 0, camY = 0 }
state.bundle = Scene.bundle(sceneGame, "ROOF", sceneGame.data.maps.ROOF, 4)
Scene.render(state, 64, 64, 240, 160)
local e = edges[#edges]
check(e and near(e[1], 142.6 / 255) and near(e[2], 216.6 / 255) and near(e[3], 1),
  ("the indoor void colour is graded like the in-map tiles (%s)"):format(e and table.concat(e, ",") or "none"))

check(#bodyModels > 0 and bodyModels[1] == false, "the unlifted root map draws without a model so the edge fade applies")

local sent = {}
local function record(_, name, a) sent[name] = a end
local waterV3 = {
  U = setmetatable({ num = record }, { __index = function() return noop end }),
  edgeColor = { 0, 0, 0, 0 }, FACE_SHADE = { 1, 1, 1, 1, 1, 1 },
}
local waterLibs = {
  Voxel3D = waterV3,
  ModSetting = { new = function() return { get = function() return "full" end } end },
  Sky = { MOON_CRATERS = {}, ramp = function() return nil end },
  DayNight = {}, Mat4 = { identity = function() return {} end },
  TerrainAtlas = { _animFrame = function() return 0 end },
}
local WV = { require = function(name) return waterLibs[name] end }
love.graphics = love.graphics or {}
love.graphics.newShader = function() return {} end
love.graphics.setShader, love.graphics.setColor = noop, noop
local Water = assert(loadfile(ROOT .. "/lib/Water.lua"))(WV)
Water._androidOverride = false
local src = Water._source(false, false, false)
check(src:find("uniform float gradeAmt;", 1, true) ~= nil and src:find("vec3 base = tileColor(p.rgb);", 1, true) ~= nil
  and src:find("return graded(p) * dayTint;", 1, true) ~= nil,
  "the water shader grades its tile texels before the day tint, like the scene shader")
waterV3.grade = 1.30
Water.begin({ depth = {}, still = true }, nil)
check(near(sent.gradeAmt, 0.30), ("water gets the scene's saturation grade (%s)"):format(tostring(sent.gradeAmt)))
waterV3.grade = nil
Water.begin({ depth = {}, still = true }, nil)
check(sent.gradeAmt == 0, "water is ungraded when the scene has no grade")

if failed > 0 then
  print(("gen3_border_void_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_border_void_test: all passed")
