local probe = io.open("src/core/Data.lua", "r")
if probe then
  probe:close()
else
  local status = os.execute(("cd ../.. && %s mods/supervoxel69/tests/supervoxel69_cache_test.lua")
    :format(arg[-1] or "luajit"))
  os.exit((status == 0 or status == true) and 0 or 1)
end
package.path = "./?.lua;./?/init.lua;" .. package.path
local ffi = require("ffi")

local function fakeLoveData()
  local BD = {}
  BD.__index = BD
  local function bd(size)
    return setmetatable({ size = size, buf = ffi.new("uint8_t[?]", math.max(size, 1)) }, BD)
  end
  function BD:getFFIPointer() return self.ptr or self.buf end
  function BD:getSize() return self.size end
  function BD:getString() return ffi.string(self:getFFIPointer(), self.size) end
  function BD:release() self.released = true end
  local CODES = {
    B = { "uint8_t", 1 }, H = { "uint16_t", 2 }, I4 = { "uint32_t", 4 },
    i4 = { "int32_t", 4 }, f = { "float", 4 },
  }
  local function codes(fmt)
    local out, i = {}, 1
    if fmt:sub(1, 1) == "<" then i = 2 end
    while i <= #fmt do
      local two = fmt:sub(i, i + 1)
      if CODES[two] then
        out[#out + 1] = CODES[two]
        i = i + 2
      else
        out[#out + 1] = assert(CODES[fmt:sub(i, i)], "fake pack code " .. fmt:sub(i, i))
        i = i + 1
      end
    end
    return out
  end
  local function hashString(s)
    local words = {}
    for seed = 1, 4 do
      local h = 2166136261 + seed * 7919
      for i = 1, #s do
        h = bit.bxor(h, s:byte(i))
        h = bit.tobit(h * 16777619)
      end
      words[seed] = h
    end
    return ffi.string(ffi.new("int32_t[4]", words), 16)
  end
  local function asString(v)
    if type(v) == "string" then return v end
    if type(v) == "table" and v.getString then return v:getString() end
    error("fake hash needs data")
  end
  return {
    newByteData = function(a, off, size)
      if type(a) == "number" then return bd(a) end
      if type(a) == "string" then
        local d = bd(#a)
        ffi.copy(d.buf, a, #a)
        return d
      end
      local d = setmetatable({ size = size, parent = a }, BD)
      d.ptr = ffi.cast("uint8_t*", a:getFFIPointer()) + off
      return d
    end,
    pack = function(_, fmt, ...)
      local list, size = codes(fmt), 0
      for _, c in ipairs(list) do size = size + c[2] end
      local buf = ffi.new("uint8_t[?]", math.max(size, 1))
      local o = 0
      for i, c in ipairs(list) do
        ffi.cast(c[1] .. "*", buf + o)[0] = select(i, ...)
        o = o + c[2]
      end
      return ffi.string(buf, size)
    end,
    unpack = function(fmt, s, pos)
      pos = pos or 1
      local out = {}
      for i, c in ipairs(codes(fmt)) do
        assert(pos + c[2] - 1 <= #s, "fake unpack past end")
        local tmp = ffi.new("uint8_t[?]", c[2])
        ffi.copy(tmp, s:sub(pos, pos + c[2] - 1), c[2])
        out[i] = tonumber(ffi.cast(c[1] .. "*", tmp)[0])
        pos = pos + c[2]
      end
      out[#out + 1] = pos
      return unpack(out)
    end,
    compress = function(_, _, s) return "Z" .. s end,
    decompress = function(_, _, s)
      assert(s:sub(1, 1) == "Z", "fake zlib")
      return s:sub(2)
    end,
    hash = function(_, v) return hashString(asString(v)) end,
    encode = function(_, _, s)
      return (s:gsub(".", function(ch) return ("%02x"):format(ch:byte()) end))
    end,
  }
end

_G.love = _G.love or {}
_G.love.data = fakeLoveData()

local T = require("tests.modkit")
local Data = require("src.core.Data")
Data:load()

local run = T.sdk.loadMod("mods/supervoxel69", { data = Data })
T.eq(#run.errors, 0, "loads clean")

local exports = run.loader.exports.supervoxel69
local optionsState = { modOptions = {} }
exports.lib.mod.options = {
  get = function(_, key) return optionsState.modOptions.supervoxel69[key] end,
}
local fakeGame = { save = { options = optionsState },
                   writeOptions = function() end }
local MeshCache = exports.lib.require("MeshCache")
local ChunkMesher = exports.lib.require("ChunkMesher")
local CacheFeature = exports.lib.require("CacheFeature")
local GeometryBuilder = exports.lib.require("GeometryBuilder")
local GeometryStream = exports.lib.require("GeometryStream")
local Structures = exports.lib.require("Structures")
local Buildings = exports.lib.require("Buildings")
local WorkerPool = exports.lib.require("WorkerPool")
for _, gone in ipairs({ "CachePrebuild", "CachePrebuildScreen", "CacheManifest",
                       "CacheStorage", "CacheDecodePool", "MeshQueue", "WorkerAtlas" }) do
  T.check(not pcall(exports.lib.require, gone),
          gone .. " is gone: the cache needs no player chores")
end
T.check(GeometryStream.ffi == nil, "the sandboxed main thread has no ffi")

local cacheFiles = {}
exports.lib.mod.cache = {
  read = function(_, rel) return cacheFiles[rel] end,
  write = function(_, rel, bytes) cacheFiles[rel] = bytes; return true end,
  delete = function(_, rel) cacheFiles[rel] = nil; return true end,
  exists = function(_, rel) return cacheFiles[rel] ~= nil end,
  info = function(_, rel) return cacheFiles[rel] and { size = #cacheFiles[rel] } end,
}
MeshCache._resetForTests()
T.check(MeshCache.available(), "mod.cache is the installation-wide geometry store")

local TREE_WALL_BLOCK = 0x0F
local function mapShims()
  local Map = {
    isOutdoor = function(def)
      if def.outdoor ~= nil then return def.outdoor end
      return def.tileset == "OVERWORLD"
    end,
    blockAt = function(self, bx, by)
      if bx < 0 or by < 0 or bx >= self.def.width or by >= self.def.height then
        return self.def.borderBlock
      end
      return self.def.blocks[by * self.def.width + bx + 1]
    end,
    tileAt = function(self, tx, ty)
      local bx, by = math.floor(tx / 4), math.floor(ty / 4)
      local block = self.tileset.blocks[self:blockAt(bx, by) + 1]
      local ix = (ty % 4) * 4 + (tx % 4) + 1
      return block[ix]
    end,
    cellTile = function(self, cx, cy)
      return self:tileAt(cx * 2, cy * 2 + 1)
    end,
    inBounds = function(self, cx, cy)
      return cx >= 0 and cy >= 0 and cx < self.def.width * 2
             and cy < self.def.height * 2
    end,
    isWalkableCell = function(self, cx, cy)
      return self.walkable and self.walkable[self:cellTile(cx, cy)] or false
    end,
    isGrassCell = function(self, cx, cy)
      if not self:inBounds(cx, cy) then return false end
      local grass = self.tileset.grassTile
      return grass ~= nil and self:cellTile(cx, cy) == grass
    end,
    isWaterCell = function(self, cx, cy)
      return self.waterTiles and self.waterTiles[self:cellTile(cx, cy)] or false
    end,
  }
  return Map
end
local TestMap = mapShims()
package.loaded["src.render.TileRenderer"] = {
  voidFill = "trees",
  borderBlockFor = function(map)
    if map.def.tileset == "OVERWORLD" then
      return TREE_WALL_BLOCK
    end
    return map.def.borderBlock
  end,
  defaultAnimatedTiles = function() return nil end,
}
package.loaded["src.render.Assets"] = {
  register = function() end,
  imageData = function() return nil end,
}
package.loaded["src.world.Map"] = TestMap
local function parityMap(id)
  local testBlocks = {}
  for i = 1, 16 do testBlocks[i] = 1 end
  local realMap = {
    id = id or "PARITY_CITY",
    def = { width = 4, height = 4, blocks = testBlocks,
            borderBlock = 1, tileset = "PARITY" },
    tileset = {
      id = "PARITY", image = "parity.png", tilesPerRow = 16,
      imageWidth = 128, imageHeight = 48,
      blocks = { { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 },
                 { 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2 } },
    },
    walkable = { [1] = true, [2] = true },
    waterTiles = {},
    doorTiles = {},
  }
  for _, name in ipairs({ "tileAt", "blockAt", "cellTile", "inBounds",
                          "isWalkableCell", "isGrassCell", "isWaterCell" }) do
    realMap[name] = TestMap[name]
  end
  return realMap
end

local function quadsOf(map, variant, masks, border)
  local sink, water = GeometryStream.newSink(true), GeometryStream.newSink(true)
  GeometryBuilder.emit(map, variant, masks, sink, water, border)
  local rec, wrec = sink.finish(), water.finish()
  Structures.release(map.id)
  return (rec and rec.quads or 0) + (wrec and wrec.quads or 0)
end

do
  local realMap = parityMap()
  local border = GeometryBuilder.MAX_BORDER
  local body = quadsOf(realMap, "body", nil, border)
  local ring = quadsOf(realMap, "ring", nil, border)
  local full = quadsOf(realMap, "full", nil, border)
  T.check(body > 0 and ring > 0, "body and ring both emit geometry")
  T.eq(body, quadsOf(realMap, "full", nil, 0), "body matches the full geometry with no border")
  T.check(full >= body, "full geometry contains the body")
  local side = 16 + 2 * border
  T.eq(ring, side * side - 16 * 16, "the ring draws one flat quad per border tile")
  local seamMasks = { { 128, 0, 256, 128 } }
  T.eq(quadsOf(realMap, "body", seamMasks, border), body,
       "a neighbour mask never removes body geometry")
  T.eq(quadsOf(realMap, "ring", seamMasks, border), ring - 16 * 16,
       "the ring drops exactly the tiles a neighbour masks")
  T.check(quadsOf(realMap, "ring", nil, 4) < ring, "a smaller border radius emits a smaller ring")
  T.eq(quadsOf(realMap, "ring", nil, 0), 0, "border radius zero emits no ring")
  T.eq(quadsOf(realMap, "ring", nil, 999), ring, "the ring is bounded at MAX_BORDER")

  local structureState = Structures.forMap(realMap)
  T.check(type(structureState.shapeAt) == "table"
          and type(structureState.tileAt) == "table",
          "structures exposes resolved shape and tile grids")
  T.check(type(structureState.grassQuads) == "table"
          and type(structureState.flowerQuads) == "table"
          and type(structureState.figures) == "table",
          "structures keeps vegetation and figure streams separate")
  T.eq(Structures.forMap(realMap), structureState,
       "structures reuses the same per-map analysis result")
  T.check(Structures.release(realMap.id),
          "structures releases completed map analysis")
  T.check(type(Buildings.stats()) == "table",
          "buildings retains an inspectable template-model boundary")

  local records = GeometryBuilder.buildRecords(realMap, nil, border)
  T.check(records.body and records.ring and records.body.sections,
          "buildRecords returns sectioned body and ring records")
  T.check(not Structures.release(realMap.id), "buildRecords frees the map analysis itself")
  GeometryStream.releaseRecords(records)
end

do
  local oldThread = _G.love.thread
  _G.love.thread = nil
  WorkerPool._resetForTests()
  T.check(not ChunkMesher.threaded(), "no threads means the synchronous fallback")
  local meshes = 0
  _G.love.graphics = _G.love.graphics or {}
  local oldNewMesh = _G.love.graphics.newMesh
  _G.love.graphics.newMesh = function()
    meshes = meshes + 1
    return { setVertexMap = function() end, release = function() end }
  end
  local realMap = parityMap("SYNC_CITY")
  T.check(ChunkMesher.get(realMap, true), "synchronous get returns the body mesh")
  local terrain = ChunkMesher.sections(realMap, "body")
  T.check(type(terrain) == "table" and #terrain >= 1 and terrain[1].first == 1,
          "the body mesh carries draw sections")
  T.check(ChunkMesher.peek(realMap, false), "the ring mesh is built alongside the body")
  T.check(meshes >= 2, "body and ring upload as separate meshes")
  T.eq(ChunkMesher.pending(), 0, "nothing stays queued after a synchronous get")
  local before = meshes
  ChunkMesher.refresh(realMap.id)
  T.check(ChunkMesher.pending() > 0, "a block refresh queues a rebuild of the live map")
  for _ = 1, 200 do
    if ChunkMesher.pending() == 0 then break end
    ChunkMesher.pump(true)
  end
  T.eq(ChunkMesher.pending(), 0, "the refresh rebuild runs without a loader")
  T.check(meshes > before, "a block refresh uploads new meshes")
  T.check(ChunkMesher.setBorderRadius(6), "the border radius is adjustable")
  T.eq(ChunkMesher.borderRadius(), 6, "the border radius reads back")
  ChunkMesher.setBorderRadius(GeometryBuilder.MAX_BORDER)
  ChunkMesher.release(realMap.id)
  T.check(ChunkMesher.peek(realMap, true) == nil, "release drops the entry")
  _G.love.graphics.newMesh = oldNewMesh
  _G.love.thread = oldThread
  WorkerPool._resetForTests()
end

do
  local savedPlatform = package.loaded["src.core.Platform"]
  package.loaded["src.core.Platform"] = { detect = function() return { mobile = true } end }
  local warmed = {}
  local savedWarm, savedThreaded, savedPending, savedWarmPending, savedLive =
    ChunkMesher.warm, ChunkMesher.threaded, ChunkMesher.pending, ChunkMesher.warmPending,
    ChunkMesher.liveData
  local liveMaps = { HOME = { width = 1, height = 1 }, LAB = { width = 1, height = 1 },
                     ROUTE = { width = 2, height = 2 } }
  ChunkMesher.liveData = function() return nil, nil, liveMaps, {} end
  ChunkMesher.warm = function(id) warmed[#warmed + 1] = id return true end
  ChunkMesher.threaded = function() return true end
  ChunkMesher.pending = function() return 0 end
  ChunkMesher.warmPending = function() return 0 end
  local game = { world = { map = { id = "HOME", def = { id = "HOME",
    warps = { { map = "LAB" }, { map = "LAB" }, { map = "HOME" } } } } } }
  local phone = CacheFeature.new({})
  phone.tick(1, game, false)
  phone.tick(1, game, false)
  T.eq(#warmed, 1, "phones never run the whole-game warm-up")
  T.eq(warmed[1], "LAB", "phones still prefetch the warp destination once")
  warmed = {}
  package.loaded["src.core.Platform"] = { detect = function() return {} end }
  local desk = CacheFeature.new({})
  desk.tick(1, game, false)
  desk.tick(1, game, false)
  T.check(#warmed >= 2 and warmed[1] == "LAB" and warmed[2] == "HOME",
          "desktop prefetches the warp, then warms the game in the background")
  MeshCache.MAX_BYTES, MeshCache._savedMax = 0, MeshCache.MAX_BYTES
  local full = CacheFeature.new({})
  local before = #warmed
  full.tick(1, { world = { map = { id = "X", def = { id = "X" } } } }, false)
  full.tick(1, { world = { map = { id = "X", def = { id = "X" } } } }, false)
  T.eq(#warmed, before, "warm-up stops once the cache is near its cap")
  MeshCache.MAX_BYTES = MeshCache._savedMax
  MeshCache._savedMax = nil
  ChunkMesher.warm, ChunkMesher.threaded, ChunkMesher.pending, ChunkMesher.warmPending,
    ChunkMesher.liveData = savedWarm, savedThreaded, savedPending, savedWarmPending, savedLive
  package.loaded["src.core.Platform"] = savedPlatform
end

run.release()
T.finish("supervoxel69_cache")
