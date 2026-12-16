local V = ...

local Assets = require("src.render.Assets")
local Budget = V.require("BuildBudget")
local GridKey = V.require("GridKey")

local VegetationBuilder = {}

VegetationBuilder.THIN = false
local DIRS4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local OBJ_SHADE = { front = 1.0, back = 0.68, side = 0.78,
                    top = 1.0, bottom = 0.55 }

local SIDE_INSET = 0.03

local function sideQuads(quads, ix, ix2, yBot, yTop, zB, zF,
                         ax0, ay0, atlasW, atlasH, py, lit, everyPixel)
  local function texel(px)
    return (ax0 + px + 0.5) / atlasW, (ay0 + py + 0.5) / atlasH
  end
  local function left(px, at)
    local u, v = texel(px)
    quads[#quads + 1] = {
      { at, yBot, zB }, { at, yBot, zF },
      { at, yTop, zF }, { at, yTop, zB },
      uv = { { u, v }, { u, v }, { u, v }, { u, v } },
      shade = OBJ_SHADE.side,
    }
  end
  local function right(px, at)
    local u, v = texel(px)
    quads[#quads + 1] = {
      { at, yBot, zF }, { at, yBot, zB },
      { at, yTop, zB }, { at, yTop, zF },
      uv = { { u, v }, { u, v }, { u, v }, { u, v } },
      shade = OBJ_SHADE.side,
    }
  end
  if everyPixel then
    for px = ix, ix2 do
      left(px, px + SIDE_INSET)
      right(px, px + 1 - SIDE_INSET)
    end
    return
  end
  if not lit(ix - 1, py) then left(ix, ix) end
  if not lit(ix2 + 1, py) then right(ix2, ix2 + 1) end
end

local grassFloor = {
  OVERWORLD = 44, FOREST = 48, TILESET_KANTO = 44,
  TILESET_JOHTO = 5, TILESET_JOHTO_MODERN = 5, TILESET_PARK = 1,
}

local function grassTemplate(map, data, tileId)
  local perRow = map.tileset.tilesPerRow or 16
  local aw, ah = data:getDimensions()
  local ax = tileId % perRow * 8
  local ay = math.floor(tileId / perRow) * 8
  local long = map.tileset.id == "TILESET_PARK"
    and (tileId == 58 or tileId == 59 or tileId == 74 or tileId == 75)
  local offset = long and tileId < 74 and 8 or 0
  local quads = { long = long }

  local function point(x, row, inset)
    local rise = 8 - row + offset
    local z = 7.5 + offset - rise * (long and 0.81 or 0.67)
    return { x, rise * (long and 0.58 or 0.62) - inset, z - inset }
  end
  local function blade(left, right, y)
    local u0, u1 = (ax + left + 0.04) / aw, (ax + right - 0.04) / aw
    local v0, v1 = (ay + y + 0.04) / ah, (ay + y + 0.96) / ah
    local uv = { {u0,v0}, {u1,v0}, {u1,v1}, {u0,v1} }
    local function strip(l, r, top, inset, shade)
      quads[#quads + 1] = {
        point(l, top, inset), point(r, top, inset),
        point(r, y+1, inset), point(l, y+1, inset),
        uv = uv, shade = shade,
      }
    end
    if y - offset < 5 then
      strip(left-0.38, right+0.38, y-0.4, 0.12, 0.32)
    end
    strip(left, right, y, 0, 1)
  end
  for y = 0, 7 do
    local start, ink
    for x = 0, 8 do
      local on = false
      if x < 8 then
        local r, g, b, a = data:getPixel(ax+x, ay+y)
        local tone = math.min(r, g, b)
        on = a > 0 and tone <= 0.83
        if on and tone <= 0.5 then ink = true end
      end
      if on then
        start = start or x
      elseif start then
        if ink or long or x-start > 1 then blade(start, x, y) end
        start, ink = nil, nil
      end
    end
  end
  return quads
end


