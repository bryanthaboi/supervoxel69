local V = ...

local Voxel3D = V.require("Voxel3D")

local ActorCards = {}

ActorCards.API = 2
ActorCards.active = nil
ActorCards.modeler = nil
ActorCards.extras = nil
ActorCards.XRAY = 16
ActorCards.pose = {}
ActorCards.scene = {}
ActorCards.fx = { fly = false, rod = false }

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

local function matrix(m)
  if type(m) ~= "table" then return false end
  for i = 1, 16 do
    if not finite(m[i]) then return false end
  end
  return true
end

function ActorCards.draws(src, buf)
  if type(src) ~= "table" then return nil end
  buf = buf or {}
  local n = 0
  for i = 1, #src do
    local d = src[i]
    if type(d) ~= "table" or d.mesh == nil or not matrix(d.model) then return nil end
    n = n + 1
    local e = buf[n]
    if not e then
      e = { model = {} }
      buf[n] = e
    end
    e.mesh, e.texture, e.outline = d.mesh, d.texture, d.outline
    local m, dm = e.model, d.model
    for k = 1, 16 do m[k] = dm[k] end
  end
  local hide = src.hide == true
  if n == 0 and not (hide or src.fly == true or src.rod == true) then return nil end
  buf.n = n
  buf.hide = hide
  buf.shadow = src.shadow ~= false and not hide
  buf.fly, buf.rod = src.fly == true, src.rod == true
  local xray = tonumber(src.xray)
  buf.xray = finite(xray) and xray or ActorCards.XRAY
  return buf
end

local function ask(fn, arg, buf)
  local ok, res = pcall(fn, arg)
  if not ok then return nil, res end
  return ActorCards.draws(res, buf)
end

function ActorCards.model(buf)
  local fn = ActorCards.modeler
  if not fn then return nil end
  return ask(fn, ActorCards.pose, buf)
end

function ActorCards.extra(buf)
  local fn = ActorCards.extras
  if not fn then return nil end
  return ask(fn, ActorCards.scene, buf)
end

function ActorCards.claimFx(list)
  local fx = ActorCards.fx
  if list then
    fx.fly = fx.fly or list.fly
    fx.rod = fx.rod or list.rod
  end
end

function ActorCards.fxProject(project, state)
  local fx = ActorCards.fx
  local p = state and state.player
  if not (p and p.px and p.py and (fx.fly and state.flyAnim or fx.rod and state.fishing)) then
    return project
  end
  local ax, ay = p.px + 8, p.py + 16
  return function(wx, wy)
    if wx == ax and wy == ay then return nil end
    return project(wx, wy)
  end
end

local metal = nil
function ActorCards.metal()
  if metal == nil then
    local ok, name = pcall(love.graphics.getRendererInfo)
    metal = ok and type(name) == "string" and name:lower():find("metal", 1, true) ~= nil or false
  end
  return metal
end

function ActorCards.cull(on)
  local G = love.graphics
  if ActorCards.metal() then G.setFrontFaceWinding(on and "cw" or "ccw") end
  G.setMeshCullMode(on and "back" or "none")
end

local function drawList(list, pull)
  for i = 1, list.n do
    local d = list[i]
    ActorCards.cull(true)
    Voxel3D.draw(d.mesh, d.texture, d.model, pull, d.outline)
  end
end

function ActorCards.drawModels(list, pull)
  local ok, err = pcall(drawList, list, pull)
  ActorCards.cull(false)
  if not ok then error(err, 0) end
end

local function provider(field)
  return function(fn)
    if fn ~= nil and type(fn) ~= "function" then return false end
    ActorCards[field] = fn
    return true
  end
end

function ActorCards.exports()
  return {
    api = ActorCards.API,
    models = provider("modeler"),
    extra = provider("extras"),
    newMesh = function(verts, indices) return Voxel3D.newMesh(verts, indices) end,
    Mat4 = V.require("Mat4"),
    FORMAT = Voxel3D.FORMAT,
    capturing = function()
      return ActorCards.active ~= nil
    end,
    card = function(spec)
      local A = ActorCards.active
      if not A then return false end
      local ok, taken = pcall(A.card, spec)
      return ok and taken == true
    end,
  }
end

return ActorCards
