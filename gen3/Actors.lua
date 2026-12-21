local V = ...

local Voxel3D = V.require("Voxel3D")
local SpriteBillboards = V.require("SpriteBillboards")
local Voxel = V.require("VoxelState")
local VoxelScene = V.require("VoxelScene")
local ActorCards = V.require("ActorCards")

local Actors = {}

Actors.SLOT_W, Actors.SLOT_H = 96, 80
Actors.FOOT_X, Actors.FOOT_Y = 48, 72
Actors.COLS, Actors.MAX_ROWS = 16, 8
Actors.MAX = Actors.COLS * Actors.MAX_ROWS
Actors.START_ROWS = 2
Actors.ROWS = Actors.START_ROWS
Actors.START_QUADS = 512
-- src/core/game3/field_effects.lua:47
Actors.FEET_H = 8
-- 3ds_port/src/voxel/voxel_tree.h:43
Actors.TUFT_HEIGHT = 0.375
-- 3ds_port/src/voxel/voxel_entities.c:1887
Actors.DECAL_LIFT = 0.025
-- 3ds_port/src/voxel/ctr_voxel.c:17716
Actors.XRAY_COLOR = { 0xF0 / 255, 0xE8 / 255, 0xD8 / 255 }
Actors.XRAY_ALPHA = 0xA0 / 255

local sheet = nil
local mesh, verts, cap = nil, nil, 0
local list, count = {}, 0
local quads = 0
local byPos = {}
local camX, camY = 0, 0
local overflow = false
local sig = { n = -1 }
local cards = 0
local capturing = false

local function ensureSheet()
  if sheet then return sheet end
  local ok, c = pcall(love.graphics.newCanvas, Actors.COLS * Actors.SLOT_W, Actors.ROWS * Actors.SLOT_H,
    { dpiscale = 1 })
  if not ok then return nil end
  c:setFilter("nearest", "nearest")
  sheet = c
  return sheet
end

local function growSheet()
  local rows = math.min(Actors.ROWS * 2, Actors.MAX_ROWS)
  if rows <= Actors.ROWS then return false end
  if sheet and sheet.release then pcall(sheet.release, sheet) end
  sheet = nil
  Actors.ROWS = rows
  sig.n = -1
  return ensureSheet() ~= nil
end

local function ensureMesh(need)
  if mesh and need <= cap then return mesh end
  local size = math.max(cap, Actors.START_QUADS)
  while size < need do size = size * 2 end
  size = math.min(size, Actors.MAX * Actors.STRIPS)
  if size < need then return nil end
  verts = verts or {}
  local map = {}
  for i = 0, size - 1 do
    for v = 1, 4 do
      if not verts[i * 4 + v] then verts[i * 4 + v] = { 0, 0, 0, 0, 0, 1 } end
    end
    Voxel3D.pushQuad(map, i)
  end
  local ok, m = pcall(love.graphics.newMesh, Voxel3D.FORMAT, verts, "triangles", "stream")
  if not ok then return nil end
  m:setVertexMap(map)
  if mesh and mesh ~= m and mesh.release then pcall(mesh.release, mesh) end
  mesh, cap = m, size
  sig.n = -1
  return mesh
end

local function slotPoint(idx)
  local s = idx - 1
  local col, row = s % Actors.COLS, math.floor(s / Actors.COLS)
  return col * Actors.SLOT_W + Actors.FOOT_X, row * Actors.SLOT_H + Actors.FOOT_Y
end

local function claim(fx, fy)
  if count >= Actors.COLS * Actors.ROWS then
    if count < Actors.MAX then overflow = true end
    return nil
  end
  count = count + 1
  local rec = list[count] or {}
  list[count] = rec
  rec.wx, rec.wz = fx + camX, fy + camY
  rec.kind, rec.elevation, rec.sx, rec.sz, rec.lay = nil, nil, nil, nil, nil
  rec.surf, rec.rise, rec.dz, rec.fixed, rec.card = nil, nil, nil, nil, nil
  rec.gid, rec.models = nil, nil
  return count
end

local function groundPoint(fx, fy)
  local key = math.floor(fx * 4 + 0.5) * 65536 + math.floor(fy * 4 + 0.5)
  local idx = byPos[key]
  if not idx then
    idx = claim(fx, fy)
    if not idx then return -1000, -1000, 1 end
    byPos[key] = idx
  end
  local sx, sy = slotPoint(idx)
  return sx, sy, 1
end

-- 3ds_port/src/voxel/voxel_entities.c:2743
Actors.SURF_SEAT = 0.04 * 16
-- 3ds_port/src/voxel/voxel_entities.c:3502
Actors.SURF_NORTH = 8
Actors.waveLift = 0

local function captureSurf()
  local FE = Actors.module("src.core.game3.field_effects")
  local P = Actors.module("src.core.game3.player")
  if not (FE and P and FE.surfBlobWorldPos and FE.drawSurfBlob) then return end
  local bx, by = FE.surfBlobWorldPos()
  if not (bx and by) then return end
  local bob = FE.surfBlobY2 and FE.surfBlobY2() or 0
  local fx, fy = bx + 16 - camX, by - bob + 32 - camY
  local idx = claim(fx, fy)
  if not idx then return end
  local r = list[idx]
  r.surf, r.elevation, r.rise = true, P.elevation, Actors.waveLift + (bob < 0 and -bob or 0)
  r.sx, r.sz = bx + 16, by - bob + 16
  local Bob = Actors.module("src.core.game3.surf_bob")
  local step = FE._surfBob and Bob and Bob.animCmdIndex and Bob.animCmdIndex(FE._surfBob) or 0
  local sx, sy = slotPoint(idx)
  love.graphics.push()
  love.graphics.translate(sx - fx, sy - fy - bob)
  FE.drawSurfBlob(bx - camX, by - camY, P.facing, step)
  love.graphics.pop()
