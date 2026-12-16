local Lumps = {}

local floor, min = math.floor, math.min

Lumps.BASE = -1

-- 3ds_port/scripts/voxel_props.py:34
function Lumps.heights(sets, kind)
  local W = 48
  local inside = {}
  for cy = 0, 2 do
    for cx = 0, 2 do
      local set = sets[cy * 3 + cx]
      if set then
        for p in pairs(set) do
          inside[(cy * 16 + floor(p / 16)) * W + cx * 16 + p % 16] = true
        end
      end
    end
  end
  local dist, queue, head = {}, {}, 1
  for y = 0, W - 1 do
    for x = 0, W - 1 do
      local i = y * W + x
      if inside[i] then
        local edge = x == 0 or y == 0 or x == W - 1 or y == W - 1
        for dy = -1, 1 do
          for dx = -1, 1 do
            if not edge and not inside[(y + dy) * W + x + dx] then edge = true end
          end
        end
        if edge then
          dist[i] = 1
          queue[#queue + 1] = i
        end
      end
    end
  end
  while head <= #queue do
    local i = queue[head]
    head = head + 1
    local x, y = i % W, floor(i / W)
    for dy = -1, 1 do
      for dx = -1, 1 do
        local nx, ny = x + dx, y + dy
        local j = ny * W + nx
        if nx >= 0 and ny >= 0 and nx < W and ny < W and inside[j] and not dist[j] then
          dist[j] = dist[i] + 1
          queue[#queue + 1] = j
        end
      end
    end
  end
  local h = {}
  for py = -1, 16 do
    for px = -1, 16 do
      local d = dist[(16 + py) * W + 16 + px]
      h[(py + 1) * 18 + px + 1] = d and min(kind[3], kind[1] + kind[2] * (d - 1)) or 0
    end
  end
  return h
end

local function at(h, px, py) return h[(py + 1) * 18 + px + 1] end

-- 3ds_port/src/voxel/voxel_sign.c:434
function Lumps.emit(B, x, y, lump, step)
  local u0, v0, u1, v1 = B.metatileUV(lump.mid)
  if not u0 then return 0 end
  step = step or 1
  local du, dv = (u1 - u0) / 16, (v1 - v0) / 16
  local quad, h, n = B.quad, lump.h, 0
  local base = Lumps.BASE / 16
  local function H(px, py)
    if step > 1 then
      px, py = floor(px / step) * step, floor(py / step) * step
    end
    return at(h, px, py)
  end
  local function uv(px, py) return u0 + (px + 0.5) * du, v0 + (py + 0.5) * dv end
  for py = 0, 15, step do
    local px = 0
    while px < 16 do
      local t = H(px, py)
      local start = px
      while px + step < 16 and H(px + step, py) == t do px = px + step end
      if t > 0 then
        local xa, xb = x + start / 16, x + (px + step) / 16
        local za, zb = y + py / 16, y + (py + step) / 16
        local ty = t / 16
        local a, b = uv(start, py)
        local c = uv(px + step - 1, py)
        local _, d = uv(start, py + step - 1)
        quad(xa, ty, za, a, b, 1, xb, ty, za, c, b, 1, xb, ty, zb, c, d, 1, xa, ty, zb, a, d, 1)
        n = n + 1
      end
      px = px + step
    end
  end
  local function nb(px, py)
    if px < 0 or py < 0 or px > 15 or py > 15 then return at(h, px < 0 and -1 or px > 15 and 16 or px, py < 0 and -1 or py > 15 and 16 or py) end
    return H(px, py)
  end
  local sides = { { 0, 1, 1 }, { 0, -1, 0.68 }, { -1, 0, 0.78 }, { 1, 0, 0.78 } }
  for k, sd in ipairs(sides) do
    local dx, dy, shade = sd[1], sd[2], sd[3]
    for line = 0, 15, step do
      local i = 0
      while i < 16 do
        local px, py = i, line
        if dx ~= 0 then px, py = line, i end
        local t = H(px, py)
        local o = nb(px + dx * step, py + dy * step)
        local start = i
        if t > o then
          while i + step < 16 do
            local qx, qy = i + step, line
            if dx ~= 0 then qx, qy = line, i + step end
            if H(qx, qy) ~= t or nb(qx + dx * step, qy + dy * step) ~= o then break end
            i = i + step
          end
          local top, lo = t / 16, o > 0 and o / 16 or base
          local a, b = uv(px, py)
          local c0, c1 = start / 16, (i + step) / 16
          local fx = dx ~= 0 and x + (line + (dx > 0 and step or 0)) / 16 or nil
          local fz = dy ~= 0 and y + (line + (dy > 0 and step or 0)) / 16 or nil
          if k == 1 then
            quad(x + c0, lo, fz, a, b, shade, x + c1, lo, fz, a, b, shade, x + c1, top, fz, a, b, shade, x + c0, top, fz, a, b, shade)
          elseif k == 2 then
            quad(x + c1, lo, fz, a, b, shade, x + c0, lo, fz, a, b, shade, x + c0, top, fz, a, b, shade, x + c1, top, fz, a, b, shade)
          elseif k == 3 then
            quad(fx, lo, y + c1, a, b, shade, fx, lo, y + c0, a, b, shade, fx, top, y + c0, a, b, shade, fx, top, y + c1, a, b, shade)
          else
            quad(fx, lo, y + c0, a, b, shade, fx, lo, y + c1, a, b, shade, fx, top, y + c1, a, b, shade, fx, top, y + c0, a, b, shade)
          end
          n = n + 1
        end
        i = i + step
      end
    end
  end
  return n
end

return Lumps
