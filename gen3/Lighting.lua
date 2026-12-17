local Lighting = {}

local floor, ceil, sqrt, abs, min, max = math.floor, math.ceil, math.sqrt, math.abs, math.min, math.max

-- 3ds_port/src/voxel/voxel_lighting.h:26
Lighting.AMBIENT = 0.70
Lighting.DRAWN = 0.95
Lighting.REACH = 8
-- 3ds_port/src/voxel/voxel_lighting.c:112
Lighting.NW = { 0.85, 0.55 }
Lighting.RES = 4
Lighting.CONTACT = 0.035
-- 3ds_port/src/voxel/voxel_grade.c:13
Lighting.GRADE = 1.30

-- 3ds_port/src/voxel/voxel_lighting.c:786
local SURFACE_BIAS = 0.03
local RAY_BIAS = 0.04
local NEG = -1e9
local STEP_SPLIT = 0.25

local SOLID = { body = true, ring = true, bodyWater = true, ringWater = true }
local CARD = { grass = true, flowers = true }
local MODEL = { vox = true, ringVox = true, cards = true }
local WATER = { bodyWater = true, ringWater = true }

function Lighting.pack(art, light)
  local sign = art < 0 and -1 or 1
  art = abs(art)
  if art > 1 then art = 1 end
  if light < 0 then light = 0 elseif light > 1 then light = 1 end
  return sign * (2 * (1 + floor(light * 254 + 0.5)) + art)
end

function Lighting.unpack(v, strength)
  local s = abs(v)
  if s < 2 then return s end
  local q = floor(s * 0.5)
  local art = s - 2 * q
  local light = (q - 1) / 254
  return art * (1 + (light - 1) * (strength or 1))
end

-- 3ds_port/src/voxel/voxel_lighting.c:1491
local function faceOf(nx, ny, nz, dx, dz, amb)
  local len = sqrt(nx * nx + ny * ny + nz * nz)
  if len <= 0 then return 1 end
  local f = (ny - dx * nx - dz * nz) / len
  if f <= 0 then return amb end
  if f >= 1 then return 1 end
  return amb + (1 - amb) * f
end
Lighting.face = faceOf

local function near(a, b) return abs(a - b) < 0.006 end

