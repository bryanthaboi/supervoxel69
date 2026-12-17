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
local function fakeThread()
  local t = { running = true }
  function t:start() return true end
  function t:isRunning() return self.running end
  function t:getError() return nil end
  threads[#threads + 1] = t
  return t
end
function api.newThread() return fakeThread() end

local stale = fakeThread()
local cancelSeenAtJoin

local now = 0
local timer = {}
function timer.getTime() return now end
function timer.sleep(s)
  now = now + s
  local cancel = channels.sv69_geom_cancel
  if cancelSeenAtJoin == nil and cancel then cancelSeenAtJoin = cancel.items[1] or false end
  local cmd = channels.sv69_geom_cmd
  if not cmd then return end
  local order = { stale }
  for _, t in ipairs(threads) do
    if t ~= stale then order[#order + 1] = t end
  end
  for _, t in ipairs(order) do
    if t.running and #cmd.items > 0 then
      local item = cmd:pop()
      if item.cmd == "quit" then t.running = false end
    end
  end
end

local registered = {}
package.loaded["src.core.SessionLifecycle"] = {
  registerProcessShutdown = function(fn) registered[#registered + 1] = fn end,
}
package.loaded["src.core.Platform"] = { detect = function() return {} end }
_G.love = { thread = api, timer = timer }

local pool = assert(loadfile(ROOT .. "/lib/WorkerPool.lua"))({ mod = {} })
check(pool.start(), "the pool starts")
local gen = pool.submit({ mapId = "A" })
check(gen ~= nil, "a job is in flight")
check(#registered == 1, "starting the pool registers one process shutdown")

pool.shutdown()
check(pool.start() and #registered == 1, "a restarted pool does not register twice")
pool.shutdown()

for _, t in ipairs(threads) do t.running = false end
stale.running = true
pool._resetForTests()
local first = #threads + 1
pool.start()
gen = pool.submit({ mapId = "B" })
cancelSeenAtJoin = nil
local stop = registered[1] or pool.shutdown
stop()

check(type(cancelSeenAtJoin) == "table" and cancelSeenAtJoin[gen] == true,
  "the in-flight build is cancelled before the join waits on it")
check(not stale.running, "the stale worker from an earlier session took a quit")
local alive = 0
for i = first, #threads do
  if threads[i].running then alive = alive + 1 end
end
check(#threads >= first and alive == 0, "every pool worker stopped even though a stale worker took a quit")
check(#channels.sv69_geom_cmd.items == 0, "no stray quit is left for the next session's pool")
check(not pool.working(), "the pool reports it is not working after shutdown")

print(("%d passed, %d failed (worker pool shutdown)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
