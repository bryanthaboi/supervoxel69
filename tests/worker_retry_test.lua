local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "mods/supervoxel69"
local POOL = os.getenv("SV69_WORKER_POOL") or (ROOT .. "/lib/WorkerPool.lua")

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL " .. msg)
  end
end

local channels = {}
local api = {}
function api.getChannel(name)
  local q = channels[name]
  if q then return q end
  local items = {}
  q = {
    push = function(_, v) items[#items + 1] = v end,
    pop = function() return table.remove(items, 1) end,
    clear = function() for i = #items, 1, -1 do items[i] = nil end end,
    items = items,
  }
  channels[name] = q
  return q
end
local threads = {}
local function goodThread()
  local t = { running = true }
  function t:start() return true end
  function t:isRunning() return self.running end
  function t:getError() return self.err end
  threads[#threads + 1] = t
  return t
end
api.newThread = function() error("no thread support here") end

local reports = {}
local Diag = { report = function(kind, detail) reports[#reports + 1] = { kind, detail } end }
_G.love = { thread = api }
package.loaded["src.core.Platform"] = { detect = function() return {} end }
local V = { mod = {}, require = function(name) if name == "Diag" then return Diag end error(name) end }
local pool = assert(loadfile(POOL))(V)

check(pool.start() == false, "a pool whose threads cannot spawn does not start")
check(type(pool.lastError) == "function" and tostring(pool.lastError()):find("no thread support here", 1, true),
  "the spawn error is kept")
check(reports[1] and reports[1][1] == "workers" and tostring(reports[1][2]):find("no thread support here", 1, true),
  "the spawn error reaches the diag file")
api.newThread = goodThread
check(pool.start() == false, "a failed pool stays failed until retried")
check(type(pool.retry) == "function" and pool.retry(), "retry clears a failed pool")
check(pool.start() == true, "a retried pool respawns its workers")
check(pool.lastError() == nil, "a retry clears the old error")
check(pool.retry() == false, "retry leaves a running pool alone")

for _, t in ipairs(threads) do t.running, t.err = false, "worker ran out of memory" end
local _, lost = pool.poll()
check(lost ~= nil and not pool.working(), "dead workers stop the pool")
check(tostring(pool.lastError()):find("worker ran out of memory", 1, true), "the worker error is kept")
check(reports[#reports] and tostring(reports[#reports][2]):find("worker ran out of memory", 1, true),
  "the worker error reaches the diag file")
check(pool.retry() and pool.start() == true, "a pool whose workers died can be retried")

print(("%d passed, %d failed (worker retry)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
