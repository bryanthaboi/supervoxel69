#!/usr/bin/env python3
"""FireRed/LeafGreen prop tables: metatile ids per tileset, never pixels.

Reads ../pokefirered (layouts, metatiles, attributes, tile art) only to check
the ids and to pick the ground a prop is drawn over. Writes gen3/frlg_props.lua.

    python3 tools/frlg_props.py [POKEFIRERED] [--check]
"""

import hashlib
import json
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MOD = os.path.dirname(HERE)
OUT = os.path.join(MOD, "gen3", "frlg_props.lua")
NUM_PRIMARY = 640
PRIMARY_PALS = 7
VERSION = 1
MB_SIGNPOST = 0x84

GENERAL = dict(
    groups=dict(
        wide=dict(tip=(0x00E, 0x00F), body=(0x01C, 0x01D), base=(0x024, 0x025), ground=0x001),
    ),
    parts={0x01C: ("wide", 0, 0), 0x01D: ("wide", 1, 0), 0x01E: ("wide", 0, 0), 0x01F: ("wide", 1, 0),
           0x024: ("wide", 0, 1), 0x025: ("wide", 1, 1), 0x014: ("wide", 0, 1), 0x015: ("wide", 1, 1),
           0x016: ("wide", 0, 1), 0x017: ("wide", 1, 1), 0x026: ("wide", 0, 1), 0x027: ("wide", 1, 1)},
    tips={0x00E: 0x001, 0x00F: 0x001, 0x00B: 0x00D, 0x00C: 0x00D, 0x01B: None},
    smalls={0x005: (None, None), 0x023: (0x01B, None)},
    tufts={0x00D: ("grass", 0x001), 0x004: ("flower", None)},
    posts={0x002: "sign", 0x003: "sign", 0x168: "sign", 0x169: "roundbox",
           0x135: "bollard", 0x136: "bollard"},
    fences={0x0DF: ("metal", "EW", None), 0x0E7: ("metal", "EW", None), 0x1F0: ("metal", "SW", 4),
            0x0D6: ("metal", "EW", None), 0x0D7: ("metal", "EW", None),
            0x0EC: ("metal", "ESW", 4), 0x0ED: ("metal", "ESW", 12), 0x0EE: ("metal", "ESW", 12),
            0x0EF: ("metal", "ESW", 4),
            0x0F4: ("metal", "NS", 4), 0x0F5: ("metal", "NS", 12),
            0x0F6: ("metal", "NEW", 12), 0x0F7: ("metal", "NEW", 4),
            0x0FC: ("metal", "NEW", 4), 0x0FD: ("metal", "NEW", 12),
            0x0DE: ("log", "EW", None), 0x0E6: ("log", "EW", None),
            0x0E8: ("log", "ESW", 4), 0x0E9: ("log", "ESW", 12), 0x0EA: ("log", "ESW", 12),
            0x0EB: ("log", "ESW", 4), 0x0F0: ("log", "NS", 4), 0x0F1: ("log", "NS", 12),
            0x0F2: ("log", "NEW", 12), 0x0F3: ("log", "NEW", 4),
            0x0F8: ("log", "NEW", 4), 0x0F9: ("log", "NEW", 12)},
    heads={0x160: None, 0x161: None},
    lowers=(0x0D6, 0x0D7),
    lumps={0x09F: ("rock", None), 0x0AF: ("rock", None), 0x0B7: ("rock", None),
           0x100: ("sea", 0x12B), 0x101: ("sea", 0x12B), 0x108: ("sea", 0x12B), 0x109: ("sea", 0x12B),
           0x110: ("sea", 0x12B), 0x111: ("sea", 0x12B), 0x112: ("sea", 0x12B), 0x113: ("sea", 0x12B),
           0x118: ("sea", 0x12B), 0x119: ("sea", 0x12B), 0x11A: ("sea", 0x12B), 0x11B: ("sea", 0x12B),
           0x1CB: ("sea", 0x1D9), 0x1CC: ("sea", 0x1D9), 0x1D3: ("sea", 0x1D9), 0x1D4: ("sea", 0x1D9),
           0x1DB: ("stack", 0x1D9), 0x1DC: ("stack", 0x1D9), 0x1E3: ("stack", 0x1D9), 0x1E4: ("stack", 0x1D9),
           0x212: ("sea", 0x1D9), 0x213: ("sea", 0x1D9), 0x21A: ("sea", 0x1D9), 0x21B: ("sea", 0x1D9),
           0x244: ("sea", 0x276), 0x245: ("sea", 0x276), 0x24C: ("sea", 0x276), 0x24D: ("sea", 0x276)},
    facade=(),
)

