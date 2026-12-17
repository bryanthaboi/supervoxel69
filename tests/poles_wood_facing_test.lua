local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local MagicaVoxel = assert(loadfile(ROOT .. "/lib/MagicaVoxel.lua"))()
local failed = 0
local function check(c, m)
  print((c and "[ok] " or "[FAIL] ") .. m)
  if not c then failed = failed + 1 end
end
local function lum(p) return p[1] * 0.299 + p[2] * 0.587 + p[3] * 0.114 end

-- gfx/tilesets.asm:3
for _, name in ipairs({ "poles_wood_horizontal", "poles_wood_vertical" }) do
  local f = assert(io.open(ROOT .. "/assets/vox/" .. name .. ".vox", "rb"))
  local m = assert(MagicaVoxel.parse(f:read("*a")))
  f:close()
  local at, used = {}, {}
  for _, v in ipairs(m.voxels) do
    at[(v.z * m.sy + v.y) * m.sx + v.x] = v.c
    used[v.c] = true
  end
  local dark, bright = math.huge, -math.huge
  for c in pairs(used) do
    dark = math.min(dark, lum(m.palette[c]))
    bright = math.max(bright, lum(m.palette[c]))
  end
  local function south(x, z)
    for y = m.sy - 1, 0, -1 do
      local c = at[(z * m.sy + y) * m.sx + x]
      if c then return c end
    end
  end
  local z, x, runs = 6, 0, 0
  while x < m.sx do
    if south(x, z) then
      local a = x
      while x + 1 < m.sx and south(x + 1, z) do x = x + 1 end
      local b = x
      runs = runs + 1
      check(lum(m.palette[south(a, z)]) == dark and lum(m.palette[south(b, z)]) == dark,
            name .. " pole " .. runs .. " shows its outline columns to the camera")
      check(lum(m.palette[south(a + 1, z)]) > lum(m.palette[south(b - 1, z)]),
            name .. " pole " .. runs .. " is lit on the left like tile 85")
    end
    x = x + 1
  end
  local lit = false
  for zz = 0, m.sz - 1 do
    for xx = 0, m.sx - 1 do
      local c = south(xx, zz)
      if c and lum(m.palette[c]) == bright then lit = true end
    end
  end
  check(runs > 0, name .. " has poles")
  check(lit, name .. " shows the tile 85 highlight on the south face")
end
os.exit(failed == 0 and 0 or 1)
