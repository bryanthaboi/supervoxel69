import contextlib
import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import frlg_patch  # noqa: E402

if not os.path.isdir(frlg_patch.E3DS):
    print("[skip] frlg lint at: no e3ds tree")
    sys.exit(0)
tree = frlg_patch.build(frlg_patch.TREE, frlg_patch.E3DS, frlg_patch.DECOMP)
sys.path.insert(0, os.path.join(tree, "3ds_port", "scripts"))
import gen_voxel_buildings as g  # noqa: E402
import voxel_building_specs as S  # noqa: E402

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


spec = next((s for s in S.SPECS if s.get("name") == "pewter_city_gym_room"), None)
if spec is None:
    print("[skip] frlg lint at: no pewter_city_gym_room spec")
    sys.exit(0)
copies = [p for p in spec["interior"]["pieces"] if p.get("at")]
check(len(copies) > 0, "the Pewter gym room stands a piece again with at=")
buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    g.interior_specs(spec)
lost = [line.strip() for line in buf.getvalue().splitlines() if "is in no piece" in line]
check(not lost, "cells an at= copy stands on count as claimed (%d reported in no piece)" % len(lost))

base = next((s for s in S.SPECS if s.get("name") == "league_lorelei_room"), None)
advance = next((s for s in S.SPECS if s.get("name") == "league_lorelei_room_advance"), None)
if base is not None and advance is not None and advance["interior"].get("draw"):
    for s in (base, advance):
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            g.interior_specs(s)
    lost = [line.strip() for line in buf.getvalue().splitlines() if "is in no piece" in line]
    check(not lost, "a draw spec counts its layout's base spec cells (%d reported in no piece)" % len(lost))

print("frlg lint at: %s" % ("FAIL" if failed else "PASS"))
sys.exit(1 if failed else 0)
