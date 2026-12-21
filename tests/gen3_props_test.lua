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
local loaded = {}
function V.require() return {} end
function V.gen3(name)
  if loaded[name] == nil then
    local fn = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))
    loaded[name] = fn(V)
  end
  return loaded[name]
end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local Props = V.gen3("Props")
local Signs = V.gen3("Signs")
local D = Props.data()
check(D ~= nil, "frlg_props tables load")
if not D then
  print("FAILED " .. failed)
  os.exit(1)
end

local function count(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

check(count(D.layouts) >= 70, "every outdoor FRLG layout maps to a secondary")
for _, sec in ipairs({ "pallet_town", "viridian_city", "viridian_forest", "cerulean_city", "celadon_city",
  "fuchsia_city", "vermilion_city", "pewter_city", "sevii_islands_123" }) do
  local S = D.sets[sec]
  check(S and count(S.parts) > 0 and count(S.posts) > 0 and count(S.tufts) > 0, sec .. " has trees, posts and tufts")
end

local key, sec = next(D.layouts)
check(Props.resolve(key, "pairA") == sec, "layout key resolves to its secondary")
check(Props.resolve(nil, "pairA") == sec and Props.secondaryOf("pairA") == sec, "pair memo keeps the secondary")

check(Props.treeTable({ outdoor = true, rse = true, frlgProps = "pallet_town" }) == nil, "no FRLG trees on RSE")
check(Props.treeTable({ indoor = true, frlgProps = "pallet_town" }) == nil, "no FRLG trees indoors")

local T = Props.treeTable({ outdoor = true, frlgProps = "pallet_town" })
check(T ~= nil, "pallet tree table")
check(T.part(0x01C) == 0 and T.part(0x01D) == 1 and T.part(0x024) == 2 and T.part(0x025) == 3, "wide tree parts")
check(T.part(0x005) == Props.SMALL, "bush is a small tree")
check(T.part(0x001) == -1, "plain grass is not a tree")
check(T.ground(0x00E) == 0x001 and T.ground(0x00F) == 0x001, "tree tips fall back to grass")
local i, fl = T.tuft(0x00D)
check(i ~= nil and fl == 0x001 and T.tuftMids()[i] == 0x00D, "tall grass is a tuft on grass")
check(T.tuft(0x004) ~= nil, "flowers are tufts")
local art = T.large(0x01C)
check(art == T.large(0x01D) and art.rowPx == 24 and art.crownY == 0, "wide tree art spans tip, body and base")

check(T.part(0x023) == Props.SMALL and T.ground(0x01B) ~= 0x01B, "small conifer stands, its crown cell is ground")

local F = Props.treeTable({ outdoor = true, frlgProps = "viridian_forest" })
check(F.part(0x2A0) == 0 and F.part(0x290) == 0 and F.part(0x2A4) == 3 and F.part(0x288) == -1, "forest canopy parts")
check(F.ground(0x288) ~= 0x288 and F.ground(0x298) ~= 0x298, "forest crown tops fall back to the floor")
local a0, a1, a2 = F.large(0x2A0), F.large(0x2A1), F.large(0x2A2)
check(a0 == a1 and a0 ~= a2 and a2.crownX == a0.crownX + 32 and a0.rowPx == 24, "three wide canopy with trunk row")
local cx, cy, tx, ty = F.small(0x005)
check(cy == Props.SMALL_Y and ty == Props.SMALL_GROUND_Y and cx == tx, "small crown slots")

local one = {}
for y = 1, 16 do one[y] = 0 end
one[5] = 2 ^ 7
local c = Props.coarse(one)
check(c[5] == 3 * 2 ^ 6 and c[6] == 3 * 2 ^ 6 and c[4] == 0, "coarse mask rounds to 2x2 blocks")

local S = D.sets.pallet_town
local signMid, post
for m, p in pairs(S.posts) do
  if p[1] == "sign" then signMid, post = m, p break end
end
check(signMid ~= nil, "pallet has a sign post")
local ground = post[2]
local bgr = { [0] = { [1] = 0x1111, [2] = 0x2222 } }
local function slot(fill)
  local t = {}
  for p = 0, 255 do t[#t + 1] = string.char(fill(p % 16, math.floor(p / 16))) end
  return table.concat(t)
end
local idx = string.rep("\0", 6) .. string.char(2, 0) .. string.rep("\0", 4) .. string.rep("\0", 4)
  .. slot(function() return 1 end)
  .. slot(function(x, y) return (x >= 5 and x <= 10 and y >= 3 and y <= 13) and 2 or 1 end)
local snap = { outdoor = true, frlgProps = "pallet_town", midToSlot = { [ground] = 0, [signMid] = 1 } }
local L = { width = 3, height = 3 }
function L:cellAt(x, y)
  return { mid = (x == 1 and y == 1) and signMid or ground, coll = 0 }
end
local recs, sig = Props.signs(snap, L, { idx = idx, bgr = bgr })
local r = recs and recs[1 * 256 + 1]
check(r ~= nil and r.kind == "sign" and r.ground == ground, "sign record synthesized from the post table")
check(r and r.rows[8] == (2 ^ 11 - 2 ^ 5) and r.rows[1] == 0, "sign mask is the board, ground cleared")
check(r and r.low and r.low[8] ~= 0, "low tier mask present")
check(type(sig) == "string" and sig:find(signMid .. "/" .. ground, 1, true) ~= nil, "sign signature lists the post")

local quads = 0
local function bound(tier)
  quads = 0
  local B = { snap = { signs = recs, treeTier = tier } }
  function B.inMap(x, y) return x >= 0 and y >= 0 and x < 3 and y < 3 end
  function B.tileUV() return 0, 0, 1, 1 end
  function B.metatileUV() return 0, 0, 1, 1 end
  function B.top() end
  function B.quad() quads = quads + 1 end
  local G = Signs.bind(B)
  G.standing(1, 1)
  return quads
end
local full, low = bound("full"), bound("stack")
check(full > 0 and low > 0 and low ~= full, "stack tier emits the coarse board")

local C = D.sets.celadon_city
check(C.posts[0x333] and C.posts[0x333][1] == "lamp" and C.heads[0x32B] and C.heads[0x323], "cycling road lamp is three cells")
local bar = function(x) return (x == 7 or x == 8) and 2 or 1 end
local g0, gh1, gh2 = C.posts[0x333][2], C.heads[0x32B], C.heads[0x323]
local idx3 = string.rep("\0", 6) .. string.char(4, 0) .. string.rep("\0", 4) .. string.rep("\0", 8)
  .. slot(function() return 1 end) .. slot(bar) .. slot(bar) .. slot(bar)
local m2s = { [g0] = 0, [gh1] = 0, [gh2] = 0, [0x333] = 1, [0x32B] = 2, [0x323] = 3 }
local snap3 = { outdoor = true, frlgProps = "celadon_city", midToSlot = m2s }
local L3 = { width = 3, height = 4 }
local col = { [1] = 0x323, [2] = 0x32B, [3] = 0x333 }
function L3:cellAt(x, y)
  return { mid = (x == 1 and col[y]) or g0, coll = 0 }
end
local recs3 = Props.signs(snap3, L3, { idx = idx3, bgr = bgr })
local lamp = recs3 and recs3[3 * 256 + 1]
check(lamp and lamp.head and lamp.head2 and lamp.head2Ground == gh2, "lamp record carries two heads")
local B3 = { snap = { signs = recs3, treeTier = "full" } }
function B3.inMap(x, y) return x >= 0 and y >= 0 and x < 3 and y < 4 end
function B3.tileUV() return 0, 0, 1, 1 end
function B3.metatileUV() return 0, 0, 1, 1 end
function B3.top() end
local tall, low3 = 0, 0
function B3.quad(x1, y1) tall = math.max(tall, y1 or 0) end
local G3 = Signs.bind(B3)
G3.standing(1, 3)
check(tall > 2, "lamp board rises three cells")
check(G3.headGround(1, 1) == gh2 and G3.headGround(1, 2) == gh1, "ground under both lamp heads")
B3.snap.treeTier = "stack"
function B3.quad() low3 = low3 + 1 end
Signs.bind(B3).standing(1, 3)
check(low3 > 0, "lamp stands on the stack tier")

local P = D.sets.pallet_town
check(P.fences[0x0E7] and P.fences[0x0E6] and P.fences[0x284] and not P.posts[0x0E7] and not P.posts[0x284],
  "fences live in the fence table, not the board posts")
for sec, set in pairs(D.sets) do
  for m, f in pairs(set.fences) do
    if not D.families[f[1]] then check(false, sec .. " fence family " .. f[1]) end
    if set.posts[m] then check(false, sec .. " fence is also a post") end
  end
end
local grid = {
  { 0x0EC, 0x0E7, 0x0ED, 0 },
  { 0x0F4, 0, 0x0F5, 0 },
  { 0x0FC, 0x0E7, 0x0FD, 0x0E7 },
}
local gf = P.fences[0x0E7][4]
local Lf = { width = 4, height = 3 }
function Lf:cellAt(x, y)
  local m = grid[y + 1][x + 1]
  return { mid = m ~= 0 and m or gf, coll = 0 }
end
local fr = Props.signs({ outdoor = true, frlgProps = "pallet_town", midToSlot = { [gf] = 0 } }, Lf,
  { idx = idx, bgr = bgr })
local function rf(x, y) return fr and fr[y * 256 + x] and fr[y * 256 + x].fence end
local Fn = V.gen3("Fences")
local N, E, S, W = Fn.N, Fn.E, Fn.S, Fn.W
check(rf(0, 0) and rf(0, 0).arms == E + S and rf(1, 0).arms == E + W and rf(2, 0).arms == S + W,
  "top row turns at both corners")
check(rf(0, 1) and rf(0, 1).arms == N + S and rf(2, 1).arms == N + S, "north-south sides join the corners")
check(rf(0, 2).arms == N + E and rf(2, 2).arms == N + E + W and rf(3, 2).arms == W, "bottom row runs on and ends")
local function countPart(parts, what)
  local n = 0
  for _, p in ipairs(parts) do if p[8] == what then n = n + 1 end end
  return n
end
local corner = rf(0, 0).parts
local hub = corner[1]
check(hub[1] == "box" and hub[2] == 1 and hub[3] == 7 and hub[6] == 9 and hub[7] == 15, "corner has one square post on both lines")
local eRail, sRail
for _, p in ipairs(corner) do
  if p[8] == 1 and not p[9] then eRail = p end
  if p[8] == 1 and p[9] then sRail = p end
end
check(eRail and eRail[2] == 4 and eRail[3] == 16 and sRail and sRail[6] == 12 and sRail[7] == 16,
  "corner rails run east and south from the shared post")
local side = rf(0, 1).parts
local along = 0
for _, p in ipairs(side) do
  if p[8] == "post" and p[7] - p[6] == D.families.metal.d and p[3] - p[2] == D.families.metal.d then along = along + 1 end
  if p[8] == 1 then check(p[9] and p[6] == 0 and p[7] == 16 and p[2] == 2 and p[3] == 6, "side rail spans the cell along z") end
end
check(along == 2 and countPart(side, "post") == 2, "side posts are slim, two per cell, rails show between")
local endParts = rf(3, 2).parts
check(endParts[1][8] == "post" and endParts[1][2] == 9 and endParts[1][3] == 15, "run end caps with a post")
local wq, hi, lo = 0, -1, 99
local Bf = { quad = function(x1, y1, z1, _, _, _, x2, y2, z2, _, _, _, x3, y3, z3, _, _, _, x4, y4, z4)
  wq = wq + 1
  for _, v in ipairs({ y1, y2, y3, y4 }) do hi, lo = math.max(hi, v), math.min(lo, v) end
end, metatileUV = function() return 0, 0, 1, 1 end }
Fn.emit(Bf, 0, 1, rf(0, 1))
check(wq > 0 and lo == 0 and hi > 0.5 and hi < 1, "side run emits standing geometry")
local logs = Fn.plan(D.families.log, N + S, 4)
check(logs[1] and logs[1][1] == "log", "log fences stand as logs")

local Ce = D.sets.cerulean_city
check(Ce.heads[0x160] and Ce.heads[0x161] and Ce.heads[0x2FA] and not Ce.floors[0x160] and Ce.floors[Ce.posts[0x168][2]],
  "gym sign and mailbox tops are heads, never ground extras")
local T = D.sets.sevii_islands_123
check(T.lumps[0x110] and T.lumps[0x110][1] == "sea" and T.lumps[0x344] and not T.posts[0x344],
  "sea rocks and boulders are lumps, not boards")
local Lm = V.gen3("Lumps")
local square = {}
for p = 0, 255 do
  local px, py = p % 16, math.floor(p / 16)
  if px >= 2 and px <= 13 and py >= 2 and py <= 13 then square[p] = true end
end
local hs = Lm.heights({ [4] = square }, D.lumps.boulder)
local function hAt(px, py) return hs[(py + 1) * 18 + px + 1] end
check(hAt(0, 0) == 0 and hAt(2, 2) == D.lumps.boulder[1] and hAt(8, 8) > hAt(3, 3), "lump rises as a dome")
local lq, ly = 0, 0
Lm.emit({ metatileUV = function() return 0, 0, 1, 1 end, quad = function(_, y1, _, _, _, _, _, y2, _, _, _, _, _, y3)
  lq = lq + 1
  ly = math.max(ly, y1, y2, y3)
end }, 0, 0, { mid = 0x344, h = hs }, 1)
check(lq > 0 and ly > 0.5, "lump stands above the water line")
local Vf = D.sets.viridian_forest
local st = Vf.fences[0x2A6] and Vf.fences[0x2A6][5]
local stParts = st and Fn.stakes(D.families.log, st) or {}
local endSt = Vf.fences[0x0F2] and Vf.fences[0x0F2][5]
local endParts = endSt and Fn.stakes(D.families.log, endSt) or {}
local logTall = D.families.log.foot - D.families.log.top
check(#stParts == 3 and stParts[3][5] == logTall and #endParts == 3 and endParts[1][5] == logTall
  and #Vf.fences[0x28B][5] == 0, "gate columns are stacked log stumps, not one tall pole")
local Ip = D.sets.indigo_plateau
local _, drum = Fn.drum(0x2C7)
local shaft = drum[2]
check(Ip.posts[0x2C7][1] == "drum" and shaft and shaft[1] == "log" and shaft[4] > 5 and shaft[5] >= 24,
  "plateau bollards are tall round pillars")
check(Ip.posts[0x29F][1] == "bust" and Props.SOLID.bust >= 12, "plateau statues are busts")
local sq, stop = 0, 0
Fn.bust({ metatileUV = function() return 0, 0, 1, 1 end, quad = function(_, y1, _, _, _, _, _, y2, _, _, _, _, _, y3)
  sq = sq + 1
  stop = math.max(stop, y1, y2, y3)
end }, 0, 0, { body = 0x29F, head = 0x2B6, mask = { 0x0180, 0x03C0, 0x07E0, 0x0FF0, 0x0FF0, 0x0FF0, 0x0FF0,
  0x07E0, 0x07E0, 0x0FF0, 0x1FF8, 0x1FF8, 0x1FF8, 0x1FF8, 0x1FF8, 0x1FF8 } })
check(sq >= 30 and stop > 1.75, "bust has a plinth and a rounded figure on top")
local flat = 0
Fn.bust({ metatileUV = function() return 0, 0, 1, 1 end, quad = function() flat = flat + 1 end },
  0, 0, { body = 0x29F, head = 0x2B6 })
check(flat < sq, "bust without a figure mask is only the plinth")
check(D.sets.vermilion_city.posts[0x29F][1] == "tower" and D.sets.vermilion_city.heads[0x28F],
  "harbor towers stand as three-cell posts")
check(Props.SOLID and Props.SOLID.tower >= 8 and Props.SOLID.statue >= 12, "towers and statues are thick")
check(D.sets.vermilion_city.fences[0x0D6] and D.sets.vermilion_city.fences[0x0D7], "fence under tree tips is a fence")
check(C.arms[0x324][1] == -1 and C.arms[0x32C][1] == 1 and C.joins[0x323] == "N" and C.joins[0x333] == "S",
  "cycling road lamp arms and fence joins")
m2s[0x324] = 2
local colA = { [0] = 0x0F5, [1] = 0x323, [2] = 0x32B, [3] = 0x333, [4] = 0x0F5 }
local La = { width = 3, height = 5 }
function La:cellAt(x, y)
  if x == 2 and y == 1 then return { mid = 0x324, coll = 0 } end
  return { mid = (x == 1 and colA[y]) or g0, coll = 0 }
end
local ra = Props.signs({ outdoor = true, frlgProps = "celadon_city", midToSlot = m2s }, La, { idx = idx3, bgr = bgr })
local arm = ra and ra[1 * 256 + 2]
check(arm and arm.kind == "arm" and arm.arm.wz == 3 and arm.arm.baseY == 2, "lamp head stands on the pole top")
check(ra and ra[1].fence and ra[1].fence.arms == S and ra[4 * 256 + 1].fence.arms == N, "fence runs into the lamp")
local road = Props.signs({mapId="FR_ROUTE_17",outdoor=true,frlgProps="celadon_city",midToSlot=m2s},La,{idx=idx3,bgr=bgr})
check(road[1].fence.arms == N+S and road[4*256+1].fence.arms == N+S, "both Cycling Road seams")
local first,last = 5,0
B3.snap.signs = road
function B3.quad(x,y,z)
  if y > 0 and y < 1 and x > 1.5 then first,last = math.min(first,z),math.max(last,z) end
end
Signs.bind(B3).standing(1,3)
check(first == 1 and last == 4, "rail spans all three lamp cells")
check(Props.THICK and Props.THICK.sign <= 2 and Props.THICK.mailbox >= 8, "signs are thin boards like Emerald, mailboxes stay boxy")
check(logs[1][5] <= 8, "log posts are short stumps")
local nsRail
for _, p in ipairs(Fn.plan(D.families.metal, N + S, 12)) do
  if p[9] and p[8] ~= "post" then nsRail = p end
end
check(nsRail and nsRail[3] - nsRail[2] >= 4 and nsRail[5] >= 10 and nsRail[6] == 0 and nsRail[7] == 16,
  "north-south metal rail is a full-length bar at post height")
check(Ce.posts[0x169][1] == "roundbox", "mailbox is a round box")
local mq, mtop = 0, 0
Fn.mailbox({ metatileUV = function() return 0, 0, 1, 1 end, quad = function(_, y1, _, _, _, _, _, y2, _, _, _, _, _, y3)
  mq = mq + 1
  mtop = math.max(mtop, y1, y2, y3)
end }, 0, 0, { body = 0x169, head = 0x161 })
check(mq > 12 and mtop > 1, "mailbox has an arched top above its body")

local function dump(v, out)
  out = out or {}
  if type(v) ~= "table" then
    out[#out + 1] = type(v) == "number" and ("%.17g"):format(v) or tostring(v)
    return out
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    if type(a) ~= type(b) then return type(a) < type(b) end
    return a < b
  end)
  out[#out + 1] = "{"
  for _, k in ipairs(keys) do
    dump(k, out)
    out[#out + 1] = "="
    dump(v[k], out)
    out[#out + 1] = ","
  end
  out[#out + 1] = "}"
  return out
end
local function same(a, b) return table.concat(dump(a)) == table.concat(dump(b)) end

local wide = { width = 24, height = 4 }
local wideCells = {}
for y = 0, wide.height - 1 do
  for x = 0, wide.width - 1 do
    wideCells[y * wide.width + x] = { mid = (x % 2 == 1 and col[y]) or g0, coll = 0 }
  end
end
function wide:cellAt(x, y)
  return wideCells[y * self.width + x]
end
local m2sW = {}
for k, v in pairs(m2s) do m2sW[k] = v end
local function wideSnap() return { outdoor = true, frlgProps = "celadon_city", midToSlot = m2sW } end
local plain, plainSig = Props.signs(wideSnap(), wide, { idx = idx3, bgr = bgr })
local hashed = { idx = idx3, bgr = bgr, hash = "props-test-art" }
local jitOn = jit and jit.status()
if jit then
  jit.flush()
  jit.off()
end
collectgarbage("collect")
collectgarbage("stop")
local k0 = collectgarbage("count")
local first, firstSig = Props.signs(wideSnap(), wide, hashed)
local k1 = collectgarbage("count")
local second, secondSig = Props.signs(wideSnap(), wide, hashed)
local k2 = collectgarbage("count")
collectgarbage("restart")
if jitOn then jit.on() end
check(first and same(first, plain) and firstSig == plainSig, "memoised signs equal the fresh build")
check(second and same(second, plain) and secondSig == plainSig, "second build from the memo is unchanged")
check(k2 - k1 < (k1 - k0) / 4, ("second build allocates under a quarter of the first (%.1f KB against %.1f KB)")
  :format(k2 - k1, k1 - k0))
local moved = {}
for k, v in pairs(m2sW) do moved[k] = v end
moved[0x333] = 0
local fresh = Props.signs({ outdoor = true, frlgProps = "celadon_city", midToSlot = moved }, wide, { idx = idx3, bgr = bgr })
local reuse = Props.signs({ outdoor = true, frlgProps = "celadon_city", midToSlot = moved }, wide, hashed)
check(same(fresh, reuse) and not same(fresh, plain), "a new slot table drops the memo")

local Lv = D.sets.lavender_town
local pierSign, pierGround = 0x002, Lv.posts[0x002][2]
local pier = { [0] = { 0x12B, 0x12B, 0x12B }, { 0x2F0, pierSign, 0x2F1 }, { 0x301, 0x301, 0x301 } }
local bgrP = { [0] = { [1] = 0x1111, [2] = 0x2222, [3] = 0x3333, [4] = 0x4444 } }
local idxP = string.rep("\0", 6) .. string.char(4, 0) .. string.rep("\0", 4) .. string.rep("\0", 8)
  .. slot(function() return 1 end) .. slot(function() return 2 end) .. slot(function() return 3 end)
  .. slot(function(x, y) return (x >= 5 and x <= 10 and y >= 3 and y <= 13) and 4 or 2 end)
local m2sP = { [pierGround] = 0, [0x2F0] = 1, [0x2F1] = 1, [0x301] = 1, [0x12B] = 2, [pierSign] = 3, [0x008] = 0 }
local Lp = { width = 3, height = 3 }
function Lp:cellAt(x, y) return { mid = pier[y][x + 1], coll = 0 } end
local pr = Props.signs({ outdoor = true, frlgProps = "lavender_town", midToSlot = m2sP, water = { [0x12B] = true } },
  Lp, { idx = idxP, bgr = bgrP })
local ps = pr and pr[1 * 256 + 1]
check(ps and ps.kind == "sign" and ps.ground == 0x2F1, "pier sign stands on the deck, not grass")
local lawn = { [0] = { 0x008, 0x008, 0x008 }, { 0x008, pierSign, 0x2F1 }, { 0x301, 0x301, 0x301 } }
function Lp:cellAt(x, y) return { mid = lawn[y][x + 1], coll = 0 } end
local lr = Props.signs({ outdoor = true, frlgProps = "lavender_town", midToSlot = m2sP, water = {} },
  Lp, { idx = idxP, bgr = bgrP })
check(lr and lr[1 * 256 + 1] and lr[1 * 256 + 1].ground == pierGround, "sign beside grass keeps its grass ground")
local pierEnd = { [0] = { 0x2F3, 0x2F5, 0x12B }, { 0x2F0, pierSign, 0x12B }, { 0x2F8, 0x2FA, 0x12B } }
local m2sC = {}
for k, v in pairs(m2sP) do m2sC[k] = v end
for _, m in ipairs({ 0x2F2, 0x2F3, 0x2F5, 0x2F8, 0x2FA }) do m2sC[m] = 1 end
function Lp:cellAt(x, y) return { mid = pierEnd[y][x + 1], coll = 0 } end
local cr = Props.signs({ outdoor = true, frlgProps = "lavender_town", midToSlot = m2sC, water = { [0x12B] = true } },
  Lp, { idx = idxP, bgr = bgrP })
check(cr and cr[1 * 256 + 1] and cr[1 * 256 + 1].ground == 0x2F2, "pier corner sign takes the corner piece its 2x2 blocks imply")
m2sC[0x2F2] = nil
local cn = Props.signs({ outdoor = true, frlgProps = "lavender_town", midToSlot = m2sC, water = { [0x12B] = true } },
  Lp, { idx = idxP, bgr = bgrP })
check(cn and cn[1 * 256 + 1] and cn[1 * 256 + 1].ground == 0x2F0, "an implied piece with no art falls back to the plurality neighbour")

local ring = Props.clearFlood(5, 5, function(x, y) return x == 0 or y == 0 or x == 4 or y == 4 or (x == 2 and y == 1) end)
local cleared = 0
for _ in pairs(ring) do cleared = cleared + 1 end
check(cleared == 17 and ring[1 * 5 + 2] and not ring[2 * 5 + 2], "flood clears the border and what touches it")
print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
