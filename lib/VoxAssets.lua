
local V = ...

local MagicaVoxel = V.require("MagicaVoxel")
local Voxel3D = V.require("Voxel3D")

local VoxAssets = {}

local DIR = "assets/vox/"
local models = {}
local palettes = {}
local paletteIndex = {}
local paletteUses = {}
local paletteShades = {}
local paletteProfiles = {}
local texture = false
local coloredTextures = {}
local revision = nil
local revisionPeriod = nil
local spriteMap = nil

local profileClaimed = false
local tiersOpen = false
local ensureTiers
local heavyCost = 0
local heavyTick = 0

VoxAssets.ATLAS_W = 512
VoxAssets.ATLAS_H = 512
VoxAssets.TEXTURE_KEEP = 6
local loadOrder = {}
local shelfX, shelfY, shelfH = 0, 0, 0
local layoutRev = 0
local textureKeys = {}

local ffi
do
  local ok, mod = pcall(require, "ffi")
  if ok and type(mod) == "table" and mod.cast then ffi = mod end
end

local function atlasHeight()
  return math.max(VoxAssets.ATLAS_H, shelfY + shelfH)
end

local function allocSlices(model)
  local W = VoxAssets.ATLAS_W
  local slices = { {}, {}, {} }
  for _, layer in ipairs(MagicaVoxel.sliceLayers(model)) do
    if shelfX + layer.w > W then
      shelfY, shelfX, shelfH = shelfY + shelfH, 0, 0
    end
    slices[layer.axis][layer.layer] = { ox = shelfX, oy = shelfY,
                                        p0 = layer.p0, q0 = layer.q0 }
    shelfX = shelfX + layer.w
    if layer.h > shelfH then shelfH = layer.h end
  end
  model.slices = slices
  local texels, n = {}, 0
  for _, v in ipairs(model.voxels) do
    local pos = { v.x, v.y, v.z }
    for axis = 1, 3 do
      local slab = slices[axis][pos[axis]]
      if slab then
        local p, q
        if axis == 1 then p, q = v.y, v.z
        elseif axis == 2 then p, q = v.x, v.z
        else p, q = v.x, v.y end
        n = n + 1
        texels[n] = ((slab.oy + q - slab.q0) * W + slab.ox + p - slab.p0) * 256 + v.c
      end
    end
  end
  model.texels = texels
  layoutRev = layoutRev + 1
end

VoxAssets.BUDGET = 8192

VoxAssets.TIER = "full"
VoxAssets.CANOPY_SPREAD = 1.2
VoxAssets.HALF_FILL = 4
VoxAssets.TREES = {
  kanto_tree_small = true, tree_large_kanto_day = true,
  tree_large_kanto_night = true, crystal_pine_tall = true,
  crystal_pine_short = true, crystal_berry_tree = true,
}
VoxAssets.PROPS = {
  crystal_ledge_c = true, crystal_ledge_e = true, crystal_ledge_n = true,
  crystal_ledge_ne = true, crystal_ledge_nw = true, crystal_ledge_s = true,
  crystal_ledge_se = true, crystal_ledge_sw = true, crystal_ledge_w = true,
  kanto_ledge_13 = true, kanto_ledge_29 = true, kanto_ledge_39 = true,
  kanto_ledge_52 = true, kanto_ledge_54 = true, kanto_ledge_55 = true,
  pole_stone = true, poles_wood_horizontal = true, poles_wood_vertical = true,
  crystal_cut_tree = true,
}
VoxAssets.SPREAD = {
  kanto_tree_small = true, tree_large_kanto_day = true,
  tree_large_kanto_night = true, crystal_pine_tall = true,
  crystal_pine_short = true,
}

local function allocRect(w, h)
  local W = VoxAssets.ATLAS_W
  if shelfX + w > W then
    shelfY, shelfX, shelfH = shelfY + shelfH, 0, 0
  end
  local ox, oy = shelfX, shelfY
  shelfX = shelfX + w
  if h > shelfH then shelfH = h end
  return ox, oy
end

local function halfModel(model, fill)
  local hx = math.ceil(model.sx / 2)
  local hy = math.ceil(model.sy / 2)
  local hz = math.ceil(model.sz / 2)
  local count, colors = {}, {}
  for _, v in ipairs(model.voxels) do
    local k = (math.floor(v.z / 2) * hy + math.floor(v.y / 2)) * hx + math.floor(v.x / 2)
    count[k] = (count[k] or 0) + 1
    local cs = colors[k]
    if not cs then
      cs = {}
      colors[k] = cs
    end
    cs[v.c] = (cs[v.c] or 0) + 1
  end
  local voxels = {}
  for k = 0, hx * hy * hz - 1 do
    if (count[k] or 0) >= fill then
      local best, bestN = nil, 0
      for c = 1, 255 do
        local n = colors[k][c]
        if n and n > bestN then best, bestN = c, n end
      end
      voxels[#voxels + 1] = { x = k % hx, y = math.floor(k / hx) % hy,
                              z = math.floor(k / (hx * hy)), c = best }
    end
  end
  return { sx = hx, sy = hy, sz = hz, voxels = voxels, palette = model.palette }