LUMPS = {"sea": (4, 2, 8, 1), "boulder": (3, 2, 12, 0), "stack": (4, 2, 18, 1), "rock": (4, 3, 14, 0)}

FAMILIES = {
    "metal": dict(ref=0x0E7, period=8, phase=4, w=6, d=4, top=2, foot=13, post=(1, 2, 7, 13), cap=(2, 3, 6, 5),
                  rails=((6, 10, (7, 6, 9, 10), 2, 3, 4),)),
    "log": dict(ref=0x0E6, period=8, phase=4, w=6, d=6, top=5, foot=13, post=(1, 7, 7, 13), cap=(1, 2, 7, 7),
                log=True, rails=()),
    "rail": dict(ref=0x319, period=16, phase=0, w=2, d=2, top=3, foot=14, post=(0, 5, 2, 14), cap=(2, 4, 14, 5),
                 rails=((3, 6, (2, 3, 14, 6), 3), (9, 10, (2, 9, 14, 10), 1), (11, 12, (2, 11, 14, 12), 1))),
    "picket": dict(ref=0x2FE, period=4, phase=0, w=2, d=2, top=8, foot=16, post=(3, 8, 5, 16), cap=(3, 8, 5, 9),
                   rails=((10, 16, (1, 10, 3, 16), 1),)),
}

