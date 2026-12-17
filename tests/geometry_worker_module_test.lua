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
function BD:getString() return ffi.string(self.buf, self.size) end
function BD:release() self.released = true end
local inner = setmetatable({}, { __mode = "k" })
local function wrap(t)
  local u = newproxy(true)
  local mt = getmetatable(u)
  mt.__index = function(_, k)
    local v = t[k]
    if type(v) == "function" then return function(_, ...) return v(t, ...) end end
    return v
  end
  inner[u] = t
  return u
end

local function carry(v)
  if inner[v] then
    local t = inner[v]
    local d = bd(t.size)
    ffi.copy(d.buf, t.buf, t.size)
    return wrap(d)
  end
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = carry(x) end
  return out
end

local channels = {}
local function channel(name)
  local q = channels[name]
  if q then return q end
  local items = {}
  q = {
    items = items,
    push = function(_, v) items[#items + 1] = carry(v) end,
    pop = function() return table.remove(items, 1) end,
    peek = function() return items[1] end,
    clear = function() for i = #items, 1, -1 do items[i] = nil end end,
  }
  q.demand = function()
    local v = table.remove(items, 1)
    if v == nil then return { cmd = "quit" } end
    if v.cmd == "hook" then v.fn() return q.demand() end
    return v
  end
  channels[name] = q
  return q
end

local moduleLoads = 0
local MODULE_SRC = [[
local V = ...
local GeometryStream = V.require("GeometryStream")
return { build = function(snap, cmd, progress)
  local sink = GeometryStream.newSink(true)
  for i = 1, snap.quads do
    progress(0.8 * i / snap.quads)
    local x = i * 1.25 + 1 / 3
    sink.pushRaw(x, 0, 0, x + 1, 0, 0, x + 1, 1 / 7, 1, x, 1 / 7, 1,
                 0, 0, 1, 0, 1, 1, 0, 1, 0.9, 0.8, 0.7, 1 / 3)
  end
  return { body = sink.finish(), decisions = { texH = 704, cards = { 1 / 3, 2.2 } } }
end }
]]

_G.love = {
  thread = { getChannel = channel },
  timer = { getTime = os.clock },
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
  filesystem = {
    load = function(path)
      if path:match("fake/Mesher%.lua$") then
        moduleLoads = moduleLoads + 1
        return loadstring(MODULE_SRC)
      end
      return loadfile(path)
    end,
    read = function(path)
      local f = io.open(path, "rb")
      if not f then return nil end
      local s = f:read("*a")
      f:close()
      return s
    end,
  },
}
for _, m in ipairs({ "love.thread", "love.timer", "love.filesystem", "love.image", "love.data" }) do
  package.preload[m] = function() return true end
end

if not io.open(ROOT .. "/lib/ModuleBlob.lua", "rb") then
  check(false, "lib/ModuleBlob.lua exists")
  print(("%d passed, %d failed (geometry worker module)"):format(passed, failed))
  os.exit(1)
end

local SUFFIX = "#7"
local cmdCh, outCh, cancelCh = channel("sv69_geom_cmd" .. SUFFIX), channel("sv69_geom_out" .. SUFFIX),
  channel("sv69_geom_cancel" .. SUFFIX)
local function job(gen, extra)
  local c = { cmd = "build", gen = gen, mapId = "MAP" .. gen, root = ROOT, module = "fake/Mesher",
              key = "k", wantBlob = true, snapshot = { quads = 300 }, paged = false,
              faceShade = { 1, 1, 1, 1, 1, 1 }, faceCorners = true }
  for k, v in pairs(extra or {}) do c[k] = v end
  return c
end

cmdCh:push(job(1))
cmdCh:push({ cmd = "hook", fn = function() end })
local blobBox = {}
cmdCh:push({ cmd = "hook", fn = function()
  for _, m in ipairs(outCh.items) do
    if m.kind == "blob" and m.gen == 1 then blobBox.blob = m.blob end
  end
  cmdCh.items[#cmdCh.items + 1] = job(2, { cached = blobBox.blob, wantBlob = false })
  cancelCh:push({ [3] = true })
  cmdCh.items[#cmdCh.items + 1] = job(3)
  cmdCh.items[#cmdCh.items + 1] = { cmd = "hook", fn = function() cancelCh:clear() cancelCh:push({ [99] = true }) end }
  cmdCh.items[#cmdCh.items + 1] = job(4, { wantBlob = false })
  local stream = dofile(ROOT .. "/lib/GeometryStream.lua")
  local codec = assert(loadfile(ROOT .. "/lib/ModuleBlob.lua"))({ require = function() return stream end })
  local bad = assert(codec.decode(blobBox.blob))
  bad.body.n = bad.body.n + 4
  cmdCh.items[#cmdCh.items + 1] = job(5, { cached = assert(codec.encode(bad)), wantBlob = false })
end })

local ok, err = pcall(assert(loadfile(ROOT .. "/workers/geometry_worker.lua")), 1, SUFFIX)
check(ok, "the worker loop runs to quit: " .. tostring(err))

local by = {}
for _, m in ipairs(outCh.items) do
  local g = m.gen or m.job
  if g then
    by[g] = by[g] or {}
    by[g][#by[g] + 1] = m
  end
end
local function find(g, kind)
  for _, m in ipairs(by[g] or {}) do if m.kind == kind then return m end end
end

local d1, b1 = find(1, "done"), find(1, "blob")
check(d1 and d1.source == "build" and d1.records, "a fresh module job builds")
check(b1 and type(b1.blob) == "string" and b1.key == "k", "a fresh module job sends a cache blob")
local progress = 0
for _, m in ipairs(by[1] or {}) do if m.kind == "progress" then progress = progress + 1 end end
check(progress > 0 and progress <= 51, "progress is sent, throttled (" .. progress .. " messages)")

local d2 = find(2, "done")
check(d2 and d2.source == "cache", "a cached blob is decoded instead of rebuilt")
check(find(2, "blob") == nil, "a cache hit sends no new blob")
local function bytes(rec) return rec and rec.data and ffi.string(rec.data:getFFIPointer(), rec.data:getSize()) end
if d1 and d2 and d1.records and d2.records then
  local r1, r2 = d1.records.body, d2.records.body
  check(r1.n == r2.n and r1.quads == r2.quads, "the cached mesh has the same counts")
  check(bytes(r1) == bytes(r2) and #bytes(r1) > 0, "the cached mesh bytes match the built mesh")
  check(r1.min[1] == r2.min[1] and r1.max[2] == r2.max[2], "the cached bounds match")
  check(d2.records.decisions and d2.records.decisions.cards[1] == 1 / 3, "decisions survive the cache")
end

check(find(3, "cancelled") ~= nil, "a cancelled module job reports cancelled")
check(find(3, "done") == nil and find(3, "error") == nil and find(3, "blob") == nil,
      "a cancelled job sends no mesh, error or blob")
local rebuilt = find(5, "done")
check(rebuilt and rebuilt.source == "build" and find(5, "blob"), "invalid cache rebuilt and replaced")
local d4 = find(4, "done")
check(d4 and d4.source == "build", "a cancel for another job does not stop this one")
check(moduleLoads == 2, "the module is reloaded after a cancel (loads " .. moduleLoads .. ")")

print(("%d passed, %d failed (geometry worker module)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
