local V = ...

local Assets = require("src.render.Assets")
local Voxel3D = V.require("Voxel3D")

local SpriteBillboards = {}

local meshes = setmetatable({}, { __mode = "k" })

local function buildCard(def, frame)
  local ok, img = pcall(Assets.image, def.image)
  if not (ok and img) then return nil end
  local iw, ih = img:getDimensions()
  local fw = def.frameWidth or 16
  local fh = def.frameHeight or 16
  local fy = frame * fh
  if fy + fh > ih then fy = 0 end
  local u0, u1 = 0.02 / iw, (fw - 0.02) / iw
  local v0, v1 = (fy + 0.05) / ih, (fy + fh - 0.05) / ih
  local x0, x1 = 8 - fw / 2, 8 + fw / 2
  local verts = {
    { x0, 0, 0, u0, v1, 1 }, { x1, 0, 0, u1, v1, 1 },
    { x1, fh, 0, u1, v0, 1 }, { x0, fh, 0, u0, v0, 1 },
  }
  local indices = {}
  Voxel3D.pushQuad(indices, 0)
  return Voxel3D.newMesh(verts, indices)
end

function SpriteBillboards.mesh(def, frame)
  local byDef = meshes[def]
  if not byDef or byDef.image ~= def.image or byDef.fw ~= def.frameWidth
      or byDef.fh ~= def.frameHeight then
    byDef = { image = def.image, fw = def.frameWidth, fh = def.frameHeight,
              frames = {} }
    meshes[def] = byDef
  end
  local m = byDef.frames[frame]
  if m == nil then
    local ok, made = pcall(buildCard, def, frame)
    m = (ok and made) or false
    byDef.frames[frame] = m
  end
  return m or nil
end

local groundBlob
local groundBlobTexture

local function buildGroundBlob()
  local verts = {
    { 0, 0, 0, 0, 0, 1 },
    { -6, 0, -2, 0, 0, 1 }, { -3, 0, -3, 0, 0, 1 },
    {  3, 0, -3, 0, 0, 1 }, {  6, 0, -2, 0, 0, 1 },
    {  6, 0,  2, 0, 0, 1 }, {  3, 0,  3, 0, 0, 1 },
    { -3, 0,  3, 0, 0, 1 }, { -6, 0,  2, 0, 0, 1 },
  }
  local indices = {}
  for i = 1, 7 do
    indices[#indices + 1] = 0
    indices[#indices + 1] = i
    indices[#indices + 1] = i + 1
  end
  indices[#indices + 1] = 0
  indices[#indices + 1] = 8
  indices[#indices + 1] = 1
  return Voxel3D.newMesh(verts, indices)
end

function SpriteBillboards.groundBlob()
  if groundBlob == nil then
    local ok, mesh = pcall(buildGroundBlob)
    groundBlob = (ok and mesh) or false
  end
  if groundBlob == false then return nil end
  if groundBlobTexture == nil and love and love.graphics and love.image then
    local ok, tex = pcall(function()
      local data = love.image.newImageData(1, 1)
      data:setPixel(0, 0, 1, 1, 1, 1)
      return love.graphics.newImage(data)
    end)
    groundBlobTexture = (ok and tex) or false
  end
  return groundBlob, groundBlobTexture ~= false and groundBlobTexture or nil
end

local BLOB_SHAPE = {
  0, 0, -6, -2, -3, -3, 3, -3, 6, -2, 6, 2, 3, 3, -3, 3, -6, 2,
}
local BLOB_FAN = { 0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5, 0, 5, 6, 0, 6, 7,
                   0, 7, 8, 0, 8, 1 }

SpriteBillboards.BLOB_BATCH = 64

local blobBatch = nil
local blobVerts = nil
local blobCount = 0

local function buildBlobBatch()
  local n = SpriteBillboards.BLOB_BATCH
  blobVerts = {}
  local map = {}
  for b = 0, n - 1 do
    for v = 1, 9 do blobVerts[b * 9 + v] = { 0, 0, 0, 0, 0, 1 } end
    for k = 1, #BLOB_FAN do map[#map + 1] = b * 9 + BLOB_FAN[k] + 1 end
  end
  local mesh = love.graphics.newMesh(Voxel3D.FORMAT, blobVerts, "triangles", "stream")
  mesh:setVertexMap(map)
  return mesh
end

function SpriteBillboards.blobBegin()
  blobCount = 0
end

function SpriteBillboards.blobAdd(x, y, z)
  if blobCount >= SpriteBillboards.BLOB_BATCH then return false end
  if blobBatch == nil then
    local ok, mesh = pcall(buildBlobBatch)
    blobBatch = (ok and mesh) or false
  end
  if not blobBatch then return false end
  local base = blobCount * 9
  for v = 1, 9 do
    local vert = blobVerts[base + v]
    vert[1] = x + BLOB_SHAPE[v * 2 - 1]
    vert[2] = y
    vert[3] = z + BLOB_SHAPE[v * 2]
  end
  blobCount = blobCount + 1
  return true
end

function SpriteBillboards.blobMesh()
  if blobCount == 0 or not blobBatch then return nil, 0 end
  blobBatch:setVertices(blobVerts, 1, blobCount * 9)
  blobBatch:setDrawRange(1, blobCount * #BLOB_FAN)
  local _, tex = SpriteBillboards.groundBlob()
  if tex then blobBatch:setTexture(tex) end
  return blobBatch, blobCount
end

function SpriteBillboards.invalidate()
  meshes = setmetatable({}, { __mode = "k" })
  groundBlob = nil
  groundBlobTexture = nil
  if blobBatch then pcall(blobBatch.release, blobBatch) end
  blobBatch, blobVerts, blobCount = nil, nil, 0
end

Assets.register(SpriteBillboards.invalidate)

return SpriteBillboards
