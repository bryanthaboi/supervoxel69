import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import frlg_patch  # noqa: E402

scripts = os.path.join(frlg_patch.TREE, "3ds_port", "scripts")
if not os.path.isfile(os.path.join(scripts, "voxel_building.py")):
    print("[skip] frlg bevel: no generator tree")
    sys.exit(0)
sys.path.insert(0, scripts)
sys.path.insert(0, frlg_patch.SPECS)
import _kit as kit  # noqa: E402

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


def diagonal(tri):
    return all(abs(abs(p[0] - x0) - abs(p[2] - z0)) < 1e-4 and p[2] <= f and p[0] <= x0 + f - z0 for p in tri)


f, x0, z0 = 80.0, 1.0, 74.0
check(hasattr(kit, "Bevel"), "the kit has a bevelled plan prism")
mesh = kit.Mesh()
kit.Bevel("facade", [(1, 74), (7, 80), (73, 80), (79, 74)], 0, 28, (57, 71, 72), open_top=True).emit(mesh)
west = [t for (t, _, _) in mesh.tris if diagonal(t)]
check(len(west) >= 12, "the west chamfer is laid one texel column at a time")
flat = all(max(p[3] for p in t) - min(p[3] for p in t) <= 1 + 1e-6
           and max(p[4] + p[1] for p in t) - min(p[4] + p[1] for p in t) < 1e-6 for t in west)
check(flat, "each chamfer column reads one drawn column at one row offset (no sawtooth)")
check(all(math.isclose(p[4] + p[1], round(p[4] + p[1]), abs_tol=0.02) for t in west for p in t),
      "chamfer rows land on whole drawn rows")
check(all(".bevel~proj" in tag for (t, _, tag) in mesh.tris if diagonal(t)), "chamfer faces are tagged as projected art")
check(not any(diagonal(t) and ".bevel" not in tag for (t, _, tag) in mesh.tris),
      "the prism's own projected chamfer face is dropped")

check("Bevel(" in open(os.path.join(frlg_patch.SPECS, "_kit.py")).read().split("def chamfered")[1],
      "kit.chamfered lays its facade with the bevel")

check(hasattr(kit, "edge_s") and kit.edge_s(160, 144)["side"] == "void",
      "the kit's south lip is dressed with the void, not a stretch of wall")
import re  # noqa: E402
import glob  # noqa: E402
lips = []
for path in glob.glob(os.path.join(frlg_patch.SPECS, "*.py")):
    lips += [(os.path.basename(path), m) for m in
             re.findall(r'piece\("edge[a-z_]*", \[\], 0, side=([^,]+),', open(path).read())]
check(lips and all(side == '"void"' for _, side in lips) or not lips,
      "every spec's edge lip is the void: %s" % [l for l in lips if l[1] != '"void"'])
import gen_voxel_buildings as g  # noqa: E402
img, foreign = g.side_image({"side": "void"}, set(), None, None, True, 0)
check(img is not None and set(img.getdata()) == {(0, 0, 0, 255)}, "the generator dresses a void side black")

gsrc = open(g.__file__).read()
check('and not pieces[owner[y][x]].get("clear_floor") else None)' in gsrc,
      "a clear_floor piece hides no floor mark under it (the wall's top row is not a stripe)")
check("def cell_ground(" in gsrc.split("def _clear_decal")[1].split("\ndef ")[0],
      "a cleared floor takes its ground's whole cell where its neighbours agree")

spec = kit.cut_corners(dict(walls=dict(x=(0, 144), front=240), parts=lambda: [],
                            exact=[(0, 88, 144, 240), (8, 10, 48, 88)]), 8, 160)
check(spec["exact"] == [(0, 88, 144, 232), (8, 232, 136, 240), (8, 10, 48, 88)],
      "cut corners leave the cut triangles out of the exact proof")
mesh = kit.Mesh()
for p in spec["parts"]():
    p.emit(mesh)
check(len(mesh.tris) > 0 and all(".bevel" in tag for (_, _, tag) in mesh.tris),
      "cut corners lay their two corner faces as bevels")

parts = kit.roof_parts(dict(shape="flat_angled", x=(0, 96), top_x=(8, 88), eave_y=26, top_y=32,
                           top=(4, 42), course=(10, 18), tail=(1, 3), end_rows=(4, 42)),
                      dict(front=72, back=16, top=24))
mesh = kit.Mesh()
for part in parts:
    if isinstance(part, kit.Prism):
        kit.emit_prism(mesh, part)
    else:
        part.emit(mesh)
check({p[1] for t, _, tag in mesh.tris if tag.startswith("fascia") for p in t} == {24, 26},
      "gym fascia closes the gap between the eaves and walls")
for end, edge in ((".end_w", 8), (".end_e", 88)):
    tris = [tri for tri, _, tag in mesh.tris if end in tag]
    check(tris and all(max(p[4] - p[2] for p in t) - min(p[4] - p[2] for p in t) < 1e-6 for t in tris),
          end + " courses keep one art row per depth pixel")
    check(all(abs(p[3] + p[0] - 2 * edge - (32 - p[1]) * (1 if edge == 8 else -1)) < 1e-6
              for t in tris for p in t),
          end + " mirrors the top at the seam")
    check(any(p[2] == 14 and p[4] == 1 for t in tris for p in t) and len(tris) <= 12,
          end + " reaches the back trim within six quads")

if failed:
    print("frlg_bevel_test: %d failed" % failed)
    sys.exit(1)
print("frlg_bevel_test: all passed")
