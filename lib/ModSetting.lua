local V = ...

local ModSetting = {}
ModSetting.__index = ModSetting
ModSetting.serial = 0

local cached = {}

function ModSetting.invalidate()
  cached = {}
  ModSetting.serial = ModSetting.serial + 1
end

local function modId()
  local mod = V.mod
  return (mod and mod.id) or "supervoxel69"
end

function ModSetting.new(key, label, values, labels)
  return setmetatable({
    key = key, label = label, values = values, labels = labels,
  }, ModSetting)
end

local function indexOf(self, value)
  for i, v in ipairs(self.values) do
    if v == value then return i end
  end
  return 1
end

function ModSetting:read()
  local hit = cached[self.key]
  if hit then return hit end
  local mod = V.mod
  local value
  if mod and mod.options then
    local ok, got = pcall(mod.options.get, mod.options, self.key)
    if ok then value = got end
  end
  hit = indexOf(self, value)
  cached[self.key] = hit
  return hit
end

function ModSetting:get()
  return self.values[self:read()]
end

function ModSetting:level()
  return self:read() - 1
end

function ModSetting:setIndex(i, game, deferWrite)
  local n = #self.values
  i = ((i - 1) % n + n) % n + 1
  cached[self.key] = i
  ModSetting.serial = ModSetting.serial + 1
  local value, id = self.values[i], modId()
  local opts = game and game.save and game.save.options
  if opts then
    opts.modOptions = opts.modOptions or {}
    opts.modOptions[id] = opts.modOptions[id] or {}
    opts.modOptions[id][self.key] = value
  end
  local loader = game and game.mods
  if loader then
    loader.modOptions = loader.modOptions or {}
    loader.modOptions[id] = loader.modOptions[id] or {}
    loader.modOptions[id][self.key] = value
  end
  if not deferWrite and game and game.writeOptions then pcall(game.writeOptions, game) end
  return value
end

function ModSetting:setValue(value, game, deferWrite)
  return self:setIndex(indexOf(self, value), game, deferWrite)
end

function ModSetting:cycle(game, dir)
  dir = dir or 1
  local n = #self.values
  local i = ((self:read() + dir - 1) % n + n) % n + 1
  return self:setIndex(i, game)
end

function ModSetting:row()
  local self_ = self
  return {
    id = "supervoxel69:" .. self.key,
    label = self.label,
    value = function()
      return self_.labels[self_:read()]
    end,
    step = function(game, dir)
      self_:cycle(game, dir)
      return true
    end,
  }
end

function ModSetting:schema(help)
  if #self.values == 2 and self.values[1] == false then
    return { key = self.key, type = "toggle", label = self.label,
             default = self.values[1], help = help }
  end
  local choices = {}
  for i, v in ipairs(self.values) do
    choices[#choices + 1] = { self.labels[i], v }
  end
  return { key = self.key, type = "choice", label = self.label,
           choices = choices, default = self.values[1], help = help }
end

return ModSetting
