local root = arg[1] or arg[0]:match("^(.*)/tests/[^/]+$") or "."
local shade
local pixels = { value = 0 }
function pixels:getDimensions() return 8, 8 end
function pixels:clone()
  return setmetatable({ value = self.value, slot = self.slot }, { __index = pixels })
end
function pixels:getPixel() return self.value, self.slot, 0, 1 end
function pixels:setPixel(_, _, r, g) self.value, self.slot = r, g end
function pixels:getString() return tostring(self.value) end
function pixels:mapPixel(fn) self.value, self.slot = fn(0, 0, 0, 0, 0, 1) end
love = {
  image = { newImageData = function() return pixels:clone() end },
  graphics = { newImage = function(data)
    return { value = data.value, slot = data.slot, setFilter = function() end,
             replacePixels = function(self, data2) self.value = data2.value end }
  end },
}
package.loaded["src.render.Assets"] = {
  register = function() end, imageData = function() return pixels end,
}
package.loaded["src.render.PaletteFX"] = { worldGroupAt = function() return 2 end,
  usesGbcPack = function() return true end, spriteObp = function(def) return def.colors end,
  shadeMap = function() return shade end }
package.loaded["src.render.TileRenderer"] = {
  recolorSample = function(_, _, _, _, colors) return colors[4][1] end,
}
local writes = 0
local atlas = assert(loadfile(root .. "/lib/TerrainAtlas.lua"))({
  generation = 1,
  require = function() return { md5 = tostring, canonical = function() return "" end } end,
  full = { store = {}, ready = true, image = function(_, _, build)
    writes = writes + 1
    return build()
  end },
})
local map = {
  id = "ROUTE_5", renderer = { image = pixels },
  tileset = { image = "test", animatedTiles = { { tile = 0, kind = "hshift", offsets = { 0, 1 } } } },
}
local colors = { {255,255,255}, {240,160,150}, {120,80,75}, {240,160,150} }
shade = { [0] = 0, 0, 0, 1 }
local faded = atlas.forMap(map, colors)
assert(faded.value == 1 and faded.slot == 2 / 7, "shade index or group lost")
local info = {}
local lookup = atlas.bind(info, map, colors).lookup
assert(lookup.value == 240 / 255)
local player = { def = { colors = colors }, image = pixels }
local sprite = atlas.forSprite(player)
assert(sprite.lookup.value == 240 / 255)
shade = nil
for _,red in ipairs({ 10, 61, 10 }) do
  colors[4][1] = red
  info.dirty = true
  local binding = atlas.bind(info, map, colors)
  assert(binding.image == faded and binding.lookup == lookup and lookup.value == red / 255)
  assert(atlas.forSprite(player) == sprite and sprite.lookup.value == red / 255)
  assert(writes == 3, "expected one indexed atlas and two animation frames")
end
print("PASS live terrain, animation and sprite palettes")

local gbc = { mode = "gbc", remap = function(c) return c end }
function gbc.resolve(c) return gbc.customRamp or c end
package.loaded["src.render.GbcPalette"] = gbc
package.loaded["src.world.gen2.Palettes"] = { bgSet = function() return { colors } end,
  objectSet = function() return { colors } end, daytimeFor = function() return "DAY" end }
local gold = assert(loadfile(root .. "/lib/GoldAtlas.lua"))({})
local world = { game = { data = { gen2Palettes = {} } } }
local raw = {}
map.def = { tileset = "test" }
map.tileset.tilePalettes = { 6 }
local normal = gold.want(world, map, raw, "DAY")
local image = gold.bake(normal)
assert(image.value == 1 and image.slot == 5 / 7)
assert(gold.want(world, map, raw, "NITE").key == normal.key)
map.tileset.tileAttrs = { { palette = 4 } }
assert(gold.bake(normal).slot == 3 / 7)
gbc.mode = "custom"
gbc.customRamp = { colors[4], colors[3], colors[2], colors[1] }
local first = gold.want(world, map, raw, "day")
gbc.customRamp = { colors[2], colors[1], colors[4], colors[3] }
local second = gold.want(world, map, raw, "day")
assert(normal.key == first.key and first.key == second.key, "Gen 2 keyed by ramp")
assert(gold.colors(map).bg[1] == gbc.customRamp)
print("PASS Gen 2 custom ramps")
