package.path = "./?.lua;./?/init.lua;" .. package.path
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
local SELF = arg and arg[0] or ""

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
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

local version = arg and arg[1]
if not version then
  local Derive = V.gen3("Derive")
  local text = V.read("gen3/fixes/rse/MOSSDEEP_CITY.txt")
  check(text ~= nil, "Mossdeep relief fix exists")
  local F = Derive.fixes(text or "", 80, 40)
  local function rows(g)
    local out = {}
    for j = 0, 4 do
      local v = g[j * 5 + 1]
      for k = 2, 5 do if g[j * 5 + k] ~= v then return nil end end
      out[#out + 1] = v
    end
    return table.concat(out, ",")
  end
  local want = { [17] = "128,124,120,116,112", [18] = "112,108,104,100,96", [20] = "96,92,88,84,80",
    [21] = "80,76,72,68,64" }
  for y, r in pairs(want) do
    for x = 63, 65 do
      local g = F.grid[y * 80 + x]
      check(g and rows(g) == r, ("Space Center stairs %d,%d step %s"):format(x, y, r))
    end
  end
  for x = 60, 71 do
    local g = F.grid[19 * 80 + x]
    check(g and rows(g) == "96,96,96,96,96", ("landing %d,19 is flat between plateau and town"):format(x))
  end
  check(text and not text:find("level", 1, true), "no level lines, so Emerald's exact Mossdeep blob is never rewritten")
  for _, v in ipairs({ "ruby", "sapphire", "emerald" }) do
    local ok = os.execute(("luajit %q %s"):format(SELF, v))
    check(ok == true or ok == 0, v .. " Mossdeep relief")
  end
  if failed > 0 then
    print(("gen3_rs_mossdeep_relief_test: %d failed"):format(failed))
    os.exit(1)
  end
  print("gen3_rs_mossdeep_relief_test: all passed")
  os.exit(0)
end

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
  print(("[skip] gen3_rs_mossdeep_relief_test %s: %s"):format(version, tostring(Cache.reason or "no imported cache")))
  os.exit(0)
end
Cache.mount("scripts/events.lua", { native = true })
for _, m in ipairs({ "party_chrome", "bag_chrome", "summary_chrome", "pc_chrome", "shop_chrome", "battle_chrome",
  "pokedex_chrome", "trainer_card", "tm_case_chrome", "berry_pouch_chrome", "rs.party_chrome" }) do
  package.loaded["src.ui.game3." .. m] = {}
end

local Snapshot, Derive, E3ds, Actors = V.gen3("Snapshot"), V.gen3("Derive"), V.gen3("E3ds"), V.gen3("Actors")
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
local id
for k in pairs(game.data.maps or {}) do
  if tostring(k):match("^%u%u_MOSSDEEP_CITY$") then id = k end
end
check(id ~= nil, version .. " has Mossdeep City")
if not id then os.exit(1) end
local def = game.data.maps[id]
pcall(Map.ensureMidLayout, game, id, def)
bindTileset(Snapshot.pairOf(def))
local snap = Snapshot.build(game, id, 1)
check(snap ~= nil, version .. " " .. id .. " snapshots headless")
if not snap then os.exit(1) end

local emerald = version == "emerald"
local blob = snap.e3ds
if emerald then
  local key = E3ds.resolve(E3ds.key(def.midLayout), true)
  local raw = E3ds.blob(E3ds.variant(id)) or E3ds.blob(key)
  check(snap.source ~= "derive" and snap.source ~= "transfer", "Emerald Mossdeep keeps its baked relief")
  check(raw ~= nil and blob == raw, "Emerald Mossdeep relief is the untouched 3DS blob")
else
  check(snap.source == "transfer", version .. " Mossdeep borrows Emerald relief through the transfer")
  blob = Derive.build(snap)
end
local P = E3ds.parse(blob)
check(P ~= nil, version .. " Mossdeep relief parses")
if not P then os.exit(1) end
local base = P.base / 16
local lift, last, steady = {}, math.huge, true
local y0, y1, landing = 16, 23, 19
if emerald then y0, y1, landing = 17, 24, 20 end
for y = y0, y1 do
  local fx, fz = 64.5, y + 0.5
  local v = E3ds.liftAt(P, fx, fz, base) + Actors.cardPush(P, fx, fz, 0.5, 2, base)
  lift[#lift + 1] = ("%.2f"):format(v)
  if v > last + 1e-6 then steady = false end
  last = v
end
print(("  %s lift x=64 y=%d..%d: %s"):format(id, y0, y1, table.concat(lift, " ")))
check(steady, version .. " the Space Center stairs only go down from the plateau to the town")
local mid = E3ds.liftAt(P, 64.5, landing + 0.5, base) + Actors.cardPush(P, 64.5, landing + 0.5, 0.5, 2, base)
check(mid > 4 and mid < 8, ("%s the landing at row %d sits between the town and the plateau (%.2f)"):format(version, landing, mid))

if failed > 0 then
  print("[test] FAILED " .. failed)
  os.exit(1)
end
os.exit(0)
