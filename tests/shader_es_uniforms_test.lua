local root = "mods/supervoxel69/"
local probe = io.open(root .. "lib/Voxel3D.lua", "r")
if probe then
  probe:close()
else
  root = ""
end

local failures, checks = 0, 0
local function check(ok, label)
  checks = checks + 1
  if not ok then
    failures = failures + 1
    print("FAIL " .. label)
  end
end

local function blocks(path)
  local f = assert(io.open(root .. path, "r"))
  local text = f:read("*a")
  f:close()
  local out = {}
  for body in text:gmatch("%[%[(.-)%]%]") do
    if body:find("#ifdef VERTEX", 1, true) and body:find("#ifdef PIXEL", 1, true) then
      out[#out + 1] = body
    end
  end
  return out
end

for _, path in ipairs({ "lib/Voxel3D.lua", "lib/Water.lua" }) do
  local found = blocks(path)
  check(#found > 0, path .. ": has a two-stage shader")
  for i, body in ipairs(found) do
    local depth, shared = 0, {}
    for line in body:gmatch("[^\n]+") do
      local t = line:match("^%s*(.-)%s*$")
      if t:match("^#if") then
        if depth > 0 or t == "#ifdef VERTEX" or t == "#ifdef PIXEL" then depth = depth + 1 end
      elseif t:match("^#endif") then
        if depth > 0 then depth = depth - 1 end
      elseif depth == 0 and t:match("^uniform%s") then
        shared[#shared + 1] = t
      end
    end
    check(#shared == 0, ("%s shader %d: no uniform in both stages (%s)")
      :format(path, i, table.concat(shared, " ")))
  end
end

print(("%d/%d checks passed  (shader es uniforms)"):format(checks - failures, checks))
os.exit(failures == 0 and 0 or 1)
