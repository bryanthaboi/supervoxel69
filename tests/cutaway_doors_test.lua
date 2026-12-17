local root = (arg[0]:match("^(.*)[/\\]tests[/\\][^/\\]+$") or ".")
local function noop() end

local failed, checks = 0, 0
local function check(ok, label)
  checks = checks + 1
  if not ok then
    failed = failed + 1
    print("FAIL " .. label)
  end
end

local function fn(v) return type(v) == "function" end

local function doorsText(list)
  local out = {}
  for _, d in ipairs(list or {}) do
    out[#out + 1] = string.format("%s %d..%d z=%g", tostring(d.kind), d.x0 or -1, d.x1 or -1, d.z or -1)
  end
  table.sort(out)
  return table.concat(out, "; ")
end

local profile = dofile(root .. "/data/voxel_heights.lua")
local GridKey = dofile(root .. "/lib/GridKey.lua")
local modules = {
  VoxAssets = { preloadProfile = noop, quads = function() return nil end },
  TileShape = { key = function(ts) return ts.id end },
  BuildBudget = { tick = noop, check = noop },
  GridKey = GridKey,
}
local Buildings = assert(loadfile(root .. "/lib/Buildings.lua"))({
  require = function(n) return modules[n] end,
  data = function() return profile end,
})
local C = dofile(root .. "/lib/Occlusion.lua")
local M = dofile(root .. "/lib/Mat4.lua")
local D = assert(loadfile(root .. "/lib/Voxel3D.lua"))({ require = function(n) return n == "Mat4" and M or {} end })

local office
for _, t in ipairs(profile.buildings.TILESET_KANTO or {}) do
  if type(t) == "table" and t.id == "gen2_kanto_office_6x6" and not office then office = t end
end
check(office ~= nil and #office.tiles == 12 and #office.tiles[1] == 12, "TILESET_KANTO has the 12x12 office template")

local box
if office then
  local grid = {}
  for r = 1, #office.tiles do
    for c = 1, #office.tiles[r] do grid[(r + 1) * 1000 + c - 1] = office.tiles[r][c] end
  end
  local map = {
    def = { width = 4, height = 4, id = office.maps and office.maps[1] or "CELADON_CITY",
            warps = { { x = 1, y = 6 }, { x = 1, y = 0 }, { x = 9, y = 6 } } },
    tileset = { id = "TILESET_KANTO" },
    tileAt = function(_, x, y) return grid[y * 1000 + x] or -1 end,
  }
  local boxes = Buildings.footprints(map)
  for _, b in ipairs(boxes) do
    if b.x0 == 0 and b.baseZ == 16 and b.frontZ == 112 then box = b end
  end
  check(box ~= nil, "office footprint at tile (0,2) has baseZ 16 and frontZ 112")
  check(fn(C.attach), "Occlusion.attach exists")
  if box and fn(C.attach) then
    C.attach(boxes, map.def.warps, 16)
    check(doorsText(box.doors) == "front 16..32 z=112; rear 16..32 z=16",
      "footprint doors come from def.warps: " .. doorsText(box.doors))
    check(box.doorH == 16, "Gen 1/2 door height is one cell")
    local before = box.doors
    C.attach(boxes, map.def.warps, 16)
    check(box.doors == before, "attach is memoised per warps table")
  end
end

check(fn(C.doors), "Occlusion.doors exists")
if fn(C.doors) then
  local list = C.doors({ { x = 16, y = 9 }, { x = 16, y = 3 }, { x = 17, y = 3 }, { x = 30, y = 3 } }, 224, 320, 64, 160)
  check(doorsText(list) == "front 256..272 z=160; rear 256..288 z=64",
    "Crystal Celadon office: front door and merged rear carpets: " .. doorsText(list))
  check(#C.doors({ { x = 16, y = 5 } }, 224, 320, 64, 160) == 0, "a warp in the middle of the box is not a door")
  local shallow = C.doors({ { x = 1, y = 1 }, { x = 2, y = 0 } }, 0, 96, 16, 30)
  check(doorsText(shallow) == "front 16..32 z=30; rear 32..48 z=16",
    "a 14 px deep front edge still classifies its warps: " .. doorsText(shallow))
  local odd = C.doors({ { x = 1, y = 6 } }, 0, 96, 16, 120)
  check(doorsText(odd) == "front 16..32 z=120", "a front edge on a tile, not cell, boundary: " .. doorsText(odd))
end

local PQ = 512
local function u16(v)
  if v < 0 then v = v + 65536 end
  return string.char(v % 256, math.floor(v / 256))
end
local function vert(x, y, z) return u16(x) .. u16(y) .. u16(z) .. string.rep("\0", 5) end
local blob = vert(0, 0, 0) .. vert(7 * PQ, 5 * PQ, 8 * PQ) .. string.rep(string.char(80), 56)
local place = { x = 27, y = 4, index = 1, when = 0xFFFF, whenX = 0, whenY = 0,
  model = { w = 7, h = 8, mesh = { nv = 2, verts = 0 }, heights = 22 } }
local stubs = {
  E3ds = { LEAN = 0.75, cell = function() return nil end, stretchZ = function(_, z) return z end },
  Models = { POS_Q = PQ, NONE = 0xFFFF, parse = function() return { blob = blob, places = { place } } end },
}
local function gen3()
  return assert(loadfile(root .. "/gen3/Cutaway.lua"))({
    require = function(n) return dofile(root .. "/lib/" .. n .. ".lua") end,
    gen3 = function(n) return stubs[n] end,
  })
end
local warps3 = { { x = 30, y = 4 }, { x = 30, y = 11 }, { x = 29, y = 5 } }
local G = gen3()
local snap3 = { models = "m", W = 64, H = 64 }
local flat = G.boxes(snap3, nil, warps3)
local b3 = flat and flat[1]
check(b3 ~= nil and b3.gz == 64 and b3.frontZ == 192, "gen3 condo box gz 64 front 192")
check(b3 and doorsText(b3.doors) == "front 480..496 z=192; rear 480..496 z=80",
  "gen3 rear warp in the first model row and front warp in the last: " .. doorsText(b3 and b3.doors))
check(b3 and b3.doorH == 24, "gen3 door height")
local lifted = gen3().boxes({ models = "m", W = 64, H = 64 }, { base = 16 }, warps3)
local l3 = lifted and lifted[1]
check(l3 and doorsText(l3.doors) == "front 480..496 z=196; rear 480..496 z=84",
  "gen3 door z goes through zOf on a raised map base: " .. doorsText(l3 and l3.doors))
local again = G.boxes(snap3, nil, nil)
check(b3 and again and again[1] == b3 and b3.doors and #b3.doors == 2, "a later call without warps keeps the doors")

check(fn(D.doorPack), "Voxel3D.doorPack exists")
if box and fn(D.doorPack) then
  C.beginFrame()
  C.visit({ box }, 0, 0, 0, { 24, 200, 300 }, 24, 0, 8, true, 1)
  check(C.count == 1, "the office fades with the player behind it")
  local slot = C.out[1]
  check(slot.doors == box.doors and slot.doorH == 16 and slot.ox == 0 and slot.oz == 0, "the slot carries the box doors")
  local buf = { { 9, 9, 9, 9 }, { 9, 9, 9, 9 }, { 9, 9, 9 } }
  local k = D.doorPack(C.count, C.out, buf)
  check(k == 2, "one front and one rear door packed (" .. tostring(k) .. ")")
  check(buf[1][1] == 16 and buf[1][2] == 32, "front door span in cutDoorA.xy")
  check(buf[1][3] == 18 and buf[1][4] == 30, "rear mat span inset by 2 in cutDoorA.zw")
  check(buf[3][1] == 16 and buf[3][3] == 16, "rear z and door height in cutDoorZ")
  check(buf[2][1] == 0 and buf[2][2] == 0 and buf[2][3] == 0 and buf[2][4] == 0 and buf[3][2] == 0,
    "unused second box slot is cleared")
  slot.ox, slot.oz = 320, -64
  D.doorPack(1, C.out, buf)
  check(buf[1][1] == 336 and buf[3][1] == -48, "neighbour offsets move the door rects")
  slot.ox, slot.oz = 0, 0
  local two = { { kind = "front", x0 = 0, x1 = 16, z = 112 }, { kind = "front", x0 = 64, x1 = 80, z = 112 } }
  local saved = slot.doors
  slot.doors, C.out.px = two, 70
  D.doorPack(1, C.out, buf)
  check(buf[1][1] == 64 and buf[1][2] == 80, "the front door nearest the player is packed")
  check(buf[1][3] == 16 and buf[1][4] == 0 and buf[3][1] == 0,
    "a second front door rides reversed in cutDoorA.zw when there is no rear door")
  slot.doors = saved
end

local sources = {
  plain = D._source(false, false),
  lite = D._source(false, false, true),
  bare = D._source(false, true),
  grid = D._source(true, false),
}
for name, src in pairs(sources) do
  local effect = src:find("vec4 effect(", 1, true) or #src
  local punch = src:find("doorHole(cutDoorA.xy", effect, true)
  local ghost = src:find("if (cutGhost > 0.5)", effect, true)
  check(punch and ghost and punch < ghost, name .. ": the door punch sits in the cut test before the ghost branch")
  check(src:find("doorHole(cutDoorB.xy", effect, true) ~= nil, name .. ": the second box punches its door")
  check(src:find("doorHole(cutDoorA.wz", effect, true) ~= nil and src:find("doorHole(cutDoorB.wz", effect, true) ~= nil,
    name .. ": a reversed zw rect punches a second front door")
  local foot = src:find("footprint(footA)", effect, true)
  local mat = src:find("doorMat(cutDoorA.zw", effect, true)
  check(foot and mat and mat > foot, name .. ": the rear mat is drawn in the footprint branch")
end

print(("%d/%d checks passed  (cutaway doors)"):format(checks - failed, checks))
os.exit(failed == 0 and 0 or 1)
