local root = arg[0]:match("^(.*)/tests/") or "."
local function noop() end
local draws = {}
local libs = {
  Voxel3D = {
    newMesh = function(vertices) return vertices end,
    pushQuad = noop,
    draw = function(vertices, _, m)
      draws[#draws+1] = { m[4], m[8], m[12], #vertices }
    end,
  },
}
local V = { generation = 1 }
function V.require(name)
  if not libs[name] then libs[name] = assert(loadfile(root .. "/lib/" .. name .. ".lua"))(V) end
  return libs[name]
end
local rooms = dofile(root .. "/gen3/RoomFixtures.lua")
function V.gen3(name)
  if name == "RoomFixtures" then return rooms end
  if name == "Snapshot" then return { rse = function() return false end } end
  error(name)
end
love = { graphics = setmetatable({
  newCanvas = function() return { setFilter = noop } end,
}, { __index = function() return noop end }) }
local heal = V.require("HealMachine")
local ctx = { state = { camera = { x = 0, y = 0 }, healAnim = { px = 48, py = 48 } }, fx = { heal = noop } }
for i = 0, 6 do
  draws, ctx.state.healAnim.lit = {}, i
  heal.prepare(ctx)()
  assert(#draws == i+1 and not heal.projectOther(function() return true end)(56,64))
  for j = 0, i-1 do
    local d = draws[j+2]
    assert(d[1] == 28+j%2*8 and d[2] == 10 and d[3] == 19+math.floor(j/2)*5)
  end
end

local balls = assert(loadfile(root .. "/gen3/Balls.lua"))(V)
local fx = { state = 0, balls = { { x = 89, y = 32 } }, monitorX = 112, monitorY = 16 }
local effect = { _fx = fx, drawBalls = noop, drawMonitor = noop }
for _, c in ipairs({
  { "FR_VIRIDIAN_CITY_POKEMON_CENTER_1F", 5, 1, 0x2aa },
  { "SEVII_ONE_ISLAND_POKECENTER", 3, 1, 0x2aa },
  { "FR_INDIGO_PLATEAU_POKEMON_CENTER_1F", 11, 9, 0x2aa },
  { "EM_OLDALE_TOWN_POKEMON_CENTER_1F", 5, 1, 0x222 },
  { "RU_EVER_GRANDE_CITY_POKEMON_LEAGUE", 1, 1, 0x222 },
  { "EM_TRAINER_HILL_ENTRANCE", 2, 8, 0x303 },
  { "FR_TRAINER_TOWER_LOBBY", 2, 8, 0x2bd },
}) do
  local snap = { mapId = c[1], indoor = true, W = 24, H = 16, w = 26, R = 1, mids = {} }
  local k = (c[3]+1)*26+c[2]+1
  for _, off in ipairs({ 0, 1, 26, 27 }) do snap.mids[k+off] = c[4]+off%26+8*math.floor(off/26) end
  local quads, tray = 0, 0
  rooms.bind({
    snap = snap,
    metatileUV = function() return 0, 0, 1, 1 end,
    vquad = function(a, b, d, e)
      quads = quads + 1
      if a[2] == 14/16 and b[2] == a[2] and d[2] == a[2] and e[2] == a[2] then
        tray = tray + (b[1]-a[1])*(d[3]-a[3])*256
      end
    end,
  })
  assert(quads == (c[4] == 0x2bd and 16 or 8))
  assert(tray == (c[4] == 0x2bd and 32*22 or 0))
  local stats = { drawCalls = 0, vertices = 0 }
  for n = 0, 6 do
    draws, fx.state, fx.placed, fx.monitorVisible = {}, 0, n, false
    balls.prepare(effect, snap)(stats)
    assert(#draws == n)
    for i, d in ipairs(draws) do
      assert(d[1] == c[2]*16+13+(i-1)%2*6 and d[2] == 14 and d[4] == 672)
      assert(d[3] == c[3]*16+23+math.floor((i-1)/2)*5.5)
    end
  end
  draws, fx.monitorVisible = {}, true
  balls.prepare(effect, snap)(stats)
  assert(#draws == 7 and draws[1][4] == 4)
  draws, fx.state, fx.monitorVisible = {}, 5, false
  balls.prepare(effect, snap)(stats)
  assert(#draws == 0)
  snap.mapId = "EM_BATTLE_FRONTIER_BATTLE_PIKE_CORRIDOR"
  assert(not rooms.machine(snap))
  snap.mapId, snap.mids[k+27] = c[1], nil
  assert(not rooms.machine(snap))
end
local area, faces = 0, 0
local gift = rooms.bind({
  snap = { key = "a054ffb84f534532f534533901a437f5" },
  metatileUV = function(mid) assert(mid == 0x223) return 0, 0, 1, 1 end,
}, noop, function(x, h, z, _, _, _, X, _, _, _, _, _, _, H, Z)
  faces = faces + 1
  if h == H and h == 0.5 then area = area + (X-x)*(Z-z)*256 end
end)
for y = 3, 4 do
  for x = 4, 7 do assert(gift(x, y, 0, 0, 1, 1)) end
end
assert(area == 64*24 and faces == 20 and not gift(4, 5))
local ink = 0
local scroll = rooms.bind({
  snap = { key = "e26dbc1e6524c4f006df55e65e36d948" },
  midAt = function(x, y) assert(y == 1) return x == 6 and 0x2c1 or 0x2c7 end,
  metatileUV = function(mid) return mid, 0, mid+1, 1 end,
}, noop, function(x, h, z, u, v, _, _, _, _, _, _, _, _, H, Z, _, t)
  if h == H then
    assert(u == 0x2c0 or v == (x == 6 and 0.5 or 10/16))
  else
    if x == 6 and h == 0 then assert(u == 0x2c9) end
    assert(z == Z and v > t)
    ink = ink + (H-h)*16
  end
end)
for x = 5, 7 do assert(scroll(x, 2, 0x2cf, 0, 0x2d0, 1)) end
assert(ink == 3*26 and not scroll(4, 2))
print("PASS field heal")
