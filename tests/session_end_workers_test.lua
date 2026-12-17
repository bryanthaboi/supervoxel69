local probe = io.open("src/core/Data.lua", "r")
if probe then
  probe:close()
else
  local status = os.execute(("cd ../.. && %s mods/supervoxel69/tests/session_end_workers_test.lua")
    :format(arg[-1] or "luajit"))
  os.exit((status == 0 or status == true) and 0 or 1)
end
package.path = "./?.lua;./?/init.lua;" .. package.path

local fallback = arg[1] == "fallback"
if fallback then
  local Callbacks = require("src.mods.UnifiedCallbacks")
  local catalog = Callbacks.catalog
  Callbacks.catalog = function()
    local out = catalog()
    out.events["session.ending"] = nil
    return out
  end
end

local T = require("tests.modkit")
local Data = require("src.core.Data")
Data:load()
local run = T.sdk.loadMod("mods/supervoxel69", { data = Data })
T.eq(#run.errors, 0, "loads clean")
local lib = run.loader.exports.supervoxel69.lib

local order = {}
local Pool = lib.require("WorkerPool")
local Cache = lib.require("MeshCache")
Pool.shutdown = function() order[#order + 1] = "pool" end
Cache.joinThreads = function() order[#order + 1] = "tree" end

local game = {}
function game.reset() order[#order + 1] = "reset" end

local update
for _, entry in ipairs(run.loader.hooks.chains["core.update"] or {}) do
  if entry.owner == "supervoxel69" then update = entry.callback end
end
T.check(update ~= nil, "sv69 wraps core.update")
lib.full.step = function() return false end
if update then update(function() end, game, 1 / 60) end
if fallback then
  T.eq(rawget(game, "_sv69Reset"), true, "without the engine event sv69 wraps the live game's reset")
else
  T.eq(rawget(game, "_sv69Reset"), nil, "with the engine event sv69 leaves reset alone and listens for session.ending")
end

require("src.core.SessionLifecycle").endGameSession(game)

local mode = fallback and "without the engine event" or "with the engine event"
T.eq(table.concat(order, ","), "pool,tree,reset",
  "ending the session stops the geometry and tree-hash workers before the game resets, " .. mode)

run.release()
if not fallback then
  local status = os.execute(("%s mods/supervoxel69/tests/session_end_workers_test.lua fallback")
    :format(arg[-1] or "luajit"))
  T.check(status == 0 or status == true, "the reset fallback stops the workers on an engine without session.ending")
end
T.finish("session_end_workers_test" .. (fallback and " fallback" or ""))
