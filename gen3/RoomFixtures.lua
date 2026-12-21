local Rooms = {}
local layouts = {}

local backRows = {
  ["50748b81d0e227b53dd0afb0123c0b8d"] = 3,
  ["a66e142e3e6c81c4ba96702ef8c8c65a"] = 3,
  ["c4e9c34c4213a43d9dc635e2160882b3"] = 3,
  ["5f71343cc2bf1e8b3ce04d3443979f17"] = 2,
  ["a19d4c61c7a759f384ed930a00c4b68b"] = 2,
  ["eccceeb5dec240be01f73edbde4323d4"] = 2,
  ["8a80d265663da1486926b8bf9492a419"] = 2,
  ["de530e336c09e6a9c4cc9293b5e866d6"] = 2,
  ["254cb59c5d4a01c0319eb6a390258863"] = 2,
  ["09bb48f04a05b1eecf5bb587834bdaaf"] = 2,
}

local hoenn = {
  RUSTBORO_CITY_GYM = 2, RUSTBORO_CITY_FLAT1_2F = 2,
  MOSSDEEP_CITY_GYM = 2, MOSSDEEP_CITY_GAME_CORNER_1F = 2,
  MAUVILLE_CITY_GYM = 1, LAVARIDGE_TOWN_GYM_1F = 1, LAVARIDGE_TOWN_GYM_B1F = 1,
  LILYCOVE_CITY_DEPARTMENT_STORE_ELEVATOR = 2, LILYCOVE_CITY_CONTEST_LOBBY = 2,
  EVER_GRANDE_CITY_CHAMPIONS_ROOM = 3, EVER_GRANDE_CITY_POKEMON_LEAGUE = 2,
  BATTLE_TOWER_LOBBY = 2, BATTLE_TOWER_ELEVATOR = 2,
  SLATEPORT_CITY_OCEANIC_MUSEUM_1F = 2, SLATEPORT_CITY_OCEANIC_MUSEUM_2F = 2,
}

function Rooms.panelEdges(B)
  local snap = B.snap
  local height = backRows[snap.key]
  local void
  if snap.rse then
    if snap.models then return end
    local id = (snap.mapId or ""):gsub("^%u%u_", "")
    if id == "PETALBURG_CITY_GYM" then
      -- src/field_specials.c:597
      return function(x, y)
        if x >= 0 and x < snap.W then return y - y % 13 + 2 end
      end, 2
    end
    height = hoenn[id]
    if id:match("_POKEMON_CENTER_2F$") or id:match("^ROUTE110_TRICK_HOUSE_PUZZLE%d$") then height = 2 end
    if id:match("^MT_PYRE_%dF$") then height, void = 2, 0x201 end
    if id:match("^TRAINER_HILL_%dF$") then height, void = 2, 0x208 end
    if id == "BATTLE_FRONTIER_RANKING_HALL" then height, void = 3, 1 end
  end
  if not height then return end
  local edge = {}
  for x = 0, snap.W - 1 do
    local y = 0
    while void and y < snap.H and B.midAt(x, y) == void do y = y + 1 end
    if y + height <= snap.H then edge[x] = y + height end
  end
  return function(x) return edge[x] end, height
end

function Rooms.panelUV(B, x, y)
  if (x == 4 or x == 10) and y < 2 and (B.snap.mapId or ""):match("_TRAINER_HILL_%dF$") then
    return B.tileUV(0, y)
  end
  if y == 1 then
    if B.snap.key == "8a80d265663da1486926b8bf9492a419" and x == 5 then return B.tileUV(4, y) end
    if B.snap.key == "09bb48f04a05b1eecf5bb587834bdaaf" and (x == 2 or x == 7) then return B.tileUV(3, y) end
  end
  return B.tileUV(x, y)
end

local function room(keys)
  local rules = {}
  for key in keys:gmatch("%x+") do layouts[key] = rules end
  local function pair(height, floor, crown, base, alternate)
    rules[crown] = { height = 0, below = base, floor = floor }
    if alternate then rules[alternate] = rules[crown] end
    rules[base] = { height = height / 16, above = crown, alternate = alternate }
    return rules[base]
  end
  local function add(height, split, ...)
    local rule = height == 0 and { height = 0, floor = split } or { height = height / 16, split = split / 16 }
    for i = 1, select("#", ...) do rules[select(i, ...)] = rule end
  end
  return add, pair
end

local function gym(key, crown, base, floor, alternate)
  local add, pair = room(key)
  local pedestal = pair(21, floor, crown, base, alternate)
  pedestal.ball = true
  return add
end

local rustboro = gym("e013a368433c8a7b9590d3b471a1f8e5", 0x211, 0x219, 0x208)
rustboro(9, 16, 0x228, 0x229, 0x22a,
  0x22b, 0x231, 0x233, 0x234, 0x235, 0x230)
rustboro(9, 6, 0x21e, 0x21f, 0x22c, 0x22e)
rustboro(0, 0x208, 0x220, 0x221, 0x222, 0x223, 0x226, 0x227, 0x22d, 0x236)
rustboro(18, 3, 0x202, 0x203, 0x204, 0x205, 0x20e, 0x20f)
local dewford = gym("94bf9f94c4ac4099706708dc6f66a734", 0x205, 0x20d, 0x201)
dewford(8, 8, 0x208, 0x209, 0x212, 0x213, 0x214)
local lavaridge = gym("2d66d770ab321159d372fad1a21980a7", 0x20d, 0x215, 0x202)
lavaridge(8, 6, 0x208, 0x20e, 0x20f, 0x211, 0x219)
local basement = room("05b2991eac45a6c5469bbbeb216031e9")
basement(8, 6, 0x208, 0x209, 0x20e, 0x20f, 0x211, 0x219, 0x221, 0x229)
gym("bd535f122152055bad28bd6e8425a20b", 0x240, 0x248, 0x201)
local mauville = gym("9a4da7ef1157dd4824cebcd3e8b72dfd", 0x20a, 0x212, 0x201)
mauville(8, 5, 0x213, 0x214, 0x215, 0x21b, 0x21c, 0x21d)
local fortree = gym("f5d9c4002b0addc0127e8f1b9c2382b0", 0x22e, 0x22f, 0x202, 0x227)
fortree(8, 16, 0x218, 0x220, 0x228)
fortree(8, 10, 0x219, 0x210, 0x211, 0x229)
local mossdeep = gym("f1f71f6eff236303deebe65a78a9d858", 0x23c, 0x244, 0x210)
mossdeep(8, 10, 0x217, 0x218, 0x219, 0x21a, 0x21b, 0x21c, 0x21f, 0x223, 0x224, 0x225, 0x228, 0x230)
local sootopolis = gym("96f5088512fdd9de7dd3fa0527ac0c04", 0x217, 0x21f, 0x23e)
sootopolis(9, 6, 0x241, 0x242, 0x243, 0x244, 0x248, 0x249, 0x24a, 0x24c, 0x24d)
local tower, towerPair = room("3f5998614d51f4c21b6cf0ef9329d759")
tower(11, 16, 0x210)
towerPair(11, 0x200, 0x20a, 0x212)
towerPair(11, 0x200, 0x20b, 0x213, 0x282)
towerPair(11, 0x200, 0x20c, 0x214)
tower(21, 5, 0x218, 0x219)
tower(10, 5, 0x220, 0x221)
tower(16, 3, 0x211, 0x208, 0x226, 0x227, 0x20e)
tower(21, 1, 0x004)
local elevator = room("9fb50d6efe906db33cb9ac33f49f65aa e583f690fbce6ce3ab360475e6a753ac")
elevator(16, 3, 0x270, 0x271, 0x272)
local center = room("797778b3addf9abb41c74233de12f80d 62790006c432cb614949837cf6a67c24 f7c87192ee8c8d093aa133500e050f87")
center(7, 16, 0x23d, 0x23e)
center(7, 10, 0x245, 0x246)
center(16, 4, 0x247, 0x24f, 0x257, 0x265, 0x25f, 0x24a, 0x24b, 0x252, 0x253)
center(21, 1, 0x004)
center(11, 16, 0x22a, 0x22b, 0x25b)
center(10, 6, 0x270, 0x221)
local contest, contestPair = room("4e858ec12604cf7c2a0e2250e5d18207")
contest(10, 16, 0x2d0, 0x282)
contest(10, 6, 0x2d8, 0x28a)
contestPair(10, 0x260, 0x2d1, 0x2d9)
contestPair(10, 0x260, 0x29e, 0x2a6)
contestPair(10, 0x260, 0x2d7, 0x2df)
contestPair(10, 0x260, 0x2ae, 0x2b6)
contest(18, 4, 0x242, 0x243, 0x262, 0x263, 0x265, 0x2c9, 0x2cc, 0x254)
contest(21, 1, 0x004)
local museum = room("c315695ee980775f8b6def68c8fd1d7e a70f5ba01207f53b0fe93555dbf8de7c")
museum(12, 7, 0x228, 0x229, 0x230, 0x231, 0x238, 0x239, 0x240)
museum(10, 12, 0x248, 0x249, 0x255, 0x256, 0x233)
local flat = room("fc756c17755eb8e0cae01ef3af25b452 a27683c689f01fce066216d030be5be1")
flat(8, 16, 0x37e, 0x37f, 0x38e, 0x24a, 0x24b)
flat(8, 11, 0x386, 0x387, 0x38f, 0x252, 0x253)
flat(18, 4, 0x28e, 0x28f, 0x276, 0x277, 0x21e, 0x268, 0x349, 0x354, 0x355)
local devon = room("1f8cff5133afef2fc54a1ee57503b97e")
local boardroom = room("fe06d204c09a50699e0b67707cc085e8")
devon(8, 16, 0x3a5, 0x3a6)
devon(8, 7, 0x3ad, 0x3ae)
devon(0, 0x380, 0x3a3, 0x3a4)
devon(8, 9, 0x3ab, 0x3ac)
boardroom(0, 0x380, 0x3b8, 0x3b9, 0x3ba, 0x3be, 0x3c6, 0x3bf)
boardroom(8, 16, 0x3c0, 0x3c1, 0x3c2, 0x3bb, 0x3bc, 0x3bd)
boardroom(8, 13, 0x3c3, 0x3c4, 0x3c5)

local trick = room([[fb57637f01cad258ef3fe135786c59de f8052a8f2c4c65dcd512271918037eea
 a03ef4072866c931197b51493a149af9 07be1289f25987ee82c876e7f4dc662e e2e16a6729be98e574270e77d7566084
 f5318bef73ab7d8a42cb7d94bf1eceb9 13bf57085c6d9e72287bfad4dbd1e72a fa477d78e24d3e26ee23fe533a4923b9]])
trick(9, 13, 0x214, 0x215, 0x26c)
trick(7, 6, 0x209, 0x20a, 0x20c, 0x20d, 0x20e, 0x223, 0x224, 0x225, 0x230, 0x231)

local ballProfile = { {0, 3}, {2, 5}, {5, 6}, {8, 5}, {10, 3}, {11, 0} }

local function gymBall(B, x, y, h, u, v, U, V)
  local previous
  for _, ring in ipairs(ballProfile) do
    local rise, radius = ring[1], ring[2]
    local points = {}
    for i = 1, 8 do
      local angle = i * math.pi / 4
      local dx, dz = radius * math.sin(angle), radius * math.cos(angle)
      local row = 6 + 0.6 * dz + 0.7 * (5 - rise)
      points[i] = { x + (8 + dx)/16, h + rise/16, y + (8 + dz)/16,
        u + (U-u) * (8 + dx * 0.9)/16, v + (V-v) * row/16, 1 }
    end
    if previous then
      for i = 1, 8 do
        local j = i % 8 + 1
        B.vquad(previous[i], previous[j], points[j], points[i])
      end
    end
    previous = points
  end
end

local towerFloors = {}
for key in ([[
  d81cb773452128730067b195418ce0ce 2d0d1667cfc04ee09215ad8910411af6 ddf06b6e8590afa403ccb61989290ed1
  689af5dcd51feb5cc1216df54b79fd98 befb0918662f5a7b02f992b2c9f933e0 dd8a31a422b34d1b20444479376e4d54
  ab1608726a2859517e1d96a32bd5a16e accae6c546135c29431d7509365ec3a6 2876afcf049c50e238d95e6af02d3ee9
  f12ffb05662460bd47851c98c7317f8f 3521eef8ec11cca84a09c1bf22ade256 f28ce516d9dbcdcaa7e902b418983db6
  32e5a4a3b2b7ab3b98550eb3fdac0b3d 04b044a366b560903a751e0a069930f7 d9691b34f1f85a46045bc5962db4eded
  07709cac57cbdb901b7790bb304de424 71264716ac5ffebb2be378b08d1196ee 6cf9d2e48c03da73037f6fff7046c3f2
  eb0c123c7b390e146ec96dbf892ca936 58be3f4c1b2794cba7eaca7bd401a139 b0423947e77289a5527499e2cc1cfa32
  28bb27fc58833bbf60607e4f02b1d5ff 5123e45676287e14a1017943df81e020 5f9347d3cf5319578c6a085dfa97114b
]]):gmatch("%x+") do towerFloors[key] = true end

local rim = { {5,1}, {11,1}, {15,5}, {15,11}, {11,15}, {5,15}, {1,11}, {1,5} }
local function towerPosts(B, top, quad)
  local a, b, c, d = B.metatileUV(0x2ee)
  local u, v, U, V = B.metatileUV(0x380)
  local du, dv = (U-u)/16, (V-v)/16
  local h = 11/16
  return function(x, y, left, north, right, south)
    local id = B.midAt(x, y)
    if id == 0x38a then
      top(x, y, 0, a, b, c, d, 1)
    elseif id == 0x382 then
      local cut, z = north + (south-north)*13/16, y+13/16
      quad(x,0,y,left,north,1, x+1,0,y,right,north,1, x+1,0,z,right,cut,1, x,0,z,left,cut,1)
      local edge = north + (south-north)*12.5/16
      quad(x,0,z,left,edge,1, x+1,0,z,right,edge,1, x+1,0,y+1,right,edge,1, x,0,y+1,left,edge,1)
    elseif id == 0x380 or id == 0x388 or id == 0x389 then
      top(x, y, 0, a, b, c, d, 1)
      local cap = {}
      for i, p in ipairs(rim) do
        local q = rim[i%8+1]
        local x0, z0, x1, z1 = x+p[1]/16, y+p[2]/16, x+q[1]/16, y+q[2]/16
        local l, r = u+du*(4+p[1]/2), u+du*(4+q[1]/2)
        local shade = 0.75 + (p[2]+q[2]-16)/80
        quad(x1,0,z1,r,v+15*dv,shade, x0,0,z0,l,v+15*dv,shade,
             x0,h,z0,l,v+4*dv,shade, x1,h,z1,r,v+4*dv,shade)
        cap[i] = {x0,h,z0,l,v+dv*p[2]/4,1}
      end
      B.vquad(cap[1], cap[2], cap[3], cap[8])
      B.vquad(cap[8], cap[3], cap[4], cap[7])
      B.vquad(cap[7], cap[4], cap[5], cap[6])
    else
      return false
    end
    return true
  end
