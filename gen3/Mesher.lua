local V = ...

if not V.gen3 then
  local loaded = {}
  V.gen3 = function(name)
    local hit = loaded[name]
    if hit ~= nil then return hit end
    local src = V.read("gen3/" .. name .. ".lua")
    if not src then error("gen3 worker: gen3/" .. name .. ".lua is missing", 0) end
    local chunk, err = load(src, "@gen3/" .. name .. ".lua")
    if not chunk then error(err, 0) end
    hit = chunk(V)
    loaded[name] = hit
    return hit
  end
end

local GeometryStream = V.require("GeometryStream")
local E3ds = V.gen3("E3ds")
local Trees = V.gen3("Trees")
local Buildings = V.gen3("Models")
local Derive = V.gen3("Derive")
local Lighting = V.gen3("Lighting")

local Mesher = {}

local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local huge = math.huge

-- 3ds_port/src/voxel/voxel_mesh_builder.c:31
local SHADE_TOP, SHADE_SOUTH, SHADE_NORTH, SHADE_WEST, SHADE_EAST = 1.00, 0.60, 0.50, 0.65, 0.55
Mesher.SHADE = { top = SHADE_TOP, south = SHADE_SOUTH, north = SHADE_NORTH, west = SHADE_WEST, east = SHADE_EAST }
local INSET = 0.02
local N = 4
local LEAN = E3ds.LEAN

local KSPANS = { { 4, 4 }, { 4, 2 }, { 2, 4 }, { 2, 2 }, { 4, 1 }, { 1, 4 }, { 2, 1 }, { 1, 2 }, { 1, 1 } }
local KCUTFILL = { { 0, 1 }, { -1, 1 }, { 1, 1 }, { -1, 0 }, { 1, 0 } }
-- 3ds_port/src/voxel/voxel_mesh_builder.c:383
Mesher.COUNTER = 0.70
Mesher.POND_MAX = 64

