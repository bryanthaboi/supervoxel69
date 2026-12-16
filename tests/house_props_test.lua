local root = arg[0]:match("^(.*)/tests/") or "."
local profile = dofile(root .. "/data/voxel_heights.lua")
local V = {require = function() return {tick = function() end} end}
local buildings = assert(loadfile(root .. "/lib/Buildings.lua"))(V)
local function model(id, tileset)
  for key, list in pairs(profile.buildings) do
    for _, t in ipairs(list) do
      if t.id == id and (not tileset or key == tileset) then
        local sp = {W = #t.tiles[1] * 8, H = #t.tiles * 8, col = {}, inside = {}}
        if t.bottomRows then sp.H = sp.H + #t.bottomRows * 8 end
        for i = 0, sp.W * sp.H - 1 do sp.col[i], sp.inside[i] = i % 4, true end
        return buildings._model(sp, t)
      end
    end
  end
  error(id)
end

do
  local libs = { BuildBudget = { tick = function() end } }
  local env = { data = function() return profile end, require = function(name) return libs[name] end }
  for _, name in ipairs({ "GridKey", "StructureMatcher", "TileShape" }) do
    libs[name] = assert(loadfile(root .. "/lib/" .. name .. ".lua"))(env)
  end
  local key = libs.GridKey.of
  local trees = assert(loadfile(root .. "/lib/Gen12Trees.lua"))(env)
  local pixels = { getDimensions = function() return 128, 128 end }
  function pixels:getPixel(x, y)
    local dark = y ~= 31 or x % 16 == 7
    if y == 30 then dark = x % 16 == 6 or x % 16 == 9 end
    local v = dark and 0 or 1
    return v, v, v, 1
  end
  for _, t in ipairs({ profile.tilesets.TILESET_JOHTO.trees[1], profile.tilesets.TILESET_JOHTO.trees[2],
      profile.tilesets.TILESET_JOHTO_MODERN.trees[1], profile.tilesets.TILESET_FOREST.trees[2] }) do
    local g = { tileAt = {}, shapeAt = {}, skip = {}, ground = {}, roundStamps = {} }
    for y, row in ipairs(t.tiles) do
      for x, tile in ipairs(row) do g.tileAt[key(x - 1, y - 1)] = tile end
    end
    assert(trees.bind(g, {tileset = {}}, pixels, { t })(0, 0))
    local left, right = 99, -99
    for _, q in ipairs(g.roundStamps[1].quads) do
      for i = 1, 4 do
        if q[i][2] == 0 then
          left, right = math.min(left, q[i][1]), math.max(right, q[i][1])
        end
      end
    end
    assert(left == -2 and right == 2, t.id)
  end
  local grove = { tileAt = {}, shapeAt = {}, skip = {}, ground = {}, roundStamps = {} }
  local stamp = trees.bind(grove, { tileset = {} }, pixels, profile.tilesets.TILESET_ELITE_FOUR_ROOM.trees)
  for _, pos in ipairs({ { 0, 12 }, { 16, 12 }, { 0, 20 }, { 16, 20 }, { 4, 24 }, { 12, 24 } }) do
    local x, y = pos[1], pos[2]
    for dy, row in ipairs({ { 11, 12, 13 }, { 27, 28, 29 }, { 46, 47, 10 } }) do
      for dx, tile in ipairs(row) do grove.tileAt[key(x + dx - 1, y + dy - 1)] = tile end
    end
    assert(stamp(x, y) and not stamp(x, y))
    for dy = 0, 2 do
      for dx = 0, 2 do assert(grove.ground[key(x + dx, y + dy)] == 31) end
    end
    assert(not grove.skip[key(x + 3, y)])
  end
  assert(#grove.roundStamps == 6 and grove.roundStamps[6].r == 12)
  local function border(id, top, bottom, depth)
    local map = { id = id, tileset = { id = "TILESET_" .. id, animatedTiles = {}, collision = {}, imageHeight = 128 } }
    local shapes = libs.TileShape.forMap(map)
    local g = { tw = 12, th = 12, tileAt = {}, shapeAt = {}, skip = {}, ground = {}, objectQuads = {} }
    for y = 0, 11 do
      for x = 0, 11 do
        local k = key(x, y)
        if y < depth or y == 11 or x == 0 or x == 11 or (x == 5 and y == 6) then
          local t = y % 2 == 0 and top or bottom
          g.tileAt[k], g.shapeAt[k] = t, shapes[t]
        else
          g.tileAt[k], g.shapeAt[k] = 1, shapes.classes.ground
        end
      end
    end
    g.skip[key(4, 0)], g.skip[key(4, 1)] = true, true
    if id == "PLAYERS_ROOM" then
      g.tileAt[key(4, 1)], g.tileAt[key(5, 1)] = 59, 60
      g.skip[key(5, 0)], g.skip[key(5, 1)] = true, true
    elseif id == "ELITE_FOUR_ROOM" then
      for _, tile in ipairs({ 14, 30, 31, 36, 80, 90, 92, 93 }) do assert(shapes[tile].h == 0, tile) end
      for i, tile in ipairs({ 19, 11, 14, 80, 36 }) do
        local k = key(11, i + 5)
        g.tileAt[k], g.shapeAt[k] = tile, shapes[tile]
      end
    elseif id == "CAVE" then
      local block = {}
      for i = 1, 16 do block[i] = 22 end
      map.def, map.tileset.blocks = { borderBlock = 9 }, { [10] = block }
      for y = 0, 1 do g.tileAt[key(8, y)], g.shapeAt[key(8, y)] = 22, shapes[22] end
    end
    libs.TileShape.roomPanels(g, map)
    if id == "ELITE_FOUR_ROOM" then for y = 6, 10 do assert(not g.skip[key(11, y)]) end end
    if id == "CAVE" then assert(g.ground[key(6, 3)] == 22 and not g.skip[key(8, 0)]) end
    assert(g.skip[key(0, 6)] and g.skip[key(6, 11)] and not g.skip[key(5, 6)], id)
    local face = {}
    for _, q in ipairs(g.objectQuads) do
      if q[1][1] == 48 then
        for i = 1, 4 do assert(q[i][3] == depth * 8, id) end
        face[q[1][2]] = math.floor(q.uv[4][1] * 16) + 16 * math.floor(q.uv[4][2] * 16)
      end
    end
    assert(face[8] == top and face[0] == bottom, id)
    if id == "PLAYERS_ROOM" then assert(#g.objectQuads == 20 and g.objectQuads[1][1][3] == 15) end
  end
  border("UNDERGROUND", 4, 20, 2)
  border("ELITE_FOUR_ROOM", 16, 16, 4)
  border("CAVE", 37, 38, 4)
  border("DARK_CAVE", 38, 39, 4)
  border("ICE_PATH", 6, 22, 4)
  assert(profile.tilesets.TILESET_ICE_PATH.wallBaseBlock == 0x19)
  border("LIGHTHOUSE", 94, 74, 4)
  assert(profile.tilesets.TILESET_LIGHTHOUSE.wallDepth >= 8)
  border("RUINS_OF_ALPH", 6, 22, 2)
  border("PLAYERS_HOUSE", 17, 17, 2)
  border("PLAYERS_ROOM", 2, 2, 2)
  local tv = model("gen2_room_tv")
  assert(tv.at(8, 0, 30) == 31 * 16 + 8 and tv.at(8, 15, 28) == 16 * 16 + 8)
  assert(not tv.at(8, 0, 15) and tv.at(8, 22, 20) == 9 * 16 + 8)
  for name, back in pairs({
    house_picture = 15, radio_sign = 15, store_directory = 15, club_sign = 15, gate_notice = 15,
    prize_notice = 14, gate_door = 12, cabin_hatch = 13, lift_doors = 13, hall_lift = 21,
    wood_window = 11, house_window = 12, lab_window = 12, lab_open_window = 12,
    lift_inside = 15, lift_outside = 15, lift_controls = 15, mobile_window = 23,
    mobile_window_lights = 31, mobile_wall_screen = 15, mobile_side_panel = 15, mobile_display_post = 31,
    link_pads = 15, link_screen = 15, link_console = 15, link_machine = 15,
  }) do
    local part = model("gen2_" .. name)
    for z = 0, back - 1 do
      for y = 0, part.ytop do assert(not part.at(6, y, z), name) end
    end
  end
end

do
  local rock = model("gen2_breakwater", "TILESET_PORT")
  for _, z in ipairs({ 0, 15 }) do
    for x = 0, 15 do assert(not rock.at(x, 0, z)) end
  end
  assert(rock.at(1, 2, 6) and not rock.at(1, 3, 6))
  assert(rock.at(2, 7, 6) and not rock.at(2, 8, 6))
  assert(rock.at(4, 2, 14) == 12 * 16 + 4 and not rock.at(3, 0, 14))
  assert(rock.at(6, 12, 5) == 2 * 16 + 6 and not rock.at(6, 13, 5))
  for _, t in ipairs(profile.buildings.TILESET_PORT) do
    if t.id == "gen2_breakwater" then
      for i, tile in ipairs({ 1, 2, 17, 18 }) do
        assert(t.keep[i] == tile and profile.tilesets.TILESET_PORT.water[i] == tile)
      end
    end
  end
end

for _, set in ipairs({ "TILESET_JOHTO", "TILESET_JOHTO_MODERN" }) do
  local buoy = model("gen2_buoy", set)
  assert(buoy.at(3, 2, 5) == 5 * 8 + 3 and not buoy.at(3, 3, 5))
  assert(buoy.at(4, 4, 3) == 2 * 8 + 4 and not buoy.at(4, 5, 3))
  assert(not buoy.at(2, 0, 4) and not buoy.at(4, 0, 6))
  for _, t in ipairs(profile.buildings[set]) do
    if t.id == "gen2_buoy" then assert(t.tiles[1][1] == 88 and t.keep[1] == 88) end
  end
  local run = model("gen2_johto_rail_run", set)
  for _, tile in ipairs({ 74, 89, 90 }) do
    assert(profile.tilesets[set].prop_ground[tile] == 6)
  end
  for z = 0, 7 do
    assert(run.at(3, 9, z) and not run.at(0, 9, z) and not run.at(7, 9, z))
    assert((run.at(3, 0, z) ~= nil) == (z >= 2 and z <= 6))
  end
  assert(run.at(3, 15, 4) == 8 + 3)
  for _, x in ipairs({ 1, 5 }) do
    assert(run.at(x, 9, 4) and not run.at(x, 7, 4) and not run.at(x, 11, 4))
  end
  for _, name in ipairs({ "north", "south", "junction" }) do
    local turn = model("gen2_johto_rail_" .. name, set)
    local join = name == "north" and 9 or 17
    for x = 0, 7 do assert(turn.at(x, 9, join) and turn.at(x, 9, join + 5)) end
    assert(not turn.at(0, 9, join - 1) and not turn.at(7, 9, join + 6))
    for z = name == "north" and 9 or 0, name == "south" and 22 or turn.zmax do
      assert(turn.at(3, 9, z))
    end
  end
end

do
  local post = model("gen2_kanto_post", "TILESET_KANTO")
  assert(post.ytop == 11 and not post.at(1, 0, 5) and not post.at(6, 0, 10))
  for z = 5, 10 do
    local edge = z == 5 or z == 10
    assert(post.at(3, 11, z) == (edge and 3 or 4) * 8 + 3)
    for x = 0, 7 do
      local inside = x >= (edge and 2 or 1) and x <= (edge and 5 or 6)
      for y = 0, 11 do assert((post.at(x, y, z) ~= nil) == inside) end
    end
  end
  for y = 0, 10 do assert(post.at(3, y, 10) == 7 * 8 + 3) end
end

do
  local kanto = profile.tilesets.TILESET_KANTO
  assert(kanto.cylinder_vox[42] == "pole_stone")
  assert(kanto.walk_flat[1] == 75)
  local edges = {}
  for _, t in ipairs(profile.buildings.TILESET_KANTO) do
    local side = t.id:match("^gen2_seafoam_(%a+)_")
    if side then
      assert(t.vox == "crystal_ledge_" .. side and not t.voxScale and t.maps[1] == "ROUTE_20")
      assert(#t.tiles == 1 and #t.tiles[1] == 1)
      edges[side] = true
    end
  end
  for _, side in ipairs({ "nw", "n", "ne", "w", "c", "e", "sw", "s", "se" }) do assert(edges[side]) end
  for _, set in ipairs({ "TILESET_JOHTO_MODERN", "TILESET_KANTO", "TILESET_JOHTO" }) do
    local cave
    local modern = set == "TILESET_JOHTO_MODERN"
    local johto = set == "TILESET_JOHTO"
    for _, t in ipairs(profile.buildings[set]) do
      if t.vox == "crystal_cave_entrance" and t.tiles[1][1] == (modern and 69 or johto and 70 or 72) then cave = t end
    end
    assert(cave and cave.blockOffset[1] == (modern and 2 or 0) and cave.blockOffset[2] == 2)
    assert(cave.blockIds[(modern or johto) and 0x73 or 0x06] and (modern or johto or cave.blockIds[0x70]))
    assert(cave.voxScale * 10 >= 16 and cave.voxScale * 8 + cave.voxOffset[1] == 8)
    assert(cave.voxOffset[2] + 2 * cave.voxScale < 1 and cave.voxOffset[3] >= 8)
    local back = model("gen2_" .. set:sub(9):lower() .. "_cave_back")
    for x = 0, 15 do
      local top = (x < 2 or x > 13) and 13 or 15
      assert(back.at(x, top, 18) == (x < 2 and 15 or 14) * 16 + x)
      assert(not back.at(x, top + 1, 18))
    end
    for y = 0, 16 do
      for x = 2, 13 do assert(back.at(x, y, 15) == 14 * 16 + x) end
    end
  end
  local well = model("gen2_slowpoke_well")
  assert(profile.buildings.TILESET_JOHTO_MODERN[1].id == "gen2_slowpoke_well")
  assert(not well.at(3, 0, 0) and well.at(3, 0, 18) and not well.at(3, 0, 35))
  for z = 16, 31 do
    assert(well.at(8, 14, z) and well.at(39, 14, z))
    assert(well.at(24, 0, z) and not well.at(24, 1, z))
  end
  for z = 32, 47 do
    local h = 7 - 2 * math.floor((z - 32) / 4)
    assert(well.at(24, h, z) and not well.at(24, h + 1, z))
  end
  for _, set in ipairs({ "cave", "dark_cave" }) do
    local arch = model("gen2_" .. set .. "_passage")
    for z = 0, 15 do assert(arch.at(8, 19, z) == (16 + z) * 16 + 8) end
    for y = 0, 16 do assert(arch.at(8, y, 13) == 6 * 16 + 8) end
    for z = 14, 15 do
      assert(arch.at(0, 0, z) and arch.at(15, 0, z))
      for x = 2, 13 do
        for y = 1, 15 do assert(not arch.at(x, y, z)) end
      end
    end
  end
end

do
  local offering = model("gen2_headstone_offering")
  for z = 16, 23 do
    for y = 0, offering.ytop do
      for x = 0, 15 do assert(not offering.at(x, y, z)) end
    end
  end
  for _, stone in ipairs({ model("gen2_headstone"), offering }) do
    assert(stone.at(6, 8, 7) == 7 * 16 + 6)
    assert(stone.at(6, 2, 9) == 14 * 16 + 6)
    assert(not stone.at(14, 2, 9))
  end
  assert(offering.at(8, 2, 15) == 21 * 16 + 8)
  assert(offering.at(15, 2, 15) == 21 * 16 + 15)
  assert(offering.at(10, 4, 11) == 16 * 16 + 10)
end

do
  local function panel(name, width, x, back, front, low, high, row, face)
    local unit = model("gen2_" .. name)
    for y = low, high do
      assert(unit.at(x, y, back) == row * width + x, name)
      if front then assert(unit.at(x, y, front) == (face - y) * width + x, name) end
    end
  end
  panel("tv_console", 16, 6, 1, 13, 1, 11, 3, 15)
  panel("fridge", 16, 3, 6, 21, 1, 16, 2, 23)
  panel("vending_machine", 16, 8, 16, 31, 1, 22, 8, 31)
  assert(model("gen2_vending_machine").at(1, 12, 22) == 3 * 16 + 1)
  panel("living_tv", 16, 6, 8, 20, 9, 17, 3, 23)
  panel("copy_tv", 16, 6, 8, 20, 9, 17, 3, 23)
  panel("drawers", 16, 7, 0, 14, 1, 6, 7, 15)
  panel("house_tv", 16, 6, 8, 20, 8, 17, 5, 22)
  panel("house_radio", 16, 6, 8, 20, 8, 15, 15, 22)
  panel("room_pc", 32, 7, 8, 17, 8, 16, 4, 21)
  panel("room_pc", 32, 21, 15, 25, 8, 12, 16, 29)
  panel("tower_terminal", 16, 7, 10, 25, 11, 22, 7, 31)
  panel("tower_pc", 16, 8, 11, 22, 9, 17, 8, 26)
  panel("center_cabinet", 16, 8, 14, 29, 1, 24, 5, 31)
  panel("underground_switch", 16, 8, 0, 31, 8, 14, 14, 31)
  panel("director_terminal", 16, 7, 8, 17, 9, 14, 4, 19)
  panel("reception", 16, 7, 0, 9, 9, 14, 4, 19)
  panel("corner_terminal", 16, 8, 8, 17, 9, 20, 1, 22)
  for _, name in ipairs({ "center_healer", "lab_healer", "mobile_machine" }) do
    panel(name, 32, 15, 0, 7, 14, 18, 1, 21)
  end
end

local desk = model("gen2_players_house_table")
for _, z in ipairs({ 3, 27 }) do
  for _, x in ipairs({ 3, 28 }) do
    for y = 0, 6 do assert(desk.at(x, y, z), "detached leg") end
    assert(not desk.at(x, 7, z), "leg through lid")
  end
end
assert(desk.at(16, 6, 27) and not desk.at(16, 0, 27), "open under a full depth lid")
local pc = model("reds_pc")
assert(pc.at(7, 0, 12) and pc.at(7, 10, 9) and pc.at(7, 18, 9))
assert(pc.at(7, 10, 18) and not pc.at(7, 12, 18), "keyboard below monitor")
local radio = model("gen2_room_pc")
assert(radio.at(3, 0, 9) and radio.at(7, 17, 15) and radio.at(7, 7, 21) and radio.at(25, 13, 19))
assert(radio.at(19, 13, 16) == 16 * 32 + 19 and radio.at(27, 19, 17) == 9 * 32 + 27)
for _, id in ipairs({ "house_pc", "ship_pc", "red_pc", "gate_pc", "radio_pc", "center_pc", "mobile_terminal" }) do
  local unit = model("gen2_" .. id)
  for y = 6, 14 do
    assert(unit.at(7, y, 8) == 4 * 16 + 7 and unit.at(7, y, 17) == (19 - y) * 16 + 7, id)
  end
  local center = id == "center_pc" or id == "mobile_terminal"
  local first, last = center and 15 or 16, center and 18 or 20
  for row = first, last do
    assert(unit.at(7, 5, 22 - (last - row)) == row * 16 + 7, id)
  end
  assert(unit.at(7, 5, 17) == 14 * 16 + 7 and not unit.at(1, 15, 12), id)
  assert(unit.at(7, 4, 23) == (center and 19 or 15) * 16 + 7, id)
end
do
  local notes = model("gen2_research_notes")
  assert(notes.at(10, 6, 18) == 15 * 32 + 10 and notes.at(10, 5, 20) == 7 * 32 + 10)
  local study = model("gen2_mansion_pc")
  assert(study.at(9, 4, 25) and study.at(9, 9, 31) and not study.at(9, 0, 25))
  assert(study.at(4, 0, 22) and study.at(15, 0, 31))
  local book = model("gen2_trainer_book")
  assert(book.at(2, 0, 23) and not book.at(15, 0, 23) and book.at(15, 3, 23))
end
local tv, drawers = model("gen2_living_tv"), model("gen2_drawers")
assert(tv.at(8, 18, 15) and tv.at(8, 0, 15) and drawers.at(8, 7, 14))
for _, id in ipairs({"reds_tv", "reds_room_tv", "gen2_fridge"}) do
  local m = model(id)
  assert(m.at(8, 0, 7) and m.at(8, 9, 7) and m.at(8, 9, 12), id)
end
local console = model("reds_console")
assert(console.at(5, 0, 4) and console.at(5, 3, 4) and not console.at(5, 4, 4))
local register = model("gen2_mart_register")
assert(register.at(6, 0, 21) and register.at(6, 7, 21) and register.at(6, 15, 21))
assert(register.at(6, 9, 29) == 30 * 16 + 6 and not register.at(6, 11, 29))
assert(register.at(6, 7, 31) == 15 * 16 + 6)
do
  local dept = model("gen2_dept_register")
  for row = 7, 12 do
    assert(register.at(6, 10, 16 + row) == (16 + row) * 16 + 6)
    assert(dept.at(6, 10, 2 + row) == row * 16 + 6)
  end
  local gate = model("gen2_gate_register")
  for row = 14, 23 do
    assert(gate.at(5, 8, row + 1) == row * 16 + 5)
  end
  assert(gate.at(5, 12, 14) == 8 * 16 + 5 and not gate.at(5, 14, 14))
  local shelves = model("gen2_gift_shelves")
  for _, x in ipairs({ 1, 30 }) do
    for y = 1, 30 do assert(shelves.at(x, y, 20) == 9 * 32 + x) end
  end
  for row = 0, 31 do assert(shelves.at(12, 31 - row, 29) == row * 32 + 12) end
  for _, row in ipairs({ 8, 16, 23 }) do
    assert(shelves.at(12, 31 - row, 31) == row * 32 + 12)
    assert(not shelves.at(12, 32 - row, 31))
  end
  local panel = model("gen2_underground_switch")
  for z = 0, 31 do
    assert(panel.at(8, 15, z) < 16 * 16 and not panel.at(8, 16, z))
  end
  for y = 0, 14 do assert(panel.at(8, y, 31) == (31 - y) * 16 + 8) end
  local shutter = model("gen2_underground_gate")
  for z = 0, 15 do assert(shutter.at(7, 15, z) == 7) end
  for y = 0, 15 do assert(shutter.at(7, y, 15) == (15 - y) * 16 + 7) end
  for name, depth in pairs({ dept_left = 40, dept_right = 40, dept_short = 32 }) do
    local arm = model("gen2_" .. name)
    for z = 2, depth - 1 do
      assert(arm.at(1, 5, z) and not arm.at(0, 5, z))
      assert(arm.at(14, 5, z) and not arm.at(15, 5, z))
      assert(arm.at(7, 7, z) == z * 16 + 7)
    end
  end
  local bike = model("gen2_bike_register")
  for z = 24, 70 do
    assert(bike.at(7, 7, z) and not bike.at(7, 8, z))
    assert(bike.at(1, 4, z) and not bike.at(0, 4, z))
  end
  for y = 0, 7 do assert(bike.at(8, y, 71) == (71 - y) * 16 + 8) end
  local wing = model("gen2_bike_counter_end")
  for z = 0, 15 do assert(wing.at(8, 7, z) and not wing.at(8, 8, z)) end
  for y = 0, 7 do assert(wing.at(8, y, 15) < 12 * 16) end
  assert(bike.at(4, 18, 11) == 8 * 16 + 4 and bike.at(9, 11, 16) == 16 * 16 + 9)
  local bars = model("gen2_bike_front")
  assert(bars.at(7, 15, 11) == 8 * 16 + 7 and bars.at(8, 0, 17))
  assert(not bars.at(8, 0, 19) and bars.at(8, 3, 19))
  assert(not bars.at(1, 15, 15) and not bars.at(7, 16, 11))
  for _, z in ipairs({ 4, 15 }) do
    assert(bars.at(8, 0, z) == 23 * 16 + 8 and bars.at(8, 7, z) == 16 * 16 + 8)
    assert(bars.at(6, 4, z) and not bars.at(8, 2, z))
  end
  assert(bars.at(8, 12, 5) and not bars.at(8, 0, 11))
  local side = model("gen2_bike_side")
  for z = 7, 8 do
    assert(not side.at(5, 5, z) and not side.at(25, 4, z))
    assert(not side.at(15, 6, z) and not side.at(16, 5, z) and side.at(14, 5, z))
    assert(side.at(6, 4, z) == 9 * 32 + 6 and side.at(22, 3, z) == 10 * 32 + 22)
  end
  assert(side.at(6, 0, 8) == 13 * 32 + 6 and side.at(23, 0, 8) == 13 * 32 + 23)
  assert(not side.at(14, 1, 8) and side.at(19, 13, 5))
  local rack = model("gen2_bike_wall")
  assert(rack.at(9, 17, 5) == 7 * 32 + 9 and rack.at(24, 24, 5) == 24)
  for y = 0, 16 do assert(rack.at(9, y, 3) and rack.at(24, y, 3)) end
  assert(rack.at(7, 8, 4) == 7 and rack.at(25, 8, 4) == 25)
  assert(rack.at(6, 0, 5) and rack.at(27, 0, 5))
  local box = model("gen2_bike_basket")
  assert(box.at(2, 0, 13) and not box.at(2, 1, 13))
  assert(box.at(7, 8, 4) and box.at(7, 2, 8) and not box.at(7, 3, 8))
  local terminal = model("gen2_tower_terminal")
  for row = 21, 26 do
    assert(terminal.at(8, 10, row + 5) == row * 16 + 8 and not terminal.at(8, 11, row + 5))
  end
end
assert(not register.at(6, 8, 12), "clear counter next to register")
local statue = model("gen2_elite_four_room_ball")
assert(statue.at(7, 23, 24) and not statue.at(7, 23, 12), "one ball over the plinth")
local guardian = model("gen2_game_corner_statue")
assert(guardian.at(3, 27, 23) and not guardian.at(7, 27, 23), "separate ears")
local bed = model("gen2_red_bed")
assert(bed.at(8, 6, 5) and bed.at(8, 4, 17) and not bed.at(8, 5, 17), "pillow above mattress")
for _, id in ipairs({"gen2_cafe", "gen2_crystal_cafe"}) do
  local cafe = model(id)
  assert(cafe.at(12, 0, 10) and cafe.at(3, 7, 10) and not cafe.at(3, 0, 10), id)
  assert(not cafe.at(0, 7, 1) and cafe.at(8, 7, 1), "clipped corners")
end
for _, id in ipairs({"gen2_slots", "gen2_crystal_slots"}) do
  local bank = model(id)
  assert(not bank.at(3, 0, 15) and bank.at(3, 0, 16) and bank.at(29, 12, 111), id)
end
local train = model("gen2_magnet_train")
assert(train.at(80, 21, 11) and not train.at(2, 21, 11) and train.at(2, 5, 11), "tapered nose")
for _, id in ipairs({"gen2_mess_table", "gen2_crystal_mess_table"}) do
  local mess = model(id)
  assert(mess.at(15, 8, 24) and mess.at(15, 8, 56) and not mess.at(15, 8, 40), id)
end
for _, prefix in ipairs({ "gen2_", "gen2_crystal_" }) do
  for name, edge in pairs({ ship_small = 24, lighthouse_table = 40, cabin_table = 56, mess_table = 72 }) do
    local meal = model(prefix .. name)
    assert(meal.at(1, 5, edge) == (edge + 2) * 32 + 1 and not meal.at(1, 4, edge), name)
    assert(meal.at(15, 0, edge - 6) and not meal.at(7, 0, edge - 6), name)
    assert(meal.at(11, 10, 8) and not meal.at(8, 8, 8), name)
    assert(meal.at(11, 9, 14) == 9 * 32 + 11, name)
    assert(meal.at(11, 11, 8) and not meal.at(11, 11, 11) and meal.at(11, 10, 11), name)
    if edge > 24 then
      assert(meal.at(15, 8, 17) and not meal.at(8, 8, 17) and meal.at(15, 9, 23), name)
    end
  end
  local cup = model(prefix .. "cabin_drawers")
  assert(cup.at(11, 11, 14) and not cup.at(8, 8, 14))
  assert(cup.at(16, 9, 17) and not cup.at(15, 9, 17) and cup.at(15, 10, 17))
  local dish = model(prefix .. "meal")
  assert(dish.at(15, 8, 9) and not dish.at(9, 8, 10) and dish.at(15, 9, 16))
end
for _, name in ipairs({
  "house_books", "house_books_drawer", "fuji_books", "fuji_drawer", "red_drawer", "facility_books", "facility_stack",
  "rocket_books", "ship_books", "mansion_display", "kurt_books", "wall_slots", "crystal_wall_slots",
}) do
  local shelf = model("gen2_" .. name)
  for z = 14, 29 do
    for x = 0, 15 do assert(shelf.at(x, 23, z) < 8 * 16, name) end
  end
  assert(not shelf.at(0, 12, 22) and shelf.at(1, 12, 22) < 8 * 16, name)
  local last = ({ house_books = 27, house_books_drawer = 29, fuji_books = 29, fuji_drawer = 29 })[name] or 31
  for row = 8, last do assert(shelf.at(7, 31 - row, 30) == row * 16 + 7, name) end
  if last < 31 then
    for y = 0, 30 - last do assert(not shelf.at(7, y, 30), name) end
    for _, z in ipairs({ 14, 30 }) do
      for _, x in ipairs({ 1, 14 }) do assert(shelf.at(x, 0, z), name) end
    end
  end
end
for _, name in ipairs({ "house_tv", "house_radio" }) do
  local unit = model("gen2_" .. name)
  assert(not unit.at(7, 0, 22) and unit.at(7, 1, 22) == 21 * 16 + 7, name)
  assert(unit.at(1, 0, 22) and unit.at(14, 0, 7), name)
  if name == "house_radio" then
    assert(unit.at(13, 21, 10) == 13 and unit.at(7, 17, 12) == 5 * 16 + 7)
    assert(unit.at(7, 16, 20) == 6 * 16 + 7)
  else
    assert(unit.at(7, 18, 8) == 3 * 16 + 7 and unit.at(7, 18, 20) == 4 * 16 + 7)
  end
end
do
  local hall = model("gen2_hall_pc")
  for y = 0, 18 do assert(hall.at(7, y, 14) == (23 - y) * 16 + 7) end
  for z = 2, 13 do
    assert(hall.at(1, 9, z) == 3 * 16 + 1 and hall.at(7, 18, z) < 5 * 16)
  end
  assert(not hall.at(7, 0, 16))
  local floor = profile.tilesets.TILESET_ICE_PATH.prop_ground
  assert(floor[69] == 12 and floor[70] == 13)
end
do
  local tableModel = model("gen2_mansion_table")
  for z = 0, 23 do
    assert(tableModel.at(15, 6, z) == z * 32 + 15 and not tableModel.at(15, 0, z))
  end
  assert(tableModel.at(15, 4, 23) == 25 * 32 + 15 and not tableModel.at(15, 6, 24))
  for _, x in ipairs({ 3, 28 }) do
    for _, z in ipairs({ 1, 22 }) do
      for y = 0, 6 do assert(tableModel.at(x, y, z)) end
    end
  end
end
do
  local dining = model("gen2_house_table")
  for z = 0, 31 do
    assert(not dining.at(15, 0, z) and dining.at(15, 9, z) <= 24 * 32 + 15)
  end
  for _, x in ipairs({ 2, 29 }) do
    for _, z in ipairs({ 1, 30 }) do
      for y = 0, 9 do assert(dining.at(x, y, z)) end
    end
  end
end
do
  for _, name in ipairs({ "traditional_books", "traditional_drawers", "gift_case", "kurt_books" }) do
    local unit = model("gen2_" .. name)
    local short = name == "traditional_books"
    local back, front, top = short and 7 or 14, short and 22 or 30, short and 15 or 23
    for z = back + 1, front - 1 do
      for y = 1, top - 1 do assert(unit.at(1, y, z) == 4 * 16 + 1, name) end
      assert(unit.at(1, top, z) == math.floor((z - back) * 8 / (front - back + 1)) * 16 + 1, name)
    end
    for y = 0, top do assert(unit.at(7, y, front) == (8 + top - y) * 16 + 7, name) end
  end
end
do
  for name, face in pairs({ flower_box = 8, flower_box_stack = 24,
    short_plant = 8, medium_plant = 16, station_plant = 24 }) do
    local box = model("gen2_" .. name)
    for z = 1, face + 6 do
      assert(box.at(7, 0, z) and box.at(7, 7, z) == face * 16 + 7)
    end
    for y = 0, 7 do
      assert(box.at(6, y, face + 6) == (face + 7 - y) * 16 + 6)
    end
    for row = 4, face - 1, 8 do
      local x = row == 4 and 4 or 11
      local leaf = 15 - x
      assert(box.at(x, 11, row + 4) == row * 16 + x, name)
      assert(box.at(leaf, 9, row + 4) == row * 16 + leaf and not box.at(leaf, 10, row + 4), name)
      assert(not box.at(7, 11, row + 4))
    end
    assert(not box.at(7, 0, face + 7))
  end
end
do
  local function noop() end
  local grid = dofile(root .. "/lib/GridKey.lua")
  local deps = {
    GridKey = grid,
    TileShape = { key = function(ts) return ts.id end },
    VoxAssets = { preloadProfile = noop },
    BuildBudget = { tick = noop, check = noop },
  }
  local builder = assert(loadfile(root .. "/lib/Buildings.lua"))({
    data = function() return profile end,
    require = function(name) return deps[name] end,
  })
  local data = { getPixel = function() return 0, 0, 0, 1 end }
  local limits = { gen2_hedge = 76, gen2_flower_hedge = 76 }
  for set, list in pairs(profile.buildings) do
    for _, t in ipairs(list) do
      if limits[t.id] then
        local state = { tileAt = {}, skip = {} }
        for z, row in ipairs(t.tiles) do
          for x, tile in ipairs(row) do state.tileAt[grid.of(x - 1, z - 1)] = tile end
        end
        local map = { tileset = { id = set, imageHeight = 128 }, def = { width = 1, height = 1 } }
        local count = 0
        builder.stamp = function(_, _, mesh) count = count + mesh.n end
        builder.build(state, map, data, 16)
        assert(count > 0 and count <= limits[t.id], t.id .. " quads " .. count)
      end
    end
  end
end
for _, tile in ipairs({ 76, 77, 92, 93 }) do
  assert(profile.tilesets.TILESET_TRAIN_STATION.prop_ground[tile] == 87)
end
do
  local shop = model("gen2_flower_shop_table")
  for z = 0, 15 do
    assert(shop.at(15, 9, z) <= 16 * 32 + 15 and not shop.at(15, 5, z))
  end
  for _, x in ipairs({ 2, 29 }) do
    for _, z in ipairs({ 1, 14 }) do
      for y = 0, 9 do assert(shop.at(x, y, z)) end
    end
  end
  assert(shop.at(15, 7, 15) == 18 * 32 + 15 and not shop.at(15, 9, 16))
end
for _, name in ipairs({ "center_monitor", "link_monitor", "mobile_monitor" }) do
  local monitor = model("gen2_" .. name)
  for x = 5, 9 do
    local row = 5 + math.floor((x - 4) / 2)
    assert(monitor.at(x, 14, 20) == row * 16 + x, name)
    assert(monitor.at(x, 8, 20) == (row + 6) * 16 + x, name)
    assert(monitor.at(x, 15, 17) == 15 * 16 + x, name)
  end
  assert(monitor.at(2, 7, 12) and not monitor.at(2, 8, 12), name)
end
do
  local tower = model("gen2_tower_pc")
  assert(tower.at(7, 7, 29) == 6 * 16 + 7 and not tower.at(7, 8, 28))
  assert(tower.at(7, 9, 27) == 22 * 16 + 7)
end
for _, name in ipairs({ "center_healer", "lab_healer", "mobile_machine" }) do
  local healer = model("gen2_" .. name)
  assert(healer.at(15, 17, 7) == 4 * 32 + 15 and healer.at(15, 19, 4) < 2 * 32)
  for z = 9, 26 do
    for x = 8, 23 do
      assert(healer.at(x, 9, z) and not healer.at(x, 10, z))
    end
    assert(healer.at(3, 11, z) and not healer.at(3, 13, z))
  end
end
local kitchen = model("gen2_kitchen")
assert(kitchen.at(4, 8, 7) < 7 * 32 and kitchen.at(4, 3, 15) == 12 * 32 + 4)
assert(kitchen.at(23, 10, 2) and kitchen.at(23, 4, 15) == 11 * 32 + 23)
for _, name in ipairs({ "slots", "crystal_slots" }) do
  local bank = model("gen2_" .. name)
  local h = name == "slots" and 24 or 16
  for z = 16, 96, 16 do
    for _, x in ipairs({ 0, 31 }) do
      assert(bank.at(x, h - 6, z + 6) and not bank.at(x, h - 5, z + 6))
      assert(bank.at(x, h - 1, z + 8) < 16 * 32)
    end
  end
end
for _, id in ipairs({ "gen2_crystal_topiary", "gen2_crystal_topiary_side", "gen2_topiary", "gen2_gate_plant" }) do
  local shrub = model(id)
  assert(shrub.at(7, 28, 21) and not shrub.at(4, 28, 21))
  assert(shrub.at(1, 11, 21) and not shrub.at(1, 6, 21))
end
for _, id in ipairs({ "center_heal_machine_w", "center_heal_machine_e" }) do
  local tray = model(id)
  for z = 18, 28 do
    assert(tray.at(16, 9, z) and not tray.at(16, 10, z))
  end
  assert(tray.at(11, 18, 15))
end
local plant = model("gen2_crystal_topiary")
assert(plant.at(7, 27, 21) and not plant.at(2, 27, 21) and not plant.at(7, 27, 15))
local grid = dofile(root .. "/lib/GridKey.lua")
local sets = profile.tilesets
for i, tile in ipairs({ 1, 16, 17, 18 }) do
  local key = grid.of(4 + (i - 1) % 2, 6 + math.floor((i - 1) / 2))
  for _, source in ipairs({ 13, 32, 144, 4, 10 }) do
    assert(sets.TILESET_GAME_CORNER.prop_ground[source][grid.cellIndex(key)] == tile)
  end
end
assert(sets.TILESET_CHAMPIONS_ROOM.prop_ground[12] == 32)
for i, tile in ipairs({ 13, 29, 29, 13 }) do
  local key = grid.of(6 + (i - 1) % 2, 8 + math.floor((i - 1) / 2))
  assert(sets.TILESET_LIGHTHOUSE.prop_ground[9][grid.cellIndex(key)] == tile)
end
for _, name in ipairs({ "ship_small", "crystal_ship_small" }) do
  local tableModel = model("gen2_" .. name)
  assert(tableModel.at(9, 9, 9) and tableModel.at(10, 0, 10) and not tableModel.at(4, 0, 10))
end
local sprout = model("gen2_sprout_statue")
assert(sprout.at(7, 23, 23) and not sprout.at(0, 23, 23))
local broadcast = model("gen2_broadcast_table")
assert(broadcast.at(6, 18, 11) and broadcast.at(8, 8, 32) and not broadcast.at(8, 0, 32))
local palm = model("gen2_mobile_plant")
assert(palm.at(7, 23, 16) and not palm.at(1, 23, 16) and palm.at(7, 10, 16))
do
  local function checkScreen(id, x, z, y, strip, rows)
    local m = model("gen2_" .. id)
    for i, row in ipairs(rows) do
      local col = x + i - 1
      for dy = 0, 6 do
        assert(m.at(col, y + dy, z) == (row + 6 - dy) * 32 + col, id)
      end
      for depth = z - 8, z do
        assert(m.at(col, y + 7, depth) == strip * 32 + col, id)
        assert(not m.at(col, y + 8, depth), id)
      end
    end
    assert(m.at(x + 3, y - 1, z - 4) and not m.at(x - 1, y, z), id)
  end
  local rows = { 4, 5, 5, 6, 6, 7, 7, 7, 5 }
  checkScreen("research_pc", 19, 14, 6, 14, rows)
  checkScreen("mansion_pc", 19, 14, 6, 14, rows)
  checkScreen("rocket_desk", 18, 14, 8, 15, rows)
  local rose = model("gen2_rose")
  assert(rose.at(7, 0, 19) == 30 * 16 + 7 and not rose.at(3, 0, 19))
  assert(rose.at(2, 7, 19) and not rose.at(2, 7, 14))
  for y = 0, 22 do assert(rose.at(7, y, 19), "plant support") end
end
local mobile = model("gen2_mobile_pc")
assert(mobile.at(7, 14, 19) and mobile.at(24, 7, 15) and not mobile.at(24, 10, 15))
assert(mobile.at(7, 15, 12) == 15 * 32 + 7 and not mobile.at(7, 16, 12))
for y = 8, 15 do
  assert(mobile.at(4, y, 19) == 15 * 32 + 4 and mobile.at(12, y, 19) == 15 * 32 + 12)
end
for i, row in ipairs({ 8, 8, 7, 7, 6, 6, 5 }) do
  local x = i + 4
  for dy = 0, 3 do assert(mobile.at(x, 14 - dy, 19) == (row + dy) * 32 + x) end
  assert(mobile.at(x, 10, 19) == 15 * 32 + x and mobile.at(x, 7, 16))
end
for row = 9, 14 do assert(mobile.at(24, 7, row + 6) == row * 32 + 24) end
do
  local lab = model("gen2_lab_pc")
  assert(lab.at(7, 6, 12) == 10 * 32 + 7)
  for row = 11, 15 do assert(lab.at(7, 7, row + 4) == row * 32 + 7) end
  assert(lab.at(19, 6, 16) == 12 * 32 + 19 and not lab.at(19, 7, 16))
  assert(lab.at(24, 6, 11) == 11 * 32 + 24 and not lab.at(24, 6, 12))
  local elm = model("gen2_elm_workstation")
  assert(elm.at(9, 4, 13) == 13 * 32 + 9 and elm.at(9, 6, 20) == 17 * 32 + 9)
  assert(elm.at(9, 4, 25) == 22 * 32 + 9)
  for row = 15, 21 do assert(elm.at(23, 6, row + 3) == row * 32 + 23) end
end
local pair = model("gen2_mobile_balls")
assert(pair.at(4, 11, 7) and pair.at(12, 11, 7) and not pair.at(8, 11, 7))
do
  local back = model("gen2_mobile_link_counter")
  for _, x in ipairs({ 4, 92 }) do
    assert(back.at(x, 11, 7) and not back.at(x, 12, 7))
  end
  for x = 0, 95 do assert(back.at(x, 7, 12) == 96 + x) end
  assert(back.at(14, 40, 23) == 13 * 96 + 14)
  for y = 8, 43 do assert(back.at(15, y, 21)) end
  local screen = model("gen2_mobile_wall_screen")
  for y = 0, 15 do assert(screen.at(7, y, 15) == (15 - y) * 16 + 7) end
  local panel = model("gen2_mobile_side_panel")
  for x = 4, 23 do assert(panel.at(x, 8, 15) == 7 * 24 + x) end
  assert(model("gen2_mobile_desk_end").at(4, 7, 10) == 12)
  assert(model("gen2_mobile_display_post").at(4, 31, 31) == 4)
  assert(model("gen2_mobile_corner_end").at(7, 7, 15) == 15 * 16 + 7)
  for _, x in ipairs({ 0, 8 }) do
    local arm = model("gen2_mobile_arm_" .. x)
    assert(arm.at(5, 15, 5) and not arm.at(15 - x, 7, 23))
    for z = 0, 15 do assert(arm.at(x, 15, z) and arm.at(x, 0, z)) end
    for z = 16, 31 do assert(arm.at(x, 7, z) and not arm.at(x, 8, z)) end
    assert(arm.at(12, 12, 15) == 3 * 16 + 12)
  end
  assert(model("gen2_mobile_return").at(3, 7, 7) and not model("gen2_mobile_return").at(3, 8, 7))
end
assert(model("gen2_cup_table").at(10, 10, 6) and not model("gen2_round_table").at(10, 10, 6))
assert(model("gen2_cup_table").at(10, 11, 5) and not model("gen2_cup_table").at(10, 11, 6))
assert(model("gen2_cup_table").at(10, 10, 8) == 4 * 16 + 10)
for _, name in ipairs({ "gen2_mobile_trade", "gen2_mobile_battle" }) do
  local machine = model(name)
  for x = 0, 15 do
    for z = machine.zmax - 15, machine.zmax do
      for y = 0, machine.ytop do assert(not machine.at(x, y, z), "blocked console approach") end
    end
    for y = 0, 11 do assert(machine.at(x, y, 47) < 52 * 32) end
    for row = 1, 51 do assert(machine.at(x, 63 - row, 47) == row * 32 + x) end
  end
  for x = 16, 31 do
    for row = 1, 63 do
      assert(machine.at(x, 63 - row, row < 40 and 47 or 63) == row * 32 + x)
    end
    assert(not machine.at(x, 24, 48) and machine.at(x, 23, 48) == 17 * 32 + x)
  end
  assert(machine.at(16, 62, 25) == 17 * 32 + 16)
end
for _, name in ipairs({ "west", "east", "exit" }) do
  local rail = model("gen2_mobile_rail_" .. name)
  assert(rail.at(12, 13, 7) < 3 * rail.W and rail.at(12, 2, 9) == 13 * rail.W + 12)
  assert(not rail.at(12, 4, 2) and not rail.at(12, 4, 12))
end
local display = model("gen2_mobile_display")
assert(display.at(40, 47, 47) == 24 * 80 + 40)
for z = 0, 30 do assert(display.at(79, 31, z) == 2 * 80 + 79 and not display.at(79, 32, z)) end
for z = 31, 46 do
  assert(display.at(40, 69, z) == 2 * 80 + 40 and display.at(40, 0, z))
end
local kiosk = model("gen2_mobile_kiosk")
assert(kiosk.at(45, 26, 50) == 50 * 96 + 45 and not kiosk.at(30, 26, 50))
assert(kiosk.at(10, 15, 32) and not kiosk.at(10, 15, 34))
local controls = model("gen2_mobile_controls")
for x = 24, 72, 16 do
  assert(controls.at(x, 30, 8) == 3 * 96 + x and controls.at(x, 12, 19) == 19 * 96 + x)
end
for _, pad in ipairs({ 38, 160 }) do
  local link = model("gen2_mobile_link_" .. pad)
  assert(link.at(8, 31, 20) == 3 * 16 + 8 and link.at(8, 10, 31) == 29 * 16 + 8)
  assert(link.at(8, 1, 36) == 44 * 16 + 8 and not link.at(8, 2, 36))
end
local notice = model("gen2_mobile_notice")
assert(notice.at(7, 0, 7) and not notice.at(3, 3, 7) and notice.at(7, 14, 7) == 7)
local phone = model("gen2_mobile_phone")
assert(phone.at(8, 0, 12) and phone.at(8, 17, 15) == 8 * 16 + 8)
assert(model("gen2_mobile_window").at(8, 22, 23) == 16 + 8)
do
  local bay = model("gen2_mobile_window_lights")
  for y = 0, 31 do
    for _, x in ipairs({ 3, 15, 28 }) do assert(bay.at(x, y, 31) == (31 - y) * 32 + x) end
  end
end
assert(model("gen2_mobile_corner").at(12, 11, 7))
assert(model("gen2_mobile_left").at(4, 11, 7) and model("gen2_mobile_right").at(28, 11, 7))
assert(sets.TILESET_HOUSE.faceOnly[45] == 0 and sets.TILESET_HOUSE.faceOnly[74] == 0)
assert(sets.TILESET_LAB.faceOnly[8] == 1 and sets.TILESET_LAB.faceOnly[24] == 17)
for _, tile in ipairs({ 34, 35, 50, 51 }) do
  assert(sets.TILESET_LAB.faceOnly[tile] == (tile < 48 and 1 or 17))
  for _, id in ipairs(sets.TILESET_LAB.console) do assert(id ~= tile) end
end
local lift = model("gen2_lift_controls")
for y = 0, 15 do
  assert(lift.at(12, y, 15) == (15 - y) * 16 + 12)
end
local counter = model("gen2_center_desk")
assert(counter.at(36, 7, 4) == 80 + 36 and counter.at(36, 8, 5) == 160 + 36)
assert(counter.at(36, 5, 15) == 10 * 80 + 36)
for _, x in ipairs({ 36, 44, 76 }) do
  assert(counter.at(x, 11, 7) and not counter.at(x, 12, 7))
  assert(counter.at(x - 3, 9, 7) and not counter.at(x - 3, 10, 7))
  assert(not counter.at(x - 4, 8, 7))
end
for _, t in ipairs({ 52, 67, 82, 83 }) do
  assert(sets.DOJO.faceOnly[t] == 57)
end
for _, t in ipairs({ 78, 79, 94, 95 }) do
  assert(sets.TILESET_TRAIN_STATION.faceOnly[t] == 48)
end
local shape = assert(loadfile(root .. "/lib/TileShape.lua"))({ data = function() return profile end })
local gym = {
  tileset = { id = "TILESET_LAB", collision = {}, animatedTiles = {} },
  cellCollision = function() return 7 end,
  isWalkableCell = function() return false end,
  isWaterCell = function() return false end,
}
local lab = shape.forMap(gym)
local hidden = shape.at(gym, lab, 55, 4, 4)
assert(hidden.class == "ground" and hidden.h == 0 and hidden.art == "flat", "Fuchsia Gym maze")
assert(shape.at(gym, lab, 1, 0, 0).h > 0)
for _, name in ipairs({ "tin_guardian", "alph_guardian", "rocket_guardian" }) do
  local guardian = model("gen2_" .. name)
  assert(guardian.at(3, 27, 23) and not guardian.at(7, 27, 23), name)
  assert(guardian.at(7, 0, 23) and not guardian.at(0, 22, 23), name)
end
local altar = model("gen2_sprout_altar")
assert(altar.at(7, 23, 23) and not altar.at(0, 23, 23))
local switch = model("gen2_rocket_desk")
assert(switch.at(22, 15, 9) == 15 * 32 + 22 and switch.at(22, 10, 14) == 10 * 32 + 22)
assert(switch.at(12, 7, 14) and not switch.at(12, 8, 14))
assert(model("gen2_rocket_chair").at(8, 9, 13))
local radioSet = model("gen2_tatami_radio")
assert(radioSet.at(10, 12, 7) and radioSet.at(7, 4, 12) == 10 * 16 + 7)
for x = 1, 13 do
  for z = 4, 11 do assert(radioSet.at(x, 6, z) == 13 * 16 + x, "radio lid") end
  assert(radioSet.at(x, 7, 7) == 13 * 16 + x, "antenna base")
  assert(radioSet.at(x, 6, 12) == 8 * 16 + x, "radio face")
end
local till = model("gen2_corner_register")
assert(till.at(8, 18, 11) == 15 * 16 + 8 and till.at(8, 16, 16) == 7 * 16 + 8)
assert(till.at(7, 10, 21) == 13 * 16 + 7 and not till.at(7, 12, 21))
assert(till.at(14, 16, 12) == 15 * 16 + 14 and till.at(7, 7, 22) == 15 * 16 + 7)
for row = 6, 11 do assert(till.at(4, 12, row + 8) == row * 16 + 4) end
do
  local tableTop = model("gen2_drinks")
  for z = 0, 15 do assert(tableTop.at(15, 15, z) == z % 8 * 32 + 15) end
  for _, x in ipairs({ 3, 26 }) do
    for _, z in ipairs({ 17, 29 }) do
      for y = 0, 7 do assert(tableTop.at(x, y, z)) end
    end
  end
  assert(not tableTop.at(15, 0, 24) and tableTop.at(15, 7, 24) == 16 * 32 + 15)
  for _, pos in ipairs({ { 5, 21 }, { 4, 27 }, { 26, 24 } }) do
    local x, z = pos[1], pos[2]
    assert(tableTop.at(x, 7, z) == 21 * 32 + x)
    for y = 8, 12 do assert(tableTop.at(x, y, z)) end
    assert(not tableTop.at(x, 13, z))
  end
end
local printer = model("gen2_alph_printer")
assert(printer.at(8, 17, 12) < 3 * 16 and printer.at(8, 12, 17) == 8 * 16 + 8)
assert(printer.at(8, 11, 19) and not printer.at(8, 12, 19))
for _, name in ipairs({ "signal_left", "signal_middle", "signal_end" }) do
  local machine = model("gen2_" .. name)
  local rib = name == "signal_left" and 18 or 10
  assert(machine.at(rib, 17, 20) < 16 * 32 and not machine.at(4, 17, 20))
  assert(machine.at(4, 15, 20) < 16 * 32 and machine.at(4, 9, 31) == 22 * 32 + 4)
end
local bench = model("gen2_park_bench")
assert(bench.at(8, 12, 6) and bench.at(8, 6, 15) and not bench.at(8, 0, 15))
assert(bench.at(2, 0, 15) and bench.at(28, 0, 15))
local basin = model("gen2_park_basin")
assert(basin.at(12, 6, 8) and not basin.at(4, 6, 8) and not basin.at(4, 0, 0))
do
  local arch = model("gen2_park_south_rail")
  for _, x in ipairs({ 2, 13 }) do
    for y = 0, 7 do assert(arch.at(x, y, 8) == (11 - y) * 16 + x) end
  end
  assert(not arch.at(7, 0, 8) and not arch.at(7, 4, 8))
  assert(arch.at(7, 5, 8) == 7 * 16 + 7 and arch.at(7, 10, 7) == 2 * 16 + 7)
  assert(not arch.at(7, 10, 5) and not arch.at(7, 10, 10))
  local cross = model("gen2_park_rail")
  for side, x in pairs({ west = 11, east = 3 }) do
    local edge = side == "west" and 0 or 15
    for _, section in ipairs({ "north", "south", "run" }) do
      local fence = model("gen2_park_" .. side .. "_" .. section)
      for z = 0, 31 do
        assert(fence.at(x, 0, z) and fence.at(x, 5, z))
        assert(not fence.at(edge, 14, z))
        if section == "run" then
          for y = 0, 15 do
            for dx = -3, 4 do
              assert((fence.at(x + dx, y, z) ~= nil) == (cross.at(z % 16, y, 7 + dx) ~= nil))
            end
          end
        end
      end
      for z = 0, 16, 16 do
        assert(fence.at(x, 6, z + 2) and fence.at(x, 6, z + 13))
        assert(fence.at(x, 14, z + 8) and not fence.at(x, 9, z + 8))
      end
      assert((fence.at(edge, 4, 24) ~= nil) == (section == "north"))
      assert((fence.at(edge, 9, 8) ~= nil) == (section == "south"))
    end
  end
  for _, section in ipairs({ "left", "middle", "right" }) do
    local bed = model("gen2_park_bed_" .. section)
    for x = 0, 31 do
      for y = 0, 7 do assert(bed.at(x, y, 28) == (31 - y) * 32 + x) end
      assert(bed.at(x, 7, 26) == 2 * 32 + x)
    end
    assert(bed.at(13, 9, 11) == 10 * 32 + 13)
    assert(bed.at(10, 8, 14) == 13 * 32 + 10)
    assert(not bed.at(section == "right" and 2 or 18, 8, 14))
    assert(not bed.at(4, 0, 29))
  end
end
for _, name in ipairs({ "dept_seats", "roof_seats" }) do
  local seats = model("gen2_" .. name)
  assert(seats.at(7, 6, 6) and seats.at(7, 6, 22) and not seats.at(7, 6, 15))
  assert(seats.at(3, 0, 4) and seats.at(11, 0, 27) and not seats.at(7, 0, 11))
end
assert(model("gen2_roof_panel").at(12, 13, 6) == 32 + 12)
assert(model("gen2_roof_unit").at(10, 9, 14) and not model("gen2_roof_unit").at(10, 10, 14))
local scope = model("gen2_roof_binoculars")
assert(scope.at(5, 0, 8) and scope.at(5, 9, 8) and scope.at(5, 10, 8))
assert(scope.at(2, 12, 5) and scope.at(2, 12, 11) and not scope.at(2, 12, 8))
do
  for z = 0, 15 do
    assert(scope.at(13, 7, z) and scope.at(14, 0, z), "rail behind binoculars")
    assert(scope.at(13, 7, z) >= 8 * 16 and scope.at(14, 0, z) >= 8 * 16)
    assert(not scope.at(13, 8, z))
  end
  for name, width in pairs({ north = 192, south = 256 }) do
    local bar = model("gen2_dept_rail_" .. name)
    for x = 0, width - 1 do
      assert(bar.at(x, 7, 1) == width + x)
      assert(bar.at(x, 0, 2) == 7 * width + x)
      assert(not bar.at(x, 8, 2))
      if name == "south" or x < 188 then assert(not bar.at(x, 0, 4)) end
    end
  end
  for name, depth in pairs({ west = 96, east = 40, between = 16 }) do
    local side = model("gen2_dept_rail_" .. name)
    local x = name == "west" and 0 or 4
    for z = 0, depth - 1 do
      assert(side.at(x, 7, z) and side.at(x + 2, 0, z))
      assert(not side.at(7 - x, 0, z) and not side.at(x, 8, z))
    end
  end
  assert(sets.TILESET_MART.ground[1] == 145)
  assert(sets.TILESET_MART.prop_ground[161] == 150)
end
assert(model("gen2_mansion_plant").at(7, 9, 8))
assert(model("gen2_passage_plant").at(7, 23, 16))
assert(model("gen2_indigo_shelves").at(7, 23, 20) == 8 * 16 + 7)
assert(model("gen2_studio_files").at(15, 23, 20) < 8 * 32)
assert(sets.TILESET_HOUSE.faceOnly[68] == 0)
for _, height in ipairs({ 48, 128 }) do
  local function panels(id, cap, tiles)
    local s = shape.forMap({ tileset = { id = id, collision = {}, animatedTiles = {}, imageHeight = height } })
    for _, tile in ipairs(tiles) do
      assert(s[tile].class == "wall" and s[tile].cap == cap, id .. " " .. tile)
    end
  end
  panels("TILESET_GATE", 16, { 2, 3, 18, 19, 23, 53, 92, 93 })
  panels("TILESET_MANSION", 18, { 32, 33, 48, 49 })
  panels("TILESET_MART", 59, { 14, 15, 28, 29, 44, 45, 60, 61 })
end
for _, id in ipairs({ "gen2_lift_inside", "gen2_lift_outside" }) do
  local control = model(id)
  assert(control.at(6, 12, 15) == 3 * 16 + 6)
end
assert(sets.TILESET_GAME_CORNER.faceOnly[6] == 2 and sets.TILESET_GAME_CORNER.faceOnly[151] == 77)
assert(sets.TILESET_BATTLE_TOWER_INSIDE.faceOnly[2] == 84)
assert(sets.TILESET_TRADITIONAL_HOUSE.faceOnly[78] == 0 and sets.TILESET_TOWER.faceOnly[72] == 17)
assert(sets.TILESET_LIGHTHOUSE.faceOnly[2] == 16 and sets.TILESET_LIGHTHOUSE.faceOnly[3] == 16)
for _, prefix in ipairs({ "gen2_", "gen2_crystal_" }) do
  local desk = model(prefix .. "captain_desk")
  assert(desk.at(21, 9, 13) == 9 * 48 + 21 and not desk.at(15, 9, 13))
  assert(desk.at(7, 0, 26) == 31 * 48 + 7 and desk.at(40, 0, 26) == 31 * 48 + 40)
  assert(not desk.at(23, 0, 26) and desk.at(23, 8, 26))
  local drawers = model(prefix .. "cabin_drawers")
  assert(drawers.at(7, 7, 0) == 7 and drawers.at(7, 7, 7) == 7 * 32 + 7)
  assert(drawers.at(12, 9, 17) == 11 * 32 + 12 and not drawers.at(19, 9, 17))
  assert(drawers.at(19, 7, 14) < 16 * 32 and drawers.at(19, 3, 22) == 20 * 32 + 19)
end
local chair = model("gen2_captain_chair")
assert(chair.at(7, 16, 7) and chair.at(7, 6, 13) and chair.at(3, 0, 11))
assert(not chair.at(7, 7, 13))
local studio = model("gen2_studio_table")
assert(studio.at(7, 7, 7) and studio.at(7, 0, 7) and not studio.at(1, 7, 1))
local rail = model("gen2_park_rail")
assert(rail.at(8, 14, 8) and not rail.at(2, 14, 8) and rail.at(8, 0, 8))
assert(not rail.at(8, 9, 8) and rail.at(3, 9, 8))
for _, height in ipairs({ 48, 80 }) do
  local park = {
    tileset = { id = "TILESET_PARK", collision = {}, animatedTiles = {}, imageHeight = height },
    cellCollision = gym.cellCollision, isWaterCell = gym.isWaterCell,
    isWalkableCell = function(_, x) return x == 1 end,
  }
  local shapes = shape.forMap(park)
  assert(shape.at(park, shapes, 69, 0, 0).class == "signpost")
  assert(shape.at(park, shapes, height == 48 and 95 or 130, 0, 0).class == "can")
  if height == 80 then assert(shape.at(park, shapes, 95, 0, 0).class ~= "can") end
  assert(shape.at(park, shapes, 43, 0, 0).class == "fence")
  assert(shape.at(park, shapes, 43, 2, 0).h == 0)
end
for _, name in ipairs({ "gen2_hedge", "gen2_flower_hedge" }) do
  local hedge = model(name)
  for y = 0, 7 do assert(hedge.at(7, y, 14) == (15 - y) * 16 + 7) end
  assert(hedge.at(7, 7, 2) == 8 * 16 + 7 and not hedge.at(7, 8, 2))
  assert(hedge.at(7, 8, 8) == 4 * 16 + 7 and not hedge.at(7, 11, 8))
  if name == "gen2_flower_hedge" then
    assert(hedge.at(4, 11, 8) == 4 * 16 + 4)
    assert(hedge.at(9, 11, 7) == 3 * 16 + 9)
    assert(hedge.at(12, 11, 9) == 5 * 16 + 12)
  else
    assert(hedge.at(4, 11, 6) == 2 * 16 + 4 and hedge.at(11, 11, 6) == 2 * 16 + 11)
  end
end
for id, z in pairs({ reception = 0, director_terminal = 8 }) do
  local unit = model("gen2_" .. id)
  assert(unit.at(7, 0, z + 15) == 23 * 16 + 7)
  assert(unit.at(7, 6, z + 15) == 17 * 16 + 7)
  assert(unit.at(7, 8, z + 12) == 12 * 16 + 7)
  assert(unit.at(7, 13, z + 9) == 6 * 16 + 7)
  assert(unit.at(7, 15, z + 4) < 4 * 16 and not unit.at(7, 0, z + 16))
end
for _, id in ipairs({ "barn_rail", "station_rail" }) do
  local fence = model("gen2_" .. id)
  assert(fence.at(4, 0, 8) and fence.at(12, 0, 8))
  assert(not fence.at(0, 0, 8) and not fence.at(4, 0, 3))
  assert(fence.at(0, 7, 8) and fence.at(15, 7, 8))
end
local corner = model("gen2_trio_rail")
for z = 8, 24 do assert(corner.at(12, 7, z)) end
assert(not corner.at(12, 0, 16) and not corner.at(4, 7, 16))
local box = model("gen2_roof_planter")
assert(box.at(7, 3, 12) == 12 * 32 + 7 and box.at(7, 12, 8) < 8 * 32)
assert(not box.at(7, 3, 13))
assert(box.at(22, 12, 8) and not box.at(0, 12, 8))
local sale = model("gen2_sale_stand")
assert(sale.at(4, 7, 53) == 50 * 24 + 4 and sale.at(4, 3, 63) == 60 * 24 + 4)
assert(sale.at(4, 10, 13) and not sale.at(4, 0, 40) and not sale.at(16, 0, 40))
for _, tile in ipairs({ 45, 46, 47, 61, 62, 63 }) do
  assert(sets.TILESET_LAB.faceOnly[tile] == 52)
end
for _, tile in ipairs({ 71, 72, 73, 74, 87, 88, 89, 90 }) do
  assert(sets.TILESET_TRADITIONAL_HOUSE.faceOnly[tile] == 17)
end
assert(sets.TILESET_MANSION.faceOnly[21] == 19)
do
  local door = model("gen2_roof_door")
  for x = 0, 47 do
    for z = 0, 47 do assert(door.at(x, 17, z) < 32 * 48) end
  end
  for x = 2, 45 do
    for y = 0, 15 do
      assert(door.at(x, y, 46) == (47 - y) * 48 + x)
      assert(door.at(x, y, 45) < 32 * 48 and not door.at(x, y, 47))
    end
  end
  for _, name in ipairs({ "inner", "outer", "crystal_inner", "crystal_outer" }) do
    local rail = model("gen2_roof_rail_" .. name)
    assert(rail.at(12, 13, 7) < 3 * rail.W and rail.at(12, 2, 9) == 13 * rail.W + 12)
    assert(not rail.at(12, 4, 2) and not rail.at(12, 4, 12))
  end
  for _, count in ipairs({ 14, 18 }) do
    local side = model("gen2_roof_side_" .. count)
    if count == 18 then
      for z = 117, 122 do assert(side.at(15, 13, z) and side.at(15, 0, z)) end
    end
    for z = 0, count * 8 - 1 do
      assert(side.at(5, 13, z) and side.at(9, 0, z) and not side.at(10, 14, z))
    end
  end
  for _, tile in ipairs({ 195, 196 }) do
    local edge = model("gen2_roof_edge_" .. tile)
    local x = tile == 195 and 1 or 6
    for z = 0, 15 do assert(edge.at(x, 0, z) and edge.at(x, 13, z)) end
  end
  local hatch = model("gen2_cabin_hatch")
  assert(hatch.at(7, 9, 13) == 103 and not hatch.at(7, 9, 14))
  assert(hatch.at(11, 6, 14) == 155 and hatch.at(0, 6, 15) == 144)
  local hall = model("gen2_hall_lift")
  for y = 0, 15 do
    assert(hall.at(8, y, 23) == (23 - y) * 32 + 8)
    assert(hall.at(26, y, 21) == (23 - y) * 32 + 26)
  end
  assert(not hall.at(26, 9, 22) and hall.at(31, 9, 23))
  for z = 24, 31 do assert(hall.at(26, 0, z) == z * 32 + 26 and not hall.at(26, 1, z)) end
  for _, name in ipairs({ "cave", "dark_cave", "ice_path", "alph" }) do
    for _, suffix in ipairs((name == "cave" or name == "dark_cave") and { "", "_light" } or { "" }) do
      local up = model("gen2_" .. name .. suffix .. "_ladder_up")
      for y = 0, 15 do
        assert(up.at(4, y, 4) and up.at(9, y, 4))
        assert((up.at(7, y, 4) ~= nil) == (y % 4 == 2 or y % 4 == 1))
      end
      assert(not up.at(7, 0, 8))
    end
  end
  for _, name in ipairs({ "cave", "cave_light", "dark_cave", "dark_cave_light", "ice_path", "tower" }) do
    local down = model("gen2_" .. name .. "_ladder_down")
    assert(down.at(8, 0, 11) == 232 and not down.at(8, 1, 11))
    for z = 6, 15 do assert(down.at(6, 0, z) == 246) end
    assert(down.at(6, 8, 5) and down.at(10, 8, 5) and down.at(8, 7, 5))
    assert(not down.at(8, 5, 5) and not down.at(6, 9, 5))
  end
  for _, key in ipairs({ "lift_doors", "gate_door" }) do
    local door = model("gen2_" .. key)
    local front = key == "lift_doors" and 13 or 12
    assert(door.at(7, 5, front) == 167 and not door.at(7, 5, front + 1), key)
    assert(door.at(7, 0, 15) == 247 and door.at(7, 13, 15) == 39, key)
  end
  for key, edge in pairs({ house_picture = 1, radio_sign = 1, store_directory = 2 }) do
    local frame = model("gen2_" .. key)
    assert(frame.at(8, 9, 16) == 104 and not frame.at(8, 9, 17), key)
    assert(frame.at(edge, 9, 17) == 96 + edge and frame.at(15 - edge, 9, 17) == 111 - edge, key)
  end
  for _, key in ipairs({ "club_sign", "gate_notice" }) do
    local sign = model("gen2_" .. key)
    assert(sign.at(6, 11, 16) == 70 and not sign.at(6, 7, 16), key)
    for y = 0, 15 do assert(sign.at(6, y, 15), key) end
  end
  local prize = model("gen2_prize_notice")
  for row = 1, 14 do assert(prize.at(7, 23 - row, 16) == row * 16 + 7) end
  assert(not prize.at(7, 8, 16) and prize.at(7, 8, 15))
  local pane = model("gen2_wood_window")
  assert(pane.at(5, 12, 13) == 37 and not pane.at(5, 12, 14))
  assert(pane.at(5, 7, 15) == 117)
  local curtain = model("gen2_house_window")
  assert(curtain.at(1, 10, 15) and curtain.at(7, 10, 14) and not curtain.at(5, 10, 14))
  for _, key in ipairs({ "lab_window", "lab_open_window" }) do
    local glass = model("gen2_" .. key)
    assert(glass.at(1, 10, 15) and glass.at(7, 6, 15))
    assert(glass.at(5, 12, 13) == 53 and not glass.at(5, 12, 14))
    assert((glass.at(5, 10, 13) == nil) == (key == "lab_open_window"))
  end
  local phone = model("gen2_corner_terminal")
  assert(phone.at(3, 18, 20) == 67 and not phone.at(8, 18, 20))
  assert(phone.at(9, 14, 17) == 137 and phone.at(9, 21, 12) == 25)
end
for _, name in ipairs({ "teacher_desk", "teacher_cabinet" }) do
  local unit = model("gen2_" .. name)
  assert(unit.at(6, 7, 7) < 8 * 16 and unit.at(6, 1, 15) == 14 * 16 + 6)
  assert(not unit.at(6, 8, 8))
end
for name, rim in pairs({
  house_stool = 11, players_house_stool = 9, ship_stool = 8, captain_chair = 16,
  broadcast_stool = 8, studio_stool = 8,
}) do
  local seat = model("gen2_" .. name)
  local ship = name == "ship_stool" or name == "captain_chair"
  local y = ship and 6 or name:find("house") and 4 or 5
  assert(not seat.at(2, y, 2) and not seat.at(13, y, 13), name)
  assert(seat.at(7, y - 1, 13) == rim * 16 + 7, name)
  for z = 2, 13 do assert(seat.at(7, y, z) < rim * 16, name) end
  if name == "broadcast_stool" or name == "studio_stool" then
    assert(seat.at(7, 0, 7) and not seat.at(4, 2, 7), name)
  else
    assert(not seat.at(7, 0, 7), name)
    for _, x in ipairs({ 3, 12 }) do
      for _, z in ipairs({ 4, 11 }) do
        for h = 0, y do assert(seat.at(x, h, z), name) end
      end
    end
  end
end
local records = model("gen2_link_records")
for name, row in pairs({ office_chair = 8, gate_chair = 8, school_chair = 9, rocket_chair = 11 }) do
  local chair = model("gen2_" .. name)
  assert(chair.at(7, 9, 13) == row * 16 + 7, name)
  assert(chair.at(7, 6, 14) == (row + 3) * 16 + 7, name)
  assert(chair.at(7, 4, 7) < row * 16 and not chair.at(7, 0, 7), name)
  for _, x in ipairs({ 3, 12 }) do
    for _, z in ipairs({ 3, 12 }) do
      for y = 0, 4 do assert(chair.at(x, y, z), name) end
    end
  end
end
do
  local stool = model("gen2_corner_chair")
  assert(stool.at(7, 5, 7) < 10 * 16 and not stool.at(7, 0, 7))
  assert(stool.at(7, 3, 13) == 12 * 16 + 7 and stool.at(3, 0, 12))
  assert(sets.TILESET_POKECOM_CENTER.faceOnly[131] == 2)
  for _, tile in ipairs({ 75, 76, 91, 92 }) do assert(sets.TILESET_CHAMPIONS_ROOM.faceOnly[tile] == 73) end
  local counters = {}
  for _, tile in ipairs(sets.TILESET_TRAIN_STATION.counter) do counters[tile] = true end
  for _, tile in ipairs({ 2, 3, 18, 19, 33 }) do assert(counters[tile]) end
end
for _, name in ipairs({ "center_seat", "tower_seat", "mobile_seat" }) do
  local seat = model("gen2_" .. name)
  for z = 2, 13 do
    assert(seat.at(7, 6, z) < 10 * 16 and not seat.at(7, 7, z))
    assert(not seat.at(7, 0, z))
  end
  assert(seat.at(7, 6, 8) == 5 * 16 + 7 and seat.at(7, 4, 13) == 11 * 16 + 7)
  for _, x in ipairs({ 3, 12 }) do
    for _, z in ipairs({ 4, 11 }) do
      for y = 0, 6 do assert(seat.at(x, y, z)) end
    end
  end
end
do
  local divider = model("gen2_link_divider")
  assert(divider.at(5, 0, 31) == 31 * 16 + 5 and divider.at(5, 15, 23) == 4 * 16 + 5)
  for _, side in ipairs({ "left", "right" }) do
    local panel = model("gen2_link_" .. side)
    assert(panel.at(6, 0, 47) == 47 * 16 + 6 and panel.at(6, 15, 32) == 28 * 16 + 6)
    assert(panel.at(6, 19, 23) == 4 * 16 + 6 and panel.at(6, 23, 10) == 28 * 16 + 6)
  end
end
assert(records.at(7, 11, 31) == 20 * 16 + 7 and records.at(7, 15, 15) == 4 * 16 + 7)
local club = model("gen2_club_statue")
for z = 0, 31 do
  for x = 0, 15 do assert(club.at(x, 5, z) < 8 * 16) end
end
assert(club.at(8, 6, 20) and club.at(8, 20, 20))
local pages = model("gen2_trainer_book")
assert(pages.at(7, 8, 16) == 16 * 32 + 7 and not pages.at(7, 9, 16))
assert(pages.at(22, 7, 16) and not pages.at(22, 8, 16))
do
  local function pot(unit, center, foot, radii)
    for i, radius in ipairs(radii) do
      local y = i - 1
      for x = 0, 15 do
        local sample = unit.at(x, y, center)
        if x >= 8 - radius and x < 8 + radius then
          local row = foot - y
          if unit == palm and row == 16 and (x == 5 or x == 10) then row = 17 end
          assert(sample == row * 16 + x)
        else
          assert(not sample)
        end
      end
      assert(unit.at(7, y, center - radius) and not unit.at(7, y, center - radius - 1))
      assert(unit.at(8, y, center + radius - 1) and not unit.at(8, y, center + radius))
    end
    assert(unit.at(7, #radii, center))
  end
  pot(model("gen2_mobile_shrub"), 7, 14, { 4, 5, 5, 5, 6, 6, 6 })
  local tall, leafy = model("gen2_mobile_palm"), model("gen2_mobile_tree")
  for _, unit in ipairs({ tall, leafy }) do
    pot(unit, 23, 30, { 4, 5, 5, 5, 6, 6, 6 })
    for y = 7, 25 do assert(unit.at(7, y, 23)) end
  end
  assert(not tall.at(3, 10, 23) and leafy.at(3, 10, 23))
  pot(palm, 16, 22, { 3, 4, 4, 5, 5, 5, 6 })
  for _, x in ipairs({ 5, 10 }) do
    for z = 11, 20 do assert(palm.at(x, 6, z) == 17 * 16 + x) end
    assert(not palm.at(x, 6, 10) and not palm.at(x, 6, 21))
  end
  pot(model("gen2_mansion_plant"), 8, 14, { 3, 4, 5, 5, 5, 6, 6 })
  pot(model("gen2_passage_plant"), 16, 23, { 3, 4, 4, 4, 5, 5, 5 })
end
assert(not club.at(1, 24, 20) and club.at(7, 24, 20))
for _, name in ipairs({ "forest_sign", "tower_sign" }) do
  local sign = model("gen2_" .. name)
  assert(sign.at(2, 0, 8) and sign.at(12, 0, 8) and not sign.at(7, 0, 8))
  assert(sign.at(7, 10, 9) == 5 * 16 + 7 and sign.at(7, 15, 8) == 7)
  assert(not sign.at(7, 10, 10))
end
local shrine = model("gen2_forest_shrine")
assert(shrine.at(7, 23, 9) and not shrine.at(1, 23, 9))
assert(shrine.at(2, 0, 9) and not shrine.at(7, 0, 9))
for z = 16, 23 do assert(not shrine.at(7, 0, z)) end
local work = model("gen2_kurt_bench")
assert(work.at(30, 9, 10) and work.at(50, 15, 12) and work.at(21, 7, 16))
assert(not work.at(21, 8, 16) and work.at(17, 0, 23))
assert(model("gen2_kurt_side").at(17, 0, 15))
local longFirst = false
for _, entry in ipairs(profile.buildings.TILESET_TRADITIONAL_HOUSE) do
  if entry.id == "gen2_kurt_return_4" then longFirst = true end
  if entry.id == "gen2_kurt_return_1" then assert(longFirst) end
end
for _, length in ipairs({ 1, 4 }) do
  local side = model("gen2_kurt_return_" .. length)
  assert(side.at(8, 7, length * 8 - 1) and not side.at(8, 7, length * 8))
end
for _, row in ipairs({ 19, 9, 41, 73 }) do
  local mattress = model("gen2_room_bed_" .. row)
  assert(mattress.at(8, 4, 17) == 17 * 16 + 8 and not mattress.at(8, 5, 17))
  assert(mattress.at(8, 6, 5) and mattress.at(8, 5, 30))
end
local dolls = model("gen2_doll_table")
for _, x in ipairs({ 3, 28 }) do
  for _, z in ipairs({ 2, 12 }) do
    for y = 0, 6 do assert(dolls.at(x, y, z)) end
  end
end
assert(dolls.at(16, 6, 8) == 8 * 32 + 16 and not dolls.at(16, 4, 8))
for _, row in ipairs({ 39, 71, 7 }) do
  local pot = model("gen2_room_plant_" .. row)
  local z, top = row == 7 and 22 or 8, row == 7 and 30 or 22
  for y = 0, top do assert(pot.at(7, y, z)) end
  assert(not pot.at(2, top, z) and pot.at(2, 15, z))
  if row ~= 7 then assert(not pot.at(7, 15, 16)) end
  assert(not pot.at(3, 0, z) and pot.at(3, 6, z))
  assert(not pot.at(0, 10, z - 7))
end
for _, tile in ipairs({ 68, 69, 84, 85, 78, 79, 94, 95, 14, 15, 30, 31, 46, 47, 62, 63 }) do
  assert(sets.TILESET_PLAYERS_ROOM.faceOnly[tile] == 2)
end
do
  local seat = model("gen2_link_stool")
  for y = 0, 5 do assert(seat.at(7, y, 8)) end
  assert(not seat.at(7, 6, 8) and not seat.at(2, 0, 8))
  assert(seat.at(2, 5, 8) and not seat.at(2, 5, 3))
  local room = {
    tileset = { id = "TILESET_GATE", collision = {}, animatedTiles = {} },
    cellCollision = gym.cellCollision,
    isWaterCell = gym.isWaterCell,
    inBounds = function() return true end,
    isWalkableCell = function() return true end,
    tileAt = function(_, x, y) return x == 6 and y == 9 and 62 or 1 end,
  }
  assert(shape.groundAt(room, 3, 4) == 6 and shape.groundAt(room, 3, 5) == 0)
  local pedestal = model("gen2_alph_pedestal")
  assert(pedestal.at(8, 7, 7) == 3 * 16 + 8 and not pedestal.at(8, 8, 7))
  assert(pedestal.at(8, 0, 15) == 15 * 16 + 8)
  gym.tileset.id = "TILESET_RUINS_OF_ALPH"
  local ruins = shape.forMap(gym)
  local support = ruins[82]
  assert(support.class == "table" and support.h == 8)
  gym.tileAt = function(_, x, y)
    if y == 5 then return 71 + x - 6 end
    if y == 8 then return 16 + x % 2 end
    return 1
  end
  for x = 6, 9 do
    for y = 6, 7 do
      assert(shape.at(gym, ruins, 1, x, y).h == 0, "Alph puzzle pit")
    end
  end
  assert(shape.at(gym, ruins, 1, 6, 10).h == 16)
  for tile = 84, 89 do assert(ruins[tile].h == 0, "Alph item room pit") end
  local puzzle = model("gen2_alph_puzzle")
  assert(puzzle.ytop == 15)
  for x = 0, 31 do
    for y = 0, 15 do
      assert(puzzle.at(x, y, 15) == (15 - y) * 32 + x)
      assert(puzzle.at(x, y, 0) == 15 * 32 + x)
    end
    for z = 0, 14 do
      local row = math.floor(puzzle.at(x, 15, z) / 32)
      assert(row < 8 or row == 15)
    end
  end
  gym.tileset.id = "TILESET_ELITE_FOUR_ROOM"
  local elite = shape.forMap(gym)
  for _, tile in ipairs({ 2, 56, 91 }) do assert(elite[tile].h == 0) end
  for _, tile in ipairs({ 78, 79, 94, 95 }) do assert(elite[tile].class == "prop") end
  gym.tileAt = function(_, _, y) return y == 10 and 57 or 2 end
  assert(shape.at(gym, elite, 57, 6, 10).h == 0)
  gym.tileAt = function() return 57 end
  assert(shape.at(gym, elite, 57, 6, 0).h > 0)
  gym.tileset.id = "TILESET_BATTLE_TOWER_INSIDE"
  assert(shape.forMap(gym)[37].h == 0)
  for _, tile in ipairs({ 4, 5, 20, 21 }) do assert(shape.forMap(gym)[tile].cap == 37) end
end
do
  local crate = model("gen2_shipping_crate")
  for z = 0, 15 do
    assert(crate.at(8, 8, z) == math.floor(z / 2) * 16 + 8)
    assert(not crate.at(8, 9, z))
  end
  for y = 0, 7 do
    assert(crate.at(8, y, 15) == (15 - y) * 16 + 8)
    assert(crate.at(0, y, 3) and crate.at(15, y, 12))
  end
  gym.tileset.id = "TILESET_POKECOM_CENTER"
  gym.tileset.imageHeight = 128
  local office = shape.forMap(gym)
  gym.tileAt = function(_, x, y) if x == 58 then return y == 6 and 182 or 151 end end
  assert(shape.at(gym, office, 1, 59, 6).class == "ground")
  assert(shape.at(gym, office, 17, 59, 7).class == "ground")
  for _, tile in ipairs({ 196, 197, 212, 213 }) do
    assert(office[tile].class == "wall" and office[tile].cap == 2)
  end
end
do
  local dragon = model("gen2_shrine_dragon")
  assert(dragon.at(9, 31, 19) and dragon.at(22, 31, 19) and not dragon.at(15, 31, 19))
  assert(dragon.at(13, 22, 24) == 12 * 32 + 13 and dragon.at(18, 22, 24) == 12 * 32 + 18)
  assert(dragon.at(14, 12, 31) == 22 * 32 + 14 and not dragon.at(14, 22, 31))
  assert(dragon.at(15, 4, 20) and not dragon.at(12, 4, 20) and not dragon.at(15, 3, 20))
  assert(dragon.at(4, 25, 17) and dragon.at(27, 25, 17))
  assert(dragon.at(15, 18, 27) and not dragon.at(15, 18, 28))
  for y = 0, 31 do
    for z = 0, 31 do
      for x = 0, 15 do
        assert((dragon.at(x, y, z) == nil) == (dragon.at(31 - x, y, z) == nil))
      end
    end
  end
  local lamp = model("gen2_shrine_lamp")
  local glow = sets.TILESET_LAB.prop_ground
  assert(glow and glow[176] == 176 and glow[183] == 183, "flush lamp floor")
  for _, tile in ipairs({ 193, 194, 209, 210 }) do assert(glow[tile] == 184) end
  for y = 0, 10 do assert(lamp.at(15, y, 15)) end
  assert(lamp.at(12, 2, 15) and not lamp.at(12, 5, 15) and lamp.at(12, 9, 15))
  for _, x in ipairs({ 8, 24 }) do
    for _, z in ipairs({ 8, 24 }) do assert(not lamp.at(x, 0, z)) end
  end
end
do
  for _, id in ipairs({ "gen2_topiary_row", "gen2_crystal_topiary_row" }) do
    local row = model(id)
    for _, z in ipairs({ 12, 32, 52 }) do
      for y = 0, 27 do assert(row.at(7, y, z)) end
      assert(not row.at(1, 26, z) and row.at(1, 10, z))
      assert(row.at(7, 0, z) >= 56 * 16)
    end
    assert(not row.at(7, 10, 22) and not row.at(7, 10, 42))
  end
  local till = model("gen2_gate_side_register")
  assert(till.at(6, 7, 30) and not till.at(6, 8, 30))
  assert(till.at(6, 6, 39) == 33 * 16 + 6 and till.at(6, 7, 38) < 32 * 16)
  assert(till.at(5, 13, 14) == 8 * 16 + 5 and till.at(5, 9, 19) == 18 * 16 + 5)
  assert(till.at(5, 14, 10) < 8 * 16 and not till.at(5, 10, 19))
  for _, spec in ipairs({ { "side_table", 32, 16 }, { "copy_table", 32, 24 }, { "conference_table", 48, 24 } }) do
    local t, w, d = model("gen2_" .. spec[1]), spec[2], spec[3]
    for _, x in ipairs({ 3, w - 4 }) do
      for _, z in ipairs({ 3, d - 4 }) do
        for y = 0, 6 do assert(t.at(x, y, z)) end
      end
    end
    assert(not t.at(12, 0, 6) and not t.at(12, 6, d))
    assert(t.at(12, 6, d - 1) < w * d and t.at(12, 5, d - 1) >= w * d)
  end
  local edge = model("gen2_club_table_edge")
  assert(edge.at(31, 5, 6) < 8 * 64 and edge.at(31, 4, 7) >= 8 * 64)
  assert(not edge.at(31, 5, 8))
end
do
  for name, x in pairs({ radio_console = 16, mixer = 24, crystal_mixer = 24, lobby_unit = 40,
                         director_unit = 24, lavender_unit = 32 }) do
    local unit = model("gen2_" .. name)
    local w = unit.W
    assert(unit.at(x + 4, 15, 6) == x + 4, name)
    assert(unit.at(x + 4, 13, 10) == 2 * w + x + 4, name)
    local top = name:find("_unit$") and 9 or 8
    assert(unit.at(x + 4, 7, 12) == top * w + x + 4 and not unit.at(x + 4, 8, 12), name)
  end
  local counter = model("gen2_lobby_counter")
  assert(counter.at(31, 7, 9) < 8 * 64 and counter.at(31, 5, 15) >= 8 * 64)
  local wing = model("gen2_lobby_return")
  for z = 0, 47 do
    assert(wing.at(7, 7, z) and not wing.at(7, 8, z))
    assert(wing.at(7, 7, z) == (z == 47 and 40 or math.min(z, 39)) * 16 + 7)
  end
  for y = 0, 7 do assert(wing.at(7, y, 47) == (47 - y) * 16 + 7) end
  assert(not wing.at(0, 3, 20) and wing.at(1, 3, 20))
  local wood = profile.tilesets.TILESET_RADIO_TOWER.prop_ground
  assert(wood[41] == 66 and wood[42] == 67 and wood[50] == 66 and wood[51] == 67)
  assert(wood[64][1] == 66 and not wood[64][4])
  for _, name in ipairs({ "studio_glass", "studio_glass_end", "studio_backdrop" }) do
    local pane = model("gen2_" .. name)
    for z = 8, 22 do
      assert(pane.at(4, 23, z) == math.floor((z - 8) / 2) * pane.W + 4 and not pane.at(4, 24, z))
      assert(pane.at(4, 10, z) < 8 * pane.W)
    end
    for y = 8, 23 do assert(pane.at(4, y, 23) == (31 - y) * pane.W + 4) end
    assert(pane.at(4, 0, 23) and not pane.at(4, 0, 24))
  end
  local speaker = model("gen2_studio_speaker")
  assert(speaker.at(4, 0, 38) == 39 * 8 + 4 and speaker.at(4, 31, 27) < 8 * 8)
  for _, name in ipairs({ "card_reader", "crystal_card_reader" }) do
    local slot = model("gen2_" .. name)
    for y = 0, 15 do assert(slot.at(3, y, 17) == (23 - y) * 8 + 3) end
    assert(slot.at(3, 15, 10) < 64 and not slot.at(3, 0, 18))
  end
  local lavender = model("gen2_lavender_unit")
  assert(lavender.at(19, 8, 5) == 2 * 48 + 19 and not lavender.at(19, 8, 12))
  local mic = model("gen2_broadcast_table")
  assert(mic.at(8, 8, 7) == 16 * 32 + 8 and mic.at(9, 10, 12))
  assert(mic.at(8, 23, 11) == 32 + 8 and not mic.at(3, 23, 11))
  local mug = model("gen2_cup_table")
  for z = 6, 7 do
    assert(mug.at(12, 9, z) == 5 * 16 + 12 and mug.at(14, 9, z) == 2 * 16 + 14)
    assert(mug.at(13, 10, z) == 3 * 16 + 13 and not mug.at(13, 9, z))
  end
  assert(mug.at(14, 9, 6) and mug.at(13, 10, 6) and mug.at(13, 8, 6) and not mug.at(13, 9, 6))
  assert(mug.at(13, 7, 11) == 6 * 16 + 13)
  assert(mug.at(14, 7, 8) == 5 * 16 + 14 and mug.at(14, 6, 8) == 5 * 16 + 14)
end
print("PASS furniture")
