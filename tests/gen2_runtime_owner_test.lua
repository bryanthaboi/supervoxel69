local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local function check(condition, message)
  if not condition then error(message or "assertion failed", 2) end
end

local versions = { "gold", "silver", "crystal" }
local live = {}
local owner = { update = function() end }
owner.__index = owner
setmetatable(live, owner)

package.loaded["src.core.GameVersion"] = {
  generation = function() return 2 end,
  get = function() return "gold" end,
}

local V = {
  mod = { game = live },
  require = function(name)
    error("unexpected mod dependency: " .. tostring(name))
  end,
}

local RuntimeHooks = assert(loadfile(ROOT .. "/lib/RuntimeHooks.lua"))(V)
check(RuntimeHooks.liveGame() == live,
      "Gen 2 liveGame must return mod.game, not the Game2 class")
check(RuntimeHooks.gameClass() == owner,
      "gameClass must remain the class/metatable used for method wrapping")
check(RuntimeHooks.gameOwner() == owner,
      "gameOwner falls back to the class while the live game has no world")
live.world = { map = {} }
check(RuntimeHooks.gameOwner() == live,
      "Gen 2 gameOwner must return the live instance once it has a world")
live.world = nil

for _, version in ipairs(versions) do
  package.loaded["src.core.GameVersion"].get = function() return version end
  check(RuntimeHooks.liveGame() == live,
        version .. " must resolve the injected live game")
end

local fallbackOwner = { update = function() end }
package.loaded["src.core.Game2"] = fallbackOwner
V.mod.game = nil
check(RuntimeHooks.liveGame() == nil,
      "Gen 2 must not expose the Game2 class as live state")
check(RuntimeHooks.gameOwner() == fallbackOwner,
      "Gen 2 bootstrap fallback must still find the Game2 hook owner")

print("gen2 runtime owner tests: PASS")
