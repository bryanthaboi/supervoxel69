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
local W, H = 8, 10
local GROUND, ROCK, LEDGE, WATER, BRIDGE = 1, 2, 3, 4, 5
local grid = {
  "11111115",
  "11111115",
  "11111115",
  "22222225",
  "22222225",
  "11111115",
  "11111115",
  "33333331",
  "11111111",
  "44444444",
}
local mids, bits = {}, {}
for y = 0, H - 1 do
  for x = 0, W - 1 do
    local m = tonumber(grid[y + 1]:sub(x + 1, x + 1))
    mids[y * W + x] = m
    local coll, elev = 0, 3
    if m == ROCK then coll = 1 end
    if m == BRIDGE then elev = 15 end
    if m == WATER then elev = 1 end
    bits[#bits + 1] = char(coll * 16 + elev)
  end
end

local slots = 10
local header = "SV3I" .. "\0\0" .. char(slots, 0) .. "\0\0\0\0"
local slotList = {}
for s = 0, slots - 1 do slotList[#slotList + 1] = char(s, 0) end
local pix = {}
for s = 0, slots - 1 do
  for y = 0, 15 do
    for _ = 0, 15 do
      local c = 1
      if s == LEDGE and y >= 8 then c = 2 end
      if s == WATER then c = 3 end
      if s == 7 and y % 2 == 1 then c = 3 end
      if s == 8 then c = y < 8 and 2 or 3 end
      if s == 9 then c = 2 end
      pix[#pix + 1] = char(c)
    end
  end
end
local idx = header .. table.concat(slotList) .. table.concat(pix)
local midToSlot = {}
for m = 0, slots - 1 do midToSlot[m] = m end

local snap = {
  W = W, H = H, R = 0, w = W, h = H, mids = mids, cellBits = table.concat(bits),
  water = { [WATER] = true }, jump = { [LEDGE] = Derive.JUMPS.JUMP_SOUTH }, door = {}, sides = {},
  midToSlot = midToSlot,
  art = { hash = "test", idx = idx, bgr = { [0] = { [0] = 0, [1] = 0x4210, [2] = 0x0C51, [3] = 0x7C00 } } },
}

local blob, info = Derive.build(snap)
check(type(blob) == "string" and blob:sub(1, 4) == "SV3E", "derive emits an SV3E blob")
local P = E3ds.parse(blob)
check(P ~= nil and P.w == W and P.h == H, "blob parses with the map size")

local function g(x, y) return E3ds.cell(P, x, y) end
check(info.levels[1 * W + 2] == 1 and info.levels[6 * W + 2] == 0, "land north of the band stands one level up")
local top = g(2, 1)
check(top and top[1] == 16 and top[25] == 16, "upper land is flat at 16")
local face, foot = g(3, 3), g(3, 4)
check(face and foot and face[1] == 16 and face[11] == 12 and face[21] == 8 and foot[11] == 4 and foot[21] == 0,
  "two-row band falls one level as a plain south face")
check(E3ds.liftAt(P, 2.5, 1.5, 0) == 1, "liftAt reads the upper level")
check(info.levels[1 * W + 7] ~= nil and info.levels[6 * W + 7] ~= nil, "elevation 15 cells take a level")
check(info.levels[9 * W + 3] == 0, "water stands at the lowest land it touches")
local berm = g(3, 7)
check(berm and berm[13] == 6 and berm[8] == 3 and berm[3] == 0 and berm[23] == 0, "ledge lip rises to 6 px inside the cell")
check(g(2, 6) == nil, "level 0 ground is not emitted")
check(P.roleAt ~= nil and E3ds.role(P, 3, 3) == Derive.ROLE.cliff and E3ds.role(P, 3, 7) == Derive.ROLE.ledge,
  "roles are written")
local grid = Derive.grid(snap)
check(grid and grid.level(2, 1) == 1 and grid.level(2, 6) == 0 and grid.role(3, 3) == Derive.ROLE.cliff
  and grid.role(-1, 0) == nil, "grid exposes roles and levels")

local function levelAt(Q, x, y)
  local c = E3ds.cell(Q, x, y)
  return math.floor(((c and c[13] or 0) + Q.base) / 16 + 0.5)
end
local fixed = {}
for k, v in pairs(snap) do fixed[k] = v end
fixed.fixes = "level 0,5-7,6 2\nrole 0,0 tree\noffset 1,0 8\nremove 2,1\n"
local fblob = Derive.build(fixed)
local F = E3ds.parse(fblob)
check(levelAt(F, 4, 5) == 2 and levelAt(F, 4, 6) == 2, "fix file sets a level range")
check(E3ds.role(F, 0, 0) == Derive.ROLE.tree, "fix file sets a role")
check(E3ds.cell(F, 1, 0)[13] == 24 and E3ds.cell(F, 2, 1) == nil, "fix file offsets and removes cells")
local raised = {}
for k, v in pairs(snap) do raised[k] = v end
raised.fixes = "raise 0,5-7,6 2\nlevel 0,6 0\n"
local R2 = E3ds.parse(Derive.build(raised))
check(levelAt(R2, 4, 5) == levelAt(E3ds.parse(blob), 4, 5) + 2 and levelAt(R2, 0, 6) == 0,
  "fix file raises a range and level pins win")
local moved = {}
for k, v in pairs(snap) do moved[k] = v end
moved.transfer = { blob = fblob, dx = 0, dy = 0, mask = "40,8,32" }
local T = E3ds.parse(Derive.build(moved))
check(levelAt(T, 4, 5) == 2, "transferred cells keep the source level")
check(levelAt(T, 4, 6) == 2, "derived cells calibrate to transferred neighbours")
check(levelAt(T, 2, 1) == 3, "terraces keep their step above the transferred ground")

local sW, sH, sR = 5, 5, 1
local sw = sW + 2 * sR
local seaRows = { "44444", "11111", "22222", "22222", "44444" }
local seaMids, seaBits = {}, {}
for j = 0, sH + 2 * sR - 1 do
  for i = 0, sw - 1 do seaMids[j * sw + i] = WATER end
end
for y = 0, sH - 1 do
  for x = 0, sW - 1 do
    local m = tonumber(seaRows[y + 1]:sub(x + 1, x + 1))
    seaMids[(y + sR) * sw + x + sR] = m
    seaBits[#seaBits + 1] = char((m == ROCK and 16 or 0) + (m == WATER and 1 or 3))
  end
end
local island = {}
for k, v in pairs(snap) do island[k] = v end
island.W, island.H, island.R, island.w, island.h = sW, sH, sR, sw, sH + 2 * sR
island.mids, island.cellBits, island.jump = seaMids, table.concat(seaBits), {}
local I = E3ds.parse(Derive.build(island))
local sea = levelAt(I, 2, 0)
check(levelAt(I, 2, 4) == sea, "open water at the map edge shares the sea level")
check(levelAt(I, 2, 1) == sea + 1, "an island with no connections stands one level above the border sea")
check(levelAt(I, 2, 1) == 0 and I.base == sea * 16, "a sea border lowers the ring, not the land")
check(not E3ds.isSlope(E3ds.cell(I, 2, 0)), "water beside raised land stays flat")

local linked = {}
for k, v in pairs(snap) do linked[k] = v end
linked.sides = { south = true }
local LP = E3ds.parse(Derive.build(linked))
check(levelAt(LP, 3, 9) == levelAt(LP, 3, 8) - 1, "water running on into a connected map sits a level under its shore")
local signed = {}
for k, v in pairs(snap) do signed[k] = v end
signed.signCells = { [3 * W + 3] = true }
check(E3ds.role(E3ds.parse(Derive.build(signed)), 3, 3) == Derive.ROLE.signpost, "a sign event cell is a signpost, not a cliff")
local doors = {}
for k, v in pairs(snap) do doors[k] = v end
doors.mids = {}
for k, v in pairs(mids) do doors.mids[k] = v end
doors.mids[5 * W] = 6
doors.door = { [6] = true }
local NP = E3ds.parse(Derive.build(doors))
doors.wideHouses = true
local DP = E3ds.parse(Derive.build(doors))
check(E3ds.role(NP, 6, 4) ~= Derive.ROLE.wall and E3ds.role(DP, 6, 4) == Derive.ROLE.wall
  and E3ds.role(DP, 0, 3) == Derive.ROLE.wall, "a wide house floods its whole front from the door")
local rimRows = { "111111", "222222", "222444", "444444" }
local rim = {}
for k, v in pairs(snap) do rim[k] = v end
rim.W, rim.H, rim.w, rim.h, rim.mids, rim.jump = 6, 4, 6, 4, {}, {}
local rimBits = {}
for y = 0, 3 do
  for x = 0, 5 do
    local m = tonumber(rimRows[y + 1]:sub(x + 1, x + 1))
    rim.mids[y * 6 + x] = m
    rimBits[#rimBits + 1] = char((m == ROCK and 16 or 0) + (m == WATER and 1 or 3))
  end
end
rim.cellBits = table.concat(rimBits)
local RP = E3ds.parse(Derive.build(rim))
check(E3ds.role(RP, 4, 1) == Derive.ROLE.cliff and E3ds.isSlope(E3ds.cell(RP, 4, 1)),
  "a one-row cliff between land and sea slopes down to the sea")
local flankRows = { "111111", "227722", "111111" }
local flank = {}
for k, v in pairs(snap) do flank[k] = v end
flank.W, flank.H, flank.w, flank.h, flank.mids, flank.jump = 6, 3, 6, 3, {}, {}
local flankBits = {}
for y = 0, 2 do
  for x = 0, 5 do
    local m = tonumber(flankRows[y + 1]:sub(x + 1, x + 1))
    flank.mids[y * 6 + x] = m
    flankBits[#flankBits + 1] = char((m == ROCK and 16 or 0) + 3)
  end
end
flank.cellBits = table.concat(flankBits)
local flankRoles = Derive.roles(flank)
check(flankRoles[1 * 6 + 1] == Derive.ROLE.cliff and flankRoles[1 * 6 + 4] == Derive.ROLE.cliff,
  "cliff cells flanking stairs stay cliff, not fence")
local shoreRows = { "111111", "888888", "444444", "444444" }
local beach = {}
for k, v in pairs(snap) do beach[k] = v end
beach.W, beach.H, beach.w, beach.h, beach.mids, beach.jump = 6, 4, 6, 4, {}, {}
beach.water, beach.sides = { [WATER] = true, [8] = true }, { south = true }
local beachBits = {}
for y = 0, 3 do
  for x = 0, 5 do
    local m = tonumber(shoreRows[y + 1]:sub(x + 1, x + 1))
    beach.mids[y * 6 + x] = m
    beachBits[#beachBits + 1] = char((m == GROUND and 3 or 1))
  end
end
beach.cellBits = table.concat(beachBits)
local BP = E3ds.parse(Derive.build(beach))
check(E3ds.isSlope(E3ds.cell(BP, 2, 1)) and E3ds.cell(BP, 2, 1)[3] > E3ds.cell(BP, 2, 1)[23],
  "a shore tile below raised land slopes from the land down to the sea")
local crownRows = { "11111111", "12222221", "12222221", "12211221", "12222221", "12222221", "11111111" }
local hill = {}
for k, v in pairs(snap) do hill[k] = v end
hill.W, hill.H, hill.w, hill.h, hill.mids, hill.jump, hill.outdoor = 8, 7, 8, 7, {}, {}, true
local hillBits = {}
for y = 0, 6 do
  for x = 0, 7 do
    local m = tonumber(crownRows[y + 1]:sub(x + 1, x + 1))
    hill.mids[y * 8 + x] = m
    hillBits[#hillBits + 1] = char((m == ROCK and 16 or 0) + 3)
  end
end
hill.cellBits = table.concat(hillBits)
local HP = E3ds.parse(Derive.build(hill))
local crown, flank = E3ds.cell(HP, 3, 3), E3ds.cell(HP, 3, 1)
check(E3ds.role(HP, 3, 3) == Derive.ROLE.cliff and crown and flank and crown[13] > flank[13],
  "a walkable pocket shut inside a rock mound is its crown, not a crater")
local sandy = {}
for k, v in pairs(snap) do sandy[k] = v end
sandy.water = { [WATER] = true, [8] = true, [9] = true }
local dried = Derive.dryWater(sandy)
check(dried[WATER] and dried[8] and not dried[9], "a water tile drawn as sand is not water")
local function rolesOf(rows, extra)
  local s = {}
  for k, v in pairs(snap) do s[k] = v end
  local w, h = #rows[1], #rows
  s.W, s.H, s.w, s.h, s.mids, s.jump = w, h, w, h, {}, {}
  for k, v in pairs(extra or {}) do s[k] = v end
  local b = {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local m = tonumber(rows[y + 1]:sub(x + 1, x + 1))
      s.mids[y * w + x] = m
      b[#b + 1] = char((m == ROCK and 16 or 0) + (m == WATER and 1 or 3))
    end
  end
  s.cellBits = table.concat(b)
  return Derive.roles(s), w
end
local seaRoles, sw = rolesOf({ "44444", "44444", "44244", "44444", "44444" })
check(seaRoles[2 * sw + 2] == Derive.ROLE.water, "a lone rock in open water stands in the water")
local mouthRoles, mw = rolesOf({ "1111111", "1222221", "1222221", "1226221", "1111111" },
  { outdoor = true, cave = { [6] = true } })
check(mouthRoles[3 * mw + 3] == Derive.ROLE.cliff, "a cave door cut into a rock face stays part of the face")
local sideRoles, sw2 = rolesOf({ "1111111", "1222221", "1222221", "1162221", "1111111" },
  { outdoor = true, cave = { [6] = true } })
check(sideRoles[3 * sw2 + 2] == Derive.ROLE.cliff, "a cave door at the end of a rock face stays part of the face")
local floodRoles, fw = rolesOf({ "111111111111", "122222222221", "122222222221", "122222222221", "111111111111",
  "122211111111", "122211111111", "116111111111", "111111111111" }, { outdoor = true, door = { [6] = true } })
check(floodRoles[5 * fw + 2] ~= Derive.ROLE.wall and floodRoles[6 * fw + 2] ~= Derive.ROLE.wall,
  "rock a door flood reaches stays rock when its tile is rock elsewhere")
local blockRoles, bw = rolesOf({ "111111111111", "122222222221", "122222222221", "122222222221", "111111111111",
  "122222111111", "122222111111", "122222111111", "111611111111", "111111111111" }, { outdoor = true, door = { [6] = true } })
check(blockRoles[6 * bw + 3] == Derive.ROLE.wall and blockRoles[5 * bw + 3] == Derive.ROLE.cliff,
  "a door-flooded rock block keeps its shut-in cells and turns only its open edge back to cliff")
local postRoles, pw = rolesOf({ "11111", "11211", "11111" })
check(postRoles[1 * pw + 2] == Derive.ROLE.signpost, "a lone blocked tile with open sides is a post")
local edgeRoles, ew = rolesOf({ "1111", "2111", "1111" })
check(edgeRoles[1 * ew] ~= Derive.ROLE.signpost, "an off-map side with no neighbour reads as the cell itself, not open")
local openRoles, ow = rolesOf({ "1111", "2111", "1111" }, { edge = { [2 * 6] = false } })
check(openRoles[1 * ow] == Derive.ROLE.signpost, "an open neighbour cell across the seam still makes a post")
local shutRoles, shw = rolesOf({ "1111", "2111", "1111" }, { edge = { [2 * 6] = true } })
check(shutRoles[1 * shw] ~= Derive.ROLE.signpost, "a blocked neighbour cell across the seam is not open")

local okMesher, Mesher = pcall(V.gen3, "Mesher")
check(okMesher and Mesher.ponds ~= nil, "mesher loads")
if okMesher then
  local pondRows = { "1111111111", "1144111111", "1144411111", "1111111144", "1111111144", "1111111111" }
  local function wet(x, y) return pondRows[y + 1]:sub(x + 1, x + 1) == "4" end
  local ponds = Mesher.ponds(10, 6, wet)
  check(ponds[1 * 10 + 2] and ponds[2 * 10 + 4] and not ponds[3 * 10 + 8] and not ponds[4 * 10 + 9],
    "a small pond shut in by land draws as its art, water reaching the edge does not")
  local pierRows = { "1111111111", "1441441111", "1441441111", "1111111111" }
  local function pier(x, y) return pierRows[y + 1]:sub(x + 1, x + 1) == "4" end
  local pools = Mesher.ponds(10, 4, pier)
  check(not pools[1 * 10 + 1] and not pools[1 * 10 + 4], "pools a path's width apart are one water, not ponds")
end

if failed > 0 then
  print(("gen3_derive_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_derive_test: all passed")
