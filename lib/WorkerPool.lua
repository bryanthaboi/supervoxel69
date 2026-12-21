local V = ...

local WorkerPool = {}

local CMD_CH = "sv69_geom_cmd"
local OUT_CH = "sv69_geom_out"
local CANCEL_CH = "sv69_geom_cancel"

local state = {
  threads = {},
  started = false,
  failed = false,
  nextGen = 1,
  inFlight = {},
  count = 0,
  heaps = {},
  cancels = {},
  suffix = "",
}

local function threadApi()
  local ok, api = pcall(function() return love and love.thread end)
  return ok and api or nil
end

local function channel(name)
  name = name .. state.suffix
  local api = threadApi()
  if not (api and api.getChannel) then return nil end
  local ok, ch = pcall(api.getChannel, name)
  return ok and ch or nil
end

local function report(what, err)
  state.lastError = tostring(err)
  local msg = what .. ": " .. state.lastError
  print("[warn] " .. msg)
  if not V.require then return end
  local ok, Diag = pcall(V.require, "Diag")
  if ok and type(Diag) == "table" and Diag.report then pcall(Diag.report, "workers", msg) end
end

local function platform()
  local ok, Platform = pcall(require, "src.core.Platform")
  if ok and Platform and Platform.detect then
    local okD, detected = pcall(Platform.detect)
    if okD and type(detected) == "table" then return detected end
  end
  return {}
end

function WorkerPool.enabled()
  if state.failed then return false end
  if platform().web then return false end
  local api = threadApi()
  return api ~= nil and api.newThread ~= nil
end

function WorkerPool.constrained()
  local p = platform()
  return p.mobile == true or p.nx == true or p.android == true or p.ios == true
end

function WorkerPool.workerCount()
  if WorkerPool.constrained() then return 1 end
  return 2
end

local function spawn(id)
  local api = threadApi()
  local root = (V.mod and V.mod.path) or ""
  local path = root == "" and "workers/geometry_worker.lua"
               or (root .. "/workers/geometry_worker.lua")
  local ok, thread = pcall(api.newThread, path)
  if (not ok or not thread) and V.read then
    local source = V.read("workers/geometry_worker.lua")
    if type(source) == "string" then
      ok, thread = pcall(api.newThread, source)
    end
  end
  if not ok or not thread then return nil, thread end
  local okStart, err = pcall(thread.start, thread, id, state.suffix)
  if not okStart then return nil, err end
  return thread
end