end

local function rotX(y, z, h, d, q)
  if q == 1 then return d - z, y end
  if q == 2 then return h - y, d - z end
  if q == 3 then return z, h - y end
  return y, z
end

local function unrotX(y, z, h, d, q)
  if q == 1 then return z, d - y end
  if q == 2 then return h - y, d - z end
  if q == 3 then return h - z, y end
  return y, z
end

local function frameOf(model)
  local q, turns = 0, 0
  local ok, prof = pcall(V.data, "voxel_heights")
  if ok and type(prof) == "table" then
    local keys = {}
    for key in pairs(prof.tilesets or {}) do keys[#keys + 1] = tostring(key) end
    table.sort(keys)
    for _, key in ipairs(keys) do
      local entry = prof.tilesets[key]
      for _, n in pairs(type(entry) == "table" and entry.canopy_vox or {}) do
        if type(n) == "string" and n:gsub("%.vox$", "") == model.name then
          q = ((tonumber(entry.canopy_vox_pitch) or 0) % 4 + 4) % 4
          turns = ((tonumber(entry.canopy_vox_rotation) or 0) % 4 + 4) % 4
        end
      end
    end
  end
  local d = turns % 2 == 1 and model.sx or model.sy
  return { q = q, h = model.sz, d = d,
           up = q % 2 == 1 and d or model.sz, depth = q % 2 == 1 and model.sz or d }
end

local function uprightModel(model, frame)
  local voxels = {}
  for i, v in ipairs(model.voxels) do
    local up, depth = rotX(v.z + 0.5, v.y + 0.5, frame.h, frame.d, frame.q)
    voxels[i] = { x = v.x, y = math.floor(depth), z = math.floor(up), c = v.c }
  end
  return { sx = model.sx, sy = frame.depth, sz = frame.up, voxels = voxels }
end

local function canopyBase(model)
  local lo, hi = {}, {}
  local widest = 0
  for _, v in ipairs(model.voxels) do
    local z = v.z
    local b = lo[z]
    if not b then
      lo[z] = { v.x, v.y }
      hi[z] = { v.x, v.y }
    else
      if v.x < b[1] then b[1] = v.x end
      if v.y < b[2] then b[2] = v.y end
      local t = hi[z]
      if v.x > t[1] then t[1] = v.x end
      if v.y > t[2] then t[2] = v.y end
    end
  end
  local width = {}
  for z, b in pairs(lo) do
    local w = math.max(hi[z][1] - b[1], hi[z][2] - b[2]) + 1
    width[z] = w
    if w > widest then widest = w end
  end
  for z = 0, model.sz - 1 do
    if (width[z] or 0) * 5 >= widest * 3 then return z end
  end
  return 0
end

local function stackImages(up, base)
  local sx, sy = up.sx, up.sy
  local top, col = {}, {}
  local frontY, frontC, sideX, sideC = {}, {}, {}, {}
  local zMax = 0
  for _, v in ipairs(up.voxels) do
    if v.z > zMax then zMax = v.z end
  end
  local span = zMax - base + 1
  local bands = math.max(1, math.min(6, span))
  local edges = {}
  for b = 1, bands do
    edges[b] = base + math.floor(span * b / bands + 0.5) - 1
    top[b], col[b] = {}, {}
  end
  for _, v in ipairs(up.voxels) do
    if v.z >= base then
      local b = bands
      for i = 1, bands do
        if v.z <= edges[i] then b = i break end
      end
      local k = v.y * sx + v.x
      if not top[b][k] or v.z > top[b][k] then
        top[b][k], col[b][k] = v.z, v.c
      end
    end
    local fk = v.z * sx + v.x
    if not frontY[fk] or v.y > frontY[fk] then frontY[fk], frontC[fk] = v.y, v.c end
    local sk = v.z * sy + v.y
    if not sideX[sk] or v.x > sideX[sk] then sideX[sk], sideC[sk] = v.x, v.c end
  end
  local gz, gc = {}, {}
  for _, v in ipairs(up.voxels) do
    local k = v.y * sx + v.x
    if not gz[k] or v.z > gz[k] then gz[k], gc[k] = v.z, v.c end
  end
  for b = 1, bands do
    for k in pairs(col[b]) do col[b][k] = gc[k] end
  end
  local images = {}
  local function image(kind, cells, width, height)
    local p0, q0, p1, q1 = math.huge, math.huge, -1, -1
    for k in pairs(cells) do
      local p, q = k % width, math.floor(k / width)
      if p < p0 then p0 = p end
      if q < q0 then q0 = q end
      if p > p1 then p1 = p end
      if q > q1 then q1 = q end
    end
    if p1 < 0 then return end
    images[#images + 1] = { kind = kind, cells = cells, width = width, height = height,
                            p0 = p0, q0 = q0, w = p1 - p0 + 1, h = q1 - q0 + 1 }
  end
  for b = 1, bands do
    image("top", col[b], sx, edges[b] + 1)
  end
  image("front", frontC, sx)
  image("side", sideC, sy)
  return images
end

local function allocTiers(model)
  if model.tiers then return end
  local tree = VoxAssets.TREES[model.name]
  if not (tree or VoxAssets.PROPS[model.name]) then return end
  local W = VoxAssets.ATLAS_W
  local frame = frameOf(model)
  local up = tree and uprightModel(model, frame) or model
  local base = tree and canopyBase(up) or 0
  local half = halfModel(model, tree and VoxAssets.HALF_FILL or 1)
  local images = tree and stackImages(up, base) or {}
  local extra = {}
  local slices = { {}, {}, {} }
  for _, layer in ipairs(MagicaVoxel.sliceLayers(half)) do
    local ox, oy = allocRect(layer.w, layer.h)
    slices[layer.axis][layer.layer] = { ox = ox, oy = oy, p0 = layer.p0, q0 = layer.q0 }
  end
  half.slices = slices
  for _, v in ipairs(half.voxels) do
    local pos = { v.x, v.y, v.z }
    for axis = 1, 3 do
      local slab = slices[axis][pos[axis]]
      if slab then
        local p, q
        if axis == 1 then p, q = v.y, v.z
        elseif axis == 2 then p, q = v.x, v.z
        else p, q = v.x, v.y end
        extra[#extra + 1] = ((slab.oy + q - slab.q0) * W + slab.ox + p - slab.p0) * 256 + v.c
      end
    end
  end
  for _, img in ipairs(images) do
    img.ox, img.oy = allocRect(img.w, img.h)
    local keys = {}
    for k in pairs(img.cells) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local p, q = k % img.width, math.floor(k / img.width)
      extra[#extra + 1] = ((img.oy + q - img.q0) * W + img.ox + p - img.p0) * 256 + img.cells[k]
    end
    img.cells = nil
  end
  model.tiers = { half = half, images = images, frame = frame, base = base,
                  cx = up.sx / 2, cz = up.sy / 2 }
  model.extraTexels = extra
  layoutRev = layoutRev + 1
end

local function spread(model, quads)
  local t = model.tiers
  local f = VoxAssets.CANOPY_SPREAD
  if not (t and VoxAssets.SPREAD[model.name]) or f == 1 then return quads end
  local fr, base, cx, cz = t.frame, t.base, t.cx, t.cz
  local out = {}
  for i, q in ipairs(quads) do
    local d = { uv = q.uv, shade = q.shade }
    for k = 1, 4 do
      local c = q[k]
      local y, z = rotX(c[2], c[3], fr.h, fr.d, fr.q)
      if y >= base then
        local x = cx + (c[1] - cx) * f
        y, z = unrotX(y, cz + (z - cz) * f, fr.h, fr.d, fr.q)
        d[k] = { x, y, z }
      else
        d[k] = c
      end
    end
    out[i] = d
  end
  return out
end

local function stackQuads(model, atlasH, card)
  local t = model.tiers
  local W = VoxAssets.ATLAS_W
  local fr = t.frame
  local shades = Voxel3D.FACE_SHADE or {}
  local quads = {}
  local inset = 0.05
  local function uvRect(img)
    local u0 = (img.ox + inset) / W
    local u1 = (img.ox + img.w - inset) / W
    local v0 = (img.oy + inset) / atlasH
    local v1 = (img.oy + img.h - inset) / atlasH
    return u0, u1, v0, v1
  end
  local function put(corners, uv, shade)
    local q = { uv = uv, shade = shade }
    for k = 1, 4 do
      local c = corners[k]
      local y, z = unrotX(c[2], c[3], fr.h, fr.d, fr.q)
      q[k] = { c[1], y, z }
    end
    quads[#quads + 1] = q
  end
  local midX, midZ = t.cx, t.cz
  local widest, area = nil, -1
  for _, img in ipairs(t.images) do
    if img.kind == "top" and img.w * img.h > area then widest, area = img, img.w * img.h end
  end
  for _, img in ipairs(t.images) do
    if card and img.kind == "top" and img ~= widest then goto continue end
    local u0, u1, v0, v1 = uvRect(img)
    local uv = { { u0, v0 }, { u1, v0 }, { u1, v1 }, { u0, v1 } }
    if img.kind == "top" then
      local x0, x1 = img.p0, img.p0 + img.w
      local z0, z1 = img.q0, img.q0 + img.h
      local y = img.height
      put({ { x0, y, z0 }, { x1, y, z0 }, { x1, y, z1 }, { x0, y, z1 } }, uv, shades[3] or 1)
    elseif img.kind == "front" then
      local x0, x1 = img.p0, img.p0 + img.w
      local y0, y1 = img.q0, img.q0 + img.h
      put({ { x0, y0, midZ }, { x1, y0, midZ }, { x1, y1, midZ }, { x0, y1, midZ } },
          uv, shades[5] or 1)
    else
      local z0, z1 = img.p0, img.p0 + img.w
      local y0, y1 = img.q0, img.q0 + img.h
      put({ { midX, y0, z0 }, { midX, y0, z1 }, { midX, y1, z1 }, { midX, y1, z0 } },
          uv, shades[1] or 1)
    end
    ::continue::
  end
  return quads
end

local function readFile(name)
  if type(name) ~= "string" or name == "" then return nil end
  name = name:gsub("%.vox$", "")
  local rel = DIR .. name .. ".vox"
  if V.read then
    local buf = V.read(rel)
    if type(buf) == "string" and #buf > 0 then return buf, name end
  end
  if V.mod and V.mod.read then
    local buf = V.mod:read(rel)
    if type(buf) == "string" and #buf > 0 then return buf, name end
  end
  return nil
end

local function paletteKey(palette)
  local parts = {}
  for i = 1, 16 do
    local c = palette[i] or { 0, 0, 0, 1 }
    parts[#parts + 1] = string.format("%.3f%.3f%.3f", c[1], c[2], c[3])
  end
  return table.concat(parts)
end

local function colorsKey(colors)
  local parts = {}
  for i = 1, 4 do
    local c = colors[i] or { 0, 0, 0 }
    parts[#parts + 1] = table.concat({ c[1] or 0, c[2] or 0, c[3] or 0 }, ",")
  end
  return table.concat(parts, ";")
end

local function paletteSetKey(set)
  local parts = {}
  for i = 1, 8 do
    parts[#parts + 1] = colorsKey(set and set[i] or {})
  end
  return table.concat(parts, "|")
end

local function textureKey(colors)
  if not colors then return nil end
  if colors.bg or colors.obj then
    return table.concat({
      "gen2",
      paletteSetKey(colors.bg),
      paletteSetKey(colors.obj),
    }, "#")
  end
  if colors.world then
    return table.concat({ "advanced", paletteSetKey(colors.world) }, "#")
  end
  return colorsKey(colors)
end

local function profileForName(name)
  if name == "poles_wood_vertical" then
    return { kind = "world", slot = 1 }
  end
  if name == "poles_wood_horizontal" then
    return { kind = "world", slot = 6 }
  end
  if name == "pole_stone" then
    return { kind = "world", slot = 1 }
  end
  if name == "kanto_tree_small" then
    return { kind = "world", slot = 3 }
  end
  if name == "kanto_ledge_13" then
    return { kind = "world", slot = 1 }
  end
  if name == "kanto_ledge_52" then
    return { kind = "world", slot = 6 }
  end
  if name == "kanto_ledge_29" then
    return { kind = "world", slot = 3 }
  end
  if name == "kanto_ledge_39" or name == "kanto_ledge_54"
      or name == "kanto_ledge_55" then
    return { kind = "world", slot = 6 }
  end
  if name == "crystal_berry_tree" then
    return { kind = "obj", slot = 7 }
  end
  if name == "crystal_pine_tall" or name == "crystal_pine_short"
      or name == "crystal_cut_tree" then
    return { kind = "bg", slot = 3 }
  end
  if name == "crystal_cave_entrance"
      or (name and name:match("^crystal_ledge_")) then
    return { kind = "bg", slot = 6 }
  end
  return nil
end

local function targetForProfile(bundle, profile)
  if not (bundle and profile
      and (bundle.bg or bundle.obj or bundle.world)) then return nil end
  local set = bundle[profile.kind]
  return set and set[profile.slot] or nil
end

local function luminance(c)
  return (c[1] or 0) * 0.299 + (c[2] or 0) * 0.587
       + (c[3] or 0) * 0.114
end

local function shadeMap(palette, used)
  local ranked = {}
  for index in pairs(used or {}) do
    local c = palette[index]
    if c and (c[4] or 1) > 0 then
      ranked[#ranked + 1] = { index = index, value = luminance(c) }
    end
  end
  table.sort(ranked, function(a, b)
    if a.value == b.value then return a.index < b.index end
    return a.value < b.value
  end)
  local out = {}
  local n = #ranked
  for rank, item in ipairs(ranked) do
    local bucket = math.floor((rank - 1) * 4 / math.max(1, n))
    out[item.index] = 4 - bucket
  end
  return out
end

local function remapPalette(palette, shades, colors)
  if not colors then return palette end
  local out = {}
  for index, c in pairs(palette or {}) do
    local target = shades and colors[shades[index]]
    if target then
      out[index] = { (target[1] or 0) / 255,
                     (target[2] or 0) / 255,
                     (target[3] or 0) / 255,
                     c[4] or 1 }
    else
      out[index] = { c[1] or 0, c[2] or 0, c[3] or 0, c[4] or 1 }
    end
  end
  return out
end

function VoxAssets.recolorPalette(palette, used, colors)
  local set = {}
  for index, value in pairs(used or {}) do
    if type(index) == "number" and type(value) == "boolean" then
      if value then set[index] = true end
    elseif type(value) == "number" then
      set[value] = true
    end
  end
  return remapPalette(palette, shadeMap(palette, set), colors)
end

function VoxAssets.paletteFor(bundle, name)
  if not bundle then return nil end
  if not (bundle.bg or bundle.obj or bundle.world) then return bundle end
  return targetForProfile(bundle, profileForName(name))
end

local function costOf(model)
  local n = model.voxels and #model.voxels or 0
  for _, c in pairs(model.tierCache or {}) do n = n + #c.quads * 6 end
  return n
end

local function touch(model)
  heavyTick = heavyTick + 1
  model.used = heavyTick
  local cost = costOf(model)
  heavyCost = heavyCost + cost - (model.cost or 0)
  model.cost = cost
  while heavyCost > VoxAssets.BUDGET do
    local victim
    for _, m in pairs(models) do
      if m and m ~= model and (m.cost or 0) > 0
         and (not victim or m.used < victim.used) then
        victim = m
      end
    end
    if not victim then break end
    heavyCost = heavyCost - victim.cost
    victim.voxels, victim.quadsCache, victim.tierCache, victim.cost = nil, nil, nil, 0
  end
end

local function voxelsOf(model)
  if model.voxels then return model.voxels end
  local buf = readFile(model.name)
  local parsed = buf and MagicaVoxel.parse(buf)
  model.voxels = parsed and parsed.voxels or {}
  return model.voxels
end

function VoxAssets.setBudget(n)
  VoxAssets.BUDGET = n or 8192
end

function VoxAssets.heavyCost()
  return heavyCost
end

function VoxAssets.load(name)
  name = tostring(name or ""):gsub("%.vox$", "")
  if name == "" then return nil end
  if models[name] ~= nil then return models[name] or nil end
  VoxAssets.claimProfileRows()
  if models[name] ~= nil then return models[name] or nil end
  local buf = readFile(name)
  if not buf then
    models[name] = false
    return nil
  end
  local model = MagicaVoxel.parse(buf)
  if not model then
    models[name] = false
    return nil
  end
  local profile = profileForName(name)
  local key = paletteKey(model.palette)
  if profile then
    key = key .. "#profile:" .. tostring(profile.kind)
      .. ":" .. tostring(profile.slot)
  end
  local row = paletteIndex[key]
  if not row then
    palettes[#palettes + 1] = model.palette
    row = #palettes - 1
    paletteIndex[key] = row
    paletteUses[row + 1] = {}
    texture = false
    revision = nil
  end
  local uses = paletteUses[row + 1]
  for _, voxel in ipairs(model.voxels) do
    uses[voxel.c] = true
  end
  paletteShades[row + 1] = shadeMap(model.palette, uses)
  paletteProfiles[row + 1] = paletteProfiles[row + 1] or profile
  model.paletteProfile = paletteProfiles[row + 1]
  coloredTextures, textureKeys = {}, {}
  texture = false
  model.row = row
  model.name = name
  allocSlices(model)
  loadOrder[#loadOrder + 1] = model
  models[name] = model
  touch(model)
  if tiersOpen then ensureTiers(model) end
  return model
end

function ensureTiers(model)
  if model.tiers or not (VoxAssets.TREES[model.name] or VoxAssets.PROPS[model.name]) then return end
  voxelsOf(model)
  allocTiers(model)
  coloredTextures, textureKeys = {}, {}
  texture = false
end

function VoxAssets.quads(name, tier)
  local model = VoxAssets.load(name)
  if not model then return nil end
  tier = tier or VoxAssets.TIER
  if VoxAssets.PROPS[model.name] then
    if tier == "stack" or tier == "card" then tier = "half" end
  elseif not VoxAssets.TREES[model.name] then
    tier = "full"
  end
  ensureTiers(model)
  local caches = model.tierCache
  if not caches then
    caches = {}
    model.tierCache = caches
  end
  local cache = caches[tier]
  if cache and cache.rev == layoutRev then
    touch(model)
    return cache.quads, model
  end
  local quads
  if tier == "stack" or tier == "card" then
    quads = spread(model, stackQuads(model, atlasHeight(), tier == "card"))
  elseif tier == "half" then
    local half = model.tiers.half
    quads = MagicaVoxel.sliceQuads(half, Voxel3D.FACE_SHADE, half.slices,
                                   VoxAssets.ATLAS_W, atlasHeight(), { skipFloor = true })
    for _, q in ipairs(quads) do
      for k = 1, 4 do
        local c = q[k]
        c[1], c[2], c[3] = c[1] * 2, c[2] * 2, c[3] * 2
      end
    end
    quads = spread(model, quads)
  else
    voxelsOf(model)
    quads = spread(model, MagicaVoxel.sliceQuads(model, Voxel3D.FACE_SHADE, model.slices,
                                                 VoxAssets.ATLAS_W, atlasHeight(),
                                                 { skipFloor = true }))
  end
  caches[tier] = { rev = layoutRev, quads = quads }
  if tier == "full" then model.quadsCache = caches[tier] end
  touch(model)
  return quads, model
end

function VoxAssets.revision()
  local period = "day"
  local okDayNight, DayNight = pcall(V.require, "DayNight")
  if okDayNight and DayNight and DayNight.voxelPeriod then
    local okPeriod, current = pcall(DayNight.voxelPeriod)
    if okPeriod and (current == "day" or current == "night") then
      period = current
    end
  end
  if revision and revisionPeriod == period then return revision end
  local names, seen = {}, {}
  local function add(n)
    if type(n) ~= "string" or n == "" then return end
    n = n:gsub("%.vox$", "")
    if not seen[n] then
      seen[n] = true
      names[#names + 1] = n
    end
  end
  local ok, prof = pcall(V.data, "voxel_heights")
  if ok and type(prof) == "table" then
    for _, n in pairs(prof.vox or {}) do add(n) end
    for _, n in pairs(prof.sprites or {}) do add(n) end
    for _, list in pairs(prof.buildings or {}) do
      if type(list) == "table" then
        for _, t in ipairs(list) do add(t.vox) end
      end
    end
    for _, entry in pairs(prof.tilesets or {}) do
      local fenceVox = entry and entry.fence_vox
      if type(fenceVox) == "table" then
        add(fenceVox.vertical)
        add(fenceVox.horizontal)
      end
      for _, n in pairs(entry and entry.cylinder_vox or {}) do add(n) end
      for _, n in pairs(entry and entry.canopy_vox or {}) do add(n) end
    end
  end
  for name in pairs(models) do add(name) end
  table.sort(names)
  local hash = 17
  local byte = string.byte
  for _, name in ipairs(names) do
    hash = (hash * 31 + #name) % 2147483647
    local buf = readFile(name)
    if buf then
      hash = (hash * 31 + #buf) % 2147483647
      for i = 1, #buf, 64 do
        local b = { byte(buf, i, i + 63) }
        for k = 1, #b do
          hash = (hash * 31 + b[k]) % 2147483647
        end
      end
    end
  end
  local selected = {}
  if ok and type(prof) == "table" then
    for _, entry in pairs(prof.tilesets or {}) do
      local canopy = entry and entry.canopy_vox
      local chosen = type(canopy) == "table" and canopy[period] or nil
      if type(chosen) == "string" and chosen ~= "" then
        selected[#selected + 1] = chosen:gsub("%.vox$", "")
      end
    end
  end
  table.sort(selected)
  for _, name in ipairs(selected) do
    hash = (hash * 31 + #name) % 2147483647
    for i = 1, #name do
      hash = (hash * 31 + name:byte(i)) % 2147483647
    end
  end
  revision = tostring(hash)
  revisionPeriod = period
  return revision
end

function VoxAssets.paletteRows()
  return math.max(1, #palettes)
end

local function remember(key, img)
  if not key then
    texture = img
    return
  end
  coloredTextures[key] = img
  textureKeys[#textureKeys + 1] = key
  while #textureKeys > VoxAssets.TEXTURE_KEEP do
    coloredTextures[table.remove(textureKeys, 1)] = nil
  end
end

function VoxAssets.texture(colors)
  local key = textureKey(colors)
  if key then
    local cached = coloredTextures[key]
    if cached ~= nil then return cached or nil end
  elseif texture then
    return texture ~= false and texture or nil
  end
  VoxAssets.claimProfileRows()
  if #loadOrder == 0 then return nil end
  if not (love and love.image and love.image.newImageData) then return nil end
  local W, H = VoxAssets.ATLAS_W, atlasHeight()
  local ok, data = pcall(love.image.newImageData, W, H)
  if not ok or not data then return nil end
  local px = ffi and data.getFFIPointer and ffi.cast("uint8_t*", data:getFFIPointer())
  local bakedRows = {}
  for _, model in ipairs(loadOrder) do
    local row = model.row + 1
    local baked = bakedRows[row]
    if not baked then
      local rowColors = colors
      if colors and (colors.bg or colors.obj or colors.world) then
        rowColors = targetForProfile(colors, paletteProfiles[row])
      end
      local palette = palettes[row]
      baked = rowColors and remapPalette(palette, paletteShades[row], rowColors)
              or palette
      bakedRows[row] = baked
    end
    for pass = 1, 2 do
    local texels = pass == 1 and model.texels or model.extraTexels or {}
    for t = 1, #texels do
      local packed = texels[t]
      local ci = packed % 256
      local o = (packed - ci) / 256
      local c = baked[ci] or { 0, 0, 0, 1 }
      local r, g, b, a = c[1] or 0, c[2] or 0, c[3] or 0, c[4] or 1
      if px then
        local at = o * 4
        px[at] = math.floor(r * 255 + 0.5)
        px[at + 1] = math.floor(g * 255 + 0.5)
        px[at + 2] = math.floor(b * 255 + 0.5)
        px[at + 3] = math.floor(a * 255 + 0.5)
      else
        pcall(data.setPixel, data, o % W, math.floor(o / W), r, g, b, a)
      end
    end
    end
  end
  if not (love.graphics and love.graphics.newImage) then
    remember(key, false)
    return nil
  end
  local okImg, img = pcall(love.graphics.newImage, data)
  if data.release then pcall(data.release, data) end
  if not okImg or not img then
    remember(key, false)
    return nil
  end
  pcall(img.setFilter, img, "nearest", "nearest")
  remember(key, img)
  return img
end

function VoxAssets.preload(names)
  for _, name in ipairs(names or {}) do
    VoxAssets.load(name)
  end
end

function VoxAssets.claimProfileRows()
  if profileClaimed then return end
  profileClaimed = true
  pcall(VoxAssets.preloadProfile)
  local names = {}
  for name, model in pairs(models) do
    if model and (VoxAssets.TREES[name] or VoxAssets.PROPS[name]) then names[#names + 1] = name end
  end
  table.sort(names)
  for _, name in ipairs(names) do ensureTiers(models[name]) end
  tiersOpen = true
end

function VoxAssets.preloadProfile()
  local names = {}
  local ok, prof = pcall(V.data, "voxel_heights")
  if ok and type(prof) == "table" then
    for _, n in pairs(prof.vox or {}) do names[#names + 1] = n end
    for _, n in pairs(prof.sprites or {}) do names[#names + 1] = n end
    for _, list in pairs(prof.buildings or {}) do
      if type(list) == "table" then
        for _, t in ipairs(list) do
          if t.vox then names[#names + 1] = t.vox end
        end
      end
    end
    for _, entry in pairs(prof.tilesets or {}) do
      local fenceVox = entry and entry.fence_vox
      if type(fenceVox) == "table" then
        if fenceVox.vertical then names[#names + 1] = fenceVox.vertical end
        if fenceVox.horizontal then names[#names + 1] = fenceVox.horizontal end
      end
      for _, n in pairs(entry and entry.cylinder_vox or {}) do
        names[#names + 1] = n
      end
      for _, n in pairs(entry and entry.canopy_vox or {}) do
        names[#names + 1] = n
      end
    end
  end
  table.sort(names)
  VoxAssets.preload(names)
end

function VoxAssets.forSprite(image)
  if spriteMap == nil then
    spriteMap = false
    local ok, prof = pcall(V.data, "voxel_heights")
    if ok and type(prof) == "table" and type(prof.sprites) == "table" then
      spriteMap = prof.sprites
    end
  end
  if not spriteMap or type(image) ~= "string" then return nil end
  local key = image:match("([^/\\]+)%.png$") or image
  return spriteMap[key]
end

function VoxAssets.spriteOrigin(name, px, pz)
  local model = VoxAssets.load(name)
  if not model then return px or 0, pz or 0 end
  return (px or 0) + 8 - (model.sx or 16) * 0.5,
         (pz or 0) + 8 - (model.sy or 16) * 0.5
end

function VoxAssets.mesh(name)
  local model = VoxAssets.load(name)
  if not model then return nil end
  local rows = layoutRev
  if model.gpuMesh ~= nil and model.gpuMeshRows == rows then
    return model.gpuMesh or nil
  end
  local quads = VoxAssets.quads(name)
  if not (quads and #quads > 0) then return nil end
  if not (Voxel3D and Voxel3D.newMesh) then return nil end
  local verts, indices, n = {}, {}, 0
  for _, q in ipairs(quads) do
    for i = 1, 4 do
      local c = q[i]
      local uv = q.uv and q.uv[i] or { 0, 0 }
      verts[#verts + 1] = { c[1], c[2], c[3], uv[1], uv[2], q.shade }
    end
    Voxel3D.pushQuad(indices, n)
    n = n + 1
  end
  local mesh = Voxel3D.newMesh(verts, indices)
  model.gpuMesh = mesh or false
  model.gpuMeshRows = rows
  return mesh
end

function VoxAssets.rotateYPoint(x, z, width, depth, rotation)
  local q = ((rotation or 0) % 4 + 4) % 4
  if q == 1 then return depth - z, x end
  if q == 2 then return width - x, depth - z end
  if q == 3 then return z, width - x end
  return x, z
end

function VoxAssets.rotateXPoint(y, z, height, depth, pitch)
  local q = ((pitch or 0) % 4 + 4) % 4
  if q == 1 then return depth - z, y end
  if q == 2 then return height - y, depth - z end
  if q == 3 then return z, height - y end
  return y, z
end

function VoxAssets.place(quads, ox, oy, oz, scale, rotation, width, depth,
                         pitch, height)
  scale = scale or 1
  ox, oy, oz = ox or 0, oy or 0, oz or 0
  local turns = ((rotation or 0) % 4 + 4) % 4
  local canRotate = turns ~= 0 and type(width) == "number"
                    and type(depth or width) == "number"
  depth = depth or width
  local pitchTurns = ((pitch or 0) % 4 + 4) % 4
  local rotatedDepth = turns % 2 == 1 and width or depth
  local canPitch = pitchTurns ~= 0 and type(height) == "number"
                   and type(rotatedDepth) == "number"
  local n = quads and #quads or 0
  local out = {}
  if scale == 1 then
    for i = 1, n do
      local q = quads[i]
      local dst = { uv = q.uv, shade = q.shade, own = true }
      for k = 1, 4 do
        local c = q[k]
        local x, y, z = c[1], c[2], c[3]
        if canRotate then
          x, z = VoxAssets.rotateYPoint(x, z, width, depth, turns)
        end
        if canPitch then
          y, z = VoxAssets.rotateXPoint(y, z, height, rotatedDepth, pitchTurns)
        end
        dst[k] = { ox + x, oy + y, oz + z }
      end
      out[i] = dst
    end
    return out
  end
  for i = 1, n do
    local q = quads[i]
    local dst = { uv = q.uv, shade = q.shade, own = true }
    for k = 1, 4 do
      local c = q[k]
      local x, y, z = c[1], c[2], c[3]
      if canRotate then
        x, z = VoxAssets.rotateYPoint(x, z, width, depth, turns)
      end
      if canPitch then
        y, z = VoxAssets.rotateXPoint(y, z, height, rotatedDepth, pitchTurns)
      end
      dst[k] = { ox + x * scale, oy + y * scale, oz + z * scale }
    end
    out[i] = dst
  end
  return out
end

local cornerUV = { {}, {}, {}, {} }

function VoxAssets.placeInto(sink, quads, ox, oy, oz, scale, rotation, width,
                             depth, pitch, height)
  scale = scale or 1
  ox, oy, oz = ox or 0, oy or 0, oz or 0
  local turns = ((rotation or 0) % 4 + 4) % 4
  local canRotate = turns ~= 0 and type(width) == "number"
                    and type(depth or width) == "number"
  depth = depth or width
  local pitchTurns = ((pitch or 0) % 4 + 4) % 4
  local rotatedDepth = turns % 2 == 1 and width or depth
  local canPitch = pitchTurns ~= 0 and type(height) == "number"
                   and type(rotatedDepth) == "number"
  local n = quads and #quads or 0
  local pushRaw = sink.pushRaw
  if scale == 1 and not canRotate and not canPitch then
    for i = 1, n do
      local q = quads[i]
      local uv = q.uv
      if not uv then
        for k = 1, 4 do cornerUV[k][1], cornerUV[k][2] = q.u, q.v end
        uv = cornerUV
      end
      local c1, c2, c3, c4 = q[1], q[2], q[3], q[4]
      local t1, t2, t3, t4 = uv[1], uv[2], uv[3], uv[4]
      local sh = q.shade
      local s1, s2, s3, s4 = sh, sh, sh, sh
      if type(sh) == "table" then s1, s2, s3, s4 = sh[1], sh[2], sh[3], sh[4] end
      pushRaw(ox + c1[1], oy + c1[2], oz + c1[3], ox + c2[1], oy + c2[2], oz + c2[3],
              ox + c3[1], oy + c3[2], oz + c3[3], ox + c4[1], oy + c4[2], oz + c4[3],
              t1[1], t1[2], t2[1], t2[2], t3[1], t3[2], t4[1], t4[2], s1, s2, s3, s4)
    end
    return n
  end
  local rotY, rotX = VoxAssets.rotateYPoint, VoxAssets.rotateXPoint
  local p = { {}, {}, {}, {} }
  for i = 1, n do
    local q = quads[i]
    for k = 1, 4 do
      local c = q[k]
      local x, y, z = c[1], c[2], c[3]
      if canRotate then x, z = rotY(x, z, width, depth, turns) end
      if canPitch then y, z = rotX(y, z, height, rotatedDepth, pitchTurns) end
      local d = p[k]
      if scale == 1 then
        d[1], d[2], d[3] = ox + x, oy + y, oz + z
      else
        d[1], d[2], d[3] = ox + x * scale, oy + y * scale, oz + z * scale
      end
    end
    local uv = q.uv
    if not uv then
      for k = 1, 4 do cornerUV[k][1], cornerUV[k][2] = q.u, q.v end
      uv = cornerUV
    end
    sink.pushCorners(p[1][1], p[1][2], p[1][3], p[2][1], p[2][2], p[2][3],
                     p[3][1], p[3][2], p[3][3], p[4][1], p[4][2], p[4][3], uv, q.shade)
  end
  return n
end

function VoxAssets._resetForTests()
  models, palettes, paletteIndex = {}, {}, {}
  paletteUses, paletteShades, coloredTextures = {}, {}, {}
  paletteProfiles = {}
  texture, revision, revisionPeriod, spriteMap = false, nil, nil, nil
  profileClaimed, tiersOpen = false, false
  heavyCost, heavyTick = 0, 0
  loadOrder, textureKeys = {}, {}
  shelfX, shelfY, shelfH, layoutRev = 0, 0, 0, 0
end

function VoxAssets.atlasSize()
  return VoxAssets.ATLAS_W, atlasHeight()
end

return VoxAssets