function Lighting.begin(B, snap, sinks)
  if not (snap and snap.outdoor and not snap.indoor) then return nil end
  local sun = snap.sun or Lighting.NW
  local DX, DZ = sun[1] or Lighting.NW[1], sun[2] or Lighting.NW[2]
  local AMB = Lighting.AMBIENT
  local DRAWN = snap.rse == true and AMB or Lighting.DRAWN
  local nameOf = {}
  for k, s in pairs(sinks) do nameOf[s] = k end
  if B and sinks.vox then
    B.patchSink = { pushRaw = sinks.vox.pushRaw }
    nameOf[B.patchSink] = "body"
  end
  local sinkList, sinkId = {}, {}
  local Q, nq = {}, 0
  local L = { stats = { quads = 0, rays = 0, steps = 0 } }

  function L.push(sink, x1, y1, z1, p1, u1, v1, s1, x2, y2, z2, p2, u2, v2, s2,
                  x3, y3, z3, p3, u3, v3, s3, x4, y4, z4, p4, u4, v4, s4)
    local id = sinkId[sink]
    if not id then
      id = #sinkList + 1
      sinkList[id] = sink
      sinkId[sink] = id
    end
    local o = nq
    Q[o + 1], Q[o + 2], Q[o + 3], Q[o + 4], Q[o + 5], Q[o + 6], Q[o + 7] = x1, y1, z1, p1, u1, v1, s1
    Q[o + 8], Q[o + 9], Q[o + 10], Q[o + 11], Q[o + 12], Q[o + 13], Q[o + 14] = x2, y2, z2, p2, u2, v2, s2
    Q[o + 15], Q[o + 16], Q[o + 17], Q[o + 18], Q[o + 19], Q[o + 20], Q[o + 21] = x3, y3, z3, p3, u3, v3, s3
    Q[o + 22], Q[o + 23], Q[o + 24], Q[o + 25], Q[o + 26], Q[o + 27], Q[o + 28] = x4, y4, z4, p4, u4, v4, s4
    Q[o + 29] = id
    nq = o + 29
  end

  local crowns = {}
  function L.crown(cx, cy, cz, rx, ry, rz)
    crowns[#crowns + 1] = { cx, cy, cz, rx, ry, rz }
  end

  local pts, np = {}, 0
  function L.caster(x, y, z)
    pts[np + 1], pts[np + 2], pts[np + 3] = x, y, z
    np = np + 3
  end
  L.sun = { DX, DZ }

  function L.flush(progress)
    local quads = nq / 29
    local tick = 256 * 29
    local clock = (love and love.timer and love.timer.getTime) or os.clock
    local t0 = clock()
    L.stats.quads = quads
    if quads == 0 then return end
    local kindOf = {}
    for id, s in ipairs(sinkList) do kindOf[id] = nameOf[s] or "body" end

    local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
    for o = 0, nq - 29, 29 do
      for c = 0, 3 do
        local x, z = Q[o + c * 7 + 1], Q[o + c * 7 + 3]
        if x < x0 then x0 = x end
        if x > x1 then x1 = x end
        if z < z0 then z0 = z end
        if z > z1 then z1 = z end
      end
    end
    for j = 1, np, 3 do
      local x, z = pts[j], pts[j + 2]
      if x < x0 then x0 = x end
      if x > x1 then x1 = x end
      if z < z0 then z0 = z end
      if z > z1 then z1 = z end
    end
    x0, z0 = floor(x0) - 1, floor(z0) - 1
    x1, z1 = ceil(x1) + 1, ceil(z1) + 1
    local RES = Lighting.RES
    local NX, NZ = (x1 - x0) * RES, (z1 - z0) * RES
    local Hf = {}
    for i = 0, NX * NZ - 1 do Hf[i] = NEG end
    local CL, CH = {}, {}
    local NX1, NZ1 = NX - 1, NZ - 1
    local PX, PZ = {}, {}
    for i = 0, NX - 1 do PX[i] = x0 + (i + 0.5) / RES end
    for k = 0, NZ - 1 do PZ[k] = z0 + (k + 0.5) / RES end

    local function fillTri(ax, ay, az, bx, by, bz, cx, cy, cz)
      local d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
      if abs(d) < 1e-9 then return end
      local id = 1 / d
      local lx, hx, lz, hz = ax, ax, az, az
      if bx < lx then lx = bx elseif bx > hx then hx = bx end
      if cx < lx then lx = cx elseif cx > hx then hx = cx end
      if bz < lz then lz = bz elseif bz > hz then hz = bz end
      if cz < lz then lz = cz elseif cz > hz then hz = cz end
      local i0 = floor((lx - x0) * RES - 0.5)
      local i1 = ceil((hx - x0) * RES - 0.5)
      local k0 = floor((lz - z0) * RES - 0.5)
      local k1 = ceil((hz - z0) * RES - 0.5)
      if i0 < 0 then i0 = 0 end
      if k0 < 0 then k0 = 0 end
      if i1 > NX1 then i1 = NX1 end
      if k1 > NZ1 then k1 = NZ1 end
      local ea, eb, fa, fb = bz - cz, cx - bx, cz - az, ax - cx
      for k = k0, k1 do
        local dz = PZ[k] - cz
        local ra, rb = eb * dz, fb * dz
        local row = k * NX
        for i = i0, i1 do
          local dx = PX[i] - cx
          local wa = (ea * dx + ra) * id
          local wb = (fa * dx + rb) * id
          local wc = 1 - wa - wb
          if wa >= -1e-6 and wb >= -1e-6 and wc >= -1e-6 then
            local y = wa * ay + wb * by + wc * cy
            if y > Hf[row + i] then Hf[row + i] = y end
          end
        end
      end
    end

    local function fillRect(ax, az, cx, cz, y)
      local lo, hi = min(ax, cx), max(ax, cx)
      local i0 = max(0, ceil((lo - x0) * RES - 0.5 - 1e-6))
      local i1 = min(NX - 1, floor((hi - x0) * RES - 0.5 + 1e-6))
      lo, hi = min(az, cz), max(az, cz)
      local k0 = max(0, ceil((lo - z0) * RES - 0.5 - 1e-6))
      local k1 = min(NZ - 1, floor((hi - z0) * RES - 0.5 + 1e-6))
      for k = k0, k1 do
        local row = k * NX
        for j = row + i0, row + i1 do
          if y > Hf[j] then Hf[j] = y end
        end
      end
    end

    local nX, nY, nZ = {}, {}, {}
    local function vkey(x, y, z)
      return (floor(x * 64 + 0.5) * 65536 + floor(z * 64 + 0.5)) * 4096 + floor(y * 64 + 0.5)
    end

    for o = 0, nq - 29, 29 do
      if progress and o % tick == 0 then progress(0.35 + 0.15 * o / nq) end
      local kind = kindOf[Q[o + 29]]
      if not CARD[kind] or (Q[o + 2] == Q[o + 9] and Q[o + 2] == Q[o + 16]) then
        local ax, ay, az = Q[o + 1], Q[o + 2], Q[o + 3]
        local bx, by, bz = Q[o + 8], Q[o + 9], Q[o + 10]
        local cx, cy, cz = Q[o + 15], Q[o + 16], Q[o + 17]
        local dx, dy, dz = Q[o + 22], Q[o + 23], Q[o + 24]
        local ux, uy, uz = cx - ax, cy - ay, cz - az
        local vx, vy, vz = dx - bx, dy - by, dz - bz
        local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        local len = sqrt(nx * nx + ny * ny + nz * nz)
        if len > 1e-9 and abs(ny) > 0.15 * len then
          if ay == by and ay == cy and ay == dy and ((ax == bx and cx == dx and az == dz and bz == cz)
              or (az == bz and cz == dz and ax == dx and bx == cx)) then
            fillRect(ax, az, cx, cz, ay)
          else
            fillTri(ax, ay, az, bx, by, bz, cx, cy, cz)
            fillTri(ax, ay, az, cx, cy, cz, dx, dy, dz)
          end
          if SOLID[kind] and not WATER[kind] and near(abs(Q[o + 7]), 1)
              and not (ay == by and ay == cy and ay == dy) then
            if ny < 0 then nx, ny, nz = -nx, -ny, -nz end
            nx, ny, nz = nx / len, ny / len, nz / len
            for c = 0, 3 do
              local b = o + c * 7
              local key = vkey(Q[b + 1], Q[b + 2], Q[b + 3])
              local ox = nX[key]
              if not ox then
                nX[key], nY[key], nZ[key] = nx, ny, nz
              else
                nX[key], nY[key], nZ[key] = ox + nx, nY[key] + ny, nZ[key] + nz
              end
            end
          end
        end
      end
    end

    for o = 0, nq - 29, 29 do
      local y = Q[o + 2]
      if y == Q[o + 9] and y == Q[o + 16] and y == Q[o + 23] and SOLID[kindOf[Q[o + 29]]] then
        for c = 0, 3 do
          local b = o + c * 7
          local key = vkey(Q[b + 1], y, Q[b + 3])
          local ox = nX[key]
          if ox then nY[key] = nY[key] + 1 end
        end
      end
    end

    for j = 1, np, 3 do
      local i = floor((pts[j] - x0) * RES)
      local k = floor((pts[j + 2] - z0) * RES)
      if i >= 0 and i < NX and k >= 0 and k < NZ then
        local y, c = pts[j + 1], k * NX + i
        if y > Hf[c] then Hf[c] = y end
      end
    end

    local t1 = clock()
    -- 3ds_port/src/voxel/voxel_lighting.c:831
    for _, e in ipairs(crowns) do
      local cx, cy, cz, rx, ry, rz = e[1], e[2], e[3], e[4], e[5], e[6]
      local i0 = max(0, floor((cx - rx - x0) * RES))
      local i1 = min(NX - 1, ceil((cx + rx - x0) * RES))
      local k0 = max(0, floor((cz - rz - z0) * RES))
      local k1 = min(NZ - 1, ceil((cz + rz - z0) * RES))
      for k = k0, k1 do
        local dz = (z0 + (k + 0.5) / RES - cz) / rz
        for i = i0, i1 do
          local dx = (x0 + (i + 0.5) / RES - cx) / rx
          local r = 1 - dx * dx - dz * dz
          if r > 0 then
            local span = ry * sqrt(r)
            local j = k * NX + i
            local lo, hi = cy - span, cy + span
            if not CL[j] or lo < CL[j] then CL[j] = lo end
            if not CH[j] or hi > CH[j] then CH[j] = hi end
          end
        end
      end
    end

    local t2 = clock()
    local BS = 4 * RES
    local BX, BZ = ceil(NX / BS), ceil(NZ / BS)
    local blockTop, cellTop = {}, {}
    local CX = ceil(NX / RES)
    for b = 0, BX * BZ - 1 do blockTop[b] = NEG end
    for c = 0, CX * ceil(NZ / RES) - 1 do cellTop[c] = NEG end
    for k = 0, NZ - 1 do
      local cz = floor(k / RES) * CX
      local row = k * NX
      for ci = 0, CX - 1 do
        local t = cellTop[cz + ci]
        local j0 = row + ci * RES
        for j = j0, min(j0 + RES, row + NX) - 1 do
          local v = Hf[j]
          if v > t then t = v end
          v = CH[j]
          if v and v > t then t = v end
        end
        cellTop[cz + ci] = t
      end
    end
    local CZ = ceil(NZ / RES)
    for ck = 0, CZ - 1 do
      local b0 = floor(ck * RES / BS) * BX
      for ci = 0, CX - 1 do
        local t = cellTop[ck * CX + ci]
        local b = b0 + floor(ci * RES / BS)
        if t > blockTop[b] then blockTop[b] = t end
      end
    end
    local function topNear(x, z)
      local ci0, ci1 = floor(x - 0.3 - x0), floor(x + 0.3 - x0)
      local ck0, ck1 = floor(z - 0.3 - z0), floor(z + 0.3 - z0)
      local t = NEG
      for ck = ck0, ck1 do
        for ci = ci0, ci1 do
          local v = cellTop[ck * CX + ci]
          if v and v > t then t = v end
        end
      end
      return t
    end

    local t3 = clock()
    local function heightAt(x, z)
      local fx, fz = (x - x0) * RES - 0.5, (z - z0) * RES - 0.5
      local i, k = floor(fx), floor(fz)
      if i < 0 or k < 0 or i >= NX - 1 or k >= NZ - 1 then
        i, k = floor(fx + 0.5), floor(fz + 0.5)
        if i < 0 or k < 0 or i >= NX or k >= NZ then return NEG end
        return Hf[k * NX + i]
      end
      local j = k * NX + i
      local a, b, c, d = Hf[j], Hf[j + 1], Hf[j + NX], Hf[j + NX + 1]
      local lo, hi = a, a
      if b < lo then lo = b elseif b > hi then hi = b end
      if c < lo then lo = c elseif c > hi then hi = c end
      if d < lo then lo = d elseif d > hi then hi = d end
      if hi - lo > STEP_SPLIT then
        local tx, tz = fx - i, fz - k
        local east = tx > 0.5 or (tx == 0.5 and DX < 0)
        local south = tz > 0.5 or (tz == 0.5 and DZ < 0)
        if east then
          return south and d or b
        end
        return south and c or a
      end
      local tx, tz = fx - i, fz - k
      return (a + (b - a) * tx) * (1 - tz) + (c + (d - c) * tx) * tz
    end
    L.heightAt = heightAt

    local function occludes(x, y, z)
      if y < heightAt(x, z) - SURFACE_BIAS then return true end
      local i, k = floor((x - x0) * RES), floor((z - z0) * RES)
      if i < 0 or k < 0 or i >= NX or k >= NZ then return false end
      local j = k * NX + i
      local lo = CL[j]
      return lo ~= nil and y >= lo and y < CH[j]
    end

    local steps = 0
    local reach = Lighting.REACH
    local function ceilingFor(x, z)
      local ex, ez = x - DX * reach, z - DZ * reach
      local lx, hx, lz, hz = x, ex, z, ez
      if ex < x then lx, hx = ex, x end
      if ez < z then lz, hz = ez, z end
      local bi0 = floor(((lx - x0) * RES) / BS)
      local bi1 = floor(((hx - x0) * RES) / BS)
      local bk0 = floor(((lz - z0) * RES) / BS)
      local bk1 = floor(((hz - z0) * RES) / BS)
      if bi0 < 0 then bi0 = 0 end
      if bk0 < 0 then bk0 = 0 end
      if bi1 >= BX then bi1 = BX - 1 end
      if bk1 >= BZ then bk1 = BZ - 1 end
      local top = NEG
      for bk = bk0, bk1 do
        for bi = bi0, bi1 do
          local t = blockTop[bk * BX + bi]
          if t > top then top = t end
        end
      end
      return top
    end

    -- 3ds_port/src/voxel/voxel_lighting.c:1034
    local function lit(x, y, z)
      local top = ceilingFor(x, z)
      for step = 1, reach * 4 do
        local r = (step - 0.5) * 0.25
        local ry = y + r + RAY_BIAS
        if ry >= top then break end
        steps = steps + 1
        if occludes(x - DX * r, ry, z - DZ * r) then return false end
      end
      return true
    end

    -- 3ds_port/src/voxel/voxel_lighting.c:1206
    local function contact(x, y, z)
      local yy = y + 0.3
      if topNear(x, z) < yy - SURFACE_BIAS then return 1 end
      if y - heightAt(x, z) > 0.41 then return 1 end
      local n = 0
      if occludes(x - 0.28, yy, z) then n = n + 1 end
      if occludes(x + 0.28, yy, z) then n = n + 1 end
      if occludes(x, yy, z - 0.28) then n = n + 1 end
      if occludes(x, yy, z + 0.28) then n = n + 1 end
      return 1 - Lighting.CONTACT * n
    end

    local cache = {}
    local rays, dark = 0, 0
    local function shadeAt(x, y, z, face)
      local key = (floor(x * 64 + 0.5) * 65536 + floor(z * 64 + 0.5)) * 4096 + floor(y * 64 + 0.5)
      local v = cache[key]
      if face <= AMB + 0.001 then
        if v == nil then
          v = contact(x, y, z)
          cache[key] = v
        elseif v > 3 then
          v = v - 4
        elseif v > 1.5 then
          v = v - 2
        end
        return AMB * v
      end
      if v == nil or v <= 1.5 then
        if v == nil then v = contact(x, y, z) end
        rays = rays + 1
        if lit(x, y, z) then v = v + 2 else v, dark = v + 4, dark + 1 end
        cache[key] = v
      end
      if v > 3 then return AMB * (v - 4) end
      return face * (v - 2)
    end
    L.shadeAt = shadeAt

    local pack = Lighting.pack
    local lx, ly, lz, lp, lu, lv, ls = {}, {}, {}, {}, {}, {}, {}
    local out = {}

    local function emit(sink, a, b, c, d)
      sink.pushRaw(lx[a] * 16, ly[a] * 16, lp[a] * 16, lx[b] * 16, ly[b] * 16, lp[b] * 16,
                   lx[c] * 16, ly[c] * 16, lp[c] * 16, lx[d] * 16, ly[d] * 16, lp[d] * 16,
                   lu[a], lv[a], lu[b], lv[b], lu[c], lv[c], lu[d], lv[d],
                   pack(ls[a], out[a]), pack(ls[b], out[b]), pack(ls[c], out[c]), pack(ls[d], out[d]))
    end

    local function emitFlat(sink)
      if abs(out[1] - out[3]) > abs(out[2] - out[4]) then
        emit(sink, 2, 3, 4, 1)
      else
        emit(sink, 1, 2, 3, 4)
      end
    end

    -- 3ds_port/src/voxel/voxel_lighting.c:1849
    local function modelFace(nx, ny, nz, drawn)
      local flip
      if near(drawn, 0.90) then flip = false
      elseif near(drawn, 0.80) then flip = nx > 0
      elseif near(drawn, 0.72) then flip = nx < 0
      elseif near(drawn, 0.66) then flip = ny + nz > 0
      else flip = ny + nz < 0 end
      if flip then nx, ny, nz = -nx, -ny, -nz end
      return faceOf(nx, ny, nz, DX, DZ, near(drawn, 1) and DRAWN or AMB)
    end

    for o = 0, nq - 29, 29 do
      if progress and o % tick == 0 then progress(0.5 + 0.49 * o / nq) end
      local id = Q[o + 29]
      local kind = kindOf[id]
      local sink = sinkList[id]
      if MODEL[kind] then
        local ax, ay, az, bx, by, bz = Q[o + 1], Q[o + 2], Q[o + 3], Q[o + 8], Q[o + 9], Q[o + 10]
        local cx, cy, cz, dx, dy, dz = Q[o + 15], Q[o + 16], Q[o + 17], Q[o + 22], Q[o + 23], Q[o + 24]
        local ux, uy, uz = cx - ax, cy - ay, cz - az
        local vx, vy, vz = dx - bx, dy - by, dz - bz
        local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        local len = sqrt(nx * nx + ny * ny + nz * nz)
        local s1, s2, s3, s4 = Q[o + 7], Q[o + 14], Q[o + 21], Q[o + 28]
        local p = pack(1, len > 1e-9 and modelFace(nx, ny, nz, abs(s1)) or 1)
        sink.pushRaw(ax * 16, ay * 16, Q[o + 4] * 16, bx * 16, by * 16, Q[o + 11] * 16,
                     cx * 16, cy * 16, Q[o + 18] * 16, dx * 16, dy * 16, Q[o + 25] * 16,
                     Q[o + 5], Q[o + 6], Q[o + 12], Q[o + 13], Q[o + 19], Q[o + 20], Q[o + 26], Q[o + 27],
                     s1 < 0 and -p or p, s2 < 0 and -p or p, s3 < 0 and -p or p, s4 < 0 and -p or p)
      else
        for c = 1, 4 do
          local b = o + (c - 1) * 7
          lx[c], ly[c], lz[c], lp[c], lu[c], lv[c], ls[c] = Q[b + 1], Q[b + 2], Q[b + 3], Q[b + 4], Q[b + 5], Q[b + 6], Q[b + 7]
        end
        local ux, uy, uz = lx[3] - lx[1], ly[3] - ly[1], lz[3] - lz[1]
        local vx, vy, vz = lx[4] - lx[2], ly[4] - ly[2], lz[4] - lz[2]
        local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        local len = sqrt(nx * nx + ny * ny + nz * nz)
        local level = ly[1] == ly[2] and ly[1] == ly[3] and ly[1] == ly[4]
        if WATER[kind] then
          for c = 1, 4 do out[c] = shadeAt(lx[c], ly[c], lz[c], 1) end
          emit(sink, 1, 2, 3, 4)
        elseif CARD[kind] and not level then
          if ny < 0 then nx, ny, nz = -nx, -ny, -nz end
          if len > 1e-9 then nx, ny, nz = nx / len, ny / len + 1, nz / len end
          -- 3ds_port/src/voxel/voxel_lighting.c:1727
          local f = faceOf(nx, ny, nz, DX, DZ, AMB)
          for c = 1, 4 do out[c] = shadeAt(lx[c], ly[c], lz[c], f) end
          emit(sink, 1, 2, 3, 4)
        else
          local art = abs(ls[1])
          if near(art, 0.60) then
            if nz < 0 then nx, ny, nz = -nx, -ny, -nz end
          elseif near(art, 0.50) then
            if nz > 0 then nx, ny, nz = -nx, -ny, -nz end
          elseif near(art, 0.65) then
            if nx > 0 then nx, ny, nz = -nx, -ny, -nz end
          elseif near(art, 0.55) then
            if nx < 0 then nx, ny, nz = -nx, -ny, -nz end
          elseif ny < -0.05 * len or (abs(ny) <= 0.05 * len and nz < 0) then
            nx, ny, nz = -nx, -ny, -nz
          end
          local flat = level and abs(lx[1] + lx[3] - lx[2] - lx[4]) < 0.001
            and abs(lz[1] + lz[3] - lz[2] - lz[4]) < 0.001
            and abs(lu[1] + lu[3] - lu[2] - lu[4]) < 0.0001 and abs(lv[1] + lv[3] - lv[2] - lv[4]) < 0.0001
          local smooth = not level and near(art, 1) and len > 1e-9 and abs(ny) > 0.15 * len
          local f = faceOf(nx, ny, nz, DX, DZ, AMB)
          for c = 1, 4 do
            local fc = f
            if smooth then
              local key = vkey(lx[c], ly[c], lz[c])
              local ox = nX[key]
              if ox then fc = faceOf(ox, nY[key], nZ[key], DX, DZ, AMB) end
            end
            out[c] = shadeAt(lx[c], ly[c], lz[c], fc)
          end
          if flat then
            emitFlat(sink)
          else
            emit(sink, 1, 2, 3, 4)
          end
        end
      end
    end
    L.stats.rays, L.stats.steps, L.stats.dark = rays, steps, dark
    local t4 = clock()
    L.stats.ms = { raster = (t1 - t0) * 1000, crowns = (t2 - t1) * 1000, blocks = (t3 - t2) * 1000,
      shade = (t4 - t3) * 1000, cells = NX * NZ }
    Q, nq = nil, 0
  end

  return L
end

-- 3ds_port/src/voxel/voxel_lighting.c:831
function Lighting.treeCrowns(L, snap, B, Trees)
  local t = Trees and Trees.table and Trees.table(snap)
  if not (t and t.part) then return 0 end
  local W, H, RR, ww = snap.W, snap.H, snap.R, snap.w
  local mids, ring = snap.mids, snap.ringMask
  local SMALL, GRASS = Trees.SMALL, Trees.GRASS
  local reach = Trees.RING and Trees.RING[snap.treeTier or "full"] or math.huge
  local seen, n = {}, 0
  for y = -RR, H + RR - 1 do
    for x = -RR, W + RR - 1 do
      local i = (y + RR) * ww + (x + RR)
      local inside = B.inMap(x, y)
      local m = mids[i]
      local d = max(-x, x - W + 1, -y, y - H + 1)
      if m and m >= 0 and (inside or (ring[i] and d <= reach)) then
        local part = t.part(m)
        if part and part >= 0 and part ~= GRASS then
          local g = inside and B.cell(x, y) or nil
          local lift = g and g[13] / 16 or 0
          if part == SMALL then
            L.crown(x + 0.5, B.base + lift + 0.80, B.sunZ(y + 0.35 + lift), 0.48, 0.62, 0.55)
            n = n + 1
          elseif part <= 3 then
            local col, row = part % 2, floor(part / 2)
            local key = (y - row + RR) * (ww + 2) + (x - col + RR)
            if not seen[key] then
              seen[key] = true
              L.crown(x - col + 1, B.base + lift + 0.95, B.sunZ(y - row + 0.65 + lift), 0.95, 0.67, 0.65)
              n = n + 1
            end
          end
        end
      end
    end
  end
  return n
end

-- 3ds_port/src/voxel/voxel_lighting.c:890
function Lighting.seamCasters(L, snap, P, E3ds)
  local seams = snap.seams
  if not (L and seams and seams[1]) then return 0 end
  local W, H, R, RES, LEAN = snap.W, snap.H, Lighting.REACH + 1, Lighting.RES, E3ds.LEAN
  local DX, DZ = L.sun[1], L.sun[2]
  local xa, xb = DX > 0.05 and -R or 0, DX < -0.05 and W + R or W
  local za, zb = DZ > 0.05 and -R or 0, DZ < -0.05 and H + R or H
  local liftAt, shiftAt, caster = E3ds.liftAt, E3ds.shiftAt, L.caster
  local n = 0
  for _, e in ipairs(seams) do
    local cx0, cx1 = max(0, xa - e.ox), min(e.W, xb - e.ox) - 1
    local cz0, cz1 = max(0, za - e.oy), min(e.H, zb - e.oy) - 1
    local Pn = cx0 <= cx1 and cz0 <= cz1 and E3ds.parse(e.blob)
    if Pn then
      local step = E3ds.seamStep(P, 0, 0, W, H, Pn, e.ox, e.oy, e.W, e.H) / 16
      local nb = Pn.base / 16
      for cz = cz0, cz1 do
        for sz = 0, RES - 1 do
          local fz = cz + (sz + 0.5) / RES
          for cx = cx0, cx1 do
            for sx = 0, RES - 1 do
              local fx = cx + (sx + 0.5) / RES
              local y = liftAt(Pn, fx, fz, nb)
              caster(fx + e.ox, y + step, fz + shiftAt(Pn, fx, fz, nb) + LEAN * y + e.oy + step)
              n = n + 1
            end
          end
        end
      end
    end
  end
  return n
end

return Lighting
