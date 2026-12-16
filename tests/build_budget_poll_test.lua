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

local B = assert(loadfile(ROOT .. "/lib/BuildBudget.lua"))({})

for _ = 1, 1000 do B.tick() end
B.check()
check(true, "ticks with no poll set are inert")

local polls = 0
B.poll = function() polls = polls + 1 end
local every = B.POLL_EVERY or 64
for _ = 1, every * 5 do B.tick() end
check(polls == 5, "a worker build polls once every " .. every .. " ticks (got " .. polls .. ")")
B.check()
check(polls == 6, "check polls straight away")

local STOP = {}
B.poll = function() error(STOP, 0) end
local ok, err = pcall(function()
  for _ = 1, every * 3 do B.tick() end
  return "finished"
end)
check(not ok and err == STOP, "a cancel raised by the poll unwinds the build loop")

polls = 0
B.poll = function() polls = polls + 1 end
local co = coroutine.create(function()
  for _ = 1, every * 4 do B.tick() end
  B.check()
end)
B.begin(co, math.huge)
coroutine.resume(co)
B.finish()
check(polls == 0, "a main-thread sliced build never calls the worker poll")

B.poll = nil
for _ = 1, every * 2 do B.tick() end
check(polls == 0, "clearing the poll stops polling")

print(("%d passed, %d failed (build budget poll)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
