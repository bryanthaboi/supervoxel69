local root = arg[0]:match("^(.*)/tests/") or "."
local V = assert(loadfile(root .. "/gen3/LayoutVariants.lua"))()
local cells = { { mid = 1 }, { mid = 2 }, { mid = 3 } }
local layout = { width = 3, height = 1, cells = cells, overrides = {} }
function layout:cellAt(x) return cells[x + 1] end
local original = layout.overrides
package.loaded["src.core.game3.scripting.space"] = { bundle = {
  events = { room = { mapScripts = { onLoad = "enter" } } },
  scripts = {
    enter = { { op = "goto_if", target = "edit" }, { op = "goto_if", target = "enter" } },
    edit = {
      { op = "setmetatile", 1, 0, 0x40b, 1 },
      { op = "setmetatile", 0, 0, 0x4000, 1 },
      { op = "setmetatile", 2, 0, 77, 0 },
    },
  },
} }
local found
V.each("room", layout, function(key)
  assert(not found and layout:cellAt(1).mid == 2)
  found = key
end)
assert(original == layout.overrides and not next(original))
original[0] = { mid = 1, coll = 113 }
assert(V.key(layout) == "")
original[2] = { mid = 77 }
original[1] = { mid = 11 }
assert(found == "/1=11,2=77" and V.key(layout) == found)
print("PASS on-load metatiles, flags, cycle, collision repair, override order and untouched source")

package.path = root .. "/../../?.lua;" .. package.path
local labels = require("src.core.game3.constants.firered.metatile_labels").byName
local Layout = require("src.core.game3.layout_native")
local animation = require("src.core.game3.special_field_anim")
local tiles = {}
for i = 1, 9 do tiles[i] = { mid = 0, coll = 0, elev = 0 } end
for index, section in pairs({ "BottomNextRail", "BottomRail", [4] = "BottomNext", [5] = "Bottom" }) do
  tiles[index].mid = assert(labels["METATILE_PokemonCenter_Escalator_" .. section .. "_Normal"])
end
local stairs = Layout.fromDecoded({ width = 3, height = 3, cells = tiles }, "room2", "network")
local baked = { [""] = true }
V.each("room2", stairs, function(suffix) baked[suffix] = true end)
for _, up in ipairs({ true, false }) do
  animation.startEscalator(stairs, 1, 1, up)
  for _ = 1, 24 do
    assert(baked[V.key(stairs)], V.key(stairs))
    animation.update()
  end
  animation.stopEscalator()
end
print("PASS both escalator directions including partial redraws")

local modules = {
  E3ds = { key = function() return "base" end },
  Models = {
    swapsOf = function(key)
      assert(key == "base")
      return { { id = 1, key = "swap" } }
    end,
    altLayout = function(id, key, w, h)
      assert(id == 1 and key == "swap" and w == 3 and h == 1)
      return { width = w, cells = { cells[1], { mid = 6, coll = 1, elev = 3 }, cells[3] } }
    end,
  },
}
local swaps = assert(loadfile(root .. "/gen3/LayoutVariants.lua"))({ gen3 = function(name) return modules[name] end })
local seen = 0
swaps.each("other", layout, function(suffix)
  assert(suffix == "/1=6" and layout.overrides[1].elev == 3)
  seen = seen + 1
end)
assert(seen == 1 and layout.overrides == original and original[1].mid == 11)
print("PASS alternate layout without an on-load script, restored live overrides")
