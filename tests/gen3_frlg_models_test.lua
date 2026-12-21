local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
package.path = "./?.lua;./?/init.lua;" .. package.path

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local okFfi, ffi = pcall(require, "ffi")
local zlib
if okFfi then
  ffi.cdef("int uncompress(unsigned char *dest, unsigned long *destLen, const unsigned char *source, unsigned long sourceLen);")
  for _, name in ipairs({ "z", "libz.so.1" }) do
    local ok, lib = pcall(ffi.load, name)
    if ok and not zlib then zlib = lib end
  end
end
if not zlib then
  print("[skip] gen3 frlg models: no zlib for ffi")
  os.exit(0)
end

local function inflate(raw)
  local size = #raw * 8
  while size < 64 * 1024 * 1024 do
    local buf = ffi.new("unsigned char[?]", size)
    local len = ffi.new("unsigned long[1]", size)
    local rc = zlib.uncompress(buf, len, raw, #raw)
    if rc == 0 then return ffi.string(buf, len[0]) end
    if rc ~= -5 then return nil end
    size = size * 4
  end
end

love = {
  data = {
    decompress = function(_, _, raw) return inflate(raw) end,
    hash = function(_, s) return s end,
    encode = function(_, _, s) return s end,
  },
}

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local loaded = {}
local V = {}
function V.require() return { TREE_TIER = "full" } end
function V.read(rel) return readFile(ROOT .. "/" .. rel) end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
local Models = V.gen3("Models")
local ModelTex = V.gen3("ModelTex")

local list = readFile(ROOT .. "/gen3/e3ds/frlg_models.txt") or ""
local byName, n = {}, 0
for key, name in list:gmatch("(%x+) ([%w_]+)") do
  byName[name] = key
  n = n + 1
end
check(n >= 1, "frlg models listed: " .. n)

local bad = 0
for _, key in pairs(byName) do
  local M = Models.parse(Models.blob(key))
  if not (M and #M.places > 0 and M.pageW) then bad = bad + 1 end
end
check(bad == 0, ("every listed frlg models file parses with placements and a page (%d bad)"):format(bad))

local function s16(s, o)
  local v = s:byte(o + 1) + s:byte(o + 2) * 256
  return v >= 32768 and v - 65536 or v
end
local function propHeights(name, heights)
  local key = byName["LAYOUT_" .. name]
  local layout = key and Models.parse(Models.blob(key))
  if not layout or #layout.places ~= #heights then return false end
  local faces = 0
  for i, p in ipairs(layout.places) do
    local mesh, high = p.model.mesh, 0
    for j = 0, mesh.nv - 1 do
      high = math.max(high, s16(layout.blob, mesh.verts + j * 11 + 2))
    end
    if high * 16 ~= heights[i] * Models.POS_Q then return false end
    faces = faces + mesh.nq + mesh.nt + p.patch.nq + p.patch.nt
  end
  return faces <= 350
end

for _, name in ipairs({ "SSANNE_ROOM1", "SSANNE_ROOM2" }) do
  check(propHeights(name, {13, 8, 9, 9, 6, 28}), name .. " glass, table, seat, pillow, bed and plant")
end
check(propHeights("SSANNE_DECK", {6, 6, 6, 10, 10}), "deck tables and chairs")
check(propHeights("SSANNE_KITCHEN", {8, 8, 8, 10, 10, 10, 8}), "galley counters and bins")
check(propHeights("SSANNE_CAPTAINS_OFFICE", {13, 11, 14, 20, 9, 9, 9}), "captain's desk, case and seats")
check(propHeights("TRADE_CENTER", {16, 9, 9}), "trade terminal between two seats")
check(propHeights("RECORD_CORNER", {20, 9, 13, 13, 13, 13}), "record screen, desk and four terminals")

local room = Models.parse(Models.blob(byName.LAYOUT_PALLET_TOWN_PLAYERS_HOUSE_2F))
local depth = 0
for _, p in ipairs(room.places) do
  if p.x == 6 and p.y == 3 then
    local mesh, lo, hi = p.model.mesh, math.huge, -math.huge
    for i = 0, mesh.nv - 1 do
      local o = mesh.verts + i * 11
      if s16(room.blob, o + 2) >= Models.POS_Q then
        local z = s16(room.blob, o + 4)
        lo, hi = math.min(lo, z), math.max(hi, z)
      end
    end
    depth = (hi - lo) * 16 / Models.POS_Q
  end
end
check(depth >= 6 and depth <= 10, "bedroom TV has a deep CRT housing")

do
  local source, page = ModelTex.sourceFor, ModelTex.imageData
  ModelTex.sourceFor = function() return true end
  ModelTex.imageData = function() end
  local function prepared(key, indoor)
    local snap = { key = key, indoor = indoor }
    Models.prepare(snap, {}, "room")
    return Models.parse(snap.models), snap
  end
  local function bounds(M, index)
    local mesh = M.places[index].model.mesh
    local high, near, far = 0, math.huge, -math.huge
    for i = 0, mesh.nv - 1 do
      local o = mesh.verts + i * 11
      local y, z = s16(M.blob, o + 2) / 32, s16(M.blob, o + 4) / 32
      if y > 1 then
        high, near, far = math.max(high, y), math.min(near, z), math.max(far, z)
      end
    end
    return high, near, far
  end
  local function panel(M, index, height, z)
    local h, a, b = bounds(M, index)
    return h == height and a == z and b == z
  end
  local bedroom = prepared(byName.LAYOUT_PALLET_TOWN_PLAYERS_HOUSE_2F, true)
  check(panel(bedroom, 13, 32, 32) and bounds(bedroom, 14) == 0 and bounds(bedroom, 15) == 0, "Pallet wall and floor trim")
  local mart = prepared(byName.LAYOUT_MART, true)
  check(panel(mart, 7, 32, 36) and panel(mart, 8, 32, 36) and panel(mart, 9, 32, 36), "Mart corners meet the panel")
  local function corner(M, index, wall, u, v)
    local p, src = M.places[index], M.places[wall]
    local mesh, n = p.model.mesh, 0
    for i = 0, mesh.nv - 1 do
      local o = mesh.verts + i * 11
      if s16(M.blob, o + 2) == Models.POS_Q * 2 then
        local x = p.ox + s16(M.blob, o + 6) / Models.UV_Q
        local y = p.oy + s16(M.blob, o + 8) / Models.UV_Q
        if y ~= src.oy + v or x < src.ox + u or x > src.ox + u + 16 then return false end
        n = n + 1
      end
    end
    return n == 2
  end
  local lower = prepared(byName.LAYOUT_POKEMON_CENTER_1F, true)
  local upper = prepared(byName.LAYOUT_POKEMON_CENTER_2F, true)
  check(corner(mart, 7, 9, 48, 4) and corner(mart, 8, 9, 48, 4), "Mart uses straight wall trim")
  check(corner(lower, 11, 13, 48, 0) and corner(lower, 12, 13, 48, 0), "Center lobby uses straight wall trim")
  check(corner(upper, 19, 21, 0, 0) and corner(upper, 20, 21, 0, 0), "Link room uses straight wall trim")
  local island = prepared(byName.LAYOUT_ONE_ISLAND_POKEMON_CENTER_1F, true)
  local indigo = prepared(byName.LAYOUT_INDIGO_PLATEAU_POKEMON_CENTER_1F, true)
  check(corner(island, 19, 21, 0, 0) and corner(island, 20, 21, 0, 0), "One Island wall trim")
  check(corner(indigo, 25, 29, 0, 0) and corner(indigo, 28, 29, 0, 0), "Indigo wall trim")
  local gate, route16 = prepared(byName.LAYOUT_ROUTE16_NORTH_ENTRANCE_1F, true)
  check(route16.modelSkip and route16.modelSkip[26] and panel(gate, 1, 30, 48), "Route 16 exit mat and divider")
  for i = 1, 2 do
    local mesh, right = gate.places[i].model.mesh, 0
    for j = 0, mesh.nv - 1 do right = math.max(right, s16(gate.blob, mesh.verts + j * 11)) end
    check(right == 11 * Models.POS_Q, "Route 16 stops at the last floor column " .. i)
  end
  local gym = prepared(byName.LAYOUT_PEWTER_CITY_GYM, true)
  check(bounds(gym, 18) == 0 and bounds(gym, 19) == 0 and gym.places[19].model.top == 0, "Pewter side strips and occlusion heights")
  local hoenn = prepared("e60dd28ab8367cbad5e925d3b6074428", true)
  check(panel(hoenn, 15, 25, 32) and bounds(hoenn, 13) == 0 and bounds(hoenn, 18) == 0, "Rustboro rear and sides")
  local roof = byName.LAYOUT_CELADON_CITY_DEPARTMENT_STORE_ROOF
  check(prepared(roof, true).blob == Models.blob(roof), "Celadon roof keeps its stair enclosure")
  local _, silph = prepared(byName.LAYOUT_SILPH_CO_1F, true)
  check(silph.panelRows and silph.panelRows[6] == 3 and silph.panelRows[22] == 3, "Silph floor stops behind the wall")
  local league = prepared(byName.LAYOUT_INDIGO_PLATEAU_POKEMON_CENTER_1F, true)
  check(bounds(league, 27) == 0 and league.places[24].model.mesh.nq == 3, "Indigo palm clear of diagonal")
  local original = prepared(byName.LAYOUT_MART, false)
  check(original.blob == Models.blob(byName.LAYOUT_MART) and mart.places[3].model.mesh.nq == original.places[3].model.mesh.nq,
    "exteriors and Mart stock unchanged")
  ModelTex.sourceFor, ModelTex.imageData = source, page
end

do
  local rooms = V.gen3("RoomFixtures")
  local snap = { mapId = "EM_MT_PYRE_4F", W = 13, H = 15, rse = true }
  local B = { snap = snap, midAt = function(x, y) return x < 7 and y < 2 and 0x201 or 0x2ef end }
  local edges, height
  if rooms.panelEdges then edges, height = rooms.panelEdges(B) end
  check(height == 2 and type(edges) == "function" and edges(6, 2) == 4 and edges(7, 0) == 2, "Mt Pyre rear panels follow the step")
  snap.mapId = "EM_TRAINER_HILL_1F"
  B.tileUV = function(x, y) return x * 16 + y end
  check(rooms.panelUV and rooms.panelUV(B, 4, 0) == 0 and rooms.panelUV(B, 10, 1) == 1,
    "Trainer Hill turns use solid wall art")
  snap.mapId = "RU_RUSTBORO_CITY_GYM"
  edges = rooms.panelEdges(B)
  check(type(edges) == "function" and edges(0, 0) == 2, "Ruby gym has an upright rear wall")
  snap.mapId, snap.W, snap.H = "SA_PETALBURG_CITY_GYM", 9, 112
  edges, height = rooms.panelEdges(B)
  for y = 0, 104, 13 do
    check(height == 2 and type(edges) == "function" and edges(1, y) == y + 2 and edges(7, y + 1) == y + 2
      and edges(4, y + 2) == y + 2, "Petalburg doors and sign meet the floor at row " .. (y + 2))
  end
  snap.models = true
  check(rooms.panelEdges and not rooms.panelEdges(B), "no second panel on modelled layouts")
end

local outside, widest = {}, 0
for name, key in pairs(byName) do
  local M = Models.parse(Models.blob(key))
  if M and M.pageW then
    if M.pageW > widest then widest = M.pageW end
    local function off(mesh, ox, oy)
      for i = 0, mesh.nv - 1 do
        local o = mesh.verts + i * 11
        local u = ox + s16(M.blob, o + 6) / Models.UV_Q
        local v = oy + s16(M.blob, o + 8) / Models.UV_Q
        if u < 0 or v < 0 or u > M.pageW or v > M.pageH then return true end
      end
    end
    for _, p in ipairs(M.places) do
      if off(p.model.mesh, p.ox, p.oy) or off(p.patch, 0, 0) then
        outside[#outside + 1] = name
        break
      end
    end
  end
end
table.sort(outside)
check(#outside == 0 and widest <= 1024, ("every frlg uv lands on its page, widest page %d%s"):format(widest,
  #outside > 0 and (": off the page in " .. table.concat(outside, " ")) or ""))

local pallet = byName.LAYOUT_PALLET_TOWN
local M = pallet and Models.parse(Models.blob(pallet))
check(M ~= nil, "Pallet Town models file present")
if M then
  local spots = {}
  for _, p in ipairs(M.places) do spots[#spots + 1] = p.x .. "," .. p.y end
  table.sort(spots)
  check(table.concat(spots, " ") == "13,9 14,3 5,3", "Pallet placements: both houses and the lab (" .. table.concat(spots, " ") .. ")")
  local tall = 0
  for _, m in ipairs(M.models) do if m.top >= 2 then tall = tall + 1 end end
  check(tall == 2, "house and lab stand at least two tiles high")
end

local AREAS = {
  pallet = { "PALLET_TOWN" },
  viridian_pewter = { "VIRIDIAN_CITY", "PEWTER_CITY", "ROUTE2", "ROUTE4", "ROUTE22", "ROUTE23", "INDIGO_PLATEAU_EXTERIOR" },
  cerulean = { "CERULEAN_CITY", "ROUTE5", "ROUTE10", "ROUTE25" },
  vermilion_lavender = { "VERMILION_CITY", "LAVENDER_TOWN", "ROUTE6", "ROUTE8", "ROUTE11", "ROUTE12",
    "LAVENDER_TOWN_VOLUNTEER_POKEMON_HOUSE", "VERMILION_CITY_POKEMON_FAN_CLUB", "VERMILION_CITY_GYM", "POKEMON_TOWER_1F",
    "SSANNE_EXTERIOR" },
  celadon_saffron = { "CELADON_CITY", "SAFFRON_CITY", "ROUTE16", "SILPH_CO_1F", "SILPH_CO_11F",
    "CELADON_CITY_DEPARTMENT_STORE_1F", "CELADON_CITY_DEPARTMENT_STORE_ELEVATOR", "CELADON_CITY_GAME_CORNER",
    "CELADON_CITY_GAME_CORNER_PRIZE_ROOM", "CELADON_CITY_GYM", "SAFFRON_CITY_GYM", "SAFFRON_CITY_DOJO",
    "CELADON_CITY_HOTEL" },
  fuchsia_cinnabar = { "FUCHSIA_CITY", "CINNABAR_ISLAND", "ROUTE15", "ROUTE18", "SAFARI_ZONE_CENTER", "SAFARI_ZONE_EAST",
    "SAFARI_ZONE_NORTH", "SAFARI_ZONE_WEST" },
  sevii_123 = { "ONE_ISLAND", "TWO_ISLAND", "THREE_ISLAND", "BIRTH_ISLAND_EXTERIOR", "ISLAND_HARBOR", "HOUSE3" },
  sevii_4567 = { "FOUR_ISLAND", "FIVE_ISLAND", "SIX_ISLAND", "SEVEN_ISLAND", "FOUR_ISLAND_POKEMON_DAY_CARE" },
}
for _, area in ipairs({ "pallet", "viridian_pewter", "cerulean", "vermilion_lavender", "celadon_saffron",
    "fuchsia_cinnabar", "sevii_123", "sevii_4567" }) do
  local gone = {}
  for _, l in ipairs(AREAS[area]) do
    if not byName["LAYOUT_" .. l] then gone[#gone + 1] = l end
  end
  check(#gone == 0, area .. " layouts have models" .. (#gone > 0 and (": missing " .. table.concat(gone, " ")) or ""))
end

local function placedAt(layout, x, y, w)
  local key = byName[layout]
  local P = key and Models.parse(Models.blob(key))
  for _, p in ipairs(P and P.places or {}) do
    if p.x == x and p.y == y and p.model.w == w then return true end
  end
  return false
end
local ruins = Models.parse(Models.blob(byName.LAYOUT_SEVEN_ISLAND_TANOBY_RUINS))
for _, model in ipairs(ruins and ruins.models or {}) do
  local lo, hi = math.huge, -math.huge
  for i = 0, model.mesh.nv - 1 do
    local o = model.mesh.verts + i * 11
    if s16(ruins.blob, o + 2) == 28 * Models.POS_Q / 16 then
      local z = s16(ruins.blob, o + 4)
      lo, hi = math.min(lo, z), math.max(hi, z)
    end
  end
  check(hi - lo == 44 * Models.POS_Q / 16, "Tanoby crown reaches the rear cliff without overhanging it")
end
for _, pos in ipairs({{119,7}, {102,7}, {87,5}, {43,8}, {31,6}, {11,12}, {10,3}}) do
  check(placedAt("LAYOUT_SEVEN_ISLAND_TANOBY_RUINS", pos[1], pos[2], 3),
    ("Tanoby chamber at %d,%d"):format(pos[1], pos[2]))
end
check(placedAt("LAYOUT_SEVEN_ISLAND", 10, -1, 5) and placedAt("LAYOUT_SEVEN_ISLAND_TRAINER_TOWER", 58, 39, 5)
  and Models.cellAt(byName.LAYOUT_SEVEN_ISLAND_TRAINER_TOWER, 60, 39),
  "Seven Island PC stands across the Trainer Tower seam and claims its roof row there")
check(placedAt("LAYOUT_FIVE_ISLAND", 21, 6, 5) and placedAt("LAYOUT_FIVE_ISLAND_MEADOW", -3, 6, 5)
  and Models.cellAt(byName.LAYOUT_FIVE_ISLAND_MEADOW, 1, 8),
  "Five Island house2 stands across the Meadow seam and claims its east cells there")

check(placedAt("LAYOUT_VERMILION_CITY", 35, 21, 3) and placedAt("LAYOUT_VERMILION_CITY", 22, 34, 3)
  and Models.cellAt(byName.LAYOUT_VERMILION_CITY, 36, 22),
  "Vermilion pier and harbor canopies stand as models over the walkway")
local verm = Models.parse(Models.blob(byName.LAYOUT_VERMILION_CITY))
local function roofTop(P, p)
  local high = 0
  for i = 0, p.model.mesh.nv - 1 do
    high = math.max(high, s16(P.blob, p.model.mesh.verts + i * 11 + 2))
  end
  return high * 16 / Models.POS_Q
end
local pierRoof = false
for _, p in ipairs(verm and verm.places or {}) do
  if p.x == 35 and p.y == 21 and roofTop(verm, p) >= 20 then pierRoof = true end
end
check(pierRoof, "Vermilion pier canopy roof stands above the player's waist")
check(placedAt("LAYOUT_SSANNE_EXTERIOR", 31, 3, 3) and Models.cellAt(byName.LAYOUT_SSANNE_EXTERIOR, 32, 4),
  "S.S. Anne gangway canopy stands as a model")
local anne = byName.LAYOUT_SSANNE_EXTERIOR and Models.parse(Models.blob(byName.LAYOUT_SSANNE_EXTERIOR))
local anneTop, pierTop
for _, p in ipairs(anne and anne.places or {}) do
  if p.x == 31 and p.y == 3 then anneTop = roofTop(anne, p) end
end
for _, p in ipairs(verm and verm.places or {}) do
  if p.x == 35 and p.y == 21 then pierTop = roofTop(verm, p) end
end
check(anneTop ~= nil and anneTop == pierTop, "S.S. Anne canopy stands as high as the pier canopy")

local lav = Models.parse(Models.blob(byName.LAYOUT_LAVENDER_TOWN))
local tower
for _, p in ipairs(lav and lav.places or {}) do
  if p.x == 15 and p.model.w == 7 and p.model.mesh.nq + p.model.mesh.nt > 0 then tower = p end
end
check(tower and tower.y == -8 and tower.model.h == 15, "Pokemon Tower spans the Route 10 seam")
local towerHigh = 0
for i = 0, (tower and tower.model.mesh.nv or 0) - 1 do
  towerHigh = math.max(towerHigh, s16(lav.blob, tower.model.mesh.verts + i * 11 + 2))
end
check(towerHigh * 16 >= 176 * Models.POS_Q, "Pokemon Tower's dome stands above eleven tiles")
check(placedAt("LAYOUT_ROUTE10", 15, 72, 7) and Models.cellAt(byName.LAYOUT_ROUTE10, 18, 76),
  "Route 10 claims the Pokemon Tower's cap and dome cells")
check(Models.solidAt ~= nil and Models.cellAt(byName.LAYOUT_ROUTE10, 18, 74)
  and not Models.solidAt(byName.LAYOUT_ROUTE10, 18, 74),
  "Route 10 row 74 is claimed only by the mesh-less tower twin")
local lavFences = dofile(ROOT .. "/gen3/frlg_props.lua").sets.lavender_town.fences
local towerRail = true
for m = 0x2B1, 0x2B7 do
  local f = lavFences[m]
  towerRail = towerRail and f and f[1] == "metal" and f[2] == "EW" and f[3] == 0.5 and f[4] == 0x001
end
check(towerRail, "Route 10 row 74 under the Pokemon Tower is a fence on its north edge")
local Derive = V.gen3("Derive")
local r10 = Derive.fixes(V.read("gen3/fixes/frlg/ROUTE_10.txt"), 24, 80)
check(r10.role[76 * 24 + 18] == Derive.ROLE.floor and r10.role[79 * 24 + 15] == Derive.ROLE.floor,
  "Route 10 cells behind the Pokemon Tower derive flat")

local celadon = byName.LAYOUT_CELADON_CITY
check(placedAt("LAYOUT_CELADON_CITY", 48, 25, 4) and Models.cellAt(celadon, 49, 28) and Models.cellAt(celadon, 51, 25),
  "Celadon Hotel block stands as a model")
local cel = Models.parse(Models.blob(celadon))
local rowTops = {}
for _, p in ipairs(cel and cel.places or {}) do
  if p.y == 25 and (p.x == 36 or p.x == 40 or p.x == 48) then rowTops[p.x] = p.model.top end
end
check(rowTops[48] ~= nil and rowTops[48] == rowTops[36] and rowTops[48] == rowTops[40],
  "Celadon Hotel matches the restaurant and house height")

local function u16(v) return string.char(v % 256, math.floor(v / 256)) end
local primaryTiles = string.rep("\0", 640 * 32)
local secondaryTiles = string.rep("\0", 10 * 32) .. string.rep("\17", 32) .. string.rep("\0", 200 * 32)
local primaryPals, secondaryPals = string.rep("\0", 512), string.rep("\0", 512)
primaryPals = primaryPals:sub(1, 6 * 32 + 2) .. u16(31) .. primaryPals:sub(6 * 32 + 5)
secondaryPals = secondaryPals:sub(1, 6 * 32 + 2) .. u16(31 * 1024) .. secondaryPals:sub(6 * 32 + 5)
local page = u16(8) .. u16(1) .. string.char(1, 7, 0, 6) .. u16(650)
local blob = "SV3M" .. u16(1) .. u16(0) .. u16(1) .. u16(1) .. "PAGE" .. u16(#page) .. u16(0) .. page
local src = ModelTex.source(primaryTiles, secondaryTiles, primaryPals, secondaryPals, ModelTex.FRLG)
local px = {}
local w = ModelTex.decode(blob, src, function()
  return function(x, _, r, g, b) px[x] = { r, g, b } end
end)
check(w == 8 and px[0] ~= nil, "FRLG page op resolves secondary tile 650 as its tile 10")
check(px[0] and px[0][1] == 255 and px[0][3] == 0, "FRLG palette 6 is the primary tileset's")

do
  local files = {
    ["data/generated/gba/map_tree/maps/0_0/header.json"] =
      '{"layoutId":2,"primaryTileset":"ts_p","secondaryTileset":"ts_here"}',
    ["data/generated/gba/map_tree/maps/0_1/header.json"] =
      '{"layoutId":1,"primaryTileset":"ts_p","secondaryTileset":"ts_page"}',
  }
  for _, ts in ipairs({ "ts_p", "ts_here", "ts_page" }) do
    files["data/generated/gba/map_tree/tilesets/" .. ts .. "/tiles.4bpp"] = ts
    files["data/generated/gba/map_tree/tilesets/" .. ts .. "/palettes.bin"] = string.rep("\0", 512)
  end
  local slots = { FR_HERE = "0_0", FR_PAGE = "0_1" }
  local saved, names = {}, {}
  for name, mod in pairs({
    ["src.core.GameVersion"] = { get = function() return "firered" end },
    ["src.core.game3.dataset"] = { cache = function() return { read = function(_, rel) return files[rel] end } end },
    ["src.import.gba.map_catalog"] = {
      slotKeyFor = function(id) return slots[id] end,
    },
  }) do
    saved[name], names[#names + 1] = package.loaded[name], name
    package.loaded[name] = mod
  end
  local read = V.read
  V.read = function(rel)
    if rel == "gen3/e3ds/frlg_layout_slots.txt" then return "1 0_1\n2 0_0\n" end
    return read(rel)
  end
  local shared = "SV3M" .. u16(1) .. u16(1) .. u16(1) .. u16(1)
  local here = ModelTex.pageSource(shared, "FR_HERE")
  check(here and here.tilesets and here.tilesets[2] == "ts_page",
    "a page shared by two layouts decodes with the tilesets of the layout it was encoded for")
  check(ModelTex.pageSource("SV3M" .. u16(1) .. u16(2) .. u16(1) .. u16(1), "FR_HERE").tilesets[2] == "ts_here",
    "a page of the map's own layout decodes with the map's tilesets")
  for _, name in ipairs(names) do package.loaded[name] = saved[name] end
  V.read = read
end

do
  local K = require("src.import.gba.rse.boot_gfx")
  local bytes = {}
  for i = 0, 16 * 32 - 1 do bytes[#bytes + 1] = string.char((i * 37 + 11) % 256) end
  local blob = table.concat(bytes)
  local pixels = {}
  for y = 0, 7 do
    for x = 0, 127, 2 do
      local b = blob:byte(math.floor(x / 8) * 32 + y * 4 + x % 8 / 2 + 1)
      pixels[#pixels + 1] = b % 16
      pixels[#pixels + 1] = math.floor(b / 16)
    end
  end
  local pal = {}
  for i = 0, 15 do pal[i] = i * 2 end
  local png = K.encodeIndexed(128, 8, pixels, pal, false, 16)
  check(ModelTex.tilesFromPng and ModelTex.tilesFromPng(png, #blob) == blob,
    "a named tileset's tiles.png decodes back to its 4bpp tiles")
  local files = {
    ["data/generated/gba/map_tree/maps/HereTown/header.json"] =
      '{"layoutId":3,"primaryTileset":"gTileset_General","secondaryTileset":"gTileset_HereTown"}',
  }
  for _, ts in ipairs({ "gTileset_General", "gTileset_HereTown" }) do
    files["data/generated/gba/map_tree/tilesets/" .. ts .. "/tiles.png"] = png
    files["data/generated/gba/map_tree/tilesets/" .. ts .. "/meta.json"] = '{"tiles_bytes":512}'
    files["data/generated/gba/map_tree/tilesets/" .. ts .. "/palettes.bin"] = string.rep("\0", 512)
  end
  local saved, names = {}, {}
  for name, mod in pairs({
    ["src.core.GameVersion"] = { get = function() return "firered" end },
    ["src.core.game3.dataset"] = { cache = function() return { read = function(_, rel) return files[rel] end } end },
    ["src.import.gba.map_catalog"] = { slotKeyFor = function(id) return id == "FR_HERE_TOWN" and "0_2" or nil end },
    ["src.import.gba.map_tree"] = { folder = function(slot) return slot == "0_2" and "HereTown" or nil end },
  }) do
    saved[name], names[#names + 1] = package.loaded[name], name
    package.loaded[name] = mod
  end
  local src = ModelTex.sourceFor("FR_HERE_TOWN")
  check(src and src.tiles and src.tiles[1] == blob and src.tiles[2] == blob,
    "a map in a named cache folder textures from its tiles.png")
  check(src and src.tilesets and src.tilesets[2] == "gTileset_HereTown",
    "a named cache folder keeps the header's tileset names")
  for _, name in ipairs(names) do package.loaded[name] = saved[name] end
end

local open = false
for _, s in ipairs(Models.swapsOf(byName.LAYOUT_SEVEN_ISLAND_HOUSE_ROOM1) or {}) do
  if s.id == 264 and s.key == byName.LAYOUT_SEVEN_ISLAND_HOUSE_ROOM1_DOOR_OPEN then open = true end
end
check(open, "Seven Island Room 1 swaps to its open-door layout's models")

local function placeOf(layout, x, y, w, h)
  local key = byName[layout]
  local M = key and Models.parse(Models.blob(key))
  for _, p in ipairs(M and M.places or {}) do
    if p.x == x and p.y == y and p.model.w == w and (not h or p.model.h == h) then return p, M end
  end
end

local function deepHouse(layout, x, y, w)
  local p, M = placeOf(layout, x, y, w, 4)
  if not p then return false end
  local m = p.model
  for i = 0, m.w - 1 do
    local v = M.blob:byte(m.heights + m.w + i + 1)
    if v == 0 or v == 255 then return false end
  end
  return true
end
for _, h in ipairs({ { "LAYOUT_TWO_ISLAND", 32, 6, 5 }, { "LAYOUT_THREE_ISLAND", 11, 9, 5 },
    { "LAYOUT_THREE_ISLAND", 12, 16, 5 }, { "LAYOUT_TWO_ISLAND_CAPE_BRINK", 11, 13, 5 },
    { "LAYOUT_FOUR_ISLAND", 24, 23, 5 }, { "LAYOUT_FOUR_ISLAND", 11, 10, 4 }, { "LAYOUT_SIX_ISLAND", 15, 14, 5 },
    { "LAYOUT_SEVEN_ISLAND", 10, 6, 5 }, { "LAYOUT_SIX_ISLAND_WATER_PATH", 4, 10, 5 },
    { "LAYOUT_SIX_ISLAND_WATER_PATH", 10, 16, 5 } }) do
  check(deepHouse(h[1], h[2], h[3], h[4]),
    ("%s house at %d,%d stands on its three collision rows"):format(h[1], h[2], h[3]))
end

local function minVert(p, M, axis)
  local lo = math.huge
  for i = 0, p.model.mesh.nv - 1 do
    lo = math.min(lo, s16(M.blob, p.model.mesh.verts + i * 11 + axis))
  end
  return lo
end
local lab, labM = placeOf("LAYOUT_CINNABAR_ISLAND", 5, 6, 7, 4)
check(lab and minVert(lab, labM, 4) <= Models.POS_Q, "Cinnabar lab reaches back over its first collision row")

do
  local p, M = placeOf("LAYOUT_ONE_ISLAND_POKEMON_CENTER_1F", 12, 1, 6)
  local lo, hi = math.huge, -math.huge
  for _, q in ipairs(M and M.places or {}) do
    if q.x == 12 and q.model.top * 16 == 17 then
      local mesh = q.model.mesh
      for i = 0, mesh.nv - 1 do
        local o = mesh.verts + i * 11
        if s16(M.blob, o + 2) * 16 == 17 * Models.POS_Q then
          local x = s16(M.blob, o)
          lo, hi = math.min(lo, x), math.max(hi, x)
        end
      end
    end
  end
  check(p and lo == 0 and hi == 6 * Models.POS_Q, "One Island network machine stands its full six tiles, side frames included")
  local console = placeOf("LAYOUT_ONE_ISLAND_POKEMON_CENTER_1F", 12, 3, 6)
  local front, back = -math.huge, math.huge
  for _, q in ipairs(p and console and { p, console } or {}) do
    local mesh = q.model.mesh
    for i = 0, mesh.nv - 1 do
      local o = mesh.verts + i * 11
      if s16(M.blob, o + 2) * 16 > Models.POS_Q then
        local z = q.y * Models.POS_Q + s16(M.blob, o + 4)
        if q == p then front = math.max(front, z) else back = math.min(back, z) end
      end
    end
  end
  check(front >= back, "One Island network machine's tank stands against its console, no floor between them")
end

local graves = { [2] = 85, [3] = 60, [4] = 62, [5] = 58, [6] = 74, [7] = 145 }
for f = 2, 7 do
  local key = byName["LAYOUT_POKEMON_TOWER_" .. f .. "F"]
  local P = key and Models.parse(Models.blob(key))
  local n = 0
  for _, p in ipairs(P and P.places or {}) do
    if p.model.w == 1 and p.model.h == 1 then n = n + 1 end
  end
  check(n == graves[f], ("Pokemon Tower %dF stands a grave on every grave cell (%d of %d)"):format(f, n, graves[f]))
end
check(placedAt("LAYOUT_POKEMON_TOWER_2F", 9, 9, 1) and placedAt("LAYOUT_POKEMON_TOWER_2F", 9, 2, 1)
  and placedAt("LAYOUT_POKEMON_TOWER_7F", 2, 11, 1), "2F rows and 7F gold edge graves are modelled")
for f, mt in pairs({ [2] = 0x2D6, [4] = 0x2DA }) do
  local p = placeOf("LAYOUT_POKEMON_TOWER_" .. f .. "F", 2, 8, 1, 1)
  check(p and p.when == mt and p.whenX == 0 and p.whenY == 0,
    ("Pokemon Tower %dF grave under the stairwell rail at 2,8 is modelled on its own drawing"):format(f))
end

for _, c in ipairs({ { "LAYOUT_VERMILION_CITY", 35, 21 }, { "LAYOUT_VERMILION_CITY", 22, 34 },
    { "LAYOUT_SSANNE_EXTERIOR", 31, 3 } }) do
  local p, M = placeOf(c[1], c[2], c[3], 3, 3)
  local low = math.huge
  for i = 0, (p and p.model.mesh.nv or 0) - 1 do
    local o = p.model.mesh.verts + i * 11
    local x = s16(M.blob, o) * 16 / Models.POS_Q
    if x < 2 or x > 46 then low = math.min(low, s16(M.blob, o + 2)) end
  end
  check(p and low * 16 >= 32 * Models.POS_Q,
    ("%s canopy at %d,%d clears the player's head"):format(c[1], c[2], c[3]))
  check(p and p.model.walkUnder == true, ("%s canopy at %d,%d is walked under"):format(c[1], c[2], c[3]))
end
local walkedUnder = 0
for _, key in pairs(byName) do
  local M = Models.parse(Models.blob(key))
  for _, m in ipairs(M and M.models or {}) do
    if m.walkUnder then walkedUnder = walkedUnder + 1 end
  end
end
check(walkedUnder == 3, ("only the three dock canopies are walked under (%d)"):format(walkedUnder))
for _, c in ipairs({ { "LAYOUT_VERMILION_CITY", 36, 22 }, { "LAYOUT_VERMILION_CITY", 23, 35 },
    { "LAYOUT_SSANNE_EXTERIOR", 32, 4 } }) do
  local key = byName[c[1]]
  local blob = key and Models.blob(key)
  local snap = blob and { models = blob, W = 256, H = 256, modelTier = "stack", hash = "stack-tier" }
  check(snap and Models.cellAt(key, c[2], c[3], snap),
    ("%s canopy over %d,%d stays a model on the stack tier"):format(c[1], c[2], c[3]))
end

os.exit(failed == 0 and 0 or 1)
