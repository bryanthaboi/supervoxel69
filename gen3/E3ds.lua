local V = ...

local E3ds = {}

E3ds.FORMAT = 1
E3ds.SIDE = 5
E3ds.GRID = 25
-- 3ds_port/src/voxel/voxel_relief.h:269
E3ds.LEAN = 0.75
E3ds.NO_VARIANT = 0xFFFF
E3ds.NO_FACE = 0xFFFE
-- 3ds_port/src/voxel/voxel_relief.h:254
E3ds.GOES_ON = 2 * 256
E3ds.BLOCK_WALLS = 4 * 256
E3ds.THIN_DECK = 8 * 256
E3ds.FACE_TOP = 16 * 256
E3ds.GOES_ON_FACE = 32 * 256
E3ds.GOES_ON_SOUTH = 64 * 256
E3ds.CANOPY = 128 * 256
-- 3ds_port/src/voxel/voxel_relief.h:330
E3ds.DECK_EDGE = 6 / 16

local byte, floor = string.byte, math.floor

local function u16(s, o)
  local a, b = byte(s, o + 1, o + 2)
  return a + b * 256
end
local function s16(s, o)
  local v = u16(s, o)
  return v >= 32768 and v - 65536 or v
end
local function u32(s, o)
  local a, b, c, d = byte(s, o + 1, o + 4)
  return a + b * 256 + c * 65536 + d * 16777216
end
E3ds.u16, E3ds.s16, E3ds.u32 = u16, s16, u32

