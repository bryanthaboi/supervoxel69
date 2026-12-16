require("love.filesystem")
require("love.data")
local root, dirs, out = ...
local function md5(s) return love.data.encode("string", "hex", love.data.hash("md5", s)) end
local parts = {}
local function walk(rel)
  local full = root == "" and rel or (root .. "/" .. rel)
  local names = love.filesystem.getDirectoryItems(full) or {}
  table.sort(names)
  for _, name in ipairs(names) do
    local info = love.filesystem.getInfo(full .. "/" .. name)
    if info and info.type == "directory" then
      if not walk(rel .. "/" .. name) then return false end
    elseif info and info.type == "file" then
      local src = love.filesystem.read(full .. "/" .. name)
      if type(src) ~= "string" then return false end
      parts[#parts + 1] = rel .. "/" .. name .. "=" .. md5(src)
    end
  end
  return true
end
local ok = true
for i = 1, #dirs do
  if not walk(dirs[i]) then ok = false break end
end
love.thread.getChannel(out):push(ok and #parts > 0 and md5(table.concat(parts, "|")) or false)
