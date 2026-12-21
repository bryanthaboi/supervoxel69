local V = ...

local Mat4 = V.require("Mat4")
local Voxel3D = V.require("Voxel3D")
local VoidBlend = V.require("VoidBlend")
local ChunkMesher = V.require("ChunkMesher")
local MeshPrefetchPolicy = V.require("MeshPrefetchPolicy")
local AtlasPrewarmPolicy = V.require("AtlasPrewarmPolicy")
local SpriteBillboards = V.require("SpriteBillboards")
local ActorCards = V.require("ActorCards")
local TileShape = V.require("TileShape")
local TerrainAtlas = V.require("TerrainAtlas")
local Voxel = V.require("VoxelState")
local Sky = V.require("Sky")
local Water = V.require("Water")
local DayNight = V.require("DayNight")
local MapAtmos = V.require("MapAtmos")
local VoxAssets = V.require("VoxAssets")
local GlassMask = V.require("GlassMask")
local PaletteFX = require("src.render.PaletteFX")
local RuntimeHooks = V.require("RuntimeHooks")

local VoxelScene = {}

ChunkMesher.setPaged(true)

local warned = {}

local function warnOnce(msg)
  if warned[msg] then return end
  warned[msg] = true
  local log = V.mod and V.mod.log
  if log and log.warn then pcall(log.warn, log, "%s", msg) end
  V.require("Diag").report("scene", msg)
end

local function modeColors(paletteFor, map)
  local c = paletteFor and paletteFor(map) or nil
  if c and (c.bg or c.obj) then return nil end
  return PaletteFX.effectiveColors(c)
end

local function voxelColors(paletteFor, map, shade, world, daytime)
  if V.generation == 2 then return V.require("GoldAtlas").colors(map, world, daytime) end
  local c = paletteFor and paletteFor(map) or nil
  if c and (c.bg or c.obj) then return c end
  if PaletteFX.usesGbcPack and PaletteFX.usesGbcPack()
      and map and map.tileset and map.renderer
      and type(PaletteFX.worldGroupColors) == "function" then
    local data = map.renderer.data
    local world = PaletteFX.worldGroupColors(data, map.tileset.id, map.id, nil, shade ~= nil)
    if world then
      local rows = {}
      for i, row in ipairs(world) do rows[i] = PaletteFX.permute(row, shade) end
      return { world = rows }
    end
  end
  return PaletteFX.effectiveColors(c)
end

VoxelScene._modeColors = modeColors
VoxelScene._voxelColors = voxelColors

local SKY_SHADES = { { 222, 242, 255 }, { 135, 196, 240 },
                     { 64, 120, 192 }, { 16, 40, 80 } }
local SKY_SHADE = 2

local function skyRamp()
  return PaletteFX.effectiveColors(SKY_SHADES) or SKY_SHADES
end

local SKY_FADE_DEG = 8

local function skyStrength(angleRad)
  local deg = math.deg(angleRad or 0)
  if deg <= 0 then return 0 end
  local t = deg / SKY_FADE_DEG
  return t < 1 and t or 1
end

local function skyShadeInto(out, shade, alpha)
  local shades = skyRamp()
  local c = shades[shade] or SKY_SHADES[shade] or SKY_SHADES[SKY_SHADE]
  out[1], out[2], out[3], out[4] = c[1] / 255, c[2] / 255, c[3] / 255, alpha or 1
  return out
end

function VoxelScene.skyShade(shade, alpha)
  return skyShadeInto({}, shade, alpha)
end

local function skyColorInto(out, map, t)
  if not (map and map.def and RuntimeHooks.isOutdoor(map.def)) then return nil end
  if not t or t <= 0 then return nil end
  local sky = skyShadeInto(out, SKY_SHADE, t)
  local haze = Sky.haze()
  if haze then sky[1], sky[2], sky[3] = haze[1], haze[2], haze[3] end
  return sky
end

function VoxelScene.skyColor(map, t)
  return skyColorInto({}, map, t)
end

local skyBuf, voidBuf = {}, {}

local function voidFor(map)
  if not (map and map.def) or RuntimeHooks.isOutdoor(map.def) then return nil end
  local ec = Voxel3D.edgeColor
  if not (ec and ec[4] and ec[4] > 0 and ec[1] + ec[2] + ec[3] > 0) then return nil end
  voidBuf[1], voidBuf[2], voidBuf[3], voidBuf[4] = ec[1], ec[2], ec[3], 1
  return voidBuf
end

local function skyFor(map)
  skyBuf.bands = nil
  local sky = skyColorInto(skyBuf, map, skyStrength(Voxel.angle))
  if not sky then return voidFor(map) end
  return Sky.dress(sky)
end

VoxelScene._skyFor = skyFor
VoxelScene._skyStrength = skyStrength

local YAW = {
  down = 0,
  up = math.pi,
  right = math.pi / 2,
  left = -math.pi / 2,
}

local FieldBall = V.generation ~= 3 and V.require("FieldBall")
local roomConsole = V.generation == 2 and V.require("RoomConsole")
local fieldProps = V.generation == 2 and V.require("FieldProps")
local function propMesh(def)
  if FieldBall and FieldBall.matches(def) then return FieldBall.field() end
  if fieldProps then return fieldProps.mesh(def.id) or roomConsole(def.id) end
end

local function groundAt(map, cellX, cellY, sprite)
  if fieldProps and sprite and sprite.def.id == "SPRITE_POKEDEX" and fieldProps.bookHeight[map.id] then
    return fieldProps.bookHeight[map.id]
  end
  if FieldBall and sprite and FieldBall.matches(sprite.def) then
    local shapes = TileShape.forMap(map)
    local x, y = cellX * 2, cellY * 2 + 1
    local shape = TileShape.at(map, shapes, map:tileAt(x, y), x, y)
    if shape and shape.class == "table" then return shape.h end
  end
  if V.require("ShipPorts")[map.id] then
    local h = V.require("Ships").portHeight(map, cellX * 16 + 8, cellY * 16 + 8)
    if h then return h end
  end
  return TileShape.groundAt(map, cellX, cellY)
end