end

local machines = {
  { 5, 1, 0x2aa }, { 3, 1, 0x2aa }, { 11, 9, 0x2aa }, { 2, 8, 0x2bd },
  { 5, 1, 0x222 }, { 1, 1, 0x222 }, { 2, 8, 0x303 },
}

function Rooms.machine(snap)
  if not (snap and snap.indoor and snap.mids) then return end
  local id = snap.mapId
  if not (id and (id == "SEVII_ONE_ISLAND_POKECENTER" or id:find("POKEMON_CENTER_1F$") or id:find("EVER_GRANDE_CITY_POKEMON_LEAGUE")
      or id:find("TRAINER_TOWER_LOBBY$") or id:find("TRAINER_HILL_ENTRANCE$"))) then return end
  for _, machine in ipairs(machines) do
    local x, y, m = machine[1], machine[2], machine[3]
    if x + 1 < snap.W and y + 1 < snap.H then
      local i = (y + snap.R) * snap.w + x + snap.R
      local a = snap.mids
      if a[i] == m and a[i+1] == m+1 and a[i+snap.w] == m+8 and a[i+snap.w+1] == m+9 then
        return x, y, m
      end
    end
  end
end

local function controls(B)
  local x, y, m = Rooms.machine(B.snap)
  if not x then return end
  local z, h = y + 1, 14/16
  for i = 0, 1 do
    local u, v, U, V = B.metatileUV(m + i)
    local function p(dx, dy, dz, s, t, shade)
      if m == 0x2aa then
        dx, s = (dx + 1 - i)/2, (s + 1 - i)/2
      end
      return { x+i+dx, h+dy/16, z+dz/16, u+(U-u)*s, v+(V-v)*t/16, shade }
    end
    local q = B.vquad
    if m == 0x2bd then
      q(p(0,0,0,0,5,1), p(1,0,0,1,5,1), p(1,0,12,1,16,1), p(0,0,12,0,16,1))
      local l, t, r, b = u, v, U, V
      u, v, U, V = B.metatileUV(m+i+8)
      q(p(0,0,12,0,0,1), p(1,0,12,1,0,1), p(1,0,22,1,10,1), p(0,0,22,0,10,1))
      q(p(0,-14,22,0,16,.9), p(1,-14,22,1,16,.9), p(1,0,22,1,10,.9), p(0,0,22,0,10,.9))
      local a, c = i == 0 and 0 or 22, i == 0 and 22 or 0
      q(p(i,-14,a,0,16,.7), p(i,-14,c,1,16,.7), p(i,0,c,1,11,.7), p(i,0,a,0,11,.7))
      u, v, U, V = l, t, r, b
    end
    q(p(0,0,3,0,7,1), p(1,0,3,1,7,1), p(1,5,3,1,2,1), p(0,5,3,0,2,1))
    q(p(0,5,0,0,2,1), p(1,5,0,1,2,1), p(1,5,3,1,4,1), p(0,5,3,0,4,1))
    q(p(1,0,0,1,7,.7), p(0,0,0,0,7,.7), p(0,5,0,0,2,.7), p(1,5,0,1,2,.7))
    local a, b = i == 0 and 0 or 3, i == 0 and 3 or 0
    q(p(i,0,a,.18,7,.8), p(i,0,b,.36,7,.8), p(i,5,b,.36,2,.8), p(i,5,a,.18,2,.8))
  end
end

local function giftTable(B, top, quad)
  local h = 8/16
  return function(x, y, u, v, U, V)
    if x < 4 or x > 7 or y < 3 or y > 4 then return false end
    local a, b, c, d = B.metatileUV(0x223)
    top(x, y, 0, a, b, c, d, 1)
    local back = y == 3
    local z = y + 6/16
    local f = z + (back and 1 or 0.5)
    local t = back and V or (v+V)/2
    quad(x,h,z,u,v,1, x+1,h,z,U,v,1, x+1,h,f,U,t,1, x,h,f,u,t,1)
    if back then
      local e = v+(V-v)/4
      quad(x+1,0,z,u,e,.6, x,0,z,U,e,.6, x,h,z,U,v,.6, x+1,h,z,u,v,.6)
    else
      quad(x,0,f,u,V,.9, x+1,0,f,U,V,.9, x+1,h,f,U,t,.9, x,h,f,u,t,.9)
    end
    if x == 4 or x == 7 then
      local l = x == 4 and x or x+1
      local r, s = x == 4 and u or U, x == 4 and u+(U-u)/4 or U-(U-u)/4
      if x == 7 then z, f = f, z end
      quad(l,0,z,s,v,.7, l,0,f,s,t,.7, l,h,f,r,t,.7, l,h,z,r,v,.7)
    end
    return true
  end
end

local function dojoScrolls(B, quad)
  return function(x, y, u, v, U, V)
    if y ~= 2 or x < 5 or x > 7 then return false end
    local a, b, c, d = B.metatileUV(B.midAt(x, 1))
    local z, h, cut = y+0.5/16, 10/16, v+(V-v)*10/16
    quad(x,h,z,a,d,1, x+1,h,z,c,d,1, x+1,h+1,z,c,b,1, x,h+1,z,a,b,1)
    if x == 6 then
      a, b, c, d = B.metatileUV(0x2c9)
      d = b+(d-b)*h
    else
      a, b, c, d = u, v, U, cut
    end
    quad(x,0,z,a,d,1, x+1,0,z,c,d,1, x+1,h,z,c,b,1, x,h,z,a,b,1)
    if x == 6 then h, cut = 0.5, (v+V)/2 end
    a, b, c, d = B.metatileUV(0x2c0)
    quad(x,0,y,a,b,1, x+1,0,y,c,b,1, x+1,0,y+h,c,b+(d-b)*h,1, x,0,y+h,a,b+(d-b)*h,1)
    quad(x,0,y+h,u,cut,1, x+1,0,y+h,U,cut,1, x+1,0,y+1,U,V,1, x,0,y+1,u,V,1)
    return true
  end
end

local function galley(B)
  local q = B.vquad
  local function plate(x, y, id, row)
    local u, v, U, V = B.metatileUV(id)
    local function p(dx, dz, h, t, shade)
      return {(x+dx)/16, h/16, (y+dz)/16, u+(U-u)*dx/16, v+(V-v)*(row+t)/16, shade}
    end
    local rim = {{6,0},{13,0},{16,3},{16,5},{13,8},{6,8},{4,6},{4,2}}
    local cap = {}
    for i, a in ipairs(rim) do
      local b = rim[i%8+1]
      cap[i] = p(a[1],a[2],10,a[2],1)
      q(p(b[1],b[2],8,8,.76), p(a[1],a[2],8,8,.76),
        p(a[1],a[2],10,6,1), p(b[1],b[2],10,6,1))
    end
    q(cap[1],cap[2],cap[3],cap[8])
    q(cap[8],cap[3],cap[4],cap[7])
    q(cap[7],cap[4],cap[5],cap[6])
  end
  for _, x in ipairs({48,112,176}) do
    for _, y in ipairs(x == 48 and {80,96} or x == 112 and {64,80,112} or {64,80}) do
      plate(x,y+8,0x2d4,0)
      plate(x,y+16,0x2d4,8)
    end
  end
  for x = 96,144,16 do plate(x,184,0x2f2,0) end
  for _, x in ipairs({64,192}) do
    for side = -1, 1, 2 do
      local u, v, U, V = B.metatileUV(side == -1 and 0x2d2 or 0x2d3)
      local function p(dx, h, z, s, t, shade)
        local a = side == -1 and 16-s or s
        return {(x+dx*side)/16,h/16,z/16,u+(U-u)*a/16,v+(V-v)*t/16,shade}
      end
      local function block(w, z, f, low, high, t, b)
        q(p(0,high,z,0,t,1),p(w,high,z,w,t,1),p(w,high,f,w,b,1),p(0,high,f,0,b,1))
        q(p(0,low,f,0,b,.88),p(w,low,f,w,b,.88),p(w,high,f,w,t,.88),p(0,high,f,0,t,.88))
        q(p(w,low,z,0,b,.72),p(w,low,f,w,b,.72),p(w,high,f,w,t,.72),p(w,high,z,0,t,.72))
      end
      q(p(0,8.25,132,5,12,1),p(2,8.25,132,7,12,1),p(2,8.25,136,7,16,1),p(0,8.25,136,5,16,1))
      block(4,128,132,8,10,8,12)
      block(2,129,132,10,13,10,14)
      block(2,129,136,13,15,9,15)
    end
  end
end

local stores = {
  ["35d1f866f609cad50e50233e07e0218d"] = 2,
  ["5560bdd1a3f524dbc9864fbf09051692"] = 3,
  ["4a684687f4b315816a174bc79e459038"] = 4,
  ["2a841fce77ac4f6a62dcd10c4b7fa231"] = 5,
}

function Rooms.shop(key, place)
  if key == "987676ec31ae0a36652ddbcdeb0ce305" then
    return place.index == 1 or place.index >= 3 and place.index <= 5
  end
  local floor = stores[key]
  if not floor then return false end
  if floor == 3 then return place.index == 5 or place.index == 6 end
  if place.y == 5 and place.x >= 10 then return true end
  if floor == 4 and (place.index == 9 or place.index == 10) then return true end
  if floor == 5 and (place.index == 7 or place.index == 18) then return true end
  return floor == 2 and (place.index == 21 or place.index == 22)
end

local function storeFloor(B, top)
  return function(x,y)
    local m = B.midAt(x,y)
    if not m or not (m >= 0x2f8 and m <= 0x2fa or m >= 0x308 and m <= 0x30a
        or m == 0x303 or m == 0x317 or m == 0x318 or m == 0x319 or m == 0x310 or m == 0x311) then return false end
    local a,b,c,d = B.metatileUV(0x2c0)
    top(x,y,0,a,b,c,d,1)
    return true
  end
end

function Rooms.mart(B, place, pw, ph)
  local q = B.vquad
  local function panel(x, y, w, h, l, r, z, f, low, high, shade)
    local a, b, c, d = B.metatileUV(B.midAt(math.floor(x/16),math.floor(y/16)))
    local function p(dx, height, depth, s, t)
      return {dx/16,height/16,depth/16,a+(c-a)*(x%16+s)/16,b+(d-b)*(y%16+t)/16,shade}
    end
    q(p(l,high,z,0,0),p(r,high,z,w,0),p(r,low,f,w,h),p(l,low,f,0,h))
  end
  local function strip(x, y, w, h, z, f, low, high, shade)
    local stop = y+h
    while y < stop do
      local rows = math.min(stop-y,16-y%16)
      local t = rows/(stop-y)
      local depth, height = z+(f-z)*t, high+(low-high)*t
      panel(x,y,w,rows,x,x+w,z,depth,height,high,shade)
      y, z, high = y+rows, depth, height
    end
  end
  local function side(x,z,f,back,front,low,source,row)
    local a,b,c,d = B.metatileUV(B.midAt(source,row))
    local function p(h,depth,s,t)
      return {x/16,h/16,depth/16,a+(c-a)*s/16,b+(d-b)*t/16,.76}
    end
    q(p(low,z,2,14),p(low,f,14,14),p(front,f,14,8),p(back,z,2,8))
  end
  if stores[B.snap.key] == 3 then
    local y = place.y*16
    for x = 0,96,16 do
      panel(48,y+16,16,7,x,x+16,y+16,y+32,8,8,1)
      strip(x,y+24,16,8,y+32,y+32,0,8,.94)
    end
    for _, x in ipairs({0,112}) do side(x,y+16,y+32,8,8,0,3,place.y+1) end
    for _, x in ipairs({16,64}) do
      strip(x+16,y+8,16,5,y+16,y+23,19,19,1)
      strip(x+16,y+13,16,11,y+23,y+23,8,19,1)
      for _, edge in ipairs({x+16,x+32}) do side(edge,y+16,y+23,19,19,8,2,place.y+1) end
      strip(x+2,y+9,12,10,y+17,y+27,12,12,1)
      strip(x+2,y+19,12,3,y+27,y+27,8,12,.92)
      for _, edge in ipairs({x+2,x+14}) do side(edge,y+17,y+27,12,12,8,3,place.y+1) end
      strip(x,y+19,8,5,y+27,y+32,10,10,1)
      strip(x,y+22,8,2,y+32,y+32,8,10,.86)
    end
    if place.y == 7 then
      for x = 176,192,16 do
        strip(x,73,16,5,80,96,26,26,1)
        strip(x,78,16,26,96,96,0,26,.95)
        panel(48,96,16,16,x,x+16,96,112,.75,.75,1)
      end
      side(176,80,96,26,26,0,11,5)
    end
    return
  end
  local floor = stores[B.snap.key]
  if floor and place.y == 5 then
    local x = place.x*16
    strip(x,71,16,6,80,96,19,19,1)
    strip(x,77,16,19,96,96,0,19,.95)
    if x == 160 then side(x,80,96,19,19,0,10,5) end
    return
  elseif floor == 2 then
    for x = place.x*16, place.x*16+16,16 do
      strip(x,189,16,36,192,226,10,10,1)
      strip(x,225,16,5,226,240,9,10,1)
      strip(x,230,16,10,240,240,0,9,.94)
    end
    for _, x in ipairs({place.x*16,place.x*16+32}) do side(x,192,240,10,9,0,place.x,14) end
    return
  elseif floor == 4 or floor == 5 then
    local y, corner = floor == 4 and 192 or 128, floor == 4 and 112 or 32
    if place.x == 0 then
      for x = 0,corner-16,16 do
        strip(x,y-5,16,13,y,y+16,8,8,1)
        strip(x,y+8,16,8,y+16,y+16,0,8,.95)
      end
    else
      local z = floor == 4 and y or y-32
      local f = floor == 4 and y+48 or y+16
      if floor == 5 then
        strip(corner,83,16,13,96,109,12,17,1)
        strip(corner,96,16,6,109,109,8,12,.92)
        strip(corner,102,16,34,109,f,8,8,1)
        for _, edge in ipairs({32,48}) do side(edge,96,109,17,12,8,2,6) end
      else
        strip(corner,z-5,16,f-z-3,z,f,8,8,1)
      end
      strip(corner,f-8,16,8,f,f,0,8,.95)
      side(corner+16,z,f,8,8,0,1,y/16)
    end
    return
  end
  if place.x == 0 then
    for x = 0,32,16 do
      if x == 16 then
        local function card(s,t)
          return {s/16,9/16,t/16,(place.ox+s)/pw,(place.oy+37+(t-64)*11/16)/ph,1}
        end
        B.sink = B.sinks.vox
        q(card(16,64),card(32,64),card(32,80),card(16,80))
        B.sink = B.sinks.body
      else
        strip(x,60,16,11,64,80,9,9,1)
      end
      strip(x,71,16,9,80,80,0,9,.94)
    end
    strip(48,24,16,3,32,35,9,9,1)
    strip(48,46,16,2,35,49,9,9,1)
    strip(48,48,16,23,49,80,9,9,1)
    side(64,32,80,9,9,0,3,4)
    side(48,32,64,9,9,0,3,4)
    for _, x in ipairs({48,64}) do side(x,35,49,18,13,9,3,4) end
    strip(48,71,16,9,80,80,0,9,.94)
    strip(48,27,16,13,35,49,13,18,1)
    strip(48,40,16,6,49,49,9,13,.92)
  else
    local x = place.x*16
    for _, edge in ipairs({x,x+16}) do
      if edge ~= 128 then
        side(edge,64,98,14,14,0,7,6)
        side(edge,98,112,14,9,0,7,6)
      end
    end
    strip(x,61,16,36,64,98,14,14,1)
    strip(x,97,16,5,98,112,9,14,1)
    strip(x,102,16,10,112,112,0,9,.94)
  end
