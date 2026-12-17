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

local failed = 0
local function check(ok, msg)
  print((ok and "[ok] " or "[FAIL] ") .. msg)
  if not ok then failed = failed + 1 end
end

local upY, upZ = math.sin(math.rad(35)), -math.cos(math.rad(35))
for _, id in ipairs({ "SPRITE_BOULDER", "SPRITE_ROCK" }) do
  local verts = props.mesh(id)
  local far, k = 0, nil
  for _, p in ipairs(verts) do
    if math.abs(p[1]) > far then far, k = math.abs(p[1]), (p[4] * 16 - 8) / p[1] end
  end
  local c = verts[1][5] * 16 + (verts[1][2] * upY + verts[1][3] * upZ) * k
  local planarU, planarV, inside, top = true, true, true, {}
  local tall = 0
  for _, p in ipairs(verts) do tall = math.max(tall, p[2]) end
  for _, p in ipairs(verts) do
    local u, w = p[4] * 16, p[5] * 16
    if math.abs(u - 8 - p[1] * k) > 1e-6 then planarU = false end
    if math.abs(w - (c - (p[2] * upY + p[3] * upZ) * k)) > 1e-6 then planarV = false end
    if (u - 8) ^ 2 + (w - 8) ^ 2 > 7.5 ^ 2 + 1e-9 then inside = false end
    if math.abs(p[2] - tall) < 1e-9 then top[string.format("%.4f", w)] = true end
  end
  local rows = 0
  for _ in pairs(top) do rows = rows + 1 end
  check(k and k > 0 and planarU, id .. " u follows screen x across the whole stone")
  check(planarV, id .. " v follows screen height at the 35 degree camera with the same scale")
  if id == "SPRITE_BOULDER" then check(rows > 1, id .. " flat top is not one sprite row smeared") end
  check(inside, id .. " samples stay inside the opaque sprite disc")
  local hull = ball.outline(verts)
  check(hull ~= nil and #hull == #verts, id .. " has an outline hull")
  if hull then
    local cy, outside, grew, texel = tall / 2, true, false, true
    for i, p in ipairs(verts) do
      local h = hull[i]
      local a = p[1] ^ 2 + (p[2] - cy) ^ 2 + p[3] ^ 2
      local b = h[1] ^ 2 + (h[2] - cy) ^ 2 + h[3] ^ 2
      if b < a - 1e-9 and h[2] > 0 then outside = false end
      if b > a + 0.25 then grew = true end
      if h[4] ~= hull[1][4] or h[5] ~= hull[1][5] then texel = false end
    end
    check(outside and grew, id .. " hull sits outside the stone")
    check(texel, id .. " hull samples one outline texel")
  end
end
os.exit(failed == 0 and 0 or 1)