VoxelScene.YAW = YAW
VoxelScene.groundAt = groundAt

function VoxelScene.pull(a)
  return 6 + math.max(0, 16 * math.cos(a) - 8) / math.max(math.sin(a), 0.2)
end

local SR = nil

local function frameFor(def, facing, phase, flip, override, sprite)
  SR = SR or require("src.render.SpriteRenderer")
  if override and sprite and sprite.frames and sprite.frames[override] then
    return override, false
  end
  local frame, mirror = 0, false
  if (def.frames or 1) > 1 then
    frame = (def.walker and phase == 1) and SR.WALK[facing]
            or SR.STAND[facing]
    mirror = facing == "right"
      or ((facing == "down" or facing == "up") and phase == 1 and flip)
  end
  return frame, mirror
end

VoxelScene.spriteLean = nil

local function leanAngle()
  return VoxelScene.spriteLean or Voxel.angle
end

local billboardMat = Mat4.identity()
local figureMat = Mat4.identity()
local spriteVoxMat = Mat4.identity()

local nbMatrices = {}
for i = 1, 16 do
  nbMatrices[i] = Mat4.identity()
end

local function nbTransform(i, ox, oy)
  local m = nbMatrices[i]
  if not m then
    m = Mat4.identity()
    nbMatrices[i] = m
  end
  return Mat4.translateInPlace(m, ox, 0, oy)
end

local function billboardMatrix(px, py, y, mirror)
  Mat4.translateInPlace(billboardMat, px + 8, y, py + 8)
  Mat4.rotateXInPlace(Mat4.scratch1, leanAngle() - math.pi / 2)
  Mat4.mulInPlace(billboardMat, billboardMat, Mat4.scratch1)
  if mirror then
    Mat4.scaleInPlace(Mat4.scratch1, -1, 1, 1)
    Mat4.mulInPlace(billboardMat, billboardMat, Mat4.scratch1)
  end
  Mat4.translateInPlace(Mat4.scratch1, -8, 0, 0)
  Mat4.mulInPlace(billboardMat, billboardMat, Mat4.scratch1)
  return billboardMat
end

local function billboardPull()
  return VoxelScene.pull(math.max(leanAngle(), 0.05))
end

local function figureMatrix(f, offX, offZ)
  Mat4.translateInPlace(figureMat, f.wx + offX, f.y, f.wz + offZ)
  Mat4.rotateXInPlace(Mat4.scratch1, leanAngle() - math.pi / 2)
  Mat4.mulInPlace(figureMat, figureMat, Mat4.scratch1)
  return figureMat
end

local warpShade

local function drawEntity(sprite, px, py, facing, phase, flip, gh, colors,
                          lift, voxColors, override)
  local def = sprite.def
  local y = gh + (lift or 0)
  local voxName = VoxAssets.forSprite(def.image)
  if voxName then
    local mesh = VoxAssets.mesh(voxName)
    if mesh then
      local ox, oz = VoxAssets.spriteOrigin(voxName, px, py)
      Mat4.translateInPlace(spriteVoxMat, ox, y, oz)
      Voxel3D.draw(mesh, VoxAssets.texture(voxColors or colors), spriteVoxMat, 0)
      return true
    end
  end
  local tex = TerrainAtlas.forSprite(sprite, colors, warpShade)

  local prop = propMesh(def)
  if prop then
    Mat4.translateInPlace(spriteVoxMat, px + 8, y, py + 8)
    Voxel3D.draw(prop, tex, spriteVoxMat, 0, FieldBall and FieldBall.outline(prop))
    return true
  end
  local frame, mirror = frameFor(def, facing, phase, flip, override, sprite)
  local mesh = SpriteBillboards.mesh(def, frame)
  if not mesh then return false end
  Voxel3D.draw(mesh, tex, billboardMatrix(px, py, y, mirror),
               billboardPull())
  return true
end

VoxelScene.drawEntity = drawEntity

local function drawCard(p, i)
  local mesh = ActorCards.billboard(i, p.card)
  if not mesh then return false end
  Voxel3D.draw(mesh, p.card.image, billboardMatrix(p.px, p.py, p.gh + (p.lift or 0), false),
               billboardPull())
  return true
end

local function drawGhost(p, i)
  if p.models then return ActorCards.drawModels(p.models, p.models.xray) end
  if p.card then return drawCard(p, i) end
  local def = p.sprite.def
  if VoxAssets.forSprite(def.image) or propMesh(def) then return end
  local frame, mirror = frameFor(def, p.facing, p.phase, p.flip,
                                 p.frameOverride, p.sprite)
  local mesh = SpriteBillboards.mesh(def, frame)
  if not mesh then return end
  local tex = TerrainAtlas.forSprite(p.sprite, p.colors, warpShade)
  local y = p.gh + (p.lift or 0)
  Voxel3D.draw(mesh, tex, billboardMatrix(p.px, p.py, y, mirror),
               billboardPull())
end

local lastCanopyVoxelPeriod = nil

local function refreshCanopyVoxelPeriod()
  local period = DayNight.voxelPeriod()
  if lastCanopyVoxelPeriod == nil then
    lastCanopyVoxelPeriod = period
    return
  end
  if period == lastCanopyVoxelPeriod then return end
  lastCanopyVoxelPeriod = period
  if ChunkMesher.seen("VIRIDIAN_FOREST") then
    ChunkMesher.refresh("VIRIDIAN_FOREST")
  end
end

VoxelScene.PROP_PULL = 1
VoxelScene.EDGE_MARGIN = { 160, 128, 96, 64, 128 }
VoxelScene.FADE_IN = 0.35
VoxelScene.REQUEST_SLACK = 96
VoxelScene.KEEP_SLACK = 256
VoxelScene.HEIGHT_MIN = -64
VoxelScene.HEIGHT_MAX = 256
VoxelScene.BOX_SLACK = 24

local lastVW, lastVH = 320, 288

function VoxelScene.edgeReach(vw, vh, level)
  vw, vh = vw or lastVW, vh or lastVH
  local margin = VoxelScene.EDGE_MARGIN[level or Voxel.level or 1]
                 or VoxelScene.EDGE_MARGIN[1]
  return 0.5 * math.sqrt(vw * vw + vh * vh) + margin