SETS = {
    "pallet_town": dict(
        posts={0x2AD: "mailbox"},
        fences={0x284: ("metal", "EW", None), 0x287: ("metal", "EW", None)},
        heads={0x2A5: None},
    ),
    "viridian_city": dict(
        smalls={0x285: (None, None), 0x286: (None, None), 0x287: (None, None), 0x28D: (None, None)},
    ),
    "viridian_forest": dict(
        groups=dict(canopy=dict(tip=(0x288, 0x289, 0x28A), body=(0x2A0, 0x2A1, 0x2A2), base=(0x2A3, 0x2A4, 0x2A5),
                                ground=None)),
        parts={0x290: ("canopy", 0, 0), 0x291: ("canopy", 1, 0), 0x292: ("canopy", 2, 0),
               0x2A0: ("canopy", 0, 0), 0x2A1: ("canopy", 1, 0), 0x2A2: ("canopy", 2, 0),
               0x2A3: ("canopy", 0, 1), 0x2A4: ("canopy", 1, 1), 0x2A5: ("canopy", 2, 1),
               0x296: ("canopy", 2, 0), 0x29E: ("canopy", 0, 0)},
        tips={0x288: None, 0x289: None, 0x28A: None, 0x298: None, 0x299: None, 0x29A: None},
        fences={0x28B: ("log", "", None, ()), 0x2A6: ("log", "", None, ((4, 13, 24),)),
                0x28D: ("log", "", None, ()), 0x2A7: ("log", "", None, ((12, 13, 24),)),
                0x0F2: ("log", "", None, ((12, 13, 24),)), 0x0F3: ("log", "", None, ((4, 13, 24),))},
    ),
    "berry_forest": dict(
        groups=dict(canopy=dict(tip=(0x288, 0x289, 0x28A), body=(0x2A0, 0x2A1, 0x2A2), base=(0x2A3, 0x2A4, 0x2A5),
                                ground=None)),
        parts={0x290: ("canopy", 0, 0), 0x291: ("canopy", 1, 0), 0x292: ("canopy", 2, 0),
               0x2A0: ("canopy", 0, 0), 0x2A1: ("canopy", 1, 0), 0x2A2: ("canopy", 2, 0),
               0x2A3: ("canopy", 0, 1), 0x2A4: ("canopy", 1, 1), 0x2A5: ("canopy", 2, 1)},
        tips={0x288: None, 0x289: None, 0x28A: None, 0x298: None, 0x299: None, 0x29A: None},
    ),
    "cerulean_city": dict(posts={0x285: "bollard", 0x286: "bollard", 0x2E7: "bollard"}, heads={0x2FA: None},
                          nohead=(0x2E9,)),
    "vermilion_city": dict(posts={0x288: "bollard", 0x289: "bollard", 0x29F: ("tower", 0x2E6), 0x2E7: ("tower", 0x2E6),
                                  0x2D7: ("tower", 0x2E6), 0x2AF: ("tower", 0x2E6)},
                           heads={0x297: 0x2E6, 0x2DF: 0x2E6, 0x2CF: 0x2E6, 0x28E: 0x2E6, 0x28F: 0x2E6, 0x28D: 0x2E6}),
    "celadon_city": dict(posts={0x327: "sign", 0x355: "sign", 0x32F: "fence",
                                0x333: "lamp", 0x335: "lamp"},
                         heads={0x32B: None, 0x32D: None, 0x323: None, 0x325: None},
                         fences={0x353: ("metal", "NEW", 4), 0x354: ("metal", "NEW", 12)},
                         arms={0x324: (-1, None), 0x32C: (1, None)},
                         joins={0x323: "N", 0x325: "N", 0x333: "S", 0x335: "S"}),
    "fuchsia_city": dict(
        posts={0x28F: "sign"}, smalls={0x2F4: (None, None)}, nohead=(0x078,),
        groups=dict(acacia=dict(fringe=(0x310, 0x311, 0x312), tip=(0x318, 0x319, 0x31A),
                                body=(0x320, 0x321, 0x322), base=(0x30D, 0x30E, 0x30F), ground=None, shade=12)),
        parts={0x305: ("acacia", 0, 0), 0x306: ("acacia", 1, 0), 0x307: ("acacia", 2, 0),
               0x2F5: ("acacia", 0, 0), 0x2F6: ("acacia", 1, 0), 0x2F7: ("acacia", 2, 0),
               0x320: ("acacia", 0, 0), 0x321: ("acacia", 1, 0), 0x322: ("acacia", 2, 0),
               0x30D: ("acacia", 0, 1), 0x30E: ("acacia", 1, 1), 0x30F: ("acacia", 2, 1),
               0x325: ("acacia", 0, 1), 0x326: ("acacia", 1, 1), 0x327: ("acacia", 2, 1),
               0x2FD: ("acacia", 0, 1), 0x2FE: ("acacia", 1, 1), 0x2FF: ("acacia", 2, 1),
               0x31D: ("acacia", 0, 1), 0x31E: ("acacia", 1, 1), 0x31F: ("acacia", 2, 1),
               0x30B: ("acacia", 0, 0), 0x30C: ("acacia", 2, 0),
               0x2FC: ("acacia", 2, 0), 0x323: ("acacia", 0, 1)},
        tips={0x318: None, 0x319: None, 0x31A: None, 0x304: None,
              0x313: 0x313, 0x314: 0x314, 0x315: 0x315, 0x316: 0x316, 0x317: 0x317},
        lowers=(0x300, 0x301, 0x302, 0x308, 0x309, 0x30A, 0x310, 0x311, 0x312),
    ),
    "saffron_city": dict(posts={0x30C: "sign", 0x32F: "mailbox", 0x33C: "sign"}, heads={0x304: None, 0x327: None},
                         nohead=(0x2D8,),
                         fences={0x318: ("rail", "ESW", 7.5), 0x319: ("rail", "EW", None),
                                 0x31A: ("rail", "ESW", 7.5), 0x31B: ("rail", "EW", 7.5), 0x31C: ("rail", "EW", 7.5),
                                 0x320: ("rail", "NS", 7.5), 0x322: ("rail", "NS", 7.5), 0x344: ("rail", "NS", 7.5),
                                 0x345: ("rail", "NS", 7.5), 0x323: ("rail", "EW", 7.5), 0x324: ("rail", "EW", 7.5),
                                 0x325: ("rail", "NSE", 7.5), 0x326: ("rail", "NSW", 7.5),
                                 0x328: ("rail", "NEW", 7.5), 0x329: ("rail", "EW", None), 0x32A: ("rail", "NEW", 7.5),
                                 0x32D: ("rail", "NEW", 7.5), 0x32E: ("rail", "NEW", 7.5),
                                 0x346: ("rail", "SEW", 7.5), 0x347: ("rail", "SEW", 7.5)}),
    "lavender_town": dict(posts={0x2D8: "bollard"}, smalls={0x2E0: (None, None)}, nohead=(0x335,),
                          fences={0x336: ("metal", "ESW", (4, 12)), 0x337: ("metal", "ES", (4, 12)),
                                  0x33E: ("metal", "NS", (4, 12)), 0x33F: ("metal", "NEW", (4, 12)),
                                  0x2B1: ("metal", "EW", 0.5, 0x001), 0x2B2: ("metal", "EW", 0.5, 0x001),
                                  0x2B3: ("metal", "EW", 0.5, 0x001), 0x2B4: ("metal", "EW", 0.5, 0x001),
                                  0x2B5: ("metal", "EW", 0.5, 0x001), 0x2B6: ("metal", "EW", 0.5, 0x001),
                                  0x2B7: ("metal", "EW", 0.5, 0x001)}),
    "indigo_plateau": dict(posts={0x2C6: "drum", 0x2C7: "drum", 0x2E8: "drum", 0x2E9: "drum",
                                  0x2EA: "drum", 0x2EB: "drum",
                                  0x29F: "bust", 0x2EF: "bust", 0x2E0: "statue"},
                           heads={0x297: None, 0x2B6: None, 0x2B7: None, 0x307: None, 0x2D8: None},
                           smalls={0x303: (0x2FB, None), 0x304: (0x2FC, None), 0x305: (0x2FD, None)},
                           lowers=(0x2FB, 0x2FC, 0x2FD)),
    "cinnabar_island": dict(facade=(0x2AE, 0x2AF), heads={0x2BF: None}),
    "sevii_islands_123": dict(lumps={0x344: ("boulder", None), 0x356: ("boulder", None), 0x357: ("boulder", None)},
                              fences={0x32A: ("metal", "ESW", 12), 0x327: ("metal", "NS", 12),
                                      0x328: ("metal", "NS", 12), 0x324: ("metal", "NS", 12),
                                      0x32C: ("metal", "NEW", 12), 0x32D: ("metal", "EW", None),
                                      0x32B: ("metal", "ESW", 4), 0x32E: ("metal", "NEW", 4),
                                      0x329: ("metal", "ESW", 4), 0x326: ("metal", "NS", 4)},
                              nohead=(0x2EC,)),
    "sevii_islands_45": dict(lumps={0x309: ("boulder", None), 0x30A: ("boulder", None)},
                             posts={0x2BF: "tuft",
                                    0x2D0: "pillar", 0x2D1: "pillar"},
                             fences={0x2FD: ("picket", "EW", 0.5), 0x2FE: ("picket", "EW", None),
                                     0x2FF: ("picket", "EW", 15.5)},
                             heads={0x2C8: None, 0x2C9: None, 0x2C0: None, 0x2C1: None, 0x30C: None}),
    "sevii_islands_67": dict(
        lumps={0x30D: ("boulder", None), 0x33F: ("boulder", None)},
        groups=dict(birth=dict(tip=(0x35B, 0x35C, 0x35D), body=(0x360, 0x361, 0x362), base=(0x363, 0x364, 0x365),
                               ground=None)),
        parts={0x360: ("birth", 0, 0), 0x361: ("birth", 1, 0), 0x362: ("birth", 2, 0),
               0x363: ("birth", 0, 1), 0x364: ("birth", 1, 1), 0x365: ("birth", 2, 1)},
    ),
}


