local V = ...

local E3ds = V.gen3("E3ds")

local MesherExtra = {}

local abs, floor, min, max, ceil = math.abs, math.floor, math.min, math.max, math.ceil
local LEAN = E3ds.LEAN
local N, R = 4, 5
-- 3ds_port/src/voxel/voxel_mesh_builder.c:31
local SHADE_TOP, SHADE_SOUTH, SHADE_WEST, SHADE_EAST = 1.00, 0.60, 0.65, 0.55
-- 3ds_port/src/voxel/voxel_regions.h:27
local ROLE_LEDGE = 2

local function bit(v, i) return floor(v / 2 ^ i) % 2 == 1 end

-- 3ds_port/src/voxel/voxel_mesh_builder.c:2219
local function cornersSpan(p)
  local ux, uy, uz = p[2][1] - p[1][1], p[2][2] - p[1][2], p[2][3] - p[1][3]
  local vx, vy, vz = p[3][1] - p[1][1], p[3][2] - p[1][2], p[3][3] - p[1][3]
  local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
  return nx * nx + ny * ny + nz * nz > 1e-10
end

-- 3ds_port/src/voxel/voxel_mesh_builder.c:2230
local function faceCheek(p, facing)
  local nx = 0
  for i = 1, 4 do
    local a, b = p[i], p[i % 4 + 1]
    nx = nx + (a[2] - b[2]) * (a[3] + b[3])
  end
  if nx * facing < 0 then p[2], p[4] = p[4], p[2] end
  if not cornersSpan(p) then p[1], p[2], p[3], p[4] = p[3], p[4], p[1], p[2] end
end
MesherExtra.faceCheek = faceCheek

function MesherExtra.signs(B)
  return V.gen3("Signs").bind(B)
end

