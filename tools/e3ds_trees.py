#!/usr/bin/env python3
"""Turn the Emerald 3DS tree art into texel references.

Input: an Emerald 3DS tree (pokeemerald + 3ds_port). Output: gen3/trees.bin,
the 128x128 tree texture of 3ds_port/scripts/gen_voxel_trees.py as one
record a texel. A texel the author copied from the game is a reference into
the player's own tileset pair (a metatile pixel, else a palette entry); only
the texels he drew himself travel as colours. No tile or palette value of the
game is written.

    python3 tools/e3ds_trees.py TREE [OUT]
"""

import os
import struct
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DIM = 128
VERSION = 1
CLEAR, REF, PAL, LIT = 0, 1, 2, 3

SOURCES = (
    ("tree_crown.png", (0, 0), None),
    ("tree_trunk.png", (32, 0), None),
    ("tree_small_crown.png", (32, 32), None),
    ("tree_small_trunk.png", (48, 32), None),
    ("tree_2_small_crown.png", (64, 0), "dewford"),
    ("tree_2_small_trunk.png", (80, 0), "dewford"),
    ("tree_small_trunk_jungle.png", (48, 48), "fortree"),
    ("tree_small_trunk_grass_road.png", (80, 16), "mauville"),
    ("tree_small_trunk_volcan.png", (64, 32), "lavaridge"),
    ("tree_crown_base_floor.png", (96, 0), None),
    ("tree_crown_base.png", (0, 64), None),
    ("tree_crown_base_open.png", (32, 64), None),
    ("tree_crown_mossdeep.png", (64, 64), "mossdeep"),
    ("tree_north_crown.png", (96, 64), "fallarbor"),
    ("tree_base_mossdeep.png", (64, 96), "mossdeep"),
    ("tree_base_water_mossdeep.png", (96, 96), "mossdeep"),
    ("tree_north_base_rock.png", (0, 96), "fallarbor"),
    ("tree_north_base_ash.png", (32, 96), "fallarbor"),
    ("tall_grass.png", (80, 32), "fortree"),
    ("tall_grass_floor.png", (96, 32), "fortree"),
    ("tree_small_trunk_access.png", (112, 32), None),
)
HOMES = ["", "dewford", "fortree", "mauville", "lavaridge", "mossdeep", "fallarbor"]


def palettes(path):
    out = []
    for p in range(16):
        f = os.path.join(path, "palettes", "%02d.pal" % p)
        if not os.path.exists(f):
            out.append([None] * 16)
            continue
        rows = open(f).read().split("\n")[3:19]
        out.append([tuple(int(v) >> 3 for v in r.split()) for r in rows])
    return out


