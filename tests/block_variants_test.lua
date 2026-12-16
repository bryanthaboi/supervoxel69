local root = arg[0]:match("^(.*)/tests/") or "."
local variants = assert(loadfile(root .. "/lib/BlockVariants.lua"))()
local def = { width = 2, height = 1, blocks = { 0, 0 } }
local doors = { { bx = 0, by = 0, block = 3, open = 0 }, { bx = 1, by = 0, block = 4, open = 0 } }
local function verify(ds, scripts, expected)
  local set = {}
  variants.each(def, ds, scripts, function(blocks)
    local key = table.concat(blocks)
    assert(not set[key] and key ~= "00")
    set[key] = true
  end)
  assert(table.concat(def.blocks) == "00")
  for _, key in ipairs(expected) do assert(set[key]) set[key] = nil end
  assert(not next(set))
end
verify(doors, nil, { "30", "04", "34" })
def.callbacks = { { callback = "MAPCALLBACK_TILES", scriptKey = "entry" } }
local scripts = {
  entry = { { op = "iftrue", script = "alt" }, { op = "changeblock", args = { 3, 1, 4 } } },
  alt = { { op = "changeblock", x = 1, y = 0, block = 3 }, { op = "sjump", script = "entry" } },
}
verify(nil, scripts, { "30", "04" })
def.bgEvents = { { scriptKey = "switch" } }
scripts.switch = { { op = "scall", script = "alt" }, { op = "scall", script = "entry" } }
verify(nil, scripts, { "34" })
print("PASS door combinations, tile callbacks, repeated branches and grouped switches")

scripts.switch = { { op = "scall", script = "alt" }, { op = "iftrue", script = "second" } }
scripts.second = { { op = "scall", script = "entry" } }
local sheets = 0
variants.shutters(def, scripts, function(blocks, suffix)
  assert(table.concat(blocks) == "34" and suffix == "/shutters")
  sheets = sheets + 1
end)
assert(sheets == 1 and table.concat(def.blocks) == "00")
print("PASS independent switch edits share one sheet")
