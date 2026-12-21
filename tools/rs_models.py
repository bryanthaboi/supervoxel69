#!/usr/bin/env python3

import argparse
import json
import os
import re
import struct
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import e3ds_models as em  # noqa: E402
import e3ds_rs_alias  # noqa: E402
import frlg_models  # noqa: E402
import frlg_patch  # noqa: E402

REPO = frlg_patch.REPO
TREE = os.path.join(REPO, ".bazinga", "voxel", "rs_tree")
E3DS = frlg_patch.E3DS
DECOMP = os.path.abspath(os.path.join(REPO, "..", "pokeruby"))
SPECS = os.path.join(HERE, "rs_specs")


def rs_layouts(decomp):
    return {"%s_Layout" % r["name"]: r for r in e3ds_rs_alias.rs_layouts(decomp)}


def layouts(e3ds, decomp, tree):
    base = os.path.join(e3ds, "data", "layouts")
    for name in sorted(os.listdir(base)):
        if os.path.isdir(os.path.join(base, name)):
            frlg_patch.link(os.path.join(base, name), os.path.join(tree, "data", "layouts", name))
    rs = rs_layouts(decomp)
    doc = json.load(open(os.path.join(base, "layouts.json"), encoding="utf-8"))
    doc["layouts"] = [e for e in doc["layouts"] if e.get("name") in rs]
    for e in doc["layouts"]:
        r = rs[e["name"]]
        rel = os.path.join("rs_layouts", r["name"])
        frlg_patch.link(os.path.join(decomp, "data", "layouts", r["name"], "map.bin"),
                        os.path.join(tree, rel, "map.bin"))
        frlg_patch.link(os.path.join(decomp, "data", "layouts", r["name"], "border.bin"),
                        os.path.join(tree, rel, "border.bin"))
        e.update(width=r["w"], height=r["h"], primary_tileset=r["prim"], secondary_tileset=r["sec"],
                 blockdata_filepath=os.path.join(rel, "map.bin"), border_filepath=os.path.join(rel, "border.bin"))
    frlg_patch.write(os.path.join(tree, "data", "layouts", "layouts.json"), json.dumps(doc, indent=2) + "\n")


def tilesets(e3ds, decomp, tree):
    base = os.path.join(e3ds, "data", "tilesets")
    for name in os.listdir(base):
        if name not in ("primary", "secondary"):
            frlg_patch.link(os.path.join(base, name), os.path.join(tree, "data", "tilesets", name))
    for kind in ("primary", "secondary"):
        names = set(os.listdir(os.path.join(base, kind)))
        own = os.path.join(decomp, "data", "tilesets", kind)
        names |= set(os.listdir(own))
        for name in sorted(names):
            src = os.path.join(own, name)
            if not os.path.isdir(src):
                src = os.path.join(base, kind, name)
            frlg_patch.link(src, os.path.join(tree, "data", "tilesets", kind, name))


OWN = ("src/data/tilesets/metatiles.h", "src/data/tilesets/headers.h", "data/layouts", "data/tilesets",
       "3ds_port/scripts", "3ds_port/build", "3ds_port/romfs", "3ds_port/assets/voxel/relief_fixes.json",
       "3ds_port/assets/voxel/interior_lint_allow.toml")


def mirror(src, dst, rel=""):
    if os.path.islink(dst):
        os.unlink(dst)
    os.makedirs(dst, exist_ok=True)
    for name in sorted(os.listdir(src)):
        path = rel + name
        if name == ".git" or path in OWN:
            continue
        if any(o.startswith(path + "/") for o in OWN):
            mirror(os.path.join(src, name), os.path.join(dst, name), path + "/")
        else:
            frlg_patch.link(os.path.join(src, name), os.path.join(dst, name))


def headers(decomp, tree):
    # data/tilesets/headers.inc:1
    text = open(os.path.join(decomp, "data", "tilesets", "metatiles.inc"), encoding="utf-8").read()
    rows = ['const u16 %s[] = INCBIN_U16("%s");' % m
            for m in re.findall(r'(gMeta\w+)::[^\n]*\n\s*\.incbin "([^"]+)"', text)]
    frlg_patch.write(os.path.join(tree, "src", "data", "tilesets", "metatiles.h"), "\n".join(rows) + "\n")
    text = open(os.path.join(decomp, "data", "tilesets", "headers.inc"), encoding="utf-8").read()
    rows = []
    for name, body in re.findall(r"(gTileset_\w+)::(.*?)(?=gTileset_\w+::|\Z)", text, re.S):
        syms = re.findall(r"\.4byte (gTilesetTiles_\w+|gTilesetPalettes_\w+|gMetatiles_\w+|gMetatileAttributes_\w+)", body)
        fields = dict(zip(("tiles", "palettes", "metatiles", "metatileAttributes"), syms))
        rows.append("const struct Tileset %s =\n{\n%s};\n" % (
            name, "".join("    .%s = %s,\n" % kv for kv in fields.items())))
    frlg_patch.write(os.path.join(tree, "src", "data", "tilesets", "headers.h"), "\n".join(rows))


