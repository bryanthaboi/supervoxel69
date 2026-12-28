local V = ...

local ModSetting = V.require("ModSetting")
local Sky = V.require("Sky")
local DayNight = V.require("DayNight")
local Mat4 = V.require("Mat4")

local Water = {}

Water.KEY = "water"
Water.LABEL = "WATER"

Water.setting = ModSetting.new(Water.KEY, Water.LABEL,
                               { "off", "sky", "half", "full" },
                               { "OFF", "SKY", "HALF", "FULL" })

local androidChecked = false
local android = false

function Water.onAndroid()
  if Water._androidOverride ~= nil then return Water._androidOverride end
  if not androidChecked then
    androidChecked = true
    local ok, Platform = pcall(require, "src.core.Platform")
    if ok and type(Platform) == "table" then
      local okP, info = pcall(Platform.detect)
      android = okP and type(info) == "table"
                and tostring(info.os or "") == "Android"
    end
  end
  return android
end

function Water.level()
  if Water.onAndroid() then return 0 end
  local v = Water.setting:get()
  if v == "off" then return 0 end
  if v == "sky" then return 1 end
  if v == "half" then return 2 end
  return 3
end

function Water.enabled()
  return Water.level() > 0
end

Water.FRESNEL_FLOOR = 0.34
Water.FRESNEL_CEIL = 0.92
Water.FRESNEL_POWER = 2.0

Water.LEAN_FROM = 0.30
Water.LEAN_FULL = 0.55
Water.LEAN_ELEV = math.asin(Water.LEAN_FROM)

function Water.lean(descent)
  local span = Water.LEAN_FULL - Water.LEAN_FROM
  local t = ((descent or 0) - Water.LEAN_FROM) / span
  if t <= 0 then return 0 end
  return t < 1 and t or 1
end

Water.WAVE_HEIGHT = 5
Water.STILL_WAVE_HEIGHT = 0

Water.WAVE_TRAINS = {
  { 0.150, 0.062, 1.60, 0.60 },
  { 0.058, 0.132, -1.05, 0.29 },
  { -0.041, 0.033, 0.55, 0.11 },
}

Water.WAVE_SWELL = { 0.0325, 0.0134, 0.55, 0.35 }

Water.WAVE_BEND = { -0.0138, 0.0333, 0.35, 1.10 }

Water.WAVE_PROFILES = {
  GYM = {
    trains = {
      { 0.080, 0.030, 0.55, 0.30 },
      { 0.030, 0.085, -0.35, 0.12 },
      { -0.020, 0.012, 0.20, 0.05 },
    },
    swell = { 0.020, 0.008, 0.25, 0.15 },
    bend = { -0.008, 0.020, 0.15, 0.40 },
  },
}

function Water.profileFor(tilesetId)
  return tilesetId and Water.WAVE_PROFILES[tilesetId] or nil
end

Water.WAVE_FPS = 12

Water.WAVE_PIXELS_PER_STEP = 1

function Water.waveRate(trains)
  local t = (trains or Water.WAVE_TRAINS)[1]
  local freq = math.sqrt(t[1] * t[1] + t[2] * t[2])
  local speed = math.abs(t[3])
  if not (freq > 0 and speed > 0) then return 0 end
  return Water.WAVE_PIXELS_PER_STEP * (freq / speed) * Water.WAVE_FPS
end
Water.WAVE_STEPS = 16

Water.WAVE_STRIDE = 1

Water.WAVE_SLOPE = 3.5
Water.WAVE_SLOPE_LEAN = 1.5

Water.RAY_STEPS = 24
Water.RAY_REFINE = 5
Water.RAY_STEP = 3.0
Water.RAY_GROW = 1.18
Water.RAY_THICK = 1.6
Water.EDGE_FADE = 0.14

