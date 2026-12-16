local root = arg[0]:match("^(.*)/tests/") or "."
local profile = dofile(root .. "/data/voxel_heights.lua")
local V = { require = function() return { tick = function() end } end }
local buildings = assert(loadfile(root .. "/lib/Buildings.lua"))(V)

do
  package.loaded["src.render.Assets"] = { register = function() end }
  local libs = { BuildBudget = { tick = function() end } }
  local env = { data = function() return profile end, require = function(name) return libs[name] or {} end }
  for _, name in ipairs({ "GridKey", "TileShape", "StructureMatcher", "Structures" }) do
    libs[name] = assert(loadfile(root .. "/lib/" .. name .. ".lua"))(env)
  end
  local map = { tileset = { id = "POKECENTER", animatedTiles = {} }, isWalkableCell = function() return false end }
  local shapes = libs.TileShape.forMap(map)
  local s = { figures = {}, tileAt = {}, shapeAt = {} }
  local key = libs.GridKey.of
  do
    local room = { tileset = { id = "REDS_HOUSE_2", animatedTiles = {} } }
    local tiles = libs.TileShape.forMap(room)
    local grid = { tw = 12, th = 12, tileAt = {}, shapeAt = {}, skip = {}, objectQuads = {} }
    for y = 0, 11 do
      for x = 0, 11 do
        local k = key(x, y)
        local tile = (y < 2 or x == 0 or x == 11 or y == 11) and 0 or 1
        if x == 4 and y < 2 then tile = y == 0 and 36 or 52 end
        if x == 6 and y == 6 then tile = 0 end
        grid.tileAt[k], grid.shapeAt[k] = tile, tiles[tile]
      end
    end
    grid.skip[key(8, 0)], grid.skip[key(8, 1)] = true, true
    grid.outdoor = true
    libs.TileShape.roomPanels(grid, room)
    assert(#grid.objectQuads == 0 and not grid.skip[key(0, 0)])
    grid.outdoor = false
    libs.TileShape.roomPanels(grid, room)
    assert(grid.skip[key(0, 5)] and grid.skip[key(11, 5)] and grid.skip[key(6, 11)])
    assert(not grid.skip[key(6, 6)] and not grid.skip[key(4, 2)])
    assert(#grid.objectQuads == 18)
    local bands = {}
    for _, q in ipairs(grid.objectQuads) do
      for i = 1, 4 do assert(q[i][3] == 16) end
      assert(q[1][1] ~= 64 and q[3][2] - q[1][2] == 8)
      if q[1][1] == 32 then
        bands[q[1][2]] = math.floor(q.uv[4][1] * 16) + 16 * math.floor(q.uv[4][2] * 6)
      end
    end
    assert(bands[8] == 36 and bands[0] == 52)
    local center = { tw = 4, th = 2, tileAt = {}, shapeAt = {}, skip = {}, ground = {}, objectQuads = {} }
    for i, tile in ipairs({ 40, 58, 59, 40, 40, 74, 75, 40 }) do
      local k = key((i - 1) % 4, math.floor((i - 1) / 4))
      center.tileAt[k], center.skip[k], center.ground[k] = tile, true, 1
    end
    libs.TileShape.roomPanels(center, map)
    assert(#center.objectQuads == 8 and not next(center.ground))
    for _, q in ipairs(center.objectQuads) do
      assert(q[1][3] == 15 and math.floor(q.uv[4][1] * 16) == 8 and math.floor(q.uv[4][2] * 6) == 2)
    end
    local function strip(id, set, column)
      local m = { id = id, tileset = { id = set, animatedTiles = {}, blocks = { [126] = { 2 } } },
        def = { borderBlock = 125 } }
      local g = { tw = 1, th = #column, tileAt = {}, shapeAt = {}, skip = {}, ground = {}, objectQuads = {} }
      local types = libs.TileShape.forMap(m)
      for y, t in ipairs(column) do
        local k = key(0, y - 1)
        g.tileAt[k], g.shapeAt[k] = t, types[t]
      end
      libs.TileShape.roomPanels(g, m)
      return g
    end
    local prize = strip("GAME_CORNER_PRIZE_ROOM", "LOBBY", { 55, 55, 55, 10, 39, 21, 55, 69 })
    assert(#prize.objectQuads == 2 and prize.objectQuads[1][1][3] == 32 and not prize.skip[key(0, 4)])
    assert(prize.objectQuads[1][1][2] == 8 and not prize.skip[key(0, 6)])
    local cave = strip("VICTORY_ROAD_3F", "CAVERN", { 4, 32 })
    assert(cave.skip[key(0, 0)] and cave.ground[key(0, 0)] == 2 and not cave.skip[key(0, 1)])
    local function caveFloor(neighbor, split)
      local block = { 2, 3, 2, 3, 18, 19, 18, 19 }
      if split then block[6] = 5 end
      local m = { id = "SEAFOAM_ISLANDS_1F", def = { borderBlock = 125 },
        tileset = { id = "CAVERN", blocks = { [126] = block }, animatedTiles = {} } }
      local g = { tw = 2, th = 2, tileAt = {}, shapeAt = {}, skip = {}, ground = {}, objectQuads = {} }
      local types = libs.TileShape.forMap(m)
      for y = 0, 1 do
        for x = 0, 1 do
          g.tileAt[key(x, y)], g.shapeAt[key(x, y)] = 4, types[4]
        end
      end
      g.shapeAt[key(2, 2)] = { h = neighbor }
      libs.TileShape.roomPanels(g, m)
      return g
    end
    local floor = caveFloor(0)
    assert(#floor.objectQuads == 1 and not next(floor.ground))
    local q = floor.objectQuads[1]
    assert(q[1][1] == 0 and q[1][3] == 0 and q[3][1] == 16 and q[3][3] == 16)
    for i = 1, 4 do
      assert(q[i][2] == 0 and q.shade[i] == 1)
      assert(math.floor(q.uv[i][1] * 16) == ((i == 1 or i == 4) and 2 or 3))
      assert(math.floor(q.uv[i][2] * 6) == (i <= 2 and 0 or 1))
    end
    assert(caveFloor(16).ground[key(1, 1)] == 19)
    assert(caveFloor(-8).ground[key(1, 1)] == 19)
    assert(caveFloor(0, true).ground[key(1, 1)] == 5)
  end
  for i, tile in ipairs({ 36, 37, 57, 52, 53, 60, 38, 39, 54 }) do
    local k = key((i - 1) % 3, 8 + math.floor((i - 1) / 3))
    s.tileAt[k], s.shapeAt[k] = tile, shapes[tile]
  end
  libs.Structures.buildFigures(s, map, 0, 2, 8, 10)
  assert(#s.figures == 1, "missing center sitter")
  local sitter = s.figures[1]
  assert(sitter.y == shapes[39].h and sitter.y == 8 and sitter.wz == 76)
  assert(sitter.wx == 6 and #sitter.quads == 139)
  for i, tile in ipairs({ 38, 39, 54, 38, 39, 26 }) do
    assert(s.tileAt[key((i - 1) % 3, 8 + math.floor((i - 1) / 3))] == tile)
  end
  for _, set in ipairs({ "POKECENTER", "MART" }) do
    map.tileset.id = set
    local tiles = libs.TileShape.forMap(map)
    local bell = { tileAt = {}, shapeAt = {}, objectQuads = {} }
    local top, front = key(7, 4), key(7, 5)
    bell.tileAt[top], bell.tileAt[front] = 10, 25
    bell.shapeAt[top], bell.shapeAt[front] = tiles[10], tiles[25]
    libs.Structures.buildFigures(bell, map, 7, 7, 4, 5)
    assert(tiles[10].class == "counter" and bell.tileAt[top] == 8 and bell.tileAt[front] == 25)
    local low, high = math.huge, 0
    for _, quad in ipairs(bell.objectQuads) do
      for i = 1, 4 do
        low, high = math.min(low, quad[i][2]), math.max(high, quad[i][2])
      end
    end
    assert(low == 8 and high == 14, set)
  end
  local function resolved(set, tile, above, below)
    local test = { tileset = { id = set }, tileAt = function(_, _, y)
      if y < 0 then return above end
      return below
    end }
    return libs.TileShape.at(test, libs.TileShape.forMap(test), tile, 0, 0)
  end
  for i = 0, 1 do
    local panel = resolved("GATE", 50 + i, 32 + i)
    assert(panel.class == "wall" and panel.cap == 58, "stacked gate panel")
    for _, top in ipairs({ 7 + i, 9, 23 + i, 30 + i }) do
      assert(resolved("GATE", 50 + i, top).class == "counter")
    end
    assert(resolved("MUSEUM", 78 + i).cap == 72)
    assert(resolved("MUSEUM", 50 + i, 23 + i).class == "counter")
    assert(resolved("MUSEUM", 7 + i, nil, 34 + i).class == "bookcase")
    assert(resolved("LOBBY", 46 + i, 1, 33).class == "wall")
  end
  for _, set in ipairs({ "GATE", "MUSEUM" }) do
    assert(resolved(set, 9, nil, 50).counterCap == 58, set .. " counter stripe")
    assert(resolved(set, 8, nil, 51).counterCap == 24)
  end
  for _, set in ipairs({ "POKECENTER", "MART" }) do
    for _, tile in ipairs({ 8, 10, 56 }) do
      assert(resolved(set, tile, nil, 25).counterCap == 61, set .. " counter lip")
    end
    for i = 0, 1 do
      local screen = resolved(set, 76 + i, 40, 90 + i)
      assert(screen.class == "wall" and screen.cap == 40, set .. " screen")
      assert(resolved(set, 90 + i, 76 + i).class == "wall", set .. " screen base")
      assert(resolved(set, 4 + i, nil, 20 + i).h == 16)
      assert(resolved(set, 20 + i, 4 + i).class == "wall", set .. " desk end")
      assert(resolved("MART", 76 + i, 78 + i).class == "bookcase")
    end
  end
  for i = 0, 1 do
    local machine = resolved("FACILITY", 13 + i, 42, 74 + i)
    assert(machine.h == 16 and machine.cap == 29 + i, "machine lid")
    assert(resolved("FACILITY", 13 + i, 1, 29 + i).class == "counter")
    assert(resolved("FACILITY", 13 + i, 42, 13 + i).class == "counter")
  end
  for _, tile in ipairs({ 16, 41 }) do
    assert(resolved("MART", tile, nil, tile).h == 16)
    assert(resolved("MART", tile, nil, tile == 16 and 4 or 5).h == 16)
    assert(resolved("MART", tile, nil, tile == 16 and 14 or 15).h == 8)
  end
  assert(resolved("GATE", 7, nil, 50).counterCap == 23)
  assert(resolved("LOBBY", 38, nil, 48).counterCap == 54)
  assert(resolved("LOBBY", 39, nil, 21).counterCap == 55)
  assert(resolved("LOBBY", 41, nil, 49).counterCap == 57)
  assert(resolved("MUSEUM", 9, nil, 50).class == "counter")
  map.tileset.id = "LOBBY"
  local directory = { tileAt = {}, shapeAt = {}, objectQuads = {} }
  local tiles = { 54, 57, 46, 47, 21, 49 }
  for i, tile in ipairs(tiles) do
    local k = key((i - 1) % 2, math.floor((i - 1) / 2))
    directory.tileAt[k] = tile
    directory.shapeAt[k] = resolved("LOBBY", tile, tiles[i - 2], tiles[i + 2])
    assert(directory.shapeAt[k].class == "counter")
  end
  libs.Structures.buildFigures(directory, map, 0, 1, 0, 2)
  assert(directory.tileAt[key(0, 1)] == 55 and directory.tileAt[key(1, 1)] == 57)
  local bottom, top = math.huge, 0
  for _, quad in ipairs(directory.objectQuads) do
    for i = 1, 4 do
      bottom, top = math.min(bottom, quad[i][2]), math.max(top, quad[i][2])
      assert(quad[i][3] >= 14 and quad[i][3] <= 16)
    end
  end
  assert(bottom == 8 and top == 16)
  map.tileset.id = "DOJO"
  local lab = libs.TileShape.forMap(map)
  for _, id in ipairs({ 11, 12, 27, 28 }) do
    assert(lab[id].class == "can" and lab[id].h == 9, "Oak's bin")
  end
  map.tileset.id = "INTERIOR"
  local room = libs.TileShape.forMap(map)
  local display = { tileAt = {}, shapeAt = {}, objectQuads = {} }
  for i, tile in ipairs({ 17, 18, 33, 34, 91, 92, 64, 64 }) do
    local k = key((i - 1) % 2, math.floor((i - 1) / 2))
    display.tileAt[k], display.shapeAt[k] = tile, room[tile]
  end
  libs.Structures.buildFigures(display, map, 0, 1, 0, 3)
  local low, high, back, front = math.huge, 0, math.huge, 0
  for _, q in ipairs(display.objectQuads) do
    for i = 1, 4 do
      low, high = math.min(low, q[i][2]), math.max(high, q[i][2])
      back, front = math.min(back, q[i][3]), math.max(front, q[i][3])
    end
  end
  assert(low == 8 and high == 32 and back == 14 and front == 24)
  for k, tile in pairs(display.tileAt) do assert(tile == 64 and display.shapeAt[k].h == 8) end
  for set, ids in pairs({
    LOBBY = { 1, 62, 63, 72, 73, 88, 89 }, LAB = { 34, 16, 17, 32, 33 },
    SHIP = { 16, 2, 3 }, INTERIOR = { 16, 19, 20, 35, 36 }, BEACH_HOUSE = { 0, 6, 7, 22, 23 },
  }) do
    local walls = libs.TileShape.forMap({ tileset = { id = set, animatedTiles = {} } })
    for i = 2, #ids do assert(walls[ids[i]].cap == ids[1], set) end
  end
end

local function model(set, name)
  for _, t in ipairs(profile.buildings[set] or {}) do
    if t.id == "gen1_" .. name or t.id == name then
      local sp = { W = #t.tiles[1] * 8, H = #t.tiles * 8, col = {}, inside = {} }
      for i = 0, sp.W * sp.H - 1 do sp.col[i], sp.inside[i] = i % 4, true end
      return buildings._model(sp, t)
    end
  end
  error(name)
end

local function panel(set, name, x, z, depth, base, first, last, lid)
  local m = model(set, name)
  local top = base + last - first
  for y = base, top do
    assert(m.at(x, y, z + depth - 1) == x + (last + base - y) * m.W, name)
  end
  for i = z, z + depth - 2 do
    local row = math.floor(m.at(x, top, i) / m.W)
    assert(row >= lid and row <= math.max(lid, first - 1), name)
  end
end

do
  for _, name in ipairs({ "sale", "sale_case" }) do
    local cabinet = model("MART", name)
    panel("MART", name, 6, 16, 16, 0, 8, 31, 0)
    for z = 16, 30 do assert(cabinet.at(6, 23, z) == 6, name) end
  end
  for _, id in ipairs({ "center_heal_machine_w", "center_heal_machine_e" }) do
    local machine = model("POKECENTER", id)
    assert(not machine.at(0, 15, 0) and machine.at(11, 18, 15))
  end
  panel("POKECENTER", "counter_gate", 7, 0, 16, 0, 8, 15, 0)
  for _, name in ipairs({ "divider_20", "divider_40" }) do
    panel("MART", name, 7, 0, 16, 8, 8, 15, 0)
    assert(model("MART", name).at(7, 0, 15) == 15 * 16 + 7)
  end
  local desk = model("REDS_HOUSE_2", "bedroom_table")
  for z = 0, 21 do assert(desk.at(16, 6, z) < 15 * 32) end
  assert(desk.at(16, 6, 22) == 15 * 32 + 16)
  assert(desk.at(3, 0, 22) and not desk.at(16, 0, 22))
  local dish = model("REDS_HOUSE_1", "reds_house_table")
  assert(dish.at(16, 7, 14) and dish.at(16, 9, 14) and not dish.at(9, 7, 14))
  for _, t in ipairs({ { desk, 23, 22 }, { dish, 26, 30 } }) do
    local m, front, bottom = t[1], t[2], t[3]
    assert(m.at(16, 6, front) == (bottom - 6) * 32 + 16 and not m.at(16, 7, front))
    for _, x in ipairs({ 3, 28 }) do
      for y = 0, 3 do assert(m.at(x, y, front) == (bottom - y) * 32 + x, "table feet") end
    end
    assert(m.at(16, 2, front) == (bottom - 2) * 32 + 16 and not m.at(16, 1, front))
  end
  local stone = model("PLATEAU", "PLATEAU_boulder")
  assert(stone.at(7, 9, 5) and stone.at(7, 0, 12) and not stone.at(0, 9, 5))
  panel("PLATEAU", "PLATEAU_statue", 7, 16, 16, 0, 18, 31, 16)
  for _, id in ipairs({ "pillar_21", "pillar_48", "wall_statue" }) do
    local p = model("PLATEAU", id)
    local z = id == "wall_statue" and 12 or 43
    for y = 0, 31 do assert(p.at(7, y, 47) == (47 - y) * 16 + 7) end
    assert(p.at(7, 32, z) == 15 * 16 + 7 and p.at(7, 47, z) == 7)
  end
end

for _, set in ipairs({ "GYM", "DOJO", "GATE", "MUSEUM" }) do
  panel(set, set .. "_books", 7, 16, 16, 0, 8, 31, 0)
end
panel("LAB", "lab_books", 6, 16, 16, 0, 8, 31, 0)
panel("MART", "shop_stock", 9, 14, 18, 0, 8, 31, 7)
panel("MART", "shop_back", 9, 2, 14, 0, 8, 15, 7)
panel("LOBBY", "department_stock", 9, 14, 18, 0, 8, 31, 7)
for _, spec in ipairs({ { "MART", "shop_stock" }, { "MART", "shop_back" }, { "LOBBY", "department_stock" } }) do
  local rack = model(spec[1], spec[2])
  local base, z = spec[2] == "shop_back" and 8 or 24, spec[2] == "shop_back" and 5 or 17
  for x = 0, 31 do
    for row = 2, 6 do
      assert(rack.at(x, base + 6 - row, z + 7) == row * 32 + x, spec[2])
    end
  end
  for i = z, z + 6 do
    assert(rack.at(4, base + 6, i) == 7 * 32 + 4 and rack.at(9, base + 5, i) == 7 * 32 + 9)
  end
  assert(rack.at(4, base + 6, z + 7) == 4 and not rack.at(9, base + 6, z + 7))
end
do
  local desk = model("HOUSE", "book_table")
  for z = 0, 23 do
    assert(not desk.at(0, 7, z) and not desk.at(15, 7, z))
  end
  assert(desk.at(5, 7, 8) == 8 * 32 + 5 and desk.at(13, 7, 9) == 9 * 32 + 13)
  assert(not desk.at(6, 7, 11) and desk.at(6, 7, 12) == 12 * 32 + 6)
  assert(desk.at(2, 7, 20) == 20 * 32 + 2 and not desk.at(2, 7, 21))
  assert(desk.at(5, 0, 23) == 30 * 32 + 5 and desk.at(26, 0, 23) == 30 * 32 + 26)
  assert(desk.at(16, 2, 23) == 28 * 32 + 16)
  local beach = model("BEACH_HOUSE", "table")
  for i, inset in ipairs({ 13, 12, 11, 11, 11, 11, 12, 13 }) do
    for x = 11, 20 do
      local z = i + 7
      assert(beach.at(x, 6, z) < 8 * 32)
      assert(beach.at(x, 7, z) == (x >= inset and x <= 31 - inset and z * 32 + x or nil))
    end
  end
end
panel("LOBBY", "phone", 8, 16, 10, 16, 2, 15, 0)
do
  local phone = model("LOBBY", "phone")
  assert(phone.at(8, 29, 16) == 8)
  for z = 17, 24 do
    assert(phone.at(8, 29, z) == 16 + 8, "phone lid")
    assert(not phone.at(1, 29, z), "phone outline")
  end
  for row = 3, 11 do
    assert(phone.at(3, 31 - row, 26) == row * 16 + 3, "handset")
  end
end
panel("LOBBY", "display", 8, 15, 13, 16, 4, 15, 0)
panel("BEACH_HOUSE", "printer", 8, 9, 13, 10, 4, 14, 0)
do
  local printer = model("BEACH_HOUSE", "printer")
  for z = 7, 29 do assert(printer.at(8, 9, z) == 15 * 16 + 8, "printer desk") end
  for z = 22, 27 do assert(printer.at(8, 10, z) == (z - 6) * 16 + 8) end
end
for _, set in ipairs({ "LAB", "MANSION" }) do
  local pc = model(set, set .. "_workstation")
  assert(pc.at(22, 13, 10) == 14 * 32 + 22)
  assert(pc.at(22, 12, 14) == 6 * 32 + 22)
  assert(pc.at(8, 7, 10) == 8 * 32 + 8 and not pc.at(8, 8, 10))
end
for _, spec in ipairs({
  { "MUSEUM", "exhibit_70", 20 }, { "MUSEUM", "exhibit_46", 20 }, { "LAB", "warden_case", 13 },
}) do
  local m, x = model(spec[1], spec[2]), spec[3]
  for z = 0, 30 do assert(m.at(x, 7, z) < 8 * m.W) end
  for z = 0, 7 do assert(m.at(2, 7, z) == z * m.W + 2, spec[2]) end
  for z = 8, 30 do
    assert(m.at(2, 7, z) == 6 * m.W + 2 and m.at(3, 7, z) == 7 * m.W + 3, spec[2])
  end
  assert(m.at(2, 7, 31) == 24 * m.W + 2)
  assert(m.at(x, 8, 27) == 23 * m.W + x)
  local first = spec[2] == "exhibit_46" and 9 or 8
  assert(m.at(11, 23 - first, 12) == first * m.W + 11)
  assert(not m.at(8, 15, 12) and not m.at(8, 8, 12))
  assert(m.at(8, 11, 11) and m.at(19, 11, 11))
  if spec[1] == "MUSEUM" then
    for z = 9, 11 do assert(m.at(11, 23 - first, z) == 7 * m.W + 11) end
  end
  if spec[2] == "exhibit_46" then assert(not m.at(11, 15, 12)) end
end
do
  local shuttle = model("MUSEUM", "shuttle")
  for x = 9, 16 do
    assert(shuttle.at(x, 9, 27) == 23 * 48 + x)
    assert(shuttle.at(x, 7, 28) == 24 * 48 + x and not shuttle.at(x, 7, 29))
  end
  for _, spec in ipairs({ { "HOUSE", "book_table" }, { "BEACH_HOUSE", "table" } }) do
    local desk = model(spec[1], spec[2])
    for z = 1, 23 do assert(desk.at(18, 6, z) < 24 * 32, spec[2]) end
    for y = 4, 6 do assert(desk.at(18, y, 24) == (30 - y) * 32 + 18, spec[2]) end
    assert(desk.at(3, 0, 22) and desk.at(28, 0, 22) and not desk.at(16, 0, 22))
  end
  for _, set in ipairs({ "FACILITY", "REDS_HOUSE_2", "MANSION" }) do
    local cot = model(set, set == "FACILITY" and "bed" or set .. "_bed")
    for z = 3, 25 do assert(cot.at(8, 4, z) and cot.at(8, 4, z) < 24 * 16, set) end
    assert(cot.at(8, 5, 26) == 24 * 16 + 8 and cot.at(8, 0, 30) == 31 * 16 + 8)
  end
end
local cabin = model("SHIP", "cabin_drawers")
for z = 2, 21 do assert(cabin.at(11, 7, z) < 8 * cabin.W) end
for _, x in ipairs({ 2, 3, 28, 29 }) do
  for z = 2, 21 do assert(cabin.at(x, 7, z) == math.min(z - 2, 7) * cabin.W + x, "drawer top") end
  assert(cabin.at(x, 7, 22) == 16 * cabin.W + x)
end
local chamber = model("INTERIOR", "transporter")
assert(chamber.at(15, 0, 37) == 39 * chamber.W + 15)
local bed = model("FACILITY", "bed")
assert(bed.at(8, 6, 5) and bed.at(8, 4, 18) and not bed.at(8, 5, 18))
assert(bed.at(8, 7, 2) and bed.at(8, 5, 30))
panel("MANSION", "mansion_books", 7, 16, 16, 0, 8, 31, 0)
panel("SHIP", "captain_books", 7, 16, 16, 0, 8, 31, 0)
for _, set in ipairs({ "MANSION", "REDS_HOUSE_2" }) do
  local cot = model(set, set .. "_bed")
  assert(cot.at(8, 6, 6) and cot.at(8, 4, 16) and not cot.at(8, 5, 16))
  assert(cot.at(8, 0, 30) == 31 * 16 + 8)
end
for _, name in ipairs({ "cabin_bed", "lower_bed" }) do
  local cot = model("SHIP", name)
  assert(cot.at(8, 6, 4) and cot.at(8, 4, 18) and not cot.at(8, 5, 18))
end
for _, set in ipairs({ "GYM", "FACILITY", "LAB" }) do
  local boulder = model(set, set .. "_boulder")
  assert(boulder.at(8, 9, 6) and boulder.at(8, 3, 13) and not boulder.at(0, 9, 0))
  for z = 3, 9 do assert(boulder.at(8, 9, z) == (z - 2) * 16 + 8) end
end
for set, edges in pairs({ LAB = { 2, 12 }, FACILITY = { 3, 13 }, PLATEAU = { 4, 13 } }) do
  local boulder = model(set, set .. "_boulder")
  for y = 0, 2 do
    for x = 0, 15 do
      local pixel = boulder.at(x, y, 13)
      if x < edges[1] or x > edges[2] then
        assert(not pixel, set)
      else
        assert(pixel == (13 - y) * 16 + x, set)
      end
    end
  end
  for y = 3, 7 do assert(boulder.at(8, y, 13) == (13 - y) * 16 + 8, set) end
end
for _, spec in ipairs({ { "LAB", "LAB_seat", 2, 13, 6 }, { "BEACH_HOUSE", "seat", 5, 14, 4 } }) do
  local set, name, rim, base, height = unpack(spec)
  local seat = model(set, name)
  assert(seat.at(8, height - 1, 3) == rim * 16 + 8, set)
  for y = 0, height - 1 do assert(seat.at(8, y, 13) == (base - y) * 16 + 8, set) end
  assert(not seat.at(8, height, 13), set)
end
for _, set in ipairs({ "SHIP", "CLUB" }) do
  local seat = model(set, set .. "_round_seat")
  assert(seat.at(8, 5, 6) and not seat.at(0, 5, 0) and seat.at(8, 0, 9))
end
local mess = model("SHIP", "mess")
assert(mess.at(11, 10, 13) and mess.at(16, 8, 23) and mess.at(16, 8, 56))
assert(mess.at(12, 0, 94) == 95 * 32 + 12)
for z = 8, 93 do assert(mess.at(4, 7, z) == 7 * 32 + 4) end
local desk = model("SHIP", "logbook")
assert(desk.at(22, 8, 15) and not desk.at(12, 8, 15))
for set, caps in pairs({
  GYM = { 57, 32, 33, 48, 49 }, CLUB = { 6, 48, 49, 50, 51, 63, 66, 67, 68, 69, 70 },
  LAB = { 34, 24, 25 }, MART = { 40, 2, 3, 18, 19 },
  GATE = { 58, 32, 33, 50, 51 }, FACILITY = { 53, 9, 10, 25, 26 }, CEMETERY = { 53, 9, 10, 25, 26 },
}) do
  for i = 2, #caps do assert(profile.tilesets[set].faceOnly[caps[i]] == caps[1], set) end
end
panel("MART", "sale", 6, 16, 16, 0, 8, 31, 0)
panel("MART", "sale", 6, 32, 16, 0, 40, 47, 32)
local papers = model("LAB", "papers")
for z = 0, 23 do assert(papers.at(11, 7, z) < 16 * 32) end
assert(papers.at(11, 8, 13) == 16 * 32 + 11 and not papers.at(11, 8, 21))
assert(papers.at(13, 5, 24) == 26 * 32 + 13)
local warden = model("LAB", "warden_desk")
assert(warden.at(11, 6, 6) == 8 * 32 + 11 and warden.at(11, 5, 15) < 8 * 32)
assert(warden.at(25, 0, 17) == 21 * 32 + 25 and warden.at(8, 4, 26))
for _, spec in ipairs({ { papers, 16, 13, 8 }, { warden, 8, 6, 6 } }) do
  local m, row, z, y = spec[1], spec[2], spec[3], spec[4]
  for i, radius in ipairs({ 0, 1, 2, 3, 3, 2, 1, 0 }) do
    for x = 8, 23 do
      local raised = x <= 16 or math.abs(x - 19) <= radius
      assert(m.at(x, y, z + i - 1) == (raised and (row + i - 1) * 32 + x or nil), "paper edges")
    end
  end
end
assert(warden.at(9, 5, 22) == 20 * 32 + 9 and warden.at(9, 0, 17) == 18 * 32 + 9)
local diner = model("LOBBY", "diner")
assert(not diner.at(1, 7, 2) and diner.at(1, 7, 12) and not diner.at(1, 7, 22))
assert(diner.at(15, 7, 22) == 22 * 32 + 15 and diner.at(15, 0, 24) == 31 * 32 + 15)
do
  local aliases = require("src.render.PaletteFX").TILE_ALIASES
  local tables = {}
  for _, t in ipairs(profile.buildings.LOBBY) do
    if t.tiles[1][1] == 9 then tables[t.tiles[2][2]] = t end
  end
  for _, mapId in ipairs({ "CELADON_DINER", "CELADON_MART_ROOF" }) do
    local a = aliases[mapId][1]
    local raw, tinted = tables[a.tile], tables[a.alias]
    assert(raw and tinted and raw.parts == tinted.parts and raw.support == tinted.support, mapId)
    local grid = dofile(root .. "/lib/GridKey.lua")
    local ground = assert(profile.tilesets.LOBBY.prop_ground)
    for i = 0, 15 do
      local y, x = math.floor(i / 4) + 1, i % 4 + 1
      assert(tinted.tiles[y][x] == (a.cells[i] and a.alias or raw.tiles[y][x]), mapId)
      for _, t in ipairs({ raw, tinted }) do
        local g = ground[t.tiles[y][x]]
        if type(g) == "table" then g = g[grid.cellIndex(grid.of(x - 1, y - 1))] end
        assert(g == ((x + y) % 2 == 0 and 55 or 69), i)
      end
    end
  end
end
local damaged = model("HOUSE", "damaged_table")
assert(damaged.at(8, 6, 21) == 21 * 32 + 8 and damaged.at(15, 5, 25) == 25 * 32 + 15)
panel("MART", "glass_case", 8, 16, 16, 0, 8, 31, 0)
for _, spec in ipairs({
  { "REDS_HOUSE_1", "reds_bookcase" }, { "HOUSE", "house_bookcase_bowls" },
  { "HOUSE", "house_bookcase_books" }, { "MANSION", "mansion_trophy_case" },
  { "MANSION", "mansion_bookcase", 23 },
}) do
  local last = spec[3] or 31
  panel(spec[1], spec[2], 6, last - 15, 16, 0, 8, last, 0)
end
for _, id in ipairs({ 72, 73, 75, 88, 89, 90, 91 }) do assert(profile.tilesets.HOUSE.faceOnly[id] == 0) end
for _, name in ipairs({ "display", "demo_21", "demo_49" }) do
  local display = model("LOBBY", name)
  local z, y = name == "display" and 15 or 4, name == "display" and 27 or 19
  for i = z, z + 11 do assert(display.at(7, y, i) == 3 * 16 + 7) end
end
local fallen = model("HOUSE", "fallen_plant")
assert(fallen.at(7, 3, 7) and not fallen.at(7, 6, 7))
assert(fallen.at(25, 6, 7) and fallen.at(25, 0, 10) == 13 * 32 + 25)
local tilted = model("HOUSE", "tilted_stool")
assert(tilted.at(7, 4, 7) and not tilted.at(2, 4, 3))
assert(tilted.at(6, 0, 13) and not tilted.at(7, 0, 7))
assert(profile.tilesets.HOUSE.faceOnly[63] == 0)
local pc = model("INTERIOR", "bills_desk")
for x = 19, 26 do
  for z = 5, 13 do assert(pc.at(x, 14, z) == 14 * 32 + x) end
end
assert(pc.at(22, 13, 14) == 7 * 32 + 22 and pc.at(22, 8, 14) == 12 * 32 + 22)
assert(pc.at(8, 0, 15) == 18 * 32 + 8 and not pc.at(8, 6, 22))
assert(pc.at(8, 5, 22) == 20 * 32 + 8 and pc.at(8, 5, 26) == 22 * 32 + 8)
for y = 0, 5 do assert(pc.at(8, y, 31) == (31 - y) * 32 + 8, "chair front") end
for _, spec in ipairs({ { pc, 15, 4, 13 }, { warden, 17, 2, 4, 15 } }) do
  local desk, front = spec[1], spec[2]
  for y = 0, spec[3] do
    for x = 0, front do assert(desk.at(x, y, front) == 18 * 32 + x, "desk panel") end
  end
  for i = 4, #spec do
    local x = spec[i]
    for z = 22, 23 do assert(desk.at(x, 5, z) == (z - 1) * 32 + x, "seat corners") end
  end
end
local battle = model("CLUB", "battle")
for row = 0, 18 do
  assert(battle.at(14, 23 - row, 20) == row * 32 + 14, "battle panel")
end
for z = 10, 19 do
  assert(battle.at(14, 23, z) == 20 * 32 + 14)
end
for _, x in ipairs({ 3, 28 }) do
  for row = 8, 18 do assert(battle.at(x, 5, row + 1) == row * 32 + x) end
end
assert(not battle.at(8, 18, 15) and battle.at(8, 17, 15))
for _, set in ipairs({ "LAB", "MANSION" }) do
  local desk = model(set, set .. "_workstation")
  for z = 0, 17 do assert(desk.at(17, 6, z) == 14 * 32 + 17, set) end
  for row = 3, 13 do assert(desk.at(10, 7, row + 2) == row * 32 + 10, set) end
  for z = 16, 17 do assert(desk.at(10, 6, z) == 14 * 32 + 10 and not desk.at(10, 7, z)) end
  assert(desk.at(10, 6, 18) == 15 * 32 + 10 and not desk.at(10, 7, 18))
  for z = 19, 21 do assert(not desk.at(10, 0, z), set .. " chair gap") end
  for x = 0, 17 do
    for y = 0, 2 do assert(desk.at(x, y, 18) == 18 * 32 + x, set .. " desk panel") end
  end
  for _, x in ipairs({ 4, 15 }) do
    for z = 22, 23 do assert(desk.at(x, 5, z) == (z - 1) * 32 + x, set .. " chair rim") end
  end
end
local marker = model("CEMETERY", "marker")
assert(marker.at(1, 0, 13) and not marker.at(1, 4, 13))
assert(marker.at(7, 0, 13) == 15 * 16 + 7 and marker.at(7, 3, 12) == 12 * 16 + 7)
for row = 4, 11 do assert(marker.at(7, 15 - row, 10) == row * 16 + 7) end
assert(not marker.at(7, 8, 11) and not marker.at(7, 8, 5))
local sign = model("CAVERN", "cave_sign")
for row = 2, 11 do assert(sign.at(4, 15 - row, 10) == row * 16 + 4) end
assert(sign.at(7, 0, 8) and not sign.at(4, 0, 8) and not sign.at(4, 5, 6))
local stump = model("FOREST", "stump")
assert(stump.at(7, 6, 6) and stump.at(7, 0, 11) and not stump.at(7, 7, 6))
assert(stump.at(7, 6, 12) == 9 * 16 + 7 and stump.at(7, 0, 12) == 15 * 16 + 7)
assert(stump.at(1, 1, 9) and not stump.at(1, 6, 9))
local counter = model("CLUB", "bike_counter")
for z = 0, 14 do
  local row = math.floor(counter.at(13, 7, z) / 32)
  assert((z < 8 and row == z) or (z >= 8 and row >= 2 and row <= 7), "bike counter stripe")
end
for y = 0, 7 do assert(counter.at(13, y, 15) == (15 - y) * 32 + 13) end
local bank = model("LOBBY", "slots")
for z = 0, 110 do
  assert(bank.at(8, 15, z) < 80 * 16 and not bank.at(8, 16, z))
end
for y = 0, 15 do assert(bank.at(8, y, 111) == (111 - y) * 16 + 8) end
for z = 15, 95, 16 do
  for _, x in ipairs({ 0, 15 }) do
    assert(bank.at(x, 8, z) == x and bank.at(x, 8, z + 1) ~= x)
  end
end
do
  local chair = model("MANSION", "MANSION_workstation")
  assert(not chair.at(3, 0, 31) and chair.at(15, 0, 31) == 31 * 32 + 15, "chair edges")
  assert(chair.at(9, 5, 22) == 20 * 32 + 9, "seat rim")
end
for _, name in ipairs({ "console_21", "console_48" }) do
  local unit = model("LOBBY", name)
  assert(unit.at(12, 8, 13) == 8 * 16 + 12 and unit.at(10, 8, 20) == 15 * 16 + 10, name)
  for z = 13, 16 do assert(unit.at(7, 8, z) == 11 * 16 + 7, name) end
  assert(not unit.at(8, 8, 13) and not unit.at(15, 8, 20), name)
end
panel("LOBBY", "demo_counter", 8, 0, 24, 0, 16, 23, 16)
for _, spec in ipairs({
  { "tea_table", 8, 8, 12 }, { "short_table", 8, 8, 6 }, { "cabin_drawers", 8, 8, 9 },
  { "mess", 8, 8, 10 }, { "mess", 16, 32, 33 }, { "mess", 16, 64, 65 }, { "service", 16, 24, 23 },
}) do
  local mug = model("SHIP", spec[1])
  local x, row, z = spec[2], spec[3], spec[4]
  assert(mug.at(x, 11, z + 2) == (row + 2) * 32 + x, spec[1])
  assert(mug.at(x, 9, z + 5) == (row + 5) * 32 + x, spec[1])
  assert(mug.at(x + 3, 8, z + 5) == (row + 7) * 32 + x + 3, spec[1])
  assert(not mug.at(x, 11, z) and mug.at(x + 7, 10, z + 3), spec[1])
end
print("PASS gen1 props")
