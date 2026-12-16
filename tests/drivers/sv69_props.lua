local U = require("tests.drivers.util")
local Version = require("src.core.GameVersion")
local Pipelines = require("src.render.Pipelines")

local routes = {
  { {"REDS_HOUSE_2F",4,4}, {"REDS_HOUSE_1F",4,5}, {"VIRIDIAN_POKECENTER",8,4}, {"VIRIDIAN_MART",4,4},
    {"OAKS_LAB",5,6}, {"PEWTER_GYM",4,9}, {"GAME_CORNER",8,7}, {"PALLET_TOWN",9,8} },
  { {"PLAYERS_HOUSE_2F",5,3}, {"PLAYERS_HOUSE_1F",5,6}, {"CHERRYGROVE_POKECENTER_1F",5,4}, {"CHERRYGROVE_MART",4,4},
    {"ELMS_LAB",5,6}, {"VIOLET_GYM",4,12}, {"RADIO_TOWER_1F",7,4}, {"NEW_BARK_TOWN",10,8} },
  { {"PLAYERS_HOUSE_2F",4,4}, {"PLAYERS_HOUSE_1F",4,5}, {"VIRIDIAN_CITY_POKEMON_CENTER_1F",7,5}, {"VIRIDIAN_CITY_MART",5,5},
    {"OAKS_LAB",6,6}, {"PEWTER_CITY_GYM",6,9}, {"CELADON_CITY_GAME_CORNER",9,7}, {"PALLET_TOWN",11,9} },
  { {"LITTLEROOT_TOWN_BRENDANS_HOUSE_2F",4,4}, {"LITTLEROOT_TOWN_BRENDANS_HOUSE_1F",4,5},
    {"OLDALE_TOWN_POKEMON_CENTER_1F",7,5}, {"OLDALE_TOWN_MART",5,5}, {"LITTLEROOT_TOWN_PROFESSOR_BIRCHS_LAB",6,6},
    {"RUSTBORO_CITY_GYM",5,10}, {"RUSTBORO_CITY_DEVON_CORP_2F",7,5}, {"RUSTBORO_CITY_DEVON_CORP_1F",7,5},
    {"LITTLEROOT_TOWN_MAYS_HOUSE_1F",5,5}, {"LITTLEROOT_TOWN_MAYS_HOUSE_2F",4,4}, {"LITTLEROOT_TOWN",8,8} },
}