function VegetationBuilder.buildGrass(S, map, x0, x1, y0, y1, data)
  local templates = {}
  local quads = S.grassQuads
  for ty = y0, y1 do
    for tx = x0, x1 do
      Budget.tick()
      local k = GridKey.of(tx, ty)
      local s = S.shapeAt[k]
      if s and s.art == "grass"
         and map:isGrassCell(math.floor(tx / 2), math.floor(ty / 2)) then
        local tileId = S.tileAt[k]
        local tpl = templates[tileId]
        if not tpl then
          tpl = grassTemplate(map, data, tileId)
          templates[tileId] = tpl
        end
        local ground = grassFloor[map.tileset.id]
        if ground and #tpl > 0 then S.skip[k], S.ground[k] = true, ground end
        local column = tpl.long and math.floor(tx / 2) or tx
        local stagger = (column * 3 + math.floor(column / 3)) % 4
        local wx, wz = tx * 8, ty * 8 - stagger * 0.75
        for _, q in ipairs(tpl) do
          quads[#quads + 1] = {
            { q[1][1] + wx, q[1][2], q[1][3] + wz },
            { q[2][1] + wx, q[2][2], q[2][3] + wz },
            { q[3][1] + wx, q[3][2], q[3][3] + wz },
            { q[4][1] + wx, q[4][2], q[4][3] + wz },
            uv = q.uv, shade = q.shade,
          }
        end
      end
    end
  end
end


local FLOWER_THICK = 1

