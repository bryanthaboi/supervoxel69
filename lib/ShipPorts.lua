local Ports = {
  VERMILION_DOCK = { kind = "anne", x = 5, y = 1, first = 4, water = 13, shore = 1 },
  OLIVINE_PORT = { kind = "aqua", x = 2, y = 12, first = 24, water = 10 },
  VERMILION_PORT = { kind = "aqua", x = 2, y = 9, first = 24, water = 10 },
}

function Ports.waterTile(port, map, tx, ty)
  local x, y = tx - port.x * 4, ty - port.y * 4
  if x < 0 or x >= 16 or y < 0 or y >= 8 then
    return nil
  end
  local block = y < 4 and port.shore or port.water
  return map.tileset.blocks[block + 1][y % 4 * 4 + x % 4 + 1]
end

-- scripts/VermilionDock.asm:80
function Ports.offset(port, map, anim)
  if anim and port.kind == "anne" then
    if not anim.gone then
      return -anim.off
    end
  elseif map:blockAt(port.x, port.y) == port.first then
    return 0
  end
end

local rail = { class = "fence", art = "top", h = 7, rows = 1, authored = true }

local roof = { class = "wall", art = "top", h = 16, rows = 1, authored = true }

function Ports.bow(map, shapes, tile, tx, ty, shape)
  if tile == 1 and tx >= 25 and ty >= 4 and ty < 24 then
    return map:tileAt(16, 8), roof
  end
  if tile == 1 and ty >= 16 then
    return map:tileAt(0, 0), shapes.classes.water
  end
  if tile == 46 or tile == 47 or tile == 62 or tile == 63 then
    return tile, rail
  end
  return tile, shape
end

return Ports
