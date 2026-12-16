local Upscale = {}

local targets = {}

local function targetFor(slot, w, h)
  local t = targets[slot]
  if not (t and t.w == w and t.h == h) then
    local ok, canvas = pcall(love.graphics.newCanvas, w, h, { dpiscale = 1 })
    if not (ok and canvas) then return nil end
    if t and t.canvas and t.canvas.release then
      pcall(t.canvas.release, t.canvas)
    end
    t = { canvas = canvas, w = w, h = h }
    targets[slot] = t
  end
  return t.canvas
end

local function blit(target, canvas, sx, sy)
  love.graphics.setCanvas(target)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.draw(canvas, 0, 0, 0, sx, sy)
end

function Upscale.apply(canvas, w, h, slot)
  if not canvas then return canvas end
  local ok, cw, ch = pcall(canvas.getDimensions, canvas)
  if not ok or (cw == w and ch == h) or cw > w or ch > h then
    return canvas
  end
  local target = targetFor(slot or "world", w, h)
  if not target then return canvas end
  local prevBlend, prevAlpha = love.graphics.getBlendMode()
  pcall(canvas.setFilter, canvas, "linear", "linear")
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.setBlendMode("replace", "premultiplied")
  local prev = love.graphics.getCanvas and love.graphics.getCanvas() or nil
  local drew = pcall(blit, target, canvas, w / math.max(1, cw), h / math.max(1, ch))
  if not (prev and pcall(love.graphics.setCanvas, prev)) then
    love.graphics.setCanvas()
  end
  love.graphics.setBlendMode(prevBlend or "alpha", prevAlpha)
  pcall(canvas.setFilter, canvas, "nearest", "nearest")
  return drew and target or canvas
end

function Upscale.invalidate()
  for slot, t in pairs(targets) do
    if t.canvas and t.canvas.release then pcall(t.canvas.release, t.canvas) end
    targets[slot] = nil
  end
end

return Upscale