end

Actors.CULL = 32
local viewW, viewH = 240, 160

local function inView(fx, fy)
  local c = Actors.CULL
  return fx > -c and fy > -c and fx < viewW + c and fy < viewH + c
end

local function captureDecal(kind, wx, wy, w, h, draw, a, b, c)
  local fx, fy = wx + w / 2 - camX, wy + h - camY
  if not inView(fx, fy) then return end
  local idx = claim(fx, fy)
  if not idx then return end
  local r = list[idx]
  local P = Actors.module("src.core.game3.player")
  r.fixed, r.elevation = kind, P and P.elevation
  r.sx, r.sz = wx + w / 2, wy + h / 2
  local sx, sy = slotPoint(idx)
  love.graphics.push()
  love.graphics.translate(sx - fx, sy - fy)
  draw(a, b, c)
  love.graphics.pop()
end

local function standing(wx, wy, draw, a, b, c)
  local fx, fy = wx - camX, wy - camY
  if not inView(fx, fy) then return end
  local sx, sy = groundPoint(fx, fy)
  if sx == -1000 then return end
  love.graphics.push()
  love.graphics.translate(sx - fx, sy - fy)
  draw(a, b, c)
  love.graphics.pop()
end

local scratchCard = {}
local CARD_FIELDS = { "image", "u0", "u1", "v0", "v1", "left", "right", "up", "down", "shadow" }
function Actors.card(spec)
  if not capturing or type(spec) ~= "table" then return false end
  local x, y = tonumber(spec.x), tonumber(spec.y)
  if not (x and y and ActorCards.read(spec, scratchCard)) then return false end
  local c = scratchCard
  local fx, fy = x - camX, y - camY
  local m = Actors.CULL + math.max(c.left, c.right, c.up)
  if not (fx > -m and fy > -m and fx < viewW + m and fy < viewH + m + c.down) then return true end
  local key = math.floor(fx * 4 + 0.5) * 65536 + math.floor(fy * 4 + 0.5)
  local idx = byPos[key]
  if not idx then
    idx = claim(fx, fy)
    if not idx then return false end
    byPos[key] = idx
  end
  local r = list[idx]
  local card = r.cardBuf or {}
  r.cardBuf = card
  for k = 1, #CARD_FIELDS do
    local f = CARD_FIELDS[k]
    card[f] = c[f]
  end
  r.card = card
  r.sx, r.sz = x, y - 8
  local P = Actors.module("src.core.game3.player")
  r.elevation = tonumber(spec.elevation) or (P and P.elevation)
  return true
end

local function rseEntries(FE)
  local R = FE.rse and FE.rse()
  return R and R.drawEntry and type(R._list) == "table" and R or nil
end

local function captureGround()
  local FE = Actors.module("src.core.game3.field_effects")
  if not FE then return end
  if FE.drawGroundAnim and type(FE._anims) == "table" then
    for _, anim in ipairs(FE._anims) do
      if (anim.kind == "ripple" or anim.kind == "tracks" and anim.visible) and anim.cx and anim.cy then
        captureDecal("decal", anim.cx * 16, anim.cy * 16, 16, 16, FE.drawGroundAnim, anim, camX, camY)
      end
    end
  end
  local Arrow = Actors.module("src.core.game3.warp_arrow")
  local s = Arrow and Arrow.draw and Arrow._state
  if s and s.visible and s.seq and s.cx and s.cy then
    captureDecal("decal", s.cx * 16, s.cy * 16, 16, 16, Arrow.draw, camX, camY)
  end
  local R = rseEntries(FE)
  if R then
    for _, e in ipairs(R._list) do
      if e.layer == "behind" and not e.hidden and e.sheet then
        local fw, fh = e.sheet.fw, e.sheet.fh
        captureDecal("decal", e.x - fw / 2, e.y - fh / 2, fw, fh, R.drawEntry, e, camX, camY)
      end
    end
  end
end

local function captureFront()
  local FE = Actors.module("src.core.game3.field_effects")
  if not FE then return end
  if FE.drawFrontAnim and type(FE._anims) == "table" then
    for _, anim in ipairs(FE._anims) do
      if anim.kind == "cut_grass_scatter" and anim.cx and anim.cy then
        standing(anim.cx * 16 + 8, anim.cy * 16 + 16, FE.drawFrontAnim, anim, camX, camY)
      elseif anim.kind == "deoxys_rock_destroy" and anim.state == "shatter" and anim.x and anim.y then
        standing(anim.x + 8, anim.y + 16, FE.drawFrontAnim, anim, camX, camY)
      end
    end
  end
  local R = rseEntries(FE)
  if R then
    for _, e in ipairs(R._list) do
      if e.layer == "front" and not e.hidden and e.sheet then
        standing(e.x, e.y + e.sheet.fh / 2, R.drawEntry, e, camX, camY)
      end
    end
  end
end

local OPTS = { actorsOnly = true, billboard = true }
local function noFlash() return nil end
local FieldView, Tilt = nil, nil

local function drawActors(game, vw, vh)
  captureSurf()
  captureGround()
  FieldView.draw(game, vw, vh, OPTS)
  captureFront()
end

local modules = {}
function Actors.module(name)
  local m = modules[name]
  if m then return m end
  local ok
  ok, m = pcall(require, name)
  if ok and type(m) == "table" then
    modules[name] = m
    return m
  end
  return nil
end

local liveGame = nil

local sizes = setmetatable({}, { __mode = "k" })

-- 3ds_port/src/voxel/voxel_entities.c:858
function Actors.footPad(data, w, h)
  for y = h - 1, 0, -1 do
    for x = 0, w - 1 do
      local _, _, _, a = data:getPixel(x, y)
      if a > 0 then return h - 1 - y end
    end
  end
  return 0
