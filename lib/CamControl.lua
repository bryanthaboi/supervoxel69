local V = ...

local Voxel = V.require("VoxelState")
local Voxel3D = V.require("Voxel3D")
local RuntimeHooks = V.require("RuntimeHooks")

local CamControl = {}

CamControl.PINCH_SLACK = 0.02
CamControl.SURVEY_PINCH = 2.2
CamControl.PRIORITY = 10
CamControl.surveyAccum = 0

local function onTop()
  local game = RuntimeHooks.liveGame()
  local stack = game and game.stack
  if not stack then return false end
  local top = stack:top()
  if game.overworld then return top ~= nil and top == game.overworld end
  return top == nil and game.world ~= nil and game.world.map ~= nil
end

local function roaming()
  return Voxel.active() and Voxel3D.available() and onTop()
end

function CamControl.zoomTarget()
  if not roaming() then return nil end
  return "survey"
end

local function surveyStep(notches)
  local game = RuntimeHooks.liveGame()
  if not (game and game.zoomStep) then return false end
  return pcall(game.zoomStep, game, notches > 0 and -1 or 1)
end

function CamControl.zoomBy(notches)
  if not notches or notches == 0 then return false end
  if CamControl.zoomTarget() ~= "survey" then return false end
  for _ = 1, math.min(8, math.abs(notches)) do surveyStep(notches) end
  return true
end

function CamControl.pinchBy(factor)
  if not (factor and factor > 0) then return false end
  if CamControl.zoomTarget() ~= "survey" then return false end
  CamControl.surveyAccum = CamControl.surveyAccum
    + math.log(factor) / math.log(2) * CamControl.SURVEY_PINCH
  local moved = false
  while CamControl.surveyAccum >= 1 do
    CamControl.surveyAccum = CamControl.surveyAccum - 1
    surveyStep(-1)
    moved = true
  end
  while CamControl.surveyAccum <= -1 do
    CamControl.surveyAccum = CamControl.surveyAccum + 1
    surveyStep(1)
    moved = true
  end
  return moved
end

local touches = {}
local pinch = nil

local function touchCount()
  local n = 0
  for _ in pairs(touches) do n = n + 1 end
  return n
end

local function gapOf(a, b)
  local dx, dy = touches[a].x - touches[b].x, touches[a].y - touches[b].y
  return math.sqrt(dx * dx + dy * dy)
end

local function startPinch()
  if pinch or touchCount() < 2 then return end
  local a, b
  for id in pairs(touches) do
    if not a then a = id elseif not b then b = id end
  end
  local gap = gapOf(a, b)
  if gap < 16 then return end
  pinch = { a = a, b = b, gap = gap }
  CamControl.surveyAccum = 0
end

local function dropTouch(id)
  if pinch and (id == pinch.a or id == pinch.b) then pinch = nil end
  touches[id] = nil
end

function CamControl.reset()
  touches, pinch = {}, nil
  CamControl.surveyAccum = 0
end

local function onTouch(ev)
  local id = ev.id
  if ev.phase == "pressed" then
    if not ev.insideGame or CamControl.zoomTarget() == nil then return false end
    touches[id] = { x = ev.gameX or ev.x, y = ev.gameY or ev.y }
    startPinch()
    return false
  end
  local t = touches[id]
  if not t then return false end
  if ev.phase == "released" or ev.phase == "cancelled" then
    dropTouch(id)
    return false
  end
  t.x, t.y = ev.gameX or ev.x, ev.gameY or ev.y
  if pinch and (id == pinch.a or id == pinch.b) then
    local gap = gapOf(pinch.a, pinch.b)
    local factor = gap / math.max(1, pinch.gap)
    if math.abs(factor - 1) > CamControl.PINCH_SLACK then
      CamControl.pinchBy(factor)
      pinch.gap = gap
    end
    return true
  end
  return false
end

local installed = false

function CamControl.install(mod)
  if installed then return end
  installed = true
  mod = mod or V.mod

  mod.hooks:wrap("input.pointer", function(next, game, ev)
    if type(ev) == "table" and ev.source == "touch" and onTouch(ev) then
      return true
    end
    return next(game, ev)
  end, CamControl.PRIORITY)
end

return CamControl
