local V = ...

local Assets = require("src.render.Assets")
local TileRenderer = require("src.render.TileRenderer")
local PaletteFX = require("src.render.PaletteFX")

local TerrainAtlas = {}

TerrainAtlas.MAX_STATIC = 24
TerrainAtlas.MAX_ANIMATED = 12
TerrainAtlas.MAX_FRAMES = 64
TerrainAtlas.MAX_CYCLE = 4096

local cache = {}
local cacheData = {}
local staticUse = {}
local staticCount = 0
local animated = {}
local animatedCount = 0
local attempts = {}
local memo = setmetatable({}, { __mode = "k" })

local stats = { builds = 0, hits = 0, fallbacks = 0,
                evictions = 0, prewarms = 0 }
local useClock = 0

local MAX_ATTEMPTS = 3

local function attemptFailed(key)
  local n = (attempts[key] or 0) + 1
  attempts[key] = n
  if n >= MAX_ATTEMPTS then return false end
  return nil
end

local function trimStatic()
  if staticCount <= TerrainAtlas.MAX_STATIC then return end
  local oldestKey, oldest = nil, math.huge
  for key, t in pairs(staticUse) do
    if t < oldest then oldestKey, oldest = key, t end
  end
  if not oldestKey then return end
  cache[oldestKey], cacheData[oldestKey], staticUse[oldestKey] = nil, nil, nil
  staticCount = staticCount - 1
  stats.evictions = stats.evictions + 1
end

local function persistent()
  return V.full and V.full.store
end

function TerrainAtlas.key(map)
  local tileset = map.tileset
  if tileset.trueColor then return tileset.image end
  local slots = {}
  local w, h = map.renderer.image:getDimensions()
  for t = 0, w * h / 64 - 1 do
    slots[t + 1] = string.char(PaletteFX.worldGroupAt(tileset.id, map.id, t, tileset.tileSources) or 0)
  end
  local aliases = PaletteFX.TILE_ALIASES and PaletteFX.TILE_ALIASES[map.id]
  for _, al in ipairs(aliases or {}) do slots[al.alias + 1] = string.char(al.group) end
  local groups = table.concat(slots)
  return tileset.image .. "#" .. groups .. (aliases and map.id or ""), groups, aliases
end

local function staticAtlas(map)
  local renderer = map.renderer
  local base = renderer and renderer.image
  if not base then return nil end
  if V.generation ~= 1 or map.tileset.trueColor then return base, renderer.atlasData end
  local key, groups, aliases = TerrainAtlas.key(map)
  useClock = useClock + 1
  staticUse[key] = useClock
  if cache[key] then return cache[key], cacheData[key] end
  local function index()
    local out = Assets.imageData(map.tileset.image):clone()
    local perRow = map.tileset.tilesPerRow or 16
    if aliases then
      local src = out:clone()
      for _, al in ipairs(aliases) do
        out:paste(src, al.alias % perRow * 8, math.floor(al.alias / perRow) * 8,
                  al.tile % perRow * 8, math.floor(al.tile / perRow) * 8, 8, 8)
      end
    end
    out:mapPixel(function(x, y, r, _, _, a)
      local tile = math.floor(y / 8) * perRow + math.floor(x / 8)
      return math.floor((1 - r) * 3 + 0.5) / 3, groups:byte(tile + 1) / 7, 0, a
    end)
    return out
  end
  local data = persistent() and V.full.image("terrain", key, index) or index()
  local image = love.graphics.newImage(data)
  image:setFilter("nearest", "nearest")
  cache[key], cacheData[key] = image, data
  staticCount = staticCount + 1
  trimStatic()
  return image, data
end

local function shadeOf(r)
  if r > 0.83 then return 1 end
  if r > 0.5 then return 2 end
  if r > 0.17 then return 3 end
  return 4
end

