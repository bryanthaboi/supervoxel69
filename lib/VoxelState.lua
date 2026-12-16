local Voxel = {}

Voxel.ANGLES_DEG = { 0, 35, 35, 35, 35, 35 }
Voxel.ANGLE_LABELS = { "OFF", "HIGH", "MEDIUM", "LOW", "POTATO", "CUSTOM" }
Voxel.MAX_LEVEL = #Voxel.ANGLES_DEG - 1

Voxel.HOTKEY_ORDER = { 1, 2, 3, 4 }

function Voxel.defaultLevel()
  local ok, Platform = pcall(require, "src.core.Platform")
  local okD, p = false, nil
  if ok and type(Platform) == "table" and Platform.detect then okD, p = pcall(Platform.detect) end
  p = okD and type(p) == "table" and p or {}
  if p.mobile or p.android or p.ios or p.nx then return 3 end
  return 1
end

function Voxel.nextHotkeyLevel(level)
  level = level or Voxel.level
  local order = Voxel.HOTKEY_ORDER
  local at = nil
  for i, rung in ipairs(order) do
    if rung == level then at = i break end
  end
  if not at then
    local deg = Voxel.ANGLES_DEG[level + 1]
    for i, rung in ipairs(order) do
      if Voxel.ANGLES_DEG[rung + 1] == deg then at = i break end
    end
  end
  if not at then return order[1] end
  return order[at % #order + 1]
end

Voxel.level = 0
Voxel.angle = 0
Voxel.from = 0
Voxel.goal = 0
Voxel.t = 1

Voxel.ready = true

Voxel.loading = false
Voxel.loadingMap = nil
Voxel.loadingSince = 0

local clock = (love and love.timer and love.timer.getTime) or os.clock

function Voxel.beginLoading(mapId)
  if Voxel.loading and Voxel.loadingMap == mapId then return end
  Voxel.loading = true
  Voxel.loadingMap = mapId
  Voxel.loadingSince = clock()
  Voxel.ready = false
end

Voxel.LOADING_TIMEOUT = 6

function Voxel.blocking()
  return Voxel.loading and clock() - Voxel.loadingSince < Voxel.LOADING_TIMEOUT
end

function Voxel.finishLoading(mapId)
  if mapId and Voxel.loadingMap ~= mapId then return end
  Voxel.loading = false
  Voxel.loadingMap = nil
  Voxel.loadingSince = 0
end

Voxel.TWEEN_TIME = 0.25
Voxel.FOCAL = 1.0

local function ease(t)
  return t * t * (3 - 2 * t)
end

local function goalFor(level)
  return math.rad(Voxel.ANGLES_DEG[level + 1] or 0)
end

function Voxel.setLevel(level)
  level = math.floor(tonumber(level) or 0)
  if level < 0 then level = 0 end
  if level > Voxel.MAX_LEVEL then level = Voxel.MAX_LEVEL end
  local goal = goalFor(level)
  if goal <= 0 then Voxel.finishLoading() end
  if goal ~= Voxel.goal or level ~= Voxel.level then
    Voxel.from = Voxel.angle
    Voxel.goal = goal
    Voxel.t = 0
    if Voxel.angle == 0 and goal > 0 then Voxel.ready = false end
  end
  Voxel.level = level
end

function Voxel.reset()
  Voxel.level, Voxel.angle = 0, 0
  Voxel.from, Voxel.goal, Voxel.t = 0, 0, 1
  Voxel.finishLoading()
end

function Voxel.levelLabel(level)
  return Voxel.ANGLE_LABELS[(level or Voxel.level) + 1] or "OFF"
end

function Voxel.update(dt, level)
  if level ~= nil and level ~= Voxel.level then Voxel.setLevel(level) end
  if Voxel.angle == 0 and Voxel.goal > 0 and not Voxel.ready
     and not Voxel.loading then
    return
  end
  if Voxel.t < 1 then
    Voxel.t = math.min(1, Voxel.t + dt / Voxel.TWEEN_TIME)
    Voxel.angle = Voxel.from + (Voxel.goal - Voxel.from) * ease(Voxel.t)
  else
    Voxel.angle = Voxel.goal
  end
end

function Voxel.active()
  return Voxel.level > 0 or Voxel.angle > 0
end

return Voxel
