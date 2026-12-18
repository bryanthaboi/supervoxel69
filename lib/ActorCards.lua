-- Cards other mods hand us for the actors they draw (mod.exports.actors, README "For mod
-- authors"): their own art, at its own resolution, stood up at the size they ask for.
--
-- A card is a table:
--   image          the art (an Image or Canvas), drawn as it is, with its own filter
--   quad           optional: the frame within it (a Quad); default the whole image
--   ox, oy         optional: the feet within the frame, in its pixels; default bottom middle
--   scale          optional: map pixels per pixel of the frame (16 map pixels = one tile)
--   flip           optional: mirrored left to right
--   shadow         optional: false for no shadow under it
-- Gen 3 (exports.actors.card, while the actors are captured) also takes:
--   x, y           the feet, in map pixels: the point the actor stands on (its x + 8, y + 16)
--   elevation      optional: its elevation (default the player's)
-- Gen 1 and 2: an entity's `voxelCard` (a card, or a method returning one, or nil to be
-- drawn as usual) stands it on its own cell.
local V = ...

local Voxel3D = V.require("Voxel3D")

local ActorCards = {}

ActorCards.API = 1
-- the Gen 3 Actors module while its capture runs (gen3/Actors.lua), else nil
ActorCards.active = nil

local function finite(v)
  return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

local function number(v, default)
  v = tonumber(v)
  if finite(v) then return v end
  return default
end

local function dims(img) return img:getDimensions() end
local function viewport(q) return q:getViewport() end

--- Read card `spec` into `out` (its fields reused): u0 u1 v0 v1 (texture), left right
--- (map px either side of the feet), up down (map px above and below them), image, shadow.
--- nil when it is not a usable card.
function ActorCards.read(spec, out)
  if type(spec) ~= "table" then return nil end
  local img = spec.image
  if img == nil then return nil end
  local ok, iw, ih = pcall(dims, img)
  if not (ok and finite(iw) and finite(ih) and iw > 0 and ih > 0) then return nil end
  local qx, qy, qw, qh = 0, 0, iw, ih
  if spec.quad ~= nil then
    local okQ, x, y, w, h = pcall(viewport, spec.quad)
    if not (okQ and finite(x) and finite(y) and finite(w) and finite(h)) then return nil end
    qx, qy, qw, qh = x, y, w, h
  end
  if qw <= 0 or qh <= 0 then return nil end
  local scale = number(spec.scale, 1)
  if scale <= 0 then return nil end
  local ox, oy = number(spec.ox, qw / 2), number(spec.oy, qh)
  if oy <= 0 then return nil end
  out = out or {}
  out.image = img
  out.u0, out.u1 = qx / iw, (qx + qw) / iw
  out.v0, out.v1 = qy / ih, (qy + qh) / ih
  out.left, out.right = ox * scale, (qw - ox) * scale
  out.up, out.down = oy * scale, (qh - oy) * scale
  if spec.flip then
    out.u0, out.u1 = out.u1, out.u0
    out.left, out.right = out.right, out.left
  end
  out.shadow = spec.shadow ~= false
  return out
end

local function field(e, k) return e[k] end

--- Gen 1 and 2: entity `e`'s card, read into `out`, or nil (none: drawn as usual).
function ActorCards.of(e, out)
  if e == nil then return nil end
  local ok, f = pcall(field, e, "voxelCard")
  if not ok or f == nil then return nil end
  local spec = f
  if type(f) == "function" then
    local okF, s = pcall(f, e)
    if not okF then return nil end
    spec = s
  end
  return ActorCards.read(spec, out)
end

local billboards = {}

--- Gen 1 and 2: a quad mesh for card `c` in SpriteBillboards' space (x 8 the feet, y 0 the
--- ground, y up), one kept per pose index `i` and refilled.
function ActorCards.billboard(i, c)
  local slot = billboards[i]
  if not slot then
    local verts = {}
    for k = 1, 4 do verts[k] = { 0, 0, 0, 0, 0, 1 } end
    local ok, m = pcall(love.graphics.newMesh, Voxel3D.FORMAT, verts, "triangles", "dynamic")
    if not ok then return nil end
    local map = {}
    Voxel3D.pushQuad(map, 0)
    m:setVertexMap(map)
    slot = { m, verts }
    billboards[i] = slot
  end
  local v = slot[2]
  local x0, x1 = 8 - c.left, 8 + c.right
  local p = v[1]
  p[1], p[2], p[3], p[4], p[5] = x0, -c.down, 0, c.u0, c.v1
  p = v[2]
  p[1], p[2], p[3], p[4], p[5] = x1, -c.down, 0, c.u1, c.v1
  p = v[3]
  p[1], p[2], p[3], p[4], p[5] = x1, c.up, 0, c.u1, c.v0
  p = v[4]
  p[1], p[2], p[3], p[4], p[5] = x0, c.up, 0, c.u0, c.v0
  slot[1]:setVertices(v)
  return slot[1]
end

--- mod.exports.actors
function ActorCards.exports()
  return {
    api = ActorCards.API,
    --- Gen 3: is SuperVoxel69 capturing the field's actors right now? (Then hand your
    --- actor's card to `card` instead of drawing it.)
    capturing = function()
      return ActorCards.active ~= nil
    end,
    --- Gen 3: stand `spec` up as this actor's card. true: taken (don't draw it yourself);
    --- false: not capturing, or not a usable card (draw it as usual).
    card = function(spec)
      local A = ActorCards.active
      if not A then return false end
      local ok, taken = pcall(A.card, spec)
      return ok and taken == true
    end,
  }
end

return ActorCards
