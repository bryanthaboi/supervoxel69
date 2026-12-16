import os
import sys
from array import array

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import e3ds_models as M  # noqa: E402

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


def quad(u0, v0, u1, v1):
    out = []
    for (u, v) in ((u0, v0), (u1, v0), (u1, v1), (u0, v0), (u1, v1), (u0, v1)):
        out += [0.0, 0.0, 0.0, float(u), float(v), 1.0]
    return out


verts = array("f", quad(0, 0, 4, 4) + quad(4, 0, 8, 4) + quad(0, 4, 2, 6))
B = dict(verts=verts, under=bytes([0, 0, 1, 1]),
         models=[(1, 1, 0, 0, 12, 0)], pms=[(0, 0, 10, 20)],
         pls=[[7, 0, 0, 0, 0, 6, 12]])

read = M.foreign_floor(B, [0], [(11, 21), (15, 21), (19, 23), (30, 30)])
check((11, 21) in read, "a texel an untagged model face reads is read")
check((15, 21) not in read, "a texel only a bare twin's under decal reads is foreign floor")
check((19, 23) not in read, "page offsets apply: a texel past the faces is not read")
check((10, 24) in M.foreign_floor(B, [0], [(10, 24)]), "placement faces count as readers")
check(M.overlaps([(0, 0), (1, 0), (0, 1)], 0, 0) and not M.overlaps([(1, 0), (2, 0), (1, 1)], 0, 0),
      "a face reads a texel only where it covers some of it, not along a shared edge")

under = [(old, new) for old, new in M.UNDER_PATCHES]
check(len(under) == 3 and all(old in new for old, new in under), "the under patches only add lines")


class Shop:
    metatiles = [512, 168]
    has_metatile = M.Pair.has_metatile


B2 = dict(B, conds={1: (0x2B2, 0, 2), 2: (0x2A7, 0, 0)})
check(M.standing(B2, [0, 1, 2], Shop()) == [0, 2],
      "a placement shown only on a metatile past the retail secondary set never stands")

TREE = os.path.join(HERE, "..", "..", "..", ".bazinga", "voxel", "e3ds_tree")
if not os.path.isdir(os.path.join(TREE, ".git")):
    print("[skip] retail tileset view: no Emerald 3DS tree checkout")
else:
    sec = os.path.join(TREE, "data", "tilesets", "secondary")
    ever, ship = M.retail(os.path.join(sec, "ever_grande")), M.retail(os.path.join(sec, "inside_ship"))
    check(ever is not None and ever["tiles"] == 320 and len(ever["metatiles"]) == 168 * 16,
          "Ever Grande is the cart's 320 tiles and 168 metatiles, not the shrine patch's")
    check(ever is not None and not any(ever["pals"][7][1:]) and not any(ever["pals"][12][1:]),
          "Ever Grande palettes 7 and 12 are the cart's black rows")
    check(ship is not None and ship["tiles"] == 342 and len(ship["metatiles"]) == 252 * 16,
          "the ship is the cart's 342 tiles and 252 metatiles")
    check(M.retail(os.path.join(sec, "mauville")) is None, "an unpatched tileset reads as it is")
    lays = M.retail_layouts(TREE)
    check("LAYOUT_EVER_GRANDE_CITY" in lays and "LAYOUT_ABANDONED_SHIP_ENGINE_ROOM" not in lays and
          "LAYOUT_VICTORY_ROAD_HIDDEN_PASSAGE" not in lays, "layouts the 3DS patches add are not the cart's")

print("ALL PASS" if failed == 0 else "FAILED %d" % failed)
sys.exit(1 if failed else 0)
