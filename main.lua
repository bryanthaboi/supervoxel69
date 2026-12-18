local mod = ...

local V = { mod = mod, path = mod.path }

local function chunkFor(rel)
  local source = mod:read(rel)
  if not source then
    error(("supervoxel69: %s is missing, reinstall the mod"):format(rel), 0)
  end
  local chunk, err = load(source, "@" .. mod.path .. "/" .. rel)
  if not chunk then
    error(("supervoxel69: %s did not compile: %s"):format(rel, tostring(err)), 0)
  end
  return chunk
end

local modules = {}
function V.require(name)
  local hit = modules[name]
  if hit ~= nil then return hit end
  local value = chunkFor("lib/" .. name .. ".lua")(V)
  modules[name] = value
  return value
end

local dataFiles = {}
function V.data(name)
  local hit = dataFiles[name]
  if hit ~= nil then return hit end
  local value = chunkFor("data/" .. name .. ".lua")(V)
  dataFiles[name] = value
  return value
end

function V.read(rel)
  return mod:read(rel)
end

local gen3Modules = {}
function V.gen3(name)
  local hit = gen3Modules[name]
  if hit ~= nil then return hit end
  local value = chunkFor("gen3/" .. name .. ".lua")(V)
  gen3Modules[name] = value
  return value
end

do
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  local gen = ok and GameVersion and GameVersion.generation
    and tonumber(GameVersion.generation()) or 1
  V.generation = (gen == 2 or gen == 3) and gen or 1
end

local Source = chunkFor(("gen%d/main.lua"):format(V.generation))(V)
V.source = Source

local Voxel = V.require("VoxelState")
local Voxel3D = V.require("Voxel3D")
local ChunkMesher = V.require("ChunkMesher")
local DayNight = V.require("DayNight")
local Water = V.require("Water")
local AntiAlias = V.require("AntiAlias")
local QualityMode = V.require("QualityMode")
local Upscale = V.require("Upscale")
local CamControl = V.require("CamControl")
local InputFeature = V.require("InputFeature")
local WorldFeature = V.require("WorldFeature")
local VoxelLoading = V.require("VoxelLoading")
local SettingsFeature = V.require("SettingsFeature")
local RuntimeHooks = V.require("RuntimeHooks")
local ModSetting = V.require("ModSetting")
local Diag = V.require("Diag")

DayNight.clockSource = Source.clockHours

local publishedLoading
local function publishLoading()
  local loading = Voxel.loading == true
  if publishedLoading == loading then return end
  publishedLoading = loading
  mod.events:emit("mod.supervoxel69.loading_changed", {
    loading = loading,
    mapId = Voxel.loadingMap,
  })
end

mod.exports.isLoading = function()
  return Voxel.loading == true, Voxel.loadingMap
end

local warned = {}
local function warnOnce(err)
  local msg = tostring(err)
  if warned[msg] then return end
  warned[msg] = true
  if mod.log and mod.log.warn then mod.log:warn("voxel update failed: %s", msg) end
  Diag.report("update", msg)
end

local Settings = SettingsFeature.new({
  mod = mod,
  QualityMode = QualityMode,
  Water = Water,
  AntiAlias = AntiAlias,
  source = Source,
})

local function updateTick(dt, level)
  dt = math.min(dt or 0, 0.25)
  local game = RuntimeHooks.liveGame()
  WorldFeature.flushBlockRefresh()
  Settings.onLevel(level, game)
  QualityMode.onLevel(level, game)
  QualityMode.enforce(level, game)
  Voxel.update(dt, level)
  DayNight.update(dt)
  Source.update(dt, level, game)
  if Voxel.active() and V.full and V.full.ready then
    local covered = Source.covered(game)
    ChunkMesher.pump(covered or Voxel.loading)
    V.full.prefetch(game)
  end
  publishLoading()
end

