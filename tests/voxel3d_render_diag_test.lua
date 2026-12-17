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

local g = {}
function g.newCanvas(w, h, opts)
  opts = opts or {}
  if opts.format == "depth24" then error("depth24: unsupported format") end
  local c = { w = w, h = h, opts = opts }
  function c.setFilter() end
  function c.setWrap() end
  function c.setDepthSampleMode() end
  function c.release() end
  return c
end
function g.newShader(src)
  if type(src) == "string" and src:find("uniform vec2 pixel;", 1, true) then error("outline: unsupported") end
  local sh = { sent = {} }
  function sh.send(self, name, v) self.sent[name] = v end
  function sh.hasUniform() return true end
  function sh.release() end
  return sh
end
function g.getSupported() return { shaderderivatives = true } end
local bound = nil
function g.getCanvas() return bound end
function g.setCanvas(t) bound = t end
function g.getDimensions() return 1200, 540 end
function g.getDPIScale() return 3 end
for _, name in ipairs({ "clear", "setDepthMode", "setMeshCullMode", "setShader", "setColor", "setColorMask",
  "setBlendMode", "draw" }) do
  g[name] = function() end
end
love = { graphics = g, timer = { getTime = function() return 0 end, getDelta = function() return 1 / 60 end } }

local Mat4 = assert(loadfile(ROOT .. "/lib/Mat4.lua"))()
local Voxel3D
local Diag
local stubs = {
  Mat4 = Mat4,
  VoxelState = { angle = 0.6, FOCAL = 1.0 },
  Sky = { region = function() return nil end, paint = function() end, invalidate = function() end },
  DayNight = { body = function() return nil end },
  GlassMask = { blank = function() return nil end, invalidate = function() end },
  PixelCanvas = { new = function(w, h) return true, g.newCanvas(w, h) end },
  Water = { enabled = function() return false end, invalidate = function() end },
  QualityMode = { renderSetting = { get = function() return 50 end } },
  AntiAlias = { samples = function() return 0 end },
}
local V = { mod = { version = "0.1.7" }, read = function() return '{ "version": "0.1.0" }' end }
function V.require(name)
  if name == "Voxel3D" then return Voxel3D end
  if name == "Diag" then return Diag end
  local m = stubs[name]
  if m == nil then error("unexpected require " .. name) end
  return m
end
Voxel3D = assert(loadfile(ROOT .. "/lib/Voxel3D.lua"))(V)

check(Voxel3D.beginScene(64, 48, 0, 0, 64, 48, nil), "scene begins")
Voxel3D.setCut(1, { { x0 = 0, x1 = 16, z0 = 0, z1 = 16, y0 = 0, y1 = 32, alpha = 0.3, tint = 1 }, fadeRange = 0.72 })
Voxel3D.beginCutGhost(true)
Voxel3D.beginCutGhost(false)
Voxel3D.endCutGhost()
Voxel3D.beginGhost()
Voxel3D.endGhost()
Voxel3D.endScene()

local d = Voxel3D.diagnostics()
local r = type(d.render) == "table" and d.render or {}
check(r.depth == "depth24stencil8", "the depth format that bound is recorded (" .. tostring(r.depth) .. ")")
check(r.canvas == "64x48", "the scene canvas size is recorded")
check(r.outline == "shader failed", "a failed outline shader is recorded (" .. tostring(r.outline) .. ")")
check(type(r.outlineError) == "string" and r.outlineError:find("outline: unsupported", 1, true) ~= nil,
  "the outline compiler error is kept")
check(r.cutPass == "colormask", "the colormask cut pass is recorded")
check(r.ghostMode == 3, "the x-ray mode under an active cut is recorded")
check(d.highp == true, "the fragment highp probe result is recorded")

Diag = assert(loadfile(ROOT .. "/lib/Diag.lua"))(V)
Diag.cut("FR_PALLET_TOWN", "cut_models", false, 0, true, 0)
local text = Diag.text()
check(text:find("[render]", 1, true) ~= nil, "sv69-diag.txt always carries a render section")
check(text:find("cutPass = colormask", 1, true) ~= nil, "the render section shows the cut pass")
check(text:find("outline = shader failed", 1, true) ~= nil, "the render section shows the outline state")
check(text:find("mod_version = 0.1.7", 1, true) ~= nil, "the mod version comes from the loaded manifest")
check(text:find("screen = 1200x540 @3", 1, true) ~= nil, "the screen size and DPI scale are written")
check(text:find("render_scale = 50", 1, true) ~= nil and text:find("aa = 0", 1, true) ~= nil,
  "render scale and AA are written")
check(Diag.status.cut_models == false and Diag.status.cut_peak == 0 and Diag.status.cut_player == true
  and Diag.status.cut_pass == "colormask", "the cut trigger status is noted")
check(Diag.status.render_outline == "shader failed" and Diag.status.render_depth == "depth24stencil8",
  "render state changes are noted so the diag file is rewritten")
Diag.cut("FR_PALLET_TOWN", "cut_models", true, 3, true, 2)
Diag.cut("FR_PALLET_TOWN", "cut_models", true, 3, true, 1)
check(Diag.status.cut_peak == 2, "the cut peak holds the most boxes seen on the map")
Diag.cut("FR_ROUTE1", "cut_models", true, 0, true, 0)
check(Diag.status.cut_peak == 0, "the cut peak restarts on a new map")

print(("voxel3d render diag: %s"):format(failed == 0 and "PASS" or ("FAIL " .. failed)))
os.exit(failed == 0 and 0 or 1)
