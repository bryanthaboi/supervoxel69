local V = ...
local GridKey = V.require("GridKey")
local Trees = {}
local floor, min, max = math.floor, math.min, math.max
local claimed = { class = "tree", authored = true, h = 0 }

local function matches(s, map, t, x, y)
  if t.blockIds then
    if x % 4 ~= t.blockOffset[1] or y % 4 ~= t.blockOffset[2] then return false end
    local bx, by = floor(x / 4), floor(y / 4)
    local def = map.def
    local id
    if map.blockAt then id = map:blockAt(bx, by)
    elseif bx >= 0 and by >= 0 and bx < def.width and by < def.height then
      id = def.blocks[by * def.width + bx + 1]
    else id = def.borderBlock end
    if not t.blockIds[id] then return false end
  end
  for r, row in ipairs(t.tiles) do
    for c, tile in ipairs(row) do
      local k = GridKey.of(x+c-1, y+r-1)
      if s.tileAt[k] ~= tile or s.skip[k] then return false end
    end
  end
  return true
end

local function template(t, ts, data, joined)
  local w, h = #t.tiles[1] * 8, #t.tiles * 8
  local aw, ah = data:getDimensions()
  local perRow = ts.tilesPerRow or 16
  local function texel(x, y)
    local tile = t.tiles[floor(y / 8)+1][floor(x / 8)+1]
    return tile % perRow * 8 + x % 8, floor(tile / perRow) * 8 + y % 8
  end
  local function ink(x, y)
    local r, g, b, a = data:getPixel(texel(x, y))
    return a > 0 and min(r, g, b) <= 0.25
  end

  local foot = t.palm and 10 or h / 2 - (w == 32 and 6 or 4)
  h = h - (t.trimRoot or 0)
  local neck = h - t.stem
  local height = t.rise
  local middle = floor(neck * 0.55)
  local function point(x, row, stem)
    local y, z
    if t.palm and row >= 16 then
      if row <= 19 then
        y, z = 16 - (row-16)*2, 8
      elseif row <= 24 then
        y, z = 10 - (row-19)*0.6, 8 + (row-19)
      else
        y, z = 31-row, 13 - (row-24)*0.25
      end
    elseif stem then
      local f = (h-row) / t.stem
      y, z = height * f, foot - f * 2
    else
      local upper = max(0, middle-row)
      local lower = neck - max(middle, row)
      y = height + (lower * 0.94 + upper * 0.70) * (t.crownScale or 1)
      z = foot - 2 + min(lower, 3) * 0.16 - max(0, lower-3) * 0.38 - upper * 0.76
    end
    local dx = x - w/2
    if stem and w == 32 then dx = dx * 0.7 end
    return { dx, y, z - math.abs(dx) * 0.06 }
  end

  local quads = {}
  local function patch(x, right, top, bottom, trim)
    local stem = top >= neck
    local u, v = texel(x, top)
    local u0, u1 = (u+0.02)/aw, (u+right-x-0.02)/aw
    local v0, v1 = (v+0.02)/ah, (v+bottom-top-0.02)/ah
    if trim then u0 = (u+1.02)/aw end
    quads[#quads+1] = {
      point(x, top, stem), point(right, top, stem),
      point(right, bottom, stem), point(x, bottom, stem),
      uv = { {u0,v0}, {u1,v0}, {u1,v1}, {u0,v1} }, shade = 1,
    }
  end

  local open = {}
  local function flush()
    for column = 1, w / 8 do
      if open[column] then patch(unpack(open[column])) end
    end
    open = {}
  end
  local edges = {}
  local function span(y, left, right)
    if t.palm and y >= 16 and y <= 18 then
      left, right = 6, 10
    else
      while left < right and not ink(left, y) do left = left+1 end
      while right > left and not ink(right-1, y) do right = right-1 end
    end
    if y >= neck and left < right then
      local depth = w/5
      for side, x in ipairs({ left, right }) do
        local a, b = point(x, y+1, true), point(x, y, true)
        local u, v = texel(x == left and x or x-1, y)
        local uv = { (u+0.5)/aw, (v+0.5)/ah }
        local function rim(p, q)
          quads[#quads+1] = {
            p, q, { q[1], q[2], q[3]-depth }, { p[1], p[2], p[3]-depth },
            uv = { uv, uv, uv, uv }, shade = 0.75,
          }
        end
        if edges[side] and edges[side][1] ~= b[1] then rim(edges[side], b) end
        rim(a, b)
        edges[side] = a
      end
    end
    while left < right do
      local edge = min(right, left+8-left%8)
      local trim = joined and left == 0 and right == w
      local last = open[floor(left/8)+1]
      if last and last[1] == left and last[2] == edge and last[4] == y and last[5] == trim then
        last[4] = y+1
      else
        if last then patch(unpack(last)) end
        open[floor(left/8)+1] = { left, edge, y, y+1, trim }
      end
      left = edge
    end
  end
  for y = 0, h-1 do
    if y % 8 == 0 or y == neck or y == middle or y == neck-3 then flush() end
    if t.palm and y >= 19 then flush() end
    if t.palm and y == 31 then break end
    if t.palm and y < 3 then
      span(y, 0, 5+y)
      span(y, 11-y, 16)
    elseif t.palm and y >= 13 and y < 16 then
      span(y, 0, 5)
      span(y, 6, 10)
      span(y, 11, 16)
    elseif t.fork and y < 5 then
      span(y, 0, 8)
      span(y, 8, 16)
    elseif y >= neck and t.inset then
      span(y, t.inset, w-t.inset)
    else
      span(y, 0, w)
    end
  end
  flush()
  return quads
end

function Trees.bind(s, map, data, list)
  local templates, candidates = {}, {}
  for _, t in ipairs(list) do
    local tile = t.tiles[1][1]
    local group = candidates[tile] or {}
    candidates[tile] = group
    group[#group+1] = t
  end
  local placed = {}
  return function(x, y)
    local key = GridKey.of(x,y)
    local group = candidates[s.tileAt[key]]
    if not group or s.skip[key] then return false end
    for _, t in ipairs(group) do
      if matches(s, map, t, x, y) then
        local w, h = #t.tiles[1], #t.tiles
        local joined = placed[GridKey.of(x-w,y)] == t
        local index = t.id .. (joined and "+" or "")
        local quads = templates[index]
        if not quads then
          quads = template(t, map.tileset, data, joined)
          templates[index] = quads
        end
        placed[key] = t
        s.roundStamps[#s.roundStamps+1] = {
          mx = x*8+w*4, mz = y*8+h*4, r = w*4, quads = quads,
        }
        for dy = 0, h-1 do
          for dx = 0, w-1 do
            local k = GridKey.of(x+dx, y+dy)
            s.skip[k], s.ground[k], s.shapeAt[k] = true, t.ground, claimed
          end
        end
        return true
      end
    end
    return false
  end
end

return Trees
