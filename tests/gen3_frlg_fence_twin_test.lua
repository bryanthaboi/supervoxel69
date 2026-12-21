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
  if loaded[name] == nil then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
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
local Fences = V.gen3("Fences")
local D = Props.data()
local Lv = D.sets.lavender_town

local want = { [0x336] = "ESW", [0x337] = "ES", [0x33E] = "NS", [0x33F] = "NEW" }
for m, arms in pairs(want) do
  local f = Lv.fences[m]
  check(f and f[1] == "metal" and f[2] == arms and f[3] == 4 and f.twin == 12,
    ("lavender 0x%03X is a %s metal fence with twin rails at 4 and 12"):format(m, arms))
end
local corner = D.sets.fuchsia_city.fences[0x1F0]
check(corner and corner[1] == "metal" and corner[2] == "SW" and corner[3] == 4, "fuchsia 0x1F0 is a south-west corner")

local grid = {
  { 0x0E7, 0x336, 0x0E7 },
  { 0, 0x33E, 0 },
  { 0x0E7, 0x33F, 0x0E7 },
}
local g = Lv.fences[0x0E7][4]
local L = { width = 3, height = 3 }
function L:cellAt(x, y)
  local m = grid[y + 1][x + 1]
  return { mid = m ~= 0 and m or g, coll = 0 }
end
local idx = string.rep("\0", 6) .. string.char(1, 0) .. string.rep("\0", 4) .. string.rep("\0", 2) .. string.rep("\1", 256)
local recs = Props.signs({ outdoor = true, frlgProps = "lavender_town", midToSlot = { [g] = 0 } }, L,
  { idx = idx, bgr = { [0] = { [1] = 0x1111 } } })
local function rec(x, y) return recs and recs[y * 256 + x] and recs[y * 256 + x].fence end
local N, E, S, W = Fences.N, Fences.E, Fences.S, Fences.W
check(rec(1, 0) and rec(1, 0).arms == E + W + S and rec(1, 1) and rec(1, 1).arms == N + S
  and rec(1, 2) and rec(1, 2).arms == N + E + W, "twin cells join the horizontal runs")
check(rec(0, 0) and rec(0, 0).arms == E and rec(2, 2) and rec(2, 2).arms == W, "horizontal runs reach the twin cells")

local function vertical(parts, cx)
  for _, p in ipairs(parts or {}) do
    if p[1] == "box" and p[9] == true and math.abs((p[2] + p[3]) / 2 - cx) < 0.01 then return true end
  end
  return false
end
local mid = rec(1, 1)
check(mid and vertical(mid.parts, 4) and vertical(mid.parts, 12), "0x33E draws both vertical rails")
local top = rec(1, 0)
local fam = D.families.metal
local across = 0
for _, p in ipairs(top and top.parts or {}) do
  if p[1] == "box" and type(p[8]) == "number" and not p[9] then across = across + 1 end
end
check(top and across == #fam.rails and vertical(top.parts, 4) and vertical(top.parts, 12),
  "0x336 keeps one horizontal rail per family rail and two vertical lines")

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