end

local offices = {}
for key in ([[
  84f5a9529c392c0c5027ca0f96890eae f57cfc7f1b9a73c6378c11495e5906e0 6d13bd526c162df85d797b531c798300
  d6a202ded749291bb8f3b88c0384ec25 9f36ba2a886f439a704b81960af05118 62b4f7cccf9f336f43f75844c7512dc5
  0e35442d0285c7c71ea62bc8a0f5987b 9788fa8a5dd0ba2610f7ee2aee1d074e
]]):gmatch("%x+") do offices[key] = true end

local hideouts = {
  d417beaf203ad95d234af91ec971de78 = {{3,15,3,2},{4,24,6,2},{4,29,6,2}},
  ["16275565ffbc7c80213c9fea4db3181a"] = {{18,6,3,1},{3,13,3,2},{5,22,6,2}},
}

local function panels(B, x, y)
  return function(mid,u,v,w,h,l,r,z,f,high,low,shade,side)
    local a,b,c,d = B.metatileUV(mid)
    local function point(dx,dy,dz,s,t)
      return {x+dx/16,dy/16,y+dz/16,a+(c-a)*s/16,b+(d-b)*t/16,shade or 1}
    end
    if side then
      B.vquad(point(l,high,z,u,v),point(l,high,f,u+w,v),
        point(l,low,f,u+w,v+h),point(l,low,z,u,v+h))
      return
    end
    B.vquad(point(l,high,z,u,v),point(r,high,z,u+w,v),
      point(r,low,f,u+w,v+h),point(l,low,f,u,v+h))
  end
end

local function laptop(B,x,y,m,h)
  local panel = panels(B,x,y)
  local flip = m ~= 0x2c4
  local left = flip and 3 or 6
  panel(m,left,5,7,10,3,13,2,15,h+2,h+2)
  panel(0x2c1,2,3,12,4,3,13,15,15,h+2,h,.9)
  for _, edge in ipairs({3,13}) do
    panel(0x2c1,2,3,12,4,edge,edge,2,15,h+2,h,.7,true)
  end
  local a,b,c,d = B.metatileUV(m)
  local u,v,U,V = B.metatileUV(0x2c1)
  local function point(s,t,back,case)
    local dx = 11 - s*8 - back*1.5
    local p = {x+(flip and 16-dx or dx)/16,(h+12-t*10)/16,y+(2+s*9-back)/16}
    if case then
      p[4],p[5],p[6] = u+(U-u)*(.15+s*.5+back*.2),v+(V-v)*(.2+back*.12+t*.13),.8
    else
      local col = .5+s*5
      p[4],p[5],p[6] = a+(c-a)*(flip and 16-col or col)/16,b+(d-b)*(1+s*4+t*10)/16,1
    end
    return p
  end
  B.vquad(point(0,0,0),point(1,0,0),point(1,1,0),point(0,1,0))
  B.vquad(point(0,0,1,true),point(1,0,1,true),point(1,0,0,true),point(0,0,0,true))
  B.vquad(point(1,0,1,true),point(1,0,0,true),point(1,1,0,true),point(1,1,1,true))
end

local fifth = "d6a202ded749291bb8f3b88c0384ec25"

local function desk(B, x, y, width, rows, silph)
  local h = silph and 6 or 8
  for i = 0,width-1 do
    local panel = panels(B,x+i,y)
    local function side(dx,z,f,low,high)
      panel(0x2c1,2,3,12,4,dx,dx,z,f,high,low,.76,true)
    end
    for j = 0,rows-1 do
      local m = B.midAt(x+i,y+j)
      local z = j*16
      local top = m
      if m == 0x2bb or m == 0x2c3 or m == 0x3f4 or silph and m == 0x397 then top = 0x2b8 end
      if m == 0x2c4 then top = 0x2ba end
      panel(top,0,0,16,16,0,16,z,z+16,h,h)
      if silph and m == 0x397 then
        panel(0x396,2,10,12,6,2,14,1,7,h+.125,h+.125)
        panel(m,2,0,12,8,2,14,7,15,h+.125,h+.125)
      elseif m == 0x2c4 then
        laptop(B,x+i,y+j,m,h)
      elseif m == 0x2bb then
        local lower = B.midAt(x+i,y+j+1)
        panel(m,1,9,12,7,1,13,z+10,z+17,h+9,h+9)
        panel(lower,1,0,12,2,1,13,z+17,z+19,h+9,h+9)
        panel(lower,1,2,12,10,1,13,z+19,z+19,h+9,h,.94)
        for _, edge in ipairs({1,13}) do side(edge,z+10,z+19,h,h+9) end
      end
    end
    local endZ = rows*16
    local front = silph and 0x380 or 0x2c0
    local mid = front + (i == 0 and 0 or i == width-1 and 2 or 1)
    if B.snap.key ~= fifth or y == 15 or x+i < 28 then
      panel(mid,0,0,16,8,0,16,endZ,endZ,h,0,.94)
    end
    if i == 0 then side(0,0,endZ,0,h) end
    if i == width-1 then side(16,0,endZ,0,h) end
  end
end


local safari = "abe536ca1b076bc8419189005850f69f"
local cottage = "631d42c3d5da56d723e00ecd91d4f596"
local experiment = "e3a9c4cbc8ddfbe8e8bff7edae2ee38a"
local developers = "2bf867a261f39900d5f1878f56239a54"
local reception = "3198232f73cbba1b40682c1f91a8ce5d"
local lounge = "7f755ec4d8cfd5989f5c6a355d55dc02"
local restaurant = "853425f45019c0ebeb9d67e5c5866793"
local bedroom = "f4d70aacc85c1ae31af39d8e5fbe3758"

local function surfaces(B,x,y,gy)
  local panel = panels(B,x,gy or y)
  return function(u,v,w,h,l,r,z,f,high,low)
    local bottom = v+h
    local j = v
    while j < bottom do
      local row = j%16
      local dh = math.min(16-row,bottom-j)
      local t,b = (j-v)/h,(j+dh-v)/h
      local i = u
      while i < u+w do
        local col = i%16
        local dw = math.min(16-col,u+w-i)
        local m = B.midAt(x+math.floor(i/16),y+math.floor(j/16))
        panel(m,col,row,dw,dh,l+(r-l)*(i-u)/w,l+(r-l)*(i+dw-u)/w,
          z+(f-z)*t,z+(f-z)*b,high+(low-high)*t,high+(low-high)*b)
        i = i+dw
      end
      j = j+dh
    end
  end
end

local function ends(panel,mid,u,v,w,h,l,r,z,f,high,low)
  for _,edge in ipairs({l,r}) do
    panel(mid,u,v,w,h,edge,edge,z,f,high,low,.76,true)
  end
end

local function desktop(B,x,y,key)
  local narrow = key == safari or key == cottage
  local offset = key == cottage and -8 or 0
  local left = narrow and 0 or 8
  local width = narrow and 32 or 48
  local condo = key == developers
  local floor = condo and 0x281 or key == safari and 0x286 or key == cottage and 0x288 or 0x081
  local gy = key == cottage and y-1 or y
  local panel,draw = panels(B,x,gy),surfaces(B,x,y,gy)
  local tower = B.midAt(x+1,y)
  local edge = B.midAt(x+width/16-1,key == cottage and y or y+1)
  local face = condo and 32 or 24+offset
  for i = 0,width-1,16 do
    panel(floor,0,0,16,16,i,i+16,16,32,.125,.125)
    panel(floor,0,0,16,16,i,i+16,0,16,.125,.125)
    if key == cottage then panel(floor,0,0,16,16,i,i+16,32,48,.125,.125) end
    draw(i,face,16,8,i,i+16,32,32,8,0)
  end
  if narrow then
    panel(edge,9,key == cottage and 8 or 1,5,6,0,32,16,32,8,8)
    ends(panel,edge,9,key == cottage and 8 or 1,5,6,0,32,16,32,8,0)
  else
    local grain = B.midAt(x,y+1)
    panel(grain,3,0,5,8,0,48,16,32,8,8)
    ends(panel,grain,3,0,5,8,0,48,16,32,8,0)
    if condo then draw(32,16,16,16,32,48,16,32,8.125,8.125) end
  end
  local u = narrow and 1 or 9
  local row = offset < 0 and 0 or 7
  draw(left+3,21+offset,9,3,left+3,left+12,28,28,11,8)
  draw(left,12+offset,15,9,left,left+15,28,28,21,11)
  draw(left,9+offset,15,3,left,left+15,19,28,21,21)
  ends(panel,tower,u,row,5,4,left,left+15,19,28,21,11)
  for i = left+16,key == experiment and 32 or left+16,8 do
    draw(i,13+offset,8,11,i,i+8,28,28,20,8)
    draw(i,offset < 0 and 0 or 6,8,offset < 0 and 5 or 7,i,i+8,17,28,20,20)
    ends(panel,tower,u,row,5,4,i,i+8,17,28,20,8)
  end
end

local kitchens = {
  ["1f36a604293f25b1863260322ce801f3"] = {8},
  ["d663bb8cf676c4aa00c25b6d5e43f21e"] = {8},
  ["14b18939619d15486239a1aa994f26c1"] = {1},
  ["64706a55e92d788d5440f976684566c5"] = {0},
  ["5023afb312a8c4f80262b7be0614d322"] = {0},
  ["240c79da0967169ac7eed8d51430d2b8"] = {0},
  ["2d28e75721282fd3552646e071ec1135"] = {0, cupboard=2, tv=5},
  ["9461ded81bf422fb20a6d645aa2413a5"] = {0, cupboard=2},
  ["132abf7dce04c244a9b1eafbdd359913"] = {0, fridge=2, tv=5},
  ["c8e9846cd97069378000b9aba4b6259a"] = {2, fridge=1, cupboard=4, tv=7},
  [restaurant] = {11, cupboard=13},
}

local function walled(f)
  return function(B, ...)
    B.wall = (B.wall or 0) + 1
    f(B, ...)
    B.wall = B.wall - 1
  end
end

local function sinkUnit(B,x)
  local draw,panel = surfaces(B,x,1),panels(B,x,1)
  local steel = B.midAt(x,1)
  draw(0,3,32,13,0,32,15,27,10,10)
  draw(0,16,32,8,0,32,27,27,10,0)
  draw(0,25,32,7,0,32,27,32,.125,.125)
  ends(panel,steel,4,8,4,4,0,32,16,27,10,0)
  panel(steel,4,8,4,3,9,13,16,22,10.125,10.125)
  draw(9,0,4,7,9,13,19,19,17,10)
  draw(9,0,4,2,9,13,16,22,17,17)
  draw(9,6,4,2,9,13,22,22,17,15)
  ends(panel,steel,10,1,2,3,9,13,16,19,17,10)
  ends(panel,steel,10,1,2,3,9,13,19,22,17,15)
end
sinkUnit = walled(sinkUnit)

local function cabinet(B,x,w,start,split,h,y)
  y = y or 0
  local draw,panel = surfaces(B,x,y),panels(B,x,y)
  draw(0,start,w,split-start,0,w,31,41,h,h)
  draw(0,split,w,40-split,0,w,41,41,h,0)
  ends(panel,B.midAt(x,y+math.floor((start+2)/16)),3,math.min(12,(start+2)%16),8,4,0,w,32,41,h,0)
end
cabinet = walled(cabinet)

local function kitchen(B,k)
  sinkUnit(B,k[1])
  if k[1] == 8 then
    for x = 8,9 do panels(B,x,2)(0x110,0,0,16,7,0,16,.125,.125,16,7) end
  end
  if k.fridge then cabinet(B,k.fridge,16,13,17,23) end
  if k.cupboard then cabinet(B,k.cupboard,24,12,23,19) end
  if k.tv then cabinet(B,k.tv,16,13,21,19) end
end

local function copycat(B)
  local draw,panel = surfaces(B,3,3),panels(B,3,3)
  panel(0x0cc,1,2,10,12,0,16,16,64,.125,.125)
  draw(0,32,16,8,0,16,31,31,6,0)
  draw(0,13,16,9,0,16,17,31,19,19)
  draw(0,22,16,10,0,16,31,31,19,6)
  ends(panel,0x035,2,1,12,4,0,16,17,31,19,0)
  draw(2,41,12,7,2,14,34,44,4,4)
  draw(2,48,12,6,2,14,44,44,4,0)
  ends(panel,0x282,5,3,5,2,2,14,34,44,4,0)
  draw(0,51,8,5,0,8,42,47,4.125,4.125)
  draw(0,54,8,2,0,8,47,47,4,2)
  cabinet(B,3,16,14,25,19)
  cabinet(B,4,16,18,26,15)
  walled(function()
    local pc = surfaces(B,1,0)
    pc(16,22,16,10,0,32,32,41,7,7)
    pc(0,32,32,8,0,32,41,41,7,0)
    pc(0,11,16,7,0,16,32,40,22,22)
    pc(0,18,16,14,0,16,40,40,22,7)
    ends(panels(B,1,0),0x100,5,12,7,3,0,16,32,40,22,7)
  end)(B)
end

