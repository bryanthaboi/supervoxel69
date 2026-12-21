local root = arg[0]:match("^(.*)/tests/") or "."
local LIB = os.getenv("SV69_LIB") or (root .. "/lib")
local function noop() end
local function yes() return true end
local function one() return 1 end
local function pixels() return { release = noop } end

love = {}
require("src.core.GameVersion").set("firered")
package.loaded["src.render.Pipelines"] = { level = one }
package.loaded["src.core.game3.map"] = { ensureMidLayout = noop }
package.loaded["src.core.game3.void_fill"] = {}
package.loaded["src.core.game3.tileset_anim"] = {}
package.loaded["src.render.PaletteFX"] = {}
package.loaded["src.render.GbcPalette"] = {}
love.image = { newImageData = pixels }
love.data = { decompress = noop }

local function harness(pool, threaded, read, treeHash)
  local store = { restore = noop, finish = noop, write = noop, bind = noop, migrate = noop }
  function store.read(kind) if kind == "tree" then return "1 1 pixels" end end
  local modules = {
    WorkerPool = pool, QualityMode = { onLevel = noop }, TerrainAtlas = { invalidate = noop },
    ChunkMesher = { threaded = threaded, invalidate = noop, treeTier = one, borderRadius = one },
    MeshCache = { moduleDirs = noop, treeHash = treeHash or one, POOLS = {} }, FullStore = { open = function() return store end },
    Derive = { resetCache = noop }, Windows = { resetMasks = noop }, ModelTex = { resetPages = noop, drain = noop },
    Scene = { reset = noop, source = { prepare = function(map) return { mapId = map.id } end } },
    Snapshot = { indoor = yes, tileset = function() return { midToSlot = {} } end, pristine = function(ts) return ts end,
      build = function()
        return { pair = "room", W = 1, H = 1, w = 1, R = 0, mids = { [0] = 1 } }
      end },
    LayoutVariants = { each = noop },
  }
  local reports = {}
  local function get(name) return modules[name] or {} end
  modules.Diag = assert(loadfile(LIB .. "/Diag.lua"))({ mod = {} })
  local report = modules.Diag.report
  modules.Diag.report = function(kind, detail, ...)
    reports[#reports + 1] = { kind = kind, detail = detail }
    return report(kind, detail, ...)
  end
  local full = assert(loadfile(LIB .. "/FullCache.lua"))({
    generation = 3, require = get, gen3 = get, mod = {}, read = read or one,
  })
  return full, reports, modules.Diag
end

local game = { data = { maps = { ROOM = { midLayout = {} }, HALL = { midLayout = {} } } } }
local failures = 0
local function check(ok, msg)
  if not ok then
    failures = failures + 1
    print("FAIL " .. msg)
  end
end

do
  local alive, jobs = true, 0
  local pool = { lastError = function() return "worker ran out of memory" end, retry = noop }
  function pool.working() return alive end
  function pool.capacity() return alive and 1 or 0 end
  function pool.submit()
    jobs = jobs + 1
    alive = false
    return jobs
  end
  function pool.poll() return {}, alive and nil or {} end
  local full = harness(pool, yes)
  for _ = 1, 50 do
    full.step(game)
    if full.error or full.ready then break end
  end
  check(full.error and full.error:find("geometry workers stopped: worker ran out of memory", 1, true),
    "workers that die between jobs froze the build instead of failing it: " .. tostring(full.error))
end

do
  local spawned, retries = false, 0
  local pool = { capacity = one, poll = function() return {} end }
  function pool.lastError() return spawned and nil or "spawn boom" end
  function pool.retry() retries = retries + 1 spawned = true end
  function pool.working() return spawned end
  local full, reports = harness(pool, function() return spawned end)
  full.current = "FR_FOUR_ISLAND"
  full.step(game)
  check(full.error and full.error:find("geometry workers unavailable: spawn boom", 1, true),
    "the spawn error is not in the cache error: " .. tostring(full.error))
  check(full.current == "Checking files", "a failed install kept the old map as its heading")
  local last = reports[#reports]
  check(last and last.kind == "cache" and type(last.detail) == "table" and last.detail.stage == "Checking files"
    and last.detail.done == 0 and last.detail.total and last.detail.error == full.error,
    "the cache error was logged without its stage and progress")
  full.toggle()
  check(retries == 1 and not full.error, "retry did not reset the worker pool")
end

do
  local alive, jobs, done = true, 0, {}
  local pool = { lastError = noop, retry = noop }
  function pool.working() return alive end
  function pool.capacity() return alive and 1 or 0 end
  function pool.submit()
    jobs = jobs + 1
    done[#done + 1] = { gen = jobs, kind = "done", mapId = "ROOM", blob = "mesh" }
    return jobs
  end
  function pool.poll()
    local out = done
    done = {}
    if #out > 0 then alive = false end
    return out
  end
  local full = harness(pool, function() alive = true return true end)
  for _ = 1, 50 do
    full.step(game)
    if full.error or full.ready then break end
  end
  check(full.ready and not full.error, "a clean worker shutdown between jobs failed the build: " .. tostring(full.error))
end

do
  local pool = { capacity = one, working = yes, poll = function() return {} end, lastError = noop, retry = noop }
  local full, _, Diag = harness(pool, yes, function(path) if path ~= "manifest.json" then return "x" end end)
  full.step(game)
  check(full.error and full.error:find("cannot read manifest.json", 1, true),
    "an unreadable manifest gave an unnamed error: " .. tostring(full.error))
  check((Diag.notice() or ""):find("voxel cache failed", 1, true),
    "a cache failure notice still reads as a drawing failure: " .. tostring(Diag.notice()))
  full = harness(pool, yes, nil, function() return 1, nil, { catalog = "c" } end)
  full.step(game)
  check(full.error and full.error:find("missing layout HALL", 1, true),
    "a missing layout gave an unnamed error: " .. tostring(full.error))
end

do
  local listed = {
    gen3 = { "Mesher.lua", "RoomFixtures.lua" }, lib = {}, workers = {}, data = {},
  }
  local mod = {}
  function mod:list(dir) return listed[dir] end
  function mod:info(path)
    if path == "gen3/RoomFixtures.lua" then return { type = "other" } end
    return { type = "file" }
  end
  love.data.hash = function(_, s) return s end
  love.data.encode = function(_, _, s) return tostring(#s) end
  local V = { generation = 3, mod = mod, read = function() return "src" end }
  function V.require(name)
    if name == "GeometryStream" then return { FORMAT = 1 } end
    if name == "CacheIdentity" then return { new = function() return {} end } end
    return assert(loadfile(LIB .. "/" .. name .. ".lua"))(V)
  end
  local Cache = V.require("MeshCache")
  local ok, err = pcall(Cache.treeHash, { "gen3", "lib", "workers", "data" }, true)
  check(not ok and tostring(err):find("cannot hash gen3/RoomFixtures.lua (other)", 1, true),
    "the tree hash did not name the file it could not read: " .. tostring(err))
end

print(failures == 0 and "PASS full cache failures name their cause" or (failures .. " failures (full cache failures)"))
os.exit(failures == 0 and 0 or 1)