mod.content.render_pipelines:register("supervoxel69", {
  label = "VOXEL",
  levels = Voxel.ANGLE_LABELS,
  priority = 20,
  required = true,
  defaultLevel = Voxel.defaultLevel(),
  gen3 = true,
  actors = "mod",

  available = function()
    local ok = Voxel3D.available()
    if not ok and not Diag.blocked then
      Diag.report("unavailable", Voxel3D.diagnostics(), true)
    end
    return ok
  end,

  update = function(dt, level)
    local ok, err = pcall(updateTick, dt, level)
    if not ok then warnOnce(err) end
  end,

  drawWorld = function(ctx)
    Diag.count("draw_world_calls")
    if not (V.full and V.full.ready) then
      Diag.frame("cache not ready", true)
      return nil
    end
    local ok, out = pcall(WorldFeature.render, ctx, Source)
    if not ok then
      Diag.report("render", { reason = "render error", error = tostring(out),
                              diagnostics = Voxel3D.diagnostics() }, true)
      error(out, 0)
    end
    Diag.frame(out == nil and (WorldFeature.lastNil or "covered") or nil,
               Voxel.loading == true or (out ~= nil),
               function() return { diagnostics = Voxel3D.diagnostics() } end)
    return out
  end,

  invalidate = function()
    Voxel3D.invalidate()
    AntiAlias.invalidate()
    Upscale.invalidate()
    VoxelLoading.invalidate()
    ChunkMesher.invalidate()
  end,
})

Settings.defineSchema()
Settings.installRowsHook()
if V.generation ~= 3 then Settings.installMenuRefresh() end

Source.install({ mod = mod })

InputFeature.new({ mod = mod, Voxel = Voxel, source = Source }).install()
CamControl.install(mod)

mod.events:on("mod.options_changed", function(payload)
  if not payload or payload.mod == mod.id then ModSetting.invalidate() end
end)

local function onSave(payload)
  ModSetting.invalidate()
  if require("src.render.Pipelines").level("supervoxel69") > 0 then
    Settings.pinEngineFx(payload and payload.game)
  end
end
mod.events:on("save.loaded", onSave)
mod.events:on("save.created", onSave)

local function stopWorkers()
  pcall(V.require("WorkerPool").shutdown)
  pcall(V.require("MeshCache").joinThreads)
end

local sessionEvent = false
do
  local ok, Callbacks = pcall(require, "src.mods.UnifiedCallbacks")
  local catalog = ok and type(Callbacks) == "table" and Callbacks.catalog and Callbacks.catalog()
  sessionEvent = type(catalog) == "table" and type(catalog.events) == "table"
    and catalog.events["session.ending"] ~= nil
end
if sessionEvent then mod.events:on("session.ending", stopWorkers) end

local function stopOnReset(game)
  if sessionEvent or type(game) ~= "table" or rawget(game, "_sv69Reset") ~= nil then return end
  local reset = game.reset
  if type(reset) ~= "function" then return end
  game._sv69Reset = true
  game.reset = function(self, ...)
    stopWorkers()
    return reset(self, ...)
  end
end

V.full = V.require("FullCache")
local gate = false
mod.hooks:wrap("core.update", function(next, game, dt)
  stopOnReset(game)
  gate = V.full.step(game)
  if not gate then return next(game, dt) end
end)
mod.hooks:wrap("render.hud", function(next, game, viewport)
  if gate then return V.full.draw(game) end
  if not Diag.notice() then return next(game, viewport) end
  local out = { next(game, viewport) }
  V.require("StackGuard").call(Diag.drawNotice)
  return unpack(out)
end)
for _, hook in ipairs({ "input.key", "input.pointer", "input.gamepad" }) do
  mod.hooks:wrap(hook, function(next, game, ev)
    if not gate then return next(game, ev) end
    if ev and ev.phase == "pressed" and (ev.key == "escape" or ev.key == "return" or not ev.key) then
      V.full.toggle()
    end
    return true
  end, 999)
end

mod.exports.version = mod.version
mod.exports.lib = V
-- other mods' own cards for their actors (lib/ActorCards.lua, README "For mod authors")
mod.exports.actors = V.require("ActorCards").exports()