function Mesher.ponds(W, H, isWater, sea)
  local pond, seen = {}, {}
  for sy = 1, H - 2 do
    for sx = 1, W - 2 do
      if not seen[sy * W + sx] and isWater(sx, sy) then
        local body, stack, open = {}, { sy * W + sx }, false
        seen[sy * W + sx] = true
        while #stack > 0 do
          local c = table.remove(stack)
          body[#body + 1] = c
          local x, y = c % W, floor(c / W)
          if x == 0 or y == 0 or x == W - 1 or y == H - 1 or #body > Mesher.POND_MAX or (sea and sea[c]) then open = true end
          for d = 1, 4 do
            local nx, ny = x + (d == 1 and 1 or d == 2 and -1 or 0), y + (d == 3 and 1 or d == 4 and -1 or 0)
            local n = ny * W + nx
            if nx >= 0 and ny >= 0 and nx < W and ny < H and not seen[n] and isWater(nx, ny) then
              seen[n] = true
              stack[#stack + 1] = n
            end
          end
        end
        if not open then
          local own = {}
          for _, c in ipairs(body) do own[c] = true end
          for _, c in ipairs(body) do
            local x, y = c % W, floor(c / W)
            for dy = -2, 2 do
              for dx = -2, 2 do
                local nx, ny = x + dx, y + dy
                if nx >= 0 and ny >= 0 and nx < W and ny < H and not own[ny * W + nx] and isWater(nx, ny) then open = true end
              end
            end
          end
        end
        if not open then
          for _, c in ipairs(body) do pond[c] = true end
        end
      end
    end
  end
  return pond
end

function Mesher.seaFlood(W, H, seed, through)
  local level, q = {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local lv = seed(x, y)
      if lv then
        level[y * W + x] = lv
        q[#q + 1] = y * W + x
      end
    end
  end
  local h = 1
  while h <= #q do
    local c = q[h]
    h = h + 1
    local x, y = c % W, floor(c / W)
    for d = 1, 4 do
      local nx, ny = x + (d == 1 and 1 or d == 2 and -1 or 0), y + (d == 3 and 1 or d == 4 and -1 or 0)
      local n = ny * W + nx
      if nx >= 0 and ny >= 0 and nx < W and ny < H and level[n] == nil and through(nx, ny, level[c]) then
        level[n] = level[c]
        q[#q + 1] = n
      end
    end
  end
  return level
end

-- 3ds_port/src/voxel/voxel_atlas.c:75
Mesher.SOLID = { grey = { 14 * 8, 14 * 8, 15 * 8 }, black = { 8 * 8, 8 * 8, 9 * 8 } }
-- 3ds_port/src/voxel/voxel_mesh_builder.c:46
local SOLID_LIT, SOLID_FRONT, SOLID_BACK, SOLID_SIDE = 1.00, 0.94, 0.88, 0.91
local KLEVEL = {}
for i = 1, 25 do KLEVEL[i] = 0 end

function Mesher.build(snap, cmd, progress)
  if cmd and cmd.relief then return Derive.build(snap) end
  local derived = nil
  if not snap.e3ds and snap.derive then derived = Derive.build(snap) end
  local P = (snap.e3ds or derived) and E3ds.parse(snap.e3ds or derived) or nil
  local W, H, RR = snap.W, snap.H, snap.R
  local ww = snap.w
  local mids, ring, water = snap.mids, snap.ringMask, snap.water
  local midToSlot = snap.midToSlot
  local cols = snap.cols
  local texW, atlasH = snap.atlasW, snap.atlasH
  local base = P and P.base / 16 or 0

  local extras, extraOf = {}, {}
  if P then
    for k = 0, #P.variants do
      local v = P.variants[k]
      if v then
        extras[#extras + 1] = { kind = "cut", mid = v.mid, rows = v.rows }
        extraOf["cut" .. k] = #extras
      end
    end
  end
  if Trees.extras then Trees.extras(snap, extras, extraOf) end
  if Buildings.extras then Buildings.extras(snap, extras, extraOf) end
  if snap.furniture and next(snap.furniture) then
    for _, name in ipairs({ "grey", "black" }) do
      extras[#extras + 1] = { kind = "solid", rgb = Mesher.SOLID[name] }
      extraOf["solid" .. name] = #extras
    end
  end
  local texH = atlasH + math.ceil(#extras / cols) * 16
  if #extras == 0 then texH = atlasH end

  local sinks = {}
  for _, k in ipairs(GeometryStream.SLOTS) do sinks[k] = GeometryStream.newSink(true) end
  sinks.cards = Buildings.cardSink and Buildings.cardSink() or nil

  local stretchFrom, stretchTo, stretchAdd = nil, nil, 0
  if P then
    local f, t, a = E3ds.stretch(P)
    if f then stretchFrom, stretchTo, stretchAdd = f, t, a end
  end

  local B = { lift = 0, shift = 0, slope = false, upright = false, uprightAt = 0, leanRef = nil,
    sink = sinks.body, quads = 0 }
  Mesher.B = B

  local function sunZ(z)
    if not stretchFrom or z <= stretchFrom then return z + base end
    if z >= stretchTo then return z + stretchAdd + base end
    return stretchFrom + (z - stretchFrom) * (stretchTo - stretchFrom + stretchAdd) / (stretchTo - stretchFrom) + base
  end

  local function placeZ(y, z)
    local zz = sunZ(z + B.shift) - LEAN * (base + B.lift)
    if not B.slope then return zz end
    return zz - LEAN * (B.upright and (B.uprightAt - B.lift) or y)
  end

  local lift16 = 16
  local lit = Lighting.begin(B, snap, sinks)
  local litPush = lit and lit.push
  local function quad(x1, y1, z1, u1, v1, s1, x2, y2, z2, u2, v2, s2,
                      x3, y3, z3, u3, v3, s3, x4, y4, z4, u4, v4, s4)
    local lb = B.lift + base
    if litPush then
      local sh = B.shift
      litPush(B.sink, x1, y1 + lb, sunZ(z1 + sh), placeZ(y1, z1), u1, v1, s1,
              x2, y2 + lb, sunZ(z2 + sh), placeZ(y2, z2), u2, v2, s2,
              x3, y3 + lb, sunZ(z3 + sh), placeZ(y3, z3), u3, v3, s3,
              x4, y4 + lb, sunZ(z4 + sh), placeZ(y4, z4), u4, v4, s4)
      B.quads = B.quads + 1
      return
    end
    B.sink.pushRaw(x1 * 16, (y1 + lb) * lift16, placeZ(y1, z1) * 16,
                   x2 * 16, (y2 + lb) * lift16, placeZ(y2, z2) * 16,
                   x3 * 16, (y3 + lb) * lift16, placeZ(y3, z3) * 16,
                   x4 * 16, (y4 + lb) * lift16, placeZ(y4, z4) * 16,
                   u1, v1, u2, v2, u3, v3, u4, v4, s1, s2, s3, s4)
    B.quads = B.quads + 1
  end
  local function tri(x1, y1, z1, u1, v1, s1, x2, y2, z2, u2, v2, s2, x3, y3, z3, u3, v3, s3)
    quad(x1, y1, z1, u1, v1, s1, x2, y2, z2, u2, v2, s2, x3, y3, z3, u3, v3, s3, x3, y3, z3, u3, v3, s3)
  end
  local function vquad(a, b, c, d)
    quad(a[1], a[2], a[3], a[4], a[5], a[6], b[1], b[2], b[3], b[4], b[5], b[6],
         c[1], c[2], c[3], c[4], c[5], c[6], d[1], d[2], d[3], d[4], d[5], d[6])
  end
  local function vtri(a, b, c)
    tri(a[1], a[2], a[3], a[4], a[5], a[6], b[1], b[2], b[3], b[4], b[5], b[6], c[1], c[2], c[3], c[4], c[5], c[6])
  end
  B.quad, B.tri, B.vquad = quad, tri, vquad

  local function slotUV(slot)
    local sx, sy = (slot % cols) * 16, floor(slot / cols) * 16
    return (sx + INSET) / texW, (sy + INSET) / texH, (sx + 16 - INSET) / texW, (sy + 16 - INSET) / texH
  end
  local function metatileUV(mid)
    if mid == nil or mid < 0 then return nil end
    local slot = midToSlot[mid]
    if not slot then return nil end
    return slotUV(slot)
  end
  local function extraUV(i)
    local sx, sy = ((i - 1) % cols) * 16, atlasH + floor((i - 1) / cols) * 16
    return (sx + INSET) / texW, (sy + INSET) / texH, (sx + 16 - INSET) / texW, (sy + 16 - INSET) / texH
  end
  local function cutUV(variant)
    local i = extraOf["cut" .. variant]
    if not i then return nil end
    return extraUV(i)
  end
  B.metatileUV, B.extraUV = metatileUV, extraUV

  local function inMap(x, y) return x >= 0 and y >= 0 and x < W and y < H end
  local function idx(x, y) return (y + RR) * ww + (x + RR) end
  local function midAt(x, y)
    local i = idx(x, y)
    if x < -RR or y < -RR or x >= W + RR or y >= H + RR then return nil end
    return mids[i]
  end
  local function isWater(x, y)
    local m = midAt(x, y)
    return m ~= nil and water[m] == true
  end
  local pond = snap.outdoor and Mesher.ponds(W, H, isWater, snap.rse ~= true and Derive.fixes(snap.fixes, W, H).sea or nil) or {}
  local function sheetWater(x, y)
    return isWater(x, y) and not (inMap(x, y) and (pond[y * W + x] or E3ds.role(P, x, y) == Derive.ROLE.cliff))
  end
  local function lumpAt(x, y)
    local r = snap.signs and inMap(x, y) and snap.signs[y * 256 + x]
    return r and r.lump and r or nil
  end
  local function seaLump(x, y)
    local r = lumpAt(x, y)
    if not (r and r.ground and isWater(x, y) and metatileUV(r.ground)) then return nil end
    if snap.rse ~= true and P and E3ds.role(P, x, y) == Derive.ROLE.cliff then
      local g = E3ds.cell(P, x, y)
      if g and E3ds.isSlope(g) then return nil end
    end
    local count, best, n = {}, r.ground, 0
    for dy = -2, 2 do
      for dx = -2, 2 do
        local m = midAt(x + dx, y + dy)
        if m and m >= 0 and sheetWater(x + dx, y + dy) and not lumpAt(x + dx, y + dy) then
          count[m] = (count[m] or 0) + 1
          if count[m] > n or (count[m] == n and m < best) then best, n = m, count[m] end
        end
      end
    end
    return metatileUV(best) and best or r.ground
  end
  local function tileMid(x, y)
    local m = midAt(x, y)
    if m == nil or m < 0 then return nil end
    if Trees.groundMetatile then m = Trees.groundMetatile(snap, m) end
    return m
  end
  local function tileUV(x, y)
    local m = tileMid(x, y)
    local lower = m and extraOf["lower" .. m]
    if lower then return extraUV(lower) end
    return metatileUV(m)
  end
  local function cell(x, y)
    if not inMap(x, y) then return nil end
    return E3ds.cell(P, x, y)
  end
  local function seaLevel(x, y)
    for d = 1, 4 do
      for _, o in ipairs({ { 0, d }, { 0, -d }, { d, 0 }, { -d, 0 } }) do
        local nx, ny = x + o[1], y + o[2]
        if inMap(nx, ny) and sheetWater(nx, ny) and not (B.models and B.models.cellAt(nx, ny)) then
          local g = cell(nx, ny)
          if not g then return 0, nx, ny end
          local lo, hi = g[1], g[1]
          for k = 2, 25 do lo, hi = min(lo, g[k]), max(hi, g[k]) end
          if lo == hi then return lo / 16, nx, ny end
        end
      end
    end
    return nil
  end
  local flood
  local function floodLevel(x, y)
    if not flood then
      local own = B.models
      flood = Mesher.seaFlood(W, H, function(sx, sy)
        if not sheetWater(sx, sy) or (own and own.cellAt(sx, sy)) then return nil end
        local g = cell(sx, sy)
        if not g then return 0 end
        local lo, hi = g[1], g[1]
        for k = 2, 25 do lo, hi = min(lo, g[k]), max(hi, g[k]) end
        return lo == hi and lo / 16 or nil
      end, function(sx, sy)
        if not (own and own.cellAt(sx, sy)) then return false end
        if sheetWater(sx, sy) then return true end
        local gm = own.ground(sx, sy)
        return type(gm) == "number" and water[gm] == true
      end)
    end
    return flood[y * W + x]
  end
  local function shoreSheet(x, y, g)
    if snap.rse == true or not (inMap(x, y) and isWater(x, y)) or pond[y * W + x] then return false end
    if E3ds.role(P, x, y) ~= Derive.ROLE.cliff or E3ds.isSlope(g) then return false end
    local sea = seaLevel(x, y)
    return sea ~= nil and sea == (g and g[1] or 0) / 16
  end
  local function cutAt(x, y)
    if not inMap(x, y) then return nil end
    return E3ds.cut(P, x, y)
  end
  B.cell, B.cutAt, B.midAt, B.tileUV, B.inMap, B.isWater = cell, cutAt, midAt, tileUV, inMap, isWater
  B.P, B.snap, B.base, B.sinks = P, snap, base, sinks
  B.sunZ = sunZ

  local function sinkFor(x, y, kind)
    local r = not inMap(x, y)
    if kind == "water" then return r and sinks.ringWater or sinks.bodyWater end
    return r and sinks.ring or sinks.body
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:310
  local function top(wx, wz, h, u0, v0, u1, v1, shade)
    quad(wx, h, wz, u0, v0, shade, wx + 1, h, wz, u1, v0, shade,
         wx + 1, h, wz + 1, u1, v1, shade, wx, h, wz + 1, u0, v1, shade)
  end
  B.top = top

  local ladders = snap.ladder
  local function faceRows(g, fl)
    for r = 0, 20, 5 do
      if g[r + 3] ~= g[r + 2] or g[r + 4] ~= g[r + 2] or g[r + 1] > g[r + 2] or g[r + 5] > g[r + 2] then return nil end
    end
    if g[22] ~= fl then return nil end
    local j, rim = 0, g[2]
    for r = 1, 3 do
      if g[r * 5 + 2] >= rim then j, rim = r, g[r * 5 + 2] end
    end
    if rim - fl < 8 then return nil end
    for r = j + 1, 3 do
      if (g[r * 5 + 2] - fl) * (4 - j) ~= (rim - fl) * (4 - r) then return nil end
    end
    return j, rim
  end
  local function wallLadder(x, y)
    if not (ladders and inMap(x, y) and inMap(x, y - 1)) then return nil end
    local m = midAt(x, y)
    if not (m and ladders[m]) then return nil end
    local g = cell(x, y - 1)
    if not g then return nil end
    local here = cell(x, y)
    local fl = here and here[1] or 0
    if here then
      for i = 2, 25 do if here[i] ~= fl then return nil end end
    end
    local j, rim = faceRows(g, fl)
    if not j then return nil end
    local up = j == 0 and inMap(x, y - 2) and cell(x, y - 2)
    if up then
      local j2, rim2 = faceRows(up, rim)
      if not (j2 == 0 and rim2 - rim == rim - fl) then up = nil end
    end
    return g, j, up or nil
  end
  local function ladderPanel(x, y, g, j, up)
    local a0, b0, a1, b1 = metatileUV(midAt(x, y - 1))
    local c0, d0, c1, d1 = metatileUV(midAt(x, y))
    if not (a0 and c0) then return end
    local yb, yt = g[22] / 16, g[j * 5 + 2] / 16
    local zb, zt = y + yb + 1 / 64, y - 1 + j / N + yt + 1 / 64
    local ym, zm = (yb + yt) / 2, (zb + zt) / 2
    if up then
      ym, zm = yt, zt
      yt = up[2] / 16
      zt = y - 2 + yt + 1 / 64
    end
    local slope, lift, shift, ref, upright, sink = B.slope, B.lift, B.shift, B.leanRef, B.upright, B.sink
    B.slope, B.lift, B.shift, B.leanRef, B.upright, B.sink = true, 0, 0, nil, false, sinks.body
    quad(x, yt, zt, a0, b0, SHADE_TOP, x + 1, yt, zt, a1, b0, SHADE_TOP,
         x + 1, ym, zm, a1, b1, SHADE_TOP, x, ym, zm, a0, b1, SHADE_TOP)
    quad(x, ym, zm, c0, d0, SHADE_TOP, x + 1, ym, zm, c1, d0, SHADE_TOP,
         x + 1, yb, zb, c1, d1, SHADE_TOP, x, yb, zb, c0, d1, SHADE_TOP)
    B.slope, B.lift, B.shift, B.leanRef, B.upright, B.sink = slope, lift, shift, ref, upright, sink
  end
  local function levelAt(x, y)
    local g = cell(x, y)
    if not g then return 0 end
    for i = 2, 25 do if g[i] ~= g[1] then return nil end end
    return g[1]
  end
  local function ladderFloor(x, y)
    local fl = levelAt(x, y)
    for pass = 1, 2 do
      for _, o in ipairs({ { 0, 1 }, { -1, 0 }, { 1, 0 } }) do
        local nx, ny = x + o[1], y + o[2]
        local m = inMap(nx, ny) and midAt(nx, ny)
        if m and m >= 0 and not ladders[m] and metatileUV(m) and (pass == 2 or levelAt(nx, ny) == fl) then return m end
      end
    end
    return nil
  end
  local function rockBeside(x, y, g)
    for pass = 1, 2 do
      for d = 1, 4 do
        for s = -1, 1, 2 do
          local nx = x + s * d
          local ng = inMap(nx, y) and cell(nx, y)
          if ng and not wallLadder(nx, y + 1) then
            local same = pass == 2 and E3ds.isSlope(ng)
            if pass == 1 then
              same = true
              for i = 1, 25 do if ng[i] ~= g[i] then same = false end end
            end
            local m = same and tileMid(nx, y)
            if m and metatileUV(m) then return m end
          end
        end
      end
    end
    if P.faceTile >= 0 and P.faceTile ~= E3ds.NO_FACE and metatileUV(P.faceTile) then return P.faceTile end
    return nil
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:623
  local function onFloor(g, i, j, fl)
    return g[j * 5 + i + 1] <= fl and g[j * 5 + i + 2] <= fl and g[(j + 1) * 5 + i + 1] <= fl
       and g[(j + 1) * 5 + i + 2] <= fl
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:637
  local function cutRockPixels(rows, i, j)
    local rock = 0
    for py = 4 * j, 4 * j + 3 do
      local bits = E3ds.rowBits(rows, py)
      for px = 4 * i, 4 * i + 3 do
        if not E3ds.bit(bits, px) then rock = rock + 1 end
      end
    end
    return rock
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:717
  local function cutTri(p0, p1, p2, px, cut)
    local poly = { p0, p1, p2 }
    local pp = { px[1], px[2], px[3] }
    for k = 1, cut.count do
      if #poly == 0 then break end
      local np, npp = {}, {}
      local n = #poly
      for i = 1, n do
        local j = i % n + 1
        local di = cut.a[k] * pp[i][1] + cut.b[k] * pp[i][2] - cut.c[k]
        local dj = cut.a[k] * pp[j][1] + cut.b[k] * pp[j][2] - cut.c[k]
        if di <= 0 then
          np[#np + 1] = poly[i]
          npp[#npp + 1] = pp[i]
        end
        if (di < 0 and dj > 0) or (di > 0 and dj < 0) then
          local t = di / (di - dj)
          local p, q = poly[i], poly[j]
          np[#np + 1] = { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t, p[3] + (q[3] - p[3]) * t,
            p[4] + (q[4] - p[4]) * t, p[5] + (q[5] - p[5]) * t, p[6] + (q[6] - p[6]) * t }
          npp[#npp + 1] = { pp[i][1] + (pp[j][1] - pp[i][1]) * t, pp[i][2] + (pp[j][2] - pp[i][2]) * t }
        end
      end
      poly, pp = np, npp
    end
    local n = #poly
    local i = 2
    while i + 1 <= n do
      if i + 2 <= n then
        vquad(poly[1], poly[i], poly[i + 1], poly[i + 2])
      else
        vtri(poly[1], poly[i], poly[i + 1])
      end
      i = i + 2
    end
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:783
  local function cutQuad(p0, p1, p2, p3, px, cut)
    if cut.count == 0 then return vquad(p0, p1, p2, p3) end
    local inside, outside = true, false
    for k = 1, cut.count do
      local inn = 0
      for i = 1, 4 do
        if cut.a[k] * px[i][1] + cut.b[k] * px[i][2] <= cut.c[k] then inn = inn + 1 end
      end
      inside = inside and inn == 4
      outside = outside or inn == 0
    end
    if outside then return end
    if inside then return vquad(p0, p1, p2, p3) end
    cutTri(p0, p1, p2, { px[1], px[2], px[3] }, cut)
    cutTri(p0, p2, p3, { px[1], px[3], px[4] }, cut)
  end

  local NOCUT = { count = 0 }

  local function leanShift(g, at)
    local ref = B.leanRef
    if not ref then return 0 end
    return LEAN * (g[at] / 16 - ref[at])
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:944
  local function spanFlat(v, a0, c0, wa, wc)
    local k0 = c0 * 5 + a0 + 1
    local du, dv = v[k0 + wa] - v[k0], v[k0 + wc * 5] - v[k0]
    for c = 0, wc do
      for a = 0, wa do
        if wa * wc * v[k0 + c * 5 + a] ~= wa * wc * v[k0] + a * wc * du + c * wa * dv then return false end
      end
    end
    return true
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:998
  local function reliefSpan(x, y, g, s, u0, v0, u1, v1, i0, j0, wa, wc, flo, fl, rows, cut)
    local one = wa == 1 and wc == 1
    local raise = 0
    if one and flo and onFloor(g, i0, j0, fl) then
      local rock = rows and cutRockPixels(rows, i0, j0) or 0
      if rock == 0 or rock >= 12 then return end
      raise = 0.5 / 16
    end
    local p, px = {}, {}
    local DI, DJ = { 0, 1, 1, 0 }, { 0, 0, 1, 1 }
    local shore, sink = B.shore, B.sink
    for k = 1, 4 do
      local a, c = i0 + DI[k] * wa, j0 + DJ[k] * wc
      local at = c * 5 + a + 1
      p[k] = { x + a / N, g[at] / 16 + raise, y + c / N + s[at] / 16 + leanShift(g, at),
        u0 + (u1 - u0) * a / N, v0 + (v1 - v0) * c / N, SHADE_TOP }
      px[k] = { 16 * a / N, 16 * c / N }
      if shore and g[at] > shore then shore = nil end
    end
    if shore then B.sink = sinkFor(x, y, "water") end
    if one and g[j0 * 5 + i0 + 1] == g[(j0 + 1) * 5 + i0 + 2] and g[j0 * 5 + i0 + 2] ~= g[(j0 + 1) * 5 + i0 + 1] then
      cutQuad(p[2], p[3], p[4], p[1], { px[2], px[3], px[4], px[1] }, cut)
    else
      cutQuad(p[1], p[2], p[3], p[4], px, cut)
    end
    B.sink = sink
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1047
  local function reliefUV(x, y, g, s, u0, v0, u1, v1, flo, fl, rows)
    local cut = rows and E3ds.cutDiagonals(rows) or NOCUT
    if not E3ds.isSlope(g) and not E3ds.isSlope(s) then
      local h, d = g[1] / 16, s[1] / 16
      cutQuad({ x, h, y + d, u0, v0, SHADE_TOP }, { x + 1, h, y + d, u1, v0, SHADE_TOP },
        { x + 1, h, y + 1 + d, u1, v1, SHADE_TOP }, { x, h, y + 1 + d, u0, v1, SHADE_TOP },
        { { 0, 0 }, { 16, 0 }, { 16, 16 }, { 0, 16 } }, cut)
      return
    end
    local drawn = {}
    for t = 1, #KSPANS do
      local wa, wc = KSPANS[t][1], KSPANS[t][2]
      local one = wa == 1 and wc == 1
      if one or cut.count == 0 then
        for j0 = 0, N - 1, wc do
          for i0 = 0, N - 1, wa do
            local taken = false
            for j = j0, j0 + wc - 1 do
              for i = i0, i0 + wa - 1 do
                if drawn[j * N + i] then taken = true end
              end
            end
            if not taken then
              local merge = one
              if not one and spanFlat(g, i0, j0, wa, wc) and spanFlat(s, i0, j0, wa, wc) then
                merge = true
                for j = j0, j0 + wc - 1 do
                  for i = i0, i0 + wa - 1 do
                    if merge then merge = not flo or not onFloor(g, i, j, fl) end
                  end
                end
              end
              if merge then
                for j = j0, j0 + wc - 1 do
                  for i = i0, i0 + wa - 1 do drawn[j * N + i] = true end
                end
                reliefSpan(x, y, g, s, u0, v0, u1, v1, i0, j0, wa, wc, flo, fl, rows, cut)
              end
            end
          end
        end
      end
    end
  end
  B.reliefUV = reliefUV

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:900
  local function relief(x, y, g, s, artY, metatile, flo, fl, rows)
    local u0, v0, u1, v1
    if metatile then
      if type(metatile) == "table" then
        u0, v0, u1, v1 = metatile[1], metatile[2], metatile[3], metatile[4]
      else
        u0, v0, u1, v1 = metatileUV(metatile)
      end
    else
      u0, v0, u1, v1 = tileUV(x, artY)
    end
    if not u0 then return end
    reliefUV(x, y, g, s, u0, v0, u1, v1, flo, fl, rows)
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:660
  local function cutGround(x, y, u0, v0, u1, v1, rows, gnd, g, fl)
    local lo, hi = fl, -huge
    if g then
      for k = 1, 25 do
        if g[k] < lo then lo = g[k] end
        if g[k] > hi then hi = g[k] end
      end
    end
    local mountain = g ~= nil and hi - lo >= 16
    for j = 0, N - 1 do
      for i = 0, N - 1 do
        local xa, xb = x + i / N, x + (i + 1) / N
        local za, zb = y + j / N, y + (j + 1) / N
        local ua, ub, va, vb
        local rock = rows and cutRockPixels(rows, i, j) or 0
        if rows and gnd and rock > 0 and (rock < 12 or (mountain and not onFloor(g, i, j, fl))) then
          ua, ub = gnd[1] + (gnd[3] - gnd[1]) * i / N, gnd[1] + (gnd[3] - gnd[1]) * (i + 1) / N
          va, vb = gnd[2] + (gnd[4] - gnd[2]) * j / N, gnd[2] + (gnd[4] - gnd[2]) * (j + 1) / N
        else
          ua, ub = u0 + (u1 - u0) * i / N, u0 + (u1 - u0) * (i + 1) / N
          va, vb = v0 + (v1 - v0) * j / N, v0 + (v1 - v0) * (j + 1) / N
        end
        quad(xa, 0, za, ua, va, SHADE_TOP, xb, 0, za, ub, va, SHADE_TOP,
             xb, 0, zb, ub, vb, SHADE_TOP, xa, 0, zb, ua, vb, SHADE_TOP)
      end
    end
  end

  local runOnDeck = false
  -- 3ds_port/src/voxel/voxel_mesh_builder.c:830
  local KSIDE = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
  local function runOn(x, y, u0, v0, u1, v1)
    local m, level = 2 / 16, B.lift * 16
    local pad = {}
    for k = 1, 4 do
      local nx, ny = x + KSIDE[k][1], y + KSIDE[k][2]
      pad[k] = m
      if inMap(nx, ny) then
        local g = cell(nx, ny)
        local low = 0
        if g then
          low = huge
          for t = 0, 4 do
            local edge, inn
            if k <= 2 then
              local a = k == 1 and 4 or 0
              edge = t * 5 + a
              inn = t * 5 + (k == 1 and a - 1 or a + 1)
            else
              local c = k == 3 and 4 or 0
              edge = c * 5 + t
              inn = (k == 3 and c - 1 or c + 1) * 5 + t
            end
            if g[edge + 1] < low then low = g[edge + 1] end
            if (g[edge + 1] + g[inn + 1]) * 0.5 < low then low = (g[edge + 1] + g[inn + 1]) * 0.5 end
          end
        end
        if low < level - 0.01 then pad[k] = 0 end
      end
    end
    quad(x - pad[1], 0, y - pad[3], u0, v0, SHADE_TOP, x + 1 + pad[2], 0, y - pad[3], u1, v0, SHADE_TOP,
         x + 1 + pad[2], 0, y + 1 + pad[4], u1, v1, SHADE_TOP, x - pad[1], 0, y + 1 + pad[4], u0, v1, SHADE_TOP)
    if runOnDeck and pad[3] > 0 then
      local more = 4 / 16
      local vm = v0 + (v1 - v0) * more
      quad(x - pad[1], 0, y - pad[3] - more, u0, v0, SHADE_TOP, x + 1 + pad[2], 0, y - pad[3] - more, u1, v0, SHADE_TOP,
           x + 1 + pad[2], 0, y - pad[3], u1, vm, SHADE_TOP, x - pad[1], 0, y - pad[3], u0, vm, SHADE_TOP)
    end
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1977
  local function groundRunOn(x, y, foot, u0, v0, u1, v1)
    B.lift = foot - (2 + 0.125 * ((x + y) % 2)) / 16
    B.shift = B.lift
    runOn(x, y, u0, v0, u1, v1)
    B.lift, B.shift = 0, 0
  end
  B.groundRunOn = groundRunOn

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1573
  local function northFaceStands(x, y, g)
    if not inMap(x, y - 1) then return false end
    local o = cell(x, y - 1)
    for k = 0, 4 do
      if g[k + 1] - (o and o[20 + k + 1] or 0) >= 8 then return true end
    end
    return false
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1598
  local function wallStep(x, za, zb, bot, tp, west, u0, v0, u1, v1)
    local h0 = bot
    while h0 < tp do
      local nxt = floor(h0 / 16 + 1) * 16
      local h1, bse = min(tp, nxt), floor(h0 / 16) * 16
      local va, vb = v1 + (v0 - v1) * (h0 - bse) / 16, v1 + (v0 - v1) * (h1 - bse) / 16
      local ua = u0 + (u1 - u0) * (za - floor(za))
      local ub = ua + (u1 - u0) * min(1, zb - za)
      if west then
        quad(x, h0 / 16, za, ua, va, SHADE_WEST, x, h0 / 16, zb, ub, va, SHADE_WEST,
             x, h1 / 16, zb, ub, vb, SHADE_WEST, x, h1 / 16, za, ua, vb, SHADE_WEST)
      else
        quad(x, h0 / 16, zb, ub, va, SHADE_EAST, x, h0 / 16, za, ua, va, SHADE_EAST,
             x, h1 / 16, za, ua, vb, SHADE_EAST, x, h1 / 16, zb, ub, vb, SHADE_EAST)
      end
      h0 = nxt
    end
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1623
  local function clipWall(inp, limit, sign, onZ)
    local out = {}
    local n = #inp
    for i = 1, n do
      local a, c = inp[i], inp[i % n + 1]
      local da = sign * ((onZ and a[3] or a[2]) - limit)
      local dc = sign * ((onZ and c[3] or c[2]) - limit)
      if da <= 0 then out[#out + 1] = { a[1], a[2], a[3], a[4], a[5], a[6] } end
      if (da < 0 and dc > 0) or (da > 0 and dc < 0) then
        local t = da / (da - dc)
        out[#out + 1] = { a[1] + (c[1] - a[1]) * t, a[2] + (c[2] - a[2]) * t, a[3] + (c[3] - a[3]) * t,
          a[4] + (c[4] - a[4]) * t, a[5] + (c[5] - a[5]) * t, a[6] }
      end
    end
    return out
  end

  local function wallFan(p)
    local n = #p
    local i = 2
    while i + 1 <= n do
      vquad(p[1], p[i], p[i + 1], p[i + 2 <= n and i + 2 or i + 1])
      i = i + 2
    end
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1669
  local function wallBands(p, tp, v0, v1, across, u0, u1, span)
    local lo = min(p[1][2], p[2][2], p[3][2], p[4][2])
    local band = tp
    while band > lo + 1 / 64 do
      local under = clipWall(p, band, 1, false)
      local piece = clipWall(under, band - span, -1, false)
      if #piece >= 3 then
        for i = 1, #piece do piece[i][5] = v0 + (v1 - v0) * (band - piece[i][2]) / span end
        if across == 0 then
          wallFan(piece)
        else
          local zlo, zhi = piece[1][3], piece[1][3]
          for i = 2, #piece do
            zlo = min(zlo, piece[i][3])
            zhi = max(zhi, piece[i][3])
          end
          local c = floor(zlo)
          while c < zhi do
            local south = clipWall(piece, c + 1, 1, true)
            local tile = clipWall(south, c, -1, true)
            if #tile >= 3 then
              for i = 1, #tile do
                tile[i][4] = across > 0 and u0 + (u1 - u0) * (tile[i][3] - c) or u1 - (u1 - u0) * (tile[i][3] - c)
              end
              wallFan(tile)
            end
            c = c + 1
          end
        end
      end
      band = band - span
    end
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:1713
  local function cliffWalls(x, y, g, s, wall, art, artY, sides, backed)
    local f0, g0, f1, g1
    local face = wall ~= E3ds.NO_FACE
    if face then
      f0, g0, f1, g1 = metatileUV(wall)
      face = f0 ~= nil
    end
    local o0, p0, o1, p1
    if art then
      if type(art) == "table" then o0, p0, o1, p1 = art[1], art[2], art[3], art[4]
      else o0, p0, o1, p1 = metatileUV(art) end
    else
      o0, p0, o1, p1 = tileUV(x, artY)
    end
    local own = o0 ~= nil
    local blockWalls = face and floor(sides / E3ds.BLOCK_WALLS) % 2 == 1
    local thin = floor(sides / E3ds.THIN_DECK) % 2 == 1
    local low = sides % 256
    local from = 0
    if blockWalls and low >= 0xF1 and low <= 0xF3 then from = sides % 4 end
    local span = (4 - from) / 4
    local walled = backed and northFaceStands(x, y, g)
    if face and from ~= 0 then g0 = g0 + (g1 - g0) * from / 4 end
    for d = 0, 2 do
      local nx, ny = x + (d == 0 and -1 or d == 1 and 1 or 0), y + (d == 2 and 1 or 0)
      if (d == 2 and face) or (d ~= 2 and (own or blockWalls)) then
        local o, os
        if inMap(nx, ny) then
          o = cell(nx, ny)
          os = o
        end
        if not o then o, os = KLEVEL, KLEVEL end
        if not thin and o ~= KLEVEL then
          local nc = cutAt(nx, ny)
          if nc and floor(nc.sides / E3ds.THIN_DECK) % 2 == 1 then
            local laid = P.under[ny * 256 + nx]
            local under = {}
            for i = 1, 25 do under[i] = laid and laid.g[i] or floor(nc.foot * 16 + 0.5) end
            o, os = under, under
          end
        end
        local st = 1
        if (d == 2 and face or (d ~= 2 and blockWalls)) and not thin then
          local a0 = d == 0 and 0 or d == 1 and 4 or 20
          local c0 = d == 0 and 4 or 0
          local along = d == 2 and 1 or 5
          local same = g[a0 + 1] - o[c0 + 1] > 16
          for k = 1, 4 do
            if not same then break end
            same = g[a0 + k * along + 1] == g[a0 + 1] and o[c0 + k * along + 1] == o[c0 + 1]
              and s[a0 + k * along + 1] == s[a0 + 1] and os[c0 + k * along + 1] == os[c0 + 1]
          end
          if same then st = 4 end
        end
        local k = 0
        while k < 4 do
          local ia, ib, ic, id
          if d == 0 then
            ia, ib, ic, id = k * 5, (k + st) * 5, k * 5 + 4, (k + st) * 5 + 4
          elseif d == 1 then
            ia, ib, ic, id = k * 5 + 4, (k + st) * 5 + 4, k * 5, (k + st) * 5
          else
            ia, ib, ic, id = 20 + k, 20 + k + st, k, k + st
          end
          ia, ib, ic, id = ia + 1, ib + 1, ic + 1, id + 1
          local skip = g[ia] - o[ic] <= 0 and g[ib] - o[id] <= 0
          if not skip and d < 2 and not blockWalls then
            if not E3ds.bit(sides, (d == 0 and 0 or 4) + k) then skip = true end
          end
          if not skip then
            local ta, tb = g[ia] / 16, g[ib] / 16
            local ba = (g[ia] > o[ic] and o[ic] or g[ia]) / 16
            local bb = (g[ib] > o[id] and o[id] or g[ib]) / 16
            if thin then
              ba = max(ba, ta - E3ds.DECK_EDGE)
              bb = max(bb, tb - E3ds.DECK_EDGE)
            end
            if d == 2 then
              local ua, ub = f0 + (f1 - f0) * k / 4, f0 + (f1 - f0) * (k + st) / 4
              local dva, dvb = (g1 - g0) * min(1, ta - ba), (g1 - g0) * min(1, tb - bb)
              local xa, xb = x + k / 4, x + (k + st) / 4
              local za, zb = y + 1 + s[ia] / 16, y + 1 + s[ib] / 16
              local zc, zd = y + 1 + os[ic] / 16, y + 1 + os[id] / 16
              if ta - ba > 1 or tb - bb > 1 or from ~= 0 then
                wallBands({ { xa, ta, za, ua, g0, SHADE_SOUTH }, { xb, tb, zb, ub, g0, SHADE_SOUTH },
                  { xb, bb, zd, ub, g0, SHADE_SOUTH }, { xa, ba, zc, ua, g0, SHADE_SOUTH } },
                  max(ta, tb), g0, g1, 0, 0, 0, span)
              else
                quad(xa, ta, za, ua, g0, SHADE_SOUTH, xb, tb, zb, ub, g0, SHADE_SOUTH,
                     xb, bb, zd, ub, g0 + dvb, SHADE_SOUTH, xa, ba, zc, ua, g0 + dva, SHADE_SOUTH)
              end
            elseif blockWalls then
              local xe = d == 0 and x or x + 1
              local shade = d == 0 and SHADE_WEST or SHADE_EAST
              local za, zb = y + k / 4 + s[ia] / 16, y + (k + st) / 4 + s[ib] / 16
              local zc, zd = y + k / 4 + os[ic] / 16, y + (k + st) / 4 + os[id] / 16
              if walled then
                local wz = y + (d == 0 and max(s[1], s[2]) or max(s[4], s[5])) / 16
                za, zb, zc, zd = max(za, wz), max(zb, wz), max(zc, wz), max(zd, wz)
              end
              local zm = floor((za + zb + zc + zd) * 0.25)
              local yt = math.ceil(max(ta, tb) - 0.01)
              local function wu(z)
                local t = min(1, max(0, z - zm))
                return d == 0 and f0 + (f1 - f0) * t or f1 - (f1 - f0) * t
              end
              local function wv(h) return g0 + (g1 - g0) * min(1, max(0, yt - h)) end
              if yt - min(ba, bb) > 1 or from ~= 0 then
                local p = { { xe, ta, za, 0, 0, shade }, { xe, tb, zb, 0, 0, shade },
                  { xe, bb, zd, 0, 0, shade }, { xe, ba, zc, 0, 0, shade } }
                local q = { p[2], p[1], p[4], p[3] }
                wallBands(d == 0 and p or q, yt, g0, g1, d == 0 and 1 or -1, f0, f1, span)
              elseif d == 0 then
                quad(xe, ta, za, wu(za), wv(ta), shade, xe, tb, zb, wu(zb), wv(tb), shade,
                     xe, bb, zd, wu(zd), wv(bb), shade, xe, ba, zc, wu(zc), wv(ba), shade)
              else
                quad(xe, tb, zb, wu(zb), wv(tb), shade, xe, ta, za, wu(za), wv(ta), shade,
                     xe, ba, zc, wu(zc), wv(ba), shade, xe, bb, zd, wu(zd), wv(bb), shade)
              end
            else
              local ue = d == 0 and o0 + (o1 - o0) / 32 or o1 - (o1 - o0) / 32
              local va, vb = p0 + (p1 - p0) * k / 4, p0 + (p1 - p0) * (k + st) / 4
              local xe = d == 0 and x or x + 1
              local za, zb = y + k / 4 + s[ia] / 16, y + (k + st) / 4 + s[ib] / 16
              local zc, zd = y + k / 4 + os[ic] / 16, y + (k + st) / 4 + os[id] / 16
              if walled then
                local wz = y + (d == 0 and max(s[1], s[2]) or max(s[4], s[5])) / 16
                za, zb, zc, zd = max(za, wz), max(zb, wz), max(zc, wz), max(zd, wz)
              end
              if d == 0 then
                quad(xe, ta, za, ue, va, SHADE_TOP, xe, tb, zb, ue, vb, SHADE_TOP,
                     xe, bb, zd, ue, vb, SHADE_TOP, xe, ba, zc, ue, va, SHADE_TOP)
              else
                quad(xe, tb, zb, ue, vb, SHADE_TOP, xe, ta, za, ue, va, SHADE_TOP,
                     xe, ba, zc, ue, va, SHADE_TOP, xe, bb, zd, ue, vb, SHADE_TOP)
              end
            end
          end
          k = k + st
        end
      end
    end
  end
  B.cliffWalls = cliffWalls

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2012
  local function northFace(x, y, g, s, wallTile, groundTile)
    if not northFaceStands(x, y, g) then return end
    local o = cell(x, y - 1) or KLEVEL
    local lo, hi = huge, -huge
    for k = 0, 4 do
      lo = min(lo, o[20 + k + 1])
      hi = max(hi, g[k + 1])
    end
    local u0, v0, u1, v1, gu0, gv0, gu1, gv1
    if wallTile and wallTile >= 0 then u0, v0, u1, v1 = metatileUV(wallTile) end
    if groundTile and groundTile >= 0 then gu0, gv0, gu1, gv1 = metatileUV(groundTile) end
    local standing, ground = u0 ~= nil, gu0 ~= nil
    if not standing and not ground then return end
    for k = 0, 3 do
      local xs = { x + k / 4, x + (k + 1) / 4 }
      local bot = { o[20 + k + 1], o[20 + k + 2] }
      local tp = { g[k + 1], g[k + 2] }
      local zb = { y + o[20 + k + 1] / 16, y + o[20 + k + 2] / 16 }
      local zt = { y + s[k + 1] / 16, y + s[k + 2] / 16 }
      for e = 1, 2 do if tp[e] < bot[e] then tp[e] = bot[e] end end
      local zz = max(zt[1], zt[2])
      zt[1], zt[2] = zz, zz
      if standing then
        local ua, ub = u1 - (u1 - u0) * k / 4, u1 - (u1 - u0) * (k + 1) / 4
        if k + 1 < 4 then
          local zn = y + max(s[k + 2], s[k + 3]) / 16
          if abs(zn - zt[2]) > 0.001 then
            wallStep(xs[2], min(zn, zt[2]), max(zn, zt[2]), o[20 + k + 2],
              g[k + 2] > o[20 + k + 2] and g[k + 2] or o[20 + k + 2], zn < zt[2], u0, v0, u1, v1)
          end
        end
        local band = lo
        while band < hi do
          local h, any = { {}, {} }, false
          for e = 1, 2 do
            h[e][1] = max(bot[e], band)
            h[e][2] = min(tp[e], band + 16)
            if h[e][2] < h[e][1] then h[e][2] = h[e][1] end
            any = any or h[e][2] > h[e][1]
          end
          if any then
            local function nv(hh) return v1 + (v0 - v1) * (hh - band) / 16 end
            quad(xs[2], h[2][1] / 16, zt[2], ub, nv(h[2][1]), SHADE_NORTH,
                 xs[1], h[1][1] / 16, zt[1], ua, nv(h[1][1]), SHADE_NORTH,
                 xs[1], h[1][2] / 16, zt[1], ua, nv(h[1][2]), SHADE_NORTH,
                 xs[2], h[2][2] / 16, zt[2], ub, nv(h[2][2]), SHADE_NORTH)
          end
          band = band + 16
        end
      end
      if ground then
        for e = 1, 2 do bot[e] = bot[e] - 1 end
        local za, zzz = min(zb[1], zb[2]), max(zt[1], zt[2])
        local row = floor(za)
        while row < zzz do
          local p, hh, any = { {}, {} }, {}, false
          for e = 1, 2 do
            p[e][1] = max(zb[e], row)
            p[e][2] = min(zt[e], row + 1)
            if p[e][2] < p[e][1] then p[e][2] = p[e][1] end
            any = any or p[e][2] > p[e][1]
            hh[e] = bot[e] / 16
          end
          if any then
            local function gv(z) return gv0 + (gv1 - gv0) * (z - row) end
            local ga, gb = gu0 + (gu1 - gu0) * k / 4, gu0 + (gu1 - gu0) * (k + 1) / 4
            quad(xs[1], hh[1], p[1][1], ga, gv(p[1][1]), SHADE_TOP,
                 xs[2], hh[2], p[2][1], gb, gv(p[2][1]), SHADE_TOP,
                 xs[2], hh[2], p[2][2], gb, gv(p[2][2]), SHADE_TOP,
                 xs[1], hh[1], p[1][2], ga, gv(p[1][2]), SHADE_TOP)
          end
          row = row + 1
        end
      end
    end
  end

  local Extra = V.gen3("MesherExtra")
  local X = Extra.bind(B, {
    relief = relief, reliefUV = reliefUV, cliffWalls = cliffWalls, onFloor = onFloor,
    metatileUV = metatileUV, tileUV = tileUV, cell = cell, cutAt = cutAt, inMap = inMap,
    top = top, quad = quad, tri = tri, placeZ = placeZ, wallBands = wallBands, sunZ = sunZ,
  })

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:532
  local counter = snap.counter or {}
  local function isCounter(x, y)
    local m = inMap(x, y) and midAt(x, y)
    return m ~= nil and counter[m] == true
  end
  -- 3ds_port/src/voxel/voxel_mesh_builder.c:544
  local function counterBox(x, y, u0, v0, u1, v1)
    local h = Mesher.COUNTER
    top(x, y, h, u0, v0, u1, v1, SHADE_TOP)
    if not isCounter(x, y + 1) then
      quad(x, 0, y + 1, u0, v1, SHADE_SOUTH, x + 1, 0, y + 1, u1, v1, SHADE_SOUTH,
           x + 1, h, y + 1, u1, v0, SHADE_SOUTH, x, h, y + 1, u0, v0, SHADE_SOUTH)
    end
    if not isCounter(x, y - 1) then
      quad(x + 1, 0, y, u0, v1, SHADE_NORTH, x, 0, y, u1, v1, SHADE_NORTH,
           x, h, y, u1, v0, SHADE_NORTH, x + 1, h, y, u0, v0, SHADE_NORTH)
    end
    if not isCounter(x - 1, y) then
      quad(x, 0, y, u0, v1, SHADE_WEST, x, 0, y + 1, u1, v1, SHADE_WEST,
           x, h, y + 1, u1, v0, SHADE_WEST, x, h, y, u0, v0, SHADE_WEST)
    end
    if not isCounter(x + 1, y) then
      quad(x + 1, 0, y + 1, u0, v1, SHADE_EAST, x + 1, 0, y, u1, v1, SHADE_EAST,
           x + 1, h, y, u1, v0, SHADE_EAST, x + 1, h, y + 1, u0, v0, SHADE_EAST)
    end
  end

  local furniture = snap.furniture or {}
  -- 3ds_port/src/voxel/voxel_mesh_builder.c:390
  local function solidBox(name, x0, z0, x1, z1, yb, yt)
    local i = extraOf["solid" .. name]
    if not i then return end
    local u0, v0, u1, v1 = extraUV(i)
    quad(x0, yt, z0, u0, v0, SOLID_LIT, x1, yt, z0, u1, v0, SOLID_LIT,
         x1, yt, z1, u1, v1, SOLID_LIT, x0, yt, z1, u0, v1, SOLID_LIT)
    quad(x0, yb, z1, u0, v1, SOLID_FRONT, x1, yb, z1, u1, v1, SOLID_FRONT,
         x1, yt, z1, u1, v0, SOLID_FRONT, x0, yt, z1, u0, v0, SOLID_FRONT)
    quad(x1, yb, z0, u0, v1, SOLID_BACK, x0, yb, z0, u1, v1, SOLID_BACK,
         x0, yt, z0, u1, v0, SOLID_BACK, x1, yt, z0, u0, v0, SOLID_BACK)
    quad(x0, yb, z0, u0, v1, SOLID_SIDE, x0, yb, z1, u1, v1, SOLID_SIDE,
         x0, yt, z1, u1, v0, SOLID_SIDE, x0, yt, z0, u0, v0, SOLID_SIDE)
    quad(x1, yb, z1, u0, v1, SOLID_SIDE, x1, yb, z0, u1, v1, SOLID_SIDE,
         x1, yt, z0, u1, v0, SOLID_SIDE, x1, yt, z1, u0, v0, SOLID_SIDE)
  end
  -- 3ds_port/src/voxel/voxel_mesh_builder.c:435
  local function furnitureBox(x, y, u0, v0, u1, v1)
    local stand, high = 0.3, 1.0
    solidBox("grey", x, y, x + 1, y + 1, 0, stand)
    solidBox("black", x, y + 0.3, x + 1, y + 0.8, stand, high)
    quad(x, stand, y + 0.81, u0, v1, SHADE_SOUTH, x + 1, stand, y + 0.81, u1, v1, SHADE_SOUTH,
         x + 1, high, y + 0.81, u1, v0, SHADE_SOUTH, x, high, y + 0.81, u0, v0, SHADE_SOUTH)
  end

  local sunk = snap.indoor and not P
  local SUNK = Buildings.SUNK
  local function sunken(x, y, u0, v0, u1, v1)
    B.sink = sinkFor(x, y, "water")
    top(x, y, -SUNK, u0, v0, u1, v1, SHADE_TOP)
    B.sink = sinkFor(x, y)
    local yb = -SUNK
    for d = 1, 4 do
      local nx, ny = x + (d == 3 and -1 or (d == 4 and 1 or 0)), y + (d == 1 and -1 or (d == 2 and 1 or 0))
      local a0, b0, a1, b1 = nil, nil, nil, nil
      if inMap(nx, ny) and not isWater(nx, ny) then a0, b0, a1, b1 = tileUV(nx, ny) end
      if a0 then
        local dv = (b1 - b0) * SUNK
        local ta, tb = d == 2 and b0 or b1 - dv, d == 2 and b0 + dv or b1
        if d == 1 then
          quad(x, yb, y, a0, tb, SHADE_SOUTH, x + 1, yb, y, a1, tb, SHADE_SOUTH,
               x + 1, 0, y, a1, ta, SHADE_SOUTH, x, 0, y, a0, ta, SHADE_SOUTH)
        elseif d == 2 then
          quad(x + 1, yb, y + 1, a0, tb, SHADE_NORTH, x, yb, y + 1, a1, tb, SHADE_NORTH,
               x, 0, y + 1, a1, ta, SHADE_NORTH, x + 1, 0, y + 1, a0, ta, SHADE_NORTH)
        elseif d == 3 then
          quad(x, yb, y + 1, a0, tb, SHADE_EAST, x, yb, y, a1, tb, SHADE_EAST,
               x, 0, y, a1, ta, SHADE_EAST, x, 0, y + 1, a0, ta, SHADE_EAST)
        else
          quad(x + 1, yb, y, a0, tb, SHADE_WEST, x + 1, yb, y + 1, a1, tb, SHADE_WEST,
               x + 1, 0, y + 1, a1, ta, SHADE_WEST, x + 1, 0, y, a0, ta, SHADE_WEST)
        end
      end
    end
    B.sink = sinks.body
  end

  local rooms = sunk and V.gen3("RoomFixtures")
  local fixture = rooms and rooms.bind(B, top, quad)
  local edges, panelHeight
  if rooms and rooms.panelEdges then edges, panelHeight = rooms.panelEdges(B) end
  local function tile(x, y)
    local u0, v0, u1, v1 = tileUV(x, y)
    local lg, lj, lu = wallLadder(x, y)
    if lg then
      u0, v0, u1, v1 = metatileUV(ladderFloor(x, y))
      ladderPanel(x, y, lg, lj, lu)
    end
    local sea = seaLump(x, y)
    if sea then u0, v0, u1, v1 = metatileUV(sea) end
    if not u0 then return end
    if fixture and fixture(x, y, u0, v0, u1, v1) then return end
    if sunk and isWater(x, y) then
      sunken(x, y, u0, v0, u1, v1)
      return
    end
    if isCounter(x, y) then
      counterBox(x, y, u0, v0, u1, v1)
      return
    end
    local fm = inMap(x, y) and midAt(x, y)
    if fm and furniture[fm] and extraOf.solidgrey then
      furnitureBox(x, y, u0, v0, u1, v1)
      return
    end
    B.sink = sinkFor(x, y, (sheetWater(x, y) or shoreSheet(x, y, nil)) and "water" or nil)
    top(x, y, 0, u0, v0, u1, v1, SHADE_TOP)
    B.sink = sinks.body
  end

  local signs = Extra.signs and Extra.signs(B) or nil
  local models = Buildings.bind and Buildings.bind(B, snap, extraOf) or nil
  local trees = Trees.bind and Trees.bind(B, snap, extraOf) or nil
  B.signs, B.models, B.trees = signs, models, trees

  local shipDeck
  if snap.key == "76658ffbff9dee0ce59d461aa539fe3d" or snap.key == "fb97953c5f3f765d71ad682b2c74d7fc"
      or snap.key == "a3a99a4f048957b84fe23aabd1e07e55" then
    shipDeck = V.gen3("ShipDeck").bind(snap.key, tileUV, vquad)
  end
  -- 3ds_port/src/voxel/voxel_mesh_builder.c:3083
  local function groundCell(x, y)
    if shipDeck and shipDeck(x, y) then return end
    if snap.panelRows and y < (snap.panelRows[x] or 0) then return end
    local rows = edges and edges(x, y)
    if rows and y < rows then
      local h = rows - y
      if h > panelHeight then return end
      local u0, v0, u1, v1 = rooms.panelUV(B, x, y)
      if not u0 then return end
      quad(x, h - 1, rows, u0, v1, SHADE_SOUTH, x + 1, h - 1, rows, u1, v1, SHADE_SOUTH,
           x + 1, h, rows, u1, v0, SHADE_SOUTH, x, h, rows, u0, v0, SHADE_SOUTH)
      for dx = -1, 1, 2 do
        local join = edges(x + dx, y)
        if join and join > rows then
          local side = dx == 1 and x + 1 or x
          local shade = dx == 1 and SHADE_WEST or SHADE_EAST
          for z = rows, join - 1 do
            local a = dx == 1 and z or z + 1
            quad(side, h - 1, a, u0, v1, shade, side, h - 1, a + dx, u1, v1, shade,
                 side, h, a + dx, u1, v0, shade, side, h, a, u0, v0, shade)
          end
        end
      end
      return
    end
    B.slope = true
    if trees and trees.laysGround(x, y) then
      trees.step(x, y)
      return
    end
    local g = P and cell(x, y) or nil
    local bare
    if g and models and models.cellAt(x, y) then
      local modelTop = models.top(x, y)
      bare = models.bareVariant(x, y)
      local sea = bare and snap.rse ~= true and E3ds.role(P, x, y) == Derive.ROLE.cliff and seaLevel(x, y)
      if sea then
        local u0, v0, u1, v1
        if type(bare) == "table" then u0, v0, u1, v1 = bare[1], bare[2], bare[3], bare[4]
        else u0, v0, u1, v1 = metatileUV(bare) end
        if u0 then
          B.lift, B.shift, B.slope = sea, sea, false
          B.sink = sinkFor(x, y, "water")
          top(x, y, 0, u0, v0, u1, v1, SHADE_TOP)
          B.sink = sinks.body
          B.lift, B.shift, B.slope = 0, 0, true
          return
        end
      end
      if not bare then
        local lo, hi = huge, -huge
        for i = 1, 25 do lo = min(lo, g[i]) hi = max(hi, g[i]) end
        if not (modelTop > 0 and modelTop < 1 and hi - lo == 16) then
          if hi - lo == 16 and not E3ds.upright(P, x, y) then
            local c = cutAt(x, y)
            local cutWall = c and c.wall or -1
            if not c or cutWall < 0 or cutWall == E3ds.NO_FACE then cutWall = -1 end
            local rock = cutWall >= 0 and cutWall or P.faceTile
            if rock == E3ds.NO_FACE then rock = -1 end
            for dd = 1, 4 do
              if rock >= 0 then break end
              for side = -1, 1, 2 do
                if rock < 0 then
                  local nx = x + side * dd
                  local ng = inMap(nx, y) and cell(nx, y) or nil
                  if ng then
                    local nlo, nhi = huge, -huge
                    for i = 1, 25 do nlo = min(nlo, ng[i]) nhi = max(nhi, ng[i]) end
                    if nhi - nlo == 16 and not models.cellAt(nx, y) then rock = tileMid(nx, y) or -1 end
                  end
                end
              end
            end
            if rock >= 0 and metatileUV(rock) then
              relief(x, y, g, g, y, rock, false, 0, nil)
              return
            end
          end
          g = nil
        end
      end
    end
    if g then
      local sign = signs and signs.isCell(x, y)
      local foot, ground, wall, sides = 0, -1, -1, 0xFF
      local c = not sign and cutAt(x, y) or nil
      local cut = -1
      if c then cut, foot, ground, wall, sides = c.variant, c.foot, c.ground, c.wall, c.sides end
      local back = (c and floor(sides / E3ds.GOES_ON) % 2 == 0 and floor(sides / E3ds.GOES_ON_SOUTH) % 2 == 0
        and floor(sides / E3ds.THIN_DECK) % 2 == 0 and floor(sides / E3ds.CANOPY) % 2 == 0) and ground or -1
      local backWall = wall
      local backStands = cut == E3ds.NO_VARIANT
      local art
      if sign and signs then art = signs.groundArt(x, y) end
      if not sign and cut == -1 and signs then art = signs.headGround(x, y) or art end
      if bare and (type(bare) == "table" or metatileUV(bare)) then art = bare end
      local sea = not sign and cut == -1 and not art and seaLump(x, y) or nil
      if sea then art = sea end
      local tufts = nil
      if trees and not sign and cut == -1 and not art then
        tufts = trees.tuft(x, y)
        if tufts then art = tufts.floor end
      end
      local opening, openingTop, openingFoot = false, 0, 0
      if not sign then opening, openingTop, openingFoot = E3ds.upright(P, x, y) end
      B.uprightAt = openingFoot or 0
      local ledgeRef = (not sign and not opening) and X.ledgeRef(x, y, g) or nil
      local canopy, plate = nil, nil
      local cutRows = nil
      if cut >= 0 and cut ~= E3ds.NO_VARIANT and P.variants[cut] and floor(sides / E3ds.CANOPY) % 2 == 1 then
        if cutUV(cut) then canopy = { cutUV(cut) } end
        if canopy and wall >= 0 and metatileUV(wall) then plate = wall end
        wall = -1
        cut = E3ds.NO_VARIANT
      end
      if cut == E3ds.NO_VARIANT then
        local from = floor(sides / E3ds.GOES_ON_SOUTH) % 2 == 1 and y + 1 or y - 1
        local north = inMap(x, from) and cell(x, from) or nil
        if floor(sides / E3ds.GOES_ON) % 2 == 1 or floor(sides / E3ds.GOES_ON_SOUTH) % 2 == 1 then
          if north then
            local nart, nrows
            local nc = cutAt(x, from)
            if floor(sides / E3ds.GOES_ON_FACE) % 2 == 1 and wall >= 0 and metatileUV(wall) then
              nart = wall
            elseif nc and nc.variant ~= E3ds.NO_VARIANT and P.variants[nc.variant] and cutUV(nc.variant) then
              nart = { cutUV(nc.variant) }
              nrows = P.variants[nc.variant].rows
            end
            B.lift = -1 / 16
            B.shift = B.lift
            relief(x, y, north, north, from, nart, false, 0, nrows)
            if floor(sides / E3ds.THIN_DECK) % 2 == 1 and from == y - 1 then
              relief(x, from, north, north, from, nart, false, 0, nrows)
            end
            B.lift, B.shift = 0, 0
          end
        end
        if floor(sides / E3ds.GOES_ON_FACE) % 2 == 1 then wall = -1 end
        local laid = floor(sides / E3ds.THIN_DECK) % 2 == 1 and P.under[y * 256 + x] or nil
        if laid and laid.tile >= 0 then
          relief(x, y, laid.g, laid.g, y, laid.tile, false, 0, nil)
          cliffWalls(x, y, laid.g, laid.g, laid.wall >= 0 and laid.wall or E3ds.NO_FACE, laid.tile, y,
            E3ds.BLOCK_WALLS + 0xFF, false)
        elseif ground >= 0 and metatileUV(ground) then
          runOnDeck = floor(sides / E3ds.THIN_DECK) % 2 == 1
          groundRunOn(x, y, foot, metatileUV(ground))
          runOnDeck = false
        end
        cut = -1
      elseif cut >= 0 and P.variants[cut] and cutUV(cut) and tileUV(x, y) then
        art = { cutUV(cut) }
      else
        cut = -1
      end
      if cut >= 0 then
        B.lift, B.shift = foot, foot
        local u0, v0, u1, v1 = cutUV(cut)
        B.upright = opening
        local v = P.variants[cut]
        if ground >= 0 and v and metatileUV(ground) then
          cutRows = v.rows
          cutGround(x, y, u0, v0, u1, v1, cutRows, { metatileUV(ground) }, g, floor(foot * 16 + 0.5))
        else
          cutRows = nil
          cutGround(x, y, u0, v0, u1, v1, nil, nil, g, 0)
        end
        B.upright = false
        if ground >= 0 and metatileUV(ground) then
          local gu = { metatileUV(ground) }
          for k = 1, #KCUTFILL do
            local nx, ny = x + KCUTFILL[k][1], y + KCUTFILL[k][2]
            local n = inMap(nx, ny) and cell(nx, ny) or nil
            local topH = -huge
            if n then for i = 1, 25 do if n[i] > topH then topH = n[i] end end end
            if n and topH > floor(foot * 16 + 0.5) then
              local nu = gu
              local ncut = cutAt(nx, ny)
              if ncut and ncut.ground >= 0 and metatileUV(ncut.ground) then nu = { metatileUV(ncut.ground) } end
              B.lift = foot - (1 + 0.125 * (k - 1)) / 16
              B.shift = B.lift
              runOn(nx, ny, nu[1], nu[2], nu[3], nu[4])
            end
          end
        end
        B.lift, B.shift = 0, 0
      end
      if not art and floor(sides / E3ds.FACE_TOP) % 2 == 1 and wall >= 0 and metatileUV(wall) then
        art = wall
      end
      if canopy then
        if plate then
          B.lift, B.shift = -1 / 16, 0
          B.upright = opening
          relief(x, y, g, g, y, plate, false, 0, nil)
          B.upright = false
          B.lift, B.shift = 0, 0
        end
        art = canopy
      end
      if not art and not sign and cut < 0 then
        if wallLadder(x, y + 1) then art = rockBeside(x, y, g) end
        local lg, lj, lu = wallLadder(x, y)
        if lg then
          art = ladderFloor(x, y) or -1
          ladderPanel(x, y, lg, lj, lu)
        end
      end
      local steps = false
      if cut < 0 and not art and not canopy and not opening and not ledgeRef then
        local risers = E3ds.steps(P, x, y)
        if risers then steps = X.steps(x, y, g, g, risers) end
      end
      if not steps then
        B.upright = opening
        B.leanRef = ledgeRef
        if (not art or art == sea) and not sign and (sheetWater(x, y) or shoreSheet(x, y, g)) and not E3ds.isSlope(g) then
          B.sink = sinkFor(x, y, "water")
        end
        if not art and not sign and E3ds.isSlope(g) and isWater(x, y) and not pond[y * W + x]
            and E3ds.role(P, x, y) == Derive.ROLE.cliff then
          local lo = g[1]
          for k = 2, 25 do if g[k] < lo then lo = g[k] end end
          B.shore = lo
        end
        relief(x, y, g, g, sign and y + 1 or y, art, cut >= 0, floor(foot * 16 + 0.5), cutRows)
        B.sink, B.shore = sinks.body, nil
        B.leanRef = nil
        B.upright = false
      end
      if ledgeRef then X.ledgeStitches(x, y, g, g, ledgeRef) end
      if opening then X.uprightStitches(x, y, g, g, openingTop, openingFoot) end
      if wall >= 0 then cliffWalls(x, y, g, g, wall, art, sign and y + 1 or y, sides, back >= 0 and backStands) end
      if wall < 0 and not c and not sign and snap.rse ~= true and snap.outdoor and not snap.indoor
          and not isWater(x, y) then
        local function open(nx, ny)
          return inMap(nx, ny) and sheetWater(nx, ny) and not cell(nx, ny)
            and not (models and models.cellAt(nx, ny))
        end
        local w, e, so = open(x - 1, y), open(x + 1, y), open(x, y + 1)
        if w or e or so then
          local m = so and tileMid(x, y)
          cliffWalls(x, y, g, g, m and metatileUV(m) and m or E3ds.NO_FACE, art, y,
            (w and 0x0F or 0) + (e and 0xF0 or 0), false)
        end
      end
      if back >= 0 then
        local face = (backWall >= 0 and backWall < E3ds.NO_FACE) and backWall or P.faceTile
        northFace(x, y, g, g, backStands and (face >= 0 and face or back) or -1, back)
      end
      if E3ds.isSlope(g) then
        B.lift, B.shift = g[3 * 5 + 2 + 1] / 16, g[3 * 5 + 2 + 1] / 16
        B.slope = false
        if tufts and trees then trees.tufts(x, y, tufts) end
        if signs then signs.standing(x, y) end
        B.slope = true
        B.lift, B.shift = 0, 0
        return
      end
      B.lift, B.shift = g[13] / 16, g[13] / 16
      B.slope = false
      if tufts and trees then trees.tufts(x, y, tufts) end
      if signs then signs.standing(x, y) end
      B.slope = true
      B.lift, B.shift = 0, 0
      return
    end
    if models and models.cellAt(x, y) then
      local gm = models.ground(x, y)
      local u0, v0, u1, v1
      if gm then u0, v0, u1, v1 = models.groundUV(gm) end
      if not u0 then u0, v0, u1, v1 = tileUV(x, y) end
      if u0 and sunk and snap.rse ~= true and isWater(x, y) then
        B.slope = false
        sunken(x, y, u0, v0, u1, v1)
      elseif u0 then
        local cl = P and cell(x, y)
        B.lift = cl and cl[13] / 16 or 0
        local base = models.base and models.base(x, y)
        if base and base < B.lift then B.lift = base end
        local wet = sheetWater(x, y)
        if P and snap.rse ~= true and (wet or type(gm) == "string" or (type(gm) == "number" and water[gm])) then
          local sea, sx, sy = seaLevel(x, y)
          if sea then
            if type(gm) == "number" and not water[gm] and water[midAt(sx, sy)] then
              local a, b, c, d = tileUV(sx, sy)
              if a then u0, v0, u1, v1 = a, b, c, d end
            end
            B.lift, wet = sea, true
          else
            local lake = floodLevel(x, y)
            if lake then
              if not cl or cl[13] / 16 >= lake then B.lift = lake end
              wet = true
            end
          end
        end
        B.shift = B.lift
        B.slope = false
        if wet then B.sink = sinkFor(x, y, "water") end
        top(x, y, 0, u0, v0, u1, v1, SHADE_TOP)
        B.sink = sinks.body
        B.lift, B.shift = 0, 0
      end
      if signs and signs.isCell(x, y) then
        local deck = models.deckAt(x + 0.5, y + 0.5, 0) or 0
        local cl = P and cell(x, y)
        B.lift = (cl and cl[13] / 16 or 0) + deck
        B.shift = B.lift
        B.slope = false
        signs.standing(x, y)
        B.lift, B.shift = 0, 0
      end
      return
    end
    B.slope = false
    if signs and signs.emitCell(x, y) then return end
    if signs then
      local hg = signs.headGround(x, y)
      if hg then
        local u0, v0, u1, v1 = metatileUV(hg)
        if u0 then top(x, y, 0, u0, v0, u1, v1, SHADE_TOP) end
        return
      end
    end
    if trees then
      local t = trees.tuft(x, y)
      if t then
        local u0, v0, u1, v1 = metatileUV(t.floor)
        if u0 then
          top(x, y, 0, u0, v0, u1, v1, SHADE_TOP)
          trees.tufts(x, y, t)
          return
        end
      end
    end
    tile(x, y)
  end

  local total = H
  for y = -RR, H + RR - 1 do
    for x = -RR, W + RR - 1 do
      local i = idx(x, y)
      if inMap(x, y) then
        if x == 0 or y == 0 or x == W - 1 or y == H - 1 then
          B.slope = true
          X.seamSkirt(x, y)
          B.slope = false
        end
        groundCell(x, y)
      elseif ring[i] and not (trees and trees.laysGround(x, y)) then
        B.sink = sinks.ring
        tile(x, y)
      end
      B.slope, B.lift, B.shift, B.sink = false, 0, 0, sinks.body
    end
    if progress and y % 8 == 0 and y >= 0 then progress(max(0, y) / max(1, total) * 0.35) end
  end
  if trees then trees.emitAll() end
  if models and sunk and snap.rse ~= true then
    local keep = B.quad
    B.quad = function(x1, y1, z1, u1, v1, s1, x2, y2, z2, u2, v2, s2, x3, y3, z3, u3, v3, s3, x4, y4, z4, u4, v4, s4)
      if B.sink == sinks.vox and y1 == y2 and y2 == y3 and y3 == y4 and y1 < 0.25 then
        local cx, cz = floor((x1 + x3) / 2), floor((z1 + z3) / 2)
        if models.cellAt(cx, cz) and isWater(cx, cz) then return end
      end
      keep(x1, y1, z1, u1, v1, s1, x2, y2, z2, u2, v2, s2, x3, y3, z3, u3, v3, s3, x4, y4, z4, u4, v4, s4)
    end
    models.emitAll()
    B.quad = keep
  elseif models then
    models.emitAll()
  end
  if lit then
    Lighting.treeCrowns(lit, snap, B, Trees)
    Lighting.seamCasters(lit, snap, P, E3ds)
    lit.flush(progress)
    B.lightStats = lit.stats
  end

  local records = { fresh = false }
  for k, sink in pairs(sinks) do records[k] = sink.finish() end
  records.decisions = { extras = extras, texH = texH, page = models and models.page() or nil, e3ds = derived,
    cards = records.cards }
  if cmd and cmd.atlas and #extras > 0 then
    local strip = V.gen3("ExtraAtlas")(cmd.atlas, snap, extras)
    records.decisions.strip = strip:getString()
    strip:release()
  end
  records.cards = nil
  if progress then progress(1) end
  return records
end

return Mesher