end

local function rectDistance(x, z, x0, z0, x1, z1)
  local dx = x < x0 and (x0 - x) or (x > x1 and (x - x1) or 0)
  local dz = z < z0 and (z0 - z) or (z > z1 and (z - z1) or 0)
  return math.sqrt(dx * dx + dz * dz)
end

local function focusOf(state)
  local p = state.player
  if p and p.px and p.py then return p.px + 8, p.py + 8 end
  local cam = state.camera
  if cam then return cam.x + lastVW / 2, cam.y + lastVH / 2 end
  return 0, 0
end

local nbIds = {}
local nbCount = -1
local nbMapId = nil
local masks = {}
local priorities = {}
local inReach = {}
local liveCount = -1
local nbMesh, nbWater = {}, {}
local arrival = {}

local clock = (love and love.timer and love.timer.getTime) or os.clock

local function veilFor(id, present, wanted)
  local a = arrival[id]
  if not present then
    if wanted and not Voxel.loading then arrival[id] = "missing" end
    return 1
  end
  if a == "missing" then
    a = clock()
    arrival[id] = a
  end
  if type(a) ~= "number" then return 0 end
  local t = (clock() - a) / VoxelScene.FADE_IN
  if t >= 1 then
    arrival[id] = true
    return 0
  end
  return 1 - t * t * (3 - 2 * t)
end

local function neighborsChanged(state)
  local list = state.neighbors
  local n = list and #list or 0
  if n ~= nbCount or nbMapId ~= state.map.id then return true end
  for i = 1, n do
    local nb = list[i]
    local entry = nbIds[i]
    if entry[1] ~= nb.map.id or entry[2] ~= nb.ox or entry[3] ~= nb.oy then
      return true
    end
  end
  return false
end

local function rebuildNeighbors(state)
  local list = state.neighbors
  local n = list and #list or 0
  nbCount, nbMapId = n, state.map.id
  for i = #masks, 1, -1 do masks[i] = nil end
  for i = 1, n do
    local nb = list[i]
    local entry = nbIds[i] or {}
    entry[1], entry[2], entry[3] = nb.map.id, nb.ox, nb.oy
    nbIds[i] = entry
    masks[i] = { nb.ox, nb.oy,
                 nb.ox + nb.map.def.width * 32,
                 nb.oy + nb.map.def.height * 32 }
  end
  for i = n + 1, #nbIds do nbIds[i] = nil end
  local keep = {}
  for i = 1, n do keep[list[i].map.id] = true end
  for id in pairs(arrival) do
    if not keep[id] then arrival[id] = nil end
  end
  local p = MeshPrefetchPolicy.neighborPriorities(state.map, list)
  for i = #priorities, 1, -1 do priorities[i] = nil end
  for i = 1, n do priorities[i] = p[i] end
  for i = #inReach, 1, -1 do inReach[i] = nil end
  liveCount = -1
end

local function updateReach(state)
  local list = state.neighbors
  local n = list and #list or 0
  local fx, fz = focusOf(state)
  local reach = VoxelScene.edgeReach()
  local changed = false
  for i = 1, n do
    local nb = list[i]
    local d = rectDistance(fx, fz, nb.ox, nb.oy,
                           nb.ox + nb.map.def.width * 32,
                           nb.oy + nb.map.def.height * 32)
    local was = inReach[i]
    local now
    if was then
      now = d <= reach + VoxelScene.KEEP_SLACK
    else
      now = d <= reach + VoxelScene.REQUEST_SLACK
    end
    if now ~= was then
      inReach[i] = now
      changed = true
    end
  end
  return changed
end

local function refreshLive(state)
  local live = { [state.map.id] = true }
  local list = state.neighbors
  for i = 1, list and #list or 0 do
    if inReach[i] then live[list[i].map.id] = true end
  end
  ChunkMesher.setLive(live)
  for _, map in ipairs(AtlasPrewarmPolicy.maps(state.map, state.neighbors)) do
    TerrainAtlas.prewarm(map)
  end
  liveCount = 0
end

function VoxelScene.prefetch(state)
  refreshCanopyVoxelPeriod()

  if neighborsChanged(state) then rebuildNeighbors(state) end
  if updateReach(state) or liveCount < 0 then refreshLive(state) end

  ChunkMesher.request(state.map, "body", nil, true, false,
                      MeshPrefetchPolicy.CURRENT_BODY)
  ChunkMesher.request(state.map, "ring", masks, true, false,
                      MeshPrefetchPolicy.CURRENT_RING)
  ChunkMesher.await(state.map)
  local terrain = ChunkMesher.pages(state.map, "body")
  local water = ChunkMesher.pages(state.map, "bodyWater")
  local ring = ChunkMesher.pages(state.map, "ring")
  local ringWater = ChunkMesher.pages(state.map, "ringWater")
  local list = state.neighbors
  local n = list and #list or 0
  for i = 1, n do
    local nb = list[i]
    if inReach[i] then
      ChunkMesher.request(nb.map, "body", nil, false, false, priorities[i])
      nbMesh[i] = ChunkMesher.pages(nb.map, "body")
      nbWater[i] = ChunkMesher.pages(nb.map, "bodyWater")
    else
      nbMesh[i], nbWater[i] = nil, nil
    end
  end
  for i = n + 1, #nbMesh do nbMesh[i] = nil end
  for i = n + 1, #nbWater do nbWater[i] = nil end
  if Voxel.loading and Voxel.loadingMap ~= state.map.id then
    Voxel.finishLoading()
  end
  local pending = ChunkMesher.jobPending(state.map.id)
  if not terrain and pending then
    Voxel.beginLoading(state.map.id)
  elseif Voxel.loading and Voxel.loadingMap == state.map.id
      and (terrain or not pending) then
    Voxel.finishLoading(state.map.id)
  end
  Voxel.ready = terrain ~= nil and not Voxel.loading
  return terrain, nbMesh, water, nbWater, ring, ringWater
end

