import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import e3ds_models as em  # noqa: E402
import e3ds_rs_alias as A  # noqa: E402
import rs_models  # noqa: E402

E3 = os.path.join(HERE, "..", "gen3", "e3ds")
failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


prog = b"\x00" + em.varint(4) + b"\x02\x03\x05" + em.varint(2) + b"\x00" + em.varint(2)
wide = rs_models.widen(prog, 4, 2, 7)
rows = list(A.page_ops(7, 2, wide))
check([(i, op[0], n) for i, op, n in rows] == [(0, 0, 4), (4, 0, 3), (7, 2, 2), (9, 0, 2), (11, 0, 3)],
      "a page widened for a wider own page keeps every row's texels and pads each row with clear ones")
check(rs_models.widen(prog, 4, 2, 4) == prog, "a page already wide enough is left as it is")

WANT = {
    "3d007785dae1739fa74ea873e5ef7b24": {(8, 8, 5, 5)},
    "e90d53d3df58b7252763331d180f8252": {(6, 3, 5, 5)},
    "1a380cbbe472e96a33ab3c74823808f2": {(2, 3, 5, 5)},
    "a334f13a04e1846c2fe02050525e2718": {(35, 20, 5, 5), (60, 6, 9, 8)},
}

if not (os.path.isdir(rs_models.E3DS) and os.path.isfile(os.path.join(rs_models.DECOMP, "data", "layouts",
                                                                       "layouts.inc"))):
    print("[skip] no Emerald 3DS tree or pokeruby")
else:
    B, by_key = rs_models.own()
    got = {k: {(B["pls"][i][2], B["pls"][i][3]) + B["models"][B["pms"][B["pls"][i][1]][0]][:2] for i in mine}
           for k, mine in by_key.items()}
    check(got == WANT, "the R/S specs stand the Space Center, the Game Corner and the three contest halls "
                       "where Ruby and Sapphire draw them: %r" % sorted(got.items()))
    ts = A.Tilesets(rs_models.DECOMP, ["src/data/graphics.c", "data/tilesets/graphics.inc",
                                       "data/tilesets/metatiles.inc"], ["data/tilesets/headers.inc"])
    lays = {L["key"]: L for L in A.rs_layouts(rs_models.DECOMP)}
    for key, mine in sorted(by_key.items()):
        L = lays[key]
        p, s = ts.load(L["prim"]), ts.load(L["sec"])
        tiles = [p["tiles"][:A.NUM_PRIMARY * 32], s["tiles"][:A.NUM_PRIMARY * 32]]
        pals = [p["pals"][i] if i < A.NUM_PALS_PRIMARY else s["pals"][i] for i in range(13)]
        blob = zlib.decompress(open(os.path.join(E3, key + ".models.bin"), "rb").read())
        rspage = zlib.decompress(open(os.path.join(E3, key + ".rspage.bin"), "rb").read())
        w, h, rprog = A.page_of(rspage)
        mw, mh, _ = A.page_of(blob)
        pw, ph, poff = B["pages"][B["pms"][B["pls"][mine[0]][1]][1]]
        ph &= 0x7FFF
        raster = em.page_raster(B["raw"], pw, ph, poff)
        top = h - ph
        shown = {}
        for i, op, n in A.page_ops(w, h, rprog):
            for k in range(n):
                x, y = (i + k) % w, (i + k) // w
                if y < top or x >= pw:
                    continue
                if op[0] == 1:
                    c = A.pixel(A.single(op, k), tiles)
                    shown[(x, y - top)] = em.texel(pals[op[3]][c]) if c else 0
                elif op[0] == 2:
                    shown[(x, y - top)] = em.texel(pals[op[1]][op[2] & 15])
        bad = [(x, y) for y in range(ph) for x in range(pw)
               if raster[y * pw + x] and (shown.get((x, y), 0) | 1) != (raster[y * pw + x] | 1)]
        check((mw, mh) == (w, h) and not bad,
              "%s: the shipped R/S page shows the R/S cart's own colours on its own models (%d off)" % (
                  L["name"], len(bad)))

if failed:
    print("rs_own_models_test: %d failed" % failed)
    sys.exit(1)
print("rs_own_models_test: all passed")
