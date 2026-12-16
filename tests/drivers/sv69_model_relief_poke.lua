local U = require("tests.drivers.util")

return function(game)
  for _ = 1, 900 do
    if game.phase == "boot" and game.boot then break end
    U.wait(1)
  end
  game:_handleBootAction({ action = "new_game", name = "RED" })
  U.wait(120)
  local version = require("src.core.GameVersion").get()
  local ex = game.mods and game.mods.exports and game.mods.exports.supervoxel69
  local lib = ex and ex.lib
  if not lib then
    print("FAIL supervoxel69 not loaded")
    love.event.quit(1)
    return
  end
  local Snapshot = lib.gen3("Snapshot")
  local Mesher = lib.gen3("Mesher")
  local Lighting = lib.gen3("Lighting")
  local E3ds = lib.gen3("E3ds")
  local Extra = lib.gen3("MesherExtra")
  local Models = lib.gen3("Models")
  local GS = lib.require("GeometryStream")
  local countOnly = os.getenv("SV69_SCAN_COUNT_ONLY") ~= nil
  local only = os.getenv("SV69_SCAN_MAP")
  local verbose = os.getenv("SV69_SCAN_VERBOSE") ~= nil
  local TEXEL = 2.0
  local APRON = 4.5
  local CELL = 16
  local SKIP = {
    subtexel = "overlap under one GBA pixel (2px)",
    sunk = "model set into a hollow below the terrain around it",
    apron = "top surface there is a building's ground plate behind its walls, no roof over it",
    low = "one-cell relief step under a model lower than one cell, kept on purpose by Mesher groundCell",
  }

  local function recorded(snap)
    local newSink, begin, parse, signsOf = GS.newSink, Lighting.begin, E3ds.parse, Extra.signs
    local P, inSign
    GS.newSink = function(...)
      local s = newSink(...)
      local q = {}
      local raw = s.pushRaw
      s.recorded = q
      s.pushRaw = function(x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4, ...)
        q[#q + 1] = { x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4, Mesher.B and Mesher.B.lift or 0, inSign }
        return raw(x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4, ...)
      end
      return s
    end
    Lighting.begin = function() return nil end
    Extra.signs = signsOf and function(...)
      local S = signsOf(...)
      if not S then return S end
      for _, name in ipairs({ "standing", "emitCell" }) do
        local f = S[name]
        S[name] = function(...)
          inSign = true
          local r = f(...)
          inSign = nil
          return r
        end
      end
      return S
    end
    E3ds.parse = function(...)
      local r = parse(...)
      P = P or r
      return r
    end
    local ok, err = pcall(Mesher.build, snap, {})
    GS.newSink, Lighting.begin, E3ds.parse, Extra.signs = newSink, begin, parse, signsOf
    if not ok then return nil, err end
    local sinks = Mesher.B and Mesher.B.sinks
    return sinks and sinks.body and sinks.body.recorded, sinks and sinks.vox and sinks.vox.recorded, P
  end

  local function upTris(vox)
    local grid = {}
    local function add(lift, ax, ay, az, bx, by, bz, cx, cy, cz)
      local ux, uy, uz = bx - ax, by - ay, bz - az
      local wx, wy, wz = cx - ax, cy - ay, cz - az
      local nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
      local len = math.sqrt(nx * nx + ny * ny + nz * nz)
      if len < 1e-9 or math.abs(ny / len) < 0.2 then return end
      local t = { ax, ay, az, bx, by, bz, cx, cy, cz, lift }
      local x0, x1 = math.floor(math.min(ax, bx, cx) / CELL), math.floor(math.max(ax, bx, cx) / CELL)
      local z0, z1 = math.floor(math.min(az, bz, cz) / CELL), math.floor(math.max(az, bz, cz) / CELL)
      for gz = z0, z1 do
        for gx = x0, x1 do
          local k = gz * 4096 + gx
          local l = grid[k]
          if not l then l = {} grid[k] = l end
          l[#l + 1] = t
        end
      end
    end
    for _, q in ipairs(vox or {}) do
      add(q[13], q[1], q[2], q[3], q[4], q[5], q[6], q[7], q[8], q[9])
      add(q[13], q[1], q[2], q[3], q[7], q[8], q[9], q[10], q[11], q[12])
    end
    return grid
  end

  local function topAt(grid, px, pz)
    local l = grid[math.floor(pz / CELL) * 4096 + math.floor(px / CELL)]
    if not l then return nil end
    local best, lift
    for _, t in ipairs(l) do
      local x1, z1, x2, z2, x3, z3 = t[1], t[3], t[4], t[6], t[7], t[9]
      local det = (z2 - z3) * (x1 - x3) + (x3 - x2) * (z1 - z3)
      if math.abs(det) > 1e-9 then
        local l1 = ((z2 - z3) * (px - x3) + (x3 - x2) * (pz - z3)) / det
        local l2 = ((z3 - z1) * (px - x3) + (x1 - x3) * (pz - z3)) / det
        local l3 = 1 - l1 - l2
        if l1 > 1e-4 and l2 > 1e-4 and l3 > 1e-4 then
          local y = l1 * t[2] + l2 * t[5] + l3 * t[8]
          if not best or y > best then best, lift = y, t[10] end
        end
      end
    end
    return best, lift
  end

  local function step16(P, x, y)
    local g = E3ds.cell(P, x, y)
    if not g then return false end
    local lo, hi = math.huge, -math.huge
    for i = 1, 25 do lo, hi = math.min(lo, g[i]), math.max(hi, g[i]) end
    return hi - lo == 16
  end

  local function placesAt(boxes, P, px, pz)
    local low, hollow, any = true, false, false
    for _, b in ipairs(boxes) do
      if px >= b.x0 and px <= b.x1 and pz >= b.z0 and pz <= b.z1 then
        any = true
        if not (b.low and step16(P, math.floor(px / CELL), math.floor(pz / CELL - b.dz))) then low = false end
        if b.hollow then hollow = true end
      end
    end
    return any and low, hollow
  end

  local function boxesOf(snap, P)
    local out = {}
    local M = snap.models and Models.parse(snap.models)
    if not (M and P) then return out end
    local base = P.base / 16
    for _, p in ipairs(M.places) do
      local m = p.model
      local g = E3ds.cell(P, p.x, p.y + m.h - 1)
      local floor = g and g[13] or 0
      local lift = floor / 16
      local z0 = p.y + lift + base - E3ds.LEAN * (base + lift)
      local ring = {}
      for y = p.y - 1, p.y + m.h do
        for x = p.x - 1, p.x + m.w do
          if x < p.x or x >= p.x + m.w or y < p.y or y >= p.y + m.h then
            local r = E3ds.cell(P, x, y)
            if r then ring[#ring + 1] = r[13] end
          end
        end
      end
      table.sort(ring)
      local mid = ring[math.floor((#ring + 1) / 2)]
      out[#out + 1] = { x0 = (p.x - 0.5) * CELL, x1 = (p.x + m.w + 0.5) * CELL, z0 = (z0 - 0.5) * CELL,
        z1 = (z0 + m.h + 0.5) * CELL, dz = z0 - p.y, low = m.top < 1, hollow = mid ~= nil and mid - floor >= 8 }
    end
    return out
  end

  local function kindOf(d, s, lift, base, sign, low, hollow)
    if d <= TEXEL then return "subtexel" end
    if lift < 0 and hollow then return "sunk" end
    if low and not sign then return "low" end
    if not low and s - (lift + base) * CELL <= APRON then return "apron" end
    return nil
  end

  local pick
  if only then
    pick = {}
    for id in only:gmatch("[^,%s]+") do pick[id] = true end
  end
  local all = {}
  for id, def in pairs(game.data.maps) do
    if (not pick or pick[id]) and Snapshot.outdoor(def) then all[#all + 1] = id end
  end
  table.sort(all)
  local ids = all
  local ck, cn = (os.getenv("SV69_SCAN_CHUNK") or ""):match("^(%d+)/(%d+)$")
  ck, cn = tonumber(ck), tonumber(cn)
  if ck and cn and cn > 0 then
    ids = {}
    for i, id in ipairs(all) do
      if (i - 1) % cn == ck - 1 then ids[#ids + 1] = id end
    end
  end

  local scanned, total, mapsHit, failedBuilds = 0, 0, 0, 0
  local skipped = {}
  for _, id in ipairs(ids) do
    local ok, snap = pcall(Snapshot.build, game, id, 1)
    if not ok or not snap then
      failedBuilds = failedBuilds + 1
      print(("[scan] %s %s snapshot failed: %s"):format(version, id, tostring(snap)))
    end
    if ok and snap and snap.models and (snap.e3ds or snap.derive) then
      local body, vox, P = recorded(snap)
      local base = P and P.base / 16 or 0
      local boxes = boxesOf(snap, P)
      if body and vox and #vox > 0 then
        scanned = scanned + 1
        local grid = upTris(vox)
        local cells, kinds = {}, {}
        for _, q in ipairs(body) do
          local ux, uy, uz = q[7] - q[1], q[8] - q[2], q[9] - q[3]
          local wx, wy, wz = q[10] - q[4], q[11] - q[5], q[12] - q[6]
          local nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
          local len = math.sqrt(nx * nx + ny * ny + nz * nz)
          local surface = len > 1e-9 and math.abs(ny / len) >= 0.5
          local cx = (q[1] + q[4] + q[7] + q[10]) / 4
          local cy = (q[2] + q[5] + q[8] + q[11]) / 4
          local cz = (q[3] + q[6] + q[9] + q[12]) / 4
          for k = 0, surface and 4 or -1 do
            local px, py, pz = cx, cy, cz
            if k > 0 then
              local o = (k - 1) * 3
              px, py, pz = q[o + 1] * 0.8 + cx * 0.2, q[o + 2] * 0.8 + cy * 0.2, q[o + 3] * 0.8 + cz * 0.2
            end
            local s, lift = topAt(grid, px, pz)
            if s and py > s + 1e-3 then
              local d = py - s
              local key = math.floor(px / CELL) .. "," .. math.floor(pz / CELL)
              local low, hollow = placesAt(boxes, P, px, pz)
              local kind = kindOf(d, s, lift, base, q[14], low, hollow)
              if kind then
                kinds[key] = kinds[key] or kind
              elseif not cells[key] or d > cells[key] then
                cells[key] = d
                if verbose then
                  print(("[hit] %s %s %s point %.1f,%.1f,%.1f surface %.1f floor %.1f sign %s"):format(version, id, key, px, py,
                    pz, s, (lift + base) * CELL, tostring(q[14])))
                end
              end
            end
          end
        end
        for key, kind in pairs(kinds) do
          if not cells[key] then
            skipped[kind] = (skipped[kind] or 0) + 1
            if verbose then print(("[skip] %s %s %s %s"):format(version, id, key, kind)) end
          end
        end
        local list = {}
        for k, d in pairs(cells) do list[#list + 1] = ("%s +%.1f"):format(k, d) end
        table.sort(list)
        if #list > 0 then
          mapsHit = mapsHit + 1
          total = total + #list
          print(("[scan] %s %s %d cells (render x,z cell): %s"):format(version, id, #list, table.concat(list, " ")))
        end
      elseif not body then
        failedBuilds = failedBuilds + 1
        print(("[scan] %s %s mesh build failed: %s"):format(version, id, tostring(vox)))
      end
    end
    U.wait(1)
  end
  for _, kind in ipairs({ "subtexel", "sunk", "apron", "low" }) do
    if skipped[kind] then
      print(("[scan] %s skipped %d cells: %s"):format(version, skipped[kind], SKIP[kind]))
    end
  end
  local chunk = ck and (" chunk %d/%d"):format(ck, cn) or ""
  print(("[scan] %s%s scanned %d of %d outdoor maps (the rest place no models), %d cells poke through in %d maps"):format(
    version, chunk, scanned, #ids, total, mapsHit))
  local pass = #ids > 0 and (scanned > 0 or ck ~= nil) and failedBuilds == 0 and (total == 0 or countOnly)
  print((pass and "PASS" or "FAIL") .. (" %s%s terrain stays under model roofs (%d cells)"):format(version, chunk, total))
  love.event.quit(pass and 0 or 1)
end