end

-- 3ds_port/src/voxel/voxel_entities.c:1127
function Actors.spriteSize(gid)
  local Ow = gid and Actors.module("src.core.game3.ow_sprites")
  local spr = Ow and Ow.peekDraw and Ow.peekDraw(gid)
  if not (spr and spr.width and spr.height) then return nil end
  local sz = sizes[spr]
  if not sz then
    local pad = 0
    if spr.imageData then
      local ok, p = pcall(Actors.footPad, spr.imageData, spr.width, spr.height)
      pad = ok and math.min(p, spr.height - 1) or 0
    end
    sz = { spr.width, spr.height - pad }
    sizes[spr] = sz
  end
  return sz[1], sz[2]
end

-- 3ds_port/src/voxel/voxel_entities.c:409
local want, wantN = {}, 0
local pairPool, pairList, pairN = {}, {}, 0

local function add(kind, px, py, elev, gid, sx, sz)
  wantN = wantN + 1
  local w = want[wantN]
  if not w then
    w = {}
    want[wantN] = w
  end
  w[1], w[2], w[3], w[4] = kind, px + 8, py + 16, elev
  w.pw, w.ph = Actors.spriteSize(gid)
  w.sx, w.sz, w.taken = sx, sz, nil
end

local function nearer(a, b) return a[1] < b[1] end

local function playerYOffset(Player)
  local yOff = Player.spriteYOffset or 0
  if yOff == 0 and Player.jumpSpriteY then yOff = Player.jumpSpriteY() or 0 end
  return yOff
end

local function identify()
  local Player = Actors.module("src.core.game3.player")
  local Objects = Actors.module("src.core.game3.objects")
  wantN = 0
  local yOff = 0
  if Player then
    yOff = playerYOffset(Player)
    local Ow = Actors.module("src.core.game3.ow_sprites")
    local gid = Ow and Ow.playerGraphicsId and liveGame and select(2, pcall(Ow.playerGraphicsId, liveGame))
    add("player", (Player.px or 0) + (Player.spriteXOffset or 0), (Player.py or 0) + yOff,
      Player.elevation, tonumber(gid), (Player.px or 0) + 8, (Player.py or 0) + 8)
  end
  if Objects and Objects.forDraw then
    local ok, objs = pcall(Objects.forDraw)
    if ok and type(objs) == "table" then
      local ballId = V.gen3("Snapshot").rse() and 59 or 92
      for _, eo in ipairs(objs) do
        local px, py = eo.px or (eo.cellX and eo.cellX * 16), eo.py or (eo.cellY and eo.cellY * 16)
        if px and py then
          local shadow = ballId == 59 and eo.graphicsId == 141
          add(shadow and "submarine" or eo.graphicsId == ballId and "ball" or "npc", px + (eo.raiseX or 0), py + (eo.raiseY or 0), eo.elevation or (eo.def and eo.def.elevation),
            eo.graphicsId, px + 8, py + 8)
        end
      end
    end
  end
  local n, np = wantN, 0
  for i = 1, count do
    local r = list[i]
    r.kind, r.lay, r.taken, r.pw, r.ph = nil, nil, nil, nil, nil
    if r.surf then
      r.kind, r.taken = "surf", true
    elseif r.fixed then
      r.kind, r.taken = r.fixed, true
    elseif r.card then
      r.kind, r.taken = "card", true
    else
      for k = 1, n do
        local w = want[k]
        local dx, dz = r.wx - w[2], r.wz - w[3]
        local d = dx * dx + dz * dz
        if d < 24 * 24 then
          np = np + 1
          local p = pairPool[np]
          if not p then
            p = {}
            pairPool[np] = p
          end
          p[1], p[2], p[3] = d + (w[1] == "player" and 0 or 0.5), i, k
          pairList[np] = p
        end
      end
    end
  end
  for q = pairN, np + 1, -1 do pairList[q] = nil end
  pairN = np
  table.sort(pairList, nearer)
  for q = 1, np do
    local r, w = list[pairList[q][2]], want[pairList[q][3]]
    if not r.taken and not w.taken then
      r.taken, w.taken = true, true
      r.kind, r.elevation, r.sx, r.sz, r.pw, r.ph = w[1], w[4], w.sx, w.sz, w.pw, w.ph
      if w[1] == "player" then
        -- 3ds_port/src/voxel/voxel_entities.c:3320
        r.rise, r.dz = (Player.surfing and Actors.waveLift + Actors.SURF_SEAT or 0) - yOff, -yOff
      end
    end
  end
  local Collision = Actors.module("src.core.game3.collision")
  for i = 1, count do
    local r = list[i]
    local cx, cy = (r.wx - 8) / 16, (r.wz - 32 + Actors.FEET_H) / 16
    if not r.taken and cx == math.floor(cx) and cy == math.floor(cy) and Collision and Collision.isGrass
      and Collision.isGrass(cx, cy) then
      r.kind, r.cx, r.cy, r.sx, r.sz = "grass", cx, cy, cx * 16 + 8, cy * 16 + 8
    end
  end
end

-- 3ds_port/src/voxel/voxel_entities.c:432
local UNDER_REACH = 12
local STEP4 = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }
function Actors.underDeck(P, x, z, fx, fz, elevation, elevAt)
  local E3ds = V.gen3("E3ds")
  local c = E3ds.cut(P, x, z)
  if not c or math.floor(c.sides / E3ds.THIN_DECK) % 2 ~= 1 or c.ground < 0 then return 0 end
  local g = E3ds.cell(P, x, z)
  local deck = g and g[13] / 16 or 0
  if deck - c.foot < 0.5 or elevAt(x, z) ~= 15 then return 0 end
  local best, under = UNDER_REACH + 1, false
  for d = 1, 4 do
    for k = 1, UNDER_REACH do
      if k >= best then break end
      local nx, nz = x + STEP4[d][1] * k, z + STEP4[d][2] * k
      local e = elevAt(nx, nz)
      if e ~= 15 then
        if e == elevation and e ~= nil then
          local ng = E3ds.cell(P, nx, nz)
          if nx >= 0 and nz >= 0 and nx < P.w and nz < P.h then
            best = k
            under = (ng and ng[13] / 16 or 0) < deck - 0.5
          end
        end
        break
      end
    end
  end
  local laid = P.under[z * 256 + x]
  if under and laid then return deck - E3ds.sample(laid.g, fx, fz) end
  return under and deck - c.foot or 0
