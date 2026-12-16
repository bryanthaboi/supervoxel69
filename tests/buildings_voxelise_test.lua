local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local stubs = {
  VoxAssets = { preloadProfile = function() end, quads = function() return nil end },
  TileShape = { key = function() return nil end },
  BuildBudget = { tick = function() end },
  GridKey = { of = function(x, y) return x * 65536 + y end },
}
local V = {
  require = function(name) return stubs[name] end,
  data = function() return {} end,
}
local chunk = assert(loadfile(ROOT .. "/lib/Buildings.lua"))
local Buildings = chunk(V)

check(type(Buildings._model) == "function" and type(Buildings._voxelise) == "function",
      "Buildings exposes _model and _voxelise")
if failed > 0 then os.exit(1) end

local function reference(m)
  local W = m.W
  local zmin, zmax, ytop = m.zmin, m.zmax, m.ytop
  local zn = zmax - zmin + 1
  local DZ = W + 2
  local DY = DZ * (zn + 2)
  local total = (ytop + 3) * DY
  local cell = {}
  for i = 1, total do cell[i] = false end
  local at = m.at
  local voxels = 0
  local tz, ty, tx = {}, {}, {}
  local ZS, XS = zn + 1, W + 1
  for y = 0, ytop do
    for z = zmin, zmax do
      local base = (y + 1) * DY + (z - zmin + 1) * DZ + 2
      local zk = y * ZS + (z - zmin) + 1
      local yk = y * zn + (z - zmin) + 1
      local xk = y * XS + 1
      local left = false
      local rowZ, rowY = false, false
      for x = 0, W - 1 do
        local v = at(x, y, z)
        local c = base + x
        local solid = false
        if v then
          cell[c] = v
          voxels = voxels + 1
          solid = true
        end
        if solid ~= left then tx[xk + x] = true end
        left = solid
        if not rowZ and solid ~= (cell[c - DZ] ~= false) then rowZ = true end
        if not rowY and solid ~= (cell[c - DY] ~= false) then rowY = true end
      end
      if left then tx[xk + W] = true end
      if rowZ then tz[zk] = true end
      if rowY then ty[yk] = true end
    end
  end
  for y = 0, ytop do
    local last = (y + 1) * DY + (zmax - zmin + 1) * DZ + 2
    for x = 0, W - 1 do
      if cell[last + x] then
        tz[y * ZS + zn + 1] = true
        break
      end
    end
  end
  for z = zmin, zmax do
    local top = (ytop + 1) * DY + (z - zmin + 1) * DZ + 2
    for x = 0, W - 1 do
      if cell[top + x] then
        ty[(ytop + 1) * zn + (z - zmin) + 1] = true
        break
      end
    end
  end
  return cell, tx, ty, tz, voxels, total
end

local function sameSet(a, b)
  for k, v in pairs(a) do if b[k] ~= v then return false end end
  for k, v in pairs(b) do if a[k] ~= v then return false end end
  return true
end

local seed = 12345
local function rand(n)
  seed = (seed * 1103515245 + 12345) % 2147483648
  return seed % n
end

local function shell(o)
  local W, H, roofRows = o.W, o.H, o.roofRows
  local inside, col = {}, {}
  for x = 0, W - 1 do
    local top = o.top(x)
    for y = 0, H - 1 do
      local i = y * W + x
      if y >= top and y < (o.ground or H) then
        inside[i] = true
        if x == 0 or x == W - 1 or y == top or y == roofRows then
          col[i] = 3
        elseif o.windows and y > roofRows + 2 and x % 12 > 3 and x % 12 < 8 and y % 10 > 2 then
          col[i] = 1
        elseif o.windows and (x % 12 == 3 or x % 12 == 8) then
          col[i] = 3
        else
          col[i] = o.noise and rand(4) or 2
        end
      end
    end
  end
  local sp = { W = W, H = H, inside = inside, col = col }
  local t = { slab = o.slab, roofRows = roofRows, roofBack = o.back or 2, roofFront = o.front or 2,
              roofCycle = o.cycle or { 2, 5 }, frontEave = o.eave, ledge = o.ledge,
              depthPx = o.D, tiles = { { 0 } } }
  return sp, t
end

