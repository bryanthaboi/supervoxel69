local V = ...

local E3ds = V.gen3("E3ds")

local Trees = {}

local floor, min = math.floor, math.min

Trees.DIM = 128
Trees.SMALL = 4
Trees.GRASS = 5
Trees.BRIGHT = 1.12
Trees.TUFT_HEIGHT = 0.375
Trees.ROLE_SHELF, Trees.ROLE_CLIFF = 7, 9
Trees.DATA = "gen3/trees.bin"
Trees.RING = { full = math.huge, half = 8, stack = 4 }

local SECONDARY = 0x200
local SHAPE, SHAPE_FLOOR = 0x00D, 0x001

-- 3ds_port/src/voxel/ctr_voxel.c:3047
Trees.CROWNS = { { 0, 0, 32, 36 }, { 32, 32, 16, 32 }, { 64, 0, 16, 32 }, { 0, 64, 128, 32 } }

local JUNGLE, GRASS_ROAD, VOLCAN, GENERAL, ACCESS = 0, 1, 2, 3, 4
-- 3ds_port/src/voxel/voxel_tree.c:438
local TRUNKS = { [JUNGLE] = { 48, 48 }, [GRASS_ROAD] = { 80, 16 }, [VOLCAN] = { 64, 32 },
  [GENERAL] = { 48, 32 }, [ACCESS] = { 112, 32 } }

-- 3ds_port/src/voxel/voxel_tree.c:497
Trees.LARGE = { crownX = 0, crownY = 0, rowPx = 18, groundX = 32, groundY = 0, foot = 0.35 }
local BASE = { crownX = 0, crownY = 64, rowPx = 16, groundX = 96, groundY = 0, foot = 0.66 }
local BASE_OPEN = { crownX = 32, crownY = 64, rowPx = 16, groundX = 96, groundY = 0, foot = 0.66 }
local OWN_GRASS, OWN_SHALLOWS, OWN_SOIL, OWN_ASH = 0, 1, 2, 3
local OWN = {
  [OWN_GRASS] = { crownX = 64, crownY = 64, rowPx = 16, groundX = 64, groundY = 80, foot = 1.15 },
  [OWN_SHALLOWS] = { crownX = 64, crownY = 64, rowPx = 16, groundX = 96, groundY = 80, foot = 0.95, decal = true },
  [OWN_SOIL] = { crownX = 96, crownY = 64, rowPx = 16, groundX = 0, groundY = 80, foot = 1.00 },
  [OWN_ASH] = { crownX = 96, crownY = 64, rowPx = 16, groundX = 32, groundY = 80, foot = 1.00 },
}
Trees.SMALL_ART = { crownX = 32, crownY = 32, trunkX = 48, trunkY = 32 }

-- 3ds_port/src/voxel/voxel_tree.c:33
local function fortreeWood(m)
  return (m >= 0x224 and m <= 0x226) or (m >= 0x22B and m <= 0x22F) or (m >= 0x233 and m <= 0x237)
    or (m >= 0x23B and m <= 0x23F) or m == 0x243 or (m >= 0x245 and m <= 0x247) or m == 0x256
end

-- 3ds_port/src/voxel/voxel_tree.c:49
local function smallTrunkGround(sec, m)
  if sec == "fortree" and m == 0x253 then return JUNGLE end
  if sec == "fortree" and (m == 0x22A or fortreeWood(m)) then return GENERAL end
  if sec == "mauville" and m == 0x226 then return GRASS_ROAD end
  if (sec == "rustboro" and m == 0x307) or (sec == "lavaridge" and m == 0x201) then return ACCESS end
  if sec == "lavaridge" and (m == 0x218 or m == 0x21A or m == 0x3B8 or m == 0x203) then return VOLCAN end
  return -1
end

