local root = arg[1] or arg[0]:match("^(.*)/tests/") or "."
local function one() return 1 end
local function noop() end
local function digest(_, s)
  local hash = 0
  for i = 1, #s do hash = (hash * 31 + s:byte(i)) % 4294967296 end
  return ("%08x"):format(hash):rep(4)
end
love = { data = { hash = digest, encode = function(_, _, s) return s end } }
require("src.core.GameVersion").set("red")
package.loaded["src.render.Pipelines"] = { level = one }
local pixels, prepared = "indices", 0
package.loaded["src.render.Assets"] = { image = one, imageData = function(path)
  return { getString = function() return path == "FOREST" and pixels or "fixed" end }
end }
package.loaded["src.world.Map"] = { new = function(def, tileset) return { id = def.id, def = def, tileset = tileset } end }
package.loaded["src.render.TileRenderer"] = {}
local files, cache = {}, {}
function cache:read(path) return files[path] end
function cache:write(path, value) files[path] = value return true end
function cache:delete(path) files[path] = nil end
local src = { ["lib/Gen12Trees.lua"] = "tree", ["lib/Structures.lua"] = "shared",
  ["data/voxel_heights.lua"] = "initial" }
local heights = { tilesets = { LOBBY = {}, FOREST = { trees = {} } },
  buildings = { LOBBY = { { parts = { { rise = 3 } } } } } }
local mod = { cache = cache }
function mod:list(dir)
  local out = {}
  for path in pairs(src) do
    local folder, file = path:match("(.+)/(.+)")
    if folder == dir then out[#out + 1] = file end
  end
  return out
end
function mod:info() return { type = "file" } end
local maps, tilesets = {}, {}
for id, set in pairs({ A = "LOBBY", B = "LOBBY", C = "FOREST" }) do
  maps[id] = { id = id, tileset = set, blocks = { 1 }, width = 1, height = 1 }
  tilesets[set] = { id = set, image = set, walkable = {} }
end
local game = { data = { maps = maps, tilesets = tilesets } }
local tier = "full"
local function run(expected, ids, sets, force)
  local V = { generation = 1, mod = mod, data = function() return heights end,
    read = function(path) return src[path] or path end }
  local finished, built, n = {}, {}, 0
  local pool = { capacity = one, working = one }
  function pool.poll()
    local results = finished
    finished = {}
    return results
  end
  function pool.submit(cmd)
    n = n + 1
    built[n] = cmd.mapId
    finished[#finished + 1] = { gen = n, kind = "done", mapId = cmd.mapId, blob = cmd.key }
    return n
  end
  local modules = {
    WorkerPool = pool, QualityMode = { onLevel = noop }, Structures = {}, SettingsFeature = {},
    DayNight = {}, TerrainAtlas = { invalidate = noop, key = one, prewarm = noop },
    ChunkMesher = { threaded = one, invalidate = noop, treeTier = function() return tier end,
      borderRadius = one, prepare = function(_, map)
        prepared = prepared + 1
        return { mapId = map.id, snapshot = { map = map.def, tileset = map.tileset },
          pixels = { getString = function() return map.id == "C" and pixels or "fixed" end } }
      end },
  }
  function V.require(name)
    if not modules[name] then modules[name] = assert(loadfile(root .. "/lib/" .. name .. ".lua"))(V) end
    return modules[name]
  end
  local full = V.require("FullCache")
  if ids or sets then full.target(ids, sets, force) end
  for _ = 1, 50 do
    full.step(game)
    assert(not full.error, full.error)
    if full.ready then break end
  end
  assert(full.ready)
  local actual = table.concat(built)
  assert(actual == expected, "expected [" .. expected .. "] built [" .. actual .. "]")
  return full
end

local function scenario(name, test)
  if arg[2] and arg[2] ~= name then return end
  files = {}
  run("ABC")
  test()
  print("PASS", name)
end

scenario("prop", function()
  heights.buildings.LOBBY[1].parts[1].rise = 7
  src["data/voxel_heights.lua"] = "changed"
  run("AB")
end)
scenario("unchanged", function()
  prepared = 0
  run("")
  assert(prepared == 0, "an unchanged cache was walked map by map: " .. prepared)
  src["data/voxel_heights.lua"] = "format only"
  run("")
end)
scenario("builder", function()
  src["lib/Gen12Trees.lua"] = "tree2"
  run("C")
  src["lib/Structures.lua"] = "shared2"
  run("ABC")
end)
scenario("target", function()
  local index = assert(files["full/red/index"])
  assert(run("A", "A", nil, true).maps == 1)
  assert(run("AB", nil, "LOBBY", true).maps == 2)
  assert(files["full/red/index"] == index)
  run("")
  heights.tilesets.LOBBY.wall = { 12 }
  src["data/voxel_heights.lua"] = "wall"
  run("A", "A")
  run("B")
  assert(not files["full/red/targets"])
  local count = 0
  for path in pairs(files) do
    if path ~= "sv69-diag.txt" then count = count + 1 end
  end
  assert(count == 4)
  assert(not pcall(run, "", "UNKNOWN"))
  files = {}
  run("C", "C")
  assert(not files["full/red/index"])
  run("AB")
end)
scenario("inputs", function()
  maps.A.blocks[1] = 2
  run("A")
  pixels = "new"
  run("C")
  tier = "stack"
  run("ABC")
end)

if not arg[2] or arg[2] == "gba" then
  local V = { generation = 3, mod = mod, read = function(path) return src[path] end }
  local modules = {}
  function V.require(name)
    if not modules[name] then modules[name] = assert(loadfile(root .. "/lib/" .. name .. ".lua"))(V) end
    return modules[name]
  end
  local mesh = V.require("MeshCache")
  local Store = V.require("FullStore")
  local function open(room, hash)
    src["gen3/RoomFixtures.lua"] = room
    local revision, _, deps = mesh.treeHash(mesh.moduleDirs("gen3/main"), true)
    local store = Store.open(cache, "firered", revision, deps.catalog)
    for _, id in ipairs({ "room", "road" }) do
      local snap = { hash = id == "room" and "inside" or hash, indoor = id == "room" }
      store.bind("mesh", id, deps.mesh({ snapshot = snap }))
    end
    return store
  end
  local a = open("v1", "a")
  a.write("mesh", "road", "outside")
  a.write("mesh", "room", "inside")
  a.finish()
  assert(open("v1", "a").restore(noop))
  local b = open("v2", "a")
  assert(not b.restore(noop))
  assert(b.read("mesh", "road") == "outside" and not b.read("mesh", "room"))
  b.write("mesh", "room", "new")
  b.finish(true)
  assert(not open("v1", "a").restore(noop))
  assert(not open("v2", "b").read("mesh", "road"))
  print("PASS scoped room fixture and partial replacement")
end
