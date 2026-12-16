
local V = ...

local TileShape = {}

local FALLBACK_HEIGHTS = {
  ground = 0,
  water = -2,
  void = 0,
  ledge = 6,
  fence = 10,
  sign = 12,
  wall = 16,
  tree = 16,
  cliff = 32,
  terrace = 16,
  waterfall = 32,
  shell = 32,
  column = 32,
  roof = 28,
  cylinder = 16,
  canopy = 32,
  stump = 16,
  can = 9,
  planter = 32,
  billboard = 16,
  signpost = 16,
  post = 16,
  grass = 0,
  flower = 0,
  bed = 7,
  stool = 8,
  counter = 8,
  backrest = 12,
  table = 12,
  desk = 24,
  prop = 16,
  cutout = 16,
  bike = 16,
  console = 16,
  relief = 3,
  bookcase = 32,
  stair_n = 16,
  stair_down_n = 16,
  stair_e = 16,
  stair_w = 16,
  stair_down_e = 16,
  stair_down_w = 16,
  ladder = 0,
}

local ART = {
  ground = "flat",
  water = "flat",
  void = "flat",
  ledge = "top",
  terrace = "top",
  roof = "top",
  wall = "upright",
  cliff = "upright",
  waterfall = "upright",
  shell = "upright",
  tree = "upright",
  fence = "upright",
  sign = "upright",
  cylinder = "cylinder",
  canopy = "canopy",
  stump = "cylinder",
  can = "cylinder",
  planter = "planter",
  billboard = "billboard",
  signpost = "billboard",
  post = "post",
  column = "post",
  grass = "grass",
  flower = "flower",
  bed = "top",
  backrest = "top",
  stool = "billboard",
  counter = "upright",
  table = "upright",
  desk = "upright",
  prop = "billboard",
  cutout = "billboard",
  bike = "billboard",
  console = "billboard",
  relief = "relief",
  bookcase = "bookcase",
  stair_n = "stair",
  stair_down_n = "stair",
  stair_e = "stair",
  stair_w = "stair",
  stair_down_e = "stair",
  stair_down_w = "stair",
  ladder = "flat",
}

local TERRAIN = { flat = true, top = true, upright = true }

local spec = nil
local cache = {}
local figCache = {}
local mntCache = {}
local bgCache = {}
local levelCache = setmetatable({}, { __mode = "k" })
local blockRevision = {}

local function load()
  if spec == nil then
    local ok, s = pcall(V.data, "voxel_heights")
    spec = (ok and type(s) == "table") and s or false
  end
  return spec or nil
end

local function crystalSheet(tileset)
  return type(tileset) == "table" and tileset.collision ~= nil
    and (tileset.imageHeight or 0) > 48
end

function TileShape.key(tileset)
  if type(tileset) ~= "table" then return tileset end
  local id = tileset.id
  if crystalSheet(tileset) then
    local s = load()
    local k = tostring(id) .. "@crystal"
    if s and s.tilesets and s.tilesets[k] then return k end
  end
  return id
end

local function entryOf(tileset)
  local s = load()
  return s and s.tilesets and s.tilesets[TileShape.key(tileset)]
end

function TileShape.entry(tileset)
  return entryOf(tileset)
end

function TileShape.heights()
  local s = load()
  local out = {}
  for class, h in pairs(FALLBACK_HEIGHTS) do out[class] = h end
  for class, h in pairs(s and s.heights or {}) do
    if type(h) == "number" and FALLBACK_HEIGHTS[class] then out[class] = h end
  end
  return out
end

local function authoredGroups(entry, heights)
  local out = {}
  if entry then
    for class, tiles in pairs(entry) do
      if heights[class] and type(tiles) == "table" then
        for _, t in ipairs(tiles) do out[t] = class end
      end
    end
  end
  return out
end

