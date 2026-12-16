local V = ...

local Windows = {}

Windows.FORMAT = 1
-- 3ds_port/scripts/voxel_windows.py:48
Windows.FRAME_SUM = 420
Windows.MIN_SIDE, Windows.MAX_SIDE = 2, 24
Windows.MIN_AREA, Windows.MAX_AREA = 4, 400
Windows.FILL = 0.80
Windows.SIDE_FRAMED = 0.70
Windows.SIDES_NEEDED = 3
Windows.MAX_ASPECT = 3.0
Windows.EDGE = 3
Windows.UPRIGHT = 0.35
Windows.MAX_DOTS = 0.08
Windows.STRONG_BLUE = 75
Windows.FLAT_SMALL = 64
Windows.ON_WALL = 0.5
Windows.GAP = 2

local floor, ceil, min, max, abs, sqrt = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt
local byte = string.byte

-- 3ds_port/scripts/voxel_windows.py:64
local function isGlass(r, g, b, a)
  return a >= 128 and r >= 90 and g > r and b > r + 12 and b >= g - 24 and r + g + b >= 330
end
Windows.isGlass = isGlass

-- 3ds_port/scripts/voxel_windows.py:70
function Windows.level(r, g, b)
  return min(255, 128 + floor((r + g + b) / 6))
end

local function frameLike(r, g, b, a)
  return a >= 128 and not isGlass(r, g, b, a) and r + g + b < Windows.FRAME_SUM
end

