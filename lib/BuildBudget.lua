
local B = { n = 0 }

local clock = (love and love.timer and love.timer.getTime) or os.clock

local deadline = math.huge
local buildCo = nil

function B.begin(co, seconds)
  buildCo = co
  deadline = clock() + seconds
end

function B.finish()
  buildCo = nil
  deadline = math.huge
end

function B.expired()
  return clock() > deadline
end

local tickCounter = 0
local pollCounter = 0

B.POLL_EVERY = 64

function B.tick()
  if not buildCo then
    local poll = B.poll
    if poll then
      pollCounter = pollCounter + 1
      if pollCounter >= B.POLL_EVERY then
        pollCounter = 0
        poll()
      end
    end
    return
  end
  tickCounter = tickCounter + 1
  if tickCounter >= 8 then
    tickCounter = 0
    if coroutine.running() == buildCo and clock() > deadline then
      coroutine.yield("budget")
    end
  end
end

function B.check()
  if not buildCo then
    if B.poll then B.poll() end
    return
  end
  if coroutine.running() == buildCo and clock() > deadline then
    coroutine.yield("budget")
  end
end

function B.inBuild()
  return buildCo ~= nil and coroutine.running() == buildCo
end

return B
