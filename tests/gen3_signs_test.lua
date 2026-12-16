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
function V.require() return {} end
function V.gen3() return {} end
local chunk = loadfile(ROOT .. "/gen3/Signs.lua")
check(chunk ~= nil, "gen3/Signs.lua loads")
if not chunk then os.exit(1) end
local Signs = chunk(V)

local char = string.char
local function u16(v) return char(v % 256, math.floor(v / 256)) end
local function u32(v) return u16(v % 65536) .. u16(math.floor(v / 65536)) end

local function bits(row)
  local out = {}
  for x = 0, 15 do out[#out + 1] = math.floor(row / 2 ^ x) % 2 == 1 and "#" or "." end
  return table.concat(out)
end

local ring = {}
for y = 4, 9 do
  for x = 3, 10 do
    if y == 4 or y == 9 or x == 3 or x == 10 then ring[y * 16 + x] = true end
  end
end
local rows = Signs.cutout(ring)
check(bits(rows[1]) == "................", "cutout leaves the border clear")
check(bits(rows[7]) == "...########.....", "cutout fills the inside of a closed outline")
check(bits(rows[5]) == "...########.....", "cutout keeps the outline row")

local open = {}
for x = 3, 10 do open[4 * 16 + x] = true end
check(bits(Signs.cutout(open)[6]) == "................", "cutout does not fill an open shape")

local base = { 2 ^ 6 + 2 ^ 7 }
for i = 2, 16 do base[i] = 0 end
local upper = { [15 * 16 + 7] = true, [14 * 16 + 7] = true, [14 * 16 + 8] = true, [15 * 16 + 0] = true }
local head = Signs.connectedHead(upper, base, 15, 160)
check(head ~= nil, "connectedHead seeds from row 15 over the base")
check(head and bits(head[15]) == ".......##.......", "connectedHead grows 8-connected and drops the far pixel")
check(head and bits(head[16]) == ".......#........", "connectedHead keeps the seed row")

local wide = { 65535 }
for i = 2, 16 do wide[i] = 0 end
check(Signs.headMask(wide, upper) == nil, "headMask refuses a full-width base")

local rec = u16(3) .. u16(5) .. u16(7) .. u16(Signs.POST + Signs.HEAD) .. u16(11) .. u16(12)
local sgn = u16(1) .. u16(0) .. rec
local blob = "SV3E" .. u16(1) .. u16(1) .. u16(4) .. u16(4)
  .. "RELF" .. u32(4) .. "abcd" .. "SGN2" .. u32(#sgn) .. sgn
local recs = Signs.records(blob)
check(recs and #recs == 1, "records finds the SGN2 section")
local r = recs and recs[1] or {}
check(r.x == 5 and r.y == 7 and r.flags == 3 and r.headGround == 11 and r.ground == 12, "records reads x, y, flags and grounds")
check(Signs.records("SV3E" .. u16(1) .. u16(1) .. u16(4) .. u16(4)) == nil, "records is nil without SGN2")

local opaque = { 3, 3 }
local m = { height = 2, opaque = opaque, headRows = 0, u0 = 0, v0 = 0, headU0 = 0, headV0 = 0, du = 1, dv = 1 }
local quads, ys, shades = 0, {}, {}
local function quad(...)
  local a = { ... }
  quads = quads + 1
  for k = 2, #a, 6 do ys[#ys + 1] = a[k] end
  shades[a[6]] = true
end
local n = Signs.emit(quad, 10, 20, 1, m, Signs.DEPTH, 1)
check(n == 8 and quads == 8, "emit closes a 2x2 board with 8 quads")
local lo, hi = math.huge, -math.huge
for _, y in ipairs(ys) do lo, hi = math.min(lo, y), math.max(hi, y) end
check(math.abs(lo - 1) < 1e-9 and math.abs(hi - (1 + 2 / 16)) < 1e-9, "emit stands the board on its base")
check(shades[1] and shades[0.68] and shades[0.78] and shades[0.55], "emit shades front, back, sides and bottom")
check(Signs.emit(quad, 0, 0, 0, { height = 1, opaque = { 0 }, headRows = 0, u0 = 0, v0 = 0, du = 1, dv = 1 }, 2, 1) == 0,
  "emit skips an empty mask")

if failed > 0 then
  print(failed .. " failed")
  os.exit(1)
end
print("all passed")
