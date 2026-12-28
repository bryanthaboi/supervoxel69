local V = ...

local Reflections = {}

local CELL = 16
Reflections.MAX_W, Reflections.MAX_H = 96, 72
Reflections.CULL = 64

-- pokeemerald/src/field_effect_helpers.c:56
local BRIDGE_OFFSET = { [1] = 12, [2] = 28, [3] = 44 }

local ctx = {}
local job = {}
local pose = {}
local none = {}
local part = nil
local WATER_ELEVATION = 1
local STEP_X, STEP_Z, NUDGE = 4, 2, 1 / 64
local quad = nil
local eraser = nil

local function module(name) return V.gen3("Actors").module(name) end

local function eraseShader()
  if eraser == nil then
    local ok, sh = pcall(love.graphics.newShader, [[
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
        return vec4(1.0 - Texel(tex, uv).a);
      }
    ]])
    eraser = ok and sh or false
  end
  return eraser or nil
end

local function reflective(x, y)
  local b = ctx.behaviorAt(x, y)
  if b == nil then return false end
  if ctx.R then return ctx.R.B.reflective(b) end
  return ctx.FE.isFrlgReflective(b)
end

local function bridgeOffset(gid, cx, cy, pcx, pcy)
  local R = ctx.R
  local bridge = R.B.bridgeType(ctx.behaviorAt(pcx, pcy))
  if bridge == 0 then bridge = R.B.bridgeType(ctx.behaviorAt(cx, cy)) end
  if bridge == 0 then return 0 end
  local fc = R.fc()
  local info = fc and fc.gfx and fc.gfx[tonumber(gid) or -1]
  return info and info.noReflectionLoad and 0 or BRIDGE_OFFSET[bridge] or 0
end

-- pokefirered/src/field_effect_helpers.c:38
local function drawFrlg(j, camX, camY)
  local spr, w, h = j.spr, j.w, j.h
  local iw, ih = spr.image:getDimensions()
  quad = quad or love.graphics.newQuad(0, 0, 1, 1, iw, ih)
  love.graphics.setColor(1, 1, 1, 1)
  for ty = j.y0, j.y1 do
    for tx = j.x0, j.x1 do
      if reflective(tx, ty) then
        local ix0, ix1 = math.max(j.left, tx * CELL), math.min(j.left + w, tx * CELL + CELL)
        local iy0, iy1 = math.max(j.top, ty * CELL), math.min(j.top + h, ty * CELL + CELL)
        local dw, dh = ix1 - ix0, iy1 - iy0
        if dw > 0 and dh > 0 then
          local sx = j.flip and w - (ix0 - j.left + dw) or ix0 - j.left
          quad:setViewport(sx, j.frame * h + h - (iy0 - j.top + dh), dw, dh, iw, ih)
          love.graphics.draw(spr.image, quad, ix0 + (j.flip and dw or 0) - camX, iy0 + dh - camY,
            0, j.flip and -1 or 1, -1)
        end
      end
    end
  end
end

local function surface(x, z) return ctx.placeAt(x, z, WATER_ELEVATION) end

local function sloped(cx, cz)
  local y = surface(cx + 8, cz + 8)
  for z = 1, CELL - 1, 7 do
    for x = 1, CELL - 1, 7 do
      if surface(cx + x, cz + z) ~= y then return true end
    end
  end
  return false
end

local function onWater(j, x, z, sx, sz)
  local y, dz = surface(sx, sz)
  local eye = ctx.eye
  if y <= j.waterY then return x, z end
  local k = (eye[2] - j.waterY) / math.max(eye[2] - y, 1)
  return eye[1] + (x - eye[1]) * k, eye[3] + (z + dz - eye[3]) * k - j.waterZ
end

local function eraseSloped(j, image, q, cx, cz, camX, camY)
  local qx, qy, qw, qh = q:getViewport()
  local iw, ih = image:getDimensions()
  part = part or love.graphics.newQuad(0, 0, 1, 1, iw, ih)
  for z = 0, CELL - STEP_Z, STEP_Z do
    for x = 0, CELL - STEP_X, STEP_X do
      local x0, z0 = cx + x, cz + z
      local x1, z1 = x0 + STEP_X, z0 + STEP_Z
      local ax, az = onWater(j, x0, z0, x0 + NUDGE, z0 + NUDGE)
      local bx, bz = onWater(j, x1, z1, x1 - NUDGE, z1 - NUDGE)
      local w, h = STEP_X * qw / CELL, STEP_Z * qh / CELL
      part:setViewport(qx + x * qw / CELL, qy + z * qh / CELL, w, h, iw, ih)
      love.graphics.draw(image, part, ax - camX, az - camY, 0, (bx - ax) / w, (bz - az) / h)
    end
  end
end

