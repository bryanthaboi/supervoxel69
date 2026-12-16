local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
package.path = "./?.lua;./?/init.lua;" .. package.path

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

love = { data = {} }

local loaded = {}
local V = {}
function V.require() return { TREE_TIER = "full" } end
function V.read() return nil end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
local Models = V.gen3("Models")

local function u8(v) return string.char(v % 256) end
local function u16(v)
  v = v % 65536
  return string.char(v % 256, math.floor(v / 256))
end
local function u32(v) return u16(v % 65536) .. u16(math.floor(v / 65536)) end
local function vert(x, y, z, u, v)
  return u16(math.floor(x * 512)) .. u16(math.floor(y * 512)) .. u16(math.floor(z * 512))
    .. u16(u * 32) .. u16(v * 32) .. u8(230)
end
local function section(tag, body) return tag .. u32(#body) .. body end

local mesh = u16(8)
  .. vert(0, 0, 0, 0, 0) .. vert(1, 0, 0, 16, 0) .. vert(1, 0, 1, 16, 16) .. vert(0, 0, 1, 0, 16)
  .. vert(0, -1 / 16, 0.75, 0, 20) .. vert(1, -1 / 16, 0.75, 16, 20) .. vert(1, 1.5, 0.75, 16, 0)
  .. vert(0, 1.5, 0.75, 0, 0)
  .. u16(2) .. u16(0) .. u16(1) .. u16(2) .. u16(3) .. u16(4) .. u16(5) .. u16(6) .. u16(7)
  .. u16(0)
local model = u8(1) .. u8(1) .. u16(0) .. u8(0) .. u8(24) .. u16(0xFFFF) .. u8(0) .. mesh
local place = u16(0) .. u16(0) .. u16(0) .. u16(1) .. u16(1) .. u16(0) .. u16(0xFFFF) .. u8(0) .. u8(0)
  .. u16(0) .. u16(0) .. u16(0)
local head = "SV3M" .. u16(Models.FORMAT) .. u16(1) .. u16(4) .. u16(4)
local plain = head .. section("MODL", u16(1) .. model) .. section("PLAC", u16(1) .. place)
local tagged = plain .. section("CARD", u16(1) .. u16(0) .. u16(1))

local M = Models.parse(tagged)
check(M and M.cards == 1, "CARD section is read")
check(M and M.models[1].cards and M.models[1].cards[1] and not M.models[1].cards[0], "quad 1 of model 1 is a card")
local P = Models.parse(plain)
check(P and P.cards == 0 and not P.models[1].cards, "a file without CARD has no cards")

local function emit(blob)
  local sinks = { vox = { name = "vox" }, cards = Models.cardSink() }
  local got = { vox = 0, cards = 0 }
  local B = { sinks = sinks, lift = 0, shift = 0 }
  function B.quad() if B.sink == sinks.vox then got.vox = got.vox + 1 else got.cards = got.cards + 1 end end
  function B.tri() B.quad() end
  local snap = { W = 4, H = 4, models = blob, modelTier = "full", mids = {}, R = 0, w = 4 }
  local api = Models.bind(B, snap, {})
  api.emitAll()
  return got
end
local a = emit(tagged)
check(a.vox == 1 and a.cards == 1, ("the card quad leaves the vox mesh (vox %d, cards %d)"):format(a.vox, a.cards))
local b = emit(plain)
check(b.vox == 2 and b.cards == 0, "untagged files keep every quad in the vox mesh")

local sink = Models.cardSink()
check(sink.finish() == nil, "an empty card sink finishes as nil")
sink.pushRaw(0, -1, 100, 16, -1, 100, 16, 24, 100, 0, 24, 100, 0, 1, 1, 1, 1, 0, 0, 0, 0.9, 0.9, 0.9, 0.9)
local src = sink.finish()
check(src and #src == 24 and src[1] == 0 and src[2] == -1 and src[3] == 100 and src[4] == 0 and src[6] == 0.9,
  "the card sink keeps each vertex as x, y, z, u, v, shade")

local ANG = 0.6
local S = Models.CARD_STRIPS or 1
local function camera(fz, fx)
  local focus = { fx, -1, fz }
  return { fx, -1 + 240 * math.cos(ANG), fz + 240 * math.sin(ANG) }, focus
end

local function lean(fz, fx)
  local eye, focus = camera(fz, fx)
  local out = {}
  for i = 1, 4 * (Models.cardQuads and Models.cardQuads(src) or 1) do out[i] = {} end
  check(Models.leanCards(src, eye, focus, 0, 0, 0, out), "lean runs")
  return out, eye, focus
end

local function screen(eye, focus, p)
  local fx, fy, fz = focus[1] - eye[1], focus[2] - eye[2], focus[3] - eye[3]
  local l = math.sqrt(fx * fx + fy * fy + fz * fz)
  fx, fy, fz = fx / l, fy / l, fz / l
  local uy, uz = -fz, fy
  local dx, dy, dz = p[1] - eye[1], p[2] - eye[2], p[3] - eye[3]
  local depth = dx * fx + dy * fy + dz * fz
  return dx / depth * 240, -(dy * uy + dz * uz) / depth * 240
end

local function shape(fz, fx)
  local out, eye, focus = lean(fz, fx)
  local foot, right, top = out[1], out[2], out[(S - 1) * 4 + 4]
  local ax, ay = screen(eye, focus, foot)
  local bx = screen(eye, focus, right)
  local tx, ty = screen(eye, focus, top)
  local mx, my = screen(eye, focus, out[math.floor(S / 2) * 4 + 1])
  return {
    out = out,
    shear = math.abs(tx - ax) / math.abs(ty - ay),
    aspect = math.abs(bx - ax) / math.abs(ty - ay),
    mid = math.abs((my - ay) / (ty - ay) - 0.5),
  }
end

local want = 16 / 25
for _, case in ipairs({ { "focus row, centre", 100, 8 }, { "front row, centre", 40, 8 },
                        { "front row, left edge", 40, 128 }, { "focus row, left edge", 100, 128 },
                        { "back row, right edge", 160, -112 } }) do
  local s = shape(case[2], case[3])
  check(s.shear < 0.01, ("%s: stands upright on screen (shear %.3f)"):format(case[1], s.shear))
  check(math.abs(s.aspect - want) / want < 0.02,
    ("%s: keeps its drawing's proportions (%.3f vs %.3f)"):format(case[1], s.aspect, want))
  check(s.mid < 0.01, ("%s: its rows stay evenly spaced (%.3f)"):format(case[1], s.mid))
end

local low = shape(40, 128).out
check(low[1][1] == 0 and low[1][2] == -1 and low[1][3] == 100 and low[2][1] == 16 and low[2][2] == -1,
  "the foot stays put")
local plane = true
for i = 1, #low do if low[i][3] ~= 100 then plane = false end end
check(plane, "it stays in its own plane")
local t = low[(S - 1) * 4 + 3]
check(math.abs(t[4] - 1) < 1e-9 and math.abs(t[5]) < 1e-9 and math.abs(t[6] - 0.9) < 1e-9, "uv and shade are kept")

local wide = Models.cardSink()
wide.pushRaw(16, -1, 160, 288, -1, 160, 288, 22, 160, 16, 22, 160, 0, 1, 1, 1, 1, 0, 0, 0, 1, 1, 1, 1)
local rail = wide.finish()
local quads = Models.cardQuads and Models.cardQuads(rail) or 1
local rout = {}
for i = 1, quads * 4 do rout[i] = {} end
local reye, rfocus = camera(104, 136)
check(Models.leanCards(rail, reye, rfocus, 0, 0, 0, rout), "a wide card leans")
local widest = 0
for q = 0, quads - 1 do
  local a, b = rout[q * 4 + 1], rout[q * 4 + 2]
  if a[1] and a[2] == -1 then widest = math.max(widest, b[1] - a[1]) end
end
check(widest > 0 and widest <= 16 + 1e-6, ("a wide card is cut into cells no wider than a tile (%.1f)"):format(widest))
local cols = quads / S
local lx = screen(reye, rfocus, rout[1])
local tx = screen(reye, rfocus, rout[(quads - cols) * 4 + 4])
check(math.abs(tx - lx) < 0.01, ("its left end stands upright on screen (%.3f)"):format(tx - lx))

if failed > 0 then
  print(("gen3_models_cards_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_models_cards_test: all passed")
