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
local E3ds = assert(loadfile(ROOT .. "/gen3/E3ds.lua"))(V)
function V.gen3(name)
  if name == "E3ds" then return E3ds end
  error("no " .. name)
end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local Trees = assert(loadfile(ROOT .. "/gen3/Trees.lua"))(V)

local function snapOf(W, H, R, grid, secondary, tier, ringCells)
  local w = W + 2 * R
  local mids, ring = {}, {}
  for j = 0, H + 2 * R - 1 do
    for i = 0, w - 1 do mids[j * w + i] = -1 end
  end
  for y, row in pairs(grid) do
    for x, m in pairs(row) do
      mids[(y + R) * w + (x + R)] = m
      if ringCells and (x < 0 or y < 0 or x >= W or y >= H) then ring[(y + R) * w + (x + R)] = true end
    end
  end
  return { W = W, H = H, R = R, w = w, h = H + 2 * R, mids = mids, ringMask = ring,
    pair = "general__" .. secondary, secondary = secondary, indoor = false, outdoor = true,
    midToSlot = {}, treeTier = tier, rse = true }
end

local function fakeB(snap)
  local quads = { grass = 0, flowers = 0, body = 0, ring = 0 }
  local sinks = { grass = { n = "grass" }, flowers = { n = "flowers" }, body = { n = "body" }, ring = { n = "ring" } }
  local B = { lift = 0, shift = 0, slope = false, sinks = sinks, sink = sinks.body, P = nil, snap = snap }
  B.quads = quads
  function B.quad(...)
    quads[B.sink.n] = quads[B.sink.n] + 1
    local a = { ... }
    B.last = a
    B.maxY = math.max(B.maxY or -1e9, a[2], a[8], a[14], a[20])
  end
  function B.top() quads[B.sink.n] = quads[B.sink.n] + 1 end
  function B.inMap(x, y) return x >= 0 and y >= 0 and x < snap.W and y < snap.H end
  function B.cell() return nil end
  function B.cutAt() return nil end
  function B.metatileUV() return 0, 0, 1, 1 end
  function B.extraUV() return 0, 0, 1, 1 end
  function B.reliefUV() quads[B.sink.n] = quads[B.sink.n] + 1 end
  return B
end

do
  local s = snapOf(4, 4, 0, {}, "petalburg")
  local t = Trees.table(s)
  check(t ~= nil, "a General outdoor map uses tree sprites")
  check(t.part(0x1D4) == 0 and t.part(0x1DD) == 3, "the large tree's quadrants classify")
  check(t.part(0x0C6) == Trees.SMALL and t.part(0x015) == Trees.GRASS, "small trees and long grass classify")
  check(t.part(0x001) == -1, "plain grass is no tree")
  check(Trees.groundMetatile(s, 0x00E) == 0x001, "a small crown top gives its grass back")
  check(Trees.groundMetatile(s, 0x02D) == 0x0A1, "a crown over reflective water gives the water back")
  check(t.tuft(0x00D) == 1, "tall grass is a tuft")
  local indoor = snapOf(4, 4, 0, {}, "petalburg")
  indoor.indoor = true
  check(Trees.table(indoor) == nil, "indoors uses no tree sprites")
  local kanto = snapOf(4, 4, 0, {}, "rom_082d4af4")
  kanto.rse = false
  check(Trees.table(kanto) == nil, "FireRed's General pair gets no Hoenn trees")
end

do
  local s = snapOf(4, 4, 0, {}, "fortree")
  local t = Trees.table(s)
  check(t.part(0x22A) == Trees.SMALL and t.part(0x253) == Trees.SMALL, "Fortree's wood is small trees")
  check(t.part(0x283) == Trees.GRASS, "Fortree's long grass edge is long grass")
  check(Trees.groundMetatile(s, 0x24B) == 0x261, "Fortree's crown over the path gives the path back")
  local m = Trees.table(snapOf(4, 4, 0, {}, "mossdeep"))
  check(m.part(0x2F8) == 2 and not m.laysGround(0x2F8), "a Mossdeep trunk in the shallows leaves the water")
  check(m.ground(0x2F0) == 0x19E, "a Mossdeep crown row over water is water")
end

