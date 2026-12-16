local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
package.path = "./?.lua;./?/init.lua;" .. package.path

local function check(cond, msg)
  if not cond then error(msg or "assertion failed", 2) end
end

local function eq(a, b, msg)
  if a ~= b then
    error(string.format("%s (expected %s, got %s)",
                        msg or "mismatch", tostring(b), tostring(a)), 2)
  end
end

local gen2Active = true
local activeVersion = "gold"
package.loaded["src.core.GameVersion"] = {
  generation = function() return gen2Active and 2 or 1 end,
  get = function() return gen2Active and activeVersion or "red" end,
}

package.loaded["src.render.Assets"] = {
  register = function() end,
  imageData = function() return nil end,
}
package.loaded["src.render.PaletteFX"] = {}
package.loaded["src.render.Font"] = {
  drawBox = function() end,
  draw = function() end,
}
package.loaded["src.render.TileRenderer"] = {
  borderBlockFor = function(map) return map and map.def and map.def.borderBlock or 0 end,
  defaultAnimatedTiles = function() return nil end,
  voidFill = "trees",
}
package.loaded["src.world.OverworldController"] = {
  computeNeighbors = function(maps, id, hops)
    return {}
  end,
}
package.loaded["src.world.gen2.World"] = {
  computeNeighbors = function(maps, id, hops)
    if id == "NEW_BARK" then
      return {
        { id = "ROUTE_29", ox = -32 * 30, oy = 0 },
      }
    end
    return {}
  end,
}

local fakeGen2Maps = {
  NEW_BARK = {
    id = "NEW_BARK",
    width = 10,
    height = 9,
    environment = "TOWN",
    tileset = "TILESET_JOHTO",
    borderBlock = 5,
    blocks = {},
    connections = {
      west = { map = "ROUTE_29", offset = 0 },
    },
  },
  ROUTE_29 = {
    id = "ROUTE_29",
    width = 30,
    height = 9,
    environment = "ROUTE",
    tileset = "TILESET_JOHTO",
    borderBlock = 5,
    blocks = {},
    connections = {
      east = { map = "NEW_BARK", offset = 0 },
    },
  },
}

for i = 1, 90 do fakeGen2Maps.NEW_BARK.blocks[i] = 1 end
for i = 1, 270 do fakeGen2Maps.ROUTE_29.blocks[i] = 1 end

