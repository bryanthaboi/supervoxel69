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

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local CacheBlob = require("src.import.CacheBlob")
local version = "ruby"
package.loaded["src.core.GameVersion"] = { get = function() return version end }
_G.love = { data = { decompress = function(_, _, raw) return CacheBlob.inflate(raw) end } }

local V, loaded = {}, {}
function V.require() return { TREE_TIER = "full" } end
function V.read(rel) return readFile(ROOT .. "/" .. rel) end
function V.gen3(name)
  if not loaded[name] then loaded[name] = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))(V) end
  return loaded[name]
end
local Models, ModelTex = V.gen3("Models"), V.gen3("ModelTex")

local towns = {
  { "Oldale", "76abf1fcc84209f9add8852d6ce4ae1c", 4 },
  { "Rustboro", "6c53dc7e22b64f2343721bd5056b13db", 68 },
  { "Slateport", "3d007785dae1739fa74ea873e5ef7b24", 130, "48e16fc81150df812db8a97b9f4e2d17" },
  { "Fallarbor", "e90d53d3df58b7252763331d180f8252", 9, "cafe56b931a5e581084a216b033be78c" },
  { "Verdanturf", "1a380cbbe472e96a33ab3c74823808f2", 10, "51d77ca330137dcd14cb62b3614f78b5" },
  { "Mossdeep", "a334f13a04e1846c2fe02050525e2718", 24, "fd01c7ec90b7ed312bc12b5f93fc7837" },
}
local emH = {}
local parsed = {}
for _, t in ipairs(towns) do
  local blob = Models.blob(t[2])
  local M = blob and Models.parse(blob)
  parsed[t[1]] = M
  if t[4] then
    local em = Models.parse(Models.blob(t[4]) or "")
    emH[t[1]] = em and em.pageH
  end
  check(M and #M.places == t[3], ("%s has %d Ruby/Sapphire building placements (%s)"):format(t[1], t[3],
    tostring(M and #M.places)))
  local page = ModelTex.pageBlob(t[2])
  local pw, ph = Models.pageOf(page)
  check(page and M and pw == M.pageW and ph == M.pageH, t[1] .. " ships an R/S page the size of its model page")
end

local function at(M, x, y)
  for _, p in ipairs(M and M.places or {}) do
    if p.x == x and p.y == y then return p end
  end
end
local moss = parsed.Mossdeep
check(moss and moss.w == 80 and moss.h == 40, "Mossdeep models carry the R/S map size")
check(at(moss, 27, 13) ~= nil, "Mossdeep keeps the Pokemon Center")
check(at(moss, 66, 21) ~= nil and at(moss, 66, 22) == nil, "Mossdeep house 2 sits one row up, where R/S draws it")
check(at(moss, 60, 2) == nil, "the Emerald Space Center is not placed on R/S Mossdeep")

local function topV(M, p)
  local mesh, low = p.model.mesh, math.huge
  for i = 0, mesh.nv - 1 do
    local v = Models.u16(M.blob, mesh.verts + i * 11 + 8)
    if v >= 32768 then v = v - 65536 end
    low = math.min(low, v / 32)
  end
  return p.oy + low
end

local function own(town, x, y, w, h)
  local p = at(parsed[town], x, y)
  return p ~= nil and p.model.w == w and p.model.h == h and emH[town] ~= nil
    and topV(parsed[town], p) >= emH[town]
end
check(at(parsed.Fallarbor, 6, 3) == nil or topV(parsed.Fallarbor, at(parsed.Fallarbor, 6, 3)) >= (emH.Fallarbor or 0),
  "the Emerald Battle Tent is not placed where R/S Fallarbor has its contest hall")
check(at(parsed.Verdanturf, 1, 3) == nil, "the Emerald Battle Tent is not placed on R/S Verdanturf")
check(own("Mossdeep", 60, 6, 9, 8), "R/S Mossdeep has its own Space Center office block, textured from R/S art")
check(own("Mossdeep", 35, 20, 5, 5), "R/S Mossdeep has its own Game Corner, textured from R/S art")
check(own("Slateport", 8, 8, 5, 5) and own("Fallarbor", 6, 3, 5, 5) and own("Verdanturf", 2, 3, 5, 5),
  "the three R/S contest halls stand as models textured from R/S art")
check(at(moss, 35, 20) and #(function()
  local n = {}
  for _, p in ipairs(moss.places) do if p.x == 35 and p.y == 20 then n[#n + 1] = p end end
  return n
end)() == 1, "only the R/S Game Corner stands at Mossdeep 35,20")
check(at(parsed.Verdanturf, 0, 11) and at(parsed.Verdanturf, 16, 12) and at(parsed.Verdanturf, 8, 11),
  "Verdanturf keeps the three houses whose door metatiles Emerald redrew")

check(Models.blob("338498e71c69563b79586e869614062e") == nil,
  "the R/S layout Desert Ruins shares with the Ancient Tomb gets no Desert Ruins models")

local missing = {}
for line in (readFile(ROOT .. "/gen3/e3ds/transfer.txt") or ""):gmatch("[^\n]+") do
  local from = line:match("^(%x+) ")
  if from and readFile(ROOT .. "/gen3/e3ds/" .. from .. ".models.bin") and not ModelTex.pageBlob(from) then
    missing[#missing + 1] = from:sub(1, 8)
  end
end
check(#missing == 0, "every R/S transfer layout with models has its page" ..
  (#missing > 0 and (": " .. table.concat(missing, " ")) or ""))

if failed > 0 then
  print(("gen3_rs_transfer_models_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_rs_transfer_models_test: all passed")
os.exit(0)
