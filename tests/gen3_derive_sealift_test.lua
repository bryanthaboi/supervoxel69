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

local loaded = {}
local V = {}
function V.require() return {} end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
local E3ds = V.gen3("E3ds")
local Derive = V.gen3("Derive")

local char = string.char
local ROCK, WATER = 2, 4
local slots = 6
local header = "SV3I" .. "\0\0" .. char(slots, 0) .. "\0\0\0\0"
local slotList, pix = {}, {}
for s = 0, slots - 1 do slotList[#slotList + 1] = char(s, 0) end
for s = 0, slots - 1 do
  for _ = 0, 255 do pix[#pix + 1] = char(s == WATER and 3 or 1) end
end
local midToSlot = {}
for m = 0, slots - 1 do midToSlot[m] = m end
local art = { hash = "sealift", idx = header .. table.concat(slotList) .. table.concat(pix),
  bgr = { [0] = { [0] = 0, [1] = 0x4210, [2] = 0x0C51, [3] = 0x7C00 } } }

local rows = {
  "1111111",
  "1144111",
  "1111111",
  "4444444",
  "4442444",
  "4444444",
}
local W, H = #rows[1], #rows
local mids, bits = {}, {}
for y = 0, H - 1 do
  for x = 0, W - 1 do
    local m = tonumber(rows[y + 1]:sub(x + 1, x + 1))
    mids[y * W + x] = m
    bits[#bits + 1] = char((m == ROCK and 16 or 0) + (m == WATER and 1 or 3))
  end
end
local function build(fixes)
  local snap = {
    W = W, H = H, R = 0, w = W, h = H, mids = mids, cellBits = table.concat(bits),
    water = { [WATER] = true }, jump = {}, door = {}, sides = { south = true },
    midToSlot = midToSlot, art = art, fixes = fixes,
  }
  local P = E3ds.parse(Derive.build(snap))
  return function(x, y, k)
    local g = E3ds.cell(P, x, y)
    return (g and g[k] or 0) + P.base
  end
end

local plain = build(nil)
local lifted = build("sealift\n")
check(plain(3, 4, 13) == -16, "without the lift the sea sits a full level under the shore")
check(lifted(3, 3, 13) == -8 and lifted(0, 5, 13) == -8, "a lifted sea sits half a level under the shore")
check(lifted(3, 2, 13) == 0 and lifted(3, 2, 23) == 0, "the shore itself does not move")
check(lifted(3, 3, 3) == -8, "the sea edge against the shore is lifted too")
check(lifted(3, 4, 13) == -8 and lifted(3, 4, 1) == -8, "a rock in the sea rides the lifted sea")
check(lifted(2, 1, 13) == plain(2, 1, 13) and lifted(3, 1, 13) == plain(3, 1, 13), "an inland pond keeps its level")

if failed > 0 then
  print(("gen3_derive_sealift_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_derive_sealift_test: all passed")
