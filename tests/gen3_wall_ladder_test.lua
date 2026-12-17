package.path = "./?.lua;./?/init.lua;" .. package.path
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local md5hex = require("src.core.game3.palette")._md5hex
local gfx = setmetatable({}, { __index = function() return function() end end })
gfx.newQuad = function() return {} end
_G.love = { graphics = gfx, data = { hash = function(_, s) return s end, encode = function(_, _, s) return md5hex(s) end } }

local quads = {}
local GS = { SLOTS = { "body", "ring", "bodyWater", "ringWater", "vox", "ringVox", "grass", "flowers" } }
function GS.newSink()
  local s = { n = 0 }
  function s.pushRaw(...)
    s.n = s.n + 1
    quads[#quads + 1] = { ... }
  end
  function s.finish() return { quads = s.n } end
  return s
end

local V = {}
local loaded = {}
function V.require(name)
  if name == "GeometryStream" then return GS end
  return {}
end
function V.gen3(name)
  if loaded[name] == nil then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local Mesher, Derive, E3ds = V.gen3("Mesher"), V.gen3("Derive"), V.gen3("E3ds")

local ROCK, TOP, LADDER, FLOOR, HOLE = 1, 2, 3, 4, 5
local COLS = 8
local W, H, R = 6, 6, 1
local w = W + 2 * R
local mids, ring = {}, {}
for y = -R, H + R - 1 do
  for x = -R, W + R - 1 do
    local m = FLOOR
    if y <= 1 then m = ROCK end
    if y == 2 and x >= 1 and x <= 4 then m = ROCK end
    if x == 2 and y == 2 then m = TOP end
    if x == 2 and y == 3 then m = LADDER end
    if x == 4 and y == 3 then m = HOLE end
    local i = (y + R) * w + (x + R)
    mids[i] = m
    ring[i] = x < 0 or y < 0 or x >= W or y >= H
  end
end

local cells, roles = {}, {}
local flat, face = {}, { 24, 24, 24, 24, 24, 24, 24, 24, 24, 24, 16, 16, 16, 16, 16, 8, 8, 8, 8, 8, 0, 0, 0, 0, 0 }
for i = 1, 25 do flat[i] = 24 end
for y = 0, 1 do
  for x = 0, W - 1 do
    cells[#cells + 1] = { x, y, flat }
    roles[y * W + x] = Derive.ROLE.shelf
  end
end
for x = 1, 4 do
  cells[#cells + 1] = { x, 2, face }
  roles[2 * W + x] = Derive.ROLE.cliff
end

local function build(ladder)
  quads = {}
  local snap = { W = W, H = H, R = R, w = w, mids = mids, ringMask = ring, water = {},
    midToSlot = { [ROCK] = 0, [TOP] = 1, [LADDER] = 2, [FLOOR] = 3, [HOLE] = 4 },
    cols = COLS, atlasW = COLS * 16, atlasH = 16, outdoor = false, indoor = false,
    e3ds = Derive.encode(W, H, cells, roles, 0), deriveKey = "test", source = "derive", ladder = ladder }
  local ok, err = pcall(Mesher.build, snap, {})
  check(ok, "a derived cave with a wall ladder builds headless" .. (ok and "" or (": " .. tostring(err))))
  return quads
end

local function slotOf(q)
  local u = (q[13] + q[15] + q[17] + q[19]) / 4
  return math.floor(u * COLS)
end
local function corners(q)
  return { { q[1], q[2], q[3] }, { q[4], q[5], q[6] }, { q[7], q[8], q[9] }, { q[10], q[11], q[12] } }
end
local function flatQuad(q)
  return q[2] == q[5] and q[5] == q[8] and q[8] == q[11]
end

local list = build({ [LADDER] = true })
local art, hole = {}, {}
for _, q in ipairs(list) do
  local s = slotOf(q)
  if s == 1 or s == 2 then art[#art + 1] = { q = q, slot = s } end
  if s == 4 then hole[#hole + 1] = q end
end
local tops, lows = 0, 0
for _, a in ipairs(art) do
  if a.slot == 1 then tops = tops + 1 else lows = lows + 1 end
end
check(tops >= 1 and lows >= 1, ("both ladder metatiles are drawn (%d top, %d bottom)"):format(tops, lows))

local plane
if art[1] then
  local p = corners(art[1].q)
  local ux, uy, uz = p[2][1] - p[1][1], p[2][2] - p[1][2], p[2][3] - p[1][3]
  local vx, vy, vz = p[4][1] - p[1][1], p[4][2] - p[1][2], p[4][3] - p[1][3]
  local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
  local len = math.sqrt(nx * nx + ny * ny + nz * nz)
  if len > 0 then plane = { nx / len, ny / len, nz / len, p[1] } end
end
local onPlane, upright, lo, hi, zLo, zHi = plane ~= nil, true, math.huge, -math.huge, nil, nil
for _, a in ipairs(art) do
  if flatQuad(a.q) then upright = false end
  for _, c in ipairs(corners(a.q)) do
    if plane then
      local d = (c[1] - plane[4][1]) * plane[1] + (c[2] - plane[4][2]) * plane[2] + (c[3] - plane[4][3]) * plane[3]
      if math.abs(d) > 1e-3 then onPlane = false end
    end
    if c[2] < lo then lo, zLo = c[2], c[3] end
    if c[2] > hi then hi, zHi = c[2], c[3] end
  end
end
check(onPlane, "every ladder quad lies on one plane")
check(upright, "no ladder quad lies flat on the floor or the cliff top")
check(lo == 0 and hi == 24, ("the ladder spans the cliff face from floor to rim (y %s..%s)"):format(lo, hi))
local LEAN = E3ds.LEAN
local footZ, rimZ = (3 + 1 / 64) * 16, (2 + 1 / 4 + 1.5 + 1 / 64 - LEAN * 1.5) * 16
check(zLo and math.abs(zLo - footZ) < 1e-3 and zHi and math.abs(zHi - rimZ) < 1e-3,
  ("the ladder sits on the cliff face just in front of it (z %s..%s)"):format(tostring(zLo), tostring(zHi)))

local flatHole = #hole > 0
for _, q in ipairs(hole) do
  if not (flatQuad(q) and q[2] == 0) then flatHole = false end
end
check(flatHole, "a ladder hole in the floor under a cliff stays flat on the floor")

local plain = build({})
local fold = false
for _, q in ipairs(plain) do
  if slotOf(q) == 2 and flatQuad(q) then fold = true end
end
check(fold, "a ladder outside the covered set keeps its flat floor tile")

local function cacheChecks()
  local GameVersion = require("src.core.GameVersion")
  GameVersion.set("firered")
  local Cache = require("tests.game3_cache")
  Cache.use("firered")
  if not Cache.root("scripts/events.lua", { native = true }) then
    print("[skip] gen3_wall_ladder_test cache checks: " .. tostring(Cache.reason or "no imported FireRed cache"))
    return
  end
  Cache.mount("scripts/events.lua", { native = true })
  local Snapshot = V.gen3("Snapshot")
  local Dataset = require("src.core.game3.dataset")
  local game = { data = {} }
  Dataset.hydrate(game)
  local Native = require("src.core.game3.tileset_native")
  local Pack = require("src.import.gba.native_pack")
  local Palette = require("src.core.game3.palette")
  local Extract = require("src.import.gba.extract_island1")
  local nativeRoot = Extract.NATIVE_ROOT or (Extract.CACHE_ROOT .. "/native")
  local function bindTileset(pair)
    if not pair or Native._pairs[pair] then return end
    local path = nativeRoot .. "/" .. pair
    local blob, pals = Native._cache:read(path .. "/mids.idx"), Native._cache:read(path .. "/palettes.bin")
    if not (blob and pals) then return end
    local idx = Pack.decodeIdx(blob)
    local _, bgr = Palette.load(pals)
    if not (idx and bgr) then return end
    local ts = { pair = pair, cols = idx.atlasCols, rows = idx.atlasRows, idxBlob = blob, bgr = bgr,
      overBlob = Native._cache:read(path .. "/mids_over.idx"), midToSlot = {}, imageData = {} }
    for i, mid in ipairs(idx.midIds) do ts.midToSlot[mid] = i - 1 end
    Native._pairs[pair] = ts
  end
  local Map = require("src.core.game3.map")
  local ids = {}
  for id in pairs(game.data.maps or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  local MB = require("src.core.game3.mb")
  local Interaction = require("src.core.game3.scripting.interaction_scripts")
  local function midOf(snap, x, y) return snap.mids[(y + snap.R) * snap.w + x + snap.R] end
  local function quadsAt(list, snap, x, set)
    local slots = {}
    for m in pairs(set) do slots[snap.midToSlot[m] or -1] = true end
    local texW, out = snap.cols * 16, {}
    for _, q in ipairs(list) do
      local cx = (q[1] + q[4] + q[7] + q[10]) / 64
      local u = (q[13] + q[15] + q[17] + q[19]) / 4
      local v = (q[14] + q[16] + q[18] + q[20]) / 4
      local slot = math.floor(u * texW / 16) + snap.cols * math.floor(v * snap.atlasH / 16)
      if cx > x and cx < x + 1 and slots[slot] then out[#out + 1] = q end
    end
    return out
  end
  local function shape(mine)
    local planar, anyFlat, allFlat, p = #mine >= 2, false, true, nil
    for _, q in ipairs(mine) do
      if flatQuad(q) then anyFlat = true else allFlat = false end
      p = p or corners(q)
    end
    if p and planar then
      local ux, uy, uz = p[2][1] - p[1][1], p[2][2] - p[1][2], p[2][3] - p[1][3]
      local vx, vy, vz = p[4][1] - p[1][1], p[4][2] - p[1][2], p[4][3] - p[1][3]
      local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
      local len = math.sqrt(nx * nx + ny * ny + nz * nz)
      for _, q in ipairs(mine) do
        for _, c in ipairs(corners(q)) do
          local d = ((c[1] - p[1][1]) * nx + (c[2] - p[1][2]) * ny + (c[3] - p[1][3]) * nz) / len
          if math.abs(d) > 1e-3 then planar = false end
        end
      end
    end
    return planar, anyFlat, allFlat
  end
  local function cliffAbove(P, x, y)
    local g = E3ds.cell(P, x, y - 1)
    if not g then return false end
    local here = E3ds.cell(P, x, y)
    local fl = here and here[1] or 0
    for c = 1, 5 do
      if g[20 + c] ~= fl or g[c] - fl < 8 then return false end
    end
    return true
  end
  local function levelWith(P, x, y)
    local g, here = E3ds.cell(P, x, y - 1), E3ds.cell(P, x, y)
    local fl = here and here[1] or 0
    for i = 1, 25 do
      if (g and g[i] or 0) ~= fl or (here and here[i] or 0) ~= fl then return false end
    end
    return true
  end
  local faces, level, bent, flatOnLevel, other, bare = 0, 0, {}, {}, {}, {}
  local seen, diglett, holes, liftedHoles = {}, nil, 0, {}
  for _, id in ipairs(ids) do
    local def = game.data.maps[id]
    pcall(Map.ensureMidLayout, game, id, def)
    bindTileset(Snapshot.pairOf(def))
    local ok, snap = pcall(Snapshot.build, game, id, 1)
    if ok and snap and snap.ladder then
      local hits, open = {}, {}
      local beh = Interaction.behaviors[snap.pair]
      for y = 1, snap.H - 1 do
        for x = 0, snap.W - 1 do
          local m = midOf(snap, x, y)
          if snap.ladder[m] then
            hits[#hits + 1] = { x, y }
          elseif m >= 0 and MB.nameOf(beh[m]) == "LADDER" then
            open[#open + 1] = { x, y }
          end
        end
      end
      if #hits > 0 or #open > 0 then
        quads = {}
        local okB, err = pcall(Mesher.build, snap, {})
        if not okB then bent[#bent + 1] = id .. " build " .. tostring(err) end
        local list = quads
        local P = E3ds.parse(snap.e3ds or Derive.build(snap))
        if id == "FR_DIGLETTS_CAVE_B1F" then diglett = snap end
        for _, h in ipairs(open) do
          if cliffAbove(P, h[1], h[2]) then
            holes = holes + 1
            local _, anyFlat, allFlat = shape(quadsAt(list, snap, h[1], { [midOf(snap, h[1], h[2])] = true }))
            if not (anyFlat and allFlat) then liftedHoles[#liftedHoles + 1] = id .. " " .. h[1] .. "," .. h[2] end
          end
        end
        for _, h in ipairs(hits) do
          local x, y = h[1], h[2]
          local key = id .. " " .. x .. "," .. y
          seen[key] = true
          local mine = quadsAt(list, snap, x, { [midOf(snap, x, y)] = true, [midOf(snap, x, y - 1)] = true })
          local planar, anyFlat = shape(mine)
          if cliffAbove(P, x, y) then
            faces = faces + 1
            if not (planar and not anyFlat) then bent[#bent + 1] = key end
            local footY, footZ = math.huge, nil
            for _, q in ipairs(mine) do
              for _, c in ipairs(corners(q)) do
                if c[2] < footY then footY, footZ = c[2], c[3] end
              end
            end
            local floored = false
            for _, q in ipairs(list) do
              local cx = (q[1] + q[4] + q[7] + q[10]) / 64
              local cz = (q[3] + q[6] + q[9] + q[12]) / 4
              if flatQuad(q) and q[2] == footY and cx > x and cx < x + 1 and footZ and cz > footZ and cz < footZ + 16 then
                floored = true
              end
            end
            if not floored then bare[#bare + 1] = key end
          elseif levelWith(P, x, y) then
            level = level + 1
            local own = quadsAt(list, snap, x, { [midOf(snap, x, y)] = true })
            local _, ownFlat, ownAll = shape(own)
            if not (ownFlat and ownAll) then flatOnLevel[#flatOnLevel + 1] = key end
          else
            other[#other + 1] = key
          end
        end
      end
    end
  end
  for _, b in ipairs(bent) do print("  bent " .. b) end
  for _, b in ipairs(flatOnLevel) do print("  not flat " .. b) end
  print(("  %d covered FRLG ladders on a cliff face, %d on level ground, %d on other derived relief"):format(faces, level, #other))
  for _, o in ipairs(other) do print("  other " .. o) end
  check(faces >= 15 and #bent == 0, "every covered FRLG ladder under a cliff face is one upright panel on it")
  for _, b in ipairs(bare) do print("  no floor " .. b) end
  check(#bare == 0, "the cell in front of every FRLG wall ladder panel keeps a floor")
  check(level >= 30 and #flatOnLevel == 0, "covered FRLG ladders with no cliff above stay flat on the floor")
  check(seen["FR_DIGLETTS_CAVE_B1F 3,3"] and seen["FR_DIGLETTS_CAVE_B1F 82,71"], "both Diglett's Cave B1F wall ladders are covered")
  local beh = diglett and Interaction.behaviors[diglett.pair]
  check(diglett and MB.nameOf(beh[midOf(diglett, 3, 3)]) == "LADDER" and diglett.ladder[midOf(diglett, 3, 3)]
    and not diglett.ladder[midOf(diglett, 3, 2)], "the covered ladder set comes from the cached metatile layer types")
  for _, h in ipairs(liftedHoles) do print("  lifted hole " .. h) end
  check(holes >= 1 and #liftedHoles == 0, ("FRLG ladder holes under a cliff face stay flat on the floor (%d)"):format(holes))
end
cacheChecks()

if failed > 0 then
  print(("[FAIL] %d gen3 wall ladder checks failed"):format(failed))
  os.exit(1)
end
print("[ok] gen3 wall ladder")