local infos = {}
local infoCount = 0
local frameNo = 0

local function colorsSame(a, b)
  if a == b then return true end
  if not (a and b) then return false end
  for i = 1, 4 do
    local x, y = a[i], b[i]
    if x ~= y then
      if not (x and y) or x[1] ~= y[1] or x[2] ~= y[2] or x[3] ~= y[3] then
        return false
      end
    end
  end
  return true
end

local function copyColors(dst, src)
  if not src then return nil end
  dst = dst or {}
  for i = 1, 4 do
    local c = src[i]
    if c then
      local d = dst[i] or {}
      d[1], d[2], d[3] = c[1], c[2], c[3]
      dst[i] = d
    else
      dst[i] = nil
    end
  end
  return dst
end

local function infoFor(map, paletteFor, world)
  local id = map.id
  local info = infos[id]
  if not info then
    info = { snap = nil }
    infos[id] = info
    infoCount = infoCount + 1
  end
  if info.frame == frameNo and info.map == map then return info end
  info.frame = frameNo
  local sameMap = info.map == map
  info.map = map
  local colors = modeColors(paletteFor, map)
  local gbc = PaletteFX.usesGbcPack() and true or false
  local mode = PaletteFX.mode
  local gold = V.generation == 2 and require("src.render.GbcPalette")
  local daytime = gold and V.require("GoldAtlas").daytimeFor(world, world.map)
  local flicker = daytime == "DARK" and world.flickerPhase
  local shade = warpShade or (gold and gold.bgp) or PaletteFX.shadeMap()
  if gold then mode = gold.mode end
  local ramp = gold and gold.customRamp
  if not (sameMap and info.ready and info.gbc == gbc and info.mode == mode
          and info.daytime == daytime and info.flicker == flicker and info.ramp == ramp
          and info.shade == shade and info.dark == PaletteFX.darkWorld()
          and colorsSame(info.snap, colors)) then
    info.ready, info.gbc, info.mode = true, gbc, mode
    info.snap = copyColors(info.snap, colors)
    info.colors = info.snap
    info.daytime, info.flicker, info.ramp = daytime, flicker, ramp
    info.shade, info.dark = shade, PaletteFX.darkWorld()
    info.dirty = true
    info.voxColors = voxelColors(paletteFor, map, shade, world, daytime)
    info.voxTex = nil
    info.border = nil
  end
  if info.voxTex == nil then
    info.voxTex = VoxAssets.texture(info.voxColors) or false
  end
  info.atlas = TerrainAtlas.bind(info, map, info.colors, info.voxColors)
  info.spriteColors = info.snap
  return info
end

local function trimInfos(state)
  if infoCount <= 24 then return end
  local keep = state.map.id
  for id, info in pairs(infos) do
    if id ~= keep and info.frame ~= frameNo then
      infos[id] = nil
      infoCount = infoCount - 1
    end
  end
end

local cur = {
  state = nil, terrain = nil, water = nil, ring = nil, ringWater = nil,
  info = nil, nbInfo = {}, nbVisible = {},
  nbVeil = {},
}

local pool = {}
local posed = {}
local posedCount = 0
local me = nil
local firstMember, focusTag

local function poseRecord(i)
  local p = pool[i]
  if not p then
    p = {}
    pool[i] = p
  end
  return p
end

local function askModels(p, e)
  p.models = nil
  if p.card or not ActorCards.modeler then return end
  local sprite = p.sprite
  local def = sprite and sprite.def
  if not def then return end
  local q = ActorCards.pose
  local frame, mirror = frameFor(def, p.facing, p.phase, p.flip, p.frameOverride, sprite)
  q.gen, q.kind, q.id, q.def, q.sprite = V.generation, p.isPlayer and "player" or "npc", def.id, def, sprite
  q.frame, q.mirror, q.facing, q.phase, q.flip = frame, mirror, p.facing, p.phase, p.flip
  q.x, q.y, q.z = p.px + 8, p.gh + (p.lift or 0), p.py + 8
  q.isPlayer, q.entity, q.colors, q.time = p.isPlayer, e, p.colors, clock()
  p.modelBuf = p.modelBuf or {}
  local list, err = ActorCards.model(p.modelBuf)
  if err then warnOnce("actor model provider failed: " .. tostring(err)) end
  p.models = list
  if p.isPlayer then ActorCards.claimFx(list) end
end

local extraBuf = {}
local extraList = nil

local function askExtra(state)
  extraList = nil
  if not ActorCards.extras then return end
  local c = ActorCards.scene
  local pl = state.player
  c.gen, c.state, c.player, c.time, c.map = V.generation, state, pl, clock(), state.map
  c.flying, c.arriving, c.fishing = state.flyAnim ~= nil, state.flyArrive ~= nil, state.fishing ~= nil
  c.colors = cur.info and cur.info.spriteColors
  c.x, c.y, c.z = nil, nil, nil
  if pl and pl.px and pl.py and pl.cellX and pl.cellY then
    c.y = groundAt(state.map, pl.cellX, pl.cellY)
    c.x, c.z = pl.px + 8, pl.py + 8
  end
  c.ground = c.y
  local list, err = ActorCards.extra(extraBuf)
  if err then warnOnce("actor extra provider failed: " .. tostring(err)) end
  extraList = list
  ActorCards.claimFx(list)
end

