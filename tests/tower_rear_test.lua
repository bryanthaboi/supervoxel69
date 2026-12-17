local root = (arg[0]:match("^(.*)[/\\]tests[/\\][^/\\]+$") or ".")
local function noop() end
local profile = dofile(root .. "/data/voxel_heights.lua")
local GridKey = dofile(root .. "/lib/GridKey.lua")
local modules = {
  BuildBudget = { tick = noop, check = noop }, GridKey = GridKey,
  VoxAssets = { preloadProfile = noop }, TileShape = { key = function(ts) return ts.id end },
}
local V = { require = function(n) return modules[n] or {} end, data = function() return profile end }
local Buildings = assert(loadfile(root .. "/lib/Buildings.lua"))(V)
local map = { tileset = {} }
local failed, seen = 0, 0
local function check(ok, label)
  print((ok and "PASS " or "FAIL ") .. label)
  if not ok then failed = failed + 1 end
end

local function flatS(t, bw, bh)
  local S = { outdoor = true, tw = bw + 4, th = bh + 4, tileAt = {}, shapeAt = {},
              skip = {}, ground = {}, objectQuads = {}, runs = {} }
  for y = -1, bh do
    for x = -1, bw do
      local k = GridKey.of(x, y)
      local row = t.tiles[y + 1]
      S.tileAt[k] = row and row[x + 1] or 6
      S.shapeAt[k] = { class = "ground", flat = true }
    end
  end
  return S
end

for _, key in ipairs({ "TILESET_JOHTO", "TILESET_JOHTO_MODERN", "TILESET_BATTLE_TOWER_OUTSIDE" }) do
  for _, t in ipairs(profile.buildings[key]) do
    local bh, bw = #t.tiles, #t.tiles[1]
    if (t.roofRows or 0) > 0 and t.depth and t.depth < bh and not t.vox then
      seen = seen + 1
      local S = flatS(t, bw, bh)
      local keep = {}
      for _, id in ipairs(t.keep or {}) do keep[id] = true end
      Buildings.stamp(S, map, { n = 1 }, 0, 0, bw, bh, t)
      local flat = 0
      for r = 0, bh - t.depth - 1 do
        for c = 0, bw - 1 do
          local k = GridKey.of(c, r)
          if not keep[t.tiles[r + 1][c + 1]] then
            local s = S.shapeAt[k]
            if S.skip[k] or not s or (s.h or 0) < 16 then flat = flat + 1 end
          end
        end
      end
      check(flat == 0, string.format("%s %s: %d rear tiles behind the %d-row tower stay flat ground",
                                     key, t.id, flat, t.depth))
      check(S.skip[GridKey.of(math.floor(bw / 2), bh - 1)] and S.objectQuads[1].mz == (bh - t.depth) * 8,
            key .. " " .. t.id .. " tower rows still carry the model")
    end
  end
end
check(seen >= 17, "short-depth Johto towers are covered")

local east
for _, cand in ipairs(profile.buildings.TILESET_JOHTO_MODERN) do
  if cand.id == "gen2_goldenrod_radio_tower_east" then east = cand end
end
local bh, bw = #east.tiles, #east.tiles[1]
local S = flatS(east, bw, bh)
Buildings.stamp(S, map, { n = 1 }, 0, 0, bw, bh, east)
local over = { id = "over", claimOnly = true, roofRows = 8, slab = 4, tiles = {} }
for r = 0, bh - east.depth - 1 do
  over.tiles[r + 1] = {}
  for c = 0, bw - 1 do over.tiles[r + 1][c + 1] = S.tileAt[GridKey.of(c, r)] end
end
profile.buildings.TEST_REAR = { over }
Buildings.build(S, { tileset = { id = "TEST_REAR" }, def = { width = bw / 4, height = bh / 4 } }, nil, 16)
check(not S.skip[GridKey.of(0, 0)] and S.shapeAt[GridKey.of(0, 0)].h >= 16,
      "a later template cannot stamp over a claimed plinth")

local current
modules.Structures = { MARGIN = 12, forMap = function() return current end }
modules.Buildings = Buildings
modules.Voxel3D = { FACE_SHADE = setmetatable({}, { __index = function() return 1 end }) }
local builder = assert(loadfile(root .. "/lib/GeometryBuilder.lua"))(V)
local light
for _, cand in ipairs(profile.buildings.TILESET_JOHTO) do
  if cand.id == "gen2c_lighthouse" then light = cand end
end
local lbh, lbw = #light.tiles, #light.tiles[1]
local rearRows = lbh - light.depth
local lmap = { def = { width = lbw / 4, height = lbh / 4 },
               tileset = { tilesPerRow = 16, imageWidth = 128, imageHeight = 160 } }
function lmap:tileAt() return 6 end
current = flatS(light, lbw, lbh)
Buildings.stamp(current, lmap, { n = 0 }, 0, 0, lbw, lbh, light)
local tops, floors = {}, {}
builder.emit(lmap, "body", nil, { push = function(c)
  local y = c[1][2]
  if c[2][2] == y and c[3][2] == y and c[4][2] == y then
    local x = math.min(c[1][1], c[2][1], c[3][1], c[4][1])
    local z = math.min(c[1][3], c[2][3], c[3][3], c[4][3])
    local k = GridKey.of(x / 8, z / 8)
    if y == 16 then tops[k] = true elseif y == 0 then floors[k] = true end
  end
end }, nil, 1)
local missingTop, missingFloor = 0, 0
for r = 0, rearRows - 1 do
  for c = 0, lbw - 1 do
    local k = GridKey.of(c, r)
    if not tops[k] then missingTop = missingTop + 1 end
    if not floors[k] then missingFloor = missingFloor + 1 end
  end
end
check(missingTop == 0, "lighthouse rear cells emit a raised top (" .. missingTop .. " missing)")
check(missingFloor == 0, "lighthouse rear cells keep a ground floor under the plinth (" .. missingFloor .. " missing)")

if failed > 0 then os.exit(1) end
