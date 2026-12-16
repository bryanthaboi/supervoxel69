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
local Signs = assert(loadfile(ROOT .. "/gen3/Signs.lua"))(V)

local function board()
  local rows = {}
  for y = 0, 15 do
    local r = 0
    if y >= 2 and y <= 9 then for x = 2, 13 do r = r + 2 ^ x end end
    rows[y + 1] = r
  end
  return rows
end

local function caps(inset, depth)
  local tops, sides = {}, {}
  local quad = function(x1, y1, z1, u1, v1, _, x2, y2, z2, u2, v2, _, x3, y3, z3, u3, v3, _, x4, y4, z4, u4, v4)
    local us, vs = { u1, u2, u3, u4 }, { v1, v2, v3, v4 }
    local u, v = math.min(unpack(us)), math.min(unpack(vs))
    if y1 == y2 and y2 == y3 and y3 == y4 then
      tops[#tops + 1] = { y = y1, v = v, u = u }
    elseif x1 == x2 and x2 == x3 and x3 == x4 then
      sides[#sides + 1] = { x = x1, u = u }
    end
  end
  local m = { u0 = 0, v0 = 0, du = 1, dv = 1, headRows = 0, height = 16, opaque = board(), inset = inset }
  Signs.emit(quad, 0, 0, 0, m, depth, 1)
  table.sort(tops, function(a, b) return a.y > b.y end)
  table.sort(sides, function(a, b) return a.x < b.x end)
  return tops, sides
end

local tops, sides = caps(2, 5)
check(#tops == 2 and tops[1].v == 4, "thick board top cap samples two rows in from the outline")
check(#tops == 2 and tops[2].v == 7, "thick board bottom cap samples two rows in from the outline")
check(#sides == 2 and sides[1].u == 4 and sides[2].u == 11, "thick board side caps sample two columns in")

local eTops, eSides = caps(nil, Signs.DEPTH)
check(#eTops == 2 and eTops[1].v == 2 and eTops[2].v == 9, "thin Hoenn board caps keep the outline rows")
check(#eSides == 2 and eSides[1].u == 2 and eSides[2].u == 13, "thin Hoenn board sides keep the outline columns")

local thin = {}
for y = 0, 15 do thin[y + 1] = (y >= 4 and y <= 5) and (2 ^ 7 + 2 ^ 8) or 0 end
local tq = {}
Signs.emit(function(x1, y1, _, _, v1, _, x2, y2, _, _, v2, _, x3, y3, _, _, v3, _, x4, y4, _, _, v4)
  if y1 == y2 and y2 == y3 and y3 == y4 then tq[#tq + 1] = math.min(v1, v2, v3, v4) end
end, 0, 0, 0, { u0 = 0, v0 = 0, du = 1, dv = 1, headRows = 0, height = 16, opaque = thin, inset = 2 }, 5, 1)
table.sort(tq)
check(#tq == 2 and tq[1] == 4 and tq[2] == 5, "a two-pixel strip insets only as far as it is filled")

local Props = assert(loadfile(ROOT .. "/gen3/Props.lua"))(V)
check(Props.INSET == 2 and Props.THICK.sign and Props.THICK.mailbox and not Props.THICK.statue,
  "only thick signs and mailboxes inset their caps")

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)
