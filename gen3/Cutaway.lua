local V = ...

local E3ds = V.gen3("E3ds")
local Models = V.gen3("Models")

local Cutaway = V.require("Occlusion")

local byte, floor, huge = string.byte, math.floor, math.huge
local LEAN = E3ds.LEAN
local PQ = Models.POS_Q

local function u16(s, o)
  local a, b = byte(s, o + 1, o + 2)
  return a + b * 256
end

local function s16(s, o)
  local v = u16(s, o)
  return v >= 32768 and v - 65536 or v
end

local function midOf(snap, x, y)
  if x < 0 or y < 0 or x >= snap.W or y >= snap.H then return nil end
  local o = snap.liveMids and snap.liveMids[y * 256 + x]
  if o then return o end
  local m = snap.mids and snap.mids[(y + snap.R) * snap.w + (x + snap.R)]
  return m and m >= 0 and m % 1024 or nil
end

local function live(snap, p)
  if snap.modelSkip and snap.modelSkip[p.index] then return false end
  return p.when == Models.NONE or midOf(snap, p.x + p.whenX, p.y + p.whenY) == p.when
end

local function liftOf(P, x, y)
  local g = P and E3ds.cell(P, x, y)
  return g and g[13] / 16 or 0
end

local function doorLift(P, snap, p)
  local bits = snap.cellBits
  if not bits then return nil end
  local m = p.model
  local y = p.y + m.h - 1
  if y < 0 or y >= snap.H then return nil end
  for cx = 0, m.w - 1 do
    local x = p.x + cx
    if x >= 0 and x < snap.W and floor(byte(bits, y * snap.W + x + 1) / 16) == 0 then return liftOf(P, x, y) end
  end
  return nil
end

-- 3ds_port/src/voxel/voxel_building.c:1781
local function boxOf(blob, P, snap, p, base)
  local m = p.model
  local mesh = m.mesh
  if m.span or m.walkUnder or mesh.nv == 0 then return nil end
  local lift = doorLift(P, snap, p) or liftOf(P, p.x, p.y + m.h - 1)
  local x0, y0, z0, x1, y1, z1 = huge, huge, huge, -huge, -huge, -huge
  for i = 0, mesh.nv - 1 do
    local o = mesh.verts + i * 11
    local x, y, z = s16(blob, o), s16(blob, o + 2), s16(blob, o + 4)
    if x < x0 then x0 = x end
    if x > x1 then x1 = x end
    if y < y0 then y0 = y end
    if y > y1 then y1 = y end
    if z < z0 then z0 = z end
    if z > z1 then z1 = z end
  end
  local function zOf(z)
    local s = P and E3ds.stretchZ(P, z / PQ + p.y + lift) or z / PQ + p.y + lift
    return (s + base - LEAN * (base + lift)) * 16
  end
  local tops = {}
  for k = 0, m.w * m.h - 1 do
    local h = byte(blob, m.heights + k + 1)
    tops[k + 1] = h ~= 255 and (h / 16 + base + lift) * 16 or false
  end
  return { x0 = (x0 / PQ + p.x) * 16, x1 = (x1 / PQ + p.x) * 16,
    y0 = (y0 / PQ + base + lift) * 16, y1 = (y1 / PQ + base + lift) * 16,
    z0 = zOf(z0), z1 = zOf(z1), gx = p.x * 16, gz = zOf(0), frontZ = zOf(m.h * PQ), gw = m.w, gh = m.h, tops = tops,
    cy = p.y, zOf = zOf }
end

local function modelDoors(b, warps)
  local list = {}
  local cx, cy = b.gx / 16, b.cy
  for _, w in ipairs(warps or {}) do
    local wx, wy = tonumber(w.x), tonumber(w.y)
    if wx and wy and wx >= cx and wx < cx + b.gw then
      if wy == cy + b.gh - 1 then
        Cutaway.addDoor(list, "front", wx * 16, b.frontZ)
      elseif wy == cy - 1 or wy == cy then
        Cutaway.addDoor(list, "rear", wx * 16, b.zOf((wy + 1 - cy) * PQ))
      end
    end
  end
  return list
end

Cutaway.DOOR_H = 24

local cache = setmetatable({}, { __mode = "k" })

function Cutaway.boxes(snap, P, warps)
  if not (snap and snap.models) then return nil end
  local hit = cache[snap]
  if hit ~= nil then return hit and Cutaway.attach(hit, warps, Cutaway.DOOR_H, modelDoors) or nil end
  local M = Models.parse(snap.models)
  local list = false
  if M and #M.places > 0 then
    list = {}
    local base = P and P.base / 16 or 0
    for i = 1, #M.places do
      local p = M.places[i]
      if live(snap, p) then
        local b = boxOf(M.blob, P, snap, p, base)
        if b then list[#list + 1] = b end
      end
    end
    if #list == 0 then list = false end
  end
  cache[snap] = list
  return list and Cutaway.attach(list, warps, Cutaway.DOOR_H, modelDoors) or nil
end

function Cutaway.update(list, dataOf, eye, px, py, pz, snapNow, dt, warpsOf)
  Cutaway.beginFrame()
  if not (list and eye) then return 0 end
  for k = 1, #list do
    local d = list[k]
    local boxes = Cutaway.boxes(d.job.snap, dataOf(d.job), warpsOf and warpsOf(d.job))
    Cutaway.visit(boxes, d.ox or 0, d.oy or 0, d.oz or 0, eye, px, py, pz, snapNow, dt)
  end
  return Cutaway.count
end

return Cutaway
