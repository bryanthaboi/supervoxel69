#!/usr/bin/env python3
"""Split Emerald 3DS voxel decision data into one file per layout.

Input: an Emerald 3DS tree (pokeemerald + its patches + 3ds_port) where the
voxel generators have already written 3ds_port/romfs/voxel/*.bin. Output:
gen3/e3ds/<key>.bin, zlib, one per layout the data covers. The key is the md5
of "W,H|" followed by the layout's metatile ids as little endian u16, so any
game whose layout draws the same metatiles reads the same file.

Only decision data is copied: heights, cut masks, tables, roles, sign kinds,
building geometry and texel references. No tile, palette or texel value.

    python3 tools/e3ds_export.py TREE OUT_DIR
"""

import hashlib
import json
import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
FORMAT = 1


def u16(b, o):
    return struct.unpack_from("<H", b, o)[0]


def u32(b, o):
    return struct.unpack_from("<I", b, o)[0]


def layouts(tree):
    path = os.path.join(tree, "data", "layouts", "layouts.json")
    out = {}
    for index, entry in enumerate(json.load(open(path, encoding="utf-8"))["layouts"], start=1):
        blockdata = os.path.join(tree, entry.get("blockdata_filepath", ""))
        if "blockdata_filepath" not in entry or not os.path.exists(blockdata):
            continue
        raw = open(blockdata, "rb").read()
        w, h = entry["width"], entry["height"]
        blocks = struct.unpack("<%dH" % (w * h), raw[:w * h * 2])
        mids = struct.pack("<%dH" % (w * h), *[b & 0x3FF for b in blocks])
        key = hashlib.md5(("%d,%d|" % (w, h)).encode() + mids).hexdigest()
        out[index] = dict(id=index, name=entry["id"], w=w, h=h, key=key)
    return out


def relief(path):
    b = open(path, "rb").read()
    assert b[:4] == b"VXL4" and b[-4:] == b"CUTS"
    n = u16(b, 4)
    rows = {}
    for k in range(n):
        row = b[8 + 14 * k: 22 + 14 * k]
        lid, cells, w, h, off, base = struct.unpack("<HHHHIh", row)
        stride = 52 if w & 0x4000 else 27
        rows[lid] = (row, b[off: off + cells * stride])
    at = u32(b, len(b) - 8)
    nv, nc = u16(b, at), u16(b, at + 2)
    variants = [b[at + 4 + 36 * k: at + 40 + 36 * k] for k in range(nv)]
    o = at + 4 + 36 * nv
    cuts = {}
    for c in range(nc):
        rec = b[o + 14 * c: o + 14 * c + 14]
        cuts.setdefault(u16(rec, 0), []).append(rec)
    o += 14 * nc
    sizes = {b"EDGE": 18, b"UNDR": 58, b"OPEN": 2, b"UPRT": 4, b"STEP": 6}
    tables = {}
    while o + 8 <= len(b) - 8 and b[o:o + 4] in sizes:
        tag = b[o:o + 4]
        count = u16(b, o + 4)
        size = sizes[tag]
        for k in range(count):
            rec = b[o + 8 + size * k: o + 8 + size * (k + 1)]
            tables.setdefault(tag, {}).setdefault(u16(rec, 0), []).append(rec)
        o += 8 + size * count
    return rows, variants, cuts, tables


def regions(path):
    b = open(path, "rb").read()
    out = {}
    if b[:4] != b"VXR5":
        raise SystemExit("regions.bin: unknown format %r" % b[:4])
    n = u16(b, 4)
    for k in range(n):
        lid, w, h, pad, off = struct.unpack_from("<HHHHI", b, 8 + 12 * k)
        out[lid] = b[off: off + w * h]
    return out


def signs(path, tree, roles):
    """SGN2: u16 layout, x, y, flags, head ground, ground. Flags: 1 drawn as a
    post (its upper layer alone), 2 has a head in the cell north, 4 an event
    board, 8 << k the k-th neighbour of voxel_sign_mask.ground_colours is a
    clean ground sample. The masks themselves are rebuilt on device from the player's tiles."""
    b = open(path, "rb").read()
    assert b[:4] == b"VXS3"
    sys.path.insert(0, os.path.join(tree, "3ds_port", "scripts"))
    import voxel_cells
    entries = json.load(open(os.path.join(tree, "data", "layouts", "layouts.json"), encoding="utf-8"))["layouts"]
    events = voxel_cells.MapEvents()
    made = {}
    n = u16(b, 4)
    out = {}
    for k in range(n):
        rec = b[8 + 74 * k: 8 + 74 * (k + 1)]
        lid, x, y = struct.unpack_from("<HHH", rec, 0)
        head = struct.unpack_from("<16H", rec, 38)
        head_ground, ground = struct.unpack_from("<HH", rec, 70)
        if lid not in made:
            made[lid] = voxel_cells.Layout(entries[lid - 1], events)
        lay = made[lid]
        role = roles[lid][y * lay.w + x] if lid in roles else 0
        flags = 4 if role != 10 else (1 if lay.draws_post_sign(lay.metatile(x, y)) else 0)
        if any(head):
            flags |= 2
        if flags & 5 == 0:
            pair = voxel_cells.pair_for(lay.primary, lay.secondary)
            for bit, (dx, dy) in enumerate(((-1, 0), (1, 0), (0, 1), (-1, 1), (1, 1))):
                nx, ny = x + dx, y + dy
                if not (lay.off_map(nx, ny) or lay.blocked(nx, ny)
                        or pair.layer_pixels(lay.metatile(nx, ny), 1)):
                    flags |= 8 << bit
        out.setdefault(lid, []).append(struct.pack("<HHHHHH", lid, x, y, flags, head_ground, ground))
    return out


