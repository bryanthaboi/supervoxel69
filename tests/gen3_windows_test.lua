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

local Windows = assert(loadfile(ROOT .. "/gen3/Windows.lua"))({})

local W, H = 32, 24
local px = {}
local function set(x, y, c) px[y * W + x] = c end
local WALL = { 230, 220, 200, 255 }
local FRAME = { 90, 70, 60, 255 }
local GLASS1 = { 140, 200, 240, 255 }
local GLASS2 = { 160, 215, 250, 255 }
for y = 0, H - 1 do for x = 0, W - 1 do set(x, y, WALL) end end

local function window(x0, y0, w, h)
  for y = y0 - 1, y0 + h do for x = x0 - 1, x0 + w do set(x, y, FRAME) end end
  for y = y0, y0 + h - 1 do
    for x = x0, x0 + w - 1 do set(x, y, y < y0 + h / 2 and GLASS2 or GLASS1) end
  end
end

window(6, 4, 5, 6)
window(1, 14, 4, 4)
for y = 14, 21 do for x = 14, 30 do set(x, y, GLASS1) end end

local function get(x, y)
  local c = px[y * W + x]
  return c[1], c[2], c[3], c[4]
end

check(Windows.isGlass(140, 200, 240, 255), "pale blue is a glass colour")
check(not Windows.isGlass(60, 90, 140, 255), "a dark blue wall is not glass")
check(not Windows.isGlass(140, 210, 160, 255), "sea green is not glass")

local panes = Windows.panes(get, 0, 0, W, H)
local function has(x, y)
  for _, p in ipairs(panes) do
    if x >= p[1] and x < p[3] and y >= p[2] and y < p[4] then return true end
  end
  return false
end
check(#panes == 1 and has(8, 6), "a framed two-tone pane is a window")
check(not has(2, 15), "a pane on the drawing's side edge is a pillar strip")
check(not has(20, 18), "a big unframed pale panel is a wall")

local wall = {}
panes = Windows.panes(get, 0, 0, W, H, wall)
check(#panes == 0, "a pane no upright face reads is a roof tile")
for y = 4, 9 do for x = 6, 10 do wall[y * 65536 + x] = true end end
panes = Windows.panes(get, 0, 0, W, H, wall)
check(#panes == 1, "a pane on an upright face is kept")
check(Windows.level(140, 200, 240) == 128 + 96, "glow level follows the pane's own shading")

if failed > 0 then
  print(("[FAIL] %d gen3 window checks failed"):format(failed))
  os.exit(1)
end
print("[ok] gen3 window checks passed")