end

local elevL, elevW, elevH = nil, 0, 0
local function elevAt(x, y)
  if x < 0 or y < 0 or x >= elevW or y >= elevH then return nil end
  local c = elevL.cells[y * elevL.width + x + 1]
  return c and c.elev
end

-- 3ds_port/src/voxel/voxel_entities.c:483
function Actors.deck(job, P, fx, fz, elevation)
  if type(elevation) ~= "number" then elevation = 0 end
  local snap = job and job.snap
  local Models = V.gen3("Models")
  local lift = snap and Models.deckAt(snap.key, fx, fz, elevation, snap) or nil
  if lift then return lift end
  if not P and snap and snap.indoor and snap.water then
    local x, z = math.floor(fx), math.floor(fz)
    local m = x >= 0 and z >= 0 and x < snap.W and z < snap.H and snap.mids[(z + snap.R) * snap.w + x + snap.R]
    if m and m >= 0 and snap.water[m % 1024] then return -Models.SUNK end
  end
  if not P then return nil end
  local def = liveGame and snap and liveGame.data.maps[snap.mapId]
  local L = def and def.midLayout
  if not L then return nil end
  elevL, elevW, elevH = L, L.trueWidth or L.width, L.trueHeight or L.height
  local x, z = math.floor(fx), math.floor(fz)
  local u = Actors.underDeck(P, x, z, fx, fz, elevation, elevAt)
  elevL = nil
  if u ~= 0 then return -u end
  return nil
end

-- 3ds_port/src/voxel/voxel_entities.c:1189
local CARD_CLEAR, PUSH_MAX, PUSH_HEIGHT, FACE_SLACK = 1 / 16, 0.5, 0.25, 1 / 256
Actors.HALF_W = 0.5

Actors.CARD_HEIGHT = 2
Actors.upright = true
Actors.STRIPS = 40
Actors.EDGE = 8
Actors.HEADROOM = 24

-- 3ds_port/src/voxel/voxel_entities.c:1191
function Actors.cardPush(P, cx, cz, halfW, height, base)
  if not P then return 0 end
  local E3ds = V.gen3("E3ds")
  local floor = math.floor
  local relief = false
  for y = floor(cz - height), floor(cz) do
    for x = floor(cx - halfW), floor(cx + halfW) do
      if not relief and E3ds.isSlope(E3ds.cell(P, x, y)) then relief = true end
    end
  end
  if not relief then return 0 end
  local feet, lean, worst = E3ds.liftAt(P, cx, cz, base), E3ds.LEAN, -1
  for i = -1, 1 do
    local x = cx + i * halfW * 0.75
    local dv = CARD_CLEAR
    while dv <= height do
      local over = (1 - lean) * (E3ds.liftAt(P, x, cz - dv, base) - feet) - dv
      if over > worst then worst = over end
      dv = dv + 2 * CARD_CLEAR
    end
  end
  return worst > -CARD_CLEAR and worst + CARD_CLEAR or 0
end

-- 3ds_port/src/voxel/voxel_entities.c:1244
function Actors.modelPush(snap, cx, cz, halfW)
  if not snap then return 0 end
  local y = math.floor(cz)
  local left, right = cx - halfW + CARD_CLEAR, cx + halfW - CARD_CLEAR
  local push = 0
  if snap.models then
    local Models = V.gen3("Models")
    for x = math.floor(left), math.floor(right) do
      local need = 0
      local front = Models.frontAt(snap.key, x, y, left, right, PUSH_HEIGHT, snap)
      -- 3ds_port/src/voxel/voxel_sprite_slots.c:143
      local faced = front and front + CARD_CLEAR > cz and front - cz <= PUSH_MAX + FACE_SLACK
      if faced then
        need = front - cz + CARD_CLEAR
      elseif Models.cellAt(snap.key, x, y, snap) then
        need = CARD_CLEAR
      end
      if need > push then push = need end
    end
  end
  if snap.indoor and not snap.e3ds then
    -- src/field_camera.c:265
    local fronts = V.gen3("RoomFixtures").fronts(snap)
    for x = math.floor(left), math.floor(right) do
      local list = fronts[y * 256 + x]
      for i = 1, list and #list or 0 do
        local f = list[i]
        local z = f[3]
        if f[1] < right and f[2] > left and z + CARD_CLEAR > cz and z - cz <= PUSH_MAX + FACE_SLACK then
          push = math.max(push, z - cz + CARD_CLEAR)
        end
      end
    end
  end
  return push
end

local vessels, vesselCount = {}, 0
local ow, spriteDraw, kinds
local hoenn = { [88] = "launch", [140] = "tidal" }
local kanto = { [108] = "ferry", [151] = "liner" }

local function notePose(gid, x, y, facing, phase, flip, opts)
  local fx, fy = x + 8 - camX, y + 16 - camY
  local idx = byPos[math.floor(fx * 4 + 0.5) * 65536 + math.floor(fy * 4 + 0.5)]
  local spr = idx and ow.getDraw and ow.getDraw(gid)
  if not spr then return end
  local r = list[idx]
  r.gid, r.facing, r.phase, r.flip = gid, facing, phase, flip
  r.frame, r.mirror = ow.pose(spr, facing, phase, flip, opts)
