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

### 3D models (`api >= 2`)

A mod with its own 3D models can stand them in for any actor, in every game. Register one
provider; SuperVoxel69 asks it once per visible actor per frame and draws what it returns with
the usual depth, blob shadow, x-ray and culling:

```lua
local actors = sv and sv.exports.actors
if actors and (actors.api or 1) >= 2 then
  local Mat4 = actors.Mat4
  local body = actors.newMesh(verts, indices)  -- verts in actors.FORMAT: x, y, z, u, v, shade
  actors.models(function(pose)
    if pose.id ~= "SPRITE_RED" then return nil end     -- nil keeps the card
    local model = Mat4.mul(Mat4.translate(pose.x, pose.y, pose.z), Mat4.rotateY(yawFor(pose.facing)))
    return { { mesh = body, texture = skin, model = model } }
  end)
end
```

`pose` is one reused table: `gen`, `kind` (`"player"` or `"npc"`), `id` (the sprite def id in
Gen 1 and 2, the object graphics id in Gen 3), `def` and `sprite` (Gen 1 and 2), `frame`,
`mirror`, `facing`, `phase`, `flip`, `x`, `y`, `z` (the actor's feet in map pixels, `y` up),
`isPlayer`, `entity` (Gen 1 and 2), `colors` (the four shades SuperVoxel69 uses for the sprite,
Gen 1 and 2) and `time`. Copy what you keep.

Each draw is `{ mesh, texture, model, outline }`: `model` is a row-major `Mat4` (required),
`texture` an image, and `outline` an optional inverted-hull mesh drawn with front faces culled.
Bodies are drawn with back faces culled: if a model shows inside out, reverse its index order.
The list can also set `shadow = false` (no blob) and `xray` (how far the see-through copy is
pulled toward the camera, default 16; raise it for models taller than about 24 px). Anything malformed, or a provider that
errors, keeps the card for that frame. `actors.models(nil)` removes the provider.

A list can also take the actor over: `hide = true` (with or without draws) draws nothing of
the actor, card, shadow or x-ray, that frame. In Gen 1, `fly = true` or `rod = true` on the
player's list says your models show the player's Fly bird or fishing rod, so SuperVoxel69 skips
its own 2D bird or rod.

`actors.extra(fn)` does the same for draws not tied to an actor, such as a Fly mount while the
player is hidden: `fn` gets `{ gen, state, player, map, time, x, y, z, ground, flying, arriving,
fishing, colors }` once per scene in Gen 1 and 2 (`x`, `y`, `z` are the player's feet, `y` its
ground height; `flying` and `arriving` are the game's Fly take-off and landing) and returns a list
of draws, which can also set `fly` and `rod`.

## Credits

Built from Nexhas28's potato_voxel. Gen 3 terrain is a port of Emerald 3DS by
zallax, used with permission (see [NOTICE.md](NOTICE.md)).