local function collectPoses(state)
  posedCount = 0
  local fx = ActorCards.fx
  if fx then fx.fly, fx.rod = false, false end
  me = nil
  firstMember, focusTag = nil, nil
  local paletteFor = VoxelScene.paletteFor
  local baseInfo = cur.info
  local ghosts = state.ghosts
  for gi = 1, ghosts and #ghosts or 0 do
    local g = ghosts[gi]
    local sprite, vx, vy, facing, phase, flip = g.npc:pose()
    local gmap = g.map or state.map
    local info = (gmap == state.map) and baseInfo or infoFor(gmap, paletteFor, state.voidClock)
    posedCount = posedCount + 1
    local p = poseRecord(posedCount)
    p.sprite, p.px, p.py = sprite, vx + g.ox, g.npc.py + g.oy
    p.anchorX, p.anchorY = g.npc.px + g.ox, g.npc.py + g.oy
    p.facing, p.phase, p.flip = facing, phase, flip
    p.gh = groundAt(gmap, g.npc.cellX, g.npc.cellY, sprite)
    p.lift = g.npc.py - vy
    p.frameOverride = g.npc.frameOverride
    local hop = g.npc.hopShadowY
    if type(hop) == "number" then
      p.py, p.anchorY = hop + g.oy, hop + g.oy
      p.lift = hop - vy
    end
    p.colors, p.voxColors = info.spriteColors, info.voxColors
    p.cardBuf = p.cardBuf or {}
    p.card = ActorCards.of(g.npc, p.cardBuf)
    p.isPlayer = false
    askModels(p, g.npc)
    posed[posedCount] = p
  end
  local entities = state.entities
  for ei = 1, entities and #entities or 0 do
    local e = entities[ei]
    if e.unionOverlay then
      focusTag = e
    elseif e.unionMember or e.unionSlot then
      firstMember = firstMember or ei
    elseif not (state.flyAnim and e == state.player) then
      local sprite, vx, vy, facing, phase, flip = e:pose()
      posedCount = posedCount + 1
      local p = poseRecord(posedCount)
      p.sprite, p.px, p.py = sprite, vx, e.py
      p.anchorX, p.anchorY = e.px, e.py
      p.facing, p.phase, p.flip = facing, phase, flip
      p.gh = groundAt(state.map, e.cellX, e.cellY, sprite)
      p.lift = e.py - vy
      p.frameOverride = e.frameOverride
      local hop = e.hopShadowY
      if type(hop) == "number" then
        p.py, p.anchorY = hop, hop
        p.lift = hop - vy
      end
      p.colors, p.voxColors = baseInfo.spriteColors, baseInfo.voxColors
      p.cardBuf = p.cardBuf or {}
      p.card = ActorCards.of(e, p.cardBuf)
      p.isPlayer = e == state.player
      if p.isPlayer then me = p end
      askModels(p, e)
      posed[posedCount] = p
    end
  end
  for i = posedCount + 1, #posed do posed[i] = nil end
  askExtra(state)
end

VoxelScene._posed = function() return posed, posedCount, extraList end

VoxelScene.GLINT_RATE = 0.05
VoxelScene.GLINT_IN = 0.12
VoxelScene.GLINT_OUT = 0.08

function VoxelScene.glintStep(g, cx, cy)
  local dist = 0
  if g.x then
    dist = math.abs(cx - g.x) + math.abs(cy - g.y)
  end
  g.x, g.y = cx, cy
  g.phase = ((g.phase or 0) + dist * VoxelScene.GLINT_RATE) % (2 * math.pi)
  if dist > 0.05 then
    g.amp = math.min(1, (g.amp or 0) + VoxelScene.GLINT_IN)
  else
    g.amp = math.max(0, (g.amp or 0) - VoxelScene.GLINT_OUT)
  end
  return g
end

local glint = {}

local Buildings = V.require("Buildings")
local Occlusion = V.require("Occlusion")
local ranges = {}

local function collectRanges(sections, ox, oz, faded)
  local n = 0
  local lastEnd = nil
  for i = 1, #sections do
    local s = sections[i]
    local mn, mx = s.min, s.max
    local x0, z0 = mn[1] + ox, mn[3] + oz
    local x1, z1 = mx[1] + ox, mx[3] + oz
    local visible = Voxel3D.boxVisible(x0, mn[2] - 8, z0, x1, mx[2] + 8, z1)
    if visible and s.count > 0 and (not faded or Occlusion.intersects(x0, z0, x1, z1)) then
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

local function drawPage(mesh, sections, tex, model, ox, oz, pull, faded)
  if not mesh then return end
  if sections then
    local n = collectRanges(sections, ox, oz, faded)
    if n == 0 then return end
    Voxel3D.drawRanges(ranges, n, mesh, tex, model, pull)
    return
  end
  Voxel3D.draw(mesh, tex, model, pull)
end

local function drawCulled(pages, tex, model, ox, oz, pull)
  if not pages then return end
  for i = 1, #pages do
    local page = pages[i]
    drawPage(page.mesh, page.sections, tex, model, ox, oz, pull)
  end
end

local function mapBox(map, ox, oz, slack)
  local def = map.def
  local s = VoxelScene.BOX_SLACK + (slack or 0)
  return ox - s, VoxelScene.HEIGHT_MIN, oz - s,
         ox + def.width * 32 + s, VoxelScene.HEIGHT_MAX, oz + def.height * 32 + s
end

local function mapInView(map, ox, oz)
  return Voxel3D.boxVisible(mapBox(map, ox, oz))
end

local function figureVisible(f, ox, oz)
  local x0, x1 = f.wx + ox - 16, f.wx + ox + (f.w or 32) + 16
  local z0, z1 = f.wz + oz - 160, f.wz + oz + 32
  local y0, y1 = f.y - 16, f.y + 160
  return Voxel3D.boxVisible(x0, y0, z0, x1, y1, z1)
end

local function drawFigures(map, ox, oz, atlas, figPull)
  local list = ChunkMesher.figures(map)
  if not list then return end
  for i = 1, #list do
    local f = list[i]
    if figureVisible(f, ox, oz) then
      Voxel3D.draw(f.mesh, atlas, figureMatrix(f, ox, oz), figPull)
    end
  end
end

VoxelScene.MODEL_REACH = 24

local function poseBox(p)
  if p.models then
    local r = VoxelScene.MODEL_REACH + 16
    local x, z, y = p.px + 8, p.py + 8, p.gh + (p.lift or 0)
    return x - r, math.min(p.gh, y) - 8, z - r - VoxelScene.MODEL_REACH,
           x + r, y + VoxelScene.MODEL_REACH * 2 + 16, z + r
  end
  local c = p.card
  if c then
    local y = p.gh + (p.lift or 0)
    return p.px + 8 - c.left - 16, math.min(p.gh, y) - c.down - 8, p.py - c.up - 16,
           p.px + 8 + c.right + 16, y + c.up + 16, p.py + 32
  end
  local def = p.sprite.def
  local fw, fh = def.frameWidth or 16, def.frameHeight or 16
  local y = p.gh + (p.lift or 0)
  return p.px + 8 - fw * 0.5 - 16, math.min(p.gh, y) - 8, p.py - fh - 16,
         p.px + 8 + fw * 0.5 + 16, y + fh + 16, p.py + 32
