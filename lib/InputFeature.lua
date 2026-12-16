local InputFeature = {}

InputFeature.HOTKEY = "8"
InputFeature.PRIORITY = 10

function InputFeature.new(ctx)
  local Voxel = ctx.Voxel
  local source = ctx.source

  local function gate(game)
    if source and source.pipelineGate then return source.pipelineGate(game) end
    return game.stack and game.stack:top(), game.overworld
  end

  local function cycleVoxel(game)
    local Pipelines = require("src.render.Pipelines")
    local top, world = gate(game)
    if not Pipelines.canToggle("supervoxel69", top, world) then return false end
    Pipelines.setLevel("supervoxel69", Voxel.nextHotkeyLevel(Pipelines.level("supervoxel69")))
    local opts = (game.save and game.save.options) or game.options
    if opts then Pipelines.syncOptions(opts) end
    if game.writeOptions then pcall(game.writeOptions, game) end
    return true
  end

  local feature = { cycleVoxel = cycleVoxel }

  function feature.install()
    ctx.mod.hooks:wrap("input.key", function(next, game, ev)
      if ev and ev.phase == "pressed" and ev.key == InputFeature.HOTKEY and game then
        local top = game.stack and game.stack:top()
        local capturing = top and (top.onKeyPressed or top.textinput)
        if not capturing and cycleVoxel(game) then return true end
      end
      return next(game, ev)
    end, InputFeature.PRIORITY)
  end

  return feature
end

return InputFeature
