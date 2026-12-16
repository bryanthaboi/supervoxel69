local V = ...
local RuntimeHooks = {}

local function generation()
  local ok, GV = pcall(require, "src.core.GameVersion")
  if ok and GV and type(GV.generation) == "function" then
    return tonumber(GV.generation())
  end
  return nil
end

local function mapOwnerFromLive()
  local game = RuntimeHooks.liveGame()
  local world = game and (game.world or game.overworld)
  local map = world and world.map
  local owner = map and getmetatable(map)
  if type(owner) == "table" and type(owner.isOutdoor) == "function" then
    return owner
  end
  return nil
end

function RuntimeHooks.liveGame()
  local mod = V and V.mod
  if mod then
    local ok, game = pcall(function() return mod.game end)
    if ok and type(game) == "table" then return game end
  end
  if generation() ~= 1 then return nil end
  local ok, Game = pcall(require, "src.core.Game")
  return ok and Game or nil
end

local function looksLikeOwner(value)
  return type(value) == "table"
     and (type(value.update) == "function"
       or type(value.newGame) == "function"
       or type(value.continueGame) == "function"
       or type(value.applyOptions) == "function")
end

function RuntimeHooks.gameClass()
  local live = RuntimeHooks.liveGame()
  local owner = live and getmetatable(live)
  if looksLikeOwner(owner) then return owner end
  if looksLikeOwner(live) then return live end
  if generation() == 2 then
    local ok2, Game2 = pcall(require, "src.core.Game2")
    if ok2 and looksLikeOwner(Game2) then return Game2 end
  end
  if generation() == 3 then return live end
  return require("src.core.Game")
end

function RuntimeHooks.gameOwner()
  local live = RuntimeHooks.liveGame()
  if type(live) == "table" and (live.world or live.overworld) then return live end
  return RuntimeHooks.gameClass()
end

function RuntimeHooks.optionsMenuOwner()
  local ok, GV = pcall(require, "src.core.GameVersion")
  if ok and GV and GV.generation and GV.generation() == 2 then
    local ok2, Menu = pcall(require, "src.ui.gen2.OptionsMenu")
    if ok2 and type(Menu) == "table" then return Menu end
  end
  return require("src.ui.OptionsMenu")
end

function RuntimeHooks.wrapOnce(owner, method, marker, build)
  if owner[marker] then return false end
  local inner = owner[method]
  if type(inner) ~= "function" then return false end
  owner[method] = build(inner)
  owner[marker] = true
  return true
end

function RuntimeHooks.worldMapOwner()
  if generation() == 2 then
    local liveOwner = mapOwnerFromLive()
    if liveOwner then return liveOwner end
    local ok, Map = pcall(require, "src.world.gen2.Map")
    if ok and type(Map) == "table" and type(Map.isOutdoor) == "function" then
      return Map
    end
  end
  return require("src.world.Map")
end

-- src/overworld.c:1354
local GEN3_OUTDOOR = { [1] = true, [2] = true, [3] = true, [5] = true, [6] = true }

function RuntimeHooks.isOutdoor(def)
  if not def then return false end
  if generation() == 3 then
    local t = tonumber(def.mapType)
    if t then return GEN3_OUTDOOR[t] == true end
    return def.kind ~= nil and def.kind ~= "indoor"
  end
  local Map = RuntimeHooks.worldMapOwner()
  if type(Map) == "table" and type(Map.isOutdoor) == "function" then
    return Map.isOutdoor(def) and true or false
  end
  if generation() == 2 then
    if def.outdoor ~= nil then return def.outdoor and true or false end
    return def.environment == "TOWN" or def.environment == "ROUTE"
  end
  return false
end

function RuntimeHooks.borderBlockFor(map)
  if not map then return nil end
  if generation() == 2 then
    local ok, BorderFill = pcall(require, "src.world.gen2.BorderFill")
    if ok and type(BorderFill) == "table"
       and type(BorderFill.fillBlock) == "function" then
      return BorderFill.fillBlock(map.def)
    end
    return map.def and map.def.borderBlock
  end
  local TileRenderer = require("src.render.TileRenderer")
  return TileRenderer.borderBlockFor(map)
end

function RuntimeHooks.treeVoidFill(map)
  if not (map and map.def) then return false end
  if not RuntimeHooks.isOutdoor(map.def) then return false end
  if generation() == 2 then
    local ok, BorderFill = pcall(require, "src.world.gen2.BorderFill")
    local mode = ok and BorderFill and BorderFill.voidFill or "fade"
    return mode == "trees"
  end
  local TileRenderer = require("src.render.TileRenderer")
  return map.def.tileset == "OVERWORLD"
     and (TileRenderer.voidFill or "trees") == "trees"
end

return RuntimeHooks
