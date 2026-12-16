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

local V = {}
local loaded = {}
function V.require() return {} end
function V.gen3(name)
  if loaded[name] == nil then
    local fn = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))
    loaded[name] = fn(V)
  end
  return loaded[name]
end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local Props = V.gen3("Props")
local D = Props.data()
local S = Props.set("cerulean_city")
check(D ~= nil and S ~= nil, "cerulean_city tables load")
if not (D and S) then
  print("FAILED " .. failed)
  os.exit(1)
end

local SIGN, SAND, GRASS = 0x002, 0x0D9, S.posts[0x002] and S.posts[0x002][2]
check(GRASS ~= nil and GRASS ~= SAND and S.floors[SAND] and S.floors[GRASS], "Route 4 sign, sand and grass are known")

local bgr = { [0] = { [1] = 0x1111, [2] = 0x2222, [3] = 0x3333 } }
local function slot(fill)
  local t = {}
  for p = 0, 255 do t[#t + 1] = string.char(fill(p % 16, math.floor(p / 16))) end
  return table.concat(t)
end
local idx = string.rep("\0", 6) .. string.char(3, 0) .. string.rep("\0", 4) .. string.rep("\0", 6)
  .. slot(function() return 1 end)
  .. slot(function(x, y) return (x >= 2 and x <= 13 and y >= 2 and y <= 12) and 2 or 3 end)
  .. slot(function() return 3 end)
local m2s = { [SAND] = 0, [SIGN] = 1, [GRASS] = 2 }

local function signOn(below)
  local L = { width = 3, height = 3 }
  function L:cellAt(x, y)
    if x == 1 and y == 1 then return { mid = SIGN, coll = 0 } end
    if x == 1 and y == 2 then return { mid = below, coll = 0 } end
    return { mid = SAND, coll = 0 }
  end
  local recs = Props.signs({ outdoor = true, frlgProps = "cerulean_city", midToSlot = m2s }, L, { idx = idx, bgr = bgr })
  return recs and recs[1 * 256 + 1]
end

local onSand = signOn(SAND)
check(onSand and onSand.kind == "sign" and onSand.ground == SAND,
  "a sign standing in sand (Route 4 18,7) draws sand under it, not the grass square")
local byGrass = signOn(GRASS)
check(byGrass and byGrass.ground == GRASS, "a sign with its table ground beside it keeps that ground (Route 4 34,7)")

for _, m in ipairs({ 0x09F, 0x0AF, 0x0B7 }) do
  local l = S.lumps[m]
  check(l and D.lumps[l[1]] and D.lumps[l[1]][1] >= 4 and D.lumps[l[1]][3] >= 14,
    ("boulder 0x%03X stands as a round rock, not a low mound"):format(m))
end

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
