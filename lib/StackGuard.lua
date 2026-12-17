local StackGuard = {}

local unpack = table.unpack or unpack

local function graphics()
  return love and love.graphics or nil
end

function StackGuard.depth()
  local g = graphics()
  return g and g.getStackDepth and g.getStackDepth() or nil
end

function StackGuard.unwind(depth)
  local g = graphics()
  if not (depth and g and g.getStackDepth) then return 0 end
  local n = 0
  while g.getStackDepth() > depth do
    g.pop()
    n = n + 1
  end
  return n
end

function StackGuard.leave(depth)
  if depth then return StackGuard.unwind(depth) end
  love.graphics.pop()
  return 1
end

local function pack(...) return { n = select("#", ...), ... } end

function StackGuard.call(fn, ...)
  local depth = StackGuard.depth()
  local res = pack(pcall(fn, ...))
  if not res[1] then StackGuard.unwind(depth) end
  return unpack(res, 1, res.n)
end

function StackGuard.fenced(fn, ...)
  local g = graphics()
  local depth = StackGuard.depth()
  local canvas = g and g.getCanvas and g.getCanvas()
  g.push("all")
  local res = pack(pcall(fn, ...))
  StackGuard.leave(depth)
  if g.getCanvas and g.getCanvas() ~= canvas then
    if canvas then g.setCanvas(canvas) else g.setCanvas() end
  end
  if not res[1] then error(res[2], 0) end
  return unpack(res, 2, res.n)
end

return StackGuard