local DIRS4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function cutMask(frame, fx, fy)
  local dark, reach, stack = {}, {}, {}
  for y = 0, 7 do
    for x = 0, 7 do
      local r, _, _, a = frame:getPixel(fx + x, fy + y)
      if a > 0 and shadeOf(r) >= 3 then dark[y * 8 + x] = true end
    end
  end
  for i = 0, 7 do
    for _, s in ipairs({ i, 56 + i, i * 8, i * 8 + 7 }) do
      if not dark[s] and not reach[s] then
        reach[s] = true
        stack[#stack + 1] = s
      end
    end
  end
  while #stack > 0 do
    local p = table.remove(stack)
    local px, py = p % 8, math.floor(p / 8)
    for _, d in ipairs(DIRS4) do
      local nx, ny = px + d[1], py + d[2]
      if nx >= 0 and nx < 8 and ny >= 0 and ny < 8 then
        local ni = ny * 8 + nx
        if not dark[ni] and not reach[ni] then
          reach[ni] = true
          stack[#stack + 1] = ni
        end
      end
    end
  end
  local mask = {}
  for i = 0, 63 do mask[i] = dark[i] or not reach[i] end
  return mask
end

local function paintTile(out, entry, tile, frame, fx, fy)
  local perRow = entry.perRow
  local dx, dy = (tile % perRow) * 8, math.floor(tile / perRow) * 8
  local slot = entry.indexed and select(2, entry.base:getPixel(dx, dy))
  local mask = entry.cut and entry.cut[tile] and cutMask(frame, fx, fy) or nil
  for y = 0, 7 do
    for x = 0, 7 do
      local r, g, b, a = frame:getPixel(fx + x, fy + y)
      if mask and not mask[y * 8 + x] then
        out:setPixel(dx + x, dy + y, 0, 0, 0, 0)
      else
        if slot then r, g, b = (shadeOf(r) - 1) / 3, slot, 0 end
        out:setPixel(dx + x, dy + y, r, g, b, a)
      end
    end
  end
end

local function shiftTile(out, entry, tile, ox, oy)
  local perRow = entry.perRow
  local dx, dy = (tile % perRow) * 8, math.floor(tile / perRow) * 8
  for y = 0, 7 do
    for x = 0, 7 do
      local r, g, b, a = entry.base:getPixel(dx + x, dy + y)
      out:setPixel(dx + (x + ox) % 8, dy + (y + oy) % 8, r, g, b, a)
    end
  end
end

local function patch(out, entry, spec, step)
  if spec.kind == "hshift" then
    shiftTile(out, entry, spec.tile, spec.offsets[step % #spec.offsets + 1], 0)
  elseif spec.kind == "frames" then
    local path = spec.images[spec.sequence[step % #spec.sequence + 1]]
    if not path then return end
    local ok, frame = pcall(Assets.imageData, path)
    if not ok or not frame then return end
    paintTile(out, entry, spec.tile, frame, 0, 0)
  elseif spec.kind == "strip" then
    local row = spec.rows[step % 8 + 1]
    local ok, frame = pcall(Assets.imageData, spec.sheet)
    if not ok or not frame or not row then return end
    local _, fh = frame:getDimensions()
    local fy = (row - 1) * 8
    if fy + 8 > fh then return end
    paintTile(out, entry, spec.tile, frame, 0, fy)
  elseif spec.kind == "scroll" then
    local timer = step % 8
    local ox = (spec.h or 0) > 0 and (spec.scrollH[timer] % 8) or 0
    local oy = (timer * (spec.v or 0)) % 8
    shiftTile(out, entry, spec.tile, ox, oy)
  end
end

local function stepOf(spec, frame)
  local n = spec.n
  return math.floor((frame + (spec.phase or 0)) / (spec.period or 20)) % n
end

local function gcd(a, b)
  while b ~= 0 do a, b = b, a % b end
  return a
end

-- engine/tilesets/tileset_anims.asm:175
local WATER_ROWS = { 1, 1, 2, 2, 3, 3, 4, 4 }
-- engine/tilesets/tileset_anims.asm:368
local WHIRL_ROWS = { 1, 2, 3, 4, 1, 2, 3, 4 }
-- engine/tilesets/tileset_anims.asm:334
local TOWER_ROWS = { 1, 2, 3, 4, 5, 4, 3, 2 }
-- engine/tilesets/tileset_anims.asm:266
local LAVA2_ROWS = { 1, 1, 2, 2, 3, 3, 4, 4 }
-- engine/tilesets/tileset_anims.asm:238
local LAVA1_ROWS = { 3, 3, 4, 4, 1, 1, 2, 2 }
-- engine/tilesets/tileset_anims.asm:65
local SCROLL_H = { [0] = 0, 1, 2, 3, 2, 1, 0, -1 }

local STRIP_ROWS = {
  AnimateWhirlpoolTile = WHIRL_ROWS,
  AnimateTowerPillarTile = TOWER_ROWS,
  AnimateLavaBubbleTile1 = LAVA1_ROWS,
  AnimateLavaBubbleTile2 = LAVA2_ROWS,
}

local function gen2Specs(map, tileset)
  local anim = tileset.anim
  if not (anim and anim.frames and anim.period and anim.period > 0) then
    return nil
  end
  local data = map.renderer and map.renderer.data
  local defs = data and data.gen2Tilesets
  local period = anim.period
  local out = nil
  local function add(spec)
    spec.period, spec.n, spec.clock = period, 8, true
    out = out or {}
    out[#out + 1] = spec
  end
  for _, frame in ipairs(anim.frames) do
    local func = frame.func
    if func == "AnimateWaterTile" and frame.tile and defs and defs.waterFrames then
      add({ kind = "strip", tile = frame.tile, sheet = defs.waterFrames,
            rows = WATER_ROWS })
    elseif func == "AnimateFlowerTile" and defs and defs.flowerFrames
        and defs.flowerCgbFrames then
      -- engine/tilesets/tileset_anims.asm:204
      local a, b = defs.flowerCgbFrames[1], defs.flowerCgbFrames[2]
      add({ kind = "strip", tile = 0x03, sheet = defs.flowerFrames,
            rows = { a, a, b, b, a, a, b, b } })
    elseif STRIP_ROWS[func] and frame.tile and frame.sheet then
      add({ kind = "strip", tile = frame.tile, sheet = frame.sheet,
            rows = STRIP_ROWS[func] })
    elseif func == "WriteTileFromAnimBuffer" and frame.scroll and frame.tile then
      add({ kind = "scroll", tile = frame.tile, h = frame.scroll.h,
            v = frame.scroll.v, scrollH = SCROLL_H })
    end
  end
  return out
end

local function specsFor(map)
  local tileset = map.tileset
  if tileset.anim then return gen2Specs(map, tileset) end
  local declared = tileset.animatedTiles
  if not declared and TileRenderer.defaultAnimatedTiles then
    declared = TileRenderer.defaultAnimatedTiles(tileset)
  end
  local out = nil
  for _, spec in ipairs(declared or {}) do
    local usable = spec.tile
      and ((spec.kind == "hshift" and spec.offsets and #spec.offsets > 0)
           or (spec.kind == "frames" and spec.images and spec.sequence
               and #spec.sequence > 0))
    if usable then
      out = out or {}
      out[#out + 1] = {
        kind = spec.kind, tile = spec.tile, offsets = spec.offsets,
        images = spec.images, sequence = spec.sequence,
        period = spec.period or 20, phase = spec.phase or 0,
        n = spec.kind == "hshift" and #spec.offsets or #spec.sequence,
      }
    end
  end
  return out
end

local function rendererPixels(map)
  return map.renderer.atlasData or Assets.imageData(map.tileset.image)
end

local clockOverride = nil

local function animFrame()
  if love.timer and love.timer.getTime then
    return math.floor(love.timer.getTime() * 60)
  end
  return 0
end

TerrainAtlas._animFrame = animFrame

function TerrainAtlas.setClock(frame)
  clockOverride = frame
end

local function stateKey(entry, frame)
  local key, mul = 0, 1
  for _, spec in ipairs(entry.specs) do
    key = key + stepOf(spec, frame) * mul
    mul = mul * spec.n
  end
  return key
end

local function releaseFrames(entry)
  local seen = {}
  for _, image in pairs(entry.frames or {}) do
    if image and not seen[image] and image.release then
      seen[image] = true
      pcall(image.release, image)
    end
  end
  entry.frames = {}
end

local function buildFrames(entry)
  local cycle = 1
  for _, spec in ipairs(entry.specs) do
    local len = (spec.period or 20) * spec.n
    cycle = cycle / gcd(cycle, len) * len
    if cycle > TerrainAtlas.MAX_CYCLE then return false end
  end
  local representative, count = {}, 0
  for frame = 0, cycle - 1 do
    local key = stateKey(entry, frame)
    if representative[key] == nil then
      representative[key] = frame
      count = count + 1
      if count > TerrainAtlas.MAX_FRAMES then return false end
    end
  end
  local ok = pcall(function()
    for key, frame in pairs(representative) do
      local function paint()
        local data = entry.base:clone()
        for _, spec in ipairs(entry.specs) do
          patch(data, entry, spec, stepOf(spec, frame))
        end
        return data
      end
      local data = entry.disk and V.full.image("frame", entry.disk .. "/" .. key, paint) or paint()
      local image = love.graphics.newImage(data)
      image:setFilter("nearest", "nearest")
      entry.frames[key] = image
    end
  end)
  if not ok then
    releaseFrames(entry)
    if V.full and V.full.store then error("animation atlas failed") end
    return nil
  end
  return count > 0
end

local function newEntry(map, baked)
  local tileset = map.tileset
  local specs = specsFor(map)
  if not specs then return false end
  if not (love.image and love.image.newImageData
          and love.graphics and love.graphics.newImage) then
    return false
  end
  local src = baked or rendererPixels(map)
  if not src then return nil end

  local ok, entry = pcall(function()
    local e = { base = src, specs = specs, frames = {},
                perRow = tileset.tilesPerRow or 16 }
    e.indexed = not tileset.trueColor
    for _, spec in ipairs(specs) do
      if spec.kind == "frames" or spec.kind == "strip" then
        local okCut, isFlower = pcall(function()
          local sh = V.require("TileShape").forMap(map)[spec.tile]
          return sh ~= nil and sh.class == "flower"
        end)
        if okCut and isFlower then
          e.cut = e.cut or {}
          e.cut[spec.tile] = true
        end
      end
    end
    if persistent() then
      e.disk = V.require("CacheIdentity").md5(src:getString()
        .. V.require("GeometrySnapshot").canonical({ e.specs, e.cut, e.indexed }))
    end
    local built = buildFrames(e)
    if built ~= true then return built end
    return e
  end)
  if not ok then
    if V.full and V.full.store then error(entry) end
    return nil
  end
  return entry
end

local function dropEntry(key)
  local entry = animated[key]
  if entry ~= nil then animatedCount = animatedCount - 1 end
  animated[key] = nil
  stats.evictions = stats.evictions + 1
end

local function trimAnimated()
  while animatedCount > TerrainAtlas.MAX_ANIMATED do
    local oldestKey, oldest = nil, math.huge
    for key, entry in pairs(animated) do
      local t = entry and entry.used or -1
      if t < oldest then oldestKey, oldest = key, t end
    end
    if not oldestKey then return end
    dropEntry(oldestKey)
  end
end

local function animEntry(map, key, baked)
  local entry = animated[key]
  if entry == false then return nil end
  if entry == nil then
    local disk = V.full and V.full.store
    local writes = disk and disk.writes
    entry = newEntry(map, baked)
    if not disk or writes ~= disk.writes then stats.builds = stats.builds + 1 end
    if entry then
      animated[key] = entry
      animatedCount = animatedCount + 1
      trimAnimated()
    else
      if entry ~= false then
        stats.fallbacks = stats.fallbacks + 1
        entry = attemptFailed(key)
      end
      if entry == false then
        animated[key] = false
        animatedCount = animatedCount + 1
      end
      return nil
    end
  else
    stats.hits = stats.hits + 1
  end
  return entry
end

local function currentImage(m)
  local entry = m.entry
  if not entry then return m.image end
  useClock = useClock + 1
  entry.used = useClock
  local frame = animFrame()
  if entry.specs[1] and entry.specs[1].clock then
    frame = clockOverride and clockOverride * entry.specs[1].period or frame
  end
  local img = entry.frames[stateKey(entry, frame)]
  return img or m.image
end

local function resolve(map)
  local m = memo[map]
  local renderer = map.renderer
  local base = renderer and renderer.image
  if m and m.base == base and m.tilesetImage == map.tileset.image
      and not (m.entry and animated[m.key] ~= m.entry) then
    return m
  end
  local image, data = staticAtlas(map)
  if not image then return nil end
  m = { base = base, tilesetImage = map.tileset.image, image = image, data = data }
  m.entry = animEntry(map, image, data)
  m.key = image
  memo[map] = m
  return m
end

function TerrainAtlas.forMap(map)
  local m = resolve(map)
  if not m then return nil end
  return currentImage(m)
end

function TerrainAtlas.prewarm(map)
  if not map then return nil end
  stats.prewarms = stats.prewarms + 1
  return TerrainAtlas.forMap(map)
end

local function dimensions(self)
  return self.image:getDimensions()
end

function TerrainAtlas.bind(info, map, colors, bundle)
  local image = TerrainAtlas.forMap(map)
  if not image or map.tileset.trueColor then
    info.binding = nil
    return image
  end
  local set = bundle and (bundle.bg or bundle.world)
  assert(set or colors, "missing tile palette " .. map.id)
  local binding = info.binding
  if not binding then
    binding = { getDimensions = dimensions, pixels = love.image.newImageData(4, 8) }
    info.binding = binding
  end
  binding.image = image
  if binding.lookup and not info.dirty then return binding end
  info.dirty = false
  local pixels = binding.pixels
  for slot = 1, 8 do
    local row = set and set[slot] or colors
    for i = 1, 4 do
      local c = row[i]
      pixels:setPixel(i - 1, slot - 1, c[1] / 255, c[2] / 255, c[3] / 255, 1)
    end
  end
  if not binding.lookup then
    binding.lookup = love.graphics.newImage(pixels)
    binding.lookup:setFilter("nearest", "nearest")
  else
    binding.lookup:replacePixels(pixels)
  end
  local gbc = V.generation == 2 and require("src.render.GbcPalette")
  binding.water = gbc and gbc.mode == "gbc" and not gbc.customRamp
  info.border = nil
  return binding
end

local function averageBorder(map, data, lookup)
  if not (data and data.getPixel and map.tileAt) then return nil end
  local perRow = map.tileset.tilesPerRow or 16
  local w, h = data:getDimensions()
  local sr, sg, sb, n = 0, 0, 0, 0
  for ty = -4, -1 do
    for tx = -4, -1 do
      local ok, tile = pcall(map.tileAt, map, tx, ty)
      tile = ok and tonumber(tile)
      if tile then
        local px, py = (tile % perRow) * 8, math.floor(tile / perRow) * 8
        if px + 8 <= w and py + 8 <= h then
          for y = 0, 7, 2 do
            for x = 0, 7, 2 do
              local r, g, b, a = data:getPixel(px + x, py + y)
              if lookup then
                r, g, b = lookup:getPixel(math.floor(r * 3 + 0.5), math.floor(g * 7 + 0.5))
              end
              if a > 0.5 then
                sr, sg, sb, n = sr + r, sg + g, sb + b, n + 1
              end
            end
          end
        end
      end
    end
  end
  if n == 0 then return nil end
  return { sr / n, sg / n, sb / n }
end

function TerrainAtlas.borderColor(map, binding)
  local m = resolve(map)
  if not m then return nil end
  local c = averageBorder(map, m.data or rendererPixels(map), binding and binding.pixels)
  if c then return c[1], c[2], c[3] end
end

function TerrainAtlas.metrics()
  return { builds = stats.builds, hits = stats.hits,
           fallbacks = stats.fallbacks, evictions = stats.evictions,
           prewarms = stats.prewarms }
end

local sprites = setmetatable({}, { __mode = "k" })

function TerrainAtlas.forSprite(sprite, colors, fade)
  local def = sprite.def
  if def.gbaArt or def.trueColor or not sprite.image then return sprite:resolveImage() end
  local row
  if sprite.objColors then
    row = sprite:gen2Obp()
    local gbc = require("src.render.GbcPalette")
    row = gbc.remap(row, gbc.bgp)
  elseif PaletteFX.usesGbcPack() then
    row = PaletteFX.spriteObp(def, sprite.seed)
    if row and fade then row = PaletteFX.permute(row, fade) end
  elseif PaletteFX.usesSpriteObp() then
    row = PaletteFX.ogObjWorld()
  elseif colors then
    local shades = PaletteFX.dmgObj()
    row = {}
    for i = 1, 4 do row[i] = colors[shadeOf(shades[i][1] / 255)] end
  end
  if not row then return sprite:resolveImage() end
  local binding = sprites[sprite]
  if not binding then
    binding = { sprite = true, pixels = love.image.newImageData(4, 1) }
    sprites[sprite] = binding
  end
  binding.image = sprite.image
  local changed = false
  for i = 1, 4 do
    local c = row[i]
    local rgb = c[1] * 65536 + c[2] * 256 + c[3]
    if binding[i] ~= rgb then
      binding[i], changed = rgb, true
      binding.pixels:setPixel(i - 1, 0, c[1] / 255, c[2] / 255, c[3] / 255, 1)
    end
  end
  if not binding.lookup then
    binding.lookup = love.graphics.newImage(binding.pixels)
    binding.lookup:setFilter("nearest", "nearest")
  elseif changed then
    binding.lookup:replacePixels(binding.pixels)
  end
  return binding
end

function TerrainAtlas.invalidate()
  sprites = setmetatable({}, { __mode = "k" })
  for _, img in pairs(cache) do
    if img and img.release then pcall(img.release, img) end
  end
  cache = {}
  cacheData = {}
  staticUse = {}
  staticCount = 0
  attempts = {}
  for _, entry in pairs(animated) do
    if entry then releaseFrames(entry) end
  end
  animated = {}
  animatedCount = 0
  memo = setmetatable({}, { __mode = "k" })
end

Assets.register(TerrainAtlas.invalidate)

return TerrainAtlas
