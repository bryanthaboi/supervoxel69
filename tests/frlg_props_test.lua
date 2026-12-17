local root = arg[0]:match("^(.*)/tests/") or "."
local Rooms = dofile(root .. "/gen3/RoomFixtures.lua")

local function details(key)
  local tops = {}
  Rooms.bind({
    snap = { key = key, indoor = true },
    metatileUV = function(id) return id, 0, id + 1, 1 end,
    vquad = function(a, b, c, d)
      for _, p in ipairs({a,b,c,d}) do
        assert(p[2] >= 8/16 and p[2] <= 15/16)
        assert(p[5] >= 0 and p[5] <= 1)
      end
      if a[2] == b[2] and b[2] == c[2] and c[2] == d[2] then
        local k = math.floor(a[1]) .. "/" .. (a[2]*16)
        tops[k] = (tops[k] or 0) + 1
      end
    end,
  })
  return tops
end

local kitchen = details("254cb59c5d4a01c0319eb6a390258863")
for x, count in pairs({[3]=4, [7]=7, [11]=4, [6]=1, [8]=1, [9]=1}) do
  assert(kitchen[x .. "/10"] == count * 3, "plate caps at column " .. x)
end
assert(kitchen["4/15"] == 2 and kitchen["12/15"] == 2 and not kitchen["8/15"], "both sink taps")
assert(not next(details("e60dd28ab8367cbad5e925d3b6074428")), "Rustboro Gym")

local label, drawer, racks = 0, 0, 0
local B = {
  snap = {key="987676ec31ae0a36652ddbcdeb0ce305"},
  sinks = {body={},vox={}},
  midAt = function(x,y) return y * 16 + x end,
  metatileUV = function(id) return id, 0, id+1, 1 end,
  vquad = function(a,b,c,d)
    for _, p in ipairs({a,b,c,d}) do
      assert(p[5] >= 0 and p[5] <= 1)
    end
    if a[2] == c[2] and a[1] == 1 and a[4] == 16/256 then
      assert(a[2] == 9/16 and a[5] == 37/256 and c[5] == 48/256)
      label = label + 1
    elseif a[1] == 3 and a[3] == 49/16 and c[3] == a[3] and c[2] == 9/16 then
      assert(a[2] == 13/16)
      drawer = drawer + 1
    elseif a[3] == 7 and c[3] == 7 and c[2] == 0 then
      assert(a[5] == 6/16 and c[5] == 1)
      racks = racks + 1
    end
  end,
}
for _, x in ipairs({0,7,8,10}) do Rooms.mart(B,{x=x,ox=0,oy=0},256,256) end
assert(label == 1 and drawer == 1 and racks == 3)
B.snap.key = "5560bdd1a3f524dbc9864fbf09051692"
local screens = 0
B.vquad = function(a,_,c)
  if a[2] == 19/16 and c[2] == 16/16 then
    assert(a[3] == c[3])
    screens = screens + 1
  end
end
for _, y in ipairs({7,10}) do Rooms.mart(B,{x=0,y=y}) end
assert(screens == 4)
B.snap.key = "35d1f866f609cad50e50233e07e0218d"
local fronts = 0
B.vquad = function(a,_,c)
  if a[3] == 15 and c[3] == 15 and c[2] == 0 then
    assert(a[2] == 9/16 and a[5] == 6/16)
    fronts = fronts + 1
  end
end
for _, x in ipairs({7,10}) do Rooms.mart(B,{x=x,y=12}) end
assert(fronts == 4)
local corner, keys = 0, 0
B.vquad = function(a,_,c)
  if a[3] == 15 and c[3] == 15 and c[2] == 0 then
    assert(a[2] == 8/16)
    corner = corner + 1
  elseif a[2] == 17/16 and c[2] == 12/16 then
    assert(a[3] == 6 and c[3] == 109/16)
    keys = keys + 1
  end
end
B.snap.key = "4a684687f4b315816a174bc79e459038"
Rooms.mart(B,{x=7,y=12})
B.snap.key = "2a841fce77ac4f6a62dcd10c4b7fa231"
Rooms.mart(B,{x=2,y=6})
assert(corner == 1 and keys == 1)
B.snap.key = "35d1f866f609cad50e50233e07e0218d"
B.midAt = function(x) return x == 3 and 0x303 or 0x300 end
local floor = Rooms.bind(B,function(_,_,h,u) assert(h == 0 and u == 0x2c0) end)
assert(floor(3,10) and not floor(1,11))
print("PASS SS Anne galley, Mart, Celadon screens and Rustboro control")

