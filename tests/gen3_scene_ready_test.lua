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

local now = 100
love = { timer = { getTime = function() return now end } }

local built = {}
local ChunkMesher = {}
local pages, pageData = {}, {}
function ChunkMesher.record(job)
  if built[job.mapId] == "failed" then return { state = "failed", terminal = true } end
  if not built[job.mapId] then return nil end
  return { built = true, decisions = { page = pages[job.mapId] and { key = pages[job.mapId] } or nil } }
end
function ChunkMesher.request() end
function ChunkMesher.release() end
function ChunkMesher.refresh() end
function ChunkMesher.demote() end

local sizes = {
  TOWN = { 20, 20 }, EAST = { 10, 20 }, NORTH = { 20, 10 }, FAR = { 10, 10 }, CAPE = { 10, 10 },
  WIDE = { 60, 60 }, WEAST = { 10, 60 }, WNORTH = { 60, 10 },
}
local worlds = {
  TOWN = { { id = "EAST", ox = 20, oy = 0 }, { id = "NORTH", ox = 0, oy = -10 }, { id = "FAR", ox = 30, oy = -40 } },
  EAST = { { id = "TOWN", ox = -20, oy = 0 }, { id = "CAPE", ox = 0, oy = 20 } },
  WIDE = { { id = "WEAST", ox = 60, oy = 0 }, { id = "WNORTH", ox = 0, oy = -10 } },
}
local Snapshot = {}
function Snapshot.world(_, id) return worlds[id] or {} end
function Snapshot.indoor() return false end
function Snapshot.outdoor() return true end
function Snapshot.tileset() return nil end
function Snapshot.edgeColor() return 0, 0, 0 end
function Snapshot.palette() return nil end
function Snapshot.build(_, id)
  local s = sizes[id]
  return { hash = id, W = s[1], H = s[2] }
end
local E3ds = { LEAN = 0.75, seamStep = function() return 0 end }

local stub = setmetatable({}, { __index = function() return function() end end })
local libs = { ChunkMesher = ChunkMesher, MeshPrefetchPolicy = { CURRENT_BODY = 100, DIRECT = 50 },
  Structures = { TREE_TIER = 1 }, Voxel3D = {}, Mat4 = assert(loadfile(ROOT .. "/lib/Mat4.lua"))() }
local ModelTex = { imageData = function(key) return pageData[key] end }
local gen3 = { Snapshot = Snapshot, E3ds = E3ds, ModelTex = ModelTex }
local V = {}
function V.require(name)
  if name == "VoxelState" then
    libs[name] = libs[name] or assert(loadfile(ROOT .. "/lib/VoxelState.lua"))()
  end
  return libs[name] or stub
end
function V.gen3(name) return gen3[name] or stub end
function V.read() return nil end

local Scene = assert(loadfile(ROOT .. "/gen3/Scene.lua"))(V)
local Voxel = V.require("VoxelState")
local game = { data = { maps = { TOWN = {}, EAST = {}, NORTH = {}, FAR = {}, CAPE = {}, WIDE = {}, WEAST = {}, WNORTH = {} } } }

local function frame(id, ctx, camX, camY)
  local b = Scene.bundle(game, id, game.data.maps[id], 4)
  return Scene.prefetch({ game = game, bundle = b, ctx = ctx, camX = camX, camY = camY }), b
end

built.TOWN = true
local ready = frame("TOWN")
check(not ready and Voxel.loading, "a warp keeps the cover while a touching neighbour is unbuilt")
built.EAST = true
ready = frame("TOWN")
check(not ready, "the cover waits for every on-screen touching neighbour")
built.NORTH = true
local b
ready, b = frame("TOWN")
check(ready and not Voxel.loading and b.readyAt ~= nil, "a far neighbour does not hold the cover")

built.TOWN, built.EAST, built.NORTH = true, false, true
Scene.reset()
now = 200
ready = frame("TOWN")
check(not ready, "a new bundle waits again")
now = 200 + Scene.NEIGHBOURS + 0.1
ready = frame("TOWN")
check(ready, "the cover lifts after the neighbour wait runs out")

Scene.reset()
now = 250
built.TOWN, built.EAST, built.NORTH = true, true, true
pages.TOWN = "gate"
for _ = 1, 3 do ready = frame("TOWN") end
check(not ready, "a warp keeps the cover while the root's model page is decoding")
pageData.gate = {}
ready = frame("TOWN")
check(ready, "the cover lifts once the model page is ready")

now = 300
ready = frame("EAST")
check(ready, "walking across a seam into a built map shows it at once")

local view = { vw = 240, vh = 160 }
Voxel.goal = math.rad(Voxel.ANGLES_DEG[5])
local function arrive(cellX, cellY)
  Scene.reset()
  now = now + 10
  built.WIDE, built.WEAST, built.WNORTH = true, false, false
  local r
  for _ = 1, 3 do r = frame("WIDE", view, cellX * 16 + 8 - view.vw / 2, cellY * 16 + 8 - view.vh / 2) end
  return r
end
check(arrive(8, 50), "the cover lifts while off-screen touching neighbours are still building")
check(not arrive(8, 3), "a touching neighbour the arrival camera sees still holds the cover")
check(not arrive(56, 50), "an east neighbour beside the arrival point holds the cover")

Scene.reset()
built.TOWN = "failed"
check(not frame("TOWN") and not Voxel.loading, "terminal failure ends loading without marking ready")

if failed > 0 then
  print(("gen3_scene_ready_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_scene_ready_test: all passed")
