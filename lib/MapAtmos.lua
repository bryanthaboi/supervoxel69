local V = ...

local ModSetting = V.require("ModSetting")

local MapAtmos = {}

MapAtmos.KEY = "atmos"
MapAtmos.LABEL = "ATMOS"

MapAtmos.setting = ModSetting.new(MapAtmos.KEY, MapAtmos.LABEL,
                                   { false, true }, { "OFF", "ON" })

local spec = nil
local records = {}

local function load()
  if spec == nil then
    local ok, s = pcall(V.data, "voxel_atmos")
    spec = (ok and type(s) == "table") and s or false
  end
  return spec or nil
end

local function clamp(v, dflt)
  local n = tonumber(v)
  return n and math.max(0, n) or dflt
end

function MapAtmos.fogFor(map)
  if not MapAtmos.setting:get() then return nil end
  local s = load()
  local entry = s and map and map.id and s[map.id]
  if type(entry) ~= "table" then return nil end
  local hit = records[entry]
  if hit then return hit end
  local color = type(entry.color) == "table" and entry.color or {}
  hit = {
    color = { clamp(color[1], 1), clamp(color[2], 1), clamp(color[3], 1) },
    density = clamp(entry.density, 0),
    start = clamp(entry.start, 0),
    heightK = clamp(entry.heightK, 0),
  }
  records[entry] = hit
  return hit
end

function MapAtmos.invalidate()
  spec = nil
  records = {}
end

return MapAtmos