local function office(key,grid)
  local faces = {}
  local board = {
    snap = {key=key,indoor=true},
    sinks = {body={},vox={}},
    midAt = function(x,y) return grid[y+1][x+1] end,
    metatileUV = function(id) return id,0,id+1,1 end,
    vquad = function(a,b,c,d)
      for _, p in ipairs({a,b,c,d}) do
        assert(p[5] >= 0 and p[5] <= 1)
      end
      if a[2] == b[2] and c[2] == d[2] and a[2] > d[2] and a[1] ~= b[1] then
        local id = math.floor(a[4])
        if id == 0x391 or id == 0x374 or id == 0x2c4 then
          assert(math.abs(a[1]-b[1]) >= 8/16 and a[2]-d[2] == 10/16)
        end
        faces[id] = (faces[id] or 0)+1
      end
    end,
  }
  return board,faces
end

local display,faces = office("c37e637436525a147ee13870888c6137")
display.midAt = function(_,y) return ({[6]=0x3ef,[7]=0x62,[8]=0x3f7})[y] end
Rooms.bind(display)
assert(faces[0x3a8] == 1, "Silph president's display base")
local warehouse,devices = office("9788fa8a5dd0ba2610f7ee2aee1d074e",
  {{0x2bb,0x2c4},{0x2c3,0x2c4},{0x2c0,0x2c2}})
assert(Rooms.office(warehouse,{x=0,y=0,model={w=2,h=3}}))
assert(devices[0x2c3] == 1 and devices[0x2c4] == 2, "warehouse printer and both laptop screens")
assert(warehouse.sink == warehouse.sinks.vox)
local lab,monitors = office("f57cfc7f1b9a73c6378c11495e5906e0")
lab.midAt = function(x,y)
  if x >= 32 then return 0x38a+(x%2)+(y-8)*2 end
  if x%2 == 1 then return y == 9 and 0x37c or 0x384 end
  return ({0x37d,0x385,0x37e})[y-7]
end
local clear = Rooms.bind(lab,function(_,_,h,u) assert(h == 0 and u == 0x334) end)
lab.midAt = function(x) return x end
assert(clear(0x380,0) and clear(0x382,0) and not clear(0x383,0))
assert(monitors[0x391] == 2, "Silph 3F left-hand laptops")
local hall,reception = office("647499a849f61c4e37b340a59186501b")
Rooms.bind(hall)
assert(reception[0x374] == 1)
local other = office("e60dd28ab8367cbad5e925d3b6074428")
assert(not Rooms.office(other,{}))
local bunker,hardware = office("d417beaf203ad95d234af91ec971de78")
bunker.midAt = function(x,y)
  if x == 16 or x == 17 then return (y == 23 and 0x318 or 0x310)+x-16 end
  if y >= 20 then
    return ({[1]={0x2ff,0x307,0x30f},[6]={0x289,0x306,0x30e}})[x][y-19]
  end
  return ({[15]={0x2bb,0x2b9,0x2c4},[16]={0x2c3,0x2b9,0x2ba}})[y][x-2]
end
local drawDesk = Rooms.bind(bunker,function(_,_,h,u) assert(h == 0 and u == 0x281) end)
assert(drawDesk(3,15) and drawDesk(4,17) and not drawDesk(3,18))
assert(hardware[0x2c4] == 1 and hardware[0x2c3] == 1)
print("PASS Silph Co, Rocket Hideout and Five Island equipment")

