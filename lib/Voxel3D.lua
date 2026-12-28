local V = ...

local Mat4 = V.require("Mat4")
local Voxel = V.require("VoxelState")
local Sky = V.require("Sky")
local DayNight = V.require("DayNight")
local GlassMask = V.require("GlassMask")
local PixelCanvas = V.require("PixelCanvas")

local Voxel3D = {}

local metal = nil
function Voxel3D.metal()
  if metal == nil then
    local ok, name = pcall(love.graphics.getRendererInfo)
    metal = ok and type(name) == "string" and name:lower():find("metal", 1, true) ~= nil or false
  end
  return metal
end

function Voxel3D.cull(mode)
  local G = love.graphics
  if Voxel3D.metal() then G.setFrontFaceWinding(mode == "none" and "ccw" or "cw") end
  G.setMeshCullMode(mode)
end

Voxel3D.FORMAT = {
  { "VertexPosition", "float", 3 },
  { "VertexTexCoord", "float", 2 },
  { "VertexShade", "float", 1 },
}

Voxel3D.FACE_SHADE = {
  [1] = 0.84,
  [2] = 0.72,
  [3] = 1.00,
  [4] = 0.55,
  [5] = 0.90,
  [6] = 0.68,
}

local DASH = [[
  uniform vec3 cutDash;
  const vec3 cutInk = vec3(0.14, 0.16, 0.21);
  float stroke(vec2 sc) {
    float d = abs(fract((sc.x + sc.y) * cutDash.x - cutDash.y) - 0.5);
    return 1.0 - smoothstep(0.23 - cutDash.x, 0.23 + cutDash.x, d);
  }
]]

local SHADER = [[
  varying float vShade;
  varying float vFog;
  varying float vEdge;
  varying LOVE_HIGHP_OR_MEDIUMP vec2 vBorder;
  varying float vFacadeBack;
  varying LOVE_HIGHP_OR_MEDIUMP vec3 vWorld;
#ifdef VOXEL_GRID
  varying LOVE_HIGHP_OR_MEDIUMP vec3 vGrid;
#endif
#ifdef VERTEX
  uniform mat4 vp;
  uniform mat4 model;
  uniform vec3 eye;
  uniform float pull;
  uniform vec3 curve;
  uniform vec4 fogInfo;
  uniform vec4 edgeBox;
  uniform vec2 edgeBoxFade;
  uniform float veil;
  uniform vec2 shadePack;
#ifdef SV69_ATTRIBUTE_LOCATION
  layout (location = 3) attribute float VertexShade;
#else
  attribute float VertexShade;
#endif
  vec4 position(mat4 transform_projection, vec4 vertex_position) {
    vShade = abs(VertexShade);
    if (shadePack.x > 0.5 && vShade >= 2.0) {
      float q = floor(vShade * 0.5);
      vShade = (vShade - 2.0 * q) * mix(1.0, (q - 1.0) / 254.0, shadePack.y);
    }
#ifdef VOXEL_GRID
    vGrid = vertex_position.xyz;
#endif
    vec4 w = model * vertex_position;
    vBorder = w.xz - vec2(0.0, w.y);
    vFacadeBack = step(VertexShade, -0.0001) * step(eye.z, w.z - 0.0001);
    vWorld = w.xyz;
    vFog = 0.0;
    if (fogInfo.x > 0.0) {
      float fogRun = max(0.0, length(w.xyz - eye) - fogInfo.y);
      vFog = (1.0 - exp(-fogInfo.x * fogRun))
             * exp(-max(w.y, 0.0) * fogInfo.z);
    }
    vec2 outside = max(max(edgeBox.xy - w.xz, w.xz - edgeBox.zw), vec2(0.0));
    vEdge = max(veil, clamp((length(outside) - edgeBoxFade.x) * edgeBoxFade.y, 0.0, 1.0));
    if (curve.z > 0.0) {
      vec2 cd = w.xz - curve.xy;
      w.y -= dot(cd, cd) * curve.z;
    }
    if (pull > 0.0) {
      float rayLen = length(eye - w.xyz);
      if (rayLen > 1e-4) {
        w.xyz += (eye - w.xyz) / rayLen * pull;
      }
    }
    return vp * w;
  }
#endif
#ifdef PIXEL
#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
  precision highp float;
#endif
#endif
  uniform float cutGhost;
  uniform float cutOn;
  uniform vec4 cutA;
  uniform vec4 cutB;
  uniform vec4 cutY;
  uniform vec2 cutTop;
  uniform vec2 cutBase;
  uniform float cutFacade;
  uniform vec4 footA;
  uniform vec4 footB;
#ifdef VOXEL_DOORS
  uniform vec4 cutDoorA;
  uniform vec4 cutDoorB;
  uniform vec3 cutDoorZ;
#endif
]] .. DASH .. [[

  float footprint(vec4 box) {
    vec2 d = max(box.xy - vWorld.xz, vWorld.xz - box.zw);
    return 1.0 - smoothstep(0.35, 0.75, abs(max(d.x, d.y)));
  }
#ifdef VOXEL_DOORS
  float doorHole(vec2 d, float z, float base) {
    return (d.y > d.x && vWorld.x >= d.x && vWorld.x <= d.y && vWorld.y <= base + cutDoorZ.z
            && vWorld.z >= z - 3.0 && vWorld.z <= z + 0.5) ? 1.0 : 0.0;
  }
  float doorMat(vec2 d, float z) {
    return (d.y > d.x && vWorld.x >= d.x && vWorld.x <= d.y
            && vWorld.z >= z - 7.0 && vWorld.z <= z) ? 1.0 : 0.0;
  }
#else
#define doorHole(d, z, base) 0.0
#define doorMat(d, z) 0.0
#endif
#ifdef VOXEL_GRID
  uniform float gridDark;
  uniform float gridWidth;

  float voxelSeam(vec3 p) {
    vec3 w = fwidth(p);
    vec3 d = abs(fract(p + 0.5) - 0.5);
    vec3 live = step(1e-4, w);
    vec3 px = d / max(w, vec3(1e-6)) + (1.0 - live) * 1e6;
    float near = min(min(px.x, px.y), px.z);
    float span = 1.0 / max(max(w.x, max(w.y, w.z)), 1e-6);
    float fade = clamp((span - 2.0) * 0.5, 0.0, 1.0);
    return fade * clamp(gridWidth * 0.5 + 0.5 - near, 0.0, 1.0);
  }
#endif

  uniform vec3 ghostColor;
  uniform Image cutMask;
  uniform float ghost;
  uniform vec3 dayTint;
  uniform vec3 fogColor;
  uniform Image glassMask;
  uniform vec2 glassSize;
  uniform float glassNight;
  uniform float glassPhase;
  uniform float glassGlint;
  uniform float glassOn;
  uniform vec4 edgeColor;
  uniform Image borderTile;
  uniform vec3 borderMix;
  uniform float gradeAmt;
  uniform Image paletteLut;
  uniform float indexedMode;

  vec3 resolveIndex(vec3 p) {
    if (indexedMode < 0.5) return p;
    vec2 index = indexedMode > 1.5 ? vec2(1.0 - p.r, 0.0) : p.rg;
    return Texel(paletteLut, (index * vec2(3.0, 7.0) + 0.5) / vec2(4.0, 8.0)).rgb;
  }

  EFFECT_PREC vec4 effect(EFFECT_PREC vec4 color, Image tex, EFFECT_PREC vec2 tc,
              EFFECT_PREC vec2 sc) {
    if (vFacadeBack > 0.5) discard;
    float vCut = -1.0;
    if (cutOn > 0.5) {
      float back = vWorld.z - (vShade > cutFacade ? 0.26 : 0.0);
      if (vWorld.x >= cutA.x && vWorld.x <= cutA.z && back >= cutA.y && vWorld.z <= cutA.w
          && vWorld.y > cutBase.x && vWorld.y <= cutTop.x
          && doorHole(cutDoorA.xy, footA.w, cutBase.x) + doorHole(cutDoorA.wz, footA.w, cutBase.x) < 0.5)
        vCut = cutY.x;
      if (cutOn > 1.5 && vWorld.x >= cutB.x && vWorld.x <= cutB.z && back >= cutB.y && vWorld.z <= cutB.w
          && vWorld.y > cutBase.y && vWorld.y <= cutTop.y
          && doorHole(cutDoorB.xy, footB.w, cutBase.y) + doorHole(cutDoorB.wz, footB.w, cutBase.y) < 0.5)
        vCut = vCut > 0.0 ? min(vCut, cutY.y) : cutY.y;
    }
    if (cutGhost > 0.5) {
      if (vCut <= 0.0) discard;
    } else if (vCut > 0.0) discard;
    vec4 p = Texel(tex, VaryingTexCoord.st);
    if (p.a < 0.5) discard;
    if (indexedMode > 1.5 && p.r > 0.83) discard;
    p.rgb = resolveIndex(p.rgb);
    if (gradeAmt != 0.0) {
      float luma = dot(p.rgb, vec3(0.299, 0.587, 0.114));
      p.rgb = clamp(p.rgb + (p.rgb - vec3(luma)) * gradeAmt, 0.0, 1.0);
    }
    vec3 rgb = p.rgb * vShade * dayTint;
#ifdef VOXEL_GRID
    rgb *= 1.0 - gridDark * voxelSeam(vGrid);
#endif
#ifndef VOXEL_LITE
    float glass = Texel(glassMask, VaryingTexCoord.st).a * glassOn;
    if (glass > 0.0) {
      float sweep = sin(VaryingTexCoord.x * glassSize.x * 0.8 - glassPhase);
      float glint = pow(max(sweep, 0.0), 20.0) * 0.55 * glassGlint;
      vec3 pane = mix(rgb, vec3(0.93, 0.97, 1.0), glint * glass);
      float shine = dot(p.rgb, vec3(0.299, 0.587, 0.114));
      vec3 lamp = vec3(1.0, 0.84, 0.5) * (0.5 + 0.55 * shine);
      rgb = mix(pane, lamp, glassNight * glass);
    }
#endif
    rgb = mix(rgb, fogColor, vFog);
    if (borderMix.z > 0.0)
      rgb = mix(rgb, resolveIndex(Texel(borderTile, fract(vBorder * borderMix.xy)).rgb) * dayTint, borderMix.z);
    rgb = mix(rgb, edgeColor.rgb, vEdge * edgeColor.a);
    if (ghost > 2.5) {
      float a = 1.0;
      if (vWorld.x >= cutA.x && vWorld.x <= cutA.z && vWorld.z <= cutA.w) a = cutY.x * cutY.z;
      if (vWorld.x >= cutB.x && vWorld.x <= cutB.z && vWorld.z <= cutB.w) a = min(a, cutY.y * cutY.w);
      return vec4(ghostColor, a) * color;
    }
    if (ghost > 1.5) {
      float cover = Texel(cutMask, love_PixelCoord / love_ScreenSize.xy).a;
      float visibility = cover > 0.0 ? max(0.0, 1.0 - (1.0 - cover) / cutDash.z) : 1.0;
      return vec4(ghostColor, visibility) * color;
    }
    rgb = mix(rgb, ghostColor, ghost);
    if (cutGhost > 0.5) {
      float tint = vCut == cutY.x ? cutY.z : cutY.w;
      return vec4(rgb * tint, vCut) * color;
    }
    if (cutOn < -0.5 || (cutOn > 0.5 && vWorld.y < 0.1)) {
      float line = footprint(footA) * (1.0 - cutY.x);
      if (abs(cutOn) > 1.5) line = max(line, footprint(footB) * (1.0 - cutY.y));
      if (line > 0.0) rgb = mix(rgb, cutInk, line * stroke(love_PixelCoord));
      float mat = doorMat(cutDoorA.zw, cutDoorZ.x) * (1.0 - cutY.x);
      if (abs(cutOn) > 1.5) mat = max(mat, doorMat(cutDoorB.zw, cutDoorZ.y) * (1.0 - cutY.y));
      if (mat > 0.0) rgb = mix(rgb, cutInk, 0.9 * mat / cutDash.z);
    }
    return vec4(rgb, 1.0) * color;
  }
#endif
]]