def build(tree=TREE, e3ds=E3DS, decomp=DECOMP):
    tree, e3ds, decomp = os.path.abspath(tree), os.path.abspath(e3ds), os.path.abspath(decomp)
    mirror(e3ds, tree)
    headers(decomp, tree)
    layouts(e3ds, decomp, tree)
    tilesets(e3ds, decomp, tree)
    port = os.path.join(e3ds, "3ds_port")
    src = os.path.join(port, "scripts")
    dst = os.path.join(tree, "3ds_port", "scripts")
    for path in sorted(os.listdir(src)):
        if not path.endswith(".py"):
            continue
        if path == "voxel_building_specs.py":
            text = open(os.path.join(src, path), encoding="utf-8").read()
            frlg_patch.write(os.path.join(dst, "voxel_building_specs_hoenn.py"),
                             text[:text.index("\nSPECS = [\n") + 1])
            continue
        edits = frlg_patch.CARD_PATCHES + em.UNDER_PATCHES if path == "gen_voxel_buildings.py" else []
        frlg_patch.patch_file(os.path.join(src, path), os.path.join(dst, path), edits)
    frlg_patch.write(os.path.join(dst, "voxel_building_specs.py"), frlg_patch.SPEC_LOADER % SPECS)
    assets = os.path.join(tree, "3ds_port", "assets", "voxel")
    frlg_patch.write(os.path.join(assets, "relief_fixes.json"), json.dumps({"furniture": {}, "layouts": {}}) + "\n")
    frlg_patch.write(os.path.join(assets, "interior_lint_allow.toml"), "")
    for d in ("build/buildings", "romfs/voxel"):
        os.makedirs(os.path.join(tree, "3ds_port", d), exist_ok=True)
    return tree


def output(tree=TREE):
    return os.path.join(tree, "3ds_port", "romfs", "voxel", "buildings.bin")


def generate(tree=TREE, only=None, preview=None, verify=False, log=None):
    env = dict(os.environ, FRLG_SPEC_DIR=SPECS)
    env.pop("FRLG_AREAS", None)
    cmd = [sys.executable, "gen_voxel_buildings.py"]
    if verify or preview:
        cmd += ["--verify", "--diagnostics", "failures"]
        if preview:
            cmd += ["--preview", preview, "--cams", "game,yaw35,left,right,high"]
    else:
        cmd += ["--output", output(tree)]
    if only:
        cmd += ["--only", only]
    out = open(log, "w") if log else None
    ok = subprocess.call(cmd, cwd=os.path.join(tree, "3ds_port", "scripts"), env=env,
                         stdout=out, stderr=subprocess.STDOUT if out else None) == 0
    if out:
        out.close()
    return ok


def fragments(tree=TREE):
    import e3ds_export
    path = output(tree)
    if not os.path.exists(path):
        return None, {}
    B = em.read_buildings(path)
    lays = e3ds_export.layouts(tree)
    by_key = {}
    for i, pl in enumerate(B["pls"]):
        lay = lays.get(pl[0])
        if lay:
            by_key.setdefault(lay["key"], []).append(i)
    return B, by_key


def skip_rows(w, h):
    return b"".join(b"\x00" + em.varint(w) for _ in range(h))


def widen(prog, w, h, W):
    if W == w:
        return prog
    rows = [[] for _ in range(h)]
    o = 0
    for y in range(h):
        x = 0
        while x < w:
            start = o
            op = prog[o]
            if op == 0 or op == 3:
                n, o = e3ds_rs_alias.varint(prog, o + 1)
            elif op == 1:
                n, o = (prog[o + 1] & 7) + 1, o + 6
            else:
                n, o = e3ds_rs_alias.varint(prog, o + 3)
            rows[y].append(prog[start:o])
            x += n
        assert x == w, (x, w)
        rows[y].append(b"\x00" + em.varint(W - w))
    assert o == len(prog)
    return b"".join(b"".join(r) for r in rows)