def section(tag, payload):
    return tag + struct.pack("<I", len(payload)) + payload


def table(recs):
    return struct.pack("<HH", len(recs), 0) + b"".join(recs)


def strip_lid(parts):
    return b"".join(p[:8] + p[10:] if p[:4] == b"RELF" else p for p in parts)


def map_layouts(tree):
    out = {}
    root = os.path.join(tree, "data", "maps")
    for name in os.listdir(root):
        path = os.path.join(root, name, "map.json")
        if os.path.exists(path):
            m = json.load(open(path, encoding="utf-8"))
            if m.get("id", "").startswith("MAP_") and m.get("layout"):
                out[m["id"][4:]] = m["layout"]
    return out


def main():
    tree, out_dir = sys.argv[1], sys.argv[2]
    voxel = os.path.join(tree, "3ds_port", "romfs", "voxel")
    lays = layouts(tree)
    rows, variants, cuts, tables = relief(os.path.join(voxel, "relief.bin"))
    roles = regions(os.path.join(voxel, "regions.bin"))
    sign = signs(os.path.join(voxel, "signposts.bin"), tree, roles)
    extra = {}
    try:
        import e3ds_buildings
        extra = e3ds_buildings.export(tree, lays)
    except ImportError:
        pass
    os.makedirs(out_dir, exist_ok=True)
    for name in os.listdir(out_dir):
        if len(name) == 36 and name.endswith(".bin") and all(c in "0123456789abcdef" for c in name[:32]):
            os.remove(os.path.join(out_dir, name))
    written, total, seen, seen_parts, alts = 0, 0, {}, {}, {}
    for lid, lay in sorted(lays.items()):
        parts = []
        if lid in rows:
            parts.append(section(b"RELF", rows[lid][0] + rows[lid][1]))
        mine = cuts.get(lid, [])
        if mine:
            local, recs = {}, []
            for rec in mine:
                v = u16(rec, 4)
                if v < len(variants):
                    v = local.setdefault(v, len(local))
                recs.append(rec[:4] + struct.pack("<H", v) + rec[6:])
            used = [None] * len(local)
            for g, k in local.items():
                used[k] = variants[g]
            parts.append(section(b"CUTS", struct.pack("<HH", len(used), len(recs)) + b"".join(used) + b"".join(recs)))
        for tag in (b"EDGE", b"UNDR", b"OPEN", b"UPRT", b"STEP"):
            recs = tables.get(tag, {}).get(lid)
            if recs:
                parts.append(section(tag, table(recs)))
        if lid in roles and (parts or lid in sign or lid in extra):
            parts.append(section(b"ROLE", roles[lid]))
        if lid in sign:
            parts.append(section(b"SGN2", table(sign[lid])))
        if lid in extra:
            parts.extend(section(tag, payload) for tag, payload in extra[lid])
        if not parts:
            continue
        key = lay["key"]
        if key in seen:
            if strip_lid(parts) == seen_parts[key]:
                continue
            key = hashlib.md5((key + "|" + lay["name"]).encode()).hexdigest()
            alts[lay["name"]] = key
        seen[key] = lid
        seen_parts[key] = strip_lid(parts)
        head = b"SV3E" + struct.pack("<HHHH", FORMAT, lid, lay["w"], lay["h"])
        blob = zlib.compress(head + b"".join(parts), 9)
        open(os.path.join(out_dir, key + ".bin"), "wb").write(blob)
        written += 1
        total += len(blob)
    index = {lay["name"]: lay["key"] for lay in lays.values() if lay["key"] in seen}
    open(os.path.join(HERE, "e3ds_layouts.json"), "w").write(json.dumps(index, indent=1, sort_keys=True) + "\n")
    with open(os.path.join(out_dir, "variants.txt"), "w") as f:
        for map_name, layout in sorted(map_layouts(tree).items()):
            if layout in alts:
                f.write("%s %s\n" % (map_name, alts[layout]))
    print("e3ds_export: %d layouts, %.1f KiB" % (written, total / 1024.0))


if __name__ == "__main__":
    main()
