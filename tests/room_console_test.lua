local root = arg[0]:match("^(.*)/tests/") or "."
local v = assert(loadfile(root .. "/lib/Voxel3D.lua"))({ require = function(name)
  if name == "Mat4" then return dofile(root .. "/lib/Mat4.lua") end
  return {}
end })
v.newMesh = function(vertices, indices)
  assert(#indices == #vertices / 4 * 6)
  return vertices
end
local mesh = assert(loadfile(root .. "/lib/RoomConsole.lua"))({ require = function() return v end })
assert(not mesh("SPRITE_POKE_BALL") and not mesh(nil))
for name, height in pairs({ SPRITE_FAMICOM = 6, SPRITE_SNES = 6, SPRITE_N64 = 6, SPRITE_VIRTUAL_BOY = 12 }) do
  local verts = mesh(name)
  assert(verts == mesh(name))
  local low, high = math.huge, 0
  for _, p in ipairs(verts) do
    assert(math.abs(p[1]) <= 8 and math.abs(p[3]) <= 8)
    assert(p[4] > 0 and p[4] < 1 and p[5] > 0 and p[5] < 1)
    low, high = math.min(low, p[2]), math.max(high, p[2])
  end
  assert(low == 0 and high == height)
  assert(verts[11][5] < verts[17][5])
end
print("PASS room consoles")