def stack(blob, rspage, B, mine, pair):
    ew, eh, em_prog = e3ds_rs_alias.page_of(blob)
    rw, rh, rs_prog = e3ds_rs_alias.page_of(rspage)
    assert (ew, eh) == (rw, rh)
    page_ids = {B["pms"][B["pls"][i][1]][1] for i in mine}
    assert len(page_ids) == 1, page_ids
    pw, ph, poff = B["pages"][page_ids.pop()]
    ph &= 0x7FFF
    W, H = max(ew, pw), eh + ph
    if H * em.UV_Q > 32767:
        raise SystemExit("rs_models: page %dx%d is taller than a page can address" % (W, H))
    values = em.page_raster(B["raw"], pw, ph, poff)
    values = [v for y in range(ph) for v in values[y * pw:(y + 1) * pw] + [0] * (W - pw)]
    stats = dict(skip=0, tile=0, palette=0, missing=0, runs=0)
    own = em.encode_page(values, W, ph, pair, stats)
    if stats["missing"]:
        read = em.foreign_floor(B, mine, stats["missing_at"])
        if read:
            raise SystemExit("rs_models: page texels %s resolve in no Ruby/Sapphire tile" % sorted(read)[:8])
        for x, y in stats.pop("missing_at"):
            values[y * W + x] = 0
        stats = dict(skip=0, tile=0, palette=0, missing=0, runs=0)
        own = em.encode_page(values, W, ph, pair, stats)
        assert not stats["missing"]
    em_page = struct.pack("<HH", W, H) + widen(em_prog, ew, eh, W) + skip_rows(W, ph)
    rs_page = struct.pack("<HH", W, H) + widen(rs_prog, ew, eh, W) + own

    secs, o = {}, 12
    while o + 8 <= len(blob):
        secs[blob[o:o + 4]] = blob[o + 8:o + 8 + struct.unpack_from("<I", blob, o + 4)[0]]
        o += 8 + struct.unpack_from("<I", blob, o + 4)[0]
    nmodels = struct.unpack_from("<H", secs[b"MODL"], 0)[0]
    nmasks = struct.unpack_from("<H", secs[b"MASK"], 0)[0]
    models, masks, place, cards = bytearray(), [], bytearray(), []
    local_model, local_mask = {}, {}
    for i in mine:
        pl = B["pls"][i]
        mid, _, ox, oy = B["pms"][pl[1]]
        if mid not in local_model:
            w, h, ground, fv, vc, hb = B["models"][mid]
            static = 1 if vc & 0x80000000 else 0
            vc &= 0x7FFFFFFF
            span = B["spans"].get(mid)
            fts = []
            for c in range(w * h):
                f = B["foot"][hb + c]
                if f != em.NONE16:
                    if f not in local_mask:
                        local_mask[f] = nmasks + len(masks)
                        masks.append(B["masks"][f])
                    f = local_mask[f]
                fts.append(f)
            flags = static | (2 if span and span[4] != span[5] else 0)
            rec = bytearray(struct.pack("<BBHB", w, h, ground, flags))
            rec += B["heights"][hb:hb + w * h] + struct.pack("<%dH" % (w * h), *fts) + B["quarters"][hb:hb + w * h]
            if flags & 2:
                rec += struct.pack("<bbbbhh", *span)
            table, quads, tris, cq = em.mesh_cards(B["verts"], fv, vc, B["cards"])
            rec += em.pack_mesh(table, quads, tris)
            local_model[mid] = nmodels + len(local_model)
            cards += [(local_model[mid], q) for q in cq]
            models += rec
        cond = B["conds"].get(i, (em.NONE16, 0, 0))
        place += struct.pack("<HhhhhHHBB", local_model[mid], ox, oy + eh, pl[2], pl[3], pl[4], *cond)
        place += frlg_models.shifted_mesh(B, pl[6], pl[5], eh)
    nplace = struct.unpack_from("<H", secs[b"PLAC"], 0)[0]
    secs[b"PAGE"] = em_page
    secs[b"MODL"] = struct.pack("<H", nmodels + len(local_model)) + secs[b"MODL"][2:] + bytes(models)
    secs[b"PLAC"] = struct.pack("<H", nplace + len(mine)) + secs[b"PLAC"][2:] + bytes(place)
    secs[b"MASK"] = struct.pack("<H", nmasks + len(masks)) + secs[b"MASK"][2:] + \
        b"".join(struct.pack("<16H", *m) for m in masks)
    if cards:
        old = secs.get(b"CARD", struct.pack("<H", 0))
        n = struct.unpack_from("<H", old, 0)[0]
        secs[b"CARD"] = struct.pack("<H", n + len(cards)) + old[2:] + \
            b"".join(struct.pack("<HH", m, q) for m, q in cards)
    order = [b"PAGE", b"MODL", b"PLAC", b"MASK", b"VARI", b"DECK", b"ANIM", b"CARD"]
    body = blob[:12] + b"".join(em.section(t, secs[t]) for t in order if t in secs)
    return body, blob[:12] + em.section(b"PAGE", rs_page), stats


def own(e3ds=E3DS, decomp=DECOMP, tree=TREE):
    build(tree, e3ds, decomp)
    log = os.path.join(tree, "generate.log")
    if not generate(tree, log=log):
        raise SystemExit("rs_models: the generator failed, see %s" % log)
    return fragments(tree)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default=None)
    ap.add_argument("--preview", default=None)
    ap.add_argument("--verify", action="store_true")
    ap.add_argument("--tree", default=TREE)
    args = ap.parse_args()
    if not os.path.isfile(os.path.join(DECOMP, "data", "layouts", "layouts.inc")):
        sys.exit("rs_models: no pokeruby at %s" % DECOMP)
    tree = build(args.tree)
    if args.verify or args.preview:
        return 0 if generate(tree, args.only, args.preview, True) else 1
    if not generate(tree):
        return 1
    B, by_key = fragments(tree)
    for key, mine in sorted(by_key.items()):
        print("rs_models: %s %d placements" % (key, len(mine)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
