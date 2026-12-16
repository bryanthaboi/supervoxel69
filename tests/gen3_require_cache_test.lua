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

local ts = { idxBlob = "idx", imageData = {} }
local stubs = {
  ["src.core.game3.map"] = {},
  ["src.core.game3.mb"] = {},
  ["src.core.CollPermissions"] = {},
  ["src.core.game3.tileset_native"] = { _pairs = { a__b = ts } },
  ["src.core.game3.scripting.interaction_scripts"] = {},
  ["src.core.game3.connections"] = {},
  ["src.core.GameVersion"] = { get = function() return "emerald" end },
}
local calls = 0
local realRequire = require
_G.require = function(name)
  calls = calls + 1
  local hit = stubs[name]
  if hit then return hit end
  return realRequire(name)
end

local V = {}
function V.gen3() return {} end
local Snapshot = assert(loadfile(ROOT .. "/gen3/Snapshot.lua"))(V)

local def = { pair = "a__b" }
local got
for _ = 1, 100 do got = Snapshot.tileset(def) end
check(got == ts, "tileset resolves from the loaded pairs")
check(calls <= 6, ("100 tileset lookups make at most 6 requires (%d)"):format(calls))

calls = 0
local ok = true
for _ = 1, 100 do ok = ok and Snapshot.rse() end
check(ok, "rse reads the version")
check(calls <= 1, ("100 rse checks make at most 1 require (%d)"):format(calls))

_G.require = realRequire
print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
