local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local function check(condition, message)
  if not condition then error(message, 0) end
end

local ffi = require("ffi")
local zlib = dofile(ROOT .. "/tests/support/zlib.lua")

local function fakeLoveData()
  local BD = {}
  BD.__index = BD
  local function bd(size)
    return setmetatable({ size = size, buf = ffi.new("uint8_t[?]", math.max(size, 1)) }, BD)
  end
  function BD:getFFIPointer()
    assert(not self.released, "Cannot use object after it has been released.")
    return self.ptr or self.buf
  end
  function BD:getSize()
    assert(not self.released, "Cannot use object after it has been released.")
    return self.size
  end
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
    compress = zlib.compress,
    decompress = zlib.decompress,
    hash = function(_, v) return hashString(asString(v)) end,
    encode = function(_, _, s)
      return (s:gsub(".", function(ch) return ("%02x"):format(ch:byte()) end))
    end,
  }
end

_G.love = _G.love or {}
_G.love.data = fakeLoveData()

local GeometryStream = assert(loadfile(ROOT .. "/lib/GeometryStream.lua"))()
local GeometryBuilder = assert(loadfile(ROOT .. "/lib/GeometryBuilder.lua"))({
  require = function()
    return {}
  end,
})
local GeometryProfile = assert(loadfile(ROOT .. "/lib/GeometryProfile.lua"))()
local GeometrySnapshot = assert(loadfile(ROOT .. "/lib/GeometrySnapshot.lua"))({
  require = function(name) error("unexpected snapshot dependency: " .. name) end,
})
local AtlasLiveSet = assert(loadfile(ROOT .. "/lib/AtlasLiveSet.lua"))()
local AtlasPrewarmPolicy = assert(loadfile(ROOT .. "/lib/AtlasPrewarmPolicy.lua"))()

local function readSource(rel)
  local file = assert(io.open(ROOT .. "/" .. rel, "rb"))
  local source = file:read("*a") or ""
  file:close()
  return source
end

do
  local retained, previous = AtlasLiveSet.advance({ ROUTE_1 = true }, nil)
  check(retained.ROUTE_1 and previous.ROUTE_1,
        "first live atlas set must retain current route")
  retained, previous = AtlasLiveSet.advance({ ROUTE_2 = true }, previous)
  check(retained.ROUTE_1 and retained.ROUTE_2,
        "route crossing must retain prior atlas through handoff")
  retained = AtlasLiveSet.advance({ ROUTE_3 = true }, previous)
  check(not retained.ROUTE_1 and retained.ROUTE_2 and retained.ROUTE_3,
        "atlas retention must cap lifetime to current and prior live sets")
end

do
  local current = { id = "CURRENT" }
  local direct = { id = "DIRECT" }
  local distant = { id = "DISTANT" }
  local maps = AtlasPrewarmPolicy.maps(current, {
    { map = direct }, { map = current }, { map = distant },
  })
  check(#maps == 1 and maps[1] == current,
        "atlas prewarm must prime only the destination map")
end

do
  local savedAssets = package.loaded["src.render.Assets"]
  local savedRenderer = package.loaded["src.render.TileRenderer"]
  local savedPalette = package.loaded["src.render.PaletteFX"]
  package.loaded["src.render.Assets"] = { register = function() end }
  package.loaded["src.render.TileRenderer"] = {}
  package.loaded["src.render.PaletteFX"] = {}
  local TerrainAtlas = assert(loadfile(ROOT .. "/lib/TerrainAtlas.lua"))({
    require = function(name)
      if name == "AtlasLiveSet" then return AtlasLiveSet end
      error("unexpected atlas dependency: " .. tostring(name))
    end,
  })
  local staticMap = {
    id = "STATIC", renderer = { image = {} },
    tileset = { image = "tiles/static.png", animatedTiles = {} },
  }
  TerrainAtlas.forMap(staticMap, nil)
  TerrainAtlas.forMap(staticMap, nil)
  check(TerrainAtlas.metrics().fallbacks == 0,
        "non-animated atlas is healthy and must not count as a fallback")
  package.loaded["src.render.Assets"] = savedAssets
  package.loaded["src.render.TileRenderer"] = savedRenderer
  package.loaded["src.render.PaletteFX"] = savedPalette
end


do
  local live = {
    ROUND_RING = 12,
    HULL_BILLBOARDS = true,
    BILLBOARD_CROSS = true,
  }
  local snapshot = GeometryProfile.capture(live)
  local worker = {
    ROUND_RING = 4,
    HULL_BILLBOARDS = false,
    BILLBOARD_CROSS = false,
  }
  check(GeometryProfile.apply(worker, snapshot),
        "worker geometry profile must accept a live snapshot")
  check(worker.ROUND_RING == live.ROUND_RING
        and worker.HULL_BILLBOARDS == live.HULL_BILLBOARDS
        and worker.BILLBOARD_CROSS == live.BILLBOARD_CROSS,
        "worker geometry must match the live sprite-stack profile")

  check(readSource("lib/ChunkMesher.lua"):find("GeometryProfile.capture(Structures)", 1, true),
        "mesh jobs must capture the live geometry profile")

  local workerSource = readSource("workers/geometry_worker.lua")
  local profileApply = assert(workerSource:find(
    "GeometryProfile.apply(Structures, cmd.profile)", 1, true),
    "worker must apply the captured geometry profile")
  local geometryBuild = assert(workerSource:find(
    "GeometryBuilder.buildRecords", 1, true), "worker build missing")
  check(profileApply < geometryBuild,
        "worker must apply the live profile before building geometry")
  check(workerSource:find("GeometryStream.encode", 1, true),
        "worker must encode cache blobs")
  check(workerSource:find("GeometryStream.finalize(records, cmd.paged, view ~= nil)", 1, true),
        "worker must keep compact data alive for the blob it encodes after upload")
end

do
  local ranges = GeometryBuilder.ringRanges(4, 3, 2)
  local visited = 0
  for rowIndex, row in ipairs(ranges) do
    local ty = rowIndex - 3
    for _, range in ipairs(row) do
      check(range[1] <= range[2], "ring range must be non-empty")
      for tx = range[1], range[2] do
        check(not (tx >= 0 and tx < 4 and ty >= 0 and ty < 3),
              "ring traversal must not scan body cells")
        visited = visited + 1
      end
    end
  end
  check(visited == (4 + 4) * (3 + 4) - 4 * 3,
        "ring traversal must visit only the outer ring")
end


