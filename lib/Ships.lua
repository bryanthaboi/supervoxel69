local V = ...
local Ports = V.require("ShipPorts")
local Mat4 = V.require("Mat4")
local View = V.require("Voxel3D")
local Occlusion = V.require("Occlusion")
local Ships = {}

local designs = {
  anne = {
    length = 128,
    beam = 40,
    deck = 11,
    cabin = 76,
    stacks = 2,
    samples = { { 64, 21 }, { 73, 27 }, { 22, 35 }, { 73, 27 }, { 60, 31 }, { 25, 44 } },
  },
  aqua = {
    length = 120,
    beam = 39,
    deck = 10,
    cabin = 51,
    twin = true,
    samples = { { 22, 20 }, { 47, 22 }, { 22, 20 }, { 66, 35 }, { 13, 21 }, { 16, 43 } },
  },
  liner = {
    length = 128,
    beam = 38,
    deck = 11,
    cabin = 78,
    stacks = 2,
    samples = { { 71, 14 }, { 79, 11 }, { 117, 17 }, { 127, 28 }, { 78, 10 }, { 64, 15 } },
  },
  ferry = {
    length = 64,
    beam = 30,
    deck = 8,
    cabin = 27,
    twin = true,
    samples = { { 51, 25 }, { 57, 25 }, { 4, 26 }, { 47, 55 }, { 18, 34 }, { 1, 28 } },
  },
  tidal = {
    length = 96,
    beam = 31,
    deck = 9,
    cabin = 46,
    stacks = 2,
    samples = { { 26, 1 }, { 60, 1 }, { 29, 3 }, { 51, 7 }, { 73, 6 }, { 25, 1 } },
  },
  launch = {
    length = 32,
    beam = 19,
    deck = 5,
    cabin = 11,
    samples = { { 9, 6 }, { 15, 1 }, { 9, 22 }, { 13, 6 }, { 9, 23 }, { 9, 5 } },
  },
}

local function outline(l, w, x, z)
  local a, b = l / 2, w / 2
  return {
    { x - a, z },
    { x - a * 0.92, z - b * 0.34 },
    { x - a * 0.76, z - b * 0.74 },
    { x - a * 0.57, z - b * 0.94 },
    { x - a * 0.35, z - b },
    { x + a * 0.86, z - b },
    { x + a * 0.97, z - b * 0.88 },
    { x + a, z - b * 0.65 },
    { x + a, z + b * 0.65 },
    { x + a * 0.97, z + b * 0.88 },
    { x + a * 0.86, z + b },
    { x - a * 0.35, z + b },
    { x - a * 0.57, z + b * 0.94 },
    { x - a * 0.76, z + b * 0.74 },
    { x - a * 0.92, z + b * 0.34 },
  }
end

