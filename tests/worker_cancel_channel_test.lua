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
local suffix = ""
function api.newThread()
  local t = { running = true }
  function t:start(_, s)
    suffix = s or ""
    return true
  end
  function t:isRunning() return self.running end
  function t:getError() return self.err end
  return t
end

_G.love = { thread = api }
package.loaded["src.core.Platform"] = { detect = function() return {} end }
local pool = assert(loadfile(ROOT .. "/lib/WorkerPool.lua"))({ mod = {} })
check(type(pool.cancel) == "function", "the pool has a cancel call")
if type(pool.cancel) ~= "function" then
  print(("%d passed, %d failed (worker cancel channel)"):format(passed, failed))
  os.exit(1)
end

local function published()
  local ch = channels["sv69_geom_cancel" .. suffix]
  check(ch == nil or #ch.items <= 1, "the cancel channel holds one set, never a backlog")
  return ch and ch.items[1] or nil
end

check(pool.start(), "the pool starts")
check(suffix ~= "", "the pool's workers get their own channel suffix")
local g1 = pool.submit({ mapId = "A" })
local g2 = pool.submit({ mapId = "B" })
check(pool.cancel(nil) == false and pool.cancel(999) == false, "only in-flight jobs can be cancelled")
check(pool.cancel(g1) == true and pool.cancelling(g1), "an in-flight job can be cancelled")
check(pool.cancel(g1) == false, "a second cancel is refused")
local set = published()
check(set and set[g1] and not set[g2], "workers see exactly the cancelled generation")
check(pool.cancel(g2) == true, "a second job can be cancelled too")
set = published()
check(set and set[g1] and set[g2], "the published set covers both jobs")
check(pool.inFlight() == 2, "cancelling does not free a slot by itself")

local out = api.getChannel("sv69_geom_out" .. suffix)
out:push({ kind = "progress", job = g1, mapId = "A", f = 0.5 })
pool.poll()
check(pool.cancelling(g1) and pool.inFlight() == 2, "progress does not end a cancel")
out:push({ kind = "cancelled", gen = g1, mapId = "A", worker = 1 })
pool.poll()
check(not pool.cancelling(g1) and pool.inFlight() == 1, "a cancelled reply frees the slot")
set = published()
check(set and not set[g1] and set[g2], "the answered cancel leaves the set")
out:push({ kind = "done", gen = g2, mapId = "B", worker = 2 })
pool.poll()
check(not pool.cancelling(g2) and pool.inFlight() == 0, "a done reply that raced the cancel also clears it")
check(published() == nil, "an empty set is not published")

local g3 = pool.submit({ mapId = "C" })
pool.cancel(g3)
local poolSuffix = suffix
pool.shutdown()
suffix = poolSuffix
set = published()
check(not pool.cancelling(g3), "shutdown forgets its pending cancels")
check(set and set[g3], "shutdown leaves the cancel set for a worker still running its build")

print(("%d passed, %d failed (worker cancel channel)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
