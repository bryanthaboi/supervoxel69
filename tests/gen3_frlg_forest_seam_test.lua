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

local function has(list, m)
  for _, v in ipairs(list or {}) do if v == m then return true end end
  return false
end

local D = V.gen3("Props").data()
local vf = D and D.sets.viridian_forest or {}
local parts = vf.parts or {}
check(parts[0x296] and parts[0x296][2] == 2 and parts[0x296][3] == 0
  and parts[0x29E] and parts[0x29E][2] == 0 and parts[0x29E][3] == 0
  and not has(vf.lowers, 0x296), "Viridian Forest overlap trees are canopy parts")

local Trees = V.gen3("Trees")
local GRID = {
  { 0x298, 0x299, 0x29A, 0x281, 0x008 },
  { 0x290, 0x2A1, 0x296, 0x299, 0x28A },
  { 0x2A3, 0x2A4, 0x29E, 0x291, 0x292 },
  { 0x00D, 0x00D, 0x298, 0x299, 0x29A },
  { 0x00D, 0x00D, 0x290, 0x291, 0x292 },
}
local W, H, mids = 5, 5, {}
for y = 1, H do for x = 1, W do mids[(y - 1) * W + x - 1] = GRID[y][x] end end
local snap = { frlgProps = "viridian_forest", rse = false, indoor = false, W = W, H = H, w = W, R = 0,
  mids = mids, ringMask = {}, midToSlot = {} }
local cards = {}
local B = { sinks = {}, cell = function() return nil end, top = function() end,
  inMap = function(x, y) return x >= 0 and y >= 0 and x < W and y < H end,
  quad = function(x1, _, z1, u0) cards[#cards + 1] = { x = x1, z = z1, u = math.floor(u0 * 128 + 0.5) } end }
local X = Trees.bind(B, snap, {})
X.emitAll()
local seen = {}
for _, c in ipairs(cards) do
  if c.x == 2 then seen[c.u .. "@" .. string.format("%.2f", c.z)] = true end
end
check(seen["32@0.73"] and seen["32@1.70"], "column tree keeps its right third over the overlap at (18,24) and (18,25)")
check(seen["0@1.73"] and seen["0@2.70"], "jutting tree keeps its left third at (18,25) and (18,26)")

if failed > 0 then
  print(("gen3_frlg_forest_seam_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_frlg_forest_seam_test: all passed")
