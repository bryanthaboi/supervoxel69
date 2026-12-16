local V = ...
local Variants = {}

function Variants.key(layout)
  local edits = {}
  for k, cell in pairs(layout.overrides or {}) do
    local x, y = k % 1024, math.floor(k / 1024)
    local base = layout.cells[y * layout.width + x + 1]
    if not base or base.mid ~= cell.mid then edits[#edits + 1] = k .. "=" .. cell.mid end
  end
  if #edits == 0 then return "" end
  table.sort(edits)
  return "/" .. table.concat(edits, ",")
end

-- pokefirered/src/special_field_anim.c:123
local sections = { "BottomNextRail", "BottomRail", "BottomNext", "Bottom", "TopNext", "Top", "TopNextRail" }

local function escalators(layout, emit)
  if layout.pair ~= "network" then return end
  local labels = require("src.core.game3.constants.firered.metatile_labels").byName
  local prefix = "METATILE_PokemonCenter_Escalator_"
  for i, anchor in ipairs(layout.cells) do
    if anchor.mid == labels[prefix .. "Bottom_Normal"] or anchor.mid == labels[prefix .. "Top_Normal"] then
      local x, y = (i - 1) % layout.width, math.floor((i - 1) / layout.width)
      local parts = {}
      for _, section in ipairs(sections) do
        local name = prefix .. section .. "_"
        for cy = math.max(y - 1, 0), math.min(y + 1, layout.height - 1) do
          for cx = math.max(x - 1, 0), math.min(x + 1, layout.width - 1) do
            local cell = layout:cellAt(cx, cy)
            if cell.mid == labels[name .. "Normal"] then
              parts[#parts + 1] = { key = cy * 1024 + cx, cell = cell, name = name }
            end
          end
        end
      end
      for _, stages in ipairs({ { "Transition1", "Transition2", "Normal" },
                                 { "Transition2", "Transition1", "Normal" } }) do
        local patch = {}
        for _, stage in ipairs(stages) do
          for _, p in ipairs(parts) do
            patch[p.key] = { mid = assert(labels[p.name .. stage]), coll = p.cell.coll, elev = p.cell.elev }
            emit(patch)
          end
        end
      end
    end
  end
end

function Variants.each(id, layout, visit)
  local bundle = require("src.core.game3.scripting.space").bundle
  local event = bundle and bundle.events and bundle.events[id]
  local start = event and event.mapScripts and event.mapScripts.onLoad
  local done, original = { [""] = true }, layout.overrides
  local function emit(edits)
    layout.overrides = edits
    local key = Variants.key(layout)
    if not done[key] then
      done[key] = true
      visit(key)
    end
    layout.overrides = original
  end
  if V then
    local models = V.gen3("Models")
    local w, h = layout.trueWidth or layout.width, layout.trueHeight or layout.height
    for _, alt in ipairs(models.swapsOf(V.gen3("E3ds").key(layout)) or {}) do
      local other = models.altLayout(alt.id, alt.key, w, h)
      if other then
        local edits = {}
        for y = 0, h - 1 do
          for x = 0, w - 1 do
            local c = other.cells[y * other.width + x + 1]
            local base = layout.cells[y * layout.width + x + 1]
            if c.mid ~= base.mid or c.coll ~= base.coll or c.elev ~= base.elev then
              edits[y * 1024 + x] = c
            end
          end
        end
        emit(edits)
      end
    end
  end
  escalators(layout, emit)
  if not start then return end
  local scripts, seen = bundle.scripts, {}
  local function walk(label)
    if seen[label] then return end
    seen[label] = true
    local edits = {}
    for _, row in ipairs(scripts[label] or {}) do
      if row.target and scripts[row.target] then walk(row.target) end
      if row.op == "setmetatile" then
        local x, y, mid = row[1], row[2], row[3]
        if x < layout.width and y < layout.height and mid < 0x4000 then
          local cell = layout:cellAt(x, y)
          edits[y * 1024 + x] = { mid = mid % 1024, elev = cell.elev, coll = cell.coll }
        end
      end
    end
    if next(edits) then emit(edits) end
  end
  walk(start)
end

return Variants
