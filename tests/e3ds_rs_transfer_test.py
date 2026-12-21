import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import e3ds_rs_alias as A  # noqa: E402

E3 = os.path.join(HERE, "..", "gen3", "e3ds")
failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


def grid(w, h, fill=0):
    return dict(w=w, h=h, blocks=[fill] * (w * h), prim="p", sec="s")


def block(L, x0, y0, w, h, base):
    for y in range(h):
        for x in range(w):
            L["blocks"][(y0 + y) * L["w"] + x0 + x] = base + y * w + x


def look(L, art):
    def at(x, y):
        if 0 <= x < L["w"] and 0 <= y < L["h"]:
            return art(L["blocks"][y * L["w"] + x])
        return None
    return at


def place(x, y, w, h):
    return dict(x=x, y=y, foot=[(x + c % w, y + c // w) for c in range(w * h)])


em, rs = grid(30, 30), grid(30, 30)
block(em, 2, 2, 4, 4, 100)
block(rs, 2, 2, 4, 4, 100)
block(em, 10, 10, 4, 4, 200)
block(rs, 10, 9, 4, 4, 200)
block(em, 20, 2, 5, 5, 300)
block(rs, 20, 2, 5, 5, 400)
block(em, 20, 20, 5, 4, 500)
block(rs, 20, 20, 5, 4, 500)
rs["blocks"][23 * 30 + 22] = 520
block(em, 2, 20, 2, 2, 600)
block(rs, 4, 22, 2, 2, 600)
art = lambda m: (m, 0) if m != 517 else (999, 0)
rs_art = lambda m: (m, 0) if m != 520 else (998, 0)
places = [place(2, 2, 4, 4), place(10, 10, 4, 4), place(20, 2, 5, 5), place(20, 20, 5, 4), place(2, 20, 2, 2)]
got = A.match_places(rs, em, 0, 0, places, look(rs, rs_art), look(em, art))
check(got[0] == ("same", 0, 0), "a building drawn the same in both carts stays where it is")
check(got[1] == ("moved", 0, -1), "a building Emerald moved one row is found at its Ruby/Sapphire spot")
check(got[2] is None, "a building Emerald redrew everywhere is dropped")
check(got[3] is None, "a near match with a different metatile id is dropped")
check(got[4] is None, "a small piece found far away is not moved onto the Ruby/Sapphire map")
rs["blocks"][23 * 30 + 22] = 517
got = A.match_places(rs, em, 0, 0, places, look(rs, lambda m: (m, 0)), look(em, art))
check(got[3] == ("near", 0, 0), "a building whose only change is a redrawn door metatile is kept")
rs["sec"] = "other"
got = A.match_places(rs, em, 0, 0, places, look(rs, lambda m: (m, 0)), look(em, art))
check(got[3] is None, "the near match needs the same tileset pair")
em2, rs2 = grid(30, 30), grid(30, 30)
block(em2, 2, 2, 4, 4, 100)
block(rs2, 2, 2, 4, 4, 100)
block(em2, 10, 10, 4, 4, 100)
got = A.match_places(rs2, em2, 0, 0, places[:2], look(rs2, lambda m: (m, 0)), look(em2, lambda m: (m, 0)))
check(got[0] == ("same", 0, 0) and got[1] is None, "a move onto a kept building is refused")


def mesh():
    return struct.pack("<HHH", 0, 0, 0)


def blob_of(plac, deck):
    from e3ds_models import section
    modl = struct.pack("<H", 1) + bytes([2, 2, 0, 0, 0]) + bytes([16, 16, 255, 16]) + bytes(12) + mesh()
    body = struct.pack("<H", len(plac)) + b"".join(
        struct.pack("<HhhhhHHBB", 0, 0, 0, x, y, 0xFFFF, 0xFFFF, 0, 0) + mesh() for x, y in plac)
    dk = struct.pack("<H", len(deck)) + b"".join(bytes([x, y, 1, 2, 3]) for x, y in deck)
    return (b"SV3M" + struct.pack("<HHHH", 1, 7, 30, 30) + section(b"MODL", modl) + section(b"PLAC", body) +
            section(b"DECK", dk) + section(b"PAGE", struct.pack("<HH", 8, 8) + b"\x00\x40"))


src = blob_of([(1, 1), (5, 5), (9, 9)], [(1, 1), (5, 6), (9, 10), (20, 20)])
_, ps = A.plac_list(src)
check([(p["x"], p["y"]) for p in ps] == [(1, 1), (5, 5), (9, 9)] and ps[0]["foot"] == [(1, 1), (2, 1), (2, 2)],
      "placements and their footprints parse out of a models file")
out = A.rebuild(src, [(ps[0], 0, 0), (ps[2], 0, -1)], 28, 26)
_, kept = A.plac_list(out)
check([(p["x"], p["y"]) for p in kept] == [(1, 1), (9, 8)], "the rebuilt file keeps the matched placements, moved")
check(struct.unpack_from("<HH", out, 8) == (28, 26) and out[6:8] == src[6:8], "the header takes the Ruby/Sapphire size")
check(A.page_of(out) == A.page_of(src), "the page is carried over unchanged")
deck = out[out.index(b"DECK") + 8:]
n = struct.unpack_from("<H", deck, 0)[0]
check([tuple(deck[2 + 5 * i:4 + 5 * i]) for i in range(n)] == [(1, 1)],
      "deck cells move with their placement and drop with dropped ones")

TREE = os.path.join(HERE, "..", "..", "..", ".bazinga", "voxel", "e3ds_tree")
RUBY = os.path.join(HERE, "..", "..", "..", "..", "pokeruby")
MOSSDEEP = "a334f13a04e1846c2fe02050525e2718"
if not (os.path.isdir(TREE) and os.path.isdir(RUBY)):
    print("[skip] Mossdeep against the carts: no Emerald 3DS tree or pokeruby")
else:
    em_ts = A.Tilesets(TREE, ["src/graphics.c", "src/data/tilesets/graphics.h", "src/data/tilesets/metatiles.h"],
                       ["src/data/tilesets/headers.h"])
    rs_ts = A.Tilesets(RUBY, ["src/data/graphics.c", "data/tilesets/graphics.inc", "data/tilesets/metatiles.inc"],
                       ["data/tilesets/headers.inc"])
    rsm = next(r for r in A.rs_layouts(RUBY) if r["name"] == "MossdeepCity")
    emm = next(e for e in A.em_layouts(TREE) if e["name"] == "LAYOUT_MOSSDEEP_CITY")

    def entries(ts, prim, sec, mid):
        p, s = ts.load(prim), ts.load(sec)
        metas, base = (p["metas"], mid) if mid < 512 else (s["metas"], mid - 512)
        return tuple(e & 0xFFF for e in metas[base * 8: base * 8 + 8])

    blob = zlib.decompress(open(os.path.join(E3, emm["key"] + ".models.bin"), "rb").read())
    _, ps = A.plac_list(blob)
    got = A.match_places(
        rsm, emm, 0, 0, ps,
        lambda x, y: entries(rs_ts, rsm["prim"], rsm["sec"], rsm["blocks"][y * rsm["w"] + x] & 0x3FF)
        if 0 <= x < rsm["w"] and 0 <= y < rsm["h"] else None,
        lambda x, y: entries(em_ts, emm["prim"], emm["sec"], emm["blocks"][y * emm["w"] + x] & 0x3FF))
    check(rsm["key"] == MOSSDEEP and [i + 1 for i, v in enumerate(got) if not v] == [10, 11],
          "Mossdeep drops only the Emerald Game Corner and Space Center")
    check(got[3] == ("moved", 0, -1) and got[8] == ("moved", 0, -1), "Mossdeep house 2 moves up one row")
    path = os.path.join(E3, MOSSDEEP + ".models.bin")
    check(os.path.exists(path) and os.path.exists(os.path.join(E3, MOSSDEEP + ".rspage.bin")),
          "Ruby/Sapphire Mossdeep ships its own models and page")

print("ALL PASS" if failed == 0 else "FAILED %d" % failed)
sys.exit(1 if failed else 0)
