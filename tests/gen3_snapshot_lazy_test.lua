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

local gets, prefetches = 0, 0
local Native = { _pairs = {} }
function Native.ready() return true end
function Native.get() gets = gets + 1 return nil end
function Native.prefetch() prefetches = prefetches + 1 end
package.loaded["src.core.game3.tileset_native"] = Native
package.loaded["src.core.game3.map"] = { ensureMidLayout = function() end }
package.loaded["src.core.game3.mb"] = {}
package.loaded["src.core.CollPermissions"] = {}
package.loaded["src.core.game3.scripting.interaction_scripts"] = {}
package.loaded["src.core.game3.connections"] = {}

local V = {}
function V.gen3() return {} end
local Snapshot = assert(loadfile(ROOT .. "/gen3/Snapshot.lua"))(V)

local def = { pair = "x__y", midLayout = { width = 4, height = 4 } }
local game = { data = { maps = { M = def } } }

check(Snapshot.tileset(def, true) == nil, "lazy tileset returns nil while the pair is not loaded")
check(gets == 0 and prefetches == 1, ("lazy tileset prefetches and never loads (get %d, prefetch %d)"):format(gets, prefetches))

gets, prefetches = 0, 0
check(Snapshot.tileset(def) == nil, "plain tileset still returns nil when the load fails")
check(gets == 1 and prefetches == 1, ("plain tileset loads synchronously as before (get %d, prefetch %d)"):format(gets, prefetches))

gets, prefetches = 0, 0
check(Snapshot.build(game, "M", 1, true) == nil, "lazy build waits for the tileset")
check(gets == 0 and prefetches == 1, ("lazy build forwards the flag (get %d, prefetch %d)"):format(gets, prefetches))

gets, prefetches = 0, 0
check(Snapshot.build(game, "M", 1) == nil, "plain build without a tileset returns nil")
check(gets == 1, ("plain build loads synchronously as before (get %d)"):format(gets))

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