local function dish(B,x,y,m,l,r,z,f,base,high)
  local a,b,c,d = B.metatileUV(m)
  local rim = {{l+3,z},{r-3,z},{r,z+3},{r,f-3},{r-3,f},{l+3,f},{l,f-3},{l,z+3}}
  local function point(p,h,t)
    return {x+p[1]/16,h/16,y+p[2]/16,a+(c-a)*p[1]/16,b+(d-b)*t/16,h == base and .72 or 1}
  end
  local cap = {}
  for i,p in ipairs(rim) do
    local n = rim[i%8+1]
    cap[i] = point(p,high,p[2])
    B.vquad(point(p,high,f-3),point(n,high,f-3),point(n,base,f),point(p,base,f))
  end
  B.vquad(cap[1],cap[2],cap[3],cap[8])
  B.vquad(cap[8],cap[3],cap[4],cap[7])
  B.vquad(cap[7],cap[4],cap[5],cap[6])
end

local trainers = "c2ed74d9713bbd518732f1af5cc02f51"
local fans = "9c329fb8f121e82d9aa11d58973aeb77"
local roofRoom = "e4da0476e46ab528f157125657430dd4"

local volunteer = "f276127d0db8e0e1fef147e2b490e42b"
local cases = {
  [trainers] = {{0,4},{0,6},{10,4},{10,6},{0,12},{0,14},{10,12},{10,14}},
  [fans] = {{0,5},{0,7},{11,5},{11,7}},
  [volunteer] = {{0,4},{11,4}},
  ["086f6220748448863b606833f8c27f16"] = {{0,4},{0,6}},
}

local function sideCase(B,x,y)
  local draw,panel = surfaces(B,x,y),panels(B,x,y)
  draw(0,0,16,24,0,16,0,32,9,9)
  draw(0,24,16,8,0,16,32,32,9,0)
  ends(panel,0x2e9,1,6,13,3,0,16,0,32,9,0)
end

local function club(B,key)
  for _,p in ipairs(cases[key]) do sideCase(B,p[1],p[2]) end
  if key == volunteer then
    sinkUnit(B,1)
    panels(B,1,2)(0x2d3,1,0,7,2,0,32,.125,.125,16,8)
  end
  if key ~= trainers and key ~= fans then return end
  for x = 0,2,2 do
    local left = key == trainers and x or x+4
    cabinet(B,left,32,11,22,22)
  end
  if key ~= trainers then return end
  cabinet(B,10,16,13,22,19)
  for _,x in ipairs({0,1,9,10}) do
    local edge = x == 0 or x == 10
    local z = edge and .5 or 6
    local h = z+.125
    local panel = panels(B,x,8)
    local endZ = x == 9 and 29 or 32
    panel(0x2c4,0,5,12,11,0,16,z+5,z+16,h,h)
    panel(0x2cc,0,0,12,endZ-z-16,0,16,z+16,endZ,h,h)
  end
  cabinet(B,0,24,12,23,19,8)
  for x = 9,10 do cabinet(B,x,16,18,26,15,8) end
  local bin = surfaces(B,1,8)
  bin(8,25,8,6,8,16,33,41,10,10)
  bin(8,31,8,9,8,16,41,41,10,0)
  ends(panels(B,1,8),0x2c6,10,11,4,3,8,16,33,41,10,0)
  for _,y in ipairs({4,12}) do
    panels(B,4,y)(0x2b5,8,2,6,10,0,48,0,7,.625,.625)
    for _,x in ipairs({3,7}) do
      local draw = surfaces(B,x,y)
      local panel = panels(B,x,y)
      local left = x == 3
      local a,b = left and 0 or 10,left and 6 or 16
      local l,r = left and 6 or 0,left and 16 or 10
      panel(0x2b5,8,2,6,10,0,16,0,32,.125,.125)
      draw(a,1,6,23,a,b,2,29,11,11)
      draw(a,24,6,8,a,b,29,29,11,0)
      draw(l,4,10,19,l,r,4,29,6,6)
      draw(l,23,10,9,l,r,29,29,6,0)
      ends(panel,B.midAt(x,y),a+1,6,4,8,a,b,2,29,11,0)
      ends(panel,B.midAt(x,y),l+1,6,8,8,l,r,4,29,6,0)
    end
  end
end

local function chairs(B)
  for _,y in ipairs({2,6}) do
    for x = 1,2 do
      local draw,panel = surfaces(B,x,y),panels(B,x,y)
      panel(0x2d4,0,0,16,16,0,16,0,16,.125,.125)
      draw(2,0,12,3,2,14,1,4,11,11)
      draw(2,3,12,4,2,14,4,4,11,5)
      draw(2,7,12,5,2,14,4,14,5,5)
      draw(2,12,12,4,2,14,14,14,5,0)
      ends(panel,0x2c9,4,2,8,3,2,14,1,4,11,0)
      ends(panel,0x2c9,4,8,8,3,2,14,4,14,5,0)
    end
  end
  for _,row in ipairs({{3,3,4},{3,7,8},{9,2,6}}) do
    local x = row[1]
    for y = row[2],row[3] do
      local draw,panel = surfaces(B,x,y),panels(B,x,y)
      local a,b = x == 3 and 11 or 0,x == 3 and 16 or 5
      local l,r = x == 3 and 4 or 5,x == 3 and 11 or 12
      panel(0x2d4,0,0,16,16,0,16,0,16,.125,.125)
      draw(a,0,5,7,a,b,1,14,11,11)
      draw(a,7,5,4,a,b,14,14,11,0)
      draw(l,4,7,7,l,r,3,14,5,5)
      draw(l,11,7,5,l,r,14,14,5,0)
      ends(panel,0x2ce,5,6,5,5,a,b,1,14,11,0)
      ends(panel,0x2ce,5,6,5,5,l,r,3,14,5,0)
    end
  end
end

local function dining(B)
  chairs(B)
  panels(B,13,2)(0x2cf,0,9,16,7,0,16,9,16,.125,.125)
  panels(B,14,2)(0x2cf,0,9,8,7,0,8,9.5,16.5,.625,.625)
  local panel = panels(B,10,2)
  panel(0x2e0,0,1,16,14,0,16,0,96,8,8)
  ends(panel,0x2e0,4,3,8,8,0,16,0,96,8,0)
  for i = 0,4 do
    local x = i*16
    panel(B.midAt(10+i,8),0,0,16,6,x,x+16,96,108,8,8)
    panel(B.midAt(10+i,8),0,6,16,9,x,x+16,108,108,8,0)
    local offset = i == 4 and .5 or 0
    panel(0x2d4,0,12,16,4,x,x+16,108+offset,112+offset,.125+offset,.125+offset)
  end
  panel(0x2e0,4,3,8,8,0,0,96,108,8,0,.76,true)
  dish(B,10,4,0x2e7,1,15,2,14,8,10)
  panels(B,1,3)(0x2ba,1,6,6,8,4,15,9,21,6.125,6.125)
  panels(B,2,7)(0x2b9,6,6,8,8,0,14,9,21,6.125,6.125)
  dish(B,2,7+6/16,0x2c3,0,14,3,14,6,8)
  dish(B,1,3+6/16,0x2bb,5,14,3,11,6,12)
end

local function books(B,x,y,h)
  local draw = surfaces(B,x,y)
  local panel = panels(B,x,y)
  if B.snap.key == experiment then
    panel(0x2e9,2,0,12,16,0,15,h,h+16,h+.125,h+.125)
  else
    panel(0x2d6,2,1,12,12,0,16,h,h+16,h+.125,h+.125)
  end
  draw(1,0,13,8,1,14,h+1,h+14,h+6,h+6)
  draw(1,8,13,7,1,14,h+14,h+14,h+6,h)
  ends(panel,B.midAt(x,y),4,2,6,5,1,14,h+1,h+14,h+6,h)
end

local function shelves(B,x)
  local draw = surfaces(B,x,5)
  draw(0,12,32,10,0,32,31,42,23,23)
  draw(0,22,32,18,0,32,42,42,23,0)
  ends(panels(B,x,5),0x2f5,5,0,8,4,0,32,31,42,23,0)
  for i = x,x+1 do panels(B,i,7)(0x281,0,0,16,16,0,16,0,16,.25,.25) end
end
shelves = walled(shelves)

local function condos(B,key)
  if key == developers then
    shelves(B,0)
    shelves(B,2)
    local panel = panels(B,3,12)
    panel(0x099,0,0,16,9,0,16,6,27,21,21)
    panel(0x099,0,9,16,7,0,16,27,27,21,14)
    panel(0x2b5,0,0,16,16,0,16,27,27,14,0)
    ends(panel,0x099,1,1,4,6,0,16,6,27,21,0)
    panel(0x281,0,0,16,16,0,16,0,32,.125,.125)
  elseif key == reception then
    books(B,2,10,6)
    books(B,3,10,6)
    for _,x in ipairs({1,4}) do
      walled(function()
        local panel = panels(B,x,13)
        panel(0x281,0,0,16,16,0,16,0,16,.125,.125)
        panel(0x2b4,4,10,8,5,4,12,13,13,5,0)
        ends(panel,0x2b4,5,11,6,3,4,12,5,13,5,0)
        dish(B,x,13+3/16,0x2b4,2,14,1,10,5,8)
      end)(B)
    end
  elseif key == lounge then
    shelves(B,5)
    books(B,3,9,6)
  end
end

local machineRuns = {
  ["94110808f1b0fbd89fad83aa78e599a9"] = {{27,15,3},{1,21,1},{5,25,2},{18,25,2},{18,35,1},{26,35,2},{42,35,2}},
  ["7ab4de863456b7cf5a002b67b59bf7ed"] = {{31,2,3},{20,15,3},{2,21,2}},
  ["000346d54822090f419188cc5c859591"] = {{23,2,5}},
  ["b9e65b5e9363ae427f6ae60e9c093b1b"] = {{3,2,3},{8,2,2},{14,2,3},{19,2,6},{17,23,2},{24,23,2}},
}

local function machinery(B,runs)
  for _,run in ipairs(runs) do
    for x = run[1],run[1]+run[3]-1 do
      local y = run[2]
      local mid = B.midAt(x,y)
      local tall = mid == 0x31f or mid == 0x310
      local h = tall and 23 or 16
      local start = mid == 0x310 and -6 or tall and -4 or 2
      local split = mid == 0x310 and 2 or tall and 6 or 10
      local draw = surfaces(B,x,y)
      draw(0,start,16,split-start,0,16,15,25,h,h)
      draw(0,split,16,24-split,0,16,25,25,h,0)
      ends(panels(B,x,y),mid == 0x310 and B.midAt(x,y-1) or mid,3,mid == 0x310 and 12 or 3,10,3,0,16,15,25,h,0)
    end
  end
end
machinery = walled(machinery)

local second = "84f5a9529c392c0c5027ca0f96890eae"
local tenth = "9693340ddc685621a456b7cd549e977c"
local silphRows = {
  [tenth] = {{16,11,1}},
  [second] = {{34,13,2},{0,15,2},{11,15,1}},
  ["f57cfc7f1b9a73c6378c11495e5906e0"] = {{0,8,2},{18,8,2},{32,8,4}},
  ["6d13bd526c162df85d797b531c798300"] = {{32,9,4},{11,11,2}},
  ["d6a202ded749291bb8f3b88c0384ec25"] = {{2,2,3},{20,7,2},{14,9,3}},
  ["9f36ba2a886f439a704b81960af05118"] = {{0,2,3},{13,6,3}},
  ["62b4f7cccf9f336f43f75844c7512dc5"] = {{0,2,2},{1,10,5},{29,13,2}},
  ["0e35442d0285c7c71ea62bc8a0f5987b"] = {{8,2,4},{27,6,4}},
  ["bd3f5d992016bd960ace629e99ebb7f6"] = {{18,12,2}},
}

local function silphCabinets(B,rows)
  for _,row in ipairs(rows) do
    local x,y = row[1],row[2]
    while x < row[1]+row[3] do
      local mid = B.midAt(x,y+1)
      if mid == 0x37b or mid == 0x37c then
        cabinet(B,x,16,18,26,16,y)
        x = x+1
      else
        local glass = mid == 0x38c
        local width = glass and 32 or 16
        cabinet(B,x,width,11,glass and 21 or 22,22,y)
        x = x+width/16
      end
    end
  end
end

local upstairs = "391cf103e8baf09a237d185a0fa2a357"
local lobby = "1295a76f0318a5800bb4aa81857952b3"
local joyful = "d094b9046facb283a0ec9ee9822360a9"
local dayCare = "7003facb266341bca3551a37bbcaa41a"
local president = "c37e637436525a147ee13870888c6137"

local function terminal(B,x,y,front)
  local draw,panel = surfaces(B,x,y),panels(B,x,y)
  draw(0,10,16,7,0,16,front-12,front,23,23)
  draw(0,17,16,23,0,16,front,front,23,0)
  ends(panel,B.midAt(x,y),2,12,12,4,0,16,front-12,front,23,0)
end
terminal = walled(terminal)

local function linkFloor(B)
  terminal(B,3,2,40)
  for _,x in ipairs({3,8,12}) do
    local draw,panel = surfaces(B,x,2),panels(B,x,2)
    panel(0x2b7,0,0,16,16,0,16,0,16,0,0)
    panel(0x2b7,0,0,16,16,0,16,16,32,0,0)
    if x == 3 then
      draw(0,40,16,8,0,16,40,48,0,0)
    else
      panel(0x2b7,0,0,16,4,0,16,32,36,0,0)
      draw(0,36,16,12,0,16,36,48,0,0)
      draw(0,13,16,4,0,16,23,36,19,19)
      draw(0,17,16,10,0,16,36,36,19,9)
      ends(panel,0x365,2,14,12,2,0,16,23,36,19,9)
      draw(2,27,12,9,2,14,35,35,9,0)
      ends(panel,0x366,5,14,6,2,2,14,24,35,9,0)
    end
  end
end

local function nursery(B)
  terminal(B,10,0,43)
  for _,x in ipairs({6,9}) do
    for y = 4,5 do
      local panel = panels(B,x,y)
      panel(0x309,0,0,16,3,0,16,0,16,.125,.125)
      panel(0x309,1,3,14,10,1,15,2,15,5,5)
      panel(0x309,1,13,14,1,1,15,15,15,5,3)
      ends(panel,0x309,3,5,10,2,1,15,2,15,5,3)
      for _,l in ipairs({2,11}) do
        panel(0x309,2,14,3,2,l,l+3,15,15,3,0)
        ends(panel,0x309,3,5,4,2,l,l+3,12,15,3,0)
      end
    end
  end
end

