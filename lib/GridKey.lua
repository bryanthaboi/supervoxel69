local GridKey = {}

local OFFSET = 64
local WIDTH = 4096

function GridKey.of(tx, ty)
  return (ty + OFFSET) * WIDTH + (tx + OFFSET)
end

function GridKey.cellIndex(key)
  return 1 + key % 2 + 2 * (math.floor(key / WIDTH) % 2)
end

return GridKey
