local V = ...

local DayNight = V.require("DayNight")
local PaletteFX = require("src.render.PaletteFX")

local Sky = {}

Sky.MAX_BANDS = 8

Sky.DITHER = true
Sky.DITHER_START = 0.6

Sky.SPAN = 0.23

Sky.ELEV_SPAN = math.rad(55)

local cache = { bands = nil, key = {}, ramp = nil }

function Sky.bands()
  local pal = DayNight.palette()
  local shades = PaletteFX.effectiveColors(pal) or pal
  local n = math.min(#shades, #pal, Sky.MAX_BANDS)
  local key, k = cache.key, 0
  local same = cache.bands ~= nil and #cache.bands == n
  for i = 1, n do
    local c = shades[i]
    for ch = 1, 3 do
      k = k + 1
      if key[k] ~= c[ch] then same = false end
      key[k] = c[ch]
    end
  end
  if same then return cache.bands end

  if cache.ramp and cache.ramp.release then pcall(cache.ramp.release, cache.ramp) end
  cache.ramp, cache.rampFor = nil, nil

  local bands = {}
  for i = 1, n do
    local c = shades[n - i + 1]
    bands[i] = { c[1] / 255, c[2] / 255, c[3] / 255 }
  end
  cache.bands = bands
  return bands
end

function Sky.haze()
  local bands = Sky.bands()
  return bands and bands[#bands] or nil
end

function Sky.dress(sky)
  local bands = Sky.bands()
  local haze = bands and bands[#bands]
  if not (sky and haze) then return sky end
  sky[1], sky[2], sky[3] = haze[1], haze[2], haze[3]
  sky.bands = bands
  return sky
end

function Sky.region(h, horizonY)
  if not (h and h > 0) then return nil end
  local edge = horizonY
  if not (edge and edge > 0) then edge = h * Sky.SPAN end
  edge = math.min(edge, h)
  if edge < 1 then return nil end
  return edge
end

local SHADER_SRC = [[
uniform Image ramp;
uniform float count;
uniform float edge;
uniform float top;
uniform float cell;
uniform float start;
uniform float axisX;
uniform float axisY;
uniform vec3 rayBase;
uniform vec3 rayDu;
uniform vec3 rayDv;
uniform float raySpan;
uniform vec2 invSize;
uniform float useRay;
uniform float cellAng;
uniform float alpha;
uniform float glowAmt;
uniform vec2 glowPos;
uniform float glowInvR;
uniform vec3 glowDir;
uniform float glowInvA;
uniform vec3 glowColor;

vec3 bandAt(float i) {
  return Texel(ramp, vec2((clamp(i, 0.0, count - 1.0) + 0.5) / count, 0.5)).rgb;
}

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  float tn;
  float parity;
  float glowD = 2.0;
  if (useRay > 0.5) {
    vec3 dir = rayBase + rayDu * (sc.x * invSize.x)
                       + rayDv * (sc.y * invSize.y);
    float elev = atan(dir.y, length(dir.xz));
    float ei = floor(elev / cellAng);
    if (ei < 0.0) { discard; }
    float ai = floor(atan(dir.x, dir.z) / cellAng);
    float elc = (ei + 0.5) * cellAng;
    tn = 1.0 - clamp(elc / max(raySpan, 0.001), 0.0, 1.0);
    parity = mod(ai + ei, 2.0);
    if (glowAmt > 0.0) {
      float azc = (ai + 0.5) * cellAng;
      vec3 cd = vec3(cos(elc) * sin(azc), sin(elc), cos(elc) * cos(azc));
      glowD = acos(clamp(dot(cd, glowDir), -1.0, 1.0)) * glowInvA;
    }
  } else {
    vec2 cc0 = floor(sc / cell) * cell;
    float row = cc0.x * axisX + cc0.y * axisY;
    if (row > edge) { discard; }
    tn = clamp((row - top) / max(edge - top, 1.0), 0.0, 1.0);
    parity = mod(floor(sc.x / cell) + floor(sc.y / cell), 2.0);
    if (glowAmt > 0.0) {
      vec2 cc = (floor(sc / cell) + 0.5) * cell;
      glowD = length(cc - glowPos) * glowInvR;
    }
  }
  float pos = tn * count;
  float base = min(floor(pos), count - 1.0);
  vec3 c = bandAt(base);
  if (base < count - 1.0 && (pos - base) > start) {
    if (parity < 0.5) { c = bandAt(base + 1.0); }
  }
  if (glowAmt > 0.0) {
    float g = glowAmt * pow(clamp(1.0 - glowD, 0.0, 1.0), 2.0);
    float lvl = floor(g * 4.0);
    if (g * 4.0 - lvl > 0.5 && parity < 0.5) { lvl += 1.0; }
    c = mix(c, glowColor, min(lvl / 3.0, 1.0) * 0.65);
  }
  return vec4(c, alpha);
}
]]

local function rampFor(bands)
  if cache.ramp and cache.rampFor == bands then return cache.ramp end
  if not (love.image and love.image.newImageData
          and love.graphics and love.graphics.newImage) then return nil end
  local n = #bands
  if n < 1 then return nil end
  local ok, data = pcall(love.image.newImageData, n, 1)
  if not (ok and data) then return nil end
  for i = 1, n do
    local c = bands[i]
    pcall(data.setPixel, data, i - 1, 0, c[1], c[2], c[3], 1)
  end
  local built, img = pcall(love.graphics.newImage, data)
  if not (built and img) then return nil end
  pcall(img.setFilter, img, "nearest", "nearest")
  pcall(img.setWrap, img, "clamp", "clamp")
  cache.ramp, cache.rampFor = img, bands
  return img
end

Sky._rampFor = rampFor

function Sky.ramp()
  local bands = Sky.bands()
  if not (bands and bands[1]) then return nil end
  local img = rampFor(bands)
  if not img then return nil end
  return img, #bands, bands
end

Sky.GLOW_REACH = 0.55

local shader = nil

local function getShader()
  if shader == nil then
    shader = false
    if love.graphics and love.graphics.newShader then
      local ok, sh = pcall(love.graphics.newShader, SHADER_SRC)
      if ok and sh then
        shader = sh
      elseif V and V.mod and V.mod.log then
        V.mod.log:warn("sky shader did not compile: %s -- the bands draw flat, "
                       .. "with no dither between them", tostring(sh))
      end
    end
  end
  return shader or nil
end

Sky._getShader = getShader

local function paintFlat(w, h, bands, edge, alpha, cell, top)
  local g = love.graphics
  local n = #bands
  local span = edge - (top or 0)
  local prev = 0
  for i = 1, n do
    local cut = (i == n) and math.min(h, math.ceil(edge))
                or math.floor(((top or 0) + i / n * span) / cell + 0.5) * cell
    cut = math.max(prev, math.min(cut, math.min(h, math.ceil(edge))))
    if cut > prev then
      local c = bands[i]
      g.setColor(c[1], c[2], c[3], alpha)
      g.rectangle("fill", 0, prev, w, cut - prev)
    end
    prev = cut
  end
end

Sky.DISC_FRAC = 0.030
Sky.DISC_MIN = 3

Sky.MOON_CRATERS = { { -0.4, -0.2 }, { 0.2, 0.45 }, { 0.5, -0.4 },
                     { -0.15, 0.7 }, { 0.05, 0.05 } }

Sky.CRATER_FRAC = 0.2

local MOON_CRATERS = Sky.MOON_CRATERS

function Sky.discShades(moon)
  local src = moon and DayNight.MOON_COLORS or DayNight.SUN_COLORS
  return PaletteFX.effectiveColors(src) or src
end

local function looming(body)
  return (body.glowAmt or 0) > 0.25 and not body.moon
end

function Sky.discRadius(h, cell, body)
  cell = math.max(1, cell or 1)
  local r = math.max(Sky.DISC_MIN,
                     math.floor(h * Sky.DISC_FRAC / cell + 0.5))
  if body and looming(body) then r = r + math.max(1, math.floor(r * 0.4)) end
  return r * cell, r
end

local function discCells(r, moon, shades, twilight, plot)
  local core = shades[1]
  local main = shades[twilight and 3 or 2]
  local craterR = math.max(1, math.floor(r / 5))
  for dy = -r, r do
    for dx = -r, r do
      local d = math.sqrt(dx * dx + dy * dy)
      if d <= r + 0.1 then
        local c = d <= r * 0.5 and core or main
        local keep = d <= r - 0.9 or (dx + dy) % 2 == 0
        if moon then
          for _, cr in ipairs(MOON_CRATERS) do
            local cdx = dx - math.floor(cr[1] * r + 0.5)
            local cdy = dy - math.floor(cr[2] * r + 0.5)
            if cdx * cdx + cdy * cdy <= craterR * craterR then
              c = shades[3]
            end
          end
        end
        if keep then plot(dx, dy, c) end
      end
    end
  end
end

local cellBake = { img = nil, r = nil, moon = nil, twilight = nil, key = {} }

local function cellImage(r, moon, shades, twilight)
  local key = cellBake.key
  local same = cellBake.img ~= nil and cellBake.r == r and cellBake.moon == moon
               and cellBake.twilight == twilight
  for i = 1, 3 do
    local c = shades[i]
    for ch = 1, 3 do
      local k = (i - 1) * 3 + ch
      local v = c and c[ch]
      if key[k] ~= v then same = false end
      key[k] = v
    end
  end
  if same then return cellBake.img end
  if cellBake.img and cellBake.img.release then pcall(cellBake.img.release, cellBake.img) end
  cellBake.img = nil
  if not (love.image and love.image.newImageData and love.graphics.newImage) then return nil end
  local size = 2 * r + 1
  local ok, data = pcall(love.image.newImageData, size, size)
  if not (ok and data) then return nil end
  discCells(r, moon, shades, twilight, function(dx, dy, c)
    data:setPixel(dx + r, dy + r, c[1] / 255, c[2] / 255, c[3] / 255, 1)
  end)
  local built, img = pcall(love.graphics.newImage, data)
  if not (built and img) then return nil end
  pcall(img.setFilter, img, "nearest", "nearest")
  cellBake.img, cellBake.r, cellBake.moon, cellBake.twilight = img, r, moon, twilight
  return img
end

local function paintDisc(body, edge, cell, w, h)
  local g = love.graphics
  if not (body and body.y and g.setScissor) then return end
  local shades = Sky.discShades(body.moon)
  local twilight = looming(body)
  local _, r = Sky.discRadius(h, cell, body)
  local bx = math.floor(body.x / cell) * cell + cell / 2
  local by = math.floor(body.y / cell) * cell + cell / 2
  if by - r * cell > edge then return end
  local sx, sy, sw, sh = g.getScissor()
  g.setScissor(0, 0, math.ceil(w), math.floor(edge))
  local img = g.draw and cellImage(r, body.moon and true or false, shades, twilight)
  if img then
    g.setColor(1, 1, 1, 1)
    g.draw(img, bx - cell / 2 - r * cell, by - cell / 2 - r * cell, 0, cell, cell)
  else
    discCells(r, body.moon, shades, twilight, function(dx, dy, c)
      g.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
      g.rectangle("fill", bx + dx * cell - cell / 2,
                  by + dy * cell - cell / 2, cell, cell)
    end)
  end
  if sx then g.setScissor(sx, sy, sw, sh) else g.setScissor() end
  g.setColor(1, 1, 1, 1)
end

local discBake = { key = nil, img = nil }

Sky.DISC_BAKE_R = 9
Sky.DISC_BAKE_PX = 8

function Sky.discImage(moon, twilight)
  if not (love.graphics and love.graphics.newCanvas) then return nil end
  local shades = Sky.discShades(moon)
  local key = (moon and "m" or "s") .. (twilight and "t" or "-")
  for i = 1, math.min(3, #shades) do
    local c = shades[i]
    key = key .. ":" .. c[1] .. "," .. c[2] .. "," .. c[3]
  end
  if discBake.key == key and discBake.img then return discBake.img end
  if discBake.failed == key then return nil end
  local r, px = Sky.DISC_BAKE_R, Sky.DISC_BAKE_PX
  local size = (2 * r + 1) * px
  local ok, canvas = pcall(love.graphics.newCanvas, size, size)
  if not (ok and canvas) then
    discBake.failed = key
    return nil
  end
  pcall(canvas.setFilter, canvas, "nearest", "nearest")
  local g = love.graphics
  local prev = g.getCanvas and g.getCanvas()
  local done = V.require("StackGuard").call(function()
    g.push("all")
    g.origin()
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.setBlendMode("alpha")
    discCells(r, moon, shades, twilight, function(dx, dy, c)
      g.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
      g.rectangle("fill", (dx + r) * px, (dy + r) * px, px, px)
    end)
    g.pop()
  end)
  if not done then
    if g.getCanvas and g.getCanvas() ~= prev then
      if prev then g.setCanvas(prev) else g.setCanvas() end
    end
    discBake.failed = key
    if canvas.release then pcall(canvas.release, canvas) end
    return nil
  end
  discBake.key, discBake.img, discBake.failed = key, canvas, nil
  return canvas
end

function Sky.discLooming(glowAmt, moon)
  return (glowAmt or 0) > 0.25 and not moon
end

function Sky.paint(w, h, sky, horizonY, cell, body, top, axis, ray)
  local bands = sky and sky.bands
  if not (bands and bands[1]) then return false end
  if not (w and h and w > 0 and h > 0) then return false end
  local g = love.graphics
  if not (g and g.rectangle) then return false end
  local edge
  if ray then
    edge = h
  elseif axis then
    edge = horizonY
  else
    edge = Sky.region(h, horizonY)
  end
  if not edge then return false end
  local alpha = sky[4] or 1
  cell = math.max(1, math.floor((cell or 1) + 0.5))

  local prevShader = g.getShader and g.getShader() or nil
  local cmp, write
  if g.getDepthMode then cmp, write = g.getDepthMode() end
  if g.setDepthMode then g.setDepthMode("always", false) end
  local blend, blendAlpha
  if g.getBlendMode then blend, blendAlpha = g.getBlendMode() end
  if g.setBlendMode then g.setBlendMode("alpha") end

  local glowAmt = body and not body.moon and (body.glowAmt or 0) or 0
  if ray and glowAmt > 0 and not (body and body.dx) then glowAmt = 0 end
  local function rayDirAt(u, v)
    local b, du, dv = ray.base, ray.du, ray.dv
    local x = b[1] + du[1] * u + dv[1] * v
    local y = b[2] + du[2] * u + dv[2] * v
    local z = b[3] + du[3] * u + dv[3] * v
    local l = math.sqrt(x * x + y * y + z * z)
    if l < 1e-9 then return 0, 0, -1 end
    return x / l, y / l, z / l
  end
  local function rayAngle(u0, v0, u1, v1)
    local ax, ay, az = rayDirAt(u0, v0)
    local bx, by, bz = rayDirAt(u1, v1)
    local d = ax * bx + ay * by + az * bz
    return math.acos(math.max(-1, math.min(1, d)))
  end
  local sh = getShader()
  local ramp = sh and rampFor(bands)
  if not ramp then sh = nil end
  if sh then
    local sent = pcall(function()
      sh:send("ramp", ramp)
      sh:send("count", #bands)
      sh:send("edge", edge)
      sh:send("top", math.min(top or 0, edge - 1))
      sh:send("axisX", axis and axis[1] or 0)
      sh:send("axisY", axis and axis[2] or 1)
      sh:send("useRay", ray and 1 or 0)
      if ray then
        sh:send("rayBase", ray.base)
        sh:send("rayDu", ray.du)
        sh:send("rayDv", ray.dv)
        sh:send("raySpan", Sky.ELEV_SPAN)
        sh:send("invSize", { 1 / w, 1 / h })
        sh:send("cellAng",
                math.max(1e-4, rayAngle(0.5, 0, 0.5, 1) * cell / h))
      end
      sh:send("cell", cell)
      sh:send("start", Sky.DITHER and Sky.DITHER_START or 2)
      sh:send("alpha", alpha)
      sh:send("glowAmt", glowAmt)
      if glowAmt > 0 then
        local gc = body.glowColor or { 248, 224, 168 }
        if ray then
          local dx, dy, dz = body.dx, body.dy, body.dz
          local l = math.sqrt(dx * dx + dy * dy + dz * dz)
          sh:send("glowDir", { dx / l, dy / l, dz / l })
          sh:send("glowInvA", 1 / math.max(
            1e-3, rayAngle(0, 0.5, 1, 0.5) * Sky.GLOW_REACH))
        else
          sh:send("glowPos", { body.x, body.y })
          sh:send("glowInvR", 1 / math.max(1, w * Sky.GLOW_REACH))
        end
        sh:send("glowColor", { gc[1] / 255, gc[2] / 255, gc[3] / 255 })
      end
    end)
    if sent then
      g.setShader(sh)
      g.setColor(1, 1, 1, 1)
      local rectH = (axis or ray) and h or math.min(h, math.ceil(edge))
      g.rectangle("fill", 0, 0, w, rectH)
      g.setShader()
    else
      sh = nil
    end
  end
  if not sh then
    paintFlat(w, h, bands, (axis or ray) and math.min(h, edge) or edge,
              alpha, cell, math.min(top or 0, edge - 1))
  end
  if not (axis or ray) then
    paintDisc(body, math.min(h, edge), cell, w, h)
  end
  g.setColor(1, 1, 1, 1)

  if g.setBlendMode and blend then g.setBlendMode(blend, blendAlpha) end
  if g.setDepthMode then g.setDepthMode(cmp or "always", write or false) end
  if prevShader and g.setShader then g.setShader(prevShader) end
  return true
end

function Sky.invalidate()
  shader = nil
  if cache.ramp and cache.ramp.release then pcall(cache.ramp.release, cache.ramp) end
  cache.ramp, cache.rampFor = nil, nil
  if discBake.img and discBake.img.release then
    pcall(discBake.img.release, discBake.img)
  end
  discBake.key, discBake.img, discBake.failed = nil, nil, nil
  if cellBake.img and cellBake.img.release then
    pcall(cellBake.img.release, cellBake.img)
  end
  cellBake.img, cellBake.r = nil, nil
end

return Sky
