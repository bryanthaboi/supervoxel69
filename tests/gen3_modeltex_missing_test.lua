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

local okFfi, ffi = pcall(require, "ffi")
local zlib
if okFfi then
  ffi.cdef("int uncompress(unsigned char *dest, unsigned long *destLen, const unsigned char *source, unsigned long sourceLen);")
  for _, name in ipairs({ "z", "libz.so.1" }) do
    local ok, lib = pcall(ffi.load, name)
    if ok and not zlib then zlib = lib end
  end
end
if not zlib then
  print("[skip] gen3 modeltex missing: no zlib for ffi")
  os.exit(0)
end

local function inflate(raw)
  local size = #raw * 8
  while size < 64 * 1024 * 1024 do
    local buf = ffi.new("unsigned char[?]", size)
    local len = ffi.new("unsigned long[1]", size)
    local rc = zlib.uncompress(buf, len, raw, #raw)
    if rc == 0 then return ffi.string(buf, len[0]) end
    if rc ~= -5 then return nil end
    size = size * 4
  end
end

love = {
  data = {
    decompress = function(_, _, raw) return inflate(raw) end,
    hash = function(_, s) return s end,
    encode = function(_, _, s) return s end,
  },
}

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local loaded = {}
local V = {}
function V.require() return { TREE_TIER = "full" } end
function V.read(rel) return readFile(ROOT .. "/" .. rel) end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
local Models = V.gen3("Models")
local ModelTex = V.gen3("ModelTex")

local function u16(v) return string.char(v % 256, math.floor(v / 256)) end
local pal = {}
for p = 0, 15 do
  pal[p] = {}
  for c = 0, 15 do pal[p][c] = { c, c, c } end
end
local src = { tiles = { string.rep("\17", 32 * 640), string.rep("\17", 32 * 640) }, pal = pal, primaryTiles = 640 }
local hoenn = { tiles = src.tiles, pal = pal, primaryTiles = 512 }
local function pageBlob(ops)
  local page = u16(8) .. u16(1) .. ops
  return "SV3M" .. u16(1) .. u16(0) .. u16(1) .. u16(1) .. "PAGE" .. u16(#page) .. u16(0) .. page
end
local function sink() return function() end end

local w, h, stats = ModelTex.decode(pageBlob(string.char(2, 0, 1, 8)), src, sink)
check(w == 8 and h == 1 and stats and stats.palette == 8, "a fully resolved page decodes")
local mw, err = ModelTex.decode(pageBlob(string.char(2, 0, 1, 3, 3, 5)), src, sink)
check(mw == nil and type(err) == "string" and err:find("missing 5 texels", 1, true) ~= nil,
  "a FRLG page with unresolved texels is an error, not a partial image")
local hw, herr = ModelTex.decode(pageBlob(string.char(2, 0, 1, 3, 3, 5)), hoenn, sink)
check(hw == nil and type(herr) == "string" and herr:find("missing 5 texels", 1, true) ~= nil,
  "a Hoenn page with unresolved texels is an error too")
local drawn = {}
local bw = ModelTex.decode(pageBlob(string.char(2, 0, 0, 7)), hoenn, function()
  return function(x, _, _, _, _, a) drawn[#drawn + 1] = x .. ":" .. a end
end)
check(bw == 8 and table.concat(drawn, ",") == "0:255,1:255,2:255,3:255,4:255,5:255,6:255",
  "palette colour 0 (the backdrop) decodes opaque")

local past = string.char(1, 0, 0, 0) .. u16(512 + 640) .. string.char(0, 7)
local ow, oerr = ModelTex.decode(pageBlob(past), hoenn, sink)
check(ow == nil and type(oerr) == "string" and oerr:find("outside the tileset at 0,0", 1, true) ~= nil,
  "a tile past the player's tileset is an error, not a clear texel")
local cw, _, cstats = ModelTex.decode(pageBlob(past), hoenn, sink, nil, { [0] = true })
check(cw == nil, "a tag never clears a tile past the tileset")
local hole = string.char(2, 0, 1, 7, 3, 1)
local hw2, _, hstats = ModelTex.decode(pageBlob(hole), hoenn, sink, nil, { [7] = true })
check(hw2 == 8 and hstats and hstats.clear == 1 and hstats.palette == 7, "a tagged missing texel decodes clear")
local tw = ModelTex.decode(pageBlob(hole), hoenn, sink, nil, { [6] = true })
check(tw == nil, "a tag on another texel does not clear it")

local version = "emerald"
package.loaded["src.core.GameVersion"] = { get = function() return version end }
local SHRINE, R111, SOOT = "1a1921f5f514bb5c87229888c029cd8b", "2440ef1a4571c5b4cfe7f5b5c8fb78ba", "4863e9db2ee7e42291632cf9910ecb89"
check(ModelTex.clearFor(SHRINE) == nil and ModelTex.hideFor(R111) == nil, "Emerald clears and hides nothing")
check(ModelTex.pageBlob(SHRINE) == Models.blob(SHRINE), "Emerald decodes the shipped page")
local rsKeys = {}
local p = io.popen('ls "' .. ROOT .. '/gen3/e3ds"')
for line in p:lines() do
  local key = line:match("^(%x+)%.rspage%.bin$")
  if key then rsKeys[#rsKeys + 1] = key end
end
p:close()
for _, v in ipairs({ "ruby", "sapphire" }) do
  version = v
  local n = 0
  for _ in pairs(ModelTex.clearFor(SHRINE) or {}) do n = n + 1 end
  check(n == 134, v .. " clears the 134 Ever Grande shrine texels no cart has: " .. n)
  check(ModelTex.hideFor(R111) and ModelTex.hideFor(R111)[3] and ModelTex.hideFor(SOOT)[15] and ModelTex.hideFor(SOOT)[21],
    v .. " hides the Route 111 house and the Sootopolis PC and Mart")
  check(ModelTex.pageBlob(SHRINE) ~= nil and ModelTex.pageBlob(SHRINE) ~= Models.blob(SHRINE), v .. " decodes its own page")
  local bad = {}
  for _, key in ipairs(rsKeys) do
    local ok, e = ModelTex.decode(ModelTex.pageBlob(key), hoenn, sink, nil, ModelTex.clearFor(key))
    if not ok then bad[#bad + 1] = key:sub(1, 8) .. " " .. tostring(e) end
  end
  check(#rsKeys > 100 and #bad == 0, v .. ": " .. #rsKeys .. " pages decode with every missing texel tagged" ..
    (#bad > 0 and (": " .. table.concat(bad, "; ")) or ""))
end
version = "firered"
check(ModelTex.clearFor(SHRINE) == nil and ModelTex.hideFor(R111) == nil, "FireRed leaves the Hoenn rooms alone")
local lobby = ModelTex.hideFor("1295a76f0318a5800bb4aa81857952b3")
local dojo = ModelTex.hideFor("e26dbc1e6524c4f006df55e65e36d948")
check(lobby and lobby[19] and not lobby[6], "Trainer Tower keeps the counter around the new tray")
check(dojo and dojo[26] and not dojo[3], "Saffron keeps the wall without duplicate horizontal scrolls")
package.loaded["src.core.GameVersion"] = nil

local names = {}
local p = io.popen('ls "' .. ROOT .. '/gen3/e3ds"')
for line in p:lines() do
  local key = line:match("^(%x+)%.models%.bin$")
  if key then names[#names + 1] = key end
end
p:close()
table.sort(names)

local frlg = {}
for key in (readFile(ROOT .. "/gen3/e3ds/frlg_models.txt") or ""):gmatch("(%x+) [%w_]+") do frlg[key] = true end

local pages, rse, kanto, bad = 0, 0, 0, {}
for _, key in ipairs(names) do
  local blob = Models.blob(key)
  if blob and Models.pageOf(blob) then
    pages = pages + 1
    if frlg[key] then kanto = kanto + 1 else rse = rse + 1 end
    local ok, e = ModelTex.decode(blob, frlg[key] and src or hoenn, sink)
    if not ok then bad[#bad + 1] = key:sub(1, 8) .. " " .. tostring(e) end
  end
end
print(("[info] model pages %d (FRLG %d, Hoenn %d), unresolved %d"):format(pages, kanto, rse, #bad))
check(kanto > 0 and rse > 0, "shipped FRLG and Hoenn model pages were swept")
check(#bad == 0, "every model page decodes with no unresolved texel" .. (#bad > 0 and (": " .. table.concat(bad, "; ")) or ""))

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
