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

local noop = function() end
love = { data = { encode = function(_, _, v) return v end, hash = function(_, v) return v end } }
local SEA, FLOOR, TOP = 0x1D9, 0x1, 0x100
local ts = {
  idxBlob = "idx", cols = 8, rows = 1, midToSlot = { [FLOOR] = 0, [SEA] = 1 },
  imageData = { getPixel = function() return 0.2, 0.4, 0.9, 1 end },
}
local VoidFill = { mode = "map", PRIMARY = "general" }
function VoidFill.primaryFor() return "general" end
function VoidFill.borderFor() return nil end
package.loaded["src.core.game3.void_fill"] = VoidFill
package.loaded["src.core.game3.tileset_native"] = { _pairs = { p = ts }, ready = function() return true end,
  get = function() return ts end, prefetch = noop }
package.loaded["src.core.game3.map"] = { ensureMidLayout = noop, computeWorld = function() return {} end }
package.loaded["src.core.game3.mb"] = { nameOf = function() return nil end }
package.loaded["src.core.CollPermissions"] = {}
package.loaded["src.core.game3.scripting.interaction_scripts"] = { behaviors = {} }
package.loaded["src.core.game3.connections"] = { each = function() return {} end }
package.loaded["src.core.GameVersion"] = { get = function() return "firered" end }

local gen3 = {
  E3ds = { key = function() return "k" end, resolve = function() return "k", "none" end,
    blob = function() return nil end, variant = function() return nil end },
  Derive = { cached = function() return nil end, dryWater = function() return {} end },
  Models = { prepare = function() return "" end },
  ModelTex = { hideFor = function() return nil end },
  Props = { attach = function() return "" end },
}
local files = { ["gen3/fixes/frlg/KINDLE.txt"] = "level 0,2 -1\nextend north\n" }
local V = {}
function V.gen3(name) return gen3[name] or {} end
function V.read(path) return files[path] end
local Snapshot = assert(loadfile(ROOT .. "/gen3/Snapshot.lua"))(V)
function Snapshot.deriveFor() return { key = "derived" } end

local W, H = 4, 3
local function layout()
  local L = { width = W, height = H, borderMids = { SEA, SEA, SEA, SEA }, borderWidth = 2, borderHeight = 2 }
  function L.cellAt(_, x, y) return { mid = y == 0 and TOP + x or FLOOR } end
  function L.midAt() return SEA end
  return L
end
local game = { data = { maps = {
  FR_KINDLE = { mapType = 1, pair = "p", midLayout = layout() },
  FR_PLAIN = { mapType = 1, pair = "p", midLayout = layout() },
} } }

local R = 3
local snap = Snapshot.build(game, "FR_KINDLE", R)
local w = snap.w
local function midAt(cx, cy) return snap.mids[(cy + R) * w + cx + R] end
local north, others = true, true
for cy = -R, H + R - 1 do
  for cx = -R, W + R - 1 do
    local inside = cx >= 0 and cy >= 0 and cx < W and cy < H
    if not inside then
      if cy < 0 then
        if midAt(cx, cy) ~= TOP + math.max(0, math.min(W - 1, cx)) then north = false end
      elseif midAt(cx, cy) ~= SEA then
        others = false
      end
    end
  end
end
check(north, "extend north carries row 0 up through the north ring, column by column")
check(others, "the south, west and east ring keep the border metatile")
check(midAt(1, 0) == TOP + 1 and midAt(1, 1) == FLOOR, "the map itself is untouched")

local plain = Snapshot.build(game, "FR_PLAIN", R)
check(plain.mids[0] == SEA and plain.mids[(R - 1) * plain.w + R + 1] == SEA, "a map without the line keeps its border ring")
check(snap.hash ~= plain.hash, "the extended ring changes the snapshot hash")

if failed > 0 then
  print(("gen3_ring_extend_test: %d failed"):format(failed))
  os.exit(1)
end
print("gen3_ring_extend_test: all passed")
