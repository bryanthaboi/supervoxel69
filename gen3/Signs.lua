local V = ...

local Signs = {}

local byte, floor = string.byte, math.floor

-- 3ds_port/src/voxel/voxel_sign.h:33
Signs.DEPTH = 2
Signs.POST, Signs.HEAD, Signs.BOARD = 1, 2, 4
-- 3ds_port/scripts/voxel_sign_mask.py:80
local HEAD_MAX_WIDTH, HEAD_MAX_PIXELS = 15, 160

local function u16(s, o)
  local a, b = byte(s, o + 1, o + 2)
  return a + b * 256
end

local function bitAt(v, i) return floor(v / 2 ^ i) % 2 == 1 end

function Signs.records(blob)
  if type(blob) ~= "string" or #blob < 12 then return nil end
  local o = 12
  while o + 8 <= #blob do
    local tag = blob:sub(o + 1, o + 4)
    local len = u16(blob, o + 4) + u16(blob, o + 6) * 65536
    if tag == "SGN2" then
      local n, out = u16(blob, o + 8), {}
      for k = 0, n - 1 do
        local e = o + 12 + 12 * k
        out[#out + 1] = { x = u16(blob, e + 2), y = u16(blob, e + 4), flags = u16(blob, e + 6),
          headGround = u16(blob, e + 8), ground = u16(blob, e + 10) }
      end
      return out
    end
    o = o + 8 + len
  end
  return nil
end

-- 3ds_port/scripts/voxel_sign_mask.py:29
function Signs.cutout(set)
  local outside, queue, n = {}, {}, 0
  for y = 0, 15 do
    for x = 0, 15 do
      local p = y * 16 + x
      if (x == 0 or y == 0 or x == 15 or y == 15) and not set[p] then
        outside[p] = true
        n = n + 1
        queue[n] = p
      end
    end
  end
  local i = 1
  while i <= n do
    local p = queue[i]
    i = i + 1
    local x, y = p % 16, floor(p / 16)
    local function visit(q)
      if not outside[q] and not set[q] then
        outside[q] = true
        n = n + 1
        queue[n] = q
      end
    end
    if x > 0 then visit(p - 1) end
    if x < 15 then visit(p + 1) end
    if y > 0 then visit(p - 16) end
    if y < 15 then visit(p + 16) end
  end
  local rows = {}
  for y = 0, 15 do
    local r = 0
    for x = 0, 15 do
      if not outside[y * 16 + x] then r = r + 2 ^ x end
    end
    rows[y + 1] = r
  end
  return rows
end

-- 3ds_port/scripts/voxel_sign_mask.py:100
function Signs.connectedHead(upper, rows, maxWidth, maxPixels)
  local head, queue, n = {}, {}, 0
  for x = 0, 15 do
    local p = 15 * 16 + x
    if upper[p] then
      local touch = false
      for xx = x - 1, x + 1 do
        if xx >= 0 and xx < 16 and bitAt(rows[1], xx) then touch = true end
      end
      if touch then
        head[p] = true
        n = n + 1
        queue[n] = p
      end
    end
  end
  local i = 1
  while i <= n do
    local p = queue[i]
    i = i + 1
    local x, y = p % 16, floor(p / 16)
    for dy = -1, 1 do
      for dx = -1, 1 do
        local nx, ny = x + dx, y + dy
        local q = ny * 16 + nx
        if nx >= 0 and nx < 16 and ny >= 0 and ny < 16 and upper[q] and not head[q] then
          head[q] = true
          n = n + 1
          queue[n] = q
        end
      end
    end
  end
  if n == 0 then return nil end
  local lo, hi = 16, -1
  for k = 1, n do
    local x = queue[k] % 16
    if x < lo then lo = x end
    if x > hi then hi = x end
  end
  if hi - lo + 1 > maxWidth or n > maxPixels then return nil end
  return Signs.cutout(head)
end

