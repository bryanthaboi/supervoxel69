local V = ...
local E3ds = V.gen3("E3ds")

local function texel(ts, sx, sy)
  local o = ts.overImageData
  if o then
    local r, g, bl, a = o:getPixel(sx, sy)
    if a > 0 then return r, g, bl, a end
  end
  return ts.imageData:getPixel(sx, sy)
end

return function(ts, snap, list)
  local cols = snap.cols
  local rowsN = math.ceil(#list / cols)
  local data = love.image.newImageData(cols * 16, rowsN * 16)
  for i, ex in ipairs(list) do
    local dx, dy = ((i - 1) % cols) * 16, math.floor((i - 1) / cols) * 16
    local slot = ex.mid and ts.midToSlot[ex.mid]
    if ex.kind == "solid" and ex.rgb then
      local r, g, bl = ex.rgb[1] / 255, ex.rgb[2] / 255, ex.rgb[3] / 255
      for y = 0, 15 do
        for x = 0, 15 do data:setPixel(dx + x, dy + y, r, g, bl, 1) end
      end
    elseif slot then
      local sx, sy = (slot % cols) * 16, math.floor(slot / cols) * 16
      for y = 0, 15 do
        for x = 0, 15 do data:setPixel(dx + x, dy + y, texel(ts, sx + x, sy + y)) end
      end
      if ex.kind == "cut" and ex.rows then
        local clear = E3ds.cutClear(ex.rows)
        for y = 0, 15 do
          for x = 0, 15 do
            local fx, fy = E3ds.cutFringe(ex.rows, clear, x, y)
            if fx then data:setPixel(dx + x, dy + y, texel(ts, sx + fx, sy + fy)) end
          end
        end
        for y = 0, 15 do
          for x = 0, 15 do
            if clear[y][x] then data:setPixel(dx + x, dy + y, 0, 0, 0, 0) end
          end
        end
      elseif ex.kind == "variant" and ex.quarters then
        for y = 0, 15 do
          for x = 0, 15 do
            local q = (y >= 8 and 2 or 0) + (x >= 8 and 1 or 0)
            if math.floor(ex.quarters / 2 ^ q) % 2 == 1 then
              data:setPixel(dx + x, dy + y, ts.imageData:getPixel(sx + x, sy + y))
            end
          end
        end
      elseif ex.clear then
        for y = 0, 15 do
          for x = 0, 15 do
            if ex.clear[y * 16 + x] then data:setPixel(dx + x, dy + y, 0, 0, 0, 0) end
          end
        end
      end
    end
  end
  return data
end