local function gameCorner(B)
  for x = 1,8 do
    if x ~= 5 then
      local panel = panels(B,x,2)
      panel(0x2ef,0,0,16,16,0,16,0,16,0,0)
      panel(0x2e0,0,0,16,16,0,16,16,32,0,0)
    end
  end
  for _,x in ipairs({2,6}) do
    local draw,panel = surfaces(B,x,1),panels(B,x,1)
    local arm = x == 2 and 0 or 32
    draw(arm,5,16,23,arm,arm+16,16,32,10,10)
    ends(panel,0x2f5,2,10,12,5,arm,arm+16,16,32,10,0)
    draw(0,28,48,13,0,48,32,47,10,10)
    draw(0,41,48,7,0,48,47,47,10,0)
    ends(panel,0x2f5,2,10,12,5,0,48,32,47,10,0)
  end
end

local research = "41284580a2185d060b27abc2aac89a61"

local function labBench(B,x)
  local panel,draw = panels(B,x,4),surfaces(B,x,4)
  for i = 0,16,16 do
    for z = 0,48,16 do
      panel(0x081,0,0,16,16,i,i+16,z,z+16,.125,.125)
    end
    for z = 0,32,16 do
      panel(0x300,0,0,16,8,i,i+16,z,z+8,8,8)
      panel(0x300,0,0,16,8,i,i+16,z+8,z+16,8,8)
    end
    draw(i,48,16,8,i,i+16,48,48,8,0)
  end
  ends(panel,0x300,2,1,12,6,0,32,0,48,8,0)
  for i = 0,1 do
    local l,v,z = 2+i*16,1+i*24,1+i*24
    draw(l,v,12,9,l,l+12,z,z+12,18,18)
    draw(l,v+9,12,10,l,l+12,z+12,z+12,18,8)
    ends(panel,0x06f,3,3,3,6,l,l+12,z,z+12,18,8)
  end
  draw(3,24,7,4,3,10,17,23,12,12)
  draw(3,28,7,2,3,10,23,23,12,8)
  ends(panel,0x077,4,9,3,3,3,10,17,23,12,8)
  draw(10,26,3,2,10,13,19,21,11,11)
  draw(10,27,3,1,10,13,21,21,11,10)
  dish(B,x,5+15/16,0x07f,4,12,3,12,8,14)
end
labBench = walled(labBench)

local function labShelf(B,x)
  local panel,draw = panels(B,x,6),surfaces(B,x,6)
  for i = 0,16,16 do
    for z = 0,32,16 do
      panel(0x081,0,0,16,16,i,i+16,z,z+16,.125,.125)
    end
  end
  panel(0x2fb,0,0,8,16,0,8,24,40,20,20)
  panel(0x2fb,4,1,4,13,8,24,24,40,20,20)
  panel(0x2fc,8,0,8,16,24,32,24,40,20,20)
  draw(0,16,32,24,0,32,40,40,20,0)
  ends(panel,0x2fb,3,1,5,14,0,32,24,40,20,0)
  draw(8,0,16,9,8,24,25,39,27,27)
  draw(8,9,16,7,8,24,39,39,27,20)
  ends(panel,0x2fb,9,2,4,6,8,24,25,39,27,20)
end
labShelf = walled(labShelf)

local function labKey(B)
  local draw,panel = surfaces(B,6,1),panels(B,6,1)
  panel(0x081,0,0,16,16,0,16,16,32,.125,.125)
  panel(0x31f,10,7,4,3,0,16,12,24,12,12)
  draw(0,10,16,14,0,16,24,24,12,0)
  ends(panel,0x327,2,2,12,3,0,16,12,24,12,0)
  draw(3,2,5,7,3,8,14,21,16,16)
  draw(3,8,5,2,3,8,21,21,16,12)
  ends(panel,0x31f,4,6,3,2,3,8,14,21,16,12)
  draw(8,4,6,3,8,14,16,19,15,15)
  draw(8,6,6,1,8,14,19,19,15,12)
  ends(panel,0x31f,9,5,3,2,8,14,16,19,15,12)
end
labKey = walled(labKey)

local function labBook(B)
  local panel = panels(B,12,5)
  panel(0x2e9,0,0,16,16,0,16,12,28,12.125,12.125)
  panel(0x311,10,12,2,2,3,12,14,26,12.25,12.25)
  local a,b,c,d = B.metatileUV(0x311)
  local function point(x,z,h,t)
    return {12+x/16,h/16,5+(z+12)/16,a+(c-a)*x/16,b+(d-b)*t/16,1}
  end
  local back = point(8,0,15,0)
  local left,right,front = point(2,6,15,6),point(14,5,15,5),point(8,11,15,11)
  local l,r,f = point(2,6,12.25,8),point(14,5,12.25,7),point(8,11,12.25,14)
  B.vquad(back,right,front,left)
  B.vquad(left,front,f,l)
  B.vquad(front,right,r,f)
end

local function labMachine(B)
  local panel,draw = panels(B,12,0),surfaces(B,12,0)
  for i = 0,16,16 do panel(0x081,0,0,16,16,i,i+16,32,48,.125,.125) end
  draw(0,30,32,18,0,32,48,48,18,0)
  ends(panel,0x2dc,3,2,5,4,0,32,32,48,18,0)
  for _,l in ipairs({0,27}) do
    panel(0x2dc,3,2,5,4,l,l+5,32,48,18,18)
  end
  draw(4,25,24,5,4,28,48,48,23,18)
  ends(panel,0x2dc,3,2,5,4,4,28,32,48,23,18)
  draw(9,10,14,2,8,24,32,34,23,24)
  draw(4,12,24,4,4,28,34,37,24,25)
  draw(2,16,28,5,2,30,37,44,25,25)
  draw(4,21,24,4,4,28,44,48,25,23)
  for _,l in ipairs({4,28}) do
    panel(0x2dc,3,2,5,4,l,l,34,48,25,23,.76,true)
  end
  for _,l in ipairs({2,28}) do
    panel(0x2dc,3,2,5,4,l,l+2,44,44,25,18)
    panel(0x2dc,3,2,5,4,l,l+2,37,37,25,18)
  end
  ends(panel,0x2dc,3,2,5,4,2,30,37,44,25,18)
end

local pewter = "ad00c031fb51263a294dd84b99132bdc"
local dojo = "e26dbc1e6524c4f006df55e65e36d948"
local boulders = {
  {5,3,0x29c},{7,3,0x29c},{4,5,0x294},{8,5,0x294},
  {3,7,0x294},{5,7,0x2b0},{7,7,0x2b0},{9,7,0x294},
  {1,8,0x293},{11,8,0x294},{4,9,0x2b0},{8,9,0x2b0},{1,10,0x293},{11,10,0x294},
}

local function boulder(B,x,y,floor)
  panels(B,x,y)(floor,0,0,16,16,0,16,0,16,.125,.125)
  local a,b,c,d = B.metatileUV(B.midAt(x,y))
  local function point(dx,h,z,s,t,shade)
    return {x+dx/16,h/16,y+z/16,a+(c-a)*s/16,b+(d-b)*t/16,shade}
  end
  local foot,edge,cap = {},{},{}
  for i,p in ipairs({{4,1},{11,1},{15,5},{15,12},{12,15},{4,14},{1,11},{1,6}}) do
    local dx,dz = p[1]-8,p[2]-8
    foot[i] = point(p[1],0,p[2],8+dx*.82,12+dz*.29,.68)
    edge[i] = point(p[1],5,p[2],8+dx*.94,8+dz*.4,.9)
    cap[i] = point(7+dx*.62,10,7+dz*.56,7+dx*.62,5.5+dz*.35,1)
  end
  for i = 1,8 do
    local j = i%8+1
    B.vquad(cap[i],cap[j],edge[j],edge[i])
    B.vquad(edge[i],edge[j],foot[j],foot[i])
  end
  B.vquad(cap[1],cap[2],cap[3],cap[8])
  B.vquad(cap[8],cap[3],cap[4],cap[7])
  B.vquad(cap[7],cap[4],cap[5],cap[6])
end

local function podium(B,x)
  local panel,draw = panels(B,x,12),surfaces(B,x,12)
  for z = 0,16,16 do panel(0x2c0,0,0,16,16,0,16,z,z+16,.125,.125) end
  draw(0,13,16,2,0,16,16,32,17,17)
  draw(0,15,16,17,0,16,32,32,17,0)
  ends(panel,0x2de,3,0,10,3,0,16,16,32,17,0)
  dish(B,x,12+12/16,0x2d6,3,13,4,13,17,20)
end

local gate = "43274bbcb88cbf2094878d1136c16781"
local league = "2177f5333d3c753646419e8e8ba44d68"
local statues = {
  ["2a51a938f5bc052d6c6f687dff2c819f"] = {{15,19,0x281},{19,19,0x281}},
  ["ad00c031fb51263a294dd84b99132bdc"] = {{4,11,0x294,0x2aa},{8,11,0x294,0x2aa}},
  ["2d047654a31c7ab8acf21ee732302f59"] = {{6,16,0x291,0x299},{10,16,0x291,0x299}},
  ["438efd1f4eec7b39189111a1549b910f"] = {{3,16,0x281},{7,16,0x281}},
  ["c9e8ed570787383d383446f505205302"] = {{4,15,0x2a5},{8,15,0x2a5}},
  ["917d721275c06e14590ee07e227edf8a"] = {{4,18,0x281},{10,18,0x281}},
  ["b1a8efa60cf85d1d9dad9e631c0e9bff"] = {{23,19,0x281},{27,19,0x281}},
  ["b182928c98d77c5d7fa8a2565a92d12b"] = {{12,19,0x281},{16,19,0x281}},
  [gate] = {{4,2},{10,2},{3,5},{11,5},{4,8},{10,8}},
  [league] = {{1,16,0x311,0x310},{4,16,0x311,0x310},{8,16,0x311,0x310},{11,16,0x311,0x310},
    {1,20,0x310},{4,20,0x310},{8,20,0x310},{11,20,0x310},{21,12,0x310},{25,12,0x310}},
}

local statueModels = {}
for key,group in pairs(statues) do
  local anchors = {}
  for _,p in ipairs(group) do
    local y = p[2]
    if key == gate and y == 2 then y = 1 end
    if key == "c9e8ed570787383d383446f505205302" or key == "b182928c98d77c5d7fa8a2565a92d12b" then
      y = y+1
    end
    anchors[y*256+p[1]] = true
  end
  statueModels[key] = anchors
end
for _,p in ipairs(boulders) do statueModels[pewter][p[2]*256+p[1]] = true end

local function figure(B,x,y,u,base,front)
  local draw,panel = surfaces(B,x,y),panels(B,x+u/16,y)
  local function tier(left,right,row,height,back,face)
    local high = base+16-row
    draw(u+left,row,right-left,height,u+left,u+right,face,face,high,high-height)
    panel(B.midAt(x,y),6+u,1,2,2,left,right,back,face,high,high)
    ends(panel,B.midAt(x,y),6+u,1,2,2,left,right,back,face,high,high-height)
  end
  tier(0,16,7,9,front-12,front)
  tier(2,14,5,2,front-11,front-1)
  tier(3,13,2,3,front-10,front-1)
  tier(2,14,1,1,front-8,front-2)
  tier(3,5,0,1,front-6,front-2)
  tier(11,13,0,1,front-6,front-2)
end

local function statue(B,key,p)
  local x,y = p[1],p[2]
  local panel = panels(B,x,y)
  local function floor(m,z)
    panel(m,0,0,16,16,0,16,z,z+16,.125,.125)
  end
  if key == gate then
    if y == 2 then floor(0x281,-16) end
    panel(0x330,11,0,5,16,0,16,0,16,.125,.125)
    panel(0x333,11,0,5,16,0,16,16,32,.125,.125)
  else
    floor(p[3],0)
    floor(p[4] or p[3],16)
  end
  local foot = y == 20 and 0x249 or B.midAt(x,y+1)
  local front = 32
  panel(foot,0,0,16,16,0,16,front,front,14,0)
  panel(foot,3,2,10,2,0,16,front-15,front,14,14)
  ends(panel,foot,2,2,12,2,0,16,front-15,front,14,0)
  figure(B,x,y,0,14,front-1)
end

local restHouse = "13c66fb4c7dcf8743f90474d641df2eb"
local safariGate = "3b1e8463f26948a714d9b8e2aabdeb7a"
local bikeShop = "3a845f2e5b7c2a80b3c35caa1f430a3d"

local function crates(B,x,y,n)
  local panel = panels(B,x,y)
  for i = 1,n do
    panel(0x29f,0,0,16,12,0,16,16-i*12,28-i*12,12,12)
    ends(panel,0x2a6,1,9,14,5,0,16,16-i*12,28-i*12,12,0)
  end
  panel(0x2a6,0,8,16,7,0,16,16,16,12,0)
end

local function bikeCounter(B)
  local panel,draw = panels(B,8,2),surfaces(B,8,2)
  draw(0,21,16,20,0,16,8,48,12,12)
  draw(0,41,16,7,0,16,48,48,12,0)
  ends(panel,0x293,1,11,13,3,0,16,8,48,12,0)
  draw(0,16,14,4,0,14,25,25,16,12)
  draw(0,13,14,3,0,14,21,25,16,16)
  ends(panel,0x290,2,13,5,3,0,14,9,25,16,12)
  draw(0,4,8,8,0,8,9,21,25,25)
  draw(0,12,8,2,0,8,21,21,25,16)
  ends(panel,0x290,2,5,4,6,0,8,9,21,25,16)
  draw(8,7,6,9,8,14,9,21,23,16)
  local u,v,U,V = B.metatileUV(0x290)
  local function edge(z,h,s,t)
    return {8+14/16,h/16,2+z/16,u+(U-u)*s/16,v+(V-v)*t/16,.78}
  end
  B.vquad(edge(9,23,2,13),edge(21,16,7,16),edge(21,16,7,16),edge(9,16,2,16))
  for _,x in ipairs({1,3}) do
    draw = surfaces(B,x,1)
    draw(0,3,32,9,0,32,16,30,21,21)
    draw(0,12,32,20,0,32,30,30,21,0)
    ends(panels(B,x,1),0x2a0,5,5,8,5,0,32,16,30,21,0)
  end
  panel = panels(B,10,5)
  panel(0x288,0,0,16,9,0,16,0,16,10,10)
  panel(0x288,0,9,16,7,0,16,16,16,10,0)
  ends(panel,0x288,1,2,5,6,0,16,0,16,10,0)
end

local function cottageSupplies(B)
  for _,p in ipairs({{0,2},{0,3},{14,2},{14,3},{14,4},{14,5},{14,6},{14,7},{0,7},{0,8},{0,9}}) do
    local x,y = p[1],p[2]
    local m,panel = B.midAt(x,y),panels(B,x,y)
    if m == 0x2b3 or m == 0x2a4 then
      panel(0x288,0,0,16,16,0,16,0,16,.625,.625)
      panel(m,2,0,11,8,2,13,1,15,10,10)
      panel(m,1,8,13,7,1,14,15,15,10,0)
      ends(panel,m,3,1,6,6,1,14,1,15,10,0)
    else
      panel(m,0,0,16,9,0,16,0,16,10,10)
      panel(m,0,9,16,7,0,16,16,16,10,0)
      ends(panel,m,1,1,5,6,0,16,0,16,10,0)
    end
  end
