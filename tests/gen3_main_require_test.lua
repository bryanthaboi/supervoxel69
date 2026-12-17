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

local engine = {
  ["src.core.game3.map"] = { current = "TOWN" },
  ["src.render.Renderer"] = { mirrorsWorldOverride = function() return false end },
  ["src.core.game3.field_view"] = { flashRadius = function() return nil end, flashSpansFor = function() end },
  ["src.core.game3.field_effects"] = { drawOverlay = function() end, _anims = {} },
  ["src.core.game3.pokecenter_heal"] = { isActive = function() return false end },
  ["src.core.game3.field_move_show_mon"] = { isActive = function() return false end },
  ["src.core.game3.field_weather"] = { draw = function() end, getWeather = function() return 0 end },
}
local calls = 0
local realRequire = require
_G.require = function(name)
  calls = calls + 1
  local m = engine[name]
  if m then return m end
  return realRequire(name)
end

local bundle = {}
local V = {
  require = function(name)
    if name == "RuntimeHooks" then return { liveGame = function() return nil end } end
    if name == "ChunkMesher" then return { borderRadius = function() return 4 end } end
    if name == "StackGuard" then return assert(loadfile(ROOT .. "/lib/StackGuard.lua"))() end
    error("unexpected require " .. name)
  end,
  gen3 = function(name)
    if name == "Scene" then return { bundle = function() return bundle end, current = function() end } end
    if name == "Snapshot" then return {} end
    error("unexpected gen3 " .. name)
  end,
}
local Source = assert(loadfile(ROOT .. "/gen3/main.lua"))(V)

local game = { data = { maps = { TOWN = { midLayout = {} } } } }
local canvas = { getWidth = function() return 320 end, getHeight = function() return 240 end }
local ctx = { game = game, cam = { x = 12, y = 34 }, width = 320, height = 240 }

local first = Source.state(ctx)
check(first and first.camera.x == 12 and first.camera.y == 34, "state carries the camera position")
local camera = first.camera
calls = 0
local sameCamera, passed = true, true
for i = 1, 100 do
  ctx.cam.x = i
  local s = Source.state(ctx)
  if s.camera ~= camera or s.camera.x ~= i then sameCamera = false end
  if Source.present(canvas, ctx) ~= canvas then passed = false end
end
check(sameCamera, "state reuses one camera table and keeps it current")
check(passed, "present passes the canvas through with nothing active")
check(calls <= 6, ("100 state and present frames resolve engine modules once each (%d require calls)"):format(calls))

local translates, overlayAt, birds, riders = {}, nil, 0, 0
local function newCanvas(w, h)
  return { getWidth = function() return w end, getHeight = function() return h end, release = function() end }
end
local noop = function() end
love = { graphics = setmetatable({
  newCanvas = newCanvas,
  getCanvas = function() return nil end,
  translate = function(x, y) translates[#translates + 1] = { x, y } end,
}, { __index = function() return noop end }) }
local FE = engine["src.core.game3.field_effects"]
FE.drawOverlay = function() overlayAt = translates[#translates] end
FE.flyActive = function() return false end
FE.drawFlyBird = function() birds = birds + 1 end
local showing = true
engine["src.core.game3.field_move_show_mon"].isActive = function() return showing end
engine["src.core.game3.display"] = { W = 240, H = 160 }
engine["src.core.game3.player"] = { flyRide = true, px = 0, py = 0, isVisible = function() return true end }
engine["src.core.game3.ow_sprites"] = { draw = function() riders = riders + 1 end,
  playerGraphicsId = function() return 1 end }
ctx.vw, ctx.vh = 320, 240
local out = Source.present(canvas, ctx)
check(out ~= canvas and overlayAt ~= nil, "the field move cut-in draws over the 3D view with no other effect running")
check(overlayAt and overlayAt[1] == 40 and overlayAt[2] == 40, "the cut-in is centred on a 320x240 view")
showing = false
FE.flyActive = function() return true end
overlayAt = nil
out = Source.present(canvas, ctx)
check(out ~= canvas and birds == 1 and riders == 1, "the Fly bird and its rider draw over the 3D view")
check(overlayAt == nil, "no cut-in once it ends")

FE.flyActive = function() return false end
local arrows = { {} }
package.loaded["src.core.game3.itemfinder"] = { sprites = function() return arrows end }
out = Source.present(canvas, ctx)
check(out ~= canvas and overlayAt ~= nil, "the Itemfinder arrow draws over the 3D view")
arrows, overlayAt = {}, nil
package.loaded["src.core.game3.mirage_tower"] = { _crumbles = { {} } }
out = Source.present(canvas, ctx)
check(out ~= canvas and overlayAt ~= nil, "the Mirage Tower crumble draws over the 3D view")
package.loaded["src.core.game3.mirage_tower"], overlayAt = nil, nil
out = Source.present(canvas, ctx)
check(overlayAt == nil, "no overlay once the Itemfinder and the crumble end")
package.loaded["src.core.game3.itemfinder"] = nil

_G.require = realRequire

print(("gen3 main require: %s"):format(failed == 0 and "PASS" or ("FAIL " .. failed)))
os.exit(failed == 0 and 0 or 1)
