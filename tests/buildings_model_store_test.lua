local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local ffi = require("ffi")
local function tokens(fmt)
  local out = {}
  for code, size in fmt:gmatch("([cId])(%d*)") do out[#out + 1] = { code, tonumber(size) } end
  return out
end
local dbuf, ubuf = ffi.new("double[1]"), ffi.new("uint32_t[1]")
love = { data = {
  pack = function(_, fmt, ...)
    local args, out = { ... }, {}
    for i, t in ipairs(tokens(fmt)) do
      local v = args[i]
      if t[1] == "c" then
        out[#out + 1] = v
      elseif t[1] == "I" then
        ubuf[0] = v
        out[#out + 1] = ffi.string(ubuf, 4)
      else
        dbuf[0] = v
        out[#out + 1] = ffi.string(dbuf, 8)
      end
    end
    return table.concat(out)
  end,
  unpack = function(fmt, str, pos)
    pos = pos or 1
    local out = {}
    for _, t in ipairs(tokens(fmt)) do
      if t[1] == "c" then
        out[#out + 1] = str:sub(pos, pos + t[2] - 1)
        pos = pos + t[2]
      elseif t[1] == "I" then
        assert(pos + 3 <= #str, "short")
        ffi.copy(ubuf, str:sub(pos, pos + 3), 4)
        out[#out + 1] = tonumber(ubuf[0])
        pos = pos + 4
      else
        assert(pos + 7 <= #str, "short")
        ffi.copy(dbuf, str:sub(pos, pos + 7), 8)
        out[#out + 1] = dbuf[0]
        pos = pos + 8
      end
    end
    out[#out + 1] = pos
    return unpack(out)
  end,
} }

local template = {
  id = "test_house", tiles = { { 0, 1, 2 }, { 3, 4, 5 }, { 6, 7, 8 } },
  roofRows = 10, roofBack = 2, roofFront = 2, roofCycle = { 2, 5 }, slab = 3, depth = 2, frontEave = 4,
}
local profile = { buildings = { TS = { template } } }

local modules = {}
local V = {}
function V.require(name)
  if modules[name] then return modules[name] end
  local stub = ({
    VoxAssets = { preloadProfile = function() end, quads = function() return nil end },
    TileShape = { key = function() return "TS" end },
    GridKey = { of = function(x, y) return x * 65536 + y end },
    RuntimeHooks = {},
  })[name]
  if stub then
    modules[name] = stub
    return stub
  end
  local value = assert(loadfile(ROOT .. "/lib/" .. name .. ".lua"))(V)
  modules[name] = value
  return value
end
function V.data() return profile end

local Budget = V.require("BuildBudget")
local Buildings = V.require("Buildings")
local GridKey = V.require("GridKey")

check(type(Buildings._encodeModel) == "function" and type(Buildings._decodeModel) == "function"
      and type(Buildings.modelBodies) == "function", "Buildings exposes the model codec and modelBodies")
if failed > 0 then os.exit(1) end

local pixelReads = 0
local data = {
  getPixel = function(_, px, py)
    pixelReads = pixelReads + 1
    if px % 8 == 0 or py % 8 == 0 then return 0, 0, 0, 1 end
    if (px + py) % 5 == 0 then return 0.4, 0.4, 0.4, 1 end
    if py < 10 then return 0.7, 0.7, 0.7, 1 end
    return 1, 1, 1, 1
  end,
}

local function newMap(atlasW)
  return { id = "M", def = { id = "M", width = 2, height = 2 },
           tileset = { id = "TS", imageWidth = atlasW or 32, imageHeight = 24, tilesPerRow = 4 } }
end

local function newS()
  local S = { tileAt = {}, skip = {}, shapeAt = {}, ground = {}, objectQuads = {}, margin = 0, tw = 8, th = 8 }
  for r = 1, 3 do
    for c = 1, 3 do S.tileAt[GridKey.of(1 + c, 1 + r)] = template.tiles[r][c] end
  end
  return S
end

local function fakeStore()
  local st = { blobs = {}, puts = 0, gets = 0, bodies = {} }
  st.key = function(body)
    st.bodies[#st.bodies + 1] = body
    return "k:" .. body
  end
  st.get = function(key)
    st.gets = st.gets + 1
    return st.blobs[key]
  end
  st.put = function(key, raw)
    st.puts = st.puts + 1
    st.blobs[key] = raw
  end
  return st
end

local function sameModel(a, b)
  if not (a and b) or a.n ~= b.n or a.voxels ~= b.voxels then return false end
  for i = 1, a.n * 22 do
    if a[i] ~= b[i] then return false end
  end
  return true
end

local reference
do
  Buildings.invalidate()
  local S = newS()
  Buildings.build(S, newMap(), data, 4)
  reference = S.objectQuads[1] and S.objectQuads[1].group
  check(reference ~= nil and reference.n > 0, ("plain build emits a model (%s quads)"):format(reference and reference.n))
end

do
  local store = fakeStore()
  Buildings.store = store
  Buildings.invalidate()
  pixelReads = 0
  local S1 = newS()
  Buildings.build(S1, newMap(), data, 4)
  local first = S1.objectQuads[1] and S1.objectQuads[1].group
  check(pixelReads > 0 and store.puts == 1, ("first build reads pixels (%d) and stores one model"):format(pixelReads))
  check(sameModel(first, reference), "model built with a store equals the plain build")

  Buildings.invalidate()
  pixelReads = 0
  local S2 = newS()
  Buildings.build(S2, newMap(), data, 4)
  local second = S2.objectQuads[1] and S2.objectQuads[1].group
  check(pixelReads == 0, ("second build after invalidate reads no pixels (%d getPixel calls)"):format(pixelReads))
  check(store.puts == 1, "a stored model is not written again")
  check(sameModel(second, reference), "model decoded from the store equals the plain build")
  Buildings.store = nil
end

do
  local store = fakeStore()
  Buildings.store = store
  Buildings.invalidate()
  Buildings.build(newS(), newMap(), data, 4)
  Buildings.invalidate()
  Buildings.build(newS(), newMap(64), data, 4)
  template.slab = 4
  Buildings.invalidate()
  Buildings.build(newS(), newMap(), data, 4)
  template.slab = 3
  Buildings.store = nil
  local b = store.bodies
  check(#b == 3 and b[1] ~= b[2] and b[1] ~= b[3] and b[2] ~= b[3],
        "the model key changes with the atlas size and with a template field")
  Buildings.invalidate()
  local listed = Buildings.modelBodies(newMap())
  check(#listed == 1 and listed[1] == b[1], "modelBodies lists the same key body the build asks for")
end

do
  local store = fakeStore()
  Buildings.store = store
  Buildings.invalidate()
  Budget.POLL_EVERY = 1
  local polls = 0
  Budget.poll = function()
    polls = polls + 1
    if polls == 40 then error("cancelled", 0) end
  end
  local ok, err = pcall(Buildings.build, newS(), newMap(), data, 4)
  Budget.poll = nil
  check(not ok and err == "cancelled", "a raising poll stops the build inside the model")
  check(store.puts == 0, "a cancelled build stores no model")
  check(next(Buildings.stats()) == nil, "a cancelled build keeps no partial model in memory")
  local S = newS()
  Buildings.build(S, newMap(), data, 4)
  check(sameModel(S.objectQuads[1] and S.objectQuads[1].group, reference), "the build after a cancel equals the plain build")
  Buildings.store = nil
  Budget.POLL_EVERY = 64
end

do
  local m = { 0, -0.0, 0.95, 1 / 3, 37 / 128, -12, 2 ^ 40 + 1, 1e-300 }
  for i = #m + 1, 22 do m[i] = i * 0.1 end
  m.n, m.voxels = 1, 7
  local back = Buildings._decodeModel(Buildings._encodeModel(m))
  local same = back and back.n == 1 and back.voxels == 7
  for i = 1, 22 do
    if not (back and back[i] == m[i] and 1 / back[i] == 1 / m[i]) then same = false end
  end
  check(same, "model codec round trips doubles exactly, negative zero included")
  local empty = Buildings._decodeModel(Buildings._encodeModel({ n = 0, voxels = 0 }))
  check(empty and empty.n == 0, "model codec handles an empty model")
  local good = Buildings._encodeModel(m)
  check(Buildings._decodeModel(good:sub(1, -2)) == nil and Buildings._decodeModel("junk") == nil
        and Buildings._decodeModel("xx" .. good:sub(3)) == nil,
        "a truncated or foreign blob decodes to nil")
end

if failed > 0 then
  print(("%d failed"):format(failed))
  os.exit(1)
end
print("all passed")
