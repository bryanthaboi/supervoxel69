local Cutaway = { OPACITY = 0.28, FADE_TIME = 0.25, MAX = 2 }
local floor = math.floor

function Cutaway.segmentSpan(ax, ay, az, bx, by, bz, x0, y0, z0, x1, y1, z1)
  local t0, t1 = 0, 1
  local d = bx - ax
  if d == 0 then
    if ax < x0 or ax > x1 then return nil end
  else
    local ta, tb = (x0 - ax) / d, (x1 - ax) / d
    if ta > tb then ta, tb = tb, ta end
    if ta > t0 then t0 = ta end
    if tb < t1 then t1 = tb end
    if t0 > t1 then return nil end
  end
  d = by - ay
  if d == 0 then
    if ay < y0 or ay > y1 then return nil end
  else
    local ta, tb = (y0 - ay) / d, (y1 - ay) / d
    if ta > tb then ta, tb = tb, ta end
    if ta > t0 then t0 = ta end
    if tb < t1 then t1 = tb end
    if t0 > t1 then return nil end
  end
  d = bz - az
  if d == 0 then
    if az < z0 or az > z1 then return nil end
  else
    local ta, tb = (z0 - az) / d, (z1 - az) / d
    if ta > tb then ta, tb = tb, ta end
    if ta > t0 then t0 = ta end
    if tb < t1 then t1 = tb end
    if t0 > t1 then return nil end
  end
  return t0, t1
end

local segmentSpan = Cutaway.segmentSpan

function Cutaway.blocks(b, ox, oy, oz, ax, ay, az, ex, ey, ez)
  local t0, t1 = segmentSpan(ax, ay, az, ex, ey, ez, b.x0 + ox, b.y0 + oy, b.z0 + oz, b.x1 + ox, b.y1 + oy, b.z1 + oz)
  if not t0 then return false end
  local tops = b.tops
  if not tops then return true end
  local dx, dy, dz = ex - ax, ey - ay, ez - az
  local n = floor((t1 - t0) * math.sqrt(dx * dx + dy * dy + dz * dz) / 4) + 1
  local gx, gz, gw, gh = b.gx + ox, b.gz + oz, b.gw, b.gh
  for i = 0, n do
    local t = t0 + (t1 - t0) * i / n
    local c, r = floor((ax + dx * t - gx) / 16), floor((az + dz * t - gz) / 16)
    if c >= 0 and r >= 0 and c < gw and r < gh then
      local top = tops[r * gw + c + 1]
      if top and ay + dy * t < top + oy then return true end
    end
  end
  return false
end

local blocks = Cutaway.blocks

