import os
import struct
import sys
import tempfile
import zlib
from array import array

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import e3ds_models as em  # noqa: E402
import frlg_patch  # noqa: E402

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


def quad(x0, x1, y0, y1, z0, z1):
    a, b, c, d = (x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)
    out = []
    for p in (a, b, c, a, c, d):
        out += [p[0], p[1], p[2], p[0], p[1], 0.9]
    return out


verts = array("f", quad(0, 1, 0, 0, 0, 1) + quad(0, 1, 0, 1, 1, 1) + quad(1, 2, 0, 1, 2, 2))
flags = bytes([0, 0, 1, 1, 0, 0])
table, quads, tris, cards = em.mesh_cards(verts, 0, len(verts) // 6, flags)
check(len(quads) == 3 and not tris, "card and plain faces still pair into quads")
check(cards == [1], "the card quad is the second quad of the mesh")
check(em.mesh(verts, 0, len(verts) // 6) == (table, quads, tris), "mesh without flags keeps its old result")
check(em.mesh_cards(verts, 0, len(verts) // 6)[3] == [], "no flags, no cards")
mixed = bytes([0, 1, 0, 0, 0, 0])
try:
    em.mesh_cards(verts, 0, len(verts) // 6, mixed)
    check(False, "half a card quad is refused")
except SystemExit:
    check(True, "half a card quad is refused")
sec = em.card_section([(0, 1), (3, 7)])
check(sec == struct.pack("<HHHHH", 2, 0, 1, 3, 7), "CARD section: count then (model, quad) pairs")

src = os.path.join(frlg_patch.E3DS, "3ds_port", "scripts", "gen_voxel_buildings.py")
if os.path.exists(src):
    text = open(src, encoding="utf-8").read()
    check(all(text.count(old) == 1 for old, _ in frlg_patch.CARD_PATCHES), "card patches anchor once in the generator")
    check(all(p in frlg_patch.PATCHES["gen_voxel_buildings.py"] for p in frlg_patch.CARD_PATCHES),
          "the FRLG tree carries the card patches")
    rule = [new for old, new in frlg_patch.CARD_PATCHES if "card_tris.append" in new][0]
    expr = rule.split("card_tris.append(")[1].split(")\n")[0]
    for tag, want in (("plant.card", 1), ("plant~live.card", 1), ("x.card~proj", 1), ("card.card", 1),
                      ("cardboard.wall", 0), ("roof.top", 0), ("card~proj", 0)):
        got = eval(expr, {"tag": tag})
        check(got == want, "tag %s -> %d" % (tag, want))
else:
    print("[skip] card patches: no e3ds tree")

with tempfile.TemporaryDirectory() as d:
    path = os.path.join(d, "buildings.bin")
    open(path + ".cards", "wb").write(bytes([1, 1]))
    head = b"VXB9" + struct.pack("<HHHHHHIHHHH", 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0)
    open(path, "wb").write(head + struct.pack("<36f", *([0.0] * 36)))
    B = em.read_buildings(path)
    check(B["cards"] == bytes([1, 1]), "read_buildings picks up the .cards sidecar")
    os.remove(path + ".cards")
    check(em.read_buildings(path)["cards"] is None, "no sidecar, no card flags")


def card_count(blob):
    raw = zlib.decompress(blob)
    o = 12
    while o + 8 <= len(raw):
        tag, n = raw[o:o + 4], struct.unpack_from("<I", raw, o + 4)[0]
        if tag == b"CARD":
            return struct.unpack_from("<H", raw, o + 8)[0]
        o += 8 + n
    return 0


e3ds = os.path.join(HERE, "..", "gen3", "e3ds")
listed = os.path.join(e3ds, "frlg_models.txt")
if os.path.exists(listed):
    keys = dict(reversed(line.split()[:2]) for line in open(listed) if line.strip())
    for name in ("LAYOUT_POKEMON_CENTER_1F", "LAYOUT_INDIGO_PLATEAU_POKEMON_CENTER_1F", "LAYOUT_ROUTE2_ENTRANCE",
                 "LAYOUT_PALLET_TOWN_PROFESSOR_OAKS_LAB", "LAYOUT_CERULEAN_CITY", "LAYOUT_ROUTE10",
                 "LAYOUT_CELADON_CITY_DEPARTMENT_STORE_1F", "LAYOUT_SILPH_CO_5F", "LAYOUT_FUCHSIA_CITY_SAFARI_ZONE_OFFICE",
                 "LAYOUT_CINNABAR_ISLAND_POKEMON_LAB_ENTRANCE", "LAYOUT_FIVE_ISLAND_RESORT_GORGEOUS_HOUSE",
                 "LAYOUT_SEVEN_ISLAND_HOUSE_ROOM2", "LAYOUT_TRAINER_TOWER_LOBBY"):
        key = keys.get(name)
        path = key and os.path.join(e3ds, key + ".models.bin")
        n = card_count(open(path, "rb").read()) if path and os.path.exists(path) else 0
        check(n > 0, "%s ships card quads (%d)" % (name, n))
for name, key in (("LAYOUT_LILYCOVE_CITY_DEPARTMENT_STORE_1F", "e25e4dae8390ea3cbb0f4e46886d1d72"),
                  ("LAYOUT_MAUVILLE_CITY", "85055b26f6b7c6d1c02f7476a629d567"),
                  ("LAYOUT_MAUVILLE_CITY_GYM", "ce096e65436c5fe189a5bd84db99ad0b")):
    path = os.path.join(e3ds, key + ".models.bin")
    n = card_count(open(path, "rb").read()) if os.path.exists(path) else 0
    check(n > 0, "%s ships card quads (%d)" % (name, n))

if failed:
    print("card_tag_test: %d failed" % failed)
    sys.exit(1)
print("card_tag_test: all passed")