-- pokeemerald/src/field_effect_helpers.c:75
local function eraseCovered(j, camX, camY)
  local C, NT, Map = ctx.C, module("src.core.game3.tileset_native"), module("src.core.game3.map")
  local shader = NT and Map and C._mapDef and eraseShader()
  if not shader then return end
  love.graphics.setShader(shader)
  love.graphics.setBlendMode("multiply", "premultiplied")
  love.graphics.setColor(1, 1, 1, 1)
  for ty = j.y0, j.y1 do
    for tx = j.x0, j.x1 do
      local mid, pair = Map.worldMidAt(tx, ty, C._mapDef)
      local ts = pair and (NT._pairs or none)[pair]
      local slot = ts and ts.midImage and NT.slotFor(ts, mid)
      local q = slot and NT.quad(ts, slot)
      if q and ctx.eye and reflective(tx, ty) and sloped(tx * CELL, ty * CELL) then
        eraseSloped(j, ts.midImage, q, tx * CELL, ty * CELL, camX, camY)
      elseif q then
        love.graphics.draw(ts.midImage, q, tx * CELL - camX, ty * CELL - camY)
      end
    end
  end
  love.graphics.setBlendMode("alpha")
  love.graphics.setShader()
end

local function draw(j, camX, camY)
  local sx, sy = love.graphics.transformPoint(j.left - camX, j.top - camY)
  love.graphics.setScissor(sx, sy, j.w, j.h)
  if ctx.R then
    ctx.R.drawReflection(j.obj, j.gid, j.frame, j.flip, j.x2, j.y2, camX, camY, j.ox, j.oy)
    ctx.R.coverCells(none, 0, camX, camY)
  else
    drawFrlg(j, camX, camY)
  end
  eraseCovered(j, camX, camY)
  love.graphics.setScissor()
end

local function findWater(j)
  j.waterY, j.waterZ, j.drop = nil, 0, 0
  local top = nil
  for ty = j.y0, j.y1 do
    for tx = j.x0, j.x1 do
      if reflective(tx, ty) then
        for z = 1, CELL - 1, 7 do
          for x = 1, CELL - 1, 7 do
            local y, dz = surface(tx * CELL + x, ty * CELL + z)
            if not j.waterY or y < j.waterY then j.waterY, j.waterZ = y, dz end
            top = math.max(top or y, y)
          end
        end
      end
    end
  end
  if top then j.drop = top - j.waterY end
  return top ~= nil
end

local function cast(obj, gid, facing, phase, flip, opts, x2, y2, ox, oy)
  local Ow, R = ctx.Ow, ctx.R
  local spr = (Ow.peekDraw or Ow.getDraw)(gid)
  if not spr then return end
  local w, h = spr.width, spr.height
  if w > Reflections.MAX_W or h > Reflections.MAX_H then return end
  local cx, cy = (obj.moving and obj.targetX or obj.cellX) + ox, (obj.moving and obj.targetY or obj.cellY) + oy
  local pcx, pcy = obj.cellX + ox, obj.cellY + oy
  if R then
    if obj == ctx.P then pcx, pcy = (obj.prevCellX or cx - ox) + ox, (obj.prevCellY or cy - oy) + oy end
    if R.reflectionType(cx, cy, pcx, pcy, w, h) == 0 then return end
  else
    if not ctx.FE.frlgReflectionType(cx, cy, pcx, pcy, w, h, ctx.behaviorAt) then return end
    spr = Ow.getReflectionDraw(gid)
  end
  if not (spr and spr.quads) then return end
  local frame, mirrored = Ow.pose(spr, facing, phase, flip, opts)
  if not spr.quads[frame] then return end
  local j = job
  j.obj, j.gid, j.spr, j.frame, j.flip = obj, gid, spr, frame, mirrored
  j.x2, j.y2, j.ox, j.oy, j.w, j.h = x2 or 0, y2 or 0, ox, oy, w, h
  j.left = (obj.px or (cx - ox) * CELL) + ox * CELL + (CELL - w) / 2 + j.x2
  j.top = (obj.py or (cy - oy) * CELL) + oy * CELL + 14 - j.y2
    + (R and bridgeOffset(gid, cx, cy, pcx, pcy) or 0)
  j.x0, j.x1 = math.floor(j.left / CELL), math.floor((j.left + w - 1) / CELL)
  j.y0, j.y1 = math.floor(j.top / CELL), math.floor((j.top + h - 1) / CELL)
  if not findWater(j) then return end
  local r = ctx.capture("reflection", j.left, j.top, w, h, draw, j, ctx.camX, ctx.camY)
  if r then
    r.elevation, r.rw, r.rh = WATER_ELEVATION, w, h
    r.waterY, r.waterZ, r.drop = j.waterY, j.waterZ, j.drop
  end
end

local function castObject(O, eo, ox, oy)
  if eo.hideReflection or not eo.graphicsId or eo.virtualId then return end
  pose.frame = eo.customFrame
  cast(eo, eo.graphicsId, eo.facing, O.walkPhase(eo), eo.stepFlip, pose,
    ctx.R and eo.raiseX, ctx.R and eo.raiseY, ox, oy)