end

local lookout = "d5617b0ef7efce3266a538e6c7c44141"
local diningRooms = {
  ["1f36a604293f25b1863260322ce801f3"] = {0x109,4,7},
  ["d663bb8cf676c4aa00c25b6d5e43f21e"] = {0x109,4},
  ["6ceb511fa553a84b6e19201cd75fa548"] = {0x109,4,7},
  ["e23b99d45af9a00bacba4325de8e5907"] = {0x109,4,7},
  ["fca93799c487ded07b0fbf9a8bc54e63"] = {0x2e5,4,7,oneRow=true},
  ["132abf7dce04c244a9b1eafbdd359913"] = {0x0cc,4,7},
  ["09c7052b0e25dd8d24c8941e020ded90"] = {0x12c,4,7},
  ["2d28e75721282fd3552646e071ec1135"] = {0x12c,4,7},
  ["9461ded81bf422fb20a6d645aa2413a5"] = {0x12c,2,5,x=3,tilted=true},
  ["cfcb2e964f7c238f2ce3b2a63ad25899"] = {0x12c,6,x=7,y=5,oneRow=true},
}

local function seat(B,x,y,left,floor,tilted)
  local p,m = panels(B,x,y),B.midAt(x,y)
  if floor then
    local pad = (floor == 0x12c or floor == 0x0cc) and .5 or 0
    p(floor,0,0,16,16,left and -pad or 0,left and 16 or 16+pad,.5,16.5,.625,.625)
  end
  if tilted then
    m = left and 0x126 or 0x127
    if left == (y == 5) then
      local function turn(q)
        local dx,dz = q[1]-x-.5,q[3]-y-.5
        local k = left and .6 or -.6
        q[1],q[3] = x+.5+.625*dx-k*dz,y+.5+.625*dz+k*dx
        return q
      end
      p = panels({metatileUV=B.metatileUV,vquad=function(a,b,c,d)
        B.vquad(turn(a),turn(b),turn(c),turn(d))
      end},x,y)
    end
  end
  local a,b = left and 1 or 11,left and 5 or 15
  local l,r = left and 5 or 3,left and 13 or 11
  local red = floor == 0x109 or floor == 0x2e5
  local u,w = left and 0 or 11,5
  local c,v,n = left and 5 or 4,4,7
  if red then
    u,w = left and 2 or 10,4
    c,v,n = left and 6 or 2,5,8
  end
  p(m,u,1,w,6,a,b,2,14,11,11)
  p(m,u,1,w,9,a,b,14,14,11,3,.88)
  ends(p,m,u,1,w,6,a,b,2,14,11,3)
  p(m,c,v,n,12-v,l,r,2,14,5,5)
  p(m,c,11,n,3,l,r,14,14,5,3)
  ends(p,m,c,11,n,3,l,r,2,14,5,3)
  for _,i in ipairs({left and a+1 or l,left and r-2 or b-3}) do
    for _,z in ipairs({2,12}) do
      p(m,5,13,4,1,i,i+2,z+2,z+2,3,0)
      ends(p,m,5,13,4,1,i,i+2,z,z+2,3,0)
    end
  end
end

local function tableSetting(B,t)
  if t.y then
    local p = panels(B,t.x-2,t.y-1)
    local xs,zs = {0,16,64,80},{.5,16.5,48.5,64.5}
    for i = 1,3 do
      for j = 1,3 do
        p(t[1]+i-2+(j-2)*8,0,0,16,16,xs[i],xs[i+1],zs[j],zs[j+1],.625,.625)
      end
    end
    seat(B,t[2],t.y,true)
    return
  end
  for i = 2,#t do
    for y = 4,t.oneRow and 4 or 5 do seat(B,t[i],y,i == 2,t[1],t.tilted) end
  end
  if t[1] ~= 0x109 then
    for j = 0,1 do
      panels(B,(t.x or 5)+j,4)(t[1],0,0,16,10,0,16,0,10,.625,.625)
    end
  end
end

local function binoculars(B,x,glass,base)
  local p,m = panels(B,x,2),B.midAt(x,1)
  p(glass,0,0,16,16,0,16,.125,.125,16,0)
  p(base,0,0,16,16,0,16,0,16,.625,.625)
  local foot = B.midAt(x,2)
  p(foot,4,3,8,5,4,12,4,11,2,2)
  p(foot,5,6,6,2,4,12,11,11,2,0)
  ends(p,foot,5,6,6,2,4,12,4,11,2,0)
  p(foot,7,0,2,4,7,9,9,9,12,2)
  ends(p,foot,7,0,2,4,7,9,7,9,12,2)
  p(m,6,7,4,4,6,10,10,10,17,11)
  p(m,6,7,4,2,6,10,5,10,17,17)
  for _,i in ipairs({2,9}) do
    p(m,i,2,5,5,i,i+5,2,11,19,19)
    p(m,i,7,5,8,i,i+5,11,11,19,11)
    ends(p,m,i,2,5,6,i,i+5,2,11,19,11)
    p(m,i+1,9,3,3,i+1,i+4,11,13,16,16)
    p(m,i+1,11,3,3,i+1,i+4,13,13,16,13)
    ends(p,m,i+1,10,3,3,i+1,i+4,11,13,16,13)
  end
end
binoculars = walled(binoculars)

local function viewingRoom(B)
  binoculars(B,4,0x2b1,0x2b9)
  binoculars(B,8,0x2b0,0x2b8)
  for x = 8,9 do panels(B,x,5)(0x281,0,0,16,10,0,16,0,10,.625,.625) end
  for _,p in ipairs({{2,6},{5,5},{7,5},{7,6},{10,6}}) do
    seat(B,p[1],p[2],p[1] == 2 or p[1] == 7,0x281)
  end
end

local palms = {
  ["14b18939619d15486239a1aa994f26c1"] = {{1,6,0x009},{12,6,0x001}},
  ["64706a55e92d788d5440f976684566c5"] = {{0,7,0x009},{12,7,0x001}},
  ["5023afb312a8c4f80262b7be0614d322"] = {{0,6,0x009},{10,6,0x001}},
  ["240c79da0967169ac7eed8d51430d2b8"] = {{0,6,0x009},{10,6,0x001}},
  ["4a582f2b487583f6c8fff2aa4679c2c3"] = {{0,6,0x29e},{9,6,0x29e}},
  [lookout] = {{1,1},{11,1}},
  ["8d356ebfde6b292e78827ef13f4e0f15"] = {{1,1},{11,1}},
  ["2f3153ade8f07166b4fc36002b6e62c8"] = {{1,1},{11,1},{1,7},{11,7}},
  ["4d9c8dc0216ee27622931519f982c424"] = {{0,1},{12,1},{0,7},{12,7}},
  ["41964f4bd250d2a253e614c912c9c7dd"] = {{0,2},{0,5},{0,8},{8,2},{8,5},{8,8}},
  ["bd92f65b6503836ea350f87d0951f2d7"] = {{0,2},{0,6},{0,10}},
}

local function palm(B,x,y,boards)
  local p = panels(B,x,y+1)
  local wall = y == 1
  local m = B.midAt(x,y)
  local pot = B.midAt(x,y+1)
  local floor = boards or (x <= 1 and 0x282 or 0x281)
  if wall then
    p(0x28f,0,0,16,16,0,16,.125,.125,16,0)
  else
    p(y == 2 and 0x282 or floor,0,0,16,16,0,16,-16,0,.625,.625)
  end
  p(wall and 0x282 or floor,0,0,16,16,0,16,0,16,.625,.625)
  p(pot,4,5,8,5,4,12,4,12,8,8)
  p(pot,4,9,8,5,4,12,12,12,8,1)
  p(pot,5,13,6,1,5,11,12,12,1,0)
  ends(p,pot,4,9,8,5,4,12,4,12,8,0)
  p(pot,6,3,4,4,6,10,10,10,17,8)
  ends(p,pot,6,3,4,4,6,10,6,10,17,8)
  p(m,6,10,4,5,6,10,10,10,23,17)
  ends(p,m,6,10,4,5,6,10,6,10,23,17)
  p(m,6,5,4,5,6,10,4,11,24,22)
  p(m,6,12,4,4,6,10,11,15,22,17)
  p(pot,6,0,4,3,6,10,15,15,17,14)
  local u,v,s,t = B.metatileUV(m)
  local function point(dx,h,f,j)
    return {x+dx/16,h/16,y+1+f/16,u+(s-u)*dx/16,v+(t-v)*j/16,1}
  end
  for _,l in ipairs({6,10}) do
    local r = l == 6 and 0 or 16
    for _,z in ipairs({3,9}) do
      local k = (l+r)/2
      B.vquad(point(l,23,z,9),point(k,22,z+1,10),
        point(k,21,z+5,13),point(l,22,z+5,12))
      B.vquad(point(k,22,z+1,10),point(r,18,z+3,11),
        point(r,17,z+6,13),point(k,21,z+5,13))
    end
  end
end

local hotel = "bbf53eab083774f045fb64ca2361beb9"
local terrace = "b3e72269aa26b3c2b57951c48ba730fd"

local function cushion(p,m,u,v,w,h,l,r)
  p(m,u,v,w,h,l,r,2,14,5,5)
  p(m,u,v+h,w,3,l,r,14,14,5,0)
  ends(p,m,u+1,v+h,w-2,3,l,r,2,14,5,0)
end

local function hotelTables(B)
  local p = panels(B,0,5)
  p(0x2ab,0,0,16,8,0,127,0,14,8,8)
  p(0x2ab,0,8,16,6,0,127,14,14,8,0)
  p(0x288,1,1,14,2,127,144,0,14,11,11)
  p(0x288,0,2,16,14,127,144,14,14,11,0)
  ends(p,0x288,2,1,12,2,127,144,0,14,11,0)
  p(0x29c,1,1,14,5,144,160,0,14,6,6)
  p(0x29c,0,6,16,8,144,160,14,14,6,0)
  for y = 6,8 do
    panels(B,0,y)(y == 6 and 0x296 or 0x29e,0,0,16,16,0,16,0,16,.625,.625)
  end
  local q = panels(B,0,6)
  q(0x2b8,0,0,5,16,0,5,2,46,12,12)
  q(0x2c0,0,6,5,8,0,5,46,46,12,0)
  q(0x2b8,1,1,4,14,5,5,2,46,12,0,.8,true)
  q(0x2b8,5,0,11,16,5,16,5,42,6,6)
  q(0x2c0,5,10,11,6,5,16,46,46,6,0)
  q(0x2b8,5,0,3,12,16,16,5,46,6,0,.8,true)
  for _,z in ipairs({5,42}) do
    q(0x2b0,5,4,11,4,5,16,z,z+4,9,9)
    q(0x2b0,5,8,11,3,5,16,z+4,z+4,9,6)
    q(0x2b0,5,8,11,3,16,16,z,z+4,9,6,.8,true)
  end
  for _,y in ipairs({3,7}) do
    for x = 12,15 do
      for j = y,y+1 do
        local p = panels(B,x,j)
        p(0x29e,0,0,16,16,0,16,0,16,.625,.625)
        if x == 12 or x == 15 then
          cushion(p,0x29f,1,1,14,11,1,15)
        end
      end
    end
  end
end

local function terraceTable(B)
  for _,x in ipairs({3,6}) do
    local left = x == 3
    local p = panels(B,x,5)
    p(left and 0x332 or 0x333,0,1,16,8,0,16,0,32,.625,.625)
    for y = 5,6 do
      local q,m = panels(B,x,y),B.midAt(x,y)
      local l = left and 1 or 12
      local u = left and 5 or 2
      q(m,l,2,3,8,l,l+3,2,14,11,11)
      q(m,l,4,3,9,l,l+3,14,14,11,0)
      ends(q,m,l,2,3,9,l,l+3,2,14,11,0)
      cushion(q,m,u,5,9,7,left and 4 or 2,left and 14 or 12)
    end
  end
  panels(B,4,5)(0x332,6,1,9,8,0,32,0,32,.625,.625)
end

local function demoSeats(B)
  for _,x in ipairs({1,4}) do
    for _,y in ipairs({9,12}) do
      local p = panels(B,x,y)
      p(0x2c5,0,0,16,16,0,16,0,16,.625,.625)
      cushion(p,0x2de,2,5,12,7,2,14)
    end
  end
end

local service = "18a67bea6ae27db4441513ab9728962a"

local function serviceCounter(B)
  local p = panels(B,3,7)
  local draw = surfaces(B,3,7)
  for x = 3,9 do
    panels(B,x,7)(0x2cc,0,0,16,10,0,16,0,10,.625,.625)
    panels(B,x,7)(0x2cc,0,2,16,8,0,16,10,16,.625,.625)
  end
  draw(0,11,112,13,0,112,16,32,9,9)
  draw(16,24,80,8,16,96,32,32,9,0)
  for _,x in ipairs({0,96}) do
    draw(x,32,16,24,x,x+16,32,64,9,9)
    ends(p,0x2d4,0,8,16,8,x,x+16,32,64,9,0)
  end
  for _,z in ipairs({16,64}) do
    ends(p,0x2d4,0,8,16,8,0,112,z,z+16,9,0)
  end
  draw(0,59,96,13,0,96,64,80,9,9)
  p(0x2d4,0,0,16,8,96,112,64,80,9,9)
  draw(0,72,112,8,0,112,80,80,9,0)
  draw(97,56,14,16,97,111,65,79,14,10)
  p(0x2fb,3,6,10,2,97,111,79,79,10,9)
  for _,x in ipairs({97,111}) do
    p(0x2fb,3,6,10,2,x,x,65,79,14,9,.76,true)
  end
  for x = 11,12 do
    local phone = surfaces(B,x,4)
    local q = panels(B,x,4)
    q(0x2f7,2,8,12,2,0,16,16,40,14,14)
    phone(0,26,16,14,0,16,40,40,14,0)
    ends(q,0x2f7,2,12,12,4,0,16,16,40,14,0)
    phone(2,9,12,3,1,15,18,28,26,26)
    phone(1,12,14,12,1,15,28,28,26,14)
    ends(q,0x2ef,5,10,7,4,1,15,18,28,26,14)
  end
end
serviceCounter = walled(serviceCounter)

