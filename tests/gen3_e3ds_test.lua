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
local E3ds = assert(loadfile(ROOT .. "/gen3/E3ds.lua"))(V)

local char = string.char
local function u16(v) v = v % 65536 return char(v % 256, math.floor(v / 256)) end
local function u32(v) return u16(v % 65536) .. u16(math.floor(v / 65536)) end
local function s8(v) return char(v % 256) end

local function blob(w, h, base, cells, extra)
  local body = {}
  for _, c in ipairs(cells) do
    local g = {}
    for i = 1, 25 do g[i] = s8(c.g[i]) end
    body[#body + 1] = char(c.x, c.y) .. table.concat(g)
  end
  local relf = u16(1) .. u16(#cells) .. u16(w) .. u16(h) .. u32(0) .. u16(base % 65536) .. table.concat(body)
  local out = "SV3E" .. u16(E3ds.FORMAT) .. u16(1) .. u16(w) .. u16(h) .. "RELF" .. u32(#relf) .. relf
  return out .. (extra or "")
end

local function flat(v)
  local g = {}
  for i = 1, 25 do g[i] = v end
  return g
end

local function ramp(top, bottom)
  local g = {}
  for j = 0, 4 do
    local v = top + (bottom - top) * j / 4
    for i = 0, 4 do g[j * 5 + i + 1] = v end
  end
  return g
end

do
  local P = E3ds.parse(blob(4, 4, 32, {
    { x = 1, y = 1, g = flat(16) },
    { x = 2, y = 1, g = ramp(16, 0) },
  }))
  check(P and P.w == 4 and P.h == 4, "parse reads the layout size")
  check(P.base == 32, "parse reads the relief base in pixels")
  check(P.count == 2, "parse indexes every relief cell")
  check(E3ds.cell(P, 0, 0) == nil, "a cell off the lattice has no relief")
  check(E3ds.cell(P, 1, 1)[13] == 16, "cell decodes its 5x5 grid")
  check(not E3ds.isSlope(E3ds.cell(P, 1, 1)), "a flat cell is no slope")
  check(E3ds.isSlope(E3ds.cell(P, 2, 1)), "a ramp cell is a slope")
  local base = P.base / 16
  check(E3ds.liftAt(P, 0.5, 0.5, base) == base, "off-lattice ground sits at the base")
  check(E3ds.liftAt(P, 1.5, 1.5, base) == base + 1, "a lifted cell adds its height in tiles")
  local top, mid = E3ds.liftAt(P, 2.5, 1.0, base), E3ds.liftAt(P, 2.5, 1.5, base)
  check(top == base + 1 and math.abs(mid - (base + 0.5)) < 1e-9, "a ramp interpolates down its rows")
  local shift = E3ds.shiftAt(P, 1.5, 1.5, base)
  check(math.abs(shift - (1 - E3ds.LEAN) * (base + 1)) < 1e-9, "shift leans the lift by the relief lean")
end

do
  local rows = {}
  for j = 0, 15 do rows[#rows + 1] = j < 8 and u16(0xFFFF) or u16(0) end
  local clear = E3ds.cutClear(table.concat(rows))
  check(clear[0][0] and clear[7][15], "background rows of a cut are clear")
  check(not clear[8][0] and not clear[15][15], "rock rows of a cut are kept")
end

do
  local A = E3ds.parse(blob(2, 2, 0, { { x = 1, y = 0, g = flat(16) }, { x = 1, y = 1, g = flat(16) } }))
  local B = E3ds.parse(blob(2, 2, 0, {}))
  local step = E3ds.seamStep(A, 0, 0, 2, 2, B, 2, 0, 2, 2)
  check(type(step) == "number", "seam step between neighbours is a number")
  check(E3ds.seamStep(nil, 0, 0, 2, 2, nil, 2, 0, 2, 2) == 0, "no relief on either side means no step")
end

do
  local f = io.open(ROOT .. "/tools/e3ds_layouts.json", "r")
  local index = f and f:read("*a") or ""
  if f then f:close() end
  for _, name in ipairs({ "LAYOUT_FORTREE_CITY", "LAYOUT_MT_CHIMNEY", "LAYOUT_ROUTE112", "LAYOUT_ROUTE105", "LAYOUT_ROUTE120" }) do
    local key = index:match('"' .. name .. '"%s*:%s*"(%x+)"')
    local data = key and io.open(ROOT .. "/gen3/e3ds/" .. key .. ".bin", "rb")
    if data then data:close() end
    check(data ~= nil, name .. " ships its relief data")
  end
end

if failed > 0 then
  print("[test] FAILED " .. failed)
  os.exit(1)
end
print("[test] all passed")
os.exit(0)
