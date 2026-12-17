local V = ...
local Voxel3D = V.require("Voxel3D")
local Ball = {}
local field, small
local outlines = setmetatable({}, { __mode = "k" })

function Ball.outline(mesh)
  return outlines[mesh]
end

function Ball.setOutline(mesh, hull)
  outlines[mesh] = hull
end

-- gfx/sprites.asm:90
function Ball.matches(def)
  return type(def.image) == "string" and def.image:match("/poke_ball%.png$") ~= nil
end

local function sphere(radius, steps, u, top, bottom, edge)
  local verts, indices = {}, {}
  local hull, faces = {}, {}
  local mini = radius < 3
  local outer = radius + (mini and 0.45 or 0.85)
  local ink = mini and 0.2 or 1
  local rings = { -1, -0.92, -0.8, -0.45, -0.24, -0.1, 0.1, 0.24, 0.45, 0.8, 0.92, 1 }
  local function point(x, y, z, v, rim)
    local h, d = 0.8 * y + 0.6 * z, 0.8 * z - 0.6 * y
    if rim then
      hull[rim] = { outer * x, math.max(0.1, radius + outer * h), outer * d, u, edge, ink }
    end
    local shade = 0.81 + 0.21 * h - 0.13 * x + 0.08 * d
    verts[#verts + 1] = { radius * x, radius * (h + 1), radius * d, u, v, shade }
  end
  local function vertex(a, y, v, rim)
    local r = math.sqrt(1 - y * y)
    point(r * math.sin(a), y, r * math.cos(a), v, rim)
  end
  for i = 1, #rings - 1 do
    local lo, hi = rings[i], rings[i + 1]
    local y = (lo + hi) / 2
    for j = 0, steps - 1 do
      local a = j * 2 * math.pi / steps
      local b = (j + 1) * 2 * math.pi / steps
      local v = y > 0 and top or bottom
      if y == 0 then v = edge end
      local left = (i - 1) * steps + j + 1
      local right = (i - 1) * steps + (j + 1) % steps + 1
      Voxel3D.pushQuad(indices, #verts / 4)
      vertex(a, lo, v, i == 1 and left)
      vertex(b, lo, v)
      vertex(b, hi, v)
      vertex(a, hi, v, left + steps)
      local n = #faces
      faces[n+1], faces[n+2], faces[n+3] = left, right, right + steps
      faces[n+4], faces[n+5], faces[n+6] = left, right + steps, left + steps
    end
  end
  local function ring(r0, r1, z0, z1, v)
    for i = 0, 11 do
      local a, b = i * math.pi / 6, (i + 1) * math.pi / 6
      Voxel3D.pushQuad(indices, #verts / 4)
      point(r0 * math.cos(a), r0 * math.sin(a), z0, v)
      point(r0 * math.cos(b), r0 * math.sin(b), z0, v)
      point(r1 * math.cos(b), r1 * math.sin(b), z1, v)
      point(r1 * math.cos(a), r1 * math.sin(a), z1, v)
    end
  end
  ring(0.32, 0.32, 0.89, 1, edge)
  ring(0.32, 0.2, 1, 1.02, edge)
  ring(0.2, 0, 1.02, 1.05, bottom)
  local mesh = Voxel3D.newMesh(verts, indices)
  if not mesh then return end
  outlines[mesh] = Voxel3D.newMesh(hull, faces)
  return mesh
end

-- pokered gfx/sprites.asm:21, pokecrystal gfx/sprites.asm:90
local function voxelBall(radius, u, top, bottom, edge)
  local mini = radius < 3
  local n = mini and 3 or 5
  local unit = radius / n
  local outer = (radius + (mini and 0.45 or 0.85)) / n
  local ink = mini and 0.2 or 1
  local verts, hull, indices = {}, {}, {}
  local p, heights, faces = {}, {}, {}
  local light = { -0.13, 0.21, 0.08 }
  local angle = math.rad(35)
  local upY, upZ = math.sin(angle), -math.cos(angle)
  for axis = 1, 3 do
    local a, b = axis % 3 + 1, (axis + 1) % 3 + 1
    for sign = -1, 1, 2 do
      local shade = 0.81 + sign * light[axis]
      if mini and V.generation == 1 then shade = shade * 1.32 end
      local function sample(i, j)
        local d = n*n - (i+0.5)^2 - (j+0.5)^2
        if d < 0.25 then return end
        local depth = math.floor(math.sqrt(d) + 0.5)
        if axis == 3 and sign == 1 then
          heights[i] = math.max(heights[i] or 0, depth * -upZ - j * upY)
        end
        p[axis], p[a], p[b] = sign * (depth - 0.5), i + 0.5, j + 0.5
        local glint = p[2] == n - 0.5 and math.abs(p[1]) < 1 and math.abs(p[3]) < 1
        local pale = glint or p[2] < p[3]
        return sign * depth, pale and bottom or top
      end
      local function corner(i, j, depth, v)
        p[axis], p[a], p[b] = depth, i, j
        verts[#verts + 1] = { p[1] * unit, radius + p[2] * unit, p[3] * unit, u, v, shade }
      end
      local rects, previous = {}, {}
      for j = -n, n - 1 do
        local row = {}
        local i = -n
        while i < n do
          local depth, v = sample(i, j)
          local last = i + 1
          while last < n do
            local d, color = sample(last, j)
            if d ~= depth or color ~= v then break end
            last = last + 1
          end
          if depth then
            local rect = previous[i]
            if not rect or rect.right ~= last or rect.depth ~= depth or rect.v ~= v then
              rect = { left = i, right = last, first = j, depth = depth, v = v }
              rects[#rects + 1] = rect
            end
            rect.last, row[i] = j + 1, rect
          end
          i = last
        end
        previous = row
      end
      for _, rect in ipairs(rects) do
        local l, r = rect.left, rect.right
        if sign < 0 then l, r = r, l end
        Voxel3D.pushQuad(indices, #verts / 4)
        corner(l, rect.first, rect.depth, rect.v)
        corner(r, rect.first, rect.depth, rect.v)
        corner(r, rect.last, rect.depth, rect.v)
        corner(l, rect.last, rect.depth, rect.v)
      end
    end
  end
  local function rim(x, h)
    hull[#hull + 1] = { x * outer, radius + h * upY, h * upZ, u, edge, ink }
  end
  for x = -n, n - 1 do
    local h = heights[x] * outer
    Voxel3D.pushQuad(faces, #hull / 4)
    rim(x, -h)
    rim(x, h)
    rim(x + 1, h)
    rim(x + 1, -h)
  end
  local mesh = Voxel3D.newMesh(verts, indices)
  if not mesh then return end
  outlines[mesh] = Voxel3D.newMesh(hull, faces)
  return mesh
end

function Ball.field()
  if not field then field = voxelBall(5.75, 7.5 / 16, 6.5 / 16, 10.5 / 16, 2.5 / 16) end
  return field
end

function Ball.sampled(radius, steps, u, top, bottom, edge)
  return sphere(radius, steps, u, top, bottom, edge)
end

function Ball.small()
  if V.generation == 1 then
    if not small then small = voxelBall(2.45, 4.5 / 16, 11.5 / 24, 13.5 / 24, 9.5 / 24) end
    return small
  end
  if not small then small = voxelBall(2.65, 4.5 / 16, 10.5 / 24, 12.5 / 24, 8.5 / 24) end
  return small
end

return Ball
