local V = ...

local ChunkMesher = V.require("ChunkMesher")
local MeshCache = V.require("MeshCache")
local MeshPrefetchPolicy = V.require("MeshPrefetchPolicy")
local WorkerPool = V.require("WorkerPool")
local VoxelState = V.require("VoxelState")

local CacheFeature = {}

CacheFeature.WARM_INTERVAL = 0.05
CacheFeature.FLUSH_INTERVAL = 10
CacheFeature.WARM_FILL = 0.75

local function mapOwner(gen)
  local name = gen == 2 and "src.world.gen2.Map" or "src.world.Map"
  local ok, Map = pcall(require, name)
  return ok and type(Map) == "table" and Map.new and Map or nil
end

local function generation()
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  return ok and GameVersion and GameVersion.generation
         and tonumber(GameVersion.generation()) or 1
end

function CacheFeature.loader()
  return function(id)
    local _, _, maps, tilesets = ChunkMesher.liveData()
    local def = maps and maps[id]
    local tileset = def and tilesets and tilesets[def.tileset]
    if not (def and tileset) then return nil end
    local Map = mapOwner(generation())
    if not Map then return nil end
    return Map.new(def, tileset)
  end
end

function CacheFeature.new(ctx)
  ctx = ctx or {}
  local feature = {}
  local order, cursor = nil, 1
  local lastMap = nil
  local warmClock, flushClock = 0, 0
  local loader = CacheFeature.loader()

  local function mapIds()
    local _, _, maps = ChunkMesher.liveData()
    local ids = {}
    for id, def in pairs(maps or {}) do
      if type(def) == "table" and def.width and def.height then ids[#ids + 1] = id end
    end
    table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
    return ids
  end

  local function currentMap(game)
    local world = game and (game.world or game.overworld)
    return world and world.map
  end

  function feature.ready()
    order, cursor, lastMap = nil, 1, nil
  end

  function feature.tick(dt, game, covered)
    if not MeshCache.available() then return end
    dt = tonumber(dt) or 0
    local map = currentMap(game)
    if map and map.id ~= lastMap and not VoxelState.loading then
      lastMap = map.id
      local _, _, maps = ChunkMesher.liveData()
      for _, id in ipairs(MeshPrefetchPolicy.warpTargets(map.def, maps)) do
        ChunkMesher.warm(id, loader, MeshPrefetchPolicy.WARP)
      end
    end
    flushClock = flushClock + dt
    if flushClock >= CacheFeature.FLUSH_INTERVAL then
      flushClock = 0
      MeshCache.flush()
    end
    if not ChunkMesher.threaded() then return end
    warmClock = warmClock + dt
    if warmClock < CacheFeature.WARM_INTERVAL then return end
    warmClock = 0
    if covered or VoxelState.loading or ChunkMesher.pending() > 0 then return end
    local slots = math.max(1, WorkerPool.workerCount() - 1)
    if ChunkMesher.warmPending() > slots then return end
    if WorkerPool.constrained() and not ctx.warmAll then return end
    if MeshCache.bytes() >= MeshCache.budget() * CacheFeature.WARM_FILL then return end
    order = order or mapIds()
    while cursor <= #order do
      local id = order[cursor]
      cursor = cursor + 1
      if ChunkMesher.warm(id, loader, MeshPrefetchPolicy.WARM) then return end
    end
  end

  function feature.progress()
    return math.min(cursor - 1, order and #order or 0), order and #order or 0
  end

  return feature
end

return CacheFeature