local SHADER_SRC = [[
varying float vShade;
varying LOVE_HIGHP_OR_MEDIUMP vec3 vBent;

#ifdef VERTEX
uniform mat4 vp;
uniform mat4 model;
uniform vec3 curve;
#ifdef SV69_ATTRIBUTE_LOCATION
layout (location = 3) attribute float VertexShade;
#else
attribute float VertexShade;
#endif
uniform vec2 shadePack;

vec4 position(mat4 transform_projection, vec4 vertex_position) {
  vShade = abs(VertexShade);
  if (shadePack.x > 0.5 && vShade >= 2.0) {
    float q = floor(vShade * 0.5);
    vShade = (vShade - 2.0 * q) * mix(1.0, (q - 1.0) / 254.0, shadePack.y);
  }
  vec4 w = model * vertex_position;
  if (curve.z > 0.0) {
    vec2 cd = w.xz - curve.xy;
    w.y -= dot(cd, cd) * curve.z;
  }
  vBent = w.xyz;
  return vp * w;
}
#endif

#ifdef PIXEL
#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#endif
#endif
uniform mat4 vp;
uniform vec3 eye;
uniform vec2 screen;
uniform float cell;
uniform float pxAngle;
uniform vec3 curve;

float bendDrop(vec2 q) {
  if (curve.z <= 0.0) return 0.0;
  vec2 d = q - curve.xy;
  return dot(d, d) * curve.z;
}

uniform vec3 dayTint;
uniform vec3 fogColor;
uniform vec4 fogInfo;
uniform vec4 edgeColor;
uniform Image borderTile;
uniform vec3 borderMix;
uniform float veil;
uniform vec4 edgeBox;
uniform vec2 edgeBoxFade;

uniform LOVE_HIGHP_OR_MEDIUMP Image reflectTex;
uniform LOVE_HIGHP_OR_MEDIUMP Image skyRamp;
uniform LOVE_HIGHP_OR_MEDIUMP Image depthTex;

uniform float rays;
uniform vec3 lookFlat;
uniform float lean;
uniform float leanElev;
uniform float waveHeight;
uniform float waveSlope;
uniform float waveSlopeLean;
uniform float waveT;
uniform vec4 uTrain1;
uniform vec4 uTrain2;
uniform vec4 uTrain3;
uniform vec4 uSwell;
uniform vec4 uBend;
uniform vec4 faceShade;
uniform vec2 atlasSize;
uniform Image paletteLut;
uniform float indexedMode;
uniform float paletteWater;
uniform float gradeAmt;

vec3 waterColor(vec3 p) {
  if (indexedMode < 0.5) return p * dayTint;
  return Texel(paletteLut, (p.rg * vec2(3.0, 7.0) + 0.5) / vec2(4.0, 8.0)).rgb;
}

vec3 graded(vec3 c) {
  if (gradeAmt == 0.0) return c;
  float luma = dot(c, vec3(0.299, 0.587, 0.114));
  return clamp(c + (c - vec3(luma)) * gradeAmt, 0.0, 1.0);
}

vec3 tileColor(vec3 p) {
  if (indexedMode < 0.5) return graded(p) * dayTint;
  return graded(waterColor(p));
}
uniform float fresnelFloor;
uniform float fresnelCeil;
uniform float fresnelPower;
uniform float rayStep;
uniform float rayGrow;
uniform float rayThick;
uniform float rayFloor;
uniform float edgeFade;

uniform float skyCount;
uniform float skyEdge;
uniform float skyStart;
uniform float skyOn;

uniform vec3 bodyDir;
uniform float bodyOn;
uniform float bodyMoon;
uniform float bodyAng;
uniform vec3 bodyCore;
uniform vec3 bodyMain;
uniform vec3 bodyDark;
uniform float glowAmt;
uniform float glowReach;
uniform vec3 glowColor;

#ifdef VOXEL_GRID
uniform float gridDark;
uniform float gridWidth;
#endif

#ifdef VOXEL_GRID
float columnSeam(vec3 p, vec3 base, float axis) {
  vec3 w = fwidth(base);
  float wide = max(w.x, w.z);
  w.y = wide;
  vec3 d = abs(fract(p + 0.5) - 0.5);
  vec3 px = d / max(w, vec3(1e-6));
  if (axis < 0.5) { px.y += 1e6; }
  else if (axis < 1.5) { px.x += 1e6; }
  else { px.z += 1e6; }
  float near = min(min(px.x, px.y), px.z);
  float span = 1.0 / max(wide, 1e-6);
  float fade = clamp((span - 0.75) * 1.35, 0.0, 1.0);
  return fade * clamp(gridWidth * 0.5 + 0.5 - near, 0.0, 1.0);
}
#endif

vec3 bandAt(float i) {
  return Texel(skyRamp,
               vec2((clamp(i, 0.0, skyCount - 1.0) + 0.5) / skyCount, 0.5)).rgb;
}

float skyPos(vec3 d) {
  vec4 c = vp * vec4(d, 0.0);
  if (c.w <= 1e-6) return 0.0;
  float py = (c.y / c.w * 0.5 + 0.5) * screen.y;
  float row = floor(py / cell) * cell;
  return clamp(row / max(skyEdge, 1.0), 0.0, 1.0) * skyCount;
}

vec3 skyAt(vec3 d, float parity) {
  float pos = skyPos(d);
  float base = min(floor(pos), skyCount - 1.0);
  vec3 c = bandAt(base);
  if (base < skyCount - 1.0 && (pos - base) > skyStart && parity < 0.5) {
    c = bandAt(base + 1.0);
  }
  return c;
}

float crater(vec2 p, vec2 c, float r) {
  vec2 dd = p - c;
  return step(dot(dd, dd), r * r);
}

vec3 bodyAt(vec3 d, vec3 c, float parity) {
  if (bodyOn <= 0.0) return c;
  float ang = acos(clamp(dot(d, bodyDir), -1.0, 1.0));
  if (glowAmt > 0.0) {
    float g = glowAmt * pow(clamp(1.0 - ang / glowReach, 0.0, 1.0), 2.0);
    float lvl = floor(g * 4.0);
    if (g * 4.0 - lvl > 0.5 && parity < 0.5) { lvl += 1.0; }
    c = mix(c, glowColor, min(lvl / 3.0, 1.0) * 0.65);
  }
  if (ang > bodyAng) return c;
  float t = ang / bodyAng;
  if (t > 0.86 && parity < 0.5) return c;
  vec3 disc = (t <= 0.5) ? bodyCore : bodyMain;
  if (bodyMoon > 0.5) {
    vec3 t1 = normalize(cross(vec3(0.0, 1.0, 0.0), bodyDir));
    vec2 dc = vec2(dot(d, t1), dot(d, cross(bodyDir, t1))) / bodyAng;
    float k = 0.0;
//@CRATERS
    if (k > 0.0) { disc = bodyDark; }
  }
  return disc;
}

vec4 project(vec3 p) {
  p.y -= bendDrop(p.xz);
  vec4 c = vp * vec4(p, 1.0);
  if (c.w <= 1e-6) return vec4(0.0, 0.0, 0.0, 0.0);
  return vec4(c.xy / c.w * 0.5 + 0.5, c.z / c.w * 0.5 + 0.5, 1.0);
}

vec4 march(vec3 origin, vec3 dir) {
  vec4 miss = vec4(0.0, 0.0, 0.0, 0.0);
  if (rayFloor > 0.5 && dir.y <= 0.0) return miss;
  vec3 a = origin;
  vec4 pa = project(a);
  if (pa.w < 0.5) return miss;
  float len = rayStep;
  for (int i = 0; i < RAY_STEPS; i++) {
    vec3 b = a + dir * len;
    vec4 pb = project(b);
    if (pb.w < 0.5) return miss;
    if (pb.x < 0.0 || pb.x > 1.0 || pb.y < 0.0 || pb.y > 1.0) return miss;
    float scene = Texel(depthTex, pb.xy).r;
    if (pb.z > scene) {
      float span = max(abs(pb.z - pa.z), 1e-7);
      if (pb.z - scene > span * rayThick) return miss;
      vec3 lo = a;
      vec3 hi = b;
      for (int k = 0; k < RAY_REFINE; k++) {
        vec3 m = (lo + hi) * 0.5;
        vec4 pm = project(m);
        if (pm.z > Texel(depthTex, pm.xy).r) { hi = m; } else { lo = m; }
      }
      vec4 hit = project(hi);
      if (hit.w < 0.5) return miss;
      vec2 e = min(hit.xy, 1.0 - hit.xy);
      float edge = smoothstep(0.0, edgeFade, min(e.x, e.y));
      float far = 1.0 - clamp(float(i) / float(RAY_STEPS), 0.0, 1.0);
      return vec4(Texel(reflectTex, hit.xy).rgb, edge * (0.15 + 0.85 * far));
    }
    a = b;
    pa = pb;
    len *= rayGrow;
  }
  return miss;
}

float waveRaw(vec2 q) {
  float h = sin(dot(q, uTrain1.xy) + waveT * uTrain1.z
                 + uBend.w * sin(dot(q, uBend.xy) + waveT * uBend.z))
             * uTrain1.w * (1.0 - uSwell.w * (0.5 + 0.5 *
                 sin(dot(q, uSwell.xy) + waveT * uSwell.z)));
  h += sin(dot(q, uTrain2.xy) + waveT * uTrain2.z) * uTrain2.w;
  h += sin(dot(q, uTrain3.xy) + waveT * uTrain3.z) * uTrain3.w;
  return h * 0.5 + 0.5;
}

float waveAt(vec2 q) {
  if (waveHeight <= 0.0) return 0.0;
  return floor(waveRaw(q) * waveHeight + 0.5);
}

vec3 waveNormal(vec2 q, float tilt) {
  float h = waveRaw(q);
  float e = waveRaw(q + vec2(1.0, 0.0)) - h;
  float s = waveRaw(q + vec2(0.0, 1.0)) - h;
  return normalize(vec3(-e * tilt, 1.0, -s * tilt));
}

void relief(vec3 base, vec3 dir, out vec3 hit, out vec2 col, out float face,
            out float axis) {
  col = floor(base.xz);
  hit = base;
  face = 1.0;
  axis = 0.0;
  float dy = -dir.y;
  if (waveHeight <= 0.0 || dy < 0.02) return;
  float across = length(dir.xz);
  float reach = waveHeight / dy;
  float span = reach * across;
  if (span < 0.5) {
    hit.y = base.y + waveAt(col);
    return;
  }
  float dist = length(base - eye);
  float stride = max(WAVE_STRIDE, dist * pxAngle / dy);
  float maxSpan = float(WAVE_STEPS) * stride;
  if (span > maxSpan) { reach = maxSpan / max(across, 1e-4); }
  vec3 top = base - dir * reach;
  vec2 wasCol = floor(top.xz);
  for (int i = 1; i <= WAVE_STEPS; i++) {
    vec3 p = mix(top, base, float(i) / float(WAVE_STEPS));
    vec2 q = floor(p.xz);
    float y = base.y + waveAt(q);
    if (p.y <= y) {
      col = q;
      hit = vec3(p.x, y, p.z);
      vec2 d = q - wasCol;
      if (abs(d.x) + abs(d.y) < 0.5) {
        face = 1.0;
        axis = 0.0;
      } else if (abs(d.x) > abs(d.y)) {
        face = (d.x > 0.0) ? faceShade.y : faceShade.x;
        axis = 1.0;
      } else {
        face = (d.y > 0.0) ? faceShade.w : faceShade.z;
        axis = 2.0;
      }
      return;
    }
    wasCol = q;
  }
}

vec2 waveUV(vec2 tc, vec2 col) {
  vec2 texel = 1.0 / atlasSize;
  vec2 tile = 8.0 * texel;
  vec2 org = floor(tc / tile) * tile;
  return org + (mod(col, 8.0) + 0.5) * texel;
}

EFFECT_PREC vec4 effect(EFFECT_PREC vec4 color, Image tex, EFFECT_PREC vec2 tc,
            EFFECT_PREC vec2 sc) {
  vec2 uv = love_PixelCoord / love_ScreenSize.xy;
  vec4 selfC = vp * vec4(vBent, 1.0);
  float selfZ = selfC.z / selfC.w * 0.5 + 0.5;
  if (selfZ > Texel(depthTex, uv).r + 2e-4) discard;

  vec3 sheet = vec3(vBent.x, vBent.y + bendDrop(vBent.xz), vBent.z);
  vec3 view = normalize(sheet - eye);
  vec3 hit;
  vec2 col;
  float face;
  float axis;
  relief(sheet, view, hit, col, face, axis);
  vec3 surf = vec3(col.x + 0.5, hit.y, col.y + 0.5);

  vec4 p = Texel(tex, waveUV(VaryingTexCoord.st, col));
  if (p.a < 0.5) discard;
  vec3 base = tileColor(p.rgb);
  if (paletteWater > 0.5) {
    if (borderMix.z > 0.0)
      base = mix(base, waterColor(Texel(borderTile, fract(sheet.xz * borderMix.xy)).rgb), borderMix.z);
    return vec4(base, 1.0) * color;
  }
  base *= vShade * face;
  if (fogInfo.x > 0.0) {
    float fogRun = max(0.0, length(vBent.xyz - eye) - fogInfo.y);
    float wFog = (1.0 - exp(-fogInfo.x * fogRun))
                 * exp(-max(vBent.y, 0.0) * fogInfo.z);
    base = mix(base, fogColor, wFog);
  }

  vec3 n = waveNormal(col, waveSlope * (1.0 + lean * waveSlopeLean));
  vec3 r = reflect(view, n);
  vec3 rFlat = reflect(view, vec3(0.0, 1.0, 0.0));
  if (lean > 0.0) {
    float fl = length(rFlat.xz);
    vec3 bearing = (fl > 1e-3) ? vec3(rFlat.x / fl, 0.0, rFlat.z / fl)
                               : lookFlat;
    float e = mix(asin(clamp(rFlat.y, -1.0, 1.0)), leanElev, lean);
    r = normalize(bearing * cos(e) + vec3(0.0, sin(e), 0.0) + (r - rFlat));
  }

  float parity = mod(col.x + col.y, 2.0);
  vec3 refl = base;
  if (skyOn > 0.5) {
    refl = bodyAt(r, skyAt(r, parity), parity);
  }
  if (rays > 0.5) {
    vec4 hit = march(surf, r);
    refl = mix(refl, hit.rgb, hit.a);
  }

  float ct = clamp(dot(-view, n), 0.0, 1.0);
  float f = fresnelFloor
            + (fresnelCeil - fresnelFloor) * pow(1.0 - ct, fresnelPower);
  vec3 rgb = mix(base, refl, clamp(f, 0.0, 1.0));

#ifdef VOXEL_GRID
  rgb *= 1.0 - gridDark * columnSeam(hit, sheet, axis);
#endif
  vec2 outside = max(max(edgeBox.xy - vBent.xz, vBent.xz - edgeBox.zw), vec2(0.0));
  float edge = max(veil, clamp((length(outside) - edgeBoxFade.x) * edgeBoxFade.y, 0.0, 1.0));
  if (borderMix.z > 0.0)
    rgb = mix(rgb, waterColor(Texel(borderTile, fract(sheet.xz * borderMix.xy)).rgb), borderMix.z);
  rgb = mix(rgb, edgeColor.rgb, edge * edgeColor.a);
  return vec4(rgb, 1.0) * color;
}
#endif
]]

