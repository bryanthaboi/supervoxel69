local root = arg[0]:match("^(.*)/tests/") or "."
local profile = dofile(root .. "/data/voxel_heights.lua")
local V = { data = function() return profile end, require = function() return {} end }
local shapes = assert(loadfile(root .. "/lib/TileShape.lua"))(V)
local failures = 0
local function check(name, test)
  local ok, reason = pcall(test)
  print(ok and "PASS" or "FAIL", name, reason or "")
  if not ok then failures = failures + 1 end
end

check("center face split", function()
  local s = shapes.forMap({ tileset = { id = "POKECENTER", animatedTiles = {} } })
  for _, id in ipairs({ 2, 3, 18, 19, 76, 77 }) do assert(s[id].cap == 40) end
  assert(s[10].counterCap == 61 and s[8].counterCap == 61 and not s[40].cap)
end)
check("house pictures and windows", function()
  for _, id in ipairs({"REDS_HOUSE_1", "REDS_HOUSE_2", "HOUSE"}) do
    local s = shapes.forMap({ tileset = { id = id, animatedTiles = {} } })
    assert(s[36].cap == 0 and s[52].cap == 0 and not s[0].cap)
    if id == "HOUSE" then assert(s[45].cap == 0 and s[62].cap == 0) end
  end
end)
check("rooftop vending bank", function()
  local t = profile.buildings.LOBBY[1]
  assert(t.id == "gen1_vending_machine" and t.tiles[2][1] == 34 and t.tiles[4][2] == 51)
  assert(t.desk.top[2] < t.desk.fascia[1] and t.desk.depthPx == 16)
end)
check("tower notices", function()
  for _, h in ipairs({48, 96}) do
    local s = shapes.forMap({ tileset = { id = "TILESET_RADIO_TOWER", collision = {}, imageHeight = h, animatedTiles = {} } })
    assert(s[3].cap == 17 and s[4].cap == 17 and s[19].cap == 16 and s[20].cap == 16)
  end
end)
check("vending cabinet", function()
  local buildings = assert(loadfile(root .. "/lib/Buildings.lua"))({ require = function() return { tick = function() end } end })
  for _, t in ipairs(profile.buildings.TILESET_MART) do
    if t.id == "gen2_vending_machine" then
      local sp = { W = 16, H = 32, col = {}, inside = {} }
      for i = 0, 511 do sp.col[i], sp.inside[i] = 1, true end
      local m = buildings._model(sp, t)
      assert(m.ytop == 23 and not m.at(7, 0, 15))
      for x = 0, 15 do
        for z = 16, 30 do assert(m.at(x, 23, z) == math.floor((z - 16) / 2) * 16 + x) end
        for row = 8, 31 do assert(m.at(x, 31 - row, 31) == row * 16 + x) end
      end
      return
    end
  end
  error("missing cabinet")
end)
check("hollow cans", function()
  package.loaded["src.render.Assets"] = { register = function() end }
  local structures = assert(loadfile(root .. "/lib/Structures.lua"))(V)
  local lab, ship = profile.tilesets.TILESET_LAB, profile.tilesets.TILESET_LIGHTHOUSE
  assert(table.concat(lab.can, ",") == "14,15,30,31")
  assert(table.concat(lab.can_ground, ",") == "16,16,16,16")
  assert(table.concat(ship.can, ",") == "72,73,88,89")
  assert(table.concat(ship.can_ground, ",") == "13,29,29,13")
  for _, set in ipairs({ lab, ship }) do
    assert(set.can_height == 10 and set.can_well == 4)
    for _, id in ipairs(set.can) do
      for _, t in ipairs(set.table) do assert(id ~= t) end
    end
  end
  local entry = profile.tilesets.TILESET_GAME_CORNER
  assert(table.concat(entry.can_ground, ",") == "1,16,17,18")
  local mesh = structures.canMesh(function(x, y) return x, y end, 128, 48, 10, 4)
  assert(#mesh == 40)
  for i = 1, 8 do
    assert(mesh[i][1][2] == 0 and mesh[16+i][1][2] == 10 and mesh[32+i][1][2] == 6)
    assert(mesh[i][2] == mesh[i%8+1][1])
  end
end)
check("trainer tower post profile", function()
  local rooms = dofile(root .. "/gen3/RoomFixtures.lua")
  local id = 0x388
  for _, key in ipairs({"d81cb773452128730067b195418ce0ce", "07709cac57cbdb901b7790bb304de424",
                        "71264716ac5ffebb2be378b08d1196ee"}) do
    local caps, sides, floors = 0, 0, 0
    local B = {snap = {key = key}, midAt = function() return id end,
      metatileUV = function(m) return m, 0, m+1, 1 end,
      vquad = function(...)
        caps = caps + 1
        for _, p in ipairs({...}) do
          assert(p[2] == 11/16 and p[1] > 0 and p[1] < 1 and p[3] > 0 and p[3] < 1)
          assert(p[4] > 0x380 and p[4] < 0x381 and p[5] < 4/16)
        end
      end}
    local draw = assert(rooms.bind(B, function(_, _, h, u)
      assert(h == 0 and u == 0x2ee)
      floors = floors + 1
    end, function(...)
      local q = {...}
      assert(q[2] == 0 and q[8] == 0 and q[14] == 11/16 and q[20] == 11/16)
      sides = sides + 1
    end))
    for _, mid in ipairs({0x380, 0x388, 0x389, 0x38a}) do
      id = mid
      assert(draw(0, 0))
    end
    id = 0x2ee
    assert(not draw(0, 0) and floors == 4 and caps == 9 and sides == 24)
  end
end)

check("RS fixture cells", function()
  local rooms = dofile(root .. "/gen3/RoomFixtures.lua")
  local cells = { [0] = 0x211, [1] = 0x219 }
  local B = { snap = { key = "e013a368433c8a7b9590d3b471a1f8e5" },
    midAt = function(x,y) if x == 0 then return cells[y] end end,
    metatileUV = function(mid) return mid, 0, mid+1, 1 end }
  local tops, faces = {}, {}
  local function top(...) tops[#tops+1] = {...} end
  local function face(...) faces[#faces+1] = {...} end
  local ball = {}
  B.vquad = function(...) ball[#ball+1] = {...} end
  local draw = assert(rooms.bind(B, top, face))
  assert(draw(0,0,0,0,1,1) and draw(0,1,0x219,0,0x21a,1))
  assert(#faces == 4 and faces[1][4] == 0x219 and tops[1][4] == 0x208 and tops[2][4] == 0x211)
  local low, high, width = math.huge, 0, 0
  for _, quad in ipairs(ball) do
    for _, p in ipairs(quad) do
      assert(p[4] > 0x211 and p[4] < 0x212 and p[5] > 0 and p[5] < 12/16)
      assert(p[1] > 0 and p[1] < 1 and p[3] > 1 and p[3] < 2)
      low, high = math.min(low, p[2]), math.max(high, p[2])
      width = math.max(width, math.abs(p[1]-0.5)*2)
    end
  end
  assert(low == tops[2][3] and low > 1 and high == 2 and width == 12/16, "raised gym ball")
  cells[1] = 0x208
  assert(not draw(0,0) and not draw(0,1))
  cells[0], cells[1] = 0x229, 0x21e
  assert(draw(0,0,0,0,1,1) and #faces == 7)
  assert(draw(0,1,0,0,1,1) and #faces == 10 and tops[4][7] == 6/16)
  cells[1] = 0x208
  assert(not draw(0,1))
  B.snap.key = "1f8cff5133afef2fc54a1ee57503b97e"
  cells[0], cells[1] = 0x3a3, 0x3ab
  draw = assert(rooms.bind(B, top, face))
  assert(draw(0,0,0,0,1,1) and tops[5][4] == 0x380 and tops[5][3] == 0)
  assert(draw(0,1,0,0,1,1) and #faces == 19 and faces[11][14] == 1)
  cells[0] = 0x380
  assert(draw(0,1,0,0,1,1) and #faces == 23)
  B.snap.key = "f5d9c4002b0addc0127e8f1b9c2382b0"
  ball = {}
  cells[0], cells[1] = 0x227, 0x22f
  draw = assert(rooms.bind(B, top, face))
  assert(draw(0,1,0,0,1,1) and tops[8][4] == 0x227 and ball[1][1][4] > 0x227)
  cells[0] = nil
  assert(not draw(0,1))
  B.snap.key = "9a4da7ef1157dd4824cebcd3e8b72dfd"
  draw = assert(rooms.bind(B, top, face))
  for _, post in ipairs({0x218, 0x219, 0x240, 0x243}) do
    cells[1] = post
    assert(not draw(0,1,0,0,1,1))
  end
  B.snap.key = "3f5998614d51f4c21b6cf0ef9329d759"
  cells[0], cells[1], ball = 0x20a, 0x212, {}
  draw = assert(rooms.bind(B, top, face))
  assert(draw(0,1,0,0,1,1) and tops[9][3] == 11/16 and #ball == 0)
  cells[1] = 0x004
  assert(draw(0,1,0,0,1,1) and tops[10][3] == 21/16 and tops[10][7] == 1/16)
  B.snap.key = "unrelated"
  assert(not rooms.bind(B, top, face))
end)
assert(failures == 0)
