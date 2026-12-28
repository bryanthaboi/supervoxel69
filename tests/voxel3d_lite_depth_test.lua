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

local function activeLines(src, stage)
  local defs = { [stage] = true }
  local out, stack = {}, {}
  for line in (src .. "\n"):gmatch("([^\n]*)\n") do
    local d, name = line:match("^%s*#(%a+)%s*([%w_]*)")
    local on = true
    for i = 1, #stack do
      if not stack[i] then on = false end
    end
    if d == "ifdef" then
      stack[#stack + 1] = defs[name] == true
    elseif d == "ifndef" then
      stack[#stack + 1] = defs[name] ~= true
    elseif d == "else" then
      stack[#stack] = not stack[#stack]
    elseif d == "endif" then
      stack[#stack] = nil
    elseif d == "define" then
      if on then defs[name] = true end
    elseif on then
      out[#out + 1] = line
    end
  end
  return table.concat(out, "\n")
end

local canvases, colorMade = {}, 0
local g = {}
function g.newCanvas(w, h, opts)
  local c = { w = w, h = h, opts = opts or {} }
  function c.setFilter() end
  function c.setWrap() end
  function c.setDepthSampleMode() end
  function c.release() c.released = true end
  canvases[#canvases + 1] = c
  return c
end
function g.newShader()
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
function g.clear() end
function g.setDepthMode() end
function g.setMeshCullMode() end
function g.setShader() end
function g.setColor() end
love = { graphics = g }

local Mat4 = assert(loadfile(ROOT .. "/lib/Mat4.lua"))()
local stubs = {
  Mat4 = Mat4,
  VoxelState = { angle = 0.6, FOCAL = 1.0 },
  Sky = { region = function() return nil end, paint = function() end, invalidate = function() end },
  DayNight = { body = function() return nil end },
  GlassMask = { blank = function() return nil end, invalidate = function() end },
  PixelCanvas = {
    new = function(w, h)
      colorMade = colorMade + 1
      return true, g.newCanvas(w, h)
    end,
  },
}
local V = { require = function(name)
  local m = stubs[name]
  if m == nil then error("unexpected require " .. name) end
  return m
end }
local Voxel3D = assert(loadfile(ROOT .. "/lib/Voxel3D.lua"))(V)

local lite = Voxel3D._source(false, false, true)
local full = Voxel3D._source(false, false, false)
check(not activeLines(lite, "PIXEL"):find("fullTexel(glassMask", 1, true), "lite skips window lighting")
check(activeLines(full, "PIXEL"):find("fullTexel(glassMask", 1, true), "full keeps window lighting")

local function lastDepth()
  for i = #canvases, 1, -1 do
    if canvases[i].opts.format then return canvases[i] end
  end
end

check(Voxel3D.beginScene(64, 48, 0, 0, 64, 48, nil), "scene begins")
local d1 = lastDepth()
check(d1 and d1.opts.readable ~= true, "the depth target is not readable")
check(bound and bound.depthstencil == d1, "the scene binds its depth target")
check(colorMade == 1, "one colour canvas is made")
Voxel3D.endScene()

local before = #canvases
check(Voxel3D.beginScene(64, 48, 0, 0, 64, 48, nil), "scene begins again")
check(#canvases == before, "a second frame allocates nothing")
Voxel3D.endScene()

Voxel3D.lite = true
check(Voxel3D.beginScene(64, 48, 0, 0, 64, 48, nil), "a lite scene begins")
Voxel3D.endScene()
Voxel3D.lite = false

print(("voxel3d lite/depth: %s"):format(failed == 0 and "PASS" or ("FAIL " .. failed)))
os.exit(failed == 0 and 0 or 1)
