package.path = "./?.lua;./?/init.lua;" .. package.path
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local function finish()
  if failed > 0 then
    print("[test] FAILED " .. failed)
    os.exit(1)
  end
  print("[test] all passed")
  os.exit(0)
end

local gfx = setmetatable({}, { __index = function() return function() end end })
gfx.newQuad = function() return {} end
_G.love = { graphics = gfx }

local GameVersion = require("src.core.GameVersion")
GameVersion.set("firered")
local Cache = require("tests.game3_cache")
if not Cache.root("scripts/events.lua", { native = true }) then
  print("[skip] gen3_snapshot_cache_test: " .. tostring(Cache.reason or "no imported FireRed cache"))
  os.exit(0)
end
Cache.mount("scripts/events.lua", { native = true })

local V = {}
function V.require() return {} end
function V.gen3(name) return assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
local Snapshot = V.gen3("Snapshot")

local Dataset = require("src.core.game3.dataset")
local game = { data = {} }
Dataset.hydrate(game)
local maps = game.data.maps or {}

check(Snapshot.outdoor(maps.FR_PALLET_TOWN), "pallet town map type is outdoor")
check(not Snapshot.indoor(maps.FR_PALLET_TOWN), "pallet town is not indoor")
check(Snapshot.indoor(maps.FR_PLAYERS_HOUSE_1F), "players house map type is indoor")
check(not Snapshot.outdoor(maps.FR_VICTORY_ROAD_1F) and not Snapshot.indoor(maps.FR_VICTORY_ROAD_1F),
  "victory road is an underground map, neither outdoor nor indoor")

local MB = require("src.core.game3.mb")
for _, name in ipairs({ "MB_POND_WATER", "MB_OCEAN_WATER", "MB_DEEP_WATER", "MB_WATERFALL" }) do
  local id = MB.id(name)
  check(id ~= nil, "water behavior " .. name .. " resolves")
end
check(Snapshot.behClass("POND_WATER") == "water", "pond water is water")
check(Snapshot.behClass("BRIDGE_OVER_POND_LOW") == nil, "a bridge is not water")
check(Snapshot.behClass("NORMAL") == nil, "plain ground is not water")

local Map = require("src.core.game3.map")
local Collision = require("src.core.game3.collision")
local def = maps.FR_VICTORY_ROAD_1F
check(def ~= nil, "victory road 1f exists")
if def then
  pcall(Map.ensureMidLayout, game, "FR_VICTORY_ROAD_1F", def)
  Collision.bindMap(game, "FR_VICTORY_ROAD_1F", def)
  local raised, low = 0, 0
  for y = 0, (def.height or 0) - 1 do
    for x = 0, (def.width or 0) - 1 do
      local e = Collision.elevationAt(x, y)
      if e and e >= 4 and e <= 14 then raised = raised + 1 elseif e == 3 then low = low + 1 end
    end
  end
  check(raised > 0 and low > 0, "victory road 1f mixes elevation 3 floor and raised plateau cells")
end

finish()
