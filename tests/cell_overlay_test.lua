local root = arg[0]:match("^(.*)/tests/") or "."
local variants = dofile(root .. "/lib/BlockVariants.lua")
package.path = root .. "/../../?.lua;" .. package.path
local D = require("src.core.gen2.Decorations")
local def = { width = 4, blocks = {} }
for i = 1, 16 do def.blocks[i] = -1 end
local sheets = {}
variants.bedroom(def, D, function(blocks, key)
  assert(not sheets[key])
  sheets[key] = blocks
end)
local n = 0
for _ in pairs(sheets) do n = n + 1 end
assert(n == 4)
for i, slot in ipairs({ "bed", "carpet", "plant", "poster" }) do
  for _, id in ipairs(D.CATEGORIES[i].members) do
    local tiles = D.tiles({ [slot] = id })
    assert(#tiles == (slot == "carpet" and 4 or 1))
    for _, t in ipairs(tiles) do
      local index, matches = t.y * def.width + t.x + 1, 0
      for _, blocks in pairs(sheets) do
        if blocks[index] == t.block then matches = matches + 1 end
      end
      assert(matches == 1 and def.blocks[index] == -1)
    end
  end
end

local ffi = require("ffi")
love = { data = { newByteData = function(bytes)
  local buf = ffi.new("uint8_t[?]", bytes)
  return { getSize = function() return bytes end, getFFIPointer = function() return buf end,
    release = function() end }
end } }
local stream = dofile(root .. "/lib/GeometryStream.lua")
local overlay = assert(loadfile(root .. "/lib/CellOverlay.lua"))({ require = function() return stream end })
local function layer(y)
  local sink = stream.newSink(true)
  for x = 0, 8, 8 do
    sink.pushRaw(x,y,0, x+8,y,0, x+8,y,8, x,y,8, 0,0, 0.5,0, 0.5,1, 0,1, 1,1,1,1)
  end
  return sink.finish()
end
local function data(rec) return ffi.cast("float*", rec.data:getFFIPointer()) end
stream.decode = function(blob) return { body = layer(tonumber(blob)) } end
local records = { body = layer(0) }
overlay(records, { size = 8, cols = 2, width = 16, height = 8, tiles = {},
  sources = { a = "2", b = "3" }, owners = { [0] = "a", [1] = "b" } })
assert(stream.validCompact(records))
local p = data(records.body)
assert(records.body.quads == 4 and p[5] == 0 and p[29] == 0)
for i = 48, 72, 24 do assert(p[i+1] == (p[i] == 0 and 2 or 3)) end
records = { body = layer(4) }
overlay(records, { size = 16, cols = 2, width = 32, height = 16, tiles = { [0] = 1 },
  previous = { [0] = 0 }, sources = {}, owners = {} })
assert(stream.validCompact(records))
p = data(records.body)
assert(records.body.quads == 2 and p[1] == 4 and p[3] == 0.5 and p[9] == 1)
records = { body = layer(0) }
overlay(records, { size = 8, cols = 2, width = 16, height = 8, tiles = { [1] = 1 },
  sources = {}, owners = {} })
assert(stream.validCompact(records))
p = data(records.body)
assert(records.body.quads == 3 and p[5] == 1 and p[29] == 0 and p[48] == 8 and p[51] > 0.5)
print("PASS decoration sheets, mixed sources, metatile UVs, unchanged neighbors")