-- 3ds_port/scripts/voxel_sign_mask.py:85
function Signs.headMask(rows, upper)
  local width = 0
  for x = 0, 15 do if bitAt(rows[1], x) then width = width + 1 end end
  if width > HEAD_MAX_WIDTH then return nil end
  return Signs.connectedHead(upper, rows, HEAD_MAX_WIDTH, HEAD_MAX_PIXELS)
end

local function keys(t)
  local out = {}
  for p in pairs(t) do out[p] = true end
  return out
end

local function anyOf(t) return next(t) ~= nil end

local function pixelSource(art, mid, midToSlot)
  local function layer(blob, slot)
    local out = {}
    if type(blob) ~= "string" or #blob < 12 or not slot then return out end
    local base = 12 + (byte(blob, 7) + byte(blob, 8) * 256) * 2 + slot * 256
    for p = 0, 255 do
      local b = byte(blob, base + p + 1)
      if b and b % 16 ~= 0 then
        local pal = art.bgr[floor(b / 16)]
        out[p] = pal and pal[b % 16] or 0
      end
    end
    return out
  end
  local memo = {}
  return function(m)
    local hit = m and memo[m]
    if hit then return hit end
    local slot = m and midToSlot[m]
    local under, over = layer(art.idx, slot), layer(art.over, slot)
    local upper = over
    if not anyOf(over) then
      local middle = layer(mid, slot)
      local same = true
      for p in pairs(middle) do if under[p] ~= middle[p] then same = false break end end
      for p in pairs(under) do if middle[p] == nil then same = false break end end
      upper = same and {} or middle
    end
    hit = { lower = under, upper = upper }
    if m then memo[m] = hit end
    return hit
  end
end

local function midBlob(ts, pair)
  if ts._sv69Mid ~= nil then return ts._sv69Mid or nil end
  local blob = false
  local okN, Native = pcall(require, "src.core.game3.tileset_native")
  local okE, Extract = pcall(require, "src.import.gba.extract_island1")
  local cache = okN and Native._cache
  if cache and okE then
    local root = Extract.NATIVE_ROOT or (Extract.CACHE_ROOT .. "/native")
    local ok, raw = pcall(cache.read, cache, root .. "/" .. pair .. "/mids_mid.idx")
    if ok and type(raw) == "string" then blob = raw end
  end
  ts._sv69Mid = blob
  return blob or nil
end

