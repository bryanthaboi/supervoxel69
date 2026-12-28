local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "mods/supervoxel69"
local function noop() end

local made = {}
local function image(tag)
  local self = { tag = tag, edits = 0 }
  local function live()
    if self.released then error("Cannot use object after it has been released.", 3) end
  end
  function self.release() self.released = true end
  function self.clone() live() return image(tag .. "+copy") end
  function self.getPixel() live() return 1, 1, 1, 1 end
  function self.getString() live() return tag end
  function self.getDimensions() live() return 8, 8 end
  function self.mapPixel() live() self.edits = self.edits + 1 end
  function self.paste() live() self.edits = self.edits + 1 end
  made[#made + 1] = self
  return self
end

local shared = {}
local Assets = { register = noop }
function Assets.imageData(path)
  shared[path] = shared[path] or image(path)
  return shared[path]
end
package.loaded["src.render.Assets"] = Assets
package.loaded["src.render.TileRenderer"] = {}
package.loaded["src.render.PaletteFX"] = { worldGroupAt = function() return 0 end }
package.loaded["src.render.GbcPalette"] = {}
package.loaded["src.world.gen2.Palettes"] = {}
package.loaded["src.core.GameVersion"] = { get = function() return "red" end, generation = function() return 1 end }

local function untouched(what)
  for path, data in pairs(shared) do
    assert(not data.released, what .. " released " .. path .. ", which Assets still hands out")
    assert(data.edits == 0, what .. " drew into " .. path .. ", which Assets still hands out")
  end
end

do
  local stub = setmetatable({}, { __index = function() return function() return {} end end })
  local mods = {
    GeometrySnapshot = { fromMap = function(map) return { id = map.id, derived = {} } end,
      copy = function(v) return v end, borderColor = function() return { 0, 0, 0 } end,
      derived = function() return {} end },
    GeometryProfile = { TIERS = { [2] = true }, capture = function() return { tier = 2 } end },
    MeshPrefetchPolicy = { masks = function() return {} end },
    GeometryBuilder = { DEFAULT_BORDER = 8, MAX_BORDER = 16 },
    Structures = { TREE_TIER = 2, release = noop, invalidate = noop },
  }
  local Mesher = assert(loadfile(ROOT .. "/lib/ChunkMesher.lua"))({
    generation = 1, require = function(name) return mods[name] or stub end })
  local function prepare(i)
    local cmd = Mesher.prepare({}, { id = "M" .. i, def = {}, tileset = { image = "t" .. i } })
    assert(cmd.pixels:getString() == "t" .. i)
  end
  for i = 1, Mesher.PIXEL_CACHE + 2 do prepare(i) end
  untouched("eviction")
  prepare(1)
  Mesher.invalidate()
  untouched("invalidate")
  prepare(1)
  prepare(2)
end

love = { graphics = { newImage = function() return { setFilter = noop } end } }
do
  local Atlas = assert(loadfile(ROOT .. "/lib/TerrainAtlas.lua"))({ generation = 1, require = function() return {} end })
  local before = #made
  Atlas.prewarm({ id = "PALLET_TOWN", tileset = { id = "OVERWORLD", image = "overworld" },
    renderer = { image = { getDimensions = function() return 8, 8 end } } })
  assert(#made > before, "the terrain atlas was never built")
  untouched("the terrain atlas")
end

do
  local source = assert(io.open(ROOT .. "/lib/GoldAtlas.lua")):read("*a")
  local body = assert(source:match("local function roofOf.-\nlocal function sourceFor"))
  body = body:gsub("local function sourceFor$", "return loadSource")
  local load = assert(loadstring("local Assets = ... " .. body))(Assets)
  local out = load({ roofs = { roofs = { A = { image = "roof" } } } }, { image = "johto" }, "JOHTO|A")
  assert(out.edits == 9, "the roof tiles were not pasted")
  untouched("the roof paste")
end
print("PASS shared asset pixels are neither released nor drawn into")