end

local function poseInView(p)
  return Voxel3D.boxVisible(poseBox(p))
end

local unionShader
local function drawUnionEntity(map, e, anchor)
  local h = groundAt(map, anchor.cellX, anchor.cellY)
  Voxel3D.U.mat(unionShader, "model", billboardMatrix(anchor.px, anchor.py, h))
  if e.unionSlot then
    e:draw(-anchor.px, -anchor.py, 1)
  else
    e:draw(anchor.px, anchor.py)
  end
end

local function drawUnion(state)
  local G = love.graphics
  unionShader = unionShader or G.newShader([[
    uniform mat4 vp;
    uniform mat4 model;
    uniform vec3 eye;
    uniform float pull;
    vec4 position(mat4 transform_projection, vec4 vertex_position) {
      vec4 p = TransformMatrix * vertex_position;
      p.y = 12.0 - p.y;
      vec4 w = model * p;
      w.xyz += normalize(eye - w.xyz) * pull;
      return vp * w;
    }
  ]])
  G.origin()
  G.setShader(unionShader)
  G.setDepthMode("lequal", false)
  Voxel3D.U.mat(unionShader, "vp", Voxel3D.vp)
  Voxel3D.U.v3(unionShader, "eye", Voxel3D.eye)
  Voxel3D.U.num(unionShader, "pull", billboardPull())
  for i = firstMember, #state.entities do
    local e = state.entities[i]
    if e.unionMember or e.unionSlot then drawUnionEntity(state.map, e, e) end
  end
  if focusTag and focusTag.presence.focus then
    drawUnionEntity(state.map, focusTag, focusTag.presence.focus)
  end
end

local function drawPose(p, i)
  if p.models then
    ActorCards.drawModels(p.models, 0)
  elseif p.card then
    drawCard(p, i)
  else
    drawEntity(p.sprite, p.px, p.py, p.facing, p.phase, p.flip, p.gh,
               p.colors, p.lift, p.voxColors, p.frameOverride)
  end
end

local function drawCast(state)
  Voxel3D.glass(false)
  for i = 1, posedCount do
    local p = posed[i]
    if poseInView(p) then
      local ok, err = pcall(drawPose, p, i)
      if not ok then
        pcall(ActorCards.cull, false)
        warnOnce("actor draw failed: " .. tostring(err))
      end
    end
  end
  if extraList then
    local ok, err = pcall(ActorCards.drawModels, extraList, 0)
    if not ok then warnOnce("actor extra draw failed: " .. tostring(err)) end
  end
  if firstMember then
    love.graphics.push("all")
    local ok, err = pcall(drawUnion, state)
    love.graphics.pop()
    if not ok then error(err, 0) end
  end
  Voxel3D.glass(true)
  local figPull = billboardPull()
  drawFigures(state.map, 0, 0, cur.info.atlas, figPull)
  local list = state.neighbors
  for i = 1, list and #list or 0 do
    if cur.nbVisible[i] then
      local nb = list[i]
      Voxel3D.veil = cur.nbVeil[i]
      drawFigures(nb.map, nb.ox, nb.oy, cur.nbInfo[i].atlas, figPull)
      Voxel3D.veil = 0
    end
  end
end

local waterCtx = {}
local waterDraws = {}
local waterCount = 0

local function queuePage(mesh, sections, atlas, model, ox, oz, veil, ring)
  if not mesh then return end
  local n = 0
  if sections then
    n = collectRanges(sections, ox, oz)
    if n == 0 then return end
  end
  waterCount = waterCount + 1
  local d = waterDraws[waterCount]
  if not d then
    d = { ranges = {} }
    waterDraws[waterCount] = d
  end
  d.ring = ring
  d.mesh, d.atlas, d.model, d.n, d.veil = mesh, atlas, model, n, veil or 0
  for i = 1, n * 2 do d.ranges[i] = ranges[i] end
end

local function queueWater(pages, atlas, model, ox, oz, veil, ring)
  if not pages then return end
  for i = 1, #pages do
    local page = pages[i]
    queuePage(page.mesh, page.sections, atlas, model, ox, oz, veil, ring)
  end
end

local waterModels = {}
for i = 1, 16 do waterModels[i] = Mat4.identity() end

local function runWater(profile)
  if waterCount == 0 then return end
  local plain = true
  if Water.enabled() and Voxel3D.depthReadable() then
    local level = Water.level()
    local mirror, depth = Voxel3D.beginWater(level >= 2)
    if depth then
      local w, h = Voxel3D.size()
      local ctx = waterCtx
      ctx.reflect, ctx.depth = mirror or false, depth
      ctx.vp, ctx.eye = Voxel3D.vp, Voxel3D.eye
      ctx.w, ctx.h = w, h
      ctx.cell, ctx.fov = Voxel3D.cell, Voxel3D.fovY
      ctx.skyEdge, ctx.grid = Voxel3D.skyEdge, false
      ctx.lookFlat, ctx.descent = Voxel3D.lookFlat, Voxel3D.descent
      if Water.begin(ctx, profile) then
        for i = 1, waterCount do
          local d = waterDraws[i]
          Voxel3D.veil, Voxel3D.ring = d.veil, d.ring
          if d.n > 0 then
            Water.drawRanges(d.ranges, d.n, d.mesh, d.atlas, d.model)
          else
            Water.draw(d.mesh, d.atlas, d.model)
          end
        end
        Voxel3D.veil = 0
        Water.finish()
        plain = false
      end
    end
    Voxel3D.endWater()
  end
  if plain then
    for i = 1, waterCount do
      local d = waterDraws[i]
      Voxel3D.veil, Voxel3D.ring = d.veil, d.ring
      if d.n > 0 then
        Voxel3D.drawRanges(d.ranges, d.n, d.mesh, d.atlas, d.model)
      else
        Voxel3D.draw(d.mesh, d.atlas, d.model)
      end
    end
    Voxel3D.veil = 0
  end
