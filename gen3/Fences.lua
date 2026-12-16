local Fences = {}

local floor, abs, cos, sin, pi = math.floor, math.abs, math.cos, math.sin, math.pi

Fences.LINE_Z = 12
Fences.N, Fences.E, Fences.S, Fences.W = 1, 2, 4, 8
local DIRS = { N = { 0, -1, 1, 4 }, E = { 1, 0, 2, 8 }, S = { 0, 1, 4, 1 }, W = { -1, 0, 8, 2 } }

function Fences.allowed(arms)
  local b = 0
  for c in arms:gmatch(".") do b = b + DIRS[c][3] end
  return b
end

local function has(b, bit) return floor(b / bit) % 2 == 1 end

-- 3ds_port/scripts/voxel_fence.py:261
function Fences.connect(fenceAt, x, y)
  local f = fenceAt(x, y)
  if not f then return nil end
  local own = Fences.allowed(f[2])
  local arms = 0
  for _, d in pairs(DIRS) do
    if has(own, d[3]) then
      local n = fenceAt(x + d[1], y + d[2])
      if n and has(Fences.allowed(n[2]), d[4]) then arms = arms + d[3] end
    end
  end
  return arms
end

-- 3ds_port/scripts/voxel_fence.py:306
function Fences.plan(fam, arms, hx)
  local N, E, S, W = has(arms, 1), has(arms, 2), has(arms, 4), has(arms, 8)
  local lz = Fences.LINE_Z
  local straight = (E and W and not N and not S) or (N and S and not E and not W)
  local period, phase = fam.period, fam.phase
  if not hx or hx < 0 then
    if W and not E then
      hx = phase
      while hx + period < 16 do hx = hx + period end
    elseif E and not W then
      hx = phase
    else
      hx = 8
    end
  end
  local parts = {}
  local tall = fam.foot - fam.top
  local function post(px, pz, alongZ, square)
    local w, d = fam.w, square and fam.w or fam.d
    if alongZ then w = d end
    if fam.log then
      parts[#parts + 1] = { "log", px, pz, fam.w / 2, tall }
    else
      parts[#parts + 1] = { "box", px - w / 2, px + w / 2, 0, tall, pz - d / 2, pz + d / 2, "post" }
    end
  end
  if not straight then post(hx, lz, false, true) end
  local function near(p, c) return not straight and abs(p - c) < fam.w end
  local lo, hi = W and 0 or hx, E and 16 or hx
  local zlo, zhi = N and 0 or lz, S and 16 or lz
  if hi > lo then
    for p = phase, 15.999, period do
      if p >= lo and p < hi and not near(p, hx) then post(p, lz, false) end
    end
  end
  if zhi > zlo then
    for p = lz % period, 15.999, period do
      if p >= zlo and p < zhi and not near(p, lz) then post(hx, p, true) end
    end
  end
  for i, r in ipairs(fam.rails) do
    local y0, y1, t = fam.foot - r[2], fam.foot - r[1], r[4]
    if hi > lo then parts[#parts + 1] = { "box", lo, hi, y0, y1, lz - t / 2, lz + t / 2, i } end
    if zhi > zlo then
      local zt, zy1 = r[6] or t, r[5] and fam.foot - r[5] or y1
      parts[#parts + 1] = { "box", hx - zt / 2, hx + zt / 2, y0, zy1, zlo, zhi, i, true }
    end
  end
  return parts
end

function Fences.stakes(fam, xz)
  local parts, tall = {}, fam.foot - fam.top
  for i = 1, #xz - 2, 3 do
    local px, pz, h = xz[i], xz[i + 1], xz[i + 2]
    if h == 0 then h = tall end
    if fam.log then
      for k = 0, math.max(0, floor((h - tall) / fam.period + 0.5)) do
        parts[#parts + 1] = { "log", px, pz - k * fam.period, fam.w / 2, h < tall and h or tall }
      end
    else
      parts[#parts + 1] = { "box", px - fam.w / 2, px + fam.w / 2, 0, h, pz - fam.d / 2, pz + fam.d / 2, "post" }
    end
  end
  return parts
end

function Fences.drum(mid)
  return { ref = mid, post = { 4, 9, 12, 11 }, cap = { 4, 2, 12, 7 }, rails = {} },
    { { "log", 8, 8.5, 6.5, 3, 0, { 4, 11, 10, 13 } }, { "log", 8, 8.5, 5.5, 27 },
      { "log", 8, 8.5, 4.25, 2.5, 27, { 5, 2, 11, 4 } } }
end


local function rectUV(uv, r)
  local du, dv = (uv[3] - uv[1]) / 16, (uv[4] - uv[2]) / 16
  return uv[1] + r[1] * du, uv[2] + r[2] * dv, uv[1] + r[3] * du, uv[2] + r[4] * dv
end

-- 3ds_port/src/voxel/voxel_sign.c:434
local function box(quad, x0, y0, z0, x1, y1, z1, side, top, alongZ)
  local u0, v0, u1, v1 = side[1], side[2], side[3], side[4]
  local a, b, c, d = 1, 0.68, 0.78, 0.78
  quad(x0, y0, z1, u0, v1, a, x1, y0, z1, u1, v1, a, x1, y1, z1, u1, v0, a, x0, y1, z1, u0, v0, a)
  quad(x1, y0, z0, u1, v1, b, x0, y0, z0, u0, v1, b, x0, y1, z0, u0, v0, b, x1, y1, z0, u1, v0, b)
  quad(x0, y0, z1, u0, v1, c, x0, y0, z0, u1, v1, c, x0, y1, z0, u1, v0, c, x0, y1, z1, u0, v0, c)
  quad(x1, y0, z0, u0, v1, d, x1, y0, z1, u1, v1, d, x1, y1, z1, u1, v0, d, x1, y1, z0, u0, v0, d)
  local t0, s0, t1, s1 = top[1], top[2], top[3], top[4]
  if alongZ then
    quad(x0, y1, z0, t0, s0, 1, x1, y1, z0, t0, s1, 1, x1, y1, z1, t1, s1, 1, x0, y1, z1, t1, s0, 1)
  else
    quad(x0, y1, z0, t0, s1, 1, x1, y1, z0, t1, s1, 1, x1, y1, z1, t1, s0, 1, x0, y1, z1, t0, s0, 1)
  end
  return 5
end

-- 3ds_port/scripts/voxel_fence.py:376
local function log(quad, cx, cz, r, h, side, top, y0)
  y0 = y0 or 0
  local pts = {}
  for k = 0, 7 do
    local a = (k + 0.5) * pi / 4
    pts[k] = { cx + r * cos(a), cz + r * sin(a) }
  end
  local u0, v0, u1, v1 = side[1], side[2], side[3], side[4]
  local function uAt(px) return u0 + (px - (cx - r)) / (2 * r) * (u1 - u0) end
  for k = 0, 7 do
    local p, q = pts[k], pts[(k + 1) % 8]
    local mid = (k + 1) * pi / 4
    local nz = sin(mid)
    local s = nz > 0 and 0.78 + 0.22 * nz or 0.78 + 0.1 * nz
    quad(q[1], y0, q[2], uAt(q[1]), v1, s, p[1], y0, p[2], uAt(p[1]), v1, s,
         p[1], y0 + h, p[2], uAt(p[1]), v0, s, q[1], y0 + h, q[2], uAt(q[1]), v0, s)
  end
  local t0, s0, t1, s1 = top[1], top[2], top[3], top[4]
  local function tv(p) return t0 + (p[1] - (cx - r)) / (2 * r) * (t1 - t0), s0 + (p[2] - (cz - r)) / (2 * r) * (s1 - s0) end
  for _, f in ipairs({ { 0, 1, 2, 3 }, { 4, 5, 6, 7 }, { 7, 0, 3, 4 } }) do
    local a, b, c, d = pts[f[1]], pts[f[2]], pts[f[3]], pts[f[4]]
    local au, av = tv(a)
    local bu, bv = tv(b)
    local cu, cv = tv(c)
    local du, dv = tv(d)
    local yt = y0 + h
    quad(a[1], yt, a[2], au, av, 1, b[1], yt, b[2], bu, bv, 1, c[1], yt, c[2], cu, cv, 1, d[1], yt, d[2], du, dv, 1)
  end
  return 11
end

local function runsOf(row)
  local out, x = {}, 0
  while x < 16 do
    if floor(row / 2 ^ x) % 2 == 1 then
      local a = x
      while x + 1 < 16 and floor(row / 2 ^ (x + 1)) % 2 == 1 do x = x + 1 end
      out[#out + 1] = { a, x + 1 }
    end
    x = x + 1
  end
  return out
end

function Fences.bust(B, x, y, mb)
  local bu0, bv0, bu1, bv1 = B.metatileUV(mb.body)
  if not bu0 then return 0 end
  local du, dv = (bu1 - bu0) / 16, (bv1 - bv0) / 16
  local function u(px) return bu0 + px * du end
  local function v(py) return bv0 + py * dv end
  local quad, n = B.quad, 0
  local function q(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, t, s)
    quad(x + ax / 16, ay / 16, y + az / 16, t[1], t[4], s, x + bx / 16, by / 16, y + bz / 16, t[3], t[4], s,
         x + cx / 16, cy / 16, y + cz / 16, t[3], t[2], s, x + dx / 16, dy / 16, y + dz / 16, t[1], t[2], s)
    n = n + 1
  end
  local top, z0, z1, x0, x1 = 12, 2, 14, 1, 15
  local side = { u(2), v(6), u(3), v(15) }
  q(x0, 0, z1, x1, 0, z1, x1, top, z1, x0, top, z1, { u(x0), v(4), u(x1), v(16) }, 1)
  q(x1, 0, z0, x0, 0, z0, x0, top, z0, x1, top, z0, side, 0.72)
  q(x0, 0, z0, x0, 0, z1, x0, top, z1, x0, top, z0, side, 0.8)
  q(x1, 0, z1, x1, 0, z0, x1, top, z0, x1, top, z1, side, 0.8)
  q(x0, top, z0, x1, top, z0, x1, top, z1, x0, top, z1, { u(x0), v(1), u(x1), v(4) }, 1)
  local hu0, hv0, hu1, hv1
  if mb.head then hu0, hv0, hu1, hv1 = B.metatileUV(mb.head) end
  if not (hu0 and mb.mask) then return n end
  local hdu, hdv = (hu1 - hu0) / 16, (hv1 - hv0) / 16
  local zf, k = z1 - 3, 16
  local tu, tv = hu0 + 7.5 * hdu, hv0 + 1.5 * hdv
  if mb.backed then
    local back, h = { u(2), v(6), u(3), v(15) }, top + 24
    q(0, top, z0, 16, top, z0, 16, h, z0, 0, h, z0, back, 0.9)
    q(0, h, z0 - 1, 16, h, z0 - 1, 16, h, z0, 0, h, z0, back, 1)
  end
  local function uAt(px) return hu0 + px * hdu end
  local function hq(a, b, c, d, ya, yb, ua, ub, uc, ud, va, vb, vc, vd, s)
    quad(x + a[1] / 16, ya / 16, y + a[2] / 16, ua, va, s, x + b[1] / 16, ya / 16, y + b[2] / 16, ub, vb, s,
         x + c[1] / 16, yb / 16, y + c[2] / 16, uc, vc, s, x + d[1] / 16, yb / 16, y + d[2] / 16, ud, vd, s)
    n = n + 1
  end
  while k >= 1 do
    local row = mb.mask[k]
    local j = k
    while j > 1 and mb.mask[j - 1] == row do j = j - 1 end
    local ylo, yhi = top + (16 - k) * 1.5, top + (17 - j) * 1.5
    local va, vb = hv0 + (j - 1) * hdv, hv0 + k * hdv
    for _, r in ipairs(runsOf(row)) do
      local cx, rx = (r[1] + r[2]) / 2, (r[2] - r[1]) / 2
      local rz = math.min(5, math.max(1.5, rx * 0.6))
      local pts = {}
      for i = 0, 6 do
        local ang = pi + i * pi / 6
        pts[i] = { cx + rx * cos(ang), zf + rz * sin(ang) }
      end
      local L, R = pts[0], pts[6]
      hq(L, R, R, L, ylo, yhi, uAt(L[1]), uAt(R[1]), uAt(R[1]), uAt(L[1]), vb, vb, va, va, 1)
      for i = 0, 5 do
        local p, q = pts[i], pts[i + 1]
        local mid = pi + (i + 0.5) * pi / 6
        local sh = 0.8 + 0.08 * sin(mid)
        hq(q, p, p, q, ylo, yhi, uAt(q[1]), uAt(p[1]), uAt(p[1]), uAt(q[1]), vb, vb, va, va, sh)
      end
      local C = { cx, zf }
      for i = 0, 5 do
        local p, q = pts[i], pts[i + 1]
        hq(C, p, q, q, yhi, yhi, tu, tu, tu, tu, tv, tv, tv, tv, 1)
      end
    end
    k = j - 1
  end
  return n
end

function Fences.mailbox(B, x, y, mb)
  if mb.bust then return Fences.bust(B, x, y, mb) end
  local bu0, bv0, bu1, bv1 = B.metatileUV(mb.body)
  if not bu0 then return 0 end
  local hu0, hv0, hu1, hv1 = B.metatileUV(mb.head or mb.body)
  local bdu, bdv, hdu, hdv = (bu1 - bu0) / 16, (bv1 - bv0) / 16, (hu1 - hu0) / 16, (hv1 - hv0) / 16
  local function bu(px) return bu0 + px * bdu end
  local function bv(py) return bv0 + py * bdv end
  local quad, n = B.quad, 0
  local function q(ax, ay, az, au, av, bx, by, bz, bu_, bv_, cx, cy, cz, cu, cv, dx, dy, dz, du, dv, s)
    quad(x + ax / 16, ay / 16, y + az / 16, au, av, s, x + bx / 16, by / 16, y + bz / 16, bu_, bv_, s,
         x + cx / 16, cy / 16, y + cz / 16, cu, cv, s, x + dx / 16, dy / 16, y + dz / 16, du, dv, s)
    n = n + 1
  end
  local x0, x1, z0, z1, y0, y1, r = 2, 14, 3, 13, 4, 15, 6
  local wu0, wv0, wu1, wv1 = bu(6), bv(0), bu(10), bv(1)
  q(7, 0, 9, bu(7), bv(16), 9, 0, 9, bu(9), bv(16), 9, y0, 9, bu(9), bv(12), 7, y0, 9, bu(7), bv(12), 1)
  q(7, 0, 7, bu(7), bv(16), 7, 0, 9, bu(9), bv(16), 7, y0, 9, bu(9), bv(12), 7, y0, 7, bu(7), bv(12), 0.8)
  q(9, 0, 9, bu(7), bv(16), 9, 0, 7, bu(9), bv(16), 9, y0, 7, bu(9), bv(12), 9, y0, 9, bu(7), bv(12), 0.8)
  q(x0, y0, z1, bu(x0), bv(11), x1, y0, z1, bu(x1), bv(11), x1, y1, z1, bu(x1), bv(0), x0, y1, z1, bu(x0), bv(0), 1)
  q(x1, y0, z0, wu0, wv1, x0, y0, z0, wu1, wv1, x0, y1, z0, wu1, wv0, x1, y1, z0, wu0, wv0, 0.9)
  q(x0, y0, z0, wu0, wv1, x0, y0, z1, wu1, wv1, x0, y1, z1, wu1, wv0, x0, y1, z0, wu0, wv0, 0.9)
  q(x1, y0, z1, wu0, wv1, x1, y0, z0, wu1, wv1, x1, y1, z0, wu1, wv0, x1, y1, z1, wu0, wv0, 0.9)
  local cx, steps = (x0 + x1) / 2, 6
  local tu0, tv0, tu1, tv1 = hu0 + 6 * hdu, hv0 + 12 * hdv, hu0 + 10 * hdu, hv0 + 14 * hdv
  local function arc(k)
    local a = math.pi * k / steps
    return cx + r * math.cos(a), y1 + r * math.sin(a)
  end
  for k = 0, steps - 1 do
    local ax, ay = arc(k)
    local bx, by = arc(k + 1)
    q(ax, ay, z1, tu0, tv1, ax, ay, z0, tu1, tv1, bx, by, z0, tu1, tv0, bx, by, z1, tu0, tv0, 1)
    local function fu(px) return hu0 + px * hdu end
    local function fv(py) return hv0 + (16 - (py - y1)) * hdv end
    q(cx, y1, z1, fu(cx), fv(y1), ax, ay, z1, fu(ax), fv(ay), bx, by, z1, fu(bx), fv(by), bx, by, z1, fu(bx), fv(by), 1)
  end
  return n
end

function Fences.emit(B, x, y, f)
  local u0, v0, u1, v1 = B.metatileUV(f.fam.ref)
  if not u0 then return 0 end
  local uv = { u0, v0, u1, v1 }
  local fam = f.fam
  local postUV = { rectUV(uv, fam.post) }
  local capUV = { rectUV(uv, fam.cap) }
  local railUV = {}
  for i, r in ipairs(fam.rails) do railUV[i] = { rectUV(uv, r[3]) } end
  local quad, n = B.quad, 0
  local function wq(x1, y1, z1, a1, b1, s1, x2, y2, z2, a2, b2, s2, x3, y3, z3, a3, b3, s3, x4, y4, z4, a4, b4, s4)
    quad(x + x1 / 16, y1 / 16, y + z1 / 16, a1, b1, s1, x + x2 / 16, y2 / 16, y + z2 / 16, a2, b2, s2,
         x + x3 / 16, y3 / 16, y + z3 / 16, a3, b3, s3, x + x4 / 16, y4 / 16, y + z4 / 16, a4, b4, s4)
  end
  for _, p in ipairs(f.parts) do
    if p[1] == "log" then
      n = n + log(wq, p[2], p[3], p[4], p[5], p[7] and { rectUV(uv, p[7]) } or postUV, capUV, p[6])
    else
      local side = p[8] == "post" and postUV or railUV[p[8]]
      local top = p[8] == "post" and capUV or side
      n = n + box(wq, p[2], p[4], p[6], p[3], p[5], p[7], side, top, p[9])
    end
  end
  return n
end

return Fences
