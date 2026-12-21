require("love.thread")
require("love.timer")
require("love.filesystem")
require("love.image")
require("love.data")

local workerId, suffix = ...
suffix = suffix or ""
local cmdCh = love.thread.getChannel("sv69_geom_cmd" .. suffix)
local outCh = love.thread.getChannel("sv69_geom_out" .. suffix)
local cancelCh = love.thread.getChannel("sv69_geom_cancel" .. suffix)

local CANCELLED = setmetatable({}, { __tostring = function() return "cancelled" end })
local active = nil

local function poll()
  if not active then return end
  if not active.hit then
    local set = cancelCh:peek()
    if type(set) == "table" and set[active.gen] then active.hit = true end
  end
  if active.hit then error(CANCELLED, 0) end
end

local function progressFor(cmd)
  local shown = -1
  return function(f)
    poll()
    if f >= 1 or f - shown >= 0.02 then
      shown = f
      outCh:push({ kind = "progress", job = cmd.gen, mapId = cmd.mapId, f = f })
    end
  end
end

local current = { derived = {}, pixels = nil }
local root = ""

local TileRenderer = { voidFill = "trees" }
function TileRenderer.borderBlockFor()
  local b = current.derived.borderFill
  if b == false then return false end
  return b
end
function TileRenderer.defaultAnimatedTiles()
  return current.derived.animatedTiles or {}
end

local Assets = {}
function Assets.register() end
function Assets.imageData(path)
  if path == current.pixelPath then return current.pixels end
  return nil
end

local GameVersion = {}
function GameVersion.generation() return current.derived.gen or 1 end
function GameVersion.get() error("game version is not a mesh input", 2) end
function GameVersion.fixes() return current.derived.fixes or {} end

local Logger = { warn = function() end, info = function() end }

local REAL = {
  ["src.world.Map"] = true,
  ["src.world.gen2.Map"] = true,
  ["src.world.gen2.Permissions"] = true,
  ["src.core.CollPermissions"] = true,
}

local function srcStub(name)
  if REAL[name] then return nil end
  if name:find("^src%.") then
    return function() return {} end
  end
  return nil
end
table.insert(package.loaders or package.searchers, 1, function(name)
  return srcStub(name) or ("\n\tno stub for " .. name)
end)

package.loaded["src.render.TileRenderer"] = TileRenderer
package.loaded["src.render.Assets"] = Assets
package.loaded["src.core.GameVersion"] = GameVersion
package.loaded["src.core.Logger"] = Logger

local libs = {}
local V = { mod = {}, path = "supervoxel69", worker = true }

local RuntimeHooks = {}
function RuntimeHooks.borderBlockFor() return TileRenderer.borderBlockFor() end
function RuntimeHooks.treeVoidFill() return current.derived.treeVoidFill or false end
function RuntimeHooks.isOutdoor(def)
  if def == current.def then return current.derived.outdoor or false end
  if def and def.outdoor ~= nil then return def.outdoor and true or false end
  return def ~= nil and (def.environment == "TOWN" or def.environment == "ROUTE")
end
function RuntimeHooks.generation() return current.derived.gen or 1 end
function RuntimeHooks.liveGame() return nil end
function RuntimeHooks.wrapOnce() return false end
libs.RuntimeHooks = RuntimeHooks

local DayNight = {}
function DayNight.voxelPeriod() return current.period or "day" end
function DayNight.update() end
libs.DayNight = DayNight

