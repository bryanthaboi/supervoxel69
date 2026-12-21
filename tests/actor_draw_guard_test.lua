local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local VOXEL_SCENE = os.getenv("SV69_VOXEL_SCENE") or ROOT .. "/lib/VoxelScene.lua"
local function noop() end
local function up(fn, key)
  for i = 1, 80 do
    local name, value = debug.getupvalue(fn, i)
    if name == key then return value end
    if not name then break end
  end
  error("missing " .. key)
end

local culls = {}
love = { graphics = {
  getRendererInfo = function() return "OpenGL" end,
  setMeshCullMode = function(m) culls[#culls + 1] = m end,
  setFrontFaceWinding = noop,
} }
local drawn, warned = {}, {}
local Voxel3D = { glass = noop, boxVisible = function() return true end }
function Voxel3D.draw(mesh) drawn[#drawn + 1] = mesh.id end
local modules = {
  Mat4 = dofile(ROOT .. "/lib/Mat4.lua"),
  Voxel3D = Voxel3D,
  VoxelState = { angle = 0.61 },
  ChunkMesher = { setPaged = noop, figures = noop },
  TileShape = { groundAt = function() return 0 end },
  SpriteBillboards = { mesh = function(def)
    if def.id == "SPRITE_BROKEN" then error("sprite sheet gone") end
    return { id = def.id }
  end },
  FieldBall = { matches = function() return false end },
  VoxAssets = { forSprite = noop },
  TerrainAtlas = { forSprite = noop },
  ActorCards = { of = noop, cull = function(on) culls[#culls + 1] = on and "back" or "none" end },
  Diag = { report = function(_, msg) warned[#warned + 1] = msg end },
}
package.loaded["src.render.SpriteRenderer"] = { WALK = {}, STAND = { down = 0 } }
local V = { generation = 1 }
function V.require(name) return modules[name] or {} end
local scene = assert(loadfile(VOXEL_SCENE))(V)
local collect = up(scene.render, "collectPoses")
local cast = up(up(scene.render, "drawScene"), "drawCast")
up(collect, "cur").info = {}

local function actor(id, x)
  local e = { px = x, py = 16, cellX = x / 16, cellY = 1, sprite = { def = { id = id, frames = 1 } } }
  function e:pose() return self.sprite, self.px, self.py, "down", 0, false end
  return e
end
local state = {
  entities = { actor("SPRITE_RED", 16), actor("SPRITE_BROKEN", 48), actor("SPRITE_GIRL", 80) },
  map = { id = "PALLET_TOWN" },
}
collect(state)
local ok = pcall(cast, state)
assert(ok, "drawCast let one actor's error end the cast")
assert(drawn[1] == "SPRITE_RED" and drawn[2] == "SPRITE_GIRL" and #drawn == 2,
  "actors after the failing one were skipped: " .. table.concat(drawn, ","))
assert(culls[#culls] == "none", "culling was not reset after the failed actor")
assert(warned[1] and warned[1]:find("sprite sheet gone", 1, true), "the failing actor was not reported")
print("PASS one actor that fails to draw leaves the rest of the cast drawn")
