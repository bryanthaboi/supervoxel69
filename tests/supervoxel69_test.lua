local probe = io.open("src/core/Data.lua", "r")
if probe then
  probe:close()
else
  local status = os.execute(("cd ../.. && %s mods/supervoxel69/tests/supervoxel69_test.lua")
    :format(arg[-1] or "luajit"))
  os.exit((status == 0 or status == true) and 0 or 1)
end
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
local Data = require("src.core.Data")
Data:load()
local run = T.sdk.loadMod("mods/supervoxel69", { data = Data })
T.eq(#run.errors, 0, "loads clean")
local exports = run.loader.exports.supervoxel69
T.check(exports ~= nil, "mod exports a table")
T.eq(exports.version, "0.1.0", "exports the manifest release version")
for _, name in ipairs({
  "Horde", "HordeGun", "HordeHud", "HordeMobs", "HordeSfx",
  "HordeExitPrompt", "HordeGameOver",
}) do
  local loaded = pcall(exports.lib.require, name)
  T.check(not loaded, "horde module removed: " .. name)
end
local RuntimeHooks = exports.lib.require("RuntimeHooks")
local InputFeature = exports.lib.require("InputFeature")
T.check(type(InputFeature.new) == "function",
        "input feature exposes an explicit boundary")
local WorldFeature = exports.lib.require("WorldFeature")
T.check(type(WorldFeature.render) == "function"
        and type(WorldFeature.installLoadingGuard) == "function"
        and type(WorldFeature.installMapHooks) == "function",
        "world feature owns the render boundary")
for _, gone in ipairs({ "BattleFeature", "OverworldBattle", "BattleScene", "BattleCam",
                       "Gen2BattleFeature", "BattleArena", "BattlePics" }) do
  T.check(not pcall(exports.lib.require, gone), gone .. " is gone with the 3D battles")
end
local CacheFeature = exports.lib.require("CacheFeature")
T.check(type(CacheFeature.new) == "function",
        "cache feature exposes an explicit boundary")
local cacheProbe = CacheFeature.new({})
T.check(type(cacheProbe.tick) == "function",
        "cache feature exposes its per-tick warm-up")
local SettingsFeature = exports.lib.require("SettingsFeature")
local function settingStub()
  return { schema = function() end, read = function() return 1 end,
           allows = function() return true end, key = "stub",
           labels = { "ON" } }
end
local settingsProbe = SettingsFeature.new({
  QualityMode = { renderSetting = settingStub() },
  Water = { setting = settingStub(), onAndroid = function() return false end },
  DayNight = { setting = settingStub() },
  MapAtmos = { setting = settingStub() },
  AntiAlias = { setting = settingStub() },
})
T.check(type(settingsProbe.installMenuRefresh) == "function",
        "settings feature owns menu lifecycle")
T.check(type(settingsProbe.installRowsHook) == "function",
        "settings feature owns options-row integration")
local CacheIdentity = exports.lib.require("CacheIdentity")
T.check(type(CacheIdentity.new) == "function",
        "cache identity exposes an explicit boundary")
T.check(type(exports.lib.require("MeshCache").key) == "function",
        "mesh cache keys by snapshot")
T.check(type(exports.lib.require("MeshRuntime").apply) == "function",
        "mesh runtime applies worker records")
local MeshPrefetchPolicy = exports.lib.require("MeshPrefetchPolicy")
do
  local current = {
    id = "PALLET_TOWN",
    def = { connections = {
      north = { map = "ROUTE_1" },
      south = { map = "ROUTE_21" },
    } },
  }
  local neighbors = {
    { map = { id = "ROUTE_1" } },
    { map = { id = "VIRIDIAN_CITY" } },
    { map = { id = "ROUTE_21" } },
  }
  local priorities = MeshPrefetchPolicy.neighborPriorities(current, neighbors)
  T.eq(priorities[1], MeshPrefetchPolicy.DIRECT,
       "declared connection receives direct-neighbour priority")
  T.eq(priorities[2], MeshPrefetchPolicy.DISTANT,
       "connection-of-connection receives distant-neighbour priority")
  T.eq(priorities[3], MeshPrefetchPolicy.DIRECT,
       "every declared connection receives direct-neighbour priority")
  T.check(MeshPrefetchPolicy.CURRENT_BODY > MeshPrefetchPolicy.DIRECT
          and MeshPrefetchPolicy.DIRECT > MeshPrefetchPolicy.CURRENT_RING
          and MeshPrefetchPolicy.CURRENT_RING > MeshPrefetchPolicy.DISTANT,
          "current body, direct body, ring, and distant priorities are ordered")
end
local GeometryBuilder = exports.lib.require("GeometryBuilder")
T.check(type(GeometryBuilder.emit) == "function",
        "geometry builder exposes the pure stream boundary")
local VegetationBuilder = exports.lib.require("VegetationBuilder")
T.check(type(VegetationBuilder.buildGrass) == "function",
        "vegetation builder exposes grass ownership")
T.check(type(VegetationBuilder.buildFlowers) == "function",
        "vegetation builder exposes flower ownership")
local StructureMatcher = exports.lib.require("StructureMatcher")
T.check(type(StructureMatcher.each) == "function",
        "structure matcher exposes the shared pattern boundary")
local StairBuilder = exports.lib.require("StairBuilder")
T.check(type(StairBuilder.build) == "function",
        "stair builder exposes the specialist boundary")
local BookcaseBuilder = exports.lib.require("BookcaseBuilder")
T.check(type(BookcaseBuilder.build) == "function",
        "bookcase builder exposes the specialist boundary")
do
  local target = { run = function(_, value) return value end }
  local installs = 0
  local wrapped = RuntimeHooks.wrapOnce(target, "run", "testHook", function(inner)
    installs = installs + 1
    return function(self, value) return inner(self, value) + 1 end
  end)
  T.eq(wrapped, true, "runtime hook helper installs once")
  T.eq(target:run(2), 3, "runtime hook helper preserves the inner call")
  T.eq(RuntimeHooks.wrapOnce(target, "run", "testHook", function()
    installs = installs + 1
    return function() return 99 end
  end), false, "runtime hook helper skips an installed marker")
  T.eq(installs, 1, "runtime hook helper does not rebuild a wrapper")
  T.eq(target:run(2), 3, "runtime hook helper keeps the original wrapper")
end
do
  T.check(type(RuntimeHooks.worldMapOwner) == "function"
          and type(RuntimeHooks.isOutdoor) == "function"
          and type(RuntimeHooks.borderBlockFor) == "function"
          and type(RuntimeHooks.treeVoidFill) == "function",
          "runtime hooks expose generation-aware map helpers")
  T.check(RuntimeHooks.isOutdoor({ tileset = "OVERWORLD" }),
          "OVERWORLD maps stay outdoor under the Gen 1 Map owner")
  T.check(not RuntimeHooks.isOutdoor({ tileset = "HOUSE" }),
          "interior tilesets stay indoor under the Gen 1 Map owner")
  T.check(not RuntimeHooks.isOutdoor(nil),
          "a missing map def is not outdoor")
  local okGold, GoldMap = pcall(require, "src.world.gen2.Map")
  T.check(okGold and type(GoldMap.isOutdoor) == "function",
          "Gold Map module answers isOutdoor")
  T.check(GoldMap.isOutdoor({ environment = "TOWN", tileset = "TILESET_JOHTO" }),
          "Gold Map treats TOWN as outdoor")
  T.check(not GoldMap.isOutdoor({ environment = "INDOOR",
                                 tileset = "TILESET_HOUSE" }),
          "Gold Map treats INDOOR as indoor")
end
do
  local TileShape = exports.lib.require("TileShape")
  local function goldMap(overrides)
    local map = {
      tileset = {
        id = "TEST_GOLD_COLL",
        collision = { { 0, 0, 0, 0 } },
        imageWidth = 16, imageHeight = 8,
      },
      cellTile = function() return 0 end,
      cellCollision = function() return 24 end,
      isWaterCell = function() return false end,
      isWalkableCell = function() return true end,
      tileAt = function() return 0 end,
    }
    for k, v in pairs(overrides or {}) do map[k] = v end
    return map
  end
  local map = goldMap()
  local shapes = TileShape.forMap(map)
  local pinned = TileShape.at(map, shapes, 0, 0, 1)
  T.eq(pinned and pinned.class, "grass",
       "Gold COLL_TALL_GRASS (24) pins grass even when cellTile is a graphic id")
  local noColl = goldMap({
    cellCollision = nil,
    cellTile = function() return 24 end,
  })
  local fallback = TileShape.at(noColl, shapes, 0, 0, 1)
  T.eq(fallback and fallback.class, "grass",
       "without cellCollision, shapes.coll still reads native cellTile")
end
do
  local TileShape = exports.lib.require("TileShape")
  local map = {
    tileset = {
      id = "TILESET_JOHTO",
      collision = { { 0x07, 0x07, 0x07, 0x07 } },
      imageWidth = 128, imageHeight = 48,
    },
    cellCollision = function() return 0x07 end,
    cellTile = function() return 0x07 end,
    isWaterCell = function() return false end,
    isWalkableCell = function() return false end,
    tileAt = function(_, _, ty)
      if ty == 0 then return 60 end
      return 76
    end,
  }
  local shapes = TileShape.forMap(map)
  local lip = TileShape.at(map, shapes, 76, 0, 1)
  T.eq(lip and lip.class, "ledge",
       "Johto hop-lip tile 76 stays ledge when terrace 60 is above")
  T.check(lip and lip.h < 16,
          "Johto hop lip is one row (6px), not a two-row wall")
  local hop = {
    tileset = map.tileset,
    cellCollision = function() return 0xA3 end,
    cellTile = function() return 0xA3 end,
    isWaterCell = function() return false end,
    isWalkableCell = function() return true end,
    tileAt = function() return 7 end,
  }
  local hopShape = TileShape.at(hop, shapes, 7, 0, 1)
  T.eq(hopShape and hopShape.class, "ledge",
       "COLL_HOP_DOWN pins unauthored tiles as ledge, not wall")
end
do
  local TileShape = exports.lib.require("TileShape")
  local map = {
    tileset = {
      id = "TILESET_HOUSE",
      collision = { { 0x07 } },
      imageWidth = 128, imageHeight = 128,
    },
    cellCollision = function() return 0x07 end,
    cellTile = function() return 0x07 end,
    isWaterCell = function() return false end,
    isWalkableCell = function() return false end,
    tileAt = function() return 50 end,
  }
  local shapes = TileShape.forMap(map)
  T.eq(shapes[50] and shapes[50].class, "table",
       "Johto house table north rim (tile 50) is pinned table")
  T.eq(shapes[2] and shapes[2].class, "stool",
       "Johto house stool tile is pinned stool")
  T.eq(shapes[50] and shapes[50].h, 6,
       "Johto house table height is the 6px house_table stand")
  local scans = 0
  local edited = {
    id = "TOUCH_TEST", def = { width = 1, height = 1 }, blocks = { 1 },
    tileset = map.tileset,
    cellCollision = function() return 0x07 end,
    cellTile = function() return 0x07 end,
    isWaterCell = function() return false end,
    isWalkableCell = function() scans = scans + 1 return false end,
    tileAt = function() return 50 end,
  }
  TileShape.at(edited, shapes, 50, 0, 1)
  local first = scans
  TileShape.at(edited, shapes, 50, 0, 1)
  T.check(first > 0 and scans == first, "cell levels are cached per map")
  edited.blocks[1] = 2
  TileShape.touch("TOUCH_TEST")
  TileShape.at(edited, shapes, 50, 0, 1)
  T.check(scans > first, "an in-place block edit rebuilds the cached cell levels")
end
local optionsState = { modOptions = {} }
optionsState.modOptions.supervoxel69 = {}
exports.lib.mod.options = {
  get = function(_, key) return optionsState.modOptions.supervoxel69[key] end,
}
local wroteOptions = 0
local fakeGame = { save = { options = optionsState },
                   mods = { modOptions = {} },
                   writeOptions = function() wroteOptions = wroteOptions + 1 end }

do
  local Voxel = exports.lib.require("VoxelState")
  local Voxel3D = exports.lib.require("Voxel3D")
  local Water = exports.lib.require("Water")
  local AntiAlias = exports.lib.require("AntiAlias")
  local GridKey = exports.lib.require("GridKey")
  local Structures = exports.lib.require("Structures")
  do
    local state = {
      outdoor = true, doorFold = {}, runs = {}, volumeHints = {},
    }
    local cells = {}
    for y = 0, 7 do cells[#cells + 1] = { 0, y } end
    for y = 0, 7 do
      state.volumeHints[GridKey.of(0, y)] = { roofRows = 4 }
    end
    local fakeMap = {
      tileAt = function(_, _, y) return y end,
    }
    Structures.buildVolume(state, fakeMap, cells)
    local houseRun = state.runs[GridKey.of(0, 0)]
    T.eq(houseRun.roofRows, 4,
         "deferred house hints reach the volume roof split")
    T.eq(houseRun.h, 16,
         "deferred house hints keep the facade at two rows")
  end
  local QualityMode = exports.lib.require("QualityMode")
  local DayNight = exports.lib.require("DayNight")
  local MapAtmos = exports.lib.require("MapAtmos")
  T.eq(MapAtmos.setting:get(), false, "ATMOS defaults OFF")
  T.eq(GridKey.of(-64, -64), 0,
       "grid keys keep the lower supported coordinate at zero")
  T.eq(GridKey.of(0, 0), 262208,
       "grid keys use the shared 4096-wide packed coordinate")
  T.eq(GridKey.of(63, 63), (63 + 64) * 4096 + (63 + 64),
       "grid keys preserve the upper supported coordinate")
  local fakeMap = { id = "VIRIDIAN_FOREST" }
  T.eq(MapAtmos.fogFor(fakeMap), nil, "ATMOS OFF: clear air even on a weather map")
  MapAtmos.setting:setValue(true, fakeGame)
  local fog = MapAtmos.fogFor(fakeMap)
  T.check(fog ~= nil, "ATMOS ON: the forest map has a haze record")
  T.check(fog ~= nil and fog.density > 0 and fog.start >= 0
          and fog.color[1] > 0, "the haze record carries color/density/start")
  T.eq(MapAtmos.fogFor({ id = "FIX_TOWN" }), nil,
       "a map with no entry draws clear air")
  local bogus = { id = "VIRIDIAN_FOREST" }
  MapAtmos.setting:setValue(false, fakeGame)
  T.eq(MapAtmos.fogFor(bogus), nil, "ATMOS OFF again: clear air")
  T.check(Water.profileFor(nil) == nil, "no tileset resolves to no wave profile")
  local gymWater = Water.profileFor("GYM")
  T.check(gymWater ~= nil and #gymWater.trains == 3
          and gymWater.swell ~= nil and gymWater.bend ~= nil,
          "the GYM tileset has a calm wave profile")
  T.check(Water.waveRate(gymWater.trains) > 0,
          "a custom profile's rate derives from its own dominant train")
  T.check(Water.waveRate() > 0, "the default trains still derive a rate")
  T.eq(#Voxel.ANGLES_DEG, 6, "VOXEL keeps OFF/HIGH/MEDIUM/LOW/POTATO/CUSTOM")
  T.eq(Voxel.ANGLE_LABELS[1], "OFF", "VOXEL OFF rung is retained")
  T.eq(Voxel.ANGLE_LABELS[2], "HIGH", "VOXEL HIGH rung is retained")
  T.eq(Voxel.ANGLE_LABELS[3], "MEDIUM", "VOXEL MEDIUM rung is retained")
  T.eq(Voxel.ANGLE_LABELS[4], "LOW", "VOXEL LOW rung is retained")
  T.eq(Voxel.ANGLE_LABELS[5], "POTATO", "VOXEL POTATO rung is retained")
  T.eq(Voxel.ANGLE_LABELS[6], "CUSTOM", "VOXEL CUSTOM rung exists")
  T.eq(QualityMode.renderFraction(), 1.0, "RENDER SCALE defaults to 100 percent")
  T.eq(QualityMode.renderFraction(), 1.0, "render fraction follows the knob")
  T.eq(QualityMode.renderSetting.values[1], 100, "RENDER SCALE ladder starts at 100")
  QualityMode.applyMode(3, fakeGame)
  T.eq(QualityMode.renderFraction(), 0.5, "LOW preset renders at 50 percent")
  T.eq(Water.setting:get(), "off", "LOW preset turns WATER off")
  T.check(QualityMode.matches(3), "an applied preset matches its mode")
  QualityMode.applyMode(1, fakeGame)
  T.eq(QualityMode.renderFraction(), 1.0, "HIGH preset restores 100 percent")
  T.eq(Water.setting:get(), "full", "HIGH preset sets WATER to FULL")
  Water.setting:setValue("off", fakeGame)
  T.check(not QualityMode.matches(1), "a changed knob breaks the preset match")
  T.eq(QualityMode.CUSTOM_LEVEL, 5, "CUSTOM is the last VOXEL rung")
  T.check(Voxel3D._source():find(
            "precision highp float", 1, true),
          "scene shader requests fragment high precision")
  local scenePinned = Voxel3D._source(false, false)
  local sceneBare = Voxel3D._source(false, true)
  T.check(scenePinned:find("#define EFFECT_PREC mediump\n", 1, true),
          "scene shader pins effect parameters for mobile prototypes")
  T.check(scenePinned:find(
            "EFFECT_PREC vec4 effect(EFFECT_PREC vec4 color", 1, true),
          "scene shader pins the effect RETURN type too (Mali S0023)")
  T.check(sceneBare:find("#define EFFECT_PREC\n", 1, true),
          "scene shader has a bare-precision retry variant")
  do
    local caps = Voxel3D.diagnostics()
    T.check(type(caps) == "table" and type(caps.available) == "boolean",
            "scene capability diagnostics return a boolean gate")
    T.check(caps.reason ~= nil,
            "scene capability diagnostics name the current gate")
    T.check(type(caps.shaderErrors) == "table",
            "scene capability diagnostics preserve shader errors")
  end
  T.check(DayNight.T.dawn > 0 and DayNight.T.dawn < DayNight.T.day,
          "DAWN pins inside the day")
  T.check(DayNight.T.dusk > DayNight.T.day
          and DayNight.T.dusk < DayNight.DAY_LEN,
          "DUSK pins inside the day")
  T.eq(DayNight.voxelPeriod(DayNight.T.day), "day",
       "Viridian canopy uses the day model under the sun")
  T.eq(DayNight.voxelPeriod(DayNight.T.night), "night",
       "the clock still reports night for Gen1's day-only canopy selection")
  T.eq(Water.setting.values[1], "off", "WATER defaults off")
  T.eq(#Water.setting.values, 4, "WATER ladder stays available")
  Water.setting:setValue("half", fakeGame)
  T.eq(Water.level(), 2, "HALF is the reflective reduced-budget rung")
  T.eq(Water.enabled(), true, "HALF keeps the reflective pass on")
  Water.setting:setValue("full", fakeGame)
  T.eq(Water.level(), 3, "FULL is the full-budget reflective rung")
  Water.setting:setValue("off", fakeGame)
  T.eq(Water.level(), 0, "WATER back OFF")
  do
    local oldOverride = Water._androidOverride
    Water._androidOverride = true
    Water.setting:setValue("full", fakeGame)
    T.eq(Water.level(), 0, "Android forces WATER off (flat water)")
    T.eq(Water.enabled(), false, "Android never runs the reflective pass")
    T.eq(Water.onAndroid(), true, "the row gate reads the same flag")
    Water._androidOverride = false
    T.eq(Water.level(), 3, "off-Android keeps the FULL rung")
    Water._androidOverride = oldOverride
    Water.setting:setValue("off", fakeGame)
  end
  T.eq(AntiAlias.setting.values[1], 0, "AA defaults off")
  T.eq(#AntiAlias.setting.values, 3, "AA ladder stays available")
  do
    local oldLove = _G.love
    local colorArgs
    local targetCanvas
    local function strictSetColor(...)
      if select("#", ...) == 0 then
        error("bad argument #1 to 'setColor' (number expected, got no value)")
      end
      colorArgs = { n = select("#", ...), ... }
    end
    _G.love = {
      graphics = {
        newCanvas = function(w, h)
          local c = { w = w, h = h }
          function c.getDimensions() return w, h end
          function c.setFilter() end
          function c.release() end
          targetCanvas = c
          return c
        end,
        newShader = function() return nil end,
        getBlendMode = function() return "alpha", "alphamultiply" end,
        setColor = strictSetColor,
        setBlendMode = function() end,
        setCanvas = function() end,
        clear = function() end,
        draw = function() end,
        setShader = function() end,
      },
    }
    local src = {}
    function src.getDimensions() return 160, 160 end
    function src.setFilter() end
    local folded = AntiAlias.resolve(src, 37, 21, "aa-setColor-regression")
    T.check(folded == targetCanvas,
            "AA fold survives a strict LÖVE 11.5 setColor stub")
    T.eq(colorArgs and colorArgs.n or 0, 4,
         "the fold resets colour with explicit RGBA arguments")
    T.eq(colorArgs and colorArgs[1] or 0, 1,
         "the fold's colour reset is white")
    _G.love = oldLove
  end
  T.eq(Structures.ROUND_RING, 12, "Brick keeps the full border ring")
  T.eq(Structures.HULL_BILLBOARDS, true, "Brick uses billboard hulls")
  T.eq(Structures.BILLBOARD_CROSS, true, "Brick crosses billboard hulls")
  do
    local Budget = exports.lib.require("BuildBudget")
    T.check(Budget.inBuild and Budget.inBuild() == false,
            "the build budget reports out-of-build outside the pump")
  end
  do
    local Debounce = exports.lib.require("VoidFillDebounce")
    Debounce.reseed("trees")
    T.eq(Debounce.tick("trees", 0), "none", "an unchanged value does nothing")
    T.eq(Debounce.tick("water", 1), "hold", "a change waits for the settle window")
    T.eq(Debounce.tick("water", 1.5), "hold", "still settling")
    local action, from = Debounce.tick("water", 2)
    T.eq(action, "invalidate", "a settled change invalidates once")
    T.eq(from, "trees", "the invalidate names the pre-burst value")
    T.eq(Debounce.tick("water", 2.1), "none", "no repeat invalidations")
    Debounce.reseed("trees")
    Debounce.tick("water", 10)
    T.eq(Debounce.tick("trees", 10.5), "none",
         "a round trip cancels the invalidate")
    Debounce.reseed("trees")
    Debounce.tick("water", 20)
    Debounce.tick("grass", 20.3)
    Debounce.tick("sand", 20.6)
    action, from = Debounce.tick("sand", 21.6)
    T.eq(action, "invalidate", "a churn burst invalidates exactly once")
    T.eq(from, "trees", "the burst invalidate names the pre-burst value")
  end
end


  do
    local files = { "mods/supervoxel69/main.lua" }
    for _, dir in ipairs({ "mods/supervoxel69/lib",
                           "mods/supervoxel69/data" }) do
      local p = io.popen('ls "' .. dir .. '"')
      for f in p:lines() do files[#files + 1] = dir .. "/" .. f end
      p:close()
    end
    local violations = {}
    for _, path in ipairs(files) do
      local f = io.open(path, "rb")
      if f then
        local src = f:read("*a") or ""
        f:close()
        local stripped = src:gsub("%[%[(.-)%]%]", function(s) return s:gsub("[^\n]", " ") end)
        local lines = {}
        for line in (stripped .. "\n"):gmatch("(.-)\n") do
          local l = line:gsub('"[^"]*"', '""')
          lines[#lines + 1] = l:gsub("%-%-[^\n]*", " ")
        end
        local declared = {}
        local function scoped(name, pi)
          local k = pi
          while k >= 1 do
            local hdr = nil
            for j = k, 1, -1 do
              if lines[j]:match("%f[%w_]function[%s%(]") then hdr = j break end
            end
            if not hdr then return false end
            local params = lines[hdr]:match("function[^%(]*%b()")
            if not params then
              local acc = lines[hdr]
              for j = hdr + 1, math.min(hdr + 30, #lines) do
                acc = acc .. " " .. lines[j]
                params = acc:match("function[^%(]*%b()")
                if params then break end
              end
            end
            if params and params:find("%f[%w_]" .. name .. "%f[^%w_]") then
              return true
            end
            for j = hdr, pi do
              if lines[j]:match("^%s*for%s") and
                 (lines[j]:match("for%s+[^=]-%f[%w_]" .. name
                                  .. "%f[^%w_][^=]-in")
                  or lines[j]:match("for%s+[%w_%s,]*%f[%w_]" .. name
                                    .. "%f[^%w_]%s*=")) then
                return true
              end
            end
            k = hdr - 1
          end
          return false
        end
        for li = 1, #lines do
          local decl = lines[li]:match("^%s*local%s+([%w_%s,]+)")
          if decl then
            for name in decl:gmatch("[%w_]+") do
              if name ~= "function" and name ~= "_" and not declared[name] then
                declared[name] = li
                for pi = 1, li - 1 do
                  local prior = lines[pi]
                  if prior:match("^%s*" .. name .. "%s*=") then goto continue end
                  local pos = 1
                  while true do
                    local s = prior:find(name, pos, true)
                    if not s then break end
                    local j = s - 1
                    while j >= 1 and prior:sub(j, j) == " " do j = j - 1 end
                    local nonSpace = prior:sub(j, j)
                    local pre = prior:sub(s - 1, s - 1)
                    local post = prior:sub(s + #name, s + #name)
                    local isKey = nonSpace == "," or nonSpace == "{"
                    if not isKey
                       and (pre == "" or not pre:match("[%w_%.:%(%[{%\"]"))
                       and (post == "" or not post:match("[%w_]"))
                       and not scoped(name, pi) then
                      violations[#violations + 1] = path .. ":" .. pi
                          .. " touches `" .. name .. "` before its first local at "
                          .. li
                      break
                    end
                    pos = s + #name
                  end
                  ::continue::
                end
              end
            end
          end
        end
      end
    end
    for _, v in ipairs(violations) do print("FWD-LOCAL " .. v) end
    T.eq(#violations, 0,
         "no module touches a name before its first local declaration")
  end


do
  local chains = run.loader.hooks.chains
  local pad
  for _, entry in ipairs(chains["input.gamepad"] or {}) do
    if entry.owner == "supervoxel69" then pad = entry.callback end
  end
  local event = { phase = "pressed", button = "b" }
  T.check(pad and pad(function(_, ev) return ev end, {}, event) == event,
          "boot gate passes gamepad events through outside installation")
  for _, name in ipairs({ "input.wheel" }) do
    local held = false
    for _, entry in ipairs(chains[name] or {}) do
      if entry.owner == "supervoxel69" then held = true end
    end
    T.check(not held, name .. " is left alone with the battle camera gone")
  end
  for _, name in ipairs({ "input.pointer", "input.key" }) do
    local mine
    for _, entry in ipairs(chains[name] or {}) do
      if entry.owner == "supervoxel69" then mine = entry end
    end
    T.check(mine ~= nil and mine.priority < 1000,
            name .. " is hooked below the display-layout priority")
  end
  T.check(chains["render.compose"] == nil
          or not (function()
            for _, entry in ipairs(chains["render.compose"]) do
              if entry.owner == "supervoxel69" then return true end
            end
          end)(),
          "no render.compose takeover")
  for _, rel in ipairs({ "lib/CamControl.lua", "lib/InputFeature.lua", "main.lua",
                         "gen1/main.lua", "gen2/main.lua" }) do
    local f = assert(io.open("mods/supervoxel69/" .. rel, "r"))
    local text = f:read("*a")
    f:close()
    T.check(not text:find("function Game[%w]*:[%w]+%(")
            and not text:find("Game%.touch") and not text:find("Game%.keypressed")
            and not text:find("Game%.wheelmoved") and not text:find("Game%.gamepad"),
            rel .. " replaces no Game input method")
    T.check(not text:find("getPixelDimensions") and not text:find("love%.system"),
            rel .. " sizes from the engine context, not the window")
  end
end

do
  local Pipelines = require("src.render.Pipelines")
  local realLevel = Pipelines.level
  local level = 0
  Pipelines.level = function(id) if id == "supervoxel69" then return level end return realLevel(id) end
  local hooks = {}
  local fakeMod = {
    hooks = { wrap = function(_, name, fn) hooks[name] = fn end },
    content = { screens = { register = function() end } },
    options = { define = function() end },
  }
  local feature = SettingsFeature.new({
    mod = fakeMod,
    QualityMode = exports.lib.require("QualityMode"),
    Water = exports.lib.require("Water"),
    AntiAlias = exports.lib.require("AntiAlias"),
    source = exports.lib.source,
  })
  feature.installRowsHook()
  local function engineRows()
    return { { id = "tilt" }, { key = "shaderfx" }, { id = "shaderfx2" },
             { key = "battleBg" }, { id = "zoom" }, { id = "pipeline:supervoxel69" } }
  end
  local function ids(rows)
    local out = {}
    for _, r in ipairs(rows) do out[r.id or r.key] = true end
    return out
  end
  local same = function(_, rows) return rows end
  local off = ids(hooks["ui.options.rows"](same, {}, engineRows()))
  T.check(off.tilt and off.shaderfx and off.shaderfx2 and off.battleBg,
          "VOXEL OFF keeps the engine TILT and SHADER FX rows")
  T.check(not off["pipeline:supervoxel69"] and off["supervoxel69:settings"],
          "the VOXEL row moves into VOXEL SETTINGS")
  level = 2
  local on = ids(hooks["ui.options.rows"](same, {}, engineRows()))
  T.check(not on.tilt and not on.shaderfx and not on.shaderfx2 and on.battleBg
          and on.zoom, "VOXEL ON hides only the rows it overrides, BATTLE BG stays")
  Pipelines.level = realLevel

  local rowIds = {}
  for _, r in ipairs(feature.rows(fakeGame)) do rowIds[#rowIds + 1] = r.id end
  local joined = table.concat(rowIds, ",")
  T.check(not joined:find("cache") and not joined:find("prebuild")
          and not joined:find("daytime") and not joined:find("atmos"),
          "VOXEL SETTINGS has no cache or baggage rows: " .. joined)
  for _, want in ipairs({ "pipeline:supervoxel69", "supervoxel69:renderScale",
                          "supervoxel69:aa", "supervoxel69:zoom" }) do
    T.check(joined:find(want, 1, true) ~= nil, "VOXEL SETTINGS has " .. want)
  end
  T.check(not joined:find("battles", 1, true), "VOXEL SETTINGS has no 3D battle row")
end

do
  local QualityMode = exports.lib.require("QualityMode")
  local writes = 0
  local game = { save = { options = {} }, mods = { modOptions = {} },
                 writeOptions = function() writes = writes + 1 end }
  local AntiAlias = exports.lib.require("AntiAlias")
  AntiAlias.setting:setValue(0, game, true)
  QualityMode.applyMode(4, game)
  T.eq(writes, 1, "a quality preset writes the options once")
  QualityMode.applyMode(1, game)
  T.eq(AntiAlias.samples(), 0, "HIGH does not force supersampling")
  AntiAlias.setting:setValue(2, game, true)
  T.check(QualityMode.matches(1), "AA is its own knob and keeps the preset match")
  AntiAlias.setting:setValue(0, game, true)
  for level, p in ipairs(QualityMode.PRESETS) do
    T.eq(p.aa, nil, "preset " .. level .. " leaves AA alone")
    T.check(type(p.border) == "number", "preset " .. level .. " sets a border radius")
  end
end

do
  local GoldAtlas = exports.lib.require("GoldAtlas")
  local src = assert(io.open("mods/supervoxel69/lib/GoldAtlas.lua")):read("*a")
  T.check(not src:find("newCanvas", 1, true), "GoldAtlas never renders the atlas to a canvas")
  T.check(not src:find("newImageData()", 1, true) and not src:find(":newImageData", 1, true),
    "GoldAtlas never reads pixels back from the GPU")
  T.check(type(GoldAtlas.pump) == "function" and type(GoldAtlas.request) == "function",
    "GoldAtlas bakes queued work from the update tick")
  local gen2src = assert(io.open("mods/supervoxel69/gen2/main.lua")):read("*a")
  T.check(not gen2src:find("GoldAtlas.forMap", 1, true),
    "the Gen 2 draw path only peeks baked atlases")
end

do
  local DayNight = exports.lib.require("DayNight")
  local saved = DayNight.clockSource
  DayNight.clockSource = function() return 18.5 end
  DayNight.update(0)
  T.eq(DayNight.hours(), 18.5, "the sky reads the game clock when a source has one")
  DayNight.clockSource = function() return nil end
  DayNight.update(0)
  local d = os.date("*t")
  T.check(math.abs(DayNight.hours() - (d.hour + d.min / 60)) < 0.1,
          "no game clock falls back to the wall clock")
  DayNight.clockSource = saved
  DayNight.update(0)
end

do
  local chunk = assert(loadfile("mods/supervoxel69/gen2/main.lua"))
  local Gen2 = chunk(exports.lib)
  local made = 0
  local Map = {}
  Map.__index = Map
  function Map.new(def, tileset)
    made = made + 1
    return setmetatable({ def = def, tileset = tileset, id = def.id }, Map)
  end
  local function npc(px, py)
    return { px = px, py = py, cellX = 0, cellY = 0,
             pose = function(self) return nil, self.px, self.py, "down", 0, false, false end }
  end
  local atlas = { getDimensions = function() return 8, 8 end }
  local tileset = { image = "x.png", tilePalettes = {} }
  local maps = {
    A = { id = "A", tileset = "T", width = 2, height = 2 },
    B = { id = "B", tileset = "T", width = 2, height = 2 },
    C = { id = "C", tileset = "T", width = 2, height = 2 },
  }
  local world = {
    maps = maps, tilesets = { T = tileset },
    camera = { x = 0, y = 0 },
    player = { px = 16, py = 16, cellX = 1, cellY = 1, facing = "down", stepFlip = false,
               spriteYOffset = -4, walkPhase = function() return 1 end, sprite = {} },
    npcs = {}, entities = {},
    neighbors = { { id = "B", ox = 64, oy = 0 } },
    ghosts = {},
    atlasFor = function(_, def) return atlas, tileset end,
    hour = function() return 12 end,
    minute = function() return 30 end,
    flyHides = function(self) return self.flying, self.flying end,
  }
  world.map = setmetatable({ id = "A", def = maps.A, tileset = tileset }, Map)
  world.entities[1] = world.player
  world.npcs[1] = npc(32, 32)
  local ctx = { state = world }
  local s1 = Gen2.state(ctx)
  T.check(s1 ~= nil, "gen2 source adapts the live world")
  local nb1 = s1.neighbors[1] and s1.neighbors[1].map
  T.eq(#s1.entities, 2, "gen2 entities are the player plus npcs, once each")
  T.check(s1.entities[1] == s1.player, "the player leads the entity list")
  local _, _, py = s1.player:pose()
  T.eq(py, 12, "the gen2 player pose folds in the sprite y offset")
  local s2 = Gen2.state(ctx)
  T.check(s2.neighbors[1].map == nb1, "neighbour maps are reused frame to frame")
  T.eq(made, 1, "one Map per neighbour, not one per frame")
  world.neighbors = { { id = "B", ox = 64, oy = 0 }, { id = "C", ox = 0, oy = 64 } }
  local s3 = Gen2.state(ctx)
  T.eq(#s3.neighbors, 2, "a replaced neighbour list is picked up")
  T.check(s3.neighbors[1].map == nb1 and made == 2,
          "only the new neighbour gets a Map")
  world.flying = true
  T.check(Gen2.state(ctx).flyAnim == true, "fly hides the gen2 player")
  world.flying = false
  T.check(Gen2.state(ctx).flyAnim == nil, "the player is back after fly")
  world.peopleHidden = true
  T.eq(#Gen2.state(ctx).entities, 0, "hidden people draw no billboards")
  world.peopleHidden = nil
  world.game = { save = {} }
  T.eq(Gen2.pixelRatio(), 1, "gen2 sizes from the playfield ratio")
  local canvas = love.graphics.newCanvas(10, 10)
  T.check(Gen2.present(canvas, { width = 10, height = 10 }) == canvas,
          "a canvas already at the logical size goes through untouched")
end

do
  local chunk = assert(loadfile("mods/supervoxel69/gen1/main.lua"))
  local Gen1 = chunk(exports.lib)
  local player = { cellX = 3, cellY = 4 }
  local pika = { pikachuFollower = true, cellX = 3, cellY = 4, moving = false }
  local ow = { map = {}, camera = {}, player = player, entities = { player, pika } }
  local state = Gen1.state({ state = ow })
  T.eq(#state.entities, 1, "a Pikachu tucked under the player is not drawn")
  pika.cellX = 2
  T.eq(#Gen1.state({ state = ow }).entities, 2, "a trailing Pikachu is drawn")
  T.check(state.map == ow.map and state.player == player,
          "the gen1 state reads through to the overworld")
end
do
  local Pipelines = require("src.render.Pipelines")
  local def = Pipelines.get("supervoxel69")
  T.check(def and def.required == true, "VOXEL is always on while the mod is on")
  T.eq(Pipelines.maxLevel("supervoxel69"), 5, "VOXEL picks HIGH through CUSTOM")
  local Voxel = exports.lib.require("VoxelState")
  for _, rung in ipairs(Voxel.HOTKEY_ORDER) do
    T.check(rung > 0, "the quality hotkey never lands on OFF")
  end
  local Platform = require("src.core.Platform")
  local realDetect = Platform.detect
  Platform.detect = function() return { ios = true, mobile = true } end
  T.eq(Voxel.defaultLevel(), 3, "a phone starts on LOW")
  Platform.detect = function() return { android = true } end
  T.eq(Voxel.defaultLevel(), 3, "an Android phone starts on LOW")
  Platform.detect = function() return {} end
  T.eq(Voxel.defaultLevel(), 1, "a desktop starts on HIGH")
  Platform.detect = realDetect
  T.eq(def and def.defaultLevel, Voxel.defaultLevel(), "the pipeline registers the device default")
end
do
  local Pipelines = require("src.render.Pipelines")
  local QualityMode = exports.lib.require("QualityMode")
  local fresh = { save = { options = { pipelines = {} } }, mods = { modOptions = {} },
                  writeOptions = function() end }
  Pipelines.setLevel("supervoxel69", 3)
  QualityMode.renderSetting:setValue(100, fresh, true)
  QualityMode.enforce(3, fresh)
  T.eq(Pipelines.level("supervoxel69"), 3, "a fresh install stays on its starting mode")
  T.eq(QualityMode.renderSetting:get(), 50, "a fresh install gets that mode's settings")
  T.eq(fresh.save.options.pipelines.supervoxel69, 3, "the starting mode is saved")

  local stored = { save = { options = { pipelines = { supervoxel69 = 3 } } }, mods = { modOptions = {} },
                   writeOptions = function() end }
  QualityMode.renderSetting:setValue(75, stored, true)
  QualityMode.enforce(3, stored)
  T.eq(Pipelines.level("supervoxel69"), QualityMode.CUSTOM_LEVEL,
       "a saved mode with a hand-changed row still turns CUSTOM")
  Pipelines.setLevel("supervoxel69", 1)

  local Voxel = exports.lib.require("VoxelState")
  local potato = { save = { options = { pipelines = { voxel = 6 } } }, mods = { modOptions = {} },
                   writeOptions = function() end }
  Pipelines.applyOptions(potato.save.options)
  T.eq(Pipelines.level("supervoxel69"), Voxel.defaultLevel(),
       "a potato_voxel level left in the save is not read as a SuperVoxel69 mode")
  QualityMode.renderSetting:setValue(100, potato, true)
  QualityMode.enforce(Pipelines.level("supervoxel69"), potato)
  T.check(Pipelines.level("supervoxel69") ~= QualityMode.CUSTOM_LEVEL,
          "a potato_voxel save does not drop SuperVoxel69 into CUSTOM")
  T.eq(potato.save.options.pipelines.voxel, 6, "potato_voxel's own level is left alone")
  Pipelines.setLevel("supervoxel69", 1)
end
do
  local Diag = exports.lib.require("Diag")
  local V = exports.lib
  local realCache = V.mod.cache
  local files = {}
  V.mod.cache = { write = function(_, rel, bytes) files[rel] = bytes; return true end }
  Diag._reset()
  T.check(Diag.notice() == nil, "no notice while 3D works")
  Diag.report("update", "boom")
  T.check(not Diag.blocked, "an update error alone does not stop the bake")
  Diag.report("unavailable", { available = false, reason = "scene_shader_compile",
                               error = "0:12: too many varyings" }, true)
  T.check(Diag.blocked, "3D unavailable stops the bake")
  local text = files["sv69-diag.txt"]
  T.check(text and text:find("scene_shader_compile", 1, true)
          and text:find("too many varyings", 1, true) and text:find("boom", 1, true),
          "sv69-diag.txt holds the reason, the shader error and earlier errors")
  T.check(text and text:find("mod_version", 1, true) and text:find("renderer", 1, true),
          "sv69-diag.txt carries the mod version and GPU info")
  T.check((Diag.notice() or ""):find("sv69-diag.txt", 1, true) ~= nil,
          "the on-screen notice names the file")
  T.check(Diag.report("unavailable", { reason = "scene_shader_compile" }, true) == false,
          "the same failure is written once")
  local full = V.require("FullCache")
  local Pipelines = require("src.render.Pipelines")
  local realLevel = Pipelines.level
  Pipelines.level = function(id) if id == "supervoxel69" then return 1 end return realLevel(id) end
  T.eq(full.step({}), false, "the cache does not bake or show its cover while 3D is unavailable")
  Pipelines.level = realLevel
  Diag._reset()

  for _ = 1, Diag.NIL_STREAK - 1 do Diag.frame("scene begin failed: x", false) end
  T.check(Diag.notice() == nil, "a short run of flat frames raises nothing")
  Diag.frame("scene begin failed: x", false)
  T.check((Diag.notice() or ""):find("3D drawing failed", 1, true) ~= nil,
          "a long run of flat frames outside loading raises the notice")
  T.check((files["sv69-diag.txt"] or ""):find("flat_world", 1, true) ~= nil,
          "and writes why the world went flat")
  T.check(not Diag.blocked, "a flat streak does not stop the bake")
  Diag._reset()
  for _ = 1, Diag.NIL_STREAK * 2 do Diag.frame("cache not ready", true) end
  T.check(Diag.notice() == nil, "flat frames while loading raise nothing")

  files = {}
  Diag._reset()
  Diag.note("cache_ready", true)
  Diag.flush(0)
  T.check((files["sv69-diag.txt"] or ""):find("cache_ready = true", 1, true) ~= nil,
          "the first heartbeat writes the file even when nothing failed")
  files = {}
  Diag.note("cache_ready", false)
  Diag.flush(1)
  T.check(files["sv69-diag.txt"] == nil, "heartbeats are throttled")
  Diag.flush(1 + Diag.HEARTBEAT)
  T.check(files["sv69-diag.txt"] ~= nil, "a changed status is written after the throttle")
  Diag._reset()
  V.mod.cache = realCache

  local Voxel3D = assert(loadfile("mods/supervoxel69/lib/Voxel3D.lua"))(V)
  local realNewShader = love.graphics.newShader
  love.graphics.newShader = function(src)
    if src:find("#define VOXEL_LITE", 1, true) then error("lite says no") end
    return { full = true, send = function() end, hasUniform = function() return false end,
             release = function() end }
  end
  local sh = Voxel3D.liteShader()
  T.check(sh and sh.full, "a lite shader that will not compile falls back to the full shader")
  T.check((Voxel3D.liteError or ""):find("lite says no", 1, true) ~= nil,
          "and the lite compile error is kept for sv69-diag.txt")
  T.check(Voxel3D.diagnostics().liteShader.fellBack == true, "diagnostics report the fallback")
  love.graphics.newShader = realNewShader
  Voxel3D.invalidate()
end
do
  local Compat = assert(loadfile("mods/supervoxel69/lib/Voxel3D.lua"))(exports.lib)
  local realVersion, realNewShader = love.getVersion, love.graphics.newShader
  local seen = {}
  love.graphics.newShader = function(src)
    seen[#seen + 1] = src
    if src:find("SV69_ATTRIBUTE_LOCATION", 1, true) and src:find("metal", 1, true) then
      error("located attribute refused")
    end
    if not src:find("SV69_ATTRIBUTE_LOCATION", 1, true) and src:find("metal", 1, true) then
      error("'attribute' index '0' is used more than once")
    end
    return { src = src }
  end
  love.getVersion = function() return 12, 0, 0, "Bestest Friend" end
  local sh = Compat.newShader("void main() {}")
  T.check(sh and sh.src:find("#define SV69_ATTRIBUTE_LOCATION", 1, true) == 1,
          "LOVE 12 compiles VertexShade at its own attribute location first")
  seen = {}
  local _, err = Compat.newShader("metal")
  T.eq(#seen, 2, "LOVE 12 falls back to the unlocated source when the located one fails")
  T.check(err and err:find("used more than once", 1, true) and err:find("located attribute refused", 1, true),
          "and keeps both errors")
  love.getVersion = function() return 11, 5, 0, "Mysterious Mysteries" end
  seen = {}
  sh = Compat.newShader("void main() {}")
  T.check(sh and #seen == 1 and not sh.src:find("SV69_ATTRIBUTE_LOCATION", 1, true),
          "LOVE 11 compiles the source unchanged, once")
  for _, rel in ipairs({ "lib/Voxel3D.lua", "lib/Water.lua" }) do
    local f = assert(io.open("mods/supervoxel69/" .. rel, "r"))
    local text = f:read("*a")
    f:close()
    T.check(text:find("#ifdef SV69_ATTRIBUTE_LOCATION%s+layout %(location = 3%) attribute float VertexShade;%s+#else%s+attribute float VertexShade;") ~= nil
            and text:find("attributeLocations()", 1, true) ~= nil,
            rel .. " puts VertexShade past LOVE 12's three built-in attribute slots")
  end
  love.getVersion, love.graphics.newShader = realVersion, realNewShader
end
run.release()
T.finish("supervoxel69")