local function source(grid, bare, lite, doorless)
  local head = ""
  if grid then head = head .. "#define VOXEL_GRID 1\n" end
  if lite then head = head .. "#define VOXEL_LITE 1\n" end
  if not doorless then head = head .. "#define VOXEL_DOORS 1\n" end
  head = head .. (bare and "#define EFFECT_PREC\n"
                       or "#define EFFECT_PREC mediump\n")
  return head .. SHADER
end

Voxel3D._source = source

local function attributeLocations()
  local ok, major = pcall(function() return love.getVersion() end)
  if ok and type(major) == "number" and major >= 12 then return { true, false } end
  return { false }
end

local function newShader(src)
  local errors = {}
  for _, located in ipairs(attributeLocations()) do
    local head = located and "#define SV69_ATTRIBUTE_LOCATION 1\n" or ""
    local ok, sh = pcall(love.graphics.newShader, head .. src)
    if ok and sh then return sh end
    errors[#errors + 1] = ok and "newShader returned nil" or tostring(sh)
  end
  return nil, table.concat(errors, " | ")
end

Voxel3D.newShader = newShader

local shaderDoors = {}

local function compileDoors(key, grid, bare, lite)
  local sh, err = newShader(source(grid, bare, lite))
  if sh then
    shaderDoors[key] = true
    return sh
  end
  local doorless, plainErr = newShader(source(grid, bare, lite, true))
  if doorless then
    shaderDoors[key] = "off: " .. tostring(err)
    return doorless
  end
  return nil, tostring(err) .. " | without doors: " .. tostring(plainErr)
end

local uniformState = setmetatable({}, { __mode = "k" })

local function stateOf(sh)
  local u = uniformState[sh]
  if not u then
    u = { has = {}, val = {} }
    uniformState[sh] = u
  end
  return u
end

local function present(u, sh, name)
  local h = u.has[name]
  if h == nil then
    if sh.hasUniform then
      local ok, yes = pcall(sh.hasUniform, sh, name)
      h = ok and yes and true or false
    else
      h = true
    end
    u.has[name] = h
  end
  return h
end

local vec2Buf, vec3Buf, vec4Buf = { 0, 0 }, { 0, 0, 0 }, { 0, 0, 0, 0 }

local U = {}

function U.num(sh, name, v)
  local u = stateOf(sh)
  if not present(u, sh, name) or u.val[name] == v then return end
  u.val[name] = v
  pcall(sh.send, sh, name, v)
end

function U.tex(sh, name, t)
  if not t then return end
  U.num(sh, name, t)
end

local function vecSend(sh, name, n, a, b, c, d)
  local u = stateOf(sh)
  if not present(u, sh, name) then return end
  local last = u.val[name]
  if last then
    if last[1] == a and last[2] == b and (n < 3 or last[3] == c)
        and (n < 4 or last[4] == d) then
      return
    end
  else
    last = {}
    u.val[name] = last
  end
  last[1], last[2], last[3], last[4] = a, b, c, d
  local buf = n == 2 and vec2Buf or (n == 3 and vec3Buf or vec4Buf)
  buf[1], buf[2] = a, b
  if n >= 3 then buf[3] = c end
  if n >= 4 then buf[4] = d end
  pcall(sh.send, sh, name, buf)
end

function U.vec2(sh, name, a, b) vecSend(sh, name, 2, a, b) end
function U.vec3(sh, name, a, b, c) vecSend(sh, name, 3, a, b, c) end
function U.vec4(sh, name, a, b, c, d) vecSend(sh, name, 4, a, b, c, d) end

function U.v3(sh, name, t)
  vecSend(sh, name, 3, t[1] or 0, t[2] or 0, t[3] or 0)
end

function U.mat(sh, name, m)
  local u = stateOf(sh)
  if not present(u, sh, name) then return end
  local last = u.val[name]
  if last then
    local same = true
    for i = 1, 16 do
      if last[i] ~= m[i] then same = false break end
    end
    if same then return end
  else
    last = {}
    u.val[name] = last
  end
  for i = 1, 16 do last[i] = m[i] end
  pcall(sh.send, sh, name, "row", m)
end

function U.forget(sh)
  if sh then uniformState[sh] = nil end
end

Voxel3D.U = U

local shaders = { [false] = nil, [true] = nil }
local shaderErrors = { [false] = nil, [true] = nil }
local shaderPrecision = { [false] = nil, [true] = nil }
local shaderFallbackErrors = { [false] = nil, [true] = nil }
local activeShader = nil
local depthFailures = {}
Voxel3D.beginFailure = nil
local render = {}
Voxel3D.render = render
local highp = nil

local slots = {}
local canvas, canvasW, canvasH = nil, 0, 0
local held = nil
local active = false
local prevCanvas = nil
local overlayPrev = nil
local viewPlanes = {}

local DEPTH_FORMATS = { "depth24", "depth24stencil8", "depth32f", "depth16" }

local function newDepth(w, h, readable)
  if not (love.graphics and love.graphics.newCanvas) then return nil end
  local c = nil
  depthFailures = {}
  for _, format in ipairs(DEPTH_FORMATS) do
    local ok, made = pcall(love.graphics.newCanvas, w, h,
                           { format = format, readable = readable, dpiscale = 1 })
    if ok and made then
      c = made
      render.depth = format
      break
    end
    depthFailures[#depthFailures + 1] = {
      format = format,
      error = ok and "newCanvas returned nil" or tostring(made),
    }
  end
  if not c then
    render.depth = "implicit"
    return nil
  end
  if readable then
    pcall(c.setFilter, c, "nearest", "nearest")
    pcall(c.setWrap, c, "clamp", "clamp")
    pcall(c.setDepthSampleMode, c)
  end
  return c
end

local function depthTarget()
  if held and held.depth then
    held.target = held.target or { held.canvas, depthstencil = held.depth }
    return held.target
  end
  held.implicit = held.implicit or { canvas, depth = true }
  return held.implicit
end

local function releaseSlot(slotHeld)
  for _, key in ipairs({ "canvas", "depth", "mirror" }) do
    local obj = slotHeld[key]
    if obj and obj.release then pcall(obj.release, obj) end
    slotHeld[key] = nil
  end
  slotHeld.target, slotHeld.implicit, slotHeld.mirrorTarget = nil, nil, nil
end

local function restoreCanvas(prev)
  if prev then
    if pcall(love.graphics.setCanvas, prev) then return end
  end
  pcall(love.graphics.setCanvas)
end

local IDENTITY = Mat4.identity()
local ONES = { 1, 1, 1 }
local ZEROS = { 0, 0, 0 }
local mainCamProj = Mat4.identity()
local mainCamScale = Mat4.identity()
local mainCamView = Mat4.identity()
local mainCamVP = Mat4.identity()

local function derivativesOK()
  if not (love.graphics and love.graphics.getSupported) then return false end
  local ok, caps = pcall(love.graphics.getSupported)
  return ok and caps and caps.shaderderivatives == true
end

function Voxel3D.shader(grid)
  grid = grid and true or false
  if shaders[grid] == nil then
    if grid and not derivativesOK() then
      shaders[grid] = false
    else
      local function compile(bare)
        return compileDoors(grid and "grid" or "plain", grid, bare)
      end
      local sh, err = compile(false)
      if sh then
        shaderPrecision[grid] = "mediump"
      else
        local retry, retryErr = compile(true)
        if retry then
          sh = retry
          shaderPrecision[grid] = "default"
          shaderFallbackErrors[grid] = err
        else
          shaderErrors[grid] = "mediump: " .. tostring(err)
                               .. "; default: " .. tostring(retryErr)
        end
      end
      shaders[grid] = sh or false
    end
  end
  return shaders[grid] or nil
end

local liteShader = nil
Voxel3D.liteError = nil

function Voxel3D.liteShader()
  if liteShader == nil then
    local sh, first = compileDoors("lite", false, false, true)
    local err
    if not sh then sh, err = compileDoors("lite", false, true, true) end
    if sh then
      liteShader = sh
    else
      Voxel3D.liteError = "mediump: " .. tostring(first) .. "; default: " .. tostring(err)
      liteShader = false
    end
  end
  return liteShader or Voxel3D.shader()
end

Voxel3D.lite = false

local availableCache = nil

function Voxel3D.available()
  if availableCache ~= nil then return availableCache end
  local ok = Voxel3D.diagnostics().available
  if ok or shaders[false] == false then availableCache = ok end
  return ok
end

function Voxel3D.highpProbe()
  local g = love and love.graphics
  if highp == nil and g and g.newShader then
    local ok, sh = pcall(g.newShader,
      "#if defined(GL_ES) && !defined(GL_FRAGMENT_PRECISION_HIGH)\n#error no highp\n#endif\n"
      .. "vec4 effect(vec4 c, Image t, vec2 u, vec2 s) { return c; }")
    highp = ok
    if ok and sh and sh.release then pcall(sh.release, sh) end
  end
  return highp
end

function Voxel3D.diagnostics()
  local g = love and love.graphics
  local out = {
    render = render,
    highp = Voxel3D.highpProbe(),
    available = false,
    reason = nil,
    shader = { plain = shaders[false] ~= false and shaders[false] ~= nil,
               grid = shaders[true] ~= false and shaders[true] ~= nil },
    shaderErrors = { plain = shaderErrors[false], grid = shaderErrors[true] },
    shaderPrecision = { plain = shaderPrecision[false],
                        grid = shaderPrecision[true] },
    shaderFallbackErrors = { plain = shaderFallbackErrors[false],
                             grid = shaderFallbackErrors[true] },
    depth = { formats = DEPTH_FORMATS, failures = depthFailures },
    lastFailure = Voxel3D.beginFailure,
    liteShader = { error = Voxel3D.liteError, fellBack = liteShader == false },
    doors = shaderDoors,
  }
  if not g then
    out.reason = "no graphics module"
    return out
  end
  if not g.newCanvas then
    out.reason = "missing graphics API: newCanvas"
    return out
  end
  if not g.setDepthMode then
    out.reason = "missing graphics API: setDepthMode"
    return out
  end
  if not g.newShader then
    out.reason = "missing graphics API: newShader"
    return out
  end
  local sh = Voxel3D.shader()
  if not sh then
    out.reason = "scene_shader_compile"
    out.error = shaderErrors[false] or "plain scene shader unavailable"
    return out
  end
  out.available = true
  out.reason = "ready"
  return out
end

function Voxel3D.newMesh(verts, map)
  if #verts == 0 then return nil end
  local ok, mesh = pcall(love.graphics.newMesh, Voxel3D.FORMAT, verts,
                         "triangles", "static")
  if not ok then return nil end
  if map and #map > 0 then pcall(mesh.setVertexMap, mesh, map) end
  return mesh
end

Voxel3D.FACE_CORNERS = {
  [1] = { { 1, 0, 0 }, { 1, 0, 1 }, { 1, 1, 1 }, { 1, 1, 0 } },
  [2] = { { 0, 0, 1 }, { 0, 0, 0 }, { 0, 1, 0 }, { 0, 1, 1 } },
  [3] = { { 0, 1, 0 }, { 1, 1, 0 }, { 1, 1, 1 }, { 0, 1, 1 } },
  [4] = { { 0, 0, 1 }, { 1, 0, 1 }, { 1, 0, 0 }, { 0, 0, 0 } },
  [5] = { { 0, 0, 1 }, { 1, 0, 1 }, { 1, 1, 1 }, { 0, 1, 1 } },
  [6] = { { 1, 0, 0 }, { 0, 0, 0 }, { 0, 1, 0 }, { 1, 1, 0 } },
}

function Voxel3D.pushQuad(map, n)
  local b = n * 4
  map[#map + 1] = b + 1
  map[#map + 1] = b + 2
  map[#map + 1] = b + 3
  map[#map + 1] = b + 1
  map[#map + 1] = b + 3
  map[#map + 1] = b + 4
end

Voxel3D.camera = nil

Voxel3D.skyRayLive = nil

Voxel3D.lookFlat = { 0, 0, -1 }
Voxel3D.descent = 0

local function setLook(eye, focus)
  local dx = focus[1] - eye[1]
  local dy = focus[2] - eye[2]
  local dz = focus[3] - eye[3]
  local len = math.sqrt(dx * dx + dy * dy + dz * dz)
  if len < 1e-6 then return end
  Voxel3D.descent = math.max(0, math.min(1, -dy / len))
  local flat = math.sqrt(dx * dx + dz * dz)
  if flat < 1e-6 then return end
  local lf = Voxel3D.lookFlat
  lf[1], lf[2], lf[3] = dx / flat, 0, dz / flat
end

local skyRay = { base = { 0, 0, 0 }, du = { 0, 0, 0 }, dv = { 0, 0, 0 } }
local camEye, camFocus = { 0, 0, 0 }, { 0, 0, 0 }
local camUp = { 0, 1, 0 }
local UP_Y = { 0, 1, 0 }

function Voxel3D.viewProjection(cx, cy, vw, vh)
  local cam = Voxel3D.camera
  if cam then
    local eye, focus = cam.eye, cam.focus
    Voxel3D.eye = eye
    Voxel3D.focus = focus
    setLook(eye, focus)
    if cam.view and cam.proj then
      Voxel3D.fovY = cam.fov
      Voxel3D.skyRayLive = cam.skyRay
      Mat4.scaleInPlace(mainCamScale, 1, -1, 1)
      Mat4.mulInPlace(mainCamProj, mainCamScale, cam.proj)
      return Mat4.mulInPlace(mainCamVP, mainCamProj, cam.view)
    end
    local dx = eye[1] - focus[1]
    local dy = eye[2] - focus[2]
    local dz = eye[3] - focus[3]
    local dist = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
    Voxel3D.fovY = cam.fov
    local proj = Mat4.perspectiveInPlace(mainCamProj, cam.fov, vw / vh,
                                         math.max(1, dist * 0.05), dist * 4 + 4096)
    Mat4.scaleInPlace(mainCamScale, 1, -1, 1)
    Mat4.mulInPlace(proj, mainCamScale, proj)
    local upv = cam.up or UP_Y
    local fx, fy, fz = -dx / dist, -dy / dist, -dz / dist
    local crx = fy * upv[3] - fz * upv[2]
    local cry = fz * upv[1] - fx * upv[3]
    local crz = fx * upv[2] - fy * upv[1]
    local crl = math.sqrt(crx * crx + cry * cry + crz * crz)
    if crl > 1e-6 then
      crx, cry, crz = crx / crl, cry / crl, crz / crl
      local cux = cry * fz - crz * fy
      local cuy = crz * fx - crx * fz
      local cuz = crx * fy - cry * fx
      local tanY = math.tan(cam.fov / 2)
      local tanX = tanY * (vw / vh)
      local b, u, v = skyRay.base, skyRay.du, skyRay.dv
      b[1] = fx - crx * tanX + cux * tanY
      b[2] = fy - cry * tanX + cuy * tanY
      b[3] = fz - crz * tanX + cuz * tanY
      u[1], u[2], u[3] = crx * 2 * tanX, cry * 2 * tanX, crz * 2 * tanX
      v[1], v[2], v[3] = cux * -2 * tanY, cuy * -2 * tanY, cuz * -2 * tanY
      Voxel3D.skyRayLive = skyRay
    else
      Voxel3D.skyRayLive = nil
    end
    Mat4.lookAtInPlace(mainCamView, eye, focus, upv)
    return Mat4.mulInPlace(mainCamVP, proj, mainCamView)
  end

  Voxel3D.skyRayLive = nil

  local a = Voxel.angle
  local focal = Voxel.FOCAL
  local dist = focal * vh
  local fov = 2 * math.atan(1 / (2 * focal))
  Voxel3D.fovY = fov

  local focus, eye = camFocus, camEye
  local fy = Voxel3D.focusY or 0
  focus[1], focus[2], focus[3] = cx, fy, cy
  eye[1], eye[2], eye[3] = cx, fy + dist * math.cos(a), cy + dist * math.sin(a)
  Voxel3D.eye = eye
  Voxel3D.focus = focus
  setLook(eye, focus)
  camUp[1], camUp[2], camUp[3] = 0, math.sin(a), -math.cos(a)

  local proj = Mat4.perspectiveInPlace(mainCamProj, fov, vw / vh,
                                       math.max(1, dist * 0.05), dist * 4 + 4096)
  Mat4.scaleInPlace(mainCamScale, 1, -1, 1)
  Mat4.mulInPlace(proj, mainCamScale, proj)
  Mat4.lookAtInPlace(mainCamView, eye, focus, camUp)
  return Mat4.mulInPlace(mainCamVP, proj, mainCamView)
end

function Voxel3D.horizonY(h)
  local m, eye, focus = Voxel3D.vp, Voxel3D.eye, Voxel3D.focus
  if not (m and eye and focus and h and h > 0) then return nil end
  local dx = focus[1] - eye[1]
  local dz = focus[3] - eye[3]
  local len = math.sqrt(dx * dx + dz * dz)
  if len < 1e-6 then return nil end
  dx, dz = dx / len, dz / len
  local y = m[5] * dx + m[7] * dz
  local w = m[13] * dx + m[15] * dz
  if w <= 1e-6 then return nil end
  return (y / w * 0.5 + 0.5) * h
end

Voxel3D.tint = { 1, 1, 1 }

Voxel3D.fog = nil

Voxel3D.glassMask = nil
Voxel3D.glassNight = 0

Voxel3D.glassPhase = 0
Voxel3D.glassGlint = 0

Voxel3D.edgeColor = { 0, 0, 0, 0 }
Voxel3D.veil = 0

Voxel3D.edgeBox = { -1e9, -1e9, 1e9, 1e9 }
Voxel3D.edgeBoxFade = { 0, 0 }

function Voxel3D.setEdgeBox(x0, z0, x1, z1, start, stop)
  local eb, ebf = Voxel3D.edgeBox, Voxel3D.edgeBoxFade
  if not (x0 and stop) then
    eb[1], eb[2], eb[3], eb[4] = -1e9, -1e9, 1e9, 1e9
    ebf[1], ebf[2] = 0, 0
    return
  end
  eb[1], eb[2], eb[3], eb[4] = x0, z0, x1, z1
  ebf[1], ebf[2] = start, 1 / math.max(1, stop - start)
end

function Voxel3D.setEdge(r, g, b)
  local ec = Voxel3D.edgeColor
  if not r then
    ec[4] = 0
    return
  end
  ec[1], ec[2], ec[3], ec[4] = r, g, b, 1
end

local skyBodyOut = {}

function Voxel3D.skyBody(w, h)
  local m = Voxel3D.vp
  local b = m and DayNight.body()
  if not b then return nil end
  local x = m[1] * b.dx + m[2] * b.dy + m[3] * b.dz
  local y = m[5] * b.dx + m[6] * b.dy + m[7] * b.dz
  local ww = m[13] * b.dx + m[14] * b.dy + m[15] * b.dz
  if ww <= 1e-6 then return nil end
  local amt, color = DayNight.glow()
  local out = skyBodyOut
  out.x = (x / ww * 0.5 + 0.5) * w
  out.y = (y / ww * 0.5 + 0.5) * h
  out.dx, out.dy, out.dz = b.dx, b.dy, b.dz
  out.moon = b.moon
  out.glowAmt = amt
  out.glowColor = color
  return out
end

local discMesh = nil
local discVerts = { { 0, 0, 0, 1 }, { 0, 0, 1, 1 }, { 0, 0, 1, 0 }, { 0, 0, 0, 0 } }
local DISC_CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }

local function paintDisc(img)
  if not discMesh then
    discMesh = love.graphics.newMesh(4, "fan", "stream")
  end
  discMesh:setVertices(discVerts)
  discMesh:setTexture(img)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(discMesh)
end

local function drawWorldDisc(w, h)
  local b = DayNight.body()
  if not (b and b.dy and b.dy > 0.005) then return end
  local amt = DayNight.glow()
  local img = Sky.discImage(b.moon, Sky.discLooming(amt, b.moon))
  if not img then return end
  local m = Voxel3D.vp
  if not m then return end
  local hl = math.sqrt(b.dx * b.dx + b.dz * b.dz)
  if hl < 1e-6 then return end
  local rx, rz = b.dz / hl, -b.dx / hl
  local ux = -rz * b.dy
  local uy = rz * b.dx - rx * b.dz
  local uz = rx * b.dy
  local ul = math.sqrt(ux * ux + uy * uy + uz * uz)
  if ul < 1e-6 then return end
  ux, uy, uz = ux / ul, uy / ul, uz / ul
  if uy < 0 then ux, uy, uz = -ux, -uy, -uz end
  local ang = Sky.DISC_FRAC * (Voxel3D.fovY or 1)
  if Sky.discLooming(amt, b.moon) then ang = ang * 1.4 end
  local k = math.tan(ang)
  for i = 1, 4 do
    local c = DISC_CORNERS[i]
    local vx = b.dx + (rx * c[1] + ux * c[2]) * k
    local vy = b.dy + (uy * c[2]) * k
    local vz = b.dz + (rz * c[1] + uz * c[2]) * k
    local x = m[1] * vx + m[2] * vy + m[3] * vz
    local y = m[5] * vx + m[6] * vy + m[7] * vz
    local ww = m[13] * vx + m[14] * vy + m[15] * vz
    if ww <= 1e-6 then return end
    local v = discVerts[i]
    v[1], v[2] = (x / ww * 0.5 + 0.5) * w, (y / ww * 0.5 + 0.5) * h
  end
  pcall(paintDisc, img)
end

local bandMesh = nil
local bandVerts = { { 0, 0, 0, 0, 1, 1, 1, 0 }, { 0, 0, 0, 0, 1, 1, 1, 0 },
                    { 0, 0, 0, 0, 1, 1, 1, 1 }, { 0, 0, 0, 0, 1, 1, 1, 1 } }

Voxel3D.HORIZON_BAND = 0.12

local function horizonBand(w, h, hy, ec, alpha)
  if not hy or hy <= 0 then
    love.graphics.setColor(ec[1], ec[2], ec[3], alpha)
    love.graphics.rectangle("fill", 0, 0, w, h)
    love.graphics.setColor(1, 1, 1, 1)
    return
  end
  local band = math.max(2, h * Voxel3D.HORIZON_BAND)
  if hy - band > h then return end
  if not bandMesh then
    bandMesh = love.graphics.newMesh(4, "fan", "stream")
  end
  local top, bottom = hy - band, hy
  local v = bandVerts
  v[1][1], v[1][2] = 0, top
  v[2][1], v[2][2] = w, top
  v[3][1], v[3][2] = w, bottom
  v[4][1], v[4][2] = 0, bottom
  for i = 1, 4 do
    local c = v[i]
    c[5], c[6], c[7] = ec[1], ec[2], ec[3]
    c[8] = i <= 2 and 0 or alpha
  end
  bandMesh:setVertices(v)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(bandMesh)
  if bottom < h then
    love.graphics.setColor(ec[1], ec[2], ec[3], alpha)
    love.graphics.rectangle("fill", 0, bottom, w, h - bottom)
    love.graphics.setColor(1, 1, 1, 1)
  end
end

local maskSize = setmetatable({}, { __mode = "k" })

local function sendFrameUniforms(sh)
  U.mat(sh, "vp", Voxel3D.vp)
  U.v3(sh, "eye", Voxel3D.eye)
  U.num(sh, "ghost", 0)
  U.v3(sh, "ghostColor", Voxel3D.GHOST_COLOR)
  U.v3(sh, "dayTint", Voxel3D.tint or ONES)
  local fog = Voxel3D.fog
  if fog then
    U.v3(sh, "fogColor", fog.color or ZEROS)
    U.vec4(sh, "fogInfo", fog.density or 0, fog.start or 0, fog.heightK or 0, 0)
  else
    U.vec3(sh, "fogColor", 0, 0, 0)
    U.vec4(sh, "fogInfo", 0, 0, 0, 0)
  end
  local mask = Voxel3D.glassMask or GlassMask.blank()
  if mask then
    U.tex(sh, "glassMask", mask)
    local dims = maskSize[mask]
    if not dims then
      local ok, mw, mh = pcall(mask.getDimensions, mask)
      dims = { ok and mw or 1, ok and mh or 1 }
      maskSize[mask] = dims
    end
    U.vec2(sh, "glassSize", dims[1], dims[2])
  end
  U.num(sh, "glassNight", Voxel3D.glassNight or 0)
  U.num(sh, "glassPhase", Voxel3D.glassPhase or 0)
  U.num(sh, "glassGlint", Voxel3D.glassGlint or 0)
  U.num(sh, "glassOn", 1)
  U.vec4(sh, "edgeColor", Voxel3D.edgeColor[1], Voxel3D.edgeColor[2],
         Voxel3D.edgeColor[3], Voxel3D.edgeColor[4])
  U.vec3(sh, "curve", 0, 0, 0)
  U.num(sh, "pull", 0)
  U.num(sh, "cutOn", 0)
  U.num(sh, "cutGhost", 0)
end

function Voxel3D.beginScene(w, h, cx, cy, vw, vh, sky, slot)
  Voxel3D.beginFailure = nil
  local sh = Voxel3D.lite and Voxel3D.liteShader() or Voxel3D.shader()
  if not sh then
    Voxel3D.beginFailure = shaderErrors[false] or Voxel3D.liteError
                           or "plain scene shader unavailable"
    return false
  end
  local name = slot or "world"
  local slotHeld = slots[name]
  local readable = V.require("Water").enabled()
  if not (slotHeld and slotHeld.w == w and slotHeld.h == h) then
    local ok, c, err = PixelCanvas.new(w, h)
    if not ok then
      Voxel3D.beginFailure = err or "scene color canvas allocation failed"
      return false
    end
    c:setFilter("nearest", "nearest")
    if slotHeld then releaseSlot(slotHeld) end
    slotHeld = { canvas = c, w = w, h = h, depth = newDepth(w, h, readable),
                 readable = readable }
    slots[name] = slotHeld
  elseif slotHeld.readable ~= readable then
    if slotHeld.depth and slotHeld.depth.release then
      pcall(slotHeld.depth.release, slotHeld.depth)
    end
    slotHeld.depth, slotHeld.target, slotHeld.readable = newDepth(w, h, readable), nil, readable
  end
  held = slotHeld
  canvas, canvasW, canvasH = held.canvas, w, h
  prevCanvas = love.graphics.getCanvas and love.graphics.getCanvas() or nil
  local ok = pcall(love.graphics.setCanvas, depthTarget())
  if not ok and held.depth then
    pcall(held.depth.release, held.depth)
    held.depth = nil
    held.target = nil
    ok = pcall(love.graphics.setCanvas, depthTarget())
  end
  render.canvas = w .. "x" .. h
  if not held.depth then render.depth = "implicit" end
  if not ok then
    restoreCanvas(prevCanvas)
    prevCanvas = nil
    Voxel3D.beginFailure = held.depth
                           and "scene depth canvas could not bind"
                           or "scene canvas/depth target could not bind"
    return false
  end
  Voxel3D.vp = Voxel3D.viewProjection(cx, cy, vw, vh)
  Mat4.planesInPlace(viewPlanes, Voxel3D.vp)
  Voxel3D.cell = w / math.max(1, vw or w)
  local ray = Voxel3D.skyRayLive
  local hy = Voxel3D.horizonY(h)
  Voxel3D.skyEdge = (sky and sky.bands) and Sky.region(h, hy) or nil
  if sky then
    local ec = Voxel3D.edgeColor
    local edged = ec[4] > 0
    if edged then
      love.graphics.clear(ec[1], ec[2], ec[3], sky[4] or 1, true, true)
    else
      love.graphics.clear(sky[1], sky[2], sky[3], sky[4] or 1, true, true)
    end
    if ray and sky.bands then
      Sky.paint(w, h, sky, nil, Voxel3D.cell, Voxel3D.skyBody(w, h),
                nil, nil, ray)
      drawWorldDisc(w, h)
    else
      Sky.paint(w, h, sky, hy, Voxel3D.cell,
                sky.bands and Voxel3D.skyBody(w, h) or nil)
    end
    if edged then pcall(horizonBand, w, h, hy, ec, sky[4] or 1) end
  else
    love.graphics.clear(0, 0, 0, 0, true, true)
  end
  love.graphics.setDepthMode("lequal", true)
  Voxel3D.cull("none")
  love.graphics.setShader(sh)
  love.graphics.setColor(1, 1, 1, 1)
  sendFrameUniforms(sh)
  local m = Voxel3D.vp
  Voxel3D.focusW = m[13] * cx + m[14] * (Voxel3D.focusY or 0) + m[15] * cy + m[16]
  activeShader = sh
  active = true
  return true
end

function Voxel3D.boxVisible(x0, y0, z0, x1, y1, z1)
  if not viewPlanes[24] then return true end
  return Mat4.boxVisible(viewPlanes, x0, y0, z0, x1, y1, z1)
end

function Voxel3D.depth(mode)
  if not active then return end
  pcall(love.graphics.setDepthMode, mode == "always" and "always" or "lequal",
        true)
end

Voxel3D.GHOST_COLOR = { 0.26, 0.26, 0.28 }
Voxel3D.GHOST_ALPHA = 0.5

local ghostMask, cutCount = nil, 0

function Voxel3D.beginGhost(color, alpha)
  if not active then return end
  pcall(love.graphics.setDepthMode, "greater", false)
  love.graphics.setColor(1, 1, 1, alpha or Voxel3D.GHOST_ALPHA)
  if activeShader then
    U.v3(activeShader, "ghostColor", color or Voxel3D.GHOST_COLOR)
    if ghostMask then U.tex(activeShader, "cutMask", ghostMask) end
    render.ghostMode = ghostMask and 2 or cutCount > 0 and 3 or 1
    U.num(activeShader, "ghost", render.ghostMode)
  end
end

local function mirrorCanvas()
  if held.mirror then return held.mirror end
  local ok, c = PixelCanvas.new(held.w, held.h)
  if not (ok and c) then return nil end
  pcall(c.setFilter, c, "nearest", "nearest")
  pcall(c.setWrap, c, "clamp", "clamp")
  held.mirror = c
  return c
end

function Voxel3D.beginWater(mirrored)
  if not (active and canvas and held and held.depth) then return nil end
  love.graphics.setShader()
  if not mirrored then
    love.graphics.setDepthMode()
    if not pcall(love.graphics.setCanvas, canvas) then
      pcall(love.graphics.setCanvas, depthTarget())
      return nil
    end
    return false, held.depth
  end
  if not mirrorCanvas() then return nil end
  if not pcall(love.graphics.setCanvas, held.mirror) then
    pcall(love.graphics.setCanvas, depthTarget())
    return nil
  end
  love.graphics.setDepthMode()
  love.graphics.setBlendMode("replace", "premultiplied")
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(canvas)
  love.graphics.setBlendMode("alpha")
  if not pcall(love.graphics.setCanvas, canvas) then
    pcall(love.graphics.setCanvas, depthTarget())
    return nil
  end
  return held.mirror, held.depth
end

function Voxel3D.endWater()
  if not active then return end
  pcall(love.graphics.setCanvas, depthTarget())
  pcall(love.graphics.setDepthMode, "lequal", true)
  love.graphics.setColor(1, 1, 1, 1)
  if activeShader then love.graphics.setShader(activeShader) end
end

function Voxel3D.depthReadable()
  return (active and held and held.depth and held.readable) and true or false
end

function Voxel3D.glass(on)
  if not (active and activeShader) then return end
  U.num(activeShader, "glassOn", on and 1 or 0)
end

function Voxel3D.glassTexture(img, w, h)
  if not (active and activeShader and img) then return end
  U.tex(activeShader, "glassMask", img)
  U.vec2(activeShader, "glassSize", w, h)
end

function Voxel3D.endGhost()
  if not active then return end
  pcall(love.graphics.setDepthMode, "lequal", true)
  love.graphics.setColor(1, 1, 1, 1)
  if activeShader then
    if ghostMask then U.tex(activeShader, "cutMask", GlassMask.blank()) end
    U.num(activeShader, "ghost", 0)
  end
end

local cutWidth, cutPitch, cutPhase, cutRange
local doorBuf = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0 } }

local function nearestDoor(doors, kind, px, skip)
  local best, bestD
  for i = 1, doors and #doors or 0 do
    local d = doors[i]
    if d.kind == kind and d ~= skip then
      local dist = px and math.abs((d.x0 + d.x1) * 0.5 - px) or 0
      if not best or dist < bestD then best, bestD = d, dist end
    end
  end
  return best
end

function Voxel3D.doorPack(n, boxes, dst)
  local z, k = dst[3], 0
  z[1], z[2], z[3] = 0, 0, 0
  for i = 1, 2 do
    local v = dst[i]
    v[1], v[2], v[3], v[4] = 0, 0, 0, 0
    local s = i <= (n or 0) and boxes[i]
    if s then
      local ox, oz, px = s.ox or 0, s.oz or 0, boxes.px
      local f = nearestDoor(s.doors, "front", px and px - ox)
      local r = nearestDoor(s.doors, "rear", px and px - ox)
      local f2 = not r and f and nearestDoor(s.doors, "front", px and px - ox, f)
      if f then
        v[1], v[2], k = f.x0 + ox, f.x1 + ox, k + 1
      end
      if r then
        v[3], v[4], z[i], k = r.x0 + ox + 2, r.x1 + ox - 2, r.z + oz, k + 1
      elseif f2 then
        v[3], v[4], k = f2.x1 + ox, f2.x0 + ox, k + 1
      end
      if f or r then z[3] = s.doorH or 16 end
    end
  end
  return k
end

function Voxel3D.cutStyle(scale, seconds)
  local width = math.max(1, math.min(3, math.floor(scale * 0.5 + 0.5))) + 1
  return width, width * 5, (seconds * 0.5) % 1
end

function Voxel3D.setCut(n, boxes, facade)
  ghostMask = nil
  cutCount = 0
  render.cutDoors = 0
  if not (active and activeShader) or not n or n <= 0 then return end
  local sh = activeShader
  local a = boxes[1]
  U.vec4(sh, "cutA", a.x0, a.z0, a.x1, a.z1)
  local b = n > 1 and boxes[2] or a
  U.vec4(sh, "cutB", b.x0, b.z0, b.x1, b.z1)
  U.vec4(sh, "cutY", a.alpha, b.alpha, a.tint or 1, b.tint or 1)
  U.vec2(sh, "cutTop", a.y1 + 0.5, b.y1 + 0.5)
  U.vec2(sh, "cutBase", a.y0 - 0.01, b.y0 - 0.01)
  U.num(sh, "cutFacade", facade or 2)
  cutWidth, cutPitch, cutPhase = Voxel3D.cutStyle(Voxel3D.cell, love.timer.getTime())
  cutRange = boxes.fadeRange
  U.vec3(sh, "cutDash", 1 / cutPitch, cutPhase, cutRange)
  U.vec4(sh, "footA", a.left or a.x0, a.back or a.z0, a.right or a.x1, a.front or a.z1)
  U.vec4(sh, "footB", b.left or b.x0, b.back or b.z0, b.right or b.x1, b.front or b.z1)
  render.cutDoors = Voxel3D.doorPack(n, boxes, doorBuf)
  local da, db, dz = doorBuf[1], doorBuf[2], doorBuf[3]
  U.vec4(sh, "cutDoorA", da[1], da[2], da[3], da[4])
  U.vec4(sh, "cutDoorB", db[1], db[2], db[3], db[4])
  U.vec3(sh, "cutDoorZ", dz[1], dz[2], dz[3])
  cutCount = n > 1 and 2 or 1
end

function Voxel3D.cutting(on, ground)
  if not (active and activeShader) then return end
  U.num(activeShader, "cutOn", on and cutCount or ground and -cutCount or 0)
end

local outlineShader, outlining
local OUTLINE = DASH .. [[
  uniform vec2 pixel;
  vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec4 c = Texel(tex, uv);
    if (c.a <= 0.0) discard;
    vec2 dx = vec2(pixel.x, 0.0);
    vec2 dy = vec2(0.0, pixel.y);
    float edge = min(min(Texel(tex, uv + dx).a, Texel(tex, uv - dx).a),
                     min(Texel(tex, uv + dy).a, Texel(tex, uv - dy).a));
    if (edge == 0.0) {
      float dash = stroke(sc);
      c.rgb = mix(c.rgb, cutInk, dash * (1.0 - c.a) / cutDash.z);
      c.a = mix(c.a, 1.0, 0.8 * dash);
    }
    return c;
  }
]]

local function beginOutline()
  if not held.depth then
    render.outline = "no depth canvas"
    return false
  end
  if outlineShader == nil then
    local ok, sh = pcall(love.graphics.newShader, OUTLINE)
    outlineShader = ok and sh or false
    if not ok then render.outlineError = tostring(sh) end
  end
  if not outlineShader then
    render.outline = "shader failed"
    return false
  end
  if not mirrorCanvas() then
    render.outline = "mirror alloc failed"
    return false
  end
  local target = held.mirrorTarget
  if not target or target.depthstencil ~= held.depth then
    target = { held.mirror, depthstencil = held.depth }
    held.mirrorTarget = target
  end
  if not pcall(love.graphics.setCanvas, target) then
    render.outline = "bind failed"
    return false
  end
  render.outline = "ok"
  love.graphics.clear(0, 0, 0, 0, false, false)
  love.graphics.setBlendMode("replace", "premultiplied")
  love.graphics.setDepthMode("lequal", true)
  return true
end

function Voxel3D.beginCutGhost(depthOnly)
  if not (active and activeShader) or cutCount == 0 then return false end
  U.num(activeShader, "cutOn", cutCount)
  U.num(activeShader, "cutGhost", 1)
  if depthOnly then
    outlining = beginOutline()
    render.cutPass = outlining and "outline" or "colormask"
    if outlining then return true end
    love.graphics.setColorMask(false, false, false, false)
    pcall(love.graphics.setDepthMode, "lequal", true)
  elseif outlining then
    return false
  else
    love.graphics.setColorMask(true, true, true, true)
    pcall(love.graphics.setDepthMode, "lequal", false)
  end
  return true
end

function Voxel3D.endCutGhost()
  if not (active and activeShader) then return end
  love.graphics.setColorMask(true, true, true, true)
  if outlining then
    outlining = false
    love.graphics.setCanvas(depthTarget())
    love.graphics.setDepthMode()
    love.graphics.setBlendMode("alpha")
    love.graphics.setShader(outlineShader)
    U.vec2(outlineShader, "pixel", cutWidth / held.w, cutWidth / held.h)
    U.vec3(outlineShader, "cutDash", 1 / cutPitch, cutPhase, cutRange)
    love.graphics.draw(held.mirror)
    ghostMask = held.mirror
    love.graphics.setShader(activeShader)
  end
  pcall(love.graphics.setDepthMode, "lequal", true)
  U.num(activeShader, "cutGhost", 0)
  U.num(activeShader, "cutOn", 0)
end

Voxel3D.BLOB_EPS = 0.25
Voxel3D.BLOB_PULL = 6
Voxel3D.BLOB_ALPHA = 0.40

function Voxel3D.blobPosition(px, py)
  return math.floor(px + 0.5), math.floor(py + 0.5)
end

function Voxel3D.beginBlobs()
  if not active then return end
  pcall(love.graphics.setDepthMode, "lequal", false)
  love.graphics.setColor(0, 0, 0, Voxel3D.BLOB_ALPHA)
end

function Voxel3D.endBlobs()
  if not active then return end
  pcall(love.graphics.setDepthMode, "lequal", true)
  love.graphics.setColor(1, 1, 1, 1)
end

function Voxel3D.borderUniforms(sh)
  local from = Voxel3D.ring and Voxel3D.voidFrom
  if from then
    U.tex(sh, "borderTile", from.canvas)
    U.vec3(sh, "borderMix", 1 / from.width, 1 / from.height, Voxel3D.voidWeight)
  else
    U.vec3(sh, "borderMix", 0, 0, 0)
  end
end

function Voxel3D.bindPalette(sh, texture)
  if type(texture) == "table" and texture.lookup then
    U.tex(sh, "paletteLut", texture.lookup)
    U.num(sh, "indexedMode", texture.sprite and 2 or 1)
    return texture.image
  end
  U.num(sh, "indexedMode", 0)
  return texture
end

local function prepare(sh, mesh, texture, model, pull)
  texture = Voxel3D.bindPalette(sh, texture)
  Voxel3D.borderUniforms(sh)
  if texture then mesh:setTexture(texture) end
  U.mat(sh, "model", model or IDENTITY)
  local eb, ebf = Voxel3D.edgeBox, Voxel3D.edgeBoxFade
  U.vec4(sh, "edgeBox", eb[1], eb[2], eb[3], eb[4])
  U.vec2(sh, "edgeBoxFade", ebf[1], model and 0 or ebf[2])
  U.num(sh, "veil", Voxel3D.veil or 0)
  local pack = Voxel3D.shadePack
  U.vec2(sh, "shadePack", pack and 1 or 0, pack or 0)
  U.num(sh, "gradeAmt", Voxel3D.grade and Voxel3D.grade - 1 or 0)
  U.num(sh, "pull", pull or 0)
  return texture
end

function Voxel3D.draw(mesh, texture, model, pull, outline)
  if not (active and mesh) then return end
  local sh = activeShader
  if not sh then return end
  texture = prepare(sh, mesh, texture, model, pull)
  love.graphics.draw(mesh)
  if outline then
    outline:setTexture(texture)
    Voxel3D.cull("front")
    love.graphics.draw(outline)
    Voxel3D.cull("none")
  end
end

function Voxel3D.drawRanges(ranges, n, mesh, texture, model, pull)
  if not (active and mesh) or n <= 0 then return end
  local sh = activeShader
  if not sh then return end
  prepare(sh, mesh, texture, model, pull)
  for i = 1, n * 2, 2 do
    mesh:setDrawRange(ranges[i], ranges[i + 1])
    love.graphics.draw(mesh)
  end
  mesh:setDrawRange()
end

function Voxel3D.project(wx, wy, wz)
  local m = Voxel3D.vp
  if not m then return nil end
  local cx = m[1] * wx + m[2] * wy + m[3] * wz + m[4]
  local cy = m[5] * wx + m[6] * wy + m[7] * wz + m[8]
  local cw = m[13] * wx + m[14] * wy + m[15] * wz + m[16]
  if cw <= 1e-6 then return nil end
  local x = (cx / cw * 0.5 + 0.5) * canvasW
  local y = (cy / cw * 0.5 + 0.5) * canvasH
  return x, y, (Voxel3D.focusW or cw) / cw
end

function Voxel3D.beginOverlay()
  if not canvas then return false end
  love.graphics.setShader()
  love.graphics.setDepthMode()
  local prev = love.graphics.getCanvas and love.graphics.getCanvas() or nil
  local ok = pcall(love.graphics.setCanvas, canvas)
  if not ok then return false end
  overlayPrev = prev or false
  love.graphics.setColor(1, 1, 1, 1)
  return true
end

function Voxel3D.endOverlay()
  local prev = overlayPrev
  overlayPrev = nil
  restoreCanvas(prev or nil)
  active, activeShader = false, nil
end

function Voxel3D.endScene()
  if not active then return nil end
  love.graphics.setShader()
  love.graphics.setDepthMode()
  Voxel3D.cull("none")
  restoreCanvas(prevCanvas)
  prevCanvas = nil
  active, activeShader = false, nil
  return canvas
end

function Voxel3D.canvas()
  return canvas
end

function Voxel3D.size()
  return canvasW, canvasH
end

function Voxel3D.invalidate()
  for name, slotHeld in pairs(slots) do
    releaseSlot(slotHeld)
    slots[name] = nil
  end
  canvas, canvasW, canvasH = nil, 0, 0
  held = nil
  prevCanvas, overlayPrev = nil, nil
  shaders[false], shaders[true] = nil, nil
  if liteShader then pcall(liteShader.release, liteShader) end
  liteShader = nil
  Voxel3D.liteError = nil
  if outlineShader then pcall(outlineShader.release, outlineShader) end
  outlineShader, outlining = nil, false
  shaderErrors[false], shaderErrors[true] = nil, nil
  shaderPrecision[false], shaderPrecision[true] = nil, nil
  shaderFallbackErrors[false], shaderFallbackErrors[true] = nil, nil
  shaderDoors.plain, shaderDoors.grid, shaderDoors.lite = nil, nil, nil
  availableCache = nil
  depthFailures = {}
  Voxel3D.beginFailure = nil
  for i = #viewPlanes, 1, -1 do viewPlanes[i] = nil end
  if discMesh and discMesh.release then pcall(discMesh.release, discMesh) end
  discMesh = nil
  if bandMesh and bandMesh.release then pcall(bandMesh.release, bandMesh) end
  bandMesh = nil
  Sky.invalidate()
  V.require("Water").invalidate()
  GlassMask.invalidate()
end

return Voxel3D
