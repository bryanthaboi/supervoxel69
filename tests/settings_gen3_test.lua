local root = arg[1] or arg[0]:match("^(.*)/tests/") or "."
local featurePath = root .. "/lib/SettingsFeature.lua"
love = love or {}

local Stack = require("src.ui.game3.stack")
local level = 1
package.loaded["src.render.Pipelines"] = {
  level = function() return level end,
  rows = function()
    return { { id = "pipeline:supervoxel69", label = "VOXEL",
      value = function() return level > 0 and "HIGH" or "OFF" end,
      step = function(_, dir) level = (level + (dir or 1)) % 2 return true end } }
  end,
}

local function setting(key, labels)
  local s = { key = key, i = 1 }
  function s:schema() return { key = key } end
  function s:row()
    local me = self
    return { id = "supervoxel69:" .. key, label = key:upper(),
      value = function() return labels[me.i] end,
      step = function(game, dir)
        assert(type(game) == "table" and game.isGame3, "row got the Gen 3 game")
        me.i = (me.i - 1 + (dir or 1)) % #labels + 1
        return true
      end }
  end
  return s
end

local function load(generation)
  local menuLoaded = false
  local V = { generation = generation, require = function(name)
    if name == "VoxelSettingsMenu" then menuLoaded = true end
    if name == "RuntimeHooks" then return { optionsMenuOwner = function() return {} end } end
    return {}
  end }
  local SettingsFeature = assert(loadfile(featurePath))(V)
  local hooks, screens = {}, {}
  local mod = {
    hooks = { wrap = function(_, name, fn) hooks[name] = fn end },
    content = { screens = { register = function(_, id, def) screens[id] = def end } },
    options = { define = function() end },
  }
  local feature = SettingsFeature.new({
    mod = mod,
    QualityMode = { renderSetting = setting("renderScale", { "100%", "75%" }) },
    Water = { setting = setting("water", { "FULL", "SKY" }), onAndroid = function() return false end },
    AntiAlias = { setting = setting("aa", { "OFF", "2X" }) },
    source = { zoomRow = function() return nil end },
  })
  feature.installRowsHook()
  local rows = hooks["ui.options.rows"](function(_, r) return r end, {}, {})
  local open
  for _, r in ipairs(rows) do if r.id == "supervoxel69:settings" then open = r end end
  assert(open and open.activate, "VOXEL SETTINGS row exists")
  return open, SettingsFeature, function() return menuLoaded end, screens
end

local function pageOf(menu) return menu._st and menu._st.pages or menu._pages end

for _, shape in ipairs({ "frlg", "rse", "rs" }) do
  Stack.clear()
  local top = { rows = {}, index = 1, scroll = 0, top = true }
  local menu = shape == "rse" and { _st = { pages = { top } } } or { _pages = { top } }
  Stack.push("option", menu, { hideBelow = true, fullscreen = true })
  local open, SettingsFeature, menuLoaded = load(3)
  local game = { isGame3 = true, options = {},
    data = { screens = { SuperVoxelSettings = { new = function() return {} end } } } }

  local ok, err = pcall(open.activate, game)
  assert(ok, shape .. ": opening VOXEL SETTINGS on Gen 3 raised: " .. tostring(err))
  local pages = pageOf(menu)
  assert(#pages == 2 and pages[2].title == "VOXEL SETTINGS", shape .. ": opens as a page of OPTION")
  assert(Stack.depth() == 1 and Stack.top().id == "option", shape .. ": no extra stack layer, OPTION keeps input")
  assert(not menuLoaded(), shape .. ": the Gen 1 VoxelSettingsMenu is never loaded on Gen 3")
  assert(SettingsFeature.isOpen(game), shape .. ": FullCache sees the settings as open")

  local ids = {}
  for _, r in ipairs(pages[2].rows) do ids[#ids + 1] = r.id end
  assert(table.concat(ids, ",") == "pipeline:supervoxel69,supervoxel69:renderScale,supervoxel69:water,supervoxel69:aa",
    shape .. ": rows " .. table.concat(ids, ","))
  local c = { game = game, options = game.options }
  local aa = pages[2].rows[4]
  pages[2].index = 4
  assert(aa.value(c) == "OFF")
  assert(aa.step(c, 1) == true and pages[2].rows[4].value(c) == "2X", shape .. ": step reaches the row with the game")
  assert(pages[2].index == 4, shape .. ": refresh keeps the cursor")
  aa.step(c, -1)

  table.remove(pages)
  assert(#pages == 1 and Stack.has("option"), shape .. ": backing out leaves OPTION open")
  assert(pcall(open.activate, game) and #pageOf(menu) == 2, shape .. ": reopens")
  table.remove(pageOf(menu))
  print("PASS gen3 voxel settings page", shape)
end

do
  Stack.clear()
  local pushed
  package.loaded["src.ui.Screens"] = { push = function(g, id) pushed = { g, id } end }
  local open = load(1)
  local game = { stack = {} }
  open.activate(game)
  assert(pushed and pushed[1] == game and pushed[2] == "SuperVoxelSettings", "Gen 1/2 still push the screen")
  package.loaded["src.ui.Screens"] = nil
  print("PASS gen1/2 voxel settings screen push")
end
