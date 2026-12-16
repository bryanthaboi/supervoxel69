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

_G.require = realRequire

print(("gen3 main require: %s"):format(failed == 0 and "PASS" or ("FAIL " .. failed)))
os.exit(failed == 0 and 0 or 1)
