local root = arg[0]:match("^(.*)/tests/") or "."
local V = {}
function V.read(path)
  local f = io.open(root .. "/" .. path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local e = assert(loadfile(root .. "/gen3/E3ds.lua"))(V)
V.gen3 = function() return e end
local models = assert(loadfile(root .. "/gen3/Models.lua"))(V)
for _, key in ipairs({
  "ae80d10e721193a58bb178535b9eab0d", "23a21ca5789fff2e5cee2f8c73d801ae",
  "1b37d1bd8048c75cd51cff77bd507fe8", "49bb32b421ed741881aaeadba3b3d918",
  "664d0a0c9f6ff019189b35925f568552", "70286f5bea16e5fbd60abdc6736d3ec8",
}) do
  local alias = models.roomKey(key, true)
  assert(alias ~= key and models.roomKey(key, false) == key)
  assert(V.read("gen3/e3ds/" .. alias .. ".models.bin"))
  assert(V.read("gen3/e3ds/" .. alias .. ".rspage.bin"))
end
assert(models.roomKey("unknown", true) == "unknown")
print("PASS R/S room mesh and texture pairs")
