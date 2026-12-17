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

local rects, draws, images, color = {}, {}, 0, { 1, 1, 1, 1 }
local scissor = nil
local g = {}
function g.rectangle(mode, x, y, w, h)
  rects[#rects + 1] = { x = x, y = y, w = w, h = h, c = { color[1], color[2], color[3], color[4] } }
end
function g.setColor(r, gg, b, a) color = { r, gg, b, a or 1 } end
function g.draw(img, x, y, r, sx, sy) draws[#draws + 1] = { img = img, x = x, y = y, r = r, sx = sx, sy = sy } end
function g.getScissor() return scissor end
function g.setScissor(...) scissor = select("#", ...) > 0 and { ... } or nil end
function g.getShader() return nil end
function g.setShader() end
function g.getDepthMode() return "always", false end
function g.setDepthMode() end
function g.getBlendMode() return "alpha", "alphamultiply" end
function g.setBlendMode() end
function g.newImage(data)
  images = images + 1
  return { data = data, setFilter = function() end, release = function() end }
end

local function newImageData(w, h)
  local px = {}
  local d = { w = w, h = h, px = px }
  function d.setPixel(_, x, y, r, gg, b, a) px[y * w + x] = { r, gg, b, a } end
  function d.getPixel(_, x, y)
    local p = px[y * w + x]
    if not p then return 0, 0, 0, 0 end
    return p[1], p[2], p[3], p[4]
  end
  return d
end

love = { graphics = g, image = { newImageData = newImageData } }

local SUN = { { 248, 248, 200 }, { 240, 200, 120 }, { 200, 120, 80 } }
local MOON = { { 230, 230, 240 }, { 200, 200, 220 }, { 120, 120, 150 } }
local DayNight = { SUN_COLORS = SUN, MOON_COLORS = MOON, palette = function() return SUN end }
local PaletteFX = { effectiveColors = function(c) return c end }
package.loaded["src.render.PaletteFX"] = PaletteFX
local V = { require = function(name)
  if name == "DayNight" then return DayNight end
  if name == "StackGuard" then return assert(loadfile(ROOT .. "/lib/StackGuard.lua"))() end
  error("unexpected require " .. name)
end }
local Sky = assert(loadfile(ROOT .. "/lib/Sky.lua"))(V)

local bands = { { 0.2, 0.3, 0.8 }, { 0.4, 0.5, 0.9 } }
local sky = { 0.4, 0.5, 0.9, 1, bands = bands }

local function paint(cell, body)
  rects, draws = {}, {}
  Sky.paint(640, 480, sky, 300, cell, body)
end

local function expected(r, moon, twilight)
  local cells = {}
  local shades = moon and MOON or SUN
  local core, main = shades[1], shades[twilight and 3 or 2]
  local craterR = math.max(1, math.floor(r / 5))
  for dy = -r, r do
    for dx = -r, r do
      local d = math.sqrt(dx * dx + dy * dy)
      if d <= r + 0.1 then
        local c = d <= r * 0.5 and core or main
        local keep = d <= r - 0.9 or (dx + dy) % 2 == 0
        if moon then
          for _, cr in ipairs(Sky.MOON_CRATERS) do
            local cdx = dx - math.floor(cr[1] * r + 0.5)
            local cdy = dy - math.floor(cr[2] * r + 0.5)
            if cdx * cdx + cdy * cdy <= craterR * craterR then c = shades[3] end
          end
        end
        if keep then cells[(dy + r) * (2 * r + 1) + (dx + r)] = c end
      end
    end
  end
  return cells
end

local function imageMatches(img, r, moon, twilight)
  local want = expected(r, moon, twilight)
  local size = 2 * r + 1
  if not (img and img.data and img.data.w == size and img.data.h == size) then return false end
  for y = 0, size - 1 do
    for x = 0, size - 1 do
      local cr, cg, cb, ca = img.data:getPixel(x, y)
      local c = want[y * size + x]
      if c then
        if ca ~= 1 or cr ~= c[1] / 255 or cg ~= c[2] / 255 or cb ~= c[3] / 255 then return false end
      elseif ca ~= 0 then
        return false
      end
    end
  end
  return true
end

for _, case in ipairs({ { 3, false, 0 }, { 2, true, 0 }, { 4, false, 0.5 }, { 1, true, 0.5 } }) do
  local cell, moon, glow = case[1], case[2], case[3]
  local body = { x = 203, y = 117, moon = moon, glowAmt = glow }
  paint(cell, body)
  local _, r = Sky.discRadius(480, cell, body)
  local label = ("cell %d moon %s glow %.1f"):format(cell, tostring(moon), glow)
  check(#rects < 20, label .. ": the disc is not drawn as one rectangle per cell (" .. #rects .. ")")
  local d = draws[1]
  check(#draws == 1 and d.sx == cell and d.sy == cell, label .. ": one image draw scaled by the cell size")
  local bx = math.floor(203 / cell) * cell + cell / 2
  local by = math.floor(117 / cell) * cell + cell / 2
  check(d and d.x == bx - cell / 2 - r * cell and d.y == by - cell / 2 - r * cell,
        label .. ": the image sits where the first cell rectangle sat")
  check(d and imageMatches(d.img, r, moon, glow > 0.25 and not moon),
        label .. ": every baked texel matches the disc cell colour")
end

local before = images
paint(3, { x = 203, y = 117, moon = false, glowAmt = 0 })
paint(3, { x = 300, y = 50, moon = false, glowAmt = 0 })
check(images == before + 1, "a repeated disc reuses its baked image")

paint(3, { x = 203, y = 900, moon = false, glowAmt = 0 })
check(#draws == 0, "a disc below the sky edge is not drawn")

do
  local stack, bound, made = {}, nil, 0
  local SCENE = { scene = true }
  g.push = function(kind) stack[#stack + 1] = { all = kind == "all", canvas = bound } end
  g.pop = function()
    local top = assert(table.remove(stack), "pop with an empty stack")
    if top.all then bound = top.canvas end
  end
  g.getStackDepth = function() return #stack end
  g.getCanvas = function() return bound end
  g.setCanvas = function(c) bound = c end
  g.origin = function() end
  g.clear = function() end
  g.newCanvas = function()
    made = made + 1
    return { setFilter = function() end, release = function() end }
  end
  local rectangle = g.rectangle
  g.rectangle = function() error("bake failed") end
  bound = SCENE
  for _ = 1, 3 do
    local img = Sky.discImage(true, false)
    check(img == nil, "a failed disc bake returns no image")
    check(#stack == 0, "a failed disc bake leaves the stack empty")
    check(bound == SCENE, "a failed disc bake leaves the scene canvas bound")
  end
  check(made == 1, "a failed disc bake is not retried every frame")
  g.rectangle = rectangle
  Sky.invalidate()
  check(Sky.discImage(true, false) ~= nil and made == 2, "invalidate lets the disc bake again")
  check(#stack == 0 and bound == SCENE, "a clean disc bake leaves the stack and canvas as it found them")
end

print(("sky disc: %s"):format(failed == 0 and "PASS" or ("FAIL " .. failed)))
os.exit(failed == 0 and 0 or 1)