local function craterSource()
  local out = {}
  for _, c in ipairs(Sky.MOON_CRATERS) do
    out[#out + 1] = ("    k += crater(dc, vec2(%.4f, %.4f), %.4f);")
      :format(c[1], c[2], Sky.CRATER_FRAC)
  end
  return table.concat(out, "\n")
end

Water._craterSource = craterSource

local HALF_STEPS = 16
local HALF_REFINE = 4

local function source(grid, bare, half)
  local src = SHADER_SRC:gsub("//@CRATERS", (craterSource():gsub("%%", "%%%%")))
  local head = ("#define RAY_STEPS %d\n#define RAY_REFINE %d\n"
                .. "#define WAVE_STEPS %d\n#define WAVE_STRIDE %.1f\n")
    :format(half and HALF_STEPS or Water.RAY_STEPS,
            half and HALF_REFINE or Water.RAY_REFINE,
            Water.WAVE_STEPS, Water.WAVE_STRIDE)
  if grid then head = head .. "#define VOXEL_GRID 1\n" end
  head = head .. (bare and "#define EFFECT_PREC\n"
                        or "#define EFFECT_PREC mediump\n")
  return head .. src
end

Water._source = source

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

local shaders = { [false] = { [false] = nil, [true] = nil },
                  [true] = { [false] = nil, [true] = nil } }

function Water.shader(grid, half)
  grid = grid and true or false
  half = half and true or false
  local slot = shaders[grid]
  if slot[half] == nil then
    if not (love.graphics and love.graphics.newShader) then
      slot[half] = false
    else
      local sh, err = newShader(source(grid, false, half))
      if not sh then
        local bareSh, bareErr = newShader(source(grid, true, half))
        sh, err = bareSh, bareSh and nil or (tostring(err) .. "; default: " .. tostring(bareErr))
      end
      if not sh and V and V.mod and V.mod.log then
        V.mod.log:warn("water shader did not compile: %s -- lakes draw flat", tostring(err))
      end
      slot[half] = sh or false
    end
  end
  return slot[half] or nil
end

local active = nil
local U = nil
local IDENTITY = Mat4.identity()
local atlasDims = setmetatable({}, { __mode = "k" })

local function uniforms()
  if not U then U = V.require("Voxel3D").U end
  return U
end

local function waveTime(trains)
  local frame = V.require("TerrainAtlas")._animFrame()
  if type(frame) ~= "number" then return 0 end
  local period = 60 / math.max(1, Water.WAVE_FPS)
  return (math.floor(frame / period) * period / 60)
         * Water.waveRate(trains)
end

Water._waveTime = waveTime

local function vec4(u, sh, name, t)
  u.vec4(sh, name, t[1] or 0, t[2] or 0, t[3] or 0, t[4] or 0)
end

function Water.begin(ctx, profile)
  if not (ctx and ctx.depth) then return false end
  local level = Water.level()
  if level <= 0 then return false end
  local rays = level >= 2 and ctx.reflect and not ctx.still
  local half = level == 2
  local sh = ctx.grid and Water.shader(true, half) or nil
  if not sh then sh = Water.shader(false, half) end
  if not sh then return false end
  local u = uniforms()

  love.graphics.setShader(sh)
  love.graphics.setColor(1, 1, 1, 1)

  u.mat(sh, "vp", ctx.vp)
  u.v3(sh, "eye", ctx.eye)
  u.vec3(sh, "curve", 0, 0, 0)
  local sw, sh2 = ctx.w or 1, ctx.h or 1
  u.vec2(sh, "screen", sw, sh2)
  u.num(sh, "cell", math.max(1, ctx.cell or 1))
  u.num(sh, "pxAngle", (ctx.fov or 1) / math.max(1, sh2))
  if rays then u.tex(sh, "reflectTex", ctx.reflect) end
  u.tex(sh, "depthTex", ctx.depth)

  local Voxel3D = V.require("Voxel3D")
  local pack = Voxel3D.shadePack
  u.vec2(sh, "shadePack", pack and 1 or 0, pack or 0)
  local tint = Voxel3D.tint
  if tint then u.v3(sh, "dayTint", tint) else u.vec3(sh, "dayTint", 1, 1, 1) end
  u.num(sh, "gradeAmt", Voxel3D.grade and Voxel3D.grade - 1 or 0)
  local fog = Voxel3D.fog
  if fog then
    local c = fog.color
    if c then u.v3(sh, "fogColor", c) else u.vec3(sh, "fogColor", 0, 0, 0) end
    u.vec4(sh, "fogInfo", fog.density or 0, fog.start or 0, fog.heightK or 0, 0)
  else
    u.vec3(sh, "fogColor", 0, 0, 0)
    u.vec4(sh, "fogInfo", 0, 0, 0, 0)
  end

  local ec = Voxel3D.edgeColor
  u.vec4(sh, "edgeColor", ec[1], ec[2], ec[3], ec[4])

  u.num(sh, "rays", rays and 1 or 0)
  local lf = ctx.lookFlat
  if lf then u.v3(sh, "lookFlat", lf) else u.vec3(sh, "lookFlat", 0, 0, -1) end
  u.num(sh, "lean", Water.lean(ctx.descent))
  u.num(sh, "leanElev", Water.LEAN_ELEV)
  u.num(sh, "waveHeight", ctx.still and Water.STILL_WAVE_HEIGHT or Water.WAVE_HEIGHT)
  u.num(sh, "waveSlope", Water.WAVE_SLOPE)
  u.num(sh, "waveSlopeLean", Water.WAVE_SLOPE_LEAN)
  local trains = profile and profile.trains or Water.WAVE_TRAINS
  vec4(u, sh, "uTrain1", trains[1])
  vec4(u, sh, "uTrain2", trains[2])
  vec4(u, sh, "uTrain3", trains[3])
  vec4(u, sh, "uSwell", profile and profile.swell or Water.WAVE_SWELL)
  vec4(u, sh, "uBend", profile and profile.bend or Water.WAVE_BEND)
  u.num(sh, "waveT", waveTime(trains))
  local fs = Voxel3D.FACE_SHADE
  u.vec4(sh, "faceShade", fs[1], fs[2], fs[5], fs[6])
  u.num(sh, "fresnelFloor", Water.FRESNEL_FLOOR)
  u.num(sh, "fresnelCeil", Water.FRESNEL_CEIL)
  u.num(sh, "fresnelPower", Water.FRESNEL_POWER)
  u.num(sh, "rayStep", Water.RAY_STEP)
  u.num(sh, "rayGrow", Water.RAY_GROW)
  u.num(sh, "rayThick", Water.RAY_THICK)
  u.num(sh, "rayFloor", ctx.rayFloor and 1 or 0)
  u.num(sh, "edgeFade", Water.EDGE_FADE)

  Water.sendSky(sh, ctx)
  active = sh
  return true
end

local function shade(u, sh, name, shades, i)
  local c = shades[i] or shades[#shades]
  if c then
    u.vec3(sh, name, c[1] / 255, c[2] / 255, c[3] / 255)
  else
    u.vec3(sh, name, 1, 1, 1)
  end
end

function Water.sendSky(sh, ctx)
  local u = uniforms()
  local ramp, count = Sky.ramp()
  local edge = ctx.skyEdge
  if not (ramp and count and edge and edge > 0) then
    u.num(sh, "skyCount", 1)
    u.num(sh, "skyEdge", 1)
    u.num(sh, "skyStart", 2)
    u.num(sh, "skyOn", 0)
    u.num(sh, "bodyOn", 0)
    u.num(sh, "glowAmt", 0)
    return
  end
  u.tex(sh, "skyRamp", ramp)
  u.num(sh, "skyCount", count)
  u.num(sh, "skyEdge", edge)
  u.num(sh, "skyStart", Sky.DITHER and Sky.DITHER_START or 2)
  u.num(sh, "skyOn", 1)

  local body = DayNight.body()
  if not body then
    u.num(sh, "bodyOn", 0)
    u.num(sh, "glowAmt", 0)
    return
  end
  local amt, glowColor = DayNight.glow()
  local h = ctx.h or 1
  local cell = math.max(1, ctx.cell or 1)
  local perRadian = h / math.max(1e-4, ctx.fov or 1)
  local discCtx = ctx.disc
  if not discCtx then
    discCtx = {}
    ctx.disc = discCtx
  end
  discCtx.moon, discCtx.glowAmt = body.moon, amt
  local rpx = Sky.discRadius(h, cell, discCtx)
  local shades = Sky.discShades(body.moon)
  local twilight = (amt or 0) > 0.25 and not body.moon
  u.num(sh, "bodyOn", 1)
  u.num(sh, "bodyMoon", body.moon and 1 or 0)
  u.vec3(sh, "bodyDir", body.dx, body.dy, body.dz)
  u.num(sh, "bodyAng", rpx / perRadian)
  shade(u, sh, "bodyCore", shades, 1)
  shade(u, sh, "bodyMain", shades, twilight and 3 or 2)
  shade(u, sh, "bodyDark", shades, 3)
  u.num(sh, "glowAmt", (not body.moon) and (amt or 0) or 0)
  if glowColor then
    u.vec3(sh, "glowColor", glowColor[1] / 255, glowColor[2] / 255,
           glowColor[3] / 255)
  else
    u.vec3(sh, "glowColor", 1, 0.88, 0.66)
  end
  u.num(sh, "glowReach", ((ctx.w or 1) * Sky.GLOW_REACH) / perRadian)
end

local function prepare(mesh, texture, model)
  local u = uniforms()
  local Voxel3D = V.require("Voxel3D")
  u.num(active, "paletteWater", type(texture) == "table" and texture.lookup and not texture.water and 1 or 0)
  texture = Voxel3D.bindPalette(active, texture)
  if texture then
    mesh:setTexture(texture)
    local dims = atlasDims[texture]
    if not dims and texture.getDimensions then
      local ok, w, h = pcall(texture.getDimensions, texture)
      dims = ok and { w, h } or false
      atlasDims[texture] = dims
    end
    if dims then u.vec2(active, "atlasSize", dims[1], dims[2]) end
  end
  u.mat(active, "model", model or IDENTITY)
  local eb, ebf = Voxel3D.edgeBox, Voxel3D.edgeBoxFade
  u.vec4(active, "edgeBox", eb[1], eb[2], eb[3], eb[4])
  u.vec2(active, "edgeBoxFade", ebf[1], model and 0 or ebf[2])
  u.num(active, "veil", Voxel3D.veil or 0)
  Voxel3D.borderUniforms(active)
end

function Water.draw(mesh, texture, model)
  if not (active and mesh) then return end
  prepare(mesh, texture, model)
  love.graphics.draw(mesh)
end

function Water.drawRanges(ranges, n, mesh, texture, model)
  if not (active and mesh) or n <= 0 then return end
  prepare(mesh, texture, model)
  for i = 1, n * 2, 2 do
    mesh:setDrawRange(ranges[i], ranges[i + 1])
    love.graphics.draw(mesh)
  end
  mesh:setDrawRange()
end

function Water.finish()
  active = nil
end

function Water.invalidate()
  for _, slot in pairs(shaders) do
    for k, sh in pairs(slot) do
      if sh and sh.release then pcall(sh.release, sh) end
      slot[k] = nil
    end
  end
  active = nil
end

return Water
