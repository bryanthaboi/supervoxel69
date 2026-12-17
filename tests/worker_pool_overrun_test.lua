local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "mods/supervoxel69"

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
    peek = function() return items[1] end,
    clear = function() for i = #items, 1, -1 do items[i] = nil end end,
    getCount = function() return #items end,
    items = items,
  }
  channels[name] = q
  return q
end

local threads = {}
function api.newThread()
  local t = { running = true, busy = true, args = nil }
  function t:start(...) self.args = { ... } return true end
  function t:isRunning() return self.running end
  function t:getError() return nil end
  threads[#threads + 1] = t
  return t
end

local function cmdChannelOf(t)
  local suffix = t.args and t.args[2]
  return api.getChannel("sv69_geom_cmd" .. (type(suffix) == "string" and suffix or ""))
end

local now = 0
_G.love = {
  thread = api,
  timer = { getTime = function() return now end, sleep = function(s) now = now + s end },
}
package.loaded["src.core.SessionLifecycle"] = { registerProcessShutdown = function() end }
package.loaded["src.core.Platform"] = { detect = function() return {} end }

local pool = assert(loadfile(ROOT .. "/lib/WorkerPool.lua"))({ mod = {} })
check(pool.start(), "the pool starts")
check(pool.submit({ mapId = "CELADON_CITY", module = "gen3/Mesher" }) ~= nil, "a build is in flight")
local busy = threads[1]

pool.SHUTDOWN_WAIT = 3
pool.shutdown()
check(now >= 3, "shutdown waited for its deadline while the build ran")
check(busy.running, "the build outlived the deadline (precondition)")

busy.busy = false
local ch = cmdChannelOf(busy)
local item = ch and ch:pop()
while item and item.cmd ~= "quit" do item = ch:pop() end
if item then busy.running = false end
check(item ~= nil, "a worker whose build outlived the shutdown deadline still finds a quit when the build ends")

for _, t in ipairs(threads) do t.running = false end
pool._resetForTests()
local before = #threads
check(pool.start(), "the next session's pool starts")
local fresh = threads[before + 1]
local freshCh = fresh and cmdChannelOf(fresh)
local stray = false
for _, v in ipairs(freshCh and freshCh.items or {}) do
  if v.cmd == "quit" then stray = true end
end
check(not stray, "a quit left for the previous pool's worker cannot stop the next session's pool")

print(("%d passed, %d failed (worker pool overrun)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
