#!/usr/bin/env python3
"""Split Emerald 3DS buildings.bin into one models file per layout.

Input: an Emerald 3DS tree whose generators have written
3ds_port/romfs/voxel/buildings.bin. Output: gen3/e3ds/<key>.models.bin, zlib,
keyed like e3ds_export.py. Each file holds the layout's placements, model
geometry, cell heights, footprints, ground variants, bridge decks and its
texture page as texel references (tile, row, column, palette) into the
layout's own tileset pair. No texel or palette value is written: the page is
rebuilt at runtime from the player's tilesets.

    python3 tools/e3ds_models.py TREE OUT_DIR [--report FILE]
"""

import hashlib
import json
import os
import re
import struct
import sys
import zlib
from array import array

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import e3ds_export  # noqa: E402

FORMAT = 1
NUM_PRIMARY = 512
POS_Q = 512
UV_Q = 32
NONE16 = 0xFFFF


def texel(c, alpha=1):
    return (c & 31) << 11 | (c >> 5 & 31) << 6 | (c >> 10 & 31) << 1 | alpha


def varint(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def section(tag, payload):
    return tag + struct.pack("<I", len(payload)) + payload


def read_buildings(path):
    b = open(path, "rb").read()
    if b[:4] != b"VXB9":
        raise SystemExit("e3ds_models: buildings.bin is not VXB9")
    np_, nm, npm, npl, nh, nmask, nv, nvar, nd, nc, ns = struct.unpack_from("<HHHHHHIHHHH", b, 4)
    o = 28
    pages = [struct.unpack_from("<HHI", b, o + 8 * i) for i in range(np_)]
    o += 8 * np_
    models = [struct.unpack_from("<BBHIII", b, o + 16 * i) for i in range(nm)]
    o += 16 * nm
    pms = [struct.unpack_from("<HHhh", b, o + 8 * i) for i in range(npm)]
    o += 8 * npm
    pls = [list(struct.unpack_from("<HHhhHHI", b, o + 16 * i)) for i in range(npl)]
    o += 16 * npl
    heights = b[o:o + nh]
    o += nh + (nh & 1)
    foot = struct.unpack_from("<%dH" % nh, b, o)
    o += 2 * nh
    masks = [struct.unpack_from("<16H", b, o + 32 * i) for i in range(nmask)]
    o += 32 * nmask
    quarters = b[o:o + nh]
    o += nh + (nh & 1)
    variants = [struct.unpack_from("<HHBB", b, o + 6 * i) for i in range(nvar)]
    o += 6 * nvar
    decks = [struct.unpack_from("<HBBBBBB", b, o + 8 * i) for i in range(nd)]
    o += 8 * nd
    conds = {}
    for i in range(nc):
        p, mid, x, y = struct.unpack_from("<HHBB", b, o + 6 * i)
        conds[p] = (mid, x, y)
    o += 6 * nc
    spans = {}
    for i in range(ns):
        m, ax, ay, bx, by, x0, x1, _ = struct.unpack_from("<HbbbbhhH", b, o + 12 * i)
        spans[m] = (ax, ay, bx, by, x0, x1)
    o += 12 * ns
    o += (4 - (o & 3)) & 3
    verts = array("f")
    verts.frombytes(b[o:o + 24 * nv])
    if sys.byteorder != "little":
        verts.byteswap()
    anims = dict(runs=[], pals=[], lives=[])
    if b[-4:] == b"ANIM":
        at = struct.unpack_from("<I", b, len(b) - 8)[0]
        nr, npal, nl, _ = struct.unpack_from("<HHII", b, at)
        o = at + 12
        anims["runs"] = [struct.unpack_from("<HHIHHII", b, o + 20 * i) for i in range(nr)]
        o += 20 * nr
        anims["pals"] = [struct.unpack_from("<16H", b, o + 32 * i) for i in range(npal)]
        o += 32 * npal
        anims["lives"] = [struct.unpack_from("<HHBBH", b, o + 8 * i) for i in range(nl)]
    side = path + ".cards"
    cards = open(side, "rb").read() if os.path.exists(side) else None
    if cards is not None and len(cards) * 18 > len(verts):
        raise SystemExit("e3ds_models: %s lists more card triangles than the model vertices hold" % side)
    side = path + ".under"
    under = open(side, "rb").read() if os.path.exists(side) else None
    if under is not None and len(under) * 18 > len(verts):
        raise SystemExit("e3ds_models: %s lists more under triangles than the model vertices hold" % side)
    return dict(raw=b, pages=pages, models=models, pms=pms, pls=pls, heights=heights, foot=foot,
                masks=masks, quarters=quarters, variants=variants, decks=decks, conds=conds,
                spans=spans, verts=verts, anims=anims, cards=cards, under=under)


# 3ds_port/scripts/gen_voxel_buildings.py:3957
def page_raster(raw, w, h, offset):
    data = struct.unpack_from("<%dH" % (w * h), raw, offset)
    out = [0] * (w * h)
    axis = [0, 1, 4, 5, 16, 17, 20, 21]
    tiles_w = w // 8
    for y in range(h):
        ay = axis[y % 8] << 1
        rowbase = (y // 8) * tiles_w
        for x in range(w):
            out[y * w + x] = data[(rowbase + x // 8) * 64 + (axis[x % 8] | ay)]
    return out


def git(cwd, *args):
    import subprocess
    out = subprocess.run(("git",) + args, cwd=cwd, capture_output=True)
    if out.returncode != 0:
        raise SystemExit("e3ds_models: git %s failed in %s" % (" ".join(args), cwd))
    return out.stdout


def jasc(text):
    lines = text.decode("ascii").replace("\r", "").split("\n")
    assert lines[0] == "JASC-PAL", lines[0]
    rgb = [tuple(int(v) for v in line.split()) for line in lines[3:3 + int(lines[2])]]
    return [r >> 3 | (g >> 3) << 5 | (b >> 3) << 10 for r, g, b in rgb]


_RETAIL = {}


def retail(d):
    real = os.path.realpath(d)
    if real in _RETAIL:
        return _RETAIL[real]
    top = git(real, "rev-parse", "--show-toplevel").decode().strip()
    rel = os.path.relpath(real, top)
    out = None
    if git(top, "diff", "--name-only", "HEAD", "--", rel).strip():
        import io
        from PIL import Image
        png = Image.open(io.BytesIO(git(top, "show", "HEAD:%s/tiles.png" % rel)))
        count = png.size[0] * png.size[1] // 64
        rules = git(top, "show", "HEAD:graphics_file_rules.mk").decode()
        m = re.search(r"\$\(TILESETGFXDIR\)/%s/tiles\.4bpp:[^\n]*\n\t[^\n]*-num_tiles (\d+)" %
                      re.escape(os.path.relpath(rel, os.path.join("data", "tilesets"))), rules)
        out = dict(tiles=min(count, int(m.group(1))) if m else count,
                   metatiles=git(top, "show", "HEAD:%s/metatiles.bin" % rel),
                   pals=[jasc(git(top, "show", "HEAD:%s/palettes/%02d.pal" % (rel, i))) for i in range(16)])
    _RETAIL[real] = out
    return out


def retail_layouts(tree):
    top = git(os.path.realpath(os.path.join(tree, "data", "layouts")), "rev-parse", "--show-toplevel").decode().strip()
    return {e["id"] for e in json.loads(git(top, "show", "HEAD:data/layouts/layouts.json"))["layouts"] if "id" in e}


class Pair:
    def __init__(self, tree, primary, secondary):
        sys.path.insert(0, os.path.join(tree, "3ds_port", "scripts"))
        import dump_region_art as dra
        dirs = [dra.tileset_dir(primary), dra.tileset_dir(secondary)]
        self.ok = all(dirs)
        self.rows = {}
        self.src_rows = {}
        self.colours = {}
        self.pals = None
        if not self.ok:
            return
        shop = [retail(d) for d in dirs]
        tiles = [open(os.path.join(d, "tiles.4bpp"), "rb").read() for d in dirs]
        tiles = [t[:s["tiles"] * 32] if s else t for t, s in zip(tiles, shop)]
        pals = []
        for i in range(13):
            d, s = (dirs[0], shop[0]) if i < 6 else (dirs[1], shop[1])
            if s:
                pals.append(s["pals"][i])
                continue
            raw = open(os.path.join(d, "palettes", "%02d.gbapal" % i), "rb").read()
            pals.append([raw[2 * k] | raw[2 * k + 1] << 8 for k in range(16)])
        metas = []
        for d, s in zip(dirs, shop):
            mt = s["metatiles"] if s else open(os.path.join(d, "metatiles.bin"), "rb").read()
            metas.append([v for (v,) in struct.iter_unpack("<H", mt)])
        self.build(tiles, pals, metas)

    @classmethod
    def of(cls, tiles, pals, metas):
        pair = cls.__new__(cls)
        pair.ok = True
        pair.rows, pair.src_rows, pair.colours, pair.pals = {}, {}, {}, None
        pair.build(tiles, pals, metas)
        return pair

    def build(self, tiles, pals, metas):
        used = set()
        self.metatiles = [len(mt) // 8 for mt in metas]
        for mt in metas:
            for v in mt:
                used.add((v & 0x3FF, v >> 12))
        for t, p in sorted(used):
            if p > 12:
                continue
            data = tiles[0] if t < NUM_PRIMARY else tiles[1]
            local = t % NUM_PRIMARY
            if (local + 1) * 32 > len(data):
                continue
            for r in range(8):
                idx = []
                for byte in data[local * 32 + r * 4: local * 32 + r * 4 + 4]:
                    idx += (byte & 15, byte >> 4)
                for left in (0, 1):
                    order = idx[::-1] if left else idx
                    vals = tuple(0 if i == 0 else texel(pals[p][i]) for i in order)
                    self.rows.setdefault(vals, (t, p, r, left))
                    self.src_rows[(t, p, r, left)] = vals
        self.by1 = {}
        for vals, src in self.rows.items():
            for c in range(8):
                if vals[c]:
                    self.by1.setdefault(vals[c], []).append((vals, src, c))
        for p in range(13):
            for i in range(1, 16):
                self.colours.setdefault(texel(pals[p][i]), (p, i))
        # 3ds_port/scripts/voxel_building.py:223
        self.colours.setdefault(texel(pals[0][0]), (0, 0))
        self.pals = pals

    def has_metatile(self, mid):
        if mid < NUM_PRIMARY:
            return mid < self.metatiles[0]
        return mid - NUM_PRIMARY < self.metatiles[1]

    def slot_of(self, colours):
        for p in range(13 if self.pals else 0):
            if all(texel(self.pals[p][i]) == colours[i] for i in range(1, 16)):
                return p
        return 255


def encode_page(values, w, h, pair, stats):
    out = bytearray()
    prev = [None] * w
    for y in range(h):
        row = values[y * w:(y + 1) * w]
        here = [None] * w
        x = 0
        last = None
        while x < w:
            v = row[x]
            if v == 0:
                n = 1
                while x + n < w and row[x + n] == 0:
                    n += 1
                out += b"\x00" + varint(n)
                stats["skip"] += n
                x += n
                last = None
                continue
            alpha = v & 1
            L = 1
            while L < 8 and x + L < w and row[x + L] != 0 and (row[x + L] & 1) == alpha:
                L += 1
            want = [t | 1 for t in row[x:x + L]]

            def length(vals, col):
                k = 0
                m = min(L, 8 - col)
                while k < m and vals[col + k] == want[k]:
                    k += 1
                return k

            best = None
            hints = []
            if last is not None:
                vals, src, c0, x0 = last
                c = c0 + (x - x0)
                if c < 8:
                    hints.append((vals, src, c))
            up = prev[x]
            if up is not None:
                vals, src, c = up
                t, p, r, left = src
                for rr in (r + 1, r - 1):
                    if 0 <= rr < 8:
                        key = pair.src_rows.get((t, p, rr, left))
                        if key is not None:
                            hints.append((key, (t, p, rr, left), c))
            for vals, src, c in hints:
                k = length(vals, c)
                if k and (best is None or k > best[0]):
                    best = (k, vals, src, c)
            if best is None or best[0] < L:
                for vals, src, c in pair.by1.get(want[0], ())[:256]:
                    k = length(vals, c)
                    if k and (best is None or k > best[0]):
                        best = (k, vals, src, c)
                        if k == L:
                            break
            if best is not None:
                k, vals, src, c = best
                t, p, r, left = src
                out += bytes([1, (k - 1) | left << 3 | (0 if alpha else 16), r | c << 3, p]) + struct.pack("<H", t)
                stats["tile"] += k
                stats["runs"] += 1
                for i in range(k):
                    here[x + i] = (vals, src, c + i)
                last = (vals, src, c, x)
                x += k
                continue
            last = None
            ref = pair.colours.get(v | 1)
            if ref is not None:
                n = 1
                while x + n < w and row[x + n] == v:
                    n += 1
                out += bytes([2, ref[0], ref[1] | (0 if alpha else 16)]) + varint(n)
                stats["palette"] += n
                x += n
                continue
            out += b"\x03" + varint(1)
            stats["missing"] += 1
            stats.setdefault("missing_at", []).append((x, y))
            x += 1
        prev = here
    return bytes(out)


# 3ds_port/src/voxel/voxel_building.c:924
def anim_section(anims, page_id, pair):
    runs = [r for r in anims["runs"] if r[0] == page_id]
    if not runs:
        return None
    out = bytearray(struct.pack("<H", len(runs)))
    for page, _, offset, blocks, lives, first, _ in runs:
        out += struct.pack("<IHH", offset // 2, blocks, lives)
        for texi, tile, pixel, pal, bg in anims["lives"][first:first + lives]:
            colours = anims["pals"][pal]
            clear = 1
            for i in range(1, 16):
                if colours[i] == bg:
                    clear |= 1 << i
            out += struct.pack("<HHBBH", texi, tile, pixel, pair.slot_of(colours), clear)
    return bytes(out)


def swaps(tree, lays):
    by_name = {l["name"]: l for l in lays.values()}
    out = []
    maps = os.path.join(tree, "data", "maps")
    for d in sorted(os.listdir(maps)):
        script = os.path.join(maps, d, "scripts.inc")
        header = os.path.join(maps, d, "map.json")
        if not (os.path.exists(script) and os.path.exists(header)):
            continue
        own = by_name.get(json.load(open(header, encoding="utf-8")).get("layout"))
        if not own:
            continue
        for name in re.findall(r"setmaplayoutindex\s+(LAYOUT_\w+)", open(script, encoding="utf-8").read()):
            alt = by_name.get(name)
            if alt and alt["key"] != own["key"]:
                line = "%s %d %s" % (own["key"], alt["id"], alt["key"])
                if line not in out:
                    out.append(line)
    return out


def qpos(v):
    q = int(round(v * POS_Q))
    assert -32768 <= q <= 32767, v
    return q


def quv(v):
    q = int(round(v * UV_Q))
    assert -32768 <= q <= 32767, v
    return q


def vrec(verts, i):
    x, y, z, u, v, s = verts[6 * i:6 * i + 6]
    return (qpos(x), qpos(y), qpos(z), quv(u), quv(v), max(0, min(255, int(round(s * 255)))))


VFMT = struct.Struct("<hhhhhB")


def mesh_cards(verts, first, count, cards=None):
    table, index, quads, tris, card_quads = [], {}, [], [], []

    def at(i):
        r = vrec(verts, i)
        k = index.get(r)
        if k is None:
            k = index[r] = len(table)
            table.append(r)
        return k

    def card(t):
        g = first // 3 + t
        return bool(cards) and g < len(cards) and cards[g] != 0

    n = count // 3
    t = 0
    while t < n:
        a, b, c = (at(first + 3 * t + j) for j in range(3))
        if t + 1 < n:
            a2, c2, d = (at(first + 3 * t + 3 + j) for j in range(3))
            if a2 == a and c2 == c and d != b and card(t) == card(t + 1):
                if card(t):
                    card_quads.append(len(quads))
                quads.append((a, b, c, d))
                t += 2
                continue
        if card(t):
            raise SystemExit("e3ds_models: a card triangle at vertex %d is not half of a quad" % (first + 3 * t))
        tris.append((a, b, c))
        t += 1
    assert len(table) < 65536
    return table, quads, tris, card_quads


def mesh(verts, first, count):
    return mesh_cards(verts, first, count)[:3]


def card_section(entries):
    return struct.pack("<H", len(entries)) + b"".join(struct.pack("<HH", m, q) for m, q in entries)


UNDER_PATCHES = [
    ("    card_tris = bytearray()\n",
     "    card_tris = bytearray()\n    under_tris = bytearray()\n"),
    ('            card_tris.append(1 if tag.endswith(".card") or ".card~" in tag else 0)\n',
     '            card_tris.append(1 if tag.endswith(".card") or ".card~" in tag else 0)\n'
     '            under_tris.append(1 if m.spec.get("bare") and tag.endswith("_under~behind.decal") else 0)\n'),
    ('    open(path + ".cards", "wb").write(bytes(card_tris))\n',
     '    open(path + ".cards", "wb").write(bytes(card_tris))\n    open(path + ".under", "wb").write(bytes(under_tris))\n'),
]


def overlaps(tri, x, y):
    poly = list(tri)
    for axis, value, keep in ((0, x, True), (0, x + 1, False), (1, y, True), (1, y + 1, False)):
        out = []
        for i, a in enumerate(poly):
            b = poly[(i + 1) % len(poly)]
            ina = a[axis] >= value if keep else a[axis] <= value
            inb = b[axis] >= value if keep else b[axis] <= value
            if ina:
                out.append(a)
            if ina != inb:
                t = (value - a[axis]) / (b[axis] - a[axis])
                out.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))
        poly = out
        if len(poly) < 3:
            return False
    area = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1]
               for i in range(len(poly)))
    return abs(area) > 1e-9


# 3ds_port/scripts/gen_voxel_buildings.py:3184
def foreign_floor(B, mine, texels):
    verts, under = B["verts"], B["under"] or b""
    faces = []
    for i in mine:
        pl = B["pls"][i]
        mid, _, ox, oy = B["pms"][pl[1]]
        fv, vc = B["models"][mid][3], B["models"][mid][4] & 0x7FFFFFFF
        for first, count, tagged in ((fv, vc, True), (pl[6], pl[5], False)):
            for t in range(count // 3):
                g = (first // 3) + t
                if tagged and g < len(under) and under[g]:
                    continue
                k = 6 * (first + 3 * t)
                faces.append([(verts[k + 3 + 6 * j] + ox, verts[k + 4 + 6 * j] + oy) for j in range(3)])
    read = set()
    for x, y in texels:
        for f in faces:
            if (min(p[0] for p in f) < x + 1 and max(p[0] for p in f) > x and
                    min(p[1] for p in f) < y + 1 and max(p[1] for p in f) > y and overlaps(f, x, y)):
                read.add((x, y))
                break
    return read


def standing(B, mine, pair):
    return [i for i in mine if i not in B["conds"] or pair.has_metatile(B["conds"][i][0])]


def tagged_tree(tree, out=None):
    import frlg_patch
    tree = os.path.abspath(tree)
    out = os.path.abspath(out or tree.rstrip("/") + "_cards")
    port, own = os.path.join(tree, "3ds_port"), {"scripts", "build", "romfs"}
    for base, dst, skip in ((tree, out, {"3ds_port"}), (port, os.path.join(out, "3ds_port"), own)):
        for name in os.listdir(base):
            if name not in skip and name != ".git":
                frlg_patch.link(os.path.join(base, name), os.path.join(dst, name))
    scripts = os.path.join(port, "scripts")
    for name in sorted(os.listdir(scripts)):
        if name.endswith(".py"):
            edits = frlg_patch.CARD_PATCHES + UNDER_PATCHES if name == "gen_voxel_buildings.py" else []
            frlg_patch.patch_file(os.path.join(scripts, name), os.path.join(out, "3ds_port", "scripts", name), edits)
    for d in ("build", "romfs/voxel"):
        os.makedirs(os.path.join(out, "3ds_port", d), exist_ok=True)
    return out


def regen_tagged(tree):
    out = tagged_tree(tree)
    target = os.path.join(out, "3ds_port", "romfs", "voxel", "buildings.bin")
    import subprocess
    ok = subprocess.call([sys.executable, "gen_voxel_buildings.py", "--output", target],
                         cwd=os.path.join(out, "3ds_port", "scripts")) == 0
    if not ok or not os.path.exists(target + ".cards") or not os.path.exists(target + ".under"):
        raise SystemExit("e3ds_models: the tagged generator run in %s failed" % out)
    return out


def chair_profile(vertices, faces, height):
    unit = POS_Q // 16
    levels = {y / unit for _, y, *_ in vertices}
    if height == 5 and faces in (29, 44) and levels in ({-1, 0, 2, 5}, {-1, 0, 2, 3, 5}, {-1, 0, 2, 4, 5}):
        target = 7
    elif height == 4 and faces == 45 and levels == {-1, 0, 2, 4}:
        target = 6
    elif height == 9 and faces in (27, 33, 35) and levels - {0.25, 0.5} in ({-1, 0, 4, 9}, {-1, 0, 5, 9}):
        target = 15
    elif height == 11 and faces == 11 and levels == {3, 4, 10, 11}:
        target = 15
    else:
        return vertices, height
    if not all(0 <= x <= 16 * unit and 0 <= z <= 17 * unit for x, _, z, *_ in vertices):
        return vertices, height
    def lift(y):
        if y <= unit:
            return y
        if y <= 5 * unit:
            return y + 2 * unit
        return y + (target - height) * unit
    return [(x, lift(y), z, u, v, shade) for x, y, z, u, v, shade in vertices], target


def pack_mesh(table, quads, tris):
    out = bytearray(struct.pack("<H", len(table)))
    for r in table:
        out += VFMT.pack(*r)
    out += struct.pack("<H", len(quads))
    for q in quads:
        out += struct.pack("<4H", *q)
    out += struct.pack("<H", len(tris))
    for t in tris:
        out += struct.pack("<3H", *t)
    return bytes(out)


def main():
    args = sys.argv[1:]
    report = None
    if "--report" in args:
        k = args.index("--report")
        report = args[k + 1]
        del args[k:k + 2]
    regen = "--regen" in args
    if regen:
        args.remove("--regen")
    tree, out_dir = args
    if regen:
        tree = regen_tagged(tree)
    lays = e3ds_export.layouts(tree)
    meta = json.load(open(os.path.join(tree, "data", "layouts", "layouts.json"), encoding="utf-8"))["layouts"]
    pair_of = {i: (e.get("primary_tileset"), e.get("secondary_tileset")) for i, e in enumerate(meta, start=1)}
    B = read_buildings(os.path.join(tree, "3ds_port", "romfs", "voxel", "buildings.bin"))
    if B["under"] is None:
        raise SystemExit("e3ds_models: buildings.bin.under is missing; build the tree with --regen")
    by_layout = {}
    for i, p in enumerate(B["pls"]):
        by_layout.setdefault(p[0], []).append(i)
    pairs = {}
    os.makedirs(out_dir, exist_ok=True)
    for lay in lays.values():
        path = os.path.join(out_dir, lay["key"] + ".models.bin")
        if os.path.exists(path):
            os.remove(path)
    totals = dict(skip=0, tile=0, palette=0, missing=0, runs=0)
    rows = []
    seen = {}
    written = total_bytes = 0
    shop = retail_layouts(tree)
    for lid in sorted(by_layout):
        lay = lays.get(lid)
        if not lay or lay["name"] not in shop:
            continue
        mine = by_layout[lid]
        pair_key = pair_of[lid]
        page_ids = {B["pms"][B["pls"][i][1]][1] for i in mine}
        assert len(page_ids) == 1, (lid, page_ids)
        page_id = page_ids.pop()
        sig = (pair_key, tuple(tuple(B["pls"][i][1:6]) for i in mine))
        if lay["key"] in seen:
            other = seen[lay["key"]]
            rows.append(dict(layout=lay["name"], key=lay["key"], shared_with=other[0],
                             same=other[1] == sig))
            continue
        seen[lay["key"]] = (lay["name"], sig)
        if pair_key not in pairs:
            pairs[pair_key] = Pair(tree, *pair_key)
        pair = pairs[pair_key]
        pw, ph_raw, poff = B["pages"][page_id]
        ph = ph_raw & 0x7FFF
        stats = dict(skip=0, tile=0, palette=0, missing=0, runs=0)
        values = page_raster(B["raw"], pw, ph, poff)
        prog = encode_page(values, pw, ph, pair, stats)
        if stats["missing"]:
            read = foreign_floor(B, standing(B, mine, pair), stats["missing_at"])
            if read:
                raise SystemExit("e3ds_models: %s page texels %s resolve in no tile or palette of %s" % (
                    lay["name"], sorted(read)[:8], "/".join(pair_key)))
            for x, y in stats.pop("missing_at"):
                values[y * pw + x] = 0
            stats = dict(skip=0, tile=0, palette=0, missing=0, runs=0)
            prog = encode_page(values, pw, ph, pair, stats)
            assert not stats["missing"]
        stats.pop("missing_at", None)
        page = struct.pack("<HH", pw, ph) + prog
        local_model, models_out, card_out = {}, [], []
        mask_local, masks_out = {}, []
        place_out = bytearray(struct.pack("<H", len(mine)))
        for i in mine:
            pl = B["pls"][i]
            mid, page_no, ox, oy = B["pms"][pl[1]]
            if mid not in local_model:
                w, h, ground, fv, vc, hb = B["models"][mid]
                static = 1 if vc & 0x80000000 else 0
                vc &= 0x7FFFFFFF
                span = B["spans"].get(mid)
                cells = w * h
                hts = B["heights"][hb:hb + cells]
                qs = B["quarters"][hb:hb + cells]
                fts = []
                for c in range(cells):
                    f = B["foot"][hb + c]
                    if f != NONE16:
                        if f not in mask_local:
                            mask_local[f] = len(masks_out)
                            masks_out.append(B["masks"][f])
                        f = mask_local[f]
                    fts.append(f)
                flags = static | (2 if span and span[4] != span[5] else 0)
                rec = bytearray(struct.pack("<BBHB", w, h, ground, flags))
                rec += hts + struct.pack("<%dH" % cells, *fts) + qs
                if flags & 2:
                    rec += struct.pack("<bbbbhh", *span)
                table, quads, tris, cq = mesh_cards(B["verts"], fv, vc, B["cards"])
                if cells == 1:
                    table, rec[5] = chair_profile(table, len(quads) + len(tris), rec[5])
                rec += pack_mesh(table, quads, tris)
                local_model[mid] = len(models_out)
                card_out += [(local_model[mid], q) for q in cq]
                models_out.append(bytes(rec))
            cond = B["conds"].get(i, (NONE16, 0, 0))
            place_out += struct.pack("<HhhHHHHBB", local_model[mid], ox, oy, pl[2], pl[3], pl[4],
                                     cond[0], cond[1], cond[2])
            first, count = pl[6], pl[5]
            table, quads, tris = mesh(B["verts"], first, count)
            place_out += pack_mesh(table, quads, tris)
        models = bytearray(struct.pack("<H", len(models_out)))
        for m in models_out:
            models += m
        masks = struct.pack("<H", len(masks_out)) + b"".join(struct.pack("<16H", *m) for m in masks_out)
        vari = [v for v in B["variants"] if pair_of.get(v[0]) == pair_key]
        variants = struct.pack("<H", len(vari)) + b"".join(struct.pack("<HB", v[1], v[2]) for v in vari)
        dk = [d for d in B["decks"] if d[0] == lid]
        decks = struct.pack("<H", len(dk)) + b"".join(struct.pack("<5B", *d[1:6]) for d in dk)
        anim = anim_section(B["anims"], page_id, pair)
        head = b"SV3M" + struct.pack("<HHHH", FORMAT, lid, lay["w"], lay["h"])
        body = head + section(b"PAGE", page) + section(b"MODL", bytes(models)) + \
            section(b"PLAC", bytes(place_out)) + section(b"MASK", masks) + \
            section(b"VARI", variants) + section(b"DECK", decks) + (section(b"ANIM", anim) if anim else b"") + \
            (section(b"CARD", card_section(card_out)) if card_out else b"")
        blob = zlib.compress(body, 9)
        open(os.path.join(out_dir, lay["key"] + ".models.bin"), "wb").write(blob)
        written += 1
        total_bytes += len(blob)
        for k in totals:
            totals[k] += stats[k]
        rows.append(dict(layout=lay["name"], key=lay["key"], bytes=len(blob), page=[pw, ph],
                         placements=len(mine), models=len(models_out), **stats))
        print("%-44s %7d B  page %4dx%-4d tile %7d pal %5d miss %5d" % (
            lay["name"], len(blob), pw, ph, stats["tile"], stats["palette"], stats["missing"]))
    open(os.path.join(out_dir, "swaps.txt"), "w").write("".join(l + "\n" for l in swaps(tree, lays)))
    print("e3ds_models: %d layouts, %.1f KiB, texels tile %d palette %d unresolved %d" % (
        written, total_bytes / 1024.0, totals["tile"], totals["palette"], totals["missing"]))
    if report:
        open(report, "w").write(json.dumps(dict(totals=totals, bytes=total_bytes, layouts=rows), indent=1) + "\n")


if __name__ == "__main__":
    main()
