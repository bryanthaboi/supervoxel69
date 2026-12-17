local V = ...
local Voxel3D = V.require("Voxel3D")
local props, meshes = {}, {}

props.bookHeight = {
  ECRUTEAK_ITEMFINDER_HOUSE = 6,
  EARLS_POKEMON_ACADEMY = 8,
  DAY_OF_WEEK_SIBLINGS_HOUSE = 10,
}

-- gfx/sprites.asm:91
local function book()
  local verts, indices = {}, {}
  for _, side in ipairs({ -1, 1 }) do
    for face, corners in ipairs(Voxel3D.FACE_CORNERS) do
      if face ~= (side == 1 and 2 or 1) then
        Voxel3D.pushQuad(indices, #verts / 4)
        for _, c in ipairs(corners) do
          local x = (side == 1 and c[1] or c[1] - 1) * 7
          local y = c[2] * (x == 0 and 1.25 or 2)
          local u, v = 8.5, c[2] == 1 and 12.1 or 13.9
          if face == 3 then
            u, v = 8.5 + x, 4.01 + 7.98 * c[3]
          end
          verts[#verts + 1] = { x, y, c[3] * 10 - 5, u / 16, v / 16, Voxel3D.FACE_SHADE[face] }
        end
      end
    end
  end
  return Voxel3D.newMesh(verts, indices)
end

local UP_Y, UP_Z = math.sin(math.rad(35)), -math.cos(math.rad(35))

-- gfx/sprites.asm:95-96
local function stone(rough)
  local verts, hull, indices = {}, {}, {}
  local rings = rough and { {0, 0}, {0, 5}, {3, 7}, {7, 6}, {10, 4}, {12, 0} }
      or { {0, 0}, {0, 5}, {2, 7}, {6, 8}, {10, 7.5}, {13, 6}, {15, 3.5}, {15, 0} }
  local steps = 12
  local points, high, low, tall = {}, -math.huge, math.huge, 0
  for i, ring in ipairs(rings) do
    points[i] = {}
    for j = 0, steps - 1 do
      local y, r = ring[1], ring[2]
      local a = j * math.pi * 2 / steps
      if rough and r > 0 then
        r = r + math.sin(5 * a + i)
        if y > 0 then y = y + math.cos(3 * a + i) end
      end
      local x, z = r * math.sin(a), r * math.cos(a)
      local p = y * UP_Y + z * UP_Z
      points[i][j] = { x, y, z, p }
      high, low, tall = math.max(high, p), math.min(low, p), math.max(tall, y)
    end
  end
  local mid, reach = (high + low) / 2, 0
  for _, ring in ipairs(points) do
    for _, q in pairs(ring) do
      reach = math.max(reach, math.sqrt(q[1] * q[1] + (q[4] - mid) ^ 2))
    end
  end
  local scale = (rough and 6.75 or 7.5) / reach
  local cy, grow = tall / 2, 1 + 0.7 / reach
  local function vertex(i, j)
    local x, y, z, p = unpack(points[i][j % steps])
    verts[#verts + 1] = { x, y, z, (8 + x * scale) / 16, (8 - (p - mid) * scale) / 16,
      0.68 + y * 0.025 - x * 0.018 + z * 0.01 }
    hull[#hull + 1] = { x * grow, math.max(0, cy + (y - cy) * grow), z * grow,
      7.5 / 16, 14.5 / 16, 1 }
  end
  for i = 1, #rings - 1 do
    for j = 0, steps - 1 do
      Voxel3D.pushQuad(indices, #verts / 4)
      vertex(i, j)
      vertex(i, j + 1)
      vertex(i + 1, j + 1)
      vertex(i + 1, j)
    end
  end
  local mesh = Voxel3D.newMesh(verts, indices)
  if mesh then V.require("FieldBall").setOutline(mesh, Voxel3D.newMesh(hull, indices)) end
  return mesh
end

-- gfx/sprites.asm:100-101
local function trophy(gold)
  local verts, indices = {}, {}
  local radius = gold and 4 or 3
  local function block(x, y, z, w, h, d, plaque)
    for face, corners in ipairs(Voxel3D.FACE_CORNERS) do
      Voxel3D.pushQuad(indices, #verts / 4)
      for _, c in ipairs(corners) do
        local u, v = 8.5, 9.5
        if plaque and face == 5 then
          u, v = 5.01 + 5.98 * c[1], 13.99 - 3.98 * c[2]
        end
        verts[#verts + 1] = { x + c[1] * w, y + c[2] * h, z + c[3] * d,
          u / 16, v / 16, Voxel3D.FACE_SHADE[face] }
      end
    end
  end
  block(-4, 0, -3, 8, 4, 6, true)
  block(-1, 4, -1, 2, 3, 2)
  for _, side in ipairs({ -1, 1 }) do
    local edge = side * (radius + 2.5)
    local start = side == 1 and radius - 1 or -radius - 3
    block(start, 8, -0.5, 4, 1, 1)
    block(edge - 0.5, 9, -0.5, 1, 2, 1)
    block(start, 11, -0.5, 4, 1, 1)
  end
  local rings = { { 0, 7 }, { 1.5, 7 }, { radius, 9 }, { radius, 12 },
    { radius, 13 }, { radius - 1, 13 }, { radius - 1, 10 }, { 0, 9 } }
  local function vertex(i, j)
    local r, y = rings[i][1], rings[i][2]
    local a = j * math.pi / 6
    local x, z = math.sin(a) * r, math.cos(a) * r
    local u, v = 8.5, 9.5
    if i == 3 or i == 4 then
      u, v = 8 + x * 0.72, i == 3 and 5.9 or 4.1
    elseif i == 6 then
      v = 2.5
    end
    verts[#verts + 1] = { x, y, z, u / 16, v / 16, 0.9 - x * 0.05 + z * 0.02 }
  end
  for i = 1, #rings - 1 do
    for j = 0, 11 do
      Voxel3D.pushQuad(indices, #verts / 4)
      vertex(i, j)
      vertex(i, j + 1)
      vertex(i + 1, j + 1)
      vertex(i + 1, j)
    end
  end
  return Voxel3D.newMesh(verts, indices)
end

local function fruitTree()
  local verts, indices = {}, {}
  local function band(top, bottom, y0, y1, z0, z1)
    Voxel3D.pushQuad(indices, #verts / 4)
    verts[#verts + 1] = { -8, y0, z0, 0, top / 16, 1 }
    verts[#verts + 1] = { 8, y0, z0, 1, top / 16, 1 }
    verts[#verts + 1] = { 8, y1, z1, 1, bottom / 16, 1 }
    verts[#verts + 1] = { -8, y1, z1, 0, bottom / 16, 1 }
  end
  band(12, 16, 6, 0, 2, 4)
  band(7, 12, 11, 6, 3, 2)
  band(0, 7, 16, 11, -3, 3)
  return Voxel3D.newMesh(verts, indices)
end

function props.mesh(id)
  if id == "SPRITE_FRUIT_TREE" then
    if not meshes[id] then meshes[id] = fruitTree() end
    return meshes[id]
  end
  if id == "SPRITE_GOLD_TROPHY" or id == "SPRITE_SILVER_TROPHY" then
    if not meshes[id] then meshes[id] = trophy(id == "SPRITE_GOLD_TROPHY") end
    return meshes[id]
  end
  if id == "SPRITE_POKEDEX" or id == "SPRITE_ROCK" or id == "SPRITE_BOULDER" then
    if not meshes[id] then
      if id == "SPRITE_POKEDEX" then meshes[id] = book()
      else meshes[id] = stone(id == "SPRITE_ROCK") end
    end
    return meshes[id]
  end
end

return props
