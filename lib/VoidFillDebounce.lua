local D = { last = nil, pendingFrom = nil, pendingAt = 0 }

local function clock()
  return love and love.timer and love.timer.getTime
         and love.timer.getTime() or 0
end

function D.tick(now, nowT)
  nowT = nowT or clock()
  if D.last ~= nil and now ~= D.last then
    if D.pendingFrom == nil then D.pendingFrom = D.last end
    D.pendingAt = nowT
  end
  D.last = now
  if D.pendingFrom == nil then return "none" end
  if now == D.pendingFrom then
    D.pendingFrom = nil
    return "none"
  end
  if nowT - D.pendingAt >= 1 then
    local from = D.pendingFrom
    D.pendingFrom = nil
    return "invalidate", from
  end
  return "hold"
end

function D.reseed(value)
  D.last = value
  D.pendingFrom = nil
end

return D
