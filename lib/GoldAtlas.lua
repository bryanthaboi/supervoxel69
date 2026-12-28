local V = ...
local Assets = require("src.render.Assets")
local okGbc, GbcPalette = pcall(require, "src.render.GbcPalette")
local okPal, Palettes = pcall(require, "src.world.gen2.Palettes")

local GoldAtlas = {}
GoldAtlas.CAP = 12
GoldAtlas.SOURCE_CAP = 6
GoldAtlas.serial = 0

local cache = {}
local order = {}
local sources = {}
local sourceOrder = {}
local queue = {}
local queued = {}
local tick = 0

local function evict()
  if #order <= GoldAtlas.CAP then return end
  table.sort(order, function(a, b) return a.used < b.used end)
  while #order > GoldAtlas.CAP do
    local entry = table.remove(order, 1)
    cache[entry.key] = nil
  end
end

local function tileKeyOf(world, rawAtlas, def)
  local atlases = world.atlasCache
  if type(atlases) == "table" then
    for key, atlas in pairs(atlases) do
      if atlas == rawAtlas then return key end
    end
  end
  return tostring(def.tileset)
end

local function roofOf(world, tileKey)
  local roofName = tostring(tileKey):match("|(.+)$")
  local roofs = roofName and world.roofs and world.roofs.roofs
  return roofs and roofs[roofName]
end

local function loadSource(world, tileset, tileKey)
  local data = Assets.imageData(tileset.image):clone()
  local roof = roofOf(world, tileKey)
  if roof and roof.image then
    local roofData = Assets.imageData(roof.image)
    local perRow = tileset.tilesPerRow or 16
    for t = 0, 8 do
      local dest = 0x0a + t
      data:paste(roofData, (dest % perRow) * 8, math.floor(dest / perRow) * 8, t * 8, 0, 8, 8)
    end
  end
  return data
end

