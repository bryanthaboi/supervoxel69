local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local function check(condition, message)
  if not condition then error(message, 0) end
end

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

for _, name in ipairs({ "kanto_tree_small", "crystal_pine_tall" }) do
  local VoxAssets = newVoxAssets()
  local full = VoxAssets.quads(name, "full")
  local half = VoxAssets.quads(name, "half")
  local stack = VoxAssets.quads(name, "stack")
  check(full and half and stack, name .. " has no quads for every tier")
  check(#stack <= 16, ("%s stack tier is %d faces, budget 16"):format(name, #stack))
  check(#half <= 0.35 * #full,
        ("%s half tier is %d of %d full faces"):format(name, #half, #full))
  check(#stack > 0, name .. " stack tier drew nothing")
end

for _, name in ipairs({ "crystal_ledge_w", "kanto_ledge_13" }) do
  local VoxAssets = newVoxAssets()
  local full = VoxAssets.quads(name, "full")
  local half = VoxAssets.quads(name, "half")
  local stack = VoxAssets.quads(name, "stack")
  check(full and half and stack, name .. " has no quads for every tier")
  check(#half <= 0.35 * #full,
        ("%s half tier is %d of %d full faces"):format(name, #half, #full))
  check(stack == half, name .. " is not a tree and must not sprite-stack")
end

local GeometryProfile =assert(loadfile(ROOT .. "/lib/GeometryProfile.lua"))()
local function snapshot(tier)
  return GeometryProfile.capture({
    ROUND_RING = 12, HULL_BILLBOARDS = true, BILLBOARD_CROSS = true, TREE_TIER = tier,
  })
end
local a, b = snapshot("full"), snapshot("stack")
check(a.TREE_TIER == "full" and b.TREE_TIER == "stack",
      "the geometry profile does not carry the tree tier into the cache key")

local structures = { invalidate = function() end }
check(GeometryProfile.apply(structures, b) and structures.TREE_TIER == "stack",
      "the worker does not take the tree tier from the profile")

local function readSource(rel)
  local f = assert(io.open(ROOT .. "/" .. rel, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end
local stream = readSource("lib/GeometryStream.lua")
check(stream:find('"ringVox"', 1, true), "the ring has no vox slot of its own")

local Quality = readSource("lib/QualityMode.lua")
check(Quality:find("ChunkMesher.setGeometry(p.border, p.trees)", 1, true),
      "quality modes do not pick a tree tier")

print("tree tier tests: ok")
