local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local canvases, meshes = {}, {}
local function newMeshStub(fmt, v)
  local m = { size = type(v) == "table" and #v or v, uploads = {}, released = false }
  function m.setVertexMap(self, map) self.map = map end
  function m.setVertices(self, vs, first, n) self.uploads[#self.uploads + 1] = { vs, first, n } end
  function m.setDrawRange(self, first, n) self.range = { first, n } end
  function m.setTexture() end
  function m.release(self) self.released = true end
  meshes[#meshes + 1] = m
  return m
end
_G.love = {
  graphics = {
    newCanvas = function(w, h)
      local c = { w = w, h = h, setFilter = function() end, release = function(self) self.released = true end }
      canvases[#canvases + 1] = c
      return c
    end,
    newMesh = newMeshStub,
    newImage = function() return {} end,
    push = function() end, pop = function() end, setCanvas = function() end, clear = function() end,
    origin = function() end, setShader = function() end,
  },
  image = { newImageData = function() return { setPixel = function() end } end },
}

local Voxel3D = { FORMAT = {}, eye = { 200, 160, 140 }, BLOB_EPS = 0.01 }
function Voxel3D.pushQuad(map, n)
  local b = n * 4
  map[#map + 1] = b + 1
  map[#map + 1] = b + 2
  map[#map + 1] = b + 3
  map[#map + 1] = b + 1
  map[#map + 1] = b + 3
  map[#map + 1] = b + 4
end
function Voxel3D.newMesh(v) return newMeshStub(nil, v) end
function Voxel3D.blobPosition(x, z) return x, z end
local VoxelState = { angle = 0.61 }
local VoxelScene = {}

package.loaded["src.render.Assets"] = { register = function() end, image = function() return nil end }
local V = {}
local SB
function V.require(name)
  if name == "Voxel3D" then return Voxel3D end
  if name == "VoxelState" then return VoxelState end
  if name == "VoxelScene" then return VoxelScene end
  if name == "SpriteBillboards" then return SB end
  return {}
end
local E3ds = { LEAN = 0.75 }
for _, name in ipairs({ "capture", "draw", "invalidate" }) do E3ds[name] = function() end end
function E3ds.rse() return false end
function V.gen3() return E3ds end

local sbChunk = loadfile(ROOT .. "/lib/SpriteBillboards.lua")
check(sbChunk ~= nil, "lib/SpriteBillboards.lua loads")
SB = sbChunk(V)
local chunk = loadfile(ROOT .. "/gen3/Actors.lua")
check(chunk ~= nil, "gen3/Actors.lua loads")
if failed > 0 then os.exit(1) end
local Actors = chunk(V)

SB.blobBegin()
for i = 1, 3 do SB.blobAdd(i * 16, 0, i * 16) end
local batch, n = SB.blobMesh()
local up = batch and batch.uploads[#batch.uploads]
check(n == 3 and up and up[2] == 1 and up[3] == 27, "three blobs upload 27 vertices, not the whole batch")
check(batch and batch.range[2] == 3 * 24, "three blobs draw three fans")

local points = {}
local Tilt = {}
package.loaded["src.render.Tilt"] = Tilt
local draws = 0
local slotsSeen = {}
package.loaded["src.core.game3.field_view"] = { draw = function()
  draws = draws + 1
  for k = 1, #points do
    local sx, sy = Tilt.groundPoint(points[k][1], points[k][2])
    slotsSeen[k] = { sx, sy }
  end
end }
package.loaded["src.core.game3.player"] = false
package.loaded["src.core.game3.objects"] = false
package.loaded["src.core.game3.collision"] = false

local function setPoints(nPts)
  points = {}
  for k = 1, nPts do points[k] = { 16 * k, 32 + 8 * (k % 3) } end
end

local function reference(list, count)
  local out = {}
  local a = math.max(VoxelScene.spriteLean or VoxelState.angle, 0.05)
  local uy, uz = math.sin(a), -math.cos(a)
  local SW, SH = Actors.SLOT_W, Actors.SLOT_H
  local TW, TH = Actors.COLS * SW, Actors.ROWS * SH
  local up, down = Actors.FOOT_Y, SH - Actors.FOOT_Y
  local eye = Actors.upright and Voxel3D.eye or nil
  local q = 0
  for i = 1, count do
    local r = list[i]
    local s = i - 1
    local col, row = s % Actors.COLS, math.floor(s / Actors.COLS)
    local u0, u1 = (col * SW) / TW, ((col + 1) * SW) / TW
    local v0, v1 = (row * SH) / TH, ((row + 1) * SH) / TH
    local by, bz = r.gy, r.wz - 8 + (r.gz or r.gy)
    local ty, tz = by + uy * up, bz + uz * up
    local dy, dz = by - uy * down, bz - uz * down
    if r.lay == false then
      ty, tz, dy, dz = -1e4, 0, -1e4, 0
    elseif r.lay then
      local south, k = r.cy * 16 + 16, r.lay
      local back = 1 - k * (1 - E3ds.LEAN)
      local lift = r.gy + Actors.DECAL_LIFT * 16
      local ht, hb = south - (r.wz - up), south - (r.wz + down)
      ty, tz = lift + ht * k, south + (r.gz or 0) - ht * back
      dy, dz = lift + hb * k, south + (r.gz or 0) - hb * back
    end
    local stand = r.lay == nil and eye
    local half = math.min(Actors.FOOT_X, (r.pw or 16) / 2 + Actors.EDGE)
    local xa, xb = r.wx - half, r.wx + half
    local ua = u0 + (u1 - u0) * (Actors.FOOT_X - half) / SW
    local ub = u0 + (u1 - u0) * (Actors.FOOT_X + half) / SW
    local rps = (r.pw or 16) > 16 and 2 or 4
    local rtop = math.max(0, up - math.ceil(((r.ph or 32) + Actors.HEADROOM) / rps) * rps)
    local nq = math.min(Actors.STRIPS, math.ceil((SH - rtop) / rps))
    for j = 0, nq - 1 do
      local b = (q + j) * 4
      for c = 1, 4 do
        local rw = (c <= 2) and rtop + j * rps or rtop + (j + 1) * rps
        local t = math.min(rw, SH) / SH
        local x = (c == 1 or c == 4) and xa or xb
        local y, z = ty + (dy - ty) * t, tz + (dz - tz) * t
        if stand then
          local ez = eye[3] - z
          if math.abs(ez) > 1e-6 then
            local f = (bz - z) / ez
            x, y, z = x + f * (eye[1] - x), y + f * (eye[2] - y), bz
          end
        end
        out[b + c] = { x, y, z, (c == 1 or c == 4) and ua or ub, v0 + (v1 - v0) * t, 1 }
      end
    end
    q = q + nq
  end
  return out, q
end

local function dress(list, count)
  for i = 1, count do
    local r = list[i]
    r.gy, r.gz = (i % 5) * 0.75, (i % 3) * 0.5
    local kind = i % 5
    if kind == 1 then
      r.lay = false
      r.cy = 3
    elseif kind == 2 then
      r.lay, r.cy = Actors.TUFT_HEIGHT, 4
    elseif kind == 3 then
      r.pw, r.ph = 64, 64
    elseif kind == 4 then
      r.pw, r.ph = 16, 31
    end
  end
end

local function lastUpload(m) return m.uploads[#m.uploads] end

local function sameAsReference(label)
  local list, count = Actors.records()
  local m = meshes[#meshes]
  local want, wq = reference(list, count)
  local u = lastUpload(m)
  local got, gotN = u and u[1], u and u[3]
  local ok = got ~= nil and gotN == math.max(wq, 1) * 4
  local bad = 0
  for i = 1, wq * 4 do
    local p, w = got and got[i], want[i]
    for k = 1, 6 do
      if not p or p[k] ~= w[k] then bad = bad + 1 break end
    end
  end
  check(ok and bad == 0, label .. " (" .. wq * 4 .. " vertices, " .. bad .. " differ)")
end

setPoints(20)
Actors.capture({}, 240, 160, 0, 0)
local list, count = Actors.records()
check(count == 20, "twenty actors are captured")
dress(list, count)
local before = #meshes
local m = Actors.build()
check(#meshes == before + 1 and m.size <= 4096, "the actor mesh starts small (" .. tostring(m and m.size) .. " vertices)")
sameAsReference("every vertex equals the per-corner build with the eye projection")

local uploads = #m.uploads
Actors.build()
check(#m.uploads == uploads, "an unchanged frame does not rebuild or upload the actor mesh")
check(m.range and m.range[2] == Actors.quads() * 6, "a skipped frame keeps the full draw range")

list[7].gy = list[7].gy + 0.25
Actors.build()
check(#m.uploads == uploads + 1, "a moved actor rebuilds the mesh")
sameAsReference("the rebuilt mesh matches the per-corner build")

Voxel3D.eye[1] = Voxel3D.eye[1] + 3
Actors.build()
check(#m.uploads == uploads + 2, "an eye moved in place rebuilds the mesh")
sameAsReference("the mesh follows the moved eye")

VoxelScene.spriteLean = 0.9
Actors.build()
check(#m.uploads == uploads + 3, "a new lean angle rebuilds the mesh")
VoxelScene.spriteLean = nil

Actors.upright = false
Actors.build()
sameAsReference("cards without the eye projection match the per-corner build")
Actors.upright = true

for i = 1, count do list[i].pw, list[i].ph, list[i].lay = 64, 64, nil end
Actors.build()
local grown = meshes[#meshes]
local _, wq = reference(list, count)
check(grown ~= m and grown.size >= wq * 4 and m.released, "the mesh regrows and frees the small one when a frame needs more quads")
sameAsReference("the regrown mesh matches the per-corner build")
list[1].kind = "player"
local ghost
local rangeSet = grown.setDrawRange
grown.setDrawRange = function(self, first, n2)
  ghost = ghost or { first, n2 }
  rangeSet(self, first, n2)
end
local Vd = Voxel3D
Vd.beginGhost, Vd.endGhost, Vd.draw = function() end, function() end, function() end
Actors.drawGhost(0)
check(ghost and ghost[1] == list[1].q0 * 6 + 1 and ghost[2] == list[1].qn * 6, "the x-ray draws the player's quads from the regrown mesh")
check(grown.range[2] == Actors.quads() * 6, "the x-ray restores the full draw range")

list[2].kind, list[3].kind, list[4].kind = "npc", "grass", "npc"
for i = 5, count do list[i].kind = "ball" end
local runs = {}
Vd.draw = function(m) runs[#runs + 1] = m.range end
check(Actors.drawGhost(0) == 2 and #runs == 2, "neighboring actors share a ghost draw")
check(runs[1] and runs[1][1] == 1 and runs[1][2] == list[3].q0 * 6
      and runs[2] and runs[2][1] == list[4].q0 * 6 + 1 and runs[2][2] == list[4].qn * 6,
      "ghost ranges skip grass and balls")
check(grown.range[2] == Actors.quads() * 6, "multiple ghost ranges restore the actor mesh")

local sheet = canvases[#canvases]
check(sheet.w * sheet.h * 4 <= 1024 * 1024, "the actor sheet starts at or under 1 MB (" .. sheet.w .. "x" .. sheet.h .. ")")

setPoints(40)
draws = 0
Actors.capture({}, 240, 160, 0, 0)
local _, count40 = Actors.records()
local big = canvases[#canvases]
local offSheet = 0
for k = 1, 40 do if slotsSeen[k][1] < 0 then offSheet = offSheet + 1 end end
check(count40 == 40 and offSheet == 0, "forty actors all get a slot on the frame the sheet grows")
check(big ~= sheet and sheet.released and big.h == Actors.ROWS * Actors.SLOT_H and Actors.ROWS * Actors.COLS >= 40,
  "the sheet grows to fit forty slots")
check(draws == 2, "the overflowing frame is drawn again into the grown sheet")
draws = 0
Actors.capture({}, 240, 160, 0, 0)
check(draws == 1, "a frame that fits draws once")
local l40 = Actors.records()
dress(l40, count40)
Actors.build()
sameAsReference("slots past the first rows match the per-corner build on the grown sheet")

setPoints(Actors.MAX + 5)
Actors.capture({}, 240, 160, 0, 0)
local _, cmax = Actors.records()
check(cmax == Actors.MAX and Actors.ROWS * Actors.COLS == Actors.MAX, "the sheet stops at the old 128-slot cap")

if failed > 0 then
  print(failed .. " failed")
  os.exit(1)
end
print("all passed")
