local U = require("tests.drivers.util")
local Version = require("src.core.GameVersion")
local Pipelines = require("src.render.Pipelines")

return function(game)
  local v = Version.get()
  assert(v == "firered" or v == "leafgreen")
  for _ = 1, 900 do
    if game.phase == "boot" and game.boot then break end
    U.wait(1)
  end
  game:_handleBootAction({ action = "new_game", name = "RED" })
  U.wait(220)
  require("src.core.game3.trainer_sight").check = function() return false end
  require("src.core.game3.objects").forDraw = function() return {} end
  require("src.core.game3.field_weather").draw = function() end
  local ex = game.mods and game.mods.exports and game.mods.exports.supervoxel69
  if not (ex and ex.lib) then
    print("FAIL supervoxel69 missing")
    love.event.quit(1)
    return
  end
  local state = ex.lib.require("VoxelState")
  local loading = ex.lib.require("VoxelLoading")
  local scene = ex.lib.gen3("Scene")
  local draws, draw = 0, love.draw
  love.draw = function(...)
    draw(...)
    draws = draws + 1
  end
  local pass = true
  local route = {}
  local custom = os.getenv("SV_PROPS") or "PLAYERS_HOUSE_2F,4,4, VIRIDIAN_CITY_MART,5,5,"
  for name, x, y, dir in custom:gmatch("([%w_]+),(%d+),(%d+),(%a*)") do
    route[#route + 1] = {name, tonumber(x), tonumber(y), dir}
  end
  assert(#route > 0)
  local flags = require("src.core.game3.scripting.flags")
  local space = require("src.core.game3.scripting.space")
  flags.setVar(space.store, nil, 0x4057, 2)
  flags.setVar(space.store, nil, 0x4076, 1)
  for _, s in ipairs(route) do
    local id = "FR_" .. s[1]
    local group, num = s[1]:match("^g(%d+)_(%d+)$")
    if group then id = require("src.import.gba.map_catalog").mapIdFor(tonumber(group), tonumber(num)) end
    Pipelines.setLevel("supervoxel69", 1)
    assert(game.data.maps[id], id)
    require("src.core.game3.map").load(nil, game, id, {x=s[2], y=s[3], facing="down"})
    space._pendingOnFrame = false
    require("src.core.game3.field_view").setFlashLevel(0)
    local start, t = draws, love.timer.getTime()
    local ready
    repeat
      U.wait(1)
      local b = scene.current()
      ready = b and b.rootId == id and b.readyAt
        and not loading.active() and not state.loading and draws >= start + 5 and Pipelines.worldPipeline() == "supervoxel69"
    until ready or love.timer.getTime() - t > 8
    if ready then
      local cm = ex.lib.require("ChunkMesher")
      local map
      for _, e in ipairs(scene.current().entries) do
        if e.job.mapId == id then map = e.job end
      end
      local rec = cm.record(map)
      local n = 0
      for _, pages in pairs(rec and rec.pages or {}) do
        for _, page in ipairs(pages) do n = n + page.mesh:getVertexCount() end
      end
      if map.snap then
        print("LAYOUT", id, map.snap.key, map.snap.W, map.snap.H, map.snap.indoor, map.snap.source)
      end
      print("VERTICES", id, n, s[1], s[2], s[3])
      ready = n > 0
    end
    local ok = ready and U.still(game, os.getenv("POKEPORT_SHOT_DIR") .. "/" .. id .. ".png")
    if ok and s[4] and s[4] ~= "" then
      local player = require("src.core.game3.player")
      require("src.core.game3.field").unlock()
      U.hold(game, s[4], 9)
      local px, py = player.px, player.py
      local step = draws
      for i = 1, 10 do
        U.hold(game, s[4], 1)
        local path = os.getenv("POKEPORT_SHOT_DIR") .. "/" .. id .. string.format("_%02d.png", i)
        ok = U.still(game, path) and ok
        if draws ~= step + 1 then ok = false end
        print("DRAW", id, i, draws - step, player.px, player.py)
        step = draws
      end
      if player.px == px and player.py == py then ok = false end
    end
    print((ok and "PASS " or "FAIL ") .. id)
    if not ok then pass = false end
  end
  love.draw = draw
  love.event.quit(pass and 0 or 1)
end
