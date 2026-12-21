local V = ...

local Derive = {}

Derive.VERSION = 1

local byte, char, floor, min, max, abs = string.byte, string.char, math.floor, math.min, math.max, math.abs
local huge = math.huge

-- 3ds_port/scripts/gen_voxel_relief.py:181
local LEVEL, PER = 16, 4
local MOUND, MOUND_MAX = 8, 24
local DRY_RISE = 4
-- 3ds_port/scripts/gen_voxel_relief.py:199
local LIP, LIP_WIDTH, LIP_BACK = 6, 8, 8
local SEA_LIFT = 8
-- 3ds_port/scripts/voxel_cells.py:45
local FOLIAGE = 0.5
-- 3ds_port/scripts/voxel_cells.py:60
local TREAD_ACROSS, TREAD_DOWN = 4.0, 15.0
local COVER_SLACK = 2
local SHORE_NEAR, SHORE_FAR, SANDY = 0.4, 0.3, 0.5
local CROWN_MAX = 16
local HOUSE_HALF_WIDTH, HOUSE_HEIGHT = 5, 7
local WIDE_HALF_WIDTH, WIDE_HEIGHT = 8, 12

-- 3ds_port/src/voxel/voxel_regions.h:25
Derive.ROLE = { floor = 0, water = 1, ledge = 2, stair = 3, wall = 4, tree = 5, prop = 6,
  shelf = 7, fence = 8, cliff = 9, signpost = 10 }
local R_FLOOR, R_WATER, R_LEDGE, R_STAIR, R_WALL, R_TREE = 0, 1, 2, 3, 4, 5
local R_SHELF, R_FENCE, R_CLIFF, R_SIGN = 7, 8, 9, 10

-- 3ds_port/scripts/gen_voxel_relief.py:196
Derive.JUMPS = {
  JUMP_EAST = { { 1, 0 } }, JUMP_WEST = { { -1, 0 } }, JUMP_NORTH = { { 0, -1 } }, JUMP_SOUTH = { { 0, 1 } },
  JUMP_NORTHEAST = { { 1, 0 }, { 0, -1 } }, JUMP_NORTHWEST = { { -1, 0 }, { 0, -1 } },
  JUMP_SOUTHEAST = { { 1, 0 }, { 0, 1 } }, JUMP_SOUTHWEST = { { -1, 0 }, { 0, 1 } },
}

local features = {}
local featureCount = 0

local function rgbOf(bgr, b)
  local pal = bgr[floor(b / 16)]
  local c = pal and pal[b % 16] or 0
  return (c % 32) * 8, (floor(c / 32) % 32) * 8, (floor(c / 1024) % 32) * 8
end

function Derive.feature(snap, mid)
  local art = snap.art
  local slot = mid and snap.midToSlot and snap.midToSlot[mid]
  if not (art and slot and art.idx) then return nil end
  local key = art.hash .. ":" .. mid
  local hit = features[key]
  if hit then return hit end
  local idx, over, bgr = art.idx, art.over, art.bgr
  local n = byte(idx, 7) + byte(idx, 8) * 256
  local base = 13 + n * 2 + slot * 256
  local obase = over and (13 + (byte(over, 7) + byte(over, 8) * 256) * 2 + slot * 256) or nil
  local rgb, lum = {}, {}
  local green, rows = 0, 0
  local side = { 0, 0, 0, 0 }
  for y = 0, 15 do
    local opaque = 0
    for x = 0, 15 do
      local k = y * 16 + x
      local b = byte(idx, base + k) or 0
      local ob = obase and byte(over, obase + k) or 0
      if ob % 16 ~= 0 then
        b = ob
        opaque = opaque + 1
      end
      local r, g, bl = rgbOf(bgr, b)
      rgb[k + 1] = r * 65536 + g * 256 + bl
      lum[k + 1] = 0.3 * r + 0.59 * g + 0.11 * bl
      if g > 64 and g > r + 16 and g > bl + 16 then green = green + 1 end
      if bl + 8 < r or bl + 8 < g then
        local k2 = y < 8 and 1 or 2
        side[k2] = side[k2] + 1
        k2 = x < 8 and 3 or 4
        side[k2] = side[k2] + 1
      end
    end
    if opaque >= 8 then rows = rows + 1 end
  end
  -- 3ds_port/scripts/voxel_cells.py:253
  local across, down = 0, 0
  for y = 0, 15 do
    for x = 0, 14 do across = across + abs(lum[y * 16 + x + 1] - lum[y * 16 + x + 2]) end
  end
  for y = 0, 14 do
    for x = 0, 15 do down = down + abs(lum[y * 16 + x + 1] - lum[y * 16 + x + 17]) end
  end
  hit = {
    rgb = rgb,
    foliage = green / 256,
    shore = { side[1] / 128, side[2] / 128, side[3] / 128, side[4] / 128 },
    treads = across / 240 <= TREAD_ACROSS and down / 240 >= TREAD_DOWN,
    covers = rows >= 16 - COVER_SLACK,
  }
  if featureCount > 8192 then features, featureCount = {}, 0 end
  features[key] = hit
  featureCount = featureCount + 1
  return hit
end

local function commonest(list)
  local counts, best, bestN = {}, nil, 0
  for i = 1, #list do
    local v = list[i]
    local c = (counts[v] or 0) + 1
    counts[v] = c
    if c > bestN or (c == bestN and v < best) then best, bestN = v, c end
  end
  return best
end

