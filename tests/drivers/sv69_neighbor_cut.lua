local U = require("tests.drivers.util")
local P = require("src.render.Pipelines")
local Version = require("src.core.GameVersion")

return function(game)
  local pass = true
  local ok, err = xpcall(function()
    U.wait(45)
    local gen = Version.generation()
    local ex = assert(game.mods and game.mods.exports and game.mods.exports.supervoxel69, "supervoxel69 not loaded")
    local lib = ex.lib
    local full = lib.full
    local stops = os.getenv("SV_STOPS")
      or "ROUTE_10_SOUTH:16:11:left:r10s_tower:287,SAFFRON_CITY:19:9:up:saffron_silph:0"
    local maps, seen = {}, {}
    for id in stops:gmatch("(%u[%w_]*):%d") do
      if not seen[id] then seen[id] = true maps[#maps + 1] = id end
    end
    if gen == 2 and seen.ROUTE_10_SOUTH then maps[#maps + 1] = "LAVENDER_TOWN" end
    if gen == 1 and seen.ROUTE_10 then maps[#maps + 1] = "LAVENDER_TOWN" end
    full.target(table.concat(maps, ","), nil, false)
    P.setLevel("supervoxel69", tonumber(os.getenv("SV69_LEVEL") or "1"))
    local t0 = love.timer.getTime()
    while not full.ready do
      local slice = love.timer.getTime() + 0.05
      repeat full.step(game) until full.ready or full.error or love.timer.getTime() >= slice
      assert(not full.error, full.error)
      assert(love.timer.getTime() - t0 < 600, "cache timeout")
      U.wait(1)
    end
    local Occ = lib.require("Occlusion")
    local VS = lib.require("VoxelScene")
    local state, loading = lib.require("VoxelState"), lib.require("VoxelLoading")
    local lastVW, lastVH
    local render = VS.render
    VS.render = function(st, w, h, vw, vh, ...)
      lastVW, lastVH = vw, vh
      return render(st, w, h, vw, vh, ...)
    end
    local pw, ph = (os.getenv("SV_WINDOW") or "450x975"):match("(%d+)x(%d+)")
    love.window.setMode(tonumber(pw), tonumber(ph), { resizable = true })
    if love.resize then love.resize(tonumber(pw), tonumber(ph)) end
    U.wait(10)
    if gen == 2 then
      game.world.trySceneScript = function() return false end
      game.world.checkTrainerBattle = function() return false end
    end
    local draws, draw = 0, love.draw
    love.draw = function(...) draw(...) draws = draws + 1 end
    local dir = assert(os.getenv("POKEPORT_SHOT_DIR"))
    local tag = os.getenv("SV_TAG") or Version.get()
    for id, sx, sy, facing, name, minZ in stops:gmatch("([%w_]+):(%d+):(%d+):(%a+):([%w_]+):(%d+)") do
      local x, y = tonumber(sx), tonumber(sy)
      if gen == 2 then
        game.world:warpToMapId(id, x, y, facing)
      else
        U.teleport(game, id, x, y, facing)
      end
      local start, t = draws, love.timer.getTime()
      local ready, map
      repeat
        U.wait(1)
        map = gen == 1 and game.overworld and game.overworld.map or game.world and game.world.map
        ready = state.ready and map and map.id == id and (gen == 1 or not game.world.mapSetup)
          and not loading.active() and not state.loading and draws >= start + 3
          and P.worldPipeline() == "supervoxel69"
      until ready or love.timer.getTime() - t > 25
      if gen == 2 then game.world.npcs = {} end
      local last = draws
      repeat U.wait(1) until draws >= last + 30
      local far = 0
      for k = 1, Occ.count do
        local o = Occ.out[k]
        print(string.format("  CUT cells x=%.1f..%.1f z=%.1f..%.1f alpha=%.2f", o.x0 / 16, o.x1 / 16,
          o.z0 / 16, o.z1 / 16, o.alpha))
        if o.z0 >= tonumber(minZ) then far = far + 1 end
      end
      print(string.format("STOP %s %s vw=%s vh=%s cutCount=%d", id, name, tostring(lastVW), tostring(lastVH),
        Occ.count))
      local shot = ready and U.still(game, dir .. "/05_" .. tag .. "_" .. name .. ".png")
      local good = ready and shot and Occ.count > 0 and far > 0
      print((good and "PASS " or "FAIL ") .. name)
      pass = pass and good and true or false
    end
    love.draw = draw
  end, debug.traceback)
  if not ok then print("FAIL driver", err) pass = false end
  love.event.quit(pass and 0 or 1)
end