do
  local buildings = assert(io.open(ROOT .. "/lib/Buildings.lua", "rb"))
  local source = buildings:read("*a") or ""
  buildings:close()
  check(source:find("p.top[2] or p.top[1]", 1, true),
        "single-row upright top bands must not fail Gen1 precache")

  local structures = assert(io.open(ROOT .. "/lib/Structures.lua", "rb"))
  source = structures:read("*a") or ""
  structures:close()
  check(source:find("or (offBody and canopyVoxQuads(\"card\")) or nil", 1, true)
        and source:find("local list = ring and S.ringVox or S.voxQuads", 1, true),
        "border ring scenery goes to the masked ringVox slot at the card tier")
end

local function quad(x, z, w, y, shade)
  y = y or 0
  return {
    { x, y, z }, { x + w, y, z }, { x + w, y + 4, z + w }, { x, y + 4, z + w },
  }, { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }, shade or 1
end

local function floats(rec)
  local p = ffi.cast("const float*", rec.data:getFFIPointer())
  local out = {}
  for i = 0, rec.n * 6 - 1 do out[i + 1] = p[i] end
  return out
end

do
  local sink = GeometryStream.newSink(true)
  sink.push(quad(300, 10, 8))
  sink.push(quad(0, 300, 8))
  sink.push(quad(0, 0, 8))
  sink.push(quad(16, 16, 8, 2, { 0.5, 0.6, 0.7, 0.8 }))
  local rec = sink.finish()
  check(rec and rec.n == 16 and rec.quads == 4, "sink must count every quad")
  check(#rec.sections == 3, "sink must bucket quads into 256-unit sections")
  local s1, s2, s3 = rec.sections[1], rec.sections[2], rec.sections[3]
  check(s1.first == 1 and s1.count == 12, "first section covers the two origin quads")
  check(s2.first == 13 and s2.count == 6, "sections are ordered by z then x")
  check(s3.first == 19 and s3.count == 6 and s3.min[3] == 300,
        "the far-z section comes last")
  check(rec.min[1] == 0 and rec.max[1] == 308 and rec.max[3] == 308,
        "record bounds must cover every section")
  check(GeometryStream.newSink(true).finish() == nil, "an empty sink returns nil")
  local flat = GeometryStream.newSink(false)
  flat.push(quad(300, 10, 8))
  flat.push(quad(0, 0, 8))
  local frec = flat.finish()
  check(frec.sections == nil and frec.quads == 2, "unsectioned sinks keep push order")
  check(floats(frec)[1] == 300, "unsectioned sinks must not reorder quads")
end

local function sameRec(a, b, tol, label)
  check(a and b and a.n == b.n and a.quads == b.quads, label .. ": counts differ")
  local fa, fb = floats(a), floats(b)
  for i = 1, #fa do
    local col = (i - 1) % 6
    local t = col < 3 and tol.pos or (col < 5 and tol.uv or tol.shade)
    if math.abs(fa[i] - fb[i]) > t then
      error(("%s: float %d differs (%f vs %f)"):format(label, i, fa[i], fb[i]), 0)
    end
  end
  if a.sections or b.sections then
    check(#a.sections == #b.sections, label .. ": section count differs")
    for i, s in ipairs(a.sections) do
      check(s.first == b.sections[i].first and s.count == b.sections[i].count,
            label .. ": section range differs")
    end
  end
end

local function sampleRecords()
  local body = GeometryStream.newSink(true)
  for i = 0, 40 do body.push(quad(i * 13.25, (i % 7) * 70.5, 8, i * 0.5, 0.75)) end
  local grass = GeometryStream.newSink(false)
  grass.push(quad(3.125, 4.5, 2, 1, { 0.25, 0.5, 0.75, 1 }))
  body.push(quad(40, 40, 8, 0, { -0.5, -0.75, -1, -1.25 }))
  local fig = GeometryStream.newSink(false)
  fig.push(quad(-4, -4, 8, 0, 1))
  return {
    body = body.finish(), grass = grass.finish(),
    figures = { { wx = 32, wz = 48, y = 1.5, w = 8, rec = fig.finish() } },
  }
end

do
  check(GeometryStream.codecAvailable(), "codec must be available under ffi")
  local records = sampleRecords()
  local blob = assert(GeometryStream.encode(records), "encode must produce a blob")
  local back = assert(GeometryStream.decode(blob), "decode must accept its own blob")
  local tol = { pos = 0.5 / 16 + 1e-4, uv = 1 / 65535, shade = 1 / 4096 }
  sameRec(back.body, records.body, tol, "body")
  sameRec(back.grass, records.grass, tol, "grass")
  check(back.ring == false and back.vox == false, "empty slots decode as false")
  check(#back.figures == 1 and back.figures[1].wx == 32 and back.figures[1].w == 8,
        "figures keep their placement")
  sameRec(back.figures[1].rec, records.figures[1].rec, tol, "figure")

  local raw = GeometryStream.newSink(false)
  local c, uv = quad(1, 2, 3)
  uv[1] = { 1.5, -0.25 }
  raw.push(c, uv, 9)
  local rawRecords = { vox = raw.finish(), figures = {} }
  local rawBack = GeometryStream.decode(GeometryStream.encode(rawRecords))
  sameRec(rawBack.vox, rawRecords.vox, { pos = 0, uv = 0, shade = 0 },
          "out-of-range attributes fall back to exact floats")
end

do
  local blob = GeometryStream.encode(sampleRecords())
  local bytes = love.data.decompress("string", "zlib", blob)
  local function rezip(s) return love.data.compress("string", "zlib", s, 6) end
  local limit = GeometryStream.MAX_INFLATED
  GeometryStream.MAX_INFLATED = #bytes - 1
  check(not GeometryStream.decode(blob), "GB inflated byte limit")
  GeometryStream.MAX_INFLATED = limit
  local budget = GeometryStream.MAX_BYTES
  GeometryStream.MAX_BYTES = sampleRecords().body.data:getSize()
  check(not GeometryStream.decode(blob), "GB cumulative geometry limit")
  GeometryStream.MAX_BYTES = budget
  for _, paged in ipairs({ true, false }) do
    local rec = sampleRecords().body
    rec.quads = GeometryStream.MAX_INDEXED / 4 + 1
    rec.n = rec.quads * 4
    local touched = false
    rec.data.getFFIPointer = function() touched = true error("unexpected pointer") end
    check(not pcall(GeometryStream.finalize, { body = rec }, paged) and not touched,
          "reject a short record before reading its pointer")
  end
  check(GeometryStream.decode(rezip(bytes:sub(1, #bytes - 3))) == nil,
        "a truncated blob must be rejected")
  check(GeometryStream.decode(rezip(bytes .. "x")) == nil,
        "trailing bytes must be rejected")
  check(GeometryStream.decode(rezip("SVQ" .. bytes:sub(4))) == nil,
        "a bad magic must be rejected")
  check(GeometryStream.decode(rezip(bytes:sub(1, 3) .. string.char(GeometryStream.FORMAT + 1)
                                    .. bytes:sub(5))) == nil,
        "another format byte must be rejected")
  check(GeometryStream.decode("garbage") == nil, "a non-zlib blob must be rejected")
  check(GeometryStream.decode(nil) == nil, "a missing blob must be rejected")
  local n = love.data.unpack("<I4", bytes, 5)
  local bogus = bytes:sub(1, 4) .. love.data.pack("string", "<I4", n + 4) .. bytes:sub(9)
  check(GeometryStream.decode(rezip(bogus)) == nil,
        "a vertex count that disagrees with the sections must be rejected")
  local huge = bytes:sub(1, 4) .. love.data.pack("string", "<I4", 0x7ffffffc) .. bytes:sub(9)
  check(GeometryStream.decode(rezip(huge)) == nil,
        "an absurd vertex count must be rejected before allocation")
  local badMode = bytes:sub(1, 8) .. string.char(7) .. bytes:sub(10)
  check(GeometryStream.decode(rezip(badMode)) == nil,
        "an unknown record mode must be rejected")
  local badQ = bytes:sub(1, 9) .. string.char(48) .. bytes:sub(11)
  check(GeometryStream.decode(rezip(badQ)) == nil,
        "an unknown quantization must be rejected")
end

do
  local quads = 16385
  local sink = GeometryStream.newSink(true)
  for i = 0, quads - 1 do sink.push(quad((i % 128) * 2, math.floor(i / 128) * 2, 1)) end
  local rec = sink.finish()
  check(rec.quads == quads and not rec.expanded, "the ffi sink keeps compact quads")
  local sections = {}
  for i, s in ipairs(rec.sections) do sections[i] = { s.first, s.count } end
  local corners = floats(rec)
  local okIndex = pcall(GeometryStream.indexData, quads)
  check(not okIndex, "uint16 index data must refuse a record past 65536 vertices")
  local blob = GeometryStream.encode({ body = rec, figures = {} })
  GeometryStream.finalize({ body = rec, figures = {} })
  check(rec.expanded and rec.n == quads * 6, "large records expand to six vertices per quad")
  check(rec.data:getSize() == quads * 6 * GeometryStream.STRIDE,
        "expanded data must hold every triangle vertex")
  for i, s in ipairs(rec.sections) do
    check(s.first == sections[i][1] and s.count == sections[i][2],
          "expansion must keep section draw ranges unchanged")
  end
  local out = floats(rec)
  for qd = 0, 2 do
    for k, corner in ipairs({ 0, 1, 2, 0, 2, 3 }) do
      for col = 1, 6 do
        check(out[(qd * 6 + k - 1) * 6 + col] == corners[(qd * 4 + corner) * 6 + col],
              "expanded vertices must follow the quad index pattern")
      end
    end
  end
  check(not pcall(GeometryStream.encode, { body = rec, figures = {} }),
        "expanded records must never be encoded")
  local back = GeometryStream.decode(blob)
  check(back and back.body.quads == quads and not back.body.expanded,
        "a cached large record decodes compact")
  local small = { body = GeometryStream.newSink(true) }
  small.body.push(quad(0, 0, 4))
  small.body = small.body.finish()
  GeometryStream.finalize(small)
  check(not small.body.expanded, "small records stay indexed")
  local idx, kind = GeometryStream.indexData(16384)
  check(kind == "uint16" and idx:getSize() == 16384 * 12,
        "index data is uint16 and sized to the record")
end

do
  local quads = 40000
  local sink = GeometryStream.newSink(true)
  for i = 0, quads - 1 do
    sink.push(quad((i % 200) * 2, math.floor(i / 200) * 2, 1))
  end
  local rec = sink.finish()
  local whole = rec.data:getString()
  local sections = rec.sections
  local blob = GeometryStream.encode({ body = rec, figures = {} })
  local view = { body = { n = rec.n, quads = rec.quads, min = rec.min, max = rec.max,
                          sections = rec.sections, data = rec.data }, figures = {} }
  GeometryStream.finalize({ body = rec, figures = {} }, true, true)
  check(rec.pages and not rec.data and not rec.expanded, "large records split into pages")
  check(GeometryStream.encode(view) == blob,
        "finalize with keep leaves the compact data usable for the cache blob")
  local stride, got, total = GeometryStream.STRIDE, {}, 0
  for _, page in ipairs(rec.pages) do
    check(page.quads <= GeometryStream.PAGE_QUADS and page.n == page.quads * 4
          and page.data:getSize() == page.quads * 4 * stride,
          "each page fits a uint16 vertex map")
    local _, k = GeometryStream.indexData(page.quads)
    check(k == "uint16", "pages draw with uint16 indices")
    local covered = 0
    for _, s in ipairs(page.sections) do
      check(s.first == covered + 1 and s.count % 6 == 0,
            "page sections are local and contiguous")
      covered = covered + s.count
    end
    check(covered == page.quads * 6, "page sections cover the whole page")
    got[#got + 1] = page.data:getString()
    total = total + page.quads
  end
  check(total == quads and table.concat(got) == whole,
        "pages concatenate back to the original vertex stream")
  local inSections = 0
  for _, s in ipairs(sections) do inSections = inSections + s.count end
  local inPages = 0
  for _, page in ipairs(rec.pages) do
    for _, s in ipairs(page.sections) do inPages = inPages + s.count end
  end
  check(inSections == inPages, "a split section keeps every index across its pages")
  local back = GeometryStream.decode(blob)
  check(back and back.body.quads == quads and back.body.data:getString() == whole,
        "a cached record decodes to the same compact stream it was paged from")
  local dropped = GeometryStream.newSink(true)
  dropped.push(quad(0, 0, 1))
  local plain = { body = dropped.finish(), figures = {} }
  GeometryStream.finalize(plain, true)
  check(not plain.body.pages and plain.body.data, "small records are not paged")
end

do
  local realRequire = require
  _G.require = function(name)
    if name == "ffi" then error("no ffi") end
    return realRequire(name)
  end
  local LuaStream = assert(loadfile(ROOT .. "/lib/GeometryStream.lua"))()
  _G.require = realRequire
  check(LuaStream.ffi == nil, "the fallback stream must load without ffi")
  local function fill(stream, count)
    local sink = stream.newSink(true)
    for i = 0, count - 1 do
      sink.push(quad((i % 64) * 5.5, math.floor(i / 64) * 300, 4, 1, { 0.1, 0.2, 0.3, 0.4 }))
    end
    return sink.finish()
  end
  local a, b = fill(LuaStream, 70), fill(GeometryStream, 70)
  check(a.data:getString() == b.data:getString(),
        "the Lua sink must pack the same bytes as the ffi sink")
  for i, s in ipairs(a.sections) do
    check(s.first == b.sections[i].first and s.count == b.sections[i].count,
          "the Lua sink must emit the same sections")
  end
  local big, ref = fill(LuaStream, 16400), fill(GeometryStream, 16400)
  GeometryStream.finalize({ body = ref, figures = {} })
  check(big.expanded and big.n == 16400 * 6, "the Lua sink expands large records itself")
  check(big.data:getString() == ref.data:getString(),
        "Lua and ffi expansion must agree byte for byte")
  local idx, kind = LuaStream.indexData(10)
  check(kind == "uint16" and idx:getSize() == 120, "Lua index templates are uint16")
end

do
  local map = {
    id = "Route1",
    def = {
      width = 2, height = 3, tileset = "OVERWORLD", outdoor = true,
      borderBlock = 1, blocks = { 1, 2, 3, 4, 5, 6 },
    },
    tileset = {
      id = "OVERWORLD", image = "tiles/overworld.png", tilesPerRow = 2,
      imageWidth = 16, imageHeight = 16,
      blocks = { { 0 }, { 0, 1, 2, 3 } },
    },
    walkable = { [0] = true },
    renderer = { mesh = {} },
    tileAt = function() end,
    superVoxelAtlasWant = { daytime = "DAY", world = { npcs = { { timer = 3 } } } },
    player = setmetatable({ cellX = 4, facing = "down" }, {}),
  }
  local snapshot = GeometrySnapshot.fromMap(map)
  check(snapshot.map.id == "Route1" and snapshot.map.def.blocks[6] == 6,
        "snapshot must retain compact map data")
  check(snapshot.map.renderer == nil and snapshot.map.tileAt == nil,
        "snapshot must omit renderer and functions")
  check(snapshot.map.superVoxelAtlasWant == nil,
        "snapshot must omit mod memos that hold the live world")
  check(snapshot.map.player == nil,
        "snapshot must omit class instances whose state churns every frame")
  check(snapshot.tileset.blocks[2][4] == 3, "snapshot must carry the tileset")
  check(snapshot.map.tileset == nil, "the tileset is not duplicated under map")

  local C = GeometrySnapshot.canonical
  check(C({ [1] = true }) ~= C({ ["1"] = true }), "numeric and string keys must not collide")
  check(C({ a = 1 }) ~= C({ a = "1" }), "numeric and string values must not collide")
  check(C({ a = 0.1 + 0.2 }) ~= C({ a = 0.3 }), "floats keep full precision")
  check(C({ a = true }) ~= C({ a = "true" }), "booleans are typed")
  local one, two = {}, {}
  for i = 1, 20 do one["k" .. i] = i end
  for i = 20, 1, -1 do two["k" .. i] = i end
  one[3], two[3] = "x", "x"
  check(C(one) == C(two), "canonical output must not depend on insertion order")

  local pixels = {
    getDimensions = function() return 16, 16 end,
    getPixel = function(_, x, y)
      local tile = math.floor(y / 8) * 2 + math.floor(x / 8)
      if tile == 3 then return 0, 0, 0, 0 end
      return tile * 0.25, 0.5, 1, 1
    end,
  }
  local colour = GeometrySnapshot.borderColor(map, pixels, 1)
  check(colour and math.abs(colour[1] - 0.25) < 1e-9 and colour[2] == 0.5
        and colour[3] == 1, "borderColor averages opaque pixels of the border block")
  check(GeometrySnapshot.borderColor(map, pixels, 9) == nil,
        "a missing border block has no colour")
end

local function identityLib(files, profile)
  local V = {
    require = function(name)
      if name == "GeometrySnapshot" then return GeometrySnapshot end
      error("no " .. name)
    end,
    read = function(rel) return files[rel] end,
    data = function() return profile end,
  }
  return assert(loadfile(ROOT .. "/lib/CacheIdentity.lua"))(V)
end

do
  local files = {
    ["lib/GeometryBuilder.lua"] = "builder v1",
    ["assets/vox/tree_a.vox"] = string.rep("A", 500),
  }
  local profile = { tilesets = { OVERWORLD = { canopy_vox = { day = "tree_a" } } } }
  local CacheIdentity = identityLib(files, profile)
  local names = CacheIdentity.voxNames(profile)
  check(#names == 1 and names[1] == "tree_a", "vox names come from every profile string")
  local function snap(outdoor, width, version)
    return {
      map = { id = "Viridian", def = { width = 2, blocks = { 1, 2, 3, 4 } } },
      tileset = { image = "tiles/overworld.png", imageWidth = width or 128 },
      derived = { outdoor = outdoor ~= false, version = version or "red" },
    }
  end
  local pixels = love.data.newByteData("pixels-a")
  local function keyFor(s, params, px)
    return CacheIdentity.new({ format = 1 }).key(s, params or { border = 12 }, px or pixels)
  end
  local base = keyFor(snap())
  check(#base == 32, "keys are md5 hex")
  check(keyFor(snap()) == base, "keys must be stable")
  check(keyFor(snap(nil, nil, "blue")) == base,
        "the version is not part of the key so content is shared across games")
  check(keyFor(snap(false)) ~= base, "the outdoor flag must change the key")
  check(keyFor(snap(nil, 256)) ~= base, "tileset image width must change the key")
  check(keyFor(snap(), { border = 8 }) ~= base, "the border radius must change the key")
  check(keyFor(snap(), nil, love.data.newByteData("pixels-b")) ~= base,
        "atlas pixels must change the key")
  local s = snap(nil, nil, "yellow")
  keyFor(s)
  check(s.derived.version == "yellow", "keying must not strip the caller's version")

  files["lib/GeometryBuilder.lua"] = "builder v2"
  check(keyFor(snap()) ~= base, "a geometry source change must change the key")
  files["lib/GeometryBuilder.lua"] = "builder v1"
  check(keyFor(snap()) == base, "the key returns when the source does")
  files["assets/vox/tree_a.vox"] = string.rep("A", 250) .. "B" .. string.rep("A", 249)
  check(keyFor(snap()) ~= base, "every vox byte must reach the key, not a sample")
end

local function fakeCache()
  local files, writes, deletes = {}, 0, 0
  local cache = {}
  function cache:read(rel) return files[rel] end
  function cache:write(rel, bytes)
    files[rel] = bytes
    writes = writes + 1
    return true
  end
  function cache:delete(rel)
    deletes = deletes + 1
    files[rel] = nil
    return true
  end
  function cache:exists(rel) return files[rel] ~= nil end
  function cache:info(rel)
    return files[rel] and { size = #files[rel] } or nil
  end
  return cache, files, function() return writes, deletes end
end

local function meshCacheWith(cache)
  local identity = identityLib({}, {})
  local V = {
    require = function(name)
      if name == "GeometryStream" then return GeometryStream end
      if name == "CacheIdentity" then return identity end
      error("no " .. name)
    end,
    mod = { cache = cache },
  }
  return assert(loadfile(ROOT .. "/lib/MeshCache.lua"))(V)
end

do
  local savedVersion = package.loaded["src.core.GameVersion"]
  local game = "red"
  package.loaded["src.core.GameVersion"] = { get = function() return game end }
  check(not meshCacheWith(nil).available(), "no mod.cache means no disk tier")
  local cache, files = fakeCache()
  local MeshCache = meshCacheWith(cache)
  check(MeshCache.available(), "mod.cache enables the disk tier")
  local k1, k2, k3 = ("a"):rep(32), ("b"):rep(32), ("c"):rep(32)
  check(MeshCache.pathFor(k1) == "geometry/" .. MeshCache.FORMAT .. "/aa/" .. k1 .. ".bin",
        "blobs live under geometry/<format>/<prefix>/<key>.bin")
  check(MeshCache.write(k1, ("x"):rep(100)), "write succeeds")
  game = "gold"
  check(MeshCache.write(k2, ("y"):rep(50)), "second write succeeds")
  check(MeshCache.read(k1) == ("x"):rep(100), "read returns the stored blob")
  check(MeshCache.read(k3) == nil, "a missing key reads nil")
  local st = MeshCache.stats()
  check(st.entries == 2 and st.bytes == 150 and st.hits == 1 and st.misses == 1,
        "stats count entries, bytes, hits and misses")
  check(st.byGame.red == 100 and st.byGame.gold == 50, "stats split bytes per game")
  check(MeshCache.bytes() == 150, "bytes() reports the index total")
  check(MeshCache.flush(), "flush writes the index")
  check(files[MeshCache.INDEX]:find(k1, 1, true), "the index lists written keys")

  local reopened = meshCacheWith(cache)
  check(reopened.has(k1) and reopened.has(k2), "a new session reads the index")
  check(reopened.stats().bytes == 150, "a new session restores the byte total")

  files[MeshCache.INDEX] = files[MeshCache.INDEX]
    .. ("d"):rep(32) .. " 10 1 red " .. (MeshCache.FORMAT + 1) .. "\n"
  files["geometry/" .. (MeshCache.FORMAT + 1) .. "/dd/" .. ("d"):rep(32) .. ".bin"] = "old"
  local migrated = meshCacheWith(cache)
  check(migrated.stats().entries == 2, "other-format index lines are not live entries")
  check(files["geometry/" .. (MeshCache.FORMAT + 1) .. "/dd/" .. ("d"):rep(32) .. ".bin"] == nil,
        "other-format blobs are deleted")

  local evicting = meshCacheWith(cache)
  evicting.MAX_BYTES = 250
  evicting.read(k1)
  check(evicting.write(k3, ("z"):rep(120)), "an over-cap write succeeds")
  check(evicting.has(k1) and evicting.has(k3) and not evicting.has(k2),
        "eviction drops the least recently used blob first")
  check(evicting.stats().evictions == 1 and evicting.bytes() <= 250,
        "eviction brings the cache under its cap")
  check(evicting.forget(k3) and not evicting.has(k3), "forget removes a blob")
  check(MeshCache.MAX_BYTES == 32 * 1024 * 1024, "the disk cap starts at 32 MiB")
  package.loaded["src.core.GameVersion"] = savedVersion
end

local function poolWith(platform, threadApi)
  local oldPlatform = package.loaded["src.core.Platform"]
  package.loaded["src.core.Platform"] = { detect = function() return platform end }
  local oldThread = love.thread
  love.thread = threadApi
  local pool = assert(loadfile(ROOT .. "/lib/WorkerPool.lua"))({ mod = {} })
  return pool, function()
    package.loaded["src.core.Platform"] = oldPlatform
    love.thread = oldThread
  end
end

local function fakeThreads()
  local channels, threads = {}, {}
  local api = {}
  function api.getChannel(name)
    local q = channels[name]
    if q then return q end
    local items = {}
    q = {
      push = function(_, v) items[#items + 1] = v end,
      pop = function() return table.remove(items, 1) end,
      clear = function() for i = #items, 1, -1 do items[i] = nil end end,
      items = items,
    }
    channels[name] = q
    return q
  end
  function api.newThread()
    local t = { running = true }
    function t:start(_, suffix)
      self.suffix = suffix or ""
      return true
    end
    function t:isRunning() return self.running end
    function t:getError() return self.err end
    threads[#threads + 1] = t
    return t
  end
  return api, threads, channels
end

do
  local api = fakeThreads()
  local pool, restore = poolWith({ mobile = true }, api)
  check(pool.enabled(), "phones run geometry on a worker thread")
  check(pool.constrained() and pool.workerCount() == 1, "phones use a single worker")
  restore()
  pool, restore = poolWith({}, api)
  check(not pool.constrained() and pool.workerCount() == 2, "desktop uses two workers")
  restore()
  pool, restore = poolWith({ web = true }, api)
  check(not pool.enabled(), "web has no geometry workers")
  restore()
end

do
  local api, threads, channels = fakeThreads()
  local pool, restore = poolWith({}, api)
  check(pool.start() and pool.working() and pool.capacity() == 2, "the pool starts two workers")
  local g1 = pool.submit({ mapId = "A" })
  local g2 = pool.submit({ mapId = "B" })
  check(g1 and g2 and g1 ~= g2, "submits get distinct generations")
  check(pool.submit({ mapId = "C" }) == nil, "submit refuses past capacity")
  local suffix = threads[1].suffix
  check(channels["sv69_geom_cmd" .. suffix].items[1].cmd == "build", "submit tags the build command")
  api.getChannel("sv69_geom_out" .. suffix):push({ kind = "done", gen = g1, heapKB = 900, worker = 1 })
  local results, lost = pool.poll()
  check(#results == 1 and lost == nil and pool.inFlight() == 1, "poll frees a slot per result")
  api.getChannel("sv69_geom_out" .. suffix):push({ kind = "done", gen = -1, heapKB = 300, worker = 2 })
  pool.poll()
  local total, per = pool.heapKB()
  check(total == 1200 and per[1] == 900 and per[2] == 300, "the pool sums heaps per worker")
  threads[1].err = "boom"
  lost = select(2, pool.poll())
  check(lost and #lost == 1 and lost[1] == g2,
        "any worker death hands back every in-flight job so none stalls")
  check(pool.working() and pool.capacity() == 1, "one dead worker leaves the pool working")
  threads[2].running = false
  lost = select(2, pool.poll())
  check(lost and #lost == 0, "a later death with nothing in flight loses nothing")
  check(not pool.enabled() and not pool.working(), "a dead pool falls back to main-thread builds")
  restore()
end

do
  local MeshPrefetchPolicy = assert(loadfile(ROOT .. "/lib/MeshPrefetchPolicy.lua"))({
    require = function(name) error("no " .. name) end,
  })
  local a = MeshPrefetchPolicy.sortMasks({ { 5, 0, 9, 9 }, { 1, 2, 3, 4 }, { 1, 0, 3, 4 } })
  local b = MeshPrefetchPolicy.sortMasks({ { 1, 0, 3, 4 }, { 5, 0, 9, 9 }, { 1, 2, 3, 4 } })
  check(GeometrySnapshot.canonical(a) == GeometrySnapshot.canonical(b),
        "mask order must not change the cache key")
  local P = MeshPrefetchPolicy
  local visible = { priority = P.CURRENT_BODY, urgent = true }
  local neighbour = { priority = P.DIRECT }
  local warp = { priority = P.WARP, warm = true }
  local idle = { priority = P.WARM, warm = true }
  check(P.score(visible, false) > P.score(neighbour, false)
        and P.score(neighbour, false) > P.score(warp, false)
        and P.score(warp, false) > P.score(idle, false),
        "desktop: visible map, then neighbours, then warp prefetch, then warm-up")
  check(P.score(visible, true) > P.score(warp, true)
        and P.score(warp, true) > P.score(neighbour, true)
        and P.score(neighbour, true) > P.score(idle, true),
        "phones: visible map, then the warp destination, then neighbours")
end

do
  local made, released = 0, 0
  love.graphics = love.graphics or {}
  local savedNewMesh = love.graphics.newMesh
  love.graphics.newMesh = function()
    made = made + 1
    return { setVertexMap = function() end, release = function() released = released + 1 end }
  end
  local MeshRuntime = assert(loadfile(ROOT .. "/lib/MeshRuntime.lua"))({
    require = function(name)
      if name == "GeometryStream" then return GeometryStream end
      if name == "Voxel3D" then return { FORMAT = {} } end
      error("no " .. name)
    end,
  })
  local function recOf(count, sectioned)
    local sink = GeometryStream.newSink(sectioned)
    for i = 0, count - 1 do sink.push(quad(i * 3, (i % 3) * 300, 2)) end
    return sink.finish()
  end
  local records = { body = recOf(100, true), ring = recOf(100, true), grass = recOf(10, true),
                    figures = { { wx = 1, wz = 2, y = 0, w = 4, rec = recOf(5, false) } } }
  local slotBytes = 100 * 4 * GeometryStream.STRIDE
  local entry = { body = { old = true, release = function() released = released + 1 end } }
  local st = MeshRuntime.stage(records)
  local used, done = MeshRuntime.step(st, slotBytes + 10, true)
  check(not done and used == slotBytes and made == 1,
        "a staged upload stops at the byte budget")
  check(entry.body.old, "the old mesh stays visible while a replacement uploads")
  used, done = MeshRuntime.step(st, 1, true)
  check(not done and used == slotBytes and made == 2,
        "a forced step uploads one slot even past the budget")
  used, done = MeshRuntime.step(st, 1, false)
  check(not done and used == 0, "an unforced step never exceeds the budget")
  used, done = MeshRuntime.step(st, math.huge, false)
  check(done and used > 0 and made == 4, "the remaining slots and figures finish")
  MeshRuntime.commit(entry, st)
  check(not entry.body.old and released == 1, "commit swaps in the new meshes and frees the old")
  check(#entry.sections.body.terrain == #records.body.sections
        and #records.body.sections > 1 and entry.sections.grass ~= nil,
        "commit publishes terrain and prop sections")
  check(#entry.figures == 1 and entry.figures[1].wx == 1, "commit publishes figures")
  local st2 = MeshRuntime.stage({ body = recOf(4, true), figures = {} })
  MeshRuntime.step(st2, math.huge, true)
  MeshRuntime.discard(st2)
  check(released == 2, "a discarded staging frees its uploaded meshes")
  love.graphics.newMesh = savedNewMesh
end

do
  local source = readSource("lib/MeshRuntime.lua")
  check(source:find("if expanded then return mesh end", 1, true),
        "expanded records draw without a vertex map")
  check(not readSource("lib/GeometryStream.lua"):find('"uint32"', 1, true),
        "no uint32 index path remains for GLES2")
end

do
  local profile = assert(loadfile(ROOT .. "/data/voxel_heights.lua"))()
  local TileShape = assert(loadfile(ROOT .. "/lib/TileShape.lua"))({
    data = function(name)
      return name == "voxel_heights" and profile or nil
    end,
  })
  local function mapFor(id)
    return {
      tileset = {
        id = id, imageWidth = 128, imageHeight = 48,
        tilesPerRow = 16, blocks = {}, animatedTiles = {},
      },
      walkable = {}, waterTiles = {},
    }
  end
  local overworld = TileShape.forMap(mapFor("OVERWORLD"))
  check(overworld[42].class == "cylinder"
        and overworld[42].art == "cylinder",
        "tree canopy must resolve to round sprite geometry")
  check(overworld[14].class == "post"
        and overworld[14].art == "post",
        "grey fence post must retain post geometry")
  local gym = TileShape.forMap(mapFor("GYM"))
  check(gym[11].class == "can" and gym[11].art == "cylinder",
        "grey gym bollard must resolve to can geometry")
  check(profile.tilesets.GYM.can_cap == 9
        and profile.tilesets.GYM.can_base == 4
        and profile.tilesets.GYM.can_height == 9
        and profile.tilesets.GYM.can_well == 5
        and profile.tilesets.GYM.can_taper == 4,
        "grey gym bollard must retain its authored can profile")

  local kantoMap = mapFor("TILESET_KANTO")
  function kantoMap:tileAt(tx, ty)
    return (tx == 0 and ty == 1) and 14 or 57
  end
  local kanto = TileShape.forMap(kantoMap)
  local ledge = TileShape.at(kantoMap, kanto, 57, 0, 0)
  check(ledge.class == "ground" and (ledge.h or 0) == 0,
        "Kanto tile 57 below a post resolves as ground, not a terrace")
  check(kanto[14].class == "post"
        and profile.tilesets.TILESET_KANTO.prop_ground[14] == 57,
        "Kanto tile 14 is a post standing on tile 57")
  for _, tile in ipairs({ 45, 46, 61, 62 }) do
    check(kanto[tile].class == "prop" and kanto[tile].art == "billboard",
          "Kanto Cut tree tile must resolve to transparent prop geometry: "
            .. tile)
  end

  local johtoMap = mapFor("TILESET_JOHTO")
  johtoMap.tileset.imageHeight = 128
  function johtoMap:tileAt(tx, ty)
    if ty == 0 then return 30 end
    if ty == 1 then return 46 end
    if ty == 10 then return 30 end
    if ty == 11 then return 62 end
    return 5
  end
  local johto = TileShape.forMap(johtoMap)
  check(johto[30].class == "cylinder" and johto[30].art == "cylinder",
        "Johto short-tree top stays a one-cell cylinder")
  check(johto[46].class == "cylinder" and johto[46].art == "cylinder",
        "Johto tall-pine mid-canopy is cylinder, not an unclaimed planter box")
  check(johto[62].class == "cylinder" and johto[62].art == "cylinder",
        "Johto tree trunk stays a cylinder")
  check(johto[78].class == "signpost" and johto[78].art == "billboard",
        "Johto town sign is a thin plate, not a 16px box")
  local tallTop = TileShape.at(johtoMap, johto, 30, 0, 0)
  check(tallTop.class == "cylinder" and tallTop.art == "cylinder",
        "Johto tall pine top stays cylinder so the 16x32 stack can claim it")
  local shortTop = TileShape.at(johtoMap, johto, 30, 0, 10)
  check(shortTop.class == "cylinder" and shortTop.art == "cylinder",
        "Johto short tree over its trunk stays a cylinder")
  check(profile.tilesets.TILESET_JOHTO.planter == nil,
        "Johto outdoor pines must not use the planter class")
  function johtoMap:tileAt(tx, ty)
    if tx == 0 and ty == 1 then return 76 end
    if tx == 0 and ty == 2 then return 20 end
    if tx == 0 and ty == 5 then return 76 end
    return 5
  end
  local shore = TileShape.at(johtoMap, johto, 76, 0, 1)
  check(shore.class == "water" and shore.flat,
        "Johto dirt bank next to water recesses into the water sheet")
  local hop = TileShape.at(johtoMap, johto, 76, 0, 5)
  check(hop.class == "ledge" and hop.art == "top",
        "Johto hop lip away from water stays a 6px ledge")
  local signBg = TileShape.propBg("TILESET_JOHTO")
  check(signBg and signBg[78] and signBg[78].white and not signBg[78].dark,
        "Johto sign keeps its dark board; only grass-white is background")
  local modernBg = TileShape.propBg("TILESET_JOHTO_MODERN")
  check(modernBg and modernBg[78] and modernBg[78].white
        and not modernBg[78].dark,
        "JohtoModern sign uses the same white-only background")

  local center = TileShape.forMap(mapFor("TILESET_POKECENTER"))
  check(center[2].class == "wall" and center[2].authored,
        "Crystal Center wall panel is an authored 16px wall")
  check(center[61].class == "bookcase",
        "Crystal Center PC screen stays a bookcase tile in the body")
  check(center[72].class == "bed" and center[72].art == "top",
        "Crystal Center recovery bed is a bed, not a 6px table")
  check(center[68].class == "stair_w" and center[68].art == "stair",
        "Crystal Center west staircase leads to the link floor")
  check(center[80].class == "ground" and center[80].flat,
        "Crystal Center doormat stays on the floor")
  check(center[12].class == "counter",
        "Crystal Center nurse counter stays a half-cell counter")

  local playersHouse = TileShape.forMap(mapFor("TILESET_PLAYERS_HOUSE"))
  check(playersHouse[35].class == "table",
        "Elm house tabletop stays a table pin (template claims the drawing)")
  check(playersHouse[2].class == "stool" and playersHouse[2].art == "billboard",
        "Elm house stool stays a stool pin")
  local phBuildings = profile.buildings.TILESET_PLAYERS_HOUSE
  check(phBuildings and #phBuildings == 15, "fifteen player house templates")
  local ids = {}
  for _, t in ipairs(phBuildings or {}) do ids[t.id] = true end
  check(ids.gen2_wood_window, "wood wall window")
  check(ids.gen2_side_table and ids.gen2_copy_table, "short bedroom tables")
  check(ids.gen2_kitchen and ids.gen2_red_drawer and ids.gen2_copy_tv, "kitchen, second bookcase and Copycat TV")
  check(ids.gen2_red_bed and ids.gen2_tv_console and ids.gen2_red_pc and ids.gen2_red_shelves,
        "Red's bedroom has a bed, console, PC and shelves")
  check(ids.gen2_living_tv and ids.gen2_drawers and ids.gen2_fridge,
        "TV, drawers and fridge stand clear of the wall")
  check(ids.gen2_players_house_table and ids.gen2_players_house_stool,
        "Elm house templates cover the table and stools")
  local tableTpl
  for _, t in ipairs(phBuildings or {}) do
    if t.id == "gen2_players_house_table" then tableTpl = t break end
  end
  check(tableTpl and not tableTpl.desk and tableTpl.parts
        and #tableTpl.parts == 5,
        "Elm house table is a raised lid plus four corner posts")

  check(type(profile.vox) == "table",
        "profile exposes a MagicaVoxel replacement table")

  local gen1Ledges = {}
  for _, t in ipairs(profile.buildings.OVERWORLD or {}) do
    if t.id and t.id:match("^kanto_ledge_") then
      gen1Ledges[t.tiles[1][1]] = t
    end
  end
  check(gen1Ledges[13] and gen1Ledges[13].vox == "kanto_ledge_13"
        and gen1Ledges[29] and gen1Ledges[29].vox == "kanto_ledge_29"
        and gen1Ledges[39] and gen1Ledges[39].vox == "kanto_ledge_39"
        and gen1Ledges[54] and gen1Ledges[54].vox == "kanto_ledge_54"
        and gen1Ledges[55] and gen1Ledges[55].vox == "kanto_ledge_55"
        and gen1Ledges[52] and gen1Ledges[52].vox == "kanto_ledge_52"
        and gen1Ledges[13].requireClass == "ledge"
        and gen1Ledges[29].requireClass == "ledge"
        and gen1Ledges[39].requireClass == "ledge"
        and gen1Ledges[54].requireClass == "ledge"
        and gen1Ledges[55].requireClass == "ledge"
        and gen1Ledges[52].requireClass == "ledge",
        "Gen1 hop tiles and terminal caps select guarded VOX ledges")

  local groundAbove52 = false
  for _, rule in ipairs(profile.tilesets.OVERWORLD.when_above[52] or {}) do
    for _, tile in ipairs(rule.above or {}) do
      if tile == 57 then groundAbove52 = true break end
    end
  end
  check(groundAbove52,
        "Gen1 ledge terminal caps resolve over the ground tile")

  local johtoB = profile.buildings.TILESET_JOHTO
  local caveTemplate
  for _, t in ipairs(johtoB or {}) do
    if t.id == "gen2_cave_entrance" then caveTemplate = t break end
  end
  check(profile.vox.gen2_cave_entrance == "crystal_cave_entrance"
        and caveTemplate and caveTemplate.vox == "crystal_cave_entrance"
        and caveTemplate.blockIds[0x73]
        and caveTemplate.blockOffset[1] == 0
        and caveTemplate.blockOffset[2] == 2
        and caveTemplate.tiles[1][1] == 70
        and caveTemplate.tiles[1][2] == 71
        and caveTemplate.tiles[2][1] == 86
        and caveTemplate.tiles[2][2] == 87,
        "Johto cave entrances use the block $73 70/71 over 86/87 model")

  local BuildBudget = assert(loadfile(ROOT .. "/lib/BuildBudget.lua"))()
  local GridKey = assert(loadfile(ROOT .. "/lib/GridKey.lua"))()
  local Buildings = assert(loadfile(ROOT .. "/lib/Buildings.lua"))({
    data = function(name)
      return name == "voxel_heights" and profile or nil
    end,
    require = function(name)
      if name == "BuildBudget" then return BuildBudget end
      if name == "GridKey" then return GridKey end
      if name == "TileShape" then return TileShape end
      if name == "VoxAssets" then
        return { preloadProfile = function() end,
                 quads = function() return nil end }
      end
      error("unexpected module: " .. tostring(name))
    end,
  })
  local violetHouseWest = {
    { 16, 17, 17, 17, 17, 17, 17, 18 },
    { 13, 14, 14, 14, 14, 14, 14, 15 },
    { 13, 14, 14, 14, 14, 14, 14, 15 },
    { 10, 11, 11, 11, 11, 11, 11, 12 },
    { 26, 7, 7, 7, 7, 7, 7, 28 },
    { 26, 7, 7, 7, 7, 7, 7, 28 },
    { 26, 7, 55, 56, 24, 25, 7, 28 },
    { 1, 2, 57, 58, 23, 23, 2, 22 },
  }
  local violetHouseEast = {
    { 16, 17, 17, 17, 17, 17, 17, 18 },
    { 13, 14, 14, 14, 14, 14, 14, 15 },
    { 13, 14, 14, 14, 14, 14, 14, 15 },
    { 10, 11, 11, 11, 11, 11, 11, 12 },
    { 26, 7, 7, 7, 7, 7, 7, 28 },
    { 26, 7, 7, 7, 7, 7, 7, 28 },
    { 26, 7, 55, 56, 8, 9, 7, 28 },
    { 1, 2, 57, 58, 23, 23, 2, 22 },
  }
  local list = profile.buildings.TILESET_JOHTO
  local martIndex, centerIndex
  for index, t in ipairs(list) do
    if t.id == "gen2_mart" then martIndex = index end
    if t.id == "gen2_pokecenter" then centerIndex = index end
  end
  check(martIndex and centerIndex
        and not list[martIndex].excludeMaps
        and not list[centerIndex].excludeMaps
        and list[martIndex].roofRows == 32
        and list[centerIndex].roofRows == 32,
        "Violet City must use the flat Mart and Center templates")
  local buildingState = {
    tileAt = {}, shapeAt = {}, skip = {}, ground = {},
    objectQuads = {}, voxQuads = {},
  }
  for y, row in ipairs(violetHouseWest) do
    for x, tile in ipairs(row) do
      buildingState.tileAt[GridKey.of(x - 1, y - 1)] = tile
    end
  end
  for y, row in ipairs(violetHouseEast) do
    for x, tile in ipairs(row) do
      buildingState.tileAt[GridKey.of(x + 7, y - 1)] = tile
    end
  end
  Buildings.build(buildingState, {
    tileset = { id = "TILESET_JOHTO", imageWidth = 128,
                imageHeight = 128, tilesPerRow = 16 },
    def = { id = "VIOLET_CITY", width = 4, height = 2 },
  }, { getPixel = function() return 0, 0, 0, 1 end }, 16)
  local claimed = 0
  for _ in pairs(buildingState.skip) do claimed = claimed + 1 end
  local stats = Buildings.stats()
  check(claimed == 128 and #buildingState.objectQuads > 0,
        "Violet Mart and Center must stamp flat building geometry")
  check(stats["TILESET_JOHTO:" .. martIndex]
        and stats["TILESET_JOHTO:" .. centerIndex],
        "Violet Mart and Center must build their flat models")

  local ledgeS
  for _, t in ipairs(johtoB or {}) do
    if t.id == "gen2_ledge_s" then ledgeS = t break end
  end
  check(ledgeS and ledgeS.vox == "crystal_ledge_s"
        and ledgeS.requireClass == "ledge"
        and ledgeS.tiles and ledgeS.tiles[1] and ledgeS.tiles[1][1] == 76,
        "Johto south hop lip is a MagicaVoxel dirt bank, not a 6px box")

  local unkeyed = mapFor(nil)
  local ok = pcall(TileShape.forMap, unkeyed)
  check(ok, "a headless tileset without an id must not break shape resolution")
end


do
  local packed = love.data.compress("string", "zlib", ("voxel row "):rep(4000), 6)
  check(GeometryStream.inflate(packed) == ("voxel row "):rep(4000), "inflate through ffi zlib")
  local realZlib = GeometryStream.zlib
  GeometryStream.zlib = function() return nil end
  check(GeometryStream.inflate(packed) == ("voxel row "):rep(4000),
        "inflate falls back to love.data.decompress when no zlib library loads (Windows without zlib1.dll)")
  check(GeometryStream.inflate("not zlib") == nil, "a corrupt blob still inflates to nil on the fallback")
  GeometryStream.zlib = realZlib
end

print("cache stream contract tests: PASS")
