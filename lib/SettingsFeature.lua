local V = ...

local RuntimeHooks = V.require("RuntimeHooks")
local SettingsFeature = {}

SettingsFeature.ENGINE_FX_ROWS = { tilt = true, shaderfx = true, shaderfx2 = true }

local options, gbaStack
function SettingsFeature.isOpen(game)
  if V.generation == 3 then
    gbaStack = gbaStack or require("src.ui.game3.stack")
    return gbaStack.has("option") or gbaStack.has("mod_manager") or gbaStack.has("SuperVoxelSettings")
  end
  local states = game.stack and game.stack.states
  if not states then return false end
  options = options or RuntimeHooks.optionsMenuOwner()
  for i = #states, 1, -1 do
    local state = states[i]
    if getmetatable(state) == options or state.isModOptions or state.screenId == "ManagerState" then
      return true
    end
  end
  return false
end

local function voxelOn()
  return require("src.render.Pipelines").level("supervoxel69") > 0
end

local function rowKey(row)
  if type(row) ~= "table" then return nil end
  return row.id or row.key
end

local function gen3Pages()
  gbaStack = gbaStack or require("src.ui.game3.stack")
  local layer = gbaStack.top()
  local menu = layer and layer.id == "option" and layer.mod
  if type(menu) ~= "table" then return nil end
  local pages = type(menu._st) == "table" and menu._st.pages or menu._pages
  return type(pages) == "table" and pages or nil
end

function SettingsFeature.new(ctx)
  local settings = {
    { ctx.QualityMode.renderSetting,
      { "Draws the 3D world",
        "small and scales",
        "it up. Moving it",
        "makes the mode",
        "CUSTOM." } },
    { ctx.Water.setting,
      { "Reflects the world",
        "on water. SKY is",
        "sun and moon only." },
      when = function() return not ctx.Water.onAndroid() end },
    { ctx.AntiAlias.setting,
      { "Smooths 3D edges.",
        "2X and 4X cost",
        "fill rate." } },
  }

  local feature = { entries = settings }

  function feature.defineSchema()
    local schema = {}
    for _, entry in ipairs(settings) do
      schema[#schema + 1] = entry[1]:schema(entry[2])
    end
    ctx.mod.options:define(schema)
  end

  function feature.rows(game)
    local Pipelines = require("src.render.Pipelines")
    local rows = {}
    for _, row in ipairs(Pipelines.rows(game)) do
      if row.id == "pipeline:supervoxel69" then rows[#rows + 1] = row end
    end
    for _, entry in ipairs(settings) do
      if not entry.when or entry.when() then
        rows[#rows + 1] = entry[1]:row()
      end
    end
    local zoom = ctx.source and ctx.source.zoomRow and ctx.source.zoomRow()
    if zoom then rows[#rows + 1] = zoom end
    return rows
  end

  local function gen3Row(row, refill)
    local out = { id = row.id, label = row.label }
    if row.value then
      out.value = function(c) return row.value(c and c.game) end
    end
    if row.step then
      out.step = function(c, dir)
        local changed = row.step(c and c.game, dir)
        refill()
        return changed
      end
    end
    if row.activate then
      out.activate = function(c)
        row.activate(c and c.game)
        refill()
      end
    end
    return out
  end

  function feature.openGen3(game)
    local pages = gen3Pages()
    if not pages then return false end
    local page = { title = "VOXEL SETTINGS", rows = {}, index = 1, scroll = 0 }
    local function refill()
      local keep = rowKey(page.rows[page.index])
      for i = #page.rows, 1, -1 do page.rows[i] = nil end
      for _, row in ipairs(feature.rows(game)) do
        page.rows[#page.rows + 1] = gen3Row(row, refill)
      end
      for i, row in ipairs(page.rows) do
        if keep and row.id == keep then page.index = i break end
      end
    end
    refill()
    pages[#pages + 1] = page
    return true
  end

  function feature.pinEngineFx(game)
    game = game or RuntimeHooks.liveGame()
    local opts = game and game.save and game.save.options
    local Tilt = require("src.render.Tilt")
    local ShaderFX = require("src.render.ShaderFX")
    local changed = ShaderFX.active() or false
    if opts then
      for _, slot in ipairs(ShaderFX.SLOTS) do
        local key = ShaderFX.OPTION_KEY[slot]
        if opts[key] and opts[key] ~= "" then
          changed = true
          opts[key] = nil
        end
      end
      changed = changed or (opts.tilt or 0) ~= 0
      opts.tilt = 0
    end
    Tilt.setLevel(0)
    ShaderFX.deactivate()
    if changed and game and game.writeOptions then
      require("src.core.DeferredWrite").schedule("options", function()
        pcall(game.writeOptions, game)
      end)
    end
  end

  local wasOn = nil
  function feature.onLevel(level, game)
    local on = (tonumber(level) or 0) > 0
    if on and wasOn == false then feature.pinEngineFx(game) end
    wasOn = on
  end

  function feature.installRowsHook()
    ctx.mod.hooks:wrap("ui.options.rows", function(next, game, rows)
      local out = next(game, rows)
      if type(out) ~= "table" then return out end
      local hideFx = voxelOn()
      for i = #out, 1, -1 do
        local key = rowKey(out[i])
        if type(key) == "string"
           and ((hideFx and SettingsFeature.ENGINE_FX_ROWS[key])
             or key == "pipeline:supervoxel69" or key:find("^supervoxel69:")) then
          table.remove(out, i)
        end
      end
      out[#out + 1] = {
        id = "supervoxel69:settings", label = "VOXEL SETTINGS",
        value = function() return "OPEN" end,
        activate = function(g)
          if V.generation == 3 then return feature.openGen3(g) end
          require("src.ui.Screens").push(g, "SuperVoxelSettings")
        end,
      }
      return out
    end)

    if V.generation == 3 then return end
    ctx.mod.content.screens:register("SuperVoxelSettings", {
      isModOptions = true,
      new = function(game)
        if V.generation == 2 then
          local rows = feature.rows(game)
          rows[#rows + 1] = { id = "cancel", label = require("src.core.Strings").source("BACK"), cancel = true }
          return setmetatable({ game = game, rows = rows, options = game.options,
            index = 1, scroll = 0, sub = true }, RuntimeHooks.optionsMenuOwner())
        end
        return V.require("VoxelSettingsMenu").new(game, feature.rows)
      end,
    })
  end

  function feature.installMenuRefresh()
    local OptionsMenu = RuntimeHooks.optionsMenuOwner()
    RuntimeHooks.wrapOnce(OptionsMenu, "update", "superVoxelMenuRefreshHook",
      function(inner)
        local function idAt(menu, index)
          return rowKey(menu.rows and menu.rows[index or 1])
        end

        return function(self, dt)
          local on = voxelOn()
          if self.sub then return inner(self, dt) end
          if self.superVoxelOn == nil then self.superVoxelOn = on end
          if self.superVoxelOn ~= on then
            self.superVoxelOn = on
            local was = idAt(self, self.index)
            local rebuilt = OptionsMenu.new(self.game)
            self.rows = rebuilt.rows
            for i = 1, #self.rows do
              if was and idAt(self, i) == was then
                self.index = i
                break
              end
            end
            local cancel = #self.rows + 1
            if (self.index or 1) > cancel then self.index = cancel end
          end
          return inner(self, dt)
        end
      end)
  end

  return feature
end

return SettingsFeature
