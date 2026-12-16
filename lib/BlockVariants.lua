local Variants = {}

local function edit(def, row, patch)
  local a = row.args or {}
  local x, y = math.floor((row.x or a[1]) / 2), math.floor((row.y or a[2]) / 2)
  if x >= 0 and y >= 0 and x < def.width and y < def.height then
    patch[y * def.width + x + 1] = row.block or a[3]
  end
end

local function copy(t)
  local out = {}
  for k, v in pairs(t) do out[k] = v end
  return out
end

local function switches(def, scripts, add)
  local seen = {}
  local function walk(key)
    if not key or seen[key] then return end
    seen[key] = true
    local patch = {}
    for _, row in ipairs(scripts[key] or {}) do
      if row.op == "scall" or row.op == "farscall" then
        for _, sub in ipairs(scripts[row.script] or {}) do
          if sub.op == "changeblock" then edit(def, sub, patch) end
        end
      elseif row.script then
        walk(row.script)
      end
    end
    if next(patch) then add(patch) end
  end
  for _, event in ipairs(def.bgEvents or {}) do walk(event.scriptKey) end
end

local function callbacks(def, scripts, visit)
  local active = {}
  local function walk(key, patch)
    if not key or active[key] then return end
    active[key] = true
    for _, row in ipairs(scripts[key] or {}) do
      if row.op == "changeblock" then
        edit(def, row, patch)
      elseif row.script then
        walk(row.script, copy(patch))
        if row.op == "sjump" or row.op == "farsjump" then break end
      end
    end
    if next(patch) then visit(patch) end
    active[key] = nil
  end
  for _, cb in ipairs(def.callbacks or {}) do
    if cb.callback == "MAPCALLBACK_TILES" then walk(cb.scriptKey, {}) end
  end
end

function Variants.each(def, doors, scripts, visit)
  local states, patches = { def.blocks }, {}
  local seen = { [table.concat(def.blocks, ",")] = true }
  local function apply(base, patch)
    local blocks = copy(base)
    for i, value in pairs(patch) do blocks[i] = value end
    local key = table.concat(blocks, ",")
    if seen[key] then return end
    seen[key] = true
    states[#states + 1] = blocks
    visit(blocks)
  end
  for _, door in ipairs(doors or {}) do
    local index = door.by * def.width + door.bx + 1
    patches[#patches + 1] = { [index] = door.block }
    patches[#patches + 1] = { [index] = door.open }
  end
  if scripts and def.callbacks and #def.callbacks > 0 then
    switches(def, scripts, function(patch) patches[#patches + 1] = patch end)
    if #patches == 0 then
      callbacks(def, scripts, function(patch) apply(def.blocks, patch) end)
    end
  end
  for _, blocks in ipairs(states) do
    for _, patch in ipairs(patches) do apply(blocks, patch) end
  end
end

-- maps/GoldenrodUndergroundSwitchRoomEntrances.asm:33
function Variants.shutters(def, scripts, visit)
  local blocks = copy(def.blocks)
  local changed = false
  switches(def, scripts, function(patch)
    for i, block in pairs(patch) do
      if block ~= def.blocks[i] then
        blocks[i], changed = block, true
      end
    end
  end)
  if changed then visit(blocks, "/shutters") end
end

-- engine/overworld/decorations.asm:1087
function Variants.bedroom(def, decorations, visit)
  local slots = { "bed", "carpet", "plant", "poster" }
  local rows = {}
  for i, slot in ipairs(slots) do
    for n, id in ipairs(decorations.CATEGORIES[i].members) do
      rows[n] = rows[n] or copy(def.blocks)
      for _, tile in ipairs(decorations.tiles({ [slot] = id })) do
        rows[n][tile.y * def.width + tile.x + 1] = tile.block
      end
    end
  end
  for n, blocks in ipairs(rows) do visit(blocks, "/decor/" .. n) end
end

return Variants
