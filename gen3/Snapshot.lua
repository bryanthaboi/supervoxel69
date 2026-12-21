local V = ...

local E3ds = V.gen3("E3ds")
local Derive = V.gen3("Derive")

local Snapshot = {}

Snapshot.FORMAT = 2

-- src/overworld.c:1354
Snapshot.OUTDOOR_TYPES = { [1] = true, [2] = true, [3] = true, [5] = true, [6] = true }
Snapshot.INDOOR_TYPES = { [8] = true, [9] = true }

local mMap, mMB, mPerm, mNative, mInteraction, mConnections

local function mods()
  if not mMap then
    mMap, mMB, mPerm, mNative, mInteraction, mConnections = require("src.core.game3.map"), require("src.core.game3.mb"),
      require("src.core.CollPermissions"), require("src.core.game3.tileset_native"),
      require("src.core.game3.scripting.interaction_scripts"), require("src.core.game3.connections")
  end
  return mMap, mMB, mPerm, mNative, mInteraction, mConnections
end

function Snapshot.outdoor(def)
  local t = tonumber(def and def.mapType)
  if t then return Snapshot.OUTDOOR_TYPES[t] == true end
  return def ~= nil and def.kind ~= "indoor"
end

function Snapshot.indoor(def)
  local t = tonumber(def and def.mapType)
  if t then return Snapshot.INDOOR_TYPES[t] == true end
  return def ~= nil and def.kind == "indoor"
end

local VoidFill

function Snapshot.border(layout, ts)
  VoidFill = VoidFill or require("src.core.game3.void_fill")
  local mode = VoidFill.mode
  if mode == "black" then return false end
  if mode == "map" or VoidFill.primaryFor(layout.pair) ~= VoidFill.PRIMARY then return nil end
  local fill = VoidFill.borderFor(mode)
  if not fill then return nil end
  for _, mid in ipairs(fill.mids) do
    if not ts.midToSlot[mid] then return nil end
  end
  return fill
end

local function pairOf(def)
  local L = def and def.midLayout
  return L and (L.pair or def.pair) or (def and def.pair)
end
Snapshot.pairOf = pairOf

local WATER_EXCLUDE = { "WARP", "DOOR", "BRIDGE", "SAND" }

function Snapshot.behClass(name)
  if not name then return nil end
  if name == "REFLECTION_UNDER_BRIDGE" then return "water" end
  if name:find("BRIDGE") or name:find("_LOG_") then return nil end
  if name:find("WATER") or name:find("CURRENT") or name == "PUDDLE" or name:find("SEAWEED")
     or name == "HOT_SPRINGS" or name:find("WATERFALL") or name:find("UNDERWATER_BLOCKED")
     or name:find("NO_SURFACING") then
    for _, bad in ipairs(WATER_EXCLUDE) do
      if name:find(bad) then return nil end
    end
    return "water"
  end
  return nil
end

local GameVersion

local function rse()
  GameVersion = GameVersion or require("src.core.GameVersion")
  local v = GameVersion.get()
  return v == "ruby" or v == "sapphire" or v == "emerald"
end
Snapshot.rse = rse

local function md5(s)
  return love.data.encode("string", "hex", love.data.hash("md5", s))
end

