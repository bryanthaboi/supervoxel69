local V = ...
local Stream = V.require("GeometryStream")
local ffi = Stream.ffi
local floor = math.floor
local quadBytes = 4 * Stream.STRIDE
local slots = { "bodyWater", "body", "grass", "flowers", "vox" }
local corners = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }

local function owner(q, size)
  local x = (q[0] + q[6] + q[12] + q[18]) * 0.25
  local z = (q[2] + q[8] + q[14] + q[20]) * 0.25
  return floor(z / size) * 65536 + floor(x / size)
end

local function compose(records, patch)
  local tiles, size = patch.tiles, patch.size
  local height = records.decisions and records.decisions.texH or patch.height
  local mapped = {}
  local additions, count = {}, 0
  for key in pairs(tiles) do count = count + 1 end
  for suffix, blob in pairs(patch.sources) do
    local source = assert(Stream.decode(blob), "invalid decoration sheet")
    for _, slot in ipairs(slots) do
      local rec = source[slot]
      if rec then
        local data = ffi.cast("const float*", rec.data:getFFIPointer())
        for i = 0, rec.quads - 1 do
          local q = data + i * 24
          if patch.owners[owner(q, size)] == suffix then
            local list = additions[slot] or {}
            list[#list + 1] = ffi.string(q, quadBytes)
            additions[slot] = list
          end
        end
      end
    end
    Stream.releaseRecords(source)
  end

  for _, slot in ipairs(slots) do
    local rec = records[slot]
    local list = additions[slot] or {}
    local n = #list + (slot == "body" and count or 0)
    if rec then
      local data = ffi.cast("float*", rec.data:getFFIPointer())
      for i = 0, rec.quads - 1 do
        local q = data + i * 24
        local key = owner(q, size)
        local before = patch.previous and patch.previous[key]
        if before and (slot == "body" or slot == "bodyWater") then
          local u = floor((q[3] + q[9] + q[15] + q[21]) * patch.width / (4 * size))
          local v = floor((q[4] + q[10] + q[16] + q[22]) * height / (4 * size))
          if v * patch.cols + u == before then
            local after = tiles[key]
            for j = 0, 18, 6 do
              q[j + 3] = q[j + 3] + (after % patch.cols - u) * size / patch.width
              q[j + 4] = q[j + 4] + (floor(after / patch.cols) - v) * size / height
            end
            mapped[key] = true
          end
        elseif patch.owners[key] or tiles[key] then
          ffi.fill(q, quadBytes)
        end
      end
    end
    if slot == "body" then
      for _ in pairs(mapped) do n = n - 1 end
    end
    if n > 0 then
      local old = rec and rec.quads or 0
      assert((old + n) * quadBytes <= Stream.MAX_BYTES, "overlay too large")
      local data = love.data.newByteData((old + n) * quadBytes)
      local dst = ffi.cast("float*", data:getFFIPointer())
      if rec then
        ffi.copy(dst, rec.data:getFFIPointer(), old * quadBytes)
        rec.data:release()
      else
        rec = {}
        records[slot] = rec
      end
      local q = dst + old * 24
      for _, bytes in ipairs(list) do
        ffi.copy(q, bytes, quadBytes)
        q = q + 24
      end
      if slot == "body" then
        for key, tile in pairs(tiles) do
          if not mapped[key] then
            local x, z = key % 65536, floor(key / 65536)
            local u, v = tile % patch.cols, floor(tile / patch.cols)
            for _, corner in ipairs(corners) do
              local a, b = corner[1], corner[2]
              q[0], q[1], q[2] = (x + a) * size, 0, (z + b) * size
              q[3] = (u * size + 0.02 + a * (size - 0.04)) / patch.width
              q[4] = (v * size + 0.02 + b * (size - 0.04)) / height
              q[5] = 1
              q = q + 6
            end
          end
        end
      end
      local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
      for i = old * 24, (old + n) * 24 - 1, 6 do
        for a = 1, 3 do
          local value = dst[i + a - 1]
          lo[a], hi[a] = math.min(lo[a], value), math.max(hi[a], value)
        end
      end
      if rec.sections then
        rec.sections[#rec.sections + 1] = { first = old * 6 + 1, count = n * 6, min = lo, max = hi }
      end
      rec.min, rec.max = rec.min or lo, rec.max or hi
      for a = 1, 3 do
        rec.min[a], rec.max[a] = math.min(rec.min[a], lo[a]), math.max(rec.max[a], hi[a])
      end
      rec.quads, rec.n, rec.data = old + n, (old + n) * 4, data
    end
  end
end

return compose
