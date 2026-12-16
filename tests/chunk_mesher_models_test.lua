local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "mods/supervoxel69"

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL " .. msg)
  end
end

package.loaded["src.render.Assets"] = { register = function() end, imageData = function(path) return path and { getPixel = function() return 0, 0, 0, 1 end, path = path } or nil end }
package.loaded["src.core.GameVersion"] = { get = function() return "red" end, generation = function() return 1 end }
package.loaded["src.core.Game"] = {}

local GeometrySnapshot = assert(loadfile(ROOT .. "/lib/GeometrySnapshot.lua"))({
  require = function(name) error("unexpected snapshot dependency: " .. name) end,
})

local function newPool(slots)
  local P = { slots = slots, nextGen = 0, flight = {}, submitted = {}, cancels = {}, cancelCalls = 0, out = {} }
  local function count()
    local n = 0
    for _ in pairs(P.flight) do n = n + 1 end
    return n
  end
  P.api = {
    working = function() return true end,
    start = function() return true end,
    constrained = function() return false end,
    workerCount = function() return P.slots end,
    capacity = function() return P.slots - count() end,
    inFlight = function() return count() end,
    heapKB = function() return 0 end,
    submit = function(cmd)
      P.nextGen = P.nextGen + 1
      cmd.gen = P.nextGen
      P.flight[P.nextGen] = cmd
      P.submitted[#P.submitted + 1] = cmd
      return P.nextGen
    end,
    cancel = function(gen)
      P.cancelCalls = P.cancelCalls + 1
      if not P.flight[gen] or P.cancels[gen] then return false end
      P.cancels[gen] = true
      return true
    end,
    cancelling = function(gen) return P.cancels[gen] == true end,
    poll = function()
      local out = P.out
      P.out = {}
      for _, res in ipairs(out) do
        if res.kind ~= "progress" and res.gen then
          P.flight[res.gen] = nil
          P.cancels[res.gen] = nil
        end
      end
      return out, {}
    end,
  }
  function P.reply(res) P.out[#P.out + 1] = res end
  function P.last() return P.submitted[#P.submitted] end
  return P
end

local function newCache()
  local C = { present = {}, reads = 0, moduleKeys = {}, written = {} }
  C.api = {
    available = function() return true end,
    key = function(snapshot) return "key:" .. tostring(snapshot.id) end,
    has = function(key) return C.present[key] == true end,
    read = function(key)
      C.reads = C.reads + 1
      return C.present[key] and (C.written[key] or ("blob:" .. key)) or nil
    end,
    write = function(key, blob)
      C.written[key] = blob
      C.present[key] = true
      return true
    end,
    identity = { pixelHash = function() return "px" end },
    tick = function() return false end,
    stats = function() return {} end,
    treeHash = function() return "tree" end,
    moduleDirs = function() return {} end,
    moduleKey = function(cmd)
      local nxt = table.remove(C.moduleKeys, 1)
      if nxt == "pending" then return nil, "pending" end
      return nxt or ("mk:" .. tostring(cmd.key))
    end,
  }
  return C
end

local fromMapCalls = 0

local function load(pool, cache)
  local MeshPrefetchPolicy = assert(loadfile(ROOT .. "/lib/MeshPrefetchPolicy.lua"))()
  MeshPrefetchPolicy.masks = function() return {} end
  local Snapshot = setmetatable({
    fromMap = function(map)
      fromMapCalls = fromMapCalls + 1
      return { id = map.id, derived = { gen = 1 } }
    end,
    borderColor = function() return { 0, 0, 0 } end,
    derived = function() return {} end,
  }, { __index = GeometrySnapshot })
  local stubs = {
    Structures = { TREE_TIER = 2, release = function() end, invalidate = function() end },
    TileShape = { touch = function() end },
    VoxAssets = { BUDGET = 1, setBudget = function() end },
    Voxel3D = { FACE_SHADE = { 1, 1, 1, 1, 1, 1 }, FACE_CORNERS = true },
    BuildBudget = { begin = function() end, finish = function() end },
    MeshCache = cache.api,
    MeshRuntime = {
      SLOTS = { "body", "ring" },
      stage = function(records) return { records = records, nextSlot = 1, nextFig = 1 } end,
      step = function() return 1, true end,
      commit = function(e, st) e.body = st.records.mesh end,
      discard = function() end,
      releaseEntry = function() end,
      pages = function() return nil end,
    },
    GeometryBuilder = { DEFAULT_BORDER = 8, MAX_BORDER = 16 },
    GeometryProfile = { TIERS = { [1] = true, [2] = true }, capture = function() return { tier = 2 } end },
    GeometrySnapshot = Snapshot,
    MeshPrefetchPolicy = MeshPrefetchPolicy,
    WorkerPool = pool.api,
    Buildings = { modelBodies = function() return { "bodyA", "bodyB" } end },
    CacheIdentity = { md5 = function(s) return "md5(" .. s .. ")" end },
  }
  local V = {
    read = function(rel) return rel == "lib/Buildings.lua" and "source" or nil end,
    require = function(name)
      local s = stubs[name]
      if s == nil then error("no " .. name) end
      return s
    end,
  }
  return assert(loadfile(ROOT .. "/lib/ChunkMesher.lua"))(V)
end

local function map(id) return { id = id, tileset = { image = "atlas.png" } } end

local function keyOf(body) return "md5(md5(source)|px|" .. body .. ")" end

do
  local pool, cache = newPool(1), newCache()
  local CM = load(pool, cache)
  CM.request(map("CITY"), true, nil, true, false, 400)
  CM.pump(false)
  local cmd = pool.last()
  check(cmd and cmd.modelSalt == "md5(source)|px", "a Gen 1/2 build command carries the model salt")
  for i = 1, 5 do
    pool.reply({ kind = "blob", gen = cmd.gen, mapId = "CITY", key = "m" .. i, blob = "model" .. i, model = true })
  end
  pool.reply({ kind = "blob", gen = cmd.gen, mapId = "CITY", key = "mesh", blob = "meshblob" })
  CM.pump(false)
  check(cache.written.mesh == "meshblob", "a map mesh blob is still written in the frame it arrives")
  local modelWrites = 0
  for k in pairs(cache.written) do if k:sub(1, 1) == "m" and k ~= "mesh" then modelWrites = modelWrites + 1 end end
  check(modelWrites <= 1, ("model blobs are written at most one per pump (%d in the first pump)"):format(modelWrites))
  for _ = 1, 6 do CM.pump(false) end
  local all = true
  for i = 1, 5 do if cache.written["m" .. i] ~= "model" .. i then all = false end end
  check(all, "every queued model blob is written within a few pumps")
end

do
  local pool, cache = newPool(2), newCache()
  local CM = load(pool, cache)
  CM.request(map("CITY"), true, nil, true, false, 400)
  CM.pump(false)
  local first = pool.last()
  check(first.models and next(first.models) == nil, "no stored models are sent before any exist")
  pool.reply({ kind = "blob", gen = first.gen, mapId = "CITY", key = keyOf("bodyA"), blob = "A", model = true })
  pool.reply({ kind = "blob", gen = first.gen, mapId = "CITY", key = keyOf("bodyB"), blob = "B", model = true })
  CM.pump(false)
  CM.request(map("TOWN"), true, nil, true, false, 400)
  CM.pump(false)
  local second = pool.last()
  check(second.mapId == "TOWN" and second.models and second.models[keyOf("bodyA")] == "A"
        and second.models[keyOf("bodyB")] == "B",
        "a model still waiting for its write is attached to the next build")
end

print(("%d passed, %d failed (chunk mesher models)"):format(passed, failed))
if failed > 0 then os.exit(1) end
