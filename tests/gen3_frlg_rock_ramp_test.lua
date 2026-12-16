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

local GameVersion = require("src.core.GameVersion")
GameVersion.set("firered")
local Cache = require("tests.game3_cache")
Cache.use("firered")
if not Cache.root("scripts/events.lua", { native = true }) then
  print("[skip] gen3_frlg_rock_ramp_test: " .. tostring(Cache.reason or "no imported FireRed cache"))
  os.exit(0)
end
Cache.mount("scripts/events.lua", { native = true })

local V = {}
local loaded = {}
function V.require() return {} end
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

local Snapshot, Derive, E3ds = V.gen3("Snapshot"), V.gen3("Derive"), V.gen3("E3ds")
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

local wetMemo = {}
local function wetOf(pair, mid)
  local w = wetMemo[pair]
  if w == nil then
    w = false
    local src = Native._cache:read(nativeRoot .. "/" .. pair .. "/anim_manifest.lua")
    local man = src and load(src, "@anim_manifest.lua", "t", {})()
    local bank = type(man) == "table" and man.water
    local rgba = bank and Native._cache:read(nativeRoot .. "/" .. pair .. "/anim_water.rgba")
    if rgba then
      w = { rgba = rgba, frames = bank.frames, n = #bank.mids, at = {} }
      for i, m in ipairs(bank.mids) do w.at[m] = i - 1 end
    end
    wetMemo[pair] = w
  end
  local mi = w and w.at[mid]
  if not mi then return nil end
  local set = {}
  for f = 0, w.frames - 1 do
    local off = (f * w.n + mi) * 1024
    for p = 0, 255 do
      local r, _, b = w.rgba:byte(off + p * 4 + 1, off + p * 4 + 3)
      if math.floor(b / 8) - math.floor(r / 8) >= 6 then set[p] = true end
    end
  end
  return set
end

local Map = require("src.core.game3.map")
local ids = {}
for id, def in pairs(game.data.maps or {}) do
  if Snapshot.outdoor(def) and not Snapshot.indoor(def) then ids[#ids + 1] = id end
end
table.sort(ids)

local WATER, CLIFF = Derive.ROLE.water, Derive.ROLE.cliff
local maps, errs, hits, laps, wetLumps, seaRamps, seaRocks = 0, {}, {}, {}, 0, {}, 0

local function landPixels(art, midToSlot, mid)
  local byte, floor = string.byte, math.floor
  local slot = art and midToSlot[mid]
  if not slot then return nil end
  local idx, over = art.idx, art.over
  local count = byte(idx, 7) + byte(idx, 8) * 256
  local ocount = over and (byte(over, 7) + byte(over, 8) * 256) or 0
  local n = 0
  for p = 0, 255 do
    local b = over and slot < ocount and byte(over, 13 + ocount * 2 + slot * 256 + p) or 0
    if not b or b % 16 == 0 then b = byte(idx, 13 + count * 2 + slot * 256 + p) end
    local pal = art.bgr[floor(b / 16)]
    local c = pal and pal[b % 16] or 0
    if floor(c / 1024) % 32 < math.max(c % 32, floor(c / 32) % 32) then n = n + 1 end
  end
  return n
end
for _, id in ipairs(ids) do
  local def = game.data.maps[id]
  pcall(Map.ensureMidLayout, game, id, def)
  bindTileset(Snapshot.pairOf(def))
  local ok, snap = pcall(Snapshot.build, game, id, 1)
  if not ok then
    errs[#errs + 1] = id
  elseif snap and snap.derive then
    local lap = {}
    local Props = V.gen3("Props")
    local S, D = Props.set(snap.frlgProps), Props.data()
    for k, sg in pairs(snap.signs or {}) do
      local l = sg.lump and S and S.lumps[sg.lump.mid]
      local sea = l and D.lumps[l[1]][4] == 1
      local wet = sea and wetOf(snap.pair, sg.lump.mid)
      if wet then
        wetLumps = wetLumps + 1
        for p in pairs(wet) do
          if (sg.lump.h[(math.floor(p / 16) + 1) * 18 + p % 16 + 1] or 0) > 0 then
            lap[#lap + 1] = ("%d,%d"):format(k % 256, math.floor(k / 256))
            break
          end
        end
      end
    end
    if #lap > 0 then laps[#laps + 1] = id .. " " .. table.concat(lap, " ") end
    local blob = Derive.build(snap)
    local P = blob and E3ds.parse(blob)
    if P then
      maps = maps + 1
      if id == "FR_ROUTE_24" or id == "FR_CERULEAN_CITY" then
        local north = id == "FR_ROUTE_24"
        local left = north and 9 or 21
        local flat, rails = true, true
        for y = north and 17 or 0,north and 39 or 4 do
          for x = left+1,left+3 do
            flat = flat and not E3ds.cell(P,x,y) and E3ds.role(P,x,y) == Derive.ROLE.floor
          end
          for _,x in ipairs({left,left+4}) do
            local g = E3ds.cell(P,x,y)
            rails = rails and g and E3ds.role(P,x,y) == Derive.ROLE.fence
              and g[13] == 5 and g[11] == 0 and g[15] == 0 and math.max(unpack(g)) == 5
          end
        end
        check(flat, id .. " Nugget Bridge deck stays level")
        check(rails, id .. " both Nugget Bridge rails rise only five pixels")
      end
      local function fence(x, y, arms)
        local sg = snap.signs and snap.signs[y * 256 + x]
        check(sg and sg.fence and sg.fence.arms == arms, id .. " fence joins at " .. x .. "," .. y)
      end
      if id == "FR_ROUTE_24" then
        fence(17, 39, 5)
      elseif id == "FR_CERULEAN_CITY" or id == "FR_ROUTE_5" then
        local city = id == "FR_CERULEAN_CITY"
        for _, x in ipairs({14, 19, 28, 33}) do fence(x, city and 39 or 0, 5) end
        if city then
          fence(29, 0, 5)
          fence(29, 4, 7)
        else
          for y = 4, 19, 5 do
            fence(19, y, 7)
            fence(28, y, 13)
          end
        end
      end
      local out, ramps = {}, {}
      for y = 0, snap.H - 1 do
        for x = 0, snap.W - 1 do
          local g = E3ds.cell(P, x, y)
          local m = snap.mids[(y + snap.R) * snap.w + x + snap.R]
          local r = E3ds.role(P, x, y)
          if g and snap.water[m] and E3ds.isSlope(g) and r ~= WATER and r ~= CLIFF then
            out[#out + 1] = ("%d,%d(r%d)"):format(x, y, r)
          end
          local sg = snap.signs and snap.signs[y * 256 + x]
          local l = sg and sg.lump and S and S.lumps[m]
          if l and D.lumps[l[1]][4] == 1 and snap.water[m] and landPixels(snap.art, snap.midToSlot, m) == 0 then
            seaRocks = seaRocks + 1
            if g and r == CLIFF and E3ds.isSlope(g) then ramps[#ramps + 1] = ("%d,%d"):format(x, y) end
          end
        end
      end
      if #out > 0 then hits[#hits + 1] = id .. " " .. table.concat(out, " ") end
      if #ramps > 0 then seaRamps[#seaRamps + 1] = id .. " " .. table.concat(ramps, " ") end
    end
  end
end

check(#errs == 0, "every outdoor FRLG map snapshots headless" .. (#errs > 0 and (": " .. table.concat(errs, ", ")) or ""))
check(maps >= 70, ("derived outdoor FRLG maps scanned (%d)"):format(maps))
for _, h in ipairs(hits) do print("  " .. h) end
check(#hits == 0, "no FRLG water cell ramps in pale water art without the water or cliff role")
check(seaRocks >= 50, ("FRLG sea rocks drawn on open water scanned (%d)"):format(seaRocks))
for _, h in ipairs(seaRamps) do print("  " .. h) end
check(#seaRamps == 0, "no FRLG sea rock drawn on open water ramps up a cliff")
check(wetLumps >= 50, ("FRLG sea rocks on animated water tiles scanned (%d)"):format(wetLumps))
for _, l in ipairs(laps) do print("  " .. l) end
check(#laps == 0, "no FRLG sea rock voxel on a pixel the water animation turns blue")

if failed > 0 then
  print("[test] FAILED " .. failed)
  os.exit(1)
end
print("[test] all passed")
os.exit(0)
