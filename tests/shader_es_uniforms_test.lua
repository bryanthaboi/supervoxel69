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

local function preprocess(src, defs)
  local out, stack, live = {}, {}, true
  for line in src:gmatch("[^\n]+") do
    local word, rest = line:match("^%s*#(%a+)%s*(.-)%s*$")
    if word == "ifdef" or word == "ifndef" or word == "if" then
      stack[#stack + 1] = live
      local on = true
      if word ~= "if" then
        on = defs[rest] == true
        if word == "ifndef" then on = not on end
      end
      live = live and on
    elseif word == "else" then
      live = stack[#stack] and not live
    elseif word == "endif" then
      live = table.remove(stack)
    elseif word == "define" then
      if live then defs[rest:match("^(%S+)")] = true end
    elseif live then
      out[#out + 1] = line
    end
  end
  return table.concat(out, "\n")
end

local SIZE = { float = 1, vec2 = 2, vec3 = 3, vec4 = 4 }

local function decls(body, kind)
  local list = {}
  for decl in body:gmatch(kind .. "%s+[^;]+;") do
    local ty, name = decl:match("(%w+)%s+([%w_]+)%s*;$")
    list[#list + 1] = { ty = ty, name = name, decl = decl }
  end
  return list
end

local function used(body, name)
  local rest = body:gsub("uniform%s+[^;]-%f[%w_]" .. name .. "%s*;", "")
  return rest:find("%f[%w_]" .. name .. "%f[^%w_]") ~= nil
end

local function rows(list)
  local n4, n3, n2, n1 = 0, 0, 0, 0
  for _, u in ipairs(list) do
    local s = SIZE[u.ty]
    if s == 4 then n4 = n4 + 1 elseif s == 3 then n3 = n3 + 1 elseif s == 2 then n2 = n2 + 1 elseif s == 1 then n1 = n1 + 1 end
  end
  local r = n4 + n3 + math.ceil(n2 / 2)
  local free = n3 + (n2 % 2 == 1 and 2 or 0)
  if n1 > free then r = r + math.ceil((n1 - free) / 4) end
  return r
end

local M = dofile(root .. "lib/Mat4.lua")
local D = assert(loadfile(root .. "lib/Voxel3D.lua"))({ require = function(n) return n == "Mat4" and M or {} end })
local GLES2_FRAGMENT_VECTORS, GLES2_VARYING_VECTORS = 16, 8
local LOVE_PIXEL = { { ty = "vec4", name = "love_ScreenSize" } }
local LOVE_VARYING = { { ty = "vec4", name = "VaryingTexCoord" }, { ty = "vec4", name = "VaryingColor" } }
local DOORS = { "cutDoorA", "cutDoorB", "cutDoorZ" }
local variants = {
  { "lite", D._source(false, false, true), GLES2_FRAGMENT_VECTORS, true },
  { "lite bare", D._source(false, true, true), GLES2_FRAGMENT_VECTORS, true },
  { "plain", D._source(false, false), 18, true },
  { "bare", D._source(false, true), 18, true },
  { "grid", D._source(true, false), 18, true },
  { "lite doorless", D._source(false, false, true, true), GLES2_FRAGMENT_VECTORS, false },
  { "plain doorless", D._source(false, false, false, true), GLES2_FRAGMENT_VECTORS, false },
  { "bare doorless", D._source(false, true, false, true), GLES2_FRAGMENT_VECTORS, false },
  { "grid doorless", D._source(true, false, false, true), GLES2_FRAGMENT_VECTORS, false },
}
for _, v in ipairs(variants) do
  local name, src, cap, doors = v[1], v[2], v[3], v[4]
  local vertex = preprocess(src, { VERTEX = true, GL_ES = true })
  local pixel = preprocess(src, { PIXEL = true, GL_ES = true })
  local effect = assert(pixel:match("vec4 effect(%b().*)"), name .. ": has an effect")
  local params, code = effect:match("^(%b())(.*)$")
  check(params:find("vec2 tc", 1, true) and not code:find("%f[%w_]tc%f[^%w_]") and not code:find("%f[%w_]sc%f[^%w_]"),
    name .. ": effect never reads its mediump coordinates")
  local inVertex = {}
  for _, u in ipairs(decls(vertex, "uniform")) do inVertex[u.name] = true end
  local active, both, declared = {}, {}, {}
  for _, u in ipairs(LOVE_PIXEL) do active[#active + 1] = u end
  for _, u in ipairs(decls(pixel, "uniform")) do
    declared[u.name] = true
    if inVertex[u.name] then both[#both + 1] = u.name end
    if SIZE[u.ty] and used(pixel, u.name) then active[#active + 1] = u end
  end
  check(#both == 0, ("%s: no uniform in both stages (%s)"):format(name, table.concat(both, " ")))
  for _, door in ipairs(DOORS) do
    if doors then
      check(not inVertex[door] and declared[door] and used(pixel, door), ("%s: %s is a live pixel-stage uniform"):format(name, door))
    else
      check(not declared[door] and not inVertex[door], ("%s: %s is compiled out"):format(name, door))
    end
  end
  local n = rows(active)
  check(n <= cap, ("%s: %d packed fragment uniform vectors, cap %d"):format(name, n, cap))
  local vary = {}
  for _, u in ipairs(LOVE_VARYING) do vary[#vary + 1] = u end
  for _, u in ipairs(decls(pixel, "varying")) do vary[#vary + 1] = u end
  local nv = rows(vary)
  check(nv <= GLES2_VARYING_VECTORS, ("%s: %d packed varying vectors, GLES2 floor %d"):format(name, nv, GLES2_VARYING_VECTORS))
  check(not pixel:find("uniform[^;]*%[") and not pixel:find("struct", 1, true)
    and not pixel:find("for%s*%(") and not pixel:find("while%s*%("),
    name .. ": no uniform arrays, structs or loops")
end

do
  local f = assert(io.open(root .. "lib/Water.lua"))
  local code = assert(f:read("*a"):match("EFFECT_PREC vec2 sc%)%s*(%b{})"))
  f:close()
  check(not code:find("%f[%w_]tc%f[^%w_]") and not code:find("%f[%w_]sc%f[^%w_]"),
    "water: effect never reads its mediump coordinates")
end

print(("%d/%d checks passed  (shader es uniforms)"):format(checks - failures, checks))
os.exit(failures == 0 and 0 or 1)
