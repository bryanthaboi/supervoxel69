# Targeted captures

Run the driver with `tools/run_driver.sh` from the engine root. Enable
SuperVoxel69 in a fresh test identity. Start the driver coroutine with

```lua
local full = require("mods.supervoxel69.tools.recache")(game)
print(full.maps, full.rebuiltMaps, full.rebuiltMeshes)
```

Set `SV69_ONLY_MAPS` or `SV69_ONLY_TILESETS`:

```sh
SV69_ONLY_MAPS=PALLET_TOWN,REDS_HOUSE_2F tools/run_driver.sh red sv-red mods/supervoxel69/tools/recache.lua
SV69_ONLY_TILESETS=LOBBY SV69_FORCE=1 tools/run_driver.sh red sv-red mods/supervoxel69/tools/recache.lua
```

Both take comma-separated IDs and combine as a union. Gen 2 uses names like
`TILESET_PLAYERS_HOUSE`, Gen 3 map IDs like `FR_PALLET_TOWN`. Matching meshes
are reused unless `SV69_FORCE=1`. `SV69_LEVEL` (default 1) must match the
capture's voxel level. A partial run never marks the game complete.

The helper returns after the selected variants finish. Include nearby maps for
seam captures. Other maps use the live mesher when requested. Gen 3 also
prepares neighboring relief for seams.

For a fixed list, call `game.mods.exports.supervoxel69.lib.full.target("PLAYERS_HOUSE_1F", nil, true)`
before stepping the cache. Arguments are map IDs, tilesets and force.
Set the voxel level, step until `full.ready` and fail on `full.error`.
Use `game.world:warpToMapId` for Gen 2. Wait for the scene and a rendered frame
before calling `U.still`. End with `love.event.quit(0)` or `love.event.quit(1)`.
