local V = ...

local E3ds = V.gen3("E3ds")

local Models = {}

Models.FORMAT = 1
Models.OWN_GROUND = 0xFFFF
Models.NONE = 0xFFFF
Models.POS_Q = 512
Models.UV_Q = 32
Models.STACK_DENSITY = 32
Models.STACK_MIN_TOP = 0.25
Models.SUNK = 4 / 16

local byte, floor = string.byte, math.floor
local LEAN = E3ds.LEAN

local function u16(s, o)
  local a, b = byte(s, o + 1, o + 2)
  return a + b * 256
end
local function s16(s, o)
  local v = u16(s, o)
  return v >= 32768 and v - 65536 or v
end
local function s8(s, o)
  local v = byte(s, o + 1)
  return v >= 128 and v - 256 or v
end
local function u32(s, o)
  local a, b, c, d = byte(s, o + 1, o + 4)
  return a + b * 256 + c * 65536 + d * 16777216
end
Models.u16 = u16

local blobs, order = {}, {}

function Models.blob(key)
  if not key then return nil end
  local hit = blobs[key]
  if hit ~= nil then return hit or nil end
  local raw = V.read("gen3/e3ds/" .. key .. ".models.bin")
  local data = false
  if raw then
    local ok, out = pcall(love.data.decompress, "string", "zlib", raw)
    if ok and type(out) == "string" and out:sub(1, 4) == "SV3M" and u16(out, 4) == Models.FORMAT then data = out end
  end
  blobs[key] = data
  order[#order + 1] = key
  while #order > 16 do blobs[table.remove(order, 1)] = nil end
  return data or nil
end

local function sections(blob)
  local sec = {}
  local o = 12
  while o + 8 <= #blob do
    sec[blob:sub(o + 1, o + 4)] = o + 8
    o = o + 8 + u32(blob, o + 4)
  end
  return sec
end

function Models.pageOf(blob)
  if type(blob) ~= "string" then return nil end
  local at = sections(blob).PAGE
  if not at then return nil end
  return u16(blob, at), u16(blob, at + 2), at + 4, at + 4 + u32(blob, at - 4) - 4
end

local function readMesh(blob, o)
  local nv = u16(blob, o)
  o = o + 2
  local mesh = { verts = o, nv = nv }
  o = o + nv * 11
  mesh.nq = u16(blob, o)
  mesh.quads = o + 2
  o = o + 2 + mesh.nq * 8
  mesh.nt = u16(blob, o)
  mesh.tris = o + 2
  o = o + 2 + mesh.nt * 6
  return mesh, o
end

function Models.parse(blob)
  if type(blob) ~= "string" or blob:sub(1, 4) ~= "SV3M" then return nil end
  local M = { blob = blob, w = u16(blob, 8), h = u16(blob, 10), models = {}, places = {}, masks = {},
    variants = {}, decks = {} }
  local sec = sections(blob)
  if sec.PAGE then M.pageW, M.pageH = u16(blob, sec.PAGE), u16(blob, sec.PAGE + 2) end
  local o = sec.MODL
  if o then
    local n = u16(blob, o)
    o = o + 2
    for i = 1, n do
      local w, h = byte(blob, o + 1, o + 2)
      local m = { w = w, h = h, ground = u16(blob, o + 2), static = byte(blob, o + 5) % 2 == 1,
        span = floor(byte(blob, o + 5) / 2) % 2 == 1, walkUnder = floor(byte(blob, o + 5) / 4) % 2 == 1, top = 0 }
      o = o + 5
      local cells = w * h
      m.heights = o
      for c = 0, cells - 1 do
        local v = byte(blob, o + c + 1)
        if v ~= 255 and v / 16 > m.top then m.top = v / 16 end
      end
      o = o + cells
      m.foot = o
      o = o + 2 * cells
      m.quarters = o
      o = o + cells
      if m.span then
        m.ax, m.ay, m.bx, m.by = s8(blob, o), s8(blob, o + 1), s8(blob, o + 2), s8(blob, o + 3)
        m.x0, m.x1 = s16(blob, o + 4) / 16, s16(blob, o + 6) / 16
        o = o + 8
      end
      m.mesh, o = readMesh(blob, o)
      M.models[i] = m
    end
  end
  o = sec.PLAC
  if o then
    local n = u16(blob, o)
    o = o + 2
    for i = 1, n do
      local p = { model = M.models[u16(blob, o) + 1], ox = s16(blob, o + 2), oy = s16(blob, o + 4),
        x = s16(blob, o + 6), y = s16(blob, o + 8), ground = u16(blob, o + 10), when = u16(blob, o + 12),
        whenX = byte(blob, o + 15), whenY = byte(blob, o + 16), index = i }
      p.patch, o = readMesh(blob, o + 16)
      M.places[i] = p
    end
  end
  o = sec.MASK
  if o then
    for i = 0, u16(blob, o) - 1 do M.masks[i] = o + 2 + 32 * i end
  end
  o = sec.VARI
  if o then
    for i = 0, u16(blob, o) - 1 do
      local at = o + 2 + 3 * i
      M.variants[u16(blob, at) * 16 + byte(blob, at + 3)] = true
    end
  end
  o = sec.DECK
  if o then
    for i = 0, u16(blob, o) - 1 do
      local at = o + 2 + 5 * i
      local x, y, t, b, e = byte(blob, at + 1, at + 5)
      M.decks[y * 256 + x] = { t, b, e }
    end
  end
  o = sec.CARD
  M.cards = 0
  if o then
    for i = 0, u16(blob, o) - 1 do
      local m = M.models[u16(blob, o + 2 + 4 * i) + 1]
      if m then
        m.cards = m.cards or {}
        m.cards[u16(blob, o + 4 + 4 * i)] = true
        M.cards = M.cards + 1
      end
    end
  end
  return M
end

function Models.cardSink()
  local buf, n = {}, 0
  local sink = {}
  function sink.pushRaw(x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4,
                        u1, v1, u2, v2, u3, v3, u4, v4, s1, s2, s3, s4)
    buf[n + 1], buf[n + 2], buf[n + 3], buf[n + 4], buf[n + 5], buf[n + 6] = x1, y1, z1, u1, v1, s1
    buf[n + 7], buf[n + 8], buf[n + 9], buf[n + 10], buf[n + 11], buf[n + 12] = x2, y2, z2, u2, v2, s2
    buf[n + 13], buf[n + 14], buf[n + 15], buf[n + 16], buf[n + 17], buf[n + 18] = x3, y3, z3, u3, v3, s3
    buf[n + 19], buf[n + 20], buf[n + 21], buf[n + 22], buf[n + 23], buf[n + 24] = x4, y4, z4, u4, v4, s4
    n = n + 24
  end
  function sink.finish() return n > 0 and buf or nil end
  return sink
end

local sqrt, abs = math.sqrt, math.abs

Models.CARD_STRIPS = 6
Models.CARD_CELL = 16

local function cardEdge(src, o)
  local k, low = 0, math.huge
  for c = 0, 3 do
    local edge = src[o + c * 6 + 2] + src[o + ((c + 1) % 4) * 6 + 2]
    if edge < low then low, k = edge, c end
  end
  local a, b = o + k * 6, o + ((k + 1) % 4) * 6
  return a, b, o + ((k + 2) % 4) * 6, o + ((k + 3) % 4) * 6
end

local function cardCols(src, a, b)
  local dx, dz = src[b + 1] - src[a + 1], src[b + 3] - src[a + 3]
  return math.max(1, math.ceil(sqrt(dx * dx + dz * dz) / Models.CARD_CELL - 1e-6))
end

function Models.cardQuads(src)
  local n = 0
  for o = 0, #src - 24, 24 do
    local a, b = cardEdge(src, o)
    n = n + cardCols(src, a, b) * Models.CARD_STRIPS
  end
  return n
end

local function cardPoint(src, a, b, c, d, s, t, fy, uy, uz, ex, ey, ez, p)
  local w00, w10, w11, w01 = (1 - s) * (1 - t), s * (1 - t), s * t, (1 - s) * t
  local x = src[a + 1] * w00 + src[b + 1] * w10 + src[c + 1] * w11 + src[d + 1] * w01
  local y = src[a + 2] * w00 + src[b + 2] * w10 + src[c + 2] * w11 + src[d + 2] * w01
  local z = src[a + 3] * w00 + src[b + 3] * w10 + src[c + 3] * w11 + src[d + 3] * w01
  local h = y - fy
  if h > 0 then
    local ly, lz = fy + h * uy, z + h * uz
    local e = ez - lz
    if abs(e) > 1e-6 then
      local f = (z - lz) / e
      x, y = x + f * (ex - x), ly + f * (ey - ly)
    end
  end
  p[1], p[2], p[3] = x, y, z
  p[4] = src[a + 4] * w00 + src[b + 4] * w10 + src[c + 4] * w11 + src[d + 4] * w01
  p[5] = src[a + 5] * w00 + src[b + 5] * w10 + src[c + 5] * w11 + src[d + 5] * w01
  p[6] = src[a + 6] * w00 + src[b + 6] * w10 + src[c + 6] * w11 + src[d + 6] * w01
end

-- 3ds_port/src/voxel/voxel_entities.c:1840
function Models.leanCards(src, eye, focus, ox, oy, oz, out)
  local ex, ey, ez = eye[1] - ox, eye[2] - oy, eye[3] - oz
  local vy, vz = focus[2] - eye[2], focus[3] - eye[3]
  local len = sqrt(vy * vy + vz * vz)
  if len < 1e-6 then return false end
  local uy, uz = -vz / len, vy / len
  local S = Models.CARD_STRIPS
  local n = 0
  for o = 0, #src - 24, 24 do
    local fy = src[o + 2]
    for c = 6, 18, 6 do
      if src[o + c + 2] < fy then fy = src[o + c + 2] end
    end
    local a, b, c, d = cardEdge(src, o)
    local C = cardCols(src, a, b)
    for j = 0, S - 1 do
      local t0, t1 = j / S, (j + 1) / S
      for i = 0, C - 1 do
        local s0, s1 = i / C, (i + 1) / C
        cardPoint(src, a, b, c, d, s0, t0, fy, uy, uz, ex, ey, ez, out[n + 1])
        cardPoint(src, a, b, c, d, s1, t0, fy, uy, uz, ex, ey, ez, out[n + 2])
        cardPoint(src, a, b, c, d, s1, t1, fy, uy, uz, ex, ey, ez, out[n + 3])
        cardPoint(src, a, b, c, d, s0, t1, fy, uy, uz, ex, ey, ez, out[n + 4])
        n = n + 4
      end
    end
  end
  return true
end

local function midOf(snap, x, y)
  if x < 0 or y < 0 or x >= snap.W or y >= snap.H then return nil end
  local o = snap.liveMids and snap.liveMids[y * 256 + x]
  if o then return o end
  local m = snap.mids[(y + snap.R) * snap.w + (x + snap.R)]
  return m and m >= 0 and m % 1024 or nil
end

-- 3ds_port/src/voxel/voxel_building.c:1122
local function live(snap, p)
  if snap.modelSkip and snap.modelSkip[p.index] then return false end
  return p.when == Models.NONE or midOf(snap, p.x + p.whenX, p.y + p.whenY) == p.when
end

local function kept(M, snap)
  if snap.modelTier ~= "stack" then return end
  for _, m in ipairs(M.models) do
    local cells = 0
    for c = 0, m.w * m.h - 1 do
      if byte(M.blob, m.heights + c + 1) ~= 255 then cells = cells + 1 end
    end
    m.drop = cells == 0 or (m.top < Models.STACK_MIN_TOP and not m.walkUnder) or (m.mesh.nq + m.mesh.nt) / cells > Models.STACK_DENSITY
  end
end

local function grid(M, snap)
  kept(M, snap)
  local cells = {}
  for i = 1, #M.places do
    local p = M.places[i]
    local m = p.model
    if live(snap, p) and not m.drop then
      for cy = 0, m.h - 1 do
        for cx = 0, m.w - 1 do
          local x, y = p.x + cx, p.y + cy
          local k = cy * m.w + cx
          if x >= 0 and y >= 0 and x < snap.W and y < snap.H and byte(M.blob, m.heights + k + 1) ~= 255 then
            local key = y * 256 + x
            if not cells[key] then cells[key] = { p, k } end
          end
        end
      end
    end
  end
  return cells
end

local function variantKey(mid, q) return "mvar" .. mid .. "_" .. q end

local DECAL_Y = 1 / 16
local EPS_CELL = 1 / 32

local function decals(M, m)
  if m.decals then return m.decals end
  local blob, mesh, set = M.blob, m.mesh, {}
  local function vert(i)
    local o = mesh.verts + i * 11
    return s16(blob, o) / Models.POS_Q, s16(blob, o + 2) / Models.POS_Q, s16(blob, o + 4) / Models.POS_Q
  end
  local function cover(ids)
    local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
    for _, i in ipairs(ids) do
      local x, y, z = vert(i)
      if y < -DECAL_Y or y > DECAL_Y then return end
      x0, x1, z0, z1 = math.min(x0, x), math.max(x1, x), math.min(z0, z), math.max(z1, z)
    end
    for cy = math.max(0, floor(z0)), math.min(m.h - 1, floor(z1)) do
      for cx = math.max(0, floor(x0)), math.min(m.w - 1, floor(x1)) do
        if cx >= x0 - EPS_CELL and cx + 1 <= x1 + EPS_CELL and cy >= z0 - EPS_CELL and cy + 1 <= z1 + EPS_CELL then set[cy * m.w + cx] = true end
      end
    end
  end
  for q = 0, mesh.nq - 1 do
    local o = mesh.quads + q * 8
    cover({ u16(blob, o), u16(blob, o + 2), u16(blob, o + 4), u16(blob, o + 6) })
  end
  m.decals = set
  return set
end

local RUGS = {
  building__brendans_mays_house = {
    [0x2A1] = { 0x219, 0x21A, 0x21B, 0x21C, 0x221, 0x222, 0x223, 0x224 },
    [0x2A4] = { 0x2B9, 0x2BA, 0x2C0, 0x2C1, 0x2C2, 0x2C3 },
    [0x22E] = { 0x248, 0x249, 0x24A },
    [0x2B8] = { 0x2B1, 0x2B2, 0x2B3 },
  },
}
local rugOf = {}
for pair, rugs in pairs(RUGS) do
  rugOf[pair] = {}
  for rug, mids in pairs(rugs) do
    for _, mid in ipairs(mids) do rugOf[pair][mid] = rug end
  end
end

local RUG_EDGES = { [0x22E] = true, [0x2B8] = true }
local function onRugEdge(snap, p)
  local rugs = rugOf[snap.pair]
  if not rugs then return false end
  local y = p.y + p.model.h - 1
  for x = p.x, p.x + p.model.w - 1 do
    if RUG_EDGES[rugs[midOf(snap, x, y)]] then return true end
  end
  return false
end

-- 3ds_port/src/voxel/voxel_building.c:1477
local function groundOf(M, snap, x, y, hit)
  local p, k = hit[1], hit[2]
  local m = p.model
  local h, q = byte(M.blob, m.heights + k + 1), byte(M.blob, m.quarters + k + 1)
  local own = midOf(snap, x, y)
  local rugs = rugOf[snap.pair]
  if rugs and rugs[own] then return rugs[own] end
  local variant = own and q ~= 0 and M.variants[own * 16 + q]
  if snap.rse == true and h ~= 0 and p.ground ~= Models.OWN_GROUND then return p.ground end
  if own and snap.indoor and snap.rse ~= true and h == 0 and q == 0 and x > 0
    and decals(M, m)[k] then return own end
  if p.ground ~= Models.OWN_GROUND and not (q ~= 0 and (h == 0 or variant)) then return p.ground end
  if variant then return variantKey(own, q), own end
  return own
end

function Models.extras(snap, extras, extraOf)
  local M = snap.models and Models.parse(snap.models)
  if not M then return end
  local cells = grid(M, snap)
  local keys = {}
  for key in pairs(cells) do keys[#keys + 1] = key end
  table.sort(keys)
  for _, key in ipairs(keys) do
    local hit = cells[key]
    local x, y = key % 256, floor(key / 256)
    local g, own = groundOf(M, snap, x, y, hit)
    if type(g) == "string" and not extraOf[g] then
      local m = hit[1].model
      extras[#extras + 1] = { kind = "variant", mid = own, quarters = byte(M.blob, m.quarters + hit[2] + 1) }
      extraOf[g] = #extras
    end
  end
end

local function deckAt(M, fx, fz, elevation)
  local x, y = floor(fx), floor(fz)
  if x < 0 or y < 0 or x > 255 or y > 255 then return nil end
  local d = M.decks[y * 256 + x]
  if not d then return nil end
  if d[3] ~= 0 and d[3] ~= elevation then return nil end
  local f = fz - y
  return (d[1] + (d[2] - d[1]) * f) / 16
end
Models.deckOf = deckAt

local mains, mainOrder, frontMemo, cellMemo = {}, {}, {}, {}

local function mainOf(key)
  local M = mains[key]
  if M == nil then
    M = Models.parse(Models.blob(key)) or false
    mains[key] = M
    mainOrder[#mainOrder + 1] = key
    while #mainOrder > 4 do
      local old = table.remove(mainOrder, 1)
      mains[old], frontMemo[old], cellMemo[old] = nil, nil, nil
    end
  end
  return M
end

local function shown(M, snap, p)
  if not snap then return true end
  kept(M, snap)
  return live(snap, p) and not p.model.drop
end

local function covered(M, snap, x, y)
  for i = 1, #M.places do
    local p = M.places[i]
    local m = p.model
    if x >= p.x and y >= p.y and x < p.x + m.w and y < p.y + m.h and shown(M, snap, p) then return true end
  end
  return false
end

-- 3ds_port/src/voxel/voxel_building.c:1477
function Models.cellAt(key, x, y, snap)
  if not key or (snap and not snap.models) then return false end
  local M = mainOf(snap and snap.modelKey or key)
  if not M then return false end
  local hash = snap and snap.hash or "-"
  local memo = cellMemo[key]
  if not memo or memo.hash ~= hash then
    memo = { hash = hash }
    cellMemo[key] = memo
  end
  local id = y * 256 + x
  local hit = memo[id]
  if hit ~= nil then return hit end
  hit = false
  for i = 1, #M.places do
    local p = M.places[i]
    local m = p.model
    local lx, ly = x - p.x, y - p.y
    if lx >= 0 and ly >= 0 and lx < m.w and ly < m.h and byte(M.blob, m.heights + ly * m.w + lx + 1) ~= 255
      and shown(M, snap, p) then
      hit = true
      break
    end
  end
  memo[id] = hit
  return hit
end

function Models.solidAt(key, x, y, snap)
  if not key or (snap and not snap.models) then return false end
  local M = mainOf(snap and snap.modelKey or key)
  if not M then return false end
  for i = 1, #M.places do
    local p = M.places[i]
    local m = p.model
    local lx, ly = x - p.x, y - p.y
    if lx >= 0 and ly >= 0 and lx < m.w and ly < m.h and byte(M.blob, m.heights + ly * m.w + lx + 1) ~= 255
      and (m.mesh.nq + m.mesh.nt > 0 or p.patch.nq + p.patch.nt > 0) and shown(M, snap, p) then
      return true
    end
  end
  return false
end

function Models.deckAt(key, fx, fz, elevation, snap)
  if not key or (snap and not snap.models) then return nil end
  local M = mainOf(snap and snap.modelKey or key)
  if not M then return nil end
  local lift = deckAt(M, fx, fz, elevation or 0)
  if lift and snap and not covered(M, snap, floor(fx), floor(fz)) then return nil end
  return lift
end

-- 3ds_port/src/voxel/voxel_building.c:1610
local function fronts(M, x, y, height, snap)
  local out = {}
  local blob = M.blob
  for i = 1, #M.places do
    local p = M.places[i]
    local m = p.model
    local lx, ly = x - p.x, y - p.y
    if lx >= 0 and ly >= 0 and lx < m.w and ly < m.h and shown(M, snap, p) then
      local mesh = m.mesh
      local function v(k)
        local o = mesh.verts + k * 11
        return s16(blob, o) / Models.POS_Q, s16(blob, o + 2) / Models.POS_Q, s16(blob, o + 4) / Models.POS_Q
      end
      local function face(a, b, c)
        local ax, ay, az = v(a)
        local bx, by, bz = v(b)
        local cx, cy, cz = v(c)
        if az ~= bz or az ~= cz or az < ly - 0.01 or az > ly + 1.01 then return end
        local y0, y1 = math.min(ay, by, cy), math.max(ay, by, cy)
        if y0 > height or y1 < height then return end
        if (bx - ax) * (cy - ay) - (by - ay) * (cx - ax) <= 0 then return end
        local lo, hi, z = math.min(ax, bx, cx) + p.x, math.max(ax, bx, cx) + p.x, p.y + az
        for _, f in ipairs(out) do
          if f[3] == z and lo <= f[2] and hi >= f[1] then
            f[1], f[2] = math.min(f[1], lo), math.max(f[2], hi)
            return
          end
        end
        out[#out + 1] = { lo, hi, z }
      end
      for q = 0, mesh.nq - 1 do
        local o = mesh.quads + q * 8
        face(u16(blob, o), u16(blob, o + 2), u16(blob, o + 4))
        face(u16(blob, o), u16(blob, o + 4), u16(blob, o + 6))
      end
      for t = 0, mesh.nt - 1 do
        local o = mesh.tris + t * 6
        face(u16(blob, o), u16(blob, o + 2), u16(blob, o + 4))
      end
    end
  end
  return out
end

-- 3ds_port/src/voxel/voxel_building.c:1721
function Models.frontAt(key, x, y, x0, x1, height, snap)
  if not key or (snap and not snap.models) then return nil end
  local M = mainOf(snap and snap.modelKey or key)
  if not M then return nil end
  local memo = frontMemo[key]
  local hash = snap and snap.hash or "-"
  if not memo or memo.hash ~= hash then
    memo = { hash = hash }
    frontMemo[key] = memo
  end
  local id = (y * 256 + x) .. ":" .. height
  local list = memo[id]
  if not list then
    list = fronts(M, x, y, height, snap)
    memo[id] = list
  end
  local z
  for _, f in ipairs(list) do
    if f[1] < x1 and f[2] > x0 and (not z or f[3] > z) then z = f[3] end
  end
  return z
end

function Models.bind(B, snap, extraOf)
  local M = snap.models and Models.parse(snap.models)
  if not M or #M.places == 0 then return nil end
  local blob = M.blob
  local cells = grid(M, snap)
  local pw, ph = M.pageW or 1, M.pageH or 1
  local api = {}
  extraOf = extraOf or {}

  function api.cellAt(x, y) return cells[y * 256 + x] ~= nil end

  function api.top(x, y)
    local hit = cells[y * 256 + x]
    if not hit then return 0 end
    return byte(blob, hit[1].model.heights + hit[2] + 1) / 16
  end

  -- 3ds_port/src/voxel/voxel_building.c:1519
  function api.bareVariant(x, y)
    local hit = cells[y * 256 + x]
    if not hit then return nil end
    local m = hit[1].model
    local k = hit[2]
    if m.mesh.nq + m.mesh.nt == 0 and hit[1].ground ~= Models.OWN_GROUND then return hit[1].ground end
    if byte(blob, m.quarters + k + 1) == 0 then return nil end
    local g = groundOf(M, snap, x, y, hit)
    if byte(blob, m.heights + k + 1) ~= 0 and (snap.rse == true or type(g) ~= "string") then return nil end
    if type(g) ~= "string" or not extraOf[g] then return nil end
    return { B.extraUV(extraOf[g]) }
  end

  function api.ground(x, y)
    local hit = cells[y * 256 + x]
    if not hit then return nil end
    local own = snap.voidMids and midOf(snap, x, y)
    if own and snap.voidMids[own] then return own end
    return groundOf(M, snap, x, y, hit)
  end

  function api.groundUV(g)
    if type(g) == "string" then
      local i = extraOf[g]
      if i then return B.extraUV(i) end
      return nil
    end
    return B.metatileUV(g)
  end

  function api.footprint(x, y)
    local hit = cells[y * 256 + x]
    if not hit then return nil end
    local f = u16(blob, hit[1].model.foot + 2 * hit[2])
    return f ~= Models.NONE and M.masks[f] or nil
  end

  function api.deckAt(fx, fz, elevation) return deckAt(M, fx, fz, elevation or 0) end

  local function liftOf(x, y)
    local g = B.cell and B.cell(x, y)
    return g and g[13] / 16 or 0
  end

  local bits = snap.cellBits
  local function doorLift(p)
    if not bits then return nil end
    local m = p.model
    local y = p.y + m.h - 1
    if y < 0 or y >= snap.H then return nil end
    for cx = 0, m.w - 1 do
      local x = p.x + cx
      if x >= 0 and x < snap.W and floor(byte(bits, y * snap.W + x + 1) / 16) == 0 then return liftOf(x, y) end
    end
    return nil
  end

  -- 3ds_port/src/voxel/voxel_building.c:1809
  local function baseOf(p)
    return doorLift(p) or liftOf(p.x, p.y + p.model.h - 1)
  end

  function api.base(x, y)
    local hit = cells[y * 256 + x]
    if not hit then return nil end
    local door = doorLift(hit[1])
    if door or hit[1].model.span or snap.rse == true then return door end
    local t, b = api.top(x, y), baseOf(hit[1])
    if t > 0 and liftOf(x, y) > b + t then return b end
    return nil
  end

  local PQ, UQ = Models.POS_Q, Models.UV_Q
  local function vert(mesh, i, ox, oy)
    local o = mesh.verts + i * 11
    return s16(blob, o) / PQ, s16(blob, o + 2) / PQ, s16(blob, o + 4) / PQ,
      (ox + s16(blob, o + 6) / UQ) / pw, (oy + s16(blob, o + 8) / UQ) / ph, byte(blob, o + 11) / 255
  end

  local rooms = snap.indoor and not snap.rse and V.gen3("RoomFixtures")
  local function emitMesh(mesh, ox, oy, span, spanLift, spanShift, cards)
    local n = mesh.nv
    if n == 0 then return end
    local wreck = snap.key == "d16604fb40b1dbe07daaff90ee994d25" and mesh.wx == 27 and mesh.wz == 3
    local vx, vy, vz, vu, vv, vs = {}, {}, {}, {}, {}, {}
    for i = 0, n - 1 do
      local x, y, z, u, v, s = vert(mesh, i, ox, oy)
      if wreck and x >= 5.25 then y = math.min(y, 0.53125) end
      if span then
        local f = (x - span.x0) / (span.x1 - span.x0)
        f = f < 0 and 0 or (f > 1 and 1 or f)
        y = y + spanLift * f
        z = z + spanShift * f
      end
      vx[i], vy[i], vz[i], vu[i], vv[i], vs[i] = x + mesh.wx, y, z + mesh.wz, u, v, s
    end
    local quad = B.quad
    local main, cardSink = B.sink, cards and B.sinks.cards
    for q = 0, mesh.nq - 1 do
      local o = mesh.quads + q * 8
      local a, b, c, d = u16(blob, o), u16(blob, o + 2), u16(blob, o + 4), u16(blob, o + 6)
      if cardSink then B.sink = cards[q] and cardSink or main end
      quad(vx[a], vy[a], vz[a], vu[a], vv[a], vs[a], vx[b], vy[b], vz[b], vu[b], vv[b], vs[b],
           vx[c], vy[c], vz[c], vu[c], vv[c], vs[c], vx[d], vy[d], vz[d], vu[d], vv[d], vs[d])
    end
    B.sink = main
    local tri = B.tri
    for t = 0, mesh.nt - 1 do
      local o = mesh.tris + t * 6
      local a, b, c = u16(blob, o), u16(blob, o + 2), u16(blob, o + 4)
      tri(vx[a], vy[a], vz[a], vu[a], vv[a], vs[a], vx[b], vy[b], vz[b], vu[b], vv[b], vs[b],
          vx[c], vy[c], vz[c], vu[c], vv[c], vs[c])
    end
  end

  -- 3ds_port/src/voxel/voxel_building.c:1781
  function api.emitAll()
    local sink = B.sinks and B.sinks.vox
    if not sink then return end
    local saved = B.sink
    B.sink = sink
    B.slope = false
    for i = 1, #M.places do
      local p = M.places[i]
      local m = p.model
      if live(snap, p) and not m.drop then
        B.lift = baseOf(p)
        B.shift = B.lift
        local spanLift, spanShift = 0, 0
        if m.span then
          B.lift = liftOf(p.x + m.ax, p.y + m.ay)
          B.shift = B.lift
          local lb = liftOf(p.x + m.bx, p.y + m.by)
          spanLift = lb - B.lift
          spanShift = lb - B.shift - LEAN * spanLift
        end
        m.mesh.wx, m.mesh.wz = p.x, p.y
        if rooms and rooms.shop(snap.key, p) then
          B.sink = B.sinks.body
          rooms.mart(B, p, pw, ph)
          B.sink = sink
        elseif not rooms or not rooms.office(B, p) then
          emitMesh(m.mesh, p.ox, p.oy, m.span and m or nil, spanLift, spanShift, m.cards)
        end
        if snap.key == "d16604fb40b1dbe07daaff90ee994d25" and p.x == 27 and p.y == 3 then
          V.gen3("ShipDeck").stern(B, p, pw, ph)
        end
        if not onRugEdge(snap, p) then
          p.patch.wx, p.patch.wz = p.x, p.y
          B.sink = B.patchSink or sink
          emitMesh(p.patch, 0, 0, nil, 0, 0)
          B.sink = sink
        end
      end
    end
    B.lift, B.shift = 0, 0
    B.sink = saved
  end

  function api.page()
    if not M.pageW then return nil end
    return { key = snap.modelKey or snap.key, w = pw, h = ph }
  end

  return api
end

local function lines(rel)
  local out = {}
  for line in (V.read(rel) or ""):gmatch("[^\n]+") do out[#out + 1] = line end
  return out
end

local rsDiff, swaps, rooms

function Models.roomKey(key, rs)
  if not rs then return key end
  if not rooms then
    rooms = {}
    for _, line in ipairs(lines("gen3/e3ds/rs_rooms.txt")) do
      local from, to = line:match("^(%x+) (%x+)$")
      if from then rooms[from] = to end
    end
  end
  return rooms[key] or key
end

function Models.rsCells(key)
  if not rsDiff then
    rsDiff = {}
    for _, line in ipairs(lines("gen3/e3ds/rs_diff.txt")) do
      local k, rest = line:match("^(%x+)%s+(.*)$")
      if k then
        local set = {}
        for x, y in rest:gmatch("(%d+),(%d+)") do set[tonumber(y) * 256 + tonumber(x)] = true end
        rsDiff[k] = set
      end
    end
  end
  return rsDiff[key]
end

function Models.swapsOf(key)
  if not swaps then
    swaps = {}
    for _, rel in ipairs({ "gen3/e3ds/swaps.txt", "gen3/e3ds/frlg_swaps.txt" }) do
      for _, line in ipairs(lines(rel)) do
        local h, id, alt = line:match("^(%x+)%s+(%d+)%s+(%x+)")
        if h then
          swaps[h] = swaps[h] or {}
          table.insert(swaps[h], { id = tonumber(id), key = alt })
        end
      end
    end
  end
  return swaps[key]
end

function Models.skipFor(M, cellsOf)
  if not cellsOf then return nil end
  local skip, any = {}, false
  for i = 1, #M.places do
    local p = M.places[i]
    local m = p.model
    for c = 0, m.w * m.h - 1 do
      if byte(M.blob, m.heights + c + 1) ~= 255 and cellsOf[(p.y + floor(c / m.w)) * 256 + p.x + c % m.w] then
        skip[i], any = true, true
        break
      end
    end
  end
  return any and skip or nil
end

local altGrids = {}

function Models.altLayout(id, key, W, H)
  local okD, Dataset = pcall(require, "src.core.game3.dataset")
  local okX, Extract = pcall(require, "src.import.gba.extract_island1")
  local okP, NativePack = pcall(require, "src.import.gba.native_pack")
  if not (okD and okX and okP) then return nil end
  local cache = Dataset.cache()
  local root = Extract.NATIVE_ROOT or (Extract.CACHE_ROOT and Extract.CACHE_ROOT .. "/native")
  if not root then return nil end
  local src = cache and cache:read(root .. "/layout_files.lua")
  local chunk = src and load(src, "@layout_files.lua", "t", {})
  local files = chunk and chunk()
  local file = type(files) == "table" and files[id] or "alt_" .. id
  local blob = file and cache:read(root .. "/layouts/" .. file .. ".mid")
  local L = blob and NativePack.decodeMidLayout(blob)
  if not L or (L.trueWidth or L.width) ~= W or (L.trueHeight or L.height) ~= H then return nil end
  local ok, k = pcall(E3ds.key, L)
  if not ok or k ~= key then return nil end
  return L
end

local function altGrid(id, key, W, H)
  local hit = altGrids[key]
  if hit ~= nil then return hit or nil end
  altGrids[key] = false
  local L = Models.altLayout(id, key, W, H)
  if not L then return nil end
  local grid = {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do grid[y * 256 + x] = L.cells[y * L.width + x + 1].mid % 1024 end
  end
  altGrids[key] = grid
  return grid
end

-- 3ds_port/src/voxel/voxel_building.c:1015
local function tally(snap, M, p, drawing, other)
  local m = p.model
  local covered, shownN, twin = 0, 0, 0
  for cy = 0, m.h - 1 do
    for cx = 0, m.w - 1 do
      local x, y = p.x + cx, p.y + cy
      if x >= 0 and y >= 0 and x < snap.W and y < snap.H and byte(M.blob, m.heights + cy * m.w + cx + 1) ~= 255 then
        local own = drawing[y * 256 + x]
        covered = covered + 1
        if midOf(snap, x, y) == own then shownN = shownN + 1 end
        if other[y * 256 + x] == own then twin = twin + 1 end
      end
    end
  end
  return covered, shownN, twin
end

-- 3ds_port/src/voxel/voxel_building.c:1042
local function shownAlone(snap, M, drawing, other)
  local n = 0
  for i = 1, M and #M.places or 0 do
    local covered, shownN, twin = tally(snap, M, M.places[i], drawing, other)
    if covered ~= 0 and 2 * shownN > covered and 2 * twin <= covered then n = n + 1 end
  end
  return n
end

-- 3ds_port/src/voxel/voxel_building.c:1059
local function chooseLayout(snap, L, key)
  local alts = Models.swapsOf(key)
  if not (alts and snap.liveMids and next(snap.liveMids)) then return key end
  local header = {}
  for y = 0, snap.H - 1 do
    for x = 0, snap.W - 1 do header[y * 256 + x] = L.cells[y * L.width + x + 1].mid % 1024 end
  end
  local best, bestGrid, bestN = nil, nil, 0
  for _, alt in ipairs(alts) do
    local grid = altGrid(alt.id, alt.key, snap.W, snap.H)
    if grid then
      local n = 0
      for k, m in pairs(snap.liveMids) do
        if grid[k] == m and header[k] ~= m then n = n + 1 end
      end
      if n > bestN then best, bestGrid, bestN = alt.key, grid, n end
    end
  end
  if not best then return key end
  local own, head = Models.parse(Models.blob(best)), Models.parse(Models.blob(key))
  if shownAlone(snap, head, header, bestGrid) > shownAlone(snap, own, bestGrid, header) then return key end
  return best
end

local function short(n)
  return string.char(n % 256, floor(n / 256) % 256)
end

local function roomMesh(blob, m, edge, trim)
  local mesh, scale = m.mesh, Models.POS_Q / 16
  if m.cards or m.span or mesh.nq == 0 then return end
  local keep, wall, near, far = {}, false, math.huge, -math.huge
  for q = 0, mesh.nq + mesh.nt - 1 do
    local tri = q >= mesh.nq
    local start = tri and mesh.tris + (q - mesh.nq) * 6 or mesh.quads + q * 8
    local x0, y0, z0, x1, y1, z1 = 32768, 32768, 32768, -32768, -32768, -32768
    local face = {}
    for j = 0, (tri and 2 or 3) do
      local o = mesh.verts + u16(blob, start + j * 2) * 11
      local x, y, z = s16(blob, o), s16(blob, o + 2), s16(blob, o + 4)
      x0, y0, z0 = math.min(x0, x), math.min(y0, y), math.min(z0, z)
      x1, y1, z1 = math.max(x1, x), math.max(y1, y), math.max(z1, z)
      face[j + 1] = o
    end
    local tall = y1 >= Models.POS_Q and y0 <= 0 and y1 == m.top * Models.POS_Q
    if edge == "side" and y1 >= 20 * scale and y1 > y0 and x0 == x1 and x0 % Models.POS_Q == 0 then
      near, far = math.min(near, z0), math.max(far, z1)
      wall = far - near >= 2 * Models.POS_Q or (mesh.nq == 5 and far - near >= Models.POS_Q)
    end
    local front = not tri and tall and z0 == z1 and z0 > 0 and x1 - x0 >= (m.w - 1.5) * Models.POS_Q
      and s16(blob, face[1] + 2) < s16(blob, face[3] + 2) and s16(blob, face[1]) < s16(blob, face[2])
    if edge ~= "side" and front then wall = true end
    if edge == "back" and front and z0 >= 3 * Models.POS_Q then m.panel = floor(z0 / Models.POS_Q) end
    face.far = z1
    if edge == "side" and not tri and m.top == 0 and y0 == -scale and mesh.nq > 1
        and x1 > x0 and z1 > z0 and y1 >= 32 * scale and z0 >= 32 * scale and z0 <= 37 * scale then
      face.depth = z0 == 37 * scale and 36 * scale or 32 * scale
    end
    if edge == "side" and m.top == 0 and mesh.nq == 1 and z0 == 32 * scale and z1 == 48 * scale
        and y1 == 33 * scale and y0 == -scale then
      wall = true
    end
    local retain = y1 <= scale or face.depth or (edge == "back" and front)
    if edge == "divider" or edge == "counter" then
      wall = true
      local endX = (m.w - 1) * Models.POS_Q
      retain = x0 < endX and (edge == "counter" or y1 <= scale or front)
      if x1 > endX then face.endX = endX end
    end
    if edge == "mart" and front then face.inset, retain = true, true end
    if retain then keep[#keep + 1] = face end
  end
  if m.panel then
    for i = #keep, 1, -1 do
      if keep[i].far <= (m.panel - 1) * Models.POS_Q + scale then table.remove(keep, i) end
    end
  end
  if not wall or #keep == mesh.nq + mesh.nt then return end
  local vertices, indices, used = {}, {}, {}
  local nq = 0
  for _, face in ipairs(keep) do
    if #face == 4 then nq = nq + 1 end
    for _, o in ipairs(face) do
      if not used[o] then
        used[o] = short(#vertices)
        local v = blob:sub(o + 1, o + 11)
        if face.inset then
          local x = math.max(Models.POS_Q, math.min((m.w - 1) * Models.POS_Q, s16(blob, o)))
          v = short(x) .. v:sub(3, 6) .. short(x) .. v:sub(9)
        end
        if face.endX and s16(blob, o) > face.endX then
          v = short(face.endX) .. v:sub(3, 6) .. short(face.endX) .. v:sub(9)
        end
        if face.depth then
          local y = math.min(s16(blob, o + 2), 2 * Models.POS_Q)
          local u, t = s16(blob, o + 6), s16(blob, o + 8) + s16(blob, o + 2) - y
          if trim then
            local x = s16(blob, o)
            if face.depth == 36 * scale then
              x = x < 8 * scale and 0 or Models.POS_Q
              v = short(x) .. v:sub(3)
            end
            u = trim.u + x
            t = trim.v + face.depth - y
          end
          v = v:sub(1, 2) .. short(y) .. short(face.depth) .. short(u) .. short(t) .. v:sub(11)
        end
        vertices[#vertices + 1] = v
      end
      indices[#indices + 1] = used[o]
    end
  end
  return short(#vertices) .. table.concat(vertices) .. short(nq) .. table.concat(indices, "", 1, nq * 4)
    .. short(#keep - nq) .. table.concat(indices, "", nq * 4 + 1)
end

local straightTrim = {
  ["987676ec31ae0a36652ddbcdeb0ce305"] = 48,
  ["77e164212eb4617564ed11418b712a21"] = 48,
  ["391cf103e8baf09a237d185a0fa2a357"] = 0,
  ["af40ab3d3b3e6b9dc76cb96dbe3c6a96"] = 0,
  ["225c6df87fb2c4df658f2baef8a9f94c"] = 0,
}

local function roomPanels(blob, snap)
  local M = Models.parse(blob)
  local edges, corners, wall = {}, {}
  local trim = straightTrim[snap.key]
  for _, p in ipairs(M.places) do
    local m, edge = p.model, false
    local outer = p.x == 0 or p.x + m.w == M.w
    local strip = m.w == 1 or (m.w == 2 and m.h >= 5)
    local run = m.h >= 7 or p.y == 0 or p.y + m.h == M.h
    if strip and m.h >= 3 and (m.top == 0 or (outer and run)) then
      edge = "side"
    elseif p.y == 0 and m.w == 1 and m.h == 4 and m.top == 2 and m.mesh.nq == 16 then
      edge = "back"
    elseif p.y == 0 and m.h <= 4 and (m.w >= 3 or (m.w == 2 and m.top >= 2))
        and (m.top >= 25/16 or (m.top == 1 and m.w >= 20)) then
      edge = "back"
    elseif p.y + m.h == M.h and m.h <= 3 and m.w >= 3 then
      edge = "front"
    end
    if snap.key == "987676ec31ae0a36652ddbcdeb0ce305" and edge == "back" then edge = "mart" end
    if trim then
      if edge == "side" then corners[m] = p end
      if p.y == 0 and m.h <= 3 and m.w >= 7 then wall = p end
    end
    if snap.key == "b1a8efa60cf85d1d9dad9e631c0e9bff" and edge == "side" then edge = false end
    if snap.key == "e179a5b3e8f6fd483c3b459300c042dd" then
      if p.x == 1 and p.y == 5 then edge = "divider" end
      if p.x == 1 and p.y == 8 then edge = "counter" end
      if p.x == 0 and p.y == 3 then snap.modelSkip = { [p.index] = true } end
    end
    if edges[m] == nil then edges[m] = edge elseif edges[m] ~= edge then edges[m] = false end
  end
  local at = sections(blob).MODL
  if not at then return blob end
  local cursor, parts = at, {}
  for _, m in ipairs(M.models) do
    local edge = edges[m]
    local corner = corners[m]
    local uv = corner and { u = (wall.ox + trim - corner.ox) * Models.UV_Q,
      v = (wall.oy - corner.oy) * Models.UV_Q }
    local mesh = edge and roomMesh(blob, m, edge, uv)
    if mesh then
      parts[#parts + 1] = blob:sub(cursor + 1, m.heights)
      local h = blob:sub(m.heights + 1, m.foot)
      if edge == "side" or edge == "front" then h = h:gsub("[^\255]", "\0") end
      parts[#parts + 1] = h .. blob:sub(m.foot + 1, m.mesh.verts - 2) .. mesh
      cursor = m.mesh.tris + m.mesh.nt * 6
    end
  end
  if cursor == at then return blob end
  for _, p in ipairs(M.places) do
    local m = p.model
    if m.panel and live(snap, p) then
      snap.panelRows = snap.panelRows or {}
      for x = p.x, p.x + m.w - 1 do snap.panelRows[x] = m.panel - 1 end
    end
  end
  local last = at + u32(blob, at - 4)
  parts[#parts + 1] = blob:sub(cursor + 1, last)
  local body = table.concat(parts)
  return blob:sub(1, at - 4) .. short(#body) .. short(floor(#body / 65536)) .. body .. blob:sub(last + 1)
end

function Models.prepare(snap, L, mapId)
  local live, parts = {}, {}
  for k, ov in pairs(L.overrides or {}) do
    local x, y = k % 1024, floor(k / 1024)
    if x < snap.W and y < snap.H and type(ov.mid) == "number" then
      local m = ov.mid % 1024
      if m ~= L.cells[y * L.width + x + 1].mid % 1024 then
        live[y * 256 + x] = m
        parts[#parts + 1] = (y * 256 + x) .. "=" .. m
      end
    end
  end
  table.sort(parts)
  snap.liveMids = live
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  local v = ok and GameVersion.get and GameVersion.get()
  local rs = v == "ruby" or v == "sapphire"
  local key = chooseLayout(snap, L, Models.roomKey(snap.key, rs and snap.indoor))
  snap.modelKey = key
  snap.models = Models.blob(key)
  local skipSig = ""
  if snap.models and rs then
    snap.modelSkip = Models.skipFor(Models.parse(snap.models), Models.rsCells(key))
    if snap.modelSkip then
      local list = {}
      for i in pairs(snap.modelSkip) do list[#list + 1] = i end
      table.sort(list)
      skipSig = table.concat(list, ",")
    end
  end
  if snap.models then
    local ModelTex = V.gen3("ModelTex")
    if ModelTex.sourceFor(mapId) then pcall(ModelTex.imageData, key, mapId) else snap.models = nil end
  end
  if snap.indoor and snap.models and key ~= "b3e72269aa26b3c2b57951c48ba730fd" then
    snap.models = roomPanels(snap.models, snap)
  end
  snap.modelTier = V.require("Structures").TREE_TIER
  local voids = {}
  if snap.indoor and L.midAt then
    snap.voidMids = {}
    for _, at in ipairs({ { -1, -1 }, { -2, -1 }, { -1, -2 }, { -2, -2 } }) do
      local m = L:midAt(at[1], at[2])
      if type(m) == "number" and not snap.voidMids[m % 1024] then
        snap.voidMids[m % 1024] = true
        voids[#voids + 1] = m % 1024
      end
    end
    table.sort(voids)
  end
  local md5 = function(s) return love.data.encode("string", "hex", love.data.hash("md5", s)) end
  return table.concat({ snap.models and md5(snap.models) or "-", tostring(snap.modelTier), key, skipSig,
    table.concat(parts, ","), table.concat(voids, ",") }, "|")
end

return Models
