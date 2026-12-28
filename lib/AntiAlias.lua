local V = ...

local ModSetting = V.require("ModSetting")

local AntiAlias = {}

AntiAlias.KEY = "aa"
AntiAlias.LABEL = "AA"

AntiAlias.setting = ModSetting.new(AntiAlias.KEY, AntiAlias.LABEL,
                                   { 0, 2, 4 }, { "OFF", "2X", "4X" })

local live = 1

function AntiAlias.samples()
  return tonumber(AntiAlias.setting:get()) or 0
end

local function wanted()
  local n = AntiAlias.samples()
  if n <= 1 then return 1 end
  return math.sqrt(n)
end

local function textureLimit()
  if not (love.graphics and love.graphics.getSystemLimits) then return nil end
  local ok, limits = pcall(love.graphics.getSystemLimits)
  return (ok and limits and limits.texturesize) or nil
end

function AntiAlias.expand(w, h)
  local s = wanted()
  local max = textureLimit()
  if max and max > 0 then
    s = math.min(s, max / math.max(1, w), max / math.max(1, h))
  end
  if s ~= s or s <= 1.01 then
    live = 1
    return w, h
  end
  local ew, eh = math.floor(w * s + 0.5), math.floor(h * s + 0.5)
  live = ew / math.max(1, w)
  return ew, eh
end

function AntiAlias.factor()
  return live
end

local targets = {}

local function targetFor(slot, w, h)
  local t = targets[slot]
  if not (t and t.w == w and t.h == h) then
    local ok, c = pcall(love.graphics.newCanvas, w, h, { dpiscale = 1 })
    if not (ok and c) then return nil end
    pcall(c.setFilter, c, "nearest", "nearest")
    if t and t.canvas and t.canvas.release then pcall(t.canvas.release, t.canvas) end
    t = { canvas = c, w = w, h = h }
    targets[slot] = t
  end
  return t.canvas
end

local SHADER = [[
  uniform LOVE_HIGHP_OR_MEDIUMP vec2 tap;
  uniform LOVE_HIGHP_OR_MEDIUMP vec2 wide;
  uniform float sharp;
  vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    LOVE_HIGHP_OR_MEDIUMP vec2 tc = VaryingTexCoord.st;
    vec4 a = fullTexel(tex, tc + vec2(-tap.x, -tap.y));
    vec4 b = fullTexel(tex, tc + vec2( tap.x, -tap.y));
    vec4 c = fullTexel(tex, tc + vec2(-tap.x,  tap.y));
    vec4 d = fullTexel(tex, tc + vec2( tap.x,  tap.y));
    float al = (a.a + b.a + c.a + d.a) * 0.25;
    if (al <= 0.001) return vec4(0.0);
    vec3 avg = a.rgb * a.a + b.rgb * b.a + c.rgb * c.a + d.rgb * d.a;
    vec4 e = fullTexel(tex, tc + vec2(-wide.x, -wide.y));
    vec4 f = fullTexel(tex, tc + vec2( wide.x, -wide.y));
    vec4 g = fullTexel(tex, tc + vec2(-wide.x,  wide.y));
    vec4 h = fullTexel(tex, tc + vec2( wide.x,  wide.y));
    vec3 blr = e.rgb * e.a + f.rgb * f.a + g.rgb * g.a + h.rgb * h.a;
    vec3 p = avg + sharp * (avg - blr);
    return vec4(p / (al * 4.0), al) * color;
  }
]]

AntiAlias.SHARP = 0.25

local shader = nil

local function getShader()
  if shader == nil then
    local ok, sh = pcall(love.graphics.newShader, V.require("Voxel3D").FULL_TEXEL .. SHADER)
    shader = (ok and sh) or false
  end
  return shader or nil
end

local function fold(target, canvas, sx, sy)
  love.graphics.setCanvas(target)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.draw(canvas, 0, 0, 0, sx, sy)
end

local tapBuf, wideBuf = { 0, 0 }, { 0, 0 }

function AntiAlias.resolve(canvas, w, h, slot)
  if not canvas then return canvas end
  local ok, cw, ch = pcall(canvas.getDimensions, canvas)
  if not ok or (cw == w and ch == h) then return canvas end
  local target = targetFor(slot or "world", w, h)
  if not target then return canvas end

  local sh = getShader()
  local prevBlend, prevAlpha = love.graphics.getBlendMode()
  pcall(canvas.setFilter, canvas, "linear", "linear")
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.setBlendMode("replace", "premultiplied")
  if sh then
    love.graphics.setShader(sh)
    tapBuf[1], tapBuf[2] = 0.5 / cw, 0.5 / ch
    pcall(sh.send, sh, "tap", tapBuf)
    local s = cw / math.max(1, w)
    wideBuf[1], wideBuf[2] = s / cw, s / ch
    pcall(sh.send, sh, "wide", wideBuf)
    pcall(sh.send, sh, "sharp", AntiAlias.SHARP or 0)
  end
  local prev = love.graphics.getCanvas and love.graphics.getCanvas() or nil
  local drew = pcall(fold, target, canvas, w / cw, h / ch)
  if not (prev and pcall(love.graphics.setCanvas, prev)) then
    love.graphics.setCanvas()
  end
  love.graphics.setShader()
  love.graphics.setBlendMode(prevBlend or "alpha", prevAlpha)
  pcall(canvas.setFilter, canvas, "nearest", "nearest")
  return drew and target or canvas
end

function AntiAlias.invalidate()
  for slot, t in pairs(targets) do
    if t.canvas and t.canvas.release then pcall(t.canvas.release, t.canvas) end
    targets[slot] = nil
  end
end

function AntiAlias.row()
  return AntiAlias.setting:row()
end

return AntiAlias
