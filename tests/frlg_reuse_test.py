import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import frlg_patch  # noqa: E402

if not os.path.isdir(frlg_patch.E3DS):
    print("[skip] frlg reuse: no e3ds tree")
    sys.exit(0)
tree = frlg_patch.build(frlg_patch.TREE, frlg_patch.E3DS, frlg_patch.DECOMP)
sys.path.insert(0, os.path.join(tree, "3ds_port", "scripts"))
import gen_voxel_buildings as g  # noqa: E402
import voxel_building as vb  # noqa: E402

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


PC2F, ONE = "LAYOUT_POKEMON_CENTER_2F", "LAYOUT_ONE_ISLAND_POKEMON_CENTER_2F"
twins = g.rooms_modelled({PC2F}) if hasattr(g, "rooms_modelled") else set()
check(ONE in twins, "a layout byte-identical to a modelled room counts as modelled")

room = vb.LayoutArt(PC2F)
keys = g.cell_keys(room)
x, y = 5, 7
del g._PIECES[:]
g._PIECES.append({"spec": {"name": "borrowed", "ground": [0x281]}, "layout": "LAYOUT_POKEMON_CENTER_1F",
                  "size": (1, 1), "pixels": {(8, 8)}, "keys": [[keys[y][x]]], "cells": {},
                  "anchor": (0, 0), "loose": False})
own = ((x * 16, y * 16, x * 16 + 4, y * 16 + 4),)
_, cells = g.place_reused(room, 0x281, (), own)
check((x, y) not in cells, "a borrowed piece never stands on a cell an own piece claims")
_, cells = g.place_reused(room, 0x281, (), ())
check((x, y) in cells, "the same piece stands there when no own piece claims the cell")

print("frlg reuse: %s" % ("FAIL" if failed else "PASS"))
sys.exit(1 if failed else 0)
