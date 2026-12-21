local root = (arg[0]:match("^(.*)[/\\]tests[/\\][^/\\]+$") or ".")
local current
local function noop() end
local modules = {
  Structures = { MARGIN = 12, forMap = function() return current end },
  BuildBudget = { tick = noop, check = noop },
  GridKey = dofile(root .. "/lib/GridKey.lua"),
}
local V = { require = function(name) return modules[name] or {} end }
modules.Buildings = assert(loadfile(root .. "/lib/Buildings.lua"))(V)
local builder = assert(loadfile(root .. "/lib/GeometryBuilder.lua"))(V)
local map = { def = { width = 1, height = 1 }, tileset = {} }
local mask = { { 0, 32, 32, 64 } }
local failed = 0
local function check(ok, label)
  print((ok and "PASS " or "FAIL ") .. label)
  if not ok then failed = failed + 1 end
end

local function count(part, masks)
  local n = 0
  builder.emit(map, part, masks, { pushRaw = function() n = n + 1 end }, nil, 1)
  return n
end

local function wall(outdoor, roofRows, depth)
  current = { outdoor = outdoor, tw = 4, th = 4, tileAt = {}, shapeAt = {},
              skip = {}, ground = {}, objectQuads = {}, runs = {} }
  local group = { n = 0 }
  for _, z in ipairs({ 31, 32, 36 }) do
    for _, value in ipairs({ 0,0,z, 32,0,z, 32,8,z, 0,8,z, 0,1, 1,1, 1,0, 0,0, 1,1 }) do
      group[#group + 1] = value
    end
    group.n = group.n + 1
  end
  modules.Buildings.stamp(current, map, group, 0, 0, 4, 4, { roofRows = roofRows, depth = depth })
end

wall(true, 16)
check(count("body") == 3, "recess, facade and eave stay together in the body")
check(count("ring") == 0, "no duplicate facade in the ring")
check(count("body") + count("ring", mask) == 3, "south connection keeps the facade")
wall(false, 16)
check(count("body") == 1 and count("ring") == 2, "indoor clipping")
wall(true, 0)
check(count("body") + count("ring", mask) == 1, "unroofed objects retain clipping")
wall(true, 16, 2)
check(current.objectQuads[1].mz == 16, "shorter tower depth keeps the door on the front tile")

local profile = dofile(root .. "/data/voxel_heights.lua")
local order = {}
for i, t in ipairs(profile.buildings.TILESET_JOHTO) do order[t.id] = i end
for _, name in ipairs({ "gen2_pagoda", "gen2c_pagoda", "gen2_pagoda_tall", "gen2c_pagoda_tall" }) do
  local t = profile.buildings.TILESET_JOHTO[order[name]]
  check(order[name] < order.gen2_ledge_w and t.keep and t.keep[1] == 59 and t.keep[2] == 61,
        name .. " matches before ledges and keeps both corners")
end
for _, key in ipairs({ "TILESET_JOHTO", "TILESET_BATTLE_TOWER_OUTSIDE" }) do
  for _, t in ipairs(profile.buildings[key]) do
    if t.id:match("^gen2c_") and t.id ~= "gen2c_battle_tower_gate" then
      local bank, gap = false, false
      for _, row in ipairs(t.tiles) do
        for _, id in ipairs(row) do
          bank = bank or id >= 128
          gap = gap or (id >= 96 and id < 128)
        end
      end
      check(bank and not gap, t.id .. " bank 1")
    end
  end
end
local kanto = {}
for _, t in ipairs(profile.buildings.TILESET_KANTO) do kanto[t.id] = t end
for _, name in ipairs({ "gen2_kanto_plant", "gen2_kanto_office_4x6", "gen2_kanto_gym" }) do
  local t = kanto[name]
  check(t and t.roofBack == 8 and t.roofFront == 8 and t.roofCycle[1] == 8 and t.roofCycle[2] == 15,
        name .. " repeats the diamond tile without trim")
end
local gabled
for _, t in ipairs(profile.buildings.OVERWORLD) do if t.id == "gabled_house" then gabled = t end end
local kh = kanto.gen2_kanto_house
check(gabled and kh and kh.roofRows == gabled.roofRows and kh.roofBack == gabled.roofBack
      and kh.roofFront == gabled.roofFront and kh.roofCycle[1] == gabled.roofCycle[1]
      and kh.roofCycle[2] == gabled.roofCycle[2] and kh.frontEave == gabled.frontEave
      and kh.ledge and kh.ledge[1] == gabled.ledge[1] and kh.ledge[2] == gabled.ledge[2],
      "gen2_kanto_house keeps the upper-floor windows and eave band off the roof")
for name, pair in pairs({
  gen2_kanto_center_north = { "ROUTE_9", 8 },
  gen2_kanto_gate_south = { "SAFFRON_CITY", 8 },
  gen2_kanto_tower_clipped = { "ROUTE_10_SOUTH", 24 },
}) do
  local front, rear = kanto[name], kanto[name .. "_rear"]
  check(front and rear and rear.maps[1] == pair[1] and front.joinBack
        and rear.tiles == front.topRows and rear.bottomRows == front.tiles
        and #rear.tiles + #front.tiles == pair[2], name .. " shares the full elevation")
end
local function building(set, id)
  for _, t in ipairs(profile.buildings[set]) do
    if t.id == id then
      local sp = { W = #t.tiles[1] * 8, H = (#t.tiles + #(t.topRows or {})) * 8, col = {}, inside = {} }
      for i = 0, sp.W * sp.H - 1 do sp.col[i], sp.inside[i] = 1, true end
      return modules.Buildings._model(sp, t), t
    end
  end
end

local function face(m, x0, x1, height, sy)
  for x = x0, x1 do
    for row = 0, 15 do
      if m.at(x, height - row - 1, m.zmax) ~= (sy + row) * m.W + x then return false end
    end
  end
  return true
end

local house, spec = building("MANSION", "celadon_roof_house")
check(house and spec.maps[1] == "CELADON_MANSION_ROOF" and spec.tiles[7][3] == 81
      and spec.tiles[8][4] == 84 and face(house, 16, 31, 16, 48), "roof house keeps the complete door and sign row")
if house then
  for z = 1, house.zmax - 1 do
    for x = 16, 31 do
      local i = house.at(x, house.ytop, z)
      assert(i < 48 * house.W and i - x == house.at(8, house.ytop, z) - 8)
    end
  end
end
for _, id in ipairs({ "indigo_entry", "indigo_west", "indigo_east" }) do
  local m = building("PLATEAU", id)
  local sy = m.zmax + 1 - 48
  check((id == "indigo_east" or face(m, 0, 15, 48, sy))
        and (id == "indigo_west" or face(m, m.W - 16, m.W - 1, 48, sy)),
        id .. " keeps both halves of the figures below the cap")
end
for _, side in ipairs({ "west", "east" }) do
  local m, t = building("TILESET_JOHTO_MODERN", "gen2_goldenrod_radio_tower_" .. side)
  local start = #(t.topRows or {}) * 8
  check(start > 0 and t.panes == false and face(m, 8, 23, #t.tiles * 8, start)
        and m.at(16, m.ytop, 32) < start * m.W, side .. " tower emblem stays on the face")
end
local tower = building("TILESET_BATTLE_TOWER_OUTSIDE", "gen2c_battle_tower")
local plain = true
for z = 1, tower.zmax - 1 do
  for x = 48, 111 do
    local i = tower.at(x, tower.ytop, z)
    if i ~= tower.at(32 + x % 8, tower.ytop, z) then plain = false end
  end
end
check(plain, "battle tower continues the roof across the glass shaft")
assert(failed == 0, failed .. " exterior checks failed")
