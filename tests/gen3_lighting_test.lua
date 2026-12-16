local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local V = {}
function V.require() return {} end
local Lighting = assert(loadfile(ROOT .. "/gen3/Lighting.lua"))(V)

local function newSink()
  local s = { quads = {} }
  function s.pushRaw(...)
    s.quads[#s.quads + 1] = { ... }
  end
  return s
end

local function bake(sun, build)
  local sinks = { body = newSink(), vox = newSink(), grass = newSink(), bodyWater = newSink() }
  local L = Lighting.begin({}, { outdoor = true, sun = sun }, sinks)
  local function q(sink, a, b, c, d, s)
    L.push(sink, a[1], a[2], a[3], a[3], 0, 0, s, b[1], b[2], b[3], b[3], 0, 0, s,
      c[1], c[2], c[3], c[3], 0, 0, s, d[1], d[2], d[3], d[3], 0, 0, s)
  end
  build(q, sinks, L)
  L.flush()
  return sinks, L
end

local function ground(q, sinks, skip)
  for z = 0, 15 do
    for x = 0, 15 do
      if not (skip and skip(x, z)) then
        q(sinks.body, { x, 0, z }, { x + 1, 0, z }, { x + 1, 0, z + 1 }, { x, 0, z + 1 }, 1)
      end
    end
  end
end

local function box(q, sinks, x0, z0, x1, z1, h)
  q(sinks.body, { x0, h, z0 }, { x1, h, z0 }, { x1, h, z1 }, { x0, h, z1 }, 1)
  q(sinks.body, { x0, 0, z1 }, { x1, 0, z1 }, { x1, h, z1 }, { x0, h, z1 }, 0.60)
  q(sinks.body, { x1, 0, z0 }, { x0, 0, z0 }, { x0, h, z0 }, { x1, h, z0 }, 0.50)
  q(sinks.body, { x0, 0, z0 }, { x0, 0, z1 }, { x0, h, z1 }, { x0, h, z0 }, 0.65)
  q(sinks.body, { x1, 0, z1 }, { x1, 0, z0 }, { x1, h, z0 }, { x1, h, z1 }, 0.55)
end

local function inside(x0, z0, x1, z1)
  return function(x, z) return x >= x0 and x < x1 and z >= z0 and z < z1 end
end

local AMB = Lighting.AMBIENT

do
  local _, L = bake(nil, function(q, sinks)
    ground(q, sinks, inside(6, 6, 8, 8))
    box(q, sinks, 6, 6, 8, 8, 2)
  end)
  check(L.shadeAt(3, 0, 3, 1) > 0.99, "open ground north-west of a house is lit")
  check(math.abs(L.shadeAt(9, 0, 9, 1) - AMB) < 0.04, "ground south-east of the house is in its cast shadow")
  check(L.shadeAt(5.9, 0, 7, 1) > 0.95, "sunny west foot of the wall stays lit")
  check(L.shadeAt(6, 0, 7, 1) > 0.95, "a ground vertex on the sunny wall line stays lit")
  check(L.shadeAt(8.1, 0, 8.6, 1) < 0.8, "shadow touches the east wall foot")
  check(L.shadeAt(12, 0, 12, 1) > 0.99, "shadow ends about one height away along the sun")
  check(L.shadeAt(7, 2, 7, 1) > 0.99, "flat roof is not shadowed by itself")
end

do
  local sinks = bake(nil, function(q, s)
    ground(q, s, inside(6, 6, 8, 8))
    box(q, s, 6, 6, 8, 8, 2)
  end)
  check(#sinks.body.quads == 16 * 16 - 4 + 5, "lighting adds no geometry")
end

do
  local _, L = bake(nil, function(q, sinks, Lb)
    ground(q, sinks)
    Lb.crown(5, 0.95, 5, 0.95, 0.67, 0.65)
  end)
  check(L.shadeAt(5.6, 0, 5.6, 1) < 0.8, "ground under the south-east of a crown is shaded")
  check(L.shadeAt(2, 0, 2, 1) > 0.99, "ground north-west of the crown is lit")
  check(L.shadeAt(9, 0, 5, 1) > 0.99, "a crown casts no long streak east")
  check(L.shadeAt(5, 0, 9, 1) > 0.99, "a crown casts no long streak south")
end

do
  local _, L = bake({ 0, 1, 2 }, function(q, sinks)
    ground(q, sinks, inside(6, 6, 8, 8))
    box(q, sinks, 6, 6, 8, 8, 2)
  end)
  check(L.shadeAt(7, 0, 9, 1) < 0.8, "a noon sun casts the shadow south")
  check(L.shadeAt(9, 0, 7, 1) > 0.99, "a noon sun casts nothing east")
end

do
  local sinks = bake(nil, function(q, s)
    q(s.vox, { 0, 0, 0 }, { 0, 0, 1 }, { 0, 1, 1 }, { 0, 1, 0 }, 0.80)
    q(s.bodyWater, { 0, 0, 0 }, { 1, 0, 0 }, { 1, 0, 1 }, { 0, 0, 1 }, 1)
  end)
  local v = sinks.vox.quads[1]
  check(math.abs(Lighting.unpack(v[21], 1) - (AMB + (1 - AMB) * 0.85)) < 0.01, "a model's west face takes the sun's facing")
  check(Lighting.unpack(sinks.bodyWater.quads[1][21], 0) == 1, "water keeps its art shade under the pack")
end

do
  local DX, DZ = Lighting.NW[1], Lighting.NW[2]
  local function close(a, b) return math.abs(a - b) < 0.006 end
  local function modelFace(nx, ny, nz, drawn)
    local flip
    if close(drawn, 0.90) then flip = false
    elseif close(drawn, 0.80) then flip = nx > 0
    elseif close(drawn, 0.72) then flip = nx < 0
    elseif close(drawn, 0.66) then flip = ny + nz > 0
    else flip = ny + nz < 0 end
    if flip then nx, ny, nz = -nx, -ny, -nz end
    return Lighting.face(nx, ny, nz, DX, DZ, close(drawn, 1) and Lighting.DRAWN or AMB)
  end
  local shapes = {
    { { 0, 0, 0 }, { 0, 0, 1 }, { 0, 1, 1 }, { 0, 1, 0 } },
    { { 2, 0, 0 }, { 2, 1, 0 }, { 2, 1, 1 }, { 2, 0, 1 } },
    { { 0, 1, 3 }, { 1, 1, 3 }, { 1, 1.5, 2 }, { 0, 1.5, 2 } },
    { { 0, 0, 5 }, { 1, 0, 5 }, { 1, 1, 5 }, { 0, 1, 5 } },
    { { 0, 0, 6 }, { 0, 0, 6 }, { 0, 0, 6 }, { 0, 0, 6 } },
  }
  local sinks = { vox = newSink(), cards = newSink(), body = newSink() }
  local L = Lighting.begin({}, { outdoor = true }, sinks)
  local want, n = {}, 0
  for _, name in ipairs({ "vox", "cards" }) do
    for _, d in ipairs({ 1, 0.90, 0.80, 0.72, 0.66, 0.60 }) do
      for si, sh in ipairs(shapes) do
        local a, b, c, e = sh[1], sh[2], sh[3], sh[4]
        local sg = { d, -d, d, -d }
        L.push(sinks[name], a[1], a[2], a[3], a[3] + 0.5, 0.1, 0.2, sg[1], b[1], b[2], b[3], b[3] + 0.5, 0.3, 0.4, sg[2],
          c[1], c[2], c[3], c[3] + 0.5, 0.5, 0.6, sg[3], e[1], e[2], e[3], e[3] + 0.5, 0.7, 0.8, sg[4])
        local ux, uy, uz = c[1] - a[1], c[2] - a[2], c[3] - a[3]
        local vx, vy, vz = e[1] - b[1], e[2] - b[2], e[3] - b[3]
        local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        local len = math.sqrt(nx * nx + ny * ny + nz * nz)
        local f = len > 1e-9 and modelFace(nx, ny, nz, d) or 1
        n = n + 1
        want[n] = { name, si, d, { a[1] * 16, a[2] * 16, (a[3] + 0.5) * 16, b[1] * 16, b[2] * 16, (b[3] + 0.5) * 16,
          c[1] * 16, c[2] * 16, (c[3] + 0.5) * 16, e[1] * 16, e[2] * 16, (e[3] + 0.5) * 16,
          0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8,
          Lighting.pack(1, f), Lighting.pack(-1, f), Lighting.pack(1, f), Lighting.pack(-1, f) } }
      end
    end
  end
  for z = 0, 9 do
    for x = -2, 4 do
      L.push(sinks.body, x, 0, z, z, 0, 0, 1, x + 1, 0, z, z, 0, 0, 1, x + 1, 0, z + 1, z + 1, 0, 0, 1, x, 0, z + 1, z + 1, 0, 0, 1)
    end
  end
  L.flush()
  local seen, bad = { vox = 0, cards = 0 }, nil
  for _, w in ipairs(want) do
    seen[w[1]] = seen[w[1]] + 1
    local got = sinks[w[1]].quads[seen[w[1]]]
    for k = 1, 24 do
      if not got or got[k] ~= w[4][k] then
        bad = bad or ("%s shape %d drawn %.2f field %d"):format(w[1], w[2], w[3], k)
      end
    end
  end
  check(bad == nil, "model and card quads keep their corners, uvs and signed sun facing" .. (bad and (": " .. bad) or ""))
  check(#sinks.vox.quads == 30 and #sinks.cards.quads == 30, "every model and card quad is emitted once")
end

do
  local function front(rse, shade)
    local sinks = { vox = newSink() }
    local L = Lighting.begin({}, { outdoor = true, rse = rse }, sinks)
    L.push(sinks.vox, 0, 0, 1, 1, 0, 0, shade, 1, 0, 1, 1, 0, 0, shade, 1, 1, 1, 1, 0, 0, shade, 0, 1, 1, 1, 0, 0, shade)
    L.flush()
    return Lighting.unpack(sinks.vox.quads[1][21], 1)
  end
  check(math.abs(front(true, 1) - AMB) < 0.01, "Hoenn: a drawn model front turned from the sun takes the ambient")
  local DRAWN = Lighting.DRAWN or AMB
  check(front(false, 1) >= DRAWN - 0.01 and DRAWN > AMB + 0.15,
    "FRLG: a drawn model front reads close to its art")
  check(math.abs(front(false, 0.72) - AMB) < 0.01, "FRLG: an undrawn east side keeps the ambient")
end

do
  local sinks = bake(nil, function(q, s)
    ground(q, s, function(x, z) return (x >= 6 and x < 8 and z >= 6 and z < 8) or (x >= 8 and x < 10 and z >= 8 and z < 10) end)
    box(q, s, 6, 6, 8, 8, 2)
    q(s.bodyWater, { 8, 0, 8 }, { 10, 0, 8 }, { 10, 0, 10 }, { 8, 0, 10 }, 1)
    q(s.bodyWater, { 1, 0, 1 }, { 2, 0, 1 }, { 2, 0, 2 }, { 1, 0, 2 }, 1)
  end)
  local shaded, open = sinks.bodyWater.quads[1], sinks.bodyWater.quads[2]
  check(Lighting.unpack(shaded[21], 1) < 0.8, "water south-east of a house takes its cast shadow")
  check(Lighting.unpack(open[21], 1) > 0.99, "open water stays lit")
end

do
  local E3ds = { LEAN = 0.75 }
  function E3ds.parse(blob) return { base = 0, h = blob } end
  function E3ds.seamStep() return 0 end
  function E3ds.liftAt(Pn, _, _, base) return base + Pn.h end
  function E3ds.shiftAt(Pn, _, _, base) return base - E3ds.LEAN * (base + Pn.h) end
  local function seamBake(seams)
    local sinks = { body = newSink() }
    local snap = { outdoor = true, W = 16, H = 16, seams = seams }
    local L = Lighting.begin({}, snap, sinks)
    for z = 0, 15 do
      for x = 0, 15 do
        L.push(sinks.body, x, 0, z, z, 0, 0, 1, x + 1, 0, z, z, 0, 0, 1,
          x + 1, 0, z + 1, z + 1, 0, 0, 1, x, 0, z + 1, z + 1, 0, 0, 1)
      end
    end
    Lighting.seamCasters(L, snap, nil, E3ds)
    L.flush()
    return L
  end
  local west = seamBake({ { ox = -16, oy = 0, W = 16, H = 16, blob = 3 } })
  check(west.shadeAt(1, 0, 8, 1) < 0.8, "a taller neighbour across the west seam shades the edge")
  check(west.shadeAt(10, 0, 8, 1) > 0.99, "the seam shadow ends within its reach")
  local east = seamBake({ { ox = 16, oy = 0, W = 16, H = 16, blob = 3 } })
  check(east.shadeAt(14.5, 0, 8, 1) > 0.99, "a neighbour down-sun casts nothing back")
  local flat = seamBake(nil)
  check(flat.shadeAt(1, 0, 8, 1) > 0.99, "no seams leaves the edge lit")
end

for _, art in ipairs({ 1, 0.6, 0.55, 0.8 }) do
  for _, light in ipairs({ 1, 0.7, 0.62 }) do
    local p = Lighting.pack(art, light)
    check(p >= 2 and math.abs(Lighting.unpack(p, 1) - art * light) < 0.006
      and math.abs(Lighting.unpack(p, 0) - art) < 0.001, ("pack %.2f x %.2f"):format(art, light))
  end
end
check(Lighting.pack(-0.6, 1) < 0, "facade sign survives the pack")
check(Lighting.unpack(1, 1) == 1, "unpacked shades pass through")

do
  local function fill(L, sinks)
    for z = 0, 31 do
      for x = 0, 31 do
        L.push(sinks.body, x, 0, z, z, 0, 0, 1, x + 1, 0, z, z, 0, 0, 1,
          x + 1, 0, z + 1, z + 1, 0, 0, 1, x, 0, z + 1, z + 1, 0, 0, 1)
      end
    end
  end
  local sinks = { body = newSink() }
  local L = Lighting.begin({}, { outdoor = true }, sinks)
  fill(L, sinks)
  local seen, rising, inRange = {}, true, true
  L.flush(function(f)
    if seen[1] and f < seen[#seen] then rising = false end
    if f < 0.35 or f > 0.99 then inRange = false end
    seen[#seen + 1] = f
  end)
  check(#seen >= 8, "flush reports progress inside its quad loops")
  check(rising and inRange, "flush progress rises inside 0.35 to 0.99")
  check(#sinks.body.quads == 32 * 32, "a progress callback leaves the output whole")

  local stop = {}
  local sinks2 = { body = newSink() }
  local L2 = Lighting.begin({}, { outdoor = true }, sinks2)
  fill(L2, sinks2)
  local calls = 0
  local ok, err = pcall(L2.flush, function()
    calls = calls + 1
    if calls == 3 then error(stop) end
  end)
  check(not ok and err == stop and calls == 3, "a raise from progress cancels the bake at once")
  check(#sinks2.body.quads < 32 * 32, "a cancelled bake stops before emitting every quad")
end

if failed > 0 then
  print(("[FAIL] %d gen3 lighting checks failed"):format(failed))
  os.exit(1)
end
print("[ok] gen3 lighting")
