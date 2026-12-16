
local MagicaVoxel = {}

local function u8(buf, i)
  return buf:byte(i) or 0
end

local function i32(buf, i)
  local a, b, c, d = buf:byte(i, i + 3)
  if not d then return 0 end
  local n = a + b * 256 + c * 65536 + d * 16777216
  if n >= 2147483648 then n = n - 4294967296 end
  return n
end

local function defaultPalette()
  local p = {}
  for i = 0, 255 do
    local v = i / 255
    p[i] = { v, v, v, 1 }
  end
  p[0] = { 0, 0, 0, 0 }
  p[1] = { 1, 1, 1, 1 }
  return p
end

function MagicaVoxel.parse(buf)
  if type(buf) ~= "string" or #buf < 20 then return nil end
  if buf:sub(1, 4) ~= "VOX " then return nil end
  local pos = 9
  if buf:sub(pos, pos + 3) ~= "MAIN" then return nil end
  local mainContent = i32(buf, pos + 4)
  pos = pos + 12 + mainContent

  local sx, sy, sz = 0, 0, 0
  local voxels = {}
  local palette = nil

  while pos + 11 <= #buf do
    local id = buf:sub(pos, pos + 3)
    local content = i32(buf, pos + 4)
    local children = i32(buf, pos + 8)
    local body = pos + 12
    if body + content - 1 > #buf then break end
    if id == "SIZE" and content >= 12 then
      sx = i32(buf, body)
      sy = i32(buf, body + 4)
      sz = i32(buf, body + 8)
    elseif id == "XYZI" and content >= 4 then
      local n = i32(buf, body)
      local p = body + 4
      for _ = 1, n do
        if p + 3 > #buf then break end
        local x, y, z, c = u8(buf, p), u8(buf, p + 1), u8(buf, p + 2),
                           u8(buf, p + 3)
        if c > 0 then
          voxels[#voxels + 1] = { x = x, y = y, z = z, c = c }
        end
        p = p + 4
      end
    elseif id == "RGBA" and content >= 1024 then
      palette = {}
      palette[0] = { 0, 0, 0, 0 }
      for i = 1, 256 do
        local o = body + (i - 1) * 4
        palette[i] = {
          u8(buf, o) / 255,
          u8(buf, o + 1) / 255,
          u8(buf, o + 2) / 255,
          u8(buf, o + 3) / 255,
        }
      end
    end
    pos = body + content + children
  end

  if sx < 1 or sy < 1 or sz < 1 or #voxels == 0 then return nil end
  return {
    sx = sx, sy = sy, sz = sz,
    voxels = voxels,
    palette = palette or defaultPalette(),
  }
end

function MagicaVoxel.encode(model)
  local sx = model.sx or 1
  local sy = model.sy or 1
  local sz = model.sz or 1
  local voxels = model.voxels or {}
  local function put32(n)
    if n < 0 then n = n + 4294967296 end
    local a = n % 256
    n = math.floor(n / 256)
    local b = n % 256
    n = math.floor(n / 256)
    local c = n % 256
    n = math.floor(n / 256)
    return string.char(a, b, c, n % 256)
  end
  local function chunk(id, content)
    return id .. put32(#content) .. put32(0) .. content
  end
  local size = chunk("SIZE", put32(sx) .. put32(sy) .. put32(sz))
  local xyzi = put32(#voxels)
  for _, v in ipairs(voxels) do
    xyzi = xyzi .. string.char(v.x or 0, v.y or 0, v.z or 0, v.c or 1)
  end
  xyzi = chunk("XYZI", xyzi)
  local extra = ""
  if model.palette then
    local rgba = {}
    for i = 1, 256 do
      local c = model.palette[i] or { 0, 0, 0, 1 }
      rgba[#rgba + 1] = string.char(
        math.floor((c[1] or 0) * 255 + 0.5),
        math.floor((c[2] or 0) * 255 + 0.5),
        math.floor((c[3] or 0) * 255 + 0.5),
        math.floor((c[4] or 1) * 255 + 0.5))
    end
    extra = chunk("RGBA", table.concat(rgba))
  end
  local children = size .. xyzi .. extra
  return "VOX " .. put32(150) .. "MAIN" .. put32(0) .. put32(#children)
         .. children
end

local function worldCorner(x, y, z)
  return x, z, y
end

local uvCache = {}
local function paletteUV(index, row, rows)
  local key = (index or 1) * 4096 + (row or 0) * 16 + (rows or 1)
  local uv = uvCache[key]
  if uv then return uv end
  local i = (tonumber(index) or 1) % 256
  local ix, iy = i % 16, math.floor(i / 16)
  local u = (ix + 0.5) / 16
  local v = ((row or 0) * 16 + iy + 0.5) / ((rows or 1) * 16)
  local p = { u, v }
  uv = { p, p, p, p }
  uvCache[key] = uv
  return uv
end

local function greedyRects(U, V, sample, emit)
  local used = {}
  for v = 0, V - 1 do
    for u = 0, U - 1 do
      local i0 = v * U + u
      if not used[i0] then
        local c = sample(u, v)
        if c then
          local du = 1
          while u + du < U and not used[v * U + (u + du)]
            and sample(u + du, v) == c do
            du = du + 1
          end
          local dv = 1
          while v + dv < V do
            local ok = true
            local row = (v + dv) * U + u
            for k = 0, du - 1 do
              if used[row + k] or sample(u + k, v + dv) ~= c then
                ok = false
                break
              end
            end
            if not ok then break end
            dv = dv + 1
          end
          for vv = 0, dv - 1 do
            local row = (v + vv) * U + u
            for k = 0, du - 1 do
              used[row + k] = true
            end
          end
          emit(u, v, du, dv, c)
        end
      end
    end
  end
end

function MagicaVoxel.quads(model, shades, paletteRow, paletteRows, opts)
  if not (model and model.voxels) then return {} end
  local sx, sy, sz = model.sx, model.sy, model.sz
  local at = {}
  for _, v in ipairs(model.voxels) do
    if v.x >= 0 and v.x < sx and v.y >= 0 and v.y < sy
       and v.z >= 0 and v.z < sz then
      at[(v.z * sy + v.y) * sx + v.x] = v.c
    end
  end
  local function occ(x, y, z)
    if x < 0 or y < 0 or z < 0 or x >= sx or y >= sy or z >= sz then
      return nil
    end
    return at[(z * sy + y) * sx + x]
  end
  paletteRow = paletteRow or 0
  paletteRows = paletteRows or 1
  local skipFloor = opts and opts.skipFloor
  local shadeOf = shades or {}
  local quads = {}
  local function put(x0, y0, z0, x1, y1, z1, x2, y2, z2, x3, y3, z3, c, dir)
    local a = { worldCorner(x0, y0, z0) }
    local b = { worldCorner(x1, y1, z1) }
    local d = { worldCorner(x2, y2, z2) }
    local e = { worldCorner(x3, y3, z3) }
    quads[#quads + 1] = {
      a, b, d, e,
      uv = paletteUV(c, paletteRow, paletteRows),
      shade = shadeOf[dir] or 1,
    }
  end

  for x = 0, sx - 1 do
    greedyRects(sy, sz, function(y, z)
      local c = occ(x, y, z)
      if c and not occ(x + 1, y, z) then return c end
    end, function(y, z, dy, dz, c)
      put(x + 1, y, z, x + 1, y + dy, z, x + 1, y + dy, z + dz,
          x + 1, y, z + dz, c, 1)
    end)
  end
  for x = 0, sx - 1 do
    greedyRects(sy, sz, function(y, z)
      local c = occ(x, y, z)
      if c and not occ(x - 1, y, z) then return c end
    end, function(y, z, dy, dz, c)
      put(x, y + dy, z, x, y, z, x, y, z + dz, x, y + dy, z + dz, c, 2)
    end)
  end
  for z = 0, sz - 1 do
    greedyRects(sx, sy, function(x, y)
      local c = occ(x, y, z)
      if c and not occ(x, y, z + 1) then return c end
    end, function(x, y, dx, dy, c)
      put(x, y, z + 1, x + dx, y, z + 1, x + dx, y + dy, z + 1,
          x, y + dy, z + 1, c, 3)
    end)
  end
  for z = skipFloor and 1 or 0, sz - 1 do
    greedyRects(sx, sy, function(x, y)
      local c = occ(x, y, z)
      if c and not occ(x, y, z - 1) then return c end
    end, function(x, y, dx, dy, c)
      put(x, y + dy, z, x + dx, y + dy, z, x + dx, y, z, x, y, z, c, 4)
    end)
  end
  for y = 0, sy - 1 do
    greedyRects(sx, sz, function(x, z)
      local c = occ(x, y, z)
      if c and not occ(x, y + 1, z) then return c end
    end, function(x, z, dx, dz, c)
      put(x, y + 1, z, x + dx, y + 1, z, x + dx, y + 1, z + dz,
          x, y + 1, z + dz, c, 5)
    end)
  end
  for y = 0, sy - 1 do
    greedyRects(sx, sz, function(x, z)
      local c = occ(x, y, z)
      if c and not occ(x, y - 1, z) then return c end
    end, function(x, z, dx, dz, c)
      put(x + dx, y, z, x, y, z, x, y, z + dz, x + dx, y, z + dz, c, 6)
    end)
  end
  return quads
end


local IN_PLANE = { { 2, 3 }, { 1, 3 }, { 1, 2 } }

function MagicaVoxel.sliceLayers(model)
  local dims = { model.sx, model.sy, model.sz }
  local boxes = { {}, {}, {} }
  for _, v in ipairs(model.voxels or {}) do
    local c = { v.x, v.y, v.z }
    if c[1] >= 0 and c[1] < dims[1] and c[2] >= 0 and c[2] < dims[2]
       and c[3] >= 0 and c[3] < dims[3] then
      for a = 1, 3 do
        local pa, qa = IN_PLANE[a][1], IN_PLANE[a][2]
        local L, p, q = c[a], c[pa], c[qa]
        local b = boxes[a][L]
        if not b then
          boxes[a][L] = { p, q, p, q }
        else
          if p < b[1] then b[1] = p end
          if q < b[2] then b[2] = q end
          if p > b[3] then b[3] = p end
          if q > b[4] then b[4] = q end
        end
      end
    end
  end
  local out = {}
  for a = 1, 3 do
    for L = 0, dims[a] - 1 do
      local b = boxes[a][L]
      if b then
        out[#out + 1] = { axis = a, layer = L, p0 = b[1], q0 = b[2],
                          w = b[3] - b[1] + 1, h = b[4] - b[2] + 1 }
      end
    end
  end
  return out
end

local CORNERS = {
  [1] = { 0, 0, 1, 0, 1, 1, 0, 1 },
  [2] = { 1, 0, 0, 0, 0, 1, 1, 1 },
  [3] = { 0, 0, 1, 0, 1, 1, 0, 1 },
  [4] = { 0, 1, 1, 1, 1, 0, 0, 0 },
  [5] = { 0, 0, 1, 0, 1, 1, 0, 1 },
  [6] = { 1, 0, 0, 0, 0, 1, 1, 1 },
}
local DIRS = {
  { 1, 1, 1 }, { 1, -1, 2 }, { 3, 1, 3 }, { 3, -1, 4 }, { 2, 1, 5 }, { 2, -1, 6 },
}
local INSET = 0.05

function MagicaVoxel.sliceQuads(model, shades, slices, atlasW, atlasH, opts)
  if not (model and model.voxels and slices) then return {} end
  local dims = { model.sx, model.sy, model.sz }
  local sx, sy = dims[1], dims[2]
  local at = {}
  for _, v in ipairs(model.voxels) do
    if v.x >= 0 and v.x < sx and v.y >= 0 and v.y < sy
       and v.z >= 0 and v.z < dims[3] then
      at[(v.z * sy + v.y) * sx + v.x] = true
    end
  end
  local c = { 0, 0, 0 }
  local function solid()
    if c[1] < 0 or c[2] < 0 or c[3] < 0 or c[1] >= sx or c[2] >= sy
       or c[3] >= dims[3] then
      return false
    end
    return at[(c[3] * sy + c[2]) * sx + c[1]] == true
  end
  local skipFloor = opts and opts.skipFloor
  local shadeOf = shades or {}
  local quads = {}
  local state, used = {}, {}
  for _, dir in ipairs(DIRS) do
    local a, s, code = dir[1], dir[2], dir[3]
    local pa, qa = IN_PLANE[a][1], IN_PLANE[a][2]
    local U, V = dims[pa], dims[qa]
    local shade = shadeOf[code] or 1
    local pattern = CORNERS[code]
    for L = (skipFloor and a == 3 and s == -1) and 1 or 0, dims[a] - 1 do
      local slab = slices[a] and slices[a][L]
      if slab then
        for v = 0, V - 1 do
          for u = 0, U - 1 do
            local i = v * U + u
            c[a], c[pa], c[qa] = L, u, v
            local st = 0
            if solid() then
              c[a] = L + s
              if not solid() then st = 1 end
            end
            state[i], used[i] = st, false
          end
        end
        local plane = s > 0 and (L + 1) or L
        for v = 0, V - 1 do
          for u = 0, U - 1 do
            local i0 = v * U + u
            if state[i0] == 1 and not used[i0] then
              local du = 1
              while u + du < U do
                local k = i0 + du
                local st = state[k]
                if st == 1 and not used[k] then du = du + 1 else break end
              end
              local dv = 1
              while v + dv < V do
                local row = (v + dv) * U + u
                local ok = true
                for k = row, row + du - 1 do
                  local st = state[k]
                  if not (st == 1 and not used[k]) then ok = false break end
                end
                if not ok then break end
                dv = dv + 1
              end
              for vv = v, v + dv - 1 do
                local row = vv * U + u
                for k = row, row + du - 1 do used[k] = true end
              end
              local ox = slab.ox - slab.p0
              local oy = slab.oy - slab.q0
              local uLo = (ox + u + INSET) / atlasW
              local uHi = (ox + u + du - INSET) / atlasW
              local vLo = (oy + v + INSET) / atlasH
              local vHi = (oy + v + dv - INSET) / atlasH
              local q = { uv = {}, shade = shade }
              for k = 0, 3 do
                local fp, fq = pattern[k * 2 + 1], pattern[k * 2 + 2]
                local pc = { 0, 0, 0 }
                pc[a] = plane
                pc[pa] = u + fp * du
                pc[qa] = v + fq * dv
                q[k + 1] = { worldCorner(pc[1], pc[2], pc[3]) }
                q.uv[k + 1] = { fp == 0 and uLo or uHi, fq == 0 and vLo or vHi }
              end
              quads[#quads + 1] = q
            end
          end
        end
      end
    end
  end
  return quads
end

return MagicaVoxel
