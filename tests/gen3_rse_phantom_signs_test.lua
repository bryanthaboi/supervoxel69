package.path = "./?.lua;./?/init.lua;" .. package.path
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local SELF = arg and arg[0] or ""

local version = arg and arg[1]
if not version then
  local failed = 0
  for _, v in ipairs({ "emerald", "ruby", "sapphire" }) do
    local ok = os.execute(("luajit %q %s"):format(SELF, v))
    if ok ~= true and ok ~= 0 then failed = failed + 1 end
  end
  if failed > 0 then
    print("[test] FAILED " .. failed)
    os.exit(1)
  end
  print("[test] all passed")
  os.exit(0)
end
local list = arg[2] == "--list"

local md5hex = require("src.core.game3.palette")._md5hex
local gfx = setmetatable({}, { __index = function() return function() end end })
gfx.newQuad = function() return {} end
local CacheBlob = require("src.import.CacheBlob")
_G.love = { graphics = gfx, data = { hash = function(_, s) return s end, encode = function(_, _, s) return md5hex(s) end,
  decompress = function(_, _, raw) return CacheBlob.inflate(raw) end } }

require("src.core.GameVersion").set(version)
local Cache = require("tests.game3_cache")
Cache.use(version)
if not Cache.root("scripts/events.lua", { native = true }) then
  print(("[skip] gen3_rse_phantom_signs_test %s: %s"):format(version, tostring(Cache.reason or "no imported cache")))
  os.exit(0)
end
Cache.mount("scripts/events.lua", { native = true })
for _, m in ipairs({ "party_chrome", "bag_chrome", "summary_chrome", "pc_chrome", "shop_chrome", "battle_chrome",
  "pokedex_chrome", "trainer_card", "tm_case_chrome", "berry_pouch_chrome" }) do
  package.loaded["src.ui.game3." .. m] = {}
end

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

local Snapshot, Signs = V.gen3("Snapshot"), V.gen3("Signs")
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
    overBlob = Native._cache:read(path .. "/mids_over.idx"), midToSlot = {}, imageData = { getPixel = function() return 0, 0, 0, 0 end } }
  for i, mid in ipairs(idx.midIds) do ts.midToSlot[mid] = i - 1 end
  Native._pairs[pair] = ts
end

local Map = require("src.core.game3.map")
local ids = {}
for id in pairs(game.data.maps or {}) do ids[#ids + 1] = id end
table.sort(ids)

local maps, records, errs, phantoms, wrong = 0, 0, {}, {}, {}
for _, id in ipairs(ids) do
  local def = game.data.maps[id]
  pcall(Map.ensureMidLayout, game, id, def)
  bindTileset(Snapshot.pairOf(def))
  local ok, snap = pcall(Snapshot.build, game, id, 1)
  if not ok then
    errs[#errs + 1] = id
  elseif snap and snap.e3ds then
    local recs = Signs.records(snap.e3ds)
    if recs and #recs > 0 then
      maps = maps + 1
      local cart = {}
      for _, b in ipairs(def.bgEvents or {}) do
        if b.type == "sign" then cart[b.y * 256 + b.x] = true end
      end
      local fix = Snapshot.signFixes(id)
      for k, at in pairs(fix.nosign) do
        if cart[k] then wrong[#wrong + 1] = id .. " " .. at end
      end
      local out = {}
      for _, r in ipairs(recs) do
        records = records + 1
        local k = r.y * 256 + r.x
        if not cart[k] and not fix.nosign[k] and not fix.prop[k] then
          out[#out + 1] = list and ("%d,%d/f%d"):format(r.x, r.y, r.flags) or ("%d,%d"):format(r.x, r.y)
        end
      end
      if #out > 0 then phantoms[#phantoms + 1] = { id = id, cells = out } end
    end
  end
end

if list then
  for _, p in ipairs(phantoms) do print(("[phantom] %s %s"):format(p.id, table.concat(p.cells, " "))) end
end

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end
check(#errs == 0, version .. " every map snapshots headless" .. (#errs > 0 and (": " .. table.concat(errs, ", ")) or ""))
check(maps >= 20, ("%s maps carrying 3DS sign records (%d, %d records)"):format(version, maps, records))
local n = 0
for _, p in ipairs(phantoms) do
  n = n + #p.cells
  if not list then print(("  %s %s"):format(p.id, table.concat(p.cells, " "))) end
end
check(n == 0, ("%s every 3DS sign record is a cart sign, a nosign fix or a listed prop (%d unaccounted)"):format(version, n))
for _, w in ipairs(wrong) do print("  " .. w) end
check(#wrong == 0, ("%s no nosign line removes a cart sign (%d)"):format(version, #wrong))

if failed > 0 then
  print("[test] FAILED " .. failed)
  os.exit(1)
end
os.exit(0)
