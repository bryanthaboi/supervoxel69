local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local OCCLUSION = os.getenv("SV69_OCCLUSION") or ROOT .. "/lib/Occlusion.lua"
local VOXEL_SCENE = os.getenv("SV69_VOXEL_SCENE") or ROOT .. "/lib/VoxelScene.lua"
local function noop() end
local function up(fn, key)
  for i = 1, 80 do
    local name, value = debug.getupvalue(fn, i)
    if name == key then return value, i end
    if not name then break end
  end
  error("missing " .. key)
end

local C = assert(loadfile(OCCLUSION))()
assert(type(C.visitMaps) == "function", "Occlusion.visitMaps is missing")

local function tower() return { x0 = 192, x1 = 288, y0 = 0.05, y1 = 164, z0 = 0, z1 = 96.25, baseZ = 0, frontZ = 96 } end
local eye = { 272, 176.6, 307.7 }
local list = { { boxes = {} }, { boxes = { tower() }, ox = 0, oz = 288 } }
for _ = 1, 16 do
  C.beginFrame()
  C.visitMaps(list, eye, 264, 3, 184, false, 1 / 60)
end
assert(C.count == 1, "the neighbour's half of the tower is not cut: " .. C.count)
assert(C.out[1].z0 == 287.75, "the cut is not moved by the neighbour's offset: " .. C.out[1].z0)
assert(math.abs(C.out[1].alpha - C.OPACITY) < 1e-6, "the neighbour's half did not fade in")
local beside = { { boxes = { tower() }, ox = 0, oz = 0 } }
for _ = 1, 16 do
  C.beginFrame()
  C.visitMaps(beside, eye, 264, 3, 184, false, 1 / 60)
end
assert(C.count == 0, "a box beside the player is cut")

love = { timer = { getDelta = function() return 1 / 60 end }, graphics = {} }
local drawn = {}
local Voxel3D = { eye = eye, setCut = noop, cutting = noop, boxVisible = function() return true end }
local ghostPasses = 0
function Voxel3D.beginCutGhost() ghostPasses = ghostPasses + 1 return ghostPasses <= 2 end
function Voxel3D.endCutGhost() end
function Voxel3D.draw(mesh, _, model) drawn[#drawn + 1] = { mesh = mesh, model = model and { unpack(model) } } end
local cutLog = {}
local routeMap = { id = "ROUTE_10_SOUTH", def = { warps = {} } }
local lavender = { id = "LAVENDER_TOWN", def = { warps = {} } }
local cave = { id = "ROCK_TUNNEL", def = { warps = {}, indoor = true } }
local feet = { [routeMap] = {}, [lavender] = { tower() }, [cave] = { tower() } }
local modules = {
  Mat4 = dofile(ROOT .. "/lib/Mat4.lua"),
  Voxel3D = Voxel3D,
  Occlusion = C,
  ChunkMesher = { setPaged = noop },
  Buildings = { footprints = function(m) return feet[m] end, FACADE_THRESHOLD = 2 },
  RuntimeHooks = { isOutdoor = function(def) return not def.indoor end },
  Diag = { cut = function(_, _, _, boxes, _, count) cutLog[#cutLog + 1] = { boxes, count } end },
}
local V = { generation = 2 }
function V.require(name) return modules[name] or {} end
local scene = assert(loadfile(VOXEL_SCENE))(V)
local drawScene = up(scene.render, "drawScene")
local fade = up(drawScene, "fadeBuildings")
local cur = up(fade, "cur")
local _, meIdx = up(fade, "me")
debug.setupvalue(fade, meIdx, { px = 256, py = 176, gh = 3, lift = 0 })
local state = {
  map = routeMap,
  neighbors = { { map = lavender, ox = 0, oy = 288 }, { map = cave, ox = 0, oy = 288 } },
}
cur.nbVisible[1], cur.nbVisible[2] = true, true
for _ = 1, 16 do fade(state) end
local last = cutLog[#cutLog]
assert(C.count == 1 and C.out[1].z0 == 287.75,
  "the scene does not cut the neighbour map's building: " .. C.count)
assert(last[1] == 1 and last[2] == 1, "the cut diagnostics leave out the neighbour's boxes")

local faded = up(drawScene, "drawFaded")
up(faded, "nbMesh")[1] = { { mesh = "LAVENDER_PAGE" } }
cur.terrain, cur.info = {}, {}
cur.nbInfo[1], cur.nbVeil[1] = { atlas = "A" }, 0
faded(state)
local nb = drawn[1]
assert(nb and nb.mesh == "LAVENDER_PAGE" and nb.model and nb.model[12] == 288,
  "the neighbour's faded building is not redrawn see-through")
print("PASS neighbour maps' buildings fade and redraw see-through behind the player")
