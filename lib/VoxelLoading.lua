local V = ...
local Voxel = V.require("VoxelState")
local Loading = {}

Loading.TEXT = "BUILDING VOXELS"
Loading.CHECK_TEXT = "LOADING VOXELS"
Loading.HOLD_FRAMES = 6
Loading.STALE_AFTER = 0.25
Loading.EASE_CAP = 0.9
Loading.DEFAULT_BUILD = 1.5
Loading.LOGO_PATH = "assets/logo.png"
Loading.LOGO_W, Loading.LOGO_H = 240, 180
Loading.BOX_TW, Loading.BOX_TH = 20, 6

local LOGO_SHADER = [[
extern vec3 c0;
extern vec3 c1;
extern vec3 c2;
extern vec3 c3;

vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 screen) {
  vec4 px = Texel(tex, uv);
  float l = dot(px.rgb, vec3(0.299, 0.587, 0.114));
  vec3 rgb = c0;
  if (l < 0.098) {
    rgb = c3;
  } else if (l < 0.431) {
    rgb = c2;
  } else if (l < 0.902) {
    rgb = c1;
  }
  return vec4(rgb, px.a * tint.a);
}
]]

local PERCENT_ROWS = {
  "........",
  "##....#.",
  "##...#..",
  "....#...",
  "...#....",
  "..#..##.",
  ".#...##.",
  "........",
}

local GRAYS = {
  { 255, 255, 255 }, { 170, 170, 170 }, { 85, 85, 85 }, { 0, 0, 0 },
}

local UNIFORMS = { "c0", "c1", "c2", "c3" }
local scratch = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }
local sent = { valid = false }

local DIGITS = {}
for i = 0, 100 do DIGITS[i] = tostring(i) end

local canvas, canvasW, canvasH = nil, 0, 0
local logo, logoFailed = nil, false
local shader, shaderFailed = nil, false
local glyph, glyphFailed = nil, false

local tick, lastDraw, lastDrawAt = 0, -10, -math.huge
local shown, final, hold = 0, false, 0
local sessionAt, sessionMap, expected = 0, nil, Loading.DEFAULT_BUILD

local clock = (love and love.timer and love.timer.getTime) or os.clock

local function releaseObject(obj)
  if obj and obj.release then pcall(obj.release, obj) end
end

local function ui()
  local source = V.source
  return source and source.loadingUi or nil
end

local function loadLogo()
  if logo or logoFailed then return logo end
  local assets = V.mod and V.mod.assets
  local ok, image = false, nil
  if assets and assets.image then ok, image = pcall(assets.image, assets, Loading.LOGO_PATH) end
  if ok and image then
    image:setFilter("nearest", "nearest")
    logo = image
  else
    logoFailed = true
  end
  return logo
end

local function loadShader()
  if shader or shaderFailed then return shader end
  local ok, sh = pcall(love.graphics.newShader, LOGO_SHADER)
  if ok and sh then
    shader = sh
    sent.valid = false
  else
    shaderFailed = true
  end
  return shader
end

local function loadGlyph()
  if glyph or glyphFailed then return glyph end
  local ok, image = pcall(function()
    local data = love.image.newImageData(8, 8)
    for y = 0, 7 do
      local row = PERCENT_ROWS[y + 1]
      for x = 0, 7 do
        if row:sub(x + 1, x + 1) == "#" then
          data:setPixel(x, y, 0, 0, 0, 1)
        else
          data:setPixel(x, y, 1, 1, 1, 0)
        end
      end
    end
    local img = love.graphics.newImage(data)
    img:setFilter("nearest", "nearest")
    releaseObject(data)
    return img
  end)
  if ok and image then glyph = image else glyphFailed = true end
  return glyph
end

local function sendPalette(sh, colors)
  local valid = sent.valid
  sent.valid = false
  for i = 1, 4 do
    local c = colors[i] or GRAYS[i]
    local r, g, b = c[1] / 255, c[2] / 255, c[3] / 255
    local k = i * 3
    if not (valid and sent[k - 2] == r and sent[k - 1] == g and sent[k] == b) then
      local v = scratch[i]
      v[1], v[2], v[3] = r, g, b
      sh:send(UNIFORMS[i], v)
      sent[k - 2], sent[k - 1], sent[k] = r, g, b
    end
  end
  sent.valid = true
end

local function mesher()
  local ok, ChunkMesher = pcall(V.require, "ChunkMesher")
  return ok and ChunkMesher or nil
end

local function refreshUi(ctx)
  local face = ui()
  if face and face.refresh then pcall(face.refresh, ctx) end
end

