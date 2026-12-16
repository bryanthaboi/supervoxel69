# Notice

The Gen 3 voxel world in this mod (`gen3/E3ds.lua`, `gen3/Mesher.lua`, the
per-layout data in `gen3/e3ds/` and `tools/e3ds_export.py`) is a port of the
voxel pipeline from Emerald 3DS by zallax.

- Project: Emerald 3DS
- Author: zallax
- Repository: https://github.com/ZallaxDev/emerald-3ds
- Commit: b9c0c94

The relief, cut, terrace and region rules, the mesher logic and the camera and
lighting constants come from that project and are used with the author's
permission. The data in `gen3/e3ds/` is produced by running its generators
against the pokeemerald decompilation; it holds layout decisions only, no
graphics or ROM bytes.

The tree system in `gen3/Trees.lua` ports `3ds_port/src/voxel/voxel_tree.c`
from the same commit. `gen3/trees.bin` is his tree texture
(`3ds_port/assets/voxel/trees/*.png`) turned into texel references by
`tools/e3ds_trees.py`: every texel he took from the game is a reference to a
metatile pixel or palette entry of the player's own tileset, rebuilt at
runtime; only the texels he drew in colours of his own (305 of them) travel as
colours, with his permission.
