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

local function newData(w, h)
  local px = {}
  local d = { w = w, h = h, px = px }
  function d.setPixel(_, x, y, r, g, b, a) px[y * w + x] = { r, g, b, a } end
  function d.getPixel(_, x, y)
    local p = px[y * w + x]
    if not p then return 0, 0, 0, 0 end
    return p[1], p[2], p[3], p[4]
  end
  function d.getString() return "" end
  function d.release() d.released = true end
  return d
end

local canvasDraws, replaced = 0, 0
local function image(w, h)
  return { getDimensions = function() return w, h end, getWidth = function() return w end,
    getHeight = function() return h end, setFilter = function() end, release = function() end }
end
local stripImage
local G = setmetatable({}, { __index = function() return function() end end })
function G.newCanvas(w, h) return image(w, h) end
function G.setCanvas(c) if c then canvasDraws = canvasDraws + 1 end end
function G.newImage(data)
  local img = image(data.w, data.h)
  img.data = data
  function img.replacePixels(_, d)
    replaced = replaced + 1
    img.data = d
  end
  stripImage = img
  return img
end
love = { timer = { getTime = function() return 0 end, getDelta = function() return 1 / 60 end }, graphics = G,
  image = { newImageData = function(w, h) return newData(w, h) end } }

local GRASS, PETAL = { 0, 1, 0, 1 }, { 1, 0, 0, 1 }
local petalAt = { 5, 5 }
local atlas = {}
function atlas.getPixel(_, x, y)
  if x >= 16 and x < 32 and y < 16 then return GRASS[1], GRASS[2], GRASS[3], GRASS[4] end
  if x < 16 and y < 16 then
    local c = (x == petalAt[1] and y == petalAt[2]) and PETAL or GRASS
    return c[1], c[2], c[3], c[4]
  end
  return 0, 0, 0, 1
end

local ts = { image = image(128, 256), imageData = atlas, pair = "p", midToSlot = { [4] = 0, [8] = 1 }, cols = 8 }
local TA = { _pairs = { p = { frames = { flower = 0 }, banks = { flower = { mids = { 4 }, frames = 5 } } } } }

local Snapshot = {}
function Snapshot.world() return {} end
function Snapshot.indoor() return false end
function Snapshot.outdoor() return true end
function Snapshot.tileset() return ts end
function Snapshot.edgeColor() return nil end
function Snapshot.palette() return nil end
function Snapshot.rse() return false end
function Snapshot.build(_, id) return { hash = id, W = 20, H = 20, mapId = id, atlasH = 256, cols = 8 } end

local decisions = { extras = { { kind = "tuft", mid = 4, clear = {}, floor = 8 } }, texH = 272 }
local ChunkMesher = {}
function ChunkMesher.record() return { built = true, decisions = decisions } end
function ChunkMesher.pages() return nil end
local noop = function() end
ChunkMesher.request, ChunkMesher.release, ChunkMesher.refresh, ChunkMesher.demote = noop, noop, noop, noop

local Voxel3D = setmetatable({ beginScene = function() return true end, endScene = function() return "out" end },
  { __index = function() return noop end })
local Actors = setmetatable({ draw = function() return 0 end, quads = function() return 0 end,
  player = function() return nil end, CARD_HEIGHT = 2,
  module = function(name) return name == "src.core.game3.tileset_anim" and TA or nil end },
  { __index = function() return noop end })
local stub = setmetatable({}, { __index = function() return noop end })
local libs = { ChunkMesher = ChunkMesher, MeshPrefetchPolicy = { CURRENT_BODY = 100, DIRECT = 50 },
  Structures = { TREE_TIER = 1 }, Voxel3D = Voxel3D, Mat4 = assert(loadfile(ROOT .. "/lib/Mat4.lua"))(),
  DayNight = setmetatable({ windowLight = function() return 0 end }, { __index = function() return noop end }),
  VoxelScene = { _skyFor = function() return nil end } }
local E3ds = { LEAN = 0.75, seamStep = function() return 0 end }
local gen3 = { Snapshot = Snapshot, E3ds = E3ds, Actors = Actors, Cutaway = { update = function() return 0 end },
  ModelTex = { imageData = function() return nil end },
  Lighting = { pick = function() return 0 end }, Trees = { texture = function() return nil end } }
local V = {}
function V.require(name)
  if name == "VoxelState" or name == "StackGuard" then
    libs[name] = libs[name] or assert(loadfile(ROOT .. "/lib/" .. name .. ".lua"))()
  end
  return libs[name] or stub
end
function V.gen3(name)
  if name == "ExtraAtlas" and not gen3.ExtraAtlas then
    gen3.ExtraAtlas = assert(loadfile(ROOT .. "/gen3/ExtraAtlas.lua"))(V)
  end
  return gen3[name] or stub
end
function V.read() return nil end

local Scene = assert(loadfile(ROOT .. "/gen3/Scene.lua"))(V)
local game = { data = { maps = { TOWN = {} } } }
local state = { game = game, camX = 0, camY = 0 }

local function frame()
  state.bundle = Scene.bundle(game, "TOWN", game.data.maps.TOWN, 4)
  state.bundle.game = game
  return Scene.render(state, 64, 64, 240, 160)
end

local function stripPixel(x, y)
  local d = stripImage and stripImage.data
  if not d then return nil end
  local r, g, b, a = d:getPixel(x, y)
  return { r, g, b, a }
end
local function same(p, c) return p ~= nil and p[1] == c[1] and p[2] == c[2] and p[3] == c[3] and p[4] == c[4] end
local function clear(p) return p ~= nil and p[4] == 0 end

frame()
frame()
check(stripImage ~= nil and same(stripPixel(5, 5), PETAL), "the tuft strip shows the flower as baked")

petalAt = { 9, 9 }
TA._pairs.p.frames.flower = 1
ts.image = image(128, 256)
local before = replaced
frame()
check(replaced > before, "a new flower frame refreshes the tuft strip")
check(same(stripPixel(9, 9), PETAL) and clear(stripPixel(5, 5)),
  "the tuft card follows the flower frame and clears the old petal")

petalAt = { 3, 12 }
TA._pairs.p.frames.flower = 2
local draws = canvasDraws
frame()
check(canvasDraws > draws, "a frame change redraws the composite even when the tileset image flipped back")
check(same(stripPixel(3, 12), PETAL) and clear(stripPixel(9, 9)), "the strip tracks a second frame change")

draws = canvasDraws
local refreshed = replaced
frame()
check(canvasDraws == draws and replaced == refreshed, "an unchanged frame neither redraws nor refreshes")

local EA = V.gen3("ExtraAtlas")
check(type(EA.cell) == "function", "ExtraAtlas exposes a per-cell refresh")
local snap = { cols = 8 }
for _, at in ipairs({ { 4, 4 }, { 11, 7 } }) do
  petalAt = at
  local data = EA(ts, snap, decisions.extras)
  local kept, cleared = 0, 0
  for y = 0, 15 do
    for x = 0, 15 do
      local _, _, _, a = data:getPixel(x, y)
      if a > 0 then kept = kept + 1 else cleared = cleared + 1 end
    end
  end
  check(kept == 1 and same({ data:getPixel(at[1], at[2]) }, PETAL),
    ("a tuft cell keeps only its petals at %d,%d and clears the floor colour around them"):format(at[1], at[2]))
end

print(("gen3 tuft anim: %s"):format(failed == 0 and "PASS" or ("FAIL " .. failed)))
os.exit(failed == 0 and 0 or 1)
