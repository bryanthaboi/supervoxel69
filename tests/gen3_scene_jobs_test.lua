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
local released = {}
local ChunkMesher = {}
function ChunkMesher.record(job)
  if not built[job.mapId] then return nil end
  return { built = true, decisions = {} }
end
function ChunkMesher.request() end
function ChunkMesher.release(id) released[#released + 1] = id end
function ChunkMesher.refresh() end
function ChunkMesher.demote() end
function ChunkMesher.pages() return nil end

local sizes = {
  TOWN = { 20, 20 }, EAST = { 10, 20 }, NORTH = { 20, 10 }, FAR = { 10, 10 }, CAPE = { 10, 10 }, HOUSE = { 8, 8 },
}
for i = 1, 8 do sizes["M" .. i] = { 10, 10 } end
for _, id in ipairs({ "BIG", "BN", "BS", "BE", "BW" }) do sizes[id] = { 10, 10 } end
local worlds = {
  TOWN = { { id = "EAST", ox = 20, oy = 0 }, { id = "NORTH", ox = 0, oy = -10 }, { id = "FAR", ox = 30, oy = -40 } },
  EAST = { { id = "TOWN", ox = -20, oy = 0 }, { id = "CAPE", ox = 0, oy = 20 } },
}
for i = 1, 8 do worlds["M" .. i] = { { id = "M" .. (i % 8 + 1), ox = 10, oy = 0 } } end
worlds.BIG = { { id = "BN", ox = 0, oy = -10 }, { id = "BS", ox = 0, oy = 10 }, { id = "BE", ox = 10, oy = 0 },
  { id = "BW", ox = -10, oy = 0 } }

local builds, lazyCalls = {}, {}
local Snapshot = {}
function Snapshot.world(_, id) return worlds[id] or {} end
function Snapshot.indoor(def) return def and def.indoor or false end
function Snapshot.outdoor(def) return not (def and def.indoor) end
function Snapshot.tileset() return nil end
function Snapshot.edgeColor() return 0, 0, 0 end
function Snapshot.palette() return nil end
function Snapshot.pairOf(def) return def and def.pair end
function Snapshot.build(_, id, _, lazy)
  builds[#builds + 1] = id
  if lazy then lazyCalls[#lazyCalls + 1] = id end
  local s = sizes[id]
  local def = { indoor = id == "HOUSE" }
  return { hash = id, W = s[1], H = s[2], e3ds = "blob:" .. id, mapId = id,
    outdoor = not def.indoor, indoor = def.indoor }
end

local lifts, shifts = 0, 0
local E3ds = { LEAN = 0.75, seamStep = function() return 0 end }
function E3ds.parse(blob) return { base = 0, blob = blob } end
function E3ds.liftAt(_, x, z) lifts = lifts + 1 return x * 0.01 + z * 0.001 end
function E3ds.shiftAt(_, x, z) shifts = shifts + 1 return x * 0.002 - z * 0.003 end

local Actors = { CARD_HEIGHT = 2 }
function Actors.deck() return nil end
function Actors.cardPush(P, x, z, halfW, height, base) return E3ds.liftAt(P, x, z, base) * 0 end
function Actors.modelPush() return 0 end
local Map = { pinnedPairs = nil }
function Actors.module(name)
  if name == "src.core.game3.map" then return Map end
  return nil
end

local stub = setmetatable({}, { __index = function() return function() end end })
local libs = { ChunkMesher = ChunkMesher, MeshPrefetchPolicy = { CURRENT_BODY = 100, DIRECT = 50, DISTANT = 1, CURRENT_RING = 90 },
  Structures = { TREE_TIER = 1 } }
local gen3 = { Snapshot = Snapshot, E3ds = E3ds, Actors = Actors,
  ModelTex = { imageData = function() return nil end } }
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
local game = { data = { maps = {} } }
for id in pairs(sizes) do
  game.data.maps[id] = { pair = "pair_" .. id, indoor = id == "HOUSE", midLayout = { _revision = 0 } }
end

local function fresh(...) return (Scene.placeFresh or Scene.placeAt)(...) end

local function frame(id, R)
  local b = Scene.bundle(game, id, game.data.maps[id], R or 4)
  b.game = game
  return Scene.prefetch({ game = game, bundle = b }), b
end

local function has(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

for id in pairs(sizes) do built[id] = true end

local _, b = frame("TOWN")
frame("TOWN")
frame("TOWN")
local a1, a2 = Scene.placeAt(100, 100, 0, 0.5, 2)
local before = lifts
local b1, b2 = Scene.placeAt(100, 100, 0, 0.5, 2)
check(lifts == before, "a second placeAt with the same arguments does not run E3ds.liftAt again")
check(a1 == b1 and a2 == b2, "the memo returns the same height and shift")
local f1, f2 = fresh(100, 100, 0, 0.5, 2)
check(f1 == b1 and f2 == b2, "placeFresh agrees with the memo")
before = lifts
Scene.placeAt(100.01, 100, 0, 0.5, 2)
check(lifts > before, "a different exact position recomputes")
b.entries[1].lift = 0.5
before = lifts
local c1 = Scene.placeAt(100, 100, 0, 0.5, 2)
check(lifts > before and c1 == fresh(100, 100, 0, 0.5, 2), "a lift change drops the memo")
b.entries[1].job.snap = Snapshot.build(game, "TOWN", 4)
b.entries[1].job.snap.hash = "TOWN2"
before = lifts
local d1, d2 = Scene.placeAt(100, 100, 0, 0.5, 2)
local e1, e2 = fresh(100, 100, 0, 0.5, 2)
check(lifts > before and d1 == e1 and d2 == e2, "a new snapshot drops the memo")
game.data.maps.TOWN.midLayout._revision = 1
before = lifts
Scene.placeAt(100, 100, 0, 0.5, 2)
check(lifts > before, "a layout revision drops the memo")
before = lifts
Scene.placeAt(100, 100, 1, 0.5, 2)
check(lifts > before, "a different elevation recomputes")

Scene.reset()
released = {}
frame("TOWN", 24)
frame("TOWN", 24)
released = {}
frame("TOWN", 8)
local all24 = true
for _, id in ipairs({ "TOWN#24", "EAST#24", "NORTH#24", "FAR#24" }) do
  if not has(released, id) then all24 = false end
end
check(all24, "a tier change releases every job of the old radius")

Scene.reset()
local maxJobs = 0
for i = 1, 8 do
  frame("M" .. i)
  frame("M" .. i)
  local n = Scene.stats().held or math.huge
  if n > maxJobs then maxJobs = n end
end
check(maxJobs <= 2 + Scene.KEEP, ("held jobs stay within bundle plus KEEP (max %d)"):format(maxJobs))

Scene.reset()
for _ = 1, 6 do frame("BIG") end
frame("HOUSE")
frame("HOUSE")
builds, released = {}, {}
frame("BIG")
frame("BIG")
check(#builds == 0 and not has(released, "BIG#4"),
  ("a door trip out of a five-map bundle and back rebuilds nothing (%d builds)"):format(#builds))
Scene.reset()
for _ = 1, 6 do frame("TOWN") end
for _ = 1, 4 do frame("EAST") end
builds, released = {}, {}
frame("TOWN")
frame("TOWN")
check(#builds == 0 and not has(released, "TOWN#4"), "walking TOWN, EAST, TOWN rebuilds nothing")

Scene.reset()
builds, lazyCalls = {}, {}
Map.pinnedPairs = nil
frame("TOWN")
frame("TOWN")
frame("TOWN")
check(#lazyCalls == 0, "without Map.pinnedPairs no build is lazy")

Scene.reset()
Map.pinnedPairs = {}
now = 500
builds, lazyCalls = {}, {}
frame("TOWN")
local perFrame = { #builds }
local count = #builds
for _ = 1, 3 do
  frame("TOWN")
  perFrame[#perFrame + 1] = #builds - count
  count = #builds
end
check(perFrame[1] <= 2 and perFrame[2] <= 1 and perFrame[3] <= 1,
  "no frame builds more than one neighbour snapshot (" .. table.concat(perFrame, ",") .. ")")
local pinsOk = true
for _, id in ipairs({ "TOWN", "EAST", "NORTH", "FAR" }) do
  if Map.pinnedPairs["pair_" .. id] ~= now then pinsOk = false end
end
check(pinsOk, "every bundle entry's pair is pinned with the current time")
check(has(lazyCalls, "EAST") and not has(lazyCalls, "TOWN"), "neighbours build lazily, the root does not")

Scene.reset()
builds = {}
local realBuild = Snapshot.build
local fail = { EAST = true }
Snapshot.build = function(g, id, R, lazy)
  builds[#builds + 1] = id
  if fail[id] then return nil end
  return realBuild(g, id, R, lazy)
end
frame("TOWN")
frame("TOWN")
local cur = Scene.current()
local north
for _, e in ipairs(cur.entries) do if e.job.mapId == "NORTH" then north = e end end
check(north and north.job.snap ~= nil, "a neighbour waiting for its tileset does not hold back the next one")
Snapshot.build = realBuild
Map.pinnedPairs = nil

Scene.reset()
frame("M1")
frame("M1")
local stale = Scene.current().entries[1].job
for i = 2, 7 do
  frame("M" .. i)
  frame("M" .. i)
end
released = {}
check(Scene.current().byId[stale.id] == nil and stale.snap == nil,
  "a job trimmed out of the recent window drops its snapshot")
local okData, data = pcall(Scene.dataOf, stale)
check(okData and data == nil and stale.parsed == nil, "a released job read through a stale reference yields no data")
local okTs = pcall(Scene.tilesetFor, stale)
local okTree = pcall(Scene.treeTexture, stale)
check(okTs and okTree, "a released job read through a stale reference does not throw")
local okNil = pcall(Scene.dataOf, nil) and pcall(Scene.tilesetFor, nil) and pcall(Scene.treeTexture, nil)
check(okNil, "a lookup with no job does not throw")
frame("M1")
frame("M1")
check(Scene.current().entries[1].job ~= stale and Scene.current().entries[1].job.snap ~= nil,
  "coming back after a release builds a fresh job")

if failed > 0 then
  print(("gen3_scene_jobs_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_scene_jobs_test: all passed")
