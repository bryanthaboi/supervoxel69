local probe = io.open("src/core/Data.lua", "r")
if probe then
  probe:close()
else
  local status = os.execute(("cd ../.. && %s mods/supervoxel69/tests/loading_width_arity_test.lua")
    :format(arg[-1] or "luajit"))
  os.exit((status == 0 or status == true) and 0 or 1)
end
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
local Data = require("src.core.Data")
Data:load()
local run = T.sdk.loadMod("mods/supervoxel69", { data = Data })
T.eq(#run.errors, 0, "loads clean")
local lib = run.loader.exports.supervoxel69.lib
local Font = require("src.render.Font")
local width = Font.width
Font.width = function(text) return #text * 8, nil end
for _, path in ipairs({ "mods/supervoxel69/gen1/main.lua", "mods/supervoxel69/gen2/main.lua" }) do
  local Source = assert(loadfile(path))(lib)
  local n = select("#", Source.loadingUi.width("ROUTE 1"))
  T.eq(n, 1, path .. " loadingUi.width passes one value")
  T.eq((Source.loadingUi.width("ROUTE 1")), 56, path .. " loadingUi.width keeps the width")
end
Font.width = width
run.release()
T.finish("loading width arity")
