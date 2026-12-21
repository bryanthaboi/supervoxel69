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

local stubs = {
  E3ds = { LEAN = 0.75, cell = function() return nil end, stretchZ = function(_, z) return z end },
  Models = { POS_Q = 512, NONE = 0xFFFF, parse = function() return nil end },
}
local V = {}
function V.require(name) return assert(loadfile(ROOT .. "/lib/" .. name .. ".lua"))() end
function V.gen3(name) return stubs[name] end
local Cutaway = assert(loadfile(ROOT .. "/gen3/Cutaway.lua"))(V)

do
  local function s16(v)
    if v < 0 then v = v + 65536 end
    return string.char(v % 256, math.floor(v / 256))
  end
  local Q = stubs.Models.POS_Q
  local blob = s16(0) .. s16(0) .. s16(0) .. string.rep("\0", 5)
    .. s16(3 * Q) .. s16(Q) .. s16(3 * Q) .. string.rep("\0", 5) .. string.rep(string.char(26), 9)
  local function canopy(walkUnder)
    local m = { w = 3, h = 3, heights = 22, mesh = { verts = 0, nv = 2 }, walkUnder = walkUnder }
    return { blob = blob, places = { { model = m, x = 35, y = 21, when = 0xFFFF, whenX = 0, whenY = 0, index = 1 } } }
  end
  local parsed = { roof = canopy(false), dock = canopy(true) }
  local parse = stubs.Models.parse
  stubs.Models.parse = function(s) return parsed[s] end
  local roof = Cutaway.boxes({ models = "roof", W = 64, H = 64 })
  check(roof and #roof == 1 and roof[1].gx == 35 * 16, "a roofed model gets a cutaway box")
  check(Cutaway.boxes({ models = "dock", W = 64, H = 64 }) == nil, "a walk-under canopy gets no cutaway box")
  stubs.Models.parse = parse
end

local function solid(x0, x1, z0, z1, top, w, h)
  local tops = {}
  for k = 1, w * h do tops[k] = top end
  return { x0 = x0, x1 = x1, y0 = 0, y1 = top, z0 = z0, z1 = z1, gx = x0, gz = z0, gw = w, gh = h, tops = tops }
end

local boxes
Cutaway.boxes = function() return boxes end
local list = { { job = { snap = {} }, ox = 0, oy = 0, oz = 0 } }
local function dataOf() return nil end
local px, pz = 536, 224
local eye = { px, 157, pz + 102 }

local function run(b, snapNow)
  boxes = { b }
  return Cutaway.update(list, dataOf, eye, px, 0, pz, snapNow)
end

local tower = solid(464, 608, 272, 496, 172, 9, 14)
check(run(tower, true) == 1, "tower south of the player with the eye inside it is see-through")
local o = Cutaway.out[1]
check(math.abs(o.alpha - Cutaway.OPACITY) < 1e-6, ("tower drawn at the see-through opacity (alpha=%.2f)"):format(o.alpha))
check(o.x0 < 464 and o.x1 > 608 and o.y1 == 172, "see-through box covers the whole tower")
check(o.alpha > 0 and o.alpha < 1, "box alpha stays inside (0, 1) so the shader can tell it from outside")

local house = solid(496, 576, 240, 320, 40, 5, 5)
check(run(house, true) == 1, "a nearby two-storey house blocks the player ray")

local north = solid(464, 608, 4, 230, 172, 9, 14)
check(run(north, true) == 0, "building whose front the player stands at is not cut")

local beside = solid(600, 700, 200, 400, 172, 6, 12)
check(run(beside, true) == 0, "tall building beside the player is not cut")

local dome = solid(464, 608, 240, 400, 120, 9, 10)
for r = 0, 9 do
  for c = 0, 8 do
    if r < 4 or c < 2 or c > 6 then dome.tops[r * 9 + c + 1] = 8 end
  end
end
check(run(dome, true) == 0, "dome whose box overhangs the sight line but whose cells do not is not cut")

local fresh = solid(464, 608, 272, 496, 172, 9, 14)
run(fresh, false)
check(Cutaway.count == 1 and Cutaway.out[1].alpha > 0.99, "tower starts fully solid when it starts to block")
local frames = 1
while Cutaway.out[1].alpha > Cutaway.OPACITY + 1e-6 and frames < 600 do
  run(fresh, false)
  frames = frames + 1
end
check(frames >= Cutaway.FADE_TIME * 60 - 1, ("fade-out is gradual, not instant (%d frames at 60 fps)"):format(frames))
for _ = 1, 60 do run(fresh, false) end
check(math.abs(Cutaway.out[1].alpha - Cutaway.OPACITY) < 0.01, "fade settles at the see-through opacity")
px = 300
eye[1] = px
run(fresh, false)
check(Cutaway.count == 1 and Cutaway.out[1].alpha < 0.5, "tower fades back in rather than popping solid")
for _ = 1, 60 do run(fresh, false) end
check(fresh.fade == nil and Cutaway.count == 0, "tower turns solid again once the player walks off")
px = 536
eye[1] = px

local many = {}
for i = 1, 60 do
  local x = (i % 10) * 160
  many[i] = solid(x, x + 96, 272 + math.floor(i / 10) * 120, 352 + math.floor(i / 10) * 120, 172, 6, 5)
end
Cutaway.boxes = function() return many end
local t0 = os.clock()
for _ = 1, 1000 do Cutaway.update(list, dataOf, eye, px, 0, pz, false) end
local ms = (os.clock() - t0)
print(("[info] 1000 updates over 60 boxes: %.3f ms per frame"):format(ms))
check(ms < 2, "update stays under 2 ms a frame")

if failed > 0 then
  print(("gen3 cutaway: %d FAILED"):format(failed))
  os.exit(1)
end
print("gen3 cutaway: all passed")
