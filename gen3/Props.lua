local V = ...

local Props = {}

local floor = math.floor

Props.DIM = 128
Props.FOOT = 0.66
Props.SMALL_FORWARD = 0.825
Props.BUSH_FORWARD = 0.5
Props.COLUMNS = 8
Props.SMALL, Props.SMALL_Y, Props.SMALL_GROUND_Y, Props.GROUND_Y = 4, 48, 80, 96

local loaded = nil
local function data()
  if loaded == nil then
    local ok, d = pcall(V.gen3, "frlg_props")
    loaded = (ok and type(d) == "table" and d.sets) and d or false
  end
  return loaded or nil
end
Props.data = data

local pairSec = {}

function Props.resolve(layoutKey, pair)
  local D = data()
  if not D then return nil end
  local sec = (layoutKey and D.layouts[layoutKey]) or (pair and pairSec[pair]) or nil
  if sec and pair then pairSec[pair] = sec end
  return sec
end

function Props.secondaryOf(pair) return pair and pairSec[pair] or nil end

function Props.set(sec)
  local D = data()
  return D and sec and D.sets[sec] or nil
end

local function sorted(t)
  local list = {}
  for k in pairs(t or {}) do list[#list + 1] = k end
  table.sort(list)
  return list
end

local layouts = setmetatable({}, { __mode = "k" })
local function layoutOf(S)
  local hit = layouts[S]
  if hit then return hit end
  hit = { cols = {}, groups = {}, smalls = {} }
  local x, right = 0, Props.COLUMNS * 16
  local names = {}
  for _, name in ipairs(sorted(S.groups)) do if not S.groups[name].fringe then names[#names + 1] = name end end
  for _, name in ipairs(sorted(S.groups)) do if S.groups[name].fringe then names[#names + 1] = name end end
  for _, name in ipairs(names) do
    local g = S.groups[name]
    local w = #g.body
    if x + w * 16 > right then break end
    local at = x
    if g.fringe then
      right = right - w * 16
      at = right
    end
    local tip = g.tip ~= nil
    local list = {}
    for col = 0, w - 1 do
      if col % 2 == 1 then
        list[col] = list[col - 1]
      else
        list[col] = { crownX = at + col * 16, crownY = tip and 0 or 16, rowPx = g.fringe and 32 or (tip and 24 or 16),
          groundX = at + col * 16, groundY = Props.GROUND_Y, foot = Props.FOOT }
      end
    end
    hit.cols[name] = list
    hit.groups[#hit.groups + 1] = { name = name, x = at, g = g }
    if not g.fringe then x = x + w * 16 end
  end
  for k, m in ipairs(sorted(S.smalls)) do
    if k > Props.COLUMNS then break end
    hit.smalls[m] = (k - 1) * 16
  end
  layouts[S] = hit
  return hit
end
Props.layoutOf = layoutOf

function Props.treeTable(snap)
  if not snap or snap.indoor or snap.rse == true then return nil end
  local S = Props.set(snap.frlgProps)
  if not S then return nil end
  local Lay = layoutOf(S)
  local order = sorted(S.tufts)
  local index = {}
  for i, m in ipairs(order) do index[m] = i end
  local lowers = {}
  for _, m in ipairs(S.lowers or {}) do lowers[m] = true end
  return {
    lower = function(m) return lowers[m] == true end,
    part = function(m)
      if Lay.smalls[m] then return Props.SMALL end
      local p = S.parts[m]
      if not (p and Lay.cols[p[1]]) then return -1 end
      return p[3] * 2 + p[2] % 2
    end,
    ground = function(m) return S.tips[m] or m end,
    tuft = function(m)
      local i = index[m]
      if not i then return nil end
      return i, S.tufts[m][2]
    end,
    tuftMids = function()
      local out = {}
      for i, m in ipairs(order) do out[i] = m end
      return out
    end,
    tuftArt = function(i)
      local m = order[i]
      return m, m and S.tufts[m][2]
    end,
    large = function(m)
      local p = S.parts[m]
      return Lay.cols[p[1]][p[2]], false
    end,
    small = function(m)
      local x = Lay.smalls[m] or 0
      local sm = S.smalls[m]
      local forward = (sm and sm[1] == 0) and Props.BUSH_FORWARD or Props.SMALL_FORWARD
      return x, Props.SMALL_Y, x, Props.SMALL_GROUND_Y, forward
    end,
  }
end

local function texel(ts, mid, x, y)
  local slot = ts.midToSlot[mid]
  if not slot then return nil end
  local sx, sy = (slot % ts.cols) * 16 + x, floor(slot / ts.cols) * 16 + y
  local over = ts.overImageData
  if over then
    local r, g, b, a = over:getPixel(sx, sy)
    if a > 0 then return r, g, b end
  end
  local r, g, b = ts.imageData:getPixel(sx, sy)
  return r, g, b
end

local function overTexel(ts, mid, x, y)
  local slot = ts.midToSlot[mid]
  local over = ts.overImageData
  if not (slot and over) then return nil end
  local r, g, b, a = over:getPixel((slot % ts.cols) * 16 + x, floor(slot / ts.cols) * 16 + y)
  if a > 0 then return r, g, b end
  return nil
end

local function overCount(ts, mid)
  local n = 0
  for y = 0, 15 do
    for x = 0, 15 do
      if overTexel(ts, mid, x, y) then n = n + 1 end
    end
  end
  return n
end

local function colourKey(r, g, b)
  return floor(r * 255 + 0.5) * 65536 + floor(g * 255 + 0.5) * 256 + floor(b * 255 + 0.5)
end

local function colours(ts, mid, set, y0, y1)
  set = set or {}
  for y = y0 or 0, y1 or 15 do
    for x = 0, 15 do
      local r, g, b = texel(ts, mid, x, y)
      if r then set[colourKey(r, g, b)] = true end
    end
  end
  return set
end

local DX = { -1, 1, 0, 0 }
local DY = { 0, 0, -1, 1 }
local NX = { 0, 0, -1, 1 }
local NY = { 1, -1, 0, 0 }

local function clearFlood(w, h, isGround)
  local clear, stack, n = {}, {}, 0
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if (x == 0 or y == 0 or x == w - 1 or y == h - 1) and isGround(x, y) then
        clear[y * w + x] = true
        n = n + 1
        stack[n] = y * w + x
      end
    end
  end
  while n > 0 do
    local p = stack[n]
    n = n - 1
    local x, y = p % w, floor(p / w)
    for d = 1, 4 do
      local nx, ny = x + DX[d], y + DY[d]
      local q = ny * w + nx
      if nx >= 0 and ny >= 0 and nx < w and ny < h and not clear[q] and isGround(nx, ny) then
        clear[q] = true
        n = n + 1
        stack[n] = q
      end
    end
  end
  return clear
end
Props.clearFlood = clearFlood

local function dropSpecks(clear, w, h, limit, y0)
  local seen, comp, stack = {}, {}, {}
  for p0 = 0, w * h - 1 do
    if not clear[p0] and not seen[p0] then
      comp[1], stack[1] = p0, p0
      local nc, n = 1, 1
      seen[p0] = true
      while n > 0 do
        local p = stack[n]
        n = n - 1
        local x, y = p % w, floor(p / w)
        for d = 1, 4 do
          local nx, ny = x + DX[d], y + DY[d]
          local q = ny * w + nx
          if nx >= 0 and ny >= 0 and nx < w and ny < h and not clear[q] and not seen[q] then
            seen[q] = true
            nc = nc + 1
            comp[nc] = q
            n = n + 1
            stack[n] = q
          end
        end
      end
      if nc <= limit and floor(p0 / w) >= y0 then
        for i = 1, nc do clear[comp[i]] = true end
      end
    end
  end
end

local function cutout(ts, out, ox, oy, w, h, at, ground, speckY)
  local clear = clearFlood(w, h, function(x, y)
    local r, g, b = at(x, y)
    return r == nil or ground[colourKey(r, g, b)] == true
  end)
  if speckY then dropSpecks(clear, w, h, 4, speckY) end
  local any = false
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if not clear[y * w + x] then
        local r, g, b = at(x, y)
        if r then
          out:setPixel(ox + x, oy + y, r, g, b, 1)
          any = true
        end
      end
    end
  end
  return any, clear
end

local function decals(ts, out, e, w, top, at, clear)
  local g = e.g
  local soil = colours(ts, g.ground)
  for row = 0, 1 do
    local y0 = top + row * 16
    local count, order = {}, {}
    for y = y0, y0 + 15 do
      for x = 0, w - 1 do
        if clear[y * w + x] then
          local r, gg, b = at(x, y)
          local k = r and colourKey(r, gg, b)
          if k and not soil[k] then
            if not count[k] then
              count[k] = { 0, r, gg, b }
              order[#order + 1] = k
            end
            count[k][1] = count[k][1] + 1
          end
        end
      end
    end
    table.sort(order, function(a, b)
      if count[a][1] ~= count[b][1] then return count[a][1] > count[b][1] end
      return a < b
    end)
    local A = count[order[1]]
    local B = count[order[2]] or A
    for y = 0, 15 do
      for x = 0, w - 1 do
        local r, gg, b
        if clear[(y0 + y) * w + x] then
          r, gg, b = at(x, y0 + y)
        elseif A then
          local s = (x + 2 * y) % 4 == 0 and B or A
          r, gg, b = s[2], s[3], s[4]
        end
        if not r then r, gg, b = texel(ts, g.ground, x % 16, y) end
        if r then out:setPixel(e.x + x, Props.GROUND_Y + row * 16 + y, r, gg, b, 1) end
      end
    end
  end
end

local function paint(ts, out, ox, oy, mid)
  for y = 0, 15 do
    for x = 0, 15 do
      local r, g, b = texel(ts, mid, x, y)
      if r then out:setPixel(ox + x, oy + y, r, g, b, 1) end
    end
  end
end

function Props.treeImage(ts)
  if not (ts and ts.imageData and ts.midToSlot and love and love.image) then return nil end
  local S = Props.set(Props.secondaryOf(ts.pair))
  if not S then return nil end
  local Lay = layoutOf(S)
  local out = love.image.newImageData(Props.DIM, Props.DIM)
  local any = false
  for _, e in ipairs(Lay.groups) do
    local g = e.g
    local rows = {}
    if g.fringe then rows[#rows + 1] = g.fringe end
    if g.tip then rows[#rows + 1] = g.tip end
    rows[#rows + 1] = g.body
    rows[#rows + 1] = g.base
    local w, h = #g.body * 16, #rows * 16
    local top = (#rows - 2) * 16
    local tipRow = g.fringe and 1 or 0
    local ground = colours(ts, g.ground)
    if g.tip then for _, m in ipairs(g.base) do colours(ts, m, ground, g.shade or 14, 15) end end
    local upper = {}
    for col, m in ipairs(g.tip or {}) do upper[col] = overCount(ts, m) end
    local pal
    if g.tip then
      pal = colours(ts, g.ground)
      for col, m in ipairs(g.tip) do
        for y = 0, 15 do
          for x = 0, 15 do
            local r, gg, b
            if upper[col] >= 24 then r, gg, b = overTexel(ts, m, x, y) else r, gg, b = texel(ts, m, x, y) end
            if r then pal[colourKey(r, gg, b)] = true end
          end
        end
      end
      for _, m in ipairs(g.base) do colours(ts, m, pal) end
    end
    local function at(x, y)
      local r0 = floor(y / 16)
      local m = rows[r0 + 1][floor(x / 16) + 1]
      if g.fringe and r0 == 0 then return overTexel(ts, m, x % 16, y % 16) end
      local n = g.tip and r0 == tipRow and upper[floor(x / 16) + 1] or 0
      if n >= 24 then return overTexel(ts, m, x % 16, y % 16) end
      if n > 0 then return nil end
      local r, gg, b = texel(ts, m, x % 16, y % 16)
      if pal and y < top + 16 and r and not pal[colourKey(r, gg, b)] then return nil end
      return r, gg, b
    end
    local cut, clear = cutout(ts, out, e.x, g.fringe and 0 or 48 - h, w, h, at, ground, h - 16)
    if cut then any = true end
    decals(ts, out, e, w, top, at, clear)
  end
  local lowered = {}
  for _, m in ipairs(S.lowers or {}) do lowered[m] = true end
  for m, x in pairs(Lay.smalls) do
    local sm = S.smalls[m]
    local tip, gm = sm[1] ~= 0 and sm[1] or nil, sm[2]
    local ground = colours(ts, gm)
    local function at(xx, y)
      if y < 16 then
        if not tip then return nil end
        if lowered[tip] then return overTexel(ts, tip, xx, y) end
        return texel(ts, tip, xx, y)
      end
      return texel(ts, m, xx, y - 16)
    end
    if cutout(ts, out, x, Props.SMALL_Y, 16, 32, at, ground) then any = true end
    paint(ts, out, x, Props.SMALL_GROUND_Y, gm)
  end
  if not any then
    out:release()
    return nil
  end
  return out
end

local function artPixels(art, midToSlot)
  local byte = string.byte
  local idx, over = art.idx, art.over
  local count = byte(idx, 7) + byte(idx, 8) * 256
  local base = 13 + count * 2
  local ocount = over and (byte(over, 7) + byte(over, 8) * 256) or 0
  local obase = over and (13 + ocount * 2) or 0
  local memo = {}
  return function(mid)
    local hit = memo[mid]
    if hit ~= nil then return hit or nil end
    local slot = midToSlot[mid]
    if not slot or slot >= count then
      memo[mid] = false
      return nil
    end
    hit = {}
    for p = 0, 255 do
      local b = over and slot < ocount and byte(over, obase + slot * 256 + p) or 0
      if not b or b % 16 == 0 then b = byte(idx, base + slot * 256 + p) end
      local pal = art.bgr[floor(b / 16)]
      hit[p] = pal and pal[b % 16] or 0
    end
    memo[mid] = hit
    return hit
  end
end

local function standing(pix, mid, groundMid, extra)
  local px, gp = pix(mid), pix(groundMid)
  if not (px and gp) then return nil end
  local ground = {}
  for p = 0, 255 do ground[gp[p]] = true end
  for _, e in ipairs(extra or {}) do
    local ep = pix(e)
    if ep then for p = 0, 255 do ground[ep[p]] = true end end
  end
  local clear = clearFlood(16, 16, function(x, y) return ground[px[y * 16 + x]] == true end)
  local set = {}
  for p = 0, 255 do
    if not clear[p] then set[p] = true end
  end
  return set
end

local function coarse(rows)
  if not rows then return nil end
  local out = {}
  for by = 0, 7 do
    local r = 0
    for bx = 0, 7 do
      local on = false
      for dy = 1, 2 do
        local v = floor(rows[by * 2 + dy] / 2 ^ (bx * 2)) % 4
        if v ~= 0 then on = true end
      end
      if on then r = r + 3 * 2 ^ (bx * 2) end
    end
    out[by * 2 + 1], out[by * 2 + 2] = r, r
  end
  return out
end
Props.coarse = coarse
Props.STATUE_DEPTH = 14
Props.THICK = { sign = 2, mailbox = 10 }
Props.INSET = 2
Props.FIGURE_MATCH = 128
Props.SOLID = { statue = Props.STATUE_DEPTH, bust = Props.STATUE_DEPTH, tower = 12 }
local SOLID = Props.SOLID

local wetPairs = {}
-- pokefirered/src/tileset_anims.c:213
local function animWet(pair)
  if not pair then return nil end
  local hit = wetPairs[pair]
  if hit then return hit end
  local cache = require("src.core.game3.tileset_native")._cache
  local Extract = require("src.import.gba.extract_island1")
  local root = (Extract.NATIVE_ROOT or (Extract.CACHE_ROOT .. "/native")) .. "/" .. pair
  local src = cache and cache:read(root .. "/anim_manifest.lua")
  if not src then error("supervoxel69: missing " .. root .. "/anim_manifest.lua", 0) end
  local man = assert(load(src, "@anim_manifest.lua", "t", {}))()
  local bank = type(man) == "table" and man.water
  if not bank then
    hit = {}
    wetPairs[pair] = hit
    return hit
  end
  local frames, n = bank.frames or 0, bank.mids and #bank.mids or 0
  local rgba = cache:read(root .. "/anim_water.rgba")
  if not rgba or #rgba < n * frames * 1024 then error("supervoxel69: missing or short " .. root .. "/anim_water.rgba", 0) end
  local byte, mids = string.byte, {}
  for i, mid in ipairs(bank.mids) do mids[mid] = i - 1 end
  hit = setmetatable({}, { __index = function(t, mid)
    local mi = mids[mid]
    local set = false
    if mi then
      set = {}
      for f = 0, frames - 1 do
        local off = (f * n + mi) * 1024
        for p = 0, 255 do
          local r, _, b = byte(rgba, off + p * 4 + 1, off + p * 4 + 3)
          if floor(b / 8) - floor(r / 8) >= 6 then set[p] = true end
        end
      end
    end
    t[mid] = set
    return set
  end })
  wetPairs[pair] = hit
  return hit
end
Props.animWet = animWet

Props.MEMO_SETS = 4
local memoSets, memoOrder = {}, {}

local function memoFor(snap, art, wet)
  local fresh = { pix = artPixels(art, snap.midToSlot), masks = {}, rocks = {}, figures = {}, domes = {}, heads = {},
    arms = {} }
  if not art.hash then return fresh end
  local key = art.hash .. "|" .. tostring(snap.frlgProps) .. "|" .. (wet and tostring(snap.pair) or "-")
  local hit = memoSets[key]
  if hit and hit.midToSlot == snap.midToSlot and hit.idx == art.idx and hit.over == art.over then return hit end
  fresh.midToSlot, fresh.idx, fresh.over = snap.midToSlot, art.idx, art.over
  if not hit then
    memoOrder[#memoOrder + 1] = key
    while #memoOrder > Props.MEMO_SETS do
      memoSets[table.remove(memoOrder, 1)] = nil
    end
  end
  memoSets[key] = fresh
  return fresh
end

function Props.signs(snap, L, art)
  local S = Props.set(snap.frlgProps)
  if not (S and art and art.idx and snap.midToSlot) then return nil, "" end
  local wet = animWet(snap.pair)
  local memo = memoFor(snap, art, wet)
  local Signs = V.gen3("Signs")
  local W, H = L.trueWidth or L.width, L.trueHeight or L.height
  local function mt(x, y)
    if x < 0 or y < 0 or x >= W or y >= H then return nil end
    return L:cellAt(x, y).mid % 1024
  end
  local pix = memo.pix
  local okP, Perm = pcall(require, "src.core.CollPermissions")
  local function clean(x, y)
    local m = mt(x, y)
    if not m or not S.floors[m] then return nil end
    local c = L:cellAt(x, y)
    if okP and (Perm.of(c.coll) == Perm.WALL or Perm.isLedge(c.coll)) then return nil end
    return m
  end
  local out, sig, n = {}, {}, 0
  local masks = memo.masks
  local Models = snap.models and V.gen3("Models") or nil
  local function modelled(x, y)
    return Models ~= nil and Models.cellAt(snap.modelKey, x, y, snap)
  end
  local ex = {}
  local function extrasKey(x, y, ground)
    local k = 0
    for d = 1, 4 do
      local e = clean(x + NX[d], y + NY[d])
      if e and e ~= ground then
        local i = k
        while i > 0 and ex[i] > e do
          ex[i + 1] = ex[i]
          i = i - 1
        end
        ex[i + 1] = e
        k = k + 1
      end
    end
    return table.concat(ex, ",", 1, k), k
  end
  local function extrasList(k)
    local list = {}
    for i = 1, k do list[i] = ex[i] end
    return list
  end
  local sk, sc = {}, {}
  local palOf = {}
  local function looksLike(g, m)
    local gp, mp = pix(g), pix(m)
    if not gp then return true end
    if not mp then return false end
    local cols = palOf[g]
    if not cols then
      cols = {}
      for p = 0, 255 do cols[gp[p]] = true end
      palOf[g] = cols
    end
    local hit = 0
    for p = 0, 255 do if cols[mp[p]] then hit = hit + 1 end end
    return hit >= 128
  end
  local function propMid(m)
    return S.posts[m] or S.fences[m] or S.lumps[m] or S.parts[m] or S.heads[m] or S.tips[m] or S.smalls[m]
  end
  local ORDER = { 4, 3, 1, 2 }
  local function deckMid(m)
    return m ~= nil and not (snap.water and snap.water[m]) and not propMid(m)
  end
  local function deckAt(x, y)
    local m = mt(x, y)
    if not deckMid(m) then return nil end
    local c = L:cellAt(x, y)
    if okP and (Perm.of(c.coll) == Perm.WALL or Perm.isLedge(c.coll)) then return nil end
    return m
  end
  local function deckSoil(x, y, g)
    local seen, count, n = {}, {}, 0
    for _, d in ipairs(ORDER) do
      local nx, ny = x + NX[d], y + NY[d]
      local m = mt(nx, ny)
      if m then
        if looksLike(g, m) then return g end
        if deckAt(nx, ny) then
          if not count[m] then
            n = n + 1
            seen[n], count[m] = m, 0
          end
          count[m] = count[m] + 1
        end
      end
    end
    local votes, pick = {}, nil
    for dx = -1, 1, 2 do
      for dy = -1, 1, 2 do
        local h, v, c = deckAt(x + dx, y), deckAt(x, y + dy), deckAt(x + dx, y + dy)
        if h and v and c then
          local p = h + v - c
          votes[p] = (votes[p] or 0) + 1
          if votes[p] == 2 then pick = pick == nil and p or false end
        end
      end
    end
    if pick and pick >= 0 and deckMid(pick) and pix(pick) then return pick end
    local best, top = g, 0
    for i = 1, n do
      if count[seen[i]] > top then best, top = seen[i], count[seen[i]] end
    end
    return best
  end
  local function soilAt(x, y, g)
    local best, top, k = g, 0, 0
    for d = 1, 4 do
      local e = clean(x + NX[d], y + NY[d])
      if e == g then return g end
      if e and not S.tufts[e] then
        local j = 1
        while j <= k and sk[j] ~= e do j = j + 1 end
        if j > k then
          k = j
          sk[j], sc[j] = e, 0
        end
        sc[j] = sc[j] + 1
        if sc[j] > top then best, top = e, sc[j] end
      end
    end
    if top >= 3 then return best end
    return deckSoil(x, y, g)
  end
  local heads = memo.heads
  local function headAt(x, y, below, bare)
    local hm = mt(x, y)
    if not (hm and S.heads[hm]) then return nil end
    local g = S.heads[hm]
    local key, k = "", 0
    if not bare then key, k = extrasKey(x, y, g) end
    key = hm .. ":" .. g .. ":" .. key
    local byBelow = heads[below]
    if not byBelow then
      byBelow = {}
      heads[below] = byBelow
    end
    local mask = byBelow[key]
    if mask == nil then
      local hs = standing(pix, hm, g, k > 0 and extrasList(k) or nil)
      mask = hs and Signs.connectedHead(hs, below, 16, 256) or false
      byBelow[key] = mask
    end
    if not mask then return nil end
    return mask, g
  end
  local Fences = V.gen3("Fences")
  local D = data()
  local junctions = S == D.sets.cerulean_city and {
    [0x135] = { "metal", "NES", 4, S.posts[0x135][2], fixed = true },
    [0x136] = { "metal", "NSW", 12, S.posts[0x136][2], fixed = true },
  }
  local function fenceAt(x, y)
    local m = mt(x, y)
    local f = m and (S.fences[m] or junctions and junctions[m])
    if not f or (Models ~= nil and Models.solidAt(snap.modelKey, x, y, snap)) then return nil end
    return f
  end
  local cycling = snap.mapId == "FR_ROUTE_17"
  local function joinAt(x, y)
    local north = y == -1 and (junctions or cycling or snap.mapId == "FR_ROUTE_18" and (x == 7 or x == 17))
    local south = y == H and (junctions or cycling or snap.mapId == "FR_ROUTE_16")
    if north or south then
      local edge = fenceAt(x, y == -1 and 0 or H - 1)
      if edge and edge[2] == "NS" then return edge end
    end
    local f = fenceAt(x, y)
    if f then return f end
    local m = mt(x, y)
    local j = m and S.joins and S.joins[m]
    return j and { "", j } or nil
  end
  local Lumps = V.gen3("Lumps")
  local rocks = memo.rocks
  local function rockAt(x, y)
    local m = mt(x, y)
    local l = m and S.lumps[m]
    if not l or modelled(x, y) then return nil end
    local ek, k = extrasKey(x, y, l[2])
    local key = m .. ":" .. l[2] .. ":" .. ek
    local set = rocks[key]
    if set == nil then
      set = standing(pix, m, l[2], extrasList(k)) or false
      local own = pix(m)
      if set and own and D.lumps[l[1]][4] == 1 then
        local lap = wet and wet[m]
        for p in pairs(set) do
          local c = own[p]
          if floor(c / 1024) % 32 - c % 32 >= 6 or (lap and lap[p]) then set[p] = nil end
        end
      end
      rocks[key] = set
    end
    return set or nil, l
  end
  local figures = memo.figures
  local function figureMask(hm)
    local hit = figures[hm]
    if hit ~= nil then return hit or nil end
    local own = pix(hm)
    local same = {}
    if own then
      for h2 in pairs(S.heads) do
        local other = h2 ~= hm and pix(h2)
        if other then
          local eq = 0
          for p = 0, 255 do if other[p] == own[p] then eq = eq + 1 end end
          if eq >= Props.FIGURE_MATCH then same[#same + 1] = other end
        end
      end
    end
    hit = false
    if #same > 0 then
      local set = {}
      for p = 0, 255 do
        set[p] = true
        for _, o in ipairs(same) do if o[p] ~= own[p] then set[p] = nil break end end
      end
      hit = Signs.cutout(set)
    end
    figures[hm] = hit
    return hit or nil
  end
  local domes = memo.domes
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local m = mt(x, y)
      local post = m and S.posts[m]
      local fence = fenceAt(x, y)
      local rock, lump = rockAt(x, y)
      if rock and next(rock) then
        local sets, key = {}, {}
        for k = 0, 8 do
          sets[k] = rockAt(x + k % 3 - 1, y + math.floor(k / 3) - 1)
          key[#key + 1] = tostring(sets[k] or "-")
        end
        key = lump[1] .. "|" .. table.concat(key, ",")
        local h = domes[key]
        if not h then
          h = Lumps.heights(sets, D.lumps[lump[1]])
          domes[key] = h
        end
        out[y * 256 + x] = { x = x, y = y, ground = lump[2], headGround = 0, kind = "lump", lump = { mid = m, h = h } }
        n = n + 1
        sig[#sig + 1] = x .. "," .. y .. ":" .. m .. "/l" .. lump[1] .. (wet and wet[m] and "~" or "")
      elseif fence then
        local arms = fence.fixed and Fences.allowed(fence[2]) or Fences.connect(joinAt, x, y)
        local fam = D.families[fence[1]]
        local parts = fence[5] and Fences.stakes(fam, fence[5])
          or Fences.plan(fam, arms == 0 and fence[2] == "EW" and Fences.E + Fences.W or arms, fence[3])
        local ns = arms % 2 + (floor(arms / 4) % 2) * 4
        if fence.twin and not fence[5] and ns > 0 then
          for _, p in ipairs(Fences.plan(fam, ns, fence.twin)) do parts[#parts + 1] = p end
        end
        out[y * 256 + x] = { x = x, y = y, ground = fence[4], headGround = 0, kind = "fence",
          fence = { fam = fam, arms = arms, parts = parts } }
        n = n + 1
        sig[#sig + 1] = x .. "," .. y .. ":" .. m .. "/" .. fence[4] .. "/f" .. arms .. (fence.twin and "t" .. fence.twin or "")
      elseif m and S.arms and S.arms[m] and S.posts[mt(x + S.arms[m][1], y + 2) or -1] and not modelled(x, y) then
        local arm = S.arms[m]
        local ek, k = extrasKey(x, y, arm[2])
        local akey = m .. ":" .. arm[2] .. ":" .. ek
        local rows = memo.arms[akey]
        if rows == nil then
          local set = standing(pix, m, arm[2], extrasList(k))
          rows = set and Signs.cutout(set) or false
          memo.arms[akey] = rows
        end
        local low
        if rows then for i = 1, 16 do if rows[i] ~= 0 then low = i - 1 end end end
        if low then
          out[y * 256 + x] = { x = x, y = y, ground = arm[2], headGround = 0, kind = "arm",
            arm = { rows = rows, wz = y + (5 - floor(low / 8)) * 0.5, baseY = (47 - low) / 16 } }
          n = n + 1
          sig[#sig + 1] = x .. "," .. y .. ":" .. m .. "/" .. arm[2] .. "/a"
        end
      elseif post and post[1] == "drum" and not modelled(x, y) then
        local fam, parts = Fences.drum(m)
        out[y * 256 + x] = { x = x, y = y, ground = post[2], headGround = 0, kind = "fence",
          fence = { fam = fam, arms = 0, parts = parts } }
        n = n + 1
        sig[#sig + 1] = x .. "," .. y .. ":" .. m .. "/" .. post[2] .. "/d"
      elseif post and not modelled(x, y) then
        local solid = SOLID[post[1]]
        local ek, k = "", 0
        if not solid then ek, k = extrasKey(x, y, post[2]) end
        local soil = solid and post[2] or soilAt(x, y, post[2])
        local key = m .. ":" .. post[2] .. ":" .. ek
        local rows = masks[key]
        if rows == nil then
          local set = standing(pix, m, post[2], extrasList(k))
          rows = set and Signs.cutout(set) or false
          masks[key] = rows
        end
        local any = false
        if rows then for i = 1, 16 do if rows[i] ~= 0 then any = true end end end
        if any then
          local head, hg = headAt(x, y - 1, rows, solid)
          local head2, hg2
          if head then head2, hg2 = headAt(x, y - 2, head, solid) end
          local mbox = (post[1] == "roundbox" or post[1] == "bust")
            and { body = m, head = head and mt(x, y - 1) or nil, bust = post[1] == "bust",
              mask = post[1] == "bust" and head and (figureMask(mt(x, y - 1)) or head) or nil,
              backed = post[1] == "bust" and modelled(x, y - 1) or nil } or nil
          out[y * 256 + x] = { x = x, y = y, rows = rows, head = head, headGround = hg or 0, ground = soil, mbox = mbox,
            kind = post[1], head2 = head2, head2Ground = hg2, low = coarse(rows), lowHead = coarse(head),
            lowHead2 = coarse(head2), depth = solid or Props.THICK[post[1]], dz = (solid or Props.THICK[post[1]]) and -0.25 or nil,
            inset = Props.THICK[post[1]] and Props.INSET or nil }
          if cycling and post[1] == "lamp" and head2 then
            local fam = D.families.metal
            local hx = S.fences[m == 0x333 and 0x0f5 or 0x0f4][3]
            out[y * 256 + x].lampRail = { fam = fam, parts = Fences.plan(fam, Fences.N + Fences.S, hx) }
          end
          n = n + 1
          sig[#sig + 1] = x .. "," .. y .. ":" .. m .. "/" .. soil .. "/" .. (hg or "-") .. "/" .. (hg2 or "-")
        end
      end
    end
  end
  if n == 0 then return nil, "" end
  return out, table.concat(sig, ";")
end

local revision = nil
function Props.revision()
  if revision then return revision end
  local src = (V.read("gen3/Props.lua") or "") .. "|" .. (V.read("gen3/frlg_props.lua") or "") .. "|"
    .. (V.read("gen3/Fences.lua") or "") .. "|" .. (V.read("gen3/Lumps.lua") or "")
  revision = love.data.encode("string", "hex", love.data.hash("md5", src))
  return revision
end

function Props.attach(snap, L, art, layoutKey)
  if snap.rse == true or snap.indoor or not snap.outdoor then return "" end
  local sec = Props.resolve(layoutKey, snap.pair)
  if not sec then return "" end
  snap.frlgProps = sec
  local sig = ""
  if not snap.signs or next(snap.signs) == nil then
    snap.signs, sig = Props.signs(snap, L, art)
  end
  return "props:" .. Props.revision() .. ":" .. sec .. ":" .. (sig or "")
end

function Props.info(snap)
  local out = { secondary = snap and snap.frlgProps, signs = 0 }
  if snap and snap.signs then for _ in pairs(snap.signs) do out.signs = out.signs + 1 end end
  local S = snap and Props.set(snap.frlgProps)
  out.trees = S and (next(S.parts) ~= nil or next(S.smalls) ~= nil) or false
  out.tufts = S and next(S.tufts) ~= nil or false
  return out
end

return Props