local function fixtures(key, tile)
  local board = office(key)
  board.midAt = tile or function(x,y) return y*32+x end
  local surfaces = {}
  board.vquad = function(a,b,c,d)
    for _,p in ipairs({a,b,c,d}) do
      assert(p[5] >= 0 and p[5] <= 1 and p[2] >= 0)
    end
    surfaces[#surfaces+1] = {a,b,c}
  end
  local ground = Rooms.bind(board)
  local function count(high,low,depth)
    local n = 0
    for _,s in ipairs(surfaces) do
      local a,b,c = unpack(s)
      if a[1] < b[1] and a[2]*16 == high and c[2]*16 == low
          and (c[3]-a[3])*16 == depth then n = n+1 end
    end
    return n
  end
  return count,board,ground,surfaces
end

for _,case in ipairs({
  {"abe536ca1b076bc8419189005850f69f",3,4,2,2},
  {"631d42c3d5da56d723e00ecd91d4f596",4,4,1,1},
  {"2bf867a261f39900d5f1878f56239a54",0,9,6,3},
  {"e3a9c4cbc8ddfbe8e8bff7edae2ee38a",2,3,4,4},
}) do
  local count,board,ground = fixtures(case[1])
  assert(count(21,21,9) == case[4], "CRT lids")
  assert(count(20,20,11) == case[5], "tower lids")
  assert(Rooms.office(board,{x=case[2],y=case[3]}))
  assert(not Rooms.office(board,{x=1,y=0}))
  if ground then assert(ground(0,10) and not ground(3,10)) end
end
local restaurant = fixtures("853425f45019c0ebeb9d67e5c5866793")
assert(restaurant(8,0,0) == 5 and restaurant(17,10,0) == 1, "counter and tap")
local bedroom = fixtures("f4d70aacc85c1ae31af39d8e5fbe3758")
assert(bedroom(19,6,0) == 1 and bedroom(4,4,10) == 1, "TV and console")
local machines = fixtures("7ab4de863456b7cf5a002b67b59bf7ed",function() return 0x31d end)
assert(machines(16,16,10) == 8, "Mansion 2F machine tops")
print("PASS desktop computers, Copycat, restaurant and mansion equipment")

local power,_,_,panels = fixtures("94110808f1b0fbd89fad83aa78e599a9",function(x,y)
  if x == 29 and y == 15 or x == 27 and y == 35 then return 0x310 end
  return 0x2ef
end)
assert(power(16,16,10) == 11 and power(23,23,7.5) == 2, "Power Plant short and tall lids")
local fronts = 0
for _,face in ipairs(panels) do
  local a,b,c = unpack(face)
  if a[1] < b[1] and a[2] > c[2] then
    assert(a[3] == c[3] and a[5] < c[5])
    if c[2] == 0 then
      assert(a[5] == 0 and c[5] == .5)
      fronts = fronts+1
    end
  end
end
assert(monitors[0x37e] == 2 and monitors[0x384] == 2, "Silph 3F cabinet bases")
assert(monitors[0x38e] == 2 and monitors[0x38f] == 2, "Silph 3F glass bases")
assert(fronts == 13, "Power Plant lower controls face forward")
assert(restaurant(11,11,3) == 4 and restaurant(11,11,13) == 9, "restaurant chair backs")
assert(restaurant(.625,.625,7) == 1 and restaurant(.625,.625,4) == 1, "right edge floor decals")
local club = fixtures("c2ed74d9713bbd518732f1af5cc02f51")
assert(club(9,0,0) == 8, "Saffron side cases")
assert(club(11,0,0) == 4 and club(15,15,10) == 2, "Saffron seats and drawers")
assert(club(6.125,6.125,10) == 1 and club(6.125,6.125,7) == 1, "divider behind cabinets")
assert(club(.625,.625,11) == 2, "club edge decals")
assert(club(.625,.625,7) == 2 and club(.625,.625,32) == 0, "rug ends behind table legs")
local _,lounge = fixtures("7f755ec4d8cfd5989f5c6a355d55dc02")
local _,dev = fixtures("2bf867a261f39900d5f1878f56239a54")
for x = 0,6 do
  assert((Rooms.office(lounge,{x=x,y=6}) or false) == (x >= 5))
  assert((Rooms.office(dev,{x=x,y=6}) or false) == (x < 4))
end
local roof,room = fixtures("e4da0476e46ab528f157125657430dd4")
assert(roof(19,19,17) == 2 and Rooms.office(room,{x=8,y=2}), "roof room bookcase")
assert(not Rooms.office(room,{x=7,y=3}))
local cases,fans = fixtures("9c329fb8f121e82d9aa11d58973aeb77")
assert(Rooms.office(fans,{x=4,y=0}) and Rooms.office(fans,{x=6,y=0}))
assert(not Rooms.office(fans,{x=0,y=0}))
assert(cases(9,0,0) == 4 and Rooms.office(fans,{x=11,y=7}))
for _,key in ipairs({"f276127d0db8e0e1fef147e2b490e42b","086f6220748448863b606833f8c27f16"}) do
  local count,board = fixtures(key)
  assert(count(9,0,0) == 2 and Rooms.office(board,{x=0,y=4}))
  assert(not Rooms.office(board,{x=1,y=4}))
end
local control = fixtures("7003facb266341bca3551a37bbcaa41a")
assert(control(9,0,0) == 0, "Route 5 keeps its model")
print("PASS Power Plant, restaurant seating, bookcases and fan clubs")

local function pc(key,x,y,screen)
  local count,board,_,facesDrawn = fixtures(key,function(i,j)
    if x == i and y+1 == j then return screen end
    return j*32+i
  end)
  local seen = 0
  for _,face in ipairs(facesDrawn) do
    local a,b,c = unpack(face)
    if math.floor(a[4]) == screen and a[1] < b[1] then
      if a[2] == c[2] then
        assert(c[5] <= 1/16, "PC lid ends before the screen")
      else
        assert(a[3] == c[3] and a[5] == 1/16 and c[5] == 1, "vertical PC screen and keyboard")
        seen = seen+1
      end
    end
  end
  assert(seen == 1, "one upright PC screen")
  return count,board
end

local link,upstairs = pc("391cf103e8baf09a237d185a0fa2a357",3,2,0x62)
assert(link(19,9,0) == 2, "two upright link displays")
for _,x in ipairs({3,8,12}) do assert(Rooms.office(upstairs,{x=x,y=2})) end
assert(not Rooms.office(upstairs,{x=3,y=0}))
local _,tower = pc("1295a76f0318a5800bb4aa81857952b3",0,9,0x63)
assert(Rooms.office(tower,{x=0,y=9,model={h=3}}))
assert(not Rooms.office(tower,{x=0,y=9,model={h=8}}))
local seats = pc("7003facb266341bca3551a37bbcaa41a",10,0,0x62)
assert(seats(5,5,13) == 4, "Route 5 raised stools")
pc("c37e637436525a147ee13870888c6137",5,6,0x62)
local counter,joy = fixtures("d094b9046facb283a0ec9ee9822360a9")
assert(counter(10,0,0) == 6, "two three-cell counter fronts")
assert(Rooms.office(joy,{x=1,y=1}) and Rooms.office(joy,{x=6,y=1}))
assert(not Rooms.office(joy,{x=5,y=3}), "keep the gate")
print("PASS Center 2F displays, PCs, Route 5 stools and Joyful Game Corner")

for _,case in ipairs({
  {"2a51a938f5bc052d6c6f687dff2c819f",15,19,2},
  {"ad00c031fb51263a294dd84b99132bdc",4,11,2},
  {"2d047654a31c7ab8acf21ee732302f59",6,16,2},
  {"438efd1f4eec7b39189111a1549b910f",3,16,2},
  {"c9e8ed570787383d383446f505205302",4,16,2},
  {"917d721275c06e14590ee07e227edf8a",4,18,2},
  {"b1a8efa60cf85d1d9dad9e631c0e9bff",23,19,2},
  {"b182928c98d77c5d7fa8a2565a92d12b",12,20,2},
  {"43274bbcb88cbf2094878d1136c16781",4,1,6},
  {"2177f5333d3c753646419e8e8ba44d68",1,16,10},
}) do
  local count,board,_,faces = fixtures(case[1])
  assert(count(28,25,0) == case[4], "statue eyes face forward")
  assert(count(14,0,0) == case[4], "plinth fronts")
  assert(count(30,29,0) == 2*case[4], "separate stone ear tips")
  for _,face in ipairs(faces) do
    local a,b,c = unpack(face)
    if a[2]*16 == 30 and c[2]*16 == 29 and a[1] < b[1] then
      local u = a[4]%1*16
      assert((u == 3 or u == 11) and (b[4]-a[4])*16 == 2, "exclude floor between ears")
    end
  end
  assert(Rooms.office(board,{x=case[2],y=case[3]}))
  assert(not Rooms.office(board,{x=0,y=0}))
  if case[2] == 4 and case[3] == 11 then
    local caps = 0
    for _,q in ipairs(faces) do
      if q[1][2] == 10/16 and q[3][2] == 10/16 then caps = caps+1 end
    end
    assert(caps == 42 and Rooms.office(board,{x=3,y=7}), "14 faceted rocks")
  end
end
local lobbyCount = fixtures("1295a76f0318a5800bb4aa81857952b3")
assert(lobbyCount(23,20,0) == 4, "two figures across metatile seams")
local podium = fixtures("e26dbc1e6524c4f006df55e65e36d948")
assert(podium(16,0,0) == 2, "joined dojo pedestals")
local lab,labBoard = fixtures("41284580a2185d060b27abc2aac89a61")
assert(lab(18,18,12) == 2 and lab(18,8,0) == 2 and lab(27,20,0) == 4, "lab equipment and cartons")
assert(Rooms.office(labBoard,{x=7,y=4}) and not Rooms.office(labBoard,{x=6,y=5}))
local fossil = fixtures("e3a9c4cbc8ddfbe8e8bff7edae2ee38a")
assert(fossil(18,18,12) == 1 and fossil(18,8,0) == 1 and fossil(25,25,7) == 2, "experiment bench and dome")
assert(lab(16,16,7) == 1 and Rooms.office(labBoard,{x=6,y=1}), "key above the stand")
assert(fossil(15,12.25,5) == 1 and fossil(15,12.25,-6) == 1 and fossil(12.25,12.25,12) == 1, "paper below the angled book")
print("PASS gym and league statues, dojo, rocks and lab fixtures")

for _,case in ipairs({
  {"13c66fb4c7dcf8743f90474d641df2eb",10,3,10,6},
  {"abe536ca1b076bc8419189005850f69f",13,6,11,5},
  {"3b1e8463f26948a714d9b8e2aabdeb7a",9,3,8,3},
}) do
  local _,board,_,faces = fixtures(case[1])
  local lids,fronts,underlay,pots = 0,0,0,0
  for _,q in ipairs(faces) do
    local a,b,c = unpack(q)
    if a[1] < b[1] and a[4] == 0x29f then
      assert(a[2] == c[2] and c[5] == 12/16, "crate inset only on top")
      lids = lids+1
    elseif a[1] < b[1] and a[4] == 0x2a6 then
      assert(a[3] == c[3] and a[5] == 8/16 and c[5] == 15/16, "crate drawers only on front")
      fronts = fronts+1
    elseif a[4] == 0x290 and a[2]*16 == .625 and c[2] == a[2] then
      underlay = underlay+1
    elseif a[4] == 0x2a2 and a[3] == 2 and c[3] == 3+0.5/16 and a[2] == c[2] and a[2]*16 > .5 then
      pots = pots+1
    end
  end
  assert(lids == case[2] and fronts == case[3], "Safari crate rows")
  if case[2] == 13 then assert(underlay == 6, "clear the six exposed crate prints") end
  if case[2] == 9 then assert(pots == 4, "orange tile under the four entrance pots") end
  assert(Rooms.office(board,{x=case[4],y=case[5]}))
end
local shop,bike = fixtures("3a845f2e5b7c2a80b3c35caa1f430a3d")
assert(shop(25,25,12) == 1 and shop(23,16,12) == 1 and shop(16,12,0) == 1, "bike register")
assert(shop(21,21,14) == 4 and shop(10,0,0) == 1, "parts shelves and carton")
assert(Rooms.office(bike,{x=8,y=2}) and not Rooms.office(bike,{x=9,y=3}))
local supplies = fixtures("631d42c3d5da56d723e00ecd91d4f596",function(x,y)
  if x == 0 and (y == 3 or y == 7) then return 0x2b3 end
  if x == 14 and (y == 3 or y == 5) then return 0x2a4 end
  return 0x290
end)
assert(supplies(10,10,16) >= 7 and supplies(10,10,14) >= 4, "cottage boxes")
print("PASS Safari crates, bike shop and cottage")

local _,_,_,cottagePC = fixtures("631d42c3d5da56d723e00ecd91d4f596")
local raised, floorRows = 0, {}
for _,s in ipairs(cottagePC) do
  local a,b,c = unpack(s)
  if a[1] >= 4 and a[1] < 6 then
    if math.max(a[2],c[2]) > 1/16 then
      assert(math.max(a[3],b[3],c[3]) <= 6, "Sea Cottage PC stays on its collision row")
      raised = raised+1
    elseif a[2]*16 == .125 and c[2]*16 == .125 then
      floorRows[math.floor(math.min(a[3],c[3]))] = true
    end
  end
end
assert(raised > 0 and floorRows[4] and floorRows[5] and floorRows[6], "Sea Cottage PC and floor")
print("PASS Sea Cottage PC row")

local viewers,_,_,faces = fixtures("d5617b0ef7efce3266a538e6c7c44141")
assert(viewers(19,19,9) == 4 and viewers(19,11,0) == 4, "four upright binocular barrels")
assert(viewers(12,2,0) == 2 and viewers(16,13,0) == 4, "two stands and four eyepieces")
assert(viewers(11,11,12) == 5 and viewers(5,5,12) == 5, "five gatehouse seats")
for _,q in ipairs(faces) do
  local a,_,c = unpack(q)
  if a[2]*16 == 19 and c[2]*16 == 19 then
    assert(c[5] == 7/16, "eyepieces stay off the barrel tops")
  elseif a[2]*16 == 11 and c[2]*16 == 11 then
    assert(a[5] == 1/16 and c[5] == 7/16 and (c[4]-a[4])*16 == 5, "blue back trim")
  elseif a[2]*16 == 5 and c[2]*16 == 5 then
    assert(a[5] == 4/16 and c[5] == 12/16 and (c[4]-a[4])*16 == 7, "blue seat border")
  end
end
for _,case in ipairs({
  {"1f36a604293f25b1863260322ce801f3",4},
  {"d663bb8cf676c4aa00c25b6d5e43f21e",2},
}) do
  local count,board = fixtures(case[1])
  assert(count(17,10,0) == 1 and Rooms.office(board,{x=8,y=1,model={w=2,h=2}}), "Sevii sink")
  assert(count(5,5,12) == case[2] and count(11,11,12) == case[2], "Sevii cushions and backs")
  assert(count(16,7,0) == 2, "clean wall behind tap")
  assert(Rooms.office(board,{x=4,y=4,model={w=1,h=1}}))
  assert(not Rooms.office(board,{x=5,y=4,model={w=2,h=2}}))
end
local pots,potBoard = fixtures("41964f4bd250d2a253e614c912c9c7dd")
assert(pots(8,8,8) == 6 and pots(17,8,0) == 6, "six potted palms")
assert(Rooms.office(potBoard,{x=0,y=2,model={w=1,h=2}}))
assert(not Rooms.office(potBoard,{x=0,y=2,model={w=1,h=9}}))
for _,case in ipairs({
  {"132abf7dce04c244a9b1eafbdd359913",0x0cc,4},
  {"09c7052b0e25dd8d24c8941e020ded90",0x12c,4},
  {"fca93799c487ded07b0fbf9a8bc54e63",0x2e5,2},
  {"2d28e75721282fd3552646e071ec1135",0x12c,4},
}) do
  local count,_,_,quads = fixtures(case[1])
  local rug = 0
  for _,q in ipairs(quads) do
    if q[1][2] == .625/16 and q[1][4] == case[2] then rug = rug+1 end
  end
  assert(rug == case[3]+2 and count(5,5,12) == case[3], "rug clears the table and seat prints")
end
local single = fixtures("cfcb2e964f7c238f2ce3b2a63ad25899")
assert(single(.625,.625,32) == 3 and single(.625,.625,16) == 6 and single(5,5,12) == 1, "single chair and joined rug")
local _,_,_,burgled = fixtures("9461ded81bf422fb20a6d645aa2413a5")
local angled,straight = 0,0
for _,q in ipairs(burgled) do
  local a,b,c = unpack(q)
  if a[2]*16 == 5 and c[2]*16 == 5 then
    if a[3] == b[3] then straight = straight+1 else angled = angled+1 end
  end
end
assert(angled == 2 and straight == 2, "two chairs askew in the burgled house")
print("PASS gatehouse binoculars, chairs, palms and island kitchens")

local hotel = fixtures("bbf53eab083774f045fb64ca2361beb9")
assert(hotel(5,5,12) == 8 and hotel(5,0,0) == 8, "eight hotel stools")
assert(hotel(.625,.625,16) == 19, "carpet under both tables and stools")
local terrace = fixtures("b3e72269aa26b3c2b57951c48ba730fd")
assert(terrace(11,11,12) == 4 and terrace(5,5,12) == 4, "roof chair backs and seats")
assert(terrace(.625,.625,32) == 3, "rug under the terrace set")
local demos = fixtures("5560bdd1a3f524dbc9864fbf09051692")
assert(demos(5,5,12) == 4 and demos(5,0,0) == 4, "four demo stools")
assert(roof(.625,.625,16) == 2, "floor behind notebook desk")
local tap,volunteer = fixtures("f276127d0db8e0e1fef147e2b490e42b")
assert(tap(17,10,0) == 1 and tap(10,0,0) == 2, "Lavender tap and drawers")
assert(Rooms.office(volunteer,{x=1,y=1}) and not Rooms.office(volunteer,{x=3,y=0}))
print("PASS Celadon seating, roof room and Lavender sink")
local service,desk = fixtures("18a67bea6ae27db4441513ab9728962a")
assert(service(9,9,16) == 1 and service(9,0,0) == 12, "continuous counter and green trim")
assert(service(26,26,10) == 2 and service(8,0,0) == 2, "two phones and stands")
assert(service(14,12,7) == 1 and service(12,10,7) == 1, "sloping directory")
for _,pos in ipairs({{11,4},{3,8},{3,9},{9,9},{3,11}}) do
  assert(Rooms.office(desk,{x=pos[1],y=pos[2]}))
end
assert(not Rooms.office(desk,{x=10,y=3}))
print("PASS Celadon service counter and phones")
assert(hotel(12,12,44) == 1 and hotel(11,0,0) == 1, "hotel sofa back and upright panel")
assert(roof(5,5,10) == 2, "two roof room stools")
local oak = fixtures("02b6d52993efccf9a2f12fba5aab1a8b")
assert(oak(16,8,0) == 1, "wall over the spare desk")
local equipment,hideout,_,parts = fixtures("16275565ffbc7c80213c9fea4db3181a",function(x)
  return x == 4 and 0x307 or 0x306
end)
local fins = 0
for _,q in ipairs(parts) do
  if q[1][2] == 21/16 and q[3][2] == 21/16 then fins = fins+1 end
end
assert(equipment(26,26,12) == 6 and fins == 6, "generator caps and fins")
assert(equipment(15,15,10) == 7 and equipment(20,20,6) == 1, "eight hideout cabinet lids")
assert(Rooms.office(hideout,{x=17,y=0,model={w=3,h=3}}))
assert(not Rooms.office(hideout,{x=5,y=19,model={w=1,h=2}}))
assert(equipment(.625,.625,16) == 46, "hideout floor and flat wall behind equipment")
local warehouse = fixtures("9788fa8a5dd0ba2610f7ee2aee1d074e")
assert(warehouse(32,16,0) == 3 and warehouse(16,0,0) == 3, "warehouse upright wall")
print("PASS Rocket equipment and floor")

do
  local seats = office("647499a849f61c4e37b340a59186501b")
  local mid, tops, fronts, floorId = nil, {}, {}, nil
  seats.midAt = function(x) return x == 2 and mid or 0x334 end
  seats.vquad = function(a,b,c,d)
    assert(a[5]>=0 and c[5]<=1)
    if a[1] == b[1] then return end
    local h = a[2]*16
    if a[2] == d[2] then
      tops[h] = (tops[h] or 0)+1
    elseif a[3] == d[3] then
      fronts[h] = math.floor(a[4])
    end
  end
  local draw = Rooms.bind(seats,function(_,_,h,u)
    assert(h == 0)
    floorId = u
  end)
  assert(draw,"Silph waiting area")
  for _,m in ipairs({0x312,0x386,0x31a,0x345,0x34a,0x362,0x363,0x36a,0x36b}) do
    mid,tops,fronts,floorId = m,{},{},nil
    assert(draw(2,4) and floorId == (m == 0x386 and 0x336 or m == 0x31a and 0x335 or 0x334))
    if m == 0x312 or m == 0x386 or m == 0x31a then
      assert(tops[7] == 3 and fronts[7] == m and fronts[5] == m)
    elseif m == 0x345 or m == 0x34a then
      assert(tops[5] == 1 and fronts[5] == m)
    elseif m == 0x362 or m == 0x363 then
      assert(tops[12] == 1 and tops[6] == 1 and tops[9] == 2 and fronts[12] == m+8)
    else
      assert(not next(tops) and not next(fronts))
    end
  end
  mid = 0x343
  assert(not draw(2,4))
end

do
  local fifth,panels = fixtures("d6a202ded749291bb8f3b88c0384ec25",function(x,y)
    if y == 11 or y == 15 then return (x == 28 and y == 11 or x == 25 and y == 15) and 0x397 or 0x2b9 end
    return 0x334
  end)
  for _,y in ipairs({11,15}) do
    assert(Rooms.office(panels,{x=25,y=y,model={w=6,h=1}}))
  end
  assert(fifth(6,6,16) == 12 and fifth(6.125,6.125,6) == 2 and fifth(6.125,6.125,8) == 2)
  for _,ward in ipairs({{"0e35442d0285c7c71ea62bc8a0f5987b",19,8},{"bd3f5d992016bd960ace629e99ebb7f6",0,16}}) do
    local h,room = fixtures(ward[1])
    assert(h(10,10,3) == 6 and h(6,0,0) == 6)
    for i = 1,3,2 do assert(Rooms.office(room,{x=ward[2]+i,y=ward[3]+1})) end
    assert(not Rooms.office(room,{x=ward[2]+2,y=ward[3]+1}))
  end
end
print("PASS Silph seating, fifth floor desks and beds")

do
  local desks,room = fixtures("9693340ddc685621a456b7cd549e977c",function(x,y)
    if x == 16 and y == 12 then return 0x37c end
    return 0x334
  end)
  assert(desks(11,6,0) == 4 and desks(6,0,0) == 4 and desks(16,16,10) == 1)
  for _,pos in ipairs({{13,14},{11,15},{11,16}}) do
    assert(Rooms.office(room,{x=pos[1],y=pos[2]}))
  end
  assert(not Rooms.office(room,{x=3,y=15}))
  local tables,_,_,faces = fixtures("84f5a9529c392c0c5027ca0f96890eae",function() return 0x334 end)
  assert(tables(11,6,0) == 12 and tables(6,0,0) == 8 and tables(.625,.625,8) == 12)
  for _,face in ipairs(faces) do
    local a,b,c = unpack(face)
    if a[1] < b[1] and a[2] == 6/16 and c[2] == 0 then
      assert(b[1]-a[1] == 5/16 and (c[3] == 16.5 or c[3] == 20.5), "Silph 2F desk feet at the floor shading")
    end
  end
end

do
  local count,board,_,faces = fixtures("9788fa8a5dd0ba2610f7ee2aee1d074e",function(x,y)
    if x == 1 then return y == 9 and 0x395 or 0x099 end
    return 0x281
  end)
  for _,item in ipairs({{9,1},{9,2},{10,1}}) do
    assert(Rooms.office(board,{x=1,y=item[1],model={w=1,h=item[2]}}),"Five Island stacked boxes")
    assert(board.sink == board.sinks.vox)
  end
  assert(count(7,7,16) == 2 and count(7,0,0) == 1)
  local front = faces[#faces-2]
  assert(front[1][3] == 11 and front[1][5] == 9/16 and front[3][5] == 1)
  assert(not Rooms.office(board,{x=2,y=9,model={w=1,h=1}}))
  local floor,hall,_,tiles = fixtures("582fc929f0f54a0bbfb2260f106ca695")
  assert(floor(.625,.625,16) == 4 and tiles[1][1][4] == 0x281 and tiles[2][1][1] == 17)
  assert(floor(12,0,0) == 3 and Rooms.office(hall,{x=15,y=2}))
  assert(not Rooms.office(hall,{x=16,y=8}))
  for _,q in ipairs(tiles) do
    for _,v in ipairs(q) do assert(v[3] >= 2 and v[3] <= 10, "museum divider bounds") end
  end
end
print("PASS Five Island carton tops and museum divider floor")

do
  for key,total in pairs({d417beaf203ad95d234af91ec971de78=6,["16275565ffbc7c80213c9fea4db3181a"]=20}) do
    local bins,_,_,quads = fixtures(key,function() return 0x310 end)
    assert(bins(16,16,16) == 4 and bins(16,0,0) == 2)
    local backs = 0
    for _,q in ipairs(quads) do
      if math.floor(q[1][4]) == 0x291 and q[1][2] == .625/16 then backs = backs+1 end
    end
    assert(backs == total)
  end
end
print("PASS Rocket cabinets and containers")
