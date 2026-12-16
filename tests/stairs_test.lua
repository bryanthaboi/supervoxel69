local root = arg[0]:match("^(.*)/tests/") or "."
local grid = dofile(root .. "/lib/GridKey.lua")
local stairs = assert(loadfile(root .. "/lib/StairBuilder.lua"))({ require = function() return grid end })
local profile = dofile(root .. "/data/voxel_heights.lua")
local map = { tileset = { imageWidth = 128, imageHeight = 128 } }
for _, name in ipairs({ "stair_e", "stair_w", "stair_down_e", "stair_down_w", "stair_n", "stair_down_n" }) do
  local s = { shapeAt = {}, tileAt = {}, skip = {}, ground = {}, objectQuads = {} }
  s.shapeAt[grid.of(0, 0)] = { art = "stair", class = name, h = 16 }
  for i, tile in ipairs({ 0, 95, 38, 196 }) do s.tileAt[grid.of((i-1)%2, math.floor((i-1)/2))] = tile end
  stairs.build(s, map, 0, 1, 0, 1, true)
  local levels = {}
  for _, q in ipairs(s.objectQuads) do
    local u, v = math.floor(q.uv[1][1]*16), math.floor(q.uv[1][2]*16)
    for i, uv in ipairs(q.uv) do
      assert(math.floor(uv[1]*16) == u and math.floor(uv[2]*16) == v, name .. " crossed atlas cells")
      assert(q[i][2] * (name:find("down") and -1 or 1) >= 0)
    end
    if q[1][2] == q[3][2] then levels[q[1][2]] = true end
  end
  local n = 0
  for _ in pairs(levels) do n = n+1 end
  assert(n == 4)
end
for _, spec in ipairs({
  { "LIGHTHOUSE", "w", 39, 40, 55, 56, 12, 8 },
  { "GATE", "e", 88, 89, 90, 91, 2, 7 },
  { "TOWER", "n", 14, 15, 30, 31, 8, 6 },
  { "RADIO_TOWER", "n", 14, 15, 30, 31, 8, 13 },
}) do
  map.tileset.id = "TILESET_" .. spec[1]
  local s = { shapeAt = {}, tileAt = {}, skip = {}, ground = {}, objectQuads = {} }
  s.shapeAt[grid.of(0, 0)] = { art = "stair", class = "stair_down_" .. spec[2] }
  for i = 0, 3 do s.tileAt[grid.of(i%2, math.floor(i/2))] = spec[i+3] end
  stairs.build(s, map, 0, 1, 0, 1, true)
  local x, y, treads = spec[7], spec[8], 0
  local tile = spec[3 + math.floor(x/8) + 2*math.floor(y/8)]
  for _, q in ipairs(s.objectQuads) do
    if q[1][2] == q[3][2] then
      treads = treads + 1
      for _, uv in ipairs(q.uv) do
        assert(math.floor(uv[1]*128) == tile%16*8 + x%8)
        assert(math.floor(uv[2]*128) == math.floor(tile/16)*8 + y%8)
      end
    end
  end
  assert(treads == 8)
end
assert(profile.tilesets.TILESET_PLAYERS_ROOM.stair_down_n[1] == 64)
assert(profile.tilesets.TILESET_POKECENTER.stair_w[1] == 68)
print("PASS stairs")