end

local function captureSprite(gid, x, y, cx, cy, facing, phase, flip, opts)
  local kind = kinds[gid]
  if not kind then
    if ActorCards.modeler then notePose(gid, x, y, facing, phase, flip, opts) end
    return spriteDraw(gid, x, y, cx, cy, facing, phase, flip, opts)
  end
  local spr = ow.getDraw(gid)
  if not spr then return true end
  local _, mirror = ow.pose(spr, facing, phase, flip, opts)
  local dx, dz = mirror and -1 or 1, 0
  if kind == "launch" and (facing == "up" or facing == "down") then
    dx, dz = 0, facing == "up" and 1 or -1
  end
  vesselCount = vesselCount + 1
  local boat = vessels[vesselCount] or {}
  vessels[vesselCount] = boat
  boat.kind, boat.texture, boat.dx, boat.dz = kind, spr.image, dx, dz
  boat.ax, boat.az, boat.y = x + 8, y + 16, 0
  -- data/maps/CinnabarIsland/scripts.inc:239
  if kind == "ferry" and require("src.core.game3.map").current == "FR_CINNABAR_ISLAND" then
    x = math.max(x, 25 * 16)
  end
  boat.x = x + 8 + (mirror and -1 or 1) * (spr.drawOffX or 0)
  boat.z = y + 16 + (spr.drawOffY or 0)
  return true
end

function Actors.capture(game, vw, vh, cx, cy)
  liveGame = game
  camX, camY = cx, cy
  viewW, viewH = tonumber(vw) or 240, tonumber(vh) or 160
  FieldView = FieldView or require("src.core.game3.field_view")
  Tilt = Tilt or require("src.render.Tilt")
  local G = love.graphics
  repeat
    count = 0
    overflow = false
    for k in pairs(byPos) do byPos[k] = nil end
    local c = ensureSheet()
    if not c then return 0 end
    local savedPoint, savedFlash = Tilt.groundPoint, FieldView.flashRadius
    Tilt.groundPoint = groundPoint
    FieldView.flashRadius = noFlash
    G.push("all")
    G.setCanvas(c)
    G.clear(0, 0, 0, 0)
    G.origin()
    G.setShader()
    vesselCount = 0
    ow = Actors.module("src.core.game3.ow_sprites")
    spriteDraw = ow and ow.draw
    if spriteDraw then
      kinds = V.gen3("Snapshot").rse() and hoenn or kanto
      ow.draw = captureSprite
    end
    ActorCards.active, capturing = Actors, true
    local ok, err = pcall(drawActors, game, vw, vh)
    ActorCards.active, capturing = nil, false
    if spriteDraw then ow.draw = spriteDraw end
    G.pop()
    Tilt.groundPoint, FieldView.flashRadius = savedPoint, savedFlash
    if not ok then error(err, 0) end
  until not (overflow and growSheet())
  if not sheet then
    count = 0
    return 0
  end
  for i = vesselCount + 1, #vessels do vessels[i] = nil end
  for i = count + 1, #list do list[i] = nil end
  identify()
  return count
end

-- 3ds_port/src/voxel/voxel_entities.c:3207
function Actors.grassLay(snap, x, y)
  local Trees = V.gen3("Trees")
  local t = snap and Trees.table(snap)
  if not t then return 0 end
  local R, w = snap.R or 0, snap.w
  local m = snap.mids and snap.mids[(y + R) * w + (x + R)]
  if not m or m < 0 then return 0 end
  local tier = Trees.tierOf(snap)
  if tier ~= "stack" and t.part(m) == Trees.GRASS then return false end
  -- 3ds_port/src/voxel/voxel_entities.c:3445
  if tier ~= "stack" and t.tuft(t.ground(m)) then return Actors.TUFT_HEIGHT end
  return 0
end

function Actors.waterAt(snapAt, wx, wz)
  local snap, x, y = nil, nil, nil
  if snapAt then snap, x, y = snapAt(wx, wz) end
  if not (snap and snap.water and snap.mids and x and y) then return false end
  local R = snap.R or 0
  local m = snap.mids[(y + R) * snap.w + x + R]
  return m ~= nil and m >= 0 and snap.water[m % 1024] and true or false
end

local floorMemo = {}
local function placeShown(Models, snap, p)
  if snap.modelSkip and snap.modelSkip[p.index] then return false end
  if p.model.drop then return false end
  if p.when == Models.NONE then return true end
  local x, y = p.x + p.whenX, p.y + p.whenY
  if x < 0 or y < 0 or x >= snap.W or y >= snap.H then return false end
  local m = snap.liveMids and snap.liveMids[y * 256 + x]
  if not m then
    m = snap.mids[(y + (snap.R or 0)) * snap.w + x + (snap.R or 0)]
    m = m and m >= 0 and m % 1024 or nil
  end
  return m == p.when
end

