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

local Fn = assert(loadfile(ROOT .. "/gen3/Fences.lua"))({})
local D = assert(loadfile(ROOT .. "/gen3/frlg_props.lua"))()
local log = D.families.log
local tall = log.foot - log.top
local N, E, S, W = Fn.N, Fn.E, Fn.S, Fn.W

local function logs(parts)
  local out = {}
  for _, p in ipairs(parts) do if p[1] == "log" then out[#out + 1] = p end end
  return out
end

local function maxH(parts)
  local h = 0
  for _, p in ipairs(parts) do h = math.max(h, p[5]) end
  return h
end

local run = logs(Fn.plan(log, N + S, 4))
check(#run == 2 and run[1][5] == tall and run[2][5] == tall and run[2][3] - run[1][3] == log.period,
  "long north-south log run: two stumps per cell, one period apart")

local Vf = D.sets.viridian_forest
for _, m in ipairs({ 0x2A6, 0x2A7, 0x0F2, 0x0F3 }) do
  local f = Vf.fences[m]
  local st = f and f[5]
  local parts = st and Fn.stakes(log, st) or {}
  local ok = #parts == 3 and maxH(parts) == tall
  for i, p in ipairs(parts) do
    ok = ok and p[1] == "log" and p[2] == st[1] and p[3] == st[2] - (i - 1) * log.period
  end
  check(ok, string.format("gate column 0x%03X is three stacked stumps at the run's height and spacing", m))
end

local one = Fn.stakes(log, { 4, 13, 0 })
check(#one == 1 and one[1][5] == tall, "a plain stake stays one stump")
local short = Fn.stakes(log, { 4, 13, 5 })
check(#short == 1 and short[1][5] == 5, "a short stake keeps its height")

local ew = logs(Fn.plan(log, E + W))
check(#ew == 2 and ew[1][5] == tall, "east-west log run is unchanged")
local corner = logs(Fn.plan(log, E + S, 4))
check(#corner >= 2 and maxH(corner) == tall, "log corner stumps stay run height")

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
