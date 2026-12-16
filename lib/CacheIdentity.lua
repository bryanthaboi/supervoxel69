local V = ...

local GeometrySnapshot = V.require("GeometrySnapshot")

local CacheIdentity = {}

CacheIdentity.SOURCES = {
  "lib/GeometryBuilder.lua", "lib/GeometryStream.lua", "lib/GeometryProfile.lua",
  "lib/ShipPorts.lua", "lib/Structures.lua", "lib/Buildings.lua", "lib/TileShape.lua",
  "lib/VoxAssets.lua", "lib/MagicaVoxel.lua", "lib/VegetationBuilder.lua",
  "lib/BookcaseBuilder.lua", "lib/StairBuilder.lua", "lib/StructureMatcher.lua",
  "lib/GridKey.lua", "workers/geometry_worker.lua", "data/voxel_heights.lua",
}

local function md5(value)
  return love.data.encode("string", "hex", love.data.hash("md5", value))
end
CacheIdentity.md5 = md5

CacheIdentity.VOX_DIR = "assets/vox/"

function CacheIdentity.voxNames(profile)
  if profile == nil then
    local ok, prof = pcall(V.data, "voxel_heights")
    profile = ok and prof or {}
  end
  local names, seen, visited = {}, {}, {}
  local function walk(value)
    local t = type(value)
    if t == "string" then
      local n = value:gsub("%.vox$", "")
      if n ~= "" and #n <= 64 and n:match("^[%w_%-]+$") and not seen[n] then
        seen[n] = true
        names[#names + 1] = n
      end
    elseif t == "table" and not visited[value] then
      visited[value] = true
      for _, v in pairs(value) do walk(v) end
    end
  end
  walk(profile)
  table.sort(names)
  return names
end

function CacheIdentity.new(ctx)
  ctx = ctx or {}
  local read = ctx.read or V.read
  local revisions = {}
  local pixelHashes = setmetatable({}, { __mode = "k" })
  local service = {}

  function service.revision(period)
    period = period or "day"
    if revisions[period] then return revisions[period] end
    local parts = { tostring(ctx.format or 0) }
    for _, rel in ipairs(CacheIdentity.SOURCES) do
      local ok, src = pcall(read, rel)
      parts[#parts + 1] = rel .. "=" .. ((ok and type(src) == "string") and md5(src) or "-")
    end
    for _, name in ipairs(CacheIdentity.voxNames(ctx.profile)) do
      local ok, buf = pcall(read, CacheIdentity.VOX_DIR .. name .. ".vox")
      if ok and type(buf) == "string" and #buf > 0 then
        parts[#parts + 1] = name .. "=" .. md5(buf)
      end
    end
    local okV, VoxAssets = pcall(V.require, "VoxAssets")
    if okV and VoxAssets and VoxAssets.revision then
      local okR, rev = pcall(VoxAssets.revision)
      parts[#parts + 1] = "vox=" .. tostring(okR and rev or "-")
    end
    revisions[period] = md5(table.concat(parts, "|"))
    return revisions[period]
  end

  function service.pixelHash(pixels)
    if not pixels then return "-" end
    local hit = pixelHashes[pixels]
    if hit then return hit end
    local ok, hash = pcall(love.data.hash, "md5", pixels)
    hit = ok and love.data.encode("string", "hex", hash) or "-"
    pixelHashes[pixels] = hit
    return hit
  end

  function service.key(snapshot, params, pixels)
    local derived = snapshot.derived or {}
    local version = derived.version
    derived.version = nil
    local body = GeometrySnapshot.canonical({
      map = snapshot.map, tileset = snapshot.tileset, derived = derived,
      params = params or {},
    })
    derived.version = version
    return md5(service.revision(params and params.period) .. "|"
               .. service.pixelHash(pixels) .. "|" .. body)
  end

  function service.reset()
    revisions = {}
  end

  return service
end

return CacheIdentity
