local root = arg[0]:match("^(.*)/tests/") or "."
local profile = dofile(root .. "/data/voxel_heights.lua")
local function noop() end
local calls, captures = {}, 0
local V = { generation = 2, data = function() return profile end }
local modules = {
  Voxel3D = {
    newMesh = function(vertices) return vertices end,
    pushQuad = noop,
    draw = function(mesh, _, mat)
      calls[#calls + 1] = { mesh, mat[4], mat[8], mat[12] }
    end,
  },
}
function V.require(name)
  if not modules[name] then modules[name] = assert(loadfile(root .. "/lib/" .. name .. ".lua"))(V) end
  return modules[name]
end

local Ball, Heal = V.require("FieldBall"), V.require("HealMachine")
local red = assert(loadfile(root .. "/lib/FieldBall.lua"))({ generation = 1, require = V.require })
local glint, shell = false, false
for _, p in ipairs(red.small()) do
  if p[2] > 4.5 and p[1] < 0 and p[5] == 13.5 / 24 then glint = true end
  if p[5] == 11.5 / 24 and p[6] > 1.2 then shell = true end
end
assert(glint and shell)
assert(Ball.matches({ image = "sprites/poke_ball.png" }))
assert(not Ball.matches({ image = "sprites/voltorb.png" }))
for _, spec in ipairs({ { red.field(), 5.75 }, { Ball.field(), 5.75 }, { red.small(), 2.45 }, { Ball.small(), 2.65 } }) do
  local mesh, r = spec[1], spec[2]
  local n = r > 3 and 5 or 3
  local lo, hi = {}, {}
  local highlight = 0
  for i, p in ipairs(mesh) do
    for axis = 1, 3 do
      local value = p[axis] - (axis == 2 and r or 0)
      local pixel = value * n / r
      assert(math.abs(pixel - math.floor(pixel + 0.5)) < 1e-6, "off voxel grid")
      lo[axis] = math.min(lo[axis] or r, value)
      hi[axis] = math.max(hi[axis] or -r, value)
    end
    local first = mesh[i - (i - 1) % 4]
    assert(first[5] == p[5] and first[6] == p[6], "gradient on voxel face")
    if r > 3 then
      assert(p[4] == 7.5/16 and (p[5] == 6.5/16 or p[5] == 10.5/16))
      if p[2] == 2*r and p[5] == 10.5/16 then
        assert(math.abs(p[1]) == r/n and math.abs(p[3]) == r/n)
        highlight = highlight + 1
      end
    end
  end
  if r > 3 then assert(highlight == 4) end
  for axis = 1, 3 do
    assert(math.abs(lo[axis] + r) < 1e-6 and math.abs(hi[axis] - r) < 1e-6)
  end
end

love = { graphics = setmetatable({
  newCanvas = function() return { setFilter = noop } end,
}, { __index = function() return noop end }) }

local function check(set, name, x, z, hall)
  local tiles
  for _, t in ipairs(profile.buildings[set]) do
    if t.id == "gen2_" .. name then tiles = t.tiles end
  end
  assert(tiles)
  local map = { id = name .. z, width = 9, height = 8, tileset = { id = set } }
  function map:tileAt(i, j)
    local row = tiles[j - z + 1]
    return row and row[i - x + 1]
  end
  local ha = { hof = hall, layout = { balls = { { 0, 0 } } }, px = 64, py = 64 }
  if not hall then ha.layout.machine = { { 2, 0 } } end
  local ctx = { state = { map = map, healAnim = ha, camera = { x = 0, y = 0 } },
    fx = { heal = function() captures = captures + 1 end } }
  for lit = 0, 6 do
    calls, ha.lit = {}, lit
    local draw = assert(Heal.prepare(ctx))
    draw()
    assert(#calls == lit + (hall and 0 or 1))
    for i = 1, lit do
      local c = calls[i + (hall and 0 or 1)]
      assert(c[1] == Ball.small())
      if hall then
        assert(c[2] > x * 8 + 17 and c[2] < x * 8 + 47 and c[3] == 11)
      else
        assert(c[2] == x * 8 + 12 + (i - 1) % 2 * 8 and c[3] == 10)
        assert(c[4] == z * 8 + 11.5 + math.floor((i - 1) / 2) * 6.5)
      end
    end
    local project = Heal.projectOther(function() return true end)
    assert(not project(hall and 4 or 6, 8) and project(17, 18))
  end
  ctx.state.healAnim = nil
  assert(not Heal.prepare(ctx))
end
check("TILESET_POKECENTER", "center_healer", 0, 0, false)
check("TILESET_POKECENTER", "center_healer", 0, 12, false)
check("TILESET_LAB", "lab_healer", 0, 2, false)
check("TILESET_ICE_PATH", "hall_healer", 6, 1, true)
assert(captures == 28)
print("PASS field balls and healing")
