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
for _, sec in ipairs({ "sevii_islands_45", "sevii_islands_67" }) do
  local lumps = D and D.sets[sec] and D.sets[sec].lumps or {}
  for _, m in ipairs({ 0x212, 0x213, 0x21A, 0x21B }) do
    local l = lumps[m]
    check(l and l[1] == "sea" and l[2] == 0x1D9, ("%s sea rock 0x%03X stands as a dome over 0x1D9"):format(sec, m))
  end
end

local function fixes(name, W, H)
  return Derive.fixes(V.read("gen3/fixes/frlg/" .. name .. ".txt"), W, H)
end

local meadow = fixes("FIVE_ISLAND_MEADOW", 24, 40)
for x = 3, 5 do
  check(meadow.role[13 * 24 + x] == Derive.ROLE.cliff, "Meadow tree edge " .. x .. ",13 is cliff")
end

local pillar = fixes("FIVE_ISLAND_MEMORIAL_PILLAR", 40, 80)
check(pillar.role[12 * 40 + 12] == Derive.ROLE.cliff and pillar.role[26 * 40 + 12] == Derive.ROLE.cliff,
  "Memorial Pillar west fence column slopes as cliff")
check(pillar.level[12 * 40 + 11] == -1, "Memorial Pillar west beach pin kept")

local lav = fixes("LAVENDER_TOWN", 24, 20)
local g = lav.grid[8 * 24 + 0]
check(g ~= nil, "Lavender seam corner has a grid pin")
if g then
  local west, east = {}, {}
  for j = 0, 4 do west[#west + 1], east[#east + 1] = g[j * 5 + 1], g[j * 5 + 5] end
  check(table.concat(west, ",") == "16,12,8,4,0", "Lavender corner west edge meets Route 8's face")
  check(table.concat(east, ",") == "0,0,0,0,0", "Lavender corner east edge meets x1")
end
check(lav.role[4 * 24 + 0] == Derive.ROLE.cliff, "Lavender west wall top 0,4 slopes inside its own cell")
local r12 = fixes("ROUTE_12", 24, 120)
for _, x in ipairs({ 10, 13 }) do
  local up, down = lav.grid[19 * 24 + x], r12.grid[0 * 24 + x]
  local south, north = {}, {}
  if up and down then
    for i = 1, 5 do south[i], north[i] = up[20 + i], down[i] end
  end
  check(up and down and table.concat(south, ",") == table.concat(north, ","),
    ("Lavender %d,19 south edge meets Route 12 %d,0 north edge"):format(x, x))
end
local r23 = fixes("ROUTE_23", 24, 160)
check(r23.role[90 * 24 + 2] == Derive.ROLE.wall and r23.role[90 * 24 + 21] == Derive.ROLE.wall,
  "Route 23 water-art strip keeps its wall role")
check(lav.level[0] == 1, "Lavender north lobe pin kept")
check(lav.role[8 * 24] == nil, "Lavender seam corner role comes from the edge-aware rule, not a pin")

local r4 = fixes("ROUTE_4", 108, 20)
check(r4.level[0 * 108 + 97] == 2 and r4.level[1 * 108 + 107] == 2 and r4.level[1 * 108 + 96] == nil,
  "Route 4's east rock block stands at Cerulean's cave block level")
local cer = fixes("CERULEAN_CITY", 40, 40)
check(cer.level[0] == 2 and cer.level[11 * 40] == 2 and cer.level[11 * 40 + 3] == 2,
  "Cerulean cave block reaches the Route 4 seam")

local r20 = fixes("ROUTE_20", 120, 20)
check(r20.level[3 * 120 + 60] == 3 and r20.level[8 * 120 + 60] == nil and r20.level[9 * 120 + 60] == nil,
  "Route 20 west Seafoam rock rises to a summit above the beach, mouth and beach untouched")
check(r20.level[9 * 120 + 72] == 3 and r20.level[14 * 120 + 72] == nil,
  "Route 20 east Seafoam rock rises to a summit, mouth row untouched")
check(r20.level[0 * 120 + 60] == nil and r20.level[5 * 120 + 54] == nil,
  "Route 20 crown rim and sea boulder cells stay unlevelled")
check(r20.raise[4 * 120 + 70] == -1 and r20.raise[9 * 120 + 57] == -1 and r20.raise[15 * 120 + 70] == nil
  and r20.raise[3 * 120 + 77] == nil, "Route 20 Seafoam sand drops to the south beach's level, water untouched")
check(r20.role[1 * 120 + 64] == Derive.ROLE.water, "Route 20 water pin kept")
for _, name in ipairs({ "ROUTE_19", "ROUTE_20", "ROUTE_21_NORTH", "ROUTE_21_SOUTH", "CINNABAR_ISLAND" }) do
  check(fixes(name, 24, 20).sealift == true, name .. " lifts its sea")
end
check(fixes("ROUTE_4", 108, 20).sealift == nil and fixes("ONE_ISLAND_KINDLE_ROAD", 24, 140).sealift == nil,
  "soft-shore maps keep the full sea drop")
check((V.read("gen3/fixes/frlg/ONE_ISLAND_KINDLE_ROAD.txt") or ""):find("\nextend north", 1, true) ~= nil,
  "Kindle Road carries its summit rock north past row 0")

local r10 = fixes("ROUTE_10", 24, 80)
check(r10.level[52 * 24 + 8] == 2 and r10.level[56 * 24 + 2] == 1 and r10.level[58 * 24 + 8] == nil,
  "Rock Tunnel south rock stands two levels over the beach with its west terrace")
local face = r10.grid[57 * 24 + 8]
check(face and face[3] == 16 and face[23] == 0 and r10.grid[56 * 24 + 8] and r10.grid[56 * 24 + 8][3] == 32,
  "Rock Tunnel south face and mouth run from the rock top down to the beach")
check(r10.role[74 * 24 + 15] == Derive.ROLE.floor, "Route 10 tower floor pin kept")

if failed > 0 then
  print(("gen3_sevii_relief_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_sevii_relief_test: all passed")