function Derive.roles(snap)
  local W, H, R, ww = snap.W, snap.H, snap.R, snap.w
  local mids, bits = snap.mids, snap.cellBits
  local water, jump, door, cave = snap.water or {}, snap.jump or {}, snap.door or {}, snap.cave or {}
  local signCells = snap.signCells or {}
  local okp, Props = pcall(V.gen3, "Props")
  local S = snap.frlgProps and okp and type(Props) == "table" and Props.set and Props.set(snap.frlgProps) or nil
  local woody, fenceMid = {}, S and S.fences or {}
  if S then
    for _, k in ipairs({ "parts", "tips", "smalls" }) do
      for m in pairs(S[k] or {}) do woody[m] = true end
    end
    for _, m in ipairs(S.lowers or {}) do woody[m] = true end
  end
  local function off(x, y) return x < 0 or y < 0 or x >= W or y >= H end
  local function midAt(x, y) return mids[(y + R) * ww + x + R] end
  local function blocked(x, y)
    if off(x, y) then return false end
    return floor(byte(bits, y * W + x + 1) / 16) ~= 0
  end
  local edge = snap.edge or {}
  local function beside(x, y)
    if not off(x, y) then return blocked(x, y) end
    local e = edge[(y + 1) * (W + 2) + x + 1]
    if e == nil then return true end
    return e
  end
  local function feat(m) return Derive.feature(snap, m) end
  local function dry(x, y) return not off(x, y) and not blocked(x, y) and not water[midAt(x, y)] end
  local function rockAt(x, y) return blocked(x, y) and not water[midAt(x, y)] end
  local function stairAt(x, y)
    if off(x, y) or blocked(x, y) then return false end
    local f = feat(midAt(x, y))
    return f and f.treads or false
  end
  local function foliage(m)
    local f = feat(m)
    return f and f.foliage or 0
  end
  local house = {}
  local halfWidth = snap.wideHouses and WIDE_HALF_WIDTH or HOUSE_HALF_WIDTH
  local height = snap.wideHouses and WIDE_HEIGHT or HOUSE_HEIGHT
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      if door[midAt(x, y)] and blocked(x, y - 1) then
        local stack = { { x, y - 1 } }
        house[(y - 1) * W + x] = true
        while #stack > 0 do
          local c = table.remove(stack)
          for _, d in ipairs({ { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }) do
            local nx, ny = c[1] + d[1], c[2] + d[2]
            local k = ny * W + nx
            if not house[k] and not off(nx, ny) and blocked(nx, ny) and abs(nx - x) <= halfWidth
               and ny <= y and ny >= y - height and foliage(midAt(nx, ny)) < FOLIAGE then
              house[k] = true
              stack[#stack + 1] = { nx, ny }
            end
          end
        end
      end
    end
  end
  local roles, shore = {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local m = midAt(x, y)
      local role
      if water[m] and not (blocked(x, y) and (rockAt(x - 1, y) or rockAt(x + 1, y) or rockAt(x, y - 1) or rockAt(x, y + 1))) then
        role = R_WATER
      elseif jump[m] then
        role = R_LEDGE
      elseif not blocked(x, y) then
        local f = feat(m)
        role = (f and f.treads) and R_STAIR or R_FLOOR
      elseif signCells[y * W + x] then
        role = R_SIGN
      elseif woody[m] then
        role = R_TREE
      else
        local f = feat(m)
        local fol = f and f.foliage or 0
        -- 3ds_port/scripts/voxel_cells.py:300
        local post = not beside(x + 1, y) and not beside(x - 1, y) and not beside(x, y + 1)
          and not off(x, y + 1)
        if post and not (f and f.covers) and fol < FOLIAGE and not house[y * W + x]
           and (not beside(x, y - 1) or (not off(x, y - 1) and midAt(x, y - 1) ~= m)) then
          role = R_SIGN
        elseif house[y * W + x] then
          role = R_WALL
        elseif fol >= FOLIAGE then
          role = R_TREE
        elseif (not blocked(x, y - 1) and not blocked(x, y + 1) and not off(x, y - 1) and not off(x, y + 1))
            or (not blocked(x - 1, y) and not blocked(x + 1, y) and not off(x - 1, y) and not off(x + 1, y)) then
          role = R_FENCE
          if stairAt(x - 1, y) or stairAt(x + 1, y) then
            role = R_CLIFF
          elseif not ((dry(x, y - 1) and dry(x, y + 1)) or (dry(x - 1, y) and dry(x + 1, y))) then
            shore[#shore + 1] = y * W + x
          end
        elseif (not off(x + 1, y) and not blocked(x + 1, y)) or (not off(x - 1, y) and not blocked(x - 1, y))
            or (not off(x, y + 1) and not blocked(x, y + 1)) or (not off(x, y - 1) and not blocked(x, y - 1)) then
          role = fenceMid[m] and R_FENCE or R_CLIFF
        else
          role = fenceMid[m] and R_FENCE or R_SHELF
        end
      end
      roles[y * W + x] = role
    end
  end
  if #shore > 0 then
    local relief, fence = {}, {}
    for c, r in pairs(roles) do
      local m = midAt(c % W, floor(c / W))
      if r == R_CLIFF or r == R_SHELF then relief[m] = (relief[m] or 0) + 1
      elseif r == R_FENCE then fence[m] = (fence[m] or 0) + 1 end
    end
    for _, c in ipairs(shore) do
      local m = midAt(c % W, floor(c / W))
      if (relief[m] or 0) > (fence[m] or 0) then roles[c] = R_CLIFF end
    end
  end
  local rocky, walled = {}, {}
  for c, r in pairs(roles) do
    local m = midAt(c % W, floor(c / W))
    if r == R_CLIFF or r == R_SHELF then rocky[m] = (rocky[m] or 0) + 1
    elseif r == R_WALL then walled[m] = (walled[m] or 0) + 1 end
  end
  for c, r in pairs(roles) do
    local x, y = c % W, floor(c / W)
    local m = midAt(x, y)
    if r == R_WALL and (rocky[m] or 0) > (walled[m] or 0) then
      local open = (not off(x + 1, y) and not blocked(x + 1, y)) or (not off(x - 1, y) and not blocked(x - 1, y))
        or (not off(x, y + 1) and not blocked(x, y + 1)) or (not off(x, y - 1) and not blocked(x, y - 1))
      if open then roles[c] = R_CLIFF end
    end
  end
  local islets = {}
  for c, r in pairs(roles) do
    local x, y = c % W, floor(c / W)
    if r ~= R_WATER and blocked(x, y) and x > 0 and y > 0 and x < W - 1 and y < H - 1
       and roles[c - 1] == R_WATER and roles[c + 1] == R_WATER and roles[c - W] == R_WATER and roles[c + W] == R_WATER then
      islets[#islets + 1] = c
    end
  end
  for _, c in ipairs(islets) do roles[c] = R_WATER end
  if snap.outdoor then
    local mouths = {}
    for y = 1, H - 2 do
      for x = 1, W - 2 do
        local c = y * W + x
        if roles[c] == R_FLOOR and cave[midAt(x, y)] and roles[c - W] == R_CLIFF
           and (roles[c - 1] == R_CLIFF or roles[c + 1] == R_CLIFF) then
          mouths[#mouths + 1] = c
        end
      end
    end
    for _, c in ipairs(mouths) do roles[c] = R_CLIFF end
  end
  return roles
end

local function isRelief(role) return role == R_CLIFF or role == R_SHELF or role == R_STAIR end

-- 3ds_port/scripts/gen_voxel_relief.py:204
function Derive.levels(snap, roles)
  local W, H = snap.W, snap.H
  local bits = snap.cellBits
  local N = W * H
  local kind = {}
  for i = 0, N - 1 do
    local r = roles[i]
    if isRelief(r) then
      kind[i] = "relief"
    elseif r == R_WATER then
      kind[i] = "water"
    else
      local e = byte(bits, i + 1) % 16
      local walk = floor(byte(bits, i + 1) / 16) == 0
      kind[i] = ((walk and (e == 0 or e == 15)) or r == R_WALL or r == R_FENCE or r == R_SIGN) and "skip" or "land"
    end
  end
  local region, count = {}, 0
  for i = 0, N - 1 do
    if kind[i] == "land" and not region[i] then
      region[i] = count
      local stack = { i }
      while #stack > 0 do
        local c = table.remove(stack)
        local cx, cy = c % W, floor(c / W)
        if cx + 1 < W and kind[c + 1] == "land" and not region[c + 1] then region[c + 1] = count stack[#stack + 1] = c + 1 end
        if cx > 0 and kind[c - 1] == "land" and not region[c - 1] then region[c - 1] = count stack[#stack + 1] = c - 1 end
        if cy + 1 < H and kind[c + W] == "land" and not region[c + W] then region[c + W] = count stack[#stack + 1] = c + W end
        if cy > 0 and kind[c - W] == "land" and not region[c - W] then region[c - W] = count stack[#stack + 1] = c - W end
      end
      count = count + 1
    end
  end
  local function open(i) return floor(byte(bits, i + 1) / 16) == 0 end
  local pocketSeen = {}
  for i = 0, N - 1 do
    if kind[i] == "land" and open(i) and not pocketSeen[i] then
      local m, stack, shut, rim, rocky, edges = {}, { i }, true, {}, 0, 0
      pocketSeen[i] = true
      while #stack > 0 do
        local c = table.remove(stack)
        m[#m + 1] = c
        local cx, cy = c % W, floor(c / W)
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local nx, ny = cx + d[1], cy + d[2]
          if nx < 0 or ny < 0 or nx >= W or ny >= H then
            shut = false
          else
            local n = ny * W + nx
            if kind[n] == "land" and open(n) then
              if not pocketSeen[n] then pocketSeen[n] = true stack[#stack + 1] = n end
            else
              edges = edges + 1
              if kind[n] == "relief" and roles[n] ~= R_STAIR then
                rocky = rocky + 1
              elseif kind[n] == "skip" and not open(n) then
                rim[#rim + 1] = n
              elseif not (kind[n] == "land" and not open(n)) then
                shut = false
              end
            end
          end
        end
      end
      if shut and snap.outdoor and rocky * 2 >= edges and #m <= CROWN_MAX then
        for _, c in ipairs(m) do kind[c], region[c], roles[c] = "relief", nil, R_CLIFF end
        for _, c in ipairs(rim) do kind[c], roles[c] = "relief", R_CLIFF end
      end
    end
  end
  local votes, order = {}, {}
  for x = 0, W - 1 do
    local y = 0
    while y < H do
      local i = y * W + x
      if kind[i] ~= "relief" or roles[i] == R_STAIR then
        y = y + 1
      else
        local y0 = y
        while y < H and kind[y * W + x] == "relief" and roles[y * W + x] ~= R_STAIR do y = y + 1 end
        if y0 > 0 and y < H then
          local up, down = region[(y0 - 1) * W + x], region[y * W + x]
          if up and down and up ~= down then
            local key = up * 65536 + down
            if not votes[key] then votes[key] = 0 order[#order + 1] = key end
            votes[key] = votes[key] + 1
          end
        end
      end
    end
  end
  table.sort(order, function(a, b)
    if votes[a] ~= votes[b] then return votes[a] > votes[b] end
    return a < b
  end)
  local parent, offset = {}, {}
  for r = 0, count - 1 do parent[r], offset[r] = r, 0 end
  local function find(r)
    local o = 0
    while parent[r] ~= r do
      o = o + offset[r]
      r = parent[r]
    end
    return r, o
  end
  for _, key in ipairs(order) do
    local up, down = floor(key / 65536), key % 65536
    local ru, ou = find(up)
    local rd, od = find(down)
    if ru ~= rd then
      parent[ru] = rd
      offset[ru] = od + 1 - ou
    end
  end
  local level, low = {}, {}
  for r = 0, count - 1 do
    local root, o = find(r)
    level[r] = o
    if not low[root] or o < low[root] then low[root] = o end
  end
  for r = 0, count - 1 do level[r] = level[r] - low[(find(r))] end
  local cell = {}
  for i = 0, N - 1 do
    if region[i] then cell[i] = level[region[i]] end
  end
  -- 3ds_port/scripts/gen_voxel_relief.py:266
  local sides = snap.sides or {}
  local edge = {}
  local function addEdge(x, y)
    local v = cell[y * W + x]
    if v then edge[#edge + 1] = v end
  end
  if sides.north then for x = 0, W - 1 do addEdge(x, 0) end end
  if sides.south then for x = 0, W - 1 do addEdge(x, H - 1) end end
  if sides.west then for y = 0, H - 1 do addEdge(0, y) end end
  if sides.east then for y = 0, H - 1 do addEdge(W - 1, y) end end
  if #edge > 0 then
    local ref = commonest(edge)
    for i = 0, N - 1 do if cell[i] then cell[i] = cell[i] - ref end end
  end
  local changed = true
  while changed do
    changed = false
    local fill = {}
    for i = 0, N - 1 do
      if kind[i] == "skip" and cell[i] == nil then
        local x, y, around = i % W, floor(i / W), {}
        if x > 0 and cell[i - 1] then around[#around + 1] = cell[i - 1] end
        if x + 1 < W and cell[i + 1] then around[#around + 1] = cell[i + 1] end
        if y > 0 and cell[i - W] then around[#around + 1] = cell[i - W] end
        if y + 1 < H and cell[i + W] then around[#around + 1] = cell[i + W] end
        if #around > 0 then fill[i] = commonest(around) end
      end
    end
    for i, v in pairs(fill) do cell[i] = v changed = true end
  end
  for i = 0, N - 1 do
    if kind[i] == "skip" then
      if cell[i] == nil then cell[i] = 0 end
      kind[i] = "land"
    end
  end
  local fall = {}
  if snap.fall and snap.mids and next(snap.fall) and not snap.transfer then
    local R, ww, mids = snap.R or 0, snap.w or W, snap.mids
    local function isFall(i) return snap.fall[mids[(floor(i / W) + R) * ww + i % W + R]] == true end
    for x = 0, W - 1 do
      local y = 0
      while y < H do
        local i = y * W + x
        if not (kind[i] == "water" and isFall(i)) then
          y = y + 1
        else
          local a = y
          while y < H and kind[y * W + x] == "water" and isFall(y * W + x) do y = y + 1 end
          local top = (a - 1) * W + x
          if not (a > 0 and kind[top] == "relief" and isFall(top)) then
            for yy = a, y - 1 do fall[yy * W + x] = true end
          end
        end
      end
    end
  end
  -- 3ds_port/scripts/gen_voxel_relief.py:283
  local seen, seas, linked, bodyOf = {}, {}, snap.sides or {}, {}
  for i = 0, N - 1 do
    if kind[i] == "water" and not seen[i] and not fall[i] then
      local body, stack, touch, direct, rim = {}, { i }, nil, nil, nil
      seen[i] = true
      while #stack > 0 do
        local c = table.remove(stack)
        body[#body + 1] = c
        bodyOf[c] = body
        local cx, cy = c % W, floor(c / W)
        if cx == 0 or cy == 0 or cx == W - 1 or cy == H - 1 then body.edge = true end
        if (cx == 0 and linked.west) or (cy == 0 and linked.north) or (cx == W - 1 and linked.east)
           or (cy == H - 1 and linked.south) then body.linked = true end
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local nx, ny = cx + d[1], cy + d[2]
          if nx >= 0 and ny >= 0 and nx < W and ny < H then
            local n = ny * W + nx
            if fall[n] then
              body.feeds = true
            elseif kind[n] == "water" then
              if not seen[n] then seen[n] = true stack[#stack + 1] = n end
            elseif kind[n] == "land" then
              if not touch or cell[n] < touch then touch = cell[n] end
              if not direct or cell[n] < direct then direct = cell[n] end
            elseif kind[n] == "relief" and roles[n] ~= R_STAIR then
              local ax, ay = nx, ny
              for _ = 1, 3 do
                ax, ay = ax + d[1], ay + d[2]
                if ax < 0 or ay < 0 or ax >= W or ay >= H or kind[ay * W + ax] == "water" then break end
                if kind[ay * W + ax] == "land" then
                  local v = cell[ay * W + ax] - 1
                  if not touch or v < touch then touch = v end
                  if not rim or v + 1 < rim then rim = v + 1 end
                  break
                end
              end
            end
          end
        end
      end
      if body.linked and direct and not snap.transfer then touch = min(touch, direct - 1) end
      body.rim = not direct and rim or nil
      for _, c in ipairs(body) do cell[c] = touch or 0 end
      if body.edge then seas[#seas + 1] = body end
    end
  end
  local sea = nil
  for _, body in ipairs(seas) do
    local v = cell[body[1]]
    if not sea or v < sea then sea = v end
  end
  for _, body in ipairs(seas) do
    if not snap.transfer and cell[body[1]] - sea == 1 then
      for _, c in ipairs(body) do cell[c] = sea end
    end
  end
  local falls = {}
  if next(fall) then
    local function landAt(x, y)
      if x < 0 or y < 0 or x >= W or y >= H then return nil end
      local c = y * W + x
      return kind[c] == "land" and cell[c] or nil
    end
    local function beside(x, y, pick)
      local best
      for _, dx in ipairs({ -1, 1 }) do
        local nx = x + dx
        while nx >= 0 and nx < W and fall[y * W + nx] do nx = nx + dx end
        local v = landAt(nx, y)
        if v and (not best or pick(v, best)) then best = v end
      end
      return best
    end
    for x = 0, W - 1 do
      local y = 0
      while y < H do
        if not fall[y * W + x] then
          y = y + 1
        else
          local a = y
          while y < H and fall[y * W + x] do y = y + 1 end
          local b = y - 1
          local above = a > 0 and bodyOf[(a - 1) * W + x] or nil
          if above and above.feeds and above.rim and not above.edge and not snap.transfer and not above.raised then
            above.raised = true
            for _, c in ipairs(above) do cell[c] = above.rim end
          end
          falls[#falls + 1] = { x = x, a = a, b = b,
            uc = above and (a - 1) * W + x or nil, dc = b + 1 < H and bodyOf[(b + 1) * W + x] and (b + 1) * W + x or nil }
        end
      end
    end
    for _, run in ipairs(falls) do
      local x, a, b = run.x, run.a, run.b
      local up = run.uc and cell[run.uc] or landAt(x, a - 1) or beside(x, a, function(v, w) return v > w end)
      local down = run.dc and cell[run.dc] or landAt(x, b + 1) or beside(x, b, function(v, w) return v < w end)
      if not up and not down then up, down = 0, -1 end
      down = down or up - 1
      up = up or down + 1
      if up <= down then up = down + 1 end
      run.up, run.down = up, down
      for yy = a, b do cell[yy * W + x] = up end
    end
  end
  -- 3ds_port/scripts/gen_voxel_relief.py:322
  local mounds, massSeen = {}, {}
  for i = 0, N - 1 do
    if kind[i] == "relief" and roles[i] ~= R_STAIR and not massSeen[i] then
      local mass, stack, around, nAround, wet = {}, { i }, {}, 0, false
      massSeen[i] = true
      while #stack > 0 do
        local c = table.remove(stack)
        mass[#mass + 1] = c
        local cx, cy = c % W, floor(c / W)
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local nx, ny = cx + d[1], cy + d[2]
          if nx >= 0 and ny >= 0 and nx < W and ny < H then
            local n = ny * W + nx
            if kind[n] == "relief" and roles[n] ~= R_STAIR then
              if not massSeen[n] then massSeen[n] = true stack[#stack + 1] = n end
            elseif cell[n] ~= nil then
              if not around[cell[n]] then around[cell[n]] = true nAround = nAround + 1 end
              wet = wet or kind[n] == "water"
            end
          end
        end
      end
      if nAround <= 1 then
        if wet and not Derive.awash(snap, mass, kind) then
          mounds[#mounds + 1] = mass
        elseif not wet and #mass >= Derive.DRY_MIN and Derive.rocky(snap, mass, roles) then
          mass.dry = true
          mounds[#mounds + 1] = mass
        else
          local lv = next(around) or 0
          for _, c in ipairs(mass) do cell[c] = lv end
        end
      end
    end
  end
  return cell, kind, mounds, falls, seas
end

Derive.SWEEPS = 24
Derive.DRY_MIN = 3
Derive.ROCKY = 0.6

function Derive.rockPalette(snap, roles)
  local W, H, R, ww, mids = snap.W, snap.H, snap.R, snap.w, snap.mids
  local uses = {}
  for i = 0, W * H - 1 do
    if roles[i] == R_SHELF then
      local m = mids[(floor(i / W) + R) * ww + i % W + R]
      uses[m] = (uses[m] or 0) + 1
    end
  end
  local counts, total = {}, 0
  for m, n in pairs(uses) do
    local f = Derive.feature(snap, m)
    if f then
      for k = 1, 256 do
        local c = f.rgb[k]
        counts[c] = (counts[c] or 0) + n
      end
      total = total + 256 * n
    end
  end
  local palette = {}
  for c, n in pairs(counts) do
    if n * 100 >= total then palette[c] = true end
  end
  return palette
end

function Derive.rocky(snap, mass, roles)
  local palette = snap._rockPalette
  if not palette then
    palette = Derive.rockPalette(snap, roles)
    snap._rockPalette = palette
  end
  if next(palette) == nil then return false end
  local W, R, ww, mids = snap.W, snap.R, snap.w, snap.mids
  local share = snap._rockShare
  if not share then share = {} snap._rockShare = share end
  local rock, total = 0, 0
  for _, c in ipairs(mass) do
    local m = mids[(floor(c / W) + R) * ww + c % W + R]
    local v = share[m]
    if v == nil then
      v = false
      local f = Derive.feature(snap, m)
      if f then
        local n = 0
        for k = 1, 256 do if palette[f.rgb[k]] then n = n + 1 end end
        v = n / 256
      end
      share[m] = v
    end
    if v then
      total = total + 1
      rock = rock + v
    end
  end
  return total > 0 and rock >= Derive.ROCKY * total
end

-- 3ds_port/scripts/gen_voxel_relief.py:3366
function Derive.awash(snap, mass, kind)
  local W, H, R, ww, mids = snap.W, snap.H, snap.R, snap.w, snap.mids
  local function featAt(c)
    local x, y = c % W, floor(c / W)
    return Derive.feature(snap, mids[(y + R) * ww + x + R])
  end
  local water = {}
  for _, c in ipairs(mass) do
    local cx, cy = c % W, floor(c / W)
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = cx + d[1], cy + d[2]
      if nx >= 0 and ny >= 0 and nx < W and ny < H and kind[ny * W + nx] == "water" then
        local f = featAt(ny * W + nx)
        if f then for k = 1, 256 do water[f.rgb[k]] = true end end
      end
    end
  end
  local same, total = 0, 0
  for _, c in ipairs(mass) do
    local f = featAt(c)
    if f then
      for k = 1, 256 do
        total = total + 1
        if water[f.rgb[k]] then same = same + 1 end
      end
    end
  end
  return total > 0 and same > floor(total / 2)
end

function Derive.lattice(snap, cell, mounds, pin, soft, yield)
  local W, H = snap.W, snap.H
  local LW, LH = W * PER + 1, H * PER + 1
  local h, fixed, land = {}, {}, {}
  for p = 0, LW * LH - 1 do h[p] = -1e9 end
  local sides = snap.sides or {}
  local function seam(gi, gj)
    return (gj == 0 and sides.north) or (gj == LH - 1 and sides.south)
      or (gi == 0 and sides.west) or (gi == LW - 1 and sides.east)
  end
  for pass = 1, 2 do
    for y = 0, H - 1 do
      for x = 0, W - 1 do
        local c = y * W + x
        local lv = cell[c]
        if lv and (pass == 2) == (yield ~= nil and yield[c] == true) then
          local v = lv * LEVEL
          for j = 0, PER do
            local row = (y * PER + j) * LW + x * PER
            for i = 0, PER do
              local p = row + i
              if pass == 1 then
                if v > h[p] then h[p] = v end
                land[p] = true
              elseif v > h[p] and (not land[p] or seam(x * PER + i, y * PER + j)) then
                h[p] = v
              end
              fixed[p] = true
            end
          end
        end
      end
    end
  end
  if pin then
    for p, v in pairs(pin) do
      h[p] = v
      fixed[p] = true
    end
  end
  local up, down, left, right = {}, {}, {}, {}
  for i = 0, LW - 1 do
    local last = -1
    for j = 0, LH - 1 do
      local p = j * LW + i
      if fixed[p] then last = j else up[p] = last end
    end
    last = LH
    for j = LH - 1, 0, -1 do
      local p = j * LW + i
      if fixed[p] then last = j else down[p] = last end
    end
  end
  for j = 0, LH - 1 do
    local row, last = j * LW, -1
    for i = 0, LW - 1 do
      if fixed[row + i] then last = i else left[row + i] = last end
    end
    last = LW
    for i = LW - 1, 0, -1 do
      if fixed[row + i] then last = i else right[row + i] = last end
    end
  end
  local comp, comps = {}, {}
  for p = 0, LW * LH - 1 do
    if not fixed[p] and not comp[p] then
      local list, lo, hi = { p }, huge, -huge
      comp[p] = true
      local k = 1
      while k <= #list do
        local q = list[k]
        k = k + 1
        local i, j = q % LW, floor(q / LW)
        local around = { i + 1 < LW and q + 1, i > 0 and q - 1, j + 1 < LH and q + LW, j > 0 and q - LW }
        for t = 1, 4 do
          local r = around[t]
          if r then
            if fixed[r] then
              local v = h[r]
              if v < lo then lo = v end
              if v > hi then hi = v end
            elseif not comp[r] then
              comp[r] = true
              list[#list + 1] = r
            end
          end
        end
      end
      comps[#comps + 1] = { list = list, lo = lo, hi = hi }
    end
  end
  for _, c in ipairs(comps) do
    local list = c.list
    if c.hi <= c.lo then
      local v = c.lo == huge and 0 or c.lo
      for k = 1, #list do h[list[k]] = v end
    else
      for k = 1, #list do
        local p = list[k]
        local i, j = p % LW, floor(p / LW)
        local a, b, l, r = up[p], down[p], left[p], right[p]
        local vv, vs, hv, hs
        if a >= 0 and b < LH then
          local ta, tb = h[a * LW + i], h[b * LW + i]
          vv, vs = ta + (tb - ta) * (j - a) / (b - a), b - a
        elseif a >= 0 then vv, vs = h[a * LW + i], 1e6
        elseif b < LH then vv, vs = h[b * LW + i], 1e6 end
        if l >= 0 and r < LW then
          local tl, tr = h[j * LW + l], h[j * LW + r]
          hv, hs = tl + (tr - tl) * (i - l) / (r - l), r - l
        elseif l >= 0 then hv, hs = h[j * LW + l], 1e6
        elseif r < LW then hv, hs = h[j * LW + r], 1e6 end
        if vv and (not hv or vs <= hs) then c[k] = vv
        elseif hv then c[k] = hv
        else c[k] = c.lo end
      end
      for k = 1, #list do h[list[k]] = c[k] c[k] = nil end
      -- 3ds_port/scripts/gen_voxel_relief.py:362
      for _ = 1, Derive.SWEEPS do
        local delta = 0
        for k = 1, #list do
          local p = list[k]
          local i, j = p % LW, floor(p / LW)
          local sum, n = 0, 0
          if i + 1 < LW then sum = sum + h[p + 1] n = n + 1 end
          if i > 0 then sum = sum + h[p - 1] n = n + 1 end
          if j + 1 < LH then sum = sum + h[p + LW] n = n + 1 end
          if j > 0 then sum = sum + h[p - LW] n = n + 1 end
          local v = h[p] + 1.5 * (sum / n - h[p])
          local d = abs(v - h[p])
          if d > delta then delta = d end
          h[p] = v
        end
        if delta < 0.05 then break end
      end
    end
  end
  -- 3ds_port/scripts/gen_voxel_relief.py:378
  for _, mass in ipairs(mounds) do
    local inside = {}
    for _, c in ipairs(mass) do
      local cx, cy = c % W, floor(c / W)
      for j = cy * PER, cy * PER + PER do
        for i = cx * PER, cx * PER + PER do
          local p = j * LW + i
          if not fixed[p] then inside[p] = true end
        end
      end
    end
    local dist, frontier = {}, {}
    for p in pairs(inside) do
      local i, j = p % LW, floor(p / LW)
      local rim = mass.dry and (i == 0 or j == 0 or i == LW - 1 or j == LH - 1)
      if rim then
        dist[p] = 0
        frontier[#frontier + 1] = p
      elseif (i + 1 < LW and fixed[p + 1] and not (soft and soft[p + 1]))
         or (i > 0 and fixed[p - 1] and not (soft and soft[p - 1]))
         or (j + 1 < LH and fixed[p + LW] and not (soft and soft[p + LW]))
         or (j > 0 and fixed[p - LW] and not (soft and soft[p - LW])) then
        dist[p] = 1
        frontier[#frontier + 1] = p
      end
    end
    table.sort(frontier, function(a, b)
      if dist[a] ~= dist[b] then return dist[a] < dist[b] end
      return a < b
    end)
    local k = 1
    while k <= #frontier do
      local p = frontier[k]
      k = k + 1
      local i, j = p % LW, floor(p / LW)
      local around = {}
      if i + 1 < LW then around[#around + 1] = p + 1 end
      if i > 0 then around[#around + 1] = p - 1 end
      if j + 1 < LH then around[#around + 1] = p + LW end
      if j > 0 then around[#around + 1] = p - LW end
      for _, q in ipairs(around) do
        if inside[q] and not dist[q] then
          dist[q] = dist[p] + 1
          frontier[#frontier + 1] = q
        end
      end
    end
    local rise = (mass.dry and snap.outdoor) and DRY_RISE or MOUND
    for p, d in pairs(dist) do h[p] = h[p] + min(MOUND_MAX, d * rise) end
  end
  return h, LW, LH
end

-- 3ds_port/scripts/gen_voxel_relief.py:3025
function Derive.ledgeCells(snap, roles)
  local W, H, R, ww, mids, bits = snap.W, snap.H, snap.R, snap.w, snap.mids, snap.cellBits
  local jump = snap.jump or {}
  local out = {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local d = jump[mids[(y + R) * ww + x + R]]
      if d then out[y * W + x] = d end
    end
  end
  local function blocked(x, y)
    if x < 0 or y < 0 or x >= W or y >= H then return false end
    return floor(byte(bits, y * W + x + 1) / 16) ~= 0
  end
  local function isJump(x, y)
    return x >= 0 and y >= 0 and x < W and y < H and out[y * W + x] ~= nil and roles[y * W + x] == R_LEDGE
  end
  local joins = {}
  for c, dirs in pairs(out) do
    local x, y = c % W, floor(c / W)
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      local n = ny * W + nx
      if not out[n] and blocked(nx, ny) and (isJump(nx - 1, ny) or isJump(nx + 1, ny))
         and (isJump(nx, ny - 1) or isJump(nx, ny + 1)) then
        local list = joins[n] or {}
        joins[n] = list
        for _, dd in ipairs(dirs) do
          local dup = false
          for _, e in ipairs(list) do if e[1] == dd[1] and e[2] == dd[2] then dup = true end end
          if not dup then list[#list + 1] = dd end
        end
      end
    end
  end
  for c, d in pairs(joins) do out[c] = d end
  return out
end

-- 3ds_port/scripts/gen_voxel_relief.py:3157
function Derive.ledgeBerms(snap, roles, h, LW)
  local W, H, R, ww, mids, bits = snap.W, snap.H, snap.R, snap.w, snap.mids, snap.cellBits
  local cells = Derive.ledgeCells(snap, roles)
  if next(cells) == nil then return 0 end
  local function blocked(x, y) return floor(byte(bits, y * W + x + 1) / 16) ~= 0 end
  local function featAt(x, y) return Derive.feature(snap, mids[(y + R) * ww + x + R]) end
  local lip = {}
  local KW = W * 16 + 64
  for c, dirs in pairs(cells) do
    local x, y = c % W, floor(c / W)
    local ground = {}
    local rings = { {}, {} }
    for _, d in ipairs(dirs) do
      rings[1][#rings[1] + 1] = { -d[1], -d[2] }
      rings[1][#rings[1] + 1] = { d[1], d[2] }
    end
    for dx = -1, 1 do for dy = -1, 1 do rings[2][#rings[2] + 1] = { dx, dy } end end
    for _, ring in ipairs(rings) do
      local any = false
      for _, d in ipairs(ring) do
        local nx, ny = x + d[1], y + d[2]
        if nx >= 0 and ny >= 0 and nx < W and ny < H and not cells[ny * W + nx] and not blocked(nx, ny) then
          local f = featAt(nx, ny)
          if f then
            for k = 1, 256 do ground[f.rgb[k]] = true end
            any = true
          end
        end
      end
      if any then break end
    end
    local f = featAt(x, y)
    if f and next(ground) then
      for j = 0, 15 do
        for i = 0, 15 do
          if not ground[f.rgb[j * 16 + i + 1]] then lip[(y * 16 + j + 32) * KW + x * 16 + i + 32] = true end
        end
      end
    end
  end
  local function isLip(px, py) return lip[(py + 32) * KW + px + 32] == true end
  local function run(px, py, dx, dy, limit)
    local n = 0
    limit = limit or 64
    while n < limit and isLip(px + n * dx, py + n * dy) do n = n + 1 end
    return n
  end
  local function lipHeight(f) return LIP * min(f, LIP_WIDTH) / LIP_WIDTH end
  local raised = {}
  for c, dirs in pairs(cells) do
    local x, y = c % W, floor(c / W)
    for j = 0, PER do
      for i = 0, PER do
        local px, py = x * 16 + i * 4, y * 16 + j * 4
        local reads = {}
        for _, d in ipairs(dirs) do
          local dx, dy = d[1], d[2]
          local sx, sy
          if dx == 0 then
            sx = min(max(px, x * 16), x * 16 + 15)
            sy = py - (dy < 0 and 1 or 0)
          else
            sx = px - (dx < 0 and 1 or 0)
            sy = min(max(py, y * 16), y * 16 + 15)
          end
          reads[#reads + 1] = { sx, sy, dx, dy, run(sx, sy, dx, dy), run(sx - dx, sy - dy, -dx, -dy) }
        end
        local allF, front = true, false
        for _, r in ipairs(reads) do
          if r[5] == 0 then allF = false end
          if r[6] > 0 and r[5] == 0 then front = true end
        end
        local best = 0
        if allF then
          best = huge
          for _, r in ipairs(reads) do best = min(best, lipHeight(r[5])) end
        elseif not front then
          for _, r in ipairs(reads) do
            for k = 0, LIP_BACK - 1 do
              if isLip(r[1] + k * r[3], r[2] + k * r[4]) then
                local top = lipHeight(run(r[1] + k * r[3], r[2] + k * r[4], r[3], r[4]))
                best = max(best, top * (1 - k / LIP_BACK))
                break
              end
            end
          end
        end
        local p = (y * PER + j) * LW + x * PER + i
        raised[p] = max(raised[p] or 0, best)
      end
    end
  end
  for p in pairs(raised) do
    local gx, gy = p % LW, floor(p / LW)
    local ok = true
    local xs = { floor((gx - 1) / PER), floor(gx / PER) }
    local ys = { floor((gy - 1) / PER), floor(gy / PER) }
    for _, cx in ipairs(xs) do
      for _, cy in ipairs(ys) do
        if cx >= 0 and cy >= 0 and cx < W and cy < H and not cells[cy * W + cx] then ok = false end
      end
    end
    if not ok then raised[p] = 0 end
  end
  local fall = LIP * 4 / LIP_WIDTH
  local keys = {}
  for p in pairs(raised) do keys[#keys + 1] = p end
  table.sort(keys, function(a, b) return a > b end)
  for _, p in ipairs(keys) do
    local south = raised[p + LW]
    if south and raised[p] > south + fall then raised[p] = south + fall end
  end
  for p, v in pairs(raised) do h[p] = h[p] + v end
  local n = 0
  for _ in pairs(cells) do n = n + 1 end
  return n
end

local store, storeOrder = {}, {}
local revision = nil

function Derive.revision()
  if not revision then
    local src = V.read and (V.read("gen3/Derive.lua") or "") .. (V.read("gen3/frlg_props.lua") or "") or ""
    revision = love.data.encode("string", "hex", love.data.hash("md5", Derive.VERSION .. "|" .. src))
  end
  return revision
end

function Derive.resetCache()
  store, storeOrder = {}, {}
end

function Derive.cached(key)
  if not key then return nil end
  local hit = store[key]
  if hit then return hit end
  local ok, MeshCache = pcall(V.require, "MeshCache")
  if not (ok and MeshCache and MeshCache.available and MeshCache.available()) then return nil end
  local okr, raw
  if V.full and V.full.store then
    okr, raw = true, V.full.store.read("relief", key)
  else
    okr, raw = pcall(MeshCache.read, key)
  end
  if not (okr and type(raw) == "string") then return nil end
  local okd, blob = pcall(love.data.decompress, "string", "zlib", raw)
  if not (okd and type(blob) == "string" and blob:sub(1, 4) == "SV3E") then return nil end
  Derive.remember(key, blob)
  return blob
end

function Derive.remember(key, blob)
  if store[key] then return end
  store[key] = blob
  storeOrder[#storeOrder + 1] = key
  while #storeOrder > 32 do store[table.remove(storeOrder, 1)] = nil end
end

function Derive.save(key, blob)
  if not (key and type(blob) == "string") or store[key] then return end
  Derive.remember(key, blob)
  local ok, MeshCache = pcall(V.require, "MeshCache")
  if ok and MeshCache and MeshCache.available and MeshCache.available() then
    local okc, packed = pcall(love.data.compress, "string", "zlib", blob, 9)
    if okc then pcall(MeshCache.write, key, packed) end
  end
end

function Derive.dryWater(snap)
  local out = {}
  for m, v in pairs(snap.water or {}) do
    local f = Derive.feature(snap, m)
    if not (f and f.shore[1] + f.shore[2] > 2 * SANDY) then out[m] = v end
  end
  return out
end

function Derive.shoreCells(snap, roles, cell, T, F)
  local W, H, R, ww, mids = snap.W, snap.H, snap.R, snap.w, snap.mids
  local out = {}
  local dirs = { { 0, -1, 1, 2 }, { 0, 1, 2, 1 }, { -1, 0, 3, 4 }, { 1, 0, 4, 3 } }
  for c, r in pairs(roles) do
    if r == R_WATER and cell[c] and not (T and T.match[c]) and not F.level[c] then
      local x, y = c % W, floor(c / W)
      local f = Derive.feature(snap, mids[(y + R) * ww + x + R])
      if f then
        for _, d in ipairs(dirs) do
          local nx, ny = x + d[1], y + d[2]
          local n = ny * W + nx
          if nx >= 0 and ny >= 0 and nx < W and ny < H and roles[n] ~= R_WATER and roles[n] ~= R_STAIR
             and ((isRelief(roles[n]) and not cell[n]) or (cell[n] and cell[n] > cell[c])) then
            local near, far = f.shore[d[3]], f.shore[d[4]]
            if near >= SHORE_NEAR and far <= SHORE_FAR and near >= far + 0.2 then
              out[c] = d
              break
            end
          end
        end
      end
    end
  end
  return out
end

local function u16(v) return char(v % 256, floor(v / 256) % 256) end
local function s16(v)
  if v < 0 then v = v + 65536 end
  return u16(v)
end

function Derive.encode(W, H, cellsOut, roles, base)
  local relf = { u16(0), u16(#cellsOut), u16(W + 0x4000), u16(H), u16(0), u16(0), s16(base or 0) }
  for _, c in ipairs(cellsOut) do
    local parts = { char(c[1], c[2]) }
    local g = c[3]
    for i = 1, 25 do parts[i + 1] = s16(g[i]) end
    relf[#relf + 1] = table.concat(parts)
  end
  local relfS = table.concat(relf)
  local roleParts = {}
  for i = 0, W * H - 1 do roleParts[i + 1] = char(roles[i] or 0) end
  local roleS = table.concat(roleParts)
  local function u32(v) return u16(v % 65536) .. u16(floor(v / 65536)) end
  return "SV3E" .. u16(1) .. u16(0) .. u16(W) .. u16(H)
    .. "RELF" .. u32(#relfS) .. relfS
    .. "ROLE" .. u32(#roleS) .. roleS
end

local function rect(spec)
  local x0, y0, x1, y1 = spec:match("^(%d+),(%d+)%-(%d+),(%d+)$")
  if not x0 then
    x0, y0 = spec:match("^(%d+),(%d+)$")
    x1, y1 = x0, y0
  end
  if not x0 then return nil end
  return tonumber(x0), tonumber(y0), tonumber(x1), tonumber(y1)
end

function Derive.fixes(text, W, H)
  local out = { role = {}, level = {}, grid = {}, offset = {}, remove = {}, raise = {}, sea = {} }
  if type(text) ~= "string" then return out end
  for line in text:gmatch("[^\r\n]+") do
    if line:match("^%s*sealift%s*$") then out.sealift = true end
    local op, at, rest = line:match("^%s*(%a+)%s+([%d,%-]+)%s*(.-)%s*$")
    local x0, y0, x1, y1
    if at then x0, y0, x1, y1 = rect(at) end
    if x0 and out[op] then
      local value
      if op == "role" then value = Derive.ROLE[rest]
      elseif op == "level" or op == "offset" or op == "raise" then value = tonumber(rest)
      elseif op == "grid" then
        value = {}
        for v in rest:gmatch("%-?%d+") do value[#value + 1] = tonumber(v) end
        if #value ~= 25 then value = nil end
      else value = true end
      if value ~= nil then
        for y = max(0, min(y0, y1)), min(H - 1, max(y0, y1)) do
          for x = max(0, min(x0, x1)), min(W - 1, max(x0, x1)) do out[op][y * W + x] = value end
        end
      end
    end
  end
  return out
end

function Derive.transferOf(snap)
  local t = snap.transfer
  if not (t and t.blob) then return nil end
  local E3ds = V.gen3("E3ds")
  local P = E3ds.parse(t.blob)
  if not P then return nil end
  local W, H = snap.W, snap.H
  local match, i, on = {}, 0, false
  for run in t.mask:gmatch("%d+") do
    local n = tonumber(run)
    if on then for k = i, i + n - 1 do if k < W * H then match[k] = true end end end
    i, on = i + n, not on
  end
  return { P = P, dx = t.dx, dy = t.dy, match = match, E3ds = E3ds }
end

function Derive.ringLevel(snap, roles, cell)
  local W, H, R, ww = snap.W, snap.H, snap.R or 0, snap.w or snap.W
  local sides, water, mids = snap.sides or {}, snap.water or {}, snap.mids
  if R < 1 or not mids then return 0 end
  local sea
  for i = 0, W * H - 1 do
    if roles[i] == R_WATER and cell[i] and (not sea or cell[i] < sea) then sea = cell[i] end
  end
  local wet, dry = 0, 0
  local function add(x, y, ox, oy)
    local m = mids[(oy + R) * ww + ox + R]
    if m and water[m] then wet = wet + 1 elseif cell[y * W + x] then dry = dry + 1 end
  end
  if not sides.north then for x = 0, W - 1 do add(x, 0, x, -1) end end
  if not sides.south then for x = 0, W - 1 do add(x, H - 1, x, H) end end
  if not sides.west then for y = 0, H - 1 do add(0, y, -1, y) end end
  if not sides.east then for y = 0, H - 1 do add(W - 1, y, W, y) end end
  if not sea or wet <= dry then return 0 end
  return sea
end

local function calibrate(W, H, cell, T, bits)
  local E3ds, P = T.E3ds, T.P
  local abs_, diffs = {}, {}
  for i in pairs(T.match) do
    local g = E3ds.cell(P, i % W + T.dx, floor(i / W) + T.dy)
    local flat = true
    if g then for k = 2, 25 do if g[k] ~= g[1] then flat = false end end end
    if flat then
      local a = floor(((g and g[13] or 0) + P.base) / LEVEL + 0.5)
      abs_[i] = a
      if cell[i] then diffs[#diffs + 1] = a - cell[i] end
    end
  end
  local global = commonest(diffs) or 0
  local comp, shift = {}, {}
  for i = 0, W * H - 1 do
    if cell[i] and not T.match[i] and not comp[i] then
      local list, around, stack = {}, {}, { i }
      comp[i] = true
      while #stack > 0 do
        local c = table.remove(stack)
        list[#list + 1] = c
        local cx, cy = c % W, floor(c / W)
        for _, n in ipairs({ cx + 1 < W and c + 1, cx > 0 and c - 1, cy + 1 < H and c + W, cy > 0 and c - W }) do
          if n and cell[n] then
            if T.match[n] then
              if abs_[n] then around[#around + 1] = abs_[n] - cell[n] end
            elseif not comp[n] and cell[n] == cell[c] then
              comp[n] = true
              stack[#stack + 1] = n
            end
          end
        end
      end
      local o = commonest(around)
      if o then for _, c in ipairs(list) do shift[c] = o end end
    end
  end
  local grew = true
  while grew do
    grew = false
    for i = 0, W * H - 1 do
      if cell[i] and not T.match[i] and shift[i] == nil then
        local cx, cy = i % W, floor(i / W)
        local votes = {}
        for _, n in ipairs({ cx + 1 < W and i + 1, cx > 0 and i - 1, cy + 1 < H and i + W, cy > 0 and i - W }) do
          if n and shift[n] ~= nil then votes[#votes + 1] = shift[n] end
        end
        if #votes > 0 then shift[i], grew = commonest(votes), true end
      end
    end
  end
  for i = 0, W * H - 1 do
    if cell[i] and not T.match[i] then cell[i] = cell[i] + (shift[i] or global) end
  end
  for i in pairs(T.match) do cell[i] = abs_[i] end
  local function elev(i)
    local b = bits:byte(i + 1) or 16
    if b >= 16 or b % 16 == 0 or b % 16 == 15 then return nil end
    return b % 16
  end
  local stack, seen = {}, {}
  for i in pairs(T.match) do
    if abs_[i] and elev(i) then stack[#stack + 1], seen[i] = i, true end
  end
  while #stack > 0 do
    local c = table.remove(stack)
    local cx, cy = c % W, floor(c / W)
    for _, n in ipairs({ cx + 1 < W and c + 1, cx > 0 and c - 1, cy + 1 < H and c + W, cy > 0 and c - W }) do
      if n and not seen[n] and not T.match[n] and cell[n] and elev(n) == elev(c) then
        seen[n], cell[n] = true, cell[c]
        stack[#stack + 1] = n
      end
    end
  end
end

local LADDER_FACE, LADDER_RISE = { 24, 24, 16, 8, 0 }, 8

-- src/metatile_behavior.c:186
function Derive.ladderFaces(snap, cell, h, LW, F)
  local ladder = snap.ladder
  if not ladder then return end
  local W, H, R, ww, mids, bits = snap.W, snap.H, snap.R, snap.w, snap.mids, snap.cellBits
  local sides = snap.sides or {}
  local function rock(x, y)
    if y < 0 then return not sides.north end
    if y >= H then return not sides.south end
    if x < 0 then return not sides.west end
    if x >= W then return not sides.east end
    return floor(byte(bits, y * W + x + 1) / 16) ~= 0 and cell[y * W + x] == nil
  end
  for y = 1, H - 1 do
    for x = 0, W - 1 do
      local c, n = y * W + x, (y - 1) * W + x
      local m = mids[(y + R) * ww + x + R]
      if m and ladder[m] and cell[c] and floor(byte(bits, c + 1) / 16) == 0 and rock(x, y - 1)
          and not (F.grid[n] or F.offset[n] or F.remove[n]) then
        local f, p0 = cell[c] * LEVEL, (y - 1) * PER * LW + x * PER
        local rise, sink = -huge, huge
        for j = 0, PER do
          for k = 0, PER do
            local d = h[p0 + j * LW + k] - f
            if d > rise then rise = d end
            if d < sink then sink = d end
          end
        end
        local face = rise >= LADDER_RISE
        if face or sink > -LADDER_RISE then
          for j = 0, PER do
            for k = 0, PER do
              local free = true
              for cy = j == 0 and y - 2 or y - 1, j == PER and y or y - 1 do
                for cx = k == 0 and x - 1 or x, k == PER and x + 1 or x do
                  if not (cx == x and (cy == y - 1 or cy == y)) and not rock(cx, cy) then free = false end
                end
              end
              if free then h[p0 + j * LW + k] = f + (face and LADDER_FACE[j + 1] or 0) end
            end
          end
        end
      end
    end
  end
end

function Derive.build(snap)
  local W, H = snap.W, snap.H
  if not (snap.cellBits and #snap.cellBits >= W * H and W < 256 and H < 256) then return nil end
  local T = Derive.transferOf(snap)
  local F = Derive.fixes(snap.fixes, W, H)
  local roles = Derive.roles(snap)
  if T and T.P.roleAt then
    for i in pairs(T.match) do roles[i] = T.E3ds.role(T.P, i % W + T.dx, floor(i / W) + T.dy) end
  end
  for i, r in pairs(F.role) do roles[i] = r end
  local cell, _, mounds, falls, seas = Derive.levels(snap, roles)
  local pin = {}
  if T then
    calibrate(W, H, cell, T, snap.cellBits)
    local keep = {}
    for _, mass in ipairs(mounds) do
      local all = true
      for _, c in ipairs(mass) do if not T.match[c] then all = false break end end
      if not all then keep[#keep + 1] = mass end
    end
    mounds = keep
    for i in pairs(T.match) do
      local x, y = i % W, floor(i / W)
      local g = T.E3ds.cell(T.P, x + T.dx, y + T.dy)
      for j = 0, PER do
        for k = 0, PER do pin[(y * PER + j) * (W * PER + 1) + x * PER + k] = (g and g[j * 5 + k + 1] or 0) + T.P.base end
      end
    end
  end
  for i, v in pairs(F.raise) do if cell[i] then cell[i] = cell[i] + v end end
  local yield = {}
  for i, v in pairs(F.level) do
    cell[i] = v
    if roles[i] == R_CLIFF or roles[i] == R_SHELF then yield[i] = true end
  end
  if F.sealift and not T then
    local lift, low = {}, nil
    for _, body in ipairs(seas) do
      if body.linked then
        for _, c in ipairs(body) do
          lift[c] = true
          if not low or cell[c] < low then low = cell[c] end
        end
      end
    end
    for i, v in pairs(F.level) do
      if low and v <= low then lift[i] = true end
    end
    for c in pairs(lift) do cell[c] = cell[c] + SEA_LIFT / LEVEL end
  end
  local shore = Derive.shoreCells(snap, roles, cell, T, F)
  for _, run in ipairs(falls) do
    local x, a, b = run.x, run.a, run.b
    local up = run.uc and cell[run.uc] or cell[a * W + x]
    local down = run.dc and cell[run.dc] or (up and up - (run.up - run.down))
    if up and down and up <= down then up = down + 1 end
    local span = (b - a + 1) * PER
    for y = a, b do
      local c = y * W + x
      shore[c] = nil
      if up and down and not (T and T.match[c]) and not F.level[c] and not F.grid[c] then
        cell[c] = up
        for j = 0, PER do
          local v = up * LEVEL - (up - down) * LEVEL * ((y - a) * PER + j) / span
          for k = 0, PER do pin[(y * PER + j) * (W * PER + 1) + x * PER + k] = v end
        end
      end
    end
  end
  for c, d in pairs(shore) do
    local x, y, v = c % W, floor(c / W), cell[c] * LEVEL
    for q = 0, (PER + 1) * (PER / 2 + 1) - 1 do
      local k, t = q % (PER + 1), floor(q / (PER + 1))
      local i = d[1] ~= 0 and (d[1] < 0 and PER - t or t) or k
      local j = d[2] ~= 0 and (d[2] < 0 and PER - t or t) or k
      local open = true
      if k == 0 or k == PER then
        local s2 = k == 0 and -1 or 1
        local sx, sy = x + (d[1] == 0 and s2 or 0), y + (d[2] == 0 and s2 or 0)
        local n = sy * W + sx
        open = sx < 0 or sy < 0 or sx >= W or sy >= H or roles[n] == R_WATER or shore[n] ~= nil
      end
      if open then pin[(y * PER + j) * (W * PER + 1) + x * PER + i] = v end
    end
  end
  for i, g in pairs(F.grid) do
    local x, y = i % W, floor(i / W)
    for j = 0, PER do
      for k = 0, PER do pin[(y * PER + j) * (W * PER + 1) + x * PER + k] = g[j * 5 + k + 1] end
    end
  end
  for c in pairs(shore) do cell[c], roles[c] = nil, R_CLIFF end
  local function rock(x, y)
    if x < 0 or y < 0 or x >= W or y >= H then return false end
    local r = roles[y * W + x]
    return (r == R_CLIFF or r == R_SHELF) and cell[y * W + x] == nil
  end
  local soft, LW0 = {}, W * PER + 1
  for c, v in pairs(cell) do
    local x, y = c % W, floor(c / W)
    if v and roles[c] ~= R_WATER and rock(x, y - 1) and rock(x - 1, y) and rock(x + 1, y) then
      for k = 0, PER do
        soft[(y * PER) * LW0 + x * PER + k] = true
        soft[(y * PER + k) * LW0 + x * PER] = true
        soft[(y * PER + k) * LW0 + x * PER + PER] = true
      end
    end
  end
  local h, LW = Derive.lattice(snap, cell, mounds, pin, soft, yield)
  Derive.ledgeBerms(snap, roles, h, LW)
  for p, v in pairs(pin) do h[p] = v end
  Derive.ladderFaces(snap, cell, h, LW, F)
  for i, o in pairs(F.offset) do
    local x, y = i % W, floor(i / W)
    for j = 0, PER do
      for k = 0, PER do
        local p = (y * PER + j) * LW + x * PER + k
        h[p] = h[p] + o
      end
    end
  end
  for i in pairs(F.remove) do
    local x, y = i % W, floor(i / W)
    for j = 0, PER do
      for k = 0, PER do h[(y * PER + j) * LW + x * PER + k] = 0 end
    end
  end
  local base = (not T and Derive.ringLevel(snap, roles, cell) or 0) * LEVEL
  local out = {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local g, any = {}, false
      local c = y * W + x
      local top = roles[c] == R_WATER and cell[c] and not (T and T.match[c]) and cell[c] * LEVEL or huge
      for j = 0, PER do
        local row = (y * PER + j) * LW + x * PER
        for i = 0, PER do
          local v = min(h[row + i], top) - base
          g[j * 5 + i + 1] = floor(v + 0.5)
          if abs(v) > 0.25 then any = true end
        end
      end
      if T and T.match[c] and not (F.grid[c] or F.offset[c] or F.remove[c]) then
        local src = T.E3ds.cell(T.P, x + T.dx, y + T.dy)
        any = false
        for k = 1, 25 do
          g[k] = (src and src[k] or 0) + T.P.base - base
          if g[k] ~= 0 then any = true end
        end
      end
      if any then out[#out + 1] = { x, y, g } end
    end
  end
  local dry = 0
  for _, m in ipairs(mounds) do if m.dry then dry = dry + 1 end end
  return Derive.encode(W, H, out, roles, base), { cells = #out, roles = roles, levels = cell, mounds = #mounds, dry = dry }
end

local grids = setmetatable({}, { __mode = "k" })

function Derive.grid(snap)
  if not snap then return nil end
  local g = grids[snap]
  if g ~= nil then return g or nil end
  g = false
  local W, H = snap.W, snap.H
  if snap.cellBits and #snap.cellBits >= W * H then
    local roles = Derive.roles(snap)
    local cell = Derive.levels(snap, roles)
    g = {
      W = W, H = H,
      role = function(x, y)
        if x < 0 or y < 0 or x >= W or y >= H then return nil end
        return roles[y * W + x]
      end,
      level = function(x, y)
        if x < 0 or y < 0 or x >= W or y >= H then return nil end
        return cell[y * W + x]
      end,
    }
  end
  grids[snap] = g
  return g or nil
end

return Derive
