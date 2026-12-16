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

local V = {}
local loaded = {}
function V.require() return {} end
function V.gen3(name)
  if loaded[name] == nil then
    local fn = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))
    loaded[name] = fn(V)
  end
  return loaded[name]
end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local Props = V.gen3("Props")
local D = Props.data()
check(D ~= nil, "frlg_props tables load")
if not D then
  print("FAILED " .. failed)
  os.exit(1)
end

local function has(list, m)
  for _, v in ipairs(list or {}) do if v == m then return true end end
  return false
end

local saffron = D.sets.saffron_city
check(has(saffron.lowers, 0x2E6) and has(saffron.lowers, 0x2EF), "tree tips over Saffron walls draw their lower layer")
local cerulean = D.sets.cerulean_city
check(has(cerulean.lowers, 0x0B4) and has(cerulean.lowers, 0x0D6) and has(cerulean.lowers, 0x10A),
  "tree tips over rock, fence and water draw their lower layer")
check(not has(cerulean.lowers, 0x00E) and not has(cerulean.lowers, 0x01C), "plain tips and crowns are not lowers")
local vermilion = D.sets.vermilion_city
check(vermilion.parts[0x0FA] and vermilion.parts[0x0FA][1] == "wide" and vermilion.parts[0x0FA][3] == 0
  and vermilion.parts[0x0FB][2] == 1, "crowns over the shore are wide tree parts")
local berry = D.sets.berry_forest
check(berry.groups.canopy and berry.parts[0x290] and berry.parts[0x2A3] and berry.tips[0x298],
  "Berry Forest has the canopy trees")
local fuchsia = D.sets.fuchsia_city
check(fuchsia.groups.acacia and fuchsia.groups.acacia.shade == 12 and fuchsia.parts[0x2F5] and fuchsia.parts[0x2F5][3] == 0 and fuchsia.parts[0x2FD]
  and fuchsia.parts[0x2FD][3] == 1 and fuchsia.tips[0x318], "Safari Zone acacias are trees")
local indigo = D.sets.indigo_plateau
check(indigo.smalls[0x303] and indigo.smalls[0x303][1] == 0x2FB and has(indigo.lowers, 0x2FB),
  "Indigo Plateau small trees are trees with their crown over the wall")
check(has(D.sets.sevii_islands_67.lowers, 0x35B), "Birth Island tree tip over the sea draws its lower layer")

local T = Props.treeTable({ outdoor = true, frlgProps = "saffron_city" })
check(T.lower ~= nil and T.lower(0x2E6) and not T.lower(0x01C) and not T.lower(0x001), "tree table answers lower")
local bushForward = select(5, T.small(0x005))
local treeForward = select(5, T.small(0x023))
check(bushForward <= 0.5 and treeForward > bushForward,
  "a one-cell bush stands mid-cell, clear of a cut tree in the cell south of it")
local safari = Props.treeTable({ outdoor = true, frlgProps = "fuchsia_city" })
check(safari.part(0x323) == 2 and safari.part(0x2FC) == 0 and safari.part(0x304) == -1 and safari.ground(0x304) ~= 0x304,
  "Safari acacia edge columns are tree cells, not flat crown art")
check(safari.lower(0x310) and safari.lower(0x311) and safari.lower(0x312) and safari.lower(0x300) and safari.lower(0x30A),
  "crown fringe above a Safari acacia draws only its lower layer")
check(fuchsia.tips[0x315] == 0x315 and fuchsia.tips[0x313] == 0x313 and safari.part(0x315) == -1,
  "Safari forest floor is tree ground drawn as itself")
local acacia = safari.large(0x320)
check(acacia.rowPx == 32 and safari.large(0x305) == acacia and safari.large(0x2F5) == acacia
    and safari.large(0x30D) == acacia and safari.large(0x2FD) == acacia and safari.large(0x30B) == acacia,
  "every Safari acacia draws the whole crown with its rounded fringe top, edge and interior alike")
local Lay = Props.layoutOf(Props.set("fuchsia_city"))
local smallEnd = 0
for _, x in pairs(Lay.smalls) do smallEnd = math.max(smallEnd, x + 16) end
check(acacia.crownX >= smallEnd, "the fringe crown sits right of the small trees on the page")

local Trees = V.gen3("Trees")
local mids = { [0] = 0x2E6, 0x001, 0x01C, 0x2E6 }
for _, tier in ipairs({ "full", "stack" }) do
  local snap = { W = 2, H = 2, R = 0, w = 2, h = 2, mids = mids, ringMask = {}, outdoor = true, rse = false,
    frlgProps = "saffron_city", treeTier = tier, midToSlot = { [0x2E6] = 0, [0x001] = 1, [0x01C] = 2 } }
  local extras, extraOf = {}, {}
  Trees.extras(snap, extras, extraOf)
  local e = extraOf["lower" .. 0x2E6] and extras[extraOf["lower" .. 0x2E6]]
  local n = 0
  for k in pairs(extraOf) do if k:match("^lower") then n = n + 1 end end
  check(e and e.kind == "variant" and e.mid == 0x2E6 and e.quarters == 15 and n == 1,
    "one lower-layer extra per tip variant on " .. tier)