-- 3ds_port/src/voxel/voxel_tree.c:86
local function ownLargePart(sec, m)
  if sec == "mossdeep" then
    if m == 0x322 or m == 0x326 or m == 0x355 then return 2, OWN_GRASS end
    if m == 0x323 or m == 0x327 or m == 0x356 then return 3, OWN_GRASS end
    if m == 0x2F8 or m == 0x324 then return 2, OWN_SHALLOWS end
    if m == 0x2F9 or m == 0x325 then return 3, OWN_SHALLOWS end
  elseif sec == "fallarbor" then
    if m == 0x20E or m == 0x26C or m == 0x273 or m == 0x2CA or m == 0x2CF then return 2, OWN_SOIL end
    if m == 0x20F or m == 0x26B or m == 0x274 or m == 0x2CB or m == 0x2CE then return 3, OWN_SOIL end
    if m == 0x20C or m == 0x26E or m == 0x275 then return 2, OWN_ASH end
    if m == 0x20D or m == 0x26D or m == 0x276 then return 3, OWN_ASH end
  end
  return -1, -1
end

-- 3ds_port/src/voxel/voxel_tree.c:118
local OWN_GROUND = {
  mossdeep = { [0x2F0] = 0x19E, [0x2F1] = 0x19E, [0x2F8] = 0x19E, [0x2F9] = 0x19E, [0x324] = 0x19E, [0x325] = 0x19E,
    [0x31A] = 0x001, [0x31B] = 0x001, [0x31C] = 0x07C, [0x31D] = 0x07C, [0x31E] = 0x002, [0x31F] = 0x002 },
  fallarbor = { [0x204] = 0x218, [0x205] = 0x218, [0x206] = 0x279, [0x207] = 0x279, [0x214] = 0x271, [0x215] = 0x271,
    [0x2C2] = 0x269, [0x2C3] = 0x269, [0x2CC] = 0x170, [0x2CD] = 0x170 },
}

-- 3ds_port/src/voxel/voxel_tree.c:150
local GENERAL_PART = {
  [0x01E] = 0, [0x01F] = 1, [0x026] = 2, [0x036] = 2, [0x027] = 3, [0x037] = 3,
  [0x1D4] = 0, [0x1D6] = 0, [0x1D5] = 1, [0x1D7] = 1,
  [0x1DC] = 2, [0x1DE] = 2, [0x1E4] = 2, [0x1E6] = 2,
  [0x1DD] = 3, [0x1DF] = 3, [0x1E5] = 3, [0x1E7] = 3,
  [0x1EC] = 2, [0x1ED] = 3, [0x1F3] = 2, [0x1F2] = 3, [0x1FC] = 0, [0x1FD] = 1,
  [0x016] = 4, [0x017] = 4, [0x0C6] = 4, [0x0C7] = 4, [0x1F4] = 4, [0x1F5] = 4,
  [0x015] = 5,
}

-- 3ds_port/src/voxel/voxel_tree.c:150
local function hoennPart(sec, m)
  if m >= SECONDARY then
    local part = ownLargePart(sec, m)
    if part >= 0 then return part end
    if sec == "dewford" and (m == 0x23A or m == 0x243) then return Trees.SMALL end
    if smallTrunkGround(sec, m) >= 0 then return Trees.SMALL end
    if sec == "fortree" and (m == 0x208 or (m >= 0x281 and m <= 0x283)) then return Trees.GRASS end
    return -1
  end
  return GENERAL_PART[m] or -1
end

-- 3ds_port/src/voxel/voxel_tree.c:238
local GENERAL_GROUND = {
  [0x1C6] = 0x00D, [0x1C7] = 0x00D, [0x1CE] = 0x001, [0x1CF] = 0x001,
  [0x00E] = 0x001, [0x00F] = 0x001, [0x040] = 0x001, [0x01D] = 0x002, [0x025] = 0x00D,
  [0x02D] = 0x0A1, [0x035] = 0x170, [0x193] = 0x170, [0x0CE] = 0x091,
}

-- 3ds_port/src/voxel/voxel_tree.c:238
local function hoennGround(sec, m)
  if m >= SECONDARY then
    local own = OWN_GROUND[sec] and OWN_GROUND[sec][m]
    if own then return own end
    if sec == "dewford" and m == 0x239 then return 0x124 end
    if (sec == "rustboro" and m == 0x2C0) or (sec == "lilycove" and m == 0x277) then return 0x079 end
    if sec == "lavaridge" and (m == 0x211 or m == 0x20B) then return m == 0x211 and 0x079 or 0x07D end
    if sec == "battle_frontier_outside_west" and m == 0x3F8 then return 0x204 end
    if sec == "mauville" and m == 0x2C1 then return 0x205 end
    if sec == "ever_grande" and m == 0x262 then return 0x222 end
    if sec == "fortree" and (m == 0x316 or m == 0x317) then return 0x001 end
    if sec == "fortree" and (m == 0x244 or (m >= 0x248 and m <= 0x24A) or (m >= 0x250 and m <= 0x252)
      or m == 0x241 or m == 0x25C or m == 0x273) then return 0x001 end
    if sec == "fortree" and (m == 0x24B or m == 0x24C) then return 0x261 end
    return m
  end
  return GENERAL_GROUND[m] or m
