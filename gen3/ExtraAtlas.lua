local V = ...
local E3ds = V.gen3("E3ds")

local floor = math.floor

local function texel(ts, sx, sy)
  local o = ts.overImageData
  if o then
    local r, g, bl, a = o:getPixel(sx, sy)
    if a > 0 then return r, g, bl, a end
  end
  return ts.imageData:getPixel(sx, sy)
end

local function colorKey(r, g, bl)
  return floor(r * 255 + 0.5) * 65536 + floor(g * 255 + 0.5) * 256 + floor(bl * 255 + 0.5)
end

-- 3ds_port/src/voxel/voxel_atlas.c:438
local function tuftClear(ts, cols, slot, floorSlot)
  local fx, fy = (floorSlot % cols) * 16, floor(floorSlot / cols) * 16
  local sx, sy = (slot % cols) * 16, floor(slot / cols) * 16
  local ground = {}
  for y = 0, 15 do
    for x = 0, 15 do ground[colorKey(texel(ts, fx + x, fy + y))] = true end
  end
  local clear, queued, stack = {}, {}, {}
  for i = 0, 255 do
    local x, y = i % 16, floor(i / 16)
    if x == 0 or x == 15 or y == 0 or y == 15 then
      stack[#stack + 1] = i
      queued[i] = true
    end
  end
  while #stack > 0 do
    local at = stack[#stack]
    stack[#stack] = nil
    local x, y = at % 16, floor(at / 16)
    if ground[colorKey(texel(ts, sx + x, sy + y))] then
      clear[at] = true
      if x > 0 and not queued[at - 1] then queued[at - 1] = true stack[#stack + 1] = at - 1 end
      if x < 15 and not queued[at + 1] then queued[at + 1] = true stack[#stack + 1] = at + 1 end
      if y > 0 and not queued[at - 16] then queued[at - 16] = true stack[#stack + 1] = at - 16 end
      if y < 15 and not queued[at + 16] then queued[at + 16] = true stack[#stack + 1] = at + 16 end
    end
  end
  return clear
end

local function cell(data, ts, snap, ex, i)
  local cols = snap.cols
  local dx, dy = ((i - 1) % cols) * 16, floor((i - 1) / cols) * 16
  local slot = ex.mid and ts.midToSlot[ex.mid]
  if ex.kind == "solid" and ex.rgb then
    local r, g, bl = ex.rgb[1] / 255, ex.rgb[2] / 255, ex.rgb[3] / 255
    for y = 0, 15 do
      for x = 0, 15 do data:setPixel(dx + x, dy + y, r, g, bl, 1) end
    end
  elseif slot then
    local sx, sy = (slot % cols) * 16, floor(slot / cols) * 16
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
          if floor(ex.quarters / 2 ^ q) % 2 == 1 then
            data:setPixel(dx + x, dy + y, ts.imageData:getPixel(sx + x, sy + y))
          end
        end
      end
    else
      local floorSlot = ex.kind == "tuft" and ex.floor and ts.midToSlot[ex.floor]
      local clear = floorSlot and tuftClear(ts, cols, slot, floorSlot) or ex.clear
      if clear then
        for y = 0, 15 do
          for x = 0, 15 do
            if clear[y * 16 + x] then data:setPixel(dx + x, dy + y, 0, 0, 0, 0) end
          end
        end
      end
    end
  end
end

return setmetatable({ cell = cell }, { __call = function(_, ts, snap, list)
  local cols = snap.cols
  local rowsN = math.ceil(#list / cols)
  local data = love.image.newImageData(cols * 16, rowsN * 16)
  for i, ex in ipairs(list) do cell(data, ts, snap, ex, i) end
  return data
end })