-- 3ds_port/scripts/voxel_windows.py:86
local function keepWindows(found, colourAt)
  local group = {}
  for i = 1, #found do group[i] = i end
  local function root(i)
    while group[i] ~= i do
      group[i] = group[group[i]]
      i = group[i]
    end
    return i
  end
  local gap = Windows.GAP
  for i = 1, #found do
    local a = found[i]
    for j = 1, i - 1 do
      local b = found[j]
      if a[1] - gap <= b[3] and b[1] - gap <= a[3] and a[2] - gap <= b[4] and b[2] - gap <= a[4] then
        group[root(i)] = root(j)
      end
    end
  end
  local members, order = {}, {}
  for i = 1, #found do
    local r = root(i)
    if not members[r] then members[r] = {} order[#order + 1] = r end
    local m = members[r]
    m[#m + 1] = i
  end
  local keep = {}
  for _, r in ipairs(order) do
    local ids = members[r]
    local seen, kinds, strong, area = {}, 0, false, 0
    for _, i in ipairs(ids) do
      local t = found[i][5]
      area = area + #t / 2
      for k = 1, #t, 2 do
        local cr, cg, cb = colourAt(t[k], t[k + 1])
        local c = (cr * 256 + cg) * 256 + cb
        if not seen[c] then
          seen[c] = true
          kinds = kinds + 1
          if cb - cr >= Windows.STRONG_BLUE then strong = true end
        end
      end
    end
    if kinds >= 2 or strong or area <= Windows.FLAT_SMALL then
      for _, i in ipairs(ids) do keep[#keep + 1] = found[i] end
    end
  end
  return keep
end

-- 3ds_port/scripts/voxel_windows.py:116
function Windows.panes(get, rx0, ry0, rx1, ry1, wall)
  local width, height = rx1 - rx0, ry1 - ry0
  if width <= 0 or height <= 0 then return {} end
  local R, G, Bc, A = {}, {}, {}, {}
  local bx0, by0, bx1, by1 = width, height, 0, 0
  local glass = {}
  for y = 0, height - 1 do
    for x = 0, width - 1 do
      local i = y * width + x
      local r, g, b, a = get(rx0 + x, ry0 + y)
      R[i], G[i], Bc[i], A[i] = r, g, b, a
      if a >= 128 then
        if x < bx0 then bx0 = x end
        if y < by0 then by0 = y end
        if x + 1 > bx1 then bx1 = x + 1 end
        if y + 1 > by1 then by1 = y + 1 end
      end
      glass[i] = isGlass(r, g, b, a)
    end
  end
  if bx1 <= bx0 then bx0, by0, bx1, by1 = 0, 0, width, height end
  local seen, found = {}, {}
  local EDGE = Windows.EDGE
  for start = 0, width * height - 1 do
    if glass[start] and not seen[start] then
      seen[start] = true
      local pending, np, texels, inside = { start }, 1, {}, {}
      local left, right, top, bottom = width, -1, height, -1
      while np > 0 do
        local index = pending[np]
        pending[np] = nil
        np = np - 1
        local x, y = index % width, floor(index / width)
        texels[#texels + 1] = x
        texels[#texels + 1] = y
        inside[index] = true
        if x < left then left = x end
        if x > right then right = x end
        if y < top then top = y end
        if y > bottom then bottom = y end
        if x > 0 and glass[index - 1] and not seen[index - 1] then seen[index - 1] = true np = np + 1 pending[np] = index - 1 end
        if x < width - 1 and glass[index + 1] and not seen[index + 1] then seen[index + 1] = true np = np + 1 pending[np] = index + 1 end
        if y > 0 and glass[index - width] and not seen[index - width] then seen[index - width] = true np = np + 1 pending[np] = index - width end
        if y < height - 1 and glass[index + width] and not seen[index + width] then seen[index + width] = true np = np + 1 pending[np] = index + width end
      end
      right, bottom = right + 1, bottom + 1
      local w, h, n = right - left, bottom - top, #texels / 2
      local ok = not (left < bx0 + EDGE or right > bx1 - EDGE)
      if ok then
        ok = not (w < Windows.MIN_SIDE or h < Windows.MIN_SIDE or w > Windows.MAX_SIDE or h > Windows.MAX_SIDE
          or n < Windows.MIN_AREA or n > Windows.MAX_AREA
          or max(w, h) >= Windows.MAX_ASPECT * min(w, h)
          or n < Windows.FILL * w * h)
      end
      if ok then
        local fr, tot = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
        for k = 1, #texels, 2 do
          local x, y = texels[k], texels[k + 1]
          for side = 1, 4 do
            local nx, ny = x, y
            if side == 1 then nx = x - 1 elseif side == 2 then nx = x + 1 elseif side == 3 then ny = y - 1 else ny = y + 1 end
            local inside_ = nx >= 0 and nx < width and ny >= 0 and ny < height
            local j = ny * width + nx
            if not (inside_ and inside[j]) then
              tot[side] = tot[side] + 1
              if inside_ and frameLike(R[j], G[j], Bc[j], A[j]) then fr[side] = fr[side] + 1 end
            end
          end
        end
        local framed = 0
        for side = 1, 4 do
          if tot[side] > 0 and fr[side] >= Windows.SIDE_FRAMED * tot[side] then framed = framed + 1 end
        end
        ok = framed >= Windows.SIDES_NEEDED
      end
      if ok then
        local dots = 0
        for k = 1, #texels, 2 do
          local x, y = texels[k], texels[k + 1]
          local i = y * width + x
          local r, g, b = R[i], G[i], Bc[i]
          local alone = true
          for side = 1, 4 do
            local nx, ny = x, y
            if side == 1 then nx = x - 1 elseif side == 2 then nx = x + 1 elseif side == 3 then ny = y - 1 else ny = y + 1 end
            local j = ny * width + nx
            if not (nx >= 0 and nx < width and inside[j]) or (R[j] == r and G[j] == g and Bc[j] == b) then
              alone = false
              break
            end
          end
          if alone then dots = dots + 1 end
        end
        ok = dots <= Windows.MAX_DOTS * n
      end
      if ok and wall then
        local on = 0
        for k = 1, #texels, 2 do
          if wall[(ry0 + texels[k + 1]) * 65536 + rx0 + texels[k]] then on = on + 1 end
        end
        ok = on >= Windows.ON_WALL * n
      end
      if ok then
        for k = 1, #texels, 2 do
          texels[k], texels[k + 1] = texels[k] + rx0, texels[k + 1] + ry0
        end
        found[#found + 1] = { left + rx0, top + ry0, right + rx0, bottom + ry0, texels }
      end
    end
  end
  return keepWindows(found, function(x, y)
    local i = (y - ry0) * width + (x - rx0)
    return R[i], G[i], Bc[i]
  end)
end

local function s16(s, o)
  local a, b = byte(s, o + 1, o + 2)
  local v = a + b * 256
  return v >= 32768 and v - 65536 or v
end

local function u16(s, o)
  local a, b = byte(s, o + 1, o + 2)
  return a + b * 256
end

-- 3ds_port/scripts/voxel_windows.py:197
local function upright(blob, mesh, ox, oy, PQ, UQ, wall, pw, ph)
  local px, py, pz, pu, pv = {}, {}, {}, {}, {}
  for i = 0, mesh.nv - 1 do
    local o = mesh.verts + i * 11
    px[i], py[i], pz[i] = s16(blob, o) / PQ, s16(blob, o + 2) / PQ, s16(blob, o + 4) / PQ
    pu[i], pv[i] = ox + s16(blob, o + 6) / UQ, oy + s16(blob, o + 8) / UQ
  end
  local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
  for i = 0, mesh.nv - 1 do
    if pu[i] < x0 then x0 = pu[i] end
    if pu[i] > x1 then x1 = pu[i] end
    if pv[i] < y0 then y0 = pv[i] end
    if pv[i] > y1 then y1 = pv[i] end
  end
  local function tri(a, b, c)
    local ux, uy, uz = px[b] - px[a], py[b] - py[a], pz[b] - pz[a]
    local vx, vy, vz = px[c] - px[a], py[c] - py[a], pz[c] - pz[a]
    local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    local len = sqrt(nx * nx + ny * ny + nz * nz)
    if len == 0 or abs(ny) / len >= Windows.UPRIGHT then return end
    local ax, ay, bx, by, cx, cy = pu[a], pv[a], pu[b], pv[b], pu[c], pv[c]
    local area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
    local lx, hx = max(0, floor(min(ax, bx, cx) + 1e-4)), min(pw, ceil(max(ax, bx, cx)))
    local ly, hy = max(0, floor(min(ay, by, cy) + 1e-4)), min(ph, ceil(max(ay, by, cy)))
    for y = ly, hy - 1 do
      for x = lx, hx - 1 do
        local hit = abs(area) < 1e-6
        if not hit then
          local qx, qy = x + 0.5, y + 0.5
          local d1 = (bx - ax) * (qy - ay) - (by - ay) * (qx - ax)
          local d2 = (cx - bx) * (qy - by) - (cy - by) * (qx - bx)
          local d3 = (ax - cx) * (qy - cy) - (ay - cy) * (qx - cx)
          hit = (d1 >= -1e-6 and d2 >= -1e-6 and d3 >= -1e-6) or (d1 <= 1e-6 and d2 <= 1e-6 and d3 <= 1e-6)
        end
        if hit then wall[y * 65536 + x] = true end
      end
    end
  end
  for q = 0, mesh.nq - 1 do
    local o = mesh.quads + q * 8
    local a, b, c, d = u16(blob, o), u16(blob, o + 2), u16(blob, o + 4), u16(blob, o + 6)
    tri(a, b, c)
    tri(a, c, d)
  end
  for t = 0, mesh.nt - 1 do
    local o = mesh.tris + t * 6
    tri(u16(blob, o), u16(blob, o + 2), u16(blob, o + 4))
  end
  if x1 < x0 then return nil end
  return max(0, floor(x0 + 1e-4)), max(0, floor(y0 + 1e-4)), min(pw, ceil(x1)), min(ph, ceil(y1))
end

function Windows.drawings(M, pw, ph, PQ, UQ)
  local out, seen = {}, {}
  for _, p in ipairs(M.places) do
    local m = p.model
    local id = tostring(m) .. "@" .. p.ox .. "," .. p.oy
    if m and m.mesh and m.mesh.nv > 0 and not seen[id] then
      seen[id] = true
      local wall = {}
      local x0, y0, x1, y1 = upright(M.blob, m.mesh, p.ox, p.oy, PQ, UQ, wall, pw, ph)
      if x0 and x1 > x0 and y1 > y0 then out[#out + 1] = { x0, y0, x1, y1, wall } end
    end
  end
  return out
end

local ffi
do
  local ok, mod = pcall(require, "ffi")
  if ok and type(mod) == "table" and mod.cast then ffi = mod end
end

local function reader(data)
  if ffi and data.getFFIPointer then
    local ptr = ffi.cast("uint8_t*", data:getFFIPointer())
    local w = data:getWidth()
    return function(x, y)
      local i = (y * w + x) * 4
      return ptr[i], ptr[i + 1], ptr[i + 2], ptr[i + 3]
    end
  end
  return function(x, y)
    local r, g, b, a = data:getPixel(x, y)
    return floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5), floor(a * 255 + 0.5)
  end
end

local function writer(data)
  if ffi and data.getFFIPointer then
    local ptr = ffi.cast("uint8_t*", data:getFFIPointer())
    local w = data:getWidth()
    return function(x, y, lv)
      local i = (y * w + x) * 4
      ptr[i], ptr[i + 1], ptr[i + 2], ptr[i + 3] = 255, 255, 255, lv
    end
  end
  return function(x, y, lv) data:setPixel(x, y, 1, 1, 1, lv / 255) end
end

local masks, order = {}, {}
local pending = nil
Windows.BUDGET = 0.004
Windows.KEEP = 4
Windows.stats = { builds = 0, ms = 0, panes = 0, hits = 0 }

local function keep(key, data)
  masks[key] = data
  order[#order + 1] = key
  while #order > Windows.KEEP do masks[table.remove(order, 1)] = nil end
end

local function md5(s)
  return love.data.encode("string", "hex", love.data.hash("md5", s))
end

local function start(key, mapId, page)
  local Models, ModelTex = V.gen3("Models"), V.gen3("ModelTex")
  local blob = Models.blob(key)
  local src = blob and ModelTex.pageSource(blob, mapId)
  local M = blob and Models.parse(blob)
  if not (src and M and M.pageW) then
    masks[key] = false
    return
  end
  local pw, ph = M.pageW, M.pageH
  local id = md5(table.concat({ "gen3glass", Windows.FORMAT, md5(blob), src.hash }, "|"))
  local cached = ModelTex.readCached and ModelTex.readCached(id, pw, ph, "glass")
  if cached then
    Windows.stats.hits = Windows.stats.hits + 1
    keep(key, cached)
    return
  end
  local co = coroutine.create(function()
    local t0 = love.timer.getTime()
    local spent = 0
    local d = love.image.newImageData(pw, ph)
    local drawings = Windows.drawings(M, pw, ph, Models.POS_Q, Models.UV_Q)
    spent = spent + love.timer.getTime() - t0
    coroutine.yield()
    t0 = love.timer.getTime()
    local get, put = reader(page), writer(d)
    local n = 0
    for _, dr in ipairs(drawings) do
      for _, pane in ipairs(Windows.panes(get, dr[1], dr[2], dr[3], dr[4], dr[5])) do
        n = n + 1
        local t = pane[5]
        for k = 1, #t, 2 do
          local r, g, b = get(t[k], t[k + 1])
          put(t[k], t[k + 1], Windows.level(r, g, b))
        end
      end
      spent = spent + love.timer.getTime() - t0
      coroutine.yield()
      t0 = love.timer.getTime()
    end
    if ModelTex.writeCached then ModelTex.writeCached(id, d, "glass") end
    spent = spent + love.timer.getTime() - t0
    local s = Windows.stats
    s.builds, s.ms, s.panes, s.last = s.builds + 1, s.ms + spent * 1000, s.panes + n,
      { key = key, ms = spent * 1000, panes = n, drawings = #drawings, w = pw, h = ph }
    return d
  end)
  pending = { key = key, co = co }
end

function Windows.step()
  if not pending then return end
  local clock = love.timer.getTime
  local deadline = clock() + Windows.BUDGET
  repeat
    local ok, out = coroutine.resume(pending.co)
    if not ok and V.full and V.full.store then error(out) end
    if not ok or coroutine.status(pending.co) == "dead" then
      if ok and out then keep(pending.key, out) else masks[pending.key] = false end
      pending = nil
      break
    end
  until clock() > deadline
end

function Windows.imageData(key, mapId, page)
  local hit = masks[key]
  if hit ~= nil then return hit or nil end
  if not pending and page then start(key, mapId, page) end
  Windows.step()
  return masks[key] or nil
end

function Windows.resetMasks()
  masks, order, pending = {}, {}, nil
end

function Windows.prewarm(key, mapId, page)
  Windows.imageData(key, mapId, page)
  while pending do Windows.step() end
end

function Windows.image(key, mapId, page)
  local data = Windows.imageData(key, mapId, page)
  if not data then return nil end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  return img
end

return Windows