def u16(b, o):
    return struct.unpack_from("<H", b, o)[0]


class Tileset:
    def __init__(self, path):
        self.tiles = open(os.path.join(path, "tiles.4bpp"), "rb").read()
        self.mt = open(os.path.join(path, "metatiles.bin"), "rb").read()
        self.attr = open(os.path.join(path, "metatile_attributes.bin"), "rb").read()
        self.pals = []
        for i in range(16):
            p = os.path.join(path, "palettes", "%02d.gbapal" % i)
            raw = open(p, "rb").read() if os.path.exists(p) else bytes(32)
            self.pals.append([u16(raw, 2 * k) for k in range(16)])

    def count(self):
        return len(self.mt) // 16


class Pair:
    def __init__(self, root, secondary):
        self.g = Tileset(os.path.join(root, "data", "tilesets", "primary", "general"))
        self.s = Tileset(os.path.join(root, "data", "tilesets", "secondary", secondary))
        self.pals = self.g.pals[:PRIMARY_PALS] + self.s.pals[PRIMARY_PALS:]
        self.memo = {}

    def exists(self, m):
        if m < NUM_PRIMARY:
            return m < self.g.count()
        return m - NUM_PRIMARY < self.s.count()

    def behavior(self, m):
        ts, i = (self.g, m) if m < NUM_PRIMARY else (self.s, m - NUM_PRIMARY)
        return struct.unpack_from("<I", ts.attr, i * 4)[0] & 0x1FF

    def layers(self, m):
        hit = self.memo.get(m)
        if hit:
            return hit
        ts, i = (self.g, m) if m < NUM_PRIMARY else (self.s, m - NUM_PRIMARY)
        ent = struct.unpack_from("<8H", ts.mt, i * 16)
        out = []
        for layer in range(2):
            px = {}
            for q in range(4):
                v = ent[layer * 4 + q]
                t, hf, vf, p = v & 0x3FF, v >> 10 & 1, v >> 11 & 1, v >> 12
                data, local = (self.g.tiles, t) if t < NUM_PRIMARY else (self.s.tiles, t - NUM_PRIMARY)
                if (local + 1) * 32 > len(data):
                    continue
                for y in range(8):
                    row = []
                    for b in data[local * 32 + (7 - y if vf else y) * 4: local * 32 + (7 - y if vf else y) * 4 + 4]:
                        row += [b & 15, b >> 4]
                    if hf:
                        row = row[::-1]
                    for x in range(8):
                        c = row[x]
                        if c or layer == 0:
                            px[((q >> 1) * 8 + y, (q & 1) * 8 + x)] = self.pals[p][c] if c else self.pals[0][0]
            out.append(px)
        self.memo[m] = out
        return out

    def composite(self, m):
        lo, up = self.layers(m)
        c = dict(lo)
        c.update(up)
        return c


