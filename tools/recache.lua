local function build(game)
  local full = assert(game.mods.exports.supervoxel69, "enable SuperVoxel69 in this identity").lib.full
  full.target(os.getenv("SV69_ONLY_MAPS"), os.getenv("SV69_ONLY_TILESETS"), os.getenv("SV69_FORCE") == "1")
  local level = tonumber(os.getenv("SV69_LEVEL") or "1")
  assert(level and level >= 1 and level <= 5 and level % 1 == 0, "invalid SV69_LEVEL")
  require("src.render.Pipelines").setLevel("supervoxel69", level)
  local start = love.timer.getTime()
  while not full.ready do
    full.step(game)
    assert(not full.error, full.error)
    if not full.ready then coroutine.yield() end
  end
  print("PASS cache", full.maps, "maps", full.rebuiltMaps, "rebuilt", full.rebuiltMeshes,
    "meshes", full.store.writes, "writes", love.timer.getTime() - start, "seconds")
  return full
end

if ... == "mods.supervoxel69.tools.recache" then return build end

return function(game)
  local ok, err = pcall(build, game)
  if not ok then print("FAIL cache", err) end
  love.event.quit(ok and 0 or 1)
end
