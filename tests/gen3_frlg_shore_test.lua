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

local Derive = V.gen3("Derive")
local D = V.gen3("Props").data()
check(D ~= nil, "frlg_props tables load")
local sets = 0
for sec, set in pairs(D and D.sets or {}) do
  sets = sets + 1
  local lumps = set.lumps or {}
  for _, m in ipairs({ 0x244, 0x245, 0x24C, 0x24D }) do
    local l = lumps[m]
    check(l and l[1] == "sea" and l[2] == 0x276, ("%s primary sea rock 0x%03X stands over 0x276"):format(sec, m))
  end
end
check(sets > 0, "frlg_props has tileset sets")

local function fixes(name, W, H)
  return Derive.fixes(V.read("gen3/fixes/frlg/" .. name .. ".txt"), W, H)
end
local WATER = Derive.ROLE.water

local function allWater(f, W, cells, what)
  local ok = true
  for _, c in ipairs(cells) do
    if f.role[c[2] * W + c[1]] ~= WATER then ok = false end
  end
  check(ok, what)
end

allWater(fixes("NAVEL_ROCK_EXTERIOR", 20, 23), 20, { { 1, 6 }, { 17, 10 }, { 3, 12 }, { 9, 20 } },
  "Navel Rock shore ring is water, not raised rock")
allWater(fixes("THREE_ISLAND_PORT", 48, 20), 48, { { 43, 0 }, { 42, 10 }, { 19, 5 }, { 29, 11 }, { 9, 14 } },
  "Three Island Port shore ring is water")
allWater(fixes("BIRTH_ISLAND_EXTERIOR", 30, 30), 30, { { 12, 25 }, { 18, 28 } },
  "Birth Island harbor flanks are water")
local seven = fixes("SEVEN_ISLAND", 24, 20)
allWater(seven, 24, { { 1, 10 }, { 2, 13 }, { 5, 13 }, { 6, 15 } }, "Seven Island west cliff foot is water")
check(seven.role[14 * 24 + 13] == WATER and seven.role[14 * 24 + 19] == WATER, "Seven Island harbor pins kept")

local two = fixes("TWO_ISLAND", 48, 20)
allWater(two, 48, { { 0, 2 }, { 7, 9 }, { 15, 19 } }, "Two Island shore ramps are water")
check(two.level[0 * 48 + 26] == 0 and two.level[0 * 48 + 41] == 0 and two.level[2 * 48 + 32] == -1,
  "Two Island back cliff pins kept")
