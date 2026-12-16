local root = arg[1] or arg[0]:match("^(.*)/tests/") or "."
local function noop() end
local function up(fn, key)
  for i = 1, 80 do
    local name, value = debug.getupvalue(fn, i)
    if name == key then return value end
    if not name then break end
  end
  error("missing " .. key)
end

local calls, model = {}, nil
love = { graphics = {
  push = noop, pop = noop, origin = noop, setDepthMode = noop, setShader = noop,
  newShader = function() return {} end,
} }
local modules = {
  Mat4 = dofile(root .. "/lib/Mat4.lua"),
  VoxelState = { angle = math.pi / 2 },
  ChunkMesher = { setPaged = noop, figures = noop },
  TileShape = { groundAt = function() return 3 end },
  Voxel3D = {
    glass = noop, boxVisible = function() return true end,
    U = { num = noop, v3 = noop, mat = function(_, key, value)
      if key == "model" then model = value end
    end },
  },
}
local function check(gen)
  local scene = assert(loadfile(root .. "/lib/VoxelScene.lua"))({
    generation = gen, require = function(name) return modules[name] or {} end,
  })
  local collect = up(scene.render, "collectPoses")
  local cast = up(up(scene.render, "drawScene"), "drawCast")
  up(collect, "cur").info = {}
  local function frame(list, expected)
    calls = {}
    local state = { entities = list, map = { id = "UNION_ROOM" } }
    collect(state)
    cast(state)
    assert(table.concat(calls, ",") == expected, table.concat(calls, ","))
  end
  local function record(e, x, y)
    assert(model[4] == 48 and model[8] == 3 and model[12] == 88)
    local sign = gen == 1 and 1 or -1
    assert(x == sign * 48 and y == sign * 80)
    calls[#calls + 1] = e.unionOverlay and "tag" or "member"
  end
  local member = { px = 48, py = 80, cellX = 3, cellY = 5, draw = record }
  if gen == 1 then
    member.unionMember = true
    function member:pose() return nil, self.px, self.py end
    local tag = { unionOverlay = true, presence = {}, px = 0, py = -1, draw = record }
    frame({ tag }, "")
    frame({ member }, "member")
    tag.presence.focus = member
    frame({ tag, member }, "member,tag")
  else
    member.unionSlot = 1
    frame({ member }, "member")
  end
  frame({}, "")
end

check(1)
check(2)
print("PASS union room members and focused tag")
