#!/usr/bin/env python3
"""python3 tools/e3ds_rs_alias.py EMERALD_TREE POKERUBY OUT_FILE [THRESHOLD]"""

import hashlib
import json
import os
import re
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, "..", "gen3", "e3ds")
NUM_PRIMARY = 512
NUM_PALS_PRIMARY = 6


def key_of(w, h, blocks):
    mids = struct.pack("<%dH" % (w * h), *[b & 0x3FF for b in blocks])
    return hashlib.md5(("%d,%d|" % (w, h)).encode() + mids).hexdigest()


def read_text(root, rels):
    out = ""
    for rel in rels:
        path = os.path.join(root, rel)
        if os.path.exists(path):
            out += open(path, encoding="utf-8", errors="replace").read() + "\n"
    return out


class Tilesets:
    def __init__(self, root, sources, headers):
        text = read_text(root, sources)
        self.root = root
        self.paths = {}
        for m in re.finditer(r"(g\w+)(?:\[\])*(?:\[\d+\])?\s*(?:::|=)([^;:]*?)(?=\n\s*(?:const|g\w+::|\Z)|;)", text, re.S):
            files = re.findall(r"\"(data/tilesets/[^\"]+)\"", m.group(2))
            if files:
                self.paths[m.group(1)] = files
        htext = read_text(root, headers)
        self.headers = {}
        for m in re.finditer(r"(gTileset_\w+)\s*(?:::|=)(.*?)(?=gTileset_\w+\s*(?:::|=)|\Z)", htext, re.S):
            syms = re.findall(r"(gTileset(?:Tiles|Palettes)_\w+|gMetatiles_\w+)", m.group(2))
            if syms:
                self.headers[m.group(1)] = syms
        self.cache = {}

    def load(self, name):
        if name in self.cache:
            return self.cache[name]
        syms = self.headers.get(name)
        out = None
        if syms:
            tiles = next((s for s in syms if s.startswith("gTilesetTiles_")), None)
            pals = next((s for s in syms if s.startswith("gTilesetPalettes_")), None)
            metas = next((s for s in syms if s.startswith("gMetatiles_")), None)
            out = {"tiles": b"", "pals": [], "metas": []}
            for rel in self.paths.get(tiles, []):
                rel = re.sub(r"\.lz$", "", rel)
                path = os.path.join(self.root, rel)
                if os.path.exists(path):
                    out["tiles"] += open(path, "rb").read()
            for rel in self.paths.get(pals, []):
                path = os.path.join(self.root, rel)
                if os.path.exists(path):
                    raw = open(path, "rb").read()
                    out["pals"].append(struct.unpack("<16H", raw[:32]))
            for rel in self.paths.get(metas, []):
                path = os.path.join(self.root, rel)
                if os.path.exists(path):
                    raw = open(path, "rb").read()
                    out["metas"] = list(struct.unpack("<%dH" % (len(raw) // 2), raw))
        self.cache[name] = out
        return out


def drawing(prim, sec, mid, memo):
    hit = memo.get(mid)
    if hit is not None:
        return hit
    if mid < NUM_PRIMARY:
        metas, base = prim["metas"], mid
    else:
        metas, base = sec["metas"], mid - NUM_PRIMARY
    if base * 8 + 8 > len(metas):
        memo[mid] = b""
        return b""
    out = bytearray()
    for layer in range(2):
        for q in range(4):
            e = metas[base * 8 + layer * 4 + q]
            tile, hf, vf, pal = e & 0x3FF, (e >> 10) & 1, (e >> 11) & 1, e >> 12
            src = prim["tiles"] if tile < NUM_PRIMARY else sec["tiles"]
            t = tile if tile < NUM_PRIMARY else tile - NUM_PRIMARY
            palset = prim["pals"] if pal < NUM_PALS_PRIMARY else sec["pals"]
            colors = palset[pal] if pal < len(palset) else (0,) * 16
            raw = src[t * 32: t * 32 + 32]
            for y in range(8):
                for x in range(8):
                    sx, sy = (7 - x if hf else x), (7 - y if vf else y)
                    if len(raw) < 32:
                        c = 0
                    else:
                        b = raw[sy * 4 + sx // 2]
                        c = (b >> 4) if sx & 1 else (b & 15)
                    if layer == 1 and c == 0:
                        out += b"\xff\xff"
                    else:
                        out += struct.pack("<H", colors[c] & 0x7FFF)
    memo[mid] = bytes(out)
    return memo[mid]


CELL_ALIKE = 0.75
TRANSFER_MIN = 0.5
_ALIKE = {}


def alike(a, b):
    if a == b:
        return True
    hit = _ALIKE.get((a, b))
    if hit is None:
        n = min(len(a), len(b)) // 2
        same = sum(1 for k in range(0, n * 2, 2) if a[k:k + 2] == b[k:k + 2]) if n else 0
        hit = n > 0 and same >= CELL_ALIKE * n
        _ALIKE[(a, b)] = hit
    return hit


def em_layouts(tree):
    entries = json.load(open(os.path.join(tree, "data", "layouts", "layouts.json"), encoding="utf-8"))["layouts"]
    out = []
    for e in entries:
        path = os.path.join(tree, e.get("blockdata_filepath", ""))
        if "blockdata_filepath" not in e or not os.path.exists(path):
            continue
        w, h = e["width"], e["height"]
        blocks = struct.unpack("<%dH" % (w * h), open(path, "rb").read()[:w * h * 2])
        out.append(dict(name=e["id"], w=w, h=h, blocks=blocks, prim=e["primary_tileset"],
                        sec=e["secondary_tileset"], key=key_of(w, h, blocks)))
    return out


def rs_layouts(root):
    text = open(os.path.join(root, "data", "layouts", "layouts.inc"), encoding="utf-8").read()
    blockdata = dict(re.findall(r"(\w+_Layout_Blockdata)::\s*\.incbin \"([^\"]+)\"", text))
    out = []
    for m in re.finditer(r"(\w+)_Layout::\s*\.4byte (\d+)\s*\.4byte (\d+)\s*\.4byte \w+\s*\.4byte (\w+)\s*"
                         r"\.4byte (\w+)\s*\.4byte (\w+)", text):
        name, w, h, bd, prim, sec = m.groups()
        w, h = int(w), int(h)
        path = os.path.join(root, blockdata.get(bd, ""))
        if not os.path.isfile(path):
            continue
        blocks = struct.unpack("<%dH" % (w * h), open(path, "rb").read()[:w * h * 2])
        out.append(dict(name=name, w=w, h=h, blocks=blocks, prim=prim, sec=sec, key=key_of(w, h, blocks)))
    return out


def varint(b, o):
    n = s = 0
    while True:
        v = b[o]
        o += 1
        n |= (v & 127) << s
        s += 7
        if v < 128:
            return n, o


def page(w, h, prog):
    body = struct.pack("<HH", w, h) + prog
    return b"SV3M" + struct.pack("<HHHH", 1, 0, w, h) + b"PAGE" + struct.pack("<I", len(body)) + body


def page_of(blob):
    o = 12
    while o + 8 <= len(blob) and blob[o:o + 4] != b"PAGE":
        o += 8 + struct.unpack_from("<I", blob, o + 4)[0]
    if o + 8 > len(blob):
        return None
    stop = o + 8 + struct.unpack_from("<I", blob, o + 4)[0]
    w, h = struct.unpack_from("<HH", blob, o + 8)
    return w, h, blob[o + 12:stop]


def page_ops(w, h, prog):
    o = i = 0
    while o < len(prog) and i < w * h:
        op = prog[o]
        if op == 1:
            n, e = prog[o + 1] % 8 + 1, o + 6
        elif op == 2:
            n, e = varint(prog, o + 3)
        else:
            n, e = varint(prog, o + 1)
        yield i, prog[o:e], n
        o, i = e, i + n


def page_refs(blob):
    got = page_of(blob)
    if not got:
        return
    w, h, prog = got
    for i, op, n in page_ops(w, h, prog):
        if op[0] == 1:
            t = struct.unpack_from("<H", op, 4)[0]
            for k in range(n):
                yield (i + k) % w, (i + k) // w, t


def runs(cells):
    out = []
    for x, y in sorted(cells, key=lambda c: (c[1], c[0])):
        if out and out[-1][1] == y and out[-1][0] + out[-1][2] == x:
            out[-1] = (out[-1][0], y, out[-1][2] + 1)
        else:
            out.append((x, y, 1))
    return out


def single(op, k):
    if op[0] == 1:
        return bytes([1, op[1] & 0x18, op[2] % 8 | (op[2] // 8 + k) << 3, op[3]]) + op[4:6]
    return op[:3] + b"\x01"


def pixel(op, tiles):
    t, r, c = struct.unpack_from("<H", op, 4)[0], op[2] % 8, op[2] // 8
    data, local = tiles[t // NUM_PRIMARY], t % NUM_PRIMARY
    if t >= 2 * NUM_PRIMARY or (local + 1) * 32 > len(data):
        return 0
    if op[1] & 8:
        c = 7 - c
    b = data[local * 32 + r * 4 + c // 2]
    return b >> 4 if c & 1 else b & 15


def drawn(op, tiles):
    if op[0] == 2:
        return op[1] <= 12
    return op[3] <= 12 and pixel(op, tiles) != 0


def tile_pals(metas):
    seen = {}
    for mt in metas:
        for v in mt:
            n = seen.setdefault(v & 0x3FF, {})
            n[v >> 12] = n.get(v >> 12, 0) + 1
    return {t: max(n, key=lambda p: (n[p], -p)) for t, n in seen.items()}


def fill(w, h, prog, em_prog, tiles, em_tiles, pals=None):
    em = {}
    for i, op, n in page_ops(w, h, em_prog):
        if op[0] in (1, 2):
            for k in range(n):
                one = single(op, k)
                t = struct.unpack_from("<H", one, 4)[0] if one[0] == 1 else None
                if pals and t in pals:
                    one = one[:3] + bytes([pals[t]]) + one[4:]
                em[i + k] = one
    out, left = bytearray(), set()
    for i, op, n in page_ops(w, h, prog):
        if op[0] != 3:
            out += op
            continue
        for k in range(n):
            got = em.get(i + k)
            if got and drawn(got, tiles):
                out += got
            elif got and got[0] == 1 and got[3] <= 12 and pixel(got, em_tiles):
                out += bytes([2, got[3], pixel(got, em_tiles) | got[1] & 16, 1])
            else:
                out += b"\x03\x01"
                left.add(((i + k) % w, (i + k) // w))
    return bytes(out), left


def indices(ts, prim, sec, mid, memo):
    hit = memo.get((id(ts), prim, sec, mid))
    if hit is not None:
        return hit
    p, s = ts.load(prim), ts.load(sec)
    metas, base = (p["metas"], mid) if mid < NUM_PRIMARY else (s["metas"], mid - NUM_PRIMARY)
    out = bytearray()
    if base * 8 + 8 <= len(metas):
        for layer in range(2):
            for q in range(4):
                e = metas[base * 8 + layer * 4 + q]
                t, hf, vf = e & 0x3FF, (e >> 10) & 1, (e >> 11) & 1
                raw = (p["tiles"] if t < NUM_PRIMARY else s["tiles"])[(t % NUM_PRIMARY) * 32:(t % NUM_PRIMARY) * 32 + 32]
                for y in range(8):
                    for x in range(8):
                        sx, sy = (7 - x if hf else x), (7 - y if vf else y)
                        c = 0 if len(raw) < 32 else (raw[sy * 4 + sx // 2] >> (4 * (sx & 1))) & 15
                        out += bytes((255 if layer and not c else c, 0))
    memo[(id(ts), prim, sec, mid)] = bytes(out)
    return memo[(id(ts), prim, sec, mid)]


HIDE_BELOW = 0.5


# include/fieldmap.h:5
def rs_models(em_tree, em_ts, rs_ts, ems, layouts, alias, diffs):
    import e3ds_export
    import e3ds_models as M
    cards = em_tree.rstrip("/") + "_cards"
    B = M.read_buildings(os.path.join(cards, "3ds_port", "romfs", "voxel", "buildings.bin"))
    if B["under"] is None:
        raise SystemExit("e3ds_rs_alias: %s has no tagged buildings.bin; run e3ds_models --regen first" % cards)
    lays, shop = e3ds_export.layouts(em_tree), M.retail_layouts(em_tree)
    by_layout, first = {}, {}
    for i, pl in enumerate(B["pls"]):
        by_layout.setdefault(pl[0], []).append(i)
    for lid in sorted(by_layout):
        if lid in lays and lays[lid]["name"] in shop:
            first.setdefault(lays[lid]["key"], lid)
    em_by_key = {e["key"]: e for e in ems}

    def relief(k):
        return os.path.exists(os.path.join(MODELS, k + ".bin"))

    swaps = {}
    for line in open(os.path.join(MODELS, "swaps.txt")):
        own, _, alt = line.split()
        swaps.setdefault(own, []).append(alt)
    memo, sets, users = {}, {}, {}
    for rs in layouts:
        key = rs["key"]
        if not relief(key) and alias.get(key) and relief(alias[key]):
            key = alias[key]
        p, s = rs_ts.load(rs["prim"]), rs_ts.load(rs["sec"])
        if not p or not s:
            continue
        for k in [key] + swaps.get(key, []):
            em = em_by_key.get(k)
            if k not in first or not em or not os.path.exists(os.path.join(MODELS, k + ".models.bin")):
                continue
            if (em["w"], em["h"]) != (rs["w"], rs["h"]):
                raise SystemExit("e3ds_rs_alias: %s and %s differ in size" % (rs["name"], em["name"]))
            if users.setdefault(k, (rs["prim"], rs["sec"])) != (rs["prim"], rs["sec"]):
                raise SystemExit("e3ds_rs_alias: %s is drawn with two Ruby/Sapphire tilesets" % k)
            same_ts = (rs["prim"], rs["sec"]) == (em["prim"], em["sec"])
            hide = set()
            for n, i in enumerate(by_layout[first[k]]):
                pl = B["pls"][i]
                w, h, _, _, _, hb = B["models"][B["pms"][pl[1]][0]]
                cells = [(pl[2] + c % w, pl[3] + c // w) for c in range(w * h) if B["heights"][hb + c] != 255]
                cells = [(x, y) for x, y in cells if 0 <= x < rs["w"] and 0 <= y < rs["h"]]
                if not cells:
                    continue
                same = 0
                for x, y in cells:
                    a, b = rs["blocks"][y * rs["w"] + x] & 0x3FF, em["blocks"][y * em["w"] + x] & 0x3FF
                    same += (same_ts and a == b) or alike(indices(rs_ts, rs["prim"], rs["sec"], a, memo),
                                                          indices(em_ts, em["prim"], em["sec"], b, memo))
                if same < HIDE_BELOW * len(cells):
                    hide.add(n + 1)
            sets.setdefault(k, {}).setdefault(k == key, []).append((rs["name"], frozenset(hide)))
    hides, pages, clear = {}, {}, {}
    for k in sorted(users):
        got = sets[k].get(True) or sets[k][False]
        if len({h for _, h in got}) > 1:
            raise SystemExit("e3ds_rs_alias: %s gets different hides from %s" % (k, ", ".join(n for n, _ in got)))
        if got[0][1]:
            hides[k] = got[0][1]
        prim, sec = users[k]
        p, s = rs_ts.load(prim), rs_ts.load(sec)
        tiles = [p["tiles"][:NUM_PRIMARY * 32], s["tiles"][:NUM_PRIMARY * 32]]
        pals = [list(p["pals"][i]) if i < NUM_PALS_PRIMARY else list(s["pals"][i]) for i in range(13)]
        pair = M.Pair.of(tiles, pals, [p["metas"], s["metas"]])
        mine = by_layout[first[k]]
        pw, ph, poff = B["pages"][B["pms"][B["pls"][mine[0]][1]][1]]
        ph &= 0x7FFF
        stats = dict(skip=0, tile=0, palette=0, missing=0, runs=0)
        prog = M.encode_page(M.page_raster(B["raw"], pw, ph, poff), pw, ph, pair, stats)
        blob = zlib.decompress(open(os.path.join(MODELS, k + ".models.bin"), "rb").read())
        ew, eh, em_prog = page_of(blob)
        assert (ew, eh) == (pw, ph), k
        em = em_by_key[k]
        prog, left = fill(pw, ph, prog, em_prog, tiles, [em_ts.load(em["prim"])["tiles"][:NUM_PRIMARY * 32],
                                                       em_ts.load(em["sec"])["tiles"][:NUM_PRIMARY * 32]],
                          tile_pals([p["metas"], s["metas"]]))
        if left:
            skipped = diffs.get(k, set())
            kept = []
            for i in M.standing(B, mine, pair):
                pl = B["pls"][i]
                w, h, _, _, _, hb = B["models"][B["pms"][pl[1]][0]]
                if mine.index(i) + 1 in hides.get(k, ()) or any(
                        (pl[2] + c % w, pl[3] + c // w) in skipped for c in range(w * h) if B["heights"][hb + c] != 255):
                    continue
                kept.append(i)
            read = M.foreign_floor(B, kept, left)
            if read:
                raise SystemExit("e3ds_rs_alias: %s page texels %s have no Ruby/Sapphire source on a shown model" % (
                    k, sorted(read)[:8]))
            clear[k] = left
        pages[k] = zlib.compress(blob[:12] + M.section(b"PAGE", struct.pack("<HH", pw, ph) + prog), 9)
    return hides, pages, clear


MOVE_MIN = 9
MOVE_REACH = 12
NEAR = 0.85


def skip_mesh(b, o):
    o += 2 + struct.unpack_from("<H", b, o)[0] * 11
    o += 2 + struct.unpack_from("<H", b, o)[0] * 8
    return o + 2 + struct.unpack_from("<H", b, o)[0] * 6


def placements(blob):
    secs, o = {}, 12
    while o + 8 <= len(blob):
        secs[blob[o:o + 4]] = o + 8
        o += 8 + struct.unpack_from("<I", blob, o + 4)[0]
    o = secs[b"MODL"]
    models = []
    n, o = struct.unpack_from("<H", blob, o)[0], o + 2
    for _ in range(n):
        w, h, flags = blob[o], blob[o + 1], blob[o + 4]
        o += 5
        hts = blob[o:o + w * h]
        o += w * h * 4 + (8 if flags & 2 else 0)
        o = skip_mesh(blob, o)
        models.append((w, h, hts))
    return secs, models


def plac_list(blob):
    secs, models = placements(blob)
    o = secs[b"PLAC"]
    out = []
    n, o = struct.unpack_from("<H", blob, o)[0], o + 2
    for _ in range(n):
        mi, x, y = struct.unpack_from("<H", blob, o)[0], *struct.unpack_from("<hh", blob, o + 6)
        stop = skip_mesh(blob, o + 16)
        w, h, hts = models[mi]
        foot = [(x + c % w, y + c // w) for c in range(w * h) if hts[c] != 255]
        out.append(dict(x=x, y=y, start=o, stop=stop, foot=foot))
        o = stop
    return secs, out


def rebuild(blob, kept, w, h):
    from e3ds_models import section
    shift = {}
    plac = bytearray(struct.pack("<H", len(kept)))
    for p, mx, my in kept:
        rec = bytearray(blob[p["start"]:p["stop"]])
        struct.pack_into("<hh", rec, 6, p["x"] + mx, p["y"] + my)
        plac += rec
        for c in p["foot"]:
            shift[c] = (mx, my)
    parts, o = [blob[:8] + struct.pack("<HH", w, h)], 12
    while o + 8 <= len(blob):
        tag, n = blob[o:o + 4], struct.unpack_from("<I", blob, o + 4)[0]
        body = blob[o + 8:o + 8 + n]
        if tag == b"PLAC":
            body = bytes(plac)
        elif tag == b"DECK":
            out = []
            for i in range(struct.unpack_from("<H", body, 0)[0]):
                x, y, t, b, e = body[2 + 5 * i:7 + 5 * i]
                if (x, y) in shift and 0 <= x + shift[(x, y)][0] < w and 0 <= y + shift[(x, y)][1] < h:
                    out.append(bytes([x + shift[(x, y)][0], y + shift[(x, y)][1], t, b, e]))
            body = struct.pack("<H", len(out)) + b"".join(out)
        parts.append(section(tag, body))
        o += 8 + n
    return b"".join(parts)


def match_places(rs, em, dx, dy, places, look_rs, look_em):
    same_ts = (rs["prim"], rs["sec"]) == (em["prim"], em["sec"])

    def score(cells, ox, oy):
        return sum(1 for x, y in cells if look_rs(x - dx + ox, y - dy + oy) == look_em(x, y))

    verdicts = []
    for p in places:
        cells = [(x, y) for x, y in p["foot"] if 0 <= x < em["w"] and 0 <= y < em["h"]]
        n = len(cells)
        if not n:
            verdicts.append(None)
            continue
        s0 = score(cells, 0, 0)
        if s0 == n:
            verdicts.append(("same", 0, 0))
            continue
        if same_ts and s0 >= NEAR * n and all(
                0 <= x - dx < rs["w"] and 0 <= y - dy < rs["h"] and
                rs["blocks"][(y - dy) * rs["w"] + x - dx] & 0x3FF == em["blocks"][y * em["w"] + x] & 0x3FF
                for x, y in cells):
            verdicts.append(("near", 0, 0))
            continue
        hits = sorted(((ox, oy) for oy in range(-MOVE_REACH, MOVE_REACH + 1)
                       for ox in range(-MOVE_REACH, MOVE_REACH + 1) if score(cells, ox, oy) == n),
                      key=lambda o: abs(o[0]) + abs(o[1]))
        if n < MOVE_MIN or not hits or (len(hits) > 1 and
                                        abs(hits[0][0]) + abs(hits[0][1]) == abs(hits[1][0]) + abs(hits[1][1])):
            verdicts.append(None)
            continue
        verdicts.append(("moved",) + hits[0])
    taken = {}
    for i, (p, v) in enumerate(zip(places, verdicts)):
        if v and v[0] != "moved":
            for x, y in p["foot"]:
                taken.setdefault((x - dx, y - dy), set()).add((p["x"], p["y"]))
    for i, (p, v) in enumerate(zip(places, verdicts)):
        if v and v[0] == "moved":
            cells = [(x - dx + v[1], y - dy + v[2]) for x, y in p["foot"]]
            if any(taken.get(c, set()) - {(p["x"], p["y"])} for c in cells):
                verdicts[i] = None
                continue
            for c in cells:
                taken.setdefault(c, set()).add((p["x"], p["y"]))
    return verdicts


def rs_transfer_models(em_tree, em_ts, rs_ts, ems, moves, entries, extra=(None, {})):
    import e3ds_export
    import e3ds_models as M
    B = M.read_buildings(os.path.join(em_tree.rstrip("/") + "_cards", "3ds_port", "romfs", "voxel", "buildings.bin"))
    lays, shop = e3ds_export.layouts(em_tree), M.retail_layouts(em_tree)
    by_layout, first = {}, {}
    for i, pl in enumerate(B["pls"]):
        by_layout.setdefault(pl[0], []).append(i)
    for lid in sorted(by_layout):
        if lid in lays and lays[lid]["name"] in shop:
            first.setdefault(lays[lid]["key"], lid)
    em_by_key = {e["key"]: e for e in ems}
    models, pages, clear, log = {}, {}, {}, []
    for rs, to, dx, dy in moves:
        em = em_by_key.get(to)
        path = os.path.join(MODELS, to + ".models.bin")
        if not em or to not in first or not os.path.exists(path):
            continue
        p, s = rs_ts.load(rs["prim"]), rs_ts.load(rs["sec"])
        if not p or not s:
            continue
        blob = zlib.decompress(open(path, "rb").read())
        _, places = plac_list(blob)
        mine = by_layout[first[to]]
        assert [(B["pls"][i][2], B["pls"][i][3]) for i in mine] == [(q["x"], q["y"]) for q in places], to

        def look_rs(x, y):
            if 0 <= x < rs["w"] and 0 <= y < rs["h"]:
                return entries(rs_ts, rs["prim"], rs["sec"], rs["blocks"][y * rs["w"] + x] & 0x3FF)
            return None

        def look_em(x, y):
            return entries(em_ts, em["prim"], em["sec"], em["blocks"][y * em["w"] + x] & 0x3FF)

        verdicts = match_places(rs, em, dx, dy, places, look_rs, look_em)
        kept = [(q, v[1] - dx, v[2] - dy) for q, v in zip(places, verdicts) if v]
        if not kept:
            continue
        for n, (q, v) in enumerate(zip(places, verdicts)):
            log.append("%s %s place %d %d,%d %s" % (rs["name"], rs["key"], n + 1, q["x"], q["y"],
                                                   "%s %+d,%+d" % v if v else "dropped"))
        tiles = [p["tiles"][:NUM_PRIMARY * 32], s["tiles"][:NUM_PRIMARY * 32]]
        pals = [list(p["pals"][i]) if i < NUM_PALS_PRIMARY else list(s["pals"][i]) for i in range(13)]
        pair = M.Pair.of(tiles, pals, [p["metas"], s["metas"]])
        pw, ph, poff = B["pages"][B["pms"][B["pls"][mine[0]][1]][1]]
        ph &= 0x7FFF
        stats = dict(skip=0, tile=0, palette=0, missing=0, runs=0)
        prog = M.encode_page(M.page_raster(B["raw"], pw, ph, poff), pw, ph, pair, stats)
        ew, eh, em_prog = page_of(blob)
        assert (ew, eh) == (pw, ph), to
        prog, left = fill(pw, ph, prog, em_prog, tiles, [em_ts.load(em["prim"])["tiles"][:NUM_PRIMARY * 32],
                                                       em_ts.load(em["sec"])["tiles"][:NUM_PRIMARY * 32]],
                          tile_pals([p["metas"], s["metas"]]))
        if left:
            shown = [i for i, v in zip(mine, verdicts) if v]
            read = M.foreign_floor(B, M.standing(B, shown, pair), left)
            if read:
                raise SystemExit("e3ds_rs_alias: %s page texels %s have no Ruby/Sapphire source on a shown model" % (
                    rs["name"], sorted(read)[:8]))
            clear[rs["key"]] = left
        body = rebuild(blob, kept, rs["w"], rs["h"])
        page = blob[:12] + M.section(b"PAGE", struct.pack("<HH", pw, ph) + prog)
        if rs["key"] in extra[1]:
            import rs_models as own_models
            body, page, _ = own_models.stack(body, page, extra[0], extra[1][rs["key"]], pair)
            log.append("%s %s own %d" % (rs["name"], rs["key"], len(extra[1][rs["key"]])))
        models[rs["key"]] = zlib.compress(body, 9)
        pages[rs["key"]] = zlib.compress(page, 9)
    return models, pages, clear, log


def main():
    em_tree, rs_root, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
    threshold = float(sys.argv[4]) if len(sys.argv) > 4 else 0.9
    exported = set(json.load(open(os.path.join(HERE, "e3ds_layouts.json"))).values())
    em_ts = Tilesets(em_tree, ["src/graphics.c", "src/data/tilesets/graphics.h", "src/data/tilesets/metatiles.h"],
                     ["src/data/tilesets/headers.h"])
    rs_ts = Tilesets(rs_root, ["src/data/graphics.c", "data/tilesets/graphics.inc", "data/tilesets/metatiles.inc"],
                     ["data/tilesets/headers.inc"])
    ems = [e for e in em_layouts(em_tree) if e["key"] in exported]
    em_keys = {e["key"] for e in ems}
    memos = {}

    def draw(ts, prim, sec, mid):
        memo = memos.setdefault((id(ts), prim, sec), {})
        p, s = ts.load(prim), ts.load(sec)
        if not p or not s:
            return b""
        return drawing(p, s, mid, memo)

    def score_of(rs, em):
        same = 0
        for a, b in zip(rs["blocks"], em["blocks"]):
            if alike(draw(rs_ts, rs["prim"], rs["sec"], a & 0x3FF), draw(em_ts, em["prim"], em["sec"], b & 0x3FF)):
                same += 1
        return same / float(rs["w"] * rs["h"])

    def entries(ts, prim, sec, mid):
        p, s = ts.load(prim), ts.load(sec)
        if not p or not s:
            return None
        metas, base = (p["metas"], mid) if mid < NUM_PRIMARY else (s["metas"], mid - NUM_PRIMARY)
        return tuple(e & 0xFFF for e in metas[base * 8: base * 8 + 8])

    def differing(rs, em):
        return [(i % rs["w"], i // rs["w"]) for i, (a, b) in enumerate(zip(rs["blocks"], em["blocks"]))
                if entries(rs_ts, rs["prim"], rs["sec"], a & 0x3FF) != entries(em_ts, em["prim"], em["sec"], b & 0x3FF)]

    def norm(name):
        return re.sub(r"[^A-Z0-9]", "", re.sub(r"^LAYOUT_", "", name.upper()))

    by_name = {}
    for em in ems:
        by_name.setdefault(norm(em["name"]), []).append(em)

    def transfer_of(rs):
        n = norm(rs["name"])
        cands = [em for k, lst in by_name.items() if k == n or k.startswith(n) for em in lst]
        best = None
        for em in cands:
            reach = max(abs(em["w"] - rs["w"]), abs(em["h"] - rs["h"])) + 2
            for dy in range(-reach, reach + 1):
                for dx in range(-reach, reach + 1):
                    same = 0
                    for y in range(rs["h"]):
                        ey = y + dy
                        if ey < 0 or ey >= em["h"]:
                            continue
                        row, erow = y * rs["w"], ey * em["w"]
                        for x in range(max(0, -dx), min(rs["w"], em["w"] - dx)):
                            if rs["blocks"][row + x] & 0x3FF == em["blocks"][erow + x + dx] & 0x3FF:
                                same += 1
                    if not best or same > best[0]:
                        best = (same, em, dx, dy)
        if not best:
            return None
        _, em, dx, dy = best
        mask = []
        for y in range(rs["h"]):
            for x in range(rs["w"]):
                ex, ey = x + dx, y + dy
                ok = 0 <= ex < em["w"] and 0 <= ey < em["h"]
                if ok:
                    a, b = rs["blocks"][y * rs["w"] + x] & 0x3FF, em["blocks"][ey * em["w"] + ex] & 0x3FF
                    ok = a == b and entries(rs_ts, rs["prim"], rs["sec"], a) == entries(em_ts, em["prim"], em["sec"], b)
                mask.append(1 if ok else 0)
        frac = sum(mask) / float(len(mask))
        if frac < TRANSFER_MIN:
            return None
        return em, dx, dy, mask, frac

    def rle(mask):
        out, cur, run = [], 0, 0
        for v in mask:
            if v == cur:
                run += 1
            else:
                out.append(run)
                cur, run = v, 1
        out.append(run)
        return ",".join(str(r) for r in out)

    variants = {}
    vpath = os.path.join(os.path.dirname(out_path), "variants.txt")
    if os.path.exists(vpath):
        for line in open(vpath):
            parts = line.split()
            if len(parts) == 2:
                variants[parts[0]] = parts[1]
    rows, alias, diffs, transfers, moves = [], {}, {}, {}, []
    for rs in rs_layouts(rs_root):
        if rs["key"] in em_keys:
            em = next(e for e in ems if e["key"] == rs["key"])
            cells = differing(rs, em)
            if cells:
                diffs[rs["key"]] = cells
            rows.append((rs["name"], "exact", em["name"], 1.0 - len(cells) / float(rs["w"] * rs["h"])))
            continue
        best, best_score = None, 0.0
        for em in ems:
            if em["w"] != rs["w"] or em["h"] != rs["h"]:
                continue
            score = score_of(rs, em)
            if score > best_score:
                best, best_score = em, score
        if best and best_score >= threshold:
            alias[rs["key"]] = best["key"]
            rows.append((rs["name"], "alias", best["name"], best_score))
            continue
        got = transfer_of(rs)
        if got:
            em, dx, dy, mask, frac = got
            short = em["name"][len("LAYOUT_"):]
            transfers[short if short in variants else rs["key"]] = (variants.get(short, em["key"]), dx, dy, mask)
            if short not in variants:
                moves.append((rs, em["key"], dx, dy))
            rows.append((rs["name"], "transfer", em["name"], frac))
        else:
            rows.append((rs["name"], "derive", best["name"] if best else "-", best_score))
    rooms = {}
    layouts = rs_layouts(rs_root)
    shared = {}
    for rs in layouts:
        shared[rs["key"]] = shared.get(rs["key"], 0) + 1
    own = [m for m in moves if shared[m[0]["key"]] == 1]
    interiors = {norm(e["name"]): e for e in em_layouts(em_tree)}
    for rs in layouts:
        if rs["name"] not in {"LittlerootTown_BrendansHouse_2F", "LittlerootTown_MaysHouse_1F",
                              "LittlerootTown_MaysHouse_2F", "LittlerootTown_ProfessorBirchsLab",
                              "RustboroCity_DevonCorp_1F", "PokeMart"}:
            continue
        em = interiors["MART" if rs["name"] == "PokeMart" else norm(rs["name"])]
        if rs["key"] != em["key"]:
            rooms[rs["key"]] = em["key"]
            rs["key"] = em["key"]
    hides, pages, clear = rs_models(em_tree, em_ts, rs_ts, em_layouts(em_tree), layouts, alias,
                                    {k: set(v) for k, v in diffs.items()})
    import rs_models as own_models
    extra = own_models.own(em_tree, rs_root)
    moved, moved_pages, moved_clear, moved_log = rs_transfer_models(em_tree, em_ts, rs_ts, em_layouts(em_tree), own,
                                                                    entries, extra)
    lost = sorted(set(extra[1]) - set(moved))
    if lost:
        raise SystemExit("e3ds_rs_alias: Ruby/Sapphire models for %s have no transfer models file" % ", ".join(lost))
    pages.update(moved_pages)
    clear.update(moved_clear)
    out_dir = os.path.dirname(out_path)
    for name in os.listdir(out_dir):
        if name.endswith(".rspage.bin"):
            os.remove(os.path.join(out_dir, name))
    for k in sorted(pages):
        open(os.path.join(out_dir, k + ".rspage.bin"), "wb").write(pages[k])
    for rs, _, _, _ in moves:
        stale = os.path.join(out_dir, rs["key"] + ".models.bin")
        if rs["key"] not in moved and os.path.exists(stale):
            os.remove(stale)
    for k in sorted(moved):
        open(os.path.join(out_dir, k + ".models.bin"), "wb").write(moved[k])
    with open(os.path.join(out_dir, "rs_hide.txt"), "w") as f:
        for k in sorted(hides):
            f.write("%s %s\n" % (k, " ".join(str(i) for i in sorted(hides[k]))))
    with open(os.path.join(out_dir, "rs_clear.txt"), "w") as f:
        for k in sorted(clear):
            f.write("%s %s\n" % (k, " ".join("%d,%d,%d" % r for r in runs(clear[k]))))
    with open(os.path.join(out_dir, "rs_rooms.txt"), "w") as f:
        for k in sorted(rooms):
            f.write("%s %s\n" % (k, rooms[k]))
    with open(out_path, "w") as f:
        for k in sorted(alias):
            f.write("%s %s\n" % (k, alias[k]))
    with open(os.path.join(os.path.dirname(out_path), "transfer.txt"), "w") as f:
        for k in sorted(transfers):
            to, dx, dy, mask = transfers[k]
            f.write("%s %s %d %d %s\n" % (k, to, dx, dy, rle(mask)))
    with open(os.path.join(os.path.dirname(out_path), "rs_diff.txt"), "w") as f:
        for k in sorted(diffs):
            f.write("%s %s\n" % (k, " ".join("%d,%d" % c for c in diffs[k])))
    counts = {}
    for _, how, _, _ in rows:
        counts[how] = counts.get(how, 0) + 1
    for row in rows:
        print("%-40s %-6s %-40s %.3f" % row)
    for line in moved_log:
        print(line)
    print("e3ds_rs_alias: %d layouts, %s" % (len(rows), ", ".join("%s %d" % kv for kv in sorted(counts.items()))))


if __name__ == "__main__":
    main()
