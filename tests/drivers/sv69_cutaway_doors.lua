local U = require("tests.drivers.util")
local Version = require("src.core.GameVersion")
local Pipelines = require("src.render.Pipelines")

local STOPS = {
  [1] = {
    { "CELADON_CITY", 24, 3, "down", "g1_celadon_mansion_rear", "rear" },
    { "CELADON_CITY", 24, 11, "up", "g1_celadon_mansion_front", false },
    { "CELADON_CITY", 9, 5, "down", "g1_celadon_mart_behind", "front", 2.2, 1, 2 },
  },
  [2] = {
    { "CELADON_CITY", 16, 3, "down", "g2_celadon_rear_carpet", "rear" },
    { "CELADON_CITY", 17, 2, "down", "g2_celadon_rear_approach", "rear" },
    { "GOLDENROD_CITY", 31, 19, "down", "g2_goldenrod_behind_house", "front" },
    { "GOLDENROD_CITY", 31, 19, "down", "g2_goldenrod_behind_house_low", "front", 1, 3 },
    { "GOLDENROD_CITY", 29, 22, "up", "g2_goldenrod_house_front", false },
    { "GOLDENROD_CITY", 6, 9, "down", "g2_radio_tower_east_wing_behind", "cut" },
    { "GOLDENROD_CITY", 5, 11, "down", "g2_radio_tower_west_wing_behind", "front", 1.7 },
  },
  [3] = {
    { "FR_CELADON_CITY", 30, 4, "down", "g3_frlg_condo_rear", "rear" },
    { "FR_CELADON_CITY", 41, 25, "down", "g3_frlg_house_behind", "front" },
    { "FR_CELADON_CITY", 43, 30, "up", "g3_frlg_house_front", false },
  },
}

local failed = false
local function report(ok, label)
  print((ok and "PASS " or "FAIL ") .. label)
  failed = failed or not ok
end

local function doorList(slot)
  local out, kinds = {}, {}
  for _, d in ipairs(slot.doors or {}) do
    out[#out + 1] = string.format("%s %d..%d z=%.1f", d.kind, d.x0, d.x1, d.z)
    kinds[d.kind] = (kinds[d.kind] or 0) + 1
  end
  return table.concat(out, "; "), kinds
end

local function boot3(game)
  for _ = 1, 900 do
    if game.phase == "boot" and game.boot then break end
    U.wait(1)
  end
  game:_handleBootAction({ action = "new_game", name = "RED" })
  U.wait(220)
  require("src.core.game3.trainer_sight").check = function() return false end
  require("src.core.game3.objects").forDraw = function() return {} end
end

local function run(game)
  local gen = Version.generation()
  if gen == 3 then boot3(game) else U.wait(45) end
  local ex = assert(game.mods and game.mods.exports and game.mods.exports.supervoxel69, "supervoxel69 not loaded")
  local lib = ex.lib
  require("mods.supervoxel69.tools.recache")(game)
  local V3 = lib.require("Voxel3D")
  local state, loading = lib.require("VoxelState"), lib.require("VoxelLoading")
  local Occ = lib.require("Occlusion")
  local scene = gen == 3 and lib.gen3("Scene") or nil

  if love.graphics.validateShader then
    for _, v in ipairs({ { "plain", false, false, false }, { "lite", false, false, true },
                         { "plain doorless", false, false, false, true }, { "lite doorless", false, false, true, true } }) do
      local ok, err = love.graphics.validateShader(true, V3._source(v[2], v[3], v[4], v[5]))
      report(ok, "glsl es validate " .. v[1] .. (ok and "" or (" " .. tostring(err))))
    end
  end

  local draw, draws = love.draw, 0
  love.draw = function(...)
    draw(...)
    draws = draws + 1
  end
  local dir = assert(os.getenv("POKEPORT_SHOT_DIR"))
  local project = V3.viewProjection
  for _, s in ipairs(STOPS[gen]) do
    local id, x, y, facing, tag, expect, zoom, level = s[1], s[2], s[3], s[4], s[5], s[6], s[7] or 1, s[8] or 1
    local want = s[9] or 1
    V3.viewProjection = function(cx, cy, vw, vh) return project(cx, cy, vw * zoom, vh * zoom) end
    Pipelines.setLevel("supervoxel69", level)
    if gen == 1 then
      U.teleport(game, id, x, y, facing)
    elseif gen == 2 then
      game.world.trySceneScript = function() return false end
      game.world.checkTrainerBattle = function() return false end
      game.world:warpToMapId(id, x, y, facing)
      game.world.neighbors = {}
    else
      require("src.core.game3.map").load(nil, game, id, { x = x, y = y, facing = facing })
      require("src.core.game3.scripting.space")._pendingOnFrame = false
      pcall(function() require("src.ui.game3.map_name_popup").dismiss() end)
    end
    local start, t = draws, love.timer.getTime()
    local ready
    repeat
      U.wait(1)
      local here
      if gen == 3 then
        local b = scene.current()
        here = b and b.rootId == id and b.readyAt
      else
        local map = gen == 1 and game.overworld and game.overworld.map or game.world.map
        here = state.ready and map and map.id == id and (gen == 1 or not game.world.mapSetup)
      end
      ready = here and not loading.active() and not state.loading and draws >= start + 5
        and Pipelines.worldPipeline() == "supervoxel69"
    until ready or love.timer.getTime() - t > 25
    if gen == 2 then game.world.npcs, game.world.entities = {}, {} end
    local slot, kinds, text
    local settle = draws
    repeat
      U.wait(1)
      slot = nil
      for i = 1, Occ.count do
        local o = Occ.out[i]
        local tx, k = doorList(o)
        if expect and (expect == "cut" or k[expect]) and (not slot or o.alpha < slot.alpha) then
          slot, kinds, text = o, k, tx
        end
      end
    until (slot and slot.alpha <= Occ.OPACITY + 0.01 and draws >= settle + 3) or draws >= settle + 60
    for i = 1, Occ.count do
      local o = Occ.out[i]
      print(string.format("  CUT %s x=%.1f..%.1f z=%.1f..%.1f y=%.1f..%.1f alpha=%.2f doors=[%s]", tag,
        o.x0, o.x1, o.z0, o.z1, o.y0, o.y1, o.alpha, (doorList(o))))
    end
    report(ready, tag .. " scene ready")
    if level > 1 then report(state.level == level, tag .. " runs at level " .. tostring(state.level)) end
    if expect then
      report(slot ~= nil and slot.alpha <= Occ.OPACITY + 0.01,
        string.format("%s box fully faded (alpha %.2f)", tag, slot and slot.alpha or -1))
    end
    if expect and expect ~= "cut" then
      report(slot ~= nil and (kinds[expect] or 0) >= want,
        tag .. " faded box carries " .. want .. " " .. expect .. " door(s) [" .. tostring(text) .. "]")
      local packed = V3.render and V3.render.cutDoors or 0
      report(packed >= want, tag .. " doors packed into the shader (" .. packed .. ")")
    elseif not expect then
      report(Occ.count == 0, tag .. " nothing is cut in front of the building (" .. Occ.count .. ")")
    end
    report(ready and U.still(game, dir .. "/20_" .. tag .. ".png") or false, tag .. " shot")
  end
  love.draw, V3.viewProjection = draw, project
end

return function(game)
  local ok, err = xpcall(run, debug.traceback, game)
  if not ok then report(false, "driver " .. tostring(err)) end
  love.event.quit(failed and 1 or 0)
end