local function build(kind, uv)
  local d = designs[kind]
  local l, w, h = d.length, d.beam, d.deck
  local white, dark, floor, stripe, gold, grey = unpack(uv)
  local hull, cabin, ramp = {}, {}, {}
  local part = hull
  local function face(a, b, c, e, color, shade)
    for _, p in ipairs({ a, b, c, e }) do
      part[#part + 1] = { p[1], p[2], p[3], color[1], color[2], shade }
    end
  end
  local function box(x, y, z, dx, dy, dz, color)
    for side, corners in ipairs(View.FACE_CORNERS) do
      local function point(i)
        local p = corners[i]
        return { x + (p[1] - 0.5) * dx, y + p[2] * dy, z + (p[3] - 0.5) * dz }
      end
      face(point(1), point(2), point(3), point(4), color, View.FACE_SHADE[side])
    end
  end
  local function ring(a, b, y0, y1, color)
    for i, p in ipairs(a) do
      local j = i % #a + 1
      local q, r, s = a[j], b[j], b[i]
      local dx, dz = q[1] - p[1], q[2] - p[2]
      local shade = 0.78 - (0.08 * dx + 0.09 * dz) / math.sqrt(dx * dx + dz * dz)
      face({ p[1], y0, p[2] }, { q[1], y0, q[2] }, { r[1], y1, r[2] }, { s[1], y1, s[2] }, color, shade)
    end
  end
  local function rail(x, z, dx, dz, y)
    local count = math.ceil(dx / 8)
    for i = 0, count do
      box(x + dx * (i / count - 0.5), y, z, 0.65, 2.6, 0.65, grey)
    end
    box(x, y + 2.6, z, dx + 0.7, 0.6, dz, white)
  end
  local function pontoon(z, beam)
    local keel = outline(l * 0.89, beam * 0.73, l * 0.03, z)
    local chine = outline(l * 0.97, beam * 0.94, l * 0.012, z)
    local rim = outline(l, beam, 0, z)
    ring(keel, chine, -5, h * 0.4, stripe)
    ring(chine, rim, h * 0.4, h - 0.9, grey)
    ring(rim, rim, h - 0.9, h, white)
    local deck = outline(l - 3, beam - 2, 0, z)
    ring(rim, deck, h, h, kind == "anne" and dark or white)
    for i, p in ipairs(deck) do
      local q = deck[i % #deck + 1]
      face(
        { p[1], h, p[2] },
        { q[1], h, q[2] },
        { q[1], h, z },
        { p[1], h, z },
        floor,
        i % 2 == 0 and 0.91 or 0.97
      )
    end
    for _, side in ipairs({ -1, 1 }) do
      if z * side >= 0 then
        for i = -2, 4 do
          box(i * l * 0.048, h * 0.53, z + side * beam * 0.49, l * 0.023, h * 0.21, 0.55, dark)
        end
        if l > 40 then
          rail(l * 0.08, z + side * (beam * 0.5 - 0.9), l * 0.49, 0.72, h)
        end
      end
    end
  end
  if d.twin then
    pontoon(-w * 0.31, w * 0.38)
    pontoon(w * 0.31, w * 0.38)
    box(l * 0.06, h - 3, 0, l * 0.82, 2.95, w * 0.30, white)
    if kind == "aqua" then
      for _, side in ipairs({ -1, 1 }) do
        box(-l * 0.32, h, side * w * 0.31, 8, 0.8, 4, gold)
      end
    else
      box(-l * 0.26, h - 0.05, 0, l * 0.12, 0.5, w * 0.27, gold)
    end
  else
    pontoon(0, w)
    for i = -3, 3 do
      box(-l * 0.275, h, i * w * 0.075, l * 0.14, 0.14, 0.45, grey)
    end
  end
  if kind == "anne" or kind == "aqua" then
    part = ramp
    local rx = kind == "anne" and 8 or -4
    for i = 0, 9 do
      box(rx, -1, -39 + i * 2, 15, 1 + (i + 1) * (h - 1) / 10, 2, i % 2 == 0 and grey or white)
    end
    part = hull
  end
  local small = kind == "launch"
  local cx = kind == "tidal" and -6 or l * 0.097
  local cw, cd = d.cabin, w * 0.64
  local function level(x, y, len, depth, height)
    box(x, y, 0, len, height, depth, white)
    local n = math.max(2, math.floor(len / 5))
    for _, sign in ipairs({ -1, 1 }) do
      for i = 1, n do
        box(
          x + len * 0.9 * ((i - 0.5) / n - 0.5),
          y + height * 0.38,
          sign * depth / 2,
          len * 0.65 / n,
          height * 0.42,
          0.35,
          dark
        )
      end
      for i = -1, 1 do
        box(x + sign * len / 2, y + height * 0.38, i * depth * 0.25, 0.35, height * 0.42, depth * 0.2, dark)
      end
    end
    box(x, y + height, 0, len + 1, 1, depth + 1, grey)
    box(x, y + height + 1, 0, len + 1.5, 0.8, depth + 1.5, white)
    return y + height + 1.8
  end
  part = cabin
  local top = level(cx, h, cw, cd, small and 5 or 6)
  if kind == "liner" or kind == "anne" or kind == "aqua" then
    cw, cd = cw * 0.83, cd * 0.79
    top = level(cx, top, cw, cd, 6)
  end
  box(cx, top, 0, cw - 3, 0.45, cd - 3, grey)
  if kind == "tidal" or kind == "ferry" then
    for j = -2, 2 do
      box(cx, top + 0.45, j * 2.5, cw - 6, 0.18, 0.65, floor)
    end
  elseif d.stacks then
    box(cx - 16, top + 0.45, 0, 13, 2, 10, white)
    box(cx - 16, top + 2.45, 0, 10, 0.3, 7, floor)
  end
  if d.stacks then
    local tidal = kind == "tidal"
    for i = 0, 1 do
      local x = tidal and 29 or cx + 4 + i * 16
      local z = tidal and (i - 0.5) * 11 or 0
      local base = tidal and h or top + 0.45
      local size = tidal and 8 or 11
      box(x, base, z, size + 1, 2, size + 1, grey)
      box(x, base + 2, z, size, 7, size, gold)
      box(x, base + 9, z, size + 0.4, 1.4, size + 0.4, dark)
      box(x, base + 10.4, z, size - 2, 0.2, size - 2, grey)
      box(x, base + 10.6, z, size - 4, 0.1, size - 4, dark)
    end
  end
  local mast = cx - cw * 0.32
  box(mast, top + 0.45, 0, 1, 8, 1, dark)
  box(mast + 1.9, top + 5, 0, 3, 2, 0.65, kind == "tidal" and stripe or gold)
  if kind == "aqua" then
    for _, sign in ipairs({ -1, 1 }) do
      for i = 0, 4 do
        box(39 + i * 2, h, sign * 12, 2, 3 + i * 2, 3, grey)
      end
    end
  elseif kind == "ferry" then
    box(cx, top + 0.63, 0, cw - 4, 0.6, 3, gold)
  elseif small then
    box(12, h, 0, 4, 2, 11, stripe)
  end
  return hull, cabin, ramp
end

local models = {}
local function model(kind, texture, tileset, port)
  local cached = models[kind]
  local tw, th = texture:getDimensions()
  if cached and cached.tw == tw and cached.th == th and cached.tileset == tileset then
    return cached
  end
  local uv = {}
  for i, s in ipairs(designs[kind].samples) do
    local x, y = s[1], s[2]
    if port then
      local block = tileset.blocks[port.first + math.floor(x / 32) + 4 * math.floor(y / 32) + 1]
      local t = block[math.floor(y / 8) % 4 * 4 + math.floor(x / 8) % 4 + 1]
      local cols = tileset.tilesPerRow or 16
      x, y = t % cols * 8 + x % 8, math.floor(t / cols) * 8 + y % 8
    end
    uv[i] = { (x + 0.5) / tw, (y + 0.5) / th }
  end
  local function mesh(vertices)
    local indices = {}
    for i = 0, #vertices / 4 - 1 do
      View.pushQuad(indices, i)
    end
    return View.newMesh(vertices, indices)
  end
  local a, b, c = build(kind, uv)
  cached = { hull = mesh(a), cabin = mesh(b), ramp = #c > 0 and mesh(c), tw = tw, th = th, tileset = tileset }
  models[kind] = cached
  return cached
end

local transform = Mat4.identity()
local function draw(kind, texture, x, y, z, dx, dz, player, tileset, port)
  local m = model(kind, texture, tileset, port)
  Mat4.translateInPlace(transform, x, y, z)
  transform[1], transform[3], transform[9], transform[11] = dx, -dz, dz, dx
  local d = designs[kind]
  local eye = View.eye
  local cut = false
  if player and eye then
    local px, py, pz = player.px + 8, player.gh + 3, player.py + 8
    local along = (px - x) * dx + (pz - z) * dz
    local across = (pz - z) * dx - (px - x) * dz
    local ex = (eye[1] - x) * dx + (eye[3] - z) * dz
    local ez = (eye[3] - z) * dx - (eye[1] - x) * dz
    if
      py < y + d.deck
      and Occlusion.segmentSpan(
        along,
        py,
        across,
        ex,
        eye[2],
        ez,
        -d.length * 0.43,
        y - 2,
        -d.beam * 0.48,
        d.length * 0.48,
        y + d.deck,
        d.beam * 0.48
      )
    then
      transform[6] = 0.2
      cut = true
    end
    if py < y + d.deck then
      py = py + 7
    end
    local cx = kind == "tidal" and -6 or d.length * 0.097
    local rx, rz = d.cabin * 0.5 + 1, d.beam * 0.34
    if dz ~= 0 then
      rx, rz = rz, rx
    end
    cut = cut
      or Occlusion.segmentSpan(
        px,
        py,
        pz,
        eye[1],
        eye[2],
        eye[3],
        x + dx * cx - rx,
        y + d.deck,
        z + dz * cx - rz,
        x + dx * cx + rx,
        y + d.deck + (d.cabin >= 50 and 15.6 or 7.8),
        z + dz * cx + rz
      )
  end
  if port and m.ramp and x == port.x * 32 + d.length / 2 then
    View.draw(m.ramp, texture, transform)
  end
  View.draw(m.hull, texture, transform)
  if not cut then
    View.draw(m.cabin, texture, transform)
  end
end

function Ships.port(state, texture, player)
  local map = state.map
  local port = Ports[map.id]
  local off = Ports.offset(port, map, state.shipAnim)
  if not off then
    return
  end
  local x = port.x * 32 + designs[port.kind].length / 2 + off
  local z = port.y * 32 + 40
  draw(port.kind, texture, x, -1, z, 1, 0, player, map.tileset, port)
end

local function onDeck(d, x, z)
  local u = x / d.length
  if u < -0.5 or u > 0.5 then
    return false
  end
  return math.abs(z) <= d.beam * 0.5 * math.min(1, (u + 0.5) * 5)
end

function Ships.portHeight(map, x, z)
  local port = Ports[map.id]
  if Ports.offset(port, map) ~= 0 then
    return nil
  end
  local d = designs[port.kind]
  x, z = x - port.x * 32 - d.length / 2, z - port.y * 32 - 40
  if onDeck(d, x, z) then
    return d.deck - 1
  end
  if z >= -40 and z < -19 and math.abs(x - (port.kind == "anne" and 8 or -4)) <= 8 then
    return (d.deck - 1) * (z + 40) / 20
  end
end

function Ships.place(vessels, player)
  for _, b in ipairs(vessels) do
    local d = designs[b.kind]
    b.center = b.z - (b.dz == 0 and d.beam or d.length) / 2
    if b.kind == "liner" then
      b.center = b.center - 6
    end
    if player then
      local x, z = player.wx - b.x, player.wz - 8 - b.center
      if onDeck(d, b.dx * x + b.dz * z, b.dx * z - b.dz * x) then
        player.gy = math.max(player.gy, b.y + d.deck)
        player.gz = 0
      end
    end
  end
end

local playerPose = {}

function Ships.actors(vessels, player)
  if player then
    playerPose.px, playerPose.py, playerPose.gh = player.wx - 8, player.wz - 16 + player.gz, player.gy
  end
  for _, boat in ipairs(vessels) do
    draw(boat.kind, boat.texture, boat.x, boat.y, boat.center, boat.dx, boat.dz, player and playerPose)
  end
end

return Ships
