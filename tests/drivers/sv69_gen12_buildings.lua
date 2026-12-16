local U = require("tests.drivers.util")
local Version = require("src.core.GameVersion")
local Pipelines = require("src.render.Pipelines")

return function(game)
  U.wait(45)
  local gen = Version.generation()
  local ex = game.mods and game.mods.exports and game.mods.exports.supervoxel69
  if not ex or gen > 2 then
    print("FAIL expected supervoxel69 on gen 1 or 2")
    love.event.quit(1)
    return
  end
  local view = ex.lib.require("Voxel3D")
  local state = ex.lib.require("VoxelState")
  local loading = ex.lib.require("VoxelLoading")
  local cm = ex.lib.require("ChunkMesher")
  local draw, draws, project = love.draw, 0, view.viewProjection
  love.draw = function(...)
    draw(...)
    draws = draws + 1
  end
  local route = os.getenv("SV_BUILDINGS") or (gen == 1 and "PALLET_TOWN:5:6:1:house" or "NEW_BARK_TOWN:13:6:1:house")
  local last, count, failed = nil, 0, false
  for id, x, y, scale, name in route:gmatch("([%w_]+):([%d.]+):([%d.]+):([%d.]+):([%w_]+)") do
    local cx, cy, zoom = tonumber(x), tonumber(y), tonumber(scale)
    view.viewProjection = function(_, _, w, h)
      return project(cx * 16, cy * 16 - 26 * zoom, w * zoom, h * zoom)
    end
    Pipelines.setLevel("supervoxel69", 1)
    if id ~= last then
      if gen == 2 then
        game.world.mapScenes.PLAYERS_HOUSE_1F = 1
        game.world.mapScenes.ELMS_LAB = 2
        game.world:warpToMapId(id, math.floor(cx), math.max(0, math.floor(cy) - 2), "down")
      else
        game.save.flags.EVENT_OAK_GOT_PARCEL = true
        U.teleport(game, id, math.floor(cx), math.max(0, math.floor(cy) - 2), "down")
      end
    end
    local start, t = draws, love.timer.getTime()
    local ready, n
    repeat
      U.wait(1)
      local map = gen == 1 and game.overworld.map or game.world.map
      local rec = map and cm.record(map)
      n = 0
      for _, pages in pairs(rec and rec.pages or {}) do
        for _, page in ipairs(pages) do n = n + page.mesh:getVertexCount() end
      end
      ready = n > 0 and state.ready and map.id == id and (gen == 1 or not game.world.mapSetup)
        and not loading.active() and not state.loading and draws >= start + (id == last and 2 or 5)
        and Pipelines.worldPipeline() == "supervoxel69"
    until ready or love.timer.getTime() - t > 10
    local file = id .. "_" .. name
    local ok = ready and U.still(game, os.getenv("POKEPORT_SHOT_DIR") .. "/" .. file .. ".png")
    print((ok and "PASS " or "FAIL ") .. file, n)
    failed = failed or not ok
    count, last = count + 1, id
  end
  love.draw, view.viewProjection = draw, project
  love.event.quit((failed or count == 0) and 1 or 0)
end
