local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local function check(condition, message)
  if not condition then error(message, 0) end
end

local MagicaVoxel = assert(loadfile(ROOT .. "/lib/MagicaVoxel.lua"))()

local palette = {}
for i = 1, 256 do palette[i] = { 1, 0, 0, 1 } end
palette[2] = { 0, 1, 0, 1 }

local buf = MagicaVoxel.encode({
  sx = 2, sy = 2, sz = 2,
  voxels = {
    { x = 0, y = 0, z = 0, c = 1 },
    { x = 1, y = 0, z = 0, c = 2 },
  },
  palette = palette,
})
check(type(buf) == "string" and buf:sub(1, 4) == "VOX ",
      "encoder writes a VOX file")

local model = MagicaVoxel.parse(buf)
check(model and model.sx == 2 and model.sy == 2 and model.sz == 2,
      "parser reads SIZE")
check(#model.voxels == 2, "parser reads both voxels")
check(model.palette[1][1] > 0.9 and model.palette[2][2] > 0.9,
      "parser reads RGBA palette")

local shades = { [1] = 0.8, [2] = 0.7, [3] = 1, [4] = 0.5, [5] = 0.9, [6] = 0.6 }
local quads = MagicaVoxel.quads(model, shades, 0, 1)
check(#quads > 0, "visible faces emit quads")
local hasTop = false
local sampledEmpty = false
local sampledC1, sampledC2 = 0, 0
for _, q in ipairs(quads) do
  check(q.uv and q.shade, "each MagicaVoxel quad has uv and shade")
  if q.shade == 1 then hasTop = true end
  local u = q.uv[1][1]
  if math.abs(u - 0.5 / 16) < 0.001 then sampledEmpty = true end
  if math.abs(u - 1.5 / 16) < 0.001 then sampledC1 = sampledC1 + 1 end
  if math.abs(u - 2.5 / 16) < 0.001 then sampledC2 = sampledC2 + 1 end
end
check(hasTop, "top faces use +Y shade")
check(not sampledEmpty,
      "MagicaVoxel colour 1 must not sample the empty palette texel")
check(sampledC1 > 0 and sampledC2 > 0,
      "each MagicaVoxel colour samples its own palette texel")

check(MagicaVoxel.parse("") == nil, "empty buffer degrades")
check(MagicaVoxel.parse("not a vox") == nil, "garbage buffer degrades")

do
  local solidVoxels = {}
  for x = 0, 1 do
    for y = 0, 1 do
      for z = 0, 1 do
        solidVoxels[#solidVoxels + 1] = { x = x, y = y, z = z, c = 1 }
      end
    end
  end
  local solid = MagicaVoxel.parse(MagicaVoxel.encode({
    sx = 2, sy = 2, sz = 2, voxels = solidVoxels, palette = palette,
  }))
  local merged = MagicaVoxel.quads(solid, shades, 0, 1)
  check(#merged == 6, "a solid 2x2x2 greedy-meshes to 6 faces, got "
        .. tostring(#merged))
  local noFloor = MagicaVoxel.quads(solid, shades, 0, 1, { skipFloor = true })
  check(#noFloor == 5, "skipFloor drops the ground-plane underside")
end

local function readVox(name)
  for _, p in ipairs({
    "assets/vox/" .. name,
    "mods/supervoxel69/assets/vox/" .. name,
  }) do
    local f = io.open(p, "rb")
    if f then
      local buf = f:read("*a")
      f:close()
      return buf
    end
  end
end

local verticalFence = MagicaVoxel.parse(readVox("poles_wood_vertical.vox"))
check(verticalFence and verticalFence.sx == 16 and verticalFence.sy == 16
      and verticalFence.sz == 16 and #verticalFence.voxels == 480,
      "Gen1 vertical wooden fence is a 16x16x16 MagicaVoxel model")
local horizontalFence = MagicaVoxel.parse(readVox("poles_wood_horizontal.vox"))
check(horizontalFence and horizontalFence.sx == 16
      and horizontalFence.sy == 16 and horizontalFence.sz == 16
      and #horizontalFence.voxels == 480,
      "Gen1 horizontal wooden fence is a 16x16x16 MagicaVoxel model")
local stonePole = MagicaVoxel.parse(readVox("pole_stone.vox"))
check(stonePole and stonePole.sx == 16 and stonePole.sy == 16
      and stonePole.sz == 16 and #stonePole.voxels == 696,
      "Gen1 stone bollard is a 16x16x16 MagicaVoxel model")

local profile = assert(loadfile(ROOT .. "/data/voxel_heights.lua"))()
local TileShape = assert(loadfile(ROOT .. "/lib/TileShape.lua"))({
  data = function(name)
    return name == "voxel_heights" and profile or nil
  end,
})
check(type(TileShape.voxAsset) == "function"
  and TileShape.voxAsset("OVERWORLD", "vertical")
          == "poles_wood_horizontal"
      and TileShape.voxAsset("OVERWORLD", "horizontal")
          == "poles_wood_vertical"
      and TileShape.voxTiles("OVERWORLD", "horizontal")
      and TileShape.voxTiles("OVERWORLD", "horizontal")[1] == 57,
      "Gen1 OVERWORLD fence pins select the authored wooden models")
check(type(TileShape.cylinderVox) == "function"
      and TileShape.cylinderVox("OVERWORLD", 42) == "pole_stone"
      and profile.tilesets.GYM.can_vox == nil,
      "Gen1 OVERWORLD stone bollards select the pole VOX")

local caveEntrance = MagicaVoxel.parse(readVox("crystal_cave_entrance.vox"))
check(caveEntrance and caveEntrance.sx == 16 and caveEntrance.sy == 16
      and caveEntrance.sz == 16 and #caveEntrance.voxels > 500,
      "Crystal cave entrance is a 16x16x16 MagicaVoxel model")
local caveAt = {}
for _, voxel in ipairs(caveEntrance.voxels) do
  caveAt[(voxel.z * 16 + voxel.y) * 16 + voxel.x] = voxel.c
end
local mouthOpen, darkBack = 0, 0
for z = 3, 10 do
  for x = 4, 11 do
    if not caveAt[(z * 16 + 3) * 16 + x] then mouthOpen = mouthOpen + 1 end
    if caveAt[(z * 16 + 0) * 16 + x] == 4 then darkBack = darkBack + 1 end
  end
end
check(mouthOpen >= 48 and darkBack >= 40,
      "Crystal cave entrance has a recessed dark mouth, not a solid cube")
local brightRock = 0
for _, voxel in ipairs(caveEntrance.voxels) do
  if voxel.c == 1 then brightRock = brightRock + 1 end
end
check(brightRock == 0,
      "Crystal cave entrance avoids the pale highlight shade used by grass")

local VoxAssets = assert(loadfile(ROOT .. "/lib/VoxAssets.lua"))({
  read = function(rel)
    return readVox(rel:match("([^/]+)$"))
  end,
  data = function()
    return { sprites = { fruit_tree = "crystal_berry_tree" } }
  end,
  require = function(name)
    if name == "MagicaVoxel" then return MagicaVoxel end
    if name == "Voxel3D" then return {} end
    error("unexpected module: " .. tostring(name))
  end,
})
local worldColors = {
  { 248, 248, 248 }, { 168, 168, 168 }, { 85, 85, 85 }, { 0, 0, 0 },
}

local gen2Palettes = {
  bg = {
    [3] = { { 240, 240, 240 }, { 120, 150, 80 }, { 45, 80, 35 }, { 8, 20, 8 } },
    [6] = { { 240, 240, 240 }, { 180, 150, 100 }, { 100, 70, 45 }, { 20, 12, 8 } },
  },
  obj = {
    [7] = { { 240, 240, 240 }, { 90, 160, 70 }, { 35, 90, 25 }, { 8, 20, 8 } },
  },
}
check(VoxAssets.paletteFor(gen2Palettes, "crystal_ledge_n")
      == gen2Palettes.bg[6],
      "Gen 2 ledge voxels use their BG palette slot")
local advancedPalettes = {
  world = {
    [1] = { { 240, 240, 240 }, { 180, 180, 180 }, { 90, 90, 90 }, { 20, 20, 20 } },
    [3] = { { 240, 240, 240 }, { 120, 190, 70 }, { 45, 105, 30 }, { 15, 35, 12 } },
    [6] = { { 240, 240, 240 }, { 190, 145, 60 }, { 120, 80, 25 }, { 20, 12, 8 } },
  },
}
check(VoxAssets.paletteFor(advancedPalettes, "poles_wood_vertical")
      == advancedPalettes.world[1],
      "Advanced horizontal fence model uses its tile palette group")
check(VoxAssets.paletteFor(advancedPalettes, "poles_wood_horizontal")
      == advancedPalettes.world[6],
      "Advanced vertical fence model uses its tile palette group")
check(VoxAssets.paletteFor(advancedPalettes, "pole_stone")
      == advancedPalettes.world[1],
      "Advanced stone bollard uses the OVERWORLD tile palette group")
check(VoxAssets.paletteFor(advancedPalettes, "kanto_ledge_13")
      == advancedPalettes.world[1]
      and VoxAssets.paletteFor(advancedPalettes, "kanto_ledge_52")
          == advancedPalettes.world[6]
      and VoxAssets.paletteFor(advancedPalettes, "kanto_ledge_29")
          == advancedPalettes.world[3]
      and VoxAssets.paletteFor(advancedPalettes, "kanto_ledge_39")
          == advancedPalettes.world[6]
      and VoxAssets.paletteFor(advancedPalettes, "kanto_ledge_54")
          == advancedPalettes.world[6]
      and VoxAssets.paletteFor(advancedPalettes, "kanto_ledge_55")
          == advancedPalettes.world[6],
      "Advanced Gen1 ledges follow each source tile palette group")
VoxAssets._resetForTests()
local advancedHorizontal = VoxAssets.load("poles_wood_horizontal")
local advancedVertical = VoxAssets.load("poles_wood_vertical")
local advancedStone = VoxAssets.load("pole_stone")
check(advancedHorizontal and advancedVertical
      and advancedStone
      and advancedHorizontal.row ~= advancedVertical.row
      and advancedStone.row ~= advancedHorizontal.row
      and advancedStone.row ~= advancedVertical.row,
      "Advanced fence models keep separate atlas rows for separate tile groups")
local recolored = VoxAssets.recolorPalette({
  [1] = { 0.05, 0.10, 0.02, 1 },
  [2] = { 0.30, 0.40, 0.08, 1 },
  [3] = { 0.55, 0.65, 0.20, 1 },
  [4] = { 0.90, 0.95, 0.50, 1 },
}, { 1, 2, 3, 4 }, worldColors)
check(recolored[1][1] == 0 and recolored[1][2] == 0,
      "voxel model darkest palette shade follows the world palette")
check(recolored[4][1] == 248 / 255 and recolored[4][2] == 248 / 255,
      "voxel model lightest palette shade follows the world palette")

do
  local oldLove = _G.love
  local bakedData
  _G.love = { image = {}, graphics = {} }
  function love.image.newImageData(w, h)
    local data = { w = w, h = h, pixels = {} }
    function data.setPixel(self, x, y, r, g, b, a)
      self.pixels[x .. ":" .. y] = { r, g, b, a }
    end
    return data
  end
  function love.graphics.newImage(data)
    bakedData = data
    return { setFilter = function() end }
  end
  local function texel(model, ci)
    local W = VoxAssets.ATLAS_W
    for _, packed in ipairs(model.texels) do
      if packed % 256 == ci then
        local o = (packed - ci) / 256
        return bakedData.pixels[(o % W) .. ":" .. math.floor(o / W)]
      end
    end
  end

  VoxAssets._resetForTests()
  local pine = VoxAssets.load("crystal_pine_short")
  check(VoxAssets.texture(worldColors) ~= nil,
        "voxel model texture can be baked under a world palette")
  check(texel(pine, 1)[1] == 0 and texel(pine, 1)[2] == 0,
        "voxel model texture bakes its darkest shade")
  check(texel(pine, 4)[1] == 248 / 255
        and texel(pine, 4)[2] == 248 / 255,
        "voxel model texture bakes its lightest shade")
  VoxAssets._resetForTests()
  VoxAssets.load("crystal_pine_short")
  check(VoxAssets.texture(gen2Palettes) ~= nil,
        "voxel model texture accepts the live Gen 2 palette bundle")
  VoxAssets._resetForTests()
  local horizontal = VoxAssets.load("poles_wood_horizontal")
  local vertical = VoxAssets.load("poles_wood_vertical")
  VoxAssets.load("pole_stone")
  check(VoxAssets.texture(advancedPalettes) ~= nil,
        "voxel model textures accept the Advanced world palette bundle")
  check(texel(horizontal, 41)[1] == advancedPalettes.world[6][4][1] / 255
        and texel(horizontal, 41)[2] == advancedPalettes.world[6][4][2] / 255
        and texel(vertical, 41)[1] == advancedPalettes.world[1][4][1] / 255,
        "the two fence models bake their distinct Advanced palette groups")
  _G.love = oldLove
end

local treeOx, treeOz = VoxAssets.spriteOrigin("crystal_berry_tree", 32, 48)
check(treeOx == 32 and treeOz == 48,
      "VOX sprite replacement keeps the 16x16 sprite centred on its cell")

for _, name in ipairs({
  "crystal_ledge_nw", "crystal_ledge_n", "crystal_ledge_ne",
  "crystal_ledge_w", "crystal_ledge_c", "crystal_ledge_e",
  "crystal_ledge_sw", "crystal_ledge_s", "crystal_ledge_se",
}) do
  local bank = MagicaVoxel.parse(readVox(name .. ".vox"))
  check(bank and bank.sx == 8 and bank.sy == 8 and bank.sz == 8
        and #bank.voxels > 100,
        name .. " is an 8x8x8 dirt-bank piece")
  check(bank.palette[3][1] > bank.palette[3][3]
        and bank.palette[3][4] > 0.9,
        name .. " uses opaque dirt colours")
end

do
  local voxels = {}
  local filled = {}
  for z = 0, 3 do
    for y = 0, 4 do
      for x = 0, 5 do
        if (x * 7 + y * 3 + z * 5) % 4 ~= 0 or (x == 2 and y == 2) then
          voxels[#voxels + 1] = { x = x, y = y, z = z, c = 1 + (x + y + z) % 5 }
          filled[(z * 5 + y) * 6 + x] = voxels[#voxels].c
        end
      end
    end
  end
  local slab = { sx = 6, sy = 5, sz = 4, voxels = voxels }
  local layers = MagicaVoxel.sliceLayers(slab)
  local W, H = 64, 64
  local slices = { {}, {}, {} }
  local ox, oy, rowH = 0, 0, 0
  for _, l in ipairs(layers) do
    if ox + l.w > W then ox, oy, rowH = 0, oy + rowH, 0 end
    slices[l.axis][l.layer] = { ox = ox, oy = oy, p0 = l.p0, q0 = l.q0 }
    ox = ox + l.w
    if l.h > rowH then rowH = l.h end
  end
  local codeShades = { 1, 2, 3, 4, 5, 6 }
  local sq = MagicaVoxel.sliceQuads(slab, codeShades, slices, W, H)
  local naive = MagicaVoxel.quads(slab, codeShades, 0, 1)
  check(#sq < #naive, "slice quads merge across colours")
  local planes = { { 2, 3 }, { 1, 3 }, { 1, 2 } }
  local dirs = { { 1, 1, 1 }, { 1, -1, 2 }, { 3, 1, 3 }, { 3, -1, 4 },
                 { 2, 1, 5 }, { 2, -1, 6 } }
  local function at(x, y, z)
    if x < 0 or y < 0 or z < 0 or x >= 6 or y >= 5 or z >= 4 then return nil end
    return filled[(z * 5 + y) * 6 + x]
  end
  local exposed = 0
  for _, d in ipairs(dirs) do
    local a, sgn, code = d[1], d[2], d[3]
    local pa, qa = planes[a][1], planes[a][2]
    for z = 0, 3 do
      for y = 0, 4 do
        for x = 0, 5 do
          local c = { x, y, z }
          if at(x, y, z) then
            local n = { x, y, z }
            n[a] = n[a] + sgn
            if not at(n[1], n[2], n[3]) then
              exposed = exposed + 1
              local plane = sgn > 0 and c[a] + 1 or c[a]
              local cu, cv = c[pa] + 0.5, c[qa] + 0.5
              local hits, texelOk = 0, false
              for _, q in ipairs(sq) do
                if q.shade == code then
                  local m = {}
                  for k = 1, 4 do m[k] = { q[k][1], q[k][3], q[k][2] } end
                  if m[1][a] == plane then
                    local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
                    local uvU0, uvU1, uvV0, uvV1
                    for k = 1, 4 do
                      local mu, mv = m[k][pa], m[k][qa]
                      if mu <= u0 then u0, uvU0 = mu, q.uv[k][1] end
                      if mu >= u1 then u1, uvU1 = mu, q.uv[k][1] end
                      if mv <= v0 then v0, uvV0 = mv, q.uv[k][2] end
                      if mv >= v1 then v1, uvV1 = mv, q.uv[k][2] end
                    end
                    if cu > u0 and cu < u1 and cv > v0 and cv < v1 then
                      hits = hits + 1
                      local tu = uvU0 + (cu - u0) / (u1 - u0) * (uvU1 - uvU0)
                      local tv = uvV0 + (cv - v0) / (v1 - v0) * (uvV1 - uvV0)
                      local sl = slices[a][c[a]]
                      texelOk = math.floor(tu * W) == sl.ox + c[pa] - sl.p0
                                and math.floor(tv * H) == sl.oy + c[qa] - sl.q0
                    end
                  end
                end
              end
              check(hits == 1, "every exposed voxel face is covered exactly once")
              check(texelOk, "every exposed voxel face samples its own slice texel")
            end
          end
        end
      end
    end
  end
  check(exposed > 0, "the slice test model has exposed faces")
  local area = 0
  for _, q in ipairs(sq) do
    local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
    for k = 1, 4 do
      for j = 1, 3 do
        lo[j] = math.min(lo[j], q[k][j])
        hi[j] = math.max(hi[j], q[k][j])
      end
    end
    local span = 1
    for j = 1, 3 do
      if hi[j] > lo[j] then span = span * (hi[j] - lo[j]) end
    end
    area = area + span
  end
  check(area == exposed, "slice quads cover exposed faces only, never hidden ones")
end

print("magicavoxel tests: PASS")
