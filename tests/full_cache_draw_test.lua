local root = arg[0]:match("^(.*)/tests/") or "."

local stack, bound = {}, nil
local SCREEN = { screen = true }
love = {
  graphics = {
    push = function(kind)
      if #stack >= 128 then error("Maximum stack depth reached (more pushes than pops?)") end
      stack[#stack + 1] = { all = kind == "all", canvas = bound }
    end,
    pop = function()
      local top = assert(table.remove(stack), "pop with an empty stack")
      if top.all then bound = top.canvas end
    end,
    getStackDepth = function() return #stack end,
    getCanvas = function() return bound end,
    setCanvas = function(c) bound = c end,
    getDimensions = function() return 640, 480 end,
    origin = function() end, setShader = function() end, setScissor = function() end,
    setColor = function() end, clear = function() end,
    draw = function(img)
      if img == nil then error("bad argument #1 to 'draw' (Drawable expected, got nil)") end
    end,
  },
}
require("src.core.GameVersion").set("red")
package.loaded["src.render.Pipelines"] = { level = function() return 1 end }

local reports, notices = {}, 0
local loading = {}
local modules = {
  VoxelLoading = loading,
  Diag = {
    report = function(kind, detail) reports[#reports + 1] = { kind, detail } return true end,
    drawNotice = function() notices = notices + 1 end,
  },
}
local guard = loadfile(root .. "/lib/StackGuard.lua")
modules.StackGuard = guard and guard() or nil
local function get(name) return modules[name] or {} end
local full = assert(loadfile(root .. "/lib/FullCache.lua"))({
  generation = 1, require = get, gen3 = get, mod = {}, read = function() return 1 end,
})

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1 print("FAIL " .. msg) end
end

local game = { overworld = {} }

loading.draw = function() return nil end
bound = SCREEN
for _ = 1, 200 do
  local ok, err = pcall(full.draw, game)
  if not ok then
    check(false, "a missing loading canvas raised: " .. tostring(err))
    break
  end
end
check(#stack == 0, "a missing loading canvas leaves the stack empty, got " .. #stack)
check(bound == SCREEN, "a missing loading canvas leaves the caller's target bound")

stack, bound = {}, SCREEN
local LOADING = { loading = true }
loading.draw = function()
  love.graphics.push("all")
  love.graphics.setCanvas(LOADING)
  love.graphics.push()
  error("face.print failed")
end
reports, notices = {}, 0
local escaped
for _ = 1, 10 do
  local ok, err = pcall(full.draw, game)
  if not ok then escaped = err end
end
check(escaped == nil, "a throwing cover does not escape full.draw: " .. tostring(escaped))
check(#stack == 0, "a throwing cover leaves the stack empty, got " .. #stack)
check(bound == SCREEN, "a throwing cover does not leave the loading canvas bound")
check(#reports >= 1 and reports[1][1] == "cover", "the cover failure is reported to the diagnostics")
check(notices == 10, "the diagnostics notice is drawn while the cover is down")

local Diag = assert(loadfile(root .. "/lib/Diag.lua"))({
  mod = {}, require = function(name) return assert(modules[name], name) end,
})
Diag.report("cover", "probe", false, true)
check(Diag.notice() ~= nil, "a notified report raises the on-screen notice")
local NOTICE_TARGET = { notice = true }
stack, bound = {}, NOTICE_TARGET
love.graphics.rectangle = function() end
love.graphics.getFont = function() return nil end
love.graphics.print = function() error("font missing") end
local raised = 0
for _ = 1, 10 do
  local ok = pcall(Diag.drawNotice)
  if not ok then raised = raised + 1 end
end
check(raised == 10, "a throwing notice still reports its error, got " .. raised)
check(#stack == 0, "a throwing notice leaves the stack empty, got " .. #stack)
check(bound == NOTICE_TARGET, "a throwing notice leaves the caller's target bound")
love.graphics.print = function() end
stack = {}
check(pcall(Diag.drawNotice) and #stack == 0, "a clean notice pops what it pushed")

print(("%d passed, %d failed (full cache draw)"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
