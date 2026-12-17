
local V = ...
local VoxAssets = V.require("VoxAssets")
local TileShape = V.require("TileShape")

local Budget = V.require("BuildBudget")
local GridKey = V.require("GridKey")

local Buildings = {}

local WHITE, GREY, DARK, BLACK = 0, 1, 2, 3

local RECESS_MAX = 24

local SHADE = { top = 0.95, south = 1.0, north = 0.68,
                side = 0.78, bottom = 0.5 }

local CELL = 8

local newTable
do
  local ok, tnew = pcall(require, "table.new")
  newTable = ok and tnew or function() return {} end
end

local function shadeOf(r, g, b, a)
  if a == 0 then return WHITE end
  local v = math.min(r, g, b)
  if v <= 0.25 then return BLACK end
  if v <= 0.55 then return DARK end
  if v <= 0.85 then return GREY end
  return WHITE
end

local spec = nil
local function profile()
  if spec == nil then
    local ok, s = pcall(V.data, "voxel_heights")
    spec = (ok and type(s) == "table") and s or false
  end
  return spec or nil
end

local models = {}
local modelQuads = 0
local modelClock = 0
Buildings.MODEL_QUADS = 16384
Buildings.AO_RISE = 6
Buildings.FACADE_THRESHOLD = (SHADE.north + SHADE.south) * 0.5

local function trimModels(budget)
  while modelQuads > budget do
    local oldKey, oldUse = nil, math.huge
    for key, m in pairs(models) do
      if m.used < oldUse then oldKey, oldUse = key, m.used end
    end
    if not oldKey then break end
    modelQuads = modelQuads - (models[oldKey].n or 0)
    models[oldKey] = nil
  end
end


