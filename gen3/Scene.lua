local V = ...

local Mat4 = V.require("Mat4")
local Voxel3D = V.require("Voxel3D")
local VoidBlend = V.require("VoidBlend")
local ChunkMesher = V.require("ChunkMesher")
local MeshPrefetchPolicy = V.require("MeshPrefetchPolicy")
local GeometryStream = V.require("GeometryStream")
local Voxel = V.require("VoxelState")
local VoxelScene = V.require("VoxelScene")
local Water = V.require("Water")
local DayNight = V.require("DayNight")
local WorkerPool = V.require("WorkerPool")
local Mesher = V.gen3("Mesher")
local E3ds = V.gen3("E3ds")
local Trees = V.gen3("Trees")
local ModelTex = V.gen3("ModelTex")
local Snapshot = V.gen3("Snapshot")
local Derive = V.gen3("Derive")
local Actors = V.gen3("Actors")
local Lighting = V.gen3("Lighting")
local Windows = V.gen3("Windows")
local Models = V.gen3("Models")
local Cutaway = V.gen3("Cutaway")

local Scene = {}

Scene.SETTLE = 0.4
Scene.NEIGHBOURS = 2.5
Scene.DECODE = 0.004
Scene.COVER_DECODE = 0.012
Scene.KEEP = 5
Scene.DECISIONS = 14
Scene.MEMO_MAX = 4096
Scene.VIEW_MARGIN = 32

local current = nil
local revisionHash = nil
local stats = { drawCalls = 0, vertices = 0, readyMs = 0, jobs = 0, held = 0 }
local jobs = {}
local recent = {}
local lifts = {}

local clock = (love and love.timer and love.timer.getTime) or os.clock
local floor = math.floor

local engineMods = {}
local function engine(name)
  local m = engineMods[name]
  if m then return m end
  m = Actors.module(name)
  if m then engineMods[name] = m end
  return m
end

local Structures = nil
local function treeTier()
  Structures = Structures or V.require("Structures")
  return Structures.TREE_TIER
end

local function pinned()
  local Map = engine("src.core.game3.map")
  return Map and Map.pinnedPairs or nil
end

local function md5(s)
  return love.data.encode("string", "hex", love.data.hash("md5", s))
end