check(two.level[0 * 48 + 20] == 0 and two.level[2 * 48 + 22] == 0, "Two Island west rock top sits on the plateau")
local brink = { 3, 5, 5, 1, -3, -6, -7 }
local north = {}
for x = 41, 47 do
  local g = two.grid[x]
  north[#north + 1] = g and g[5] or "nil"
end
check(table.concat(north, ",") == table.concat(brink, ","), "Two Island north rim follows Cape Brink's south edge")
local rimOk = true
for x = 0, 8 do
  local top, face = two.grid[x], two.grid[48 + x]
  if not (top and face) then
    rimOk = false
  else
    for k = 1, 5 do
      if top[k] ~= 0 or top[20 + k] ~= face[k] then rimOk = false end
    end
    if x <= 3 and face[23] ~= -32 then rimOk = false end
  end
end
check(rimOk, "Two Island NW rim rises from the sea to the border rock at row 0")
local east8 = {}
for j = 0, 4 do
  east8[#east8 + 1] = tostring((two.grid[8] or {})[j * 5 + 5]) .. "/" .. tostring((two.grid[56] or {})[j * 5 + 5])
end
check(table.concat(east8, ",") == "0/0,0/-4,0/-7,0/-9,0/-11", "Two Island NW rim meets the x9 plateau edge")

local brinkFix = fixes("TWO_ISLAND_CAPE_BRINK", 24, 40)
check(brinkFix.level[34 * 24] == 0 and brinkFix.level[30 * 24 + 1] == 0 and brinkFix.level[39 * 24 + 5] == 0,
  "Cape Brink west rock top meets Two Island's north rim")
check(brinkFix.role[30 * 24] == WATER and brinkFix.role[33 * 24] == WATER, "Cape Brink west shore cells stay water")
local westCol = {}
for y = 17, 29 do westCol[#westCol + 1] = { 0, y } end
allWater(brinkFix, 24, westCol, "Cape Brink west shore column above row 30 is water")
allWater(brinkFix, 24, { { 1, 16 }, { 2, 15 }, { 3, 14 }, { 4, 13 }, { 5, 12 } }, "Cape Brink NW diagonal shore is water")
local northStrip = {}
for x = 6, 15 do
  northStrip[#northStrip + 1] = { x, 11 }
  northStrip[#northStrip + 1] = { x, 12 }
end
allWater(brinkFix, 24, northStrip, "Cape Brink north rim tiles sit at sea level below the plateau")
allWater(brinkFix, 24, { { 16, 12 }, { 17, 13 }, { 18, 13 }, { 19, 14 }, { 20, 15 }, { 21, 16 }, { 22, 17 }, { 23, 18 } },
  "Cape Brink NE diagonal shore is water")
check(brinkFix.role[13 * 24 + 6] == nil and brinkFix.role[13 * 24 + 16] == nil, "Cape Brink plateau row 13 keeps its derived roles")

do
  local stubs = {
    ModSetting = { new = function() return { get = function() return "full" end } end },
    Sky = { MOON_CRATERS = {}, CRATER_FRAC = 0 },
    Mat4 = { identity = function() return {} end },
    DayNight = {},
    TerrainAtlas = { _animFrame = function() return 0 end },
  }
  local sent = {}
  local function rec(kind)
    return function(_, name, ...) sent[name] = { kind, ... } end
  end
  stubs.Voxel3D = {
    U = { mat = rec("mat"), v3 = rec("v3"), vec3 = rec("vec3"), vec2 = rec("vec2"), num = rec("num"),
      tex = rec("tex"), vec4 = rec("vec4") },
    FACE_SHADE = { 1, 1, 1, 1, 1, 1 }, edgeColor = { 0, 0, 0, 0 },
  }
  local WV = { require = function(name) return stubs[name] or {} end }
  local Water = assert(loadfile(ROOT .. "/lib/Water.lua"))(WV)
  check(Water._source(false, false, false):find("if (rayFloor > 0.5 && dir.y <= 0.0) return miss;", 1, true) ~= nil,
    "water rays below the horizon miss when rayFloor is on")
  local savedLove = love
  love = { graphics = { setShader = function() end, setColor = function() end } }
  Water._androidOverride = false
  Water.shader = function() return {} end
  Water.sendSky = function() end
  Water.begin({ depth = {}, reflect = {} }, nil)
  local off = sent.rayFloor and sent.rayFloor[2]
  sent = {}
  Water.begin({ depth = {}, reflect = {}, rayFloor = true }, nil)
  local on = sent.rayFloor and sent.rayFloor[2]
  local live = sent.rays and sent.rays[2]
  sent = {}
  Water.begin({ depth = {}, reflect = {}, rayFloor = true, still = true }, nil)
  local still = sent.rays and sent.rays[2]
  local calm = sent.waveHeight and sent.waveHeight[2]
  love = savedLove
  check(calm == 0, "still water sends no wave relief, so the pool art has no stepped contour lines")
  check(off == 0 and on == 1, "rayFloor is sent only when the water ctx asks for it")
  check(live == 1 and still == 0 and sent.reflectTex == nil, "still water (FRLG indoor pools) casts no reflection rays")
end

local one = fixes("ONE_ISLAND", 24, 20)
local east = {}
for y = 14, 19 do
  local g = one.grid[y * 24 + 23]
  east[#east + 1] = g and (g[5] + g[25]) or "nil"
end
check(table.concat(east, ",") == "0,0,0,0,0,0", "One Island rock meets Kindle Road's rock at the seam")

local function allLevel(f, W, cells, v, what)
  local ok = true
  for _, c in ipairs(cells) do
    if f.level[c[2] * W + c[1]] ~= v then ok = false end
  end
  check(ok, what)
end
local col22 = {}
for y = 0, 5 do col22[#col22 + 1] = { 22, y } end
allWater(one, 24, col22, "One Island east shore column is water")
allLevel(one, 24, col22, -1, "One Island east shore column sits at sea level, not a ramp")
local kindle = fixes("ONE_ISLAND_KINDLE_ROAD", 24, 140)
allLevel(kindle, 24, { { 0, 119 }, { 0, 120 }, { 0, 123 }, { 1, 124 }, { 2, 124 }, { 3, 125 }, { 5, 125 } }, -1,
  "Kindle Road south inlets and shore ramps sit at sea level")
allWater(kindle, 24, { { 0, 119 }, { 2, 124 }, { 4, 125 } }, "Kindle Road south inlet cells are water")
local cinnabar = fixes("CINNABAR_ISLAND", 24, 20)
allLevel(cinnabar, 24, { { 23, 1 }, { 23, 7 }, { 23, 14 }, { 21, 15 }, { 22, 15 } }, -1,
  "Cinnabar east shore beside the gym sits at sea level")
local six = fixes("SIX_ISLAND", 24, 30)
allLevel(six, 24, { { 23, 20 }, { 20, 21 }, { 23, 21 }, { 22, 25 }, { 23, 29 } }, 0,
  "Six Island SE rock shelf meets Water Path's ground at the seam")
check(six.role[24 * 24 + 8] == WATER and six.role[28 * 24 + 14] == WATER, "Six Island harbor pins kept")
local verm = fixes("VERMILION_CITY", 48, 40)
local wallOk = true
for y = 3, 6 do
  for x = 25, 29 do
    if verm.role[y * 48 + x] ~= Derive.ROLE.wall then wallOk = false end
  end
end
check(wallOk, "Vermilion doorless NE house sits on flat ground, not a derived mound")
allLevel(verm, 48, { { 13, 2 }, { 17, 2 }, { 10, 3 }, { 12, 3 }, { 18, 3 } }, -1,
  "Vermilion north inlet behind the PC sits at sea level")
local r12 = fixes("ROUTE_12", 24, 120)
check(r12.sea[20 * 24 + 10] and r12.sea[29 * 24 + 12] and r12.sea[113 * 24 + 15],
  "Route 12 pier-cut channels are marked as sea")
check(r12.level[20 * 24 + 10] == -1 and r12.level[0] == 1, "Route 12 level pins kept")
check(r12.role[19 * 24 + 7] == WATER and r12.role[20 * 24 + 7] == WATER,
  "Route 12 west-wall rock cells are sea, not a pale lump ramp")

local five = fixes("FIVE_ISLAND", 24, 20)
check(five.level[3 * 24 + 21] == 1 and five.level[6 * 24 + 23] == 1, "Five Island east tree band at Meadow's level")
check(five.level[9 * 24 + 23] == nil and five.level[11 * 24 + 23] == 0, "Five Island seam pin covers rows 11-12 only")
check(five.role[15 * 24 + 9] == WATER, "Five Island harbor pins kept")
local meadow = fixes("FIVE_ISLAND_MEADOW", 24, 40)
local mg = meadow.grid[10 * 24]
check(mg and mg[1] == 0 and mg[6] == -11, "Meadow seam corner under house2 meets Five Island")
check(meadow.role[13 * 24 + 3] == Derive.ROLE.cliff, "Meadow tree edge pin kept")

do
  local Mesher = V.gen3("Mesher")
  local W, H = 12, 14
  local function seed(x, y)
    if y == 0 then return 1 end
    if y == 13 and x <= 3 then return 0.5 end
    return nil
  end
  local function through(x, y)
    if x >= 9 and y >= 1 and y <= 12 then return true end
    return x == 2 and y == 10
  end
  local ok, lake = pcall(function() return Mesher.seaFlood(W, H, seed, through) end)
  lake = ok and lake or {}
  check(lake[10 * W + 10] == 1 and lake[12 * W + 11] == 1,
    "owned water nine cells from open sea floods to the pond level (Route 23 east column)")
  check(lake[5 * W + 5] == nil, "owned land cell is not flooded")
  check(lake[10 * W + 2] == nil, "owned water with no path to open sea is not flooded")
  check(lake[13 * W + 2] == 0.5 and lake[0] == 1, "open sea keeps its own level")
  local rows = { "1111111111", "1441111441", "1441111441", "1111111111" }
  local function wet(x, y) return rows[y + 1]:sub(x + 1, x + 1) == "4" end
  local plain = Mesher.ponds(10, 4, wet)
  local marked = Mesher.ponds(10, 4, wet, { [1 * 10 + 1] = true })
  check(plain[1 * 10 + 1] and plain[2 * 10 + 8], "pools shut in by land are ponds")
  check(not marked[1 * 10 + 1] and not marked[2 * 10 + 2] and marked[2 * 10 + 8],
    "a sea fix keeps its whole pool out of the ponds, other pools stay ponds")
end

if failed > 0 then
  print(("gen3_frlg_shore_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_frlg_shore_test: all passed")
