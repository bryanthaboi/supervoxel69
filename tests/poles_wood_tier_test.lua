local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local MagicaVoxel = assert(loadfile(ROOT .. "/lib/MagicaVoxel.lua"))()

local function newVoxAssets()
  return assert(loadfile(ROOT .. "/lib/VoxAssets.lua"))({
    require = function(name)
      if name == "MagicaVoxel" then return MagicaVoxel end
      if name == "Voxel3D" then return { FACE_SHADE = {} } end
      if name == "DayNight" then
        return { voxelPeriod = function() return "day" end }
      end
      error("unexpected VoxAssets dependency: " .. tostring(name))
    end,
    data = function() return { vox = {} } end,
    read = function(rel)
      local f = io.open(ROOT .. "/" .. rel, "rb")
      if not f then return nil end
      local buf = f:read("*a")
      f:close()
      return buf
    end,
  })
end

local failed = 0
local function check(ok, msg)
  print((ok and "[ok] " or "[FAIL] ") .. msg)
  if not ok then failed = failed + 1 end
end

for name, axis in pairs({ poles_wood_horizontal = 1, poles_wood_vertical = 3 }) do
  for _, tier in ipairs({ "full", "half", "stack" }) do
    local quads = newVoxAssets().quads(name, tier)
    local bridged = false
    for _, q in ipairs(quads or {}) do
      local lo, hi = math.huge, -math.huge
      for k = 1, 4 do
        lo, hi = math.min(lo, q[k][axis]), math.max(hi, q[k][axis])
      end
      if lo < 8 and hi > 8 then bridged = true end
    end
    check(quads and #quads > 0 and not bridged,
          name .. " keeps its two poles apart at tier " .. tier)
  end
end
os.exit(failed == 0 and 0 or 1)
