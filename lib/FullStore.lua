local V = ...
local md5 = V.require("CacheIdentity").md5
local Store = {}

function Store.open(cache, game, revision, catalog)
  local root = "full/" .. game .. "/"
  local signature = md5(revision)
  local signatures = { complete = catalog and md5(revision .. catalog) or signature }
  local files, store = {}, { bytes = 0, counts = {}, sizes = {}, writes = 0 }
  local function name(kind, id)
    return kind .. "/" .. md5(id) .. ".bin"
  end
  function store.bind(kind, id, dependency)
    signatures[name(kind, id)] = md5(signature .. dependency)
  end
  local function account(path, size)
    local delta = size - (files[path] or 0)
    local kind = path:match("^%w+")
    if not files[path] then store.counts[kind] = (store.counts[kind] or 0) + 1 end
    files[path] = size
    store.sizes[kind] = (store.sizes[kind] or 0) + delta
    store.bytes = store.bytes + delta
  end
  local function read(path, expected)
    local raw = cache:read(root .. path)
    if not raw or raw:sub(1, 32) ~= (expected or signatures[path] or signature) then return end
    local blob = raw:sub(65)
    if md5(blob) ~= raw:sub(33, 64) then return end
    return blob, #raw
  end
  local function write(path, blob)
    local raw = (signatures[path] or signature) .. md5(blob) .. blob
    assert(cache:write(root .. path, raw))
    assert(cache:read(root .. path) == raw, "cache verification failed " .. path)
    return #raw
  end
  function store.has(kind, id)
    return files[name(kind, id)] ~= nil
  end
  function store.read(kind, id)
    local path = name(kind, id)
    local blob, size = read(path)
    if blob then account(path, size) end
    return blob
  end
  function store.write(kind, id, blob)
    local path = name(kind, id)
    account(path, write(path, blob))
    store.writes = store.writes + 1
  end
  function store.restore(step)
    local list = read("complete")
    if not list then return false end
    local checked = {}
    for path, size, expected in list:gmatch("([%w/%.]+) (%d+) (%x+)\n") do
      local _, actual = read(path, expected)
      if actual ~= tonumber(size) then return false end
      checked[path] = { actual, expected }
      step()
    end
    for path, entry in pairs(checked) do
      signatures[path] = entry[2]
      account(path, entry[1])
    end
    if not next(checked) then return false end
    if cache:read(root .. "partial") then store.finish() end
    return true
  end
  local function previous(index, visit)
    local old = cache:read(root .. index)
    if old and md5(old:sub(65)) == old:sub(33, 64) then
      for path in old:sub(65):gmatch("(%w+/%x+%.bin) ") do visit(path) end
    end
  end
  function store.finish(partial)
    local list = {}
    if partial then
      local paths = {}
      previous("partial", function(path) paths[path] = true end)
      for path in pairs(files) do paths[path] = true end
      for path in pairs(paths) do list[#list + 1] = path .. " \n" end
      table.sort(list)
      local body = table.concat(list)
      if read("partial") ~= body then write("partial", body) end
      return
    end
    for path, size in pairs(files) do
      list[#list + 1] = path .. " " .. size .. " " .. (signatures[path] or signature) .. "\n"
    end
    table.sort(list)
    local obsolete = {}
    local function prune(path)
      if not files[path] then obsolete[path] = true end
    end
    previous("complete", prune)
    previous("partial", prune)
    local body = table.concat(list)
    if read("complete") ~= body then write("complete", body) end
    for path in pairs(obsolete) do cache:delete(root .. path) end
    if cache:read(root .. "partial") then cache:delete(root .. "partial") end
  end
  return store
end

return Store