local function tree(tier, ring)
  local grid = { [1] = { [1] = 0x1D4, [2] = 0x1D5 }, [2] = { [1] = 0x1DC, [2] = 0x1DD } }
  local s = snapOf(4, 4, 2, grid, "petalburg", tier)
  if ring then
    s = snapOf(4, 4, 2, { [-2] = { [0] = 0x1D4, [1] = 0x1D5 }, [-1] = { [0] = 0x1DC, [1] = 0x1DD } },
      "petalburg", tier, true)
  end
  local B = fakeB(s)
  local X = Trees.bind(B, s, {})
  X.emitAll()
  return B, X
end

do
  local B, X = tree("full")
  check(X.laysGround(1, 1) and X.laysGround(2, 2), "every quadrant lays its trunk ground")
  check(B.quads.grass == 8, "HIGH draws a 2x2 tree as four grounds and four crown cards (got " .. B.quads.grass .. ")")
  check(B.treeStats.cards == 4 and B.treeStats.merged == 0, "HIGH keeps one card a quadrant")
  check(B.maxY and B.maxY > 1, "the crown stands up off the ground")
  local H = tree("half")
  check(H.quads.grass == 5 and H.treeStats.merged == 1, "MEDIUM draws one card for the whole crown")
  local L = tree("stack")
  check(L.quads.grass == 5, "LOW keeps the single card")
  local R = tree("full", true)
  check(R.quads.flowers == 5 and R.quads.grass == 0, "the far ring draws its trees as one card each")
end

do
  local far = { [-7] = { [0] = 0x0C6 } }
  local s = snapOf(4, 4, 8, far, "petalburg", "stack", true)
  local B = fakeB(s)
  local X = Trees.bind(B, s, {})
  X.emitAll()
  check(not X.laysGround(0, -7) and B.quads.flowers == 0, "LOW leaves a far ring tree to the flat tile")
  s.treeTier = "full"
  B = fakeB(s)
  X = Trees.bind(B, s, {})
  X.emitAll()
  check(X.laysGround(0, -7) and B.quads.flowers == 2, "HIGH stands the far ring tree up")
end

do
  local s = snapOf(4, 4, 0, { [1] = { [1] = 0x0C6 } }, "petalburg", "full")
  local B = fakeB(s)
  Trees.bind(B, s, {}).emitAll()
  check(B.quads.grass == 2, "a small tree is its trunk ground and one crown card")
  local a = B.last
  check(math.abs(a[3] - (1.825 - 1.285575)) < 1e-6 and math.abs(a[2] - (1.532089 - 0.10)) < 1e-6,
    "the small crown leans back at the 3DS angle")
end

do
  local s = snapOf(4, 4, 0, { [1] = { [1] = 0x1D4, [2] = 0x1D5 } }, "petalburg", "full")
  local B = fakeB(s)
  Trees.bind(B, s, {}).emitAll()
  check(B.treeStats.cards == 4, "an upper row with no trunk row under it adds the missing row")
end

do
  local s = snapOf(4, 4, 0, { [1] = { [1] = 0x00D } }, "petalburg", "full")
  local B = fakeB(s)
  local X = Trees.bind(B, s, { tuft1 = 1 })
  local tf = X.tuft(1, 1)
  check(tf and tf.floor == 0x001, "tall grass lays the grass it grows on")
  X.tufts(1, 1, tf)
  check(B.quads.body == 1, "tall grass stands one tuft card")
  s.treeTier = "stack"
  check(Trees.bind(fakeB(s), s, { tuft1 = 1 }).tuft(1, 1) == nil, "LOW leaves tall grass flat")
end

do
  local f = io.open(ROOT .. "/" .. Trees.DATA, "rb")
  local raw = f and f:read("*a")
  if f then f:close() end
  local D = Trees.decode(raw)
  check(D and D.dim == 128, "the tree texture references ship")
  local refs, lits = 0, 0
  for i = 0, D.dim * D.dim - 1 do
    if D.kind[i] == 1 or D.kind[i] == 2 then refs = refs + 1 end
    if D.kind[i] == 3 then lits = lits + 1 end
  end
  check(refs > 9000 and lits < 400, "the texels taken from the game are references, not colours")
  check(D.kind[0] == 1 or D.kind[0] == 2 or D.kind[0] == 0, "texel records decode")
end

if failed > 0 then
  print("[test] FAILED " .. failed)
  os.exit(1)
end
print("[test] all passed")
os.exit(0)
