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

package.loaded["src.render.Assets"] = { register = function() end, imageData = function() return nil end }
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
      return C.present[key] and ("blob:" .. key) or nil
    end,
    write = function(key, blob) C.written[key] = blob return true end,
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
  }
  local V = {
    require = function(name)
      local s = stubs[name]
      if s == nil then error("no " .. name) end
      return s
    end,
  }
  return assert(loadfile(ROOT .. "/lib/ChunkMesher.lua"))(V)
end

local function map(id) return { id = id } end
local function done(cmd, tag)
  return { kind = "done", gen = cmd.gen, mapId = cmd.mapId, records = { mesh = tag or cmd.mapId } }
end

do
  local pool, cache = newPool(1), newCache()
  local CM = load(pool, cache)
  local A, B = map("NEIGHBOUR"), map("ROOT")
  CM.request(A, true, nil, false, false, 200)
  CM.pump(false)
  local cmdA = pool.last()
  check(cmdA and cmdA.mapId == "NEIGHBOUR", "the neighbour goes to the only worker")
  pool.reply({ kind = "progress", job = cmdA.gen, mapId = "NEIGHBOUR", f = 0.3 })
  CM.request(B, true, nil, true, false, 400)
  CM.pump(false)
  check(pool.cancels[cmdA.gen] == true, "an urgent root cancels a neighbour under the progress line")
  check(#pool.submitted == 1, "nothing else is submitted while the worker is busy")
  CM.pump(false)
  CM.pump(false)
  check(pool.cancelCalls == 1, "a job already being cancelled is not cancelled again")
  pool.reply({ kind = "cancelled", gen = cmdA.gen, mapId = "NEIGHBOUR" })
  CM.pump(false)
  local cmdB = pool.last()
  check(cmdB.mapId == "ROOT", "the urgent root takes the freed worker")
  check(CM.jobPending("NEIGHBOUR"), "the cancelled neighbour stays queued")
  check(CM.stats().cancelled == 1, "the cancel is counted")
  pool.reply(done(cmdB))
  CM.pump(false)
  check(CM.record(B) and CM.record(B).built, "the root mesh is built")
  local cmdA2 = pool.last()
  check(cmdA2.mapId == "NEIGHBOUR" and cmdA2.gen ~= cmdA.gen, "the neighbour is resubmitted")
  pool.reply(done(cmdA2))
  CM.pump(false)
  check(CM.record(A) and CM.record(A).built and CM.record(A).body == "NEIGHBOUR",
        "the cancelled neighbour still ends up built")
  check(not CM.jobPending("NEIGHBOUR") and not CM.jobPending("ROOT"), "no job is left behind")
end

do
  local pool, cache = newPool(1), newCache()
  local CM = load(pool, cache)
  CM.request(map("NEIGHBOUR"), true, nil, false, false, 200)
  CM.pump(false)
  local cmdA = pool.last()
  pool.reply({ kind = "progress", job = cmdA.gen, mapId = "NEIGHBOUR", f = CM.CANCEL_BEFORE })
  CM.request(map("ROOT"), true, nil, true, false, 400)
  CM.pump(false)
  CM.pump(false)
  check(pool.cancelCalls == 0, "a job past the progress line is left to finish")
end

do
  local pool, cache = newPool(1), newCache()
  local CM = load(pool, cache)
  CM.request(map("FIRST"), true, nil, true, false, 400)
  CM.pump(false)
  CM.request(map("SECOND"), true, nil, true, false, 400)
  CM.pump(false)
  check(pool.cancelCalls == 0, "an urgent job is never cancelled for another urgent job")
end

do
  local pool, cache = newPool(1), newCache()
  local CM = load(pool, cache)
  local A = map("NEIGHBOUR")
  CM.request(A, true, nil, false, false, 200)
  CM.pump(false)
  local cmdA = pool.last()
  CM.request(map("ROOT"), true, nil, true, false, 400)
  CM.pump(false)
  check(pool.cancels[cmdA.gen] == true, "the cancel was sent")
  pool.reply(done(cmdA))
  CM.pump(false)
  check(CM.record(A) and CM.record(A).built, "a result that beat the cancel is still applied")
  check(pool.last().mapId == "ROOT", "the root is submitted after the race")
end

do
  local pool, cache = newPool(1), newCache()
  local CM = load(pool, cache)
  local A = map("NEIGHBOUR")
  CM.request(A, true, nil, false, false, 200)
  CM.pump(false)
  local cmdA = pool.last()
  CM.release("NEIGHBOUR")
  check(pool.cancels[cmdA.gen] == true, "releasing a map cancels its build")
  pool.reply({ kind = "cancelled", gen = cmdA.gen, mapId = "NEIGHBOUR" })
  CM.pump(false)
  check(not CM.jobPending("NEIGHBOUR"), "a released map is not rebuilt")
end

do
  local pool, cache = newPool(1), newCache()
  local CM = load(pool, cache)
  local A = map("HOENN")
  A.voxelSource = {
    prepare = function(m) return { mapId = m.id, key = "scene", module = "gen3/Mesher" } end,
  }
  cache.moduleKeys = { "pending", "pending" }
  CM.request(A, true, nil, true, false, 400)
  CM.pump(false)
  CM.pump(false)
  check(#pool.submitted == 0 and CM.jobPending("HOENN"), "a module job waits while its key is pending")
  cache.present["mk:scene"] = true
  CM.pump(false)
  local cmd = pool.last()
  check(cmd and cmd.key == "mk:scene", "the module job is keyed once the tree hash lands")
  check(cmd and cmd.cached == "blob:mk:scene", "a cached gen3 mesh is handed to the worker")
  pool.reply({ kind = "done", gen = cmd.gen, mapId = "HOENN", source = "cache", records = { mesh = "h" },
               key = "mk:scene" })
  CM.pump(false)
  check(CM.record(A).built and CM.stats().cached == 1, "the cached gen3 mesh is applied")
  pool.reply({ kind = "blob", gen = 99, mapId = "HOENN", key = "mk:other", blob = "bytes" })
  CM.pump(false)
  check(cache.written["mk:other"] == "bytes", "a gen3 blob from the worker is written to the cache")
end

do
  local pool, cache = newPool(4), newCache()
  local CM = load(pool, cache)
  fromMapCalls = 0
  local loader = function(id) return map(id) end
  local ids = {}
  for i = 1, 10 do
    ids[i] = "WARM" .. i
    cache.present["key:" .. ids[i]] = true
  end
  for _, id in ipairs(ids) do CM.warm(id, loader) end
  for _ = 1, 12 do CM.pump(false) end
  check(CM.warmPending() == 0 and #pool.submitted == 0, "cached warm jobs never reach a worker")
  check(fromMapCalls == 10, "the first visit snapshots each map once")
  local before = fromMapCalls
  for _, id in ipairs(ids) do CM.warm(id, loader) end
  CM.pump(false)
  check(CM.warmPending() == 0, "a revisit clears every cached warm job in one pump")
  check(fromMapCalls == before, "a revisit snapshots no map (was one per warm job)")
  CM.invalidate("WARM1")
  CM.warm("WARM1", loader)
  CM.pump(false)
  check(fromMapCalls == before + 1, "invalidating a map drops its remembered key")
  cache.present["key:WARM2"] = nil
  CM.warm("WARM2", loader)
  CM.pump(false)
  check(fromMapCalls == before + 2 and pool.last() and pool.last().mapId == "WARM2",
        "an evicted blob is rebuilt, not skipped")
end

print(("%d passed, %d failed (chunk mesher dispatch)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
