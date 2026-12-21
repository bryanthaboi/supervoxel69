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
local ROCK, WATER, FALL, ROCKFALL = 2, 4, 6, 7
local slots = 8
local header = "SV3I" .. "\0\0" .. char(slots, 0) .. "\0\0\0\0"
local slotList, pix = {}, {}
for s = 0, slots - 1 do slotList[#slotList + 1] = char(s, 0) end
for s = 0, slots - 1 do
  for _ = 0, 255 do pix[#pix + 1] = char((s == WATER or s == FALL or s == ROCKFALL) and 3 or 1) end
end
local midToSlot = {}
for m = 0, slots - 1 do midToSlot[m] = m end
local art = { hash = "falls", idx = header .. table.concat(slotList) .. table.concat(pix),
  bgr = { [0] = { [0] = 0, [1] = 0x4210, [2] = 0x0C51, [3] = 0x7C00 } } }

local function snapOf(rows)
  local W, H = #rows[1], #rows
  local mids, bits = {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local m = tonumber(rows[y + 1]:sub(x + 1, x + 1))
      mids[y * W + x] = m
      bits[#bits + 1] = char(((m == ROCK or m == ROCKFALL) and 16 or 0) + ((m == WATER or m == FALL) and 1 or 3))
    end
  end
  return {
    W = W, H = H, R = 0, w = W, h = H, mids = mids, cellBits = table.concat(bits),
    water = { [WATER] = true, [FALL] = true, [ROCKFALL] = true }, fall = { [FALL] = true, [ROCKFALL] = true }, jump = {}, door = {}, sides = {},
    midToSlot = midToSlot, art = art,
  }
end

local function edge(g, j)
  local v = g and g[j * 5 + 3]
  return v
end

local snap = snapOf({
  "1111111",
  "1144411",
  "1144411",
  "1144411",
  "2266622",
  "2266622",
  "2266622",
  "1444441",
  "1444441",
  "1444441",
  "1444441",
  "1111111",
})
local blob, info = Derive.build(snap)
local P = E3ds.parse(blob)
local W = snap.W
check(info.levels[2 * W + 3] == 1 and info.levels[0 * W + 0] == 1, "the upper pool sits level with its banks")
check(info.levels[8 * W + 3] == 0 and info.levels[11 * W + 0] == 0, "the lower pool sits level with its own banks, below the upper one")
local top, mid, foot = E3ds.cell(P, 3, 4), E3ds.cell(P, 3, 5), E3ds.cell(P, 3, 6)
check(top and mid and foot and edge(top, 0) == 16 and edge(foot, 4) == 0,
  "the falls run from the upper pool height down to the lower pool height")
local mono = top and mid and foot and true or false
local last = 1e9
for _, g in ipairs({ top or {}, mid or {}, foot or {} }) do
  for j = 0, 4 do
    local v = edge(g, j)
    if not v or v > last then mono = false end
    last = v or last
  end
end
check(mono, "the falls slope down north to south with no step back up")
check(top and mid and edge(top, 4) == edge(mid, 0) and mid and foot and edge(mid, 4) == edge(foot, 0),
  "fall cells meet edge to edge")
check(E3ds.role(P, 3, 5) == Derive.ROLE.water, "falls keep the water role")

local feeder = snapOf({
  "1111111",
  "1222221",
  "1244421",
  "1222621",
  "2222622",
  "2222622",
  "1144441",
  "1144441",
  "1111111",
})
local _, finfo = Derive.build(feeder)
check(finfo.levels[2 * 7 + 3] == finfo.levels[0] and finfo.levels[6 * 7 + 3] < finfo.levels[2 * 7 + 3],
  "a pond shut in by rock that feeds falls sits at the plateau, not a level under it")

local spa = snapOf({
  "1111111",
  "1227221",
  "1227221",
  "1146441",
  "1144441",
  "1111111",
})
local _, sinfo = Derive.build(spa)
check(sinfo.levels[3 * 7 + 3] == sinfo.levels[4 * 7 + 3], "foam under upright rock falls stays part of its pool")

if failed > 0 then
  print(("gen3_derive_waterfall_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_derive_waterfall_test: all passed")
