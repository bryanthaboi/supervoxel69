local V = ...

local Assets = require("src.render.Assets")
local Structures = V.require("Structures")
local TileShape = V.require("TileShape")
local VoxAssets = V.require("VoxAssets")
local Voxel3D = V.require("Voxel3D")
local Budget = V.require("BuildBudget")
local MeshCache = V.require("MeshCache")
local MeshRuntime = V.require("MeshRuntime")
local GeometryBuilder = V.require("GeometryBuilder")
local GeometryProfile = V.require("GeometryProfile")
local GeometrySnapshot = V.require("GeometrySnapshot")
local MeshPrefetchPolicy = V.require("MeshPrefetchPolicy")
local WorkerPool = V.require("WorkerPool")

local ChunkMesher = {}

ChunkMesher.URGENT_SLICE = 0.010
ChunkMesher.IDLE_SLICE = 0.004
ChunkMesher.COVERED_SLICE = 0.040
ChunkMesher.PIXEL_CACHE = 6
ChunkMesher.PAGED = false
ChunkMesher.CANCEL_BEFORE = 0.7
ChunkMesher.RETRIES = 3
ChunkMesher.RETRY_DELAY = 0.1

local entries = {}
local jobs = {}
local mapRefs = setmetatable({}, { __mode = "v" })
local applyQueue = {}
local gens = {}
local prevLive = {}
local border = GeometryBuilder.DEFAULT_BORDER
local builtAnything = false
local syncJob = nil
local counters = { built = 0, cached = 0, failed = 0, warmed = 0, lastMs = 0, cancelled = 0 }
local keyMemo = {}
local memoEpoch = 0
local modelMiss = {}
local modelSource = nil
local pendingModels, pendingOrder = {}, {}
ChunkMesher.MODEL_WRITES_PER_PUMP = 1

local clock = (love and love.timer and love.timer.getTime) or os.clock

local function slotFor(variant)
  if variant == "body" or variant == "ring" then return variant end
  return variant and "body" or "ring"
end

local function waterSlot(slot)
  return slot .. "Water"
end

local function entry(id)
  local e = entries[id]
  if not e then
    e = {}
    entries[id] = e
    builtAnything = true
  end
  return e
end

local function bump(id)
  gens[id] = (gens[id] or 0) + 1
  return gens[id]
end

local pixelCache, pixelOrder = {}, {}

