local V = ...

local Voxel3D = V.require("Voxel3D")
local VoxelState = V.require("VoxelState")
local VoxelScene = V.require("VoxelScene")
local ChunkMesher = V.require("ChunkMesher")
local VoxelLoading = V.require("VoxelLoading")
local RuntimeHooks = V.require("RuntimeHooks")
local AntiAlias = V.require("AntiAlias")

local WorldFeature = {}

local pendingRefresh = {}

local engineScales = nil
function WorldFeature.engineScalesOverride()
  if engineScales == nil then
    local ok, Renderer = pcall(require, "src.render.Renderer")
    engineScales = ok and type(Renderer) == "table"
      and Renderer.SCALES_WORLD_OVERRIDE == true or false
  end
  return engineScales
end

function WorldFeature.queueBlockRefresh(mapId)
  if not mapId then return end
  pendingRefresh[mapId] = true
end

function WorldFeature.flushBlockRefresh()
  if not next(pendingRefresh) then return end
  local batch = pendingRefresh
  pendingRefresh = {}
  for mapId in pairs(batch) do
    ChunkMesher.refresh(mapId)
  end
end

function WorldFeature.installLoadingGuard(owner, method, marker, passThrough)
  return RuntimeHooks.wrapOnce(owner, method, marker, function(inner)
    return function(self, ...)
      if VoxelState.blocking() and not (passThrough and passThrough(self)) then return end
      return inner(self, ...)
    end
  end)
end

function WorldFeature.installMapHooks(ctx)
  local mod = ctx.mod

  mod.events:on("world.block_replaced", function(payload)
    local mapId = payload and (payload.mapId
                  or (payload.map and payload.map.id))
    if mapId then WorldFeature.queueBlockRefresh(mapId) end
  end)

  local Map = RuntimeHooks.worldMapOwner()
  RuntimeHooks.wrapOnce(Map, "setBlock", "superVoxelBlockHook",
    function(setBlock)
      return function(self, bx, by, block)
        local before = self:blockAt(bx, by)
        setBlock(self, bx, by, block)
        if self.id and self:blockAt(bx, by) ~= before then
          WorldFeature.queueBlockRefresh(self.id)
        end
      end
    end)

  mod.events:on("map.reloaded", function(payload)
    if payload and payload.reason == "colors" then return end
    local mapId = payload and (payload.mapId
                  or (payload.map and payload.map.id))
    if mapId then ChunkMesher.invalidate(mapId) end
  end)
end

local function overlayFx(ctx, source, scale)
  if not (ctx.drawFx and Voxel3D.beginOverlay()) then return end
  local function project(wx, wy) return Voxel3D.project(wx, 0, wy) end
  local ok, err = pcall(source.drawFx, ctx, project, scale)
  Voxel3D.endOverlay()
  if not ok then error(err, 0) end
end

function WorldFeature.mirrors()
  local ok, Renderer = pcall(require, "src.render.Renderer")
  return ok and type(Renderer) == "table" and Renderer.mirrorsWorldOverride
    and Renderer.mirrorsWorldOverride() or false
end

local flips = {}
local function flip(canvas, slot)
  local G = love.graphics
  local w, h = canvas:getWidth(), canvas:getHeight()
  local flipped = flips[slot]
  if not flipped or flipped:getWidth() ~= w or flipped:getHeight() ~= h then
    if flipped then flipped:release() end
    local ok, made = pcall(G.newCanvas, w, h, { dpiscale = 1 })
    flipped = ok and made or nil
    flips[slot] = flipped
    if not flipped then return canvas end
  end
  local previous = G.getCanvas()
  G.push("all")
  G.origin()
  G.setCanvas(flipped)
  G.clear(0, 0, 0, 1)
  G.setShader()
  G.setBlendMode("replace", "premultiplied")
  G.setColor(1, 1, 1, 1)
  G.draw(canvas, 0, h, 0, 1, -1)
  G.setCanvas(previous)
  G.pop()
  return flipped
end

local function flat(source, canvas)
  if source.engineMirrors == false or not WorldFeature.mirrors() then return canvas end
  return flip(canvas, "flat")
end

local function deep(source, canvas)
  if source.engineMirrors ~= false or not WorldFeature.mirrors() then return canvas end
  return flip(canvas, "deep")
end

local function cover(source, ctx, sw, sh, finishing)
  local canvas = VoxelLoading.draw(sw, sh, ctx, finishing)
  return canvas and source.present(flat(source, canvas), ctx) or nil
end

function WorldFeature.render(ctx, source)
  WorldFeature.flushBlockRefresh()
  VoxelLoading.frame()
  WorldFeature.lastNil = nil
  if not Voxel3D.available() then
    WorldFeature.lastNil = "3d unavailable"
    return nil
  end
  local state, pending = source.state(ctx)
  local d = source.pixelRatio(ctx)
  local sw = math.max(1, math.floor((tonumber(ctx.width) or 1) * d + 0.5))
  local sh = math.max(1, math.floor((tonumber(ctx.height) or 1) * d + 0.5))
  if not state then
    if pending then return cover(source, ctx, sw, sh) end
    WorldFeature.lastNil = "no world state"
    return nil
  end

  local scene = source.scene or VoxelScene
  VoxelScene.paletteFor = ctx.paletteFor
  if VoxelState.loading then
    scene.prefetch(state)
    if VoxelState.blocking() then return cover(source, ctx, sw, sh) end
  end
  if not VoxelState.loading and VoxelLoading.lingers() then
    return cover(source, ctx, sw, sh, true)
  end

  local rw, rh = AntiAlias.expand(sw, sh)
  local rs = V.require("QualityMode").renderFraction()
  local crw = math.max(1, math.floor(rw * rs + 0.5))
  local crh = math.max(1, math.floor(rh * rs + 0.5))
  local canvas = scene.render(state, crw, crh, ctx.vw, ctx.vh, ctx.paletteFor)
  if not canvas then
    if VoxelState.blocking() then return cover(source, ctx, sw, sh) end
    WorldFeature.lastNil = scene.lastNil or "scene did not render"
    return nil
  end

  overlayFx(ctx, source, (tonumber(ctx.scale) or 1) * d * AntiAlias.factor() * rs)
  if rs < 1 and WorldFeature.engineScalesOverride() then
    pcall(canvas.setFilter, canvas, "linear", "linear")
    local ok, out = pcall(source.present, deep(source, canvas), ctx, true)
    pcall(canvas.setFilter, canvas, "nearest", "nearest")
    if not ok then error(out, 0) end
    return out
  end
  canvas = AntiAlias.resolve(canvas, sw, sh, "world")
  if not canvas then
    WorldFeature.lastNil = "anti-alias resolve failed"
    return nil
  end
  local out = source.present(deep(source, canvas), ctx)
  if not out then WorldFeature.lastNil = "present returned nothing" end
  return out
end

return WorldFeature
