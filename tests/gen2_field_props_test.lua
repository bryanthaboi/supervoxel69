local root = arg[0]:match("^(.*)/tests/") or "."
local v = assert(loadfile(root .. "/lib/Voxel3D.lua"))({ require = function(name)
  if name == "Mat4" then return dofile(root .. "/lib/Mat4.lua") end
  return {}
end })
v.newMesh = function(vertices, indices)
  assert(#indices == #vertices / 4 * 6)
  return vertices
end
local V = {}
local ball = assert(loadfile(root .. "/lib/FieldBall.lua"))({ require = function() return v end })
V.require = function(name) return name == "FieldBall" and ball or v end
local props = assert(loadfile(root .. "/lib/FieldProps.lua"))(V)
assert(not props.mesh("SPRITE_ROCKER") and not props.mesh(nil))
assert(props.bookHeight.ECRUTEAK_ITEMFINDER_HOUSE == 6)
assert(props.bookHeight.EARLS_POKEMON_ACADEMY == 8)
assert(props.bookHeight.DAY_OF_WEEK_SIBLINGS_HOUSE == 10)
for id, height in pairs({ SPRITE_POKEDEX = 2, SPRITE_ROCK = 12, SPRITE_BOULDER = 15 }) do
  local verts = props.mesh(id)
  assert(verts and props.mesh(id) == verts)
  local y0, y1, front, back, left, right = 16, 0, 0, 0, 0, 0
  for _, p in ipairs(verts) do
    assert(math.abs(p[1]) <= 8 and math.abs(p[3]) <= 8)
    assert(p[4] > 0 and p[4] < 1 and p[5] > 0 and p[5] < 1)
    if id ~= "SPRITE_POKEDEX" then assert((p[4] * 16 - 8) ^ 2 + (p[5] * 16 - 8) ^ 2 <= 7.5 ^ 2 + 1e-9) end
    y0, y1 = math.min(y0, p[2]), math.max(y1, p[2])
    front, back = math.max(front, p[3]), math.min(back, p[3])
    left, right = math.min(left, p[1]), math.max(right, p[1])
    if id == "SPRITE_POKEDEX" and p[5] < 12 / 16 then
      assert(p[2] >= 1 and (p[4] - 0.5) * p[1] >= 0)
    end
  end
  assert(y0 == 0 and y1 == height)
  assert(front - back >= 10 and right - left >= 12)
  print("PASS", id, #verts / 4)
end
for id, span in pairs({ SPRITE_GOLD_TROPHY = 7, SPRITE_SILVER_TROPHY = 6 }) do
  local verts = props.mesh(id)
  assert(verts and props.mesh(id) == verts, id)
  local foot, rim, handles, inside = false, false, {}, false
  for _, p in ipairs(verts) do
    local x, y, z = p[1], p[2], p[3]
    assert(math.abs(x) <= span and y >= 0 and y <= 13 and math.abs(z) <= 4)
    assert(p[4] > 0 and p[4] < 1 and p[5] > 0 and p[5] < 1)
    if y == 0 and math.abs(z) >= 3 then foot = true end
    if p[5] >= 10 / 16 then
      assert(z == 3 and p[4] > 5 / 16 and p[4] < 11 / 16, "opaque plaque corners")
    end
    if y == 13 and math.abs(z) >= 3 then rim = true end
    if math.abs(x) == span and y > 8 then handles[x] = true end
    if y > 8 and y < 12 and x == 0 and z == 0 then inside = true end
  end
  assert(foot and rim and inside and handles[-span] and handles[span])
  print("PASS", id, #verts / 4)
end
