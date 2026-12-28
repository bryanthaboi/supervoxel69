local V = ...
local md5 = V.require("CacheIdentity").md5
local Store = {}

local LINE = "([%w/%.]+) (%d+) (%x+)(p?)\n"
local JOURNAL = "(%x+) (%w+) (%x+)\n"

local function body(cache, path)
  local old = cache:read(path)
  if old and md5(old:sub(65)) == old:sub(33, 64) then return old:sub(65) end
end

function Store.open(cache, game, revision, catalog, shared)
  local root = "full/" .. game .. "/"
  local poolRoot = shared and ("full/pool/" .. shared.pool .. "/")
  local sharedRevision = shared and md5(shared.revision)
  local header = shared and ("#pool " .. sharedRevision .. "\n") or ""
  local signature = md5(revision)
  local signatures = { index = catalog and md5(revision .. catalog) or signature }
  local pooled = {}
  local files, store = {}, { bytes = 0, counts = {}, sizes = {}, writes = 0, poolHits = 0 }
  local function name(kind, id)
    return kind .. "/" .. md5(id) .. ".bin"
  end
  local function blobPath(kind, digest)
    return poolRoot .. kind .. "/" .. digest:sub(1, 2) .. "/" .. digest .. ".bin"
  end
  local function journalPath(other)
    return poolRoot .. "journal/" .. other
  end
  local journal
  local function loadJournal()
    if not journal then
      journal = { text = cache:read(journalPath(game)) or "", set = {} }
      for rev, _, digest in journal.text:gmatch(JOURNAL) do journal.set[rev .. digest] = true end
    end
    return journal
  end
  local function saveJournal(text, other)
    local path = journalPath(other or game)
    if text == "" then
      if cache:read(path) then cache:delete(path) end
    else
      assert(cache:write(path, text))
    end
  end
  local function record(kind, digest)
    local j = loadJournal()
    if j.set[sharedRevision .. digest] then return end
    j.set[sharedRevision .. digest] = true
    j.text = j.text .. sharedRevision .. " " .. kind .. " " .. digest .. "\n"
    saveJournal(j.text)
  end
  local function where(path, digest)
    digest = digest or pooled[path]
    if digest then return blobPath(path:match("^%w+"), digest) end
    return root .. path
  end
  function store.bind(kind, id, dependency)
    local path = name(kind, id)
    if shared and shared.kinds[kind] then
      local logical = shared.strip and (id:gsub(shared.strip, "")) or id
      local digest = md5(table.concat({ sharedRevision, kind, logical, dependency }, "|"))
      pooled[path], signatures[path] = digest, digest
    else
      signatures[path] = md5(signature .. dependency)
    end
  end
  local function account(path, size)
    local delta = size - (files[path] or 0)
    local kind = path:match("^%w+")
    if not files[path] then store.counts[kind] = (store.counts[kind] or 0) + 1 end
    files[path] = size
    store.sizes[kind] = (store.sizes[kind] or 0) + delta
    store.bytes = store.bytes + delta
  end
  local function valid(raw, head)
    if not raw or raw:sub(1, 32) ~= head then return end
    local blob = raw:sub(65)
    if md5(blob) ~= raw:sub(33, 64) then return end
    return blob, #raw
  end
  local function read(path, expected, digest)
    return valid(cache:read(where(path, digest)), expected or signatures[path] or signature)
  end
  local function write(path, blob)
    local head = signatures[path] or signature
    local raw = head .. md5(blob) .. blob
    local target = where(path)
    if pooled[path] then record(path:match("^%w+"), pooled[path]) end
    assert(cache:write(target, raw))
    local back = cache:read(target)
    if back == raw then return #raw end
    if pooled[path] then
      local _, size = valid(back, head)
      if not size then _, size = valid(cache:read(target), head) end
      if size then return size end
    end
    error("cache verification failed " .. path)
  end
  function store.has(kind, id)
    return files[name(kind, id)] ~= nil
  end
  function store.read(kind, id)
    local path = name(kind, id)
    local blob, size = read(path)
    if blob then
      account(path, size)
      if pooled[path] then store.poolHits = store.poolHits + 1 end
    end
    return blob
  end
  function store.write(kind, id, blob)
    local path = name(kind, id)
    account(path, write(path, blob))
    store.writes = store.writes + 1
  end
  local function lines(text, visit)
    for path, size, head, flag in (text or ""):gmatch(LINE) do visit(path, tonumber(size), head, flag == "p") end
  end
  function store.restore(step)
    local list = read("index")
    if not list or (shared and list:sub(1, #header) ~= header) then return false end
    local checked, ok = {}, true
    local seen, count = 0, select(2, list:gsub("\n", "")) - (shared and 1 or 0)
    lines(list, function(path, size, head, isPooled)
      if not ok then return end
      local _, actual = read(path, head, isPooled and head or nil)
      if actual ~= size then ok = false return end
      checked[path] = { actual, head, isPooled }
      seen = seen + 1
      step(seen, count)
    end)
    if not (ok and next(checked)) then return false end
    for path, entry in pairs(checked) do
      signatures[path] = entry[2]
      if entry[3] then
        pooled[path] = entry[2]
        store.poolHits = store.poolHits + 1
      end
      account(path, entry[1])
    end
    if cache:read(root .. "targets") then store.finish() end
    return true
  end
  local function entry(path)
    return path .. " " .. files[path] .. " " .. (signatures[path] or signature) .. (pooled[path] and "p" or "") .. "\n"
  end
  local function siblingDigests()
    local keep = {}
    for _, other in ipairs(shared and shared.siblings or {}) do
      if other ~= game then
        for _, list in ipairs({ "index", "targets" }) do
          local text = body(cache, "full/" .. other .. "/" .. list)
          if text and text:sub(1, #header) == header then
            lines(text, function(_, _, head, isPooled) if isPooled then keep[head] = true end end)
          end
        end
      end
    end
    return keep
  end
  local function listed()
    local keep = {}
    for _, other in ipairs(shared.siblings) do
      for _, list in ipairs({ "index", "targets" }) do
        lines(body(cache, "full/" .. other .. "/" .. list), function(_, _, head, isPooled)
          if isPooled then keep[head] = true end
        end)
      end
    end
    return keep
  end
  local function settle(partial)
    local j = loadJournal()
    if j.text == "" then return end
    local current, rest = {}, {}
    for path in pairs(files) do
      if pooled[path] then current[pooled[path]] = true end
    end
    local keep = not partial and listed()
    if keep then
      for _, other in ipairs(shared.siblings) do
        if other ~= game then
          for rev, _, digest in (cache:read(journalPath(other)) or ""):gmatch(JOURNAL) do
            if rev == sharedRevision then keep[digest] = true end
          end
        end
      end
    end
    for rev, kind, digest in j.text:gmatch(JOURNAL) do
      if partial then
        if not (rev == sharedRevision and current[digest]) then
          rest[#rest + 1] = rev .. " " .. kind .. " " .. digest .. "\n"
        end
      elseif not (current[digest] or keep[digest]) then
        cache:delete(blobPath(kind, digest))
      end
    end
    journal = nil
    saveJournal(table.concat(rest))
  end
  function store.finish(partial)
    if partial then
      local byPath = {}
      lines(body(cache, root .. "targets"), function(path, size, head, isPooled)
        byPath[path] = path .. " " .. size .. " " .. head .. (isPooled and "p" or "") .. "\n"
      end)
      for path in pairs(files) do byPath[path] = entry(path) end
      local list = {}
      for _, line in pairs(byPath) do list[#list + 1] = line end
      table.sort(list)
      local text = header .. table.concat(list)
      if read("targets") ~= text then write("targets", text) end
      if shared then settle(true) end
      return
    end
    local list, current = {}, {}
    for path in pairs(files) do
      list[#list + 1] = entry(path)
      if pooled[path] then current[pooled[path]] = true end
    end
    table.sort(list)
    local obsolete, drop = {}, {}
    for _, old in ipairs({ "index", "targets" }) do
      lines(body(cache, root .. old), function(path, _, head, isPooled)
        if isPooled then
          if not current[head] then drop[head] = path:match("^%w+") end
        elseif not files[path] or pooled[path] then
          obsolete[path] = true
        end
      end)
    end
    local text = header .. table.concat(list)
    if read("index") ~= text then write("index", text) end
    for path in pairs(obsolete) do cache:delete(root .. path) end
    if next(drop) then
      local keep = siblingDigests()
      for digest, kind in pairs(drop) do
        if not keep[digest] then cache:delete(blobPath(kind, digest)) end
      end
    end
    if cache:read(root .. "targets") then cache:delete(root .. "targets") end
    if shared then settle(false) end
  end
  local function prune(step)
    local keep
    local everyone = { game }
    for _, other in ipairs(shared.siblings) do
      if other ~= game then everyone[#everyone + 1] = other end
    end
    for _, other in ipairs(everyone) do
      local text = cache:read(journalPath(other))
      if text then
        local rest, stale = {}, false
        for rev, kind, digest in text:gmatch(JOURNAL) do
          if rev == sharedRevision then
            rest[#rest + 1] = rev .. " " .. kind .. " " .. digest .. "\n"
          else
            stale = true
            keep = keep or listed()
            if not keep[digest] then cache:delete(blobPath(kind, digest)) end
          end
        end
        if stale then
          saveJournal(table.concat(rest), other)
          if step then step() end
        end
      end
    end
    journal = nil
  end
  function store.migrate(step)
    local n = 0
    for _, legacy in ipairs({ "complete", "partial" }) do
      local old = cache:read(root .. legacy)
      if old then
        for path in old:sub(65):gmatch("(%w+/%x+%.bin) ") do
          cache:delete(root .. path)
          n = n + 1
          if step and n % 64 == 0 then step() end
        end
        cache:delete(root .. legacy)
      end
    end
    if shared then prune(step) end
    return n
  end
  return store
end

return Store