return function(game)
  local gen, version = Version.generation(), Version.get()
  local prefix = ({firered="FR_", leafgreen="FR_", emerald="EM_", ruby="RU_", sapphire="SA_"})[version] or ""
  if gen == 3 then
    for _ = 1, 900 do
      if game.phase == "boot" and game.boot then break end
      U.wait(1)
    end
    game:_handleBootAction({ action = "new_game", name = "RED" })
    U.wait(220)
    require("src.core.game3.trainer_sight").check = function() return false end
  else
    U.wait(45)
  end
  local ex = game.mods and game.mods.exports and game.mods.exports.supervoxel69
  if not (ex and ex.lib) then
    print("FAIL supervoxel69 missing")
    love.event.quit(1)
    return
  end
  local state = ex.lib.require("VoxelState")
  local loading = ex.lib.require("VoxelLoading")
  local scene = gen == 3 and ex.lib.gen3("Scene")
  local draws, draw = 0, love.draw
  love.draw = function(...)
    draw(...)
    draws = draws + 1
  end
  local pass = true
  local route = routes[gen == 3 and prefix ~= "FR_" and 4 or gen]
  local custom = os.getenv("SV_PROPS")
  if custom then
    route = {}
    for name, x, y, dir in custom:gmatch("([%w_]+),(%d+),(%d+),(%a*)") do
      route[#route + 1] = {name, tonumber(x), tonumber(y), dir}
    end
    assert(#route > 0)
  end
  local started = love.timer.getTime()
  local waitLimit = gen == 2 and (#route == 1 and 20 or 5) or 3
  if gen == 2 then
    game.world.trySceneScript = function() return false end
    game.world.checkTrainerBattle = function() return false end
  end
  for _, s in ipairs(route) do
    if gen == 2 and love.timer.getTime() - started > 22 then
      print("FAIL split survey before " .. s[1])
      pass = false
      break
    end
    local id = prefix .. s[1]
    local group, num = s[1]:match("^g(%d+)_(%d+)$")
    if group then id = require("src.import.gba.map_catalog").mapIdFor(tonumber(group), tonumber(num)) end
    Pipelines.setLevel("supervoxel69", 1)
    if gen == 3 then
      local flags = require("src.core.game3.scripting.flags")
      local space = require("src.core.game3.scripting.space")
      local store = space.store
      if prefix == "FR_" then
        flags.setVar(store, nil, 0x4057, 2)
        flags.setVar(store, nil, 0x4076, 1)
      else
        flags.setVar(store, nil, 0x4092, 7)
        flags.setVar(store, nil, 0x408F, 1)
        flags.setFlag(store, nil, 0x2F2, true)
        flags.setFlag(store, nil, 0x2F3, true)
      end
      assert(game.data.maps[id], id)
      require("src.core.game3.map").load(nil, game, id, {x=s[2], y=s[3], facing="down"})
      if id:find("BATTLE_TOWER_ELEVATOR") then space._pendingOnFrame = false end
    elseif gen == 2 then
      game.world.mapScenes.PLAYERS_HOUSE_1F = 1
      game.world.mapScenes.ELMS_LAB = 2
      game.world.flashUsed = true
      game.world:warpToMapId(id, s[2], s[3], "down")
    else
      game.save.flags.EVENT_OAK_GOT_PARCEL = true
      U.teleport(game, id, s[2], s[3], "down")
    end
    local start, t = draws, love.timer.getTime()
    local ready
    repeat
      U.wait(1)
      local b = scene and scene.current()
      ready = (scene and b and b.rootId == id and b.readyAt or not scene and state.ready)
        and (gen ~= 2 or game.world.map.id == id and not game.world.mapSetup)
        and not loading.active() and not state.loading and draws >= start + 5 and Pipelines.worldPipeline() == "supervoxel69"
    until ready or love.timer.getTime() - t > waitLimit
    if ready then
      if id:find("DEWFORD_TOWN_GYM") then require("src.core.game3.field_view").setFlashLevel(0) end
      local cm = ex.lib.require("ChunkMesher")
      local map = gen == 1 and game.overworld.map or gen == 2 and game.world.map
      if scene then
        for _, e in ipairs(scene.current().entries) do
          if e.job.mapId == id then map = e.job end
        end
      end
      local rec = cm.record(map)
      local n = 0
      for _, pages in pairs(rec and rec.pages or {}) do
        for _, page in ipairs(pages) do n = n + page.mesh:getVertexCount() end
      end
      if scene and map.snap then
        print("LAYOUT", id, map.snap.key, map.snap.W, map.snap.H, map.snap.indoor, map.snap.source)
      end
      print("VERTICES", id, n)
      if gen == 2 then
        print("SURVEY", id, map.tileset.id, s[2], s[3], n)
        ready = n > 0
      end
    end
    local ok = ready and U.still(game, os.getenv("POKEPORT_SHOT_DIR") .. "/" .. id .. ".png")
    if ok and s[4] and s[4] ~= "" then
      U.hold(game, s[4], gen == 3 and 9 or 5)
      local step = draws
      for i = 1, 10 do
        U.hold(game, s[4], 1)
        local path = os.getenv("POKEPORT_SHOT_DIR") .. "/" .. id .. string.format("_%02d.png", i)
        ok = U.still(game, path) and ok
        if draws ~= step + 1 then ok = false end
        print("DRAW", id, i, draws - step)
        step = draws
      end
    end
    print((ok and "PASS " or "FAIL ") .. id)
    if not ok then pass = false end
  end
  love.draw = draw
  love.event.quit(pass and 0 or 1)
end
