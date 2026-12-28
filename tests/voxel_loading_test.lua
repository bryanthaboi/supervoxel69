local script = debug.getinfo(1, "S").source:gsub("^@", "")
local root = script:match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

do
  local oldLove = love
  love = { timer = { getTime = function() return 12.5 end } }
  local voxel = assert(loadfile(root .. "/lib/VoxelState.lua"))()
  voxel.beginLoading("PALLET_TOWN")
  assert(voxel.loading and voxel.loadingMap == "PALLET_TOWN")
  assert(voxel.loadingSince == 12.5)
  voxel.finishLoading("ROUTE_1")
  assert(voxel.loading, "another map released the cover")
  voxel.setLevel(0)
  assert(not voxel.loading, "voxel OFF kept the cover")
  love = oldLove
end

local now = 10
local released, canvases, shaders, images, sends, logos = 0, 0, 0, 0, 0, 0
local clearColor, lastCanvas, logoDraw
local outerCanvas = { outer = true }
local shaderStack = {}

local function resource(kind)
  return {
    kind = kind,
    setFilter = function() end,
    send = function() sends = sends + 1 end,
    release = function() released = released + 1 end,
  }
end

love = {
  timer = { getTime = function() return now end },
  image = {
    newImageData = function(a)
      local data = resource("data")
      data.source = a
      data.setPixel = function() end
      return data
    end,
  },
  graphics = {
    newCanvas = function()
      canvases = canvases + 1
      return resource("canvas")
    end,
    newShader = function(src)
      assert(src:find("extern vec3 c3"), "logo shader lost its palette uniforms")
      shaders = shaders + 1
      return resource("shader")
    end,
    newImage = function(data)
      images = images + 1
      local img = resource("image")
      return img
    end,
    getFont = function()
      return { getWidth = function(_, text) return #text * 8 end }
    end,
    getCanvas = function() return outerCanvas end,
    setCanvas = function(c) lastCanvas = c end,
    getShader = function() return shaderStack[#shaderStack] end,
    setShader = function(sh) shaderStack[#shaderStack + 1] = sh end,
    setBlendMode = function() end, setColor = function() end,
    origin = function() end,
    clear = function(...) clearColor = { ... } end,
    print = function() end,
    draw = function(img, x, y, _, k)
      if img.logo then logoDraw = { x = x, y = y, k = k } end
    end,
    push = function() end, pop = function() end,
    translate = function() end, scale = function() end,
  },
}

local boxes, prints, glyphs, refreshes, paletteCalls = {}, {}, {}, 0, 0
local palette = {
  { 248, 232, 248 }, { 160, 200, 120 }, { 80, 120, 64 }, { 24, 16, 16 },
}
local ui = {
  refresh = function(ctx)
    assert(ctx and ctx.tag == "ctx")
    refreshes = refreshes + 1
  end,
  palette = function()
    paletteCalls = paletteCalls + 1
    return palette
  end,
  box = function(tx, ty, tw, th) boxes[#boxes + 1] = { tx, ty, tw, th } end,
  print = function(text, x, y) prints[#prints + 1] = { text, x, y } end,
  glyph = function(img, x, y) glyphs[#glyphs + 1] = { img, x, y } end,
  width = function(text) return #text * 8 end,
}

local Voxel = { loadingMap = "PALLET_TOWN", loadingSince = 1 }
local status = "pending"
local Mesher = {
  stats = function() return { lastMs = 2000 } end,
  jobStatus = function() return status end,
}
local V = {
  source = { loadingUi = ui },
  mod = {
    assets = {
      image = function(_, rel)
        assert(rel == "assets/logo.png")
        logos = logos + 1
        local img = resource("logo")
        img.logo = true
        return img
      end,
    },
  },
  require = function(name)
    if name == "VoxelState" then return Voxel end
    if name == "ChunkMesher" then return Mesher end
    if name == "WorkerPool" then return { constrained = function() return false end } end
    if name == "StackGuard" then return assert(loadfile(root .. "/lib/StackGuard.lua"))() end
    error("unexpected require " .. name)
  end,
}
local Loading = assert(loadfile(root .. "/lib/VoxelLoading.lua"))(V)
local ctx = { tag = "ctx" }

local function frame(w, h, finishing)
  Loading.frame()
  prints, glyphs = {}, {}
  return Loading.draw(w or 1920, h or 1080, ctx, finishing)
end

local first = frame()
assert(first, "loading cover did not return its canvas")
assert(lastCanvas == outerCanvas, "loading cover did not restore the caller canvas")
assert(refreshes == 1, "palette was not resolved at cover start")
assert(clearColor[1] == 248 / 255 and clearColor[2] == 232 / 255
       and clearColor[3] == 248 / 255 and clearColor[4] == 1,
       "background is not the lightest palette shade")
assert(logoDraw and logoDraw.k == math.floor(logoDraw.k) and logoDraw.k >= 1,
       "logo is not drawn at an integer scale")
assert(logoDraw.x + 240 * logoDraw.k <= 1920 and logoDraw.y >= 0)
local box = boxes[1]
assert(box and box[1] == 0 and box[2] == 0 and box[3] == 20 and box[4] == 6,
       "engine text box was not drawn")
assert(prints[1][1] == "BUILDING VOXELS")
assert(prints[2][1] == "0", "percentage did not start at 0")
assert(glyphs[1] and glyphs[1][2] == 8 + 8 and glyphs[1][3] == 32,
       "percent glyph is not after the digits")
assert(Loading.percent() == 0)

local sendsAfterFirst = sends
local last = Loading.percent()
for i = 1, 40 do
  now = now + 0.1
  assert(frame() == first, "loading canvas was needlessly rebuilt")
  local p = Loading.percent()
  assert(p >= last, "percentage went backwards")
  assert(p <= 99, "percentage hit 100 before the build finished")
  assert(prints[2][1] == tostring(p))
  last = p
  if i == 20 then palette = { { 255, 255, 255 }, palette[2], palette[3], palette[4] } end
end
assert(last > 50, "percentage did not count up over the measured build time")
assert(canvases == 1 and shaders == 1, "canvas or shader created per frame")
assert(images == 1 and logos == 1, "logo and percent glyph should be built once each")
assert(refreshes == 1, "palette re-resolved without a map change")
assert(sends - sendsAfterFirst == 1, "logo uniforms re-sent without a palette change")

local progress = 0.2
Mesher.progress = function(mapId)
  assert(mapId == "PALLET_TOWN")
  return progress
end
frame()
assert(Loading.percent() == last, "a lower live progress pulled the percentage back")
progress = 0.95
frame()
assert(Loading.percent() == 95, "live mesh progress was not used")

Loading.frame()
assert(Loading.lingers(), "cover dropped without a final frame")
prints = {}
Loading.draw(1920, 1080, ctx, true)
assert(Loading.percent() == 100 and prints[2][1] == "100", "final frame is not 100%")
local holds = 1
while true do
  Loading.frame()
  if not Loading.lingers() then break end
  prints = {}
  Loading.draw(1920, 1080, ctx, true)
  holds = holds + 1
  assert(Loading.percent() == 100)
end
assert(holds == Loading.HOLD_FRAMES, "hold length changed")
Loading.frame()
assert(not Loading.lingers(), "cover lingered past its hold")
Loading.frame()
assert(not Loading.active(), "cover still reported active after it dropped")
frame()
assert(Loading.active())
now = now + 1
assert(not Loading.active(), "a stalled pipeline left the cover active")
Loading.frame()
Loading.frame()

Voxel.loadingMap = "ROUTE_1"
Mesher.progress = nil
status = "pending"
frame()
assert(Loading.percent() == 0 and refreshes == 3, "a new cover did not start a new count")
Voxel.loadingMap = "ROUTE_22"
frame()
assert(refreshes == 4, "map change did not refresh the palette")

frame(150, 130)
assert(logoDraw.k > 0 and logoDraw.k < 1, "tiny game area did not shrink the logo")

frame()
now = now + 2
Loading.frame()
assert(not Loading.lingers(), "a cover last drawn long ago came back at 100% on the next draw")
Loading.frame()
assert(not Loading.lingers(), "a stale cover re-armed its hold")

prints, glyphs, logoDraw = {}, {}, nil
local build = { current = "FR_ROUTE_1", done = 17, total = 50, building = true }
assert(Loading.draw(1920, 1080, ctx, false, build))
assert(logoDraw and prints[1][1] == "ROUTE 1" and prints[2][1] == "ESC PAUSE")
assert(prints[3][1] == "BUILDING VOXELS" and prints[4][1] == "34" and #glyphs == 1)
assert(not Loading.active() and not Loading.lingers())
prints, build.building = {}, false
assert(Loading.draw(1920, 1080, ctx, false, build))
assert(prints[3][1] == "LOADING VOXELS", "a finished cache still says it is building: " .. prints[3][1])
prints = {}
build.paused = true
assert(Loading.draw(1920, 1080, ctx, false, build))
assert(prints[2][1] == "ENTER RESUME" and prints[3][1] == "PAUSED")
prints = {}
local failed = { error = "mods/supervoxel69/lib/FullCache.lua:462: geometry workers unavailable: .../x/drv.lua:53: boom",
  current = "FOUR_ISLAND", done = 0, total = 50 }
assert(Loading.draw(1920, 1080, ctx, false, failed))
assert(prints[1][1] == "GEOMETRY WORKERS UNAVAILABLE: BOOM", "the cover heading is not the failure reason: " .. prints[1][1])
assert(prints[3][1] == "CACHE FAILED")
prints = {}
failed.error = ("x"):rep(400)
assert(Loading.draw(320, 288, ctx, false, failed))
assert(#prints[1][1] * 8 <= 320 - 16, "a long failure reason ran off the screen")
prints = {}
ui.unitW = 240
failed.error = "mods/supervoxel69/lib/FullCache.lua:465: geometry workers unavailable: .../drv.lua:53: simulated: cannot create thread"
assert(Loading.draw(390, 844, ctx, false, failed))
ui.unitW = nil
local heading = {}
for i = 1, 3 do
  local line = prints[i][1]
  if line == "CACHE FAILED" or line == "ENTER RETRY" then break end
  assert(#line * 8 <= 240, "a heading line is wider than the face can print: " .. line)
  heading[#heading + 1] = line
end
assert(table.concat(heading, " ") == "GEOMETRY WORKERS UNAVAILABLE: SIMULATED: CANNOT CREATE THREAD",
  "the failure reason was cut on a phone: " .. table.concat(heading, " | "))
V.source = nil
frame()
assert(Loading.percent() >= 0)

do
  local g = love.graphics
  local stack, bound = {}, outerCanvas
  g.push = function(kind) stack[#stack + 1] = { all = kind == "all", canvas = bound } end
  g.pop = function()
    local top = assert(table.remove(stack), "pop with an empty stack")
    if top.all then bound = top.canvas end
  end
  g.getStackDepth = function() return #stack end
  g.getCanvas = function() return bound end
  g.setCanvas = function(c) bound = c end
  V.source = { loadingUi = ui }
  local saved = { box = ui.box, print = ui.print, width = ui.width }
  local function broken(name)
    return function() error(name .. " failed") end
  end
  for _, name in ipairs({ "box", "print", "width" }) do
    ui.box, ui.print, ui.width = saved.box, saved.print, saved.width
    ui[name] = broken(name)
    local ok = pcall(Loading.draw, 1920, 1080, ctx, false, { current = "FR_ROUTE_1", done = 1, total = 2 })
    assert(not ok, name .. ": the cover error still reaches the caller")
    assert(#stack == 0, name .. ": the cover left " .. #stack .. " stack levels pushed")
    assert(bound == outerCanvas, name .. ": the cover left the loading canvas bound")
  end
  ui.box, ui.print, ui.width = saved.box, saved.print, saved.width
  assert(Loading.draw(1920, 1080, ctx, false, { current = "FR_ROUTE_1", done = 1, total = 2 }))
  assert(#stack == 0 and bound == outerCanvas, "a clean cover leaves the stack and canvas as it found them")
  V.source = nil
end

do
  V.source = { loadingUi = ui }
  local width = ui.width
  ui.width = function(text) return #text * 8, nil end
  local ok, out = pcall(Loading.draw, 1920, 1080, ctx, false, { current = "PALLET_TOWN", done = 1, total = 2 })
  ui.width = width
  V.source = nil
  assert(ok and out, "a width hook that returns a trailing nil broke the build screen: " .. tostring(out))
end

Loading.invalidate()
assert(released >= 3, "loading resources were not all released")

print("voxel loading tests: ok")