end

local function decalPass()
  Voxel3D.beginBlobs()
  SpriteBillboards.blobBegin()
  local eps = Voxel3D.BLOB_EPS
  for i = 1, posedCount do
    local p = posed[i]
    if poseInView(p) and not (p.card and not p.card.shadow)
        and not (p.models and not p.models.shadow) then
      local x, z = Voxel3D.blobPosition(p.anchorX or p.px, p.anchorY or p.py)
      SpriteBillboards.blobAdd(x + 8, p.gh + eps, z + 8)
    end
  end
  local mesh = SpriteBillboards.blobMesh()
  if mesh then Voxel3D.draw(mesh, nil, nil, Voxel3D.BLOB_PULL) end
  Voxel3D.endBlobs()
end

local function ghostPass()
  Voxel3D.beginGhost()
  for i = 1, posedCount do
    local p = posed[i]
    if poseInView(p) then drawGhost(p, i) end
  end
  if extraList then ActorCards.drawModels(extraList, extraList.xray) end
  Voxel3D.endGhost()
end

local cutMaps = {}

local function cutEntry(n, map, ox, oz)
  local e = cutMaps[n]
  if not e then
    e = {}
    cutMaps[n] = e
  end
  e.boxes = Occlusion.attach(Buildings.footprints(map), map.def.warps, 16)
  e.ox, e.oz = ox, oz
  return e.boxes and #e.boxes or 0
end

local function fadeBuildings(state)
  local map = state.map
  Occlusion.beginFrame()
  local outdoor = RuntimeHooks.isOutdoor(map.def) == true
  local n, total = 0, 0
  if outdoor then
    n = 1
    total = cutEntry(1, map, 0, 0)
    local list = state.neighbors
    for i = 1, list and #list or 0 do
      local nb = list[i]
      if cur.nbVisible[i] and nb.map.def and RuntimeHooks.isOutdoor(nb.map.def) == true then
        n = n + 1
        total = total + cutEntry(n, nb.map, nb.ox, nb.oy)
      end
    end
  end
  for i = #cutMaps, n + 1, -1 do cutMaps[i] = nil end
  if outdoor then
    Occlusion.visitMaps(cutMaps, Voxel3D.eye, me and me.px + 8,
                        me and me.gh + (me.lift or 0), me and me.py + 8, false, love.timer.getDelta())
  end
  Voxel3D.setCut(Occlusion.count, Occlusion.out, Buildings.FACADE_THRESHOLD)
  Voxel3D.cutting(Occlusion.count > 0)
  V.require("Diag").cut(map.id, "cut_outdoor", outdoor, total, me ~= nil, Occlusion.count)
end

local function drawFaded(state)
  local list = state.neighbors
  for pass = 1, 2 do
    if not Voxel3D.beginCutGhost(pass == 1) then break end
    for i = 1, #cur.terrain do
      local page = cur.terrain[i]
      drawPage(page.mesh, page.sections, cur.info.atlas, nil, 0, 0, nil, true)
    end
    for i = 1, list and #list or 0 do
      local pages = nbMesh[i]
      if cur.nbVisible[i] and pages then
        local nb = list[i]
        local m = nbTransform(i, nb.ox, nb.oy)
        Voxel3D.veil = cur.nbVeil[i]
        for k = 1, #pages do
          local page = pages[k]
          drawPage(page.mesh, page.sections, cur.nbInfo[i].atlas, m, nb.ox, nb.oy, nil, true)
        end
        Voxel3D.veil = 0
      end
    end
  end
  Voxel3D.veil = 0
  Voxel3D.endCutGhost()
end

local function drawScene(state)
  local info = cur.info
  local list = state.neighbors
  local nbn = list and #list or 0
  fadeBuildings(state)
  drawCulled(cur.terrain, info.atlas, nil, 0, 0)
  Voxel3D.cutting(false)
  drawCulled(ChunkMesher.pages(state.map, "vox"),
             info.voxTex or nil, nil, 0, 0)
  Voxel3D.ring = true
  drawCulled(cur.ring, info.atlas, nil, 0, 0)
  drawCulled(ChunkMesher.pages(state.map, "ringVox"),
             info.voxTex or nil, nil, 0, 0)
  Voxel3D.ring = false
  for i = 1, nbn do
    if cur.nbVisible[i] then
      local nb = list[i]
      local nbInfo = cur.nbInfo[i]
      local m = nbTransform(i, nb.ox, nb.oy)
      Voxel3D.veil = cur.nbVeil[i]
      drawCulled(ChunkMesher.pages(nb.map, "vox"),
                 nbInfo.voxTex or nil, m, nb.ox, nb.oy)
      Voxel3D.cutting(Occlusion.count > 0)
      drawCulled(nbMesh[i], nbInfo.atlas, m, nb.ox, nb.oy)
      Voxel3D.cutting(false)
      Voxel3D.veil = 0
    end
  end

  if state.drawHealer then state.drawHealer() end

  if not pcall(decalPass) then
    pcall(Voxel3D.endBlobs)
    warnOnce("actor decal pass aborted")
  end

  if V.require("ShipPorts")[state.map.id] then V.require("Ships").port(state, info.atlas, me) end
  drawCast(state)

  waterCount = 0
  queueWater(cur.water, info.atlas, nil, 0, 0)
  queueWater(cur.ringWater, info.atlas, nil, 0, 0, 0, true)
  for i = 1, nbn do
    if cur.nbVisible[i] and nbWater[i] then
      local nb = list[i]
      local m = Mat4.translateInPlace(waterModels[i] or Mat4.identity(), nb.ox, 0, nb.oy)
      waterModels[i] = m
      queueWater(nbWater[i], cur.nbInfo[i].atlas, m, nb.ox, nb.oy,
                 cur.nbVeil[i])
    end
  end
  runWater(Water.profileFor(state.map.tileset and state.map.tileset.id))
  Voxel3D.ring = false

  Voxel3D.glass(false)

  if Occlusion.count > 0 and not pcall(drawFaded, state) then Voxel3D.endCutGhost() end
  if (posedCount > 0 or extraList) and not pcall(ghostPass) then Voxel3D.endGhost() end

  local pull = VoxelScene.PROP_PULL
  drawCulled(ChunkMesher.pages(state.map, "grass"),
             info.atlas, nil, 0, 0, pull)
  drawCulled(ChunkMesher.pages(state.map, "flowers"),
             info.atlas, nil, 0, 0, pull)
  for i = 1, nbn do
    if cur.nbVisible[i] then
      local nb = list[i]
      local nbInfo = cur.nbInfo[i]
      local m = nbTransform(i, nb.ox, nb.oy)
      Voxel3D.veil = cur.nbVeil[i]
      drawCulled(ChunkMesher.pages(nb.map, "grass"),
                 nbInfo.atlas, m, nb.ox, nb.oy, pull)
      drawCulled(ChunkMesher.pages(nb.map, "flowers"),
                 nbInfo.atlas, m, nb.ox, nb.oy, pull)
      Voxel3D.veil = 0
    end
  end
