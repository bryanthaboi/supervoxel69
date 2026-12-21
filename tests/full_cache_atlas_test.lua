local root = arg[0]:match("^(.*)/tests/") or "."
local function noop() end
local function yes() return true end
local function one() return 1 end
local function pixels()
  return { release = function(self) self.released = true end }
end

love = {}
require("src.core.GameVersion").set("firered")
package.loaded["src.render.Pipelines"] = { level = one }
package.loaded["src.core.game3.map"] = { ensureMidLayout = noop }
package.loaded["src.core.game3.void_fill"] = {}
package.loaded["src.core.game3.tileset_anim"] = {}
package.loaded["src.render.PaletteFX"] = {}
package.loaded["src.render.GbcPalette"] = {}
local Native = require("src.core.game3.tileset_native")
local function tileset()
  if not Native._pairs.room then
    Native._pairs.room = { midToSlot = {}, imageData = pixels(), overImageData = pixels() }
  end
  return Native._pairs.room
end
local views = setmetatable({}, { __mode = "k" })
local function pristine(ts)
  views[ts] = views[ts] or { midToSlot = ts.midToSlot, imageData = pixels(), overImageData = pixels() }
  return views[ts]
end

local jobs, busy, complete = 0, false, false
local pool = {}
function pool.capacity() return busy and 0 or 1 end
pool.working = yes
function pool.submit(cmd)
  local ts = assert(Native._pairs.room, "submitted an evicted atlas")
  local view = assert(views[ts], "submitted the live atlas instead of its pristine view")
  assert(not ts.imageData.released and not ts.overImageData.released, "stale atlas")
  assert(cmd.atlas.imageData == view.imageData and cmd.atlas.overImageData == view.overImageData,
    "submitted layers that are not the current atlas's pristine view")
  assert(cmd.atlas.midToSlot == ts.midToSlot)
  jobs, busy = jobs + 1, true
  return jobs
end
function pool.poll()
  if not complete then return {} end
  busy, complete = false, false
  return { { gen = jobs, kind = "done", mapId = "ROOM", blob = "mesh" } }
end

local store = { restore = noop, finish = noop, write = noop, migrate = noop }
function store.read(kind)
  if kind == "tree" then return "1 1 pixels" end
end
love.image = { newImageData = pixels }
love.data = { decompress = noop }
local modules = {
  WorkerPool = pool, QualityMode = { onLevel = noop }, TerrainAtlas = { invalidate = noop },
  ChunkMesher = { threaded = yes, invalidate = noop, treeTier = one, borderRadius = one },
  MeshCache = { moduleDirs = noop, treeHash = one, POOLS = {} }, FullStore = { open = function() return store end },
  Derive = { resetCache = noop }, Windows = { resetMasks = noop }, ModelTex = { resetPages = noop, drain = noop },
  Scene = { reset = noop, source = { prepare = function(map) return { mapId = map.id } end } },
  Snapshot = { indoor = yes, tileset = tileset, pristine = pristine, build = function()
    tileset()
    return { pair = "room", W = 1, H = 1, w = 1, R = 0, mids = { [0] = 1 } }
  end },
  LayoutVariants = { each = function(_, _, visit) visit("/a") visit("/b") end },
}
local function get(name) return modules[name] or {} end
modules.Diag = assert(loadfile(root .. "/lib/Diag.lua"))({ mod = {} })
local full = assert(loadfile(root .. "/lib/FullCache.lua"))({
  generation = 3, require = get, gen3 = get, mod = {}, read = one,
})
local game = { data = { maps = { ROOM = { midLayout = {} } } } }
for _ = 1, 20 do
  full.step(game)
  assert(not full.error, full.error)
  if full.ready then break end
  if busy then
    local ts = assert(Native._pairs.room)
    local under, over = ts.imageData, ts.overImageData
    assert(Native.trim({}, 0)[1] == "room")
    assert(under.released and over.released)
    complete = true
  end
end
assert(full.ready and jobs == 3)
print("PASS full cache reacquires both atlas layers after worker waits")