def tiles(path):
    img = Image.open(os.path.join(path, "tiles.png"))
    px, (w, h) = img.load(), img.size
    cols = w // 8
    return [[[px[(t % cols) * 8 + x, (t // cols) * 8 + y] for x in range(8)] for y in range(8)]
            for t in range(cols * (h // 8))]


class Pair:
    def __init__(self, tree, secondary):
        base = os.path.join(tree, "data", "tilesets")
        g = os.path.join(base, "primary", "general")
        self.gt, self.gm, gp = tiles(g), open(os.path.join(g, "metatiles.bin"), "rb").read(), palettes(g)
        if secondary:
            s = os.path.join(base, "secondary", secondary)
            self.st, self.sm, sp = tiles(s), open(os.path.join(s, "metatiles.bin"), "rb").read(), palettes(s)
        else:
            self.st, self.sm, sp = [], b"", [[None] * 16] * 16
        self.pal = gp[:6] + sp[6:13] + [[None] * 16] * 3
        self.cache = {}

    def mids(self):
        out = list(range(len(self.gm) // 16))
        return out + [0x200 + i for i in range(len(self.sm) // 16)]

    def draw(self, mid):
        hit = self.cache.get(mid)
        if hit is not None:
            return hit
        src, o = (self.gm, mid * 16) if mid < 0x200 else (self.sm, (mid - 0x200) * 16)
        e = [src[o + 2 * k] | src[o + 2 * k + 1] << 8 for k in range(8)]
        out = [[None] * 16 for _ in range(16)]
        for layer in range(2):
            for q in range(4):
                v = e[layer * 4 + q]
                t, hf, vf, p = v & 0x3FF, v >> 10 & 1, v >> 11 & 1, v >> 12
                bank, tt = (self.gt, t) if t < 512 else (self.st, t - 512)
                if tt >= len(bank):
                    continue
                for y in range(8):
                    for x in range(8):
                        c = bank[tt][7 - y if vf else y][7 - x if hf else x]
                        if c == 0 and layer == 1:
                            continue
                        col = self.pal[p][c]
                        if col is not None:
                            out[(q // 2) * 8 + y][(q % 2) * 8 + x] = col
        self.cache[mid] = out
        return out


def best(pair, mids, block):
    top, hit = 0, None
    for m in mids:
        art = pair.draw(m)
        n = sum(1 for (x, y), c in block if art[y][x] == c)
        if n > top:
            top, hit = n, m
    return hit


def export(tree):
    art = os.path.join(tree, "3ds_port", "assets", "voxel", "trees")
    pairs = {h: Pair(tree, h or None) for h in HOMES}
    grid = [[(CLEAR,)] * DIM for _ in range(DIM)]
    counts = {}
    for name, (ox, oy), home in SOURCES:
        pair = pairs[home or ""]
        general = [m for m in pair.mids() if m < 0x200]
        own = [m for m in pair.mids() if m >= 0x200]
        img = Image.open(os.path.join(art, name)).convert("RGBA")
        w, h = img.size
        px = img.load()
        kinds = [0, 0, 0, 0]
        for by in range(0, h, 16):
            for bx in range(0, w, 16):
                block = [((x, y), tuple(v >> 3 for v in px[bx + x, by + y][:3]))
                         for y in range(min(16, h - by)) for x in range(min(16, w - bx))
                         if px[bx + x, by + y][3] >= 128]
                if not block:
                    continue
                gm = best(pair, general, block)
                sm = best(pair, own, block) if own else None
                for (x, y), c in block:
                    r, g, b, _ = px[bx + x, by + y]
                    rec = None
                    for m in (gm, sm):
                        if m is not None and pair.draw(m)[y][x] == c:
                            rec = (REF, m, y * 16 + x, HOMES.index(home or "") if m >= 0x200 else 0)
                            break
                    if rec is None:
                        for p in range(13):
                            if c in pair.pal[p]:
                                rec = (PAL, p, pair.pal[p].index(c), HOMES.index(home or "") if p >= 6 else 0)
                                break
                    if rec is None:
                        rec = (LIT, r, g, b)
                    kinds[rec[0]] += 1
                    grid[oy + by + y][ox + bx + x] = rec
        counts[name] = kinds
    out = bytearray(b"SV3T" + struct.pack("<HHB", VERSION, DIM, len(HOMES)))
    for h in HOMES:
        out += struct.pack("<B", len(h)) + h.encode()
    for row in grid:
        for rec in row:
            k = rec[0]
            if k == CLEAR:
                out += b"\x00"
            elif k == REF:
                out += struct.pack("<BHBB", REF, rec[1], rec[2], rec[3])
            elif k == PAL:
                out += struct.pack("<BBB", PAL, rec[3], rec[1] * 16 + rec[2])
            else:
                out += struct.pack("<BBBB", LIT, rec[1], rec[2], rec[3])
    return bytes(out), counts


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "..", "gen3", "trees.bin")
    blob, counts = export(sys.argv[1])
    open(out, "wb").write(blob)
    total = [0, 0, 0, 0]
    for name, k in counts.items():
        print("%-34s ref %4d  pal %4d  own %4d" % (name, k[1], k[2], k[3]))
        total = [a + b for a, b in zip(total, k)]
    print("total ref %d pal %d own %d -> %s (%d bytes)" % (total[1], total[2], total[3], out, len(blob)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