local function furnishings(B,key)
  if key == service then serviceCounter(B) end
  if key == "02b6d52993efccf9a2f12fba5aab1a8b" then
    panels(B,4,2)(0x085,1,0,14,5,0,32,.125,.125,16,8)
  end
  if key == hotel then hotelTables(B) end
  if key == terrace then terraceTable(B) end
  if stores[key] == 3 then demoSeats(B) end
  if key == lookout then viewingRoom(B) end
  if palms[key] then
    for _,p in ipairs(palms[key]) do palm(B,p[1],p[2],p[3]) end
  end
  if diningRooms[key] then tableSetting(B,diningRooms[key]) end
  if key == "63fdd55cc84cfc62a4bcf60a4d8eab82" then
    seat(B,7,4,true,0x109)
    seat(B,10,6,false,0x109)
    for _,y in ipairs({3,5}) do
      for x = 8,9 do panels(B,x,y)(0x109,0,0,16,10,0,16,0,10,.625,.625) end
    end
  end
end

local rocketRows = {
  d417beaf203ad95d234af91ec971de78 = {
    units={{1,20},{6,20}}, backs={{2,21},{3,21}}, cargo={16,21},
    stools={{2,16},{3,25},{3,29},{10,24},{10,29},{10,30},{26,16}},
  },
  ba6ce3779d521bdd369f8b6c5abe11b8 = {units={{19,10}}, backs={{15,1},{16,1}}},
  b1e6bfe131ce8ec7130ce96b5ea0e8dc = {
    units={{4,0},{17,10},{2,23}}, engines={{1,0},{18,10}}, pair={15,5}, backs={{5,1}},
  },
  ["16275565ffbc7c80213c9fea4db3181a"] = {
    units={{5,0},{6,0},{16,0},{5,9},{6,9},{4,18},{6,18},{7,18}},
    engines={{1,18},{17,0},{20,0}}, backs={{5,19}}, cargo={21,13},
    stools={{2,13},{2,14},{4,23},{5,4},{6,14},{11,22},{21,6}},
  },
  ["9788fa8a5dd0ba2610f7ee2aee1d074e"] = {engines={{1,0}}, raisedWall=true},
}

local function generator(B,x,y,raisedWall)
  local p,draw = panels(B,x,y),surfaces(B,x,y)
  for i = 0,2 do
    local q = panels(B,x+i,y)
    if raisedWall then
      q(0x289,0,0,16,16,0,16,32.25,32.25,32,16)
      q(0x291,0,0,16,16,0,16,32.25,32.25,16,0)
    else
      q(0x289,0,0,16,16,0,16,0,16,.625,.625)
      q(0x291,0,0,16,16,0,16,16,32,.625,.625)
    end
    q(0x282,0,0,16,16,0,16,32,48,.625,.625)
  end
  draw(2,26,30,7,1,32,32,47,15,15)
  draw(1,33,31,13,1,32,47,47,15,0)
  ends(p,0x2b6,8,11,6,4,1,32,32,47,15,0)
  draw(18,13,14,11,18,32,33,45,21,21)
  draw(18,24,14,10,18,32,45,45,21,15)
  ends(p,0x2b6,6,12,8,3,18,32,33,45,21,15)
  draw(5,16,13,12,4,18,46,46,26,15)
  ends(p,0x2b5,7,2,8,7,4,18,34,46,26,15)
  draw(6,8,11,8,4,18,34,46,26,26)
  for _,h in ipairs({2,11}) do
    draw(32,26,6,3,32,38,36,41,h+4,h+4)
    draw(32,29,6,4,32,38,41,41,h+4,h)
    p(0x2b7,1,11,4,4,38,38,36,41,h+4,h,.76,true)
  end
end
generator = walled(generator)

local function rocketMachines(B,rows)
  for _,pos in ipairs(rows.backs or {}) do
    panels(B,pos[1],pos[2])(0x291,0,0,16,16,0,16,0,16,.625,.625)
  end
  if rows.cargo then
    local x,y = rows.cargo[1],rows.cargo[2]
    for i = x,x+1 do panels(B,i,y)(0x291,0,0,16,16,0,16,0,16,.625,.625) end
    local draw = surfaces(B,x,y)
    draw(0,0,32,32,0,32,16,48,16,16)
    draw(0,32,32,16,0,32,48,48,16,0)
    ends(panels(B,x,y),0x318,1,1,6,14,0,32,16,48,16,0)
  end
  if rows.pair then
    panels(B,rows.pair[1],rows.pair[2])(0x289,0,0,16,16,0,16,0,16,.625,.625)
  end
  for _,pos in ipairs(rows.units or {}) do
    local x,y = pos[1],pos[2]
    local p = panels(B,x,y)
    p(0x291,0,0,16,16,0,16,16,32,.625,.625)
    if B.midAt(x,y+1) == 0x307 then
      p(0x289,0,0,16,16,0,16,0,16,.625,.625)
      cabinet(B,x,16,12,22,20,y)
    else
      cabinet(B,x,16,18,26,15,y)
    end
  end
  for _,pos in ipairs(rows.engines or {}) do generator(B,pos[1],pos[2],rows.raisedWall) end
  for _,pos in ipairs(rows.stools or {}) do
    panels(B,pos[1],pos[2])(0x281,0,0,16,16,0,16,0,16,.625,.625)
  end
end

local wards = {
  ["0e35442d0285c7c71ea62bc8a0f5987b"] = {19,8},
  ["bd3f5d992016bd960ace629e99ebb7f6"] = {0,16},
}

local function greyDesk(B,x,y,n)
  local draw = surfaces(B,x,y)
  local w = 16*n
  for i = 0,n-1 do
    local p = panels(B,x+i,y)
    p(0x334,0,0,16,16,0,16,0,16,.625,.625)
    p(0x334,0,0,16,16,0,16,16,32,.625,.625)
    p(0x334,0,0,16,8,0,16,32,40,.625,.625)
  end
  local p = panels(B,x,y)
  draw(0,3,w,29,0,w,11,40,11,11)
  draw(0,32,w,4,0,w,40,40,11,6)
  ends(p,0x375,1,0,14,4,0,w,11,40,11,6)
  for _,leg in ipairs({1,w-6}) do
    draw(leg,36,5,3,leg,leg+5,40,40,6,0)
    ends(p,0x375,1,4,5,3,leg,leg+5,35,40,6,0)
  end
end
greyDesk = walled(greyDesk)

local function beds(B,x,y)
  if x == 0 then
    panels(B,x,y)(0x335,0,0,16,16,0,16,0,16,.625,.625)
    panels(B,x,y+1)(0x335,0,0,16,16,0,16,0,16.5,.625,.625)
  end
  for i = x,x+2,2 do
    local p,draw = panels(B,i,y),surfaces(B,i,y)
    draw(13,1,22,3,13,35,1,4,10,10)
    draw(13,2,22,2,13,35,4,4,10,6)
    draw(14,6,20,4,14,34,4,9,6,6)
    draw(12,10,24,17,12,36,9,27,6,6)
    draw(13,27,22,4,12,36,27,27,6,0)
    ends(p,B.midAt(i+1,y+1),2,6,12,6,12,36,4,27,6,0)
    ends(p,B.midAt(i+1,y),3,1,9,3,13,35,1,4,10,0)
  end
end

local museumHall = "582fc929f0f54a0bbfb2260f106ca695"

local function divider(B)
  local p = panels(B,15,2)
  for x = 16,17 do panels(B,x,6)(0x281,0,0,16,16,0,16,0,16,.625,.625) end
  p(0x281,0,0,16,16,0,16,96,112,.625,.625)
  p(0x2a2,0,0,16,16,0,16,112,128,.625,.625)
  p(0x282,0,0,16,12,0,16,0,12,.625,.625)
  p(0x293,0,0,16,16,0,16,12,80,12,12)
  local draw = surfaces(B,15,2)
  draw(0,76,48,13,0,48,80,96,12,12)
  draw(32,89,16,32,32,48,96,128,12,12)
  draw(0,89,32,7,0,32,96,96,12,0)
  p(0x29b,0,9,16,7,32,48,128,128,12,0)
  for _,edge in ipairs({{0,12,96},{16,12,80},{32,96,128},{48,80,128}}) do
    p(0x29c,1,9,14,7,edge[1],edge[1],edge[2],edge[3],12,0,.76,true)
  end
end

local function replacements(B,key)
  local ward = wards[key]
  if ward then beds(B,ward[1],ward[2]) end
  if rocketRows[key] then rocketMachines(B,rocketRows[key]) end
  furnishings(B,key)
  if key == restHouse then
    crates(B,10,9,2)
    crates(B,11,9,4)
    crates(B,12,9,4)
  elseif key == safari then
    panels(B,0,6)(0x290,0,0,16,16,0,16,0,16,.625,.625)
    panels(B,12,5)(0x290,0,0,16,16,0,16,0,16,.625,.625)
    crates(B,0,7,2)
    crates(B,12,7,3)
    for _,x in ipairs({0,1,11,12}) do
      panels(B,x,8)(0x290,0,0,16,16,0,16,0,16,.625,.625)
      crates(B,x,9,2)
    end
  elseif key == safariGate then
    for _,x in ipairs({0,1,7,8}) do
      panels(B,x,2)(0x2a2,0,0,16,16,0,16,0,16.5,.625,.625)
    end
    crates(B,0,7,6)
    crates(B,8,4,2)
    crates(B,8,7,1)
  elseif key == bikeShop then
    bikeCounter(B)
  elseif key == cottage then
    cottageSupplies(B)
  end
  if statues[key] then
    for _,p in ipairs(statues[key]) do statue(B,key,p) end
    if key == pewter then
      for _,p in ipairs(boulders) do boulder(B,p[1],p[2],p[3]) end
    end
  elseif key == dojo and B.snap.indoor then
    podium(B,3)
    podium(B,9)
  end
  if silphRows[key] then silphCabinets(B,silphRows[key]) end
  if key == upstairs then
    linkFloor(B)
  elseif key == lobby then
    for _,x in ipairs({7,10}) do
      panels(B,x,8)(0x2a8,2,1,5,12,8,24,10,30,9.125,9.125)
      figure(B,x,8,8,9,29)
    end
    terminal(B,0,9,36)
    panels(B,0,11)(0x281,0,0,16,16,0,16,0,16,0,0)
  elseif key == dayCare then
    nursery(B)
  elseif key == president then
    terminal(B,5,6,43)
  elseif key == joyful then
    gameCorner(B)
  elseif key == safari then
    desktop(B,3,4,key)
    desktop(B,8,4,key)
  elseif key == cottage then
    desktop(B,4,5,key)
  elseif key == research then
    labKey(B)
    labBench(B,2)
    labBench(B,7)
    labShelf(B,11)
    labShelf(B,13)
  elseif key == experiment then
    labMachine(B)
    labBook(B)
    labBench(B,7)
    desktop(B,2,3,key)
    desktop(B,2,6,key)
    books(B,13,6,12)
  elseif key == developers then
    desktop(B,0,8,key)
    desktop(B,4,8,key)
    desktop(B,0,11,key)
    condos(B,key)
    return function(x,y)
      if x >= 0 and x <= 6 and ((y == 8 or y == 10) and x ~= 3 or y == 13 and x <= 2) then
        panels(B,x,y)(0x281,0,0,16,16,0,16,0,16,0,0)
        return true
      end
      return false
    end
  elseif key == bedroom then
    copycat(B)
  elseif key == lounge or key == reception then
    condos(B,key)
  elseif cases[key] then
    club(B,key)
  elseif key == roofRoom then
    for x = 4,5 do panels(B,x,3)(0x29e,0,0,16,16,0,16,0,16,.625,.625) end
    for x = 4,5 do
      local p = panels(B,x,5)
      p(0x29e,0,8,16,8,0,16,8,16,.625,.625)
      p(0x29e,0,0,16,4,0,16,16,20,.625,.625)
      p(0x288,1,8,14,6,1,15,9,19,5,5)
      surfaces(B,x,5)(1,14,14,5,1,15,19,19,5,0)
      ends(p,0x288,3,14,10,2,1,15,9,19,5,0)
    end
    local draw = surfaces(B,8,1)
    draw(0,3,32,10,0,32,15,32,19,19)
    draw(0,13,32,19,0,32,32,32,19,0)
    ends(panels(B,8,1),0x29b,4,5,10,6,0,32,16,32,19,0)
  elseif machineRuns[key] then
    machinery(B,machineRuns[key])
  elseif kitchens[key] then
    kitchen(B,kitchens[key])
    if key == restaurant then dining(B) end
  end
end

local function replaced(key,x,y,model)
  if key == museumHall then return x == 15 and y == 2 end
  if key == second then return (x == 16 or x == 21) and (y == 14 or y == 18) end
  if key == tenth then return x == 13 and y == 14 or x == 11 and (y == 15 or y == 16) end
  local ward = wards[key]
  if ward and y == ward[2]+1 and (x == ward[1]+1 or x == ward[1]+3) then return true end
  if key == service then
    return x == 11 and y == 4 or x == 3 and (y == 8 or y == 9 or y == 11) or x == 9 and y == 9
  end
  if key == hotel and x == 1 and y == 5 then return true end
  if rocketRows[key] and rocketRows[key].engines and model.w == 3 and model.h == 3 then
    for _,pos in ipairs(rocketRows[key].engines) do
      if pos[1] == x and pos[2] == y then return true end
    end
  end
  local t = diningRooms[key]
  if t and (x == t[2] or x == t[3]) and (y == (t.y or 4) or y == 5 and not t.oneRow) then return true end
  if palms[key] and model.w == 1 and model.h == 2 then
    for _,p in ipairs(palms[key]) do
      if x == p[1] and y == p[2] then return true end
    end
  end
  if statueModels[key] then return statueModels[key][y*256+x] end
  if key == dojo then return y == 13 and (x == 3 or x == 9) end
  if key == research then
    return x == 6 and y == 1 or y == 4 and (x == 2 or x == 7) or y == 6 and (x == 11 or x == 13)
  end
  if key == upstairs then return y == 2 and (x == 3 or x == 8 or x == 12) end
  if key == lobby then
    return x == 0 and y == 9 and model.h == 3 or y == 8 and (x == 7 or x == 10)
  end
  if key == joyful then return y == 1 and (x == 1 or x == 6) end
  if key == restHouse then return x == 10 and y == 6 end
  if key == safariGate then return y == 3 and (x == 0 or x == 8) end
  if key == bikeShop then return x == 8 and y == 2 end
  if key == safari then
    return y == 4 and (x == 3 or x == 8) or x == 0 and y == 6 or x == 11 and y == 5
  end
  if key == cottage then return x == 4 and y == 4 end
  if key == experiment then
    return x == 2 and (y == 3 or y == 6) or x == 7 and y == 4 or x == 12 and y == 0
  end
  if key == lounge then return y == 6 and (x == 5 or x == 6) end
  if key == developers then
    return (y == 6 and x < 4) or (y == 9 and (x == 0 or x == 4)) or (y == 12 and x == 0) or (x == 3 and y == 13)
  end
  if key == roofRoom then return x == 8 and y == 2 end
  if cases[key] and key ~= trainers then
    if key == volunteer and x == 1 and y == 1 then return true end
    if key == fans and y == 0 and (x == 4 or x == 6) then return true end
    for _,p in ipairs(cases[key]) do
      if x == p[1] and y == p[2] then return true end
    end
    return false
  end
  if key == bedroom then return x == 3 and y == 4 end
  if key == restaurant then return x == 10 and (y == 2 or y == 3 or y == 8) end
  local k = kitchens[key]
  return k and x == k[1] and (y == 1 or y == 2) and model.w == 2 and model.h <= 2
