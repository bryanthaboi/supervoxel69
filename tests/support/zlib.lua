local ffi = require("ffi")
ffi.cdef[[
unsigned long compressBound(unsigned long);
int compress2(unsigned char *, unsigned long *, const unsigned char *, unsigned long, int);
int uncompress(unsigned char *, unsigned long *, const unsigned char *, unsigned long);
]]
local z = ffi.load(ffi.os == "Windows" and "zlib1" or "z")
local function compress(_, _, raw)
  local size = ffi.new("unsigned long[1]", z.compressBound(#raw))
  local out = ffi.new("uint8_t[?]", size[0])
  assert(z.compress2(out, size, raw, #raw, 1) == 0)
  return ffi.string(out, size[0])
end
local function decompress(_, _, blob)
  local size = ffi.new("unsigned long[1]", 8 * 1024 * 1024)
  local out = ffi.new("uint8_t[?]", size[0])
  assert(z.uncompress(out, size, blob, #blob) == 0)
  return ffi.string(out, size[0])
end
return { compress = compress, decompress = decompress }
