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

local loaded = {}
local V = {}
function V.require() return {} end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local E3ds = V.gen3("E3ds")
local Derive = V.gen3("Derive")
local char = string.char

local function art(slots, colour)
  local header = "SV3I" .. "\0\0" .. char(slots, 0) .. "\0\0\0\0"
  local list, pix = {}, {}
  for s = 0, slots - 1 do list[#list + 1] = char(s, 0) end
  for s = 0, slots - 1 do
    for _ = 0, 255 do pix[#pix + 1] = char(colour[s] or 1) end
  end
  return { hash = "seam" .. slots, idx = header .. table.concat(list) .. table.concat(pix),
    bgr = { [0] = { [0] = 0, [1] = 0x4210, [2] = 0x0C51, [3] = 0x03E0 } } }
end

local function snapOf(rows, legend, extra)
  local W, H = #rows[1], #rows
  local mids, bits = {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local e = legend[rows[y + 1]:sub(x + 1, x + 1)]
      mids[y * W + x] = e[1]
      bits[#bits + 1] = char((e[2] and 16 or 0) + 3)
    end
  end
  local snap = { W = W, H = H, R = 0, w = W, h = H, mids = mids, cellBits = table.concat(bits),
    water = {}, jump = {}, door = {}, sides = {}, outdoor = true }
  for k, v in pairs(extra) do snap[k] = v end
  return snap
end

local GRASS, ROCK, FENCE = 1, 2, 0x0E7
local slots = { [GRASS] = 0, [ROCK] = 1, [FENCE] = 2 }
local pal = { [0] = 3, [1] = 2, [2] = 1 }

local cliff = snapOf({ "111222", "111222", "111222", "111222", "111222", "111222" },
  { ["1"] = { GRASS, false }, ["2"] = { ROCK, true } },
  { midToSlot = slots, art = art(3, pal), fixes = "level 3,0-5,5 1\n" })
local P = E3ds.parse(Derive.build(cliff))
local land = E3ds.cell(P, 2, 2)
check(land == nil or (land[5] == 0 and land[25] == 0), "walkable cell beside a level fix stays flat")
local face = E3ds.cell(P, 3, 2)
check(face and face[1] == 0 and face[5] == 16, "the climb sits inside the levelled cliff cell")

local linked = snapOf({ "111222", "111222", "111222", "111222", "111222", "111222" },
  { ["1"] = { GRASS, false }, ["2"] = { ROCK, true } },
  { midToSlot = slots, art = art(3, pal), fixes = "level 3,0-5,5 1\n", sides = { north = true } })
local L = E3ds.parse(Derive.build(linked))
local top, mid = E3ds.cell(L, 2, 0), E3ds.cell(L, 2, 2)
check(top and top[5] == 16 and (mid == nil or mid[5] == 0),
  "a connected map edge keeps the level fix height so the neighbour's seam still meets it")

local lav = Derive.fixes(V.read("gen3/fixes/frlg/LAVENDER_TOWN.txt"), 24, 20)
check(lav.role[12 * 24 + 0] == Derive.ROLE.fence, "Lavender's seam fence at 0,12 keeps the fence role")

local SW = 4
local edge = {}
for y = -1, 6 do edge[(y + 1) * (SW + 2) + 0] = y >= 2 end
local rows = { "1111", "1111", "F111", "2211", "2211", "2211" }
local legend = { ["1"] = { GRASS, false }, ["2"] = { ROCK, true }, ["F"] = { FENCE, true } }
local seam = snapOf(rows, legend,
  { midToSlot = slots, art = art(3, pal), sides = { west = true }, edge = edge, frlgProps = "lavender_town" })
local seamBlob, seamInfo = Derive.build(seam)
local post = E3ds.cell(E3ds.parse(seamBlob), 0, 2)
check(seamInfo.roles[2 * SW + 0] == Derive.ROLE.fence, "an FRLG fence on a cliff top keeps the fence role")
check(post == nil or post[13] == 0, "that fence stands on the walkable level")
local plain = snapOf(rows, legend, { midToSlot = slots, art = art(3, pal), sides = { west = true }, edge = edge })
local _, plainInfo = Derive.build(plain)
check(plainInfo.roles[2 * SW + 0] == Derive.ROLE.cliff, "without FRLG props the same cell stays cliff")

local function fixes(name, W, H) return Derive.fixes(V.read("gen3/fixes/frlg/" .. name .. ".txt"), W, H) end
local CLIFF, SHELF = Derive.ROLE.cliff, Derive.ROLE.shelf
local celadon = fixes("CELADON_CITY", 60, 40)
check(celadon.role[17 * 60 + 23] == CLIFF and celadon.role[17 * 60 + 30] == CLIFF and celadon.role[23 * 60 + 30] == CLIFF,
  "Celadon pond fences opt out of the fence role")
local r8 = fixes("ROUTE_8", 72, 20)
check(r8.role[12 * 72 + 68] == CLIFF and r8.role[12 * 72 + 5] == SHELF and r8.role[13 * 72 + 19] == CLIFF,
  "Route 8 fences opt out of the fence role")
local r9 = fixes("ROUTE_9", 72, 20)
check(r9.role[10 * 72 + 2] == CLIFF and r9.role[7 * 72 + 6] == CLIFF, "Route 9 fences opt out of the fence role")
local r23 = fixes("ROUTE_23", 24, 160)
check(r23.role[153 * 24 + 4] == SHELF and r23.role[153 * 24 + 12] == CLIFF, "Route 23 fences opt out of the fence role")
local bond = fixes("THREE_ISLAND_BOND_BRIDGE", 96, 20)
check(bond.role[15 * 96 + 64] == CLIFF and bond.role[6 * 96 + 93] == CLIFF, "Bond Bridge fences opt out of the fence role")
local center = fixes("SAFARI_ZONE_CENTER", 51, 36)
check(center.role[3 * 51 + 24] == SHELF and center.role[5 * 51 + 27] == CLIFF and center.role[14 * 51 + 45] == nil,
  "Safari Center log columns opt out, its log rows do not")
local north = fixes("SAFARI_ZONE_NORTH", 57, 40)
check(north.role[36 * 57 + 12] == CLIFF and north.role[37 * 57 + 12] == SHELF and north.role[30 * 57 + 52] == nil,
  "Safari North log columns opt out, its log rows do not")
local west = fixes("SAFARI_ZONE_WEST", 48, 36)
check(west.role[2 * 48 + 36] == SHELF and west.role[5 * 48 + 39] == CLIFF and west.role[25 * 48 + 44] == nil,
  "Safari West log columns opt out, its log rows do not")

if failed > 0 then
  print(("gen3_derive_seam_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_derive_seam_test: all passed")
