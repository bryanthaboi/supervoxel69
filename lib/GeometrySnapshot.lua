local V = ...

local GeometrySnapshot = {}

local SKIP = { renderer = true }
local MAX_DEPTH = 8

local function copy(value, depth, seen)
  local t = type(value)
  if t == "number" then
    if value ~= value or value == math.huge or value == -math.huge then return nil end
    return value
  end
  if t == "string" or t == "boolean" then return value end
  if t ~= "table" or depth > MAX_DEPTH or seen[value] then return nil end
  if depth > 0 and getmetatable(value) ~= nil then return nil end
  seen[value] = true
  local out = {}
  for k, v in pairs(value) do
    local kt = type(k)
    if (kt == "string" and not SKIP[k] and not k:find("^superVoxel")) or kt == "number" then
      local c = copy(v, depth + 1, seen)
      if c ~= nil then out[k] = c end
    end
  end
  seen[value] = nil
  return out
end
GeometrySnapshot.copy = function(value) return copy(value, 0, {}) end

local function engine(name)
  local ok, mod = pcall(require, name)
  return ok and type(mod) == "table" and mod or nil
end

local function hooks()
  local ok, RuntimeHooks = pcall(V.require, "RuntimeHooks")
  return ok and RuntimeHooks or nil
end

function GeometrySnapshot.derived(map)
  local RuntimeHooks = hooks()
  local GameVersion = engine("src.core.GameVersion")
  local TileRenderer = engine("src.render.TileRenderer")
  local out = { gen = 1, fixes = {} }
  if GameVersion then
    if GameVersion.generation then out.gen = tonumber(GameVersion.generation()) or 1 end
    if GameVersion.fixes then
      local ok, fixes = pcall(GameVersion.fixes)
      if ok and type(fixes) == "table" then out.fixes = copy(fixes, 0, {}) or {} end
    end
  end
  if RuntimeHooks then
    local ok, border = pcall(RuntimeHooks.borderBlockFor, map)
    if ok then out.borderFill = border or false end
    local okT, trees = pcall(RuntimeHooks.treeVoidFill, map)
    out.treeVoidFill = okT and trees and true or false
    local okO, outdoor = pcall(RuntimeHooks.isOutdoor, map.def)
    out.outdoor = okO and outdoor and true or false
  end
  out.voidFill = tostring(TileRenderer and TileRenderer.voidFill or "trees")
  if TileRenderer and TileRenderer.defaultAnimatedTiles and map.tileset then
    local ok, tiles = pcall(TileRenderer.defaultAnimatedTiles, map.tileset)
    if ok and type(tiles) == "table" then out.animatedTiles = copy(tiles, 0, {}) end
  end
  return out
end

function GeometrySnapshot.fromMap(map, extra)
  assert(type(map) == "table" and type(map.def) == "table",
         "geometry snapshot requires a map definition")
  assert(type(map.tileset) == "table", "geometry snapshot requires a tileset")
  local seen = {}
  local snap = { map = {}, derived = GeometrySnapshot.derived(map) }
  for k, v in pairs(map) do
    if type(k) == "string" and not SKIP[k] and k ~= "tileset"
       and not k:find("^superVoxel") then
      local c = copy(v, 1, seen)
      if c ~= nil then snap.map[k] = c end
    end
  end
  snap.tileset = copy(map.tileset, 0, seen)
  if type(snap.map.def) == "table" then snap.map.def.source, snap.map.def.sram = nil, nil end
  if type(snap.tileset) == "table" then snap.tileset.header, snap.tileset.source = nil, nil end
  for k, v in pairs(extra or {}) do snap[k] = v end
  return snap
end

local function atom(value)
  local t = type(value)
  if t == "string" then return "s" .. ("%q"):format(value) end
  if t == "number" then
    if value ~= value then return "nnan" end
    if value == math.floor(value) and math.abs(value) < 2 ^ 53 then
      return ("i%d"):format(value)
    end
    return ("n%.17g"):format(value)
  end
  if t == "boolean" then return value and "T" or "F" end
  if t == "nil" then return "_" end
  return nil
end

local function keyLess(a, b)
  local ta, tb = type(a), type(b)
  if ta ~= tb then return ta < tb end
  return a < b
end

local function canon(value, out)
  if type(value) ~= "table" then
    out[#out + 1] = atom(value) or "?"
    return
  end
  local keys = {}
  for k in pairs(value) do
    local tk = type(k)
    if tk == "string" or tk == "number" or tk == "boolean" then
      keys[#keys + 1] = k
    end
  end
  table.sort(keys, function(a, b)
    if type(a) == "boolean" and type(b) == "boolean" then return not a and b end
    return keyLess(a, b)
  end)
  out[#out + 1] = "{"
  for _, k in ipairs(keys) do
    out[#out + 1] = atom(k)
    out[#out + 1] = "="
    canon(value[k], out)
    out[#out + 1] = ","
  end
  out[#out + 1] = "}"
end

function GeometrySnapshot.canonical(value)
  local out = {}
  canon(value, out)
  return table.concat(out)
end

function GeometrySnapshot.borderColor(map, pixels, borderFill)
  local tileset = map and map.tileset
  if not (tileset and tileset.blocks and pixels and pixels.getPixel) then return nil end
  local id = borderFill
  if id == nil then id = map.def and map.def.borderBlock end
  if type(id) ~= "number" then return nil end
  local block = tileset.blocks[id + 1]
  if type(block) ~= "table" then return nil end
  local perRow = tileset.tilesPerRow or 16
  local okD, iw, ih = pcall(pixels.getDimensions, pixels)
  if not okD then return nil end
  local r, g, b, n = 0, 0, 0, 0
  for _, tile in ipairs(block) do
    local ox, oy = (tile % perRow) * 8, math.floor(tile / perRow) * 8
    if ox + 8 <= iw and oy + 8 <= ih then
      for py = 0, 7 do
        for px = 0, 7 do
          local pr, pg, pb, pa = pixels:getPixel(ox + px, oy + py)
          if pa > 0 then
            r, g, b, n = r + pr, g + pg, b + pb, n + 1
          end
        end
      end
    end
  end
  if n == 0 then return nil end
  return { r / n, g / n, b / n }
end

return GeometrySnapshot
