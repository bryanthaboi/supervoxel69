# SuperVoxel69

The overworld in 3D voxels for every game Gen1Recomp runs: Red, Blue, Yellow,
Gold, Silver, Crystal, FireRed, LeafGreen, Ruby, Sapphire and Emerald.

Grab the zip from [Releases](https://github.com/bryanthaboi/supervoxel69/releases),
then **MODS > Import mod .zip** in the game. Settings are under
**OPTIONS > VOXEL SETTINGS**, or press **8** in the overworld to cycle quality.

## For mod authors

SuperVoxel69 stands every actor up as a card, captured at the game's own pixel size. A mod that
draws its own actors (followers, wild Pokemon) can hand over a card instead, so they keep their
art's resolution and any size, bigger or smaller:

```lua
local sv = mod.find("supervoxel69")
local actors = sv and sv.exports.actors
-- Gen 3, in your actor's draw:
if actors and actors.capturing() and actors.card({
  image = sheet, quad = frame,     -- your art at its own resolution (quad optional)
  x = a.x + 8, y = a.y + 16,       -- its feet, in map pixels
  scale = 0.25,                    -- map pixels per art pixel (16 = one tile)
}) then
  return                           -- taken: SuperVoxel69 draws it
end
-- Gen 1 and 2: give the entity a card, or a method returning one
entity.voxelCard = { image = sheet, quad = frame, scale = 0.25 }
```

A card can also take `ox`, `oy` (its feet within the frame, default bottom middle), `flip`,
`shadow = false` and, in Gen 3, `elevation`. It gets the usual ground, shadow and x-ray.
`card` returns false when it can't take it (draw the actor as usual), and `exports.actors.api`
says which version of this is there.

## Credits

Built from Nexhas28's potato_voxel. Gen 3 terrain is a port of Emerald 3DS by
zallax, used with permission (see [NOTICE.md](NOTICE.md)).
