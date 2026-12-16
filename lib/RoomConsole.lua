local V = ...
local Voxel3D = V.require("Voxel3D")
local meshes = {}

-- gfx/sprites.asm:87,93,97-98
local function build(name)
  local verts, indices = {}, {}
  local function box(x, y, z, w, h, d, u, v, front, bottom, side)
    for face, corners in ipairs(Voxel3D.FACE_CORNERS) do
      Voxel3D.pushQuad(indices, #verts / 4)
      for _, c in ipairs(corners) do
        local a, b = u + 1.5, side + 0.5
        if face == 3 or face == 5 then
          a = u + 0.01 + c[1] * (w - 0.02)
          if face == 3 then
            b = v + 0.01 + c[3] * (front - v - 0.02)
          else
            b = front + 0.01 + (1 - c[2]) * (bottom - front - 0.02)
          end
        end
        verts[#verts + 1] = { x + c[1] * w, y + c[2] * h, z + c[3] * d,
          a / 16, b / 16, Voxel3D.FACE_SHADE[face] }
      end
    end
  end
  if name == "SPRITE_VIRTUAL_BOY" then
    for _, x in ipairs({ -6, 3 }) do box(x, 0, -2, 3, 5, 5, 2, 8, 10, 12, 8) end
    box(-7, 5, -4, 14, 7, 7, 1, 3, 4, 10, 5)
  elseif name == "SPRITE_N64" then
    box(-5, 0, -7, 11, 4, 9, 2, 2, 6, 10, 4)
    box(-3, 4, -6, 6, 2, 2, 5, 1, 2, 3, 1)
    box(-1, 0, 3, 9, 2, 5, 6, 10, 13, 14, 12)
  else
    box(-5, 0, -5, 10, 4, 10, 3, 7, 11, 13, 10)
    box(-3, 4, -4, 6, 2, 3, 5, 5, 6, 7, 5)
  end
  return Voxel3D.newMesh(verts, indices)
end

return function(name)
  if name == "SPRITE_FAMICOM" or name == "SPRITE_SNES" or name == "SPRITE_N64" or name == "SPRITE_VIRTUAL_BOY" then
    if not meshes[name] then meshes[name] = build(name) end
    return meshes[name]
  end
end
