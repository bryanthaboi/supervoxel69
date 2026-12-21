local V = ...

local RuntimeHooks = V.require("RuntimeHooks")
local WorldFeature = V.require("WorldFeature")
local GoldAtlas = V.require("GoldAtlas")

local Playfield = require("src.render.Playfield")
local okGbc, GbcPalette = pcall(require, "src.render.GbcPalette")

local Source = { generation = 2, scalesInPresent = true }

local MapClass

local function mapClass(world)
  if MapClass then return MapClass end
  local owner = world and world.map and getmetatable(world.map)
  if type(owner) == "table" and type(owner.new) == "function" then
    MapClass = owner
  else
    local ok, Map = pcall(require, "src.world.gen2.Map")
    if ok and type(Map) == "table" and type(Map.new) == "function" then MapClass = Map end
  end
  return MapClass
end

local function colourMode()
  return okGbc and GbcPalette and GbcPalette.mode or nil
end

local function rawAtlasOf(world, map)
  if not (map and map.def and type(world.atlasFor) == "function") then return nil end
  local ok, atlas, tileset = pcall(world.atlasFor, world, map.def)
  if not (ok and atlas) then return nil end
  map.tileset = tileset or map.tileset
  return atlas
end

local function attachAtlas(world, map, daytime)
  local atlas = rawAtlasOf(world, map)
  if not atlas then return false end
  local colored, isColored, pixels = GoldAtlas.peek(world, map, atlas, daytime)
  if not colored then
    GoldAtlas.request(world, map, atlas, daytime)
    return map.renderer ~= nil and map.renderer.image ~= nil, true
  end
  map.renderer = map.renderer or {}
  local renderer = map.renderer
  renderer.image = colored
  renderer.gbcAtlas = isColored
  renderer.data = world.game and world.game.data or renderer.data
  if pixels and pixels.getPixel then
    renderer.atlasData = pixels
  elseif not renderer.atlasData then
    local okPix, data = pcall(require("src.render.Assets").imageData, map.tileset.image)
    if okPix and data and data.getPixel then renderer.atlasData = data end
  end
  map.superVoxelDaytime, map.superVoxelMode = daytime, colourMode()
  map.superVoxelRamp = okGbc and GbcPalette.customRamp
  map.superVoxelSerial = GoldAtlas.serial
  return true
end

local function atlasCurrent(world, map, daytime)
  return map.renderer and map.superVoxelDaytime == daytime
     and map.superVoxelMode == colourMode()
     and map.superVoxelRamp == (okGbc and GbcPalette.customRamp)
     and map.superVoxelSerial == GoldAtlas.serial
end

local function ensureAtlas(world, map, hour)
  local daytime = GoldAtlas.daytimeFor(world, map, hour)
  if atlasCurrent(world, map, daytime) then return true end
  return attachAtlas(world, map, daytime)
end

local function prepareAtlas(world, map, hour, now)
  local daytime = GoldAtlas.daytimeFor(world, map, hour)
  if atlasCurrent(world, map, daytime) then return end
  local atlas = rawAtlasOf(world, map)
  if not atlas then return end
  if now then
    GoldAtlas.bakeNow(world, map, atlas, daytime)
  else
    GoldAtlas.request(world, map, atlas, daytime)
  end
end

local view = {
  world = nil, neighborsRef = nil, ghostsRef = nil,
  player = nil, playerProxy = nil,
  byId = {}, neighbors = {}, ready = {}, ghosts = {}, entities = {}, seen = {},
  state = {},
}

local function poseOf(proxy)
  local p = proxy.superVoxelPlayer
  return p.sprite, p.px, p.py + (p.spriteYOffset or 0), p.facing,
         (p.walkPhase and p:walkPhase()) or 0, p.stepFlip == true, false
end

local function playerFor(player)
  if type(player.pose) == "function" then return player end
  if view.player ~= player then
    view.player = player
    view.playerProxy = setmetatable({ superVoxelPlayer = player, pose = poseOf },
                                    { __index = player })
  end
  return view.playerProxy
end

