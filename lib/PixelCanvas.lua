local PixelCanvas = {}

function PixelCanvas.new(w, h, format)
  local settings = { dpiscale = 1 }
  if format then settings.format = format end
  local ok, canvas = pcall(love.graphics.newCanvas, w, h,
                           settings)
  if ok then return canvas ~= nil, canvas, canvas and nil or "newCanvas returned nil" end
  return false, nil, tostring(canvas)
end

return PixelCanvas
