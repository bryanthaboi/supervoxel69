local root = arg[1] or arg[0]:match("^(.*)/tests/") or "."
local function noop() end
local function map(id, palette)
  return { id = id, def = { environment = "TOWN", palette = palette } }
end

local town, cave, route = map("town"), map("cave", "PALETTE_DARK"), map("route")
local env = {}
local data = { environments = { TOWN = env }, bg = {}, objects = {} }
for i, time in ipairs({ "MORN", "DAY", "NITE", "DARK" }) do
  data.bg[i] = { { i, 0, 0 }, { i, 1, 0 }, { i, 2, 0 }, { i, 3, 0 } }
  env[time], data.objects[time] = {}, {}
  for slot = 1, 8 do
    env[time][slot], data.objects[time][slot] = i, data.bg[i]
  end
end
local world = { map = town, daytime = "MORN", clockHour = 12, palettes = data, flickerPhase = 1 }
local npc = { px = 0, py = 0, pose = function() return nil, 0, 0 end }
local state = {
  voidClock = world, map = town, camera = { x = 0, y = 0 },
  neighbors = { { map = cave } }, ghosts = { { npc = npc, map = route, ox = 0, oy = 0 } },
}
local bound = {}
local modules = {
  Mat4 = dofile(root .. "/lib/Mat4.lua"),
  GoldAtlas = assert(loadfile(root .. "/lib/GoldAtlas.lua"))({}),
  ChunkMesher = { setPaged = noop },
  TileShape = { groundAt = noop },
  RuntimeHooks = { isOutdoor = noop },
  TerrainAtlas = { setClock = noop, borderColor = noop,
    bind = function(_, m, _, bundle) bound[m] = bundle end },
  VoxAssets = { texture = noop },
  DayNight = { blobAlpha = noop, tint = noop, isCanopy = noop },
  MapAtmos = { fogFor = noop },
  Voxel3D = { setEdge = noop, setEdgeBox = noop, beginScene = noop },
  ActorCards = { of = noop },
}
local scene = assert(loadfile(root .. "/lib/VoxelScene.lua"))({
  generation = 2, require = function(name) return modules[name] or {} end,
})
scene.prefetch = function() return {} end
local function draw()
  bound = {}
  scene.render(state, 160, 144, 160, 144)
end

draw()
assert(bound[town].bg[1][1][1] == 1 and bound[route].obj[1][1][1] == 1)
assert(bound[cave].bg[5][1][1] == 1)
world.map, state.map, state.neighbors = cave, cave, {}
world.daytime = require("src.world.gen2.Palettes").daytimeFor(cave.def, world.clockHour, world.flashUsed)
draw()
assert(bound[cave].bg[5][1][1] == 4 and bound[cave].bg[5][1][2] == 0)
world.flickerPhase = 2
draw()
assert(bound[cave].bg[5][1][2] == 1)
world.flashUsed = true
world.daytime = require("src.world.gen2.Palettes").daytimeFor(cave.def, world.clockHour, world.flashUsed)
route.superVoxelAtlasWant = { world = { clockHour = 6, palettes = data } }
draw()
assert(bound[route].obj[1][1][1] == 3)
assert(bound[cave].bg[5][1][1] == 3 and bound[cave].bg[5][1][2] == 0)
print("PASS live Gen 2 scene palettes for current, neighbor and ghost maps")
