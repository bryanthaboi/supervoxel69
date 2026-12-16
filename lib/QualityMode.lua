local V = ...

local ModSetting = V.require("ModSetting")
local Water = V.require("Water")
local RuntimeHooks = V.require("RuntimeHooks")

local QualityMode = {}

QualityMode.KEY = "renderScale"
QualityMode.LABEL = "RENDER SCALE"

QualityMode.renderSetting = ModSetting.new(
  QualityMode.KEY, QualityMode.LABEL,
  { 100, 75, 50, 33 }, { "100%", "75%", "50%", "33%" })

QualityMode.CUSTOM_LEVEL = 5

QualityMode.PRESETS = {
  [1] = { render = 100, water = "full", border = 24, trees = "full" },
  [2] = { render = 75, water = "sky", border = 20, trees = "half" },
  [3] = { render = 50, water = "off", border = 12, trees = "stack" },
  [4] = { render = 33, water = "off", border = 8, trees = "stack" },
}

local function applyBorder(level)
  local p = QualityMode.PRESETS[level]
  if not (p and p.border) then return end
  local ok, ChunkMesher = pcall(V.require, "ChunkMesher")
  if ok and type(ChunkMesher) == "table" and ChunkMesher.setGeometry then
    ChunkMesher.setGeometry(p.border, p.trees)
  end
end
QualityMode.applyBorder = applyBorder

function QualityMode.renderFraction()
  return (QualityMode.renderSetting:get() or 100) / 100
end

local function writeOptions(game)
  if game and game.writeOptions then pcall(game.writeOptions, game) end
end

function QualityMode.applyMode(level, game)
  local p = QualityMode.PRESETS[level]
  if not p then return end
  QualityMode.renderSetting:setValue(p.render, game, true)
  Water.setting:setValue(p.water, game, true)
  writeOptions(game)
end

local function valueMatches(setting, want)
  local got = setting:get()
  if got == want then return true end
  for _, opt in ipairs(setting.values) do
    if opt == want then return false end
  end
  return got == setting.values[1]
end

function QualityMode.matches(level)
  local p = QualityMode.PRESETS[level]
  if not p then return true end
  return valueMatches(QualityMode.renderSetting, p.render)
     and valueMatches(Water.setting, p.water)
end

local lastLevel
function QualityMode.onLevel(level, game)
  if lastLevel == nil then
    lastLevel = level
    applyBorder(level)
    return
  end
  if level == lastLevel then return end
  lastLevel = level
  applyBorder(level)
  if level >= 1 and level <= 4 then
    QualityMode.applyMode(level, game or RuntimeHooks.liveGame())
  end
end

local checked = { level = nil, serial = nil }
function QualityMode.enforce(level, game)
  if level < 1 or level > 4 then return end
  if checked.level == level and checked.serial == ModSetting.serial then return end
  game = game or RuntimeHooks.liveGame()
  local opts = game and ((game.save and game.save.options) or game.options)
  if type(opts) ~= "table" then return end
  checked.level, checked.serial = level, ModSetting.serial
  if QualityMode.matches(level) then return end
  local Pipelines = require("src.render.Pipelines")
  local stored = type(opts.pipelines) == "table" and opts.pipelines.supervoxel69 ~= nil
  if stored then
    Pipelines.setLevel("supervoxel69", QualityMode.CUSTOM_LEVEL)
  else
    QualityMode.applyMode(level, game)
  end
  Pipelines.syncOptions(opts)
  writeOptions(game)
  checked.serial = ModSetting.serial
end

return QualityMode
