
local V = ...

local Assets = require("src.render.Assets")
local RuntimeHooks = V.require("RuntimeHooks")
local Buildings = V.require("Buildings")
local TileShape = V.require("TileShape")
local VoxAssets = V.require("VoxAssets")
local DayNight = V.require("DayNight")
local Budget = V.require("BuildBudget")
local GridKey = V.require("GridKey")
local VegetationBuilder = V.require("VegetationBuilder")
local StructureMatcher = V.require("StructureMatcher")
local StairBuilder = V.require("StairBuilder")
local BookcaseBuilder = V.require("BookcaseBuilder")

local Structures = {}

local RING = 12
Structures.MARGIN = RING

Structures.ROUND_RING = 12

Structures.HULL_BILLBOARDS = true

Structures.BILLBOARD_CROSS = true

Structures.TREE_TIER = "full"

Structures.CANOPY_SPREAD = 1.2

local OBJECT_MAX_ROWS = 6
local OBJECT_MAX_QUADS = 4096
local TILE_BG_RATIO = 0.20
local CLUSTER_MIN_BG = 0.05
local OBJECT_DEPTH = 6
local PINNED_DEPTH = { billboard = 10, prop = 5, stool = 10, cutout = 1,
                       console = 10, post = 6, signpost = 2, bike = 2 }

local MAX_ROWS = 6

local cache = {}


local atlasData = {}

local function pixels(tileset, _map)
  local path = tileset and tileset.image
  if not path then return nil end
  if atlasData[path] == nil then
    local ok, data = pcall(Assets.imageData, path)
    atlasData[path] = (ok and data and data.getPixel) and data or false
  end
  return atlasData[path] or nil
end

local function voidTiles(tileset, map)
  local data = pixels(tileset, map)
  if not data then return nil end
  local perRow = tileset.tilesPerRow or 16
  local iw, ih = data:getDimensions()
  local set = {}
  for t = 0, (iw / 8) * (ih / 8) - 1 do
    local ox = (t % perRow) * 8
    local oy = math.floor(t / perRow) * 8
    local void = true
    for py = 0, 7 do
      for px = 0, 7 do
        local r, g, b, a = data:getPixel(ox + px, oy + py)
        if a > 0 and math.max(r, g, b) > 0.17 then
          void = false
          break
        end
      end
      if not void then break end
    end
    if void then set[t] = true end
  end
  return set
end


