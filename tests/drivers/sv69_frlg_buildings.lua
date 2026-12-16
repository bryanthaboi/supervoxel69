local U = require("tests.drivers.util")
local Map = require("src.core.game3.map")
local Pipelines = require("src.render.Pipelines")
local Perm = require("src.core.CollPermissions")

return function(game)
  for _ = 1, 900 do
    if game.phase == "boot" and game.boot then break end
    U.wait(1)
  end
  game:_handleBootAction({action = "new_game", name = "RED"})
  U.wait(220)
  require("src.core.game3.trainer_sight").check = function() return false end
  local flags = require("src.core.game3.scripting.flags")
  local store = require("src.core.game3.scripting.space").store
  flags.setVar(store, nil, 0x4057, 2)
  flags.setVar(store, nil, 0x4076, 1)
  flags.setVar(store, nil, 0x4086, 1)
  local mod = game.mods.exports.supervoxel69
  if not mod then
    print("FAIL supervoxel69 missing")
    love.event.quit(1)
    return
  end
  local scene = mod.lib.gen3("Scene")
  local loading = mod.lib.require("VoxelLoading")
  local state = mod.lib.require("VoxelState")
  local cm = mod.lib.require("ChunkMesher")
  local view = mod.lib.require("Voxel3D")
  local project = view.viewProjection
  local zoom = tonumber(os.getenv("SV_BUILDINGS_SCALE")) or 1
  local shift = tonumber(os.getenv("SV_BUILDINGS_SHIFT")) or 0
  view.viewProjection = function(cx, cy, vw, vh)
    return project(cx, cy + shift, vw * zoom, vh * zoom)
  end
  local draw, draws = love.draw, 0
  love.draw = function(...)
    draw(...)
    draws = draws + 1
  end
  local route = os.getenv("SV_BUILDINGS") or "FR_PALLET_TOWN:7:8:pallet_house"
  local count, failed = 0, false
  for id, sx, sy, name in route:gmatch("([%w_]+):(%d+):(%d+):([%w_]+)") do
    local def = assert(game.data.maps[id], id)
    Map.ensureMidLayout(game, id, def)
    local layout = def.midLayout
    local px, py, best = tonumber(sx), tonumber(sy), math.huge
    for y = 0, layout.height - 1 do
      for x = 0, layout.width - 1 do
        local d = (x - tonumber(sx)) ^ 2 + (y - tonumber(sy)) ^ 2
        if d < best and Perm.isWalkable(layout:collAt(x, y)) and layout:elevAt(x, y) ~= 1 then
          px, py, best = x, y, d
        end
      end
    end
    Pipelines.setLevel("supervoxel69", 1)
    Map.load(nil, game, id, {x=px, y=py, facing="down"})
    require("src.core.game3.scripting.space")._pendingOnFrame = false
    require("src.ui.game3.map_name_popup").dismiss()
    local start, t = draws, love.timer.getTime()
    local ready, bundle
    repeat
      U.wait(1)
      bundle = scene.current()
      ready = bundle and bundle.rootId == id and bundle.readyAt and draws >= start + 5
        and not loading.active() and not state.loading and Pipelines.worldPipeline() == "supervoxel69"
    until ready or love.timer.getTime() - t > 7
    local n = 0
    if ready then
      for _, entry in ipairs(bundle.entries) do
        if entry.job.mapId == id then
          local rec = cm.record(entry.job)
          for _, pages in pairs(rec and rec.pages or {}) do
            for _, page in ipairs(pages) do n = n + page.mesh:getVertexCount() end
          end
          print("LAYOUT", id, entry.job.snap.key, px, py, n)
        end
      end
    end
    local file = os.getenv("POKEPORT_SHOT_DIR") .. "/" .. id .. "_" .. name
    local ok = ready and n > 0 and U.still(game, file .. ".png")
    print((ok and "PASS " or "FAIL ") .. id .. "_" .. name)
    failed = failed or not ok
    count = count + 1
  end
  love.draw = draw
  view.viewProjection = project
  love.event.quit((failed or count == 0) and 1 or 0)
end
