local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "mods/supervoxel69"
local bit = require("bit")

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL " .. msg)
  end
end

local function fnv(s, basis)
  local h = basis
  for i = 1, #s do
    h = bit.bxor(h, s:byte(i))
    h = bit.tobit(h * 16777619 % 4294967296)
  end
  return bit.tohex(h)
end

_G.love = {
  data = {
    hash = function(_, s) return fnv(s, -2128831035) .. fnv(s, 84696351) .. fnv(s:reverse(), 7) end,
    encode = function(_, _, s) return s end,
  },
}

local GeometryStream = assert(loadfile(ROOT .. "/lib/GeometryStream.lua"))()
local GeometrySnapshot = assert(loadfile(ROOT .. "/lib/GeometrySnapshot.lua"))({
  require = function(name) error("unexpected snapshot dependency: " .. name) end,
})

local files = {
  ["gen3/Mesher.lua"] = "mesher v1",
  ["gen3/Lighting.lua"] = "lighting v1",
  ["gen3/fix/route_119.lua"] = "fix v1",
  ["lib/ChunkMesher.lua"] = "chunk v1",
  ["lib/GeometryStream.lua"] = "stream v1",
  ["workers/geometry_worker.lua"] = "worker v1",
  ["data/voxel_heights.lua"] = "heights v1",
  ["assets/vox/tree_a.vox"] = string.rep("A", 300),
}

