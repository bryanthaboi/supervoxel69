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

local canvases, canvasDraws = 0, 0
local function image(w, h)
  return { getDimensions = function() return w, h end, getWidth = function() return w end,
    getHeight = function() return h end, setFilter = function() end, release = function() end }
end
local G = setmetatable({}, { __index = function() return function() end end })
function G.newCanvas(w, h)
  canvases = canvases + 1
  return image(w, h)
end
function G.setCanvas(c) if c then canvasDraws = canvasDraws + 1 end end
love = { timer = { getTime = function() return 0 end, getDelta = function() return 1 / 60 end }, graphics = G,
  image = { newImageData = function() return { setPixel = function() end } end } }

local ts = { image = image(128, 256), imageData = {}, pair = "p" }
local tilesetCalls = 0
local Snapshot = {}
function Snapshot.world() return { { id = "EAST", ox = 20, oy = 0 } } end
function Snapshot.indoor() return false end
function Snapshot.outdoor() return true end
function Snapshot.tileset() tilesetCalls = tilesetCalls + 1 return ts end
function Snapshot.edgeColor() return nil end
function Snapshot.palette() return nil end
function Snapshot.rse() return false end
function Snapshot.build(_, id) return { hash = id, W = 20, H = 20, mapId = id, atlasH = 256, cols = 8 } end

local decisions = { extras = {}, texH = 300 }
local ChunkMesher = {}
function ChunkMesher.record() return { built = true, decisions = decisions } end
function ChunkMesher.pages() return nil end
local noop = function() end
ChunkMesher.request, ChunkMesher.release, ChunkMesher.refresh, ChunkMesher.demote = noop, noop, noop, noop

local Voxel3D = setmetatable({ beginScene = function() return true end, endScene = function() return "out" end,
  tint = nil }, { __index = function() return noop end })
local Actors = setmetatable({ draw = function() return 0 end, quads = function() return 0 end,
  player = function() return nil end, module = function() return nil end, CARD_HEIGHT = 2 },
  { __index = function() return noop end })
local stub = setmetatable({}, { __index = function() return noop end })
local libs = { ChunkMesher = ChunkMesher, MeshPrefetchPolicy = { CURRENT_BODY = 100, DIRECT = 50 },
  Structures = { TREE_TIER = 1 }, Voxel3D = Voxel3D, Mat4 = assert(loadfile(ROOT .. "/lib/Mat4.lua"))(),
  DayNight = setmetatable({ windowLight = function() return 0 end }, { __index = function() return noop end }),
  VoxelScene = { _skyFor = function() return nil end } }
local gen3 = { Snapshot = Snapshot, E3ds = { LEAN = 0.75, seamStep = function() return 0 end },
  Actors = Actors, Cutaway = { update = function() return 0 end },
  ModelTex = { imageData = function() return nil end },
  Lighting = { pick = function() return 0 end }, Trees = { texture = function() return nil end } }
local V = {}
function V.require(name)
  if name == "VoxelState" or name == "StackGuard" then
    libs[name] = libs[name] or assert(loadfile(ROOT .. "/lib/" .. name .. ".lua"))()
  end
  return libs[name] or stub
end
function V.gen3(name)
  if name == "Door" and not gen3.Door then gen3.Door = assert(loadfile(ROOT .. "/gen3/Door.lua"))(V) end
  return gen3[name] or stub
end
function V.read() return nil end

local Scene = assert(loadfile(ROOT .. "/gen3/Scene.lua"))(V)
local game = { data = { maps = { TOWN = {}, EAST = {} } } }
local state = { game = game, camX = 0, camY = 0 }

local function frame()
  state.bundle = Scene.bundle(game, "TOWN", game.data.maps.TOWN, 4)
  state.bundle.game = game
  return Scene.render(state, 64, 64, 240, 160)
end

frame()
frame()
tilesetCalls = 0
frame()
check(tilesetCalls <= 2 * 2 + 1, ("tilesets resolved once per drawable per frame (%d calls for 2 drawables)"):format(tilesetCalls))
check(canvases == 1, ("two maps on one tileset share one composite canvas (%d made)"):format(canvases))
local before = canvasDraws
ts.image = image(128, 256)
frame()
check(canvasDraws - before == 1, ("a tileset flip redraws the shared composite once (%d)"):format(canvasDraws - before))

local anim = { x = 3, y = 5, tile = "test", size = "1x1" }
local order, frames, width, height = {}, {}, 16, 16
local doors = {
  getActiveAnim = function() return anim end,
  draw = function(x, y, w, h)
    check(x == 48 and y + h == 96 and w == width and h == height, "capture aligns with the sill")
    frames[#frames + 1] = anim.frame
  end,
}
function Actors.module(name)
  if name == "src.core.game3.doors" then return doors end
end
function Actors.draw()
  order[#order + 1] = "actors"
  return 0
end
function Voxel3D.newMesh(vertices) return vertices end
function Voxel3D.draw(mesh, texture, model)
  check(mesh[3][1] == width and mesh[3][2] == height and mesh[1][5] == height/32,
    "door panel samples the moving tiles without the sign")
  check(mesh and texture and model[4] == 48 and model[8] == 4 and model[12] > 94 and model[12] < 95,
    "door sits on the raised model front")
  order[#order + 1] = "door"
end
function Scene.placeAt() return 4, 2 end
gen3.Models = { frontAt = function() return 5.75 end }
for _, i in ipairs({0, 1, 2, 1, 0}) do
  anim.frame = i
  frame()
end
anim.size, height = "1x2", 24
local player = { wx = 56, wz = 96, gy = 4, gz = 2 }
function Actors.player() return 1, player end
frame()
check(player.wz - 8 + player.gz > 94.25 and player.gy - player.gz == 2, "exiting player clears the door panel")
anim.size, width = "2x2", 32
player.wx, player.gy, player.gz = 40, 4, 2
frame()
check(player.gy == 4 and player.gz == 2, "player beside the door stays in place")
anim = nil
frame()
check(table.concat(frames) == "0121000", "opening and closing use the live door frames")
check(table.concat(order, " ") == ("door actors "):rep(7) .. "actors", "door draws before actors and clears at rest")

if failed > 0 then
  print(("gen3_scene_render_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_scene_render_test: all passed")
