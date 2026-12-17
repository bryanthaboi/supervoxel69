local V = ...

local RuntimeHooks = V.require("RuntimeHooks")
local ChunkMesher = V.require("ChunkMesher")
local Scene = V.gen3("Scene")
local Snapshot = V.gen3("Snapshot")

local Source = { generation = 3, scalesInPresent = true }

local mods = {}

local function loaded(name)
  local m = mods[name]
  if m then return m end
  local ok, r = pcall(require, name)
  if not (ok and r) then return nil end
  mods[name] = r
  return r
end

local function runtime()
  return loaded("src.core.game3.runtime")
end

local state = { camera = { x = 0, y = 0 } }
local NO_CAM = {}

function Source.state(ctx)
  local game = ctx.game or RuntimeHooks.liveGame()
  if not (game and game.data and game.data.maps) then return nil end
  local Map = loaded("src.core.game3.map") or require("src.core.game3.map")
  local rootId = Map.current
  local def = rootId and game.data.maps[rootId]
  if not (def and def.midLayout) then return nil end
  local R = math.max(4, ChunkMesher.borderRadius())
  local bundle, pending = Scene.bundle(game, rootId, def, R)
  if not bundle then return nil, pending end
  local cam = ctx.cam or NO_CAM
  state.game, state.ctx, state.def, state.rootId = game, ctx, def, rootId
  state.bundle = bundle
  bundle.game = game
  state.camX, state.camY = cam.x or 0, cam.y or 0
  state.camera.x, state.camera.y = state.camX, state.camY
  return state
end

Source.scene = {
  prefetch = function(s) return Scene.prefetch(s) end,
  render = function(s, w, h, vw, vh)
    local out = Scene.render(s, w, h, vw, vh)
    Source.scene.lastNil = Scene.lastNil
    return out
  end,
}

function Source.pixelRatio()
  return 1
end

local function mirrors()
  local Renderer = loaded("src.render.Renderer")
  return Renderer and Renderer.mirrorsWorldOverride
     and Renderer.mirrorsWorldOverride() or false
end

local presentCanvas

local function flashOn()
  local FieldView = loaded("src.core.game3.field_view")
  return FieldView and FieldView.flashRadius and FieldView.flashSpansFor and FieldView.flashRadius()
    and FieldView or nil
end

local function drawFlash(FieldView, w, h)
  local radius = FieldView.flashRadius()
  if not radius then return end
  local spans = FieldView.flashSpansFor(radius, w, h, math.floor(w / 2), math.floor(h / 2))
  love.graphics.setColor(0, 0, 0, 1)
  for i = 1, #spans do
    local s = spans[i]
    if s.left > 0 then love.graphics.rectangle("fill", 0, s.y, s.left, s.height) end
    if s.right < w then love.graphics.rectangle("fill", s.right, s.y, w - s.right, s.height) end
  end
  love.graphics.setColor(1, 1, 1, 1)
end

local function overlaySystems()
  local live = package.loaded
  local Itemfinder = live["src.core.game3.itemfinder"]
  if Itemfinder and Itemfinder.sprites and #Itemfinder.sprites() > 0 then return true end
  local Mirage = live["src.core.game3.mirage_tower"]
  if Mirage and Mirage._crumbles then return true end
  local Scene3 = live["src.core.game3.special_scene_rse"]
  if Scene3 and Scene3._orb then return true end
  local Orb = live["src.core.game3.rse.orb_effect_rs"]
  return Orb ~= nil and Orb._state ~= nil and Orb._state.visible == true
end

local function overlayOn()
  local FE = loaded("src.core.game3.field_effects")
  if not (FE and FE.drawOverlay) then return nil end
  local Heal = loaded("src.core.game3.pokecenter_heal")
  local healing = Heal and Heal.isActive and Heal.isActive()
  local ShowMon = loaded("src.core.game3.field_move_show_mon")
  local showing = ShowMon and ShowMon.isActive and ShowMon.isActive()
  local anims = type(FE._anims) == "table" and #FE._anims > 0
  return (healing or showing or anims or overlaySystems()) and FE or nil
end

local function flyOn()
  local FE = loaded("src.core.game3.field_effects")
  return FE and FE.flyActive and FE.drawFlyBird and FE.flyActive() and FE or nil
end

local riderOpts = {}

local function drawRider(game, cam)
  local P = loaded("src.core.game3.player")
  local Ow = loaded("src.core.game3.ow_sprites")
  if not (P and P.flyRide and Ow and Ow.draw and Ow.playerGraphicsId) then return end
  if P.isVisible and not P.isVisible() then return end
  Ow.draw(Ow.playerGraphicsId(game), (P.px or 0) + (P.spriteXOffset or 0), (P.py or 0) + (P.spriteYOffset or 0),
    cam.x or 0, cam.y or 0, P.facing or "down", 0, false, riderOpts)
end

local function weatherOn()
  local W = loaded("src.core.game3.field_weather")
  if not (W and W.draw and W.getWeather) then return nil end
  local ok, id = pcall(W.getWeather)
  id = ok and tonumber(id) or 0
  return id ~= 0 and id ~= 2 and W or nil