function Cutaway.addDoor(list, kind, x0, z)
  for i = 1, #list do
    local d = list[i]
    if d.kind == kind and d.z == z and (d.x1 == x0 or d.x0 == x0 + 16) then
      d.x0, d.x1 = math.min(d.x0, x0), math.max(d.x1, x0 + 16)
      return list
    end
  end
  list[#list + 1] = { kind = kind, x0 = x0, x1 = x0 + 16, z = z }
  return list
end

function Cutaway.doors(warps, x0, x1, back, front)
  local list = {}
  for _, w in ipairs(warps or {}) do
    local wx, wy = tonumber(w.x), tonumber(w.y)
    if wx and wy and wx * 16 >= x0 and wx * 16 + 16 <= x1 then
      local edge = (wy + 1) * 16
      if math.abs(edge - front) <= 8 then
        Cutaway.addDoor(list, "front", wx * 16, front)
      elseif math.abs(edge - back) <= 8 then
        Cutaway.addDoor(list, "rear", wx * 16, edge)
      end
    end
  end
  return list
end

local function gridDoors(b, warps)
  return Cutaway.doors(warps, b.x0, b.x1, b.baseZ or b.z0, b.frontZ or b.z1)
end

function Cutaway.attach(boxes, warps, doorH, classify)
  if not (boxes and warps) or boxes.doorsOf == warps then return boxes end
  boxes.doorsOf = warps
  classify = classify or gridDoors
  for i = 1, #boxes do
    local b = boxes[i]
    b.doors, b.doorH = classify(b, warps), doorH
  end
  return boxes
end

Cutaway.count = 0
Cutaway.out = { {}, {}, fadeRange = 1 - Cutaway.OPACITY }

local frame = 0

function Cutaway.beginFrame()
  frame = frame + 1
  Cutaway.count = 0
end

local function offer(b, ox, oy, oz)
  local n = Cutaway.count
  local slot
  if n < Cutaway.MAX then
    n = n + 1
    Cutaway.count = n
    slot = Cutaway.out[n]
  else
    local weakest
    for i = 1, n do
      local o = Cutaway.out[i]
      if o.fade < b.fade and (not weakest or o.fade < weakest.fade) then weakest = o end
    end
    if not weakest then
      b.fade = nil
      return
    end
    weakest.box.fade = nil
    slot = weakest
  end
  slot.box = b
  slot.x0, slot.x1 = b.x0 + ox - 0.25, b.x1 + ox + 0.25
  slot.z0, slot.z1 = b.z0 + oz - 0.25, b.z1 + oz + 0.25
  slot.y0, slot.y1, slot.fade = b.y0 + oy, b.y1 + oy, b.fade
  slot.left = (b.gx or b.x0) + ox
  slot.right = (b.gx and b.gx + b.gw * 16 or b.x1) + ox
  slot.back = (b.gz or b.baseZ or b.z0) + oz
  slot.front = (b.frontZ or b.z1) + oz
  slot.doors, slot.doorH, slot.ox, slot.oz = b.doors, b.doorH or 16, ox, oz
  local f = b.fade
  local mix = f * f * (3 - 2 * f)
  slot.alpha = 1 - mix * Cutaway.out.fadeRange
  slot.tint = (1 - mix) / slot.alpha
end

function Cutaway.visit(boxes, ox, oy, oz, eye, px, py, pz, snapNow, dt)
  if not (boxes and eye) then return end
  Cutaway.out.px = px
  local step = math.min(1 / 30, dt or 1 / 60) / Cutaway.FADE_TIME
  local ex, ey, ez = eye[1], eye[2], eye[3]
  for i = 1, #boxes do
    local b = boxes[i]
    local cur = b.fade
    if cur and b.fadeFrame ~= frame - 1 and b.fadeFrame ~= frame then cur = nil end
    local pad = cur and 8 or 6
    local ay = px and py + (cur and 1 or 3)
    local ahead = px and ((ez > pz and b.z1 + oz >= pz + 8)
      or (ez < pz and b.z0 + oz <= pz - 8)
      or (px < b.x0 + ox and ex > px) or (px > b.x1 + ox and ex < px))
    local hit = ahead and b.y1 + oy > ay
      and (blocks(b, ox, oy, oz, px, ay, pz, ex, ey, ez)
        or blocks(b, ox, oy, oz, px - pad, ay, pz, ex, ey, ez)
        or blocks(b, ox, oy, oz, px + pad, ay, pz, ex, ey, ez))
    if hit then
      cur = snapNow and 1 or math.min(1, (cur or 0) + step)
    elseif cur then
      cur = cur - step
      if cur < 1e-6 then cur = nil end
    end
    b.fade = cur
    if cur then
      b.fadeFrame = frame
      offer(b, ox, oy, oz)
    end
  end
end

function Cutaway.visitMaps(list, eye, px, py, pz, snapNow, dt)
  for i = 1, #list do
    local e = list[i]
    Cutaway.visit(e.boxes, e.ox or 0, 0, e.oz or 0, eye, px, py, pz, snapNow, dt)
  end
end

function Cutaway.intersects(x0, z0, x1, z1)
  for i = 1, Cutaway.count do
    local b = Cutaway.out[i]
    if x1 >= b.x0 and x0 <= b.x1 and z1 >= b.z0 and z0 <= b.z1 then return true end
  end
  return false
end

return Cutaway
