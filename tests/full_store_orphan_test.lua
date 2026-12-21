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
function cache:read(path) return files[path] end
function cache:write(path, raw)
  writes = writes + 1
  files[path] = raw
  return true
end
function cache:delete(path) files[path] = nil end
local function step() end
local SIBLINGS = { "blue", "red", "yellow" }
local function open(version, rev)
  local store = Store.open(cache, version, version .. "|rev|" .. rev, nil, {
    pool = "gen1", siblings = SIBLINGS, revision = "shared|" .. rev,
    kinds = { mesh = true, relief = true, tree = true } })
  store.migrate(step)
  return store
end
local function blobs()
  local n = 0
  for path in pairs(files) do
    if path:match("^full/pool/gen1/%w+/%x%x/") then n = n + 1 end
  end
  return n
end
local function crash(version, rev, ids)
  local s = open(version, rev)
  for _, id in ipairs(ids) do
    s.bind("mesh", id, id)
    if not s.read("mesh", id) then s.write("mesh", id, id .. " blob") end
  end
  return s
end
local function build(version, rev, ids)
  local s = crash(version, rev, ids)
  s.finish()
  return s
end

crash("red", "1", { "A", "B" })
check(blobs() == 2, "the crashed walk did not write its blobs")
open("red", "2")
check(blobs() == 0, "a crashed walk's blobs survived a shared revision change")

files = {}
crash("red", "1", { "A", "B" })
open("blue", "2")
check(blobs() == 0, "a sibling reopening on a new revision left red's orphans")

files = {}
crash("red", "1", { "A", "B" })
writes = 0
local again = crash("red", "1", { "A", "B" })
check(writes == 0 and again.poolHits == 2, "a same-revision reopen did not reuse the crashed walk's blobs")
again.finish()
check(blobs() == 2, "the resumed walk lost its blobs")

files = {}
crash("red", "1", { "SHARED", "ORPHAN" })
build("blue", "1", { "SHARED" })
open("red", "2")
check(blobs() == 1, "an old-revision blob a sibling index lists was not kept, or the orphan survived")
check(open("blue", "1").restore(step), "the sibling index lost a blob it lists")

files = {}
build("red", "1", { "A" })
local journaled = 0
for path in pairs(files) do
  if path:match("/journal/") then journaled = journaled + 1 end
end
check(journaled == 0, "a full finish left the journal behind")

files = {}
crash("red", "1", { "A", "STALE" })
build("red", "1", { "A" })
check(blobs() == 1, "a full finish kept a journaled blob nothing lists")

files = {}
local partial = crash("red", "1", { "A" })
partial.finish(true)
open("red", "2")
check(blobs() == 1, "a targets-listed blob was dropped on a revision change")

files = {}
for round = 1, 5 do
  crash("red", tostring(round), { "A", "B", "C" })
end
open("red", "6")
check(blobs() == 0, "orphans piled up across revisions")

print(failures == 0 and "PASS full store orphans" or (failures .. " failures (full store orphans)"))
os.exit(failures == 0 and 0 or 1)
