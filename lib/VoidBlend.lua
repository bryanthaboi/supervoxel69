local V = ...
local okFade, Fade = pcall(require, "src.render.VoidFade")
local Voxel3D = V.require("Voxel3D")
local gen = V.generation
local Fill = require(gen == 3 and "src.core.game3.void_fill"
  or gen == 2 and "src.world.gen2.BorderFill" or "src.render.TileRenderer")
local supported = okFade and type(Fade) == "table" and Fill.fillKey
  and (gen ~= 3 or Fill.elapsed) and (gen ~= 1 or Fill.borderBlockFor)
local Blend = {}
local first, second = {}, {}
local current, quad

local function bake(slot, image, over, cols, tiles, slots, w, h, size)
  local g = love.graphics
  local width, height = w * size, h * size
  if not slot.canvas or width ~= slot.width or height ~= slot.height then
    if slot.canvas then slot.canvas:release() end
    slot.canvas = g.newCanvas(width, height, { dpiscale = 1 })
    slot.canvas:setFilter("nearest", "nearest")
    slot.canvas:setWrap("repeat", "repeat")
    slot.width, slot.height = width, height
  end
  local iw, ih = image:getDimensions()
  quad = quad or g.newQuad(0, 0, size, size, iw, ih)
  V.require("StackGuard").fenced(function()
    g.origin()
    g.setCanvas(slot.canvas)
    g.setShader()
    g.setScissor()
    g.setDepthMode()
    g.setColor(1, 1, 1, 1)
    g.setBlendMode("alpha")
    g.clear(0, 0, 0, 1)
    for i = 0, w * h - 1 do
      local tile = tiles[i + 1]
      if slots then tile = slots[tile] end
      if tile then
        quad:setViewport(tile % cols * size, math.floor(tile / cols) * size, size, size, iw, ih)
        local x, y = i % w * size, math.floor(i / w) * size
        g.draw(image, quad, x, y)
        if over then g.draw(over, quad, x, y) end
      end
    end
  end)
end

function Blend.update(state, atlas, r, g, b)
  if not supported or (gen == 2 and not (state.voidClock and state.voidClock.borderFillKey))
    or (gen == 1 and not state.voidFade) then
    Voxel3D.voidFrom, Voxel3D.ring = nil, false
    return r, g, b
  end
  local clock, key, def
  if gen == 3 then
    clock, def = Fill, state.def
    key = Fill.fillKey(def)
  elseif gen == 2 then
    clock, def = state.voidClock, state.map.def
    key = clock:borderFillKey(def)
  else
    clock, def = state.voidFade, state.map.def
    key = Fill.fillKey(state.map)
  end
  Voxel3D.voidFrom, Voxel3D.ring = nil, false
  if key ~= Blend.borderKey then
    if gen == 3 then atlas = V.gen3("Snapshot").tileset(def, true) end
    if not atlas then return r, g, b end
    current = current == first and second or first
    current.r, current.g, current.b = r, g, b
    if gen == 3 then
      local l = def.midLayout
      local fill = V.gen3("Snapshot").border(l, atlas)
      if fill == false or not l.borderWidth or l.borderWidth < 1 or not l.borderHeight or l.borderHeight < 1 then
        current = nil
      else
        bake(current, atlas.image, atlas.overImage, atlas.cols, fill and fill.mids or l.borderMids,
             atlas.midToSlot, fill and fill.w or l.borderWidth, fill and fill.h or l.borderHeight, 16)
      end
    else
      local map = state.map
      local id = gen == 2 and Fill.fillBlock(def)
      if gen == 1 then id = Fill.borderBlockFor(map) end
      local block = id and map.tileset.blocks[id + 1]
      if block then
        bake(current, atlas, nil, map.tileset.tilesPerRow or 16, block, nil, 4, 4, 8)
      else
        current = nil
      end
    end
  end
  if not current then r, g, b = 0, 0, 0 end
  local ticks = gen == 3 and Fill.elapsed(Blend) or Fade.consume(clock)
  local from, alpha = Fade.crossfade(Blend, current, key, ticks)
  if from and current then
    Voxel3D.voidFrom, Voxel3D.voidWeight = from, 1 - alpha
    return from.r + (r - from.r) * alpha, from.g + (g - from.g) * alpha, from.b + (b - from.b) * alpha
  end
  return r, g, b
end

return Blend
