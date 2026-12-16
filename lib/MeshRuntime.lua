local V = ...

local Voxel3D = V.require("Voxel3D")
local GeometryStream = V.require("GeometryStream")

local MeshRuntime = {}

local SLOT_NAMES = { "ring", "body", "ringWater", "bodyWater", "grass", "flowers", "vox",
                     "ringVox" }
MeshRuntime.SLOTS = SLOT_NAMES

local function releaseData(rec)
  if rec and rec.data and rec.data.release then pcall(rec.data.release, rec.data) end
  if rec then rec.data = nil end
end

local function release(mesh)
  if mesh and mesh.release then pcall(mesh.release, mesh) end
end
MeshRuntime.release = release

local function meshOf(data, quads, expanded)
  local ok, mesh = pcall(love.graphics.newMesh, Voxel3D.FORMAT, data,
                         "triangles", "static")
  if not ok or not mesh then return nil, mesh or "newMesh failed" end
  if expanded then return mesh end
  local okIndex, indices, kind = pcall(GeometryStream.indexData, quads)
  if not okIndex or not indices then
    release(mesh)
    return nil, indices or "index allocation failed"
  end
  local okMap, result = pcall(mesh.setVertexMap, mesh, indices, kind)
  release(indices)
  if not okMap or result == false then
    release(mesh)
    return nil, result or "setVertexMap failed"
  end
  return mesh
end

local function releasePages(pages)
  for _, page in ipairs(pages or {}) do release(page.mesh) end
end
MeshRuntime.releasePages = releasePages

function MeshRuntime.fromRecord(rec)
  if rec and rec.pages then
    local pages = {}
    for _, page in ipairs(rec.pages) do
      local mesh, err
      if page.data and page.quads > 0 then mesh, err = meshOf(page.data, page.quads, false) end
      releaseData(page)
      if not mesh then
        releasePages(pages)
        for _, rest in ipairs(rec.pages) do releaseData(rest) end
        return nil, nil, "failed", err or "missing page data"
      end
      pages[#pages + 1] = { mesh = mesh, sections = page.sections,
                            min = page.min, max = page.max }
    end
    if #pages == 0 then return nil, nil, "failed", "missing pages" end
    return pages[1].mesh, pages, "ready"
  end
  if not rec or (rec.quads == 0 and (rec.n or 0) == 0) then
    releaseData(rec)
    return false, nil, "empty"
  end
  if not rec.data or not rec.quads or rec.quads <= 0 then
    releaseData(rec)
    return nil, nil, "failed", "missing geometry"
  end
  local mesh, err = meshOf(rec.data, rec.quads, rec.expanded)
  releaseData(rec)
  if not mesh then return nil, nil, "failed", err end
  return mesh, nil, "ready"
end

function MeshRuntime.releaseFigures(list)
  for _, figure in ipairs(type(list) == "table" and list or {}) do
    release(figure.mesh)
  end
end

local function recBytes(rec)
  return rec and rec.n and rec.n * GeometryStream.STRIDE or 0
end

function MeshRuntime.stage(records)
  return { state = "pending", records = records, slots = {}, figures = {}, nextSlot = 1, nextFig = 1 }
end

function MeshRuntime.step(st, budget, force)
  local spent = 0
  local records = st.records
  local figs = records.figures or {}
  while true do
    local rec, slot
    if st.nextSlot <= #SLOT_NAMES then
      slot = SLOT_NAMES[st.nextSlot]
      rec = records[slot]
    elseif st.nextFig <= #figs then
      rec = figs[st.nextFig].rec
    else
      st.state = st.hasMesh and "ready" or "empty"
      return spent, true
    end
    local bytes = recBytes(rec)
    if bytes > 0 and spent + bytes > budget and not (force and spent == 0) then
      return spent, false
    end
    local mesh, pages, state, err = MeshRuntime.fromRecord(rec)
    if state == "failed" then
      st.state, st.error = state, tostring(err)
      return spent + bytes, true, st.error
    end
    if mesh then st.hasMesh = true end
    if slot then
      local sections = pages and pages[1].sections or (mesh and rec and rec.sections) or nil
      st.slots[slot] = { state = state, mesh = mesh, sections = sections, pages = pages }
      st.nextSlot = st.nextSlot + 1
    else
      local f = figs[st.nextFig]
      for _, page in ipairs(pages or { { mesh = mesh } }) do
        if page.mesh then
          st.figures[#st.figures + 1] = { mesh = page.mesh, wx = f.wx, wz = f.wz, y = f.y, w = f.w }
        end
      end
      st.nextFig = st.nextFig + 1
    end
    spent = spent + bytes
  end
end

local function releaseSlot(entry, slot)
  local pages = entry.pages and entry.pages[slot]
  if pages then
    releasePages(pages)
    entry.pages[slot] = nil
  else
    release(entry[slot])
  end
  entry[slot] = nil
end

function MeshRuntime.commit(entry, st)
  if st.state ~= "ready" and st.state ~= "empty" then return false end
  entry.state = st.state
  local sections = { body = {}, ring = {} }
  local pages = {}
  for _, slot in ipairs(SLOT_NAMES) do
    local staged = st.slots[slot] or {}
    releaseSlot(entry, slot)
    entry[slot] = staged.mesh or false
    pages[slot] = staged.pages
      or (staged.mesh and { { mesh = staged.mesh, sections = staged.sections } }) or nil
    if slot == "body" or slot == "ring" then
      sections[slot].terrain = staged.sections
    elseif slot == "bodyWater" or slot == "ringWater" then
      sections[slot == "bodyWater" and "body" or "ring"].water = staged.sections
    else
      sections[slot] = staged.sections
    end
  end
  MeshRuntime.releaseFigures(entry.figures)
  entry.decisions = st.records and st.records.decisions or nil
  entry.figures = st.figures
  entry.sections = sections
  entry.pages = pages
  st.slots, st.figures = {}, {}
  st.state = "committed"
  return true
end

function MeshRuntime.discard(st)
  for _, staged in pairs(st.slots) do
    if staged.pages then releasePages(staged.pages) else release(staged.mesh) end
  end
  MeshRuntime.releaseFigures(st.figures)
  GeometryStream.releaseRecords(st.records)
  st.records = nil
  st.slots, st.figures = {}, {}
end

function MeshRuntime.apply(entry, records)
  local st = MeshRuntime.stage(records)
  MeshRuntime.step(st, math.huge, true)
  if MeshRuntime.commit(entry, st) then return true end
  MeshRuntime.discard(st)
  return false, st.error
end

function MeshRuntime.releaseEntry(entry)
  for _, slot in ipairs(SLOT_NAMES) do releaseSlot(entry, slot) end
  MeshRuntime.releaseFigures(entry.figures)
  entry.figures = nil
  entry.sections = nil
  entry.pages = nil
end

function MeshRuntime.pages(entry, slot)
  return entry and entry.pages and entry.pages[slot] or nil
end

return MeshRuntime