local function beginSession(ctx)
  shown, final, hold = 0, false, 0
  sessionAt = clock()
  sessionMap = Voxel.loadingMap
  expected = Loading.DEFAULT_BUILD
  local cm = mesher()
  if cm and cm.stats then
    local ok, st = pcall(cm.stats)
    local ms = ok and st and tonumber(st.lastMs)
    if ms and ms > 0 then expected = math.max(0.25, ms / 1000) end
  end
  refreshUi(ctx)
end

local function target()
  local mapId = Voxel.loadingMap
  local cm = mesher()
  if cm and mapId then
    if type(cm.progress) == "function" then
      local ok, p = pcall(cm.progress, mapId)
      if ok and tonumber(p) then return math.min(1, math.max(0, p)) end
    end
    if cm.jobStatus and cm.jobStatus(mapId) == "complete" then return 1 end
  end
  local t = clock() - sessionAt
  return Loading.EASE_CAP * (1 - math.exp(-t / expected))
end

local function advance()
  local value = final and 100 or math.floor(target() * 100)
  if not final and value > 99 then value = 99 end
  if value > shown then shown = value end
  return shown
end

local function ensure(w, h)
  if canvas and canvasW == w and canvasH == h then return true end
  local ok, c = pcall(love.graphics.newCanvas, w, h, { dpiscale = 1 })
  if not (ok and c) then return false end
  c:setFilter("nearest", "nearest")
  releaseObject(canvas)
  canvas, canvasW, canvasH = c, w, h
  return true
end

local function layout(w, h, face)
  face = face or {}
  local uw, uh = face.unitW or 160, face.unitH or 144
  local u = math.max(1, math.floor(math.min(w / uw, h / uh)))
  local boxW, boxH = (face.boxTW or Loading.BOX_TW) * 8 * u, (face.boxTH or Loading.BOX_TH) * 8 * u
  local boxX = math.floor((w - boxW) * 0.5)
  local boxY = math.floor((h - uh * u) * 0.5) + (face.boxTop or 96) * u
  if boxY + boxH > h then boxY = h - boxH end
  if boxY < 0 then boxY = 0 end
  local gap = 4 * u
  local availW, availH = w - 2 * gap, boxY - 2 * gap
  local k = math.floor(math.min(availW / Loading.LOGO_W, availH / Loading.LOGO_H))
  if k < 1 then
    k = math.max(0, math.min(availW / Loading.LOGO_W, availH / Loading.LOGO_H))
  end
  local logoW, logoH = Loading.LOGO_W * k, Loading.LOGO_H * k
  local logoX = math.floor((w - logoW) * 0.5)
  local logoY = math.floor(gap + (availH - logoH) * 0.5)
  return u, boxX, boxY, k, logoX, logoY
end

local function drawLogo(g, palette, k, x, y)
  local img = loadLogo()
  if not (img and k > 0) then return end
  local sh = loadShader()
  if sh then
    sendPalette(sh, palette)
    g.setShader(sh)
  end
  g.setColor(1, 1, 1, 1)
  g.draw(img, x, y, 0, k, k)
  g.setShader()
end

local function drawBox(g, face, u, x, y, percent, build)
  g.push()
  g.translate(x, y)
  g.scale(u, u)
  g.setColor(1, 1, 1, 1)
  face.box(0, 0, face.boxTW or Loading.BOX_TW, face.boxTH or Loading.BOX_TH)
  local tx, ty, lh = face.textX or 8, face.textY or 16, face.lineH or 16
  local label = Loading.TEXT
  if build then
    label = build.error and "CACHE FAILED" or build.paused and "PAUSED"
      or build.building and label or Loading.CHECK_TEXT
    local hint = build.error and "ENTER RETRY" or build.paused and "ENTER RESUME" or "ESC PAUSE"
    if V.require("WorkerPool").constrained() then
      hint = build.error and "TAP TO RETRY" or build.paused and "TAP TO RESUME" or "TAP TO PAUSE"
    end
    face.print(hint, (face.boxTW or Loading.BOX_TW) * 8 - tx - face.width(hint), ty + lh)
  end
  face.print(label, tx, ty)
  local digits = DIGITS[percent]
  face.print(digits, tx, ty + lh)
  local img = loadGlyph()
  if img then face.glyph(img, tx + face.width(digits), ty + lh) end
  g.pop()
  g.setShader()
  g.setColor(1, 1, 1, 1)
end

local function drawPlain(g, w, h, percent)
  g.setColor(0, 0, 0, 1)
  local font = g.getFont()
  local text = DIGITS[percent]
  g.print(Loading.TEXT, math.floor((w - font:getWidth(Loading.TEXT)) * 0.5), h - 48)
  g.print(text, math.floor((w - font:getWidth(text)) * 0.5), h - 32)
  g.setColor(1, 1, 1, 1)