function Actors.modelFloor(snapAt, wx, wz)
  local snap, x, y = nil, nil, nil
  if snapAt then snap, x, y = snapAt(wx, wz) end
  if not (snap and snap.models and x and y) then return 0 end
  local Models = V.gen3("Models")
  if not Models.cellAt(snap.key, x, y, snap) then return 0 end
  local key = snap.modelKey or snap.key
  local memo = floorMemo[key]
  if not memo or memo.hash ~= snap.hash then
    memo = { hash = snap.hash, M = Models.parse(Models.blob(key)) or false }
    floorMemo[key] = memo
  end
  local id = y * 256 + x
  if memo[id] then return memo[id] end
  local M = memo.M
  local top = 0
  if M then
    local blob, u16, Q = M.blob, Models.u16, Models.POS_Q
    local function s16(o)
      local v = u16(blob, o)
      return (v >= 32768 and v - 65536 or v) / Q
    end
    for i = 1, #M.places do
      local p = M.places[i]
      local m = p.model
      local fx, fz = x + 0.5 - p.x, y + 0.5 - p.y
      if fx > 0 and fz > 0 and fx < m.w and fz < m.h and placeShown(Models, snap, p) then
        local mesh = m.mesh
        for q = 0, mesh.nq - 1 do
          local o = mesh.quads + q * 8
          local x0, x1, z0, z1, h, flat = math.huge, -math.huge, math.huge, -math.huge, nil, true
          for k = 0, 3 do
            local v = mesh.verts + u16(blob, o + k * 2) * 11
            local vx, vy, vz = s16(v), s16(v + 2), s16(v + 4)
            if h and vy ~= h then flat = false end
            h = h or vy
            x0, x1, z0, z1 = math.min(x0, vx), math.max(x1, vx), math.min(z0, vz), math.max(z1, vz)
          end
          if flat and h > top and h <= PUSH_HEIGHT and fx >= x0 and fx <= x1 and fz >= z0 and fz <= z1 then top = h end
        end
      end
    end
  end
  memo[id] = top * 16
  return memo[id]
end

function Actors.place(placeAt, snapAt)
  for i = 1, count do
    local r = list[i]
    local e = r.elevation
    if placeAt then
      local halfW, height = nil, nil
      local c = r.card
      if c then
        halfW, height = math.max(c.left, c.right) / 16, c.up / 16
      elseif r.kind ~= "grass" and r.kind ~= "ball" and r.kind ~= "surf" and not r.fixed then
        -- 3ds_port/src/voxel/voxel_entities.c:1819
        halfW = r.pw and r.pw / 32 or Actors.HALF_W
        height = r.ph and r.ph / 16 or Actors.CARD_HEIGHT
      end
      r.gy, r.gz = placeAt(r.sx or r.wx, r.sz or (r.wz - 1), e or 0, halfW, height)
    else
      r.gy, r.gz = 0, 0
    end
    for j = 1, vesselCount do
      local boat = vessels[j]
      if r.wx == boat.ax and r.wz == boat.az then
        boat.y = r.gy + 1.5
        if r.kind ~= "player" then r.kind, r.lay = "ship", false end
      end
    end
    if r.kind == "submarine" then
      r.lay, r.cy = 0, (r.wz - 16) / 16
      r.gy = r.gy + 1
    elseif r.kind == "surf" then
      r.lay, r.cy = 0, (r.wz - 16) / 16
      r.gz = (r.gz or 0) - Actors.SURF_NORTH
    elseif r.kind == "decal" then
      r.lay, r.cy = 0, (r.wz - 16) / 16
      r.rise = (Actors.waterAt(snapAt, r.sx, r.sz) and Actors.waveLift or 0) + Actors.modelFloor(snapAt, r.sx, r.sz)
    elseif r.kind == "player" then
      local Player = Actors.module("src.core.game3.player")
      if Player and Player.flyRide then r.lay = false end
    elseif r.kind == "ball" then
      r.lay = false
      if snapAt then
        local snap, x, y = snapAt(r.sx, r.sz)
        local key = snap and (snap.modelKey or snap.key)
        if y == 4 and x >= 8 and x <= 10 then
          if key == "02b6d52993efccf9a2f12fba5aab1a8b" then r.gy, r.gz = 6, 10 end
          if key == "2360b3e26643d16590ca37780f1884c4" then r.gy, r.gz = 8, 9 end
        elseif key == "a054ffb84f534532f534533901a437f5" and (x == 4 or x == 5) and y == 3 then
          r.gy, r.gz = 8, 6
        elseif key == "e4da0476e46ab528f157125657430dd4" and x == 7 and y == 3 then
          r.gy, r.gz = 6, 5.5
        end
      end
    end
    if r.kind == "grass" and snapAt then
      local snap, lx, ly = snapAt(r.sx, r.sz)
      r.lay = Actors.grassLay(snap, lx, ly)
    end
  end
  local blob = count > 0 and list[1].kind == "surf" and list[1]
  if blob then
    local _, rider = Actors.player()
    if rider then blob.gz = (rider.gz or 0) - Actors.SURF_NORTH end
  end
  if vesselCount > 0 then
    local _, player = Actors.player()
    V.require("Ships").place(vessels, player)
  end
  if ActorCards.modeler then Actors.askModels() end
end

local function modelled(r)
  return r.models ~= nil and (r.kind == "player" or r.kind == "npc")
end

function Actors.askModels()
  local q = ActorCards.pose
  local now = love.timer and love.timer.getTime() or 0
  for i = 1, count do
    local r = list[i]
    r.models = nil
    if r.gid and (r.kind == "player" or r.kind == "npc") and r.lay ~= false then
      q.gen, q.kind, q.id, q.def, q.sprite = 3, r.kind, r.gid, nil, nil
      q.frame, q.mirror, q.facing, q.phase, q.flip = r.frame, r.mirror, r.facing, r.phase, r.flip
      q.x, q.y, q.z = r.wx, r.gy + (r.rise or 0), r.wz + (r.dz or 0) - 8 + (r.gz or r.gy)
      q.isPlayer, q.entity, q.colors, q.time = r.kind == "player", nil, nil, now
      r.modelBuf = r.modelBuf or {}
      r.models = ActorCards.model(r.modelBuf)
    end
  end
end