def outdoor_layouts(root):
    layouts = {e["id"]: e for e in json.load(open(os.path.join(root, "data", "layouts", "layouts.json")))["layouts"]
               if "id" in e}
    out = {}
    for d in sorted(os.listdir(os.path.join(root, "data", "maps"))):
        p = os.path.join(root, "data", "maps", d, "map.json")
        if not os.path.exists(p):
            continue
        m = json.load(open(p))
        if m.get("map_type") not in ("MAP_TYPE_TOWN", "MAP_TYPE_CITY", "MAP_TYPE_ROUTE", "MAP_TYPE_OCEAN_ROUTE"):
            continue
        e = layouts.get(m["layout"])
        if not e or e["primary_tileset"] != "gTileset_General":
            continue
        out[e["id"]] = e
    return out


def secondary_dir(name):
    s = name.replace("gTileset_", "")
    out = ""
    for i, ch in enumerate(s):
        if ch.isupper() and i > 0 and not s[i - 1].isdigit():
            out += "_"
        elif ch.isdigit() and i > 0 and not s[i - 1].isdigit():
            out += "_"
        out += ch.lower()
    return out


def grid(root, e):
    raw = open(os.path.join(root, e["blockdata_filepath"]), "rb").read()
    w, h = e["width"], e["height"]
    return w, h, [u16(raw, 2 * i) for i in range(w * h)]


def layout_key(w, h, cells):
    return hashlib.md5(("%d,%d|" % (w, h)).encode() + struct.pack("<%dH" % len(cells), *[c & 0x3FF for c in cells])).hexdigest()


def floors(pair, used):
    return [m for m, n in sorted(used.items()) if n >= 3 and not pair.layers(m)[1]]


def pick_ground(pair, m, cands):
    own = pair.layers(m)[0]
    best, top = None, -1
    for c in cands:
        if c == m:
            continue
        comp = pair.composite(c)
        n = sum(1 for p, v in own.items() if comp.get(p) == v)
        if n > top:
            best, top = c, n
    return best


def merged(sec):
    out = {k: dict(v) if isinstance(v, dict) else v for k, v in GENERAL.items()}
    for k, v in SETS.get(sec, {}).items():
        if isinstance(v, dict):
            out.setdefault(k, {}).update(v)
        else:
            out[k] = tuple(out.get(k, ())) + tuple(v)
    return out


