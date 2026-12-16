local GeometryStream = {
  SECTION = 256,
  STRIDE = 24,
  FORMAT = 4,
  MAX_INDEXED = 65536,
  PAGE_QUADS = 16384,
  MAX_VERTICES = 8 * 1024 * 1024,
  MAX_BYTES = 64 * 1024 * 1024,
  MAX_INFLATED = 80 * 1024 * 1024,
  PAGED = false,
}

local ffi
do
  local ok, mod = pcall(require, "ffi")
  if ok and type(mod) == "table" and mod.cast and mod.copy then ffi = mod end
end
GeometryStream.ffi = ffi

local floor, min, max = math.floor, math.min, math.max
local schar, sbyte = string.char, string.byte
local concat = table.concat
local unpack = unpack or table.unpack
local EXPAND = { 0, 1, 2, 0, 2, 3 }
local PACK_BATCH = 64
local CHUNK = 4096
local packFormats = {}

local function packFormat(code, count)
  local key = code .. count
  local fmt = packFormats[key]
  if not fmt then
    fmt = "<" .. code:rep(count)
    packFormats[key] = fmt
  end
  return fmt
end

local function newByteData(size)
  return love.data.newByteData(size)
end

local function newBucket(sx, sz)
  local b = { sx = sx, sz = sz, n = 0, quads = 0,
              min = { math.huge, math.huge, math.huge },
              max = { -math.huge, -math.huge, -math.huge } }
  if ffi then
    b.cap = 1536
    b.buf = ffi.new("float[?]", b.cap)
  else
    b.buf = {}
  end
  return b
end

local function grow(b, need)
  local cap = b.cap
  while cap < need do cap = cap * 2 end
  local buf = ffi.new("float[?]", cap)
  ffi.copy(buf, b.buf, b.n * GeometryStream.STRIDE)
  b.buf, b.cap = buf, cap
end

