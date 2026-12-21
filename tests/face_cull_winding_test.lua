local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local VOXEL3D = os.getenv("SV69_VOXEL3D") or ROOT .. "/lib/Voxel3D.lua"
local ACTOR_CARDS = os.getenv("SV69_ACTOR_CARDS") or ROOT .. "/lib/ActorCards.lua"

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end
local function noop() end
local function canvas() return { setFilter = noop } end

local renderer = "OpenGL"
local log, cullMode, winding = {}, "none", "ccw"
local g = setmetatable({
  getRendererInfo = function() return renderer, "4.1 Metal - 89.4", "Apple", "Apple M1" end,
  setMeshCullMode = function(m) cullMode = m log[#log + 1] = "cull:" .. m end,
  setFrontFaceWinding = function(w) winding = w log[#log + 1] = "wind:" .. w end,
  newCanvas = canvas,
  newShader = function() return { send = noop } end,
  newMesh = function() return { setVertexMap = noop, setTexture = noop } end,
  draw = function() log[#log + 1] = "draw" end,
}, { __index = function() return noop end })
love = { graphics = g, timer = { getTime = function() return 0 end } }

local Mat4 = dofile(ROOT .. "/lib/Mat4.lua")
local function load3d()
  local libs = {
    Mat4 = Mat4,
    StackGuard = dofile(ROOT .. "/lib/StackGuard.lua"),
    VoxelState = { angle = 0.6, FOCAL = 1 },
    PixelCanvas = { new = function() return true, canvas() end },
    Water = { enabled = noop }, GlassMask = { blank = noop }, Sky = {}, DayNight = {},
  }
  local V = { generation = 1 }
  function V.require(name) return libs[name] or {} end
  local view = assert(loadfile(VOXEL3D))(V)
  libs.Voxel3D = view
  local cards = assert(loadfile(ACTOR_CARDS))(V)
  return view, cards
end

local function run(name)
  renderer = name
  cullMode, winding = "none", "ccw"
  local view, cards = load3d()
  log = {}
  local okBegin = pcall(view.beginScene, 64, 48, 0, 0, 64, 48)
  check(okBegin, name .. ": beginScene runs")
  local begin = table.concat(log, ",")
  log = {}
  view.draw({ setTexture = noop }, {}, Mat4.identity(), 0, { setTexture = noop })
  local hull = table.concat(log, ",")
  log = {}
  cards.drawModels({ n = 1, { mesh = { setTexture = noop }, model = Mat4.identity() } }, 0)
  local models = table.concat(log, ",")
  log = {}
  view.endScene()
  local close = table.concat(log, ",")
  return begin, hull, models, close
end

local b, h, m, e = run("Metal")
check(b:find("wind:ccw,cull:none", 1, true) ~= nil, "Metal: beginScene resets winding to ccw with culling off (" .. b .. ")")
check(h == "draw,wind:cw,cull:front,draw,wind:ccw,cull:none",
  "Metal: the ball/prop hull culls front faces with cw winding (" .. h .. ")")
check(m == "wind:cw,cull:back,draw,wind:ccw,cull:none",
  "Metal: actor models cull back faces with cw winding (" .. m .. ")")
check(e == "wind:ccw,cull:none", "Metal: endScene restores ccw winding and no culling (" .. e .. ")")
check(winding == "ccw" and cullMode == "none", "Metal: the engine gets default state back")

b, h, m, e = run("OpenGL")
check(b:find("cull:none", 1, true) ~= nil and not b:find("wind:", 1, true),
  "OpenGL: beginScene turns culling off and leaves winding alone (" .. b .. ")")
check(h == "draw,cull:front,draw,cull:none", "OpenGL: the hull keeps front culling as before (" .. h .. ")")
check(m == "cull:back,draw,cull:none", "OpenGL: actor models keep back culling as before (" .. m .. ")")
check(e == "cull:none", "OpenGL: endScene only resets culling (" .. e .. ")")
check(winding == "ccw" and cullMode == "none", "OpenGL: the engine gets default state back")

if failed > 0 then
  print(("FAIL face cull winding: %d check(s)"):format(failed))
  os.exit(1)
end
print("PASS face cull winding")