local cases = {
  { name = "flat roof", W = 48, H = 40, roofRows = 12, slab = 4, D = 24, eave = 0,
    top = function() return 2 end },
  { name = "stepped roof", W = 64, H = 48, roofRows = 16, slab = 4, D = 32, eave = 4,
    top = function(x) return math.floor(x / 8) % 4 * 3 end, windows = true },
  { name = "noisy stepped roof", W = 40, H = 40, roofRows = 14, slab = 3, D = 16, eave = 4,
    top = function(x) return rand(14) end, noise = true },
  { name = "side towers above roof", W = 56, H = 44, roofRows = 12, slab = 4, D = 24, eave = 0,
    top = function(x) return (x < 4 or x >= 52) and 20 or 1 end, windows = true },
  { name = "ledge", W = 48, H = 40, roofRows = 10, slab = 4, D = 24, eave = 4, ledge = { 20, 26 },
    top = function(x) return x % 5 end, windows = true },
  { name = "slab 0", W = 40, H = 36, roofRows = 10, slab = 0, D = 24, eave = 0,
    top = function(x) return x % 7 end, windows = true },
  { name = "slab 1", W = 40, H = 36, roofRows = 10, slab = 1, D = 24, eave = 4,
    top = function(x) return x % 3 end },
  { name = "no roof columns", W = 32, H = 32, roofRows = 8, slab = 4, D = 16, eave = 0,
    top = function() return 8 end, windows = true },
  { name = "recessed facade", W = 64, H = 56, roofRows = 16, slab = 4, D = 40, eave = 4,
    top = function(x) return 2 + x % 2 end, windows = true },
  { name = "depth 3", W = 24, H = 24, roofRows = 6, slab = 4, D = 3, eave = 0,
    top = function() return 1 end },
  { name = "depth 2", W = 24, H = 24, roofRows = 6, slab = 4, D = 2, eave = 4,
    top = function() return 1 end },
  { name = "depth 1", W = 24, H = 24, roofRows = 6, slab = 3, D = 1, eave = 0,
    top = function() return 1 end },
  { name = "short cycle", W = 32, H = 40, roofRows = 18, slab = 4, D = 48, eave = 4, back = 3, front = 5,
    cycle = { 3, 4 }, top = function(x) return x % 9 end, windows = true },
}

local function count(m)
  local n, at = 0, m.at
  m.at = function(x, y, z)
    n = n + 1
    return at(x, y, z)
  end
  return function() return n end
end

for _, c in ipairs(cases) do
  local sp, t = shell(c)
  local m = Buildings._model(sp, t)
  local calls = count(m)
  local cell, tx, ty, tz, voxels = Buildings._voxelise(m)
  local got = calls()
  local rcell, rtx, rty, rtz, rvox, total = reference(m)
  local same = voxels == rvox
  for i = 1, total do
    if cell[i] ~= rcell[i] then same = false break end
  end
  check(same and sameSet(tx, rtx) and sameSet(ty, rty) and sameSet(tz, rtz),
        ("%s: voxels %d, cells and faces equal the plain loop (at calls %d of %d)"):format(
          c.name, rvox, got, calls() - got))
end

do
  local W, D, ytop = 20, 10, 6
  local m = { W = W, ytop = ytop, zmin = 0, zmax = D - 1,
              at = function(x, y, z) if (x + y * 3 + z * 7) % 5 < 2 then return x + y + z + 1 end end }
  local cell, tx, ty, tz, voxels = Buildings._voxelise(m)
  local rcell, rtx, rty, rtz, rvox, total = reference(m)
  local same = voxels == rvox
  for i = 1, total do
    if cell[i] ~= rcell[i] then same = false break end
  end
  check(same and sameSet(tx, rtx) and sameSet(ty, rty) and sameSet(tz, rtz),
        "a model without a reuse hint keeps the plain loop")
end

do
  local sp, t = shell({ W = 128, H = 136, roofRows = 24, slab = 4, D = 56, eave = 0,
                        top = function(x) return (x < 4 or x >= 124) and 32 or 2 end, windows = true })
  local m = Buildings._model(sp, t)
  local calls = count(m)
  local cell, tx, ty, tz, voxels = Buildings._voxelise(m)
  local got = calls()
  local cells = m.W * (m.ytop + 1) * (m.zmax - m.zmin + 1)
  check(got < 200000, ("128x112x56 shell: %d at calls for %d cells"):format(got, cells))
  local rcell, rtx, rty, rtz, rvox, total = reference(m)
  local same = voxels == rvox
  for i = 1, total do
    if cell[i] ~= rcell[i] then same = false break end
  end
  check(same and sameSet(tx, rtx) and sameSet(ty, rty) and sameSet(tz, rtz),
        "128x112x56 shell equals the plain loop")
end

if failed > 0 then
  print(("%d failed"):format(failed))
  os.exit(1)
end
print("all passed")