function MesherExtra.bind(B, F)
  local X = {}
  local P = B.P
  local cell, cutAt, inMap, tileUV, metatileUV = F.cell, F.cutAt, F.inMap, F.tileUV, F.metatileUV
  local quad, tri, vquad, placeZ, wallBands, sunZ = F.quad, F.tri, B.vquad, F.placeZ, F.wallBands, F.sunZ

  local function stretchZ(z) return sunZ(z) - LEAN * (B.base + B.lift) end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2195
  local sFrom, sTo, sAdd = nil, nil, 0
  if P then
    local f, t, a = E3ds.stretch(P)
    if f then sFrom, sTo, sAdd = f, t, a end
  end
  local function unplaceZ(placed)
    local w = placed - (B.base - LEAN * (B.base + B.lift))
    if not sFrom or sAdd <= 0 or w <= sFrom then return w end
    if w >= sTo + sAdd then return w - sAdd end
    return sFrom + (w - sFrom) * (sTo - sFrom) / (sTo - sFrom + sAdd)
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2209
  local function sameOpening(x, y, top)
    if not inMap(x, y) then return false end
    local up, t = E3ds.upright(P, x, y)
    return up and abs(t - top) < 0.001
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2254
  local function stitchCheek(e, west, top, tiled, f0, g0, f1, g1, o0, p0, o1, p1)
    local shade = west and SHADE_WEST or SHADE_EAST
    local ue = west and o0 + (o1 - o0) / 32 or o1 - (o1 - o0) / 32
    local yt = ceil(top - 0.01)
    for k = 1, N do
      local a, c = e[k], e[k + 1]
      if abs(a.z - a.zu) >= 1e-5 or abs(c.z - c.zu) >= 1e-5 then
        local va, vb = p0 + (p1 - p0) * (k - 1) / N, p0 + (p1 - p0) * k / N
        local p = { { a.x, a.h, a.z, ue, va, shade }, { c.x, c.h, c.z, ue, vb, shade },
          { c.x, c.h, c.zu, ue, vb, shade }, { a.x, a.h, a.zu, ue, va, shade } }
        faceCheek(p, west and -1 or 1)
        if tiled then
          wallBands(p, yt, g0, g1, west and 1 or -1, f0, f1, 1)
        else
          for i = 1, 4 do p[i][6] = SHADE_TOP end
          vquad(p[1], p[2], p[3], p[4])
        end
      end
    end
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2291
  local function stitchStrip(e, constant, u0, v0, u1, v1)
    for k = 1, N do
      local a, c = e[k], e[k + 1]
      local da, dc = abs(a.z - a.zu), abs(c.z - c.zu)
      local dmax = max(da, dc)
      if dmax >= 1e-5 then
        local sa, sc = a.zu < a.z and -1 or 1, c.zu < c.z and -1 or 1
        local ua, uc = u0 + (u1 - u0) * (k - 1) / N, u0 + (u1 - u0) * k / N
        local piece = 0
        while piece < dmax - 1e-5 do
          local d0, d1 = piece, min(dmax, piece + 1)
          local zs, vs = {}, {}
          for s = 1, 2 do
            local q, dq, sg = s == 1 and a or c, s == 1 and da or dc, s == 1 and sa or sc
            for t = 1, 2 do
              local d = min(t == 1 and d0 or d1, dq)
              zs[s * 2 + t] = q.z + sg * d
              if constant then
                vs[s * 2 + t] = v0
              elseif piece % 2 == 1 then
                vs[s * 2 + t] = v1 - (v1 - v0) * (d - d0)
              else
                vs[s * 2 + t] = v0 + (v1 - v0) * (d - d0)
              end
            end
          end
          quad(a.x, a.h, zs[3], ua, vs[3], SHADE_TOP, c.x, c.h, zs[5], uc, vs[5], SHADE_TOP,
               c.x, c.h, zs[6], uc, vs[6], SHADE_TOP, a.x, a.h, zs[4], ua, vs[4], SHADE_TOP)
          piece = piece + 1
        end
      end
    end
  end

  local edgeMemo = {}
  local function edgeRows(mid)
    local hit = edgeMemo[mid]
    if hit then return hit end
    hit = 0
    local snap, art = B.snap, B.snap and B.snap.art
    local slot = snap and snap.midToSlot and snap.midToSlot[mid]
    if art and art.idx and art.bgr and slot then
      local idx, over = art.idx, art.over
      local n = idx:byte(7) + idx:byte(8) * 256
      local function px(xx, yy)
        local at = 13 + n * 2 + slot * 256 + yy * 16 + xx
        local c = over and over:byte(at) or 0
        if not c or c == 0 then c = idx:byte(at) end
        local pal = c and art.bgr[floor(c / 16)]
        return pal and pal[c % 16] or 0
      end
      local function blue(v)
        local r, g, b = v % 32, floor(v / 32) % 32, floor(v / 1024) % 32
        return b > r + 4 and b > g
      end
      if slot < n then
        local shore = 0
        for xx = 0, 15 do if blue(px(xx, 0)) then shore = shore + 1 end end
        for yy = 0, shore * 2 > 16 and 7 or -1 do
          local wet = false
          for xx = 0, 15 do wet = wet or blue(px(xx, yy)) end
          if not wet then break end
          hit = yy + 1
        end
      end
    end
    edgeMemo[mid] = hit
    return hit
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2333
  function X.uprightStitches(x, y, g, s, top, foot)
    if LEAN <= 0 then return end
    local lift, shift, upright = B.lift, B.shift, B.upright
    B.upright, B.lift, B.shift = false, 0, 0
    local edge = {}
    for d = 1, 4 do
      local row = {}
      for k = 0, N do
        local i = d == 1 and 0 or d == 2 and N or k
        local j = d == 3 and N or d == 4 and 0 or k
        local h = g[j * R + i + 1] / 16
        local z = y + j / N + s[j * R + i + 1] / 16
        row[k + 1] = { x = x + i / N, h = h, z = z,
          zu = abs(h - foot) > 1e-4 and unplaceZ(stretchZ(z) - LEAN * (foot - h)) or z }
      end
      edge[d] = row
    end
    local tiled, f0, g0, f1, g1 = false
    for side = 1, 2 do
      local nx = side == 1 and x - 1 or x + 1
      if not tiled and inMap(nx, y) then
        local c = cutAt(nx, y)
        if c and c.wall >= 0 and c.wall ~= E3ds.NO_FACE then
          f0, g0, f1, g1 = metatileUV(c.wall)
          tiled = f0 ~= nil
        end
      end
    end
    if not tiled then
      local wall = P.faceTile
      if wall >= 0 and wall ~= E3ds.NO_FACE then
        f0, g0, f1, g1 = metatileUV(wall)
        tiled = f0 ~= nil
      end
    end
    local o0, p0, o1, p1 = tileUV(x, y)
    local own = o0 ~= nil
    if not own then o0, p0, o1, p1 = 0, 0, 1, 1 end
    if tiled or own then
      if not sameOpening(x - 1, y, top) then
        stitchCheek(edge[1], true, top, tiled, f0, g0, f1, g1, o0, p0, o1, p1)
      end
      if not sameOpening(x + 1, y, top) then
        stitchCheek(edge[2], false, top, tiled, f0, g0, f1, g1, o0, p0, o1, p1)
      end
    end
    if own and not sameOpening(x, y + 1, top) then
      stitchStrip(edge[3], true, o0, p1 - (p1 - p0) / 32, o1, p1)
    end
    if not sameOpening(x, y - 1, top) then
      local north = inMap(x, y - 1)
      local ng = north and cell(x, y - 1) or nil
      local level = north
      if ng then
        local want = floor(top * 16 + 0.5)
        for k = 1, R * R do level = level and ng[k] == want end
      end
      level = level and (ng ~= nil or abs(top) < 1e-4)
      local u0, v0, u1, v1
      if level then u0, v0, u1, v1 = tileUV(x, y - 1) end
      local c = cutAt(x, y)
      if u0 then
        stitchStrip(edge[4], false, u0, v1, u1, v0)
      elseif c and c.ground >= 0 and metatileUV(c.ground) then
        u0, v0, u1, v1 = metatileUV(c.ground)
        v0 = v0 + (v1 - v0) * edgeRows(c.ground) / 16
        stitchStrip(edge[4], false, u0, v1, u1, v0)
      elseif tiled then
        stitchStrip(edge[4], false, f0, g1, f1, g0)
      elseif own then
        stitchStrip(edge[4], true, o0, p0, o1, p1)
      end
    end
    B.upright, B.lift, B.shift = upright, lift, shift
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2438
  local function ledgeRole(x, y)
    return inMap(x, y) and E3ds.role(P, x, y) == ROLE_LEDGE
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2444
  local function ledgeCell(x, y)
    if ledgeRole(x, y) then return true end
    return (ledgeRole(x - 1, y) or ledgeRole(x + 1, y)) and (ledgeRole(x, y - 1) or ledgeRole(x, y + 1))
  end
  X.ledgeCell = ledgeCell

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2453
  local function ledgeStraight(g)
    for k = R, R * R - 1 do
      if g[k + 1] ~= g[k % R + 1] then return false end
    end
    return true
  end

  local function lattice(x, y)
    return inMap(x, y) and cell(x, y) or nil
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2485
  local function ledgeTurn(x, y, g, d)
    local ny = y + (d == 0 and -1 or 1)
    local o = lattice(x, ny)
    return o ~= nil and ledgeCell(x, ny) and not (ledgeStraight(g) and ledgeStraight(o))
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2495
  local function ledgeEdges(x, y, g, own)
    local edge = { {}, {} }
    for d = 0, 1 do
      local row = d == 0 and 0 or N * R
      local turn = d ~= own and ledgeTurn(x, y, g, d)
      local top = g[row + 1]
      for i = 1, N do if g[row + i + 1] > top then top = g[row + i + 1] end end
      for i = 0, N do edge[d + 1][i + 1] = (turn and top or g[row + i + 1]) / 16 end
    end
    return edge
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2536
  local function ledgeRowOwn(x, y, g, d)
    local row, oy = d == 0 and 0 or N * R, y + (d == 0 and -1 or 1)
    if g[row + 1] == g[row + N + 1] or not ledgeTurn(x, y, g, d) then return false end
    if ledgeRole(x, y) and ledgeRole(x, oy) then return false end
    local meets = false
    for k = 0, 1 do
      local cy = k == 0 and y or oy
      local cd = k == 0 and d or 1 - d
      local rc = cd == 0 and 0 or N * R
      local c = k == 0 and g or lattice(x, cy)
      if not c then return false end
      local old = ledgeEdges(x, cy, c, -1)
      local own = ledgeEdges(x, cy, c, cd)
      for w = 0, 1 do
        local qx, i = x + (w == 0 and -1 or 1), w == 0 and 0 or N
        local qi = N - i
        local q = lattice(qx, cy)
        local ledge = q ~= nil and ledgeCell(qx, cy)
        local same = q ~= nil
        local j = 0
        while same and j <= N do
          same = c[j * R + i + 1] == q[j * R + qi + 1]
          j = j + 1
        end
        local side = (ledge and same) and ledgeEdges(qx, cy, q, -1) or nil
        local wasOn, nowOn, wasOut, nowOut = true, true, 0, 0
        for jj = 0, N do
          local t, h = jj / N, c[jj * R + i + 1] / 16
          local was = old[1][i + 1] + (old[2][i + 1] - old[1][i + 1]) * t
          local now = own[1][i + 1] + (own[2][i + 1] - own[1][i + 1]) * t
          local rq = side and side[1][qi + 1] + (side[2][qi + 1] - side[1][qi + 1]) * t or h
          if abs(was - rq) > 1e-4 then wasOn = false end
          if abs(now - rq) > 1e-4 then nowOn = false end
          wasOut = wasOut + abs(was - rq)
          nowOut = nowOut + abs(now - rq)
        end
        if nowOut > wasOut + 1e-4 then return false end
        if side and not wasOn and nowOn
           and c[(cd == 0 and 0 or N) * R + i + 1] < c[(cd == 0 and N or 0) * R + i + 1] then
          local jr, ir = cd == 0 and 1 or N - 1, i == 0 and 1 or N - 1
          local top = c[rc + 1]
          for a = 1, N do if c[rc + a + 1] > top then top = c[rc + a + 1] end end
          if c[jr * R + ir + 1] < top then meets = true end
        end
      end
    end
    return meets
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2603
  local function ledgeRefRaw(x, y, g)
    local edge = ledgeEdges(x, y, g, -1)
    for d = 0, 1 do
      if ledgeRowOwn(x, y, g, d) then edge[d + 1] = ledgeEdges(x, y, g, d)[d + 1] end
    end
    local ref, any = {}, false
    for j = 0, N do
      for i = 0, N do
        local v = edge[1][i + 1] + (edge[2][i + 1] - edge[1][i + 1]) * j / N
        ref[j * R + i + 1] = v
        if abs(v - g[j * R + i + 1] / 16) > 1e-4 then any = true end
      end
    end
    return ref, any
  end

  function X.ledgeRef(x, y, g)
    if LEAN <= 0 or not P or not P.roleAt or not ledgeCell(x, y) then return nil end
    local ref, any = ledgeRefRaw(x, y, g)
    return any and ref or nil
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2632
  function X.ledgeStitches(x, y, g, s, ref)
    if LEAN <= 0 then return end
    local o0, p0, o1, p1 = tileUV(x, y)
    if not o0 then return end
    local saved, lift, shift = B.leanRef, B.lift, B.shift
    B.leanRef, B.lift, B.shift = nil, 0, 0
    for d = 0, 1 do
      local nx, edge, other = x + (d == 0 and -1 or 1), d == 0 and 0 or N, d == 0 and N or 0
      local ng = lattice(nx, y)
      local ue = d == 0 and o0 + (o1 - o0) / 32 or o1 - (o1 - o0) / 32
      local same = ng ~= nil and ledgeCell(nx, y)
      local j = 0
      while same and j <= N do
        same = ng[j * R + other + 1] == g[j * R + edge + 1]
        j = j + 1
      end
      local nref = same and ledgeRefRaw(nx, y, ng) or nil
      for jj = 0, N - 1 do
        local at, bt = jj * R + edge + 1, (jj + 1) * R + edge + 1
        local ha, hb = g[at] / 16, g[bt] / 16
        local za, zb = y + jj / N + s[at] / 16, y + (jj + 1) / N + s[bt] / 16
        local ea = same and LEAN * (ha - nref[jj * R + other + 1]) or 0
        local eb = same and LEAN * (hb - nref[(jj + 1) * R + other + 1]) or 0
        local da, db = LEAN * (ha - ref[at]) - ea, LEAN * (hb - ref[bt]) - eb
        if not ((abs(da) < 1e-6 and abs(db) < 1e-6) or g[at] == g[bt]) then
          local xe = d == 0 and x or x + 1
          local va, vb = p0 + (p1 - p0) * jj / N, p0 + (p1 - p0) * (jj + 1) / N
          local p = { { xe, ha, za + ea, ue, va, SHADE_TOP }, { xe, hb, zb + eb, ue, vb, SHADE_TOP },
            { xe, hb, zb + eb + db, ue, vb, SHADE_TOP }, { xe, ha, za + ea + da, ue, va, SHADE_TOP } }
          faceCheek(p, d == 0 and -1 or 1)
          vquad(p[1], p[2], p[3], p[4])
        end
      end
    end
    B.leanRef, B.lift, B.shift = saved, lift, shift
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2738
  local function stepCell(x, y)
    if LEAN <= 0 or not inMap(x, y) or not cell(x, y) then return nil end
    local risers = E3ds.steps(P, x, y)
    if not risers or not tileUV(x, y) then return nil end
    local signs, models, trees = B.signs, B.models, B.trees
    if signs and (signs.isCell(x, y) or signs.headGround(x, y)) then return nil end
    if models and models.cellAt(x, y) then return nil end
    local c = cutAt(x, y)
    if c and (c.variant ~= E3ds.NO_VARIANT or bit(c.sides, 12)) then return nil end
    if trees and trees.laysGround and trees.laysGround(x, y) then return nil end
    return risers
  end
  X.stepCell = stepCell

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2777
  local function sideTri(xe, ue, v0, v1, facing, a, c, d)
    local p = { { xe, a.h, a.z, ue, v0 + (v1 - v0) * a.v, SHADE_TOP },
      { xe, c.h, c.z, ue, v0 + (v1 - v0) * c.v, SHADE_TOP },
      { xe, d.h, d.z, ue, v0 + (v1 - v0) * d.v, SHADE_TOP } }
    local uy, uz = p[2][2] - p[1][2], p[2][3] - p[1][3]
    local vy, vz = p[3][2] - p[1][2], p[3][3] - p[1][3]
    local nx = uy * vz - uz * vy
    if abs(nx) < 1e-9 then return end
    if nx * facing < 0 then p[2], p[3] = p[3], p[2] end
    tri(p[1][1], p[1][2], p[1][3], p[1][4], p[1][5], p[1][6], p[2][1], p[2][2], p[2][3], p[2][4], p[2][5], p[2][6],
        p[3][1], p[3][2], p[3][3], p[3][4], p[3][5], p[3][6])
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2800
  local function stepSide(xe, ue, v0, v1, facing, q)
    local n = #q
    local idx, area = {}, 0
    for i = 1, n do
      local a, c = q[i], q[i % n + 1]
      idx[i] = i
      area = area + a.p * c.h - c.p * a.h
    end
    if abs(area) < 1e-9 then return end
    if area < 0 then
      for i = 1, floor(n / 2) do idx[i], idx[n + 1 - i] = idx[n + 1 - i], idx[i] end
    end
    local function at(i) return q[idx[(i - 1) % n + 1]] end
    while n > 3 do
      local ear
      for i = 1, n do
        if ear then break end
        local a, c, d = at(i - 1), at(i), at(i + 1)
        local clear = (c.p - a.p) * (d.h - c.h) - (c.h - a.h) * (d.p - c.p) > 1e-9
        for k = 1, n do
          if not clear then break end
          local o = q[idx[k]]
          if o ~= a and o ~= c and o ~= d then
            local s0 = (c.p - a.p) * (o.h - a.h) - (c.h - a.h) * (o.p - a.p)
            local s1 = (d.p - c.p) * (o.h - c.h) - (d.h - c.h) * (o.p - c.p)
            local s2 = (a.p - d.p) * (o.h - d.h) - (a.h - d.h) * (o.p - d.p)
            clear = not (s0 > 1e-9 and s1 > 1e-9 and s2 > 1e-9)
          end
        end
        if clear then ear = i end
      end
      if not ear then
        ear = 1
        for i = 1, n do
          local a, c, d = at(i - 1), at(i), at(i + 1)
          if abs((c.p - a.p) * (d.h - c.h) - (c.h - a.h) * (d.p - c.p)) <= 1e-9 then
            ear = i
            break
          end
        end
      else
        sideTri(xe, ue, v0, v1, facing, at(ear - 1), at(ear), at(ear + 1))
      end
      table.remove(idx, ear)
      n = n - 1
    end
    if n == 3 then sideTri(xe, ue, v0, v1, facing, q[idx[1]], q[idx[2]], q[idx[3]]) end
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2876
  function X.steps(x, y, g, s, risers)
    if not stepCell(x, y) then return false end
    risers = risers % 65536
    local nR = 0
    for r = 0, 15 do if bit(risers, r) then nR = nR + 1 end end
    local nT = 16 - nR
    if LEAN <= 0 or nR == 0 or nT == 0 or B.lift ~= 0 or B.shift ~= 0 or B.leanRef ~= nil then return false end
    for j = 0, N do
      for i = 0, N do
        if s[j * R + i + 1] ~= s[j * R + 1] or g[j * R + i + 1] ~= g[j * R + 1]
           or N * s[j * R + 1] ~= s[1] * (N - j) + s[N * R + 1] * j then
          return false
        end
      end
    end
    local u0, v0, u1, v1 = tileUV(x, y)
    if not u0 then return false end
    local hN, hS = g[1] / 16, g[N * R + 1] / 16
    local zN, zS = y + s[1] / 16, y + 1 + s[N * R + 1] / 16
    local pN, pS = placeZ(hN, zN), placeZ(hS, zS)
    local fall, depth = hN - hS, pS - pN
    if fall <= 1e-4 or depth <= 1e-4 then return false end
    local pt, isRiser = { { p = pN, h = hN, z = zN, v = 0 } }, {}
    local tc, rc, r = 0, 0, 0
    while r < 16 do
      local ri = bit(risers, r)
      local e = r
      while e < 16 and bit(risers, e) == ri do e = e + 1 end
      if ri then rc = rc + e - r else tc = tc + e - r end
      isRiser[#isRiser + 1] = ri
      if #pt >= 20 then return false end
      local h = rc == nR and hS or hN - fall * rc / nR
      local p = tc == nT and pS or pN + depth * tc / nT
      pt[#pt + 1] = { p = p, h = h, z = unplaceZ(p + LEAN * h), v = e / 16 }
      r = e
    end
    pt[#pt].z = zS
    local runs = #isRiser
    for k = 1, runs do
      local a, c = pt[k], pt[k + 1]
      local va, vc = v0 + (v1 - v0) * a.v, v0 + (v1 - v0) * c.v
      if not isRiser[k] then
        quad(x, a.h, a.z, u0, va, SHADE_TOP, x + 1, a.h, a.z, u1, va, SHADE_TOP,
             x + 1, c.h, c.z, u1, vc, SHADE_TOP, x, c.h, c.z, u0, vc, SHADE_TOP)
      else
        local lastRun = k == runs
        local zr = lastRun and c.z or a.z
        local upright, uprightAt = B.upright, B.uprightAt
        B.upright, B.uprightAt = true, lastRun and c.h or a.h
        quad(x, c.h, zr, u0, vc, SHADE_SOUTH, x + 1, c.h, zr, u1, vc, SHADE_SOUTH,
             x + 1, a.h, zr, u1, va, SHADE_SOUTH, x, a.h, zr, u0, va, SHADE_SOUTH)
        B.upright, B.uprightAt = upright, uprightAt
      end
    end
    for d = 0, 1 do
      local nx, edge, other = x + (d == 0 and -1 or 1), d == 0 and 0 or N, d == 0 and N or 0
      local ng = lattice(nx, y)
      local xe = d == 0 and x or x + 1
      local ue = d == 0 and u0 + (u1 - u0) / 32 or u1 - (u1 - u0) / 32
      local alike = ng ~= nil and stepCell(nx, y) == risers
      local j = 0
      while alike and j <= N do
        alike = ng[j * R + other + 1] == g[j * R + edge + 1]
        j = j + 1
      end
      if not alike then
        local ext = {}
        for k = 1, #pt do
          if #ext + 2 > 48 then break end
          local src = pt[k]
          local q = { p = src.p, h = src.h, z = src.z, v = src.v }
          q.side = depth * (q.h - hN) + fall * (q.p - pN)
          if abs(q.side) < 1e-6 then q.side = 0 end
          local last = ext[#ext]
          if k > 1 and ((last.side > 0 and q.side < 0) or (last.side < 0 and q.side > 0)) then
            local t = last.side / (last.side - q.side)
            local m = { p = last.p + (q.p - last.p) * t, h = last.h + (q.h - last.h) * t,
              v = last.v + (q.v - last.v) * t, side = 0 }
            m.z = unplaceZ(m.p + LEAN * m.h)
            ext[#ext + 1] = m
          end
          ext[#ext + 1] = q
        end
        local from = 1
        for k = 2, #ext do
          if ext[k].side == 0 then
            local outside = 0
            for m = from, k do outside = outside + ext[m].side end
            if k - from >= 2 and outside ~= 0 then
              local poly = {}
              for m = from, k do poly[#poly + 1] = ext[m] end
              stepSide(xe, ue, v0, v1, (d == 0 and -1 or 1) * (outside > 0 and 1 or -1), poly)
            end
            from = k
          end
        end
      end
    end
    return true
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1253
  local snap, W, H = B.snap, B.snap.W, B.snap.H
  local others = nil
  local function neighbours()
    if others then return others end
    others = {}
    for _, n in ipairs(snap.seams or {}) do
      local Pn = E3ds.parse(n.blob)
      if Pn then
        local step = E3ds.seamStep(P, 0, 0, W, H, Pn, n.ox, n.oy, n.W, n.H)
        others[#others + 1] = { P = Pn, ox = n.ox, oy = n.oy, W = n.W, H = n.H,
          rebase = Pn.base - (P and P.base or 0) + step }
      end
    end
    return others
  end
  local function otherAt(gx, gy)
    for _, o in ipairs(neighbours()) do
      if gx >= o.ox and gy >= o.oy and gx < o.ox + o.W and gy < o.oy + o.H then return o end
    end
    return nil
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1213
  local function seamEdge(PP, x, y, d, wantStands)
    local grid = E3ds.cell(PP, x, y)
    local c = grid and E3ds.cut(PP, x, y) or nil
    local onFoot = c ~= nil and d ~= 0 and c.wall >= 0
    local stands = 0xFF
    if wantStands and d == 0 and c and c.variant ~= E3ds.NO_VARIANT and PP.variants[c.variant] then
      local clear = E3ds.cutClear(PP.variants[c.variant].rows)
      for k = 0, N - 1 do
        for px = k * 4, k * 4 + 3 do
          if clear[0][px] and bit(stands, k) then stands = stands - 2 ^ k end
        end
      end
    end
    local h, z = {}, {}
    for k = 0, N do
      local i = d == 0 and k or d == 1 and N * R + k or k * R + (d == 2 and 0 or N)
      h[k + 1] = onFoot and c.foot * 16 or grid and grid[i + 1] or 0
      z[k + 1] = (onFoot and c.foot * 16 or grid and grid[i + 1] or 0) / 16
    end
    return h, z, stands
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1190
  local treeTable = V.gen3("Trees").table(snap)
  local function treeBeltAt(x, y)
    if not treeTable or not snap.ringMask[(y + snap.R) * snap.w + x + snap.R] then return false end
    local m = B.midAt(x, y)
    return m ~= nil and m >= 0 and treeTable.part(m) >= 0
  end

  local SHADE_NORTH = 0.50
  local KDIR = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }
  function X.seamSkirt(x, y)
    if snap.indoor then return end
    local u0, v0, u1, v1
    local function uv()
      if not u0 then u0, v0, u1, v1 = tileUV(x, y) end
      return u0 ~= nil
    end
    local southGap = 0
    local lift, shift = B.lift, B.shift
    B.lift, B.shift = 0, 0
    for d = 0, 3 do
      local nx, ny = x + KDIR[d + 1][1], y + KDIR[d + 1][2]
      local other = not inMap(nx, ny) and otherAt(nx, ny) or nil
      if not inMap(nx, ny) and not other and d ~= 1 and P
         and snap.ringMask[(ny + snap.R) * snap.w + nx + snap.R] then
        -- 3ds_port/src/voxel/voxel_mesh_builder.c:1276
        local grid = cell(x, y)
        local belt, lowest = 0, 0
        local footH, footZ, along = {}, {}, {}
        for k = 0, N do
          local i = d == 0 and k or k * R + (d == 2 and 0 or N)
          along[k + 1] = k / N
          footH[k + 1] = (grid and grid[i + 1] or 0) / 16
          footZ[k + 1] = y + (d == 0 and 0 or along[k + 1]) + (grid and grid[i + 1] or 0) / 16
          if footH[k + 1] < lowest then lowest = footH[k + 1] end
        end
        local keep = B.sink
        if snap.rse ~= true and B.isWater(x, y) then B.sink = B.sinks.ring end
        if lowest < belt - 0.05 and uv() then
          for k = 1, N do
            local hA, hB = belt - footH[k], belt - footH[k + 1]
            local fA, fB = min(hA, 1), min(hB, 1)
            if hA > 0.05 or hB > 0.05 then
              if d == 0 then
                local xa, xb = x + along[k], x + along[k + 1]
                local ua, ub = u0 + (u1 - u0) * along[k], u0 + (u1 - u0) * along[k + 1]
                quad(xa, footH[k], footZ[k], ua, v0 + (v1 - v0) * fA, SHADE_SOUTH,
                     xb, footH[k + 1], footZ[k + 1], ub, v0 + (v1 - v0) * fB, SHADE_SOUTH,
                     xb, belt, y, ub, v0, SHADE_SOUTH, xa, belt, y, ua, v0, SHADE_SOUTH)
              else
                local za, zb = y + along[k], y + along[k + 1]
                local va, vb = v0 + (v1 - v0) * along[k], v0 + (v1 - v0) * along[k + 1]
                if d == 2 then
                  quad(x, belt, zb, u0, vb, SHADE_EAST, x, belt, za, u0, va, SHADE_EAST,
                       x, footH[k], footZ[k], u0 + (u1 - u0) * fA, va, SHADE_EAST,
                       x, footH[k + 1], footZ[k + 1], u0 + (u1 - u0) * fB, vb, SHADE_EAST)
                else
                  quad(x + 1, belt, za, u1, va, SHADE_WEST, x + 1, belt, zb, u1, vb, SHADE_WEST,
                       x + 1, footH[k + 1], footZ[k + 1], u1 - (u1 - u0) * fB, vb, SHADE_WEST,
                       x + 1, footH[k], footZ[k], u1 - (u1 - u0) * fA, va, SHADE_WEST)
                end
              end
            end
          end
        end
        B.sink = keep
      elseif not inMap(nx, ny) and not other and d == 1 and P and treeBeltAt(nx, ny) then
        -- 3ds_port/src/voxel/voxel_mesh_builder.c:1354
        local oursH = cell(x, y)
        if oursH and uv() then
          local last, belt, beltZ = N * R, 0, y + 1
          for k = 0, N - 1 do
            local hA, hB = oursH[last + k + 1], oursH[last + k + 2]
            if not (belt - hA < 1 and belt - hB < 1) then
              local xa, xb = x + k / N, x + (k + 1) / N
              local ua, ub = u0 + (u1 - u0) * k / N, u0 + (u1 - u0) * (k + 1) / N
              quad(xa, hA / 16, y + 1 + hA / 16, ua, v1, SHADE_TOP, xb, hB / 16, y + 1 + hB / 16, ub, v1, SHADE_TOP,
                   xb, belt / 16, beltZ, ub, v0, SHADE_TOP, xa, belt / 16, beltZ, ua, v0, SHADE_TOP)
            end
          end
        end
      elseif other then
        local ourH, ourZ, stands = seamEdge(P, x, y, d, true)
        local theirH = seamEdge(other.P, nx - other.ox, ny - other.oy, d == 0 and 1 or d == 1 and 0 or d == 2 and 3 or 2)
        local any = false
        for k = 1, N + 1 do
          theirH[k] = theirH[k] + other.rebase
          any = any or ourH[k] - theirH[k] > 0.8
        end
        if d == 1 then
          -- 3ds_port/src/voxel/voxel_mesh_builder.c:1422
          local ours, theirs = cell(x, y), E3ds.cell(other.P, nx - other.ox, ny - other.oy)
          local hA, zA, hB, zB = {}, {}, {}, {}
          local gap, meets = 0, true
          for k = 0, N do
            hA[k + 1] = ours and ours[N * R + k + 1] or 0
            zA[k + 1] = y + 1 + (ours and ours[N * R + k + 1] or 0) / 16
            hB[k + 1] = (theirs and theirs[k + 1] or 0) + other.rebase
            zB[k + 1] = y + 1 + ((theirs and theirs[k + 1] or 0) + other.rebase) / 16
            if zB[k + 1] - zA[k + 1] > gap then gap = zB[k + 1] - zA[k + 1] end
            if abs(hB[k + 1] - hA[k + 1]) > 1 then meets = false end
          end
          if gap > 0.02 and meets and not sFrom and uv() then
            local rows = ceil(gap - 0.02)
            local vb = v0 + (v1 - v0) * min(gap / rows, 1)
            for sIdx = 0, rows - 1 do
              local f0, f1 = sIdx / rows, (sIdx + 1) / rows
              for k = 1, N do
                local xa, xb = x + (k - 1) / N, x + k / N
                local ua, ub = u0 + (u1 - u0) * (k - 1) / N, u0 + (u1 - u0) * k / N
                local function sh(i, f) return (hA[i] + (hB[i] - hA[i]) * f) / 16 end
                local function sz(i, f) return zA[i] + (zB[i] - zA[i]) * f end
                quad(xa, sh(k, f0), sz(k, f0), ua, v0, SHADE_TOP, xb, sh(k + 1, f0), sz(k + 1, f0), ub, v0, SHADE_TOP,
                     xb, sh(k + 1, f1), sz(k + 1, f1), ub, vb, SHADE_TOP, xa, sh(k, f1), sz(k, f1), ua, vb, SHADE_TOP)
              end
            end
            southGap = gap
          end
        end
        if any and uv() then
          for k = 1, N do
            local ta, tb = ourH[k] / 16, ourH[k + 1] / 16
            local la, lb = min(theirH[k], ourH[k]) / 16, min(theirH[k + 1], ourH[k + 1]) / 16
            local fa, fb = min(1, ta - la), min(1, tb - lb)
            local ka, kb = (k - 1) / N, k / N
            if not ((ta - la <= 0.05 and tb - lb <= 0.05) or not bit(stands, k - 1)) then
              if d == 0 then
                local za, zb = y + ourZ[k], y + ourZ[k + 1]
                local ua, ub = u0 + (u1 - u0) * ka, u0 + (u1 - u0) * kb
                quad(x + kb, tb, zb, ub, v0, SHADE_NORTH, x + ka, ta, za, ua, v0, SHADE_NORTH,
                     x + ka, la, za, ua, v0 + (v1 - v0) * fa, SHADE_NORTH, x + kb, lb, zb, ub, v0 + (v1 - v0) * fb, SHADE_NORTH)
              elseif d == 1 then
                local za, zb = y + 1 + ourZ[k] + southGap, y + 1 + ourZ[k + 1] + southGap
                local ua, ub = u0 + (u1 - u0) * ka, u0 + (u1 - u0) * kb
                quad(x + ka, ta, za, ua, v1, SHADE_SOUTH, x + kb, tb, zb, ub, v1, SHADE_SOUTH,
                     x + kb, lb, zb, ub, v1 - (v1 - v0) * fb, SHADE_SOUTH, x + ka, la, za, ua, v1 - (v1 - v0) * fa, SHADE_SOUTH)
              else
                local za, zb = y + ka + ourZ[k], y + kb + ourZ[k + 1]
                local va, vb = v0 + (v1 - v0) * ka, v0 + (v1 - v0) * kb
                if d == 2 then
                  quad(x, ta, za, u0, va, SHADE_WEST, x, tb, zb, u0, vb, SHADE_WEST,
                       x, lb, zb, u0 + (u1 - u0) * fb, vb, SHADE_WEST, x, la, za, u0 + (u1 - u0) * fa, va, SHADE_WEST)
                else
                  quad(x + 1, tb, zb, u1, vb, SHADE_EAST, x + 1, ta, za, u1, va, SHADE_EAST,
                       x + 1, la, za, u1 - (u1 - u0) * fa, va, SHADE_EAST, x + 1, lb, zb, u1 - (u1 - u0) * fb, vb, SHADE_EAST)
                end
              end
            end
          end
        end
      end
    end
    B.lift, B.shift = lift, shift
  end

  return X
end

return MesherExtra