local function authoredConditions(entry, heights)
  if type(entry) ~= "table" then return nil end
  local out, any = {}, false

  local function collect(spec, side)
    if type(spec) ~= "table" then return end
    for tile, rules in pairs(spec) do
      if type(tile) == "number" and type(rules) == "table" then
        local list = out[tile] or {}
        for _, rule in ipairs(rules) do
          if type(rule) == "table" and heights[rule.class]
             and type(rule[side]) == "table" then
            local set = {}
            for _, t in ipairs(rule[side]) do set[t] = true end
            local rows = tonumber(rule.rows)
            if rows and (rows < 1 or rows ~= math.floor(rows)) then
              rows = nil
            end
            list[#list + 1] = { side = side, set = set, class = rule.class,
                                rows = rows }
          end
        end
        if #list > 0 then
          out[tile] = list
          any = true
        end
      end
    end
  end

  collect(entry.when_above, "above")
  collect(entry.when_below, "below")
  collect(entry.when_left, "left")
  collect(entry.when_right, "right")
  collect(entry.when_beside, "beside")
  return any and out or nil
end

local function shapeFor(class, heights, authored, rows)
  rows = rows or 1
  return { class = class, h = (heights[class] or 0) * rows, rows = rows,
           art = ART[class] or "upright",
           flat = ART[class] == "flat" or class == "grass"
                  or class == "flower",
           authored = authored or false }
end

