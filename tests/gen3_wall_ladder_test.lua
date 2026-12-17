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
local CacheBlob = require("src.import.CacheBlob")
_G.love = { graphics = gfx, data = { hash = function(_, s) return s end, encode = function(_, _, s) return md5hex(s) end,
  decompress = function(_, _, raw) return CacheBlob.inflate(raw) end } }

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

local function ladderShape(list, x)
  local mine = {}
  for _, q in ipairs(list) do
    local s = slotOf(q)
    local cx = (q[1] + q[4] + q[7] + q[10]) / 64
    if (s == 1 or s == 2) and cx > x and cx < x + 1 then mine[#mine + 1] = q end
  end
  local p, planar, up, lo, hi = mine[1] and corners(mine[1]), #mine >= 2, true, math.huge, -math.huge
  if p then
    local ux, uy, uz = p[2][1] - p[1][1], p[2][2] - p[1][2], p[2][3] - p[1][3]
    local vx, vy, vz = p[4][1] - p[1][1], p[4][2] - p[1][2], p[4][3] - p[1][3]
    local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    local len = math.sqrt(nx * nx + ny * ny + nz * nz)
    for _, q in ipairs(mine) do
      if flatQuad(q) then up = false end
      for _, c in ipairs(corners(q)) do
        if len == 0 or math.abs(((c[1] - p[1][1]) * nx + (c[2] - p[1][2]) * ny + (c[3] - p[1][3]) * nz) / len) > 1e-3 then
          planar = false
        end
        lo, hi = math.min(lo, c[2]), math.max(hi, c[2])
      end
    end
  end
  return planar and up, lo, hi
end

local RW, RH = 7, 7
local rw = RW + 2 * R
local roomRows = { "1111111", "1111111", "1144111", "1144211", "1144311", "1111111", "1111111" }
local roomMids, roomRing, roomBits = {}, {}, {}
for y = -R, RH + R - 1 do
  for x = -R, RW + R - 1 do
    local inside = x >= 0 and y >= 0 and x < RW and y < RH
    local i = (y + R) * rw + (x + R)
    roomMids[i] = inside and tonumber(roomRows[y + 1]:sub(x + 1, x + 1)) or ROCK
    roomRing[i] = not inside
  end
end
for y = 0, RH - 1 do
  for x = 0, RW - 1 do
    local m = roomMids[(y + R) * rw + x + R]
    roomBits[#roomBits + 1] = string.char(((m == ROCK or m == TOP) and 16 or 0) + 3)
  end
end
local header = "SV3I" .. "\0\0" .. string.char(COLS, 0) .. "\0\0\0\0"
local slotList, pix = {}, {}
for k = 0, COLS - 1 do slotList[#slotList + 1] = string.char(k, 0) end
for _ = 0, COLS * 256 - 1 do pix[#pix + 1] = string.char(1) end
local function room(ladder)
  quads = {}
  local snap = { W = RW, H = RH, R = R, w = rw, h = RH + 2 * R, mids = roomMids, ringMask = roomRing, water = {},
    midToSlot = { [ROCK] = 0, [TOP] = 1, [LADDER] = 2, [FLOOR] = 3, [HOLE] = 4 },
    cols = COLS, atlasW = COLS * 16, atlasH = 16, outdoor = false, indoor = false,
    cellBits = table.concat(roomBits), jump = {}, door = {}, cave = {}, sides = {},
    art = { hash = "ladderroom", idx = header .. table.concat(slotList) .. table.concat(pix), bgr = { [0] = { [0] = 0, [1] = 0x4210 } } },
    derive = true, source = "derive", deriveKey = "ladderroom", ladder = ladder }
  local ok, err = pcall(Mesher.build, snap, {})
  check(ok, "a derived room with a corner ladder builds headless" .. (ok and "" or (": " .. tostring(err))))
  return quads, E3ds.parse(Derive.build(snap))
end
local roomList, RP = room({ [LADDER] = true })
local panel, plo, phi = ladderShape(roomList, 4)
check(panel and plo == 0 and phi == 24, ("a ladder against a derived rock corner is one upright panel (y %s..%s)"):format(plo, phi))
local corner = E3ds.cell(RP, 4, 3)
local faceCols, openCol = corner ~= nil, corner ~= nil
if corner then
  for r = 0, 4 do
    for k = 2, 5 do if corner[r * 5 + k] ~= face[r * 5 + 1] then faceCols = false end end
    if corner[r * 5 + 1] ~= 0 then openCol = false end
  end
end
check(faceCols, "the rock cell above a corner ladder derives a plain south face")
check(openCol, "the face leaves the edge it shares with the walkable floor beside it on the floor")
local dry = true
for y = 2, 4 do
  for x = 2, 3 do if E3ds.cell(RP, x, y) then dry = false end end
end
check(dry, "no walkable floor cell in the room picks up relief")
local roomPlain = room({})
local plainPanel = ladderShape(roomPlain, 4)
check(not plainPanel, "a corner ladder outside the covered set keeps the old draping")

local ridge = { 0, 0, 0, 0, 0, 24, 24, 24, 24, 0, 16, 16, 16, 16, 0, 8, 8, 8, 8, 0, 0, 0, 0, 0, 0 }
cells = {}
for y = 0, 1 do
  for x = 0, W - 1 do cells[#cells + 1] = { x, y, flat } end
end
for x = 1, 4 do cells[#cells + 1] = { x, 2, x == 2 and ridge or face } end
local ridgeList = build({ [LADDER] = true })
local rp, rlo, rhi = ladderShape(ridgeList, 2)
check(rp and rlo == 0 and rhi == 24, ("a ladder under a rock ridge stands on the ridge's south face (y %s..%s)"):format(rlo, rhi))

local lowRamp, highRamp, crest = {}, {}, {}
for r = 0, 4 do
  for k = 1, 5 do
    lowRamp[r * 5 + k], highRamp[r * 5 + k], crest[r * 5 + k] = 16 - 4 * r, 32 - 4 * r, 32
  end
end
cells = {}
for x = 0, W - 1 do
  cells[#cells + 1] = { x, 0, crest }
  cells[#cells + 1] = { x, 1, highRamp }
end
for x = 1, 4 do cells[#cells + 1] = { x, 2, lowRamp } end
local rampList = build({ [LADDER] = true })
local mp, mlo, mhi = ladderShape(rampList, 2)
check(mp and mlo == 0 and mhi == 32, ("a ladder on a two-cell ramp face climbs the whole face (y %s..%s)"):format(mlo, mhi))

local VERSIONS = { "firered", "leafgreen", "emerald", "ruby", "sapphire" }
local MIN = { firered = { 29, 36 }, leafgreen = { 29, 36 }, emerald = { 30, 15 }, ruby = { 14, 8 }, sapphire = { 14, 8 } }
local KNOWN = {
  firered = { "FR_DIGLETTS_CAVE_B1F 3,3", "FR_DIGLETTS_CAVE_B1F 82,71", "FR_NAVEL_ROCK_BASE_PATH_B2F 4,4", "FR_CERULEAN_CAVE_1F 2,4" },
  leafgreen = { "FR_DIGLETTS_CAVE_B1F 3,3", "FR_DIGLETTS_CAVE_B1F 82,71" },
  emerald = { "EM_VICTORY_ROAD_B1F 8,3", "EM_METEOR_FALLS_B1F_1R 5,6" },
  ruby = { "RU_VICTORY_ROAD_B1F 8,3" },
  sapphire = { "SA_VICTORY_ROAD_B1F 8,3" },
}

local function cacheChecks(version)
  local GameVersion = require("src.core.GameVersion")
  GameVersion.set(version)
  local Cache = require("tests.game3_cache")
  Cache.use(version)
  if not Cache.root("scripts/events.lua", { native = true }) then
    print("[skip] gen3_wall_ladder_test " .. version .. " cache checks: " .. tostring(Cache.reason or "no imported cache"))
    return
  end
  Cache.mount("scripts/events.lua", { native = true })
  for _, m in ipairs({ "party_chrome", "bag_chrome", "summary_chrome", "pc_chrome", "shop_chrome", "battle_chrome",
    "pokedex_chrome", "trainer_card", "tm_case_chrome", "berry_pouch_chrome" }) do
    package.loaded["src.ui.game3." .. m] = package.loaded["src.ui.game3." .. m] or {}
  end
  package.loaded["src.ui.game3.rs.party_chrome"] = package.loaded["src.ui.game3.rs.party_chrome"] or {}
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
  local texH
  local function quadsAt(list, snap, x, y, set)
    local slots = {}
    for m in pairs(set) do slots[snap.midToSlot[m] or -1] = true end
    local texW, out = snap.cols * 16, {}
    for _, q in ipairs(list) do
      local cx = (q[1] + q[4] + q[7] + q[10]) / 64
      local cz = (q[3] + q[6] + q[9] + q[12] - (1 - LEAN) * (q[2] + q[5] + q[8] + q[11])) / 64
      local u = (q[13] + q[15] + q[17] + q[19]) / 4
      local v = (q[14] + q[16] + q[18] + q[20]) / 4
      local slot = math.floor(u * texW / 16) + snap.cols * math.floor(v * texH / 16)
      if cx > x and cx < x + 1 and cz > y - 2 and cz < y + 1 and slots[slot] then out[#out + 1] = q end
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
    local top = -math.huge
    for r = 0, 4 do top = math.max(top, g[r * 5 + 3]) end
    return g[23] == fl and top - fl >= 8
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
  local seen, holes, liftedHoles, layered = {}, 0, {}, nil
  for _, id in ipairs(ids) do
    local def = game.data.maps[id]
    pcall(Map.ensureMidLayout, game, id, def)
    bindTileset(Snapshot.pairOf(def))
    local ok, snap = pcall(Snapshot.build, game, id, 1)
    if ok and snap and snap.ladder and (snap.e3ds or snap.derive) then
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
        texH = okB and err and err.decisions and err.decisions.texH or snap.atlasH
        local list = quads
        local P = E3ds.parse(snap.e3ds or Derive.build(snap))
        for _, h in ipairs(open) do
          if cliffAbove(P, h[1], h[2]) then
            holes = holes + 1
            local _, anyFlat, allFlat = shape(quadsAt(list, snap, h[1], h[2], { [midOf(snap, h[1], h[2])] = true }))
            if not (anyFlat and allFlat) then liftedHoles[#liftedHoles + 1] = id .. " " .. h[1] .. "," .. h[2] end
          end
        end
        for _, h in ipairs(hits) do
          local x, y = h[1], h[2]
          local key = id .. " " .. x .. "," .. y
          seen[key] = true
          local lm = midOf(snap, x, y)
          if not layered and Interaction.layers[snap.pair][lm] == 1 and MB.nameOf(beh[lm]) == "LADDER" then
            layered = not snap.ladder[midOf(snap, x, y - 1)]
          end
          local mine, panel, loose = quadsAt(list, snap, x, y, { [lm] = true, [midOf(snap, x, y - 1)] = true }), {}, false
          for _, q in ipairs(mine) do
            local nudged = true
            for _, c in ipairs(corners(q)) do
              local z = (c[3] - (1 - LEAN) * c[2]) % 2
              if math.abs(z - 0.25) > 1e-3 then nudged = false end
            end
            if nudged then panel[#panel + 1] = q end
          end
          for _, q in ipairs(quadsAt(list, snap, x, y, { [lm] = true })) do
            local inPanel = false
            for _, p in ipairs(panel) do if p == q then inPanel = true end end
            if not inPanel then loose = true end
          end
          local planar, anyFlat = shape(panel)
          if loose then planar = false end
          mine = panel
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
              if flatQuad(q) and math.abs(q[2] - footY) < 1e-3 and cx > x and cx < x + 1 and footZ and cz > footZ and cz < footZ + 16 then
                floored = true
              end
            end
            if not floored then bare[#bare + 1] = key end
          elseif levelWith(P, x, y) then
            level = level + 1
            local own = quadsAt(list, snap, x, y, { [lm] = true })
            local _, ownFlat, ownAll = shape(own)
            if not (ownFlat and ownAll) then flatOnLevel[#flatOnLevel + 1] = key end
          else
            other[#other + 1] = key
          end
        end
      end
    end
  end
  local min = MIN[version]
  for _, b in ipairs(bent) do print("  bent " .. b) end
  for _, b in ipairs(flatOnLevel) do print("  not flat " .. b) end
  for _, o in ipairs(other) do print("  other " .. o) end
  print(("  %s: %d covered ladders on a cliff face, %d on level ground, %d on other relief"):format(version, faces, level, #other))
  check(faces >= min[1] and #bent == 0, version .. ": every covered wall ladder under a cliff face is one upright panel on it")
  check(#other == 0, version .. ": every covered wall ladder sits on a cliff face or on level ground")
  for _, b in ipairs(bare) do print("  no floor " .. b) end
  check(#bare == 0, version .. ": the cell in front of every wall ladder panel keeps a floor")
  check(level >= min[2] and #flatOnLevel == 0, version .. ": covered ladders with no cliff above stay flat on the floor")
  local known = true
  for _, k in ipairs(KNOWN[version]) do
    if not seen[k] then
      known = false
      print("  missing " .. k)
    end
  end
  check(known, version .. ": the known wall ladders are in the covered set")
  check(layered == true, version .. ": the covered ladder set comes from the cached metatile layer types")
  for _, h in ipairs(liftedHoles) do print("  lifted hole " .. h) end
  check(holes >= 1 and #liftedHoles == 0, ("%s: ladder holes under a cliff face stay flat on the floor (%d)"):format(version, holes))
end

if arg[1] then
  cacheChecks(arg[1])
else
  local lua = arg[-1] or "luajit"
  for _, v in ipairs(VERSIONS) do
    local pipe = io.popen(("%s %s %s 2>&1"):format(lua, arg[0], v))
    local ran, tail = false, {}
    for line in pipe:lines() do
      local mine = line:find("^%[ok%] " .. v .. ":") or line:find("^%[FAIL%] " .. v .. ":")
      if mine or line:find("^%[skip%] ") then ran = true end
      if mine or line:find("^%[skip%] ") or line:find("^  ") then print(line) end
      if line:find("^%[FAIL%] " .. v .. ":") then failed = failed + 1 end
      tail[#tail + 1] = line
      if #tail > 6 then table.remove(tail, 1) end
    end
    pipe:close()
    if not ran then
      for _, l in ipairs(tail) do print("  " .. l) end
    end
    check(ran, v .. ": the cache checks ran to the end or skipped")
  end
end

if failed > 0 then
  print(("[FAIL] %d gen3 wall ladder checks failed"):format(failed))
  os.exit(1)
end
print("[ok] gen3 wall ladder")