def tree_variants(pair, groups, drawn, known):
    parts, lowers = {}, set()
    slots = []
    for name, g in sorted(groups.items()):
        for m in g["tip"] or ():
            if m not in known:
                lowers.add(m)
        for row, key in ((None, "tip"), (0, "body"), (1, "base")):
            for col, m in enumerate(g[key] or ()):
                slots.append((name, row, col, m))
    for m in sorted(drawn):
        if m in known or m in lowers or not pair.exists(m):
            continue
        up = pair.layers(m)[1]
        if len(up) < 12:
            continue
        for name, row, col, s in slots:
            if s == m:
                continue
            if row is None:
                ref = pair.layers(s)[1]
                hit = sum(1 for p, v in ref.items() if up.get(p) == v)
                if ref and hit >= 0.8 * len(ref) and len(up) <= 1.25 * len(ref) + 8:
                    lowers.add(m)
                    break
            elif len(up) >= 64:
                ref = pair.composite(s)
                if sum(1 for p, v in up.items() if ref.get(p) == v) >= 0.97 * len(up):
                    parts[m] = (name, col, row)
                    break
    return parts, lowers


def build(root):
    lays = outdoor_layouts(root)
    by_sec, keys = {}, {}
    for lid, e in lays.items():
        sec = secondary_dir(e["secondary_tileset"])
        w, h, cells = grid(root, e)
        by_sec.setdefault(sec, []).append((lid, w, h, cells))
        keys[layout_key(w, h, cells)] = sec
    sets, counts, problems = {}, {}, []
    for sec in sorted(by_sec):
        if not os.path.isdir(os.path.join(root, "data", "tilesets", "secondary", sec)):
            problems.append("no tileset dir for %s" % sec)
            continue
        pair = Pair(root, sec)
        used = {}
        for _, w, h, cells in by_sec[sec]:
            for c in cells:
                if (c >> 10) & 3 == 0:
                    used[c & 0x3FF] = used.get(c & 0x3FF, 0) + 1
        cands = floors(pair, used)
        spec = merged(sec)
        for k in ("parts", "tips", "tufts", "posts", "heads", "smalls", "fences", "lumps", "arms", "joins"):
            for m in spec.get(k, {}):
                if not pair.exists(m):
                    problems.append("%s %s 0x%03X missing" % (sec, k, m))
        groups = {}
        for name, g in spec.get("groups", {}).items():
            ground = g["ground"] if g["ground"] is not None else pick_ground(pair, g["base"][0], cands)
            for m in (g.get("fringe") or ()) + (g["tip"] or ()) + g["body"] + g["base"] + (ground,):
                if not pair.exists(m):
                    problems.append("%s group %s 0x%03X missing" % (sec, name, m))
            if g["tip"] and len(g["tip"]) != len(g["body"]) or len(g["base"]) != len(g["body"]):
                problems.append("%s group %s rows differ in width" % (sec, name))
            if g.get("fringe") and (not g["tip"] or len(g["fringe"]) != len(g["body"])):
                problems.append("%s group %s fringe needs a tip of the same width" % (sec, name))
            groups[name] = dict(g, ground=ground)
        for m, (name, col, row) in spec["parts"].items():
            if name not in groups or col >= len(groups[name]["body"]) or row not in (0, 1):
                problems.append("%s part 0x%03X bad" % (sec, m))
        drawn = {c & 0x3FF for _, _, _, cells in by_sec[sec] for c in cells}
        signs = {m for m in drawn if pair.exists(m) and pair.behavior(m) == MB_SIGNPOST}
        missed = sorted(m for m in signs if m not in spec["posts"] and m not in spec["facade"])
        if missed:
            problems.append("%s signpost behaviour ids not in posts: %s" % (sec, " ".join("0x%03X" % m for m in missed)))
        posts = {m: kind if isinstance(kind, tuple) else (kind, pick_ground(pair, m, cands))
                 for m, kind in spec["posts"].items()}
        known = set(spec["posts"]) | set(spec["heads"]) | set(spec["parts"]) | set(spec["tips"]) | \
            set(spec["smalls"]) | set(spec["fences"]) | set(spec["lumps"]) | set(spec.get("nohead", ()))
        for _, w, h, cells in by_sec[sec]:
            for i in range(w, w * h):
                m, a = cells[i] & 0x3FF, cells[i - w] & 0x3FF
                if m in spec["posts"] and a not in known and pair.exists(a):
                    shared = set(pair.layers(a)[1].values()) & set(pair.layers(m)[1].values())
                    if len(shared) >= 3:
                        problems.append("%s post 0x%03X has unmapped head 0x%03X" % (sec, m, a))
                        known.add(a)
        fences = {}
        for m, (fam, arms, hx, *stakes) in spec["fences"].items():
            if fam not in FAMILIES or not pair.exists(FAMILIES[fam]["ref"]) or set(arms) - set("NESW"):
                problems.append("%s fence 0x%03X bad" % (sec, m))
                continue
            if m in posts:
                problems.append("%s fence 0x%03X is also a post" % (sec, m))
            twin = None
            if isinstance(hx, tuple):
                hx, twin = hx
            ground = None
            if stakes and isinstance(stakes[0], int):
                ground, stakes = stakes[0], stakes[1:]
            fences[m] = (fam, arms, -1 if hx is None else hx, ground if ground is not None else pick_ground(pair, m, cands),
                         tuple(c for xz in stakes[0] for c in (tuple(xz) + (0,))[:3]) if stakes else None, twin)
        lumps = {}
        for m, (kind, g) in spec["lumps"].items():
            if kind not in LUMPS or m in posts or m in fences:
                problems.append("%s lump 0x%03X bad" % (sec, m))
                continue
            lumps[m] = (kind, g if g is not None else pick_ground(pair, m, cands))
        heads = {m: (g if g is not None else pick_ground(pair, m, cands)) for m, g in spec["heads"].items()}
        tufts = {m: (kind, f if f is not None else pick_ground(pair, m, cands)) for m, (kind, f) in spec["tufts"].items()}
        smalls = {m: (tip or 0, g if g is not None else pick_ground(pair, m, cands)) for m, (tip, g) in spec["smalls"].items()}
        cols = sum(len(g["body"]) for g in groups.values())
        if cols > 8 or len(smalls) > 8:
            problems.append("%s tree page full: %d columns, %d smalls" % (sec, cols, len(smalls)))
        right = 128
        for name in sorted(groups):
            if groups[name].get("fringe"):
                right -= 16 * len(groups[name]["body"])
                if right < 16 * len(smalls):
                    problems.append("%s group %s fringe overlaps the small trees on the page" % (sec, name))
        tips = {m: (g if g is not None else pick_ground(pair, m, cands)) for m, g in spec["tips"].items()}
        arms = {m: (dx, g if g is not None else pick_ground(pair, m, cands)) for m, (dx, g) in spec.get("arms", {}).items()}
        sets[sec] = dict(groups=groups, parts=spec["parts"], tips=tips, tufts=tufts,
                         posts=posts, heads=heads, smalls=smalls, fences=fences, lumps=lumps,
                         arms=arms, joins=spec.get("joins", {}),
                         floors=sorted(m for m in used if pair.exists(m) and not pair.layers(m)[1]))
        known = set(spec["parts"]) | set(tips) | set(smalls) | set(tufts) | set(posts) | set(heads) | set(fences)
        known |= set(lumps) | set(arms) | set(spec.get("lowers", ()))
        for g in groups.values():
            known |= set(g["body"]) | set(g["base"])
        more, lowers = tree_variants(pair, groups, drawn, known)
        lowers |= set(spec.get("lowers", ()))
        sets[sec]["parts"] = dict(spec["parts"])
        sets[sec]["parts"].update(more)
        sets[sec]["lowers"] = sorted(lowers)
        c = {}
        for kind, _ in posts.values():
            c[kind] = c.get(kind, 0) + 1
        for fam, *_ in fences.values():
            c["fence_" + fam] = c.get("fence_" + fam, 0) + 1
        for kind, _ in lumps.values():
            c["lump_" + kind] = c.get("lump_" + kind, 0) + 1
        c["tree"] = len(spec["parts"])
        c["small"] = len(smalls)
        c["tip"] = len(spec["tips"])
        for kind, _ in tufts.values():
            c[kind] = c.get(kind, 0) + 1
        counts[sec] = c
    return sets, keys, counts, problems


