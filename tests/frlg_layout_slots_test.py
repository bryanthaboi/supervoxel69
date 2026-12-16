import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import frlg_patch  # noqa: E402

if not os.path.isfile(os.path.join(frlg_patch.DECOMP, "data", "maps", "map_groups.json")):
    print("[skip] frlg layout slots: no pokefirered")
    sys.exit(0)
import frlg_models  # noqa: E402

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


tree = frlg_patch.build(frlg_patch.TREE, frlg_patch.E3DS, frlg_patch.DECOMP)
shipped = os.path.join(HERE, "..", "gen3", "e3ds", "frlg_layout_slots.txt")
check(os.path.exists(shipped), "the layout -> map slot table ships with the models")
with tempfile.TemporaryDirectory() as d:
    out = os.path.join(d, "slots.txt")
    fresh = frlg_models.layout_slots(tree, out)
    check(os.path.exists(shipped) and open(out).read() == open(shipped).read(), "shipped table matches pokefirered")
check(fresh.get(1) is not None, "LAYOUT 1 has a map slot")
lua = open(os.path.join(HERE, "..", "gen3", "ModelTex.lua"), encoding="utf-8").read()
check("mapIdFor" not in lua and "frlg_layout_slots.txt" in lua, "ModelTex reads the table, never scans every map header")

if failed:
    print("frlg_layout_slots_test: %d failed" % failed)
    sys.exit(1)
print("frlg_layout_slots_test: all passed")