local function children(rel)
  local seen, names = {}, {}
  local prefix = rel .. "/"
  for path in pairs(files) do
    if path:sub(1, #prefix) == prefix then
      local name = path:sub(#prefix + 1):match("^[^/]+")
      if not seen[name] then
        seen[name] = true
        names[#names + 1] = name
      end
    end
  end
  table.sort(names)
  return names
end

local mod = {}
function mod:list(rel) return children(rel) end
function mod:info(rel)
  if files[rel] then return { type = "file", size = #files[rel] } end
  if #children(rel) > 0 then return { type = "directory" } end
  return nil
end

local function cacheStore()
  local blobs, writes = {}, {}
  local cache = {}
  function cache:read(rel) return blobs[rel] end
  function cache:write(rel, bytes)
    blobs[rel] = bytes
    writes[#writes + 1] = rel
    return true
  end
  function cache:delete(rel) blobs[rel] = nil return true end
  function cache:exists(rel) return blobs[rel] ~= nil end
  function cache:info(rel) return blobs[rel] and { size = #blobs[rel] } or nil end
  return cache, blobs, writes
end

local function load(cache)
  local identity = assert(loadfile(ROOT .. "/lib/CacheIdentity.lua"))({
    require = function() return GeometrySnapshot end,
    read = function(rel) return files[rel] end,
    data = function() return {} end,
  })
  mod.cache = cache
  local V = {
    require = function(name)
      if name == "GeometryStream" then return GeometryStream end
      if name == "CacheIdentity" then return identity end
      if name == "GeometrySnapshot" then return GeometrySnapshot end
      error("no " .. name)
    end,
    read = function(rel) return files[rel] end,
    mod = mod,
  }
  return assert(loadfile(ROOT .. "/lib/MeshCache.lua"))(V)
end

local game = "firered"
package.loaded["src.core.GameVersion"] = { get = function() return game end }

local function cmd(over)
  local c = {
    module = "gen3/Mesher",
    key = "scene-key-1",
    snapshot = { mapId = "FR_CELADON_CITY", treeTier = 2, rse = false, sun = 1,
                 e3ds = string.rep("E", 400), border = { 8, 8, 8, 8 } },
    faceShade = { 1, 0.9, 0.8, 0.7, 0.6, 0.5 },
    faceCorners = true,
    paged = false,
  }
  for k, v in pairs(over or {}) do c[k] = v end
  return c
end

local MeshCache = load(cacheStore())
check(type(MeshCache.moduleKey) == "function", "MeshCache.moduleKey exists")
if type(MeshCache.moduleKey) ~= "function" then
  print(("%d passed, %d failed (gen3 module key)"):format(passed, failed))
  os.exit(1)
end

local function keyNow(over)
  local fresh = load(cacheStore())
  return fresh.moduleKey(cmd(over))
end

local base = keyNow()
check(type(base) == "string" and #base > 0, "a module job gets a key")
check(keyNow() == base, "the key is stable")
check(MeshCache.moduleKey({ module = "gen3/Mesher" }) == nil, "no scene key means no cache key")

for path in pairs(files) do
  local old = files[path]
  files[path] = old .. "!"
  check(keyNow() ~= base, "changing " .. path .. " changes the key")
  files[path] = old
end
check(keyNow() == base, "the key returns when the files do")
files["gen3/fix/route_120.lua"] = "fix new"
check(keyNow() ~= base, "a new fix file changes the key")
files["gen3/fix/route_120.lua"] = nil
files["src/unrelated.lua"] = "x"
check(keyNow() == base, "files outside the module trees do not change the key")
files["src/unrelated.lua"] = nil

check(keyNow({ key = "scene-key-2" }) ~= base, "the scene key reaches the key")
local snap = cmd().snapshot
snap.treeTier = 3
check(keyNow({ snapshot = snap }) ~= base, "the tree tier reaches the key")
snap = cmd().snapshot
snap.sun = 2
check(keyNow({ snapshot = snap }) ~= base, "the sun bucket reaches the key")
snap = cmd().snapshot
snap.e3ds = string.rep("E", 399) .. "F"
check(keyNow({ snapshot = snap }) ~= base, "every byte of a long snapshot string reaches the key")
snap = cmd().snapshot
snap.border = { 8, 8, 8, 9 }
check(keyNow({ snapshot = snap }) ~= base, "a flat snapshot table reaches the key")
check(keyNow({ faceShade = { 1, 0.9, 0.8, 0.7, 0.6, 0.4 } }) ~= base, "face shade reaches the key")
check(keyNow({ faceCorners = false }) ~= base, "face corners reach the key")
check(keyNow({ paged = true }) ~= base, "paging reaches the key")
check(keyNow({ module = "gen3/Other" }) ~= base, "the module name reaches the key")
game = "emerald"
check(keyNow() ~= base, "the game reaches the key")
game = "firered"

local cache, blobs = cacheStore()
local session1 = load(cache)
local k1 = session1.moduleKey(cmd())
check(session1.write(k1, "mesh-v1"), "a gen3 mesh is written")
session1.flush()
check(load(cache).read(k1) == "mesh-v1", "the next session reads the mesh back")
files["gen3/Lighting.lua"] = "lighting v2"
local session2 = load(cache)
local k2 = session2.moduleKey(cmd())
check(k2 ~= k1 and session2.read(k2) == nil, "after a lighting edit the old mesh is a miss")
files["gen3/Lighting.lua"] = "lighting v1"
check(blobs[session1.pathFor(k1)] == "mesh-v1", "the stale blob is left for eviction, not served")

local pending = load(cacheStore())
local box = {}
love.thread = {
  newThread = function() return { start = function() return true end, getError = function() return nil end } end,
  getChannel = function() return { clear = function() end, pop = function() return table.remove(box, 1) end } end,
}
mod.path = "/mods/supervoxel69"
local k, why = pending.moduleKey(cmd())
check(k == nil and why == "pending", "a hash still in flight reports pending")
box[1] = "threadtree"
local kThread = pending.moduleKey(cmd())
check(type(kThread) == "string" and kThread ~= base, "the thread hash is used once it lands")
check(pending.moduleKey(cmd()) == kThread, "the thread hash is kept for the session")
love.thread, mod.path = nil, nil

local pools, pblobs = cacheStore()
local P = load(pools)
check(P.budget("gen3") == P.GEN3_MAX_BYTES and P.budget("gen12") == P.MAX_BYTES,
      "each pool has its own budget")
check(P.poolOf("emerald") == "gen3" and P.poolOf("red") == "gen12" and P.poolOf("crystal") == "gen12",
      "games map to pools")
game = "red"
local reds = {}
for i = 1, 3 do
  reds[i] = ("%032x"):format(i)
  P.write(reds[i], string.rep("r", 100))
end
game = "emerald"
P.GEN3_MAX_BYTES = 250
for i = 1, 6 do P.write(("e%031x"):format(i), string.rep("e", 100)) end
for i = 1, 3 do
  check(pblobs[P.pathFor(reds[i])] ~= nil, "gen3 writes never evict gen1/2 blob " .. i)
end
check(P.bytes("gen12") == 300, "the gen1/2 pool keeps its bytes")
check(P.bytes("gen3") <= 250 and P.bytes() == P.bytes("gen3"), "the gen3 pool stays in its own budget")
check(P.stats().evictions >= 3, "the gen3 pool evicted its own blobs")
check(P.budget() == 250, "budget() follows the running game")
game = "firered"

local tc, _, writes = cacheStore()
local T = load(tc)
for i = 1, 12 do T.write(("%032x"):format(100 + i), "x") end
local function indexWrites()
  local n = 0
  for _, rel in ipairs(writes) do if rel == T.INDEX then n = n + 1 end end
  return n
end
check(indexWrites() == 0, "writes alone do not rewrite the index")
check(T.tick(100) == false, "the first tick starts the flush clock")
check(T.tick(100 + T.FLUSH_SECONDS - 1) == false and indexWrites() == 0, "no flush before the period")
check(T.tick(100 + T.FLUSH_SECONDS) == true and indexWrites() == 1, "a dirty index flushes on the period")
check(T.tick(100 + 3 * T.FLUSH_SECONDS) == false and indexWrites() == 1, "a clean index does not flush")

print(("%d passed, %d failed (gen3 module key)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
