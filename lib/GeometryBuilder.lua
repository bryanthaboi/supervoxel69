local V = ...

local Structures = V.require("Structures")
local Voxel3D = V.require("Voxel3D")
local Budget = V.require("BuildBudget")
local GridKey = V.require("GridKey")
local GeometryStream = V.require("GeometryStream")
local VoxAssets = V.require("VoxAssets")
local Buildings = V.require("Buildings")

local GeometryBuilder = {}

function GeometryBuilder.ringRanges(tw, th, r)
  assert(type(tw) == "number" and type(th) == "number"
         and type(r) == "number" and tw >= 0 and th >= 0 and r >= 0,
         "ring dimensions must be non-negative numbers")
  if r == 0 then return {} end
  local rows = {}
  for ty = -r, th + r - 1 do
    if ty < 0 or ty >= th then
      rows[#rows + 1] = { { -r, tw + r - 1 } }
    else
      rows[#rows + 1] = { { -r, -1 }, { tw, tw + r - 1 } }
    end
  end
  return rows
end

GeometryBuilder.MAX_BORDER = 24
GeometryBuilder.DEFAULT_BORDER = 12

function GeometryBuilder.ringWalk(map, masks, border, index, visit)
  local tw, th = map.def.width * 4, map.def.height * 4
  local r = math.max(0, math.min(GeometryBuilder.MAX_BORDER,
                                 math.floor(border or GeometryBuilder.DEFAULT_BORDER)))
  if r == 0 or next(index) == nil then return end
  local margin = Structures.MARGIN
  local function fold(t, n)
    if t < -margin then return t + 4 * math.ceil((-margin - t) / 4) end
    if t > n + margin - 1 then return t - 4 * math.ceil((t - (n + margin - 1)) / 4) end
    return t
  end
  local function masked(x, z)
    for _, mk in ipairs(masks or {}) do
      if x >= mk[1] and x <= mk[3] and z >= mk[2] and z <= mk[4] then return true end
    end
    return false
  end
  local reach = r * 8
  local bw, bh = tw * 8, th * 8
  local rows = GeometryBuilder.ringRanges(tw, th, r)
  for ty = -r, th + r - 1 do
    for _, range in ipairs(rows[ty + r + 1]) do
      for tx = range[1], range[2] do
        local fx, fy = fold(tx, tw), fold(ty, th)
        local list = index[GridKey.of(fx, fy)]
        if list then
          local dx, dz = (tx - fx) * 8, (ty - fy) * 8
          for _, item in ipairs(list) do
            Budget.tick()
            local cx, cz = item.cx + dx, item.cz + dz
            if cx > -reach and cx < bw + reach and cz > -reach and cz < bh + reach
               and not (cx >= 0 and cx <= bw and cz >= 0 and cz <= bh)
               and not masked(cx, cz) then
              visit(item.it, dx, dz)
            end
          end
        end
      end
    end
  end
end

local function addIndex(index, tx, ty, item)
  local k = GridKey.of(tx, ty)
  local list = index[k]
  if not list then
    list = {}
    index[k] = list
  end
  list[#list + 1] = item
end
local INSET = 0.02
local VOLUME_TOP_SHADE = 0.85
local SIDES = {
  { 1, 0, 1 },
  { -1, 0, 2 },
  { 0, 1, 5 },
  { 0, -1, 6 },
}

function GeometryBuilder.emit(map, bodyOnly, masks, sink, waterSink, border)
  local variant = type(bodyOnly) == "string" and bodyOnly
                  or (bodyOnly and "body" or "full")
  bodyOnly = variant == "body"
  local ringOnly = variant == "ring"
  assert(bodyOnly or ringOnly or variant == "full",
         "unknown geometry variant: " .. tostring(variant))
  local push = sink.push
  local waterPush = waterSink and waterSink.push or nil
  local tileset = map.tileset
  local S = Structures.forMap(map)
  local perRow = tileset.tilesPerRow or 16
  local atlasW = tileset.imageWidth or (perRow * 8)
  local atlasH = tileset.imageHeight or 48

  local margin = Structures.MARGIN
  local foldW, foldH = map.def.width * 4, map.def.height * 4
  local function fold(t, n)
    if t < -margin then return t + 4 * math.ceil((-margin - t) / 4) end
    if t > n + margin - 1 then return t - 4 * math.ceil((t - (n + margin - 1)) / 4) end
    return t
  end
  local function keyAt(tx, ty)
    return GridKey.of(fold(tx, foldW), fold(ty, foldH))
  end

  local function heightAt(tx, ty)
    local k = keyAt(tx, ty)
    if S.skip[k] then return 0 end
    local run = S.runs[k]
    if run then return run.h end
    local s = S.shapeAt[k]
    return s and s.h or 0
  end

  local function uvRect(tile, vTop, vBot)
    local ax = (tile % perRow) * 8
    local ay = math.floor(tile / perRow) * 8
    local vi = math.min(INSET, (vBot - vTop) / 4)
    return (ax + INSET) / atlasW, (ax + 8 - INSET) / atlasW,
           (ay + vTop + vi) / atlasH, (ay + vBot - vi) / atlasH
  end


  local AO_STRENGTH = 2.4
  local AO_STEP = 0.09 * AO_STRENGTH
  local AO_EDGE = 1 - 0.14 * AO_STRENGTH
  local AO_GROUND = 0.12 * AO_STRENGTH
  local AO_RISE = Buildings.AO_RISE
  local AO_FLOOR = 0.25

  local aoTop = { 0, 0, 0, 0 }
  local aoSide = { 0, 0, 0, 0 }

  local mapW, mapH = map.def.width * 4, map.def.height * 4
  local conn = map.def.connections
  local cN, cS = (conn and conn.north) ~= nil, (conn and conn.south) ~= nil
  local cE, cW = (conn and conn.east) ~= nil, (conn and conn.west) ~= nil
  local anyConn = cN or cS or cE or cW
  local function flush(tx, ty)
    if not anyConn then return false end
    if ty >= 0 and ty < mapH then
      if tx >= mapW then return cE end
      if tx < 0 then return cW end
    end
    if tx >= 0 and tx < mapW then
      if ty >= mapH then return cS end
      if ty < 0 then return cN end
    end
    return false
  end
  local function crowds(tx, ty, h)
    if flush(tx, ty) then return false end
    return heightAt(tx, ty) > h
  end

  local function aoShades(tx, ty, h, shade)
    local n = crowds(tx, ty - 1, h)
    local s = crowds(tx, ty + 1, h)
    local e = crowds(tx + 1, ty, h)
    local w = crowds(tx - 1, ty, h)
    local nw = crowds(tx - 1, ty - 1, h)
    local ne = crowds(tx + 1, ty - 1, h)
    local sw = crowds(tx - 1, ty + 1, h)
    local se = crowds(tx + 1, ty + 1, h)
    if not (n or s or e or w or nw or ne or sw or se) then return shade end
    local function corner(a, b, d)
      local k = 0
      if a then k = k + 1 end
      if b then k = k + 1 end
      if d and not (a and b) then k = k + 1 end
      return shade * math.max(AO_FLOOR, 1 - AO_STEP * k)
    end
    aoTop[1], aoTop[2] = corner(n, w, nw), corner(n, e, ne)
    aoTop[3], aoTop[4] = corner(s, e, se), corner(s, w, sw)
    return aoTop
  end

  local LATERAL = {
    [1] = { 0, 1, 0, -1 },
    [2] = { 0, -1, 0, 1 },
    [5] = { -1, 0, 1, 0 },
    [6] = { 1, 0, -1, 0 },
  }
  local aoProp = { 0, 0, 0, 0 }
  local function groundShades(c, shade)
    if type(shade) == "table" then return shade end
    local y1, y2, y3, y4 = c[1][2], c[2][2], c[3][2], c[4][2]
    if math.min(y1, y2, y3, y4) >= AO_RISE then return shade end
    for i = 1, 4 do
      local t = c[i][2] / AO_RISE
      aoProp[i] = shade * (t >= 1 and 1 or (1 - AO_GROUND * (1 - t)))
    end
    return aoProp
  end

  local AO_CORNER = math.max(AO_FLOOR, AO_EDGE * AO_EDGE)
  local function sideShades(hl, hr, y0, y1, crease, shade)
    if not (crease or hl > y0 or hr > y0) then return shade end
    local base = crease and AO_EDGE or 1
    aoSide[1] = shade * (hl > y0 and (crease and AO_CORNER or AO_EDGE) or base)
    aoSide[2] = shade * (hr > y0 and (crease and AO_CORNER or AO_EDGE) or base)
    aoSide[3] = shade * (hr > y1 and AO_EDGE or 1)
    aoSide[4] = shade * (hl > y1 and AO_EDGE or 1)
    return aoSide
  end

  local scratchC = { {0,0,0}, {0,0,0}, {0,0,0}, {0,0,0} }
  local scratchUv = { {0,0}, {0,0}, {0,0}, {0,0} }

  local function topQuad(x0, z0, h, tile, shade, to)
    local u0, u1, v0, v1 = uvRect(tile, 0, 8)
    local c = scratchC
    c[1][1], c[1][2], c[1][3] = x0, h, z0
    c[2][1], c[2][2], c[2][3] = x0 + 8, h, z0
    c[3][1], c[3][2], c[3][3] = x0 + 8, h, z0 + 8
    c[4][1], c[4][2], c[4][3] = x0, h, z0 + 8

    local uv = scratchUv
    uv[1][1], uv[1][2] = u0, v0
    uv[2][1], uv[2][2] = u1, v0
    uv[3][1], uv[3][2] = u1, v1
    uv[4][1], uv[4][2] = u0, v1

    ;(to or push)(c, uv, aoShades(x0 / 8, z0 / 8, h, shade))
  end

  local function sideQuad(d, x0, z0, y0, y1, tile, vTop, vBot, shade)
    local x1, z1 = x0 + 8, z0 + 8
    local c = scratchC
    if d == 5 then
      c[1][1], c[1][2], c[1][3] = x0, y0, z1
      c[2][1], c[2][2], c[2][3] = x1, y0, z1
      c[3][1], c[3][2], c[3][3] = x1, y1, z1
      c[4][1], c[4][2], c[4][3] = x0, y1, z1
    elseif d == 6 then
      c[1][1], c[1][2], c[1][3] = x1, y0, z0
      c[2][1], c[2][2], c[2][3] = x0, y0, z0
      c[3][1], c[3][2], c[3][3] = x0, y1, z0
      c[4][1], c[4][2], c[4][3] = x1, y1, z0
    elseif d == 1 then
      c[1][1], c[1][2], c[1][3] = x1, y0, z1
      c[2][1], c[2][2], c[2][3] = x1, y0, z0
      c[3][1], c[3][2], c[3][3] = x1, y1, z0
      c[4][1], c[4][2], c[4][3] = x1, y1, z1
    else
      c[1][1], c[1][2], c[1][3] = x0, y0, z0
      c[2][1], c[2][2], c[2][3] = x0, y0, z1
      c[3][1], c[3][2], c[3][3] = x0, y1, z1
      c[4][1], c[4][2], c[4][3] = x0, y1, z0
    end
    local u0, u1, v0, v1 = uvRect(tile, vTop, vBot)
    local uv = scratchUv
    uv[1][1], uv[1][2] = u0, v1
    uv[2][1], uv[2][2] = u1, v1
    uv[3][1], uv[3][2] = u1, v0
    uv[4][1], uv[4][2] = u0, v0

    push(c, uv, shade)
  end

  local def = map.def
  local tw, th = def.width * 4, def.height * 4
  local maxBorder = GeometryBuilder.MAX_BORDER
  local r = bodyOnly and 0
            or math.max(0, math.min(maxBorder,
                                    math.floor(border or GeometryBuilder.DEFAULT_BORDER)))
  local reach = r * 8

  local function masked(px0, pz0, px1, pz1)
    if not masks then return false end
    for _, mk in ipairs(masks) do
      if px1 > mk[1] and px0 < mk[3] and pz1 > mk[2] and pz0 < mk[4] then
        return true
      end
    end
    return false
  end

  local function maskedClosed(px0, pz0, px1, pz1)
    if not masks then return false end
    for _, mk in ipairs(masks) do
      if px1 >= mk[1] and px0 <= mk[3] and pz1 >= mk[2] and pz0 <= mk[4] then
        return true
      end
    end
    return false
  end

  local K = ringOnly and keyAt or GridKey.of
  local ringRows = ringOnly and GeometryBuilder.ringRanges(tw, th, r)
  local fullRowRanges = { { -r, tw + r - 1 } }
  for ty = -r, th + r - 1 do
    local rowRanges = ringRows and ringRows[ty + r + 1]
                     or fullRowRanges
    for _, txRange in ipairs(rowRanges) do
      for tx = txRange[1], txRange[2] do
      Budget.check()
      local k = K(tx, ty)
      local s, tile = S.shapeAt[k], S.tileAt[k]
      local inBody = tx >= 0 and ty >= 0 and tx < tw and ty < th
      if ringOnly and inBody then s = nil end
      if not inBody and masked(tx * 8, ty * 8, tx * 8 + 8, ty * 8 + 8) then
        s = nil
      end

      if not ringOnly and not inBody and S.hideBareRing and not S.skip[k] then
        s = nil
      end

      if s and S.skip[k] then
        local g = S.ground[k]
        if g then
          topQuad(tx * 8, ty * 8, 0, g, 1)
          for _, side in ipairs(SIDES) do
            local nh = heightAt(tx + side[1], ty + side[2])
            if nh < 0 then
              local d = side[3]
              local lat = LATERAL[d]
              local hl = lat and heightAt(tx + lat[1], ty + lat[2]) or 0
              local hr = lat and heightAt(tx + lat[3], ty + lat[4]) or 0
              for band = math.floor(nh / 8), -1 do
                local y0 = math.max(nh, band * 8)
                local y1 = math.min(0, band * 8 + 8)
                if y1 > y0 then
                  sideQuad(d, tx * 8, ty * 8, y0, y1, g,
                           (band * 8 + 8) - y1, (band * 8 + 8) - y0,
                           sideShades(hl, hr, y0, y1, y0 <= nh,
                                      Voxel3D.FACE_SHADE[d]))
                end
              end
            end
          end
        end
      elseif s then
        local run = S.runs[k]
        if ringOnly and k ~= GridKey.of(tx, ty) then run = nil end
        local h = run and run.h or s.h
        local x0, z0 = tx * 8, ty * 8
        if s.class == "building" and S.ground[k] then topQuad(x0, z0, 0, S.ground[k], 1) end

        if run and run.rise > 0 then
          local mid = run.extent / 2
          local function gableH(d)
            local t = d <= mid and d / mid or (run.extent - d) / (run.extent - mid)
            return run.h + run.rise * math.max(0, math.min(1, t))
          end
          local d0 = run.front - ty
          local hS = gableH(d0)
          local hN = gableH(d0 + 1)
          local rel = 1 - math.abs(d0 + 0.5 - mid) / math.max(mid, 0.5)
          local idx = math.min(run.roofRows - 1,
                               math.floor((1 - rel) * run.roofRows))
          local roofTile = map:tileAt(tx, run.north + idx)
          local swY, seY, neY, nwY = hS, hS, hN, hN
          if heightAt(tx - 1, ty) < run.h then
            swY = math.max(run.h, hS - 8)
            nwY = math.max(run.h, hN - 8)
          end
          if heightAt(tx + 1, ty) < run.h then
            seY = math.max(run.h, hS - 8)
            neY = math.max(run.h, hN - 8)
          end
          local u0, u1, v0, v1 = uvRect(roofTile, 0, 8)
          push({ { x0, swY, z0 + 8 }, { x0 + 8, seY, z0 + 8 },
                 { x0 + 8, neY, z0 }, { x0, nwY, z0 } },
               { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } }, 0.95)
        elseif run then
          local faceRows = math.floor(h / 8)
          local topTile
          if ty <= run.front - faceRows then
            topTile = tile
          else
            local capRow = math.max(run.north, run.front - faceRows)
            topTile = map:tileAt(tx, capRow)
          end
          topQuad(x0, z0, h, topTile, VOLUME_TOP_SHADE)
        else
          local topTile = tile
          if s.art == "upright" and s.authored then
            local north, front = ty, ty
            while ty - north < 6 do
              local bs = S.shapeAt[K(tx, north - 1)]
              if bs and bs.authored and bs.class == s.class then
                north = north - 1
              else
                break
              end
            end
            while front - ty < 6 do
              local bs = S.shapeAt[K(tx, front + 1)]
              if bs and bs.authored and bs.class == s.class then
                front = front + 1
              else
                break
              end
            end
            local row = math.min(ty, front - math.floor(h / 8))
            if row < north then
              local above = S.shapeAt[K(tx, north - 1)]
              row = (above and above.authored and above.art == "upright")
                    and (north - 1) or north
            end
            local cap = S.shapeAt[K(tx, row)]
            topTile = cap.cap or S.tileAt[K(tx, row)]
            if row < ty and s.class == "counter" and cap.counterCap then topTile = cap.counterCap end
          end
          topQuad(x0, z0, h, topTile,
                  s.art == "upright" and VOLUME_TOP_SHADE or 1,
                  (s.class == "water") and waterPush or nil)
        end

        for _, side in ipairs(SIDES) do
          local nh = heightAt(tx + side[1], ty + side[2])
          if nh < h then
            local d = side[3]
            local lat = LATERAL[d]
            local hl = lat and heightAt(tx + lat[1], ty + lat[2]) or 0
            local hr = lat and heightAt(tx + lat[3], ty + lat[4]) or 0
            for band = math.floor(nh / 8), math.ceil(h / 8) - 1 do
              local y0 = math.max(nh, band * 8)
              local y1 = math.min(h, band * 8 + 8)
              if y1 > y0 then
                local src, shade = tile, Voxel3D.FACE_SHADE[d]
                if run then
                  if d == 6 then
                    src = map:tileAt(tx, math.min(run.front,
                                                  run.north + band))
                  else
                    src = map:tileAt(tx, math.max(run.north,
                                                  run.front - band))
                  end
                  if d == 5 then shade = 1 end
                elseif s.art == "upright" then
                  if d == 5 then shade = 1 end
                  local front = ty
                  while front < ty + 6 do
                    local fs2 = S.shapeAt[K(tx, front + 1)]
                    if fs2 and fs2.authored and fs2.class == s.class then
                      front = front + 1
                    else
                      break
                    end
                  end
                  local fk = K(tx, front - band)
                  local fs = S.shapeAt[fk]
                  if fs and fs.authored and fs.class == s.class then
                    src = d ~= 5 and fs.cap or S.tileAt[fk]
                  end
                end
                sideQuad(d, x0, z0, y0, y1, src,
                         (band * 8 + 8) - y1, (band * 8 + 8) - y0,
                         sideShades(hl, hr, y0, y1, y0 <= nh, shade))
              end
            end
          end
        end
      end
      end
    end
  end

  local bw, bh = tw * 8, th * 8
  local function outsideReach(x0, z0, x1, z1)
    return x1 <= -reach or x0 >= bw + reach or z1 <= -reach or z0 >= bh + reach
  end
  local function keepQuad(x0, z0, x1, z1)
    local overBody = x1 > 0 and x0 < bw and z1 > 0 and z0 < bh
    if bodyOnly then return overBody end
    if outsideReach(x0, z0, x1, z1) then return false end
    if ringOnly then
      return not overBody and not maskedClosed(x0, z0, x1, z1)
    end
    return overBody or not maskedClosed(x0, z0, x1, z1)
  end

  local function outwardOnEdge(q, x0, z0, x1, z1)
    if z0 == z1 and (z0 == 0 or z0 == bh) and x1 > 0 and x0 < bw then
      local nz = (q[2][1] - q[1][1]) * (q[3][2] - q[1][2])
                 - (q[2][2] - q[1][2]) * (q[3][1] - q[1][1])
      return (z0 == bh and nz > 0) or (z0 == 0 and nz < 0)
    end
    if x0 == x1 and (x0 == 0 or x0 == bw) and z1 > 0 and z0 < bh then
      local nx = (q[2][2] - q[1][2]) * (q[3][3] - q[1][3])
                 - (q[2][3] - q[1][3]) * (q[3][2] - q[1][2])
      return (x0 == bw and nx > 0) or (x0 == 0 and nx < 0)
    end
    return false
  end

  local scUV = { { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }
  local scObject = { { 0, 0, 0 }, { 0, 0, 0 },
                     { 0, 0, 0 }, { 0, 0, 0 } }
  local function quadUV(q)
    if q.uv then return q.uv end
    for i = 1, 4 do
      scUV[i][1], scUV[i][2] = q.u, q.v
    end
    return scUV
  end

  local pushRaw = sink.pushRaw
  local mmin, mmax, abs = math.min, math.max, math.abs
  local function clip(p, d, at, low)
    local out, n = {}, 0
    for i = 0, 3 do
      local j = (i + 1) % 4
      local ci, cj = p[i * 5 + d], p[j * 5 + d]
      if (low and ci <= at) or (not low and ci >= at) then
        for f = 1, 5 do out[n + f] = p[i * 5 + f] end
        n = n + 5
      end
      if (ci - at) * (cj - at) < 0 then
        local t = (at - ci) / (cj - ci)
        for f = 1, 5 do
          local va = p[i * 5 + f]
          out[n + f] = va + (p[j * 5 + f] - va) * t
        end
        n = n + 5
      end
    end
    return n == 20 and out or nil
  end

  local LINES = { { 1, 0 }, { 1, bw }, { 3, 0 }, { 3, bh } }
  local function pieces(p)
    local list = { p }
    for _, line in ipairs(LINES) do
      local d, at = line[1], line[2]
      local nextList = {}
      for _, piece in ipairs(list) do
        local lo, hi = math.huge, -math.huge
        for i = 0, 3 do
          local c = piece[i * 5 + d]
          if c < lo then lo = c end
          if c > hi then hi = c end
        end
        local a, b = nil, nil
        if lo < at and hi > at then
          a, b = clip(piece, d, at, true), clip(piece, d, at, false)
        end
        if a and b then
          nextList[#nextList + 1] = a
          nextList[#nextList + 1] = b
        else
          nextList[#nextList + 1] = piece
        end
      end
      list = nextList
    end
    return list
  end

  local function shadeAt(sh, y)
    if y >= AO_RISE then return sh end
    local t = y / AO_RISE
    return sh * (t >= 1 and 1 or (1 - AO_GROUND * (1 - t)))
  end

  local piece = {}
  local function groupPiece(p, sh, neg, exterior)
    local x0, x1 = mmin(p[1], p[6], p[11], p[16]), mmax(p[1], p[6], p[11], p[16])
    local z0, z1 = mmin(p[3], p[8], p[13], p[18]), mmax(p[3], p[8], p[13], p[18])
    if exterior or (not ringOnly and not outsideReach(x0, z0, x1, z1))
       or keepQuad(x0, z0, x1, z1) then
      local s1, s2, s3, s4 = sh, sh, sh, sh
      if mmin(p[2], p[7], p[12], p[17]) < AO_RISE then
        s1, s2 = shadeAt(sh, p[2]), shadeAt(sh, p[7])
        s3, s4 = shadeAt(sh, p[12]), shadeAt(sh, p[17])
      end
      if neg then
        s1, s2, s3, s4 = -abs(s1), -abs(s2), -abs(s3), -abs(s4)
      end
      pushRaw(p[1], p[2], p[3], p[6], p[7], p[8], p[11], p[12], p[13],
              p[16], p[17], p[18], p[4], p[5], p[9], p[10], p[14], p[15],
              p[19], p[20], s1, s2, s3, s4)
    end
  end

  local function groupQuads(q)
    local m, mx, mz, enterable = q.group, q.mx, q.mz, q.enterable
    local k = 0
    for _ = 1, m.n do
      Budget.tick()
      local p = piece
      for c = 0, 3 do
        local o = k + c * 3
        p[c * 5 + 1], p[c * 5 + 2], p[c * 5 + 3] = m[o + 1] + mx, m[o + 2], m[o + 3] + mz
        p[c * 5 + 4], p[c * 5 + 5] = m[k + 13 + c * 2], m[k + 14 + c * 2]
      end
      local sh, neg = m[k + 21], enterable and m[k + 22] == 1
      local x0, x1 = mmin(p[1], p[6], p[11], p[16]), mmax(p[1], p[6], p[11], p[16])
      local z0, z1 = mmin(p[3], p[8], p[13], p[18]), mmax(p[3], p[8], p[13], p[18])
      if q.exterior then
        groupPiece(p, sh, neg, true)
      elseif (x0 < 0 and x1 > 0) or (x0 < bw and x1 > bw)
         or (z0 < 0 and z1 > 0) or (z0 < bh and z1 > bh) then
        local copy = {}
        for f = 1, 20 do copy[f] = p[f] end
        for _, part in ipairs(pieces(copy)) do groupPiece(part, sh, neg) end
      else
        groupPiece(p, sh, neg)
      end
      k = k + 22
    end
  end

  if ringOnly then
    for _, q in ipairs(S.objectQuads) do
      if q.group and not q.exterior then groupQuads(q) end
    end
    local index = {}
    for _, st in ipairs(S.roundStamps or {}) do
      local mx, mz = st.mx, st.mz
      if not (mx >= 0 and mx <= bw and mz >= 0 and mz <= bh) then
        addIndex(index, math.floor(mx / 8), math.floor(mz / 8),
                 { cx = mx, cz = mz, it = st })
      end
    end
    local pushOffset = sink.pushOffset
    GeometryBuilder.ringWalk(map, masks, r, index, function(st, dx, dz)
      for _, q in ipairs(st.quads) do
        pushOffset(q, st.mx + dx, st.mz + dz, quadUV(q), groundShades(q, q.shade))
      end
    end)
    return
  end

  local facadeShade = { 0, 0, 0, 0 }
  for _, q in ipairs(S.objectQuads) do
   if q.group then
    groupQuads(q)
   else
    Budget.tick()
    local drawQ = q
    if q.localQ then
      local source = q.localQ
      local ox, oz = q.offsetX, q.offsetZ
      for i = 1, 4 do
        local c, d = source[i], scObject[i]
        d[1], d[2], d[3] = c[1] + ox, c[2], c[3] + oz
      end
      drawQ = scObject
    end
    local x0 = math.min(drawQ[1][1], drawQ[2][1], drawQ[3][1], drawQ[4][1])
    local x1 = math.max(drawQ[1][1], drawQ[2][1], drawQ[3][1], drawQ[4][1])
    local z0 = math.min(drawQ[1][3], drawQ[2][3], drawQ[3][3], drawQ[4][3])
    local z1 = math.max(drawQ[1][3], drawQ[2][3], drawQ[3][3], drawQ[4][3])
    if (not ringOnly and not outsideReach(x0, z0, x1, z1)
        and (q.own or outwardOnEdge(drawQ, x0, z0, x1, z1)))
       or keepQuad(x0, z0, x1, z1) then
      local shades = groundShades(q, q.shade)
      if q.facade then
        if type(shades) == "table" then
          for i = 1, 4 do facadeShade[i] = -math.abs(shades[i]) end
          shades = facadeShade
        else
          shades = -math.abs(shades)
        end
      end
      push(drawQ, quadUV(q), shades)
    end
   end
  end

  for _, st in ipairs(S.roundStamps or {}) do
    local mx, mz = st.mx, st.mz
    local skipAll
    if bodyOnly then
      local centreInBody = mx >= 0 and mx <= bw and mz >= 0 and mz <= bh
      skipAll = not centreInBody
    elseif ringOnly then
      local centreInBody = mx >= 0 and mx <= bw and mz >= 0 and mz <= bh
      local centreInMask = false
      if masks then
        for _, mk in ipairs(masks) do
          if mx >= mk[1] and mx <= mk[3] and mz >= mk[2] and mz <= mk[4] then
            centreInMask = true
            break
          end
        end
      end
      skipAll = centreInBody or centreInMask
                or outsideReach(mx, mz, mx, mz)
    else
      local centreInMask = false
      if masks then
        for _, mk in ipairs(masks) do
          if mx >= mk[1] and mx <= mk[3] and mz >= mk[2] and mz <= mk[4] then
            centreInMask = true
            break
          end
        end
      end
      skipAll = centreInMask or outsideReach(mx, mz, mx, mz)
    end
    if not skipAll then
      local pushOffset = sink.pushOffset
      for _, q in ipairs(st.quads) do
        Budget.tick()
        pushOffset(q, mx, mz, quadUV(q), groundShades(q, q.shade))
      end
    end
  end
end

local listUV = { {}, {}, {}, {} }

function GeometryBuilder.pushList(sink, list)
  local push = sink.push
  for _, q in ipairs(list or {}) do
    if q.group then
      VoxAssets.placeInto(sink, q.group, q.ox, q.oy, q.oz, q.scale, q.rotation,
                          q.width, q.depth, q.pitch, q.height)
    else
      local uv = q.uv
      if not uv then
        for i = 1, 4 do listUV[i][1], listUV[i][2] = q.u, q.v end
        uv = listUV
      end
      push(q, uv, q.shade)
    end
  end
end

function GeometryBuilder.buildRecords(map, masks, border, progress)
  local records = { figures = {} }
  local shown = 0
  local function report(f)
    if progress and (f >= 0.5 or f >= shown + 0.02) then
      shown = f
      progress(f)
    end
  end
  local ok, err = pcall(function()
    report(0.05)
    Structures.progress = function(f) report(0.05 + 0.45 * f) end
    local S = Structures.forMap(map)
    Structures.progress = nil
    report(0.5)
    local body, bodyWater = GeometryStream.newSink(true), GeometryStream.newSink(true)
    GeometryBuilder.emit(map, "body", nil, body, bodyWater, border)
    records.body, records.bodyWater = body.finish(), bodyWater.finish()
    report(0.7)
    local ring, ringWater = GeometryStream.newSink(true), GeometryStream.newSink(true)
    GeometryBuilder.emit(map, "ring", masks, ring, ringWater, border)
    records.ring, records.ringWater = ring.finish(), ringWater.finish()
    report(0.8)
    for slot, list in pairs({ grass = S.grassQuads, flowers = S.flowerQuads,
                              vox = S.voxQuads }) do
      local sink = GeometryStream.newSink(true)
      GeometryBuilder.pushList(sink, list)
      records[slot] = sink.finish()
    end
    local index = {}
    for _, q in ipairs(S.ringVox or {}) do
      addIndex(index, q.ax, q.ay, { cx = q.ox + 8, cz = q.oz + 8, it = q })
    end
    local ringVox = GeometryStream.newSink(true)
    GeometryBuilder.ringWalk(map, masks, border, index, function(q, dx, dz)
      VoxAssets.placeInto(ringVox, q.group, q.ox + dx, q.oy, q.oz + dz, q.scale,
                          q.rotation, q.width, q.depth, q.pitch, q.height)
    end)
    records.ringVox = ringVox.finish()
    report(0.95)
    for _, f in ipairs(S.figures or {}) do
      local sink = GeometryStream.newSink(false)
      sink.pushQuads(f.quads)
      local rec = sink.finish()
      if rec then
        records.figures[#records.figures + 1] = {
          rec = rec, wx = f.wx, wz = f.wz, y = f.y, w = math.max(0, rec.max[1]) }
      end
    end
  end)
  Structures.progress = nil
  Structures.release(map.id)
  if not ok then
    GeometryStream.releaseRecords(records)
    error(err, 0)
  end
  return records
end

return GeometryBuilder