function TileShape.forMap(map)
  local tileset = map.tileset
  local id = TileShape.key(tileset)
  if id and cache[id] then return cache[id] end

  local entry = entryOf(tileset)
  local heights = TileShape.heights()
  do
    local over = entry and entry.heights
    if type(over) == "table" then
      for class, h in pairs(over) do
        if type(h) == "number" and FALLBACK_HEIGHTS[class] then
          heights[class] = h
        end
      end
    end
  end
  local authored = authoredGroups(entry, heights)
  local count = math.floor((tileset.imageWidth or 128) / 8)
                * math.floor((tileset.imageHeight or 48) / 8)

  local flowerTiles = {}
  do
    local ok, declared = pcall(function()
      if tileset.animatedTiles then return tileset.animatedTiles end
      local TileRenderer = require("src.render.TileRenderer")
      return TileRenderer.defaultAnimatedTiles(tileset)
    end)
    if ok then
      for _, spec in ipairs(type(declared) == "table" and declared or {}) do
        if spec.kind == "frames" and spec.tile then
          flowerTiles[spec.tile] = true
        end
      end
    end
  end

  local shapes = { classes = {}, cond = authoredConditions(entry, heights) }
  shapes.actorHeight = entry and entry.actorHeight
  if entry and type(entry.walk_flat) == "table" then
    shapes.walkFlat = {}
    for _, t in ipairs(entry.walk_flat) do shapes.walkFlat[t] = true end
  end
  for class in pairs(FALLBACK_HEIGHTS) do
    shapes.classes[class] = shapeFor(class, heights)
  end
  if shapes.cond then
    shapes.condShape = {}
    for _, rules in pairs(shapes.cond) do
      for _, rule in ipairs(rules) do
        rule.shape = shapeFor(rule.class, heights, true, rule.rows)
        shapes.condShape[rule.class] = shapes.condShape[rule.class]
          or rule.shape
      end
    end
  end
  if tileset.collision then
    local s = load()
    local classes = (s and s.collision) or {}
    for class, name in pairs(classes) do
      if type(class) == "number" and heights[name] then
        shapes.coll = shapes.coll or {}
        shapes.coll[class] = shapeFor(name, heights, true)
      end
    end
    local grassy = {}
    if type(tileset.grassTiles) == "table" then
      for _, class in ipairs(tileset.grassTiles) do grassy[#grassy + 1] = class end
    end
    if tileset.grassTile ~= nil then grassy[#grassy + 1] = tileset.grassTile end
    for _, class in ipairs(grassy) do
      if type(class) == "number" then
        shapes.coll = shapes.coll or {}
        if not shapes.coll[class] then
          shapes.coll[class] = shapeFor("grass", heights, true)
        end
      end
    end
  end
  local perTile = not tileset.collision
  for t = 0, count - 1 do
    local class = authored[t]
    if class then
      shapes[t] = shapeFor(class, heights, true)
      if entry.faceOnly then shapes[t].cap = entry.faceOnly[t] end
      if entry.counterCap then shapes[t].counterCap = entry.counterCap[t] end
    elseif perTile and t == tileset.grassTile then
      shapes[t] = shapeFor("grass", heights, true)
    elseif perTile and flowerTiles[t] then
      shapes[t] = shapeFor("flower", heights, true)
    elseif perTile and map.waterTiles and map.waterTiles[t] then
      shapes[t] = shapes.classes.water
    elseif perTile and map.walkable and map.walkable[t] then
      shapes[t] = shapes.classes.ground
    else
      shapes[t] = shapes.classes.wall
    end
  end
  shapes.count = count
  if id then cache[id] = shapes end
  return shapes
end

local function ruleHit(map, rule, tx, ty)
  local set, side = rule.set, rule.side
  local function hit(dx, dy)
    local n = map:tileAt(tx + dx, ty + dy)
    return n ~= nil and set[n] == true
  end
  if side == "above" then return hit(0, -1) end
  if side == "below" then return hit(0, 1) end
  if side == "left" then return hit(-1, 0) end
  if side == "right" then return hit(1, 0) end
  return hit(0, -1) or hit(0, 1) or hit(-1, 0) or hit(1, 0)
end

local function cellColl(map, cx, cy)
  if type(map.cellCollision) == "function" then
    return map:cellCollision(cx, cy)
  end
  return map:cellTile(cx, cy)
end

local function resolve(map, shapes, tile, tx, ty)
  local cx = math.floor(tx / 2)
  local cy = math.floor(ty / 2)
  if shapes.walkFlat and shapes.walkFlat[tile]
     and map:isWalkableCell(cx, cy) then
    return shapes.classes.ground
  end
  local rules = shapes.cond and shapes.cond[tile]
  if rules then
    for _, rule in ipairs(rules) do
      if ruleHit(map, rule, tx, ty) then
        return rule.shape or shapes.condShape[rule.class]
      end
    end
  end
  local s = shapes[tile]
  if not s or s.authored then return s end
  if shapes.coll then
    local cs = shapes.coll[cellColl(map, cx, cy)]
    if cs then return cs end
  end
  if map:isWaterCell(cx, cy) then return shapes.classes.water end
  if map:isWalkableCell(cx, cy) then return shapes.classes.ground end
  return s
end

local function hopCell(map, shapes, cx, cy)
  if not shapes.coll then return false end
  local c = cellColl(map, cx, cy)
  return type(c) == "number" and c >= 0xa0 and c <= 0xa7
end

local function doorCell(map, cx, cy)
  return type(map.isDoorTileCell) == "function"
    and map:isDoorTileCell(cx, cy) and true or false
end

local function cellLift(map, shapes, cx, cy)
  local lift, stair, top = 0, false, nil
  for dy = 0, 1 do
    for dx = 0, 1 do
      local tx, ty = cx * 2 + dx, cy * 2 + dy
      local t = map:tileAt(tx, ty)
      local s = t and resolve(map, shapes, t, tx, ty)
      if s then
        if s.art == "stair" then
          stair = true
        elseif TERRAIN[s.art] and s.h ~= 0 and s.h > lift then
          lift, top = s.h, s
        elseif TERRAIN[s.art] and s.h < 0 and lift == 0 then
          lift = s.h
        end
      end
    end
  end
  return lift, stair, top
end

local WALL_E = { [0xb0] = true, [0xb4] = true, [0xb6] = true }
local WALL_W = { [0xb1] = true, [0xb5] = true, [0xb7] = true }
local WALL_N = { [0xb2] = true, [0xb6] = true, [0xb7] = true }
local WALL_S = { [0xb3] = true, [0xb4] = true, [0xb5] = true }

local function levels(map, shapes)
  local def = map.def
  local blocks = map.blocks or (def and def.blocks)
  local hit = levelCache[map]
  local rev = blockRevision[map.id or false]
  if hit and hit.shapes == shapes and hit.blocks == blocks and hit.rev == rev then
    return hit
  end
  local W = (def and def.width or 0) * 2
  local H = (def and def.height or 0) * 2
  local lift, tops, coll = {}, {}, {}
  for cy = 0, H - 1 do
    for cx = 0, W - 1 do
      if doorCell(map, cx, cy) then
        lift[cy * W + cx] = 0
      elseif map:isWalkableCell(cx, cy) and not hopCell(map, shapes, cx, cy) then
        local l, stair, top = cellLift(map, shapes, cx, cy)
        if not stair then
          local k = cy * W + cx
          lift[k] = l
          tops[k] = top or shapes.classes.ground
          if shapes.coll then coll[k] = cellColl(map, cx, cy) end
        end
      end
    end
  end
  local flat, seen = {}, {}
  local queue = {}
  local function visit(n, open)
    if open and lift[n] and not seen[n] then
      seen[n] = true
      queue[#queue + 1] = n
    end
  end
  for k, l0 in pairs(lift) do
    if not seen[k] then
      local comp, mixed = {}, false
      seen[k] = true
      queue[1] = k
      while #queue > 0 do
        local c = table.remove(queue)
        comp[#comp + 1] = c
        if lift[c] ~= l0 or lift[c] < 0 then mixed = true end
        local cx, cy = c % W, math.floor(c / W)
        local cc = coll[c]
        visit(c - 1, cx > 0 and not WALL_W[cc] and not WALL_E[coll[c - 1]])
        visit(c + 1, cx < W - 1 and not WALL_E[cc] and not WALL_W[coll[c + 1]])
        visit(c - W, cy > 0 and not WALL_N[cc] and not WALL_S[coll[c - W]])
        visit(c + W, cy < H - 1 and not WALL_S[cc] and not WALL_N[coll[c + W]])
      end
      if mixed then
        for _, c in ipairs(comp) do
          if lift[c] ~= 0 then flat[c] = true end
        end
      end
    end
  end
  hit = { shapes = shapes, blocks = blocks, flat = flat, tops = tops,
          W = W, H = H, rev = rev }
  levelCache[map] = hit
  return hit
end

function TileShape.at(map, shapes, tile, tx, ty)
  local s = resolve(map, shapes, tile, tx, ty)
  if not s or s.h == 0 or not TERRAIN[s.art] then return s end
  local L = levels(map, shapes)
  local cx, cy = math.floor(tx / 2), math.floor(ty / 2)
  if cx < 0 or cy < 0 or cx >= L.W or cy >= L.H then return s end
  local k = cy * L.W + cx
  if L.flat[k] then return shapes.classes.ground end
  if s.h < 0 and L.tops[k] then return L.tops[k] end
  return s
end

function TileShape.roomPanels(S, map)
  if S.outdoor or map.id == "SS_ANNE_BOW" or map.tileset.id == "SHIP_PORT" then return end
  local tileset = map.tileset
  local entry = entryOf(tileset)
  if not entry or not (entry.wall or entry.wallEdge) then return end
  local key = V.require("GridKey").of
  local stride = key(0, 1) - key(0, 0)
  local w, h = tileset.imageWidth or 128, tileset.imageHeight or 48
  local perRow = tileset.tilesPerRow or 16
  local function band(x, z, y, tile)
    local u, v = tile % perRow * 8, math.floor(tile / perRow) * 8
    local u0, u1 = (u + 0.02) / w, (u + 7.98) / w
    local v0, v1 = (v + 0.02) / h, (v + 7.98) / h
    S.objectQuads[#S.objectQuads + 1] = {
      { x, y, z }, { x + 8, y, z }, { x + 8, y + 8, z }, { x, y + 8, z },
      uv = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } }, shade = 1,
    }
  end
  if entry.wallBehind then
    V.require("StructureMatcher").each(entry.wallBehind, S.tileAt, 0, S.tw - 1, 0, 1,
      function(p, x, y)
        if not S.skip[key(x, y)] then return end
        for tx = x, x + p.w - 1 do
          S.ground[key(tx, y)], S.ground[key(tx, y + 1)] = nil, nil
          band(tx * 8, 15, 0, p.tile)
          band(tx * 8, 15, 8, p.tile)
        end
      end)
  end
  local caps = {}
  if tileset.collision then
    for _, t in pairs(entry.faceOnly or {}) do caps[t] = true end
  end
  local extra = entry.wallExtra and entry.wallExtra[map.id]
  local base = entry.wallBaseBlock and map.def and map.def.borderBlock == entry.wallBaseBlock
    and tileset.blocks[entry.wallBaseBlock + 1]
  local function wall(k)
    local s = S.shapeAt[k]
    if not s or S.skip[k] or (entry.wallKeep and entry.wallKeep[S.tileAt[k]]) then return false end
    if extra and k < key(0, entry.wallDepth) and extra[S.tileAt[k]] then return true end
    return s.class == "wall" and (s.authored or caps[S.tileAt[k]]) or s.class == entry.wallEdge
  end
  local function outside(k)
    local s = S.shapeAt[k]
    return not s or s.class == "void" or S.tileAt[k] == entry.wallVoid
  end
  local edges = {}
  local budget = V.require("BuildBudget")
  local function mark(k, step)
    for _ = 1, entry.wallDepth or 2 do
      if not wall(k) or outside(k) then break end
      edges[k] = true
      k = k + step
    end
  end
  for y = 0, S.th - 1 do
    budget.tick()
    for x = 0, S.tw - 1 do
      local k = key(x, y)
      if entry.wallVoid and S.tileAt[k] == entry.wallVoid then
        S.skip[k] = true
      elseif wall(k) then
        if y == 0 or outside(k - stride) then mark(k, stride) end
        if y == S.th - 1 or outside(k + stride) then mark(k, -stride) end
        if x == 0 or outside(k - 1) then mark(k, 1) end
        if x == S.tw - 1 or outside(k + 1) then mark(k, -1) end
      end
    end
  end
  for y = 0, S.th - 1 do
    budget.tick()
    for x = 0, S.tw - 1 do
      local k = key(x, y)
      if edges[k] then
        S.skip[k] = true
        if base then S.ground[k] = base[y % 4 * 4 + x % 4 + 1] end
        if y < S.th - 1 and not edges[k + stride] and not outside(k + stride) then
          local z = y == 0 and S.skip[k + stride] and 15 or (y + 1) * 8
          local below = S.shapeAt[k + stride]
          local bottom = extra and below.class == "counter" and below.h or 0
          band(x * 8, z, bottom, S.tileAt[k])
          band(x * 8, z, bottom + 8, S.tileAt[edges[k - stride] and k - stride or k])
        end
      end
    end
  end
  if not base then return end
  local function level(k)
    for row = -1, 2 do
      for col = -1, 2 do
        local n = k + row * stride + col
        if not S.skip[n] and ((S.runs and S.runs[n]) or (S.shapeAt[n] and S.shapeAt[n].h ~= 0)) then return false end
      end
    end
    return true
  end
  local ground = S.ground
  local shade = { 1, 1, 1, 1 }
  for y = 0, S.th - 2, 2 do
    budget.tick()
    for x = 0, S.tw - 2, 2 do
      local k = key(x, y)
      local t = ground[k]
      if edges[k] and edges[k + 1] and edges[k + stride] and edges[k + stride + 1]
          and t and t % perRow < perRow - 1 and ground[k + 1] == t + 1
          and ground[k + stride] == t + perRow and ground[k + stride + 1] == t + perRow + 1
          and level(k) then
        local u, v = t % perRow * 8, math.floor(t / perRow) * 8
        local u0, u1 = (u + 0.02) / w, (u + 15.98) / w
        local v0, v1 = (v + 0.02) / h, (v + 15.98) / h
        local a, z = x * 8, y * 8
        S.objectQuads[#S.objectQuads + 1] = {
          { a, 0, z }, { a + 16, 0, z }, { a + 16, 0, z + 16 }, { a, 0, z + 16 },
          uv = { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }, shade = shade,
        }
        ground[k], ground[k + 1], ground[k + stride], ground[k + stride + 1] = nil, nil, nil, nil
      end
    end
  end
end

function TileShape.groundAt(map, cx, cy)
  if not map:inBounds(cx, cy) then return 0 end
  local shapes = TileShape.forMap(map)
  local tx, ty = cx * 2, cy * 2 + 1
  local tile = map:tileAt(tx, ty)
  if shapes.actorHeight and shapes.actorHeight[tile] then return shapes.actorHeight[tile] end
  local s = TileShape.at(map, shapes, tile, tx, ty)
  if not s or s.h <= 0 or s.art == "stair" or s.art == "upright" then
    return 0
  end
  if s.art ~= "top" and map:isWalkableCell(cx, cy) then return 0 end
  return s.h
end

local function authoredMasks(list)
  local out = {}
  if type(list) ~= "table" then return out end
  for _, f in ipairs(list) do
    local ok = type(f) == "table" and type(f.w) == "number"
               and type(f.tiles) == "table" and type(f.under) == "table"
               and type(f.pixels) == "table"
    local w = ok and math.floor(f.w) or 0
    local h = (w >= 1) and (#f.tiles / w) or 0
    ok = ok and w >= 1 and h >= 1 and h == math.floor(h)
         and #f.under == #f.tiles and #f.pixels == h * 8
    if ok then
      for i = 1, h * 8 do
        local row = f.pixels[i]
        if type(row) ~= "string" or #row ~= w * 8 then
          ok = false
          break
        end
      end
    end
    if ok then
      local mask, n = {}, 0
      for ly = 0, h * 8 - 1 do
        local row = f.pixels[ly + 1]
        for lx = 0, w * 8 - 1 do
          if row:sub(lx + 1, lx + 1) ~= "." then
            mask[ly * (w * 8) + lx] = true
            n = n + 1
          end
        end
      end
      local depth = tonumber(f.depth)
      local thin = nil
      if type(f.thin) == "table" and tonumber(f.thin.rows)
         and tonumber(f.thin.depth) then
        thin = { rows = math.floor(tonumber(f.thin.rows)),
                 depth = math.floor(tonumber(f.thin.depth)) }
      end
      local flat = nil
      if type(f.flat) == "table" and type(f.flat.x) == "table"
         and type(f.flat.rows) == "table" then
        flat = { x0 = math.floor(f.flat.x[1]), x1 = math.floor(f.flat.x[2]),
                 r0 = math.floor(f.flat.rows[1]),
                 r1 = math.floor(f.flat.rows[2]) }
      end
      if n > 0 then
        out[#out + 1] = { w = w, h = h, n = n, mask = mask,
                          tiles = f.tiles, under = f.under,
                          depth = depth and math.floor(depth) or nil,
                          thin = thin, flat = flat }
      end
    end
  end
  return out
end

function TileShape.figures(tileset)
  local tilesetId = TileShape.key(tileset)
  local hit = figCache[tilesetId]
  if hit ~= nil then return hit or nil end

  local entry = entryOf(tilesetId)
  local out = authoredMasks(entry and entry.figures)

  figCache[tilesetId] = (#out > 0) and out or false
  return figCache[tilesetId] or nil
end

function TileShape.mounted(tileset)
  local tilesetId = TileShape.key(tileset)
  local hit = mntCache[tilesetId]
  if hit ~= nil then return hit or nil end

  local entry = entryOf(tilesetId)
  local out = authoredMasks(entry and entry.mounted)

  mntCache[tilesetId] = (#out > 0) and out or false
  return mntCache[tilesetId] or nil
end

local SHADES = { black = true, dark = true, light = true, white = true }

function TileShape.propBg(tileset)
  local tilesetId = TileShape.key(tileset)
  local hit = bgCache[tilesetId]
  if hit ~= nil then return hit or nil end

  local entry = entryOf(tilesetId)
  local list = entry and entry.prop_bg
  local out, any = {}, false
  if type(list) == "table" then
    for _, rule in ipairs(list) do
      if type(rule) == "table" and type(rule.tiles) == "table"
         and type(rule.shades) == "table" then
        local set, n = {}, 0
        for _, name in ipairs(rule.shades) do
          if SHADES[name] then
            set[name] = true
            n = n + 1
          end
        end
        if n > 0 then
          for _, t in ipairs(rule.tiles) do
            if type(t) == "number" then
              out[t] = set
              any = true
            end
          end
        end
      end
    end
  end

  bgCache[tilesetId] = any and out or false
  return bgCache[tilesetId] or nil
end

function TileShape.voxAsset(tilesetId, orientation)
  local entry = entryOf(tilesetId)
  local vox = entry and entry.fence_vox
  local name = type(vox) == "table" and vox[orientation] or nil
  if type(name) ~= "string" or name == "" then return nil end
  return name:gsub("%.vox$", "")
end

function TileShape.voxTiles(tilesetId, orientation)
  local entry = entryOf(tilesetId)
  local vox = entry and entry.fence_vox
  if type(vox) ~= "table" then return nil end
  local tiles = vox[orientation .. "_tiles"]
  return type(tiles) == "table" and tiles or nil
end

function TileShape.cylinderVox(tilesetId, tile)
  local entry = entryOf(tilesetId)
  local vox = entry and entry.cylinder_vox
  local name = type(vox) == "table" and vox[tile] or nil
  if type(name) ~= "string" or name == "" then return nil end
  return (name:gsub("%.vox$", ""))
end

function TileShape.canopyVox(tilesetId, period)
  local entry = entryOf(tilesetId)
  local vox = entry and entry.canopy_vox
  local name = type(vox) == "table" and vox[period] or nil
  if type(name) ~= "string" or name == "" then return nil end
  return name:gsub("%.vox$", "")
end

function TileShape.canopyVoxRotation(tilesetId)
  local entry = entryOf(tilesetId)
  local rotation = entry and entry.canopy_vox_rotation
  return type(rotation) == "number" and rotation or 0
end

function TileShape.canopyVoxPitch(tilesetId)
  local entry = entryOf(tilesetId)
  local pitch = entry and entry.canopy_vox_pitch
  return type(pitch) == "number" and pitch or 0
end

function TileShape.bookcaseBackfill(tilesetId)
  local entry = entryOf(tilesetId)
  local mode = entry and entry.bookcase_backfill
  return mode == "above" and mode or nil
end

function TileShape.bookcaseRelief(tilesetId)
  local entry = entryOf(tilesetId)
  return not (entry and entry.bookcase_relief == false)
end

function TileShape.invalidate()
  spec = nil
  cache = {}
  figCache = {}
  mntCache = {}
  bgCache = {}
  levelCache = setmetatable({}, { __mode = "k" })
end

function TileShape.release(map)
  if map then levelCache[map] = nil end
end

function TileShape.touch(mapId)
  if mapId == nil then return end
  blockRevision[mapId] = (blockRevision[mapId] or 0) + 1
end

return TileShape
