local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local function check(condition, message)
  if not condition then error(message, 0) end
end

local MagicaVoxel = assert(loadfile(ROOT .. "/lib/MagicaVoxel.lua"))()

local palette = {}
for i = 1, 256 do palette[i] = { 1, 0, 0, 1 } end
local voxBuffer = MagicaVoxel.encode({
  sx = 1, sy = 1, sz = 1,
  voxels = { { x = 0, y = 0, z = 0, c = 1 } },
  palette = palette,
})

local function profile(nightCanopy)
  return {
    vox = { some_building = "model_a" },
    tilesets = {
      forest = { canopy_vox = { day = "tree_day", night = nightCanopy } },
    },
  }
end

local period = "day"
local reads
local function newVoxAssets(prof)
  reads = 0
  return assert(loadfile(ROOT .. "/lib/VoxAssets.lua"))({
    require = function(name)
      if name == "MagicaVoxel" then return MagicaVoxel end
      if name == "Voxel3D" then return { FACE_SHADE = {} } end
      if name == "DayNight" then
        return { voxelPeriod = function() return period end }
      end
      error("unexpected VoxAssets dependency: " .. tostring(name))
    end,
    data = function(name)
      check(name == "voxel_heights", "profile is read from voxel_heights")
      return prof
    end,
    read = function()
      reads = reads + 1
      return voxBuffer
    end,
  })
end

do
  local VoxAssets = newVoxAssets(profile("tree_day"))
  check(reads == 0, "a fresh module has read no assets")
  VoxAssets.texture()
  check(reads > 0,
        "texture() loads the profile's assets when nothing has meshed; "
        .. "an empty atlas leaves every authored model untextured (white)")
  check(VoxAssets.paletteRows() >= 1,
        "texture() assigns palette rows without a map ever being meshed")
end

do
  local same = newVoxAssets(profile("tree_day"))
  period = "day"
  local day = same.revision()
  period = "night"
  local night = same.revision()
  check(day == night,
        "day and night that resolve to the same canopy art share a revision")

  local differs = newVoxAssets(profile("tree_night"))
  period = "day"
  local dayArt = differs.revision()
  period = "night"
  local nightArt = differs.revision()
  check(dayArt ~= nightArt,
        "a profile with distinct night canopy art still moves the revision")
end