local function read(t, data, perRow)
  local tiles = t.tiles
  if t.topRows or t.bottomRows then
    tiles = {}
    for _, row in ipairs(t.topRows or {}) do tiles[#tiles + 1] = row end
    for _, row in ipairs(t.tiles) do tiles[#tiles + 1] = row end
    for _, row in ipairs(t.bottomRows or {}) do tiles[#tiles + 1] = row end
  end
  local bh, bw = #tiles, #t.tiles[1]
  local W, H = bw * 8, bh * 8
  local col, ax, ay = {}, {}, {}
  local sampled = {}
  local atlasStride = perRow * 8
  for sy = 0, H - 1 do
    Budget.tick()
    local row = tiles[math.floor(sy / 8) + 1]
    local syInTile = sy % 8
    local rowBase = sy * W
    for sx = 0, W - 1 do
      local tile = row[math.floor(sx / 8) + 1]
      local px = (tile % perRow) * 8 + sx % 8
      local py = math.floor(tile / perRow) * 8 + syInTile
      local i = rowBase + sx
      ax[i], ay[i] = px, py
      local sampleKey = py * atlasStride + px
      local shade = sampled[sampleKey]
      if shade == nil then
        local r, g, b, a = data:getPixel(px, py)
        shade = shadeOf(r, g, b, a)
        sampled[sampleKey] = shade
      end
      col[i] = shade
    end
  end

  local outside = {}
  local queue, n = {}, 0
  local function seed(x, y)
    local i = y * W + x
    if not outside[i] and col[i] <= GREY then
      outside[i] = true
      n = n + 1
      queue[n] = i
    end
  end
  local seal = t.seal or ""
  local function sealed(side) return string.find(seal, side, 1, true) ~= nil end
  for x = 0, W - 1 do
    if not sealed("n") then seed(x, 0) end
    if not sealed("s") then seed(x, H - 1) end
  end
  for y = 0, H - 1 do
    if not sealed("w") then seed(0, y) end
    if not sealed("e") then seed(W - 1, y) end
  end
  while n > 0 do
    Budget.tick()
    local i = queue[n]
    n = n - 1
    local x, y = i % W, math.floor(i / W)
    if x + 1 < W then seed(x + 1, y) end
    if x > 0 then seed(x - 1, y) end
    if y + 1 < H then seed(x, y + 1) end
    if y > 0 then seed(x, y - 1) end
  end

  local inside = {}
  for i = 0, W * H - 1 do inside[i] = not outside[i] end

  if t.scrub then
    local function inRect(x, y)
      for _, r in ipairs(t.scrub) do
        if x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4] then
          return true
        end
      end
      return false
    end
    local donor = nil
    for i = 0, W * H - 1 do
      if col[i] == GREY and inside[i]
         and not inRect(i % W, math.floor(i / W)) then
        donor = i
        break
      end
    end
    for i = 0, W * H - 1 do
      if inRect(i % W, math.floor(i / W)) then
        col[i] = GREY
        ax[i], ay[i] = ax[donor], ay[donor]
        inside[i] = true
      end
    end
  end
  return { W = W, H = H, col = col, ax = ax, ay = ay, inside = inside }
end


local function measure(sp, t)
  local W, H = sp.W, sp.H
  local roofRows = t.roofRows

  local top = {}
  for x = 0, W - 1 do
    Budget.tick()
    local r = roofRows
    local rowBase = x
    for y = 0, roofRows - 1 do
      if sp.inside[rowBase] then r = y break end
      rowBase = rowBase + W
    end
    top[x] = r
  end

  local surfaceTop = {}
  for x = 0, W - 1 do
    local y = top[x]
    local rowBase = y * W + x
    while y < roofRows and sp.inside[rowBase]
        and sp.col[rowBase] == BLACK do
      y = y + 1
      rowBase = rowBase + W
    end
    if y < roofRows and sp.inside[rowBase] then
      surfaceTop[x] = y
    else
      surfaceTop[x] = top[x]
    end
  end

  local ground = roofRows
  for sy = H - 1, roofRows, -1 do
    Budget.tick()
    local drawn = false
    local rowBase = sy * W
    for sx = 0, W - 1 do
      if sp.inside[rowBase + sx] then drawn = true break end
    end
    if drawn then
      ground = sy + 1
      break
    end
  end

  local wallH = ground - roofRows
  local ytop = wallH - 1 + t.slab

  local interior = {}
  for sy = roofRows, H - 1 do
    local rowBase = sy * W
    for sx = 0, W - 1 do
      local i = rowBase + sx
      local src = i
      if sp.inside[i] and sp.col[i] == BLACK then
        local step = sx < W / 2 and 1 or -1
        for d = 1, 3 do
          local nx = sx + step * d
          if nx >= 0 and nx < W then
            local ni = sy * W + nx
            if sp.inside[ni] and sp.col[ni] ~= BLACK then
              src = ni
              break
            end
          end
        end
      end
      interior[i] = src
    end
  end

  local recess, seen = {}, {}
  for sy = roofRows, H - 1 do
    for sx = 0, W - 1 do
      local i0 = sy * W + sx
      if not seen[i0] and sp.inside[i0] and sp.col[i0] ~= BLACK then
        local cells, stack = {}, { i0 }
        seen[i0] = true
        local x0, x1, y0, y1 = sx, sx, sy, sy
        local function step(nx, ny)
          if nx < 0 or nx >= W or ny < roofRows or ny >= H then return end
          local ni = ny * W + nx
          if not seen[ni] and sp.inside[ni] and sp.col[ni] ~= BLACK then
            seen[ni] = true
            stack[#stack + 1] = ni
          end
        end
        while #stack > 0 do
          local i = table.remove(stack)
          cells[#cells + 1] = i
          local cx, cy = i % W, math.floor(i / W)
          if cx < x0 then x0 = cx end
          if cx > x1 then x1 = cx end
          if cy < y0 then y0 = cy end
          if cy > y1 then y1 = cy end
          step(cx + 1, cy)
          step(cx - 1, cy)
          step(cx, cy + 1)
          step(cx, cy - 1)
        end
        if x1 - x0 < RECESS_MAX and y1 - y0 < RECESS_MAX then
          for _, i in ipairs(cells) do recess[i] = true end
        end
      end
    end
  end

  if t.panes == false then recess = {} end

  local shadeTexel = {}
  local pixelCount = sp.W * sp.H
  for i = 0, pixelCount - 1 do
    if sp.inside[i] and not shadeTexel[sp.col[i]] then
      shadeTexel[sp.col[i]] = i
    end
  end
  for s = WHITE, BLACK do
    shadeTexel[s] = shadeTexel[s] or shadeTexel[BLACK] or 0
  end

  return { top = top, surfaceTop = surfaceTop, ytop = ytop,
           D = t.depthPx or ((t.depth or #t.tiles) * 8),
           ground = ground,
           recess = recess, interior = interior, shadeTexel = shadeTexel }
end


local function deskSetModel(sp, pr, t)
  local W, D = sp.W, pr.D
  local col, inside = sp.col, sp.inside
  local vox = {}
  local function key(x, y, z) return (y * D + z) * W + x end
  local function put(x, y, z, i) vox[key(x, y, z)] = i end

  local function interiorAt(sx, sy, lo, hi)
    local i = sy * W + sx
    if col[i] ~= BLACK then return sx end
    local step = sx < math.floor((lo + hi) / 2) and 1 or -1
    for d = 1, 3 do
      local nx = sx + step * d
      if nx >= lo and nx <= hi then
        local ni = sy * W + nx
        if inside[ni] and col[ni] ~= BLACK then return nx end
      end
    end
    return sx
  end

  local ytop = 0
  local function buildParts(plane)
    for _, p in ipairs(t.parts) do
      Budget.tick()
      local x0, x1 = p.x[1], p.x[2]
      if p.kind == "flat" then
        local r0 = p.rows[1]
        local z0 = p.z or r0
        local atY = p.at or plane
        local thick = p.thick or 1
        if atY > ytop then ytop = atY end
        for sy = r0, p.rows[2] do
          local z = z0 + (sy - r0)
          if z >= 0 and z < D then
            for sx = x0, x1 do
              if inside[sy * W + sx] then
                for y = math.max(0, atY - thick + 1), atY do
                  put(sx, y, z, sy * W + sx)
                end
              end
            end
          end
        end
      elseif p.kind == "box" then
        local r0, r1 = p.rows[1], p.rows[2]
        local c0 = p.cycle and p.cycle[1] or r1
        local c1 = p.cycle and p.cycle[2] or r1
        local pz = p.z or 0
        local pd = p.depth
        local top = pr.ground - 1 - r0
        local bot = p.base or (pr.ground - 1 - r1)
        local nTop, nBot = c0 - r0, r1 - c1
        if top > ytop then ytop = top end
        for y = bot, top do
          local k, j = top - y, y - bot
          local sy
          if k < nTop then
            sy = r0 + k
          elseif j < nBot then
            sy = r1 - j
          else
            sy = c0 + (k - nTop) % (c1 - c0 + 1)
          end
          for sx = x0, x1 do
            local i = sy * W + sx
            if inside[i] then
              local ix = interiorAt(sx, sy, x0, x1)
              for z = pz, pz + pd - 1 do
                if z >= 0 and z < D then
                  local px = (z == pz or z == pz + pd - 1) and sx or ix
                  put(sx, y, z, sy * W + px)
                end
              end
            end
          end
        end
      elseif p.kind == "iso" then
        local pr0, pr1 = p.rows[1], p.rows[2]
        local rx = math.floor((x1 - x0 + 1) / 2)
        local rz = math.floor(rx / 2)
        local plan = p.plan or rz
        local oy = pr1 - rz
        local h = oy - rz - pr0
        local ytp = plane + h
        if ytp > ytop then ytop = ytp end
        for sx = x0, x1 do
          local dx2 = 2 * sx - (x0 + x1)
          for dz = -plan, plan do
            local z = p.z + dz
            local d2 = math.abs(dx2) * plan + 2 * math.abs(dz) * rx
            if z >= 0 and z < D and d2 <= (2 * rx + 1) * plan then
              local dzs = math.floor((2 * dz * rz + plan) / (2 * plan))
              for y = 0, h do
                local sy = oy + dzs - y
                local i = sy * W + sx
                if sy >= pr0 and sy <= pr1 and inside[i] then
                  put(sx, plane + y, z, i)
                end
              end
            end
          end
        end
      else
        local tr0, tr1 = p.top[1], p.top[2] or p.top[1]
        local fr0, fr1 = p.facade[1], p.facade[2]
        local pd = p.depth
        local base = plane + (p.rise or 0)
        local pz = p.z or 0
        local ytp = base + (fr1 - fr0)
        if ytp > ytop then ytop = ytp end
        local ins = p.inset
        for sx = x0, x1 do
          for z = pz, pz + pd - 1 do
            local front = z == pz + pd - 1
            local sy
            if front then
              sy = fr0
            elseif p.stretch then
              sy = math.min(tr0 + math.floor((z - pz) * (tr1 - tr0 + 1)
                                             / (pd - 1)), tr1)
            else
              sy = math.min(tr0 + z - pz, tr1)
            end
            while sy <= tr1 and not inside[sy * W + sx] do sy = sy + 1 end
            local ok = sy <= tr1 or (front and inside[fr0 * W + sx])
            if ok and z >= 0 and z < D then
              put(sx, ytp, z, (front and fr0 or sy) * W + sx)
            end
          end
          for sy = fr0 + 1, fr1 do
            local y = base + (fr1 - sy)
            local i = sy * W + sx
            if inside[i] then
              local ix = interiorAt(sx, sy, x0, x1)
              for z = pz, pz + pd - 1 do
                if z >= 0 and z < D then
                  if z == pz + pd - 1 then
                    local sunk = ins and sx >= ins.x[1] and sx <= ins.x[2]
                                 and sy >= ins.rows[1] and sy <= ins.rows[2]
                    if not sunk and not pr.recess[i] then put(sx, y, z, i) end
                  elseif z == pz then
                    put(sx, y, z, i)
                  else
                    put(sx, y, z, sy * W + ix)
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  if t.tray then
    local tr = t.tray
    local top0 = tr.top[1]
    local fr0, fr1 = tr.front[1], tr.front[2]
    local bx0, bx1 = tr.x[1], tr.x[2]
    local ix0, ix1 = tr.inner[1], tr.inner[2]
    local floor = tr.floor or 0
    local plane = fr1 - fr0 + 1
    local lo, hi = top0 + 1, tr.top[2] - 1
    local span = math.max(1, D - 3)
    local function trayRow(z)
      if z == 0 then return top0 end
      if z == D - 1 then return fr0 end
      return lo + math.floor((z - 1) * (hi - lo) / span)
    end
    for sx = bx0, bx1 do
      Budget.tick()
      for z = 0, D - 1 do
        local hollow = sx >= ix0 and sx <= ix1 and z > 0 and z < D - 1
        for y = 0, (hollow and floor or plane - 1) do
          if hollow or y == plane - 1 then
            local i = trayRow(z) * W + sx
            if inside[i] then put(sx, y, z, i) end
          else
            local sy = fr1 - y
            local i = sy * W + sx
            if inside[i] then
              local px = (z == 0 or z == D - 1) and sx
                         or interiorAt(sx, sy, bx0, bx1)
              put(sx, y, z, sy * W + px)
            end
          end
        end
      end
    end
    if plane > ytop then ytop = plane end
    buildParts(plane)
    return { at = function(x, y, z)
               if x < 0 or x >= W or y < 0 or z < 0 or z >= D then
                 return nil
               end
               return vox[key(x, y, z)]
             end,
             W = W, ytop = ytop, zmin = 0, zmax = D - 1 }
  end

  if not t.desk then
    buildParts(0)
    return { at = function(x, y, z)
               if x < 0 or x >= W or y < 0 or z < 0 or z >= D then
                 return nil
               end
               return vox[key(x, y, z)]
             end,
             W = W, ytop = ytop, zmin = 0, zmax = D - 1 }
  end

  local f0, f1 = t.desk.fascia[1], t.desk.fascia[2]
  local b0, b1 = t.desk.base[1], t.desk.base[2]
  local plane = (b1 - b0 + 1) + (f1 - f0 + 1)

  local deskD = t.desk.depthPx or (t.desk.depth and t.desk.depth * 8) or D
  local dz0 = t.desk.z or 0
  local dz1 = dz0 + deskD - 1
  local deskG = b1 + 1
  local dx0 = t.desk.x and t.desk.x[1] or 0
  local dx1 = t.desk.x and t.desk.x[2] or W - 1

  if t.wall then
    local wl = t.wall
    local c0, c1 = wl.cycle[1], wl.cycle[2]
    local cn = c1 - c0 + 1
    local wx = wl.x or 0
    for y = 0, wl.h - 1 do
      Budget.tick()
      local sy = c0 + (wl.h - 1 - y) % cn
      for sx = 0, W - 1 do
        for z = 0, wl.depthPx - 1 do
          put(sx, y, z, sy * W + wx)
        end
      end
    end
  end

  for sy = b0, b1 do
    Budget.tick()
    local y = deskG - 1 - sy
    for sx = dx0, dx1 do
      if inside[sy * W + sx] then
        local ix = interiorAt(sx, sy, dx0, dx1)
        for z = dz0, dz1 do
          local px = (z == dz0 or z == dz1) and sx or ix
          put(sx, y, z, sy * W + px)
        end
      end
    end
  end
  for i in pairs(pr.recess) do
    local sy = math.floor(i / W)
    local sx = i % W
    if sy >= b0 and sy <= b1 and sx >= dx0 and sx <= dx1 then
      vox[key(sx, deskG - 1 - sy, dz1)] = nil
    end
  end

  for sy = f0, f1 do
    Budget.tick()
    local y = plane - 1 - (sy - f0)
    for sx = dx0, dx1 do
      for z = dz0, dz1 do put(sx, y, z, sy * W + sx) end
    end
  end

  if t.desk.top then
    local tr0, tr1 = t.desk.top[1], t.desk.top[2]
    for z = dz0, dz1 do
      Budget.tick()
      local sy = z == dz1 and f0 or math.min(tr0 + (z - dz0), tr1)
      for sx = dx0, dx1 do
        local px = sx
        for _, p in ipairs(t.parts) do
          local px0, px1 = p.x[1], p.x[2]
          local r0, r1
          if p.kind == "flat" or p.kind == "iso" or p.kind == "box" then
            r0, r1 = p.rows[1], p.rows[2]
          else
            r0, r1 = p.top[1], p.facade[2]
          end
          if sx >= px0 and sx <= px1 and sy >= r0 and sy <= r1 then
            px = (sx - px0 < px1 - sx) and (px0 - 1) or (px1 + 1)
            px = math.max(dx0, math.min(dx1, px))
            break
          end
        end
        put(sx, plane - 1, z, sy * W + px)
      end
    end
  else
    local field = t.desk.lid == "white" and WHITE or GREY
    for sx = dx0, dx1 do
      for z = dz0, dz1 do
        local shade = field
        if sx == dx0 or sx == dx1 or z == dz0 or z == dz1 then
          shade = BLACK
        elseif sx == dx0 + 1 or z == dz0 + 1 then
          shade = WHITE
        end
        put(sx, plane - 1, z, pr.shadeTexel[shade])
      end
    end
  end

  if plane > ytop then ytop = plane end
  buildParts(plane)

  return { at = function(x, y, z)
             if x < 0 or x >= W or y < 0 or z < 0 or z >= D then return nil end
             return vox[key(x, y, z)]
           end,
           W = W, ytop = ytop, zmin = 0, zmax = D - 1 }
end

local function model(sp, pr, t)
  if t.parts then return deskSetModel(sp, pr, t) end
  local W, D = sp.W, pr.D
  local slab, roofRows = t.slab, t.roofRows
  local top, ytop, ground = pr.top, pr.ytop, pr.ground
  local surfaceTop = pr.surfaceTop

  local x0d, x1d
  for x = 0, W - 1 do
    if top[x] < roofRows then
      x0d = x0d or x
      x1d = x
    end
  end
  local ledge0, ledge1 = nil, nil
  if t.ledge then ledge0, ledge1 = t.ledge[1], t.ledge[2] end

  local rz0, rz1 = 0, D - 1 + (t.frontEave or 0)
  local back, front = t.roofBack, t.roofFront
  local cyc0, cyc1 = t.roofCycle[1], t.roofCycle[2]
  local cycN = cyc1 - cyc0 + 1

  local strip = t.roofStrip
  local roofSy = {}
  for z = rz0, rz1 do
    Budget.tick()
    local df, db = z - rz0, rz1 - z
    if df < back then
      roofSy[z] = df
    elseif db < front then
      roofSy[z] = roofRows - 1 - db
    else
      roofSy[z] = cyc0 + (df - cyc0) % cycN
    end
  end

  local T = {}
  for x = 0, W - 1 do T[x] = ytop - top[x] end

  local function at(x, y, z)
    if x < 0 or x >= W then return nil end
    local tx = T[x]

    if top[x] < roofRows
        and y > tx - slab and y <= tx and z >= rz0 and z <= rz1 then
      if y == tx and x > x0d and x < x1d
          and (z > rz0 or t.joinBack) and (z < rz1 or t.bottomRows) then
        local sy = roofSy[z]
        if strip and x >= strip.left and x <= strip.right then
          x = strip.source + (x - strip.left) % CELL
        end
        if sy < surfaceTop[x] then sy = surfaceTop[x] end
        return sy * W + x
      end
      local outer = x == x0d or x == x1d or z == rz0 or z == rz1
      if not outer then return pr.shadeTexel[DARK] end
      if y == tx or y == tx - slab + 1 then return pr.shadeTexel[BLACK] end
      return pr.shadeTexel[DARK]
    end

    if top[x] < roofRows and y > tx - slab then return nil end

    if ledge0 and (z == -2 or z == -1 or z == D or z == D + 1) then
      local sy = ground - 1 - y
      if sy >= ledge0 and sy <= ledge1 and sp.inside[sy * W + x] then
        return sy * W + x
      end
      return nil
    end

    if z < 0 or z >= D then return nil end
    local sy = ground - 1 - y
    local i = sy * W + x
    if y == 0 and not sp.inside[i] and sy > 0 and sp.inside[i - W] then
      i = i - W
    end
    if not sp.inside[i] then return nil end
    if z == D - 1 then
      if pr.recess[i] then return nil end
      return i
    end
    if z == 0 then return i end
    return pr.interior[i]
  end

  local vary = {}
  if x0d and slab >= 1 then
    for x = x0d + 1, x1d - 1 do
      if top[x] < roofRows then
        local list = vary[T[x]]
        if not list then
          list = {}
          vary[T[x]] = list
        end
        list[#list + 1] = x
      end
    end
  end

  return { at = at, W = W, ytop = ytop,
           zmin = ledge0 and -2 or 0,
           zmax = math.max(rz1, ledge0 and (D + 1) or 0),
           zA = 1, zB = math.min(D - 2, rz1 - 1), vary = vary }
end


local function voxelise(m)
  local W = m.W
  local zmin, zmax, ytop = m.zmin, m.zmax, m.ytop
  local zn = zmax - zmin + 1
  local DZ = W + 2
  local DY = DZ * (zn + 2)
  local total = (ytop + 3) * DY
  local cell = newTable(total, 0)
  for i = 1, total do cell[i] = false end
  local at = m.at
  local voxels = 0
  local tz, ty, tx = {}, {}, {}
  local ZS, XS = zn + 1, W + 1
  local vary, zA, zB = m.vary, m.zA, m.zB
  local rowV, rowN, rowY0 = {}, 0, false
  for y = 0, ytop do
    Budget.tick()
    local cols = vary and vary[y]
    for z = zmin, zmax do
      local base = (y + 1) * DY + (z - zmin + 1) * DZ + 2
      if vary and z > zA and z <= zB then
        for x = 0, W - 1 do
          local v = rowV[x]
          if v then cell[base + x] = v end
        end
        if cols then
          for j = 1, #cols do
            local x = cols[j]
            local v = at(x, y, z)
            if v then cell[base + x] = v end
          end
        end
        voxels = voxels + rowN
        if rowY0 then ty[y * zn + (z - zmin) + 1] = true end
      else
        local zk = y * ZS + (z - zmin) + 1
        local yk = y * zn + (z - zmin) + 1
        local xk = y * XS + 1
        local left = false
        local rowZ, rowY = false, false
        local n = 0
        for x = 0, W - 1 do
          local v = at(x, y, z)
          rowV[x] = v or false
          local c = base + x
          local solid = false
          if v then
            cell[c] = v
            n = n + 1
            solid = true
          end
          if solid ~= left then tx[xk + x] = true end
          left = solid
          if not rowZ and solid ~= (cell[c - DZ] ~= false) then rowZ = true end
          if not rowY and solid ~= (cell[c - DY] ~= false) then rowY = true end
        end
        voxels = voxels + n
        rowN, rowY0 = n, rowY
        if left then tx[xk + W] = true end
        if rowZ then tz[zk] = true end
        if rowY then ty[yk] = true end
      end
    end
  end
  for y = 0, ytop do
    local last = (y + 1) * DY + (zmax - zmin + 1) * DZ + 2
    for x = 0, W - 1 do
      if cell[last + x] then
        tz[y * ZS + zn + 1] = true
        break
      end
    end
  end
  for z = zmin, zmax do
    local top = (ytop + 1) * DY + (z - zmin + 1) * DZ + 2
    for x = 0, W - 1 do
      if cell[top + x] then
        ty[(ytop + 1) * zn + (z - zmin) + 1] = true
        break
      end
    end
  end
  return cell, tx, ty, tz, voxels
end

local function emit(m, sp, atlasW, atlasH)
  local W = m.W
  local quads = { voxels = 0 }
  local zmin, zmax, ytop = m.zmin, m.zmax, m.ytop
  local zn = zmax - zmin + 1
  local DZ = W + 2
  local DY = DZ * (zn + 2)
  local ZS, XS = zn + 1, W + 1
  local cell, tx, ty, tz, voxels = voxelise(m)
  quads.voxels = voxels

  local ax, ay = sp.ax, sp.ay

  local nq, k = 0, 0
  local function put(x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4,
                     u1, v1, u2, v2, u3, v3, u4, v4, shade, facade)
    nq = nq + 1
    quads[k + 1], quads[k + 2], quads[k + 3] = x1, y1, z1
    quads[k + 4], quads[k + 5], quads[k + 6] = x2, y2, z2
    quads[k + 7], quads[k + 8], quads[k + 9] = x3, y3, z3
    quads[k + 10], quads[k + 11], quads[k + 12] = x4, y4, z4
    quads[k + 13], quads[k + 14], quads[k + 15], quads[k + 16] = u1, v1, u2, v2
    quads[k + 17], quads[k + 18], quads[k + 19], quads[k + 20] = u3, v3, u4, v4
    quads[k + 21], quads[k + 22] = shade, facade and 1 or 0
    k = k + 22
  end

  local function runX(c, x, off)
    local strip, n = nil, 1
    local cap = CELL - x % CELL
    while n < cap do
      local k = c + n
      local i = cell[k]
      if not i or cell[k + off] then break end
      local prev = cell[k - 1]
      if ay[i] ~= ay[prev] then break end
      local d = ax[i] - ax[prev]
      if d == 1 then
        if strip == false then break end
        strip = true
      elseif d == 0 then
        if strip == true then break end
        strip = false
      else
        break
      end
      n = n + 1
    end
    return strip == true, n
  end

  local AO = Buildings.AO_RISE
  local oN, oStrip, oAx, oAyF, oAyL, oDy, oB0, oB1 = {}, {}, {}, {}, {}, {}, {}, {}
  local plane, dir, shade = 0, 1, 1
  local want, kink, flush = -1, true, nil
  local active, nActive = {}, 0

  local function run(a, n, strip, i, b)
    local open = oB1[a]
    if open == b and oN[a] == n and oStrip[a] == strip and oAx[a] == ax[i]
       and not (kink and oB0[a] < AO and b + 1 > AO) then
      local dy = ay[i] - oAyL[a]
      local was = oDy[a]
      if (was == nil and (dy == 0 or dy == want)) or dy == was then
        oDy[a], oAyL[a], oB1[a] = dy, ay[i], b + 1
        return
      end
    end
    if open then
      flush(a)
    else
      nActive = nActive + 1
      active[nActive] = a
    end
    oN[a], oStrip[a], oAx[a] = n, strip, ax[i]
    oAyF[a], oAyL[a], oDy[a] = ay[i], ay[i], nil
    oB0[a], oB1[a] = b, b + 1
  end

  local function endRow(b)
    local keep = 0
    for j = 1, nActive do
      local a = active[j]
      if oB1[a] == b + 1 then
        keep = keep + 1
        active[keep] = a
      else
        flush(a)
      end
    end
    for j = keep + 1, nActive do active[j] = nil end
    nActive = keep
  end

  local function endPlane()
    for j = 1, nActive do
      flush(active[j])
      active[j] = nil
    end
    nActive = 0
  end

  local function uSpan(a)
    local x0 = oAx[a]
    local x1 = oStrip[a] and (x0 + oN[a]) or (x0 + 1)
    return (x0 + 0.05) / atlasW, (x1 - 0.05) / atlasW
  end

  local function flushZ(a)
    local n, y0, y1 = oN[a], oB0[a], oB1[a]
    local u0, u1 = uSpan(a)
    local vB, vT = (oAyF[a] + 1 - 0.05) / atlasH, (oAyL[a] + 0.05) / atlasH
    if dir == 1 then
      put(a, y0, plane, a + n, y0, plane, a + n, y1, plane, a, y1, plane,
          u0, vB, u1, vB, u1, vT, u0, vT, shade, true)
    else
      put(a + n, y0, plane, a, y0, plane, a, y1, plane, a + n, y1, plane,
          u1, vB, u0, vB, u0, vT, u1, vT, shade)
    end
    oB1[a] = nil
  end

  local function flushY(a)
    local n, z0, z1 = oN[a], oB0[a], oB1[a]
    local u0, u1 = uSpan(a)
    local vF, vL = (oAyF[a] + 0.05) / atlasH, (oAyL[a] + 1 - 0.05) / atlasH
    if dir == 1 then
      put(a, plane, z0, a + n, plane, z0, a + n, plane, z1, a, plane, z1,
          u0, vF, u1, vF, u1, vL, u0, vL, shade)
    else
      put(a, plane, z1, a + n, plane, z1, a + n, plane, z0, a, plane, z0,
          u0, vL, u1, vL, u1, vF, u0, vF, shade)
    end
    oB1[a] = nil
  end

  local function flushX(a)
    local n, y0, y1 = oN[a], oB0[a], oB1[a]
    local u0, u1 = uSpan(a)
    local vB, vT = (oAyF[a] + 1 - 0.05) / atlasH, (oAyL[a] + 0.05) / atlasH
    if dir == 1 then
      put(plane, y0, a + n, plane, y0, a, plane, y1, a, plane, y1, a + n,
          u0, vB, u1, vB, u1, vT, u0, vT, shade)
    else
      put(plane, y0, a, plane, y0, a + n, plane, y1, a + n, plane, y1, a,
          u0, vB, u1, vB, u1, vT, u0, vT, shade)
    end
    oB1[a] = nil
  end

  flush, want, kink = flushZ, -1, true
  for pass = 1, 2 do
    local d = pass == 1 and 1 or -1
    dir = d
    shade = d == 1 and SHADE.south or SHADE.north
    local off = d * DZ
    local shift = d == 1 and 2 or 1
    for z = zmin, zmax do
      plane = d == 1 and (z + 1) or z
      for y = 0, ytop do
        Budget.tick()
        if tz[y * ZS + (z - zmin) + shift] then
          local row = (y + 1) * DY + (z - zmin + 1) * DZ + 2
          local x = 0
          while x < W do
            local c = row + x
            local i = cell[c]
            if i and not cell[c + off] then
              local strip, n = runX(c, x, off)
              run(x, n, strip, i, y)
              x = x + n
            else
              x = x + 1
            end
          end
        end
        endRow(y)
      end
      endPlane()
    end
  end

  flush, want, kink = flushY, 1, false
  for pass = 1, 2 do
    local d = pass == 1 and 1 or -1
    dir = d
    shade = d == 1 and SHADE.top or SHADE.bottom
    local off = d * DY
    local shift = d == 1 and zn or 0
    for y = 0, ytop do
      Budget.tick()
      if not (d == -1 and y == 0) then
        plane = d == 1 and (y + 1) or y
        for z = zmin, zmax do
          if ty[y * zn + (z - zmin) + 1 + shift] then
            local row = (y + 1) * DY + (z - zmin + 1) * DZ + 2
            local x = 0
            while x < W do
              local c = row + x
              local i = cell[c]
              if i and not cell[c + off] then
                local strip, n = runX(c, x, off)
                run(x, n, strip, i, z)
                x = x + n
              else
                x = x + 1
              end
            end
          end
          endRow(z)
        end
        endPlane()
      end
    end
  end

  flush, want, kink = flushX, -1, true
  shade = SHADE.side
  for pass = 1, 2 do
    local d = pass == 1 and 1 or -1
    dir = d
    local shift = d == 1 and 2 or 1
    for x = 0, W - 1 do
      Budget.tick()
      plane = d == 1 and (x + 1) or x
      for y = 0, ytop do
        if tx[y * XS + x + shift] then
          local col = (y + 1) * DY + x + 2 - zmin * DZ + DZ
          local z = zmin
          while z <= zmax do
            local c = col + z * DZ
            local i = cell[c]
            if i and not cell[c + d] then
              local n, cap = 1, CELL - z % CELL
              while n < cap and z + n <= zmax do
                local k = c + n * DZ
                if cell[k] ~= i or cell[k + d] then break end
                n = n + 1
              end
              run(z, n, false, i, y)
              z = z + n
            else
              z = z + 1
            end
          end
        end
        endRow(y)
      end
      endPlane()
    end
  end

  quads.n = nq
  return quads
end

local function matches(S, t, tx, ty)
  local tiles = t.tiles
  for r = 1, #tiles do
    local row = tiles[r]
    for c = 1, #row do
      if S.tileAt[GridKey.of(tx + c - 1, ty + r - 1)] ~= row[c] then
        return false
      end
    end
  end
  return true
end

local function mapMatches(t, map)
  local id = map and map.def and map.def.id or map and map.id
  if type(t.excludeMaps) == "table" then
    for _, excluded in ipairs(t.excludeMaps) do
      if excluded == id then return false end
    end
  end
  if type(t.maps) ~= "table" then return true end
  for _, allowed in ipairs(t.maps) do
    if allowed == id then return true end
  end
  return false
end

local function blockMatches(t, map, tx, ty)
  local included = type(t.blockIds) == "table"
  local excluded = type(t.excludeBlockIds) == "table"
  if not included and not excluded then return true end
  local bx, by = math.floor(tx / 4), math.floor(ty / 4)
  local block
  if map and type(map.blockAt) == "function" then
    block = map:blockAt(bx, by)
  else
    local def = map and map.def
    local blocks = def and def.blocks
    if type(blocks) == "table" and def.width and def.height then
      if bx < 0 or by < 0 or bx >= def.width or by >= def.height then
        block = def.borderBlock
      else
        block = blocks[by * def.width + bx + 1]
      end
    end
  end
  if block == nil then return not included end
  if included and not t.blockIds[block] then return false end
  if excluded and t.excludeBlockIds[block] then return false end

  local offset = t.blockOffset
  return not offset
      or (tx % 4 == offset[1] and ty % 4 == offset[2])
end

local footprints = setmetatable({}, { __mode = "k" })

function Buildings.footprints(map)
  local hit = footprints[map]
  if hit then return hit end
  local out = {}
  footprints[map] = out
  local s = profile()
  local list = s and s.buildings and (s.buildings[TileShape.key(map.tileset)] or s.buildings[map.tileset.id])
  if not list then return out end
  local w, h = map.def.width * 4, map.def.height * 4
  local anchors, grid, templates = {}, { tileAt = {} }, {}
  for _, t in ipairs(list) do
    if t.roofRows and t.roofRows > 0 and t.slab and t.mode ~= "defer" and mapMatches(t, map) then
      local first = t.tiles[1][1]
      anchors[first] = anchors[first] or {}
      templates[#templates + 1] = t
    end
  end
  if not next(anchors) then return out end
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local tile = map:tileAt(x, y)
      grid.tileAt[GridKey.of(x, y)] = tile
      local a = anchors[tile]
      if a then a[#a + 1], a[#a + 2] = x, y end
    end
  end
  for _, t in ipairs(templates) do
    local bw, bh = #t.tiles[1], #t.tiles
    local a = anchors[t.tiles[1][1]]
    for i = 1, #a, 2 do
      local x, y = a[i], a[i + 1]
      if x + bw <= w and y + bh <= h and blockMatches(t, map, x, y) and matches(grid, t, x, y) then
        local z = (y + bh - (t.depth or bh)) * 8
        local rows = bh + #(t.topRows or {}) + #(t.bottomRows or {})
        out[#out + 1] = { x0 = x * 8, x1 = (x + bw) * 8, y0 = 0.05,
          y1 = rows * 8 - t.roofRows + t.slab, z0 = z - (t.ledge and 2 or 0),
          baseZ = z, frontZ = z + (t.depthPx or (t.depth or bh) * 8),
          z1 = z + (t.depthPx or (t.depth or bh) * 8) + math.max(t.frontEave or 0, t.ledge and 2 or 0) }
        for r = y, y + bh - 1 do
          for c = x, x + bw - 1 do grid.tileAt[GridKey.of(c, r)] = nil end
        end
      end
    end
  end
  return out
end

local MODEL_TAG = "bm2"
local QUAD_WORDS = 22
local PACK_RUN = 64
local HEAD = "<c3I4I4"
local HEAD_BYTES = 11
local runFormats = {}

local function runFormat(k)
  local f = runFormats[k]
  if not f then
    f = "<" .. ("d"):rep(k)
    runFormats[k] = f
  end
  return f
end

local function encodeModel(m)
  local pack = love.data.pack
  local n = m.n or 0
  local count = n * QUAD_WORDS
  local parts = { pack("string", HEAD, MODEL_TAG, n, m.voxels or 0) }
  local unpackList = unpack or table.unpack
  for i = 1, count, PACK_RUN do
    local j = math.min(count, i + PACK_RUN - 1)
    parts[#parts + 1] = pack("string", runFormat(j - i + 1), unpackList(m, i, j))
  end
  return table.concat(parts)
end

local function decodeModel(blob)
  if type(blob) ~= "string" or #blob < HEAD_BYTES then return nil end
  local unpackData = love.data.unpack
  local ok, tag, n, voxels = pcall(unpackData, HEAD, blob)
  if not ok or tag ~= MODEL_TAG then return nil end
  local count = n * QUAD_WORDS
  if #blob ~= HEAD_BYTES + count * 8 then return nil end
  local m = newTable(count, 3)
  local pos = HEAD_BYTES + 1
  for i = 1, count, PACK_RUN do
    local k = math.min(count, i + PACK_RUN - 1) - i + 1
    local vals = { unpackData(runFormat(k), blob, pos) }
    for j = 1, k do m[i + j - 1] = vals[j] end
    pos = vals[k + 1]
  end
  m.voxels, m.n = voxels, n
  return m
end

local bodies = setmetatable({}, { __mode = "k" })

local function modelBody(t, perRow, atlasW, atlasH)
  local b = bodies[t]
  if not b then
    b = V.require("GeometrySnapshot").canonical(t)
    bodies[t] = b
  end
  return table.concat({ MODEL_TAG, tostring(perRow), tostring(atlasW), tostring(atlasH),
                        tostring(Buildings.AO_RISE), b }, "|")
end

function Buildings.build(S, map, data, perRow)
  local tileset = map.tileset
  local s = profile()
  local tid = (tileset and tileset.id) or (map.def and map.def.tileset)
  local list = s and s.buildings
    and (s.buildings[TileShape.key(tileset)] or s.buildings[tid])
  VoxAssets.preloadProfile()
  if not list then return end
  local voxMap = type(s.vox) == "table" and s.vox or {}

  local atlasW = tileset.imageWidth or 128
  local atlasH = tileset.imageHeight or 48
  local tw, th = map.def.width * 4, map.def.height * 4

  local m = S.margin or 0
  local anchors = {}
  for ty = -m, th + m - 1 do
    Budget.tick()
    for tx = -m, tw + m - 1 do
      local tile = S.tileAt[GridKey.of(tx, ty)]
      if tile ~= nil then
        local row = anchors[tile]
        if not row then
          row = {}
          anchors[tile] = row
        end
        row[#row + 1] = tx
        row[#row + 1] = ty
      end
    end
  end
  for index, t in ipairs(list) do
    if S.progress then S.progress(0.1 + 0.7 * index / #list) end
    if mapMatches(t, map) and type(t.tiles) == "table" and #t.tiles > 0 then
      local bh, bw = #t.tiles, #t.tiles[1]
      local first = t.tiles[1][1]
      local built = nil
      local candidates = anchors[first]
      if candidates then
        for n = 1, #candidates, 2 do
          Budget.tick()
          local tx, ty = candidates[n], candidates[n + 1]
          local inBody = tx >= 0 and ty >= 0 and tx <= tw - bw and ty <= th - bh
          local outside = tx + bw <= 0 or ty + bh <= 0 or tx >= tw or ty >= th
          local ringVox = outside and (t.vox or (t.id and voxMap[t.id])) and t.mode ~= "defer"
          if (inBody or ringVox) and tx <= tw + m - bw and ty <= th + m - bh then
            local free = true
            for r = 0, bh - 1 do
              for c = 0, bw - 1 do
                local ck = GridKey.of(tx + c, ty + r)
                if S.skip[ck] or (S.claimed and S.claimed[ck]) then
                  free = false
                  break
                end
              end
              if not free then break end
            end
            if free and blockMatches(t, map, tx, ty)
                and matches(S, t, tx, ty) then
              if t.mode == "defer" then
                if t.detectorRoofRows then
                  S.volumeHints = S.volumeHints or {}
                  for hr = 0, bh - 1 do
                    for hc = 0, bw - 1 do
                      local hk = GridKey.of(tx + hc, ty + hr)
                      if not S.volumeHints[hk] then
                        S.volumeHints[hk] = {
                          roofRows = t.detectorRoofRows,
                          template = t.id,
                        }
                      end
                    end
                  end
                end
              else
                local voxName = t.vox or (t.id and voxMap[t.id])
                local voxQuads = voxName
                  and (VoxAssets.quads(voxName, ringVox and "card" or nil))
                if voxName then
                  local okClass = true
                  if t.requireClass then
                    for r = 0, bh - 1 do
                      for c = 0, bw - 1 do
                        local s = S.shapeAt[GridKey.of(tx + c, ty + r)]
                        if not (s and s.class == t.requireClass) then
                          okClass = false
                          break
                        end
                      end
                      if not okClass then break end
                    end
                  end
                  if okClass and voxQuads and #voxQuads > 0 then
                    local off = t.voxOffset or {}
                    Buildings.stamp(S, map, nil, tx, ty, bw, bh, t)
                    local dest = ringVox and S.ringVox or S.voxQuads
                    if dest then
                      dest[#dest + 1] = { group = voxQuads,
                        ox = tx * 8 + (off[1] or 0), oy = off[2] or 0,
                        oz = ty * 8 + (off[3] or 0), scale = t.voxScale or 1,
                        ax = tx, ay = ty }
                    end
                  end
                elseif not built then
                  local key = tileset.id .. ":" .. index
                  local m = models[key]
                  if not m then
                    if t.claimOnly then
                      m = { n = 0 }
                    elseif data then
                      Budget.check()
                      local store = Buildings.store
                      local skey = store and store.key(modelBody(t, perRow, atlasW, atlasH))
                      local blob = skey and store.get(skey)
                      if blob then m = decodeModel(blob) end
                      if not m then
                        local sp = read(t, data, perRow)
                        local pr = measure(sp, t)
                        Budget.check()
                        m = emit(model(sp, pr, t), sp, atlasW, atlasH)
                        if skey then store.put(skey, encodeModel(m)) end
                      end
                    end
                    if m then
                      models[key] = m
                      modelQuads = modelQuads + m.n
                    end
                  end
                  if m then
                    modelClock = modelClock + 1
                    m.used = modelClock
                  end
                  built = m
                  if built then
                    Buildings.stamp(S, map, built, tx, ty, bw, bh, t)
                  end
                elseif built then
                  Buildings.stamp(S, map, built, tx, ty, bw, bh, t)
                end
              end
            end
          end
        end
      end
    end
  end
end

function Buildings.stamp(S, map, quads, tx, ty, bw, bh, t)
  local shape = { class = "building", h = (t and t.support) or 0,
                  art = "building", flat = false, authored = true }
  local keep = nil
  if t and t.keep then
    keep = {}
    for _, id in ipairs(t.keep) do keep[id] = true end
  end

  local votes, best, bestN = {}, nil, 0
  local order = {}
  local tw, th = S.tw or math.huge, S.th or math.huge
  local inner = tx + bw > 0 and ty + bh > 0 and tx < tw and ty < th
  local function vote(x, y)
    if inner and not (x >= 0 and y >= 0 and x < tw and y < th) then return end
    local k = GridKey.of(x, y)
    local ns = S.shapeAt[k]
    if ns and ns.flat and ns.class ~= "void" and ns.class ~= "water" then
      local tile = S.tileAt[k]
      if not votes[tile] then order[#order + 1] = tile end
      votes[tile] = (votes[tile] or 0) + 1
      if votes[tile] > bestN then best, bestN = tile, votes[tile] end
    end
  end
  for c = 0, bw - 1 do
    vote(tx + c, ty - 1)
    vote(tx + c, ty + bh)
  end
  for r = 0, bh - 1 do
    vote(tx - 1, ty + r)
    vote(tx + bw, ty + r)
  end
  local data = t and t.vox and VoxAssets.TREES and VoxAssets.TREES[t.vox] and S.pixels
  if data then
    local perRow = map.tileset.tilesPerRow or 16
    if not S.flatTiles then
      local seen, list = {}, {}
      for k, ns in pairs(S.shapeAt) do
        local tile = S.tileAt[k]
        if tile and ns.flat and ns.class ~= "void" and ns.class ~= "water"
           and not seen[tile] then
          seen[tile] = true
          list[#list + 1] = tile
        end
      end
      table.sort(list)
      S.flatTiles = list
    end
    local function px(tile, x, y)
      local r, g, b = data:getPixel((tile % perRow) * 8 + x, math.floor(tile / perRow) * 8 + y)
      return r, g, b
    end
    local samples = {}
    for _, c in ipairs({ { 0, 0, 0, 0 }, { bw - 1, 0, 6, 0 },
                         { 0, bh - 1, 0, 6 }, { bw - 1, bh - 1, 6, 6 } }) do
      local own = S.tileAt[GridKey.of(tx + c[1], ty + c[2])]
      if own then
        for dy = 0, 1 do
          for dx = 0, 1 do
            local x, y = c[3] + dx, c[4] + dy
            local r, g, b = px(own, x, y)
            samples[#samples + 1] = { x, y, r, g, b }
          end
        end
      end
    end
    local function score(cand)
      local sum = 0
      for _, sm in ipairs(samples) do
        local r, g, b = px(cand, sm[1], sm[2])
        sum = sum + (r - sm[3]) ^ 2 + (g - sm[4]) ^ 2 + (b - sm[5]) ^ 2
      end
      return sum
    end
    if #samples > 0 then
      local bestScore = best and score(best) or nil
      local function try(cand)
        local sc = score(cand)
        if not bestScore or sc < bestScore - 1e-9
           or (math.abs(sc - bestScore) <= 1e-9 and (votes[cand] or 0) > (votes[best] or 0)) then
          best, bestScore = cand, sc
        end
      end
      for _, cand in ipairs(order) do try(cand) end
      for _, cand in ipairs(S.flatTiles) do try(cand) end
    end
  end

  local exterior = S.outdoor and t and (t.roofRows or 0) > 0
  local rear = exterior and t.depth and t.depth < bh and bh - t.depth or 0
  local plinth = rear > 0 and { class = "building", h = 16, art = "building",
                                flat = false, authored = true } or nil
  local rearTile = rear > 0 and t.tiles and t.tiles[2] and t.tiles[2][2] or nil
  if rear > 0 then S.claimed = S.claimed or {} end
  for r = 0, bh - 1 do
    for c = 0, bw - 1 do
      local k = GridKey.of(tx + c, ty + r)
      if keep and keep[S.tileAt[k]] then
        S.ground[k] = best or false
      elseif r < rear then
        S.claimed[k] = true
        S.shapeAt[k] = plinth
        S.skip[k] = nil
        S.tileAt[k] = rearTile or S.tileAt[k]
        S.ground[k] = best or false
      else
        S.shapeAt[k] = shape
        S.skip[k] = true
        S.ground[k] = best or false
      end
    end
  end

  local enterable = false
  if S.outdoor and type(map.isDoorTileCell) == "function" then
    for cy = math.floor(ty / 2), math.floor((ty + bh - 1) / 2) do
      for cx = math.floor(tx / 2), math.floor((tx + bw - 1) / 2) do
        if map:isDoorTileCell(cx, cy) then enterable = true end
      end
    end
  end

  if quads and (quads.n or 0) > 0 then
    local out = S.objectQuads
    local z = ty + (exterior and t.depth and bh - t.depth or 0)
    out[#out + 1] = { group = quads, mx = tx * 8, mz = z * 8, enterable = enterable,
                      exterior = exterior }
  end
end

function Buildings.modelBodies(map)
  local tileset = map and map.tileset
  local s = profile()
  local tid = (tileset and tileset.id) or (map and map.def and map.def.tileset)
  local list = s and s.buildings
    and (s.buildings[TileShape.key(tileset)] or s.buildings[tid])
  if not (list and tileset) then return {} end
  local voxMap = type(s.vox) == "table" and s.vox or {}
  local perRow = tileset.tilesPerRow or 16
  local atlasW = tileset.imageWidth or 128
  local atlasH = tileset.imageHeight or 48
  local out = {}
  for _, t in ipairs(list) do
    if mapMatches(t, map) and type(t.tiles) == "table" and #t.tiles > 0
       and t.mode ~= "defer" and not t.claimOnly
       and not (t.vox or (t.id and voxMap[t.id])) then
      out[#out + 1] = modelBody(t, perRow, atlasW, atlasH)
    end
  end
  return out
end

Buildings._encodeModel = encodeModel
Buildings._decodeModel = decodeModel

function Buildings._model(sp, t)
  return model(sp, measure(sp, t), t)
end

Buildings._voxelise = voxelise

function Buildings.stats()
  local out = {}
  for key, m in pairs(models) do
    out[key] = { voxels = m.voxels, quads = m.n }
  end
  return out
end

function Buildings.diagnostics()
  return {}
end

function Buildings.trim(budget)
  trimModels(budget or Buildings.MODEL_QUADS)
end

function Buildings.invalidate()
  spec = nil
  bodies = setmetatable({}, { __mode = "k" })
  models, modelQuads = {}, 0
end

return Buildings