end

local function castNeighbors(O, vw, vh)
  local Map, Ghosts = module("src.core.game3.map"), module("src.core.game3.ghosts")
  local world = Map and Map.world
  if not (Ghosts and Ghosts.forDraw and type(world) == "table") then return end
  local x0, y0 = ctx.camX - Reflections.CULL, ctx.camY - Reflections.CULL
  local x1, y1 = ctx.camX + vw + Reflections.CULL, ctx.camY + vh + Reflections.CULL
  for i = 1, #world do
    local e = world[i]
    local ox, oy = e.ox or 0, e.oy or 0
    local L = e.def and e.def.midLayout
    if L and e.def ~= ctx.C._mapDef and (ox + (L.width or 0)) * CELL > x0 and ox * CELL < x1
      and (oy + (L.height or 0)) * CELL > y0 and oy * CELL < y1 then
      local live = Ghosts.forDraw(e.id)
      for k = 1, live and #live or 0 do castObject(O, live[k], ox, oy) end
    end
  end
end

function Reflections.capture(game, capture, camX, camY, vw, vh)
  ctx.placeAt, ctx.eye = V.gen3("Scene").placeAt, V.require("Voxel3D").eye
  local FE, C = module("src.core.game3.field_effects"), module("src.core.game3.collision")
  local Ow, O, P = module("src.core.game3.ow_sprites"), module("src.core.game3.objects"), module("src.core.game3.player")
  if not (FE and C and Ow and O and P) then return end
  ctx.FE, ctx.C, ctx.Ow, ctx.P, ctx.R = FE, C, Ow, P, FE.rse and FE.rse() or nil
  ctx.behaviorAt = C.worldBehavior or C.behavior
  ctx.capture, ctx.camX, ctx.camY = capture, camX, camY
  for _, eo in ipairs(O.forDraw()) do castObject(O, eo, 0, 0) end
  castNeighbors(O, vw, vh)
  if P.isVisible() and not P.hideReflection then
    local gid = Ow.playerGraphicsId(game, P)
    if gid then
      local opts, x2, y2 = FE.playerReflectionPose(P, Ow)
      if ctx.R then y2 = y2 + (P.jumpSpriteY and P.jumpSpriteY() or 0) end
      cast(P, gid, P.facing, P.walkPhase and P.walkPhase() or 0, P.drawFlip and P.drawFlip() or false,
        opts, x2, y2, 0, 0)
    end
  end
end

local mesh, verts, cap, quads = nil, {}, 0, 0
local START_QUADS = 16
Reflections.LIFT = 0.2
Reflections.PULL = 1.25

local function vertex(i, x, y, z, u, v)
  local p = verts[i]
  if not p then
    p = { 0, 0, 0, 0, 0, 1 }
    verts[i] = p
  end
  p[1], p[2], p[3], p[4], p[5] = x, y, z, u, v
end

local function upload(Voxel3D)
  if not mesh or cap < quads then
    cap = math.max(cap, START_QUADS)
    while cap < quads do cap = cap * 2 end
    local map = {}
    for i = 0, cap - 1 do Voxel3D.pushQuad(map, i) end
    if mesh and mesh.release then mesh:release() end
    mesh = love.graphics.newMesh(Voxel3D.FORMAT, cap * 4, "triangles", "stream")
    mesh:setVertexMap(map)
  end
  mesh:setVertices(verts, 1, quads * 4)
end

function Reflections.draw(list, count, slotPoint, texture, pull)
  quads = 0
  local tw, th = texture:getDimensions()
  for i = 1, count do
    local r = list[i]
    if r.kind == "reflection" then
      local u, v = slotPoint(i)
      local half, y, z, b = r.rw / 2, r.waterY + Reflections.LIFT, r.wz + r.waterZ, quads * 4
      local u0, u1, v0, v1 = (u - half) / tw, (u + half) / tw, (v - r.rh) / th, v / th
      vertex(b + 1, r.wx - half, y, z - r.rh, u0, v0)
      vertex(b + 2, r.wx + half, y, z - r.rh, u1, v0)
      vertex(b + 3, r.wx + half, y, z, u1, v1)
      vertex(b + 4, r.wx - half, y, z, u0, v1)
      quads = quads + 1
    end
  end
  if quads == 0 then return end
  local Voxel3D = V.require("Voxel3D")
  upload(Voxel3D)
  local n = 0
  for i = 1, count do
    local r = list[i]
    if r.kind == "reflection" then
      mesh:setDrawRange(n * 6 + 1, 6)
      Voxel3D.draw(mesh, texture, nil, pull + r.drop * Reflections.PULL)
      n = n + 1
    end
  end
end

function Reflections.invalidate()
  if mesh and mesh.release then mesh:release() end
  mesh, cap, quads = nil, 0, 0
end

return Reflections