local function pageRanges(sections, quads)
  local list = sections or { { first = 1, count = quads * 6 } }
  local limit = GeometryStream.PAGE_QUADS
  local pages, cur = {}, nil
  local at = 0
  for _, s in ipairs(list) do
    local left = s.count / 6
    while left > 0 do
      if not cur or cur.quads == limit then
        cur = { firstQuad = at, quads = 0, sections = sections and {} or nil,
                min = { math.huge, math.huge, math.huge },
                max = { -math.huge, -math.huge, -math.huge } }
        pages[#pages + 1] = cur
      end
      local take = min(left, limit - cur.quads)
      if cur.sections then
        cur.sections[#cur.sections + 1] = { first = cur.quads * 6 + 1, count = take * 6,
                                            min = s.min, max = s.max }
        for a = 1, 3 do
          if s.min[a] < cur.min[a] then cur.min[a] = s.min[a] end
          if s.max[a] > cur.max[a] then cur.max[a] = s.max[a] end
        end
      end
      cur.quads = cur.quads + take
      at = at + take
      left = left - take
    end
  end
  return pages
end

function GeometryStream.newSink(sectioned)
  local buckets, order = {}, {}
  local single = nil
  local SECTION = GeometryStream.SECTION
  local lastKey, lastBucket = nil, nil

  local function bucketAt(cx, cz)
    local sx, sz = floor(cx / SECTION), floor(cz / SECTION)
    local key = (sz + 1024) * 4096 + (sx + 1024)
    if key == lastKey then return lastBucket end
    local b = buckets[key]
    if not b then
      b = newBucket(sx, sz)
      buckets[key] = b
      order[#order + 1] = b
    end
    lastKey, lastBucket = key, b
    return b
  end

  local function singleBucket()
    if not single then
      single = newBucket(0, 0)
      order[1] = single
    end
    return single
  end

  local sink = {}

  local function emit(b, x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4,
                      u1, v1, u2, v2, u3, v3, u4, v4, s1, s2, s3, s4)
    local buf = b.buf
    local base = b.n * 6
    if ffi then
      if b.cap < base + 24 then grow(b, base + 24) buf = b.buf end
    else
      base = base + 1
    end
    buf[base], buf[base + 1], buf[base + 2] = x1, y1, z1
    buf[base + 3], buf[base + 4], buf[base + 5] = u1, v1, s1
    buf[base + 6], buf[base + 7], buf[base + 8] = x2, y2, z2
    buf[base + 9], buf[base + 10], buf[base + 11] = u2, v2, s2
    buf[base + 12], buf[base + 13], buf[base + 14] = x3, y3, z3
    buf[base + 15], buf[base + 16], buf[base + 17] = u3, v3, s3
    buf[base + 18], buf[base + 19], buf[base + 20] = x4, y4, z4
    buf[base + 21], buf[base + 22], buf[base + 23] = u4, v4, s4
    local bmin, bmax = b.min, b.max
    local lo, hi = bmin[1], bmax[1]
    if x1 < lo then lo = x1 end
    if x1 > hi then hi = x1 end
    if x2 < lo then lo = x2 end
    if x2 > hi then hi = x2 end
    if x3 < lo then lo = x3 end
    if x3 > hi then hi = x3 end
    if x4 < lo then lo = x4 end
    if x4 > hi then hi = x4 end
    bmin[1], bmax[1] = lo, hi
    lo, hi = bmin[2], bmax[2]
    if y1 < lo then lo = y1 end
    if y1 > hi then hi = y1 end
    if y2 < lo then lo = y2 end
    if y2 > hi then hi = y2 end
    if y3 < lo then lo = y3 end
    if y3 > hi then hi = y3 end
    if y4 < lo then lo = y4 end
    if y4 > hi then hi = y4 end
    bmin[2], bmax[2] = lo, hi
    lo, hi = bmin[3], bmax[3]
    if z1 < lo then lo = z1 end
    if z1 > hi then hi = z1 end
    if z2 < lo then lo = z2 end
    if z2 > hi then hi = z2 end
    if z3 < lo then lo = z3 end
    if z3 > hi then hi = z3 end
    if z4 < lo then lo = z4 end
    if z4 > hi then hi = z4 end
    bmin[3], bmax[3] = lo, hi
    b.n = b.n + 4
    b.quads = b.quads + 1
  end

  local function bucketOf(x1, x2, x3, x4, z1, z2, z3, z4)
    if sectioned then
      return bucketAt((x1 + x2 + x3 + x4) * 0.25, (z1 + z2 + z3 + z4) * 0.25)
    end
    return single or singleBucket()
  end

  local function pushCorners(x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4, uv, shade)
    local b = bucketOf(x1, x2, x3, x4, z1, z2, z3, z4)
    local t1, t2, t3, t4 = uv[1], uv[2], uv[3], uv[4]
    if type(shade) == "table" then
      emit(b, x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4,
           t1[1], t1[2], t2[1], t2[2], t3[1], t3[2], t4[1], t4[2],
           shade[1], shade[2], shade[3], shade[4])
    else
      emit(b, x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4,
           t1[1], t1[2], t2[1], t2[2], t3[1], t3[2], t4[1], t4[2],
           shade, shade, shade, shade)
    end
  end
  sink.pushCorners = pushCorners

  function sink.push(c, uv, shade)
    local p1, p2, p3, p4 = c[1], c[2], c[3], c[4]
    pushCorners(p1[1], p1[2], p1[3], p2[1], p2[2], p2[3],
                p3[1], p3[2], p3[3], p4[1], p4[2], p4[3], uv, shade)
  end

  function sink.pushOffset(c, ox, oz, uv, shade)
    local p1, p2, p3, p4 = c[1], c[2], c[3], c[4]
    pushCorners(p1[1] + ox, p1[2], p1[3] + oz, p2[1] + ox, p2[2], p2[3] + oz,
                p3[1] + ox, p3[2], p3[3] + oz, p4[1] + ox, p4[2], p4[3] + oz, uv, shade)
  end

  function sink.pushRaw(x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4,
                        u1, v1, u2, v2, u3, v3, u4, v4, s1, s2, s3, s4)
    emit(bucketOf(x1, x2, x3, x4, z1, z2, z3, z4),
         x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4,
         u1, v1, u2, v2, u3, v3, u4, v4, s1, s2, s3, s4)
  end

  function sink.pushQuads(quads)
    local cuv = { {}, {}, {}, {} }
    for _, q in ipairs(quads or {}) do
      local uv = q.uv
      if not uv then
        for i = 1, 4 do cuv[i][1], cuv[i][2] = q.u, q.v end
        uv = cuv
      end
      sink.push(q, uv, q.shade)
    end
  end

  local function luaPack(b, first, count, parts)
    local buf = b.buf
    local i, total = first * 24 + 1, (first + count) * 24
    while i <= total do
      local j = min(total, i + PACK_BATCH * 6 - 1)
      parts[#parts + 1] = love.data.pack("string",
        packFormat("f", j - i + 1), unpack(buf, i, j))
      i = j + 1
    end
  end

  local function luaExpand(b, parts)
    local buf = b.buf
    local scratch, k = {}, 0
    for qd = 0, b.quads - 1 do
      local base = qd * 24
      for _, corner in ipairs(EXPAND) do
        local o = base + corner * 6
        for col = 1, 6 do scratch[k + col] = buf[o + col] end
        k = k + 6
      end
      if k >= PACK_BATCH * 6 then
        parts[#parts + 1] = love.data.pack("string", packFormat("f", k),
                                           unpack(scratch, 1, k))
        k = 0
      end
    end
    if k > 0 then
      parts[#parts + 1] = love.data.pack("string", packFormat("f", k),
                                         unpack(scratch, 1, k))
    end
  end

  function sink.finish()
    local verts, quads = 0, 0
    for _, b in ipairs(order) do
      verts = verts + b.n
      quads = quads + b.quads
    end
    if quads == 0 then return nil end
    table.sort(order, function(a, b)
      if a.sz ~= b.sz then return a.sz < b.sz end
      return a.sx < b.sx
    end)
    local rec = { n = verts, quads = quads,
                  min = { math.huge, math.huge, math.huge },
                  max = { -math.huge, -math.huge, -math.huge } }
    local sections = sectioned and {} or nil
    local quad = 0
    for _, b in ipairs(order) do
      for a = 1, 3 do
        rec.min[a] = min(rec.min[a], b.min[a])
        rec.max[a] = max(rec.max[a], b.max[a])
      end
      if sections then
        sections[#sections + 1] = { first = quad * 6 + 1, count = b.quads * 6,
                                    min = b.min, max = b.max }
      end
      quad = quad + b.quads
    end
    rec.sections = sections
    if ffi then
      local data = newByteData(verts * GeometryStream.STRIDE)
      local dst = ffi.cast("float*", data:getFFIPointer())
      local off = 0
      for _, b in ipairs(order) do
        ffi.copy(dst + off, b.buf, b.n * GeometryStream.STRIDE)
        off = off + b.n * 6
        b.buf = nil
      end
      rec.data = data
    elseif quads * 4 <= GeometryStream.MAX_INDEXED then
      local parts = {}
      for _, b in ipairs(order) do luaPack(b, 0, b.quads, parts) end
      rec.data = love.data.newByteData(concat(parts))
    elseif GeometryStream.PAGED then
      local runs, at = {}, 0
      for _, b in ipairs(order) do
        runs[#runs + 1] = { b = b, first = at, quads = b.quads }
        at = at + b.quads
      end
      local pages = pageRanges(sections, quads)
      for _, page in ipairs(pages) do
        local parts = {}
        local lo, hi = page.firstQuad, page.firstQuad + page.quads
        for _, r in ipairs(runs) do
          local a, z = max(lo, r.first), min(hi, r.first + r.quads)
          if z > a then luaPack(r.b, a - r.first, z - a, parts) end
        end
        page.data = love.data.newByteData(concat(parts))
        page.n = page.quads * 4
        page.firstQuad = nil
        if not page.sections then page.min, page.max = rec.min, rec.max end
      end
      rec.pages = pages
    else
      local parts = {}
      for _, b in ipairs(order) do luaExpand(b, parts) end
      rec.data = love.data.newByteData(concat(parts))
      rec.expanded = true
      rec.n = quads * 6
    end
    for _, b in ipairs(order) do b.buf = nil end
    buckets, order, single = {}, {}, nil
    lastKey, lastBucket = nil, nil
    return rec
  end

  return sink
end

local SLOTS = { "body", "bodyWater", "ring", "ringWater", "grass", "flowers", "vox", "ringVox" }
GeometryStream.SLOTS = SLOTS

local function dense(list)
  if type(list) ~= "table" then return false end
  local n = 0
  for k in pairs(list) do
    if type(k) ~= "number" or k < 1 or k % 1 ~= 0 or k > #list then return false end
    n = n + 1
  end
  return n == #list
end

local function finite(x)
  return type(x) == "number" and x > -math.huge and x < math.huge
end

local function bounds(r)
  if type(r.min) ~= "table" or type(r.max) ~= "table" then return false end
  for i = 1, 3 do
    if not finite(r.min[i]) or not finite(r.max[i]) or r.min[i] > r.max[i] then return false end
  end
  return true
end

local function compactSize(r, sizes)
  if type(r) ~= "table" or r.pages or r.expanded or not bounds(r)
     or not finite(r.quads) or r.quads < 1 or r.quads % 1 ~= 0
     or r.n ~= 4 * r.quads or r.n > GeometryStream.MAX_VERTICES then return nil end
  local size = r.n * GeometryStream.STRIDE
  local data = r.data
  if sizes then
    if sizes[data] ~= size then return nil end
  elseif not data or not data.getFFIPointer or not data.getSize or data:getSize() ~= size then
    return nil
  end
  if r.sections ~= nil then
    if not dense(r.sections) then return nil end
    local first = 1
    for _, s in ipairs(r.sections) do
      if type(s) ~= "table" or not bounds(s) or s.first ~= first
         or not finite(s.count) or s.count <= 0 or s.count % 6 ~= 0 then return nil end
      first = first + s.count
      if first > r.quads * 6 + 1 then return nil end
    end
    if first ~= r.quads * 6 + 1 then return nil end
  end
  return size
end

function GeometryStream.validCompact(records, sizes)
  if type(records) ~= "table" then return false end
  local remaining = GeometryStream.MAX_BYTES
  local function accept(rec)
    local size = compactSize(rec, sizes)
    if not size or size > remaining then return false end
    remaining = remaining - size
    if sizes then sizes[rec.data] = nil end
    return true
  end
  for _, slot in ipairs(SLOTS) do
    if records[slot] and not accept(records[slot]) then return false end
  end
  if records.figures ~= nil then
    if not dense(records.figures) then return false end
    for _, f in ipairs(records.figures) do
      if type(f) ~= "table" or not accept(f.rec) or not finite(f.wx) or not finite(f.wz)
         or not finite(f.y) or not finite(f.w) then return false end
    end
  end
  return not sizes or next(sizes) == nil
end

local function expandRec(rec, keep)
  if not rec or rec.expanded or rec.pages or rec.quads * 4 <= GeometryStream.MAX_INDEXED then
    return rec
  end
  assert(compactSize(rec), "invalid compact geometry")
  local stride = GeometryStream.STRIDE
  local data = newByteData(rec.quads * 6 * stride)
  local dst = ffi.cast("uint8_t*", data:getFFIPointer())
  local src = ffi.cast("const uint8_t*", rec.data:getFFIPointer())
  local o = 0
  local c0, c1, c2, c3 = 0, stride, stride * 2, stride * 3
  for q = 0, rec.quads - 1 do
    local base = src + q * 4 * stride
    ffi.copy(dst + o, base + c0, stride)
    ffi.copy(dst + o + stride, base + c1, stride)
    ffi.copy(dst + o + stride * 2, base + c2, stride)
    ffi.copy(dst + o + stride * 3, base + c0, stride)
    ffi.copy(dst + o + stride * 4, base + c2, stride)
    ffi.copy(dst + o + stride * 5, base + c3, stride)
    o = o + stride * 6
  end
  if not keep and rec.data.release then rec.data:release() end
  rec.data, rec.n, rec.expanded = data, rec.quads * 6, true
  return rec
end

local function pageRec(rec, keep)
  if not rec or rec.expanded or rec.pages or rec.quads * 4 <= GeometryStream.MAX_INDEXED then
    return rec
  end
  assert(compactSize(rec), "invalid compact geometry")
  local stride = GeometryStream.STRIDE
  local src = ffi.cast("const uint8_t*", rec.data:getFFIPointer())
  local pages = pageRanges(rec.sections, rec.quads)
  for _, page in ipairs(pages) do
    local bytes = page.quads * 4 * stride
    page.data = newByteData(bytes)
    ffi.copy(page.data:getFFIPointer(), src + page.firstQuad * 4 * stride, bytes)
    page.n = page.quads * 4
    page.firstQuad = nil
    if not page.sections then page.min, page.max = rec.min, rec.max end
  end
  if not keep and rec.data.release then rec.data:release() end
  rec.data, rec.sections, rec.pages = nil, nil, pages
  return rec
end

function GeometryStream.finalize(records, paged, keep)
  if not ffi or type(records) ~= "table" then return records end
  if paged == nil then paged = GeometryStream.PAGED end
  local fix = paged and pageRec or expandRec
  for _, slot in ipairs(GeometryStream.SLOTS) do fix(records[slot], keep) end
  for _, f in ipairs(records.figures or {}) do fix(f.rec, keep) end
  return records
end

local templates = {}

local function buildTemplate(quads)
  local count = quads * 6
  if ffi then
    local data = newByteData(count * 2)
    local p = ffi.cast("uint16_t*", data:getFFIPointer())
    for q = 0, quads - 1 do
      local b, o = q * 4, q * 6
      p[o], p[o + 1], p[o + 2] = b, b + 1, b + 2
      p[o + 3], p[o + 4], p[o + 5] = b, b + 2, b + 3
    end
    return { data = data, quads = quads }
  end
  local parts, vals = {}, {}
  local q = 0
  while q < quads do
    local batch = min(PACK_BATCH, quads - q)
    for k = 0, batch - 1 do
      local b, o = (q + k) * 4, k * 6
      vals[o + 1], vals[o + 2], vals[o + 3] = b, b + 1, b + 2
      vals[o + 4], vals[o + 5], vals[o + 6] = b, b + 2, b + 3
    end
    parts[#parts + 1] = love.data.pack("string", packFormat("H", batch * 6),
                                       unpack(vals, 1, batch * 6))
    q = q + batch
  end
  return { data = love.data.newByteData(concat(parts)), quads = quads }
end

function GeometryStream.indexData(quads)
  assert(quads * 4 <= GeometryStream.MAX_INDEXED, "record must be paged or expanded")
  local t = templates.uint16
  if not t then
    t = buildTemplate(GeometryStream.MAX_INDEXED / 4)
    templates.uint16 = t
  end
  return love.data.newByteData(t.data, 0, quads * 12), "uint16"
end

function GeometryStream.releaseTemplates()
  for kind, t in pairs(templates) do
    if t.data.release then t.data:release() end
    templates[kind] = nil
  end
end


local QUANT = { 64, 32, 16 }
local POS_LIMIT = 32000

local function bytesOf(arr, n, out)
  local i = 1
  while i <= n do
    local j = min(n, i + CHUNK - 1)
    out[#out + 1] = schar(unpack(arr, i, j))
    i = j + 1
  end
end

-- header: u32 verts, u8 mode, u8 q, u8 sectioned, u16 sections, f32x6 bounds
-- section: u32 first quad, u32 quads, f32x6 bounds, i32x3 origin
-- body: 12 byte planes (lo, hi) x (x, y, z, u, v, shade) of u16 deltas
local function encodeRec(rec)
  local pack = love.data.pack
  if not rec or rec.n == 0 then return pack("string", "<I4", 0) end
  assert(compactSize(rec), "encode needs compact quads")
  local n = rec.n
  local src = ffi.cast("const float*", rec.data:getFFIPointer())
  local sections = rec.sections or { { first = 1, count = rec.quads * 6,
                                       min = rec.min, max = rec.max } }
  local origins, q = {}, nil
  local span = 0
  for i, s in ipairs(sections) do
    local o = { floor(s.min[1]), floor(s.min[2]), floor(s.min[3]) }
    origins[i] = o
    for a = 1, 3 do span = max(span, s.max[a] - o[a]) end
  end
  for _, cand in ipairs(QUANT) do
    if span * cand <= POS_LIMIT then q = cand break end
  end
  local mode = q and 1 or 0
  if mode == 1 then
    for i = 0, n - 1 do
      local b = i * 6
      local u, v, s = src[b + 3], src[b + 4], src[b + 5]
      if u < 0 or u > 1 or v < 0 or v > 1 or s < -8 or s >= 7.99 then
        mode = 0
        break
      end
    end
  end
  local parts = { pack("string", "<I4BBBHffffff", n, mode, q or 0,
                       rec.sections and 1 or 0, #sections,
                       rec.min[1], rec.min[2], rec.min[3],
                       rec.max[1], rec.max[2], rec.max[3]) }
  for i, s in ipairs(sections) do
    local o = origins[i]
    parts[#parts + 1] = pack("string", "<I4I4ffffffi4i4i4",
      (s.first - 1) / 6, s.count / 6,
      s.min[1], s.min[2], s.min[3], s.max[1], s.max[2], s.max[3],
      o[1], o[2], o[3])
  end
  if mode == 0 then
    parts[#parts + 1] = ffi.string(src, n * GeometryStream.STRIDE)
    return concat(parts)
  end
  local ends = {}
  local total = 0
  for si, s in ipairs(sections) do
    total = total + (s.count / 6) * 4
    ends[si] = total
  end
  local lo, hi = {}, {}
  for col = 0, 5 do
    local prev = 0
    local vert = 0
    local idx = col
    for si = 1, #sections do
      local last = ends[si]
      if col < 3 then
        local o = origins[si][col + 1]
        while vert < last do
          local t = (src[idx] - o) * q + 0.5
          local val = t - t % 1 + 32768
          local d = val - prev
          if d < 0 then d = d + 65536 end
          prev = val
          local l = d % 256
          vert = vert + 1
          lo[vert], hi[vert] = l, (d - l) * 0.00390625
          idx = idx + 6
        end
      elseif col < 5 then
        while vert < last do
          local t = src[idx] * 65535 + 0.5
          local val = t - t % 1
          local d = val - prev
          if d < 0 then d = d + 65536 end
          prev = val
          local l = d % 256
          vert = vert + 1
          lo[vert], hi[vert] = l, (d - l) * 0.00390625
          idx = idx + 6
        end
      else
        while vert < last do
          local t = (src[idx] + 8) * 4096 + 0.5
          local val = t - t % 1
          local d = val - prev
          if d < 0 then d = d + 65536 end
          prev = val
          local l = d % 256
          vert = vert + 1
          lo[vert], hi[vert] = l, (d - l) * 0.00390625
          idx = idx + 6
        end
      end
    end
    bytesOf(lo, n, parts)
    bytesOf(hi, n, parts)
  end
  return concat(parts)
end

local VALID_Q = { [64] = true, [32] = true, [16] = true }

local function need(bytes, pos, size)
  if pos + size - 1 > #bytes then error("truncated geometry record", 0) end
end

local function decodeRec(bytes, pos, budget)
  local unpack_ = love.data.unpack
  local n
  need(bytes, pos, 4)
  n, pos = unpack_("<I4", bytes, pos)
  if n == 0 then return false, pos end
  if n % 4 ~= 0 or n > GeometryStream.MAX_VERTICES then
    error("bad geometry vertex count", 0)
  end
  budget.left = budget.left - n * GeometryStream.STRIDE
  if budget.left < 0 then error("geometry byte limit", 0) end
  local mode, q, sectioned, count
  local b = {}
  need(bytes, pos, 29)
  mode, q, sectioned, count, b[1], b[2], b[3], b[4], b[5], b[6], pos =
    unpack_("<BBBHffffff", bytes, pos)
  if not (mode == 0 or (mode == 1 and VALID_Q[q])) or count < 1
     or sectioned > 1 then
    error("bad geometry record header", 0)
  end
  need(bytes, pos, count * 44)
  local rec = { n = n, quads = n / 4, min = { b[1], b[2], b[3] },
                max = { b[4], b[5], b[6] } }
  if not bounds(rec) then error("bad geometry bounds", 0) end
  local sections, origins, ends, total = {}, {}, {}, 0
  for i = 1, count do
    local fq, nq, x0, y0, z0, x1, y1, z1, ox, oy, oz
    fq, nq, x0, y0, z0, x1, y1, z1, ox, oy, oz, pos =
      unpack_("<I4I4ffffffi4i4i4", bytes, pos)
    sections[i] = { first = fq * 6 + 1, count = nq * 6,
                    min = { x0, y0, z0 }, max = { x1, y1, z1 } }
    if nq == 0 or not bounds(sections[i]) then error("bad geometry section", 0) end
    origins[i] = { ox, oy, oz }
    total = total + nq * 4
    ends[i] = total
    if fq * 4 ~= total - nq * 4 then error("bad geometry section order", 0) end
  end
  if total ~= n then error("geometry sections do not cover the record", 0) end
  need(bytes, pos, mode == 0 and n * GeometryStream.STRIDE or n * 12)
  rec.sections = sectioned == 1 and sections or nil
  local data = love.data.newByteData(n * GeometryStream.STRIDE)
  local dst = ffi.cast("float*", data:getFFIPointer())
  if mode == 0 then
    ffi.copy(dst, ffi.cast("const char*", bytes) + pos - 1, n * GeometryStream.STRIDE)
    rec.data = data
    return rec, pos + n * GeometryStream.STRIDE
  end
  local inv = 1 / q
  for col = 0, 5 do
    local loAt = pos + (col * 2) * n
    local hiAt = loAt + n
    local acc = 0
    local vert = 0
    local idx = col
    local si = 1
    local last = ends[1]
    local o = col < 3 and origins[1][col + 1] or 0
    while vert < n do
      local j = min(n, vert + CHUNK)
      local los = { sbyte(bytes, loAt + vert, loAt + j - 1) }
      local his = { sbyte(bytes, hiAt + vert, hiAt + j - 1) }
      local k = 1
      if col < 3 then
        while vert < j do
          while vert >= last do
            si = si + 1
            last = ends[si]
            o = origins[si][col + 1]
          end
          local val = acc + los[k] + his[k] * 256
          if val >= 65536 then val = val - 65536 end
          acc = val
          dst[idx] = (val - 32768) * inv + o
          idx = idx + 6
          vert = vert + 1
          k = k + 1
        end
      elseif col < 5 then
        while vert < j do
          local val = acc + los[k] + his[k] * 256
          if val >= 65536 then val = val - 65536 end
          acc = val
          dst[idx] = val / 65535
          idx = idx + 6
          vert = vert + 1
          k = k + 1
        end
      else
        while vert < j do
          local val = acc + los[k] + his[k] * 256
          if val >= 65536 then val = val - 65536 end
          acc = val
          dst[idx] = val / 4096 - 8
          idx = idx + 6
          vert = vert + 1
          k = k + 1
        end
      end
    end
  end
  rec.data = data
  return rec, pos + n * 12
end

local MAGIC = "SVX"

function GeometryStream.codecAvailable()
  return ffi ~= nil and love and love.data and love.data.compress ~= nil
end

function GeometryStream.encode(records)
  if not GeometryStream.codecAvailable() then return nil end
  local parts = { MAGIC, schar(GeometryStream.FORMAT) }
  for _, slot in ipairs(SLOTS) do
    parts[#parts + 1] = encodeRec(records[slot])
  end
  local figures = records.figures or {}
  parts[#parts + 1] = love.data.pack("string", "<H", #figures)
  for _, f in ipairs(figures) do
    parts[#parts + 1] = love.data.pack("string", "<ffff", f.wx or 0, f.wz or 0,
                                       f.y or 0, f.w or 0)
    parts[#parts + 1] = encodeRec(f.rec)
  end
  return love.data.compress("string", "zlib", concat(parts), 6)
end

local zlib, zlibTried
function GeometryStream.zlib()
  if zlibTried then return zlib end
  zlibTried = true
  pcall(ffi.cdef, "int uncompress(unsigned char *, unsigned long *, const unsigned char *, unsigned long);")
  if pcall(function() return ffi.C.uncompress end) then
    zlib = ffi.C
  else
    local ok, lib = pcall(ffi.load, ffi.os == "Windows" and "zlib1" or "z")
    if ok and pcall(function() return lib.uncompress end) then zlib = lib end
  end
  return zlib
end

function GeometryStream.inflate(blob)
  if #blob > GeometryStream.MAX_INFLATED then return nil end
  local zlib = GeometryStream.zlib()
  if not zlib then
    local ok, out = pcall(love.data.decompress, "string", "zlib", blob)
    if ok and type(out) == "string" and #out <= GeometryStream.MAX_INFLATED then return out end
    return nil
  end
  local limit = GeometryStream.MAX_INFLATED
  local capacity = min(limit, max(65536, #blob * 4))
  local size = ffi.new("unsigned long[1]")
  while true do
    local buffer = ffi.new("uint8_t[?]", capacity)
    size[0] = capacity
    local rc = zlib.uncompress(buffer, size, blob, #blob)
    if rc == 0 then return ffi.string(buffer, size[0]) end
    if rc ~= -5 or capacity == limit then return nil end
    capacity = min(limit, capacity * 2)
  end
end

function GeometryStream.decode(blob)
  if not GeometryStream.codecAvailable() or type(blob) ~= "string" then
    return nil
  end
  local ok, bytes = pcall(GeometryStream.inflate, blob)
  if not ok or type(bytes) ~= "string" or #bytes < 4
     or bytes:sub(1, 3) ~= MAGIC
     or bytes:byte(4) ~= GeometryStream.FORMAT then
    return nil
  end
  local okDecode, records = pcall(function()
    local out, pos = {}, 5
    local budget = { left = GeometryStream.MAX_BYTES }
    for _, slot in ipairs(SLOTS) do
      out[slot], pos = decodeRec(bytes, pos, budget)
    end
    local count
    count, pos = love.data.unpack("<H", bytes, pos)
    out.figures = {}
    for i = 1, count do
      local wx, wz, y, w
      wx, wz, y, w, pos = love.data.unpack("<ffff", bytes, pos)
      local rec
      rec, pos = decodeRec(bytes, pos, budget)
      out.figures[i] = { wx = wx, wz = wz, y = y, w = w, rec = rec or nil }
    end
    if pos ~= #bytes + 1 then error("trailing bytes", 0) end
    return out
  end)
  if not okDecode then return nil end
  return records
end

local function releaseRec(rec)
  if not rec then return end
  if rec.data and rec.data.release then rec.data:release() end
  for _, page in ipairs(rec.pages or {}) do
    if page.data and page.data.release then page.data:release() end
  end
end
GeometryStream.releaseRec = releaseRec

function GeometryStream.releaseRecords(records)
  if type(records) ~= "table" then return end
  for _, slot in ipairs(SLOTS) do releaseRec(records[slot]) end
  for _, f in ipairs(records.figures or {}) do releaseRec(f.rec) end
end

return GeometryStream
