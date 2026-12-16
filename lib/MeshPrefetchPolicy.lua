local MeshPrefetchPolicy = {
  CURRENT_BODY = 400,
  DIRECT = 300,
  CURRENT_RING = 200,
  DISTANT = 100,
  WARP = 50,
  WARM = 0,
  WARP_FIRST = 350,
}

function MeshPrefetchPolicy.neighborPriorities(map, neighbors)
  local direct = {}
  local def = map and (map.def or map) or {}
  for _, connection in pairs(def.connections or {}) do
    if connection and connection.map then direct[connection.map] = true end
  end

  local priorities = {}
  for i, neighbor in ipairs(neighbors or {}) do
    local neighborMap = neighbor and neighbor.map
    local id = neighborMap and neighborMap.id or neighbor and neighbor.id
    priorities[i] = direct[id] and MeshPrefetchPolicy.DIRECT
                    or MeshPrefetchPolicy.DISTANT
  end
  return priorities
end

local function engine(name)
  local ok, mod = pcall(require, name)
  return ok and type(mod) == "table" and mod or nil
end

local function neighbourFn(gen)
  if gen == 2 then
    local World = engine("src.world.gen2.World")
    return World and World.computeNeighbors
  end
  local Overworld = engine("src.world.OverworldController")
  return Overworld and Overworld.computeNeighbors
end

function MeshPrefetchPolicy.score(job, constrained)
  if not job.warm then
    return job.priority + (job.urgent and 1000 or 0)
  end
  if constrained and job.priority >= MeshPrefetchPolicy.WARP then
    return MeshPrefetchPolicy.WARP_FIRST
  end
  return job.priority - 10000
end

function MeshPrefetchPolicy.sortMasks(masks)
  local out = {}
  for i, m in ipairs(masks or {}) do out[i] = { m[1], m[2], m[3], m[4] } end
  table.sort(out, function(a, b)
    for k = 1, 4 do
      if a[k] ~= b[k] then return a[k] < b[k] end
    end
    return false
  end)
  return out
end

function MeshPrefetchPolicy.masks(maps, id, gen)
  local fn = neighbourFn(gen)
  if not (fn and maps and maps[id]) then return nil end
  local ok, list = pcall(fn, maps, id, 2)
  if not ok or type(list) ~= "table" then return nil end
  local out = {}
  for _, n in ipairs(list) do
    local def = maps[n.id] or (n.map and n.map.def)
    if def and def.width and def.height then
      out[#out + 1] = { n.ox, n.oy, n.ox + def.width * 32, n.oy + def.height * 32 }
    end
  end
  return MeshPrefetchPolicy.sortMasks(out)
end

function MeshPrefetchPolicy.warpTargets(def, maps)
  local out, seen = {}, {}
  for _, w in ipairs(def and def.warps or {}) do
    local id = w.map or w.dest or w.destMap or w.mapId
    if type(id) == "string" and id ~= def.id and not seen[id]
       and (not maps or maps[id]) then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  return out
end

return MeshPrefetchPolicy
