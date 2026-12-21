local V = ...

local ModuleBlob = { MAGIC = "SV3M", VERSION = 1, COLUMNS = 6, LEVEL = 6, MAX_DEPTH = 32 }

local ffi
do
  local ok, mod = pcall(require, "ffi")
  if ok and type(mod) == "table" and mod.new and mod.copy then ffi = mod end
end

local concat = table.concat
local u32 = ffi and ffi.new("uint32_t[1]")
local f64 = ffi and ffi.new("double[1]")

function ModuleBlob.available()
  return ffi ~= nil and love and love.data and love.data.compress ~= nil
    and love.data.newByteData ~= nil
end

local function slots()
  local ok, GeometryStream = pcall(V.require, "GeometryStream")
  return ok and GeometryStream and GeometryStream.SLOTS or {}
end

local function copyRec(rec)
  if not rec then return rec end
  if rec.pages or rec.expanded or not rec.data then error("module blob needs compact records", 0) end
  return { n = rec.n, quads = rec.quads, min = rec.min, max = rec.max,
           sections = rec.sections, data = rec.data }
end

function ModuleBlob.view(records)
  local view = {}
  for _, slot in ipairs(slots()) do view[slot] = copyRec(records[slot]) end
  if records.figures then
    view.figures = {}
    for i, f in ipairs(records.figures) do
      view.figures[i] = { wx = f.wx, wz = f.wz, y = f.y, w = f.w, rec = copyRec(f.rec) }
    end
  end
  view.decisions = records.decisions
  return view
end

local function word(n)
  u32[0] = n
  return ffi.string(u32, 4)
end

local function double(n)
  f64[0] = n
  return ffi.string(f64, 8)
end

local function isByteData(v)
  return type(v) == "userdata" and type(v.getFFIPointer) == "function"
    and type(v.getSize) == "function"
end

local function shuffle(src, size, cols)
  local out = ffi.new("uint32_t[?]", size / 4)
  local s32 = ffi.cast("const uint32_t*", src)
  local rows = size / (4 * cols)
  for c = 0, cols - 1 do
    local o, k = c * rows, c
    for i = 0, rows - 1 do
      out[o + i] = s32[k]
      k = k + cols
    end
  end
  return ffi.string(out, size)
end

local function unshuffle(src, dst, size, cols)
  local tmp = ffi.new("uint32_t[?]", size / 4)
  ffi.copy(tmp, src, size)
  local d32 = ffi.cast("uint32_t*", dst)
  local rows = size / (4 * cols)
  for c = 0, cols - 1 do
    local o, k = c * rows, c
    for i = 0, rows - 1 do
      d32[k] = tmp[o + i]
      k = k + cols
    end
  end
end

local function numberArray(t)
  local n = #t
  if n == 0 then return nil end
  local count = 0
  for _, v in pairs(t) do
    if type(v) ~= "number" then return nil end
    count = count + 1
  end
  if count ~= n then return nil end
  return n
end

local put

local function keyOrder(a, b)
  local ta, tb = type(a), type(b)
  if ta ~= tb then return ta < tb end
  if ta == "boolean" then return not a and b end
  return a < b
end

