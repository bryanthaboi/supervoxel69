local root = arg[0]:match("^(.*)/tests/") or "."
local LIB = os.getenv("SV69_LIB") or (root .. "/lib")
local function digest(_, s)
  local hash = 0
  for i = 1, #s do hash = (hash * 31 + s:byte(i)) % 4294967296 end
  return ("%08x"):format(hash):rep(4)
end
love = { data = { hash = digest, encode = function(_, _, s) return s end } }

local failures = 0
local function check(ok, msg)
  if not ok then
    failures = failures + 1
    print("FAIL " .. msg)
  end
end

local function lib(V)
  local modules = {}
  function V.require(name)
    if not modules[name] then modules[name] = assert(loadfile(LIB .. "/" .. name .. ".lua"))(V) end
    return modules[name]
  end
  return V
end

do
  local src = { ["gen3/RoomFixtures.lua"] = "rooms", ["lib/Structures.lua"] = "s" }
  local mod = {}
  function mod:list(dir)
    local out = {}
    for path in pairs(src) do
      local folder, file = path:match("(.+)/(.+)")
      if folder == dir then out[#out + 1] = file end
    end
    return out
  end
  function mod:info() return { type = "file" } end
  local V = lib({ generation = 3, mod = mod, read = function(path) return src[path] end })
  local mesh = V.require("MeshCache")
  local _, _, deps = mesh.treeHash(mesh.moduleDirs("gen3/main"), true)
  local function key(mapId)
    return deps.mesh({ snapshot = { hash = "same", pair = "p", indoor = true, mapId = mapId } })
  end
  check(key("FR_POKEMON_CENTER_1F") ~= key("FR_VIRIDIAN_POKEMON_CENTER_1F"),
    "two Gen 3 maps with the same layout share one mesh key")
  check(key("RU_ROUTE101") == key("SA_ROUTE101"), "Ruby and Sapphire name the same map differently")
  check(mesh.POOLS and mesh.POOLS.ruby == "rs" and mesh.POOLS.sapphire == "rs" and mesh.POOLS.emerald == "emerald"
    and mesh.POOLS.crystal == "gen2" and mesh.POOLS.leafgreen == "frlg" and mesh.POOLS.yellow == "gen1",
    "version pools")
end

do
  local Snapshot = assert(loadfile(LIB .. "/GeometrySnapshot.lua"))({ require = function() error("no") end })
  local version = "red"
  package.loaded["src.core.GameVersion"] = {
    get = function() return version end, generation = function() return 1 end, fixes = function() return {} end,
  }
  package.loaded["src.render.TileRenderer"] = { voidFill = "trees" }
  local function map(source, sram, header, blocks)
    return { id = "PALLET_TOWN",
      def = { id = "PALLET_TOWN", blocks = { 1, 2 }, source = source, sram = sram },
      tileset = { id = "OVERWORLD", blocks = blocks or { { 0, 1 } }, header = header, source = source } }
  end
  local red = Snapshot.canonical(Snapshot.fromMap(map("ROM:1D:6421", "aa", { 1, 2 })))
  version = "blue"
  local blue = Snapshot.canonical(Snapshot.fromMap(map("ROM:1D:6422", "bb", { 1, 3 })))
  check(red == blue, "ROM provenance or the game version is a mesh input")
  local changed = Snapshot.canonical(Snapshot.fromMap(map("ROM:1D:6422", "bb", { 1, 3 }, { { 0, 2 } })))
  check(changed ~= blue, "tileset blocks are not a mesh input")
end

do
  local src = assert(io.open(root .. "/workers/geometry_worker.lua")):read("*a")
  local body = src:match("function GameVersion%.get%(%)(.-)\nend") or src:match("function GameVersion%.get%(%)(.-) end")
  check(body and body:find("error", 1, true), "worker code can still branch on the game version")
end

print(failures == 0 and "PASS voxel pool keys" or (failures .. " failures (voxel pool keys)"))
os.exit(failures == 0 and 0 or 1)
