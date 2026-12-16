local root = arg[0]:match("^(.*)/tests/") or "."
local function digest(text)
  local hash = 0
  for i = 1, #text do hash = (hash * 31 + text:byte(i)) % 4294967296 end
  return ("%08x"):format(hash):rep(4)
end
local Store = assert(loadfile(root .. "/lib/FullStore.lua"))({ require = function() return { md5 = digest } end })
local files, cache = {}, {}
function cache:read(path) return files[path] end
function cache:write(path, raw)
  if self.fail then return nil, "full" end
  files[path] = self.short and raw:sub(1, -2) or raw
  return true
end
function cache:delete(path) files[path] = nil end
local function resume(version, profile)
  return Store.open(cache, version or "red", profile or "HIGH")
end
local function step() end
local a = resume()
a.write("mesh", "map", "geometry")
assert(not resume().restore(step))
assert(resume().read("mesh", "map") == "geometry")
a.write("terrain", "map", "sheet")
a.finish()
assert(resume().restore(step))
assert(not resume("blue").restore(step))
assert(not resume(nil, "LOW").restore(step))
local key = "full/red/mesh/" .. digest("map") .. ".bin"
files[key] = files[key]:sub(1, -2) .. "!"
assert(not resume().restore(step))
assert(not resume().read("mesh", "map"))
cache.fail = true
assert(not pcall(a.write, "mesh", "map", "geometry"))
cache.fail, cache.short = false, true
assert(not pcall(a.write, "mesh", "map", "geometry"))
cache.short = false
a.write("mesh", "map", "geometry")
assert(resume().restore(step))
local replacement = resume(nil, "LOW")
replacement.write("terrain", "map", "low")
assert(files[key])
replacement.finish()
assert(not files[key] and resume(nil, "LOW").restore(step))
print("PASS full cache resume, version, profile, corruption, cleanup and failed writes")