local function putTable(t, out, depth)
  local n = numberArray(t)
  if n then
    local buf = ffi.new("double[?]", n)
    for i = 1, n do buf[i - 1] = t[i] end
    out[#out + 1] = "A" .. word(n) .. ffi.string(buf, n * 8)
    return
  end
  local keys = {}
  for k in pairs(t) do
    local tk = type(k)
    if tk ~= "number" and tk ~= "string" and tk ~= "boolean" then
      error("module blob cannot key by a " .. tk, 0)
    end
    keys[#keys + 1] = k
  end
  table.sort(keys, keyOrder)
  out[#out + 1] = "t" .. word(#keys)
  for _, k in ipairs(keys) do
    put(k, out, depth + 1)
    put(t[k], out, depth + 1)
  end
end

put = function(v, out, depth)
  if depth > ModuleBlob.MAX_DEPTH then error("module blob too deep", 0) end
  local t = type(v)
  if t == "number" then
    out[#out + 1] = "d" .. double(v)
  elseif t == "string" then
    out[#out + 1] = "s" .. word(#v) .. v
  elseif t == "boolean" then
    out[#out + 1] = v and "T" or "F"
  elseif t == "table" then
    putTable(v, out, depth)
  elseif isByteData(v) then
    local size = v:getSize()
    local stride = (size % (4 * ModuleBlob.COLUMNS) == 0) and ModuleBlob.COLUMNS or 1
    local src = ffi.cast("const uint8_t*", v:getFFIPointer())
    out[#out + 1] = "B" .. word(size) .. string.char(stride)
    out[#out + 1] = stride > 1 and shuffle(src, size, stride) or ffi.string(src, size)
  else
    error("module blob cannot hold a " .. t, 0)
  end
end

function ModuleBlob.encode(view)
  if not ModuleBlob.available() or type(view) ~= "table" then return nil end
  local out = { ModuleBlob.MAGIC, string.char(ModuleBlob.VERSION) }
  local ok, err = pcall(put, view, out, 0)
  if not ok then return nil, err end
  return love.data.compress("string", "zlib", concat(out), ModuleBlob.LEVEL)
end

local function reader(bytes)
  local p = ffi.cast("const uint8_t*", bytes)
  local size = #bytes
  local pos = 0
  local r = { left = V.require("GeometryStream").MAX_BYTES, values = 1000000,
              buffers = {}, sizes = {} }
  local function need(n)
    if pos + n > size then error("truncated module blob", 0) end
  end
  function r.byte()
    need(1)
    local b = p[pos]
    pos = pos + 1
    return b
  end
  function r.word()
    need(4)
    ffi.copy(u32, p + pos, 4)
    pos = pos + 4
    return tonumber(u32[0])
  end
  function r.double()
    need(8)
    ffi.copy(f64, p + pos, 8)
    pos = pos + 8
    return f64[0]
  end
  function r.string(n)
    need(n)
    local s = ffi.string(p + pos, n)
    pos = pos + n
    return s
  end
  function r.ptr(n)
    need(n)
    local at = p + pos
    pos = pos + n
    return at
  end
  function r.done() return pos == size end
  function r.seek(n) pos = n end
  return r
end

local TAG_D, TAG_S, TAG_T, TAG_F = ("d"):byte(), ("s"):byte(), ("T"):byte(), ("F"):byte()
local TAG_TABLE, TAG_ARRAY, TAG_BYTES = ("t"):byte(), ("A"):byte(), ("B"):byte()

local function get(r, depth, parent, key)
  if depth > ModuleBlob.MAX_DEPTH then error("module blob too deep", 0) end
  r.values = r.values - 1
  if r.values < 0 then error("module value limit", 0) end
  local tag = r.byte()
  if tag == TAG_D then return r.double() end
  if tag == TAG_S then return r.string(r.word()) end
  if tag == TAG_T then return true end
  if tag == TAG_F then return false end
  if tag == TAG_ARRAY then
    local n = r.word()
    r.values = r.values - n
    if r.values < 0 then error("module array limit", 0) end
    local src = r.ptr(n * 8)
    local buf = ffi.new("double[?]", n)
    ffi.copy(buf, src, n * 8)
    local t = {}
    for i = 1, n do t[i] = buf[i - 1] end
    return t
  end
  if tag == TAG_TABLE then
    local n = r.word()
    local t = {}
    for _ = 1, n do
      local k = get(r, depth + 1)
      if type(k) == "table" or k ~= k or t[k] ~= nil then error("bad module blob key", 0) end
      t[k] = get(r, depth + 1, t, k)
    end
    return t
  end
  if tag == TAG_BYTES then
    local size = r.word()
    local stride = r.byte()
    if stride ~= 1 and (stride ~= ModuleBlob.COLUMNS or size % (4 * stride) ~= 0) then
      error("bad module blob stride", 0)
    end
    r.left = r.left - size
    if size == 0 or r.left < 0 then error("module byte limit", 0) end
    if not parent then error("misplaced module buffer", 0) end
    local token = {}
    r.sizes[token] = size
    r.buffers[#r.buffers + 1] = { parent = parent, key = key, src = r.ptr(size),
                                  size = size, stride = stride }
    return token
  end
  error("bad module blob tag", 0)
end

function ModuleBlob.decode(blob)
  if not ModuleBlob.available() or type(blob) ~= "string" then return nil end
  local stream = V.require("GeometryStream")
  local ok, bytes = pcall(stream.inflate, blob)
  if not ok or type(bytes) ~= "string" or #bytes < 6
     or bytes:sub(1, 4) ~= ModuleBlob.MAGIC
     or bytes:byte(5) ~= ModuleBlob.VERSION then
    return nil
  end
  local okDecode, value = pcall(function()
    local r = reader(bytes)
    r.seek(5)
    local v = get(r, 0)
    if not r.done() then error("trailing bytes", 0) end
    if not stream.validCompact(v, r.sizes) then error("bad module geometry", 0) end
    for _, buffer in ipairs(r.buffers) do
      local data = love.data.newByteData(buffer.size)
      local dst = ffi.cast("uint8_t*", data:getFFIPointer())
      if buffer.stride > 1 then
        unshuffle(buffer.src, dst, buffer.size, buffer.stride)
      else
        ffi.copy(dst, buffer.src, buffer.size)
      end
      buffer.parent[buffer.key] = data
    end
    return v
  end)
  if not okDecode then return nil end
  return value
end

return ModuleBlob
