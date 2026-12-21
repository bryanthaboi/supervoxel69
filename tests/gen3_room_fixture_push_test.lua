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

local Rooms = assert(loadfile(ROOT .. "/gen3/RoomFixtures.lua"))()
local Models = { SUNK = 4 / 16 }
function Models.frontAt() return nil end
function Models.cellAt() return false end

local V = {}
function V.require() return {} end
function V.gen3(name)
  if name == "RoomFixtures" then return Rooms end
  if name == "Models" then return Models end
  return { LEAN = 0.75 }
end
local Actors = assert(loadfile(ROOT .. "/gen3/Actors.lua"))(V)

local function room(key, W, H, cells)
  local mids = setmetatable({}, { __index = function() return 0x281 end })
  for k, m in pairs(cells or {}) do mids[k[2] * W + k[1]] = m end
  return { key = key, indoor = true, W = W, H = H, R = 0, w = W, mids = mids, models = "blob" }
end
local function cell(x, y) return { x, y } end

local function near(a, b) return math.abs(a - b) < 1e-6 end

local lookout = "d5617b0ef7efce3266a538e6c7c44141"
local gate = room(lookout, 13, 10, {
  [cell(4, 1)] = 0x2c1, [cell(8, 1)] = 0x2c1, [cell(4, 2)] = 0x2c9, [cell(8, 2)] = 0x2c8,
  [cell(2, 6)] = 0x2e6,
})
check(type(Rooms.fronts) == "function", "RoomFixtures exposes wall fixture fronts")
local fronts = type(Rooms.fronts) == "function" and Rooms.fronts(gate) or {}
local deepest = 0
for _, f in ipairs(fronts[2 * 256 + 4] or {}) do deepest = math.max(deepest, f[3]) end
check(near(deepest, 2 + 13 / 16), "binocular lens caps reach 13px into the walkable row: " .. deepest)
check(near(Actors.modelPush(gate, 4.5, 2.5, 0.5), 0.375), "binocular pushes the card clear of the barrels")
check(near(Actors.modelPush(gate, 8.5, 2.5, 0.5), 0.375), "second binocular pushes the card too")
check(Actors.modelPush(gate, 6.5, 2.5, 0.5) == 0, "plain wall cell between the binoculars does not push")
check(Actors.modelPush(gate, 4.5, 3.5, 0.5) == 0, "one row back from the binoculars does not push")
check(Actors.modelPush(gate, 2.5, 6.5, 0.5) == 0, "seat cell keeps the sitter in the chair")

local burgled = room("9461ded81bf422fb20a6d645aa2413a5", 11, 9, {
  [cell(0, 1)] = 0x0e0, [cell(1, 1)] = 0x0e0, [cell(0, 2)] = 0x148, [cell(1, 2)] = 0x149,
})
check(near(Actors.modelPush(burgled, 1.5, 2.5, 0.5), 0.25), "sink front pushes the card at (1,2)")
check(near(Actors.modelPush(burgled, 0.5, 2.5, 0.5), 0.25), "sink front pushes the card at (0,2)")
check(near(Actors.modelPush(burgled, 2.5, 2.5, 0.5), 2 / 16), "cupboard front pushes the card at (2,2)")

local outdoor = room(lookout, 13, 10)
outdoor.indoor = false
check(Actors.modelPush(outdoor, 4.5, 2.5, 0.5) == 0, "fixtures only push indoors")
local relief = room(lookout, 13, 10)
relief.e3ds = "blob"
check(Actors.modelPush(relief, 4.5, 2.5, 0.5) == 0, "rooms with relief data skip the fixture pass")
local bare = room(lookout, 13, 10)
bare.models = nil
check(near(Actors.modelPush(bare, 4.5, 2.5, 0.5), 0.375), "fixtures push in rooms without placed models")

if failed > 0 then
  print(failed .. " check(s) failed")
  os.exit(1)
end
print("all checks passed")
