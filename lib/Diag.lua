local V = ...

local Diag = {}

Diag.FILE = "sv69-diag.txt"
Diag.NOTICE_FRAMES = 900

Diag.blocked = false
Diag.reason = nil

local entries = {}
local seen = {}
local noticeLeft = 0

local function dump(value, indent, out, depth)
  indent = indent or ""
  depth = depth or 0
  if type(value) ~= "table" then
    out[#out + 1] = indent .. tostring(value)
    return
  end
  if depth > 4 then
    out[#out + 1] = indent .. "..."
    return
  end
  local keys = {}
  for k in pairs(value) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do
    local v = value[k]
    if type(v) == "table" then
      out[#out + 1] = indent .. tostring(k) .. ":"
      dump(v, indent .. "  ", out, depth + 1)
    else
      out[#out + 1] = indent .. tostring(k) .. " = " .. tostring(v)
    end
  end
end

local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if not ok then return nil end
  return a, b, c, d
end

function Diag.environment()
  local g = love and love.graphics or {}
  local env = {}
  local version = V.mod and V.mod.version
  if type(version) ~= "string" or version == "" then
    local manifest = V.read and V.read("manifest.json")
    version = manifest and manifest:match('"version"%s*:%s*"([^"]+)"') or "?"
  end
  env.mod_version = version
  env.generation = V.generation
  local sw, sh = call(g.getDimensions)
  if sw and sh then env.screen = ("%dx%d @%s"):format(sw, sh, tostring(call(g.getDPIScale) or 1)) end
  local okQ, QM = pcall(V.require, "QualityMode")
  if okQ and type(QM) == "table" and QM.renderSetting then env.render_scale = call(QM.renderSetting.get, QM.renderSetting) end
  local okA, AA = pcall(V.require, "AntiAlias")
  if okA and type(AA) == "table" then env.aa = call(AA.samples) end
  local okZ, GS = pcall(V.require, "GeometryStream")
  if okZ and type(GS) == "table" and GS.zlib then
    local okL, lib = pcall(GS.zlib)
    env.inflate_main_thread = okL and lib and "ffi zlib" or "love.data.decompress"
  end
  local okG, GameVersion = pcall(require, "src.core.GameVersion")
  env.game = okG and type(GameVersion) == "table" and call(GameVersion.get) or "?"
  local okP, Platform = pcall(require, "src.core.Platform")
  env.platform = okP and type(Platform) == "table" and call(Platform.detect) or "?"
  local name, version, vendor, device = call(g.getRendererInfo)
  env.renderer = { name = name, version = version, vendor = vendor, device = device }
  env.supported = call(g.getSupported)
  env.limits = call(g.getSystemLimits)
  local formats = call(g.getCanvasFormats)
  if type(formats) == "table" then
    env.depth_formats = {
      depth16 = formats.depth16, depth24 = formats.depth24, depth32f = formats.depth32f,
      depth24stencil8 = formats.depth24stencil8, depth32fstencil8 = formats.depth32fstencil8,
    }
  end
  return env
end

Diag.status = {}
Diag.HEARTBEAT = 5
Diag.NIL_STREAK = 120

local dirty, lastWrite = false, nil
local nilStreak, nilReason = 0, nil

function Diag.text()
  local out = { "SuperVoxel69 diagnostics", "" }
  dump(Diag.environment(), "", out)
  out[#out + 1] = ""
  out[#out + 1] = "[status]"
  dump(Diag.status, "", out)
  local okV, Voxel3D = pcall(V.require, "Voxel3D")
  local render = okV and type(Voxel3D) == "table" and call(Voxel3D.diagnostics)
  if render then
    out[#out + 1] = ""
    out[#out + 1] = "[render]"
    dump(render, "", out)
  end
  for _, entry in ipairs(entries) do
    out[#out + 1] = ""
    out[#out + 1] = "[" .. entry.kind .. "]"
    dump(entry.detail, "", out)
  end
  return table.concat(out, "\n") .. "\n"
end

local function write()
  dirty = false
  local cache = V.mod and V.mod.cache
  if not (cache and cache.write) then return end
  pcall(cache.write, cache, Diag.FILE, Diag.text())
end

function Diag.note(key, value)
  if Diag.status[key] ~= value then
    Diag.status[key] = value
    dirty = true
  end
end

function Diag.count(key)
  Diag.status[key] = (Diag.status[key] or 0) + 1
end

function Diag.set(key, value)
  Diag.status[key] = value
end

function Diag.cut(mapId, gateKey, gate, boxes, player, count)
  local status = Diag.status
  local okV, Voxel3D = pcall(V.require, "Voxel3D")
  local render = okV and type(Voxel3D) == "table" and Voxel3D.render
  if status.cut_map ~= mapId then status.cut_peak, status.cut_doors = nil, nil end
  Diag.note("cut_map", mapId)
  Diag.note(gateKey, gate)
  Diag.note("cut_boxes", boxes)
  Diag.note("cut_player", player)
  if status.cut_peak == nil or count > status.cut_peak then Diag.note("cut_peak", count) end
  render = type(render) == "table" and render or nil
  local doors = render and render.cutDoors or 0
  if count > 0 and (status.cut_doors == nil or doors > status.cut_doors) then Diag.note("cut_doors", doors) end
  Diag.note("cut_pass", render and render.cutPass)
  Diag.note("render_depth", render and render.depth)
  Diag.note("render_outline", render and render.outline)
end

function Diag.flush(now)
  if lastWrite == nil or (dirty and now - lastWrite >= Diag.HEARTBEAT) then
    lastWrite = now
    write()
  end
end

function Diag.report(kind, detail, block, notify)
  local key = kind .. "\0" .. tostring(type(detail) == "table" and (detail.reason or detail.error) or detail)
  if seen[key] then return false end
  seen[key] = true
  entries[#entries + 1] = { kind = kind, detail = detail }
  local reason = type(detail) == "table" and (detail.reason or detail.error) or detail
  if block then
    Diag.blocked = true
    Diag.reason = tostring(reason or kind)
    Diag.alert = "3D unavailable (" .. Diag.reason .. ")"
    noticeLeft = Diag.NOTICE_FRAMES
  elseif notify then
    Diag.alert = (kind == "cache" and "voxel cache failed (" or "3D drawing failed (") .. tostring(reason or kind) .. ")"
    noticeLeft = Diag.NOTICE_FRAMES
  end
  if V.mod and V.mod.log and V.mod.log.warn then
    V.mod.log:warn("%s: %s", kind, tostring(type(detail) == "table" and (detail.error or detail.reason) or detail))
  end
  write()
  return true
end

function Diag.frame(reason, loading, details)
  if reason == nil then
    nilStreak, nilReason = 0, nil
    Diag.note("last_frame", "3d")
    return
  end
  Diag.note("last_frame", "flat: " .. reason)
  if loading then return end
  if reason ~= nilReason then nilStreak, nilReason = 0, reason end
  nilStreak = nilStreak + 1
  if nilStreak == Diag.NIL_STREAK then
    local detail = details and details() or {}
    detail.reason = reason
    Diag.report("flat_world", detail, false, true)
  end
end

function Diag.notice()
  if not Diag.alert or noticeLeft <= 0 then return nil end
  return "SuperVoxel69: " .. Diag.alert .. ". Details: mod_cache/supervoxel69/"
    .. Diag.FILE .. " in the save folder"
end

function Diag.drawNotice()
  local text = Diag.notice()
  if not text then return end
  noticeLeft = noticeLeft - 1
  local g = love and love.graphics
  if not (g and g.print) then return end
  V.require("StackGuard").fenced(function()
    g.origin()
    local font = g.getFont and g.getFont()
    local w = (font and font:getWidth(text) or #text * 7) + 12
    local h = (font and font:getHeight() or 14) + 8
    g.setColor(0, 0, 0, 0.75)
    g.rectangle("fill", 4, 4, w, h)
    g.setColor(1, 1, 1, 1)
    g.print(text, 10, 8)
  end)
end

function Diag._reset()
  entries, seen, noticeLeft = {}, {}, 0
  Diag.blocked, Diag.reason, Diag.alert = false, nil, nil
  Diag.status = {}
  dirty, lastWrite, nilStreak, nilReason = false, nil, 0, nil
end

return Diag