local function unchanged(a, eye)
  if sig.n ~= count or sig.a ~= a or sig.mesh ~= mesh or sig.rows ~= Actors.ROWS then return false end
  if eye then
    if sig.ex ~= eye[1] or sig.ey ~= eye[2] or sig.ez ~= eye[3] then return false end
  elseif sig.ex ~= nil then
    return false
  end
  for i = 1, count do
    local r, s = list[i], sig[i]
    if s[1] ~= r.wx or s[2] ~= r.wz or s[3] ~= r.gy or s[4] ~= r.gz or s[5] ~= r.lay or s[6] ~= r.pw
      or s[7] ~= r.ph or s[8] ~= r.cy or s[9] ~= r.rise or s[10] ~= r.dz or s[20] ~= modelled(r) then
      return false
    end
    local c = r.card
    if s[11] ~= (c and c.image) or c and (s[12] ~= c.u0 or s[13] ~= c.u1 or s[14] ~= c.v0
      or s[15] ~= c.v1 or s[16] ~= c.left or s[17] ~= c.right or s[18] ~= c.up or s[19] ~= c.down) then
      return false
    end
  end
  return true
end

local function remember(a, eye)
  sig.n, sig.a, sig.mesh, sig.rows = count, a, mesh, Actors.ROWS
  if eye then
    sig.ex, sig.ey, sig.ez = eye[1], eye[2], eye[3]
  else
    sig.ex, sig.ey, sig.ez = nil, nil, nil
  end
  for i = 1, count do
    local r = list[i]
    local s = sig[i]
    if not s then
      s = {}
      sig[i] = s
    end
    s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8] = r.wx, r.wz, r.gy, r.gz, r.lay, r.pw, r.ph, r.cy
    s[9], s[10], s[20] = r.rise, r.dz, modelled(r)
    local c = r.card
    s[11] = c and c.image
    if c then
      s[12], s[13], s[14], s[15] = c.u0, c.u1, c.v0, c.v1
      s[16], s[17], s[18], s[19] = c.left, c.right, c.up, c.down
    end
  end
end

function Actors.build()
  cards = 0
  if count == 0 then
    sig.n = -1
    quads = 0
    return nil, 0
  end
  local SW, SH = Actors.SLOT_W, Actors.SLOT_H
  local up, down = Actors.FOOT_Y, SH - Actors.FOOT_Y
  local abs, min, ceil, max = math.abs, math.min, math.ceil, math.max
  local q = 0
  for i = 1, count do
    local r = list[i]
    local c = r.card
    if modelled(r) then
      r.q0, r.qn, r.rps, r.rtop = q, 0, 4, 0
    elseif c then
      cards = cards + 1
      r.q0, r.qn = q, min(Actors.STRIPS, max(1, ceil((c.up + c.down) / 4)))
    else
      local rps = (r.pw or 16) > 16 and 2 or 4
      local rtop = max(0, up - ceil(((r.ph or 32) + Actors.HEADROOM) / rps) * rps)
      local nq = min(Actors.STRIPS, ceil((SH - rtop) / rps))
      r.q0, r.qn, r.rps, r.rtop = q, nq, rps, rtop
    end
    q = q + r.qn
  end
  local m = ensureMesh(max(q, 1))
  if not m then
    sig.n = -1
    quads = 0
    return nil, 0
  end
  quads = q
  local a = max(VoxelScene.spriteLean or Voxel.angle, 0.05)
  local eye = Actors.upright and Voxel3D.eye or nil
  if unchanged(a, eye) then
    m:setDrawRange(1, max(q, 1) * 6)
    return m, count
  end
  local uy, uz = math.sin(a), -math.cos(a)
  local TW, TH = Actors.COLS * SW, Actors.ROWS * SH
  local ex, ey, ez3 = nil, nil, nil
  if eye then ex, ey, ez3 = eye[1], eye[2], eye[3] end
  for i = 1, count do
    local r = list[i]
    local s = i - 1
    local col, row = s % Actors.COLS, math.floor(s / Actors.COLS)
    local u0, u1 = (col * SW) / TW, ((col + 1) * SW) / TW
    local v0, v1 = (row * SH) / TH, ((row + 1) * SH) / TH
    local c = r.card
    local rup, rdown = up, down
    if c then v0, v1, rup, rdown = c.v0, c.v1, c.up, c.down end
    local by, bz = r.gy + (r.rise or 0), r.wz + (r.dz or 0) - 8 + (r.gz or r.gy)
    local ty, tz = by + uy * rup, bz + uz * rup
    local dy, dz = by - uy * rdown, bz - uz * rdown
    if r.lay == false then
      ty, tz, dy, dz = -1e4, 0, -1e4, 0
    elseif r.lay then
      -- 3ds_port/src/voxel/voxel_entities.c:1917
      local south, k = r.cy * 16 + 16, r.lay
      local back = 1 - k * (1 - V.gen3("E3ds").LEAN)
      local lift = r.gy + (r.rise or 0) + Actors.DECAL_LIFT * 16
      local ht, hb = south - (r.wz - up), south - (r.wz + down)
      ty, tz = lift + ht * k, south + (r.gz or 0) - ht * back
      dy, dz = lift + hb * k, south + (r.gz or 0) - hb * back
    end
    local stand = r.lay == nil and eye
    local half = min(Actors.FOOT_X, (r.pw or 16) / 2 + Actors.EDGE)
    local xa, xb = r.wx - half, r.wx + half
    local ua = u0 + (u1 - u0) * (Actors.FOOT_X - half) / SW
    local ub = u0 + (u1 - u0) * (Actors.FOOT_X + half) / SW
    if c then xa, xb, ua, ub = r.wx - c.left, r.wx + c.right, c.u0, c.u1 end
    local rps, rtop, q0, qn = r.rps, r.rtop, r.q0, r.qn
    local pxl, pxr, py, pz, pv
    for k = 0, qn do
      local t = c and k / qn or min(rtop + k * rps, SH) / SH
      local xl, xr = xa, xb
      local y, z = ty + (dy - ty) * t, tz + (dz - tz) * t
      if stand then
        -- 3ds_port/src/voxel/voxel_entities.c:1840
        local ez = ez3 - z
        if abs(ez) > 1e-6 then
          local f = (bz - z) / ez
          xl, xr, y, z = xa + f * (ex - xa), xb + f * (ex - xb), y + f * (ey - y), bz
        end
      end
      local v = v0 + (v1 - v0) * t
      if k > 0 then
        local b = (q0 + k - 1) * 4
        local p = verts[b + 1]
        p[1], p[2], p[3], p[4], p[5] = pxl, py, pz, ua, pv
        p = verts[b + 2]
        p[1], p[2], p[3], p[4], p[5] = pxr, py, pz, ub, pv
        p = verts[b + 3]
        p[1], p[2], p[3], p[4], p[5] = xr, y, z, ub, v
        p = verts[b + 4]
        p[1], p[2], p[3], p[4], p[5] = xl, y, z, ua, v
      end
      pxl, pxr, py, pz, pv = xl, xr, y, z, v
    end
  end
  remember(a, eye)
  m:setVertices(verts, 1, max(q, 1) * 4)
  m:setDrawRange(1, max(q, 1) * 6)
  return m, count