end

function Source.present(canvas, ctx, scaled)
  local w, h = tonumber(ctx.width), tonumber(ctx.height)
  if not (w and h and w > 0 and h > 0) then return canvas end
  local mirror = mirrors()
  local flash = flashOn()
  local weather = not ctx.transition and weatherOn() or nil
  local overlay = overlayOn()
  local fly = flyOn()
  if not flash and not weather and not overlay and not fly
     and (scaled or (canvas:getWidth() == w and canvas:getHeight() == h)) then
    return canvas
  end
  local G = love.graphics
  if not presentCanvas or presentCanvas:getWidth() ~= w or presentCanvas:getHeight() ~= h then
    if presentCanvas then presentCanvas:release() end
    presentCanvas = G.newCanvas(w, h, { dpiscale = 1 })
  end
  local sx, sy = w / canvas:getWidth(), h / canvas:getHeight()
  local previous = G.getCanvas()
  G.push("all")
  G.origin()
  G.setCanvas(presentCanvas)
  G.clear(0, 0, 0, 1)
  G.setShader()
  G.setBlendMode("replace", "premultiplied")
  G.setColor(1, 1, 1, 1)
  G.draw(canvas, 0, 0, 0, sx, sy)
  G.setBlendMode("alpha")
  if (flash or weather or overlay or fly) and ctx.vw and ctx.vh then
    if mirror then
      G.translate(0, h)
      G.scale(w / ctx.vw, -h / ctx.vh)
    else
      G.scale(w / ctx.vw, h / ctx.vh)
    end
    local cam = ctx.cam or {}
    local guarded = V.require("StackGuard").call
    if fly then
      guarded(drawRider, ctx.game or RuntimeHooks.liveGame(), cam)
      guarded(fly.drawFlyBird, cam.x or 0, cam.y or 0)
    end
    if overlay then
      local Display = loaded("src.core.game3.display")
      G.push()
      G.translate(Display and math.floor((ctx.vw - Display.W) / 2) or 0,
        Display and math.floor((ctx.vh - Display.H) / 2) or 0)
      guarded(overlay.drawOverlay, cam.x or 0, cam.y or 0)
      G.pop()
    end
    if weather then guarded(weather.draw, cam.x or 0, cam.y or 0, ctx.vw, ctx.vh) end
    if flash then guarded(drawFlash, flash, ctx.vw, ctx.vh) end
  end
  G.setCanvas(previous)
  G.pop()
  return presentCanvas
end

function Source.drawFx() end

local loadingUi = {
  unitW = 240, unitH = 160, boxTW = 30, boxTH = 6, boxTop = 112,
  textX = 16, textY = 8, lineH = 16,
}
local GRAYS = { { 255, 255, 255 }, { 170, 170, 170 }, { 85, 85, 85 }, { 0, 0, 0 } }
local loadingPalette = GRAYS

function loadingUi.refresh()
  local b = Scene.current()
  loadingPalette = (b and b.palette) or GRAYS
end

function loadingUi.palette()
  return loadingPalette
end

function loadingUi.box()
  local Chrome = require("src.ui.game3.chrome")
  local Guard = V.require("StackGuard")
  local depth = Guard.depth()
  love.graphics.push()
  love.graphics.translate(0, -loadingUi.boxTop)
  local ok, err = pcall(Chrome.dialogueFrame)
  Guard.leave(depth)
  if not ok then error(err, 0) end
end

function loadingUi.print(text, x, y)
  require("src.ui.game3.window").printPx(text, x, y)
end

function loadingUi.glyph(image, x, y)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(image, x, y + 3)
end

function loadingUi.width(text)
  local FrlgFont = require("src.ui.game3.frlg_font")
  local w = FrlgFont.measure(text)
  return tonumber(w) or (#text * 6)
end

Source.loadingUi = loadingUi

function Source.covered(game)
  local Runtime = runtime()
  if Runtime and Runtime.uiBusy and Runtime.uiBusy() then return true end
  return game == nil
end

function Source.pipelineGate(game)
  if game and game.pipelineGate then return game:pipelineGate() end
  return nil, nil
end

local clockCache, clockAt = nil, -math.huge

function Source.clockHours()
  local GameVersion = loaded("src.core.GameVersion") or require("src.core.GameVersion")
  local v = GameVersion.get()
  if v == "firered" or v == "leafgreen" then return 12 end
  local now = love.timer.getTime()
  if clockCache and now - clockAt < 1 then return clockCache end
  local Runtime = runtime()
  local session = Runtime and Runtime.getSession and Runtime.getSession()
  local Rtc = loaded("src.core.game3.rtc")
  if not (Rtc and session) then return nil end
  -- src/rtc.c:290
  local okT, t = pcall(Rtc.calcLocalTime, session)
  if not (okT and type(t) == "table") then return nil end
  clockCache, clockAt = (t.hours or 0) + (t.minutes or 0) / 60, now
  return clockCache
end

function Source.zoomRow() return nil end

function Source.install() end

function Source.update() end

Source.Snapshot = Snapshot

return Source