local DIRS4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function stampVoxCell(S, quads, tx, ty, tiles, rotation, width, depth,
                            pitch, height, ring)
  if not (quads and #quads > 0) then return false end
  local list = ring and S.ringVox or S.voxQuads
  list[#list + 1] = { group = quads,
    ox = math.floor(tx / 2) * 16, oy = 0, oz = math.floor(ty / 2) * 16, scale = 1,
    rotation = rotation, width = width, depth = depth, pitch = pitch, height = height,
    ax = tx, ay = ty }
  for _, c in ipairs(tiles or {}) do
    local k = GridKey.of(c[1], c[2])
    S.skip[k] = true
    S.ground[k] = false
  end
  return true
end

local function fenceRegionTiles(S, region, allowed)
  if type(allowed) ~= "table" or #region.tiles == 0 then return nil end
  local cells = {}
  for _, c in ipairs(region.tiles) do
    local tile = S.tileAt[GridKey.of(c[1], c[2])]
    local match = false
    for _, id in ipairs(allowed) do
      if tile == id then match = true break end
    end
    if not match then return nil end
    local cellKey = GridKey.of(math.floor(c[1] / 2), math.floor(c[2] / 2))
    cells[cellKey] = cells[cellKey] or {}
    cells[cellKey][#cells[cellKey] + 1] = c
  end
  return cells
end

local function isDoorCell(map, cx, cy)
  if type(map.isDoorTileCell) == "function" then
    return map:isDoorTileCell(cx, cy) and true or false
  end
  local doors = map.doorTiles
  return doors and doors[map:cellTile(cx, cy)] or false
end

function Structures.forMap(map)
  local S = cache[map.id]
  if S then return S end

  local tileset = map.tileset
  local shapes = TileShape.forMap(map)
  local void = voidTiles(tileset, map)
  local perRow = tileset.tilesPerRow or 16

  local def = map.def
  local tw, th = def.width * 4, def.height * 4
  local x0, x1 = -RING, tw + RING - 1
  local y0, y1 = -RING, th + RING - 1

  local borderId = RuntimeHooks.borderBlockFor(map)
  local borderBlk = borderId and tileset.blocks[borderId + 1] or nil
  local hullRingOnly = borderBlk and RuntimeHooks.treeVoidFill(map)
  local tw2, th2 = tw, th
  local function tileLookup(tx, ty)
    if tx >= 0 and ty >= 0 and tx < tw2 and ty < th2 then
      return map:tileAt(tx, ty)
    end
    if not borderBlk then return nil end
    if hullRingOnly and (tx < -Structures.ROUND_RING or ty < -Structures.ROUND_RING
                         or tx >= tw2 + Structures.ROUND_RING
                         or ty >= th2 + Structures.ROUND_RING) then
      return nil
    end
    return borderBlk[(ty % 4) * 4 + (tx % 4) + 1] or 0
  end
  local Ports = V.require("ShipPorts")
  local port = Ports[map.id]
  local shapeAt, tileAt = {}, {}
  for ty = y0, y1 do
    for tx = x0, x1 do
      Budget.tick()
      local tile = tileLookup(tx, ty)
      if tile then
        local k = GridKey.of(tx, ty)
        local water = port and Ports.waterTile(port, map, tx, ty)
        tile = water or tile
        local sampleX = water and (port.x - 1) * 4 + tx % 4 or tx
        local s = TileShape.at(map, shapes, tile, sampleX, ty)
        if map.id == "SS_ANNE_BOW" then tile, s = Ports.bow(map, shapes, tile, tx, ty, s) end
        local onBody = tx >= 0 and ty >= 0 and tx < tw and ty < th
        if s and void and void[tile] and (not s.authored or not onBody) then
          s = shapes.classes.void
        end
        shapeAt[k], tileAt[k] = s, tile
      end
    end
  end

  S = { shapeAt = shapeAt, tileAt = tileAt, outdoor = RuntimeHooks.isOutdoor(def),
        hideBareRing = hullRingOnly or nil,
        runs = {}, skip = {}, ground = {}, doorFold = {}, objectQuads = {},
        grassQuads = {}, flowerQuads = {}, roundStamps = {}, figures = {},
        voxQuads = {}, ringVox = {}, margin = RING, tw = tw, th = th }
  S.progress = Structures.progress
  VoxAssets.TIER = Structures.TREE_TIER
  VegetationBuilder.THIN = Structures.TREE_TIER == "stack"
  S.pixels = pixels(tileset, map)
  Buildings.build(S, map, S.pixels, perRow)
  if S.progress then S.progress(0.8) end

  for cy = math.floor(y0 / 2), math.floor(y1 / 2) do
    for cx = math.floor(x0 / 2), math.floor(x1 / 2) do
      if isDoorCell(map, cx, cy) then
        local northK = GridKey.of(cx * 2, cy * 2 - 1)
        local ns = shapeAt[northK]
        if ns and ns.art == "upright" then
          for dy = 0, 1 do
            for dx = 0, 1 do
              local dk = GridKey.of(cx * 2 + dx, cy * 2 + dy)
              local ds = shapeAt[dk]
              if not (ds and ds.authored) then
                shapeAt[dk] = shapes.classes.wall
                S.doorFold[dk] = true
              end
            end
          end
        end
      end
    end
  end

  local function structural(k)
    local s = shapeAt[k]
    return s and s.art == "upright" and not s.authored
  end

  local groundTiles = {}
  do
    local seenG = {}
    for k, s in pairs(shapeAt) do
      if s and s.flat and s.class == "ground" then
        local t = tileAt[k]
        if t and not seenG[t] then
          seenG[t] = true
          groundTiles[#groundTiles + 1] = t
        end
      end
    end
  end
  Structures.buildCylinders(S, map, x0, x1, y0, y1, groundTiles)

  Structures.buildStairs(S, map, x0, x1, y0, y1)

  Structures.buildBookcases(S, map, x0, x1, y0, y1, pixels(tileset, map), perRow)

  Structures.buildFigures(S, map, x0, x1, y0, y1)

  Structures.buildMounted(S, map, x0, x1, y0, y1)

  local seen = {}
  local regions = {}
  for ty = y0, y1 do
    for tx = x0, x1 do
      local k = GridKey.of(tx, ty)
      if structural(k) and not seen[k] then
        local region = { tiles = {}, minX = tx, maxX = tx,
                         minY = ty, maxY = ty }
        local queue = { { tx, ty } }
        seen[k] = true
        while #queue > 0 do
          Budget.tick()
          local c = table.remove(queue)
          local cx, cy = c[1], c[2]
          region.tiles[#region.tiles + 1] = c
          region.minX = math.min(region.minX, cx)
          region.maxX = math.max(region.maxX, cx)
          region.minY = math.min(region.minY, cy)
          region.maxY = math.max(region.maxY, cy)
          for _, d in ipairs(DIRS4) do
            local nx, ny = cx + d[1], cy + d[2]
            if nx >= x0 and nx <= x1 and ny >= y0 and ny <= y1 then
              local nk = GridKey.of(nx, ny)
              if structural(nk) and not seen[nk] then
                seen[nk] = true
                queue[#queue + 1] = { nx, ny }
              end
            end
          end
        end
        regions[#regions + 1] = region
      end
    end
  end

  local data = pixels(tileset, map)
  for _, region in ipairs(regions) do
    Budget.tick()
    local leftover = region.tiles
    local horizontalName = TileShape.voxAsset(tileset, "horizontal")
    local horizontalTiles = TileShape.voxTiles(tileset, "horizontal")
    local fenceCells = horizontalName
      and fenceRegionTiles(S, region, horizontalTiles) or nil
    local horizontalQuads = horizontalName and fenceCells
      and VoxAssets.quads(horizontalName) or nil
    if horizontalQuads and fenceCells then
      for _, tiles in pairs(fenceCells) do
        stampVoxCell(S, horizontalQuads, tiles[1][1], tiles[1][2], tiles)
      end
      leftover = {}
    elseif data then
      leftover = Structures.extractObjects(S, map, region, data, perRow)
    end
    if #leftover > 0 then
      Structures.buildVolume(S, map, leftover)
    end
  end

  if data then
    local seenB = {}
    for ty = y0, y1 do
      for tx = x0, x1 do
        local k = GridKey.of(tx, ty)
        local s = shapeAt[k]
        if s and s.art == "billboard" and not seenB[k] then
          local reg = { tiles = {}, minX = tx, maxX = tx,
                        minY = ty, maxY = ty }
          local queue = { { tx, ty } }
          seenB[k] = true
          while #queue > 0 do
            Budget.tick()
            local c = table.remove(queue)
            reg.tiles[#reg.tiles + 1] = c
            reg.minX = math.min(reg.minX, c[1])
            reg.maxX = math.max(reg.maxX, c[1])
            reg.minY = math.min(reg.minY, c[2])
            reg.maxY = math.max(reg.maxY, c[2])
            for _, d in ipairs(DIRS4) do
              local nk = GridKey.of(c[1] + d[1], c[2] + d[2])
              local ns = shapeAt[nk]
              if ns and ns.art == "billboard" and ns.class == s.class
                 and not seenB[nk] then
                seenB[nk] = true
                queue[#queue + 1] = { c[1] + d[1], c[2] + d[2] }
              end
            end
          end
          Structures.extractObjects(S, map, reg, data, perRow, true)
        end
      end
    end

    local postCells = {}
    for ty = y0, y1 do
      for tx = x0, x1 do
        local s = shapeAt[GridKey.of(tx, ty)]
        if s and s.art == "post" then
          local ck = GridKey.of(math.floor(tx / 2), math.floor(ty / 2))
          postCells[ck] = postCells[ck] or {}
          local list = postCells[ck]
          list[#list + 1] = { tx, ty }
        end
      end
    end
    for _, tiles in pairs(postCells) do
      Budget.tick()
      local reg = { tiles = tiles,
                    minX = tiles[1][1], maxX = tiles[1][1],
                    minY = tiles[1][2], maxY = tiles[1][2] }
      for _, c in ipairs(tiles) do
        reg.minX = math.min(reg.minX, c[1])
        reg.maxX = math.max(reg.maxX, c[1])
        reg.minY = math.min(reg.minY, c[2])
        reg.maxY = math.max(reg.maxY, c[2])
      end
      local verticalName = TileShape.voxAsset(tileset, "vertical")
      local verticalQuads = verticalName and VoxAssets.quads(verticalName) or nil
      if not stampVoxCell(S, verticalQuads, tiles[1][1], tiles[1][2], tiles) then
        Structures.extractObjects(S, map, reg, data, perRow, "opaque")
      end
    end

    local seenR = {}
    for ty = y0, y1 do
      for tx = x0, x1 do
        local k = GridKey.of(tx, ty)
        local s = shapeAt[k]
        if s and s.art == "relief" and not seenR[k] then
          local reg = { tiles = {}, minX = tx, maxX = tx,
                        minY = ty, maxY = ty }
          local queue = { { tx, ty } }
          seenR[k] = true
          while #queue > 0 do
            Budget.tick()
            local c = table.remove(queue)
            reg.tiles[#reg.tiles + 1] = c
            reg.minX = math.min(reg.minX, c[1])
            reg.maxX = math.max(reg.maxX, c[1])
            reg.minY = math.min(reg.minY, c[2])
            reg.maxY = math.max(reg.maxY, c[2])
            for _, d in ipairs(DIRS4) do
              local nk = GridKey.of(c[1] + d[1], c[2] + d[2])
              local ns = shapeAt[nk]
              if ns and ns.art == "relief" and ns.class == s.class
                 and not seenR[nk] then
                seenR[nk] = true
                queue[#queue + 1] = { c[1] + d[1], c[2] + d[2] }
              end
            end
          end
          for _, c in ipairs(reg.tiles) do
            local ck = GridKey.of(c[1], c[2])
            S.skip[ck] = true
            S.ground[ck] = false
          end
          Structures.buildRelief(S, map, reg, data, perRow, s.h or 5)
        end
      end
    end

  if S.progress then S.progress(0.9) end
  VegetationBuilder.buildGrass(S, map, 0, tw - 1, 0, th - 1, data)

  VegetationBuilder.buildFlowers(S, map, tw, th, x0, x1, y0, y1, data)
  end

  do
    local okP, prof = pcall(V.data, "voxel_heights")
    local entry = okP and type(prof) == "table" and TileShape.entry(tileset)
    local pg = entry and entry.prop_ground
    if type(pg) == "table" then
      for k, skipped in pairs(S.skip) do
        if skipped then
          local g = pg[S.tileAt[k]]
          if type(g) == "table" then g = g[GridKey.cellIndex(k)] end
          if g then S.ground[k] = g end
        end
      end
    end
  end

  local votes, best, bestN = {}, nil, 0
  for k, s in pairs(shapeAt) do
    Budget.tick()
    if s and s.flat and s.class == "ground" then
      local t = tileAt[k]
      votes[t] = (votes[t] or 0) + 1
      if votes[t] > bestN then best, bestN = t, votes[t] end
    end
  end
  for k, g in pairs(S.ground) do
    Budget.tick()
    if g == false then S.ground[k] = best end
  end

  TileShape.roomPanels(S, map)
  S.objectQuads = Structures.mergeUnitQuads(S.objectQuads,
    tileset.imageWidth or 128, tileset.imageHeight or 48, tw * 8, th * 8)

  S.progress = nil
  cache[map.id] = S
  return S
end

local MERGE_INSET = 0.45

function Structures.mergeUnitQuads(list, atlasW, atlasH, bw, bh)
  local aoRise = Buildings.AO_RISE
  local out, groups, order = {}, {}, {}
  local floor, min, max = math.floor, math.min, math.max
  for qi, q in ipairs(list) do
    if qi % 512 == 0 then Budget.check() end
    local plain = q.u and not q.uv and not q.group and not q.localQ
                  and type(q.shade) == "number"
    local axis
    if plain then
      local c1, c2, c3, c4 = q[1], q[2], q[3], q[4]
      local lo, hi = {}, {}
      for d = 1, 3 do
        lo[d] = min(c1[d], c2[d], c3[d], c4[d])
        hi[d] = max(c1[d], c2[d], c3[d], c4[d])
      end
      local flat = 0
      for d = 1, 3 do
        if hi[d] == lo[d] then flat = flat + 1 axis = d
        elseif hi[d] - lo[d] ~= 1 then flat = 9 end
      end
      if flat == 1 then
        local pa = axis == 2 and 1 or (axis == 1 and 3 or 1)
        local pb = axis == 2 and 3 or 2
        local sig = {}
        for i = 1, 4 do
          local c = q[i]
          sig[#sig + 1] = (c[pa] - lo[pa]) * 2 + (c[pb] - lo[pb])
        end
        local inBody = hi[1] > 0 and lo[1] < bw and hi[3] > 0 and lo[3] < bh
        local key = axis .. "|" .. lo[axis] .. "|" .. table.concat(sig) .. "|"
                    .. q.shade .. "|" .. tostring(q.facade) .. "|" .. tostring(q.own)
                    .. "|" .. tostring(inBody)
        local g = groups[key]
        if not g then
          g = { axis = axis, pa = pa, pb = pb, plane = lo[axis], sig = sig,
                proto = q, cells = {}, list = {} }
          groups[key] = g
          order[#order + 1] = g
        end
        local a, b = lo[pa], lo[pb]
        local row = g.cells[b]
        if not row then row = {} g.cells[b] = row end
        if row[a] then
          out[#out + 1] = q
        else
          row[a] = { tu = floor(q.u * atlasW), tv = floor(q.v * atlasH), q = q }
          g.list[#g.list + 1] = { a, b }
        end
      else
        out[#out + 1] = q
      end
    else
      out[#out + 1] = q
    end
  end
  for _, g in ipairs(order) do
    Budget.tick()
    local cells = g.cells
    table.sort(g.list, function(p1, p2)
      if p1[2] ~= p2[2] then return p1[2] < p2[2] end
      return p1[1] < p2[1]
    end)
    local vertical = g.axis ~= 2
    for si, start in ipairs(g.list) do
      if si % 512 == 0 then Budget.check() end
      local a0, b0 = start[1], start[2]
      local first = cells[b0][a0]
      if not first.used then
        local row = cells[b0]
        local len, du = 1, nil
        while true do
          local nx = row[a0 + len]
          if not nx or nx.used or nx.tv ~= first.tv then break end
          local step = nx.tu - row[a0 + len - 1].tu
          if du == nil then
            if step < -1 or step > 1 then break end
            du = step
          elseif step ~= du then break end
          len = len + 1
        end
        du = du or 0
        local hgt, dv = 1, nil
        while true do
          local nb = b0 + hgt
          if vertical and b0 < aoRise and nb + 1 > aoRise then break end
          local nrow = cells[nb]
          if not nrow then break end
          local head = nrow[a0]
          if not head or head.used then break end
          local step = head.tv - cells[nb - 1][a0].tv
          if dv == nil then
            if step < -1 or step > 1 then break end
          elseif step ~= dv then break end
          local ok = true
          for k = 0, len - 1 do
            local c = nrow[a0 + k]
            if not c or c.used or c.tv ~= head.tv or c.tu ~= first.tu + du * k then
              ok = false
              break
            end
          end
          if not ok then break end
          dv = step
          hgt = hgt + 1
        end
        dv = dv or 0
        for bb = b0, b0 + hgt - 1 do
          local r = cells[bb]
          for k = 0, len - 1 do r[a0 + k].used = true end
        end
        if len == 1 and hgt == 1 then
          out[#out + 1] = first.q
        else
          local last = cells[b0 + hgt - 1][a0 + len - 1]
          local uA = (first.tu + 0.5 - MERGE_INSET * du) / atlasW
          local uB = (last.tu + 0.5 + MERGE_INSET * du) / atlasW
          local vA = (first.tv + 0.5 - MERGE_INSET * dv) / atlasH
          local vB = (last.tv + 0.5 + MERGE_INSET * dv) / atlasH
          local proto = first.q
          local m = { shade = proto.shade, facade = proto.facade, own = proto.own,
                      uv = {} }
          for i = 1, 4 do
            local code = g.sig[i]
            local fb = code % 2
            local fa = (code - fb) / 2
            local c = {}
            c[g.axis] = g.plane
            c[g.pa] = a0 + fa * len
            c[g.pb] = b0 + fb * hgt
            m[i] = c
            m.uv[i] = { fa == 0 and uA or uB, fb == 0 and vA or vB }
          end
          out[#out + 1] = m
        end
      end
    end
  end
  return out
end


local stampTier, stampSpread = "full", 1

local ROUND_SHADE = { front = 1.0, back = 0.68, side = 0.78,
                      top = 1.0, bottom = 0.55 }

local PLANTER_SPRAY = { rows = 24, depth = 5 }

function Structures.canMesh(texel, atlasW, atlasH, height, well)
  local quads = {}
  local function ring(r, y)
    local t = r * 0.4
    return { { -t, y, r }, { t, y, r }, { r, y, t }, { r, y, -t },
             { t, y, -r }, { -t, y, -r }, { -r, y, -t }, { -r, y, t } }
  end
  local function band(lower, upper, px, py, shade)
    local u, v = texel(px, py)
    for i = 1, 8 do
      local j = i % 8 + 1
      quads[#quads + 1] = {
        lower[i], lower[j], upper[j], upper[i],
        u = (u + 0.5) / atlasW, v = (v + 0.5) / atlasH,
        shade = shade * (i == 1 and 1 or i == 5 and 0.68 or 0.83),
      }
    end
  end
  local foot, shell = ring(4, 0), ring(5, height - 2)
  local lip, inside, bottom = ring(5, height), ring(4, height), ring(4, height - well)
  band(foot, shell, 4, 9, 1)
  band(shell, lip, 7, 1, 1)
  band(lip, inside, 4, 9, 1)
  band(inside, bottom, 7, 3, 0.65)
  band(bottom, ring(0, height - well), 7, 3, 0.5)
  return quads
end

local function roundTemplate(S, map, data, cx, cy, groundTiles, N, capRows,
                             NYin, spray, baseRows, bodyRows, wellRows,
                             taperVox)
  local NX = N or 16
  local NY = NYin or NX
  local N2 = NX / 2
  local perRow = map.tileset.tilesPerRow or 16
  local atlasW = map.tileset.imageWidth or 128
  local atlasH = map.tileset.imageHeight or 48

  local function tileOf(px, py)
    return S.tileAt[GridKey.of(cx * 2 + math.floor(px / 8),
                          cy * 2 + math.floor(py / 8))]
  end
  local function texel(px, py)
    local tile = tileOf(px, py)
    return (tile % perRow) * 8 + px % 8,
           math.floor(tile / perRow) * 8 + py % 8
  end

  local cls = {}
  for py = 0, NY - 1 do
    for px = 0, NX - 1 do
      Budget.tick()
      local ax, ay = texel(px, py)
      local r, g, b, a = data:getPixel(ax, ay)
      cls[py * NX + px] = a == 0 and "off"
                          or Structures.shadeClass(math.min(r, g, b))
    end
  end

  local function floodOutside(passable, y0, y1)
    local out, stack = {}, {}
    local function seed(i)
      if not out[i] and passable[cls[i]] then
        out[i] = true
        stack[#stack + 1] = i
      end
    end
    for px = 0, NX - 1 do
      seed(y0 * NX + px); seed(y1 * NX + px)
    end
    for py = y0, y1 do
      seed(py * NX); seed(py * NX + NX - 1)
    end
    while #stack > 0 do
      local i = table.remove(stack)
      local px, py = i % NX, math.floor(i / NX)
      if px > 0 then seed(i - 1) end
      if px < NX - 1 then seed(i + 1) end
      if py > y0 then seed(i - NX) end
      if py < y1 then seed(i + NX) end
    end
    return out
  end

  local oneBand = spray and spray.one_band
  if oneBand then spray = nil end
  local mask = {}
  local bandCount = oneBand and 1 or (NY / NX)
  local bandH = NY / bandCount
  for band = 0, bandCount - 1 do
    Budget.tick()
    local y0, y1 = band * bandH, band * bandH + bandH - 1
    local out = floodOutside({ off = true, dark = true,
                               light = true, white = true }, y0, y1)
    local enclosed = 0
    local area = (y1 - y0 + 1) * NX
    for i = y0 * NX, (y1 + 1) * NX - 1 do
      if not out[i] then
        mask[i] = true
        if cls[i] ~= "black" then enclosed = enclosed + 1 end
      end
    end
    if enclosed < area / 8 then
      out = floodOutside({ off = true, light = true, white = true }, y0, y1)
      for i = y0 * NX, (y1 + 1) * NX - 1 do
        mask[i] = (not out[i] and cls[i] ~= "off") or nil
      end
    end
  end
  local any = nil
  for i = 0, NX * NY - 1 do any = any or mask[i] end
  if not any then return {} end

  local function scoreGround(baseArt)
    local bg = nil
    if groundTiles and #groundTiles > 0 then
      local bestScore = nil
      for _, t in ipairs(groundTiles) do
        Budget.tick()
        local ox = (t % perRow) * 8
        local oy = math.floor(t / perRow) * 8
        local score, n = 0, 0
        for py = 0, NY - 1 do
          for px = 0, NX - 1 do
            local i = py * NX + px
            local c = cls[i]
            if not mask[i] and not (baseArt and baseArt[i])
               and (c == "light" or c == "white") then
              local ax, ay = texel(px, py)
              local r1, g1, b1 = data:getPixel(ax, ay)
              local r2, g2, b2 = data:getPixel(ox + px % 8, oy + py % 8)
              local dr, dg, db = r1 - r2, g1 - g2, b1 - b2
              score = score + dr * dr + dg * dg + db * db
              n = n + 1
            end
          end
        end
        if n > 0 then
          score = score / n
          if not bestScore or score < bestScore then bestScore, bg = score, t end
        end
      end
    end
    return bg
  end

  if bodyRows and wellRows then
    return Structures.canMesh(texel, atlasW, atlasH, bodyRows, wellRows), scoreGround()
  end

  if Structures.HULL_BILLBOARDS then
    local quads = {}
    local zF = N2
    local tier = stampTier
    local cross = Structures.BILLBOARD_CROSS and tier ~= "stack"
    local C, SN = 0.7071067811865476, 0.7071067811865476
    local rows, widest = {}, 0
    for iy = 0, NY - 1 do
      local segs = {}
      local lo, hi = nil, nil
      for ix = 0, NX - 1 do
        if mask[iy * NX + ix] then
          lo = lo or ix
          hi = ix
        end
      end
      if lo then
        if hi - lo + 1 > widest then widest = hi - lo + 1 end
        local ix = lo
        while ix <= hi do
          if mask[iy * NX + ix] then
            local ix2 = ix
            while ix2 + 1 <= hi and mask[iy * NX + ix2 + 1]
                  and math.floor((ix2 + 1) / 8) == math.floor(ix / 8) do
              ix2 = ix2 + 1
            end
            segs[#segs + 1] = { ix, ix2 }
            ix = ix2 + 1
          else
            ix = ix + 1
          end
        end
      end
      rows[iy] = segs
      rows[iy].lo, rows[iy].hi = lo, hi
    end
    local function same(r1, r2)
      if #r1 ~= #r2 then return false end
      for i = 1, #r1 do
        if r1[i][1] ~= r2[i][1] or r1[i][2] ~= r2[i][2] then return false end
      end
      return true
    end
    local iy = 0
    while iy < NY do
      local segs = rows[iy]
      local last = iy
      if tier ~= "full" and #segs > 0 then
        while last + 1 < NY and math.floor((last + 1) / 8) == math.floor(iy / 8)
              and same(rows[last + 1], segs) do
          last = last + 1
        end
      end
      local f = 1
      if stampSpread ~= 1 and segs.lo and (segs.hi - segs.lo + 1) * 5 >= widest * 3 then
        f = stampSpread
      end
      for _, seg in ipairs(segs) do
        local ix, ix2 = seg[1], seg[2]
        local yB, yT = NY - 1 - last, NY - iy
        local _, ay0 = texel(segs.lo, iy)
        local _, ay1 = texel(segs.lo, last)
        local v0, v1 = (ay0 + 0.05) / atlasH, (ay1 + 0.95) / atlasH
        local x0, x1 = (ix - N2) * f, (ix2 - N2 + 1) * f
        local ax0 = texel(ix, iy)
        local ax1 = texel(ix2, iy)
        local u0, u1 = (ax0 + 0.05) / atlasW, (ax1 + 0.95) / atlasW
        quads[#quads + 1] = {
          { x0, yB, zF }, { x1, yB, zF }, { x1, yT, zF }, { x0, yT, zF },
          uv = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } },
          shade = ROUND_SHADE.front,
        }
        if cross then
          quads[#quads + 1] = {
            { x0 * C, yB, zF + x0 * SN }, { x1 * C, yB, zF + x1 * SN },
            { x1 * C, yT, zF + x1 * SN }, { x0 * C, yT, zF + x0 * SN },
            uv = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } },
            shade = 0.95,
          }
          quads[#quads + 1] = {
            { x0 * C, yB, zF - x0 * SN }, { x1 * C, yB, zF - x1 * SN },
            { x1 * C, yT, zF - x1 * SN }, { x0 * C, yT, zF - x0 * SN },
            uv = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } },
            shade = ROUND_SHADE.side,
          }
        end
      end
      iy = last + 1
    end
    if #quads == 0 then return {} end
    return quads, scoreGround()
  end

  local capY0, capY1 = nil, nil
  if capRows and capRows > 0 then
    local top = nil
    for iy = 0, NY - 1 do
      for ix = 0, NX - 1 do
        if mask[iy * NX + ix] then top = iy break end
      end
      if top then break end
    end
    if top then
      capY0 = top
      capY1 = math.min(top + capRows - 1, NY - 2)
      for iy = capY0, capY1 do
        for ix = 0, NX - 1 do mask[iy * NX + ix] = nil end
      end
      any = nil
      for i = 0, NX * NY - 1 do any = any or mask[i] end
      if not any then return {} end
    end
  end

  local baseArt = nil
  if baseRows and baseRows > 0 then
    local bot = nil
    for iy = NY - 1, 0, -1 do
      for ix = 0, NX - 1 do
        if mask[iy * NX + ix] then bot = iy break end
      end
      if bot then break end
    end
    if bot then
      baseArt = {}
      for iy = math.max(bot - baseRows + 1, (capY1 or -1) + 2), bot do
        for ix = 0, NX - 1 do
          local i = iy * NX + ix
          if mask[i] then baseArt[i] = true end
          mask[i] = nil
        end
      end
      any = nil
      for i = 0, NX * NY - 1 do any = any or mask[i] end
      if not any then return {} end
    end
  end

  local artRow = {}
  if bodyRows and bodyRows > 0 then
    local body = {}
    for iy = 0, NY - 1 do
      for ix = 0, NX - 1 do
        if mask[iy * NX + ix] then body[#body + 1] = iy break end
      end
    end
    local nb = #body
    if nb > 0 then
      local top = body[1]
      for iy = top - 1, math.max(NY - bodyRows, 0), -1 do
        local from = body[nb]
        artRow[iy] = from
        for ix = 0, NX - 1 do
          mask[iy * NX + ix] = mask[from * NX + ix]
        end
      end
    end
  end

  local bg = scoreGround(baseArt)

  local z0, z1, z2, z3, src, srcX = {}, {}, {}, {}, {}, {}
  local loRow, hiRow = {}, {}
  local yBot = nil
  for iy = 0, NY - 1 do
    local lo, hi = nil, nil
    for ix = 0, NX - 1 do
      if mask[iy * NX + ix] then
        lo = lo or ix
        hi = ix
      end
    end
    if lo then
      loRow[iy], hiRow[iy] = lo, hi
      yBot = iy
      local c = (lo + hi + 1) / 2
      local hw = (hi - lo + 1) / 2
      for ix = lo, hi do
        local i = iy * NX + ix
        if mask[i] then
          local dx = ix + 0.5 - c
          local n = 1
          if hw * hw > dx * dx then
            n = math.max(1, math.floor(2 * math.sqrt(hw * hw - dx * dx)
                                       + 0.5))
          end
          if spray and iy < spray.rows then n = math.min(n, spray.depth) end
          z0[i] = math.floor(N2 - n / 2 + 0.5)
          z1[i] = z0[i] + n
          src[i] = artRow[iy] or iy
        end
      end
    end
  end

  if spray then
    for iy = 1, math.min(spray.rows, NY) - 1 do
      if loRow[iy] then
        for ix = loRow[iy], hiRow[iy] do
          local i = iy * NX + ix
          if not z0[i] then
            local covered = false
            for iy2 = 0, iy - 1 do
              if mask[iy2 * NX + ix] then covered = true break end
            end
            if covered then
              z0[i], z1[i], src[i] = N2, N2 + 1, iy
            end
          end
        end
      end
    end
  end

  for iy = yBot + 1, NY - 1 do
    loRow[iy], hiRow[iy] = loRow[yBot], hiRow[yBot]
    for ix = loRow[yBot], hiRow[yBot] do
      local b = yBot * NX + ix
      if z0[b] then
        local i = iy * NX + ix
        z0[i], z1[i] = z0[b], z1[b]
        src[i] = (baseArt and baseArt[i]) and iy or yBot
      end
    end
  end

  local stepped = {}
  if taperVox and taperVox > 0 then
    local yTopRow = nil
    for iy = 0, NY - 1 do
      if loRow[iy] then yTopRow = iy break end
    end
    local span = NY - 1 - (yTopRow or 0)
    if yTopRow and span > 0 then
      for iy = yTopRow, NY - 1 do
        local inset = math.floor(taperVox / 2 * (iy - yTopRow) / span + 0.5)
        if inset > 0 and loRow[iy] then
          local lo = loRow[iy] + inset
          local hi = hiRow[iy] - inset
          if hi - lo < 1 then
            lo = math.floor((loRow[iy] + hiRow[iy]) / 2)
            hi = lo + 1
          end
          for ix = loRow[iy], hiRow[iy] do
            if ix < lo or ix > hi then
              local i = iy * NX + ix
              z0[i], z1[i], z2[i], z3[i] = nil, nil, nil, nil
            end
          end
          for ix = lo, hi do
            srcX[iy * NX + ix] = loRow[iy]
              + math.floor((ix - lo) * (hiRow[iy] - loRow[iy])
                           / (hi - lo) + 0.5)
          end
          loRow[iy], hiRow[iy] = lo, hi
          stepped[iy] = true
          local c = (lo + hi + 1) / 2
          local hw = (hi - lo + 1) / 2
          for ix = lo, hi do
            local i = iy * NX + ix
            if z0[i] then
              local dx = ix + 0.5 - c
              local n = 1
              if hw * hw > dx * dx then
                n = math.max(1, math.floor(2 * math.sqrt(hw * hw - dx * dx)
                                           + 0.5))
              end
              z0[i] = math.floor(N2 - n / 2 + 0.5)
              z1[i] = z0[i] + n
            end
          end
        end
      end
    end
  end

  local wellTop = nil
  if wellRows and wellRows > 0 then
    for iy = 0, NY - 1 do
      if loRow[iy] then wellTop = iy break end
    end
    local wall = 2
    for iy = wellTop or 0, math.min((wellTop or 0) + wellRows - 1, NY - 1) do
      if loRow[iy] then
        for ix = loRow[iy], hiRow[iy] do
          local i = iy * NX + ix
          if z0[i] and z1[i] - z0[i] > wall * 2 then
            z2[i], z3[i] = z1[i] - wall, z1[i]
            z1[i] = z0[i] + wall
          end
        end
      end
    end
  end

  local capTopRow, capZ0, capZ1 = nil, nil, nil
  if capY0 then
    for iy = 0, NY - 1 do
      if loRow[iy] then capTopRow = iy break end
    end
    if capTopRow then
      for ix = loRow[capTopRow], hiRow[capTopRow] do
        local i = capTopRow * NX + ix
        if z0[i] then
          local back = z3[i] or z1[i]
          capZ0 = math.min(capZ0 or z0[i], z0[i])
          capZ1 = math.max(capZ1 or back, back)
        end
      end
    end
  end

  local function mouthRow(iz)
    if not (capY0 and capZ0 and capZ1) then return 0 end
    local t = capZ1 - 1 > capZ0 and (iz - capZ0) / (capZ1 - 1 - capZ0) or 0
    t = math.max(0, math.min(1, t))
    return capY0 + math.floor(t * (capY1 - capY0) + 0.5)
  end

  local function solidAt(ix, iy, iz)
    if ix < 0 or ix > NX - 1 or iy < 0 or iy > NY - 1 then return false end
    local i = iy * NX + ix
    if z0[i] == nil then return false end
    if iz >= z0[i] and iz < z1[i] then return true end
    return z2[i] ~= nil and iz >= z2[i] and iz < z3[i]
  end

  local function deepTexel(ix, iy)
    for iy2 = iy + 2, math.min(NY - 1, iy + 4) do
      local i = iy2 * NX + ix
      if mask[i] and cls[i] ~= "black" then return texel(ix, iy2) end
    end
    return texel(ix, iy)
  end

  local function sideTexel(ix, iy)
    local r = (yBot and iy > yBot) and yBot or src[iy * NX + ix]
    local a = srcX[iy * NX + ix] or ix
    local dir = ix + ix < loRow[iy] + hiRow[iy] and 1 or -1
    for step = 0, 3 do
      local x2 = a + dir * step
      local i2 = r * NX + x2
      if x2 < 0 or x2 > NX - 1 or not mask[i2] then break end
      if cls[i2] ~= "black" then return texel(x2, r) end
    end
    return texel(a, r)
  end

  local quads = {}

  for iy = 0, NY - 1 do
    if loRow[iy] then
      local yB, yT = NY - 1 - iy, NY - iy

      local ix = loRow[iy]
      while ix <= hiRow[iy] do
        local i = iy * NX + ix
        if z0[i] then
          local ix2 = ix
          while ix2 + 1 <= hiRow[iy] do
            local j = iy * NX + ix2 + 1
            if z0[j] == z0[i] and z1[j] == z1[i] and src[j] == src[i]
               and z2[j] == z2[i] and z3[j] == z3[i]
               and math.floor((ix2 + 1) / 8) == math.floor(ix / 8) then
              ix2 = ix2 + 1
            else
              break
            end
          end
          local x0, x1 = ix - N2, ix2 - N2 + 1
          local function facing(za, zb, rowF, rowB)
            local zF, zB = zb - N2, za - N2
            local function pair(z, row, shade, back)
              local ax0, ay = texel(srcX[i] or ix, row)
              local ax1 = (texel(srcX[iy * NX + ix2] or ix2, row))
              local u0, u1 = (ax0 + 0.05) / atlasW, (ax1 + 0.95) / atlasW
              local v0, v1 = (ay + 0.05) / atlasH, (ay + 0.95) / atlasH
              if back then
                quads[#quads + 1] = {
                  { x1, yB, z }, { x0, yB, z }, { x0, yT, z }, { x1, yT, z },
                  uv = { { u1, v1 }, { u0, v1 }, { u0, v0 }, { u1, v0 } },
                  shade = shade,
                }
              else
                quads[#quads + 1] = {
                  { x0, yB, z }, { x1, yB, z }, { x1, yT, z }, { x0, yT, z },
                  uv = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } },
                  shade = shade,
                }
              end
            end
            pair(zF, rowF, ROUND_SHADE.front, false)
            pair(zB, rowB, ROUND_SHADE.back, true)
          end
          local body = src[i]
          if z2[i] then
            facing(z0[i], z1[i], mouthRow(z1[i]), body)
            facing(z2[i], z3[i], body, mouthRow(z2[i] - 1))
          else
            facing(z0[i], z1[i], body, body)
          end
          ix = ix2 + 1
        else
          ix = ix + 1
        end
      end

      for ix = loRow[iy], hiRow[iy] do
        local i = iy * NX + ix
        if z0[i] then
          local ax, ay = texel(srcX[i] or ix, src[i])
          local u, v = (ax + 0.5) / atlasW, (ay + 0.5) / atlasH
          local x0, x1 = ix - N2, ix - N2 + 1

          local function chordPieces(nx, ny, emit, zLo, zHi)
            local iz = zLo
            while iz < zHi do
              if not solidAt(nx, ny, iz) then
                local iz2 = iz
                while iz2 + 1 < zHi and not solidAt(nx, ny, iz2 + 1) do
                  iz2 = iz2 + 1
                end
                emit(iz - N2, iz2 - N2 + 1, iz, iz2)
                iz = iz2 + 1
              else
                iz = iz + 1
              end
            end
          end
          local function pieces(nx, ny, emit)
            chordPieces(nx, ny, emit, z0[i], z1[i])
            if z2[i] then chordPieces(nx, ny, emit, z2[i], z3[i]) end
          end

          local sax, say = sideTexel(ix, iy)
          local su, sv = (sax + 0.5) / atlasW, (say + 0.5) / atlasH
          pieces(ix - 1, iy, function(zA, zB)
            quads[#quads + 1] = {
              { x0, yB, zA }, { x0, yB, zB }, { x0, yT, zB }, { x0, yT, zA },
              u = su, v = sv, shade = ROUND_SHADE.side,
            }
          end)
          pieces(ix + 1, iy, function(zA, zB)
            quads[#quads + 1] = {
              { x1, yB, zB }, { x1, yB, zA }, { x1, yT, zA }, { x1, yT, zB },
              u = su, v = sv, shade = ROUND_SHADE.side,
            }
          end)
          pieces(ix, iy - 1, function(zA, zB, izA, izB)
            local function top(za, zb, tu, tv)
              quads[#quads + 1] = {
                { x0, yT, za }, { x1, yT, za }, { x1, yT, zb }, { x0, yT, zb },
                u = tu, v = tv, shade = ROUND_SHADE.top,
              }
            end
            if capTopRow and capZ1
               and iy >= capTopRow and iy <= capTopRow + (wellRows or 0) then
              for iz = izA, izB do
                local t = capZ1 - 1 > capZ0
                          and (iz - capZ0) / (capZ1 - 1 - capZ0) or 0
                local ry = capY0 + math.floor(t * (capY1 - capY0) + 0.5)
                local cax, cay = texel(srcX[i] or ix, ry)
                top(iz - N2, iz - N2 + 1,
                    (cax + 0.5) / atlasW, (cay + 0.5) / atlasH)
              end
            elseif izA == z0[i] and izB == z1[i] - 1 and izB - izA >= 2 then
              local du, dv = deepTexel(ix, iy)
              top(zA, zA + 1, u, v)
              top(zA + 1, zB - 1, (du + 0.5) / atlasW, (dv + 0.5) / atlasH)
              top(zB - 1, zB, u, v)
            elseif stepped[iy] then
              local rx = srcX[iy * NX + loRow[iy]] or loRow[iy]
              local rax, ray = texel(rx, src[i])
              top(zA, zB, (rax + 0.5) / atlasW, (ray + 0.5) / atlasH)
            else
              top(zA, zB, u, v)
            end
          end)
          if iy < NY - 1 then
            pieces(ix, iy + 1, function(zA, zB)
              quads[#quads + 1] = {
                { x0, yB, zB }, { x1, yB, zB }, { x1, yB, zA }, { x0, yB, zA },
                u = u, v = v, shade = ROUND_SHADE.bottom,
              }
            end)
          end
        end
      end
    end
  end
  return quads, bg
end

local roundCache = {}

function Structures.buildCylinders(S, map, x0, x1, y0, y1, groundTiles)
  local data = pixels(map.tileset, map)
  local tw, th = map.def.width * 4, map.def.height * 4

  local gsig
  do
    local g = {}
    for i, t in ipairs(groundTiles or {}) do g[i] = t end
    table.sort(g)
    gsig = table.concat(g, ",")
  end
  local tsid = tostring(map.tileset.id or map.tileset.image or "?")
  local canopyVoxRotation = TileShape.canopyVoxRotation(map.tileset)
  local canopyVoxPitch = TileShape.canopyVoxPitch(map.tileset)
  local cylinderVoxCache = {}
  local function cylinderVoxQuads(tile, tier)
    local name = TileShape.cylinderVox(map.tileset, tile)
    if not name then return nil end
    local ck = name .. "|" .. tier
    if cylinderVoxCache[ck] == nil then
      cylinderVoxCache[ck] = VoxAssets.quads(name, tier) or false
    end
    return cylinderVoxCache[ck] or nil
  end
  local canopyVoxCache = {}
  local function canopyVoxQuads(tier)
    local period = map.voxelPeriod or DayNight.voxelPeriod()
    local name = TileShape.canopyVox(map.tileset, period)
    if not name then return nil end
    local ck = name .. "|" .. tier
    if canopyVoxCache[ck] == nil then
      local quads, model = VoxAssets.quads(name, tier)
      canopyVoxCache[ck] = (quads and model and #quads > 0) and {
        quads = quads,
        width = model.sx,
        depth = model.sy,
        height = model.sz,
      } or false
    end
    return canopyVoxCache[ck] or nil
  end

  local stumpCap, canCap, canBase, canHeight, canWell, canTaper, canGround
    = 6, 9, 4, 9, 5, 4
  local stampTree
  local planterSpray = PLANTER_SPRAY
  do
    local okP, prof = pcall(V.data, "voxel_heights")
    local entry = okP and type(prof) == "table" and TileShape.entry(map.tileset)
    if entry and entry.trees and data then
      stampTree = V.require("Gen12Trees").bind(S, map, data, entry.trees)
    end
    if entry and type(entry.stump_cap) == "number" then
      stumpCap = entry.stump_cap
    end
    canGround = entry and entry.can_ground
    if entry and type(entry.can_cap) == "number" then
      canCap = entry.can_cap
    end
    if entry and type(entry.can_base) == "number" then
      canBase = entry.can_base
    end
    if entry and type(entry.can_height) == "number" then
      canHeight = entry.can_height
    end
    if entry and type(entry.can_well) == "number" then
      canWell = entry.can_well
    end
    if entry and type(entry.can_taper) == "number" then
      canTaper = entry.can_taper
    end
    if entry and entry.planter_spray == false then
      planterSpray = entry.planter_one_band and { one_band = true } or nil
    end
  end
  local bwPx, bhPx = tw * 8, th * 8
  local function stampMode(mx, mz, spreads)
    local inside = mx >= 0 and mx <= bwPx and mz >= 0 and mz <= bhPx
    stampTier = inside and Structures.TREE_TIER or "stack"
    stampSpread = spreads and Structures.CANOPY_SPREAD or 1
    return "|" .. stampTier .. "|" .. stampSpread
  end
  local grouped = {}
  for cy = math.floor(y0 / 2), math.floor(y1 / 2) do
    for cx = math.floor(x0 / 2), math.floor(x1 / 2) do
      Budget.tick()
      local ckey = cy * 8192 + cx
      local k = GridKey.of(cx * 2, cy * 2)
      local s = (not grouped[ckey]) and S.shapeAt[k] or nil
      local near = cx * 2 >= -Structures.ROUND_RING and cx * 2 < tw + Structures.ROUND_RING
               and cy * 2 >= -Structures.ROUND_RING and cy * 2 < th + Structures.ROUND_RING
      if near and stampTree and stampTree(cx * 2, cy * 2) then s = nil end
      if s and s.art == "canopy" and near then
        local whole = true
        for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
          local ps = S.shapeAt[GridKey.of((cx + d[1]) * 2, (cy + d[2]) * 2)]
          if not (ps and (ps.art == "cylinder" or ps.art == "canopy")) then
            whole = false
          end
        end
        if whole then
          local onBody = cx * 2 >= 0 and cy * 2 >= 0
                         and cx * 2 + 3 < tw and cy * 2 + 3 < th
          local offBody = cx * 2 + 3 < 0 or cy * 2 + 3 < 0
                          or cx * 2 >= tw or cy * 2 >= th
          local authored = (onBody and canopyVoxQuads(Structures.TREE_TIER))
                           or (offBody and canopyVoxQuads("card")) or nil
          if authored then
            stampVoxCell(S, authored.quads, cx * 2, cy * 2, {
              { cx * 2, cy * 2 },
              { cx * 2 + 1, cy * 2 },
              { cx * 2, cy * 2 + 1 },
              { cx * 2 + 1, cy * 2 + 1 },
            }, canopyVoxRotation, authored.width, authored.depth,
               canopyVoxPitch, authored.height, offBody)
          end
          local ground = false
          if not authored and data then
            local ids = {}
            for dy = 0, 3 do
              for dx = 0, 3 do
                ids[#ids + 1] = S.tileAt[GridKey.of(cx * 2 + dx, cy * 2 + dy)]
              end
            end
            local sig = tsid .. "|g32|" .. stampMode(cx * 16 + 16, cy * 16 + 16, true)
                        .. (Structures.HULL_BILLBOARDS and "|bb|" or "")
                        .. gsig .. "|" .. table.concat(ids, ":")
            local tpl = roundCache[sig]
            if not tpl then
              local tq, tbg = roundTemplate(S, map, data, cx, cy,
                                            groundTiles, 32)
              tpl = { quads = tq, bg = tbg }
              roundCache[sig] = tpl
            end
            ground = tpl.bg or false
            S.roundStamps[#S.roundStamps + 1] =
              { quads = tpl.quads, mx = cx * 16 + 16, mz = cy * 16 + 16,
                r = 16 }
          end
          for dy = 0, 3 do
            for dx = 0, 3 do
              local tk = GridKey.of(cx * 2 + dx, cy * 2 + dy)
              S.skip[tk] = true
              S.ground[tk] = ground
            end
          end
          grouped[ckey + 1] = true
          grouped[ckey + 8192] = true
          grouped[ckey + 8193] = true
        end
      elseif s and s.art == "planter" and near then
        local below = S.shapeAt[GridKey.of(cx * 2, (cy + 1) * 2)]
        if below and below.art == "planter" then
          local ground = false
          if data then
            local ids = {}
            for dy = 0, 3 do
              for dx = 0, 1 do
                ids[#ids + 1] = S.tileAt[GridKey.of(cx * 2 + dx, cy * 2 + dy)]
              end
            end
            local sig = tsid .. "|p32|" .. stampMode(cx * 16 + 8, (cy + 1) * 16 + 8, false)
                        .. (planterSpray and (planterSpray.one_band and "|ob|" or "|sp|")
                            or "|nsp|")
                        .. (Structures.HULL_BILLBOARDS and "|bb|" or "")
                        .. gsig .. "|" .. table.concat(ids, ":")
            local tpl = roundCache[sig]
            if not tpl then
              local tq, tbg = roundTemplate(S, map, data, cx, cy,
                                            groundTiles, 16, nil, 32,
                                            planterSpray)
              tpl = { quads = tq, bg = tbg }
              roundCache[sig] = tpl
            end
            ground = tpl.bg or false
            S.roundStamps[#S.roundStamps + 1] =
              { quads = tpl.quads, mx = cx * 16 + 8,
                mz = (cy + 1) * 16 + 8 }
          end
          for dy = 0, 3 do
            for dx = 0, 1 do
              local tk = GridKey.of(cx * 2 + dx, cy * 2 + dy)
              S.skip[tk] = true
              S.ground[tk] = ground
            end
          end
          grouped[ckey + 8192] = true
        end
      elseif s and s.art == "cylinder" and near then
        local belowK = GridKey.of(cx * 2, (cy + 1) * 2)
        local below = S.shapeAt[belowK]
        local midTop = S.tileAt[GridKey.of(cx * 2, cy * 2 + 1)]
        local midBot = S.tileAt[belowK]
        local stacked = below and below.art == "cylinder"
                        and midTop ~= nil and midTop == midBot
        if stacked then
          local ground = false
          if data then
            local ids = {}
            for dy = 0, 3 do
              for dx = 0, 1 do
                ids[#ids + 1] = S.tileAt[GridKey.of(cx * 2 + dx, cy * 2 + dy)]
              end
            end
            local sig = tsid .. "|t32|" .. stampMode(cx * 16 + 8, (cy + 1) * 16 + 8, true)
                        .. (Structures.HULL_BILLBOARDS and "|bb|" or "")
                        .. gsig .. "|" .. table.concat(ids, ":")
            local tpl = roundCache[sig]
            if not tpl then
              local tq, tbg = roundTemplate(S, map, data, cx, cy,
                                            groundTiles, 16, nil, 32,
                                            { one_band = true })
              tpl = { quads = tq, bg = tbg }
              roundCache[sig] = tpl
            end
            ground = tpl.bg or false
            S.roundStamps[#S.roundStamps + 1] =
              { quads = tpl.quads, mx = cx * 16 + 8,
                mz = (cy + 1) * 16 + 8 }
          end
          for dy = 0, 3 do
            for dx = 0, 1 do
              local tk = GridKey.of(cx * 2 + dx, cy * 2 + dy)
              S.skip[tk] = true
              S.ground[tk] = ground
            end
          end
          grouped[ckey + 8192] = true
        else
        local cap = (s.class == "stump" and stumpCap)
                    or (s.class == "can" and canCap) or nil
        local base = s.class == "can" and canBase or nil
        local tall = s.class == "can" and canHeight or nil
        local well = s.class == "can" and canWell or nil
        local taper = s.class == "can" and canTaper or nil
        local ground = false
        local voxPlaced = false
        local onBody = cx * 2 >= 0 and cy * 2 >= 0
                       and cx * 2 + 1 < tw and cy * 2 + 1 < th
        local offBody = cx * 2 + 1 < 0 or cy * 2 + 1 < 0
                        or cx * 2 >= tw or cy * 2 >= th
        local cellVoxQuads = (onBody or offBody) and s.class == "cylinder"
          and cylinderVoxQuads(S.tileAt[k], onBody and Structures.TREE_TIER or "card")
          or nil
        if cellVoxQuads then
          voxPlaced = stampVoxCell(S, cellVoxQuads, cx * 2, cy * 2, {
            { cx * 2, cy * 2 },
            { cx * 2 + 1, cy * 2 },
            { cx * 2, cy * 2 + 1 },
            { cx * 2 + 1, cy * 2 + 1 },
          }, nil, nil, nil, nil, nil, offBody)
        end
        if not voxPlaced and data then
          local sig = tsid .. stampMode(cx * 16 + 8, cy * 16 + 8, false)
            .. (cap and ("|c" .. cap) or "")
            .. (base and ("|b" .. base) or "")
            .. (tall and ("|h" .. tall) or "")
            .. (well and ("|w" .. well) or "")
            .. (taper and ("|t" .. taper) or "")
            .. (Structures.HULL_BILLBOARDS and "|bb|" or "") .. "|"
            .. gsig .. "|" .. table.concat({
            S.tileAt[k], S.tileAt[GridKey.of(cx * 2 + 1, cy * 2)],
            S.tileAt[GridKey.of(cx * 2, cy * 2 + 1)],
            S.tileAt[GridKey.of(cx * 2 + 1, cy * 2 + 1)] }, ":")
          local tpl = roundCache[sig]
          if not tpl then
            local tq, tbg = roundTemplate(S, map, data, cx, cy,
                                          groundTiles, 16, cap, nil, nil,
                                          base, tall, well, taper)
            tpl = { quads = tq, bg = tbg }
            roundCache[sig] = tpl
          end
          ground = tpl.bg or false
          S.roundStamps[#S.roundStamps + 1] =
            { quads = tpl.quads, mx = cx * 16 + 8, mz = cy * 16 + 8 }
        end
        for dy = 0, 1 do
          for dx = 0, 1 do
            local tk = GridKey.of(cx * 2 + dx, cy * 2 + dy)
            S.skip[tk] = true
            S.ground[tk] = tall and canGround and canGround[dy * 2 + dx + 1] or ground
          end
        end
        end
      end
    end
  end
end


local RELIEF_SHADE = { top = 1.0, south = 0.9, north = 0.62, side = 0.75 }

function Structures.buildRelief(S, map, region, data, perRow, h)
  local atlasW = map.tileset.imageWidth or 128
  local atlasH = map.tileset.imageHeight or 48
  local bw = (region.maxX - region.minX + 1) * 8
  local bh = (region.maxY - region.minY + 1) * 8
  local member = {}
  for _, c in ipairs(region.tiles) do member[GridKey.of(c[1], c[2])] = true end

  local cls, srcU, srcV = {}, {}, {}
  for py = 0, bh - 1 do
    for px = 0, bw - 1 do
      local i = py * bw + px
      local k = GridKey.of(region.minX + math.floor(px / 8),
                      region.minY + math.floor(py / 8))
      if member[k] then
        local tile = S.tileAt[k]
        local ax = (tile % perRow) * 8 + px % 8
        local ay = math.floor(tile / perRow) * 8 + py % 8
        srcU[i], srcV[i] = ax, ay
        local r, g, b, a = data:getPixel(ax, ay)
        cls[i] = a == 0 and "off" or Structures.shadeClass(math.min(r, g, b))
      end
    end
  end

  local bg = {}
  for py = 0, bh - 1 do
    for px = 0, bw - 1 do
      if px == 0 or px == bw - 1 or py == 0 or py == bh - 1 then
        local c = cls[py * bw + px]
        if c and c ~= "black" and c ~= "off" then bg[c] = true end
      end
    end
  end

  local flooded, queue = {}, {}
  local function seed(i)
    local c = cls[i]
    if c and c ~= "black" and (c == "off" or bg[c]) and not flooded[i] then
      flooded[i] = true
      queue[#queue + 1] = i
    end
  end
  for px = 0, bw - 1 do
    seed(px)
    seed((bh - 1) * bw + px)
  end
  for py = 0, bh - 1 do
    seed(py * bw)
    seed(py * bw + bw - 1)
  end
  while #queue > 0 do
    Budget.tick()
    local i = table.remove(queue)
    local px, py = i % bw, math.floor(i / bw)
    for _, d in ipairs(DIRS4) do
      local nx, ny = px + d[1], py + d[2]
      if nx >= 0 and nx < bw and ny >= 0 and ny < bh then
        seed(ny * bw + nx)
      end
    end
  end

  local function on(px, py)
    if px < 0 or px >= bw or py < 0 or py >= bh then return false end
    local i = py * bw + px
    return cls[i] ~= nil and cls[i] ~= "off" and not flooded[i]
  end

  local quads = S.objectQuads
  local wx0, wz0 = region.minX * 8, region.minY * 8
  for py = 0, bh - 1 do
    for px = 0, bw - 1 do
      if on(px, py) then
        local i = py * bw + px
        local u = (srcU[i] + 0.5) / atlasW
        local v = (srcV[i] + 0.5) / atlasH
        local x, z = wx0 + px, wz0 + py
        local function quad(c1, c2, c3, c4, shade)
          quads[#quads + 1] = { c1, c2, c3, c4, u = u, v = v, shade = shade }
        end
        quad({ x, h, z }, { x + 1, h, z }, { x + 1, h, z + 1 },
             { x, h, z + 1 }, RELIEF_SHADE.top)
        if not on(px, py + 1) then
          quad({ x, 0, z + 1 }, { x + 1, 0, z + 1 }, { x + 1, h, z + 1 },
               { x, h, z + 1 }, RELIEF_SHADE.south)
        end
        if not on(px, py - 1) then
          quad({ x + 1, 0, z }, { x, 0, z }, { x, h, z },
               { x + 1, h, z }, RELIEF_SHADE.north)
        end
        if not on(px - 1, py) then
          quad({ x, 0, z }, { x, 0, z + 1 }, { x, h, z + 1 },
               { x, h, z }, RELIEF_SHADE.side)
        end
        if not on(px + 1, py) then
          quad({ x + 1, 0, z + 1 }, { x + 1, 0, z }, { x + 1, h, z },
               { x + 1, h, z + 1 }, RELIEF_SHADE.side)
        end
      end
    end
  end
end


function Structures.buildBookcases(S, map, x0, x1, y0, y1, data, perRow)
  return BookcaseBuilder.build(S, map, x0, x1, y0, y1, data, perRow,
                               Structures.shadeClass)
end



function Structures.buildVolume(S, map, tiles)
  local cols = {}
  for _, c in ipairs(tiles) do
    cols[c[1]] = cols[c[1]] or {}
    cols[c[1]][c[2]] = true
  end

  local runs = {}
  local heightVotes = {}
  local repeatVotes = {}
  for tx, ys in pairs(cols) do
    Budget.tick()
    local sorted = {}
    for y in pairs(ys) do sorted[#sorted + 1] = y end
    table.sort(sorted)
    local i = 1
    while i <= #sorted do
      local north = sorted[i]
      local front = north
      while i + 1 <= #sorted and sorted[i + 1] == front + 1 do
        i = i + 1
        front = sorted[i]
      end
      i = i + 1
      local extent = front - north + 1

      local unit, repeatRead = math.min(extent, MAX_ROWS), false
      if extent > 1 then
        local t0 = map:tileAt(tx, front)
        for k = 1, extent - 1 do
          if map:tileAt(tx, front - k) == t0 then
            unit = math.min(math.max(k, 2), MAX_ROWS)
            repeatRead = true
            break
          end
        end
        if not repeatRead and extent > 2
           and map:tileAt(tx, front - 1) == map:tileAt(tx, front - 2) then
          unit = 2
          repeatRead = true
        end
      end

      local isDoor = false
      for ty = north, front do
        if S.doorFold[GridKey.of(tx, ty)] then
          isDoor = true
          break
        end
      end
      local run = { front = front, north = north, extent = extent,
                    unit = unit, fromRepeat = repeatRead, door = isDoor }
      runs[#runs + 1] = { tx = tx, run = run }
      local h = unit * 8
      heightVotes[h] = (heightVotes[h] or 0) + 1
      if repeatRead then repeatVotes[h] = (repeatVotes[h] or 0) + 1 end
    end
  end

  local modeH, modeN = 16, 0
  for h, n in pairs(heightVotes) do
    if n > modeN or (n == modeN and h > modeH) then modeH, modeN = h, n end
  end
  local modeRepeat = (repeatVotes[modeH] or 0) * 2 > modeN
  for _, r in ipairs(runs) do
    Budget.tick()
    local run = r.run
    local h = run.unit * 8
    local adopted = false
    local flatDoor = false
    if run.door then
      h = modeH
      adopted = not modeRepeat
      flatDoor = modeRepeat
    elseif run.fromRepeat and modeH > h then
      h = modeH
      adopted = true
    end
    local volumeHint
    if S.volumeHints then
      for ty = run.north, run.front do
        volumeHint = S.volumeHints[GridKey.of(r.tx, ty)]
        if volumeHint then break end
      end
    end
    local roofRows = 0
    if S.outdoor and (not run.fromRepeat or adopted) and h >= 16
       and not flatDoor then
      local hintedRoofRows = volumeHint and volumeHint.roofRows
      if hintedRoofRows then
        roofRows = math.min(math.max(0, hintedRoofRows),
                            math.floor(h / 8) - 1)
      else
        roofRows = math.min(2, math.floor(h / 8) - 1)
      end
      if roofRows > 0 and map:tileAt(r.tx, run.north)
                         == map:tileAt(r.tx, run.north + 1) then
        roofRows = 0
      end
    end
    run.roofRows = roofRows
    run.rise = roofRows * 8
    run.peak = h
    run.h = h - run.rise
    for ty = run.north, run.front do
      S.runs[GridKey.of(r.tx, ty)] = run
    end
  end
end


local OBJ_SHADE = { front = 1.0, back = 0.68, side = 0.78,
                    top = 1.0, bottom = 0.55 }

function Structures.shadeClass(v)
  if v <= 0.25 then return "black" end
  if v <= 0.55 then return "dark" end
  if v <= 0.85 then return "light" end
  return "white"
end

function Structures.extractObjects(S, map, region, data, perRow, force)
  local bw = (region.maxX - region.minX + 1) * 8
  local bh = (region.maxY - region.minY + 1) * 8

  local member = {}
  for _, c in ipairs(region.tiles) do member[GridKey.of(c[1], c[2])] = true end

  local W, H = bw + 2, bh + 2
  local state = {}
  local srcU, srcV = {}, {}
  for iy = 0, H - 1 do
    for ix = 0, W - 1 do
      Budget.tick()
      local i = iy * W + ix
      local px, py = ix - 1, iy - 1
      local tx = region.minX + math.floor(px / 8)
      local ty = region.minY + math.floor(py / 8)
      local k = GridKey.of(tx, ty)
      local inside = px >= 0 and px < bw and py >= 0 and py < bh
      local apron = iy == H - 1
        or ((force or not S.outdoor)
            and (iy == 0 or ix == 0 or ix == W - 1))
      if inside and member[k] then
        local tile = S.tileAt[k]
        local ax = (tile % perRow) * 8 + px % 8
        local ay = math.floor(tile / perRow) * 8 + py % 8
        srcU[i], srcV[i] = ax, ay
        local r, g, b, a = data:getPixel(ax, ay)
        if a == 0 then
          state[i] = "cand"
        elseif force and force ~= "opaque" then
          state[i] = Structures.shadeClass(math.min(r, g, b))
        else
          state[i] = math.min(r, g, b) > 0.83 and "cand" or "solid"
        end
      elseif inside or apron then
        if force then
          state[i] = inside and "iair" or "air"
        else
          local s = S.shapeAt[k]
          state[i] = (s and s.flat and s.class ~= "void") and "air"
                     or "barrier"
        end
      else
        state[i] = "barrier"
      end
    end
  end

  if force and force ~= "opaque" then
    local strict
    do
      local fs = S.shapeAt[GridKey.of(region.tiles[1][1], region.tiles[1][2])]
      strict = fs ~= nil and fs.class == "cutout"
    end
    local bg = {}
    do
      local named = TileShape.propBg(map.tileset)
      if named then
        for _, c in ipairs(region.tiles) do
          local rule = named[S.tileAt[GridKey.of(c[1], c[2])]]
          if rule then
            for shadeName in pairs(rule) do bg[shadeName] = true end
            break
          end
        end
      end
    end
    if not next(bg) then
      for iy = 0, H - 1 do
        for ix = 0, W - 1 do
          local px, py = ix - 1, iy - 1
          local edge = px == 0 or px == bw - 1 or py == 0 or py == bh - 1
          local st = state[iy * W + ix]
          if edge and (st == "dark" or st == "light" or st == "white") then
            bg[st] = true
          end
        end
      end
      if not (bg.dark or bg.light or bg.white) then bg.white = true end
    end
    for i, st in pairs(state) do
      if strict then
        if st == "dark" or st == "light" then
          state[i] = "cand"
        elseif st == "white" then
          state[i] = "wcand"
        elseif st == "black" then
          state[i] = "solid"
        end
      elseif st == "dark" or st == "light" or st == "white" then
        state[i] = bg[st] and "cand" or "solid"
      elseif st == "black" then
        state[i] = "solid"
      end
    end
  end

  local flooded = {}
  local queue = {}
  for i, st in pairs(state) do
    if st == "air" or st == "iair" then
      flooded[i] = true
      queue[#queue + 1] = i
    end
  end
  while #queue > 0 do
    Budget.tick()
    local i = table.remove(queue)
    local ix, iy = i % W, math.floor(i / W)
    for _, d in ipairs(DIRS4) do
      local nx, ny = ix + d[1], iy + d[2]
      if nx >= 0 and nx < W and ny >= 0 and ny < H then
        local ni = ny * W + nx
        if not flooded[ni] then
          local ns = state[ni]
          if ns == "cand" or ns == "air" or ns == "iair"
             or (ns == "wcand"
                 and (state[i] == "air" or state[i] == "wcand")) then
            flooded[ni] = true
            queue[#queue + 1] = ni
          end
        end
      end
    end
  end

  local sprite = {}
  for _, c in ipairs(region.tiles) do
    Budget.tick()
    if force then
      sprite[GridKey.of(c[1], c[2])] = true
    else
      local bx = (c[1] - region.minX) * 8
      local by = (c[2] - region.minY) * 8
      local bg = 0
      for py = 0, 7 do
        for px = 0, 7 do
          if flooded[(by + py + 1) * W + (bx + px + 1)] then bg = bg + 1 end
        end
      end
      if bg / 64 >= TILE_BG_RATIO then sprite[GridKey.of(c[1], c[2])] = true end
    end
  end

  local leftover, claimed = {}, {}
  local clusterSeen = {}
  for _, c in ipairs(region.tiles) do
    Budget.tick()
    local k = GridKey.of(c[1], c[2])
    if sprite[k] and not clusterSeen[k] then
      local cluster = { tiles = {}, minX = c[1], maxX = c[1],
                        minY = c[2], maxY = c[2] }
      local queue2 = { c }
      clusterSeen[k] = true
      while #queue2 > 0 do
        local cc = table.remove(queue2)
        cluster.tiles[#cluster.tiles + 1] = cc
        cluster.minX = math.min(cluster.minX, cc[1])
        cluster.maxX = math.max(cluster.maxX, cc[1])
        cluster.minY = math.min(cluster.minY, cc[2])
        cluster.maxY = math.max(cluster.maxY, cc[2])
        for _, d in ipairs(DIRS4) do
          local nk = GridKey.of(cc[1] + d[1], cc[2] + d[2])
          if sprite[nk] and not clusterSeen[nk] then
            clusterSeen[nk] = true
            queue2[#queue2 + 1] = { cc[1] + d[1], cc[2] + d[2] }
          end
        end
      end
      if Structures.buildObject(S, map, region, cluster,
                                state, flooded, srcU, srcV, W, force) then
        for _, cc in ipairs(cluster.tiles) do
          claimed[GridKey.of(cc[1], cc[2])] = true
        end
      end
    end
  end

  for _, c in ipairs(region.tiles) do
    if not claimed[GridKey.of(c[1], c[2])] then leftover[#leftover + 1] = c end
  end
  return leftover
end

function Structures.buildObject(S, map, region, cluster,
                                state, flooded, srcU, srcV, W, force)
  local rows = cluster.maxY - cluster.minY + 1
  if not force then
    if rows > OBJECT_MAX_ROWS then return false end

    local dirs = S.outdoor and { { 0, 1 } } or DIRS4
    local touchesGround = false
    for _, c in ipairs(cluster.tiles) do
      for _, d in ipairs(dirs) do
        local ss = S.shapeAt[GridKey.of(c[1] + d[1], c[2] + d[2])]
        if ss and ss.flat and ss.class ~= "void" then
          touchesGround = true
          break
        end
      end
      if touchesGround then break end
    end
    if not touchesGround then return false end

    local cols = {}
    for _, c in ipairs(cluster.tiles) do
      cols[c[1]] = cols[c[1]] or {}
      cols[c[1]][c[2]] = true
    end
    for tx, ys in pairs(cols) do
      local front = nil
      for y in pairs(ys) do front = math.max(front or y, y) end
      local extent = 0
      while ys[front - extent] do extent = extent + 1 end
      if extent > 1 then
        local t0 = map:tileAt(tx, front)
        for k = 1, extent - 1 do
          if map:tileAt(tx, front - k) == t0 then return false end
        end
      end
    end
  end

  local memberC = {}
  for _, c in ipairs(cluster.tiles) do memberC[GridKey.of(c[1], c[2])] = true end

  local solidPx, count, bgCount = {}, 0, 0
  local bw = (cluster.maxX - cluster.minX + 1) * 8
  local bh = (cluster.maxY - cluster.minY + 1) * 8
  for _, c in ipairs(cluster.tiles) do
    local rx = (c[1] - region.minX) * 8
    local ry = (c[2] - region.minY) * 8
    for py = 0, 7 do
      Budget.tick()
      for px = 0, 7 do
        local i = (ry + py + 1) * W + (rx + px + 1)
        local on = state[i] ~= nil and state[i] ~= "air"
                   and state[i] ~= "iair" and state[i] ~= "barrier"
                   and not flooded[i]
        if on then
          local lx = (c[1] - cluster.minX) * 8 + px
          local ly = (c[2] - cluster.minY) * 8 + py
          solidPx[ly * bw + lx] = i
          count = count + 1
        else
          bgCount = bgCount + 1
        end
      end
    end
  end
  if count == 0 or count > OBJECT_MAX_QUADS then return false end
  if not force and bgCount / (count + bgCount) < CLUSTER_MIN_BG then
    return false
  end

  local depth = OBJECT_DEPTH
  if force then
    local cs = S.shapeAt[GridKey.of(cluster.tiles[1][1], cluster.tiles[1][2])]
    depth = (cs and PINNED_DEPTH[cs.class]) or PINNED_DEPTH.billboard
  end
  local wx0 = cluster.minX * 8

  local baseY, support = 0, nil
  if force and force ~= "opaque" then
    local bs = S.shapeAt[GridKey.of(cluster.minX, cluster.maxY + 1)]
    local blocked = not map:isWalkableCell(math.floor(cluster.minX / 2),
                                           math.floor(cluster.maxY / 2))
    if blocked and bs and bs.authored and (bs.h or 0) > 0
       and (bs.art == "upright" or bs.art == "bookcase"
            or bs.class == "building") then
      baseY, support = bs.h, bs
    end
  end
  local atlasW = map.tileset.imageWidth or 128
  local atlasH = map.tileset.imageHeight or 48
  local quads = S.objectQuads

  local function at(lx, ly)
    if lx < 0 or lx >= bw or ly < 0 or ly >= bh then return nil end
    return solidPx[ly * bw + lx]
  end

  local comp, comps = {}, {}
  for ly = 0, bh - 1 do
    Budget.tick()
    for lx = 0, bw - 1 do
      local idx = ly * bw + lx
      if solidPx[idx] and not comp[idx] then
        local c = { lowY = ly, n = 0 }
        comps[#comps + 1] = c
        local stack = { idx }
        comp[idx] = c
        while #stack > 0 do
          Budget.tick()
          local p = table.remove(stack)
          local px, py = p % bw, math.floor(p / bw)
          c.n = c.n + 1
          if py > c.lowY then c.lowY = py end
          for dy = -1, 1 do
            for dx = -1, 1 do
              local nx, ny = px + dx, py + dy
              if (dx ~= 0 or dy ~= 0) and nx >= 0 and nx < bw
                 and ny >= 0 and ny < bh then
                local ni = ny * bw + nx
                if solidPx[ni] and not comp[ni] then
                  comp[ni] = c
                  stack[#stack + 1] = ni
                end
              end
            end
          end
        end
      end
    end
  end
  for _, c in ipairs(comps) do
    c.z0 = cluster.minY * 8 + math.floor(c.lowY / 8) * 8
           + (support and 8 or 0) + (8 - depth) / 2
    c.z1 = c.z0 + depth
  end

  if force then
    local cs = S.shapeAt[GridKey.of(cluster.tiles[1][1], cluster.tiles[1][2])]
    if cs and (cs.class == "cutout" or cs.class == "console")
       and #comps > 1 then
      local biggest = comps[1]
      for _, c in ipairs(comps) do
        if c.n > biggest.n then biggest = c end
      end
      for idx, c in pairs(comp) do
        if c ~= biggest then solidPx[idx] = nil end
      end
    end
  end

  for ly = 0, bh - 1 do
    Budget.tick()
    for lx = 0, bw - 1 do
      local i = at(lx, ly)
      if i then
        local c = comp[ly * bw + lx]
        local z0, z1 = c.z0, c.z1
        local x, y = wx0 + lx, baseY + c.lowY - ly
        local u = (srcU[i] + 0.5) / atlasW
        local v = (srcV[i] + 0.5) / atlasH
        local function quad(c1, c2, c3, c4, shade)
          quads[#quads + 1] = { c1, c2, c3, c4, u = u, v = v, shade = shade }
        end
        quad({ x, y, z1 }, { x + 1, y, z1 }, { x + 1, y + 1, z1 },
             { x, y + 1, z1 }, OBJ_SHADE.front)
        quad({ x + 1, y, z0 }, { x, y, z0 }, { x, y + 1, z0 },
             { x + 1, y + 1, z0 }, OBJ_SHADE.back)
        if not at(lx, ly - 1) then
          quad({ x, y + 1, z0 }, { x + 1, y + 1, z0 }, { x + 1, y + 1, z1 },
               { x, y + 1, z1 }, OBJ_SHADE.top)
        end
        if y > baseY and not at(lx, ly + 1) then
          quad({ x, y, z1 }, { x + 1, y, z1 }, { x + 1, y, z0 },
               { x, y, z0 }, OBJ_SHADE.bottom)
        end
        if not at(lx - 1, ly) then
          quad({ x, y, z0 }, { x, y, z1 }, { x, y + 1, z1 },
               { x, y + 1, z0 }, OBJ_SHADE.side)
        end
        if not at(lx + 1, ly) then
          quad({ x + 1, y, z1 }, { x + 1, y, z0 }, { x + 1, y + 1, z0 },
               { x + 1, y + 1, z1 }, OBJ_SHADE.side)
        end
      end
    end
  end

  local votes, best, bestN = {}, nil, 0
  local vw, vh = S.tw or math.huge, S.th or math.huge
  local function onBody(x, y) return x >= 0 and y >= 0 and x < vw and y < vh end
  local inner = false
  for _, c in ipairs(cluster.tiles) do
    if onBody(c[1], c[2]) then inner = true break end
  end
  for _, c in ipairs(cluster.tiles) do
    for _, d in ipairs(DIRS4) do
      local nx, ny = c[1] + d[1], c[2] + d[2]
      local nk = GridKey.of(nx, ny)
      local ns = S.shapeAt[nk]
      if ns and ns.flat and ns.class ~= "void" and ns.class ~= "water"
         and not memberC[nk] and (not inner or onBody(nx, ny)) then
        local t = S.tileAt[nk]
        votes[t] = (votes[t] or 0) + 1
        if votes[t] > bestN then best, bestN = t, votes[t] end
      end
    end
  end
  for _, c in ipairs(cluster.tiles) do
    local k = GridKey.of(c[1], c[2])
    if support and (support.class == "wall" or support.class == "cliff"
                    or support.art == "bookcase"
                    or support.class == "building") then
      S.skip[k] = true
      S.ground[k] = best or S.ground[k]
    elseif support then
      S.shapeAt[k] = support
      local src = GridKey.of(c[1], cluster.maxY + 1)
      for dx = 1, 3 do
        for _, sx in ipairs({ c[1] - dx, c[1] + dx }) do
          local nk = GridKey.of(sx, c[2])
          local ns = S.shapeAt[nk]
          if not memberC[nk] and ns and ns.authored
             and ns.class == support.class then
            src = nk
            break
          end
        end
        if src ~= GridKey.of(c[1], cluster.maxY + 1) then break end
      end
      S.tileAt[k] = S.tileAt[src]
    else
      S.skip[k] = true
      S.ground[k] = best
    end
  end
  return true
end


local function maskSlab(quads, m, perRow, atlasW, atlasH, x0, yOf, bandOf,
                        yFloor, omit)
  local bw, bh = m.w * 8, m.h * 8

  local function at(lx, ly)
    if lx < 0 or lx >= bw or ly < 0 or ly >= bh then return false end
    if omit and lx >= omit.x0 and lx <= omit.x1
       and ly >= omit.r0 and ly <= omit.r1 then return false end
    return m.mask[ly * bw + lx] or false
  end

  for ly = 0, bh - 1 do
    Budget.tick()
    local z0, z1 = bandOf(ly)
    local pz0, pz1 = bandOf(ly - 1)
    local capped = (pz0 ~= z0 or pz1 ~= z1)
    for lx = 0, bw - 1 do
      if at(lx, ly) then
        local tile = m.tiles[math.floor(ly / 8) * m.w
                             + math.floor(lx / 8) + 1]
        local u = ((tile % perRow) * 8 + lx % 8 + 0.5) / atlasW
        local v = (math.floor(tile / perRow) * 8 + ly % 8 + 0.5) / atlasH
        local x, y = x0 + lx, yOf(ly)
        local function quad(c1, c2, c3, c4, shade)
          quads[#quads + 1] = { c1, c2, c3, c4, u = u, v = v, shade = shade }
        end
        quad({ x, y, z1 }, { x + 1, y, z1 }, { x + 1, y + 1, z1 },
             { x, y + 1, z1 }, OBJ_SHADE.front)
        quad({ x + 1, y, z0 }, { x, y, z0 }, { x, y + 1, z0 },
             { x + 1, y + 1, z0 }, OBJ_SHADE.back)
        if capped or not at(lx, ly - 1) then
          quad({ x, y + 1, z0 }, { x + 1, y + 1, z0 }, { x + 1, y + 1, z1 },
               { x, y + 1, z1 }, OBJ_SHADE.top)
        end
        if y > yFloor and not at(lx, ly + 1) then
          quad({ x, y, z1 }, { x + 1, y, z1 }, { x + 1, y, z0 },
               { x, y, z0 }, OBJ_SHADE.bottom)
        end
        if not at(lx - 1, ly) then
          quad({ x, y, z0 }, { x, y, z1 }, { x, y + 1, z1 },
               { x, y + 1, z0 }, OBJ_SHADE.side)
        end
        if not at(lx + 1, ly) then
          quad({ x + 1, y, z1 }, { x + 1, y, z0 }, { x + 1, y + 1, z0 },
               { x + 1, y + 1, z1 }, OBJ_SHADE.side)
        end
      end
    end
  end
end

local function maskPlate(quads, m, perRow, atlasW, atlasH, x0, r, y, z0, D)
  local bw, bh = m.w * 8, m.h * 8
  local rows = r.r1 - r.r0 + 1

  local function rowAt(k)
    if k < 0 or k >= D then return nil end
    return r.r0 + math.min(rows - 1, math.floor((k + 0.5) * rows / D))
  end

  local function at(lx, k)
    local ly = rowAt(k)
    if not ly or lx < r.x0 or lx > r.x1 then return false end
    return m.mask[ly * bw + lx] or false
  end

  local function beside(lx, ly)
    if lx < 0 or lx >= bw or ly < 0 or ly >= bh then return false end
    return m.mask[ly * bw + lx] or false
  end

  for k = 0, D - 1 do
    Budget.tick()
    local ly, z = rowAt(k), z0 + k
    for lx = r.x0, r.x1 do
      if at(lx, k) then
        local tile = m.tiles[math.floor(ly / 8) * m.w
                             + math.floor(lx / 8) + 1]
        local u = ((tile % perRow) * 8 + lx % 8 + 0.5) / atlasW
        local v = (math.floor(tile / perRow) * 8 + ly % 8 + 0.5) / atlasH
        local x = x0 + lx
        local function quad(c1, c2, c3, c4, shade)
          quads[#quads + 1] = { c1, c2, c3, c4, u = u, v = v, shade = shade }
        end
        quad({ x, y + 1, z }, { x + 1, y + 1, z }, { x + 1, y + 1, z + 1 },
             { x, y + 1, z + 1 }, OBJ_SHADE.top)
        if not at(lx, k + 1) then
          quad({ x, y, z + 1 }, { x + 1, y, z + 1 }, { x + 1, y + 1, z + 1 },
               { x, y + 1, z + 1 }, OBJ_SHADE.front)
        end
        if not at(lx, k - 1) then
          quad({ x + 1, y, z }, { x, y, z }, { x, y + 1, z },
               { x + 1, y + 1, z }, OBJ_SHADE.back)
        end
        if not beside(lx - 1, ly) then
          quad({ x, y, z }, { x, y, z + 1 }, { x, y + 1, z + 1 },
               { x, y + 1, z }, OBJ_SHADE.side)
        end
        if not beside(lx + 1, ly) then
          quad({ x + 1, y, z + 1 }, { x + 1, y, z }, { x + 1, y + 1, z },
               { x + 1, y + 1, z + 1 }, OBJ_SHADE.side)
        end
      end
    end
  end
end


local function buildFigure(S, map, fig, tx, ty, perRow)
  local bw, bh = fig.w * 8, fig.h * 8

  local function at(lx, ly)
    if lx < 0 or lx >= bw or ly < 0 or ly >= bh then return false end
    return fig.mask[ly * bw + lx] or false
  end

  local lowY, minX = 0, bw - 1
  for ly = 0, bh - 1 do
    for lx = 0, bw - 1 do
      if at(lx, ly) then
        if ly > lowY then lowY = ly end
        if lx < minX then minX = lx end
      end
    end
  end

  local baseY = 0
  local blocked = not map:isWalkableCell(math.floor(tx / 2),
                                         math.floor((ty + fig.h - 1) / 2))
  if blocked then
    for dx = 0, fig.w - 1 do
      local bs = S.shapeAt[GridKey.of(tx + dx, ty + fig.h)]
      if bs and bs.authored and bs.art == "upright"
         and (bs.h or 0) > baseY then
        baseY = bs.h
      end
    end
  end

  local atlasW = map.tileset.imageWidth or 128
  local atlasH = map.tileset.imageHeight or 48

  if fig.depth then
    local south = ty * 8 + math.floor(lowY / 8) * 8 + 8
    local function bandOf(ly)
      local z0 = south - fig.depth
      if fig.thin and ly < fig.thin.rows then
        local m = math.floor((fig.depth - fig.thin.depth) / 2)
        return z0 + m, z0 + m + fig.thin.depth
      end
      return z0, south
    end
    local function yOf(ly) return baseY + lowY - ly end
    maskSlab(S.objectQuads, fig, perRow, atlasW, atlasH, tx * 8,
             yOf, bandOf, baseY, fig.flat)
    if fig.flat then
      maskPlate(S.objectQuads, fig, perRow, atlasW, atlasH, tx * 8,
                fig.flat, yOf(fig.flat.r1), south - fig.depth, fig.depth)
    end
  else
    local quads = {}
    for ly = 0, bh - 1 do
      Budget.tick()
      for lx = 0, bw - 1 do
        if at(lx, ly) then
          local tile = fig.tiles[math.floor(ly / 8) * fig.w
                                 + math.floor(lx / 8) + 1]
          local u = ((tile % perRow) * 8 + lx % 8 + 0.5) / atlasW
          local v = (math.floor(tile / perRow) * 8 + ly % 8 + 0.5) / atlasH
          local x, y = lx - minX, lowY - ly
          quads[#quads + 1] = { { x, y, 0 }, { x + 1, y, 0 },
                                { x + 1, y + 1, 0 }, { x, y + 1, 0 },
                                u = u, v = v, shade = 1 }
        end
      end
    end

    S.figures[#S.figures + 1] = {
      quads = quads,
      wx = tx * 8 + minX,
      wz = ty * 8 + math.floor(lowY / 8) * 8 + 4,
      y = baseY,
    }
  end

  for i = 1, #fig.tiles do
    local dx, dy = (i - 1) % fig.w, math.floor((i - 1) / fig.w)
    S.tileAt[GridKey.of(tx + dx, ty + dy)] = fig.under[i]
  end
end

function Structures.buildFigures(S, map, x0, x1, y0, y1)
  local figures = TileShape.figures(map.tileset)
  if not figures then return end
  local perRow = map.tileset.tilesPerRow or 16
  StructureMatcher.each(figures, S.tileAt, x0, x1, y0, y1,
                        function(fig, tx, ty)
                          buildFigure(S, map, fig, tx, ty, perRow)
                        end)
end


local function buildMountedAt(S, map, m, tx, ty, perRow)
  local bh = m.h * 8
  local z0 = (ty + m.h) * 8
  local z1 = z0 + (m.depth or 2)

  maskSlab(S.objectQuads, m, perRow, map.tileset.imageWidth or 128,
           map.tileset.imageHeight or 48, tx * 8,
           function(ly) return (bh - 1) - ly end,
           function() return z0, z1 end, 0)

  for i = 1, #m.tiles do
    local dx, dy = (i - 1) % m.w, math.floor((i - 1) / m.w)
    S.tileAt[GridKey.of(tx + dx, ty + dy)] = m.under[i]
  end
end

function Structures.buildMounted(S, map, x0, x1, y0, y1)
  local list = TileShape.mounted(map.tileset)
  if not list then return end
  local perRow = map.tileset.tilesPerRow or 16
  StructureMatcher.each(list, S.tileAt, x0, x1, y0, y1,
                        function(m, tx, ty)
                          buildMountedAt(S, map, m, tx, ty, perRow)
                        end)
end

function Structures.buildStairs(S, map, x0, x1, y0, y1)
  return StairBuilder.build(S, map, x0, x1, y0, y1, pixels(map.tileset, map))
end


function Structures.buildGrass(S, map, x0, x1, y0, y1, data)
  return VegetationBuilder.buildGrass(S, map, x0, x1, y0, y1, data)
end

function Structures.buildFlowers(S, map, tw, th, x0, x1, y0, y1, data)
  return VegetationBuilder.buildFlowers(S, map, tw, th, x0, x1, y0, y1, data)
end


function Structures.invalidate(mapId)
  if mapId then
    return Structures.release(mapId)
  else
    cache = {}
    atlasData = {}
    roundCache = {}
    Buildings.invalidate()
  end
end

function Structures.trim()
  cache = {}
  atlasData = {}
  roundCache = {}
  Buildings.trim()
end

function Structures.release(mapId)
  if not mapId or cache[mapId] == nil then return false end
  cache[mapId] = nil
  return true
end

Assets.register(function() Structures.invalidate() end)

return Structures
