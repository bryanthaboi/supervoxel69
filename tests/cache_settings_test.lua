local root = arg[1] or arg[0]:match("^(.*)/tests/") or "."
local function one() return 1 end
local function noop() end
love = {}
local options, voxel = {}, { isModOptions = true }
local stack = require("src.ui.game3.stack")
package.loaded["src.render.Pipelines"] = { level = one }
local fx, gbc = { shadeMap = noop }, {}
package.loaded["src.render.PaletteFX"] = fx
package.loaded["src.render.GbcPalette"] = gbc
local fill = {}
package.loaded["src.core.game3.void_fill"] = fill
package.loaded["src.world.gen2.BorderFill"] = fill
package.loaded["src.render.TileRenderer"] = fill

for gen, version in ipairs({ "red", "gold", "firered" }) do
  require("src.core.GameVersion").set(version)
  local opens, invalidations, checks = 0, 0, 0
  local modules = {
    RuntimeHooks = { optionsMenuOwner = function() return options end },
    WorkerPool = { capacity = one }, TerrainAtlas = { invalidate = noop },
    QualityMode = { onLevel = noop }, Scene = { reset = noop },
    ChunkMesher = { threaded = one, treeTier = one,
      borderRadius = function() checks = checks + 1 return 12 end,
      invalidate = function() invalidations = invalidations + 1 end },
    CacheIdentity = { md5 = tostring },
    MeshCache = { moduleDirs = noop, treeHash = one, POOLS = {} },
    FullStore = { open = function()
      opens = opens + 1
      return { restore = one, migrate = noop }
    end },
  }
  local function get(name)
    assert(name ~= "VoxelSettingsMenu", "menu loaded during polling")
    return modules[name] or {}
  end
  local V = { generation = gen, require = get, gen3 = get, mod = {}, read = one }
  modules.SettingsFeature = assert(loadfile(root .. "/lib/SettingsFeature.lua"))(V)
  modules.Diag = assert(loadfile(root .. "/lib/Diag.lua"))({ mod = {} })
  local full = assert(loadfile(root .. "/lib/FullCache.lua"))(V)
  local states = {}
  local game = { data = { maps = { TOWN = { blocks = { 1 } } } }, stack = { states = states } }
  game.data.gen2Maps = game.data.maps
  local function tick(value)
    fill.mode, fill.voidFill = value, value
    full.step(game)
    assert(not full.error, full.error)
  end
  tick("trees")
  assert(full.ready and opens == 1)
  states[1], states[2] = setmetatable({}, options), voxel
  if gen == 3 then
    states[1], states[2] = nil, nil
    stack.push("option", {})
    stack.push("SuperVoxelSettings", {})
  end
  tick("water")
  states[2] = nil
  stack.pop("SuperVoxelSettings")
  tick("black")
  assert(checks == 1 and opens == 1 and invalidations == 1, "checked settings inside menu")
  states[1] = nil
  stack.pop("option")
  tick("trees")
  assert(opens == 1)
  states[1] = voxel
  if gen == 3 then stack.push("option", {}) end
  tick("black")
  tick("water")
  assert(opens == 1)
  states[1] = nil
  stack.pop("option")
  tick("water")
  tick("water")
  fx.mode, gbc.mode = version, version
  tick("water")
  assert(opens == 2 and invalidations == 2)
  print("PASS deferred settings", version)
end