function Snapshot.artOf(ts)
  if not (ts and ts.idxBlob and ts.bgr) then return nil end
  local hit = ts._sv69Art
  if hit and hit.idx == ts.idxBlob then return hit end
  local parts = {}
  for p = 0, 15 do
    local pal = ts.bgr[p]
    for c = 0, 15 do parts[#parts + 1] = tostring(pal and pal[c] or 0) end
  end
  local bgr = {}
  for p = 0, 15 do
    local pal = ts.bgr[p]
    local row = {}
    for c = 0, 15 do row[c] = pal and pal[c] or 0 end
    bgr[p] = row
  end
  hit = {
    idx = ts.idxBlob, over = ts.overBlob, bgr = bgr,
    hash = md5(ts.idxBlob .. "|" .. (ts.overBlob or "") .. "|" .. table.concat(parts, ",")),
  }
  ts._sv69Art = hit
  return hit
end

function Snapshot.tileset(def, lazy)
  local _, _, _, Native = mods()
  local p = pairOf(def)
  if not p then return nil end
  local ts = Native._pairs and Native._pairs[p]
  if not ts and not lazy and Native.ready and Native.ready(p) then ts = Native.get(p) end
  if not (ts and ts.idxBlob and ts.imageData) then
    if Native.prefetch then Native.prefetch(p, 10) end
    return nil
  end
  return ts
end

local pristine = {}
Snapshot.PRISTINE_KEEP = 8

local function bakeLayer(blob, bgr, transparent)
  local Pack = require("src.import.gba.native_pack")
  local idx = assert(Pack.decodeIdx(blob))
  local rgba, w, h = Pack.bakeRgba(idx, Pack.palsToRgb8(bgr), { transparentZero = transparent })
  return love.image.newImageData(w, h, "rgba8", rgba)
end

function Snapshot.pristine(ts)
  for i, hit in ipairs(pristine) do
    if hit.ts == ts and hit.idx == ts.idxBlob and hit.over == ts.overBlob and hit.bgr == ts.bgr then
      if i > 1 then
        table.remove(pristine, i)
        table.insert(pristine, 1, hit)
      end
      return hit.view
    end
  end
  assert(ts.idxBlob and ts.bgr, "tileset has no index data")
  local view = { pair = ts.pair, cols = ts.cols, rows = ts.rows, midToSlot = ts.midToSlot, bgr = ts.bgr,
    imageData = bakeLayer(ts.idxBlob, ts.bgr, false),
    overImageData = ts.overImageData and ts.overBlob and bakeLayer(ts.overBlob, ts.bgr, true) or nil }
  table.insert(pristine, 1, { ts = ts, idx = ts.idxBlob, over = ts.overBlob, bgr = ts.bgr, view = view })
  while #pristine > Snapshot.PRISTINE_KEEP do table.remove(pristine) end
  return view
end

function Snapshot.world(game, rootId, R)
  local Map = mods()
  return Map.computeWorld(game.data.maps, rootId, 1, R, R, function(id, d) Map.ensureMidLayout(game, id, d) end)
end

local function waterMids(pair, MB, Interaction)
  local behaviors = Interaction.behaviors[pair]
  local out = {}
  if behaviors then
    for mid, beh in pairs(behaviors) do
      if Snapshot.behClass(MB.nameOf(beh)) == "water" then out[mid] = true end
    end
  end
  return out
end

-- src/metatile_behavior.c:473
local function counterMids(pair, MB, Interaction)
  local behaviors = Interaction.behaviors[pair]
  local out, n = {}, 0
  if behaviors then
    for mid, beh in pairs(behaviors) do
      if MB.nameOf(beh) == "COUNTER" then
        out[mid] = true
        n = n + 1
      end
    end
  end
  return out, n
end

-- src/metatile_behavior.c:186, include/global.fieldmap.h:18
local function ladderMids(pair, MB, Interaction)
  local behaviors = Interaction.behaviors[pair]
  local out = {}
  if not behaviors then return out end
  local layers = assert(Interaction.layers and Interaction.layers[pair], "no metatile layer types for " .. tostring(pair))
  for mid, beh in pairs(behaviors) do
    if MB.nameOf(beh) == "LADDER" and layers[mid] == 1 then out[mid] = true end
  end
  return out
end

-- 3ds_port/src/voxel/voxel_world.c:989
local FURNITURE = { PC = true, SECRET_BASE_PC = true, PLAYER_ROOM_PC_ON = true, SECRET_BASE_REGISTER_PC = true,
  TELEVISION = true, CABLE_BOX_RESULTS_1 = true }

local function furnitureMids(pair, MB, Interaction)
  local behaviors = Interaction.behaviors[pair]
  local out = {}
  if behaviors then
    for mid, beh in pairs(behaviors) do
      if FURNITURE[MB.nameOf(beh) or ""] then out[mid] = true end
    end
  end
  return out
end

local session = setmetatable({}, { __mode = "k" })

local function bgEventsOf(id, def)
  if def.bgEvents then return def.bgEvents end
  local ok, Space = pcall(require, "src.core.game3.scripting.space")
  if not ok then Space = nil end
  local ev = id and Space and Space.bundle and Space.bundle.events and Space.bundle.events[id]
  return ev and ev.bgEvents or {}
end

function Snapshot.deriveInputs(def, L, W, H, pair, MB, Interaction, id)
  local Perm = require("src.core.CollPermissions")
  local Connections = select(6, mods())
  local behaviors = Interaction.behaviors[pair] or {}
  local bits, jump, door, cave, fall, used = {}, {}, {}, {}, {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local c = L:cellAt(x, y)
      local blocked = Perm.of(c.coll) == Perm.WALL or Perm.isLedge(c.coll)
      bits[#bits + 1] = string.char((blocked and 16 or 0) + (c.elev or 0) % 16)
      used[c.mid] = true
    end
  end
  local edge, ek = {}, {}
  local game = session.game
  if game and id and game.data and game.data.maps then
    for _, e in ipairs(Snapshot.world(game, id, 1)) do
      local NL = e.id ~= id and e.def and e.def.midLayout
      if NL then
        local nw, nh = NL.trueWidth or NL.width, NL.trueHeight or NL.height
        for y = -1, H do
          for x = -1, W do
            local lx, ly = x - e.ox, y - e.oy
            if (x < 0 or y < 0 or x >= W or y >= H) and lx >= 0 and ly >= 0 and lx < nw and ly < nh then
              local coll = NL:cellAt(lx, ly).coll
              local k = (y + 1) * (W + 2) + x + 1
              edge[k] = Perm.of(coll) == Perm.WALL or Perm.isLedge(coll)
              ek[#ek + 1] = k .. (edge[k] and "b" or "o")
            end
          end
        end
      end
    end
  end
  table.sort(ek)
  for mid in pairs(used) do
    local name = MB.nameOf(behaviors[mid])
    if name then
      if Derive.JUMPS[name] then jump[mid] = Derive.JUMPS[name] end
      if name:find("DOOR") and name ~= "CAVE_DOOR" then door[mid] = true end
      if name == "CAVE_DOOR" then cave[mid] = true end
      if name == "WATERFALL" then fall[mid] = true end
    end
  end
  local game = session.game
  local Collision = game and require("src.core.game3.collision")
  for _, w in ipairs(def.warps or {}) do
    local x, y = tonumber(w.x), tonumber(w.y)
    if Collision and x and y and x >= 0 and y >= 0 and x < W and y < H then
      local m = L:cellAt(x, y).mid
      if MB.nameOf(behaviors[m]) == "CAVE_DOOR" then
        local ok, dest = pcall(Collision.resolveWarpDestination, game, w)
        if ok and dest and Snapshot.indoor(game.data.maps[dest]) then door[m] = true end
      end
    end
  end
  local signs, sk2 = {}, {}
  for _, ev in ipairs(bgEventsOf(id, def)) do
    local x, y = tonumber(ev.x), tonumber(ev.y)
    if x and y and x >= 0 and y >= 0 and x < W and y < H and bits[y * W + x + 1]:byte() >= 16 then
      signs[y * W + x] = true
      sk2[#sk2 + 1] = y * W + x
    end
  end
  table.sort(sk2)
  local sides = {}
  for _, c in ipairs(Connections.each(def)) do sides[c.dir] = true end
  local out = { cellBits = table.concat(bits), jump = jump, door = door, cave = cave, fall = fall, sides = sides, signCells = signs, edge = edge }
  local v = require("src.core.GameVersion").get()
  out.wideHouses = v == "firered" or v == "leafgreen"
  local jk, dk = {}, {}
  for mid, d in pairs(jump) do jk[#jk + 1] = mid .. "=" .. d[1][1] .. d[1][2] .. #d end
  for mid in pairs(door) do dk[#dk + 1] = mid end
  local ck, fk = {}, {}
  for mid in pairs(cave) do ck[#ck + 1] = mid end
  for mid in pairs(fall) do fk[#fk + 1] = mid end
  table.sort(ck)
  table.sort(fk)
  table.sort(jk)
  table.sort(dk)
  local sk = (sides.north and "n" or "") .. (sides.south and "s" or "") .. (sides.west and "w" or "") .. (sides.east and "e" or "")
  out.key = md5(table.concat({ "derive", Derive.revision(), E3ds.key(L), out.cellBits, table.concat(jk, ","),
    table.concat(dk, ",") .. ";" .. table.concat(ck, ","), sk, tostring(pair), table.concat(sk2, ","), tostring(out.wideHouses), table.concat(ek, ","), table.concat(fk, ",") }, "|"))
  return out
end

function Snapshot.deriveFor(mapId, def, L, W, H, pair, MB, Interaction)
  local derived = Snapshot.deriveInputs(def, L, W, H, pair, MB, Interaction, mapId)
  local t = Snapshot.rse() and E3ds.transfer(E3ds.key(L), mapId) or nil
  derived.transfer = t and { blob = t.blob, dx = t.dx, dy = t.dy, mask = t.mask } or nil
  derived.fixes = Snapshot.fixesFor(mapId)
  if t or derived.fixes then
    derived.key = md5(derived.key .. "|" .. (t and (t.to .. t.dx .. "," .. t.dy .. t.mask) or "") .. "|" .. (derived.fixes or ""))
  end
  return derived
end

function Snapshot.fixesFor(mapId)
  local v = require("src.core.GameVersion").get()
  local family = (v == "firered" or v == "leafgreen") and "frlg" or "rse"
  local name = tostring(mapId):gsub("^SEVII_", ""):gsub("^%u%u_", "")
  return V.read and V.read("gen3/fixes/" .. family .. "/" .. name .. ".txt") or nil
end

function Snapshot.extendFixes(mapId)
  local out = {}
  for line in (Snapshot.fixesFor(mapId) or ""):gmatch("[^\r\n]+") do
    local side = line:match("^%s*extend%s+(%a+)%s*$")
    if side == "north" or side == "south" or side == "west" or side == "east" then out[side] = true end
  end
  return out
end

function Snapshot.signFixes(mapId)
  local v = require("src.core.GameVersion").get()
  local out = { nosign = {}, prop = {} }
  for line in (Snapshot.fixesFor(mapId) or ""):gmatch("[^\r\n]+") do
    local op, x, y, rest = line:match("^%s*(%a+)%s+(%d+),(%d+)%s*(.-)%s*$")
    if op and out[op] then
      local mine = rest == ""
      for w in rest:gmatch("%a+") do if w == v then mine = true end end
      if mine then out[op][tonumber(y) * 256 + tonumber(x)] = x .. "," .. y end
    end
  end
  return out
end

function Snapshot.reliefFix(blob, mapId)
  local text = Snapshot.fixesFor(mapId)
  if not (blob and text and text:find("level", 1, true)) then return blob end
  local P = E3ds.parse(blob)
  if not (P and P.cellAt) then return blob end
  local edits = {}
  for line in text:gmatch("[^\r\n]+") do
    local x0, y0, x1, y1, v = line:match("^%s*level%s+(%d+),(%d+)%-(%d+),(%d+)%s+(%-?%d+)%s*$")
    if not x0 then
      x0, y0, v = line:match("^%s*level%s+(%d+),(%d+)%s+(%-?%d+)%s*$")
      x1, y1 = x0, y0
    end
    if x0 then
      for y = tonumber(y0), tonumber(y1) do
        for x = tonumber(x0), tonumber(x1) do
          local k = P.index[y * 256 + x]
          if k then edits[#edits + 1] = { P.cellAt + k * P.stride + 2, tonumber(v) * 16 } end
        end
      end
    end
  end
  if #edits == 0 then return blob end
  table.sort(edits, function(a, b) return a[1] < b[1] end)
  local out, pos = {}, 0
  for _, e in ipairs(edits) do
    if e[1] >= pos then
      local raw, bytes = e[2], nil
      if P.wide then
        local u = raw % 65536
        bytes = string.rep(string.char(u % 256, math.floor(u / 256)), 25)
      else
        bytes = string.rep(string.char((raw / P.unit) % 256), 25)
      end
      out[#out + 1] = blob:sub(pos + 1, e[1])
      out[#out + 1] = bytes
      pos = e[1] + #bytes
    end
  end
  out[#out + 1] = blob:sub(pos + 1)
  return table.concat(out)
end

function Snapshot.build(game, mapId, R, lazy)
  local Map, MB, _, _, Interaction = mods()
  local maps = game.data.maps
  local def = maps[mapId]
  if not def then return nil end
  session.game = game
  Map.ensureMidLayout(game, mapId, def)
  local L = def.midLayout
  if not L then return nil end
  local ts = Snapshot.tileset(def, lazy)
  if not ts then return nil end
  local pair = pairOf(def)
  local indoor = Snapshot.indoor(def)
  local outdoor = Snapshot.outdoor(def)
  local W, H = L.trueWidth or L.width, L.trueHeight or L.height
  local open = not indoor or Snapshot.openBorder(def, ts)
  if not open then R = 1 end
  local w, h = W + 2 * R, H + 2 * R
  local world = indoor and {} or Snapshot.world(game, mapId, R)
  local rects = {}
  for _, e in ipairs(world) do
    local l = e.def and e.def.midLayout
    if l then rects[#rects + 1] = { e.ox, e.oy, e.ox + (l.trueWidth or l.width), e.oy + (l.trueHeight or l.height) } end
  end
  local function covered(cx, cy)
    for k = 1, #rects do
      local r = rects[k]
      if cx >= r[1] and cy >= r[2] and cx < r[3] and cy < r[4] then return true end
    end
    return false
  end
  local fill = Snapshot.border(L, ts)
  local extend = Snapshot.extendFixes(mapId)
  local mids, ring, parts = {}, {}, {}
  for j = 0, h - 1 do
    local cy = j - R
    for i = 0, w - 1 do
      local cx = i - R
      local k = j * w + i
      local inside = cx >= 0 and cy >= 0 and cx < W and cy < H
      local m = -1
      if inside then
        m = L:cellAt(cx, cy).mid
      elseif open and fill ~= false and not covered(cx, cy) then
        m = fill and fill.mids[cy % fill.h * fill.w + cx % fill.w + 1] or L:midAt(cx, cy)
        local ex, ey = math.max(0, math.min(W - 1, cx)), math.max(0, math.min(H - 1, cy))
        if (cy < 0 and extend.north) or (cy >= H and extend.south) or (cx < 0 and extend.west) or (cx >= W and extend.east) then
          m = L:cellAt(ex, ey).mid
        end
        ring[k] = true
      end
      mids[k] = m
      parts[#parts + 1] = m
    end
  end
  local key, how = E3ds.resolve(E3ds.key(L), Snapshot.rse())
  local blob = how ~= "none" and (E3ds.blob(E3ds.variant(mapId)) or E3ds.blob(key)) or nil
  local art = Snapshot.artOf(ts)
  local derived = nil
  if not blob and not indoor then
    derived = Snapshot.deriveFor(mapId, def, L, W, H, pair, MB, Interaction)
    if V.full and V.full.ready and not V.full.store.has("relief", derived.key) then
      derived.key = assert(V.full.store.read("base", mapId))
    end
    blob = Derive.cached(derived.key)
  end
  local snap = {
    w = w, h = h, x0 = -R, y0 = -R, W = W, H = H, R = R, mids = mids, ringMask = ring,
    water = waterMids(pair, MB, Interaction), counter = counterMids(pair, MB, Interaction), furniture = furnitureMids(pair, MB, Interaction), midToSlot = ts.midToSlot, cols = ts.cols,
    atlasW = ts.cols * 16, atlasH = ts.rows * 16, outdoor = outdoor, indoor = indoor,
    pair = pair, mapId = mapId, key = key, e3ds = blob, secondary = type(pair) == "string" and pair:match("__(.+)$") or "",
    art = art, source = derived and (derived.transfer and "transfer" or "derive") or how,
  }
  if derived then
    snap.water = Derive.dryWater(snap)
    for k, v in pairs(derived) do snap[k] = v end
    snap.deriveKey, snap.key, snap.derive = derived.key, key, blob == nil
  end
  snap.ladder = ladderMids(pair, MB, Interaction)
  local signSig, seamSig = "", Snapshot.seams(snap, world, W, H)
  local modelSig = V.gen3("Models").prepare(snap, L, mapId)
  local hide = V.gen3("ModelTex").hideFor(snap.modelKey)
  if hide then
    snap.modelSkip = snap.modelSkip or {}
    for i in pairs(hide) do snap.modelSkip[i] = true end
    modelSig = modelSig .. "|rs_hide"
  end
  local swapped = not derived and snap.modelKey and snap.modelKey ~= key and E3ds.blob(snap.modelKey)
  if swapped then blob, snap.e3ds, snap.source = swapped, swapped, "swap" end
  if blob and not derived and Snapshot.rse() then
    local fixed = Snapshot.reliefFix(blob, mapId)
    if fixed ~= blob then blob, snap.e3ds = fixed, fixed end
  end
  if blob and outdoor then snap.signs, signSig = V.gen3("Signs").prepare(blob, L, ts, art, pair) end
  if snap.signs and Snapshot.rse() then
    local gone = {}
    for k in pairs(Snapshot.signFixes(mapId).nosign) do
      if snap.signs[k] then
        snap.signs[k] = nil
        gone[#gone + 1] = k
      end
    end
    table.sort(gone)
    if #gone > 0 then signSig = signSig .. "|nosign" .. table.concat(gone, ",") end
  end
  local propSig = not Snapshot.rse() and V.gen3("Props").attach(snap, L, art, E3ds.key(L)) or ""
  snap.hash = md5(table.concat({ "gen3snap", Snapshot.FORMAT, key, table.concat(parts, ","),
    art and art.hash or "-", tostring(outdoor), tostring(indoor),
    derived and derived.key or (blob and md5(blob) or "-"), w .. "x" .. h, signSig, seamSig, modelSig, propSig }, "|"))
  return snap
end

function Snapshot.seams(snap, world, W, H)
  if snap.indoor or not world then return "" end
  local list, sig, pending = {}, {}, {}
  for _, e in ipairs(world) do
    local l = e.def and e.def.midLayout
    if l then
      local w, h = l.trueWidth or l.width, l.trueHeight or l.height
      local touch = (e.ox + w == 0 or e.ox == W) and e.oy < H and e.oy + h > 0
        or (e.oy + h == 0 or e.oy == H) and e.ox < W and e.ox + w > 0
      if touch then
        local key, how = E3ds.resolve(E3ds.key(l), Snapshot.rse())
        local nb = how ~= "none" and E3ds.blob(key) or nil
        if not nb and not Snapshot.indoor(e.def) then
          local _, MB, _, _, Interaction = mods()
          local d = Snapshot.deriveFor(e.id, e.def, l, w, h, pairOf(e.def), MB, Interaction)
          nb = Derive.cached(d.key)
          key = nb and d.key or (key .. ":pending")
          if not nb then
            sig[#sig + 1] = e.ox .. "," .. e.oy .. "," .. key
            pending[#pending + 1] = d.key
          end
        end
        if nb then
          list[#list + 1] = { ox = e.ox, oy = e.oy, W = w, H = h, blob = nb }
          sig[#sig + 1] = e.ox .. "," .. e.oy .. "," .. key
        end
      end
    end
  end
  snap.seams = list
  snap.seamPending = #pending > 0 and pending or nil
  return table.concat(sig, ";")
end

local function edgeRow(L, side)
  local W, H = L.trueWidth or L.width, L.trueHeight or L.height
  local out = {}
  if side == "north" or side == "south" then
    local y = side == "north" and 0 or H - 1
    for x = 0, W - 1 do out[#out + 1] = L:cellAt(x, y).mid end
  else
    local x = side == "west" and 0 or W - 1
    for y = 0, H - 1 do out[#out + 1] = L:cellAt(x, y).mid end
  end
  return out
end

Snapshot.EDGE_SIDES = { "north", "south", "west", "east" }

function Snapshot.edgeColor(def, ts, mapId, side)
  if not (ts and ts.imageData and def and def.midLayout) then return nil end
  local L = def.midLayout
  local r, g, b, n = 0, 0, 0, 0
  local data = ts.imageData
  local fill = Snapshot.border(L, ts)
  if fill == false then return 0, 0, 0 end
  local mids = fill and fill.mids or L.borderMids or {}
  if mapId and side and Snapshot.extendFixes(mapId)[side] then mids = edgeRow(L, side) end
  for _, mid in ipairs(mids) do
    local slot = ts.midToSlot[mid]
    if slot then
      local sx, sy = (slot % ts.cols) * 16, math.floor(slot / ts.cols) * 16
      for y = 0, 15, 3 do
        for x = 0, 15, 3 do
          local pr, pg, pb = data:getPixel(sx + x, sy + y)
          r, g, b, n = r + pr, g + pg, b + pb, n + 1
        end
      end
    end
  end
  if n == 0 then return nil end
  return r / n, g / n, b / n, not side and Snapshot.edgeSides(def, ts, mapId) or nil
end

function Snapshot.openBorder(def, ts)
  local r, g, b = Snapshot.edgeColor(def, ts)
  return r ~= nil and r + g + b > 0
end

function Snapshot.edgeSides(def, ts, mapId)
  if not mapId then return nil end
  local extend, out = Snapshot.extendFixes(mapId), nil
  for _, side in ipairs(Snapshot.EDGE_SIDES) do
    if extend[side] then
      local r, g, b = Snapshot.edgeColor(def, ts, mapId, side)
      if r then
        out = out or {}
        out[side] = { r, g, b }
      end
    end
  end
  return out
end

Snapshot.EDGE_REACH = 1

function Snapshot.edgeMix(sides, r, g, b, W, H, x, y, vw, vh)
  if not sides then return r, g, b end
  local d = { north = y - vh, south = H - y - vh / 2, west = x - vw / 2, east = W - x - vw / 2 }
  local near = math.huge
  for _, side in ipairs(Snapshot.EDGE_SIDES) do near = math.min(near, d[side]) end
  local sr, sg, sb, sw = 0, 0, 0, 0
  for _, side in ipairs(Snapshot.EDGE_SIDES) do
    local w = math.exp((near - d[side]) / Snapshot.EDGE_REACH)
    local c = sides[side]
    sr, sg, sb, sw = sr + w * (c and c[1] or r), sg + w * (c and c[2] or g), sb + w * (c and c[3] or b), sw + w
  end
  return sr / sw, sg / sw, sb / sw
end

function Snapshot.palette(ts)
  if not (ts and ts.imageData) then return nil end
  local data = ts.imageData
  local W, H = data:getDimensions()
  local counts, colors = {}, {}
  for y = 0, H - 1, 5 do
    for x = 0, W - 1, 5 do
      local r, g, b, a = data:getPixel(x, y)
      if a > 0.5 then
        local key = math.floor(r * 31 + 0.5) * 1024 + math.floor(g * 31 + 0.5) * 32 + math.floor(b * 31 + 0.5)
        if not counts[key] then
          counts[key] = 0
          colors[#colors + 1] = { key, r, g, b }
        end
        counts[key] = counts[key] + 1
      end
    end
  end
  table.sort(colors, function(a, b) return counts[a[1]] > counts[b[1]] end)
  local top = {}
  for i = 1, math.min(12, #colors) do top[i] = colors[i] end
  if #top < 4 then return nil end
  local function lum(c) return 0.299 * c[2] + 0.587 * c[3] + 0.114 * c[4] end
  table.sort(top, function(a, b) return lum(a) > lum(b) end)
  local pick = { top[1], top[math.floor(#top / 3) + 1], top[math.floor(2 * #top / 3) + 1], top[#top] }
  local out = {}
  for i = 1, 4 do
    local c = pick[i]
    out[i] = { math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5), math.floor(c[4] * 255 + 0.5) }
  end
  return out
end

return Snapshot
