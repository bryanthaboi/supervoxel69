import hashlib
import json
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


def page(w, h, ops):
    body = struct.pack("<HH", w, h) + ops
    return b"SV3M" + struct.pack("<HHHH", 1, 0, 1, 1) + b"PAGE" + struct.pack("<I", len(body)) + body


blob = page(8, 2, bytes([0, 3, 1, 2, 0, 0]) + struct.pack("<H", 900) + bytes([2, 0, 1, 2, 1, 0, 0, 0]) +
            struct.pack("<H", 5) + bytes([0, 4]))
check(list(A.page_refs(blob)) == [(3, 0, 900), (4, 0, 900), (5, 0, 900), (0, 1, 5)],
      "page_refs walks skip, tile and palette runs across rows")
check(A.runs({(3, 0), (4, 0), (5, 0), (0, 1), (7, 1)}) == [(3, 0, 3), (0, 1, 1), (7, 1, 1)],
      "known-clear texels pack into row runs")


def tree_of(game):
    return os.path.expanduser(os.path.join("~", "Library", "Application Support", "LOVE", "g1r-" + game, game,
                                           "data", "generated", "gba", "map_tree"))


def tiles(tree, name):
    raw = os.path.join(tree, "tilesets", name, "tiles.4bpp")
    if os.path.exists(raw):
        return open(raw, "rb").read()
    from PIL import Image
    im = Image.open(os.path.join(tree, "tilesets", name, "tiles.png"))
    w, h = im.size
    px = im.load()
    out = bytearray()
    for ty in range(h // 8):
        for tx in range(w // 8):
            for y in range(8):
                for x in range(0, 8, 2):
                    out.append(px[tx * 8 + x, ty * 8 + y] & 15 | (px[tx * 8 + x + 1, ty * 8 + y] & 15) << 4)
    return bytes(out)


def sweep(blob, data):
    past, empty, missing = set(), set(), set()
    w, h, prog = A.page_of(blob)
    for i, op, n in A.page_ops(w, h, prog):
        for k in range(n):
            at = ((i + k) % w, (i + k) // w)
            if op[0] == 3:
                missing.add(at)
            elif op[0] == 1:
                one = A.single(op, k)
                t = struct.unpack_from("<H", one, 4)[0]
                if t >= 1024 or (t % 512) * 32 >= len(data[t // 512]):
                    past.add(at)
                elif not A.pixel(one, data):
                    empty.add(at)
    return past, empty, missing


rs = A.page(8, 1, bytes([1, 1, 0, 0, 0, 0, 3, 1, 3, 1, 3, 1, 0, 3]))
em = A.page(8, 1, bytes([0, 2, 1, 0, 2 << 3, 2, 1, 0, 1, 0, 3 << 3, 1, 0, 0, 0, 4]))
rs_tiles = (bytes(32) + b"\x11" * 32, b"")
em_tiles = (b"\x22" * 64, b"")
prog, left = A.fill(8, 1, A.page_of(rs)[2], A.page_of(em)[2], rs_tiles, em_tiles)
check(prog == bytes([1, 1, 0, 0, 0, 0, 1, 0, 2 << 3, 2, 1, 0, 2, 1, 2, 1, 3, 1, 0, 3]) and left == {(4, 0)},
      "fill takes the Emerald tile where the R/S tile draws, else its palette slot, else leaves the texel missing")
check(A.tile_pals([[0x6001, 0x6001, 0xA001], [0x2002]]) == {1: 6, 2: 2}, "tile_pals picks the palette the cart pairs with each tile")
prog, left = A.fill(8, 1, A.page_of(rs)[2], A.page_of(em)[2], rs_tiles, em_tiles, {1: 9, 0: 4})
check(prog[6:16] == bytes([1, 0, 2 << 3, 9, 1, 0, 2, 4, 2, 1]), "fill draws a fallback tile with the cart's palette for it")

if not all(os.path.isdir(tree_of(g)) for g in ("emerald", "ruby", "sapphire")):
    print("[skip] R/S pages against the carts: no Emerald, Ruby and Sapphire caches")
else:
    tagged = {}
    for line in open(os.path.join(E3, "rs_clear.txt")):
        k, *rr = line.split()
        tagged[k] = {(x + i, y) for x, y, n in (map(int, r.split(",")) for r in rr) for i in range(n)}
    hides = {line.split()[0]: {int(i) for i in line.split()[1:]} for line in open(os.path.join(E3, "rs_hide.txt"))}
    shipped = {n[:-len(".rspage.bin")] for n in os.listdir(E3) if n.endswith(".rspage.bin")}
    alias = dict(line.split() for line in open(os.path.join(E3, "alias.txt")) if line.strip())
    rooms = dict(line.split() for line in open(os.path.join(E3, "rs_rooms.txt")) if line.strip())
    swaps = {}
    for line in open(os.path.join(E3, "swaps.txt")):
        own, _, alt = line.split()
        swaps.setdefault(own, []).append(alt)
    frlg = {line.split()[0] for line in open(os.path.join(E3, "frlg_models.txt")) if line.strip()}
    found = {}
    for game in ("emerald", "ruby", "sapphire"):
        tree = tree_of(game)
        got = {}
        for slot in sorted(os.listdir(os.path.join(tree, "maps"))):
            hd = json.load(open(os.path.join(tree, "maps", slot, "header.json")))
            w, h = hd["width"], hd["height"]
            grid = struct.unpack("<%dH" % (w * h), open(os.path.join(tree, "maps", slot, "grid.bin"), "rb").read()[:2 * w * h])
            key = hashlib.md5(("%d,%d|" % (w, h)).encode() + struct.pack("<%dH" % (w * h), *[m & 0x3FF for m in grid])).hexdigest()
            if not os.path.exists(os.path.join(E3, key + ".bin")) and os.path.exists(os.path.join(E3, alias.get(key, "-") + ".bin")):
                key = alias[key]
            if game != "emerald":
                key = rooms.get(key, key)
            data = (tiles(tree, hd["primaryTileset"])[:512 * 32], tiles(tree, hd["secondaryTileset"])[:512 * 32])
            for k in [key] + swaps.get(key, []):
                path = os.path.join(E3, k + (".models.bin" if game == "emerald" else ".rspage.bin"))
                if k in frlg or not os.path.exists(os.path.join(E3, k + ".models.bin")):
                    continue
                if not os.path.exists(path):
                    check(False, "%s reaches %s with no page" % (game, k))
                    continue
                cells = sweep(zlib.decompress(open(path, "rb").read()), data)
                if got.setdefault(k, cells) != cells:
                    check(False, "%s %s reads two different tilesets" % (game, k))
        found[game] = got
        print("[info] %s: %d pages, %d past the tileset, %d on an empty pixel, %d missing" % (
            game, len(got), sum(len(v[0]) for v in got.values()), sum(len(v[1]) for v in got.values()),
            sum(len(v[2]) for v in got.values())))
    for game in ("emerald", "ruby", "sapphire"):
        check(not any(v[0] or v[1] for v in found[game].values()), "no %s page texel reads past the tileset or an empty pixel" % game)
    check(not any(v[2] for v in found["emerald"].values()), "no Emerald page texel is missing")
    check(found["ruby"] == found["sapphire"], "Ruby and Sapphire decode the same pages the same way")
    check(set(found["ruby"]) == shipped, "an R/S page ships for every key Ruby reaches and no other")
    check({k: v[2] for k, v in found["ruby"].items() if v[2]} == tagged, "rs_clear tags exactly the missing R/S texels")
    check(3 in hides.get("2440ef1a4571c5b4cfe7f5b5c8fb78ba", ()), "the Route 111 house Ruby never had is hidden")
    check({15, 21} <= hides.get("4863e9db2ee7e42291632cf9910ecb89", set()), "Sootopolis hides the Emerald PC and Mart")

if not all(os.path.isdir(tree_of(g)) for g in ("firered", "leafgreen")):
    print("[skip] FireRed/LeafGreen pages against the carts: no caches")
else:
    slots = dict(line.split() for line in open(os.path.join(E3, "frlg_layout_slots.txt")) if line.strip())
    for game in ("firered", "leafgreen"):
        tree = tree_of(game)
        census = os.path.join(tree, "census.json")
        named = {m["slot"]: m["id"] for m in json.load(open(census))["maps"]} if os.path.exists(census) else {}
        swept = past = 0
        for line in open(os.path.join(E3, "frlg_models.txt")):
            blob = zlib.decompress(open(os.path.join(E3, line.split()[0] + ".models.bin"), "rb").read())
            slot = slots.get(str(struct.unpack_from("<H", blob, 6)[0]))
            if not slot:
                continue
            hd = json.load(open(os.path.join(tree, "maps", named.get(slot, slot), "header.json")))
            data = (tiles(tree, hd["primaryTileset"]), tiles(tree, hd["secondaryTileset"]))
            swept += 1
            past += sum(1 for _, _, t in A.page_refs(blob) if (t if t < 640 else t - 640) * 32 >= len(data[t >= 640]))
        check(swept > 100 and past == 0, "%s: %d pages, %d texels past the tileset" % (game, swept, past))

print("ALL PASS" if failed == 0 else "FAILED %d" % failed)
sys.exit(1 if failed else 0)