local fakeGen2Tilesets = {
  TILESET_JOHTO = {
    id = "TILESET_JOHTO",
    image = "assets/tilesets/johto.png",
    imageWidth = 128,
    imageHeight = 128,
    tilesPerRow = 16,
    blocks = {
      { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
    },
    collision = {
      { 0, 0, 0, 0 },
    },
    walkable = { true },
  },
}

package.loaded["src.world.gen2.Map"] = {
  new = function(def, tileset)
    local inst = {
      id = def.id,
      def = def,
      tileset = tileset,
      width = def.width,
      height = def.height,
      tileAt = function(self, tx, ty) return 0 end,
      cellCollision = function(self, cx, cy) return 0 end,
      isWaterCell = function(self, cx, cy) return false end,
      isWalkableCell = function(self, cx, cy) return true end,
    }
    return inst
  end,
  isOutdoor = function(def)
    return def and (def.environment == "TOWN" or def.environment == "ROUTE")
  end,
}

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


local storage = {}
local oldLove = _G.love
_G.love = {
  filesystem = {
    getSaveDirectory = function() return "/tmp/supervoxel69_test" end,
    getInfo = function(p)
      if storage[p] then return { size = #storage[p], type = "file" } end
      return nil
    end,
    read = function(p) return storage[p] end,
    write = function(p, data) storage[p] = data; return true end,
    remove = function(p) storage[p] = nil; return true end,
    createDirectory = function() return true end,
    getDirectoryItems = function()
      local items = {}
      for k in pairs(storage) do items[#items + 1] = k end
      return items
    end,
  },
  timer = {
    getTime = function() return 1000.0 end,
  },
  data = fakeLoveData(),
  graphics = {
    newMesh = function(format, source, drawMode, usage)
      local mesh = {
        setVertices = function() end,
        setVertexMap = function() end,
        release = function() end,
      }
      return mesh
    end,
    newCanvas = function(w, h)
      return {
        setFilter = function() end,
        release = function() end,
      }
    end,
  },
}

local loadedModules = {}
local activeGame = nil
local V = {}
V.require = function(name)
  if loadedModules[name] then return loadedModules[name] end
  local fn = assert(loadfile(ROOT .. "/lib/" .. name .. ".lua"))
  local m = fn(V)
  loadedModules[name] = m
  return m
end
local memStore = {}
V.mod = {
  game = nil,
  storage = {
    context = function(self, game)
      if game ~= activeGame then return nil, "wrong_live_game" end
      return { playthroughId = "test_gen2" }
    end,
    dir = function(self, game) return "cache/test_gen2" end,
    writeBytes = function(self, game, key, bytes)
      if game ~= activeGame then return false, "wrong_live_game" end
      memStore[key] = bytes; return true
    end,
    readBytes = function(self, game, key)
      if game ~= activeGame then return nil, "wrong_live_game" end
      return memStore[key]
    end,
    write = function(self, game, key, tbl)
      if game ~= activeGame then return false, "wrong_live_game" end
      memStore[key] = tbl; return true
    end,
    read = function(self, game, key)
      if game ~= activeGame then return nil, "wrong_live_game" end
      return memStore[key]
    end,
    list = function(self, game, prefix)
      local out = {}
      for k in pairs(memStore) do
        if k:sub(1, #prefix) == prefix then out[#out + 1] = k end
      end
      return out
    end,
    delete = function(self, game, key)
      if game ~= activeGame then return false, "wrong_live_game" end
      memStore[key] = nil; return true
    end,
  },
}

loadedModules["RuntimeHooks"] = {
  gameOwner = function() return {} end,
  liveGame = function() return activeGame end,
  borderBlockFor = function(map)
    return map and map.def and map.def.borderBlock or 0
  end,
  treeVoidFill = function() return false end,
  isOutdoor = function(def)
    return def and (def.environment == "TOWN" or def.environment == "ROUTE")
  end,
}

local cacheFiles = {}
V.mod.cache = {
  read = function(_, rel) return cacheFiles[rel] end,
  write = function(_, rel, bytes) cacheFiles[rel] = bytes; return true end,
  delete = function(_, rel) cacheFiles[rel] = nil; return true end,
  exists = function(_, rel) return cacheFiles[rel] ~= nil end,
  info = function(_, rel) return cacheFiles[rel] and { size = #cacheFiles[rel] } end,
}

local MeshCache = V.require("MeshCache")
local GeometrySnapshot = V.require("GeometrySnapshot")
local MeshPrefetchPolicy = V.require("MeshPrefetchPolicy")
local ChunkMesher = V.require("ChunkMesher")
local GoldAtlas = V.require("GoldAtlas")

local rawAtlas = { marker = "native-atlas" }
local atlas, colored = GoldAtlas.forMap({}, { tileset = { image = "crystal.png" } },
                                       rawAtlas)
check(atlas == rawAtlas and colored == false,
      "Gen 2 must keep the native atlas when private palette helpers are absent")

local masks = MeshPrefetchPolicy.masks(fakeGen2Maps, "NEW_BARK", 2)
check(masks and #masks == 1, "masks must resolve the Gen 2 Route 29 connection")
eq(masks[1][1], -32 * 30, "neighbor ox matches")
eq(masks[1][3], 0, "neighbor right bound matches")

local testMap = package.loaded["src.world.gen2.Map"].new(
  fakeGen2Maps.NEW_BARK, fakeGen2Tilesets.TILESET_JOHTO
)
testMap.tileset.tilePalettes = { 1, 2, 3 }
local snap = GeometrySnapshot.fromMap(testMap)
eq(snap.map.def.environment, "TOWN", "snapshot captures def.environment")
check(snap.tileset.tilePalettes ~= nil, "snapshot captures tileset.tilePalettes")
eq(snap.derived.gen, 2, "snapshot derives the generation")
eq(snap.derived.outdoor, true, "snapshot derives the outdoor flag from RuntimeHooks")

local pixels = love.data.newByteData("johto-atlas")
local params = { border = 12, masks = masks }
local keys = {}
for _, version in ipairs({ "gold", "silver", "crystal" }) do
  activeVersion = version
  keys[version] = MeshCache.key(GeometrySnapshot.fromMap(testMap), params, pixels)
end
check(keys.gold == keys.silver and keys.silver == keys.crystal,
      "identical Johto map content shares one cache entry across Gen 2 versions")
activeVersion = "gold"
local widerDef = {}
for k, v in pairs(fakeGen2Maps.NEW_BARK) do widerDef[k] = v end
widerDef.width = 11
local wider = package.loaded["src.world.gen2.Map"].new(widerDef,
                                                      fakeGen2Tilesets.TILESET_JOHTO)
check(MeshCache.key(GeometrySnapshot.fromMap(wider), params, pixels) ~= keys.gold,
      "Gen 2 map dimensions must change the cache key")

local savedThread = love.thread
love.thread = nil
check(not ChunkMesher.threaded(), "no love.thread means the synchronous fallback")
local body = ChunkMesher.get(testMap, true)
check(body, "Gen 2 synchronous build produces a body mesh")
check(ChunkMesher.pending() == 0, "the synchronous build leaves nothing queued")
local terrain = ChunkMesher.sections(testMap, "body")
check(type(terrain) == "table" and #terrain >= 1, "the body mesh carries draw sections")
local quads = 0
for _, sec in ipairs(terrain) do
  check(sec.first == quads * 6 + 1, "sections are contiguous draw ranges")
  quads = quads + sec.count / 6
end
check(ChunkMesher.stats().built >= 1, "stats count the synchronous build")
check(ChunkMesher.warm("ROUTE_29", function() return nil end, MeshPrefetchPolicy.WARM),
      "warm accepts a map id")
ChunkMesher.pump(true)
check(ChunkMesher.warmPending() == 0, "the synchronous fallback drops warm jobs")
ChunkMesher.release(testMap.id)
love.thread = savedThread

_G.love = oldLove
print("gen2_precache_test: ok")
