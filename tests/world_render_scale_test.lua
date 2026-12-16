local probe = io.open("src/core/Data.lua", "r")
if probe then
  probe:close()
else
  local status = os.execute(("cd ../.. && %s mods/supervoxel69/tests/world_render_scale_test.lua")
    :format(arg[-1] or "luajit"))
  os.exit((status == 0 or status == true) and 0 or 1)
end
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
local Data = require("src.core.Data")
Data:load()
local run = T.sdk.loadMod("mods/supervoxel69", { data = Data })
T.eq(#run.errors, 0, "loads clean")
local lib = run.loader.exports.supervoxel69.lib

local WorldFeature = lib.require("WorldFeature")
local Voxel3D = lib.require("Voxel3D")
local VoxelState = lib.require("VoxelState")
local VoxelLoading = lib.require("VoxelLoading")
local QualityMode = lib.require("QualityMode")
local AntiAlias = lib.require("AntiAlias")

local saved = {
  available = Voxel3D.available, frame = VoxelLoading.frame,
  lingers = VoxelLoading.lingers, fraction = QualityMode.renderFraction,
  samples = AntiAlias.samples, loading = VoxelState.loading,
}
Voxel3D.available = function() return true end
VoxelLoading.frame = function() end
VoxelLoading.lingers = function() return false end
AntiAlias.samples = function() return 0 end
VoxelState.loading = false

local G = love.graphics
local realNewCanvas = G.newCanvas
local made = 0
G.newCanvas = function(...)
  made = made + 1
  return realNewCanvas(...)
end

local W, H = 1024, 768
local function scene(sizes)
  return {
    render = function(_, w, h)
      sizes.w, sizes.h = w, h
      local c = realNewCanvas(w, h)
      sizes.canvas = c
      return c
    end,
    prefetch = function() end,
  }
end

local function genSource(path, gen3)
  local V = setmetatable({
    gen3 = function() return {} end,
  }, { __index = lib })
  if gen3 then
    local chunk = assert(loadfile(path))
    return chunk(V)
  end
  return assert(loadfile(path))(lib)
end

for _, case in ipairs({
  { "gen1", "mods/supervoxel69/gen1/main.lua" },
  { "gen2", "mods/supervoxel69/gen2/main.lua" },
  { "gen3", "mods/supervoxel69/gen3/main.lua", true },
}) do
  local name, path, gen3 = case[1], case[2], case[3]
  local ok, Source = pcall(genSource, path, gen3)
  T.check(ok and type(Source) == "table", name .. " source loads")
  if ok and type(Source) == "table" then
    local sizes = {}
    local src = setmetatable({
      state = function() return {} end,
      pixelRatio = function() return 1 end,
      scene = scene(sizes),
    }, { __index = Source })
    for _, fraction in ipairs({ 0.75, 0.5, 0.33 }) do
      QualityMode.renderFraction = function() return fraction end
      made = 0
      local ctx = { width = W, height = H, vw = 240, vh = 160, scale = 4 }
      local okR, out = pcall(WorldFeature.render, ctx, src)
      T.check(okR, ("%s at %d%%: renders (%s)"):format(name, fraction * 100, tostring(okR or out)))
      T.check(okR and out ~= nil and out == sizes.canvas,
        ("%s at %d%%: the reduced scene canvas is the override"):format(name, fraction * 100))
      T.eq(made, 0,
        ("%s at %d%%: no window-size canvas is made for it"):format(name, fraction * 100))
    end
    local realScales = WorldFeature.engineScalesOverride
    WorldFeature.engineScalesOverride = function() return false end
    QualityMode.renderFraction = function() return 0.5 end
    local ctx = { width = W, height = H, vw = 240, vh = 160, scale = 4 }
    local okR, out = pcall(WorldFeature.render, ctx, src)
    WorldFeature.engineScalesOverride = realScales
    local ow, oh = 0, 0
    if okR and out then ow, oh = out:getWidth(), out:getHeight() end
    T.check(okR and ow == W and oh == H,
      ("%s on an engine that does not scale: window-size override (%dx%d)"):format(name, ow, oh))
  end
end

do
  local realDPI = G.getDPIScale
  G.getDPIScale = function() return 3 end
  for _, case in ipairs({
    { "gen1", "mods/supervoxel69/gen1/main.lua" },
    { "gen2", "mods/supervoxel69/gen2/main.lua" },
  }) do
    local ok, Source = pcall(genSource, case[2])
    local d = ok and type(Source) == "table" and Source.pixelRatio({ width = W, height = H })
    T.eq(d, 3, case[1] .. ": a 3x screen renders at 3 pixels per unit")
  end
  G.getDPIScale = realDPI
end

do
  local Renderer = require("src.render.Renderer")
  local realMirror = Renderer.mirrorsWorldOverride
  Renderer.mirrorsWorldOverride = function() return true end
  local realDraw = G.draw
  local flips = {}
  G.draw = function(d, x, y, r, sx, sy, ...)
    if flips.watch == d then flips[#flips + 1] = (tonumber(sy) or 1) < 0 end
    return realDraw(d, x, y, r, sx, sy, ...)
  end
  local function flipCount()
    local n = 0
    for i = 1, #flips do if flips[i] then n = n + 1 end end
    return n
  end
  QualityMode.renderFraction = function() return 1 end
  for _, case in ipairs({
    { "gen1", "mods/supervoxel69/gen1/main.lua", false, 0, 1 },
    { "gen2", "mods/supervoxel69/gen2/main.lua", false, 1, 0 },
    { "gen3", "mods/supervoxel69/gen3/main.lua", true, 0, 1 },
  }) do
    local name, path, gen3, sceneFlips, coverFlips = case[1], case[2], case[3], case[4], case[5]
    local ok, Source = pcall(genSource, path, gen3)
    if ok and type(Source) == "table" then
      local sceneCanvas = realNewCanvas(32, 24)
      for i = #flips, 1, -1 do flips[i] = nil end
      flips.watch = sceneCanvas
      local live = setmetatable({
        state = function() return {} end,
        pixelRatio = function() return 1 end,
        scene = { render = function() return sceneCanvas end, prefetch = function() end },
      }, { __index = Source })
      local ctx = { width = 32, height = 24, vw = 240, vh = 160, scale = 1 }
      local okP = pcall(WorldFeature.render, ctx, live)
      T.check(okP and flipCount() == sceneFlips,
        ("%s: the mirrored 3D scene is flipped %d time(s) for its engine path (got %d)")
          :format(name, sceneFlips, flipCount()))

      local coverCanvas = realNewCanvas(32, 24)
      local realDrawCover = VoxelLoading.draw
      VoxelLoading.draw = function() return coverCanvas end
      for i = #flips, 1, -1 do flips[i] = nil end
      flips.watch = coverCanvas
      local src = setmetatable({
        state = function() return nil, true end,
        pixelRatio = function() return 1 end,
      }, { __index = Source })
      local okC = pcall(WorldFeature.render, { width = 32, height = 24, vw = 240, vh = 160, scale = 1 }, src)
      VoxelLoading.draw = realDrawCover
      T.check(okC and flipCount() == coverFlips,
        ("%s: the 2D loading cover is flipped %d time(s) for its engine path (got %d)")
          :format(name, coverFlips, flipCount()))
    end
  end
  flips.watch = nil
  G.draw = realDraw
  Renderer.mirrorsWorldOverride = realMirror
end

G.newCanvas = realNewCanvas
Voxel3D.available, VoxelLoading.frame = saved.available, saved.frame
VoxelLoading.lingers, QualityMode.renderFraction = saved.lingers, saved.fraction
AntiAlias.samples, VoxelState.loading = saved.samples, saved.loading

T.finish("world render scale")