-- 3ds_port/scripts/gen_voxel_sign_masks.py:110
function Signs.prepare(blob, L, ts, art, pair)
  local recs = Signs.records(blob)
  if not (recs and #recs > 0 and art and ts and ts.midToSlot) then return nil, "" end
  local W, H = L.trueWidth or L.width, L.trueHeight or L.height
  local function cellAt(x, y)
    if x < 0 or y < 0 or x >= W or y >= H then return nil end
    return L:cellAt(x, y)
  end
  local function mt(x, y)
    local c = cellAt(x, y)
    return c and c.mid % 1024 or nil
  end
  local pix = pixelSource(art, midBlob(ts, pair), ts.midToSlot)
  local out, sig = {}, {}
  for _, r in ipairs(recs) do
    local x, y = r.x, r.y
    local m = mt(x, y)
    local rows, head
    if m and bitAt(r.flags, 2) then
      local lower = pix(r.ground).lower
      local function drawn(mm)
        local set = {}
        if not mm then return set end
        for p, c in pairs(pix(mm).upper) do if c ~= lower[p] then set[p] = true end end
        return set
      end
      rows = Signs.cutout(drawn(m))
      head = Signs.connectedHead(drawn(mt(x, y - 1)), rows, 16, 256)
    elseif m then
      local own = pix(m)
      if bitAt(r.flags, 0) then
        rows = Signs.cutout(keys(own.upper))
      else
        -- 3ds_port/scripts/voxel_sign_mask.py:17
        local ground = {}
        for k, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, 1 }, { -1, 1 }, { 1, 1 } }) do
          local nm = mt(x + d[1], y + d[2])
          if nm and bitAt(r.flags, 2 + k) then
            for _, c in pairs(pix(nm).lower) do ground[c] = true end
          end
        end
        local set = {}
        for p, c in pairs(own.lower) do if not ground[c] then set[p] = true end end
        for p in pairs(own.upper) do set[p] = true end
        rows = Signs.cutout(set)
      end
      if bitAt(r.flags, 1) and y > 0 then
        head = Signs.headMask(rows, keys(pix(mt(x, y - 1)).upper))
      end
    end
    if rows then
      local any = false
      for i = 1, 16 do if rows[i] ~= 0 then any = true end end
      if any then
        out[y * 256 + x] = { x = x, y = y, rows = rows, head = head, headGround = r.headGround, ground = r.ground }
        sig[#sig + 1] = x .. "," .. y .. ":" .. table.concat(rows, ".") .. "/" .. (head and table.concat(head, ".") or "-")
          .. "/" .. r.headGround .. "/" .. r.ground
      end
    end
  end
  return out, table.concat(sig, ";")
end

-- 3ds_port/src/voxel/voxel_sign.c:434
local function face(quad, x0, y0, z0, x1, y1, z1, u0, v0, u1, v1, shade, side)
  if side == 1 then shade = shade * 0.68
  elseif side == 2 or side == 3 then shade = shade * 0.78
  elseif side == 4 then shade = shade * 0.55 end
  if side == 0 then
    quad(x0, y0, z1, u0, v1, shade, x1, y0, z1, u1, v1, shade, x1, y1, z1, u1, v0, shade, x0, y1, z1, u0, v0, shade)
  elseif side == 1 then
    quad(x1, y0, z0, u1, v1, shade, x0, y0, z0, u0, v1, shade, x0, y1, z0, u0, v0, shade, x1, y1, z0, u1, v0, shade)
  elseif side == 2 then
    quad(x0, y0, z1, u0, v1, shade, x0, y0, z0, u1, v1, shade, x0, y1, z0, u1, v0, shade, x0, y1, z1, u0, v0, shade)
  elseif side == 3 then
    quad(x1, y0, z0, u0, v1, shade, x1, y0, z1, u1, v1, shade, x1, y1, z1, u1, v0, shade, x1, y1, z0, u0, v0, shade)
  elseif side == 4 then
    quad(x0, y0, z1, u0, v1, shade, x1, y0, z1, u1, v1, shade, x1, y0, z0, u1, v0, shade, x0, y0, z0, u0, v0, shade)
  else
    quad(x0, y1, z0, u0, v1, shade, x1, y1, z0, u1, v1, shade, x1, y1, z1, u1, v0, shade, x0, y1, z1, u0, v0, shade)
  end
end

-- 3ds_port/src/voxel/voxel_sign.c:475
function Signs.emit(quad, wx, wz, baseY, m, depthPixels, shade)
  local W, Hh, opaque, headRows = 16, m.height, m.opaque, m.headRows
  local function filled(x, y)
    return x >= 0 and y >= 0 and x < W and y < Hh and bitAt(opaque[y + 1], x)
  end
  local function pixelUV(x, y)
    if m.bands then
      local b = m.bands[floor(y / 16) + 1]
      return b[1] + x * m.du, b[2] + (y % 16) * m.dv
    end
    if y < headRows then return m.headU0 + x * m.du, m.headV0 + y * m.dv end
    return m.u0 + x * m.du, m.v0 + (y - headRows) * m.dv
  end
  local comp, lowY, comps = {}, {}, 0
  for y = 0, Hh - 1 do
    for x = 0, W - 1 do
      local start = y * 16 + x
      if filled(x, y) and not comp[start] then
        comps = comps + 1
        comp[start] = comps
        lowY[comps] = 0
        local stack, n = { start }, 1
        while n > 0 do
          local p = stack[n]
          stack[n] = nil
          n = n - 1
          local px, py = p % 16, floor(p / 16)
          if py > lowY[comps] then lowY[comps] = py end
          for dy = -1, 1 do
            for dx = -1, 1 do
              if filled(px + dx, py + dy) then
                local q = (py + dy) * 16 + px + dx
                if not comp[q] then
                  comp[q] = comps
                  n = n + 1
                  stack[n] = q
                end
              end
            end
          end
        end
      end
    end
  end
  if comps == 0 then return 0 end
  local depth = depthPixels / 16
  local quads = 0
  local inset = m.inset or 0
  local function insetX(x, dx, y0, y1)
    for k = 1, inset do
      for t = y0, y1 do
        if not filled(x - k * dx, t) then return k - 1 end
      end
    end
    return inset
  end
  local function insetY(y, dy, x0, x1)
    for k = 1, inset do
      for t = x0, x1 do
        if not filled(t, y - k * dy) then return k - 1 end
      end
    end
    return inset
  end
  local function zOf(maxY) return wz + floor(maxY / 8) * 0.5 + 0.25 - depth * 0.5 end
  for x = 0, W - 1 do
    for side = 2, 3 do
      local dx = side == 2 and -1 or 1
      local y = 0
      while y < Hh do
        local start = y
        if filled(x, y) and not filled(x + dx, y) then
          local maxY = lowY[comp[y * 16 + x]]
          while y + 1 < Hh and (y + 1) % 16 ~= 0 and filled(x, y + 1) and not filled(x + dx, y + 1) do y = y + 1 end
          local xa = wx + x / 16
          local za = zOf(maxY)
          local ya = baseY + (maxY - y) / 16
          local yb = baseY + (maxY - start + 1) / 16
          local ua, va = pixelUV(x - dx * insetX(x, dx, start, y), start)
          face(quad, xa, ya, za, xa + 1 / 16, yb, za + depth, ua, va, ua + m.du, va + (y + 1 - start) * m.dv, shade, side)
          quads = quads + 1
        end
        y = y + 1
      end
    end
  end
  for y = 0, Hh - 1 do
    for side = 4, 5 do
      local dy = side == 5 and -1 or 1
      local x = 0
      while x < W do
        local start = x
        if filled(x, y) and not filled(x, y + dy) then
          local maxY = lowY[comp[y * 16 + x]]
          while x + 1 < W and filled(x + 1, y) and not filled(x + 1, y + dy) do x = x + 1 end
          local za = zOf(maxY)
          local ya = baseY + (maxY - y) / 16
          local ua, va = pixelUV(start, y - dy * insetY(y, dy, start, x))
          face(quad, wx + start / 16, ya, za, wx + (x + 1) / 16, ya + 1 / 16, za + depth,
            ua, va, ua + (x + 1 - start) * m.du, va + m.dv, shade, side)
          quads = quads + 1
        end
        x = x + 1
      end
    end
    local x = 0
    while x < W do
      local start = x
      if filled(x, y) then
        local maxY = lowY[comp[y * 16 + x]]
        while x + 1 < W and filled(x + 1, y) do x = x + 1 end
        local za = zOf(maxY)
        local ya = baseY + (maxY - y) / 16
        local ua, va = pixelUV(start, y)
        local ub = ua + (x + 1 - start) * m.du
        face(quad, wx + start / 16, ya, za, wx + (x + 1) / 16, ya + 1 / 16, za + depth, ua, va, ub, va + m.dv, shade, 0)
        face(quad, wx + start / 16, ya, za, wx + (x + 1) / 16, ya + 1 / 16, za + depth, ua, va, ub, va + m.dv, shade, 1)
        quads = quads + 2
      end
      x = x + 1
    end
  end
  return quads
end

function Signs.bind(B)
  local list = B.snap and B.snap.signs
  if not list or next(list) == nil then return nil end
  local S = {}
  local function rec(x, y)
    if not B.inMap(x, y) then return nil end
    return list[y * 256 + x]
  end

  function S.isCell(x, y)
    local r = rec(x, y)
    return r ~= nil and not r.lump
  end

  -- 3ds_port/src/voxel/voxel_sign.c:654
  function S.groundArt(x, y)
    local r = rec(x, y)
    if r and B.metatileUV(r.ground) then return r.ground end
    return nil
  end

  -- 3ds_port/src/voxel/voxel_sign.c:666
  function S.headGround(x, y)
    local r = rec(x, y + 1)
    if r and r.head then return r.headGround end
    r = rec(x, y + 2)
    if r and r.head2 then return r.head2Ground end
    return nil
  end

  -- 3ds_port/src/voxel/voxel_sign.c:600
  local function emitCell(x, y, ground)
    local r = rec(x, y)
    if not r then return false end
    if r.lump then
      V.gen3("Lumps").emit(B, x, y, r.lump, B.snap.treeTier == "stack" and 2 or 1)
      return not ground
    end
    if r.fence then
      if ground then
        local gu0, gv0, gu1, gv1 = B.metatileUV(r.ground)
        if gu0 then B.top(x, y, 0, gu0, gv0, gu1, gv1, 1) end
      end
      V.gen3("Fences").emit(B, x, y, r.fence)
      return true
    end
    local u0, v0, u1, v1 = B.tileUV(x, y)
    if not u0 then return false end
    local m = { u0 = u0, v0 = v0, du = (u1 - u0) / 16, dv = (v1 - v0) / 16, headRows = 0, height = 16,
      inset = r.inset }
    if r.arm then
      if ground then
        local gu0, gv0, gu1, gv1 = B.metatileUV(r.ground)
        if gu0 then B.top(x, y, 0, gu0, gv0, gu1, gv1, 1) end
      end
      m.opaque = r.arm.rows
      Signs.emit(B.quad, x, r.arm.wz, r.arm.baseY, m, Signs.DEPTH, 1)
      return true
    end
    if r.mbox and B.snap.treeTier ~= "stack" then
      if ground then
        local gu0, gv0, gu1, gv1 = B.metatileUV(r.ground)
        if gu0 then B.top(x, y, 0, gu0, gv0, gu1, gv1, 1) end
      end
      V.gen3("Fences").mailbox(B, x, y, r.mbox)
      return true
    end
    if r.head then
      local hu0, hv0 = B.tileUV(x, y - 1)
      if hu0 then m.headU0, m.headV0, m.headRows = hu0, hv0, 16 end
    end
    local rows, head, head2 = r.rows, r.head, r.head2
    if r.low and B.snap.treeTier == "stack" then
      rows, head, head2 = r.low, r.lowHead or r.head, r.lowHead2 or r.head2
    end
    local opaque = {}
    if m.headRows > 0 and head2 then
      local tu0, tv0 = B.tileUV(x, y - 2)
      if tu0 then
        m.bands = { { tu0, tv0 }, { m.headU0, m.headV0 }, { u0, v0 } }
        m.headRows = 32
      end
    end
    if m.bands then
      for i = 1, 16 do opaque[i], opaque[16 + i], opaque[32 + i] = head2[i], head[i], rows[i] end
      m.height = 48
    elseif m.headRows > 0 then
      for i = 1, 16 do opaque[i], opaque[16 + i] = head[i], rows[i] end
      m.height = 32
    else
      for i = 1, 16 do opaque[i] = rows[i] end
    end
    m.opaque = opaque
    if ground then
      local gu0, gv0, gu1, gv1 = B.metatileUV(r.ground)
      if not gu0 then gu0, gv0, gu1, gv1 = B.tileUV(x, y + 1) end
      if gu0 then B.top(x, y, 0, gu0, gv0, gu1, gv1, 1) end
    end
    if r.lampRail then
      local fences = V.gen3("Fences")
      for j = y - 2, y do fences.emit(B, x, j, r.lampRail) end
    end
    Signs.emit(B.quad, x, y - m.headRows / 16 + (r.dz or 0), 0, m, r.depth or Signs.DEPTH, 1)
    return true
  end

  function S.emitCell(x, y) return emitCell(x, y, true) end
  function S.standing(x, y) return emitCell(x, y, false) end
  return S
end

return Signs