end

local function borderRGB(state)
  local info = cur.info
  if info.border == nil then
    local br, bg, bb = TerrainAtlas.borderColor(state.map, info.binding)
    info.border = br and { br, bg, bb } or false
  end
  if info.border then return info.border[1], info.border[2], info.border[3] end
  local fromMesher = ChunkMesher.borderColor
  if not fromMesher then return nil end
  local ok, cr, cg, cb = pcall(fromMesher, state.map)
  if not ok then return nil end
  if type(cr) == "table" then return cr[1], cr[2], cr[3] end
  return cr, cg, cb
end

function VoxelScene.fogSpan()
  local radius = ChunkMesher.borderRadius and ChunkMesher.borderRadius() or 0
  local stop = math.max(8, radius * 8)
  return stop * 0.5, stop
end

local function setEdge(state)
  local r, g, b = borderRGB(state)
  local def = state.map.def
  if not (r and def) then
    Voxel3D.setEdge()
    Voxel3D.setEdgeBox()
    return
  end
  r, g, b = VoidBlend.update(state, cur.info.binding and cur.info.binding.image or cur.info.atlas, r, g, b)
  local tint = Voxel3D.tint
  if tint then r, g, b = r * tint[1], g * tint[2], b * tint[3] end
  Voxel3D.setEdge(r, g, b)
  local start, stop = VoxelScene.fogSpan()
  Voxel3D.setEdgeBox(0, 0, def.width * 32, def.height * 32, start, stop)
end

local function resolveFrame(state, paletteFor, vw, vh)
  frameNo = frameNo + 1
  lastVW, lastVH = vw, vh
  cur.state = state
  cur.info = infoFor(state.map, paletteFor, state.voidClock)
  local list = state.neighbors
  local n = list and #list or 0
  for i = 1, n do
    local nb = list[i]
    local visible = nbMesh[i] ~= nil
    cur.nbVeil[i] = veilFor(nb.map.id, visible, inReach[i])
    cur.nbInfo[i] = infoFor(nb.map, paletteFor, state.voidClock)
    cur.nbVisible[i] = visible
  end
  for i = n + 1, #cur.nbInfo do
    cur.nbInfo[i], cur.nbVisible[i], cur.nbVeil[i] = nil, nil, nil
  end
  trimInfos(state)
end

local function cullNeighbors(state)
  local list = state.neighbors
  for i = 1, list and #list or 0 do
    if cur.nbVisible[i] then
      local nb = list[i]
      cur.nbVisible[i] = mapInView(nb.map, nb.ox, nb.oy)
    end
  end
end

function VoxelScene.render(state, w, h, vw, vh, paletteFor)
  VoxelScene.lastNil = nil
  local terrain, _, water, _, ring, ringWater = VoxelScene.prefetch(state)
  if not terrain then
    VoxelScene.lastNil = "no terrain mesh for " .. tostring(state.map and state.map.id)
    return nil
  end

  local cam = state.camera
  local cx, cy = cam.x + vw / 2, cam.y + vh / 2

  local fade = state.warpFade and state.bakedWorldColors and state:bakedWorldColors() and state.warpFade()
  warpShade = fade and fade.shadeMapFor(fade:bgp()) or nil
  TerrainAtlas.setClock(state.animTimer)
  resolveFrame(state, paletteFor, vw, vh)
  cur.terrain, cur.water, cur.ring, cur.ringWater = terrain, water, ring, ringWater

  local outdoor = state.map.def and RuntimeHooks.isOutdoor(state.map.def) or false
  Voxel3D.BLOB_ALPHA = DayNight.blobAlpha(outdoor)
  Voxel3D.tint = not cur.info.binding and DayNight.tint(outdoor or DayNight.isCanopy(state.map)) or nil
  Voxel3D.glassMask = outdoor and GlassMask.texture(state.map.tileset) or nil
  Voxel3D.glassNight = outdoor and DayNight.windowLight() or 0
  local g = VoxelScene.glintStep(glint, cx, cy)
  Voxel3D.glassPhase, Voxel3D.glassGlint = g.phase, g.amp
  Voxel3D.fog = MapAtmos.fogFor(state.map)
  setEdge(state)

  collectPoses(state)

  Voxel3D.lite = Voxel3D.glassMask == nil or (Voxel.level or 0) >= 3
  local began = Voxel3D.beginScene(w, h, cx, cy, vw, vh, skyFor(state.map))
  Voxel3D.lite = false
  if not began then
    VoxelScene.lastNil = "scene begin failed: " .. tostring(Voxel3D.beginFailure)
    return nil
  end
  cullNeighbors(state)
  local ok, err = pcall(drawScene, state)
  local out = Voxel3D.endScene()
  if not out then VoxelScene.lastNil = "scene end returned nothing" end
  if ok and warpShade then fade.paletteStepped = true end
  if not ok then
    warnOnce("scene pass failed: " .. tostring(err))
  end
  return out
end

return VoxelScene