end

-- 3ds_port/src/voxel/voxel_tree.c:209
local TUFTS = { { sec = nil, mid = SHAPE, floor = SHAPE_FLOOR }, { sec = "lavaridge", mid = 0x206, floor = 0x271 } }

local function hoennTuft(sec, m)
  for i = 1, #TUFTS do
    local t = TUFTS[i]
    if t.mid == m and (t.sec == nil or t.sec == sec) then return i, t.floor end
  end
  return nil
end

-- 3ds_port/src/voxel/voxel_tree.c:511
local function hoennLarge(sec, m)
  local part, kind = -1, -1
  if m >= SECONDARY then part, kind = ownLargePart(sec, m) end
  if part >= 0 then return OWN[kind], true end
  if m == 0x01E or m == 0x01F or m == 0x026 or m == 0x027 then return BASE, false end
  if m == 0x036 or m == 0x037 then return BASE_OPEN, false end
  return Trees.LARGE, false
end

-- 3ds_port/src/voxel/voxel_tree.c:435
local function hoennSmall(sec, m, part)
  local grass = part == Trees.GRASS
  local ground = grass and -1 or smallTrunkGround(sec, m)
  local dewford = not grass and m >= SECONDARY and ground < 0
  local cx = grass and 80 or dewford and 64 or 32
  local cy = dewford and 0 or 32
  local tx, ty = cx + 16, cy
  if ground >= 0 then tx, ty = TRUNKS[ground][1], TRUNKS[ground][2] end
  return cx, cy, tx, ty, dewford and 0.975 or 0.825
end

local function hoenn(snap)
  if snap.rse ~= true or snap.indoor or type(snap.pair) ~= "string" or not snap.pair:match("^general__") then return nil end
  local sec = snap.secondary or ""
  return {
    part = function(m) return hoennPart(sec, m) end,
    ground = function(m) return hoennGround(sec, m) end,
    laysGround = function(m)
      if m < SECONDARY then return true end
      local part, kind = ownLargePart(sec, m)
      return not (part >= 0 and kind == OWN_SHALLOWS)
    end,
    tuft = function(m) return hoennTuft(sec, m) end,
    tuftMids = function()
      local out = {}
      for i, t in ipairs(TUFTS) do
        if t.sec == nil or t.sec == sec then out[i] = t.mid end
      end
      return out
    end,
    large = function(m) return hoennLarge(sec, m) end,
    small = function(m, part) return hoennSmall(sec, m, part) end,
  }
end

Trees.providers = { hoenn }
Trees.painters = {}

function Trees.provide(fn)
  table.insert(Trees.providers, 1, fn)
end