local function neighborMap(world, rec)
  local def = world.maps and world.maps[rec.id]
  local tileset = def and world.tilesets and world.tilesets[def.tileset]
  if not (def and tileset) then return nil end
  local hit = view.byId[rec.id]
  if hit and hit.def == def then return hit end
  local Map = mapClass(world)
  if not Map then return nil end
  local ok, map = pcall(Map.new, def, tileset)
  if not ok or not map then return nil end
  view.byId[rec.id] = map
  return map
end

local function rebuildNeighbors(world)
  local list = view.neighbors
  for i = #list, 1, -1 do list[i] = nil end
  local live = {}
  for _, rec in ipairs(world.neighbors or {}) do
    local ox, oy = tonumber(rec.ox), tonumber(rec.oy)
    local map = rec.id and ox and oy and not live[rec.id] and neighborMap(world, rec)
    if map then
      live[rec.id] = true
      list[#list + 1] = { id = rec.id, map = map, ox = ox, oy = oy }
    end
  end
  for id in pairs(view.byId) do
    if not live[id] then view.byId[id] = nil end
  end
end

local function rebuildGhosts(world)
  local out = view.ghosts
  for i = #out, 1, -1 do out[i] = nil end
  for _, g in ipairs(world.ghosts or {}) do
    local map = g.map
    for _, nb in ipairs(view.neighbors) do
      if nb.ox == g.ox and nb.oy == g.oy then map = nb.map break end
    end
    out[#out + 1] = { npc = g.npc, map = map, ox = g.ox, oy = g.oy }
  end
end

local function collectEntities(world, player)
  local out, seen, n = view.entities, view.seen, 0
  local function add(e)
    if type(e) == "table" and not seen[e] then
      seen[e] = true
      n = n + 1
      out[n] = e
    end
  end
  seen[world.player] = true
  n = 1
  out[1] = player
  for _, e in ipairs(world.npcs or {}) do add(e) end
  for _, e in ipairs(world.entities or {}) do add(e) end
  for i = #out, n + 1, -1 do out[i] = nil end
  for e in pairs(seen) do seen[e] = nil end
  return out
end

local EMPTY = {}

function Source.state(ctx)
  local world = ctx.state
  if not (world and world.map and world.player and world.camera) then return nil end
  if view.world ~= world then
    view.world, view.neighborsRef, view.ghostsRef = world, nil, nil
    view.byId = {}
  end
  local liveReady, pending = ensureAtlas(world, world.map)
  if not liveReady then return nil, pending end

  local neighborsChanged = view.neighborsRef ~= world.neighbors
  if neighborsChanged then
    view.neighborsRef = world.neighbors
    rebuildNeighbors(world)
  end
  local neighbors = view.neighbors
  if #neighbors > 0 then
    local hour = type(world.hour) == "function" and world:hour() or world.clockHour
    local ready, n = view.ready, 0
    for _, nb in ipairs(neighbors) do
      if ensureAtlas(world, nb.map, hour) then
        n = n + 1
        ready[n] = nb
      end
    end
    for i = #ready, n + 1, -1 do ready[i] = nil end
    if n < #neighbors then neighbors = ready end
  end
  if neighborsChanged or view.ghostsRef ~= world.ghosts then
    view.ghostsRef = world.ghosts
    rebuildGhosts(world)
  end

  local state = view.state
  local player = playerFor(world.player)
  state.voidClock = world
  state.map = world.map
  state.camera = world.camera
  state.player = player
  state.neighbors = neighbors
  if world.peopleHidden then
    state.entities, state.ghosts = EMPTY, EMPTY
  else
    state.entities = collectEntities(world, player)
    state.ghosts = view.ghosts
  end
  local hidden = type(world.flyHides) == "function" and world:flyHides()
  state.flyAnim = hidden and true or nil
  state.drawHealer = world.healAnim and V.require("HealMachine").prepare(ctx) or nil
  return state
end

Source.engineMirrors = false

function Source.pixelRatio()
  return Playfield.ratio()
end

local function mirrors()
  local ok, Renderer = pcall(require, "src.render.Renderer")
  return ok and Renderer and Renderer.mirrorsWorldOverride
     and Renderer.mirrorsWorldOverride() or false
end

local presentCanvas

function Source.present(canvas, ctx, scaled)
  local w, h = tonumber(ctx.width), tonumber(ctx.height)
  if not (w and h and w > 0 and h > 0) then return canvas end
  if scaled or (canvas:getWidth() == w and canvas:getHeight() == h) then
    return canvas
  end
  local G = love.graphics
  local d = Playfield.ratio()
  if not presentCanvas or presentCanvas:getWidth() ~= w
     or presentCanvas:getHeight() ~= h or presentCanvas:getDPIScale() ~= d then
    if presentCanvas then presentCanvas:release() end
    presentCanvas = G.newCanvas(w, h, { dpiscale = d })
  end
  local sx, sy = w / canvas:getWidth(), h / canvas:getHeight()
  V.require("StackGuard").fenced(function()
    G.origin()
    G.setCanvas(presentCanvas)
    G.clear(0, 0, 0, 1)
    G.setBlendMode("replace", "premultiplied")
    G.setColor(1, 1, 1, 1)
    G.draw(canvas, 0, 0, 0, sx, sy)
  end)
  return presentCanvas
end

function Source.drawFx(ctx, project, scale)
  if view.state.drawHealer then project = V.require("HealMachine").projectOther(project) end
  if not mirrors() then return ctx.drawFx(project, scale) end
  local G = love.graphics
  local bound = G.getCanvas()
  local height = bound and bound.getHeight and bound:getHeight()
  if not height then return ctx.drawFx(project, scale) end
  local Guard = V.require("StackGuard")
  local depth = Guard.depth()
  G.push()
  G.translate(0, height)
  G.scale(1, -1)
  local ok, err = pcall(ctx.drawFx, project, scale)
  Guard.leave(depth)
  if not ok then error(err, 0) end
end

local loadingUi = {}
local loadingWorld = nil
local loadingKey = { valid = false }
local loadingColors = {
  { 255, 255, 255 }, { 170, 170, 170 }, { 85, 85, 85 }, { 0, 0, 0 },
}
local slotRankings = setmetatable({}, { __mode = "k" })

-- constants/tileset_constants.asm:57
local TEXT_SLOT = 8

local function slotRanking(map, skip)
  local def = map and map.def
  if not def then return nil end
  local hit = slotRankings[def]
  if hit then return hit end
  local TileAttrs = require("src.world.gen2.TileAttrs")
  local counts, memo = {}, {}
  for slot = 1, 8 do counts[slot] = 0 end
  local tileset = map.tileset
  if tileset and map.tileAt then
    for ty = 0, (map.height or 0) * 4 - 1 do
      for tx = 0, (map.width or 0) * 4 - 1 do
        local raw = map:tileAt(tx, ty)
        if raw then
          local slot = memo[raw]
          if not slot then
            slot = TileAttrs.forTile(tileset, raw).palette or 1
            memo[raw] = slot
          end
          if counts[slot] then counts[slot] = counts[slot] + 1 end
        end
      end
    end
  end
  local order = {}
  for slot = 1, 8 do
    if slot ~= skip then order[#order + 1] = slot end
  end
  table.sort(order, function(a, b)
    if counts[a] ~= counts[b] then return counts[a] > counts[b] end
    return a < b
  end)
  slotRankings[def] = order
  return order
end

local function same(a, b)
  return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

local function distinct(colors)
  if not colors then return false end
  for i = 1, 4 do
    if not colors[i] then return false end
    for j = i + 1, 4 do
      if colors[j] and same(colors[i], colors[j]) then return false end
    end
  end
  return true
end

local function mapPalette(world)
  local Palettes = require("src.world.gen2.Palettes")
  local map = world and world.map
  local set = map and map.def and world.palettes
    and Palettes.bgSet(world.palettes, map.def, world.daytime)
  if not set then return nil end
  local order = slotRanking(map, TEXT_SLOT) or {}
  for _, slot in ipairs(order) do
    if distinct(set[slot]) then return set[slot] end
  end
  return set[order[1] or 1]
end

function loadingUi.refresh(ctx)
  loadingWorld = ctx and ctx.state or loadingWorld
  loadingKey.valid = false
end

function loadingUi.palette()
  local world = loadingWorld
  local def = world and world.map and world.map.def
  local daytime = world and world.daytime
  local G = GbcPalette
  local key = loadingKey
  if not (key.valid and key.def == def and key.daytime == daytime
          and key.mode == G.mode and key.ramp == G.customRamp and key.bgp == G.bgp) then
    local colors = mapPalette(world)
    if okGbc and G then
      colors = G.remap(G.resolve(colors or G.DMG_SHADES), G.bgp)
    end
    colors = colors or loadingColors
    for i = 1, 4 do
      local c, out = colors[i], loadingColors[i]
      if c then out[1], out[2], out[3] = c[1], c[2], c[3] end
    end
    key.def, key.daytime = def, daytime
    key.mode, key.ramp, key.bgp = G and G.mode, G and G.customRamp, G and G.bgp
    key.valid = true
  end
  return loadingColors
end

local function chrome()
  return require("src.ui.gen2.Chrome")
end

function loadingUi.box(tx, ty, tw, th)
  local Chrome = chrome()
  Chrome.paletteBox(tx, ty, tw, th, Chrome.DEFAULT_BOX_PALETTE)
end

function loadingUi.print(text, x, y)
  local Chrome = chrome()
  Chrome.printThrough(text, x / 8, y / 8, Chrome.DEFAULT_BOX_PALETTE)
end

function loadingUi.glyph(image, x, y)
  local G = love.graphics
  local previous = G.getShader()
  G.setColor(1, 1, 1, 1)
  if okGbc and GbcPalette then GbcPalette.use(chrome().DEFAULT_BOX_PALETTE) end
  G.draw(image, x, y)
  G.setShader(previous)
end

function loadingUi.width(text)
  return (require("src.render.Font").width(text))
end

Source.loadingUi = loadingUi

function Source.covered(game)
  return game ~= nil and game.stack ~= nil and game.stack:top() ~= nil
end

function Source.pipelineGate(game)
  if game.pipelineGate then return game:pipelineGate() end
  return game.stack and game.stack:top(), game.world
end

function Source.clockHours()
  local game = RuntimeHooks.liveGame()
  local world = game and game.world
  if not (world and type(world.hour) == "function") then return nil end
  local hour = world:hour()
  if world.clockHour or type(world.minute) ~= "function" then return hour end
  return hour + (world:minute() or 0) / 60
end

function Source.zoomRow()
  local Zoom = require("src.render.Zoom")
  return {
    id = "supervoxel69:zoom", label = "ZOOM",
    value = function(g)
      local opts = g and (g.options or (g.save and g.save.options))
      return Zoom.offsetLabel(opts and opts.zoom)
    end,
    step = function(g, dir)
      local opts = g and (g.options or (g.save and g.save.options))
      if not opts then return false end
      local scale = Zoom.windowFitScale()
      if g.world and g.world.fitScale then scale = g.world:fitScale() end
      Zoom.nudgeOptions(opts, dir, scale)
      return true
    end,
  }
end

function Source.install(ctx)
  local mod = ctx.mod
  WorldFeature.installMapHooks({ mod = mod })
  local ok, World = pcall(require, "src.world.gen2.World")
  if ok and type(World) == "table" then
    WorldFeature.installLoadingGuard(World, "step", "superVoxelLoadingHook", function(world)
      return type(world.busy) == "function" and world:busy() and true or false
    end)
  end
  local okSign, MapNameSign = pcall(require, "src.world.gen2.MapNameSign")
  if okSign and type(MapNameSign) == "table" then
    local VoxelLoading = V.require("VoxelLoading")
    RuntimeHooks.wrapOnce(MapNameSign, "draw", "superVoxelLoadingSign", function(draw)
      return function(...)
        if VoxelLoading.active() then return end
        return draw(...)
      end
    end)
  end
end

local VoidFillDebounce = V.require("VoidFillDebounce")
local BorderFill = require("src.world.gen2.BorderFill")

local function hourOf(world)
  return type(world.hour) == "function" and world:hour() or world.clockHour
end

function Source.update(_, level, game)
  if not (level and level > 0) then return end
  local world = game and game.world
  if not (world and world.map) then return end
  if VoidFillDebounce.tick(BorderFill.voidFill) == "invalidate" then
    V.require("ChunkMesher").invalidate()
  end
  prepareAtlas(world, world.map, nil, true)
  if view.world == world then
    local hour = hourOf(world)
    for _, nb in ipairs(view.neighbors) do prepareAtlas(world, nb.map, hour, false) end
  end
  GoldAtlas.pump(1)
end

return Source