def lua(sets, keys):
    def ids(d, fmt):
        return ", ".join("[0x%03X] = %s" % (m, fmt(v)) for m, v in sorted(d.items()))

    out = ["return {", "  version = %d," % VERSION, "  layouts = {"]
    for k, sec in sorted(keys.items()):
        out.append('    ["%s"] = "%s",' % (k, sec))
    out.append("  },")
    def num(v):
        return ("%g" % v) if isinstance(v, float) else str(v)

    def tup(t):
        return "{ %s }" % ", ".join(tup(v) if isinstance(v, tuple) else num(v) for v in t)
    out.append("  families = {")
    for name, f in sorted(FAMILIES.items()):
        out.append("    %s = { ref = 0x%03X, period = %d, phase = %g, w = %d, d = %d, top = %d, foot = %d, "
                   "post = %s, cap = %s, log = %s, rails = %s }," % (
                       name, f["ref"], f["period"], f["phase"], f["w"], f["d"], f["top"], f["foot"], tup(f["post"]),
                       tup(f["cap"]), "true" if f.get("log") else "false", tup(f["rails"])))
    out.append("  },")
    out.append("  lumps = { %s }," % ", ".join("%s = %s" % (k, tup(v)) for k, v in sorted(LUMPS.items())))
    out.append("  sets = {")
    for sec, s in sorted(sets.items()):
        out.append("    %s = {" % sec)
        out.append("      groups = {")
        for name, g in sorted(s["groups"].items()):
            def row(t):
                return "{ %s }" % ", ".join("0x%03X" % m for m in t)
            out.append("        %s = { %s%sbody = %s, base = %s, ground = 0x%03X%s }," % (
                name, ("fringe = %s, " % row(g["fringe"])) if g.get("fringe") else "",
                ("tip = %s, " % row(g["tip"])) if g["tip"] else "", row(g["body"]), row(g["base"]), g["ground"],
                (", shade = %d" % g["shade"]) if g.get("shade") else ""))
        out.append("      },")
        out.append("      parts = { %s }," % ids(s["parts"], lambda v: '{ "%s", %d, %d }' % v))
        out.append("      tips = { %s }," % ids(s["tips"], lambda v: "0x%03X" % v))
        out.append("      lowers = { %s }," % ", ".join("0x%03X" % m for m in s["lowers"]))
        out.append("      smalls = { %s }," % ids(s["smalls"], lambda v: "{ 0x%03X, 0x%03X }" % v))
        out.append("      tufts = { %s }," % ids(s["tufts"], lambda v: '{ "%s", 0x%03X }' % v))
        out.append("      posts = { %s }," % ids(s["posts"], lambda v: '{ "%s", 0x%03X }' % v))
        out.append("      heads = { %s }," % ids(s["heads"], lambda v: "0x%03X" % v))
        out.append("      fences = { %s }," % ids(s["fences"], lambda v: '{ "%s", "%s", %g, 0x%03X%s%s }' % (
            v[:4] + ((", { %s }" % ", ".join("%g" % c for c in v[4])) if v[4] is not None else "",)
            + ((", twin = %g" % v[5]) if v[5] is not None else "",))))
        out.append("      lumps = { %s }," % ids(s["lumps"], lambda v: '{ "%s", 0x%03X }' % v))
        out.append("      arms = { %s }," % ids(s["arms"], lambda v: "{ %d, 0x%03X }" % v))
        out.append("      joins = { %s }," % ids(s["joins"], lambda v: '"%s"' % v))
        out.append("      floors = { %s }," % ", ".join("[0x%03X] = true" % m for m in s["floors"]))
        out.append("    },")
    out.append("  },")
    out.append("}")
    return "\n".join(out) + "\n"


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    root = args[0] if args else os.path.join(MOD, "..", "..", "..", "pokefirered")
    sets, keys, counts, problems = build(root)
    for sec, c in sorted(counts.items()):
        print("%-18s %s" % (sec, " ".join("%s=%d" % kv for kv in sorted(c.items()))))
    for p in problems:
        print("WARN", p)
    print("layouts %d" % len(keys))
    if "--check" not in sys.argv:
        open(OUT, "w").write(lua(sets, keys))
        print("wrote", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