local deriveTried = false
local function deriveProvider()
  if deriveTried then return end
  deriveTried = true
  local ok, Derive = pcall(V.gen3, "Derive")
  if ok and type(Derive) == "table" and type(Derive.treeTable) == "function" then
    Trees.provide(Derive.treeTable)
  end
  local okp, Props = pcall(V.gen3, "Props")
  if okp and type(Props) == "table" and type(Props.treeTable) == "function" then
    Trees.provide(Props.treeTable)
    if Props.treeImage then Trees.painters[#Trees.painters + 1] = Props.treeImage end
  end
end

local function defaults(t)
  t.ground = t.ground or function(m) return m end
  t.laysGround = t.laysGround or function() return true end
  t.tuft = t.tuft or function() return nil end
  t.tuftMids = t.tuftMids or function() return {} end
  t.large = t.large or function() return Trees.LARGE, false end
  t.small = t.small or function()
    local a = Trees.SMALL_ART
    return a.crownX, a.crownY, a.trunkX, a.trunkY, 0.825
  end
  return t
end

local function memo(fn)
  local hit = {}
  return function(m)
    local v = hit[m]
    if v == nil then
      v = fn(m)
      hit[m] = v
    end
    return v
  end
end

local tables = setmetatable({}, { __mode = "k" })

function Trees.table(snap)
  if not snap then return nil end
  local t = tables[snap]
  if t ~= nil then return t or nil end
  deriveProvider()
  t = false
  for _, p in ipairs(Trees.providers) do
    local got = p(snap)
    if got then
      t = defaults(got)
      t.part = memo(t.part)
      t.ground = memo(t.ground)
      break
    end
  end
  tables[snap] = t
  return t or nil
end

function Trees.groundMetatile(snap, m)
  local t = tables[snap]
  if t == nil then t = Trees.table(snap) or false end
  if not t then return m end
  return t.ground(m)
end

local function pixelReader(snap)
  local art = snap.art
  if not (art and art.idx and art.bgr and snap.midToSlot) then return nil end
  local idx, over = art.idx, art.over
  local count = idx:byte(7) + idx:byte(8) * 256
  local base = 13 + count * 2
  return function(mid, x, y)
    local slot = snap.midToSlot[mid]
    if not slot or slot >= count then return nil end
    local at = base + slot * 256 + y * 16 + x
    local b = over and over:byte(at) or 0
    if not b or b == 0 then b = idx:byte(at) end
    if not b then return nil end
    local pal = art.bgr[floor(b / 16)]
    return pal and pal[b % 16] or 0
  end
end

-- 3ds_port/src/voxel/voxel_atlas.c:438
function Trees.tuftClear(snap, shape, floorMid)
  shape, floorMid = shape or SHAPE, floorMid or SHAPE_FLOOR
  local px = pixelReader(snap)
  if not (px and px(shape, 0, 0) and px(floorMid, 0, 0)) then return nil end
  local ground = {}
  for y = 0, 15 do
    for x = 0, 15 do ground[px(floorMid, x, y)] = true end
  end
  local clear, queued, stack = {}, {}, {}
  for i = 0, 255 do
    local x, y = i % 16, floor(i / 16)
    if x == 0 or x == 15 or y == 0 or y == 15 then
      stack[#stack + 1] = i
      queued[i] = true
    end
  end
  local n = 0
  while #stack > 0 do
    local at = table.remove(stack)
    local x, y = at % 16, floor(at / 16)
    if ground[px(shape, x, y)] then
      clear[at] = true
      n = n + 1
      for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
        local nx, ny = x + d[1], y + d[2]
        if nx >= 0 and nx < 16 and ny >= 0 and ny < 16 and not queued[ny * 16 + nx] then
          queued[ny * 16 + nx] = true
          stack[#stack + 1] = ny * 16 + nx
        end
      end
    end
  end
  return clear, n
end

local function tierOf(snap)
  local t = snap and snap.treeTier
  if t == "half" or t == "stack" then return t end
  return "full"
end
Trees.tierOf = tierOf

function Trees.extras(snap, extras, extraOf)
  local t = Trees.table(snap)
  if not t then return end
  local mids = snap.mids
  if t.lower then
    for k = 0, snap.w * snap.h - 1 do
      local m = mids[k]
      if m and m >= 0 and not extraOf["lower" .. m] and t.lower(m) and snap.midToSlot[m] then
        extras[#extras + 1] = { kind = "variant", mid = m, quarters = 15 }
        extraOf["lower" .. m] = #extras
      end
    end
  end
  if tierOf(snap) == "stack" then return end
  local wanted = {}
  local any = false
  for k = 0, snap.w * snap.h - 1 do
    local m = mids[k]
    if m and m >= 0 then
      local i = t.tuft(t.ground(m))
      if i and not wanted[i] then
        wanted[i] = true
        any = true
      end
    end
  end
  if not any then return end
  local clear = not t.tuftArt and Trees.tuftClear(snap) or nil
  if not (clear or t.tuftArt) then return end
  local tm = t.tuftMids()
  local ids = {}
  for i in pairs(wanted) do ids[#ids + 1] = i end
  table.sort(ids)
  for _, i in ipairs(ids) do
    local c, floorMid = clear, tm[i] == SHAPE and SHAPE_FLOOR or nil
    if t.tuftArt then
      local shape
      shape, floorMid = t.tuftArt(i)
      c = Trees.tuftClear(snap, shape, floorMid)
    end
    if c and tm[i] and snap.midToSlot[tm[i]] then
      extras[#extras + 1] = { kind = "tuft", mid = tm[i], clear = c, floor = floorMid }
      extraOf["tuft" .. i] = #extras
    end
  end
end

local REF, PAL, LIT = 1, 2, 3

function Trees.decode(raw)
  if type(raw) ~= "string" or raw:sub(1, 4) ~= "SV3T" then return nil end
  local byte = string.byte
  local dim = byte(raw, 7) + byte(raw, 8) * 256
  local homes, at = {}, 10
  for i = 0, byte(raw, 9) - 1 do
    local n = byte(raw, at)
    homes[i] = raw:sub(at + 1, at + n)
    at = at + 1 + n
  end
  local kind, a, b, c = {}, {}, {}, {}
  for i = 0, dim * dim - 1 do
    local k = byte(raw, at)
    kind[i] = k
    if k == REF then
      a[i], b[i], c[i] = byte(raw, at + 1) + byte(raw, at + 2) * 256, byte(raw, at + 3), byte(raw, at + 4)
      at = at + 5
    elseif k == PAL then
      a[i], b[i] = byte(raw, at + 1), byte(raw, at + 2)
      at = at + 3
    elseif k == LIT then
      a[i], b[i], c[i] = byte(raw, at + 1), byte(raw, at + 2), byte(raw, at + 3)
      at = at + 4
    else
      at = at + 1
    end
  end
  return { dim = dim, homes = homes, kind = kind, a = a, b = b, c = c }
end

local decoded = nil
local function data()
  if decoded == nil then
    decoded = Trees.decode(V.read(Trees.DATA)) or false
    if not decoded then error("supervoxel69: " .. Trees.DATA .. " is missing, reinstall the mod", 0) end
  end
  return decoded
end

local function bgr8(v)
  v = (tonumber(v) or 0) % 32768
  return floor(v % 32 * 255 / 31 + 0.5) / 255, floor(floor(v / 32) % 32 * 255 / 31 + 0.5) / 255,
    floor(floor(v / 1024) % 32 * 255 / 31 + 0.5) / 255
end

function Trees.imageData(ts)
  deriveProvider()
  for _, p in ipairs(Trees.painters) do
    local own = p(ts)
    if own then return own end
  end
  local D = data()
  local sec = type(ts.pair) == "string" and ts.pair:match("__(.+)$") or ""
  local out = love.image.newImageData(D.dim, D.dim)
  local img, over, cols = ts.imageData, ts.overImageData, ts.cols
  for i = 0, D.dim * D.dim - 1 do
    local k = D.kind[i]
    local x, y = i % D.dim, floor(i / D.dim)
    if k == REF then
      local home = D.homes[D.c[i]]
      local slot = (home == "" or home == sec) and ts.midToSlot[D.a[i]] or nil
      if slot then
        local sx, sy = (slot % cols) * 16 + D.b[i] % 16, floor(slot / cols) * 16 + floor(D.b[i] / 16)
        local r, g, b, al = 0, 0, 0, 0
        if over then r, g, b, al = over:getPixel(sx, sy) end
        if al <= 0 then r, g, b = img:getPixel(sx, sy) end
        out:setPixel(x, y, r, g, b, 1)
      end
    elseif k == PAL then
      local home = D.homes[D.a[i]]
      local pal = (home == "" or home == sec) and ts.bgr and ts.bgr[floor(D.b[i] / 16)] or nil
      if pal and pal[D.b[i] % 16] then
        local r, g, b = bgr8(pal[D.b[i] % 16])
        out:setPixel(x, y, r, g, b, 1)
      end
    elseif k == LIT then
      out:setPixel(x, y, D.a[i] / 255, D.b[i] / 255, D.c[i] / 255, 1)
    end
  end
  local kk = Trees.BRIGHT
  for _, c in ipairs(Trees.CROWNS) do
    out:mapPixel(function(_, _, r, g, b, al)
      return min(1, r * kk), min(1, g * kk), min(1, b * kk), al
    end, c[1], c[2], c[3], c[4])
  end
  return out
end

local textures, order = {}, {}
Trees.KEEP = 4

function Trees.texture(ts)
  if not (ts and ts.imageData and ts.midToSlot and love and love.graphics and love.image) then return nil end
  local hit = textures[ts.pair]
  if hit and hit.src == ts.imageData then return hit.image end
  if hit then hit.image:release() end
  local d
  if V.full and V.full.store then
    d = V.full.image("tree", ts.pair, function() return Trees.imageData(V.gen3("Snapshot").pristine(ts)) end)
  else
    d = Trees.imageData(ts)
  end
  local image = love.graphics.newImage(d)
  image:setFilter("nearest", "nearest")
  d:release()
  textures[ts.pair] = { src = ts.imageData, image = image }
  for k = #order, 1, -1 do if order[k] == ts.pair then table.remove(order, k) end end
  table.insert(order, 1, ts.pair)
  while #order > Trees.KEEP do
    local old = table.remove(order)
    if textures[old] then textures[old].image:release() textures[old] = nil end
  end
  return image
end

function Trees.bind(B, snap, extraOf)
  local t = Trees.table(snap)
  if not t then return nil end
  local P, W, H = B.P, snap.W, snap.H
  local ww, RR, mids, ring = snap.w, snap.R, snap.mids, snap.ringMask
  local tier = tierOf(snap)
  local DIM = Trees.DIM
  local sinks = B.sinks
  local quad, top, inMap, cell = B.quad, B.top, B.inMap, B.cell
  local SMALL, GRASS = Trees.SMALL, Trees.GRASS
  local stats = { cards = 0, merged = 0, grounds = 0, tufts = 0 }
  B.treeStats = stats

  local function midAt(x, y)
    if x < -RR or y < -RR or x >= W + RR or y >= H + RR then return -1 end
    return mids[(y + RR) * ww + (x + RR)] or -1
  end
  local function partAt(x, y)
    local m = midAt(x, y)
    if m < 0 then return -1 end
    return t.part(m)
  end
  local function inRing(x, y)
    return ring[(y + RR) * ww + (x + RR)] == true
  end
  local reach = Trees.RING[tier]
  local function crowned(x, y)
    if inMap(x, y) then return true end
    if not inRing(x, y) then return false end
    local d = math.max(-x, x - W + 1, -y, y - H + 1)
    return d <= reach
  end
  local drawn = crowned
  local function liftOf(x, y)
    local g = inMap(x, y) and cell(x, y) or nil
    return g and g[13] / 16 or 0
  end

  local X = {}

  function X.laysGround(x, y)
    local m = midAt(x, y)
    if m < 0 or t.part(m) < 0 or not crowned(x, y) then return false end
    return t.laysGround(m)
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:930
  local function onRock(x, y)
    if not (P and inMap(x, y) and cell(x, y)) then return false end
    local c = B.cutAt(x, y)
    return c ~= nil and floor(c.sides / E3ds.FACE_TOP) % 2 == 1 and c.wall >= 0 and c.wall ~= E3ds.NO_FACE
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:2136
  function X.step(x, y)
    local g = cell(x, y)
    if not g then return end
    local c = B.cutAt(x, y)
    if not c then return end
    if c.variant == E3ds.NO_VARIANT and c.ground >= 0 then
      local u0, v0, u1, v1 = B.metatileUV(c.ground)
      if u0 and B.groundRunOn then B.groundRunOn(x, y, c.foot, u0, v0, u1, v1) end
    end
    if onRock(x, y) then
      local u0, v0, u1, v1 = B.metatileUV(c.wall)
      if u0 then B.reliefUV(x, y, g, g, u0, v0, u1, v1, false, 0, nil) end
    end
    if c.wall >= 0 then B.cliffWalls(x, y, g, g, c.wall, nil, y, c.sides, false) end
  end

  local tuftInfo = {}
  function X.tuft(x, y)
    if tier == "stack" then return nil end
    local m = midAt(x, y)
    if m < 0 then return nil end
    local i, fl = t.tuft(t.ground(m))
    if not i then return nil end
    local e = extraOf and extraOf["tuft" .. i]
    if not e or not B.metatileUV(fl) then return nil end
    local hit = tuftInfo[i]
    if not hit then
      local u0, v0, u1, v1 = B.extraUV(e)
      hit = { floor = fl, u0 = u0, v0 = v0, u1 = u1, v1 = v1 }
      tuftInfo[i] = hit
    end
    return hit
  end

  -- 3ds_port/src/voxel/voxel_mesh_builder.c:508
  function X.tufts(x, y, tf)
    local h = Trees.TUFT_HEIGHT
    local back = h * (1 - E3ds.LEAN)
    local slope = B.slope
    B.slope = false
    quad(x, h, y + back, tf.u0, tf.v0, 1, x + 1, h, y + back, tf.u1, tf.v0, 1,
         x + 1, 0, y + 1, tf.u1, tf.v1, 1, x, 0, y + 1, tf.u0, tf.v1, 1)
    B.slope = slope
    stats.tufts = stats.tufts + 1
  end

  -- 3ds_port/src/voxel/voxel_tree.c:308
  local function oneLevelSlope(g)
    if not g then return false end
    local lo, hi = g[1], g[1]
    for i = 2, 25 do
      if g[i] < lo then lo = g[i] end
      if g[i] > hi then hi = g[i] end
    end
    return hi - lo == 16
  end

  -- 3ds_port/src/voxel/voxel_tree.c:323
  local function ground(x, y, u0, v0, u1, v1)
    stats.grounds = stats.grounds + 1
    local inside = inMap(x, y)
    if inside and onRock(x, y) then return end
    local g = inside and cell(x, y) or nil
    if tier == "stack" or not oneLevelSlope(g) then
      top(x, y, 0, u0, v0, u1, v1, 1)
      return
    end
    local lift, shift, slope = B.lift, B.shift, B.slope
    B.lift, B.shift, B.slope = 0, 0, true
    B.reliefUV(x, y, g, g, u0, v0, u1, v1, false, 0, nil)
    B.lift, B.shift, B.slope = lift, shift, slope
  end

  local function card(x1, y1, z1, x2, y2, z2, u0, v0, u1, v1)
    quad(x1, y1, z1, u0, v0, 1, x2, y1, z1, u1, v0, 1, x2, y2, z2, u1, v1, 1, x1, y2, z2, u0, v1, 1)
    stats.cards = stats.cards + 1
  end

  -- 3ds_port/src/voxel/voxel_tree.c:435
  local function smallCell(x, y, m, part, rock)
    local cx, cy, tx, ty, forward = t.small(m, part)
    local rise, run = 1.532089, rock and 0.8 or 1.285575
    local bh = -0.10
    local bz = y + forward
    local trunkMid = t.trunkMid and t.trunkMid(m) or nil
    if trunkMid then
      local u0, v0, u1, v1 = B.metatileUV(trunkMid)
      if u0 then
        local sink = B.sink
        B.sink = inMap(x, y) and sinks.body or sinks.ring
        ground(x, y, u0, v0, u1, v1)
        B.sink = sink
      end
    else
      ground(x, y, tx / DIM, ty / DIM, (tx + 16) / DIM, (ty + 16) / DIM)
    end
    card(x, bh + rise, bz - run, x + 1, bh, bz, cx / DIM, cy / DIM, (cx + 16) / DIM, (cy + 32) / DIM)
  end

  -- 3ds_port/src/voxel/voxel_tree.c:528
  local function crownCard(art, x, y, col, row, steep)
    local u0 = (art.crownX + col * 16) / DIM
    local v0 = (art.crownY + row * art.rowPx) / DIM
    local length = art.rowPx / 8
    local rise, run = 0.766044 * length, (steep and 0.4 or 0.642788) * length
    local bh = -0.10
    local bz = y - row + 1 + art.foot
    local tp = 1 - row * 0.5
    local bt = tp - 0.5
    card(x, bh + tp * rise, bz - tp * run, x + 1, bh + bt * rise, bz - bt * run,
      u0, v0, u0 + 16 / DIM, v0 + art.rowPx / DIM)
  end

  local function wholeCard(art, x, y, steep)
    local length = art.rowPx / 8
    local rise, run = 0.766044 * length, (steep and 0.4 or 0.642788) * length
    local bh = -0.10
    local bz = y + art.foot
    card(x, bh + rise, bz - run, x + 2, bh, bz, art.crownX / DIM, art.crownY / DIM,
      (art.crownX + 32) / DIM, (art.crownY + 2 * art.rowPx) / DIM)
    stats.merged = stats.merged + 1
  end

  -- 3ds_port/src/voxel/voxel_tree.c:648
  local function againstRock(x, y, lift)
    if not (P and inMap(x, y)) then return false end
    local behind, over = E3ds.role(P, x, y - 2), E3ds.role(P, x, y - 1)
    local part = partAt(x, y)
    local large = part ~= SMALL and part ~= GRASS
    local R1, R2 = Trees.ROLE_CLIFF, Trees.ROLE_SHELF
    if behind == R1 or behind == R2 then return true end
    if large and (over == R1 or over == R2) then return true end
    if y - 1 >= 0 and liftOf(x, y - 1) > lift + 0.25 then return true end
    return large and y - 2 >= 0 and liftOf(x, y - 2) > lift + 0.25
  end

  local anchorMemo = {}
  local function anchor(x, y)
    local k = (y + RR) * ww + (x + RR)
    local hit = anchorMemo[k]
    if hit ~= nil then return hit end
    hit = false
    if partAt(x, y) == 2 and partAt(x + 1, y) == 3 and drawn(x + 1, y)
      and (tier ~= "full" or not inMap(x, y)) then
      local a = t.large(midAt(x, y))
      hit = a == t.large(midAt(x + 1, y))
    end
    anchorMemo[k] = hit
    return hit
  end

  local function covered(x, y, part)
    if part == 3 then return anchor(x - 1, y) end
    if part == 0 then return anchor(x, y + 1) end
    if part == 1 then return anchor(x - 1, y + 1) and partAt(x, y + 1) == 3 end
    return false
  end

  -- 3ds_port/src/voxel/voxel_tree.c:617
  local function missingRow(x, y, part, m, rock, inside)
    local row = floor(part / 2)
    local other = row == 0 and y + 1 or y - 1
    local _, own = t.large(m)
    local mate = part < 2 and part + 2 or part - 2
    if own then
      if partAt(x, other) == mate then return end
    else
      if not inside or other < 0 or other >= H then return end
      if partAt(x, other) == mate then return end
    end
    crownCard(t.large(m), x, other, part % 2, 1 - row, rock and own)
  end

  -- 3ds_port/src/voxel/voxel_tree.c:562
  local function emitCell(x, y, part, m, rock, inside)
    if part == SMALL or part == GRASS then
      smallCell(x, y, m, part, rock)
      return
    end
    local art, own = t.large(m)
    local col, row = part % 2, floor(part / 2)
    local gu, gv = (art.groundX + col * 16) / DIM, (art.groundY + row * 16) / DIM
    if art.decal then
      top(x, y, 0.02, gu, gv, gu + 16 / DIM, gv + 16 / DIM, 1)
      stats.grounds = stats.grounds + 1
    else
      ground(x, y, gu, gv, gu + 16 / DIM, gv + 16 / DIM)
    end
    if anchor(x, y) then
      local r2 = rock or againstRock(x + 1, y, liftOf(x, y))
      wholeCard(art, x, y, r2 and own)
      return
    end
    if covered(x, y, part) then return end
    crownCard(art, x, y, col, row, rock and own)
    missingRow(x, y, part, m, rock, inside)
  end

  -- 3ds_port/src/voxel/voxel_tree.c:666
  function X.emitAll()
    local sink, slope = B.sink, B.slope
    for y = -RR, H + RR - 1 do
      for x = -RR, W + RR - 1 do
        local inside = inMap(x, y)
        if crowned(x, y) then
          local m = midAt(x, y)
          local part = m >= 0 and t.part(m) or -1
          if part >= 0 then
            local lift, rock = 0, false
            if inside then
              lift = liftOf(x, y)
              rock = againstRock(x, y, lift)
              if (part == 2 or part == 3) then
                local o = part == 2 and x + 1 or x - 1
                if o >= 0 and o < W then rock = rock or againstRock(o, y, lift) end
              end
            end
            B.sink = inside and sinks.grass or sinks.flowers
            B.slope = false
            B.lift, B.shift = lift, lift
            emitCell(x, y, part, m, rock, inside)
            B.lift, B.shift = 0, 0
          end
        end
      end
    end
    B.sink, B.slope = sink, slope
  end

  return X
end

return Trees
