local root = arg[0]:match("^(.*)/tests/") or "."
local LIB = os.getenv("SV69_LIB") or (root .. "/lib")
local function digest(text)
  local hash = 0
  for i = 1, #text do hash = (hash * 31 + text:byte(i)) % 4294967296 end
  return ("%08x"):format(hash):rep(4)
end
local Store = assert(loadfile(LIB .. "/FullStore.lua"))({ require = function() return { md5 = digest } end })

local failures = 0
local function check(ok, msg)
  if not ok then
    failures = failures + 1
    print("FAIL " .. msg)
  end
end

local files, writes, cache = {}, 0, {}
function cache:read(path)
  if self.torn and self.torn[path] then
    self.torn[path] = nil
    return files[path]:sub(1, -2)
  end
  return files[path]
end
function cache:write(path, raw)
  writes = writes + 1
  files[path] = raw
  return true
end
function cache:delete(path) files[path] = nil end
local function step() end
local SIBLINGS = { "blue", "red", "yellow" }
local function open(version, rev)
  return Store.open(cache, version, version .. "|rev|" .. (rev or "1"), nil, {
    pool = "gen1", siblings = SIBLINGS, revision = "shared|" .. (rev or "1"),
    kinds = { mesh = true, relief = true, tree = true } })
end
local function count(prefix)
  local n = 0
  for path in pairs(files) do
    if path:sub(1, #prefix) == prefix then n = n + 1 end
  end
  return n
end

local red = open("red")
red.bind("mesh", "PALLET_TOWN/day", "D")
check(red.read("mesh", "PALLET_TOWN/day") == nil, "an empty pool hit")
red.write("mesh", "PALLET_TOWN/day", "pallet blob")
red.bind("mesh", "ROUTE_1/day", "R1")
red.write("mesh", "ROUTE_1/day", "route blob")
red.write("terrain", "OVERWORLD", "atlas")
red.finish()
check(count("full/pool/gen1/mesh/") == 2, "red meshes are not in the gen1 pool")
check(files["full/red/terrain/" .. digest("OVERWORLD") .. ".bin"], "terrain left the version folder")

writes = 0
local blue = open("blue")
blue.bind("mesh", "PALLET_TOWN/day", "D")
blue.bind("mesh", "ROUTE_1/day", "R1")
check(blue.read("mesh", "PALLET_TOWN/day") == "pallet blob", "blue did not reuse red's mesh")
check(blue.has("mesh", "PALLET_TOWN/day"), "a pool hit is not counted as present")
check(blue.read("mesh", "ROUTE_1/day") == "route blob", "blue did not reuse red's second mesh")
check(blue.poolHits == 2, "pool hits were not counted")
check(writes == 0, "a pool hit rewrote the blob")
blue.write("terrain", "OVERWORLD", "atlas")
blue.finish()
check(open("blue").restore(step), "blue's index does not restore from red's blobs")
local restored = open("blue")
restored.restore(step)
check(restored.poolHits == 2 and restored.read("mesh", "PALLET_TOWN/day") == "pallet blob",
  "a restored pool entry does not read back")

local other = open("blue")
other.bind("mesh", "PALLET_TOWN/day", "E")
check(other.read("mesh", "PALLET_TOWN/day") == nil, "a different dependency shared a blob")
local before = count("full/pool/gen1/mesh/")
other.write("mesh", "PALLET_TOWN/day", "other blob")
check(count("full/pool/gen1/mesh/") == before + 1, "a different dependency overwrote the shared blob")

local relief = open("red")
relief.bind("relief", "derive-a", "art")
relief.write("relief", "derive-a", "relief a")
relief.bind("relief", "derive-b", "art")
check(relief.read("relief", "derive-b") == nil, "two relief ids with one art hash shared a blob")

files = {}
local function build(version, list)
  local s = open(version)
  for _, id in ipairs(list) do
    s.bind("mesh", id, id)
    if not s.read("mesh", id) then s.write("mesh", id, id .. " blob") end
  end
  s.finish()
  return s
end
build("red", { "A", "SHARED" })
build("blue", { "B", "SHARED" })
check(count("full/pool/gen1/mesh/") == 3, "shared blob stored twice")
build("red", { "A" })
check(count("full/pool/gen1/mesh/") == 3, "red dropped a blob blue still uses")
build("blue", { "B" })
check(count("full/pool/gen1/mesh/") == 2, "a blob no version uses was kept")
files = {}
build("red", { "A" })
build("blue", { "A" })
local upgraded = open("red", "2")
upgraded.bind("mesh", "A", "A")
upgraded.write("mesh", "A", "A blob")
upgraded.finish()
check(count("full/pool/gen1/mesh/") == 1, "a sibling on an old revision kept a dropped blob alive")

files = {}
local torn = open("red")
torn.bind("mesh", "A", "A")
cache.torn = { }
local probe = open("red")
probe.bind("mesh", "A", "A")
probe.write("mesh", "A", "A blob")
for path in pairs(files) do cache.torn[path] = true end
check(pcall(torn.write, "mesh", "A", "A blob"), "a torn read-back of a valid pooled blob raised")
cache.torn = nil

files = {}
files["full/red/complete"] = ("0"):rep(64) .. "mesh/aa.bin 3 x\nterrain/bb.bin 3 y\n"
files["full/red/mesh/aa.bin"], files["full/red/terrain/bb.bin"] = "old", "old"
files["full/red/partial"] = ("0"):rep(64) .. "tree/cc.bin \n"
files["full/red/tree/cc.bin"] = "old"
open("red").migrate(step)
check(next(files) == nil, "the legacy per-version cache was not cleaned up")

print(failures == 0 and "PASS full store pools" or (failures .. " failures (full store pools)"))
os.exit(failures == 0 and 0 or 1)
