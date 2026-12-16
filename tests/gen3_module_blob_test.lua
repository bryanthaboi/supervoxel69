local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "mods/supervoxel69"
local ffi = require("ffi")
local zlib = dofile(ROOT .. "/tests/support/zlib.lua")

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL " .. msg)
  end
end

local BD = {}
BD.__index = BD
local function bd(size)
  return setmetatable({ size = size, buf = ffi.new("uint8_t[?]", math.max(size, 1)) }, BD)
end
function BD:getFFIPointer() assert(not self.released, "released") return self.buf end
function BD:getSize() return self.size end
function BD:release() self.released = true end
local userdataOf = {}
local function wrap(t)
  local u = newproxy(true)
  local mt = getmetatable(u)
  mt.__index = function(_, k)
    local v = t[k]
    if type(v) == "function" then return function(_, ...) return v(t, ...) end end
    return v
  end
  userdataOf[u] = t
  return u
end

_G.love = {
  data = {
    newByteData = function(a)
      if type(a) == "number" then return wrap(bd(a)) end
      local d = bd(#a)
      ffi.copy(d.buf, a, #a)
      return wrap(d)
    end,
    compress = zlib.compress,
    decompress = zlib.decompress,
  },
}

local GeometryStream = assert(loadfile(ROOT .. "/lib/GeometryStream.lua"))()
local V = { require = function(name)
  if name == "GeometryStream" then return GeometryStream end
  error("unexpected " .. name)
end }
local okLoad, ModuleBlob = pcall(function() return assert(loadfile(ROOT .. "/lib/ModuleBlob.lua"))(V) end)
check(okLoad and type(ModuleBlob) == "table", "lib/ModuleBlob.lua loads")
if not okLoad then
  print(("%d passed, %d failed (gen3 module blob)"):format(passed, failed))
  os.exit(1)
end

local seed = 12345
local function rnd()
  seed = (seed * 1103515245 + 12345) % 2147483648
  return seed / 2147483648
end

local function makeRecords()
  seed = 12345
  local records = { fresh = false }
  local body = GeometryStream.newSink(true)
  for i = 1, 17000 do
    local x, z = (i % 300) * 1.37 + rnd(), math.floor(i / 300) * 2.11 + rnd()
    local y = rnd() * 40 - 3
    body.pushRaw(x, y, z, x + 1 / 3, y, z, x + 1 / 3, y + 0.1, z + 1 / 7, x, y + 0.1, z + 1 / 7,
                 rnd(), rnd(), rnd(), rnd(), rnd(), rnd(), rnd(), rnd(),
                 rnd() * 2 - 1, rnd(), -rnd(), 1 / 3)
  end
  records.body = body.finish()
  local ring = GeometryStream.newSink(true)
  for i = 1, 37 do
    ring.pushRaw(-i * 16.5, 0, 700 + i, -i * 16.5 + 16, 0, 700 + i, -i * 16.5 + 16, 0, 716 + i,
                 -i * 16.5, 0, 716 + i, 0, 0, 1, 0, 1, 1, 0, 1, 0.75, 0.75, 0.75, 0.75)
  end
  records.ring = ring.finish()
  records.decisions = {
    extras = { { kind = "cut", mid = 3, rows = { 1, 2, 5 } }, { kind = "solid", rgb = { 0.1, 0.2, 1 / 3 } } },
    texH = 704,
    page = { key = "abc123", w = 256, h = 128 },
    cards = { 1.1, 2.2, 1 / 3, -0.0, 1e-300, 2 ^ 53 + 2, -7 },
    e3ds = "SV3E\0\1\2binary\255",
    flags = { [true] = false, [7] = "seven", nested = { deeper = { 1, "two", { 3 } } } },
  }
  return records
end

local function bytesOf(d)
  local t = userdataOf[d] or d
  return ffi.string(t.buf, t.size)
end

local function same(a, b, path)
  if a == b then return true end
  local ta, tb = type(a), type(b)
  if ta ~= tb then return false, path .. " type " .. ta .. "/" .. tb end
  if ta == "number" then
    if a ~= a and b ~= b then return true end
    return false, path .. " " .. tostring(a) .. "/" .. tostring(b)
  end
  if ta == "userdata" then
    if bytesOf(a) == bytesOf(b) then return true end
    return false, path .. " bytes differ"
  end
  if ta ~= "table" then return false, path .. " " .. tostring(a) .. "/" .. tostring(b) end
  for k, v in pairs(a) do
    local ok, why = same(v, b[k], path .. "." .. tostring(k))
    if not ok then return false, why end
  end
  for k in pairs(b) do
    if a[k] == nil then return false, path .. "." .. tostring(k) .. " extra" end
  end
  return true
end

local built = makeRecords()
local view = ModuleBlob.view(built)
local blob = ModuleBlob.encode(view)
check(type(blob) == "string" and #blob > 0, "encode returns a string")
local back = ModuleBlob.decode(blob)
check(type(back) == "table", "decode returns records")
local ok, why = same(view, back, "records")
check(ok, "round trip is exact: " .. tostring(why))
check(back.decisions.cards[4] == 0 and 1 / back.decisions.cards[4] < 0, "negative zero survives")
check(back.body.min[1] == built.body.min[1] and back.body.max[3] == built.body.max[3],
      "double bounds survive exactly")
check(back.figures == nil and built.figures == nil, "absent figures stay absent")

local again = makeRecords()
GeometryStream.finalize(again, false, false)
GeometryStream.finalize(back, false, false)
again.fresh = nil
ok, why = same(again, back, "final")
check(ok, "finalized mesh from the cache is byte-identical to a fresh build: " .. tostring(why))
check(back.body.expanded == true, "the large slot went through expansion on both sides")

local paged1, paged2 = makeRecords(), ModuleBlob.decode(blob)
GeometryStream.finalize(paged1, true, false)
GeometryStream.finalize(paged2, true, false)
paged1.fresh = nil
ok, why = same(paged1, paged2, "paged")
check(ok, "paged finalize matches too: " .. tostring(why))

local raw = love.data.decompress("string", "zlib", blob)
check(ModuleBlob.decode(zlib.compress(nil, nil, raw:sub(1, #raw - 9))) == nil, "a truncated blob decodes to nil")
check(ModuleBlob.decode(zlib.compress(nil, nil, raw .. "x")) == nil, "trailing bytes decode to nil")
check(ModuleBlob.decode(zlib.compress(nil, nil, "SV3X" .. raw:sub(5))) == nil, "a wrong magic decodes to nil")
check(ModuleBlob.decode(zlib.compress(nil, nil, raw:sub(1, 4) .. string.char(ModuleBlob.VERSION + 1) .. raw:sub(6))) == nil,
      "another codec version decodes to nil")
check(ModuleBlob.decode(nil) == nil and ModuleBlob.decode(42) == nil, "non-strings decode to nil")

local function reject(label, mutate)
  local v = ModuleBlob.view(makeRecords())
  mutate(v.ring, v)
  local encoded = assert(ModuleBlob.encode(v))
  local alloc, count = love.data.newByteData, 0
  love.data.newByteData = function(size) count = count + 1 return alloc(size) end
  local decoded = ModuleBlob.decode(encoded)
  love.data.newByteData = alloc
  check(not decoded and count == 0, label)
end
reject("wrong vertex count", function(r) r.n = r.n + 4 end)
reject("short buffer", function(r) r.data = wrap(bd(96)) end)
reject("fractional range", function(r) r.sections[1].count = 1.5 end)
reject("gap", function(r) r.sections[1].first = 7 end)
reject("overrun", function(r) r.sections[1].count = r.n * 6 end)
reject("incomplete coverage", function(r) r.sections = {} end)
reject("infinite bounds", function(r) r.min[1] = -math.huge end)
reject("bad figure", function(r, v)
  v.figures = { { rec = r, wx = 0, wz = 0, w = 1, y = 0 } }
  v.ring = nil
  r.sections[1].max[2] = 0 / 0
end)
local oldBytes, oldInflate = GeometryStream.MAX_BYTES, GeometryStream.MAX_INFLATED
GeometryStream.MAX_BYTES = built.body.data:getSize()
check(not ModuleBlob.decode(blob), "cumulative budget across records")
GeometryStream.MAX_BYTES = oldBytes
GeometryStream.MAX_INFLATED = #raw - 1
check(not ModuleBlob.decode(blob), "inflation stops at ceiling")
GeometryStream.MAX_INFLATED = oldInflate

local expanded = makeRecords()
GeometryStream.finalize(expanded, false, false)
check(not pcall(ModuleBlob.view, expanded), "an expanded record is refused")
check(ModuleBlob.encode(nil) == nil, "nothing to encode gives nil")
check(ModuleBlob.encode({ f = function() end }) == nil, "an unsupported value gives nil, not a bad blob")

print(("%d passed, %d failed (gen3 module blob)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