end

function Actors.records() return list, count, camX, camY end
function Actors.texture() return sheet end
function Actors.count() return count end
function Actors.quads() return quads end

function Actors.player()
  for i = 1, count do
    local r = list[i]
    if r.kind == "player" then return i, r end
  end
  return nil
end

local runs = {}
local function drawWithCards(m, pull)
  local n, first = 0, nil
  for i = 1, count + 1 do
    local r = i <= count and list[i] or nil
    if r and not r.card and not modelled(r) then
      first = first or r.q0
    elseif first then
      runs[n * 2 + 1], runs[n * 2 + 2] = first * 6 + 1, ((r and r.q0 or quads) - first) * 6
      n, first = n + 1, nil
    end
  end
  if n > 0 then Voxel3D.drawRanges(runs, n, m, sheet, nil, pull) end
  for i = 1, count do
    local r = list[i]
    if r.card then
      runs[1], runs[2] = r.q0 * 6 + 1, r.qn * 6
      Voxel3D.drawRanges(runs, 1, m, r.card.image, nil, pull)
    end
  end
  m:setDrawRange(1, quads * 6)
end

function Actors.draw(pull)
  if vesselCount > 0 then
    local _, player = Actors.player()
    V.require("Ships").actors(vessels, player)
  end
  local m, n = Actors.build()
  if not m then return 0 end
  if quads > 0 and cards > 0 then
    drawWithCards(m, pull)
  elseif quads > 0 then
    Voxel3D.draw(m, sheet, nil, pull)
  end
  local balls = 0
  for i = 1, n do
    local r = list[i]
    if modelled(r) then
      ActorCards.drawModels(r.models, pull)
    elseif r.kind == "ball" then
      V.gen3("Balls").field(r.wx, r.gy, r.wz - 8 + r.gz)
      balls = balls + 1
    end
  end
  return n, balls
end

function Actors.drawGhost(pull)
  local sheetOk = mesh and quads > 0
  local first, calls = nil, 0
  for i = 1, count + 1 do
    local r = i <= count and list[i]
    if r and modelled(r) then
      if first and sheetOk then
        if calls == 0 then Voxel3D.beginGhost(Actors.XRAY_COLOR, Actors.XRAY_ALPHA) end
        mesh:setDrawRange(first * 6 + 1, (r.q0 - first) * 6)
        Voxel3D.draw(mesh, sheet, nil, pull)
        calls = calls + 1
      end
      first = nil
      if calls == 0 then Voxel3D.beginGhost(Actors.XRAY_COLOR, Actors.XRAY_ALPHA) end
      ActorCards.drawModels(r.models, r.models.xray)
      calls = calls + 1
    elseif sheetOk then
      if r and (r.kind == "player" or r.kind == "npc") then
        first = first or r.q0
      elseif first then
        if calls == 0 then Voxel3D.beginGhost(Actors.XRAY_COLOR, Actors.XRAY_ALPHA) end
        mesh:setDrawRange(first * 6 + 1, ((r and r.q0 or quads) - first) * 6)
        Voxel3D.draw(mesh, sheet, nil, pull)
        first, calls = nil, calls + 1
      end
      if r and r.card then
        if calls == 0 then Voxel3D.beginGhost(Actors.XRAY_COLOR, Actors.XRAY_ALPHA) end
        mesh:setDrawRange(r.q0 * 6 + 1, r.qn * 6)
        Voxel3D.draw(mesh, r.card.image, nil, pull)
        calls = calls + 1
      end
    end
  end
  if calls > 0 then
    Voxel3D.endGhost()
    if sheetOk then mesh:setDrawRange(1, quads * 6) end
  end
  return calls
end

function Actors.blobs()
  SpriteBillboards.blobBegin()
  local eps = Voxel3D.BLOB_EPS
  for i = 1, count do
    local r = list[i]
    local shadow = r.kind == "player" or r.kind == "npc" or r.kind == "ball" or r.kind == "card" and r.card.shadow
    if shadow and not (modelled(r) and not r.models.shadow) then
      local x, z = Voxel3D.blobPosition(r.wx - 8, r.wz - 16)
      SpriteBillboards.blobAdd(x + 8, r.gy + eps, z + 8 + (r.gz or r.gy))
    end
  end
  return SpriteBillboards.blobMesh()
end

function Actors.invalidate()
  vessels, vesselCount = {}, 0
  if sheet and sheet.release then pcall(sheet.release, sheet) end
  if mesh and mesh.release then pcall(mesh.release, mesh) end
  sheet, mesh, verts, cap = nil, nil, nil, 0
  count = 0
  sig.n = -1
  for k in pairs(modules) do modules[k] = nil end
end

return Actors