function E3ds.key(L)
  local tw, th = L.trueWidth or L.width, L.trueHeight or L.height
  local parts = { ("%d,%d|"):format(tw, th) }
  local cells, w = L.cells, L.width
  local char = string.char
  for y = 0, th - 1 do
    local row = {}
    for x = 0, tw - 1 do
      local m = cells[y * w + x + 1].mid % 1024
      row[x + 1] = char(m % 256, floor(m / 256))
    end
    parts[#parts + 1] = table.concat(row)
  end
  return love.data.encode("string", "hex", love.data.hash("md5", table.concat(parts)))
end

local blobs, order = {}, {}

function E3ds.blob(key)
  if not key then return nil end
  local hit = blobs[key]
  if hit ~= nil then return hit or nil end
  local raw = V.read("gen3/e3ds/" .. key .. ".bin")
  local data = false
  if raw then
    local ok, out = pcall(love.data.decompress, "string", "zlib", raw)
    if ok and type(out) == "string" and out:sub(1, 4) == "SV3E" and u16(out, 4) == E3ds.FORMAT then data = out end
  end
  blobs[key] = data
  order[#order + 1] = key
  while #order > 24 do blobs[table.remove(order, 1)] = nil end
  return data or nil
end

local alias = nil

function E3ds.alias()
  if alias then return alias end
  alias = {}
  local text = V.read("gen3/e3ds/alias.txt") or ""
  for from, to in text:gmatch("(%x+)%s+(%x+)") do alias[from] = to end
  return alias
end

local transfers

function E3ds.transfer(key, mapId)
  if not transfers then
    transfers = {}
    for from, to, dx, dy, mask in (V.read("gen3/e3ds/transfer.txt") or ""):gmatch("(%S+) (%x+) (%-?%d+) (%-?%d+) ([%d,]+)") do
      transfers[from] = { to = to, dx = tonumber(dx), dy = tonumber(dy), mask = mask }
    end
  end
  local t = mapId and transfers[(tostring(mapId):gsub("^%u%u_", ""))] or (key and transfers[key])
  if not t then return nil end
  local blob = E3ds.blob(t.to)
  if not blob then return nil end
  return { to = t.to, dx = t.dx, dy = t.dy, mask = t.mask, blob = blob }
end

local variants

function E3ds.variant(mapId)
  if not variants then
    variants = {}
    for name, key in (V.read("gen3/e3ds/variants.txt") or ""):gmatch("(%S+)%s+(%x+)") do variants[name] = key end
  end
  return mapId and variants[(tostring(mapId):gsub("^%u%u_", ""))]
end

function E3ds.resolve(key, rse)
  if not (key and rse) then return key, "none" end
  if E3ds.blob(key) then return key, "exact" end
  local to = E3ds.alias()[key]
  if to and E3ds.blob(to) then return to, "alias" end
  return key, "none"
end

local TABLE = { EDGE = 18, UNDR = 58, OPEN = 2, UPRT = 4, STEP = 6, SIGN = 74 }

function E3ds.parse(blob)
  if type(blob) ~= "string" then return nil end
  local P = { layoutId = u16(blob, 6), w = u16(blob, 8), h = u16(blob, 10), base = 0, sec = {},
    index = {}, decoded = {}, cuts = {}, variants = {}, upright = {}, steps = {}, under = {},
    edges = {}, faceTile = -1, ease = 0, easeRows = 0, belt = 0, drawn = false }
  local o = 12
  while o + 8 <= #blob do
    local tag = blob:sub(o + 1, o + 4)
    local len = u32(blob, o + 4)
    P.sec[tag] = { o + 8, len }
    o = o + 8 + len
  end
  local r = P.sec.RELF
  if r then
    local at = r[1]
    local cells, w, h = u16(blob, at + 2), u16(blob, at + 4), u16(blob, at + 6)
    P.base = s16(blob, at + 12)
    P.wide = w % 32768 >= 16384
    P.unit = (not P.wide and h % 32768 >= 16384) and 2 or 1
    P.drawn = h >= 32768
    P.belt = floor(h / 1024) % 16
    P.ease = floor(w / 1024) % 16
    local rows = floor((6 * 8 * P.ease + 15) / 16)
    P.easeRows = math.min(rows, floor(P.h / 2))
    P.stride = P.wide and 52 or 27
    P.cellAt = at + 14
    P.count = cells
    for k = 0, cells - 1 do
      local c = P.cellAt + k * P.stride
      local x, y = byte(blob, c + 1, c + 2)
      P.index[y * 256 + x] = k
    end
  end
  local c = P.sec.CUTS
  if c then
    local at = c[1]
    local nv, nc = u16(blob, at), u16(blob, at + 2)
    for k = 0, nv - 1 do
      local v = at + 4 + 36 * k
      P.variants[k] = { layout = u16(blob, v), mid = u16(blob, v + 2), rows = blob:sub(v + 5, v + 36) }
    end
    local walls, counts = {}, {}
    for k = 0, nc - 1 do
      local e = at + 4 + 36 * nv + 14 * k
      local x, y = byte(blob, e + 3, e + 4)
      local ground, wall = u16(blob, e + 8), u16(blob, e + 10)
      P.cuts[y * 256 + x] = {
        variant = u16(blob, e + 4), foot = s16(blob, e + 6) / 16,
        ground = ground == 0xFFFF and -1 or ground, wall = wall == 0xFFFF and -1 or wall,
        sides = byte(blob, e + 13) + byte(blob, e + 14) * 256,
      }
      if wall < 0xFFFE then
        if not counts[wall] then walls[#walls + 1] = wall end
        counts[wall] = (counts[wall] or 0) + 1
      end
    end
    -- 3ds_port/src/voxel/voxel_relief.c:525
    local best
    for i = 1, math.min(#walls, 8) do
      if not best or counts[walls[i]] > counts[best] then best = walls[i] end
    end
    if best then P.faceTile = best end
  end
  for tag, size in pairs(TABLE) do
    local t = P.sec[tag]
    if t then
      local n = u16(blob, t[1])
      for k = 0, n - 1 do
        local e = t[1] + 4 + size * k
        if tag == "UPRT" then
          P.upright[byte(blob, e + 4) * 256 + byte(blob, e + 3)] = true
        elseif tag == "STEP" then
          P.steps[byte(blob, e + 4) * 256 + byte(blob, e + 3)] = u16(blob, e + 4)
        elseif tag == "UNDR" then
          local g = {}
          for i = 0, 24 do g[i + 1] = s16(blob, e + 8 + 2 * i) end
          local tile, wall = u16(blob, e + 4), u16(blob, e + 6)
          P.under[byte(blob, e + 4) * 256 + byte(blob, e + 3)] = { g = g,
            tile = tile == 0xFFFF and -1 or tile, wall = wall == 0xFFFF and -1 or wall }
        elseif tag == "EDGE" then
          P.edges[#P.edges + 1] = e
        elseif tag == "OPEN" then
          P.openAir = true
        end
      end
    end
  end
  local roles = P.sec.ROLE
  if roles then P.roleAt = roles[1] end
  P.blob = blob
  return P
end

function E3ds.cell(P, x, y)
  if not P or x < 0 or y < 0 or x >= P.w or y >= P.h then return nil end
  local key = y * 256 + x
  local k = P.index[key]
  if not k then return nil end
  local g = P.decoded[key]
  if g then return g end
  g = {}
  local blob, c = P.blob, P.cellAt + k * P.stride
  if P.wide then
    for i = 0, 24 do g[i + 1] = s16(blob, c + 2 + 2 * i) end
  else
    local unit = P.unit
    for i = 0, 24 do
      local v = byte(blob, c + 3 + i)
      g[i + 1] = (v >= 128 and v - 256 or v) * unit
    end
  end
  P.decoded[key] = g
  return g
end

function E3ds.role(P, x, y)
  if not (P and P.roleAt) or x < 0 or y < 0 or x >= P.w or y >= P.h then return 0 end
  return byte(P.blob, P.roleAt + y * P.w + x + 1)
end

function E3ds.isSlope(g)
  if not g then return false end
  local a = g[1]
  for i = 2, 25 do if g[i] ~= a then return true end end
  return false
end

-- 3ds_port/src/voxel/voxel_relief.c:1645
local function sample(g, fx, fz)
  if not g then return 0 end
  local x, y = floor(fx), floor(fz)
  local ax, ay = (fx - x) * 4, (fz - y) * 4
  local i, j = floor(ax), floor(ay)
  if i > 3 then i = 3 end
  if j > 3 then j = 3 end
  ax, ay = ax - i, ay - j
  local a = g[j * 5 + i + 1] * (1 - ax) + g[j * 5 + i + 2] * ax
  local b = g[(j + 1) * 5 + i + 1] * (1 - ax) + g[(j + 1) * 5 + i + 2] * ax
  return (a * (1 - ay) + b * ay) / 16
end
E3ds.sample = sample

-- 3ds_port/src/voxel/voxel_relief.c:1513
local function plainFace(g)
  local fall = g[1] - g[21]
  local step = fall >= 0 and floor(fall / 4) or -floor(-fall / 4)
  if fall <= 0 or step * 4 ~= fall then return false end
  for j = 0, 4 do
    for i = 0, 4 do
      if g[j * 5 + i + 1] ~= g[1] - j * step then return false end
    end
  end
  return true
end

-- 3ds_port/src/voxel/voxel_relief.c:1409
local function uprightCell(P, x, y)
  if not P.upright[y * 256 + x] then return nil end
  local g = E3ds.cell(P, x, y)
  if not g then return nil end
  for i = 1, 5 do
    if g[i] <= g[20 + i] then return nil end
  end
  local high, low = g[1], g[21]
  for i = 1, 5 do
    if g[i] > high then high = g[i] end
    if g[20 + i] < low then low = g[20 + i] end
  end
  return high, low
end

-- 3ds_port/src/voxel/voxel_relief.c:1437
function E3ds.upright(P, x, y)
  if not P then return false end
  local key = y * 256 + x
  local memo = P.uprightMemo
  if not memo then memo = {} P.uprightMemo = memo end
  local hit = memo[key]
  if hit == nil then
    local high, low = uprightCell(P, x, y)
    if high then
      local top, foot = high, low
      for k = 1, 4 do
        local h2 = uprightCell(P, x, y - k)
        if not h2 then break end
        if h2 > top then top = h2 end
      end
      for k = 1, 4 do
        local _, l2 = uprightCell(P, x, y + k)
        if not l2 then break end
        if l2 < foot then foot = l2 end
      end
      hit = { top / 16, foot / 16 }
    else
      hit = false
    end
    memo[key] = hit
  end
  if not hit then return false end
  return true, hit[1], hit[2]
end

-- 3ds_port/src/voxel/voxel_relief.c:1527
function E3ds.steps(P, x, y)
  local mask = P and P.steps[y * 256 + x]
  if not mask then return nil end
  local g = E3ds.cell(P, x, y)
  if not (g and plainFace(g)) then return nil end
  if E3ds.upright(P, x, y) then return nil end
  local risers = 0
  for r = 0, 15 do if floor(mask / 2 ^ r) % 2 == 1 then risers = risers + 1 end end
  if risers == 0 or risers == 16 then return nil end
  return mask
end

local CUT_DIR = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }

local function rowBits(rows, j)
  local a, b = byte(rows, 2 * j + 1, 2 * j + 2)
  return a + b * 256
end
E3ds.rowBits = rowBits

local function bit(v, i) return floor(v / 2 ^ i) % 2 == 1 end
E3ds.bit = bit

-- 3ds_port/src/voxel/voxel_relief.c:731
local hulls = {}
local function cutHull(rows)
  local hit = hulls[rows]
  if hit then return hit.polygon, hit.c end
  local c, rock = {}, 0
  for k = 1, 8 do c[k] = -32768 end
  for j = 0, 15 do
    local bits = rowBits(rows, j)
    for i = 0, 15 do
      if not bit(bits, i) then
        rock = rock + 1
        for k = 1, 8 do
          local d = CUT_DIR[k][1] * i + CUT_DIR[k][2] * j
          if d > c[k] then c[k] = d end
        end
      end
    end
  end
  local polygon = rock ~= 0 and rock ~= 256
  if polygon then
    for j = 0, 15 do
      local bits = rowBits(rows, j)
      for i = 0, 15 do
        local inside = true
        for k = 1, 8 do
          if CUT_DIR[k][1] * i + CUT_DIR[k][2] * j > c[k] then inside = false break end
        end
        if inside == bit(bits, i) then polygon = false break end
      end
      if not polygon then break end
    end
  end
  hulls[rows] = { polygon = polygon, c = c }
  return polygon, c
end

-- 3ds_port/src/voxel/voxel_relief.c:769
function E3ds.cutDiagonals(rows)
  local out = { count = 0, a = {}, b = {}, c = {} }
  if not rows then return out end
  local polygon, c = cutHull(rows)
  if not polygon then return out end
  for k = 5, 8 do
    local a, b = CUT_DIR[k][1], CUT_DIR[k][2]
    local corner = a * (a > 0 and c[4] or -c[3]) + b * (b > 0 and c[2] or -c[1])
    if c[k] < corner then
      out.count = out.count + 1
      out.a[out.count], out.b[out.count] = a, b
      out.c[out.count] = c[k] + (a > 0 and 1 or 0) + (b > 0 and 1 or 0)
    end
  end
  return out
end

-- 3ds_port/src/voxel/voxel_relief.c:795
local function cutTakes(c, i, j)
  for k = 1, 8 do
    local a, b = CUT_DIR[k][1], CUT_DIR[k][2]
    local least = a * (a > 0 and i or i + 1) + b * (b > 0 and j or j + 1)
    if least >= c[k] + (a > 0 and 1 or 0) + (b > 0 and 1 or 0) then return false end
  end
  return true
end

-- 3ds_port/src/voxel/voxel_relief.c:808
function E3ds.cutClear(rows)
  local clear = {}
  for j = 0, 15 do
    clear[j] = {}
    local bits = rowBits(rows, j)
    for i = 0, 15 do clear[j][i] = bit(bits, i) end
  end
  if E3ds.cutDiagonals(rows).count == 0 then return clear end
  local _, hull = cutHull(rows)
  local c = {}
  for k = 1, 8 do c[k] = hull[k] end
  for k = 1, 4 do
    local limit = (CUT_DIR[k][1] + CUT_DIR[k][2] > 0) and 15 or 0
    if c[k] < limit then
      c[k] = c[k] + 1
      local gained = 0
      for j = 0, 15 do
        if gained > 1 then break end
        for i = 0, 15 do
          if clear[j][i] and CUT_DIR[k][1] * i + CUT_DIR[k][2] * j == c[k] and cutTakes(c, i, j) then
            gained = gained + 1
          end
        end
      end
      if gained ~= 1 then c[k] = c[k] - 1 end
    end
  end
  for j = 0, 15 do
    for i = 0, 15 do
      if clear[j][i] and cutTakes(c, i, j) then clear[j][i] = false end
    end
  end
  return clear
end

-- 3ds_port/src/voxel/voxel_relief.c:852
local AROUND = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }

-- 3ds_port/src/voxel/voxel_relief.c:850
function E3ds.cutFringe(rows, clear, x, y)
  if not bit(rowBits(rows, y), x) or clear[y][x] then return nil end
  for k = 1, 8 do
    local nx, ny = x + AROUND[k][1], y + AROUND[k][2]
    if nx >= 0 and nx <= 15 and ny >= 0 and ny <= 15 and not bit(rowBits(rows, ny), nx) then
      return nx, ny
    end
  end
  return nil
end

function E3ds.cut(P, x, y)
  return P and P.cuts[y * 256 + x] or nil
end

function E3ds.stretch(P)
  if not P or P.ease == 0 or P.easeRows == 0 then return nil end
  local a = 8 * P.ease / 16
  return P.h - a - P.easeRows, P.h - a, a
end

-- 3ds_port/src/voxel/voxel_relief.c:1219
function E3ds.stretchZ(P, z)
  local from, to, add = E3ds.stretch(P)
  if not from or z <= from then return z end
  if z >= to then return z + add end
  return from + (z - from) * (to - from + add) / (to - from)
end

-- 3ds_port/src/voxel/voxel_relief.c:1567
local function groundAt(P, fx, fz)
  local x, y = floor(fx), floor(fz)
  local g = E3ds.cell(P, x, y)
  local mask = g and E3ds.steps(P, x, y)
  if mask then
    local nR, rc, tc = 0, 0, 0
    for r = 0, 15 do if floor(mask / 2 ^ r) % 2 == 1 then nR = nR + 1 end end
    local at = (fz - y) * (16 - nR)
    for r = 0, 15 do
      if floor(mask / 2 ^ r) % 2 == 1 then
        rc = rc + 1
      else
        tc = tc + 1
        if tc > at then break end
      end
    end
    return (g[1] - (g[1] - g[21]) * rc / nR) / 16
  end
  return sample(g, fx, fz)
end

-- 3ds_port/src/voxel/voxel_relief.c:1596
function E3ds.liftAt(P, fx, fz, base)
  local x, y = floor(fx), floor(fz)
  local up, _, foot = E3ds.upright(P, x, y)
  if up then return base + foot end
  if E3ds.steps(P, x, y) then
    local sum = 0
    for k = 0, 3 do
      local z = fz - 0.15 * k / 3
      sum = sum + (floor(z) == y and groundAt(P, fx, z) or groundAt(P, fx, y))
    end
    return base + sum / 4
  end
  return base + sample(E3ds.cell(P, x, y), fx, fz)
end

-- 3ds_port/src/voxel/voxel_relief.c:1625
function E3ds.shiftAt(P, fx, fz, base)
  local x, y = floor(fx), floor(fz)
  local up, _, foot = E3ds.upright(P, x, y)
  local shift, lift
  if up then
    shift, lift = foot, foot
  else
    local g = E3ds.cell(P, x, y)
    shift = sample(g, fx, fz)
    lift = shift
  end
  return E3ds.stretchZ(P, fz + shift) + base - fz - E3ds.LEAN * (base + lift)
end

-- 3ds_port/src/voxel/voxel_relief.c:1108
function E3ds.seamStep(Pa, ax0, ay0, aw, ah, Pb, bx0, by0, bw, bh)
  if not Pa and not Pb then return 0 end
  local from, to, ax, ay, bx, by, dx, dy, ai, bi, aj, bj, di, dj
  if ax0 + aw == bx0 or bx0 + bw == ax0 then
    local east = ax0 + aw == bx0
    from, to = math.max(ay0, by0), math.min(ay0 + ah, by0 + bh)
    ax = east and ax0 + aw - 1 or ax0
    bx = east and bx0 or bx0 + bw - 1
    ay, by = from, from
    dx, dy = 0, 1
    ai, bi, aj, bj, di, dj = east and 4 or 0, east and 0 or 4, 0, 0, 0, 1
  elseif ay0 + ah == by0 or by0 + bh == ay0 then
    local south = ay0 + ah == by0
    from, to = math.max(ax0, bx0), math.min(ax0 + aw, bx0 + bw)
    ay = south and ay0 + ah - 1 or ay0
    by = south and by0 or by0 + bh - 1
    ax, bx = from, from
    dx, dy = 1, 0
    aj, bj, ai, bi, di, dj = south and 4 or 0, south and 0 or 4, 0, 0, 1, 0
  else
    return 0
  end
  local diff, n = {}, 0
  local baseA, baseB = Pa and Pa.base or 0, Pb and Pb.base or 0
  for c = from, to - 1 do
    if n >= 256 then break end
    local ga = E3ds.cell(Pa, ax + dx * (c - from) - ax0, ay + dy * (c - from) - ay0)
    local gb = E3ds.cell(Pb, bx + dx * (c - from) - bx0, by + dy * (c - from) - by0)
    local sum = 0
    for p = 0, 4 do
      local ka = (aj + dj * p) * 5 + ai + di * p + 1
      local kb = (bj + dj * p) * 5 + bi + di * p + 1
      sum = sum + baseA + (ga and ga[ka] or 0) - baseB - (gb and gb[kb] or 0)
    end
    n = n + 1
    diff[n] = floor(sum / 20 + 0.5) * 4
  end
  local best, step = 0, 0
  for i = 1, n do
    local count = 0
    for j = 1, n do if diff[j] == diff[i] then count = count + 1 end end
    if count > best then best, step = count, diff[i] end
  end
  if n ~= 0 and 4 * best >= 3 * n then return step end
  return 0
end

return E3ds