local function sourceFor(world, tileset, tileKey)
  local hit = sources[tileKey]
  if hit then return hit end
  local ok, data = pcall(loadSource, world, tileset, tileKey)
  if not (ok and data) then return nil end
  sources[tileKey] = data
  sourceOrder[#sourceOrder + 1] = tileKey
  while #sourceOrder > GoldAtlas.SOURCE_CAP do
    sources[table.remove(sourceOrder, 1)] = nil
  end
  return data
end

function GoldAtlas.daytimeFor(world, map, hour)
  if not (okPal and Palettes and world and map) then return nil end
  if world.map == map and world.daytime then return world.daytime end
  hour = hour or (type(world.hour) == "function" and world:hour() or world.clockHour)
  return Palettes.daytimeFor(map.def, hour, world.flashUsed)
end

-- engine/tilesets/timeofday_pals.asm:189
function GoldAtlas.colors(map, world, daytime)
  world = world or map.superVoxelAtlasWant.world
  daytime = daytime or GoldAtlas.daytimeFor(world, map)
  local data = world.palettes or world.game.data.gen2Palettes
  local bg = Palettes.bgSet(data, map.def, daytime)
  if daytime == "DARK" then bg = Palettes.withCaveFlicker(bg, world.flickerPhase or 1) end
  local function resolve(set)
    local out = {}
    for i, colors in ipairs(set) do
      out[i] = GbcPalette.remap(GbcPalette.resolve(colors), GbcPalette.bgp)
    end
    return out
  end
  return { bg = resolve(bg), obj = resolve(Palettes.objectSet(data, daytime)) }
end

local function wantOf(world, map, rawAtlas)
  local memo = map.superVoxelAtlasWant
  if memo and memo.atlas == rawAtlas and memo.world == world and memo.serial == GoldAtlas.serial then
    return memo
  end
  local tileKey = tileKeyOf(world, rawAtlas, map.def)
  memo = {
    atlas = rawAtlas, serial = GoldAtlas.serial, tileKey = tileKey,
    key = tostring(tileKey), world = world, tileset = map.tileset,
  }
  map.superVoxelAtlasWant = memo
  return memo
end

local function paint(want)
  local TileAttrs = require("src.world.gen2.TileAttrs")
  local source = sourceFor(want.world, want.tileset, want.tileKey)
  if not source then return nil end
  local out = source:clone()
  local perRow = want.tileset.tilesPerRow or 16
  local attrs = {}
  out:mapPixel(function(x, y, r, _, _, a)
    local tile = math.floor(y / 8) * perRow + math.floor(x / 8)
    local attr = attrs[tile]
    if not attr then
      attr = TileAttrs.forTile(want.tileset, tile)
      attrs[tile] = attr
    end
    local sheet = TileAttrs.sheetTileId(tile, attr)
    if sheet ~= tile or attr.xFlip or attr.yFlip then
      local px = (sheet % perRow) * 8 + (attr.xFlip and 7 - x % 8 or x % 8)
      local py = math.floor(sheet / perRow) * 8 + (attr.yFlip and 7 - y % 8 or y % 8)
      r, _, _, a = source:getPixel(px, py)
    end
    return math.floor((1 - r) * 3 + 0.5) / 3, (attr.palette - 1) / 7, 0, a
  end)
  return out
end

local function bake(want)
  local full = type(V) == "table" and V.full
  local out
  if full and full.store then
    out = full.image("terrain", want.key, function() return paint(want) end)
  else
    out = paint(want)
  end
  if not out then return nil end
  local image = love.graphics.newImage(out)
  image:setFilter("nearest", "nearest")
  return image, out
end

local function store(want, image, pixels)
  tick = tick + 1
  local entry = { key = want.key, image = image or false, pixels = pixels, used = tick }
  cache[want.key] = entry
  order[#order + 1] = entry
  evict()
  return entry
end

local function usable()
  return okGbc and okPal and GbcPalette and Palettes and love and love.image
    and love.graphics and love.graphics.newImage
end

local function wantFor(world, map, rawAtlas)
  if not (world and map and map.def and map.tileset and rawAtlas and usable()) then
    return nil
  end
  return wantOf(world, map, rawAtlas)
end

GoldAtlas.want, GoldAtlas.bake = wantFor, bake

function GoldAtlas.request(world, map, rawAtlas, daytime)
  local want = wantFor(world, map, rawAtlas, daytime)
  if not want or cache[want.key] or queued[want.key] then return end
  queued[want.key] = want
  queue[#queue + 1] = want
end

function GoldAtlas.bakeNow(world, map, rawAtlas, daytime)
  local want = wantFor(world, map, rawAtlas, daytime)
  if not want or cache[want.key] then return end
  local ok, image, pixels = pcall(bake, want)
  store(want, ok and image or nil, ok and pixels or nil)
  queued[want.key] = nil
end

function GoldAtlas.pump(limit)
  local done = 0
  while queue[1] and done < (limit or 1) do
    local want = table.remove(queue, 1)
    queued[want.key] = nil
    if not cache[want.key] and want.serial == GoldAtlas.serial then
      local ok, image, pixels = pcall(bake, want)
      store(want, ok and image or nil, ok and pixels or nil)
      done = done + 1
    end
  end
  return done
end

function GoldAtlas.pending()
  return #queue
end

function GoldAtlas.peek(world, map, rawAtlas, daytime)
  local want = wantFor(world, map, rawAtlas, daytime)
  if not want then return rawAtlas, false, nil, true end
  local entry = cache[want.key]
  if not entry and type(V) == "table" and V.full and V.full.ready then
    local data = V.full.readImage("terrain", want.key)
    if data then
      local image = love.graphics.newImage(data)
      image:setFilter("nearest", "nearest")
      entry = store(want, image, data)
    end
  end
  if not entry then return nil end
  tick = tick + 1
  entry.used = tick
  if not entry.image then return rawAtlas, false, nil, true end
  return entry.image, true, entry.pixels, true
end

function GoldAtlas.forMap(world, map, rawAtlas, daytime)
  local image, colored, pixels = GoldAtlas.peek(world, map, rawAtlas, daytime)
  if image then return image, colored, pixels end
  GoldAtlas.bakeNow(world, map, rawAtlas, daytime)
  image, colored, pixels = GoldAtlas.peek(world, map, rawAtlas, daytime)
  if image then return image, colored, pixels end
  return rawAtlas, false, nil
end

function GoldAtlas.size()
  return #order
end

function GoldAtlas.invalidate()
  cache, order, sources, sourceOrder, queue, queued = {}, {}, {}, {}, {}, {}
  GoldAtlas.serial = GoldAtlas.serial + 1
end

if Assets.register then Assets.register(GoldAtlas.invalidate) end

return GoldAtlas
