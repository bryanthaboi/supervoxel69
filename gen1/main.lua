local V = ...

local RuntimeHooks = V.require("RuntimeHooks")
local WorldFeature = V.require("WorldFeature")
local ChunkMesher = V.require("ChunkMesher")
local VoidFillDebounce = V.require("VoidFillDebounce")
local Playfield = require("src.render.Playfield")

local okPika, PikachuFollower = pcall(require, "src.world.PikachuFollower")
local underPlayer = okPika and type(PikachuFollower) == "table" and PikachuFollower.underPlayer or nil

local Source = { generation = 1 }

local view = { owner = nil, proxy = nil, entities = {} }

function Source.state(ctx)
  local ow = ctx.state
  if not (ow and ow.map and ow.camera) then return nil end
  if view.owner ~= ow then
    view.owner = ow
    view.proxy = setmetatable({}, { __index = ow })
  end
  local list, out, n = ow.entities or {}, view.entities, 0
  for i = 1, #list do
    local e = list[i]
    if not (underPlayer and e.pikachuFollower and underPlayer(ow, e)) then
      n = n + 1
      out[n] = e
    end
  end
  for i = #out, n + 1, -1 do out[i] = nil end
  view.proxy.entities = out
  view.proxy.drawHealer = ow.healAnim and V.require("HealMachine").prepare(ctx) or nil
  return view.proxy
end

function Source.pixelRatio()
  return Playfield.ratio()
end

function Source.present(canvas)
  return canvas
end

function Source.drawFx(ctx, project, scale)
  if view.proxy.drawHealer then project = V.require("HealMachine").projectOther(project) end
  project = V.require("ActorCards").fxProject(project, view.proxy)
  ctx.drawFx(project, scale)
end

local loadingUi = {}
local loadingBase, loadingMode, loadingRamp, loadingShade = nil, nil, nil, nil
local loadingColors = {
  { 255, 255, 255 }, { 170, 170, 170 }, { 85, 85, 85 }, { 0, 0, 0 },
}

local function paletteFX()
  return require("src.render.PaletteFX")
end

local function screenPalette(ow)
  local Game = require("src.core.Game")
  return paletteFX().pal(Game.data, ow:screenPaletteName())
end

function loadingUi.refresh(ctx)
  local ow = ctx and ctx.state
  local ok, colors = false, nil
  if ow and ow.screenPaletteName then ok, colors = pcall(screenPalette, ow) end
  loadingBase = ok and colors or paletteFX().GRAYS
  loadingMode, loadingRamp, loadingShade = nil, nil, false
end

function loadingUi.palette()
  local PaletteFX = paletteFX()
  local base = loadingBase or PaletteFX.GRAYS
  local shade = PaletteFX.shadeMap and PaletteFX.shadeMap() or nil
  if loadingMode ~= PaletteFX.mode or loadingRamp ~= PaletteFX.customRamp
     or loadingShade ~= shade then
    local colors = PaletteFX.effectiveColors(base) or base
    for i = 1, 4 do
      local c, out = colors[i] or PaletteFX.GRAYS[i], loadingColors[i]
      out[1], out[2], out[3] = c[1], c[2], c[3]
    end
    loadingMode, loadingRamp, loadingShade = PaletteFX.mode, PaletteFX.customRamp, shade
  end
  return loadingColors
end

local function shaded(body, a, b, c, d)
  local G = love.graphics
  local PaletteFX = paletteFX()
  local sh = PaletteFX.shader()
  local previous = G.getShader()
  if sh then
    PaletteFX.sendColors(sh, loadingBase or PaletteFX.GRAYS)
    G.setShader(sh)
  end
  G.setColor(1, 1, 1, 1)
  local ok, err = pcall(body, a, b, c, d)
  G.setShader(previous)
  if not ok then error(err, 0) end
end

local function drawBox(tx, ty, tw, th)
  require("src.render.Font").drawBox(tx, ty, tw, th)
end

local function drawText(text, x, y)
  require("src.render.Font").draw(text, x, y)
end

local function drawInked(text, x, y)
  local G = love.graphics
  local ink = loadingUi.palette()[4]
  local previous = G.getShader()
  G.setShader()
  G.setColor(ink[1] / 255, ink[2] / 255, ink[3] / 255, 1)
  local ok, err = pcall(drawText, text, x, y)
  G.setShader(previous)
  G.setColor(1, 1, 1, 1)
  if not ok then error(err, 0) end
end

local function drawImage(image, x, y)
  love.graphics.draw(image, x, y)
end

function loadingUi.box(tx, ty, tw, th) shaded(drawBox, tx, ty, tw, th) end
function loadingUi.print(text, x, y)
  if require("src.render.Font").ttfActive() then return drawInked(text, x, y) end
  shaded(drawText, text, x, y)
end
function loadingUi.glyph(image, x, y) shaded(drawImage, image, x, y) end
function loadingUi.width(text) return (require("src.render.Font").width(text)) end

Source.loadingUi = loadingUi

function Source.covered(game)
  local top = game and game.stack and game.stack:top()
  return top ~= nil and top ~= game.overworld
end

function Source.pipelineGate(game)
  return game.stack and game.stack:top(), game.overworld
end

function Source.zoomRow()
  local Zoom = require("src.render.Zoom")
  return {
    id = "supervoxel69:zoom", label = "ZOOM",
    value = function(g)
      local opts = g and g.save and g.save.options
      return Zoom.offsetLabel(opts and opts.zoom)
    end,
    step = function(g, dir)
      local opts = g and g.save and g.save.options
      if not opts then return false end
      Zoom.nudgeOptions(opts, dir, g.renderer and g.renderer:fitScale() or nil)
      return true
    end,
  }
end

local function voidFillMode()
  return require("src.render.TileRenderer").voidFill
end

function Source.install(ctx)
  local mod = ctx.mod
  WorldFeature.installLoadingGuard(require("src.world.OverworldController"),
    "update", "superVoxelLoadingHook")
  WorldFeature.installMapHooks({ mod = mod })
  RuntimeHooks.wrapOnce(RuntimeHooks.gameClass(), "applyOptions",
    "superVoxelApplyOptionsHook", function(applyOptions)
      return function(self, opts)
        applyOptions(self, opts)
        VoidFillDebounce.reseed(voidFillMode())
      end
    end)
end

function Source.update(dt)
  if VoidFillDebounce.tick(voidFillMode()) == "invalidate" then
    ChunkMesher.invalidate()
  end
end

return Source