end

local function paint(g, w, h, face, palette, percent, build)
  g.setCanvas(canvas)
  g.setShader()
  g.setBlendMode("alpha")
  g.origin()
  local paper = palette[1]
  g.clear(paper[1] / 255, paper[2] / 255, paper[3] / 255, 1)

  local u, boxX, boxY, k, logoX, logoY = layout(w, h, face)
  if build and face then
    local name
    if build.error then
      name = tostring(build.error):gsub("%S*%.lua:%d+: ", ""):gsub("%s+", " "):upper()
    else
      name = (build.current or "Checking files"):gsub("^%u%u_", ""):gsub("_", " "):upper()
    end
    local function measure(text) return math.max(1, tonumber((face.width(text))) or 0) end
    local limit = math.min(w - 8 * u, face.unitW or math.huge)
    local lines, rest = {}, name
    while rest ~= "" and #lines < (build.error and 3 or 1) do
      local line = rest
      if measure(line) > limit then
        local cut = #line
        while cut > 1 and measure(line:sub(1, cut)) > limit do cut = cut - 1 end
        local space = line:sub(1, cut + 1):match("^.*() ")
        if space and space > 1 and #lines < 2 and build.error then cut = space - 1 end
        line = line:sub(1, cut)
      end
      lines[#lines + 1] = line
      rest = rest:sub(#line + 1):gsub("^ +", "")
    end
    local width = 1
    for i, line in ipairs(lines) do
      lines[i] = { line, measure(line) }
      width = math.max(width, lines[i][2])
    end
    local scale = math.min(u, math.max(1, math.floor((w - 8 * u) / width)))
    local space = 16 * scale * #lines
    k = math.max(0, math.min(k, (boxY - space - 8 * u) / Loading.LOGO_H))
    logoX = math.floor((w - k * Loading.LOGO_W) / 2)
    logoY = math.floor((boxY - space - k * Loading.LOGO_H) / 2)
    for i, line in ipairs(lines) do
      g.push()
      g.translate(math.floor((w - line[2] * scale) / 2), boxY - space + (i - 1) * 16 * scale)
      g.scale(scale, scale)
      face.print(line[1], 0, 0)
      g.pop()
    end
  end
  drawLogo(g, palette, k, logoX, logoY)
  if face and face.box then
    drawBox(g, face, u, boxX, boxY, percent, build)
  else
    drawPlain(g, w, h, percent)
  end
end

function Loading.frame()
  tick = tick + 1
end

function Loading.lingers()
  if lastDraw ~= tick - 1 or clock() - lastDrawAt >= Loading.STALE_AFTER then
    final, hold = true, 0
    return false
  end
  if not final then
    final = true
    hold = Loading.HOLD_FRAMES
  end
  if hold <= 0 then return false end
  hold = hold - 1
  return true
end

function Loading.percent()
  return shown
end

function Loading.active()
  return lastDraw >= tick - 1 and clock() - lastDrawAt < Loading.STALE_AFTER
end

function Loading.draw(w, h, ctx, finishing, build)
  if not (love.graphics and love.graphics.newCanvas) then return nil end
  if not ensure(w, h) then return nil end

  if build then
    refreshUi(ctx)
  elseif lastDraw < tick - 1 or (final and not finishing) then
    beginSession(ctx)
  elseif not finishing and Voxel.loadingMap ~= sessionMap then
    sessionMap = Voxel.loadingMap
    refreshUi(ctx)
  end
  local percent
  if build then
    percent = math.min(build.ready and 100 or 99, math.floor(100 * build.done / math.max(1, build.total)))
  else
    lastDraw, lastDrawAt = tick, clock()
    percent = advance()
  end

  local face = ui()
  local palette = GRAYS
  if face and face.palette then
    local ok, colors = pcall(face.palette)
    if ok and colors then palette = colors end
  end

  local g = love.graphics
  local prev = g.getCanvas()
  local prevShader = g.getShader()
  local Guard = V.require("StackGuard")
  local depth = Guard.depth()
  g.push("all")
  local ok, err = pcall(paint, g, w, h, face, palette, percent, build)
  Guard.leave(depth)
  g.setCanvas(prev)
  g.setShader(prevShader)
  if not ok then error(err, 0) end
  return canvas
end

function Loading.invalidate()
  releaseObject(canvas)
  releaseObject(shader)
  releaseObject(glyph)
  canvas, canvasW, canvasH = nil, 0, 0
  logo, logoFailed = nil, false
  shader, shaderFailed = nil, false
  glyph, glyphFailed = nil, false
  sent.valid = false
end

return Loading