local Voxel3D = {}
function Voxel3D.pushQuad(map, n)
  local b = n * 4
  map[#map + 1] = b + 1
  map[#map + 1] = b + 2
  map[#map + 1] = b + 3
  map[#map + 1] = b + 1
  map[#map + 1] = b + 3
  map[#map + 1] = b + 4
end
libs.Voxel3D = Voxel3D

local function libPath(dir, name)
  return (root == "" and "" or (root .. "/")) .. dir .. "/" .. name .. ".lua"
end

function V.require(name)
  local hit = libs[name]
  if hit ~= nil then return hit end
  local chunk, err = love.filesystem.load(libPath("lib", name))
  if not chunk then
    error("geometry worker: cannot load lib/" .. name .. ".lua: " .. tostring(err), 0)
  end
  local value = chunk(V)
  libs[name] = value
  return value
end

function V.data(name)
  local chunk = love.filesystem.load(libPath("data", name))
  if not chunk then return nil end
  return chunk(V)
end

function V.read(rel)
  local path = root == "" and rel or (root .. "/" .. rel)
  local ok, data = pcall(love.filesystem.read, path)
  if ok and type(data) == "string" then return data end
  return nil
end

local mapClasses = {}
local function mapClass(gen)
  local name = gen == 2 and "src.world.gen2.Map" or "src.world.Map"
  if mapClasses[name] == nil then
    local ok, cls = pcall(require, name)
    mapClasses[name] = ok and type(cls) == "table" and cls or false
  end
  return mapClasses[name] or nil
end

local function setup(cmd)
  if cmd.root and cmd.root ~= root then
    root = cmd.root
    for name in pairs(libs) do
      if name ~= "RuntimeHooks" and name ~= "DayNight" and name ~= "Voxel3D" then
        libs[name] = nil
      end
    end
  end
  Voxel3D.FACE_SHADE = cmd.faceShade
  Voxel3D.FACE_CORNERS = cmd.faceCorners
  if cmd.module then return end
  if cmd.modelQuads then V.require("Buildings").MODEL_QUADS = cmd.modelQuads end
  V.require("VoxAssets").setBudget(math.huge)
end

local modules = {}

local function moduleBuild(cmd)
  local key = root .. "|" .. cmd.module
  local m = modules[key]
  if not m then
    local path = (root == "" and "" or (root .. "/")) .. cmd.module .. ".lua"
    local chunk, err = love.filesystem.load(path)
    if not chunk then error("geometry worker: cannot load " .. path .. ": " .. tostring(err), 0) end
    m = chunk(V)
    modules[key] = m
  end
  return m.build(cmd.snapshot, cmd, progressFor(cmd))
end

local function modelStore(cmd)
  local have = cmd.models or {}
  local salt = cmd.modelSalt
  return {
    key = function(body)
      return love.data.encode("string", "hex", love.data.hash("md5", salt .. "|" .. body))
    end,
    get = function(key)
      local blob = have[key]
      if type(blob) ~= "string" then return nil end
      local ok, raw = pcall(love.data.decompress, "string", "zlib", blob)
      return ok and raw or nil
    end,
    put = function(key, raw)
      local ok, blob = pcall(love.data.compress, "string", "zlib", raw, 6)
      if ok and blob then
        outCh:push({ kind = "blob", gen = cmd.gen, mapId = cmd.mapId, key = key,
                     blob = blob, worker = workerId, model = true })
      end
    end,
  }
end

local function build(cmd)
  if cmd.module then return moduleBuild(cmd) end
  local snap = cmd.snapshot
  local GeometryBuilder = V.require("GeometryBuilder")
  local Structures = V.require("Structures")
  local GeometryProfile = V.require("GeometryProfile")
  local okProfile, profileErr = GeometryProfile.apply(Structures, cmd.profile)
  if not okProfile then error(profileErr, 0) end

  local map = snap.map
  map.tileset = snap.tileset
  local cls = mapClass(snap.derived.gen)
  if cls then setmetatable(map, cls) end
  current.derived = snap.derived
  current.def = map.def
  current.period = cmd.period
  current.pixels = cmd.pixels
  current.pixelPath = map.tileset and map.tileset.image
  TileRenderer.voidFill = snap.derived.voidFill or "trees"
  map.voxelPeriod = cmd.period

  local Buildings = V.require("Buildings")
  Buildings.store = cmd.modelSalt and modelStore(cmd) or nil
  local ok, records = pcall(GeometryBuilder.buildRecords, map, cmd.masks, cmd.border, progressFor(cmd))
  Buildings.store = nil
  current.pixels = nil
  if not ok then error(records, 0) end
  return records
end

local function compactView(records)
  local function copy(rec)
    if not rec then return rec end
    return { n = rec.n, quads = rec.quads, min = rec.min, max = rec.max,
             sections = rec.sections, data = rec.data }
  end
  local view = { figures = {} }
  for _, slot in ipairs(V.require("GeometryStream").SLOTS) do
    view[slot] = copy(records[slot])
  end
  for i, f in ipairs(records.figures or {}) do
    view.figures[i] = { wx = f.wx, wz = f.wz, y = f.y, w = f.w, rec = copy(f.rec) }
  end
  return view
end

local function deliver(done, records)
  if active and active.hit then
    V.require("GeometryStream").releaseRecords(records)
    error(CANCELLED, 0)
  end
  active = nil
  outCh:push(done)
end

local function pushBlob(cmd, view)
  local GeometryStream = V.require("GeometryStream")
  local blobStart = love.timer.getTime()
  local encode = cmd.module and V.require("ModuleBlob").encode or GeometryStream.encode
  local okBlob, blob = pcall(encode, view)
  GeometryStream.releaseRecords(view)
  if okBlob and blob then
    outCh:push({ kind = "blob", gen = cmd.gen, mapId = cmd.mapId, key = cmd.key,
                 blob = blob, worker = workerId,
                 ms = (love.timer.getTime() - blobStart) * 1000 })
  end
end

local function moduleUpload(cmd)
  local started = love.timer.getTime()
  local GeometryStream = V.require("GeometryStream")
  local ModuleBlob = V.require("ModuleBlob")
  GeometryStream.PAGED = cmd.paged and true or false
  local records, source = nil, "build"
  local wantBlob = cmd.wantBlob
  if cmd.cached then
    records = ModuleBlob.decode(cmd.cached)
    cmd.cached = nil
    if records then source = "cache" else wantBlob = true end
  end
  if cmd.cacheOnly then assert(records, "invalid cached module") end
  if not records then records = moduleBuild(cmd) end
  if cmd.overlay then V.require("CellOverlay")(records, cmd.overlay) end
  local view = nil
  if source == "build" and cmd.key and wantBlob then
    local okView, v = pcall(ModuleBlob.view, records)
    view = okView and v or nil
  end
  local done = {
    kind = "done", gen = cmd.gen, mapId = cmd.mapId, key = cmd.key,
    source = source, worker = workerId,
  }
  if cmd.warm then
    if view then
      local okBlob, blob = pcall(ModuleBlob.encode, view)
      done.blob = okBlob and blob or nil
    end
    GeometryStream.releaseRecords(records)
    view = nil
  else
    GeometryStream.finalize(records, cmd.paged, view ~= nil)
    done.records = records
  end
  done.ms = (love.timer.getTime() - started) * 1000
  deliver(done, records)
  return view
end

local function upload(cmd)
  if cmd.module then return moduleUpload(cmd) end
  local started = love.timer.getTime()
  local GeometryStream = V.require("GeometryStream")
  GeometryStream.PAGED = cmd.paged and true or false
  local records, source = nil, "build"
  local wantBlob = cmd.wantBlob
  if cmd.cached then
    records = GeometryStream.decode(cmd.cached)
    cmd.cached = nil
    if records then source = "cache" else wantBlob = true end
  end
  if cmd.cacheOnly then assert(records, "invalid cached geometry") end
  if not records then records = build(cmd) end
  if cmd.overlay then V.require("CellOverlay")(records, cmd.overlay) end
  local view = wantBlob and cmd.key and compactView(records) or nil
  local done = {
    kind = "done", gen = cmd.gen, mapId = cmd.mapId, key = cmd.key,
    source = source, worker = workerId,
  }
  if cmd.warm then
    if view then
      local okBlob, blob = pcall(GeometryStream.encode, view)
      done.blob = okBlob and blob or nil
    end
    GeometryStream.releaseRecords(records)
    view = nil
  else
    GeometryStream.finalize(records, cmd.paged, view ~= nil)
    done.records = records
  end
  done.ms = (love.timer.getTime() - started) * 1000
  deliver(done, records)
  return view
end

local function handle(cmd)
  active = { gen = cmd.gen, hit = false }
  setup(cmd)
  if not cmd.module then V.require("BuildBudget").poll = poll end
  if cmd.relief then
    local raw = moduleBuild(cmd)
    outCh:push({ kind = "done", gen = cmd.gen, mapId = cmd.mapId,
      blob = love.data.compress("string", "zlib", raw, 6) })
    return
  end
  local view = upload(cmd)
  if libs.BuildBudget then libs.BuildBudget.poll = nil end
  if view then pushBlob(cmd, view) end
  collectgarbage("collect")
  if collectgarbage("count") > (cmd.trimKB or 32768) and libs.Structures then
    pcall(libs.Structures.trim)
    collectgarbage("collect")
  end
  outCh:push({ kind = "heap", worker = workerId, heapKB = collectgarbage("count") })
end

local function dropModules()
  for k in pairs(modules) do modules[k] = nil end
  V.gen3 = nil
end

while true do
  local cmd = cmdCh:demand()
  if cmd.cmd == "quit" then break end
  if cmd.cmd == "build" then
    local ok, res = pcall(handle, cmd)
    local cancelled = res == CANCELLED or (active ~= nil and active.hit)
    active = nil
    if libs.BuildBudget then libs.BuildBudget.poll = nil end
    if libs.Buildings then libs.Buildings.store = nil end
    if not ok then
      if cancelled and cmd.module then dropModules() end
      collectgarbage("collect")
      if cancelled then
        outCh:push({ kind = "cancelled", gen = cmd.gen, mapId = cmd.mapId, worker = workerId })
      else
        outCh:push({ kind = "error", gen = cmd.gen, mapId = cmd.mapId,
                     error = tostring(res) })
      end
    end
  end
end
