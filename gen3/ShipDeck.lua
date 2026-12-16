local ShipDeck = {}

local function submarine(x, z)
  local u, v = (x - 6.48) / 1.43, (z - 4.03) / 0.84
  local hull = math.sqrt(math.max(0, 1 - u * u - v * v))
  local hatch = math.max(0, 1 - ((x - 6.46) / 0.54) ^ 2 - ((z - 3.85) / 0.42) ^ 2)
  local fin = math.max(0, 1 - ((x - 8.35) / 0.64) ^ 2 - ((z - 4.06) / 0.45) ^ 2)
  return hull * 0.67 + hatch * 0.29 + fin * 0.27
end

local function bow(x, z)
  local roof = math.min(x - 16, z - 4, 13 - z, 1)
  local fore = math.abs(z - 9) - math.min(x / 2, 4)
  local rail = math.max(0, 1 - math.abs(fore - 0.53) * 2)
  return math.max(roof * 1.32, rail * 0.42)
end

function ShipDeck.bind(key, uv, quad)
  local height, left, right, back, front
  if key == "76658ffbff9dee0ce59d461aa539fe3d" then
    height, left, right, back, front = submarine, 5, 9, 3, 6
  elseif key == "fb97953c5f3f765d71ad682b2c74d7fc" then
    height, left, right, back, front = bow, 0, 24, 4, 15
  elseif key == "a3a99a4f048957b84fe23aabd1e07e55" then
    local u, v, r, b = uv(0, 0)
    return function(x, z)
      if z < 16 then
        local h = -0.54
        quad(
          { x, h, z, u, v, 0.8 },
          { x + 1, h, z, r, v, 0.8 },
          { x + 1, h, z + 1, r, b, 0.8 },
          { x, h, z + 1, u, b, 0.8 }
        )
      end
      return false
    end
  end
  return function(x, z)
    if x < left or x >= right or z < back or z >= front then
      return false
    end
    if height == bow and x < 16 and math.abs(math.abs(z + 0.5 - 9) - math.min((x + 0.5) / 2, 4) - 0.53) > 1.6 then
      return false
    end
    local u, v, r, b = uv(x, z)
    local function point(i, j)
      local a, c = x + i / 8, z + j / 8
      local y = height(a, c)
      local slope = height(a + 0.0625, c + 0.0625) - height(a - 0.0625, c - 0.0625)
      return { a, y, c, u + (r - u) * i / 8, v + (b - v) * j / 8, 1 + math.min(0, slope) * 1.65 }
    end
    local row = {}
    for i = 0, 8 do
      row[i] = point(i, 0)
    end
    for j = 1, 8 do
      local prev = point(0, j)
      for i = 1, 8 do
        local p = point(i, j)
        quad(row[i - 1], row[i], p, prev)
        row[i - 1], prev = prev, p
      end
      row[8] = prev
    end
    return true
  end
end

function ShipDeck.stern(B, p, w, h)
  local function edge(x, y, z, s, t)
    return { p.x + x, y, p.y + z, (p.ox + s) / w, (p.oy + t) / h, 0.84 }
  end
  local stations = { { 4.55, 1.44 }, { 5.15, 1.47 }, { 5.45, 1.72 }, { 5.53, 1.94 },
    { 5.53, 2.56 }, { 5.45, 2.78 }, { 5.15, 2.98 }, { 4.55, 3.01 } }
  for i = 2, #stations do
    local a, b = stations[i-1], stations[i]
    for j = 0, 3 do
      local y = j * 0.13
      B.vquad(edge(a[1], y, a[2], 77, 10), edge(b[1], y, b[2], 80, 10),
        edge(b[1], y + 0.13, b[2], 80, 12), edge(a[1], y + 0.13, a[2], 77, 12))
    end
    B.vquad(edge(a[1], 0.52, a[2], 77, 10), edge(b[1], 0.52, b[2], 80, 10),
      edge(4.55, 0.52, 2.25, 79, 12), edge(4.55, 0.52, 2.25, 79, 12))
  end
end

return ShipDeck
