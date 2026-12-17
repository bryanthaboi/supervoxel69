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
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local E3ds = V.gen3("E3ds")
local Derive = V.gen3("Derive")
local char = string.char

local function art(slots, colour)
  local header = "SV3I" .. "\0\0" .. char(slots, 0) .. "\0\0\0\0"
  local list, pix = {}, {}
  for s = 0, slots - 1 do list[#list + 1] = char(s, 0) end
  for s = 0, slots - 1 do
    for _ = 0, 255 do pix[#pix + 1] = char(colour[s] or 1) end
  end
  return { hash = "seam" .. slots, idx = header .. table.concat(list) .. table.concat(pix),
    bgr = { [0] = { [0] = 0, [1] = 0x4210, [2] = 0x0C51, [3] = 0x03E0 } } }
end

local function snapOf(rows, legend, extra)
  local W, H = #rows[1], #rows
  local mids, bits = {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local e = legend[rows[y + 1]:sub(x + 1, x + 1)]
      mids[y * W + x] = e[1]
      bits[#bits + 1] = char((e[2] and 16 or 0) + 3)
    end
  end
  local snap = { W = W, H = H, R = 0, w = W, h = H, mids = mids, cellBits = table.concat(bits),
    water = {}, jump = {}, door = {}, sides = {}, outdoor = true }
  for k, v in pairs(extra) do snap[k] = v end
  return snap
end

local GRASS, ROCK, FENCE = 1, 2, 0x0E7
local slots = { [GRASS] = 0, [ROCK] = 1, [FENCE] = 2 }
local pal = { [0] = 3, [1] = 2, [2] = 1 }

local cliff = snapOf({ "111222", "111222", "111222", "111222", "111222", "111222" },
  { ["1"] = { GRASS, false }, ["2"] = { ROCK, true } },
  { midToSlot = slots, art = art(3, pal), fixes = "level 3,0-5,5 1\n" })
local P = E3ds.parse(Derive.build(cliff))
local land = E3ds.cell(P, 2, 2)
check(land == nil or (land[5] == 0 and land[25] == 0), "walkable cell beside a level fix stays flat")
local face = E3ds.cell(P, 3, 2)
check(face and face[1] == 0 and face[5] == 16, "the climb sits inside the levelled cliff cell")

local linked = snapOf({ "111222", "111222", "111222", "111222", "111222", "111222" },
  { ["1"] = { GRASS, false }, ["2"] = { ROCK, true } },
  { midToSlot = slots, art = art(3, pal), fixes = "level 3,0-5,5 1\n", sides = { north = true } })
local L = E3ds.parse(Derive.build(linked))
local top, mid = E3ds.cell(L, 2, 0), E3ds.cell(L, 2, 2)
check(top and top[5] == 16 and (mid == nil or mid[5] == 0),
  "a connected map edge keeps the level fix height so the neighbour's seam still meets it")

local lav = Derive.fixes(V.read("gen3/fixes/frlg/LAVENDER_TOWN.txt"), 24, 20)
check(lav.role[12 * 24 + 0] == Derive.ROLE.fence, "Lavender's seam fence at 0,12 keeps the fence role")

if failed > 0 then
  print(("gen3_derive_seam_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_derive_seam_test: all passed")