local function pixelsFor(map)
  local path = map.tileset and map.tileset.image
  if not path then return nil end
  local hit = pixelCache[path]
  if hit ~= nil then return hit or nil end
  local ok, data = pcall(Assets.imageData, path)
  data = (ok and data and data.getPixel) and data or false
  pixelCache[path] = data
  pixelOrder[#pixelOrder + 1] = path
  while #pixelOrder > ChunkMesher.PIXEL_CACHE do
    local old = table.remove(pixelOrder, 1)
    local d = pixelCache[old]
    if d and d.release then pcall(d.release, d) end
    pixelCache[old] = nil
  end
  return data or nil
end

local function generation()
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  return ok and GameVersion and GameVersion.generation
         and tonumber(GameVersion.generation()) or 1
end

local function liveData()
  local ok, RuntimeHooks = pcall(V.require, "RuntimeHooks")
  local game = ok and RuntimeHooks and RuntimeHooks.liveGame and RuntimeHooks.liveGame()
  if not game and generation() == 1 then
    local okG, Game = pcall(require, "src.core.Game")
    game = okG and Game or nil
  end
  local world = game and (game.world or game.overworld)
  local maps = (world and world.maps) or (game and game.data
               and (game.data.gen2Maps or game.data.maps))
  local tilesets = (world and world.tilesets) or (game and game.data
                   and (game.data.gen2Tilesets or game.data.tilesets))
  return game, world, maps, tilesets
end
ChunkMesher.liveData = liveData

ChunkMesher.MODULE = "gen3/Mesher"

if V.generation == 3 then
  pcall(function()
    if MeshCache.available() then MeshCache.treeHash(MeshCache.moduleDirs(ChunkMesher.MODULE)) end
  end)
end

local function period()
  local ok, DayNight = pcall(V.require, "DayNight")
  if ok and DayNight and DayNight.voxelPeriod then
    local okP, value = pcall(DayNight.voxelPeriod)
    if okP and (value == "day" or value == "night") then return value end
  end
  return "day"
end

local function finishSlots(e)
  for _, slot in ipairs(MeshRuntime.SLOTS) do
    if e[slot] == nil then e[slot] = false end
  end
  e.figures = e.figures or {}
  e.built = true
  e.terminal, e.error = nil, nil
  e.stale = nil
end

local function commitStaged(job, st)
  local e = entry(job.id)
  if MeshRuntime.commit(e, st) == false then return false end
  finishSlots(e)
  local counter = job.source == "cache" and "cached" or "built"
  counters[counter] = counters[counter] + 1
  if job.borderColor then e.borderColor = job.borderColor end
  return true
end

local function queue(map, id, loader, priority, urgent, warm)
  if entries[id] and entries[id].terminal then return nil end
  local job = jobs[id]
  if job then
    if map then job.map = map end
    if loader then job.loader = job.loader or loader end
    if priority and priority > job.priority then job.priority = priority end
    if urgent then job.urgent = true end
    if not warm then job.warm = false end
    return job
  end
  job = { id = id, map = map, loader = loader, priority = priority or 0,
          urgent = urgent or false, warm = warm or false,
          gen = gens[id] or 0, state = "queued", queuedAt = clock() }
  jobs[id] = job
  return job
end

function ChunkMesher.request(map, bodyOnly, _masks, urgent, force, priority)
  if not (map and map.id) then return nil end
  mapRefs[map.id] = map
  local slot = slotFor(bodyOnly)
  if force then ChunkMesher.refresh(map.id) end
  local e = entries[map.id]
  if e and e.built and not e.stale then return e[slot] or nil end
  queue(map, map.id, nil, priority or (urgent and 1 or 0), urgent, false)
  return e and e[slot] or nil
end

function ChunkMesher.requestMapId(mapId, bodyOnly, _masks, urgent, force, loader)
  local slot = slotFor(bodyOnly)
  if force then ChunkMesher.refresh(mapId) end
  local e = entries[mapId]
  if e and e.built and not e.stale then return e[slot] or nil end
  queue(nil, mapId, loader, urgent and 1 or 0, urgent, false)
  return e and e[slot] or nil
end

function ChunkMesher.warm(mapId, loader, priority)
  if entries[mapId] and (entries[mapId].built or entries[mapId].terminal) then return false end
  if jobs[mapId] then return false end
  queue(nil, mapId, loader, priority or MeshPrefetchPolicy.WARM, false, true)
  return true
end

function ChunkMesher.pending()
  local n = 0
  for _, job in pairs(jobs) do
    if not job.warm then n = n + 1 end
  end
  return n
end

function ChunkMesher.warmPending()
  local n = 0
  for _, job in pairs(jobs) do
    if job.warm then n = n + 1 end
  end
  return n
end

function ChunkMesher.jobPending(mapId)
  return jobs[mapId] ~= nil
end

function ChunkMesher.progress(mapId)
  local job = jobs[mapId]
  if not job then
    local e = entries[mapId]
    return (e and e.built and not e.stale) and 1 or 0
  end
  local f = 0
  if job.state == "flight" then
    f = 0.05 + 0.45 * (job.built or 0)
  elseif job.state == "applying" and job.stage then
    local st = job.stage
    local figs = st.records and st.records.figures
    local total = #MeshRuntime.SLOTS + (figs and #figs or 0)
    f = 0.5 + 0.49 * ((st.nextSlot - 1) + (st.nextFig - 1)) / total
  end
  local shown = job.shown or 0
  if f < shown then return shown end
  job.shown = f
  return f
end

function ChunkMesher.jobStatus(mapId)
  local job = jobs[mapId]
  if job then return "pending" end
  local e = entries[mapId]
  if e and e.terminal then return "failed", e.error end
  return e and e.built and not e.stale and "complete" or nil
end

local function eligible(job)
  return job.state == "queued" and (not job.retryAt or clock() >= job.retryAt)
end

local function pick()
  local best, bestScore = nil, -math.huge
  local constrained = WorkerPool.constrained()
  for _, job in pairs(jobs) do
    if eligible(job) then
      local score = MeshPrefetchPolicy.score(job, constrained)
      if score > bestScore or (score == bestScore and best
                               and job.queuedAt < best.queuedAt) then
        best, bestScore = job, score
      end
    end
  end
  return best
end

local function resolveMap(job)
  local map = job.map
  if not map and job.loader then
    local ok, loaded = pcall(job.loader, job.id)
    map = ok and loaded or nil
  end
  return map
end

local function prepare(job, map)
  if map.voxelSource then return map.voxelSource.prepare(map, job) end
  local pixels = pixelsFor(map)
  local snapshot = GeometrySnapshot.fromMap(map)
  if V.generation == 1 and not map.tileset.trueColor then
    local aliases = require("src.render.PaletteFX").TILE_ALIASES
    for _, al in ipairs(aliases and aliases[map.id] or {}) do
      local block = snapshot.tileset.blocks[al.block + 1]
      for cell in pairs(al.cells) do
        if block and block[cell + 1] == al.tile then block[cell + 1] = al.alias end
      end
    end
  end
  local _, _, maps = liveData()
  local masks = MeshPrefetchPolicy.masks(maps, map.id, snapshot.derived.gen) or {}
  local profile = GeometryProfile.capture(Structures)
  local params = {
    border = border, masks = masks, period = period(), profile = profile,
    faceShade = Voxel3D.FACE_SHADE, faceCorners = Voxel3D.FACE_CORNERS,
  }
  local key = not job.install and MeshCache.available() and MeshCache.key(snapshot, params, pixels) or nil
  if not job.warm then
    local colourPixels = map.renderer and map.renderer.atlasData or pixels
    job.borderColor = GeometrySnapshot.borderColor(map, colourPixels,
                                                   snapshot.derived.borderFill)
  end
  return {
    mapId = map.id, key = key, snapshot = snapshot, pixels = pixels,
    masks = masks, border = border, period = params.period, profile = profile,
    faceShade = Voxel3D.FACE_SHADE, faceCorners = Voxel3D.FACE_CORNERS,
    warm = job.warm, trimKB = WorkerPool.constrained() and 16384 or 32768,
    modelQuads = WorkerPool.constrained() and 16384 or 49152,
    paged = ChunkMesher.PAGED,
  }
end

ChunkMesher.prepare = prepare

local function modelPack(map, pixels)
  local md5 = V.require("CacheIdentity").md5
  if modelSource == nil then
    local src = V.read("lib/Buildings.lua")
    modelSource = type(src) == "string" and md5(src) or false
  end
  if not (modelSource and pixels) then return nil end
  local okB, bodies = pcall(V.require("Buildings").modelBodies, map)
  if not okB then return nil end
  local salt = modelSource .. "|" .. MeshCache.identity.pixelHash(pixels)
  local models = {}
  for _, body in ipairs(bodies) do
    local key = md5(salt .. "|" .. body)
    if not modelMiss[key] then
      local blob = pendingModels[key] or (MeshCache.has(key) and MeshCache.read(key)) or nil
      if blob then models[key] = blob else modelMiss[key] = true end
    end
  end
  return salt, models
end

local function dropJob(job)
  if jobs[job.id] == job then jobs[job.id] = nil end
end

local function failJob(job, err)
  counters.failed = counters.failed + 1
  if job.stage then MeshRuntime.discard(job.stage) end
  job.stage, job.workerGen, job.built, job.source, job.cancelled = nil, nil, nil, nil, nil
  job.failures = (job.failures or 0) + 1
  local terminal = job.failures > ChunkMesher.RETRIES
  local Diag = V.require("Diag")
  if Diag.count then
    Diag.count("mesh_failures")
    Diag.note("last_mesh_error", tostring(job.id) .. ": " .. tostring(err))
  end
  if not job.warm then
    local e = entry(job.id)
    e.built, e.stale, e.state = false, true, "failed"
    e.terminal, e.error = terminal, tostring(err)
  end
  if terminal then
    dropJob(job)
    print("[warn] voxel mesh failed for " .. tostring(job.id) .. ": " .. tostring(err))
    V.require("Diag").report("mesh", "mesh failed for " .. tostring(job.id) .. ": " .. tostring(err))
  else
    job.state = "queued"
    job.retryAt = clock() + ChunkMesher.RETRY_DELAY * 2 ^ (job.failures - 1)
  end
end

local function upload(job, budget, force)
  local ok, used, done, err = pcall(MeshRuntime.step, job.stage, budget, force)
  if not ok then
    failJob(job, used)
    return 0, true
  end
  if err then
    failJob(job, err)
  elseif done then
    if commitStaged(job, job.stage) then
      dropJob(job)
    else
      failJob(job, "incomplete upload")
    end
  end
  return used, done
end

local function cancelFlight(job)
  if job and job.state == "flight" and job.workerGen then
    WorkerPool.cancel(job.workerGen)
  end
end

local function memoSig()
  return memoEpoch .. "|" .. GeometrySnapshot.canonical({
    border = border, period = period(), profile = GeometryProfile.capture(Structures),
    faceShade = Voxel3D.FACE_SHADE, faceCorners = Voxel3D.FACE_CORNERS,
  })
end

local function memoHit(job)
  local m = keyMemo[job.id]
  if not (m and MeshCache.available()) then return false end
  if m.sig ~= memoSig() then
    keyMemo[job.id] = nil
    return false
  end
  return MeshCache.has(m.key)
end

local function preempt()
  if WorkerPool.capacity() > 0 then return end
  local want = 0
  for _, job in pairs(jobs) do
    if eligible(job) and job.urgent and not job.warm then want = want + 1 end
  end
  if want == 0 then return end
  local victims = {}
  for _, job in pairs(jobs) do
    if job.state == "flight" and job.workerGen then
      if WorkerPool.cancelling(job.workerGen) then
        want = want - 1
      elseif not job.urgent and not job.cancelled
             and (job.built or 0) < ChunkMesher.CANCEL_BEFORE then
        victims[#victims + 1] = job
      end
    end
  end
  if want <= 0 then return end
  local constrained = WorkerPool.constrained()
  table.sort(victims, function(a, b)
    return MeshPrefetchPolicy.score(a, constrained) < MeshPrefetchPolicy.score(b, constrained)
  end)
  for i = 1, math.min(want, #victims) do
    local job = victims[i]
    if WorkerPool.cancel(job.workerGen) then job.cancelled = true end
  end
end

local function warmInFlight()
  local n = 0
  for _, job in pairs(jobs) do
    if job.warm and job.state == "flight" then n = n + 1 end
  end
  return n
end

local function dispatch(covered)
  preempt()
  local warmPrepared = 0
  while WorkerPool.capacity() > 0 do
    local job = pick()
    if not job then return end
    local workers = WorkerPool.workerCount()
    if job.warm and workers > 1 and warmInFlight() >= workers - 1 then return end
    local map = nil
    if V.full and V.full.ready and not job.warm then
      map = resolveMap(job)
      if map then
        local cmd = V.full.lookup(map)
        if cmd then
          job.submitGen = gens[job.id] or 0
          job.workerGen = assert(WorkerPool.submit(cmd))
          job.state, job.map = "flight", map
          map = nil
        else
          job.dynamic = true
        end
      else
        failJob(job, "map unavailable")
      end
    elseif job.warm and memoHit(job) then
      dropJob(job)
    elseif job.warm and not covered and warmPrepared >= 1 then
      return
    else
      map = resolveMap(job)
      if not map then failJob(job, "map unavailable") end
    end
    if map then
      if job.warm then warmPrepared = warmPrepared + 1 end
      local sig = job.warm and memoSig() or nil
      local okPrep, cmd = pcall(prepare, job, map)
      okPrep = okPrep and type(cmd) == "table"
      local pending = false
      if okPrep and cmd.module then
        local okKey, key, why = pcall(function()
          if not MeshCache.available() then return nil end
          return MeshCache.moduleKey(cmd)
        end)
        cmd.key = okKey and key or nil
        pending = okKey and why == "pending"
      end
      if okPrep and sig and cmd.key and not cmd.module then
        keyMemo[job.id] = { key = cmd.key, sig = sig }
      end
      if pending then
        return
      elseif not okPrep then
        failJob(job, cmd or "prepare failed")
      elseif job.warm and cmd.key and MeshCache.has(cmd.key) then
        dropJob(job)
      else
        if cmd.key then
          cmd.cached = not job.warm and MeshCache.read(cmd.key) or nil
          cmd.wantBlob = cmd.cached == nil
        end
        if not cmd.module and not cmd.cached and MeshCache.available() then
          local okM, salt, models = pcall(modelPack, map, cmd.pixels)
          if okM and salt then cmd.modelSalt, cmd.models = salt, models end
        end
        job.submitGen = gens[job.id] or 0
        job.key = cmd.key
        local workerGen = WorkerPool.submit(cmd)
        if not workerGen then return end
        job.submittedWarm = cmd.warm
        job.workerGen = workerGen
        job.state = "flight"
        if not job.warm then job.map = map end
      end
    end
  end
end

local function releaseRecords(records)
  if not records then return end
  local GeometryStream = V.require("GeometryStream")
  GeometryStream.releaseRecords(records)
end

ChunkMesher.UPLOAD_BYTES = 2 * 1024 * 1024
ChunkMesher.COVERED_UPLOAD_BYTES = 8 * 1024 * 1024

local function handleResult(res)
  if res.kind == "heap" then return end
  if res.kind == "progress" then
    local job = jobs[res.mapId]
    if job and job.workerGen == res.job and (res.f or 0) > (job.built or 0) then
      job.built = res.f
    end
    return
  end
  if res.kind == "cancelled" then
    counters.cancelled = counters.cancelled + 1
    local job = jobs[res.mapId]
    if job and job.workerGen == res.gen and job.state == "flight" then
      job.state = "queued"
      job.built = nil
    end
    return
  end
  if res.blob and res.key then
    if res.model then
      if not pendingModels[res.key] then pendingOrder[#pendingOrder + 1] = res.key end
      pendingModels[res.key] = res.blob
    else
      MeshCache.write(res.key, res.blob)
    end
    modelMiss[res.key] = nil
  end
  if res.kind == "blob" then return end
  local job = jobs[res.mapId]
  if not job or job.workerGen ~= res.gen then
    releaseRecords(res.records)
    return
  end
  if (gens[job.id] or 0) ~= job.submitGen then
    releaseRecords(res.records)
    job.state = "queued"
    return
  end
  counters.lastMs = res.ms or 0
  if res.kind == "error" then
    releaseRecords(res.records)
    failJob(job, res.error or "worker error")
    return
  end
  if not res.records then
    if not job.warm and not job.submittedWarm then
      failJob(job, "worker returned no records")
      return
    end
    counters.warmed = counters.warmed + 1
    if job.warm then dropJob(job) else job.state = "queued" end
    return
  end
  if job.warm then
    counters.warmed = counters.warmed + 1
    dropJob(job)
    releaseRecords(res.records)
    return
  end
  job.source = res.source
  job.state = "applying"
  job.built = 1
  job.stage = MeshRuntime.stage(res.records)
  applyQueue[#applyQueue + 1] = { job = job, st = job.stage, gen = gens[job.id] or 0 }
end

local function flushModels(limit)
  local n = 0
  while n < limit and pendingOrder[1] do
    local key = table.remove(pendingOrder, 1)
    local blob = pendingModels[key]
    pendingModels[key] = nil
    if blob then MeshCache.write(key, blob) end
    n = n + 1
  end
end

ChunkMesher.pendingModelWrites = function() return #pendingOrder end

local function drainApplies(covered)
  local budget = covered and ChunkMesher.COVERED_UPLOAD_BYTES or ChunkMesher.UPLOAD_BYTES
  local spent = 0
  while applyQueue[1] and spent < budget do
    local item = applyQueue[1]
    local job = item.job
    if jobs[job.id] == job and (gens[job.id] or 0) == item.gen then
      local used, done = upload(job, budget - spent, spent == 0)
      spent = spent + used
      if not done then return end
      table.remove(applyQueue, 1)
    else
      table.remove(applyQueue, 1)
      MeshRuntime.discard(item.st)
      if jobs[job.id] == job then
        job.stage = nil
        job.state = "queued"
      end
    end
  end
end

local function syncBuild(job)
  local map = resolveMap(job)
  if not map then return nil end
  job.map = map
  if map.voxelSource then return map.voxelSource.buildSync(map, job) end
  local _, _, maps = liveData()
  local masks = MeshPrefetchPolicy.masks(maps, map.id, generation()) or {}
  local colourPixels = map.renderer and map.renderer.atlasData or pixelsFor(map)
  local okD, derived = pcall(GeometrySnapshot.derived, map)
  job.borderColor = GeometrySnapshot.borderColor(map, colourPixels,
                                                 okD and derived.borderFill or nil)
  local budget = VoxAssets.BUDGET
  VoxAssets.setBudget(math.huge)
  local ok, records = pcall(GeometryBuilder.buildRecords, map, masks, border, function(f)
    if f > (job.built or 0) then job.built = f end
  end)
  VoxAssets.setBudget(budget)
  if not ok then error(records, 0) end
  return records
end

local function stepSync(covered, unbounded)
  local job = syncJob
  if not job then
    job = pick()
    while job and job.warm do
      dropJob(job)
      job = pick()
    end
    if not job then return end
    job.co = coroutine.create(syncBuild)
    job.submitGen = gens[job.id] or 0
    job.state = "flight"
    syncJob = job
  end
  local slice = covered and ChunkMesher.COVERED_SLICE
                or (job.urgent and ChunkMesher.URGENT_SLICE or ChunkMesher.IDLE_SLICE)
  if unbounded then slice = math.huge end
  Budget.begin(job.co, slice)
  local ok, records = coroutine.resume(job.co, job)
  Budget.finish()
  if ok and coroutine.status(job.co) ~= "dead" then return end
  syncJob = nil
  job.co = nil
  if jobs[job.id] ~= job then
    releaseRecords(ok and records or nil)
    return
  end
  if (gens[job.id] or 0) ~= job.submitGen then
    releaseRecords(ok and records or nil)
    job.state = "queued"
    return
  end
  if not ok or not records then
    failJob(job, records or "sync build returned no records")
    return
  end
  job.stage = MeshRuntime.stage(records)
  upload(job, math.huge, true)
end

local function threaded()
  return WorkerPool.working() or WorkerPool.start()
end

function ChunkMesher.threaded()
  return threaded()
end

function ChunkMesher.pump(covered)
  if threaded() then
    local results, lost = WorkerPool.poll()
    for _, res in ipairs(results) do
      local ok, err = pcall(handleResult, res)
      if not ok then
        print("[warn] voxel mesh apply failed: " .. tostring(err))
        V.require("Diag").report("mesh", "mesh apply failed: " .. tostring(err))
      end
    end
    for _, gen in ipairs(lost or {}) do
      for _, job in pairs(jobs) do
        if job.workerGen == gen and job.state == "flight" then failJob(job, "worker lost") end
      end
    end
    drainApplies(covered)
    flushModels(ChunkMesher.MODEL_WRITES_PER_PUMP)
    MeshCache.tick(clock())
    if WorkerPool.working() then
      dispatch(covered)
      return
    end
  end
  local deadline = clock() + (covered and ChunkMesher.COVERED_SLICE or ChunkMesher.URGENT_SLICE)
  repeat
    stepSync(covered)
  until syncJob ~= nil or clock() >= deadline or not pick()
end

function ChunkMesher.await(map)
  if not (V.full and V.full.ready) then return end
  local job = jobs[map.id]
  while job and jobs[map.id] == job and WorkerPool.working() do
    if job.failures or job.dynamic then return end
    ChunkMesher.pump(true)
    if jobs[map.id] == job and job.state == "flight" then love.timer.sleep(0.0005) end
  end
end

function ChunkMesher.get(map, bodyOnly)
  local slot = slotFor(bodyOnly)
  local mesh = ChunkMesher.request(map, bodyOnly, nil, true,
                                   false, MeshPrefetchPolicy.CURRENT_BODY)
  if mesh then return mesh end
  if threaded() then return nil end
  local job = jobs[map.id]
  if not job then return nil end
  if syncJob and syncJob ~= job then
    while syncJob do stepSync(true, true) end
  end
  while jobs[map.id] == job and (syncJob == job or eligible(job)) do
    if not syncJob then
      job.priority = math.huge
    end
    stepSync(true, true)
  end
  local e = entries[map.id]
  return e and e[slot] or nil
end

function ChunkMesher.peek(map, bodyOnly)
  local e = entries[map.id]
  return e and e[slotFor(bodyOnly)] or nil
end

function ChunkMesher.pair(map, bodyOnly)
  local e = entries[map.id]
  if not e then return nil, nil end
  local slot = slotFor(bodyOnly)
  return e[slot] or nil, e[waterSlot(slot)] or nil
end

local PROP_KINDS = { grass = true, flowers = true, vox = true }

function ChunkMesher.propSections(map, kind)
  local e = map and entries[map.id]
  if not (e and e.sections and PROP_KINDS[kind]) then return nil end
  return e.sections[kind]
end

function ChunkMesher.sections(map, bodyOnly)
  if PROP_KINDS[bodyOnly] then return ChunkMesher.propSections(map, bodyOnly), nil end
  local e = map and entries[map.id]
  local s = e and e.sections and e.sections[slotFor(bodyOnly)]
  if not s then return nil, nil end
  return s.terrain, s.water
end

function ChunkMesher.pages(map, slot)
  local e = map and entries[map.id]
  return MeshRuntime.pages(e, slot)
end

function ChunkMesher.setPaged(on)
  on = on and true or false
  ChunkMesher.PAGED = on
  local GeometryStream = V.require("GeometryStream")
  GeometryStream.PAGED = on
end

function ChunkMesher.record(map)
  return map and entries[map.id] or nil
end

function ChunkMesher.borderColor(map)
  local e = map and entries[map.id]
  local c = e and e.borderColor
  if not c then return nil end
  return c[1], c[2], c[3]
end

function ChunkMesher.borderRadius()
  return border
end

function ChunkMesher.treeTier()
  return Structures.TREE_TIER
end

local pendingGeometry
function ChunkMesher.applyPending()
  if not pendingGeometry then return end
  local pending = pendingGeometry
  pendingGeometry = nil
  ChunkMesher.setGeometry(pending[1], pending[2])
end

function ChunkMesher.setGeometry(tiles, tier)
  if V.full and V.full.editing then
    pendingGeometry = { tiles, tier }
    return false
  end
  pendingGeometry = nil
  tiles = math.max(0, math.min(GeometryBuilder.MAX_BORDER, math.floor(tonumber(tiles) or border)))
  if not GeometryProfile.TIERS[tier] then tier = Structures.TREE_TIER end
  if tiles == border and tier == Structures.TREE_TIER then return false end
  border = tiles
  if tier ~= Structures.TREE_TIER then
    Structures.TREE_TIER = tier
    VoxAssets.TIER = tier
    Structures.invalidate()
  end
  for id in pairs(entries) do ChunkMesher.refresh(id) end
  return true
end

function ChunkMesher.setBorderRadius(tiles)
  return ChunkMesher.setGeometry(tiles, Structures.TREE_TIER)
end

function ChunkMesher.setTreeTier(tier)
  return ChunkMesher.setGeometry(border, tier)
end

function ChunkMesher.seen(mapId)
  return entries[mapId] ~= nil
end

function ChunkMesher.grass(map)
  local e = entries[map.id]
  return e and e.grass or nil
end

function ChunkMesher.flowers(map)
  local e = entries[map.id]
  return e and e.flowers or nil
end

function ChunkMesher.vox(map)
  local e = entries[map.id]
  return e and e.vox or nil
end

function ChunkMesher.figures(map)
  local e = entries[map.id]
  local list = e and e.figures
  return (type(list) == "table") and list or nil
end

local function releaseEntry(id)
  local e = entries[id]
  if e then MeshRuntime.releaseEntry(e) end
  entries[id] = nil
end

function ChunkMesher.release(mapId)
  local had = entries[mapId] ~= nil
  releaseEntry(mapId)
  bump(mapId)
  cancelFlight(jobs[mapId])
  jobs[mapId] = nil
  keyMemo[mapId] = nil
  Structures.release(mapId)
  return had
end

function ChunkMesher.releaseAnalysis(mapId)
  return Structures.release(mapId)
end

function ChunkMesher.refresh(mapId)
  if not mapId then return ChunkMesher.invalidate() end
  local e = entries[mapId]
  bump(mapId)
  keyMemo[mapId] = nil
  cancelFlight(jobs[mapId])
  Structures.release(mapId)
  TileShape.touch(mapId)
  if e and e.state == "failed" then
    e.terminal, e.error, e.state = nil, nil, nil
    local retry = jobs[mapId]
    if retry then retry.failures, retry.retryAt = nil, nil end
    if mapRefs[mapId] then
      queue(mapRefs[mapId], mapId, nil, MeshPrefetchPolicy.CURRENT_BODY, true, false)
    end
    return
  end
  if not (e and e.built) then
    local job = jobs[mapId]
    if job and job.state == "queued" then job.gen = gens[mapId] end
    return
  end
  e.stale = true
  queue(mapRefs[mapId], mapId, nil, MeshPrefetchPolicy.CURRENT_BODY, true, false)
end

function ChunkMesher.demote(mapId, priority)
  local job = jobs[mapId]
  if job and job.state == "queued" then job.priority, job.urgent = priority, false end
end

function ChunkMesher.setLive(live)
  for id in pairs(entries) do
    if not live[id] and not prevLive[id] then
      releaseEntry(id)
      bump(id)
    end
  end
  for id, job in pairs(jobs) do
    if not job.warm and not live[id] and job.state == "queued" then
      jobs[id] = nil
    end
  end
  local copy = {}
  for id, on in pairs(live) do if on then copy[id] = true end end
  prevLive = copy
end

function ChunkMesher.invalidate(mapId)
  if not mapId and V.full and V.full.editing then return end
  if mapId then
    TileShape.touch(mapId)
    releaseEntry(mapId)
    bump(mapId)
    cancelFlight(jobs[mapId])
    jobs[mapId] = nil
    keyMemo[mapId] = nil
    Structures.invalidate(mapId)
    return
  end
  for id in pairs(entries) do
    releaseEntry(id)
    bump(id)
  end
  for id, job in pairs(jobs) do
    bump(id)
    cancelFlight(job)
    jobs[id] = nil
  end
  keyMemo = {}
  memoEpoch = memoEpoch + 1
  syncJob = nil
  for _, item in ipairs(applyQueue) do MeshRuntime.discard(item.st) end
  applyQueue = {}
  Structures.invalidate()
  for path, d in pairs(pixelCache) do
    if d and d.release then pcall(d.release, d) end
    pixelCache[path] = nil
  end
  pixelOrder = {}
end

function ChunkMesher.stats()
  local live = 0
  for _ in pairs(entries) do live = live + 1 end
  return { entries = live, pending = ChunkMesher.pending(),
           warmPending = ChunkMesher.warmPending(),
           threaded = WorkerPool.working(), inFlight = WorkerPool.inFlight(),
           workerHeapKB = WorkerPool.heapKB(), built = counters.built,
           cached = counters.cached, failed = counters.failed,
           warmed = counters.warmed, lastMs = counters.lastMs,
           cancelled = counters.cancelled,
           cache = MeshCache.stats() }
end

local bootAssetsHandedOff = false
Assets.register(function()
  if not bootAssetsHandedOff then
    bootAssetsHandedOff = true
    return
  end
  if not builtAnything then return end
  ChunkMesher.invalidate()
end)

function ChunkMesher._resetBootHandoffForTests()
  builtAnything = false
end

return ChunkMesher