end

local Derive = V.gen3("Derive")
local function roleOf(frlg, mid)
  local W, H = 5, 3
  local m = {}
  for i = 0, W * H - 1 do m[i] = mid or 0x2A1 end
  local bits = string.rep(string.char(16), W * H)
  local snap = { W = W, H = H, R = 0, w = W, mids = m, cellBits = bits, frlgProps = frlg }
  return Derive.roles(snap)[1 * W + 2]
end
check(roleOf("berry_forest") == Derive.ROLE.tree, "Berry Forest canopy is a tree, not relief")
check(roleOf(nil) ~= Derive.ROLE.tree, "without FRLG tables the foliage test still decides")
check(roleOf("fuchsia_city", 0x316) == Derive.ROLE.tree, "Safari forest floor is tree ground, not a relief shelf")

local function rgb(c) return c[1] / 255, c[2] / 255, c[3] / 255 end
local MOWED, SHADE, DARK, CROWN = { 112, 200, 160 }, { 24, 160, 104 }, { 64, 176, 136 }, { 56, 144, 48 }
local ROCK, BLADE = { 216, 192, 160 }, { 160, 224, 192 }
local function pixel(m, x, y)
  if m == 0x001 or m == 0x00E or m == 0x00F then return MOWED end
  if m == 0x01C or m == 0x01D then
    local edge = (m == 0x01C and x) or (15 - x)
    if edge < 2 then return y % 2 == 0 and SHADE or DARK end
    if m == 0x01C and x == 5 and y == 1 then return ROCK end
    return CROWN
  end
  if m == 0x024 or m == 0x025 then
    if y >= 14 and (x < 4 or x > 11) then return x % 2 == 0 and SHADE or DARK end
    if y >= 14 then return MOWED end
    if m == 0x024 and y >= 10 and x < 3 then return (x == 1 and y == 11) and BLADE or MOWED end
    return CROWN
  end
  return MOWED
end
local slots = { 0x001, 0x00E, 0x00F, 0x01C, 0x01D, 0x024, 0x025, 0x005, 0x023, 0x01B }
local midToSlot, slotMid = {}, {}
for i, m in ipairs(slots) do midToSlot[m], slotMid[i - 1] = i - 1, m end
local function image(w, h)
  local px = {}
  return {
    setPixel = function(_, x, y, r, g, b, a) px[y * w + x] = { r, g, b, a } end,
    getPixel = function(_, x, y)
      local p = px[y * w + x]
      if p then return p[1], p[2], p[3], p[4] end
      return 0, 0, 0, 0
    end,
    release = function() end,
  }
end
local atlas = {
  getPixel = function(_, sx, sy)
    local slot = math.floor(sy / 16) * 8 + math.floor(sx / 16)
    local r, g, b = rgb(pixel(slotMid[slot] or 0x001, sx % 16, sy % 16))
    return r, g, b, 1
  end,
}
_G.love = { image = { newImageData = image } }
local key
for k, s in pairs(D.layouts) do if s == "saffron_city" then key = k break end end
Props.resolve(key, "pairSaffron")
local out = Props.treeImage({ pair = "pairSaffron", imageData = atlas, midToSlot = midToSlot, cols = 8 })
_G.love = nil
check(out ~= nil, "FRLG tree page builds")
if out then
  local function key3(r, g, b) return math.floor(r * 255 + 0.5) * 65536 + math.floor(g * 255 + 0.5) * 256 + math.floor(b * 255 + 0.5) end
  local function is(c, x, y)
    local r, g, b = out:getPixel(x, y)
    return key3(r, g, b) == key3(rgb(c))
  end
  local gy = Props.GROUND_Y
  check(not is(MOWED, 8, gy + 8) and not is(CROWN, 8, gy + 8), "ground under a crown is shade, not bright grass or crown")
  check(is(SHADE, 0, gy) or is(DARK, 0, gy), "shade at the crown's edge stays on the ground")
  check(not is(CROWN, 8, gy + 16 + 4), "base ground carries no flat crown")
  check(is(CROWN, 8, 48 - 48 + 20), "crown stays on the card")
  check(not is(ROCK, 5, 17), "background colours foreign to the tree stay off the body row")
  check(not is(BLADE, 1, 32 + 11), "lone grass specks in the base row stay off the card")
end

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