end

local function warehouseBox(B,x,y,m)
  local p = panels(B,x,y)
  p(m,0,0,16,m == 0x395 and 16 or 9,0,16,0,16,7,7)
  if m == 0x099 then p(m,0,9,16,7,0,16,16,16,7,0) end
  for _,edge in ipairs({0,16}) do
    local neighbor = B.midAt(x+(edge == 0 and -1 or 1),y)
    if neighbor ~= 0x395 and neighbor ~= 0x099 then
      p(0x099,1,9,5,7,edge,edge,0,16,7,0,.76,true)
    end
  end
end

function Rooms.office(B, place)
  if replaced(B.snap.key,place.x,place.y,place.model) then return true end
  if not offices[B.snap.key] then return false end
  local x,y = place.x,place.y
  if B.snap.key == fifth and x == 25 and (y == 11 or y == 15) then
    B.sink = B.sinks.body
    desk(B,x,y,6,1,true)
    B.sink = B.sinks.vox
    return true
  end
  local first = B.midAt(x,y)
  if B.snap.key == "9788fa8a5dd0ba2610f7ee2aee1d074e" and (first == 0x395 or first == 0x099) then
    if place.model.h == 1 then
      B.sink = B.sinks.body
      warehouseBox(B,x,y,first)
      B.sink = B.sinks.vox
    end
    return true
  end
  if first ~= 0x2bb and first ~= 0x2b8 then return false end
  local w,h = place.model.w,place.model.h
  for j = y,y+h-1 do
    for i = x,x+w-1 do
      local m = B.midAt(i,j)
      if m == 0x2bb or m == 0x2c4 then
        local silph = B.snap.key ~= "9788fa8a5dd0ba2610f7ee2aee1d074e"
        B.sink = B.sinks.body
        desk(B,x,y,w,silph and h or h-1,silph)
        B.sink = B.sinks.vox
        return true
      end
    end
  end
  return false
end

local function hideout(B,top,desks)
  return function(x,y)
    for _, box in ipairs(desks) do
      local l,z,w,h = box[1],box[2],box[3],box[4]
      if x >= l and x < l+w and y >= z-1 and y <= z+h then
        local a,b,c,d = B.metatileUV(0x281)
        top(x,y,0,a,b,c,d,1)
        if x == l and y == z then desk(B,l,z,w,h,false) end
        return true
      end
    end
    return false
  end
end

local function counterLaptop(B,x,y,m)
  local panel = panels(B,x,y)
  if m == 0x374 then
    panel(0x373,3,2,10,10,2,16,6,22,6.125,6.125)
  else
    panel(0x31b,0,0,16,16,0,16,6,22,6.125,6.125)
  end
  laptop(B,x,y+6/16,m,6.125)
end

local function trophy(B)
  local panel = panels(B,9,11)
  panel(0x3b6,2,2,12,12,0,16,8,30,8.125,8.125)
  panel(0x3ae,2,13,12,2,0,16,10,24,11,11)
  panel(0x3a8,0,0,16,3,0,16,24,24,11,8,.95)
  for _, edge in ipairs({0,16}) do
    panel(0x3a8,2,0,12,3,edge,edge,10,24,11,8,.8,true)
  end
  local a,b,c,d = B.metatileUV(0x3ae)
  gymBall(B,9,11.5,11/16,a,b,c,d)
end

local function roundSeat(B,x,y,m)
  local p = panels(B,x,y)
  local a,b,c,d = B.metatileUV(m)
  local function point(u,z)
    return {x+u/16,7/16,y+z/16,a+(c-a)*u/16,b+(d-b)*(1+(z-2)*.7)/16,1}
  end
  B.vquad(point(5,2),point(11,2),point(13,5),point(3,5))
  B.vquad(point(3,5),point(13,5),point(13,9),point(3,9))
  B.vquad(point(3,9),point(13,9),point(11,12),point(5,12))
  p(m,5,8,6,3,5,11,12,12,7,5)
  p(m,3,6,2,3,3,5,9,12,7,5)
  p(m,11,6,2,3,11,13,12,9,7,5)
  ends(p,m,5,8,6,3,3,13,5,9,7,5)
  p(m,4,11,8,4,4,12,10,10,5,0)
  ends(p,m,5,11,6,4,4,12,4,10,5,0)
end

local function bench(B,x,y,m)
  local p = panels(B,x,y)
  local right = m == 0x363
  local l,r = right and 5 or 0,right and 16 or 11
  local u = right and 0 or 11
  local base = m+8
  p(m,u,2,5,13,u,u+5,2,30,12,12)
  p(base,u,5,5,9,u,u+5,30,30,12,0)
  local seam = right and 0 or 16
  local edge = right and 5 or 11
  p(base,u+1,1,3,12,edge,edge,2,30,12,0,.76,true)
  if B.midAt(x+(right and -1 or 1),y) ~= (right and 0x362 or 0x363) then
    p(base,u+1,1,3,12,seam,seam,2,30,12,0,.76,true)
  end
  p(m,l+2,12,7,4,l,r,7,25,6,6)
  local side = right and r or l
  p(base,l+2,10,7,4,side,side,7,25,6,0,.76,true)
  for _,z in ipairs({3,25}) do
    p(m,l,4,11,4,l,r,z,z+4,9,9)
    if z == 3 then p(m,l,8,11,3,l,r,7,7,9,6)
    else p(base,l,10,11,4,l,r,29,29,9,0) end
    p(m,l+2,8,7,3,side,side,z,z+4,9,0,.76,true)
  end
end

local silphLobby = "647499a849f61c4e37b340a59186501b"

function Rooms.bind(B, top, quad)
  local key = B.snap.key
  if key == museumHall then divider(B) return end
  local ground = replacements(B,key)
  if key == second then
    for x = 16,21,5 do
      greyDesk(B,x,14,3)
      greyDesk(B,x,18,3)
    end
  elseif key == tenth then
    greyDesk(B,13,14,2)
    greyDesk(B,11,15,2)
    panels(B,16,13)(0x335,0,0,16,16,0,16,0,16,.625,.625)
  end
  if ground then return ground end
  if hideouts[key] then return hideout(B,top,hideouts[key]) end
  if key == president then return trophy(B) end
  if key == silphLobby then counterLaptop(B,6,6,0x374) end
  if key == "62b4f7cccf9f336f43f75844c7512dc5" then counterLaptop(B,12,4,0x374) end
  if key == "f57cfc7f1b9a73c6378c11495e5906e0" then
    counterLaptop(B,5,12,0x391)
    counterLaptop(B,15,12,0x391)
  end
  if key == "6d13bd526c162df85d797b531c798300" then counterLaptop(B,13,6,0x391) end
  if silphRows[key] or key == silphLobby then
    local ward = wards[key]
    return function(x,y)
      local m = B.midAt(x,y)
      if not m then return false end
      local underBed = ward and x >= ward[1] and x <= ward[1]+4 and (y == ward[2] or y == ward[2]+1)
      if m == 0x312 or m == 0x386 or m == 0x31a then
        roundSeat(B,x,y,m)
      elseif m == 0x345 or m == 0x34a then
        cushion(panels(B,x,y),m,1,1,14,11,1,15)
      elseif m == 0x362 or m == 0x363 then
        bench(B,x,y,m)
      elseif not underBed and m ~= 0x36a and m ~= 0x36b and not (m >= 0x380 and m <= 0x382)
          and not (m >= 0x378 and m <= 0x37a) and m ~= 0x396 then
        return false
      end
      local floor = m == 0x386 and 0x336 or (m == 0x31a or underBed and x == ward[1]) and 0x335 or 0x334
      local a,b,c,d = B.metatileUV(floor)
      top(x,y,0,a,b,c,d,1)
      return true
    end
  end
  if stores[B.snap.key] then return storeFloor(B, top) end
  if B.snap.key == "254cb59c5d4a01c0319eb6a390258863" then return galley(B) end
  if key == dojo then return dojoScrolls(B, quad) end
  if B.snap.key == "a054ffb84f534532f534533901a437f5" then return giftTable(B, top, quad) end
  controls(B)
  if towerFloors[B.snap.key] then return towerPosts(B, top, quad) end
  local rules = layouts[B.snap.key]
  if not rules then return end
  local mid = B.midAt
  local function rule(x, y)
    local r = rules[mid(x, y)]
    if not r or (r.below and mid(x, y + 1) ~= r.below) then return end
    if r.above then
      local m = mid(x, y - 1)
      if m ~= r.above and (not r.alternate or m ~= r.alternate) then return end
    end
    return r
  end
  return function(x, y, u, v, U, V)
    local r = rule(x, y)
    if not r then return false end
    if r.height == 0 then
      local a, b, c, d = B.metatileUV(r.floor)
      top(x, y, 0, a, b, c, d, 1)
      return true
    end
    local h = r.height
    local cut = r.above and v or v + (V - v) * r.split
    if r.above then
      local a, b, c, d = B.metatileUV(mid(x, y - 1))
      if r.ball then
        top(x, y, h, a, b + (d-b)*12/16, c, d, 1)
        gymBall(B, x, y, h, a, b, c, d)
      else
        top(x, y, h, a, b, c, d, 1)
      end
    else
      top(x, y, h, u, v, U, cut, 1)
    end
    local monitor = mid(x, y) == 0x3ab and mid(x, y - 1) == 0x3a3 and rules[0x3a3]
    if monitor then
      local a, b, c, d = B.metatileUV(0x3a3)
      a, b = a + (c-a)*2/16, b + (d-b)/2
      local l, f, z, t = x+2/16, y+3/16, y+1/16, h+8/16
      quad(l,h,f,a,d,1, x+1,h,f,c,d,1, x+1,t,f,c,b,1, l,t,f,a,b,1)
      quad(x+1,h,z,a,b,0.6, l,h,z,c,b,0.6, l,t,z,c,b,0.6, x+1,t,z,a,b,0.6)
      quad(l,t,z,a,b,1, x+1,t,z,c,b,1, x+1,t,f,c,b,1, l,t,f,a,b,1)
      quad(l,h,z,a,d,0.7, l,h,f,a,d,0.7, l,t,f,a,b,0.7, l,t,z,a,b,0.7)
      quad(x+1,h,f,c,d,0.6, x+1,h,z,c,d,0.6, x+1,t,z,c,b,0.6, x+1,t,f,c,b,0.6)
    end
    local function side(a, b, c, d, shade, dx, dy)
      local neighbor = rule(x + dx, y + dy)
      local bottom = neighbor and neighbor.height or 0
      if bottom >= h then return end
      local l, t, right, low = u, cut, U, V
      if dy ~= 1 or t == low then
        if t == low then t = v + (V - v) * 0.5 end
        l = dx == 1 and right - (right - l) * 0.16 or l + (right - l) * 0.16
        right = l
      end
      low = low - (low - t) * bottom / h
      quad(a, bottom, b, l, low, shade, c, bottom, d, right, low, shade,
           c, h, d, right, t, shade, a, h, b, l, t, shade)
    end
    side(x, y+1, x+1, y+1, 0.85, 0, 1)
    side(x+1, y, x, y, 0.50, 0, -1)
    side(x, y, x, y+1, 0.65, -1, 0)
    side(x+1, y+1, x+1, y, 0.55, 1, 0)
    return true
  end
end

local frontMemo = setmetatable({}, { __mode = "k" })

function Rooms.fronts(snap)
  local memo = frontMemo[snap]
  local hash = snap.hash or "-"
  if memo and memo.hash == hash then return memo.fronts end
  local hit = {}
  frontMemo[snap] = { hash = hash, fronts = hit }
  local W, H, R, w, mids = snap.W, snap.H, snap.R or 0, snap.w, snap.mids
  if not (W and H and w and mids) then return hit end
  local floor, huge = math.floor, math.huge
  local sink = { pushRaw = function() end }
  local B = { snap = snap, sinks = { vox = sink, body = sink, cards = sink }, sink = sink, wall = 0 }
  function B.midAt(x, y)
    if x < -R or y < -R or x >= W + R or y >= H + R then return nil end
    return mids[(y + R) * w + x + R]
  end
  local function uv() return 0, 0, 1, 1 end
  B.metatileUV, B.tileUV, B.extraUV = uv, uv, uv
  local function box(...)
    if B.wall <= 0 then return end
    local x0, x1, top, z0, z1 = huge, -huge, -huge, huge, -huge
    for i = 1, select("#", ...) do
      local p = select(i, ...)
      x0, x1, top = math.min(x0, p[1]), math.max(x1, p[1]), math.max(top, p[2])
      z0, z1 = math.min(z0, p[3]), math.max(z1, p[3])
    end
    if top <= 1 / 16 then return end
    for cy = floor(z0), floor(z1 - 1e-6) do
      local f = math.min(z1, cy + 1)
      for cx = floor(x0), math.max(floor(x0), floor(x1 - 1e-6)) do
        local id = cy * 256 + cx
        local list = hit[id] or {}
        hit[id] = list
        list[#list + 1] = { x0, x1, f }
      end
    end
  end
  B.vquad = box
  function B.quad(x1, y1, z1, _, _, _, x2, y2, z2, _, _, _, x3, y3, z3, _, _, _, x4, y4, z4)
    box({ x1, y1, z1 }, { x2, y2, z2 }, { x3, y3, z3 }, { x4, y4, z4 })
  end
  function B.tri(x1, y1, z1, _, _, _, x2, y2, z2, _, _, _, x3, y3, z3)
    box({ x1, y1, z1 }, { x2, y2, z2 }, { x3, y3, z3 })
  end
  local function top(x, y, h)
    if type(h) == "number" and h > 0 then box({ x, h, y }, { x + 1, h, y + 1 }) end
  end
  local ok, fn = pcall(Rooms.bind, B, top, B.quad)
  if ok and type(fn) == "function" then
    for y = 0, H - 1 do
      for x = 0, W - 1 do
        B.wall = 0
        pcall(fn, x, y, 0, 0, 1, 1)
      end
    end
  end
  return hit
end

return Rooms