do
  local shipped = assert(loadfile(ROOT .. "/data/voxel_heights.lua"))()

  local function iterOrder(t)
    local out = {}
    for key in pairs(t) do out[#out + 1] = key end
    return out
  end

  local function rebuild(vox, order, pad)
    local out = {}
    for i = 1, pad or 0 do out["pad" .. i] = true end
    for _, key in ipairs(order) do out[key] = vox[key] end
    for i = 1, pad or 0 do out["pad" .. i] = nil end
    return { vox = out, sprites = shipped.sprites, tilesets = shipped.tilesets,
             buildings = shipped.buildings }
  end

  local walked = iterOrder(shipped.vox)
  local candidates = {}
  local reversed = {}
  for i = #walked, 1, -1 do reversed[#reversed + 1] = walked[i] end
  candidates[#candidates + 1] = reversed
  for shift = 1, #walked - 1 do
    local rotated = {}
    for i = 1, #walked do
      rotated[i] = walked[(i + shift - 1) % #walked + 1]
    end
    candidates[#candidates + 1] = rotated
  end

  local divergent, divergentPad = nil, 0
  local baseline = table.concat(walked, ",")
  for pad = 0, 256 do
    for _, order in ipairs(candidates) do
      if table.concat(iterOrder(rebuild(shipped.vox, order, pad).vox), ",")
         ~= baseline then
        divergent, divergentPad = order, pad
        break
      end
    end
    if divergent then break end
  end
  check(divergent ~= nil,
        "no insertion order iterates differently from the shipped profile; "
        .. "this case cannot test what it exists to test")

  local realAssets = {
    read = function(rel)
      local file = io.open(ROOT .. "/" .. rel, "rb")
      if not file then return nil end
      local buf = file:read("*a")
      file:close()
      return buf
    end,
  }

  local function rowsFor(prof)
    local VoxAssets = assert(loadfile(ROOT .. "/lib/VoxAssets.lua"))({
      require = function(name)
        if name == "MagicaVoxel" then return MagicaVoxel end
        if name == "Voxel3D" then return { FACE_SHADE = {} } end
        if name == "DayNight" then
          return { voxelPeriod = function() return "day" end }
        end
        error("unexpected VoxAssets dependency: " .. tostring(name))
      end,
      data = function() return prof end,
      read = realAssets.read,
    })
    VoxAssets.preloadProfile()
    local out = {}
    for _, key in ipairs(walked) do
      local model = VoxAssets.load(shipped.vox[key])
      if model then out[shipped.vox[key]] = model.row end
    end
    return out
  end

  local a = rowsFor(shipped)
  local b = rowsFor(rebuild(shipped.vox, divergent, divergentPad))
  local compared = 0
  for name, row in pairs(a) do
    compared = compared + 1
    check(b[name] == row,
          name .. " must land on the same palette row whichever order the "
          .. "profile table was built in: " .. tostring(row) .. " vs "
          .. tostring(b[name]))
  end
  check(compared > 0, "the shipped profile must name at least one asset")
end

do
  local prof = {
    vox = { poles_wood_vertical = "poles_wood_vertical",
            poles_wood_horizontal = "poles_wood_horizontal",
            kanto_tree_small = "kanto_tree_small" },
    sprites = { fruit_tree = "crystal_berry_tree" },
  }

  local swept = newVoxAssets(prof)
  swept.preloadProfile()
  local expected = {}
  for _, name in ipairs({ "poles_wood_vertical", "poles_wood_horizontal",
                          "kanto_tree_small", "crystal_berry_tree" }) do
    expected[name] = assert(swept.load(name)).row
  end

  local drawn = newVoxAssets(prof)
  local first = assert(drawn.load("crystal_berry_tree")).row
  check(first == expected.crystal_berry_tree,
        "a sprite drawn before anything meshes must not claim another "
        .. "model's row (got " .. tostring(first) .. ", cached meshes address "
        .. tostring(expected.crystal_berry_tree) .. ")")
  for name, row in pairs(expected) do
    local got = assert(drawn.load(name)).row
    check(got == row,
          name .. " must land on row " .. tostring(row)
          .. " on the cache-hit path too, got " .. tostring(got))
  end
end

do
  local prof = {
    vox = { poles_wood_vertical = "poles_wood_vertical",
            kanto_tree_small = "kanto_tree_small" },
    sprites = { fruit_tree = "crystal_berry_tree" },
  }
  local function placed(firstName)
    local VoxAssets = assert(loadfile(ROOT .. "/lib/VoxAssets.lua"))({
      require = function(name)
        if name == "MagicaVoxel" then return MagicaVoxel end
        if name == "Voxel3D" then return { FACE_SHADE = {} } end
        if name == "DayNight" then
          return { voxelPeriod = function() return "day" end }
        end
        error("unexpected VoxAssets dependency: " .. tostring(name))
      end,
      data = function() return prof end,
      read = function(rel)
        local file = io.open(ROOT .. "/" .. rel, "rb")
        if not file then return nil end
        local buf = file:read("*a")
        file:close()
        return buf
      end,
    })
    VoxAssets.load(firstName)
    local out = {}
    for _, name in ipairs({ "poles_wood_vertical", "kanto_tree_small",
                            "crystal_berry_tree" }) do
      local slab = assert(VoxAssets.load(name)).slices[3][0]
      out[name] = slab and (slab.ox .. ":" .. slab.oy) or "none"
    end
    local w, h = VoxAssets.atlasSize()
    out.size = w .. "x" .. h
    return out
  end
  local a, b = placed("kanto_tree_small"), placed("crystal_berry_tree")
  for name, at in pairs(a) do
    check(b[name] == at,
          name .. " must sit at the same atlas spot whichever model loads "
          .. "first: " .. at .. " vs " .. tostring(b[name]))
  end
end

period = "day"
print("vox atlas tests: PASS")
