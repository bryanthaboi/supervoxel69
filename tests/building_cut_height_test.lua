local root = (arg[0]:match("^(.*)[/\\]tests[/\\][^/\\]+$") or ".")
local function noop() end
local profile = dofile(root .. "/data/voxel_heights.lua")
local GridKey = dofile(root .. "/lib/GridKey.lua")
local modules = {
  VoxAssets = { preloadProfile = noop, quads = function() return nil end },
  TileShape = { key = function(ts) return ts.id end },
  BuildBudget = { tick = noop, check = noop },
  GridKey = GridKey,
}
local V = { require = function(n) return modules[n] end, data = function() return profile end }
local Buildings = assert(loadfile(root .. "/lib/Buildings.lua"))(V)
local failed, checked = 0, 0
local function check(ok, label)
  if not ok then
    print("FAIL " .. label)
    failed = failed + 1
  end
end

local function solidSprite(W, H)
  local inside, col = {}, {}
  for i = 0, W * H - 1 do inside[i], col[i] = true, 2 end
  return { W = W, H = H, inside = inside, col = col, ax = {}, ay = {} }
end

local function fakeMap(key, t)
  local bw, bh = 0, #t.tiles
  local grid = {}
  for r = 1, bh do
    bw = math.max(bw, #t.tiles[r])
    for c = 1, #t.tiles[r] do grid[(r - 1) * 1000 + c - 1] = t.tiles[r][c] end
  end
  return { def = { width = math.ceil(bw / 4), height = math.ceil(bh / 4), id = t.maps and t.maps[1] },
           tileset = { id = key },
           tileAt = function(_, x, y) return grid[y * 1000 + x] or -1 end }
end

local keys = {}
for key in pairs(profile.buildings) do keys[#keys + 1] = key end
table.sort(keys)
for _, key in ipairs(keys) do
  for _, t in ipairs(profile.buildings[key]) do
    if type(t) == "table" and t.roofRows and t.roofRows > 0 and t.slab and type(t.tiles) == "table"
        and not t.parts and t.mode ~= "defer" and not t.blockIds and not t.vox and not t.claimOnly then
      local rows = #t.tiles + #(t.topRows or {}) + #(t.bottomRows or {})
      local top = Buildings._model(solidSprite(#t.tiles[1] * 8, rows * 8), t).ytop + 1
      local box = Buildings.footprints(fakeMap(key, t))[1]
      local label = key .. " " .. tostring(t.id)
      check(box and box.x0 == 0 and box.x1 == #t.tiles[1] * 8, label .. " has one footprint over the template")
      if box then
        checked = checked + 1
        check(box.y1 >= top, string.format("%s cut box y1 %.0f reaches the model top %d", label, box.y1, top))
      end
    end
  end
end
check(checked >= 100, "roofed templates were measured (" .. checked .. ")")

-- data/tilesets/johto_modern_collision.asm:34
for _, t in ipairs(profile.buildings.TILESET_JOHTO_MODERN) do
  if t.id == "gen2_goldenrod_radio_tower_west" or t.id == "gen2_goldenrod_radio_tower_east" then
    checked = checked + 1
    local bh, bw = #t.tiles, #t.tiles[1]
    local box = Buildings.footprints(fakeMap("TILESET_JOHTO_MODERN", t))[1]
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
    Buildings.stamp(S, { tileset = {} }, { n = 1 }, 0, 0, bw, bh, t)
    local open = 0
    for r = 0, bh - 1 do
      local covered = box and box.z0 <= r * 8 and r * 8 < box.frontZ
      for c = 0, bw - 1 do
        local k = GridKey.of(c, r)
        local s = S.shapeAt[k]
        if not covered and not (s and (s.h or 0) > 0 and not S.skip[k]) then open = open + 1 end
      end
    end
    check(open == 0, t.id .. ": " .. open .. " WALL tiles have neither tower nor raised geometry")
  end
end

print(string.format("checked %d, failed %d", checked, failed))
os.exit(failed == 0 and 0 or 1)