function WorkerPool.start()
  if state.started then return true end
  if not WorkerPool.enabled() then return false end
  local seq = threadApi().getChannel("sv69_pool_seq")
  local n = (seq:pop() or 0) + 1
  seq:push(n)
  state.suffix = "#" .. tostring(n)
  for _ = 1, WorkerPool.workerCount() do
    local thread, err = spawn(#state.threads + 1)
    if thread then
      state.threads[#state.threads + 1] = thread
    else
      report("voxel geometry worker failed to start", err)
    end
  end
  if #state.threads == 0 then
    state.failed = true
    return false
  end
  state.started = true
  if not state.registered then
    state.registered = true
    local ok, Lifecycle = pcall(require, "src.core.SessionLifecycle")
    if ok and type(Lifecycle) == "table" and Lifecycle.registerProcessShutdown then
      Lifecycle.registerProcessShutdown(WorkerPool.shutdown)
    end
  end
  return true
end

function WorkerPool.lastError()
  return state.lastError
end

function WorkerPool.retry()
  if state.started then return false end
  state.failed = false
  state.threads = {}
  state.lastError = nil
  return true
end

function WorkerPool.working()
  return state.started and #state.threads > 0
end

function WorkerPool.capacity()
  if not WorkerPool.working() then return 0 end
  return #state.threads - state.count
end

local function publishCancels()
  local ch = channel(CANCEL_CH)
  if not ch then return end
  local set, any = {}, false
  for gen in pairs(state.cancels) do
    set[gen] = true
    any = true
  end
  ch:clear()
  if any then ch:push(set) end
end

function WorkerPool.cancel(gen)
  if not (gen and state.inFlight[gen]) or state.cancels[gen] then return false end
  state.cancels[gen] = true
  publishCancels()
  return true
end

function WorkerPool.cancelling(gen)
  return state.cancels[gen] == true
end

function WorkerPool.submit(cmd)
  if not WorkerPool.working() or WorkerPool.capacity() <= 0 then return nil end
  local ch = channel(CMD_CH)
  if not ch then return nil end
  local gen = state.nextGen
  state.nextGen = gen + 1
  cmd.cmd = "build"
  cmd.gen = gen
  cmd.root = (V.mod and V.mod.path) or ""
  ch:push(cmd)
  state.inFlight[gen] = cmd.mapId or true
  state.count = state.count + 1
  return gen
end

local function checkThreads()
  local died = false
  for i = #state.threads, 1, -1 do
    local thread = state.threads[i]
    local okE, err = pcall(thread.getError, thread)
    local okR, running = pcall(thread.isRunning, thread)
    if (okE and err) or (okR and running == false) then
      report("voxel geometry worker died", err or "exited")
      table.remove(state.threads, i)
      died = true
    end
  end
  if not died then return nil end
  local lost = {}
  for gen in pairs(state.inFlight) do lost[#lost + 1] = gen end
  table.sort(lost)
  state.inFlight, state.count = {}, 0
  if next(state.cancels) then
    state.cancels = {}
    publishCancels()
  end
  if #state.threads == 0 then
    state.started = false
    state.failed = true
  end
  return lost
end

function WorkerPool.poll()
  local out = channel(OUT_CH)
  local results = {}
  local settled = false
  if out then
    local item = out:pop()
    while item do
      if item.gen and item.kind ~= "blob" and item.kind ~= "progress" and state.inFlight[item.gen] then
        state.inFlight[item.gen] = nil
        state.count = math.max(0, state.count - 1)
        if state.cancels[item.gen] then
          state.cancels[item.gen] = nil
          settled = true
        end
      end
      if item.heapKB then state.heaps[item.worker or 1] = item.heapKB end
      results[#results + 1] = item
      item = out:pop()
    end
  end
  if settled then publishCancels() end
  local lost = state.started and checkThreads() or nil
  return results, lost
end

function WorkerPool.inFlight()
  return state.count
end

function WorkerPool.heapKB()
  local total = 0
  for _, kb in pairs(state.heaps) do total = total + kb end
  return total, state.heaps
end

WorkerPool.SHUTDOWN_WAIT = 3

local function running(threads)
  local n = 0
  for _, t in ipairs(threads) do
    local ok, live = pcall(t.isRunning, t)
    if ok and live then n = n + 1 end
  end
  return n
end

function WorkerPool.shutdown()
  local threads = state.threads
  local cancel = channel(CANCEL_CH)
  if cancel then
    local all, any = {}, false
    for gen in pairs(state.inFlight) do
      all[gen] = true
      any = true
    end
    cancel:clear()
    if any then cancel:push(all) end
  end
  local ch = channel(CMD_CH)
  if ch then
    ch:clear()
    for _ = 1, #threads do ch:push({ cmd = "quit" }) end
    local timer = love and love.timer
    local deadline = (timer and timer.getTime and timer.getTime() or 0) + WorkerPool.SHUTDOWN_WAIT
    while running(threads) > 0 and timer and timer.getTime and timer.sleep
        and timer.getTime() < deadline do
      timer.sleep(0.01)
    end
  end
  state.threads = {}
  state.started = false
  state.inFlight, state.count = {}, 0
  state.cancels = {}
  state.suffix = ""
end

function WorkerPool._resetForTests()
  state.threads = {}
  state.started = false
  state.failed = false
  state.lastError = nil
  state.nextGen = 1
  state.inFlight, state.count = {}, 0
  state.heaps = {}
  state.cancels = {}
  state.suffix = ""
end

return WorkerPool
