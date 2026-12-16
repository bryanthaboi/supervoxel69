import importlib.util
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import frlg_patch  # noqa: E402

src = os.path.join(frlg_patch.E3DS, "3ds_port", "scripts")
scripts = os.path.join(frlg_patch.TREE, "3ds_port", "scripts")
if not (os.path.isfile(os.path.join(src, "gen_voxel_buildings.py"))
        and os.path.isfile(os.path.join(scripts, "voxel_building.py"))):
    print("[skip] frlg plate: no generator tree")
    sys.exit(0)
sys.path.insert(0, scripts)
sys.path.insert(0, frlg_patch.SPECS)

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


def patched(name):
    text = open(os.path.join(src, name), encoding="utf-8").read()
    for old, new in frlg_patch.PATCHES.get(name, []):
        text = text.replace(old, new) if text.count(old) == 1 else text
    return text


gen = patched("gen_voxel_buildings.py")
check('if not mine and not pc.get("walls") and not pc.get("plate"):' in gen,
      "a plate piece is exempt from 'claims no pixel'")
check('if rect is None or pieces[k].get("plate"):' in gen, "a plate claims no floor decal cells")
check("vb.Plate(" in gen.split('elif not mine:\n            parts = []')[0][-600:],
      "a plate piece emits its level quads before the walls-only branch")

vb_text = patched("voxel_building.py")
check("class Plate:" in vb_text, "the generator has a Plate part")
if "class Plate:" in vb_text:
    tmp = tempfile.mkdtemp()
    path = os.path.join(tmp, "voxel_building_plate.py")
    open(path, "w", encoding="utf-8").write(vb_text)
    spec = importlib.util.spec_from_file_location("voxel_building_plate", path)
    vbp = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(vbp)
    mesh = vbp.Mesh()
    vbp.Plate("well", 16, 52, 48, 79, 0.5, vbp.Tile(16, 32, 32, 40)).emit(mesh)
    tris = mesh.tris
    check(len(tris) == 16, "a 32x27 plate tiled 16x8 is 8 quads (%d tris)" % len(tris))
    check(all(abs(p[1] - 0.5) < 1e-6 for (t, _, _) in tris for p in t), "the plate lies level at its lift")
    rows = [p[2] - p[1] for (t, _, _) in tris for p in t]
    xs = [p[0] for (t, _, _) in tris for p in t]
    check(min(rows) >= 52 - 1e-6 and max(rows) <= 79 + 1e-6 and min(xs) >= 16 and max(xs) <= 48,
          "at 45 degrees the plate covers only its own rows")
    check(all("~behind" in tag for (_, _, tag) in tris), "the plate is out of the exact proof")
    check(all(32 <= p[4] <= 40 and 16 <= p[3] <= 32 for (t, _, _) in tris for p in t),
          "the plate's texels stay inside its side rect")

import _kit as kit  # noqa: E402
check(hasattr(kit, "plate"), "the kit has a plate filler")
if hasattr(kit, "plate"):
    pc = kit.plate("plate_well_w", [(16, 52, 48, 79)], side=(16, 32, 32, 40))
    check(pc["shape"] == [] and pc["plate"] == [(16, 52, 48, 79)] and pc.get("alone"),
          "kit.plate is a shapeless piece kept to its own room")

sys.path.insert(0, os.path.join(HERE, "..", "tools", "frlg_specs"))
try:
    import celadon_saffron as cs  # noqa: E402
    rooms = {s["name"]: s for s in cs.SPECS}
    for f in ("2f", "3f", "4f", "5f"):
        pcs = rooms["cs_room_celadon_city_department_store_" + f]["interior"]["pieces"]
        names = {p["name"] for p in pcs if p.get("plate")}
        check(names == {"plate_well_w", "plate_well_e"}, "Dept %s covers both stairwell gaps with plates" % f.upper())
except ImportError as e:
    check(False, "celadon_saffron loads: %s" % e)

if failed:
    print("frlg_plate_test: %d failed" % failed)
    sys.exit(1)
print("frlg_plate_test: all passed")