local function flowerFrames(tileset, tileId)
  local out = {}
  local ok, declared = pcall(function()
    if tileset.animatedTiles then return tileset.animatedTiles end
    local TileRenderer = require("src.render.TileRenderer")
    return TileRenderer.defaultAnimatedTiles(tileset)
  end)
  if not ok then return out end
  for _, spec in ipairs(type(declared) == "table" and declared or {}) do
    if spec.kind == "frames" and spec.tile == tileId then
      for _, path in pairs(spec.images or {}) do
        local okF, frame = pcall(Assets.imageData, path)
        if okF and frame then out[#out + 1] = frame end
      end
    end
  end
  return out
end

local function flowerTemplate(map, data, tileId)
  local tileset = map.tileset
  local perRow = tileset.tilesPerRow or 16
  local atlasW = tileset.imageWidth or 128
  local atlasH = tileset.imageHeight or 48
  local ax0 = (tileId % perRow) * 8
  local ay0 = math.floor(tileId / perRow) * 8

  local dark = {}
  local function markMask(img, ox, oy)
    local d, reach, stack = {}, {}, {}
    for py = 0, 7 do
      for px = 0, 7 do
        local r, g, b, a = img:getPixel(ox + px, oy + py)
        if a > 0 and math.min(r, g, b) <= 0.5 then
          d[py * 8 + px] = true
        end
      end
    end
    for i = 0, 7 do
      for _, s in ipairs({ i, 56 + i, i * 8, i * 8 + 7 }) do
        if not d[s] and not reach[s] then
          reach[s] = true
          stack[#stack + 1] = s
        end
      end
    end
    while #stack > 0 do
      local p = table.remove(stack)
      local px, py = p % 8, math.floor(p / 8)
      for _, dir in ipairs(DIRS4) do
        local nx, ny = px + dir[1], py + dir[2]
        if nx >= 0 and nx < 8 and ny >= 0 and ny < 8 then
          local ni = ny * 8 + nx
          if not d[ni] and not reach[ni] then
            reach[ni] = true
            stack[#stack + 1] = ni
          end
        end
      end
    end
    for i = 0, 63 do
      if d[i] or not reach[i] then dark[i] = true end
    end
  end
  markMask(data, ax0, ay0)
  for _, frame in ipairs(flowerFrames(tileset, tileId)) do
    pcall(markMask, frame, 0, 0)
  end

  local function on(px, py)
    if px < 0 or px > 7 or py < 0 or py > 7 then return false end
    return dark[py * 8 + px] == true
  end

  local quads = {}
  local zB = 4 - FLOWER_THICK / 2
  local zF = zB + FLOWER_THICK
  for py = 0, 7 do
    Budget.tick()
    local yTop, yBot = 8 - py, 7 - py
    local ix = 0
    while ix < 8 do
      if on(ix, py) then
        local ix2 = ix
        while ix2 + 1 < 8 and on(ix2 + 1, py) do ix2 = ix2 + 1 end
        local u0 = (ax0 + ix + 0.05) / atlasW
        local u1 = (ax0 + ix2 + 0.95) / atlasW
        local v0 = (ay0 + py + 0.05) / atlasH
        local v1 = (ay0 + py + 0.95) / atlasH
        quads[#quads + 1] = {
          { ix, yBot, zF }, { ix2 + 1, yBot, zF },
          { ix2 + 1, yTop, zF }, { ix, yTop, zF },
          uv = { { u0, v1 }, { u1, v1 }, { u1, v0 }, { u0, v0 } },
          shade = OBJ_SHADE.front,
        }
        if VegetationBuilder.THIN then
          ix = ix2 + 1
          goto continue
        end
        quads[#quads + 1] = {
          { ix2 + 1, yBot, zB }, { ix, yBot, zB },
          { ix, yTop, zB }, { ix2 + 1, yTop, zB },
          uv = { { u1, v1 }, { u0, v1 }, { u0, v0 }, { u1, v0 } },
          shade = OBJ_SHADE.back,
        }
        for px = ix, ix2 do
          local tu = (ax0 + px + 0.5) / atlasW
          local tv = (ay0 + py + 0.5) / atlasH
          local xa, xb = px, px + 1
          local yT = yTop - SIDE_INSET
          local yB = yBot + SIDE_INSET
          quads[#quads + 1] = {
            { xa, yT, zB }, { xb, yT, zB }, { xb, yT, zF }, { xa, yT, zF },
            uv = { { tu, tv }, { tu, tv }, { tu, tv }, { tu, tv } },
            shade = OBJ_SHADE.top,
          }
          quads[#quads + 1] = {
            { xa, yB, zF }, { xb, yB, zF }, { xb, yB, zB }, { xa, yB, zB },
            uv = { { tu, tv }, { tu, tv }, { tu, tv }, { tu, tv } },
            shade = OBJ_SHADE.bottom,
          }
        end
        sideQuads(quads, ix, ix2, yBot, yTop, zB, zF,
                  ax0, ay0, atlasW, atlasH, py, on, true)
        ix = ix2 + 1
      else
        ix = ix + 1
      end
      ::continue::
    end
  end
  return quads
end

function VegetationBuilder.buildFlowers(S, map, tw, th, x0, x1, y0, y1, data)
  local templates = {}
  local quads = S.flowerQuads
  for ty = y0, y1 do
    for tx = x0, x1 do
      Budget.tick()
      local k = GridKey.of(tx, ty)
      local s = S.shapeAt[k]
      if s and s.art == "flower" then
        S.skip[k] = true
        local votes, best, bestN = {}, nil, 0
        local inner = tx >= 0 and ty >= 0 and tx < tw and ty < th
        for _, d in ipairs(DIRS4) do
          local nx, ny = tx + d[1], ty + d[2]
          local nk = GridKey.of(nx, ny)
          local ns = S.shapeAt[nk]
          if ns and ns.flat and ns.class ~= "void" and ns.class ~= "water"
             and ns.class ~= "flower"
             and (not inner or (nx >= 0 and ny >= 0 and nx < tw and ny < th)) then
            local t = S.tileAt[nk]
            votes[t] = (votes[t] or 0) + 1
            if votes[t] > bestN then best, bestN = t, votes[t] end
          end
        end
        S.ground[k] = best or false

        if tx >= 0 and ty >= 0 and tx < tw and ty < th then
          local tileId = S.tileAt[k]
          local tpl = templates[tileId]
          if not tpl then
            tpl = flowerTemplate(map, data, tileId)
            templates[tileId] = tpl
          end
          local wx, wz = tx * 8, ty * 8
          for _, q in ipairs(tpl) do
            quads[#quads + 1] = {
              { q[1][1] + wx, q[1][2], q[1][3] + wz },
              { q[2][1] + wx, q[2][2], q[2][3] + wz },
              { q[3][1] + wx, q[3][2], q[3][3] + wz },
              { q[4][1] + wx, q[4][2], q[4][3] + wz },
              uv = q.uv, shade = q.shade,
            }
          end
        end
      end
    end
  end
end

return VegetationBuilder
