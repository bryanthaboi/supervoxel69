local ROOT = arg[0]:match("^(.*)/tests/[^/]+$")
local now, attempts, meshes, buffers = 0, 0, {}, {}
local threaded, reply, serial = false, nil, 0
local function noop() end
local function tracked(list)
  local o = { releases = 0 }
  function o:release() self.releases = self.releases + 1 end
  list[#list + 1] = o
  return o
end
local function record(failure)
  local data = tracked(buffers)
  data.failure = failure
  return { n = 4, quads = 1, data = data }
end
love = { timer = { getTime = function() return now end }, graphics = {} }
function love.graphics.newMesh(_, data)
  if data.failure == "allocation" then error("allocation") end
  local mesh = tracked(meshes)
  function mesh:setVertexMap()
    if data.failure == "map" then return false end
  end
  return mesh
end
package.loaded["src.render.Assets"] = { register = noop }
local stream = dofile(ROOT .. "/lib/GeometryStream.lua")
stream.indexData = function() return tracked(buffers), "uint16" end
local libs = {
  GeometryStream = stream, Voxel3D = {}, TileShape = { touch = noop }, Structures = { release = noop },
  MeshPrefetchPolicy = dofile(ROOT .. "/lib/MeshPrefetchPolicy.lua"),
  MeshCache = { available = function() return false end, tick = noop, stats = noop },
  BuildBudget = { begin = noop, finish = noop },
  WorkerPool = {
    working = function() return threaded end, start = noop, constrained = noop,
    inFlight = noop, heapKB = noop, workerCount = function() return 1 end,
    capacity = function() return 1 end, submit = function() serial = serial + 1 return serial end,
    poll = function() local r = reply reply = nil return { r } end,
  },
}
local V = { require = function(k) return libs[k] or {} end }
libs.Diag = assert(loadfile(ROOT .. "/lib/Diag.lua"))({ mod = {} })
local runtime = assert(loadfile(ROOT .. "/lib/MeshRuntime.lua"))(V)
libs.MeshRuntime = runtime
local cm = assert(loadfile(ROOT .. "/lib/ChunkMesher.lua"))(V)
local map = { id = "test", voxelSource = { prepare = function() return { module = "test" } end } }
local failed = 0
local function check(ok, name)
  if not ok then failed = failed + 1 print("FAIL " .. name) end
end

function map.voxelSource.buildSync()
  attempts = attempts + 1
  error("sync")
end
cm.get(map, true)
check(cm.jobPending(map.id) and not cm.record(map).built, "sync failure stays unbuilt")
cm.pump()
check(attempts == 1, "backoff")
for _ = 1, 20 do
  now = now + 1
  cm.request(map, true)
  cm.pump()
end
check(attempts == 4 and cm.jobStatus(map.id) == "failed" and not cm.jobPending(map.id), "bounded retries")
function map.voxelSource.buildSync() return { body = record() } end
cm.request(map, true, nil, true, true)
cm.pump()
local good = assert(cm.peek(map, true))
local entry = cm.record(map)
local goodPages = entry.pages
local function failedUpload(records, label)
  runtime.apply(entry, records)
  check(entry.body == good and entry.pages == goodPages and good.releases == 0, label)
end
failedUpload({ ring = record(), body = record("allocation"), grass = record() }, "failed slot preserves old mesh")
failedUpload({ body = { n = 8, quads = 2, pages = { record(), record("map") } } }, "page failure rolls back")
failedUpload({ body = record(), figures = { { rec = record("allocation") } } }, "figure failure rolls back")
for _, m in ipairs(meshes) do check(m == good or m.releases == 1, "staged mesh released once") end
for _, d in ipairs(buffers) do check(d.releases == 1, "staged buffer released once") end

threaded = true
cm.refresh(map.id)
cm.pump()
reply = { gen = serial, mapId = map.id, kind = "error", error = "worker" }
cm.pump()
check(cm.jobPending(map.id) and not entry.built and cm.peek(map, true) == good, "worker failure retains mesh")
now = now + 1
cm.pump()
reply = { gen = serial, mapId = map.id, kind = "done", source = "cache", records = { body = record("map") } }
cm.pump()
check(cm.stats().cached == 0 and cm.jobPending(map.id) and entry.body == good, "failed cache upload")
now = now + 1
cm.pump()
reply = { gen = serial, mapId = map.id, kind = "done", records = { body = record() } }
cm.pump()
check(entry.built and entry.body ~= good and good.releases == 1 and not entry.stale, "successful retry swaps once")
check(entry.ring == false and cm.jobStatus(map.id) == "complete", "absent optional slot succeeds")
assert(failed == 0, failed .. " mesh failure checks failed")
print("mesh failure checks passed")