function Scene.revision()
  if revisionHash then return revisionHash end
  local parts = { "gen3", tostring(Scene.DECISIONS) }
  for _, f in ipairs({ "E3ds", "Mesher", "MesherExtra", "ShipDeck", "RoomFixtures", "Trees", "Models", "Snapshot", "Derive", "Signs", "Lighting" }) do
    parts[#parts + 1] = V.read("gen3/" .. f .. ".lua") or "-"
  end
  revisionHash = md5(table.concat(parts, "|"))
  return revisionHash
end

local source = {}

local function keyOf(snap)
  snap.treeTier, snap.rse = ChunkMesher.treeTier(), Snapshot.rse()
  return md5(Scene.revision() .. "|" .. snap.hash .. "|" .. tostring(snap.treeTier) .. tostring(snap.rse))
end

function source.prepare(map)
  local snap = map.snap
  return {
    mapId = map.id, module = "gen3/Mesher", snapshot = snap, key = keyOf(snap),
    faceShade = Voxel3D.FACE_SHADE, warm = false,
    trimKB = WorkerPool.constrained() and 16384 or 32768,
    paged = ChunkMesher.PAGED,
  }
end

function source.buildSync(map, job)
  keyOf(map.snap)
  local records = Mesher.build(map.snap, {}, function(f)
    if f > (job.built or 0) then job.built = f end
  end)
  return GeometryStream.finalize(records, ChunkMesher.PAGED)
end
Scene.source = source

local function jobFor(mapId, R)
  local id = mapId .. "#" .. R
  local job = jobs[id]
  if not job then
    job = { id = id, mapId = mapId, R = R, voxelSource = source }
    jobs[id] = job
  end
  return job
end

local VoidFill = require("src.core.game3.void_fill")

local function layoutSig(def)
  local L = def and def.midLayout
  return tostring(L) .. ":" .. tostring(L and L._revision or 0) .. ":" .. tostring(treeTier())
end

local deriveSaves = 0

local function seamsArrived(job)
  local pending = job.snap and job.snap.seamPending
  if not pending or job.seenSaves == deriveSaves then return false end
  job.seenSaves = deriveSaves
  for _, key in ipairs(pending) do
    if Derive.cached(key) then return true end
  end
  return false
end

local function refreshSnap(game, job, hold, lazy)
  local def = game.data.maps[job.mapId]
  local sig = layoutSig(def)
  if job.snap and job.sig == sig and job.voidMode == VoidFill.mode
      and (hold or not seamsArrived(job)) then return true, false end
  if hold then return false, false end
  local snap
  local full = V.full
  if full and full.ready and full.selected and not full.selected[job.mapId] then
    full.ready = false
    local ok, result = pcall(Snapshot.build, game, job.mapId, job.R, lazy)
    full.ready = true
    if not ok then error(result, 0) end
    snap = result
  else
    snap = Snapshot.build(game, job.mapId, job.R, lazy)
  end
  if not snap then return false, false end
  local changed = job.snap ~= nil and job.snap.hash ~= snap.hash
  job.snap, job.sig, job.voidMode = snap, sig, VoidFill.mode
  if changed then
    if current and not current.readyAt and not current.seamless and current.byId[job.id] then
      job.deferred = true
    else
      ChunkMesher.refresh(job.id)
    end
  end
  return true, true
end

local function dataOf(job)
  local snap = job and job.snap
  if not snap then return nil end
  if job.parsedFor ~= snap.hash then
    local blob = snap.e3ds
    if not blob and snap.derive then
      local e = ChunkMesher.record(job)
      local d = e and e.decisions
      blob = d and d.e3ds
      if not blob then return nil end
      Derive.save(snap.deriveKey, blob)
      deriveSaves = deriveSaves + 1
    end
    job.parsed = blob and E3ds.parse(blob) or false
    job.parsedFor = snap.hash
  end
  return job.parsed or nil
end

local function decisionsOf(job)
  local e = ChunkMesher.record(job)
  return e and e.decisions or nil
end

local warpMaps = nil

local function warpsOf(job)
  local def = warpMaps and job and warpMaps[job.mapId]
  return def and def.warps or nil
end

function Scene.dataOf(job)
  return dataOf(job)
end

local function jobReady(job)
  local e = ChunkMesher.record(job)
  return e ~= nil and e.built == true
end

local composites = {}

local function unref(job)
  local c = job.comp
  if not c then return end
  job.comp, job.compKey = nil, nil
  c.refs = c.refs - 1
  if c.refs > 0 then return end
  if c.canvas then c.canvas:release() end
  if c.strip then c.strip:release() end
  if c.stripData then c.stripData:release() end
  c.canvas, c.strip, c.stripData, c.texFor = nil, nil, nil, nil
  if composites[c.key] == c then composites[c.key] = nil end
end

local function release(id)
  ChunkMesher.release(id)
  local job = jobs[id]
  if job then
    job.parsed, job.parsedFor = nil, nil
    unref(job)
    if job.pageImage then job.pageImage:release() job.pageImage = nil end
    job.pageFor = nil
    if job.glassImage then job.glassImage:release() job.glassImage = nil end
    job.glassFor = nil
    if job.cardMesh then job.cardMesh:release() end
    job.cardMesh, job.cardVerts, job.cardSrc, job.cardEye = nil, nil, nil, nil
  end
  for k = #recent, 1, -1 do if recent[k] == id then table.remove(recent, k) end end
  if job and not (current and current.byId[id]) then
    job.snap, job.sig = nil, nil
    jobs[id] = nil
  end
end

local function keepRecent(ids)
  for i = #ids, 1, -1 do
    local id = ids[i]
    for k = #recent, 1, -1 do if recent[k] == id then table.remove(recent, k) end end
    table.insert(recent, 1, id)
  end
  while #recent > Scene.KEEP + #ids do
    local id = table.remove(recent)
    if not (current and current.byId[id]) then release(id) end
  end
end

local function newBundle(game, rootId, def, R)
  local world = Snapshot.world(game, rootId, R)
  local b = { rootId = rootId, R = R, def = def, voidMode = VoidFill.mode, entries = {}, byId = {}, createdAt = clock() }
  local rootJob = jobFor(rootId, R)
  b.entries[1] = { job = rootJob, ox = 0, oy = 0, root = true }
  b.byId[rootJob.id] = true
  if not Snapshot.indoor(def) then
    for _, e in ipairs(world) do
      local job = jobFor(e.id, R)
      b.entries[#b.entries + 1] = { job = job, ox = e.ox, oy = e.oy }
      b.byId[job.id] = true
    end
  end
  b.jobs = {}
  for i, e in ipairs(b.entries) do b.jobs[i] = e.job end
  local ts = Snapshot.tileset(def)
  b.edge = { Snapshot.edgeColor(def, ts, rootId) }
  b.palette = Snapshot.palette(ts)
  b.outdoor = Snapshot.outdoor(def)
  b.indoor = Snapshot.indoor(def)
  return b
end

function Scene.bundle(game, rootId, def, R)
  if current and current.rootId == rootId and current.R == R and current.voidMode == VoidFill.mode then
    local lazy = pinned() ~= nil
    for _, e in ipairs(current.entries) do
      if e.root then
        refreshSnap(game, e.job)
      elseif e.job.snap then
        refreshSnap(game, e.job, nil, lazy)
      end
    end
    return current
  end
  local prev = current
  local b = newBundle(game, rootId, def, R)
  local rootJob = b.entries[1].job
  local carried = prev and prev.byId[rootJob.id] and lifts[rootJob.mapId]
  if not carried then lifts = {} end
  lifts[rootId] = carried or 0
  b.seamless = carried ~= nil and carried ~= false
  current = b
  if prev and prev.R ~= R then
    for id, job in pairs(jobs) do
      if job.R ~= R then release(id) end
    end
  end
  for id in pairs(jobs) do
    if not b.byId[id] then ChunkMesher.demote(id, MeshPrefetchPolicy.DISTANT) end
  end
  local ids = {}
  for _, e in ipairs(b.entries) do ids[#ids + 1] = e.job.id end
  keepRecent(ids)
  if not refreshSnap(game, rootJob) then return b, true end
  return b
end

local function updateLifts(b)
  local rootE = b.entries[1]
  local base = lifts[b.rootId] or 0
  rootE.lift = base
  local rootSnap = rootE.job.snap
  for k = 2, #b.entries do
    local e = b.entries[k]
    if e.lift == nil then e.lift = lifts[e.job.mapId] or base end
    if rootSnap and not e.solved and e.job.snap
       and (dataOf(rootE.job) or not rootSnap.derive) and (dataOf(e.job) or not e.job.snap.derive) then
      local Pa, Pb = dataOf(rootE.job), dataOf(e.job)
      local step = E3ds.seamStep(Pa, 0, 0, rootSnap.W, rootSnap.H, Pb, e.ox, e.oy, e.job.snap.W, e.job.snap.H)
      e.lift = base + step / 16
      lifts[e.job.mapId] = e.lift
      e.solved = true
    end
  end
end

local function pageKey(job)
  local snap = job and job.snap
  if not snap then return nil end
  if job.pageKeyFor ~= snap.hash then
    local w = snap.models and Models.pageOf(snap.models)
    job.pageKey, job.pageKeyFor = w and (snap.modelKey or snap.key) or false, snap.hash
  end
  return job.pageKey or nil
end

local function pageReady(job)
  local d = decisionsOf(job)
  local page = d and d.page
  local key = page and page.key or pageKey(job)
  return not key or job.pageFor == key or ModelTex.imageData(key, job.mapId) ~= nil
end

local function touching(b, k)
  local e, rs = b.entries[k], b.entries[1].job.snap
  local s = e.job.snap
  return k == 1 or not (rs and s)
    or (e.ox + s.W == 0 or e.ox == rs.W) and e.oy < rs.H and e.oy + s.H > 0
    or (e.oy + s.H == 0 or e.oy == rs.H) and e.ox < rs.W and e.ox + s.W > 0
end

local viewProj, viewFlip, viewLook, viewVP = Mat4.identity(), Mat4.identity(), Mat4.identity(), Mat4.identity()
local viewEye, viewFocus, viewUp, viewPlanes = { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, {}

local function arrivalView(state, b)
  local ctx = state.ctx
  local vw, vh = ctx and tonumber(ctx.vw), ctx and tonumber(ctx.vh)
  if not (vw and vh and vw > 0 and vh > 0) or Voxel3D.camera then return nil end
  local a = Voxel.goal or Voxel.angle or 0
  local focal = Voxel.FOCAL
  local dist = focal * vh
  local lift = (b.entries[1].lift or 0) * 16
  local shift = (1 - E3ds.LEAN) * lift
  local Player = engine("src.core.game3.player")
  if Player and Player.px and Player.py and b == current then
    lift, shift = Scene.placeAt(Player.px + 8, Player.py + 8, Player.elevation or 0)
  end
  local cx = (state.camX or 0) + vw / 2
  local cy = (state.camY or 0) + vh / 2 + shift
  viewFocus[1], viewFocus[2], viewFocus[3] = cx, lift, cy
  viewEye[1], viewEye[2], viewEye[3] = cx, lift + dist * math.cos(a), cy + dist * math.sin(a)
  viewUp[1], viewUp[2], viewUp[3] = 0, math.sin(a), -math.cos(a)
  Mat4.perspectiveInPlace(viewProj, 2 * math.atan(1 / (2 * focal)), vw / vh, math.max(1, dist * 0.05), dist * 4 + 4096)
  Mat4.scaleInPlace(viewFlip, 1, -1, 1)
  Mat4.mulInPlace(viewProj, viewFlip, viewProj)
  Mat4.lookAtInPlace(viewLook, viewEye, viewFocus, viewUp)
  Mat4.mulInPlace(viewVP, viewProj, viewLook)
  return Mat4.planesInPlace(viewPlanes, viewVP)
end

local function onScreen(b, k, planes)
  local e, rs = b.entries[k], b.entries[1].job.snap
  local s = e.job.snap
  if not (planes and rs and s) then return true end
  local reach = b.R + 2
  local x0, x1 = math.max(e.ox, -reach), math.min(e.ox + s.W, rs.W + reach)
  local z0, z1 = math.max(e.oy, -reach), math.min(e.oy + s.H, rs.H + reach)
  if x0 >= x1 or z0 >= z1 then return false end
  local lift = (e.lift or b.entries[1].lift or 0) * 16
  local shift = (1 - E3ds.LEAN) * lift
  local m = Scene.VIEW_MARGIN
  return Mat4.boxVisible(planes, x0 * 16 - m, lift - 32, z0 * 16 + shift - m,
    x1 * 16 + m, lift + 256, z1 * 16 + shift + m)
end
Scene.onScreen = onScreen
Scene.arrivalView = arrivalView

local function settled(b, planes)
  local done = true
  for k = 1, #b.entries do
    local job = b.entries[k].job
    if touching(b, k) and (k == 1 or onScreen(b, k, planes)) and not (pageReady(job) and jobReady(job)) then
      done = false
    end
  end
  return done
end

local FACING = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

local function facingEdge(b, e)
  local rs, s = b.entries[1].job.snap, e.job.snap
  local Player = engine("src.core.game3.player")
  local f = Player and FACING[Player.facing]
  if not (f and rs and s) then return false end
  return f[1] == 1 and e.ox == rs.W or f[1] == -1 and e.ox + s.W == 0
    or f[2] == 1 and e.oy == rs.H or f[2] == -1 and e.oy + s.H == 0
end

function Scene.prefetch(state)
  local b = state.bundle
  if not b then return nil end
  local game = state.game
  local pins = pinned()
  if pins then
    local now = clock()
    for _, e in ipairs(b.entries) do
      local pair = Snapshot.pairOf(game.data.maps[e.job.mapId])
      if pair then pins[pair] = now end
    end
  end
  local built = false
  for i, e in ipairs(b.entries) do
    local hold = built and not e.root and not (V.full and V.full.ready)
    local ok, fresh = refreshSnap(game, e.job, hold, pins ~= nil and not e.root and not (V.full and V.full.ready))
    if fresh and not e.root then built = true end
    if ok then
      local pri = MeshPrefetchPolicy.CURRENT_BODY
      if not e.root then
        pri = MeshPrefetchPolicy.DIRECT - i
        if not touching(b, i) then pri = pri - 50 elseif facingEdge(b, e) then pri = pri + 20 end
      end
      ChunkMesher.request(e.job, "body", nil, e.root, false, pri)
    end
  end
  if V.full and V.full.ready and not b.readyAt then
    for _, e in ipairs(b.entries) do ChunkMesher.await(e.job) end
  end
  updateLifts(b)
  local rootJob = b.entries[1].job
  local ready = jobReady(rootJob)
  if ready and not b.rootAt then b.rootAt = clock() end
  local waiting = not b.readyAt and not b.seamless
  ModelTex.BUDGET = waiting and Scene.COVER_DECODE or Scene.DECODE
  if waiting and not settled(b, arrivalView(state, b)) and not (ready and clock() - b.rootAt > Scene.NEIGHBOURS) then
    ready = false
  end
  if ready and not b.readyAt then
    b.readyAt = clock()
    stats.readyMs = (b.readyAt - b.createdAt) * 1000
    for _, e in ipairs(b.entries) do
      if e.job.deferred then
        e.job.deferred = nil
        ChunkMesher.refresh(e.job.id)
        ChunkMesher.demote(e.job.id, MeshPrefetchPolicy.CURRENT_RING)
      end
    end
  end
  local first = rootJob.id
  if Voxel.loading and Voxel.loadingMap ~= first then Voxel.finishLoading() end
  local root = ChunkMesher.record(rootJob)
  if not ready and not b.everDrawn and not (root and root.terminal) then
    Voxel.beginLoading(first)
  elseif Voxel.loading and Voxel.loadingMap == first then
    Voxel.finishLoading(first)
  end
  Voxel.ready = ready
  return ready
end

local function placeIn(e, snap, P, fx, fz, elevated, halfW, height)
  local lift = e.lift or 0
  local base = P and P.base / 16 or 0
  local x, z = fx - e.ox, fz - e.oy
  local y, dz
  if P then
    y = E3ds.liftAt(P, x, z, base)
    dz = E3ds.shiftAt(P, x, z, base)
  else
    y, dz = 0, 0
  end
  local deck = Actors.deck(e.job, P, x, z, elevated)
  if deck then y, dz = y + deck, dz + deck end
  if halfW and not (deck and deck > 0) then
    -- 3ds_port/src/voxel/voxel_entities.c:1593
    local push = math.max(Actors.cardPush(P, x, z, halfW, height or Actors.CARD_HEIGHT, base), Actors.modelPush(snap, x, z, halfW))
    y, dz = y + push, dz + push
  end
  return (y + lift) * 16, (dz + (1 - E3ds.LEAN) * lift) * 16
end

local function entryAt(b, cx, cy)
  for _, e in ipairs(b.entries) do
    local snap = e.job.snap
    if snap then
      local lx, ly = cx - e.ox, cy - e.oy
      if lx >= 0 and ly >= 0 and lx < snap.W and ly < snap.H then return e, snap end
    end
  end
  return nil
end

function Scene.placeFresh(wx, wz, elevated, halfW, height)
  local b = current
  if not b then return 0, 0 end
  local fx, fz = wx / 16, wz / 16
  local e, snap = entryAt(b, floor(fx), floor(fz))
  if e then return placeIn(e, snap, dataOf(e.job), fx, fz, elevated, halfW, height) end
  local lift = b.entries[1].lift or 0
  return lift * 16, (1 - E3ds.LEAN) * lift * 16
end

function Scene.placeAt(wx, wz, elevated, halfW, height)
  local b = current
  if not b then return 0, 0 end
  local fx, fz = wx / 16, wz / 16
  local e, snap = entryAt(b, floor(fx), floor(fz))
  if not e then
    local lift = b.entries[1].lift or 0
    return lift * 16, (1 - E3ds.LEAN) * lift * 16
  end
  local P = dataOf(e.job)
  local game = b.game
  local maps = game and game.data and game.data.maps
  local def = maps and maps[e.job.mapId]
  local L = def and def.midLayout
  local rev = L and L._revision
  local m = e.memo
  if not m or m.lift ~= e.lift or m.snap ~= snap or m.P ~= P or m.L ~= L or m.rev ~= rev or m.game ~= game then
    m = { lift = e.lift, snap = snap, P = P, L = L, rev = rev, game = game, n = 0, at = {} }
    e.memo = m
  end
  local key = floor(wx * 4) * 2097152 + floor(wz * 4)
  if key ~= key then return placeIn(e, snap, P, fx, fz, elevated, halfW, height) end
  local r = m.at[key]
  if r and r[1] == wx and r[2] == wz and r[3] == elevated and r[4] == halfW and r[5] == height then
    return r[6], r[7]
  end
  local y, dz = placeIn(e, snap, P, fx, fz, elevated, halfW, height)
  if not r then
    if m.n >= Scene.MEMO_MAX then m.at, m.n = {}, 0 end
    r = {}
    m.at[key] = r
    m.n = m.n + 1
  end
  r[1], r[2], r[3], r[4], r[5], r[6], r[7] = wx, wz, elevated, halfW, height, y, dz
  return y, dz
end

function Scene.snapAt(wx, wz)
  local b = current
  if not b then return nil end
  local cx, cy = math.floor(wx / 16), math.floor(wz / 16)
  for _, e in ipairs(b.entries) do
    local snap = e.job.snap
    if snap then
      local lx, ly = cx - e.ox, cy - e.oy
      if lx >= 0 and ly >= 0 and lx < snap.W and ly < snap.H then return snap, lx, ly end
    end
  end
  return nil
end

local ranges = {}

local function collectRanges(sections, ox, oy, oz, faded)
  local n, lastEnd = 0, nil
  for i = 1, #sections do
    local s = sections[i]
    local mn, mx = s.min, s.max
    local x0, z0, x1, z1 = mn[1] + ox, mn[3] + oz, mx[1] + ox, mx[3] + oz
    local visible = Voxel3D.boxVisible(x0, mn[2] + oy - 8, z0, x1, mx[2] + oy + 8, z1)
    if visible and s.count > 0 and (not faded or Cutaway.intersects(x0, z0, x1, z1)) then
      if lastEnd == s.first then
        ranges[n * 2] = ranges[n * 2] + s.count
      else
        n = n + 1
        ranges[n * 2 - 1], ranges[n * 2] = s.first, s.count
      end
      lastEnd = s.first + s.count
    end
  end
  return n
end

local function countRanges(n)
  local v = 0
  for i = 1, n do v = v + ranges[i * 2] end
  stats.drawCalls = stats.drawCalls + n
  stats.vertices = stats.vertices + v
end

local function drawPages(pages, tex, d, pull, faded)
  if not (pages and tex) then return end
  for i = 1, #pages do
    local page = pages[i]
    if page.mesh then
      if page.sections then
        local n = collectRanges(page.sections, d.ox, d.oy, d.oz, faded)
        if n > 0 then
          countRanges(n)
          Voxel3D.drawRanges(ranges, n, page.mesh, tex, d.model, pull)
        end
      else
        stats.drawCalls = stats.drawCalls + 1
        stats.vertices = stats.vertices + page.mesh:getVertexCount()
        Voxel3D.draw(page.mesh, tex, d.model, pull)
      end
    end
  end
end

function Scene.treeTexture(job)
  return Trees.texture(Scene.tilesetFor(job))
end

local models = {}

local drawList, drawPool = {}, {}

local function drawables(b)
  local list = drawList
  local n = 0
  for k, e in ipairs(b.entries) do
    local rec = ChunkMesher.record(e.job)
    if rec and (rec.built or rec.body) then
      local lift = (e.lift or 0) * 16
      local ox, oz = e.ox * 16, e.oy * 16 + (1 - E3ds.LEAN) * lift
      local m = models[k] or Mat4.identity()
      models[k] = m
      n = n + 1
      local d = drawPool[n]
      if not d then
        d = {}
        drawPool[n] = d
      end
      d.job, d.root, d.ox, d.oy, d.oz = e.job, e.root, ox, lift, oz
      d.model = not (ox == 0 and lift == 0 and oz == 0) and Mat4.translateInPlace(m, ox, lift, oz) or nil
      d.under, d.over, d.tree = nil, nil, nil
      list[n] = d
    end
  end
  for i = #list, n + 1, -1 do list[i] = nil end
  return list
end

local function textures(b)
  local ts = Snapshot.tileset(b and b.def)
  return ts and ts.image, ts and ts.overImage
end

local function tilesetFor(job)
  local snap = job and job.snap
  local def = snap and snap.mapId
  local game = current and current.game
  local maps = game and game.data and game.data.maps
  return Snapshot.tileset(maps and maps[def])
end
Scene.tilesetFor = tilesetFor

local function extrasStrip(ts, snap, d)
  local data
  if d.strip then
    local w = snap.cols * 16
    data = love.image.newImageData(w, #d.strip / (w * 4), "rgba8", d.strip)
  else
    data = V.gen3("ExtraAtlas")(ts, snap, d.extras)
  end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  return img, data
end

local animMids = setmetatable({}, { __mode = "k" })
local NO_EXTRAS = {}
local SIG_MOD = 2 ^ 40
local FRLG_KINDS = { "water", "sand", "flower" }

local function addMids(set, list)
  if not list then return end
  for _, m in ipairs(list) do set[m] = true end
end

local function animOf(ts)
  local TA = engine("src.core.game3.tileset_anim")
  local entry = TA and TA._pairs and ts and ts.pair and TA._pairs[ts.pair]
  if not entry then return nil, nil end
  local sig = 0
  if entry.rse then
    for _, bank in ipairs(entry.banks) do sig = (sig * 131 + (bank and bank.frame or -1) + 2) % SIG_MOD end
  else
    for _, kind in ipairs(FRLG_KINDS) do sig = sig * 131 + (entry.frames[kind] or -1) + 2 end
    local second = entry.secondary
    sig = (sig * 131 + (second and second.frame or -1) + 2) % SIG_MOD
  end
  local mids = animMids[entry]
  if not mids then
    mids = {}
    if entry.rse then
      for _, bank in ipairs(entry.banks) do
        if bank then
          addMids(mids, bank.row.mids)
          addMids(mids, bank.row.overMids)
        end
      end
    else
      for _, kind in ipairs(FRLG_KINDS) do
        local bank = entry.banks[kind]
        addMids(mids, bank and bank.mids)
      end
      local second = entry.secondary
      if second then
        addMids(mids, second.row.mids)
        addMids(mids, second.row.overMids)
      end
    end
    animMids[entry] = mids
  end
  return sig, mids
end

local function liveCells(d, mids)
  if not mids then return nil end
  local live = nil
  for i, ex in ipairs(d.extras) do
    if ex.mid and mids[ex.mid] then
      live = live or {}
      live[#live + 1] = i
    end
  end
  return live
end

local function serial(v, out)
  local t = type(v)
  if t == "number" then
    out[#out + 1] = ("n%.17g"):format(v)
    return
  elseif t ~= "table" then
    out[#out + 1] = t:sub(1, 1) .. tostring(v)
    return
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    if ta == "number" or ta == "string" then return a < b end
    return tostring(a) < tostring(b)
  end)
  out[#out + 1] = "{"
  for _, k in ipairs(keys) do
    serial(k, out)
    out[#out + 1] = "="
    serial(v[k], out)
    out[#out + 1] = ","
  end
  out[#out + 1] = "}"
end

local function compositeKey(job, ts, d, snap, w, h)
  if job.compTs == ts and job.compDec == d and job.compHash == snap.hash and job.compW == w and job.compH == h
     and job.compKey then
    return job.compKey
  end
  local th = math.max(d.texH or h, h)
  local key = tostring(ts) .. "|" .. w .. "|" .. th
  if #d.extras > 0 and ts.imageData then
    local out = { "|", tostring(snap.atlasH), "|", tostring(snap.cols), "|" }
    serial(d.extras, out)
    key = key .. table.concat(out)
  end
  job.compTs, job.compDec, job.compHash, job.compW, job.compH, job.compKey = ts, d, snap.hash, w, h, key
  return key
end

local function compositeFor(job)
  local ts = tilesetFor(job)
  if not (ts and ts.image) then return nil end
  local d = decisionsOf(job)
  local snap = job.snap
  if not (d and snap) then return ts.image end
  local w, h = ts.image:getDimensions()
  local key = compositeKey(job, ts, d, snap, w, h)
  local c = job.comp
  if not (c and c.key == key) then
    local keyNow = job.compKey
    unref(job)
    job.compKey = keyNow
    c = composites[key]
    if not c then
      c = { key = key, refs = 0 }
      composites[key] = c
    end
    c.refs = c.refs + 1
    job.comp = c
  end
  local sig, mids = animOf(ts)
  local Diag = V.require("Diag")
  Diag.set("anim_sig", sig)
  if c.texFor == ts.image and c.overFor == ts.overImage and c.sigFor == sig and c.canvas then return c.canvas end
  if #d.extras > 0 and ts.imageData then
    if c.liveFor ~= mids then c.live, c.liveFor = liveCells(d, mids), mids end
    if not c.strip then
      c.strip, c.stripData = extrasStrip(ts, snap, d)
      c.stripSig = nil
    end
    if c.live and c.stripSig ~= sig then
      local EA = V.gen3("ExtraAtlas")
      if c.stripData then
        for _, i in ipairs(c.live) do EA.cell(c.stripData, ts, snap, d.extras[i], i) end
      else
        c.stripData = EA(ts, snap, d.extras)
      end
      c.strip:replacePixels(c.stripData)
      c.stripSig = sig
      Diag.count("strip_refreshes")
    elseif not c.live and c.stripData then
      c.stripData:release()
      c.stripData = nil
    end
  end
  local th = math.max(d.texH or h, h)
  if not c.canvas then
    c.canvas = love.graphics.newCanvas(w, th)
    c.canvas:setFilter("nearest", "nearest")
  end
  local G = love.graphics
  V.require("StackGuard").fenced(function()
    G.setCanvas(c.canvas)
    G.clear(0, 0, 0, 0)
    G.origin()
    G.setShader()
    G.setBlendMode("alpha", "alphamultiply")
    G.setColor(1, 1, 1, 1)
    G.draw(ts.image, 0, 0)
    if ts.overImage then G.draw(ts.overImage, 0, 0) end
    if c.strip then
      G.setBlendMode("replace", "premultiplied")
      G.draw(c.strip, 0, snap.atlasH)
    end
  end)
  c.texFor, c.overFor, c.sigFor = ts.image, ts.overImage, sig
  Diag.count("composite_redraws")
  return c.canvas
end

local function texturesFor(job)
  local tex = compositeFor(job)
  local d = decisionsOf(job)
  local page = d and d.page
  if page and job.pageFor ~= page.key then
    if job.pageImage then job.pageImage:release() end
    job.pageImage = ModelTex.image(page.key, job.mapId)
    if job.pageImage then job.pageFor, job.animFrames = page.key, nil end
  end
  if page and job.pageImage and job.snap then ModelTex.animate(job, page.key, job.mapId, job.snap.pair) end
  return tex, page and job.pageImage or nil
end

local glassNight = false

local function glassFor(job)
  local d = decisionsOf(job)
  local page = d and d.page
  if not (page and job.pageImage and job.pageFor == page.key) then return nil end
  if job.glassFor ~= page.key then
    local data = ModelTex.imageData(page.key, job.mapId)
    local img = data and Windows.image(page.key, job.mapId, data)
    if not img then return nil end
    if job.glassImage then job.glassImage:release() end
    job.glassImage, job.glassFor = img, page.key
  end
  return job.glassImage
end

local SLOTS_DRAW = { { "body", "under" }, { "vox", "over" }, { "grass", "tree" } }
local SLOTS_RING = { { "ring", "under" }, { "ringVox", "over" }, { "flowers", "tree" } }

local function texFor(kind, d)
  if kind == "under" then return d.under end
  if kind == "over" then return d.over end
  local tree = d.tree
  if tree == nil then
    tree = Scene.treeTexture(d.job) or false
    d.tree = tree
  end
  return tree or nil
end

local waterCtx, waterDraws, waterCount = {}, {}, 0

local function queueWater(pages, tex, d, ring)
  if not (pages and tex) then return end
  for i = 1, #pages do
    local page = pages[i]
    if page.mesh then
      local n = 0
      if page.sections then n = collectRanges(page.sections, d.ox, d.oy, d.oz) end
      if n > 0 or not page.sections then
        waterCount = waterCount + 1
        local wd = waterDraws[waterCount] or { ranges = {} }
        waterDraws[waterCount] = wd
        wd.ring = ring
        wd.mesh, wd.tex, wd.model, wd.n = page.mesh, tex, d.model, n
        for k = 1, n * 2 do wd.ranges[k] = ranges[k] end
        if n > 0 then countRanges(n) end
      end
    end
  end
end

local function runWater()
  if waterCount == 0 then return end
  local plain = true
  if Water.enabled() and Voxel3D.depthReadable() then
    local mirror, depth = Voxel3D.beginWater(Water.level() >= 2)
    if depth then
      local w, h = Voxel3D.size()
      local ctx = waterCtx
      ctx.reflect, ctx.depth = mirror or false, depth
      ctx.vp, ctx.eye = Voxel3D.vp, Voxel3D.eye
      ctx.w, ctx.h = w, h
      ctx.cell, ctx.fov = Voxel3D.cell, Voxel3D.fovY
      ctx.skyEdge, ctx.grid = Voxel3D.skyEdge, false
      ctx.lookFlat, ctx.descent = Voxel3D.lookFlat, Voxel3D.descent
      ctx.rayFloor = not Snapshot.rse()
      if Water.begin(ctx, nil) then
        for i = 1, waterCount do
          local wd = waterDraws[i]
          Voxel3D.ring = wd.ring
          if wd.n > 0 then
            Water.drawRanges(wd.ranges, wd.n, wd.mesh, wd.tex, wd.model)
          else
            Water.draw(wd.mesh, wd.tex, wd.model)
          end
        end
        Water.finish()
        plain = false
      end
    end
    Voxel3D.endWater()
  end
  if plain then
    for i = 1, waterCount do
      local wd = waterDraws[i]
      Voxel3D.ring = wd.ring
      if wd.n > 0 then
        Voxel3D.drawRanges(wd.ranges, wd.n, wd.mesh, wd.tex, wd.model)
      else
        Voxel3D.draw(wd.mesh, wd.tex, wd.model)
      end
    end
  end
end

local function graded(r, g, b)
  local k = (Lighting.GRADE or 1) - 1
  if k == 0 then return r, g, b end
  local l = 0.299 * r + 0.587 * g + 0.114 * b
  local function c(v)
    v = v + (v - l) * k
    return v < 0 and 0 or v > 1 and 1 or v
  end
  return c(r), c(g), c(b)
end

local function setEdge(b, cx, cy, vw, vh)
  local e = b.edge
  if not (e and e[1]) and not b.edgeLate then
    local ts = Snapshot.tileset(b.def, true)
    if ts then
      e = { Snapshot.edgeColor(b.def, ts, b.rootId) }
      b.edge, b.edgeLate = e, true
    end
  end
  if not (e and e[1]) then
    Voxel3D.setEdge()
    Voxel3D.setEdgeBox()
    return
  end
  local L = b.def.midLayout
  local r, g, bl = e[1], e[2], e[3]
  if e[4] and cx then r, g, bl = Snapshot.edgeMix(e[4], r, g, bl, L.width, L.height, cx / 16, cy / 16, vw / 16, vh / 16) end
  r, g, bl = VoidBlend.update(b, nil, r, g, bl)
  if not b.outdoor then r, g, bl = graded(r, g, bl) end
  local tint = Voxel3D.tint
  if tint then r, g, bl = r * tint[1], g * tint[2], bl * tint[3] end
  Voxel3D.setEdge(r, g, bl)
  local stop = math.max(32, b.R * 16)
  local lift = (b.entries[1].lift or 0) * 16
  Voxel3D.setEdgeBox(0, lift, L.width * 16, L.height * 16 + lift, stop * 0.5, stop)
end

local function drawCards(d, tex)
  local job = d.job
  local dec = decisionsOf(job)
  local src = dec and dec.cards
  local eye, focus = Voxel3D.eye, Voxel3D.focus
  if not (src and tex and eye and focus) then return end
  if job.cardSrc ~= src then
    if job.cardMesh then job.cardMesh:release() end
    local verts, map = {}, {}
    for i = 0, Models.cardQuads(src) - 1 do
      for v = 1, 4 do verts[i * 4 + v] = { 0, 0, 0, 0, 0, 1 } end
      Voxel3D.pushQuad(map, i)
    end
    local ok, m = pcall(love.graphics.newMesh, Voxel3D.FORMAT, verts, "triangles", "stream")
    if ok then m:setVertexMap(map) end
    job.cardMesh, job.cardVerts, job.cardSrc, job.cardEye = ok and m or nil, verts, src, {}
  end
  local m = job.cardMesh
  if not m then return end
  local k = job.cardEye
  if k[1] ~= eye[1] or k[2] ~= eye[2] or k[3] ~= eye[3] or k[4] ~= focus[2] or k[5] ~= focus[3]
     or k[6] ~= d.ox or k[7] ~= d.oy or k[8] ~= d.oz then
    if not Models.leanCards(src, eye, focus, d.ox, d.oy, d.oz, job.cardVerts) then return end
    m:setVertices(job.cardVerts)
    k[1], k[2], k[3], k[4], k[5], k[6], k[7], k[8] = eye[1], eye[2], eye[3], focus[2], focus[3], d.ox, d.oy, d.oz
  end
  stats.drawCalls = stats.drawCalls + 1
  stats.vertices = stats.vertices + #job.cardVerts
  Voxel3D.draw(m, tex, d.model)
end

local cuts = 0

local function drawCutGhost(list)
  for pass = 1, 2 do
    if not Voxel3D.beginCutGhost(pass == 1) then break end
    for _, d in ipairs(list) do
      local over = d.over
      drawPages(ChunkMesher.pages(d.job, "vox"), over, d, nil, true)
      drawCards(d, over)
      if d.root then drawPages(ChunkMesher.pages(d.job, "ringVox"), over, d, nil, true) end
    end
  end
  Voxel3D.endCutGhost()
end

local function drawBlobs()
  Voxel3D.beginBlobs()
  local blob = Actors.blobs()
  if blob then Voxel3D.draw(blob, nil, nil, Voxel3D.BLOB_PULL) end
  Voxel3D.endBlobs()
end

local drawHeal, drawDoor
local function drawScene(list)
  for _, d in ipairs(list) do
    local under, over = texturesFor(d.job)
    d.under, d.over = under, over
    local mask = glassNight and over and glassFor(d.job)
    if mask then Voxel3D.glassTexture(mask, mask:getDimensions()) end
    for _, s in ipairs(SLOTS_DRAW) do
      if glassNight then Voxel3D.glass(mask and s[2] == "over") end
      if cuts > 0 then Voxel3D.cutting(s[1] == "vox", s[1] == "body") end
      drawPages(ChunkMesher.pages(d.job, s[1]), texFor(s[2], d), d)
      if s[1] == "vox" then drawCards(d, over) end
    end
    if d.root then
      Voxel3D.ring = true
      for _, s in ipairs(SLOTS_RING) do
        if glassNight then Voxel3D.glass(mask and s[2] == "over") end
        if cuts > 0 then Voxel3D.cutting(s[1] == "ringVox", s[1] == "ring") end
        drawPages(ChunkMesher.pages(d.job, s[1]), texFor(s[2], d), d)
      end
      Voxel3D.ring = false
    end
  end
  if cuts > 0 then Voxel3D.cutting(false) end
  local pull = 0
  local okBlob = pcall(drawBlobs)
  if not okBlob then pcall(Voxel3D.endBlobs) end
  Voxel3D.glass(false)
  if drawDoor then drawDoor(stats) end
  local n, balls = Actors.draw(pull)
  if balls and balls > 0 then
    stats.drawCalls = stats.drawCalls + balls
    stats.vertices = stats.vertices + balls * 848
  end
  if drawHeal then drawHeal(stats) end
  stats.drawCalls = stats.drawCalls + (n > 0 and 1 or 0)
  stats.vertices = stats.vertices + Actors.quads() * 4
  waterCount = 0
  for _, d in ipairs(list) do
    local under = d.under
    queueWater(ChunkMesher.pages(d.job, "bodyWater"), under, d)
    if d.root then queueWater(ChunkMesher.pages(d.job, "ringWater"), under, d, true) end
  end
  runWater()
  Voxel3D.ring = false
  stats.drawCalls = stats.drawCalls + waterCount
  if cuts > 0 then
    Voxel3D.glass(false)
    local okCut = pcall(drawCutGhost, list)
    if not okCut then pcall(Voxel3D.endCutGhost) end
  end
  local okGhost, calls = pcall(Actors.drawGhost, pull)
  if okGhost then
    stats.drawCalls = stats.drawCalls + (calls or 0)
  else
    Voxel3D.endGhost()
  end
end

local camHeight, camShift = nil, 0

local function entryStates(b)
  local counts = {}
  for _, e in ipairs(b.entries) do
    local rec = ChunkMesher.record(e.job)
    local key = rec and (rec.built and "built" or rec.body and "body" or tostring(rec.state)) or "none"
    counts[key] = (counts[key] or 0) + 1
  end
  local parts = {}
  for k, n in pairs(counts) do parts[#parts + 1] = k .. "=" .. n end
  table.sort(parts)
  return table.concat(parts, " ")
end

function Scene.render(state, w, h, vw, vh)
  Scene.lastNil = nil
  local b = state.bundle
  if not b then
    Scene.lastNil = "gen3: no scene bundle"
    return nil
  end
  b.game = state.game
  Scene.prefetch(state)
  local root = ChunkMesher.record(b.entries[1].job)
  if root and root.state == "failed" and not root.body then
    Scene.lastNil = "gen3: root mesh failed: " .. tostring(root.error)
    return nil
  end
  local list = drawables(b)
  if #list == 0 then
    Scene.lastNil = "gen3: no built meshes for " .. tostring(b.rootId) .. " (" .. entryStates(b) .. ")"
    return nil
  end
  if b.readyAt then b.everDrawn = true end
  stats.drawCalls, stats.vertices = 0, 0

  local outdoor = b.outdoor
  waterCtx.still = b.indoor and not Snapshot.rse()
  Voxel3D.BLOB_ALPHA = DayNight.blobAlpha(outdoor)
  Voxel3D.tint = DayNight.tint(outdoor)
  Voxel3D.glassMask, Voxel3D.glassNight = nil, 0
  Voxel3D.glassPhase, Voxel3D.glassGlint = 0, 0
  Voxel3D.fog = nil
  setEdge(b, state.camX + vw / 2, state.camY + vh / 2, vw, vh)

  Actors.waveLift = Water.enabled() and not waterCtx.still and Water.WAVE_HEIGHT or 0
  Actors.capture(state.game, vw, vh, state.camX, state.camY)
  Actors.place(Scene.placeAt, Scene.snapAt)
  local _, pr = Actors.player()
  local doors = engine("src.core.game3.doors")
  local anim = doors and doors.getActiveAnim()
  drawDoor = anim and V.gen3("Door").prepare(doors, anim, b.entries[1].job.snap, Scene.placeAt, pr)
  local heal = engine("src.core.game3.pokecenter_heal")
  drawHeal = heal and heal._fx and V.gen3("Balls").prepare(heal, b.entries[1].job.snap)

  local cx, cy = state.camX + vw / 2, state.camY + vh / 2
  local want, wantZ
  if pr then
    want, wantZ = pr.gy, pr.gz
  else
    local Player = engine("src.core.game3.player")
    if Player and Player.px then
      want, wantZ = Scene.placeAt(Player.px + 8, Player.py + 8, Player.elevation or 0)
    else
      want, wantZ = Scene.placeAt(cx, cy + 8)
    end
  end
  local snapped = camHeight == nil or math.abs(want - camHeight) > 64
  if snapped then camHeight, camShift = want, wantZ end
  -- 3ds_port/src/voxel/voxel_camera.c:14
  camHeight = camHeight + (want - camHeight) * 0.15
  camShift = camShift + (wantZ - camShift) * 0.15
  cy = cy + camShift
  Voxel3D.focusY = camHeight

  local lamps = outdoor and DayNight.windowLight() or 0
  glassNight = lamps > 0 and Voxel.level == 1
  Voxel3D.lite = not glassNight
  if glassNight then Voxel3D.glassNight = lamps end
  local sky = VoxelScene._skyFor({ def = b.def, id = b.rootId })
  local began = Voxel3D.beginScene(w, h, cx, cy, vw, vh, sky)
  Voxel3D.lite = false
  if not began then
    Voxel3D.focusY = nil
    Scene.lastNil = "gen3: scene begin failed: " .. tostring(Voxel3D.beginFailure)
    return nil
  end
  Voxel3D.shadePack, Voxel3D.grade = DayNight.lightScale(outdoor), Lighting.GRADE
  warpMaps = b.game and b.game.data and b.game.data.maps
  cuts = Cutaway.update(list, dataOf, Voxel3D.eye, pr and pr.wx, pr and pr.gy,
                        pr and pr.wz - 8 + (pr.gz or 0), false, love.timer.getDelta(), warpsOf)
  Voxel3D.setCut(cuts, Cutaway.out)
  local rootJob = b.entries[1].job
  local rootSnap = rootJob.snap
  local rootBoxes = rootSnap and Cutaway.boxes and Cutaway.boxes(rootSnap, dataOf(rootJob), warpsOf(rootJob))
  local Diag = V.require("Diag")
  Diag.cut(b.rootId, "cut_models", rootSnap ~= nil and rootSnap.models ~= nil,
    rootBoxes and #rootBoxes or 0, pr ~= nil, cuts)
  local rootDec = decisionsOf(rootJob)
  local tufts = 0
  for _, ex in ipairs(rootDec and rootDec.extras or NO_EXTRAS) do
    if ex.kind == "tuft" then tufts = tufts + 1 end
  end
  Diag.note("tree_tier", treeTier())
  Diag.note("tuft_extras", tufts)
  local ok, err = pcall(drawScene, list)
  Voxel3D.shadePack, Voxel3D.grade = nil, nil
  local out = Voxel3D.endScene()
  Voxel3D.focusY = nil
  if not ok then error(err, 0) end
  return out
end

function Scene.stats()
  local resident = 0
  local b = current
  if b then
    for _, e in ipairs(b.entries) do
      for _, slot in ipairs({ "body", "bodyWater", "vox", "grass", "ring", "ringWater", "ringVox", "flowers" }) do
        for _, page in ipairs(ChunkMesher.pages(e.job, slot) or {}) do
          if page.mesh then resident = resident + page.mesh:getVertexCount() end
        end
      end
    end
  end
  stats.resident = resident
  stats.jobs = b and #b.entries or 0
  local held = 0
  for _ in pairs(jobs) do held = held + 1 end
  stats.held = held
  stats.snapMs = 0
  return stats
end

function Scene.current() return current end
Scene.textures = textures

function Scene.reset()
  for id in pairs(jobs) do release(id) end
  jobs, recent, lifts = {}, {}, {}
  current = nil
end

return Scene
