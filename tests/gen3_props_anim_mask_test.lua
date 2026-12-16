local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."

local failed = 0
local function check(cond, msg)
  if cond then
    print("[ok] " .. msg)
  else
    failed = failed + 1
    print("[FAIL] " .. msg)
  end
end

local files = {}
local cache = { read = function(_, path) return files[path] end }
package.loaded["src.core.game3.tileset_native"] = { _cache = cache }
package.loaded["src.import.gba.extract_island1"] = { NATIVE_ROOT = "native" }

local V = {}
local loaded = {}
function V.require() return {} end
function V.gen3(name)
  if loaded[name] == nil then
    local fn = assert(loadfile(ROOT .. "/gen3/" .. name .. ".lua"))
    loaded[name] = fn(V)
  end
  return loaded[name]
end
function V.read(rel)
  local f = io.open(ROOT .. "/" .. rel, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local Props = V.gen3("Props")

local ok, err = pcall(Props.animWet, "sea_pair")
check(not ok and tostring(err):find("anim_manifest", 1, true) ~= nil,
  "a FRLG pair with no anim manifest in the cache is a hard error")

files["native/sea_pair/anim_manifest.lua"] = 'return { water = { frames = 2, mids = { [1] = 0x110 } } }'
ok, err = pcall(Props.animWet, "sea_pair")
check(not ok and tostring(err):find("anim_water.rgba", 1, true) ~= nil,
  "a declared water bank with no anim_water.rgba is a hard error")

local px = {}
for f = 0, 1 do
  for p = 0, 255 do
    local blue = f == 1 and p == 37
    px[#px + 1] = blue and string.char(0x31, 0x63, 0xb5, 0xff) or string.char(0xce, 0xde, 0xef, 0xff)
  end
end
files["native/sea_pair/anim_water.rgba"] = table.concat(px)
ok, err = pcall(Props.animWet, "sea_pair")
local mask = ok and err and err[0x110]
check(ok and type(mask) == "table" and mask[37] == true and mask[36] == nil,
  "the mask is built once the asset is there, not stuck on an earlier miss")
check(ok and err and err[0x12B] == false, "a mid outside the water bank has no mask")

files["native/dry_pair/anim_manifest.lua"] = "return { flower = { frames = 5, mids = { [1] = 4 } } }"
ok, err = pcall(Props.animWet, "dry_pair")
check(ok and type(err) == "table" and next(err) == nil, "a pair without a water bank has an empty mask")

if failed > 0 then
  print("[test] FAILED " .. failed)
  os.exit(1)
end
print("[test] all passed")
os.exit(0)
