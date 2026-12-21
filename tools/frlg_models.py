#!/usr/bin/env python3
"""FireRed/LeafGreen building models from tools/frlg_specs."""

import argparse
import fcntl
import glob
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import e3ds_export  # noqa: E402
import e3ds_models as em  # noqa: E402
import frlg_patch  # noqa: E402

MOD = os.path.dirname(HERE)
OUT = os.path.join(MOD, "gen3", "e3ds")
LIST = os.path.join(OUT, "frlg_models.txt")
NUM_PRIMARY = frlg_patch.NUM_PRIMARY
PRIMARY_PALS = frlg_patch.PRIMARY_PALS


class Colours(dict):
    def __init__(self, *a):
        dict.__init__(self, *a)
        self.near, self.refloored = {}, 0

    def get(self, key, default=None):
        hit = dict.get(self, key)
        if hit is not None or not self:
            return hit if hit is not None else default
        if key not in self.near:
            rgb = (key >> 11 & 31, key >> 6 & 31, key >> 1 & 31)
            best = min(self, key=lambda c: sum((a - b) ** 2 for a, b in zip(rgb, (c >> 11 & 31, c >> 6 & 31, c >> 1 & 31))))
            self.near[key] = dict.__getitem__(self, best)
        self.refloored += 1
        return self.near[key]


class Pair(em.Pair):
    def __init__(self, tree, primary, secondary):
        sys.path.insert(0, os.path.join(tree, "3ds_port", "scripts"))
        import dump_region_art as dra
        dirs = [dra.tileset_dir(primary), dra.tileset_dir(secondary)]
        self.ok = all(dirs)
        self.rows, self.src_rows, self.colours = {}, {}, {}
        if not self.ok:
            return
        tiles = [open(os.path.join(d, "tiles.4bpp"), "rb").read() for d in dirs]
        pals = []
        for i in range(16):
            d = dirs[0] if i < PRIMARY_PALS else dirs[1]
            path = os.path.join(d, "palettes", "%02d.gbapal" % i)
            raw = open(path, "rb").read() if os.path.exists(path) else bytes(32)
            pals.append([raw[2 * k] | raw[2 * k + 1] << 8 for k in range(16)])
        used = set()
        for d in dirs:
            mt = open(os.path.join(d, "metatiles.bin"), "rb").read()
            for (v,) in struct.iter_unpack("<H", mt):
                used.add((v & 0x3FF, v >> 12))
        for t, p in sorted(used):
            data = tiles[0] if t < NUM_PRIMARY else tiles[1]
            local = t % NUM_PRIMARY if t < NUM_PRIMARY else t - NUM_PRIMARY
            if (local + 1) * 32 > len(data):
                continue
            for r in range(8):
                idx = []
                for byte in data[local * 32 + r * 4: local * 32 + r * 4 + 4]:
                    idx += (byte & 15, byte >> 4)
                for left in (0, 1):
                    order = idx[::-1] if left else idx
                    vals = tuple(0 if i == 0 else em.texel(pals[p][i]) for i in order)
                    self.rows.setdefault(vals, (t, p, r, left))
                    self.src_rows[(t, p, r, left)] = vals
        self.by1 = {}
        for vals, src in self.rows.items():
            for c in range(8):
                if vals[c]:
                    self.by1.setdefault(vals[c], []).append((vals, src, c))
        for p in range(16):
            for i in range(1, 16):
                self.colours.setdefault(em.texel(pals[p][i]), (p, i))
        self.colours = Colours(self.colours)


def area_names():
    return sorted(os.path.splitext(os.path.basename(p))[0]
                  for p in glob.glob(os.path.join(os.environ.get("FRLG_SPEC_DIR", frlg_patch.SPECS), "*.py"))
                  if not os.path.basename(p).startswith("_"))


def area_dir(tree, area):
    path = os.path.join(tree, "areas", area)
    os.makedirs(path, exist_ok=True)
    return path


def run_logged(cmd, cwd, env, log):
    with open(log, "w") as f:
        ok = subprocess.call(cmd, cwd=cwd, env=env, stdout=f, stderr=subprocess.STDOUT) == 0
    return ok


def shown(log):
    return "\n".join(line for line in open(log).read().splitlines()
                     if line.strip() and "allowed, but" not in line)


def export_area(tree, area, only=None, preview=False, verify=True):
    scripts = os.path.join(tree, "3ds_port", "scripts")
    d = area_dir(tree, area)
    lock = open(os.path.join(d, ".lock"), "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    env = dict(os.environ, FRLG_AREAS=area)
    gen = [sys.executable, "gen_voxel_buildings.py"]
    tmp = os.path.join(d, "buildings.tmp.bin")
    procs = []
    if verify or preview:
        cmd = gen + ["--verify", "--diagnostics", "failures"]
        if preview:
            cmd += ["--preview", os.path.join(d, "buildings"), "--cams", "game,yaw35"]
        if only:
            cmd += ["--only", only]
        log = os.path.join(d, "verify.log")
        procs.append((log, subprocess.Popen(cmd, cwd=scripts, env=env, stdout=open(log, "w"),
                                            stderr=subprocess.STDOUT)))
    log = os.path.join(d, "export.log")
    procs.append((log, subprocess.Popen(gen + ["--output", tmp], cwd=scripts, env=env,
                                        stdout=open(log, "w"), stderr=subprocess.STDOUT)))
    ok = True
    for log, p in procs:
        ok = p.wait() == 0 and ok
        print(shown(log))
    if ok and os.path.exists(tmp):
        if os.path.exists(tmp + ".cards"):
            os.replace(tmp + ".cards", os.path.join(d, "buildings.bin.cards"))
        elif os.path.exists(os.path.join(d, "buildings.bin.cards")):
            os.remove(os.path.join(d, "buildings.bin.cards"))
        os.replace(tmp, os.path.join(d, "buildings.bin"))
    return ok


def fragments(tree):
    out = {}
    for area in area_names():
        path = os.path.join(tree, "areas", area, "buildings.bin")
        if os.path.exists(path):
            out[area] = em.read_buildings(path)
    return out


def shifted_mesh(B, first, count, dy):
    table, quads, tris = em.mesh(B["verts"], first, count)
    if dy:
        q = dy * em.UV_Q
        table = [(x, y, z, u, v + q, s) for (x, y, z, u, v, s) in table]
    return em.pack_mesh(table, quads, tris)


def merge(tree, scope, report, modelled_rooms, walked=frozenset()):
    lock = open(os.path.join(tree, ".merge.lock"), "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    lays = e3ds_export.layouts(tree)
    meta = json.load(open(os.path.join(tree, "data", "layouts", "layouts.json"), encoding="utf-8"))["layouts"]
    pair_of = {i: (e.get("primary_tileset"), e.get("secondary_tileset")) for i, e in enumerate(meta, start=1)}
    frags = fragments(tree)
    by_key = {}
    for area, B in frags.items():
        for i, p in enumerate(B["pls"]):
            lay = lays.get(p[0])
            if lay:
                by_key.setdefault(lay["key"], {}).setdefault(area, []).append(i)
    first_lid = {}
    for key, per in list(by_key.items()):
        low = first_lid[key] = min(frags[a]["pls"][i][0] for a, idx in per.items() for i in idx)
        kept = {a: [i for i in idx if frags[a]["pls"][i][0] == low] for a, idx in per.items()}
        by_key[key] = {a: idx for a, idx in kept.items() if idx}
    cache = os.path.join(tree, "areas", "_merged")
    os.makedirs(cache, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    pairs, rows, held = {}, [], set()
    names = area_names()
    totals = dict(skip=0, tile=0, palette=0, missing=0, runs=0, refloored=0)
    keys = sorted(by_key, key=lambda k: first_lid[k])
    found = set()
    for key in keys:
        lid = first_lid[key]
        lay = lays[lid]
        if scope is not None and lay["name"] not in scope:
            continue
        memo = os.path.join(cache, key + ".json")
        old = json.load(open(memo)) if os.path.exists(memo) else None
        absent = sorted(set(names) - set(frags))
        if absent and (old is None or set(old.get("areas", ())) & set(absent)) and os.path.exists(
                os.path.join(OUT, key + ".models.bin")):
            print("frlg_models: %s kept as it was: no export of %s yet" % (lay["name"], ", ".join(absent)))
            held.add(key)
            continue
        pair_key = pair_of[lid]
        slices, yoff, W = [], 0, 0
        for area in sorted(by_key[key]):
            B = frags[area]
            mine = by_key[key][area]
            page_ids = {B["pms"][B["pls"][i][1]][1] for i in mine}
            assert len(page_ids) == 1, (area, lay["name"], page_ids)
            pw, ph_raw, poff = B["pages"][page_ids.pop()]
            ph = ph_raw & 0x7FFF
            slices.append((area, B, mine, pw, ph, poff, yoff))
            yoff += ph
            W = max(W, pw)
        H = yoff
        if H * em.UV_Q > 32767:
            raise SystemExit("frlg_models: %s page %dx%d is taller than a page can address" % (lay["name"], W, H))
        values = [0] * (W * H)
        taken, feet = {}, {}
        free = lay["name"] not in modelled_rooms
        models_out, masks_out, local_model, mask_local, card_out = [], [], {}, {}, []
        place_out = bytearray()
        nplace = 0
        variants, decks = [], []
        for area, B, mine, pw, ph, poff, dy in slices:
            raster = em.page_raster(B["raw"], pw, ph, poff)
            for y in range(ph):
                values[(dy + y) * W:(dy + y) * W + pw] = raster[y * pw:(y + 1) * pw]
            for i in mine:
                pl = B["pls"][i]
                mid, _, ox, oy = B["pms"][pl[1]]
                w, h = B["models"][mid][0], B["models"][mid][1]
                cells = {(pl[2] + a, pl[3] + b) for b in range(h) for a in range(w)}
                foot = (pl[2], pl[3], w, h)
                if any(foot in f for a, f in feet.items() if a != area):
                    continue
                earlier = set().union(*[c for a, c in taken.items() if a != area])
                if free and cells & earlier:
                    continue
                taken.setdefault(area, set()).update(cells)
                feet.setdefault(area, set()).add(foot)
                under = (lay["name"], pl[2], pl[3], w, h) in walked
                if under:
                    found.add((lay["name"], pl[2], pl[3], w, h))
                if (area, mid) not in local_model:
                    w, h, ground, fv, vc, hb = B["models"][mid]
                    static = 1 if vc & 0x80000000 else 0
                    vc &= 0x7FFFFFFF
                    span = B["spans"].get(mid)
                    fts = []
                    for c in range(w * h):
                        f = B["foot"][hb + c]
                        if f != em.NONE16:
                            if (area, f) not in mask_local:
                                mask_local[(area, f)] = len(masks_out)
                                masks_out.append(B["masks"][f])
                            f = mask_local[(area, f)]
                        fts.append(f)
                    flags = static | (2 if span and span[4] != span[5] else 0) | (4 if under else 0)
                    rec = bytearray(struct.pack("<BBHB", w, h, ground, flags))
                    rec += B["heights"][hb:hb + w * h] + struct.pack("<%dH" % (w * h), *fts) + B["quarters"][hb:hb + w * h]
                    if flags & 2:
                        rec += struct.pack("<bbbbhh", *span)
                    table, quads, tris, cq = em.mesh_cards(B["verts"], fv, vc, B["cards"])
                    rec += em.pack_mesh(table, quads, tris)
                    local_model[(area, mid)] = len(models_out)
                    card_out += [(len(models_out), q) for q in cq]
                    models_out.append(bytes(rec))
                cond = B["conds"].get(i, (em.NONE16, 0, 0))
                place_out += struct.pack("<HhhhhHHBB", local_model[(area, mid)], ox, oy + dy, pl[2], pl[3], pl[4],
                                         cond[0], cond[1], cond[2])
                place_out += shifted_mesh(B, pl[6], pl[5], dy)
                nplace += 1
            for v in B["variants"]:
                if pair_of.get(v[0]) == pair_key and (v[1], v[2]) not in variants:
                    variants.append((v[1], v[2]))
            for d in B["decks"]:
                if lays.get(d[0], {}).get("key") == key and d[1:6] not in decks:
                    decks.append(d[1:6])
        models = struct.pack("<H", len(models_out)) + b"".join(models_out)
        masks = struct.pack("<H", len(masks_out)) + b"".join(struct.pack("<16H", *m) for m in masks_out)
        vari = struct.pack("<H", len(variants)) + b"".join(struct.pack("<HB", *v) for v in variants)
        dk = struct.pack("<H", len(decks)) + b"".join(struct.pack("<5B", *d) for d in decks)
        head = b"SV3M" + struct.pack("<HHHH", em.FORMAT, lid, lay["w"], lay["h"])
        rest = em.section(b"MODL", models) + em.section(b"PLAC", struct.pack("<H", nplace) + bytes(place_out)) + \
            em.section(b"MASK", masks) + em.section(b"VARI", vari) + em.section(b"DECK", dk) + \
            (em.section(b"CARD", em.card_section(card_out)) if card_out else b"")
        digest = hashlib.sha1(head + struct.pack("<HH", W, H) + struct.pack("<%dH" % len(values), *values) + rest).hexdigest()
        target = os.path.join(OUT, key + ".models.bin")
        if old and old.get("digest") == digest and os.path.exists(target):
            stats = old["stats"]
            size = os.path.getsize(target)
        else:
            if pair_key not in pairs:
                pairs[pair_key] = Pair(tree, *pair_key)
            pair = pairs[pair_key]
            if not pair.ok:
                raise SystemExit("frlg_models: %s has no tileset art for %s + %s" % (lay["name"], *pair_key))
            before = pair.colours.refloored
            stats = dict(skip=0, tile=0, palette=0, missing=0, runs=0)
            page = struct.pack("<HH", W, H) + em.encode_page(values, W, H, pair, stats)
            stats["refloored"] = pair.colours.refloored - before
            blob = zlib.compress(head + em.section(b"PAGE", page) + rest, 9)
            tmp = target + ".%d.tmp" % os.getpid()
            with open(tmp, "wb") as f:
                f.write(blob)
            os.replace(tmp, target)
            size = len(blob)
            with open(memo, "w") as f:
                json.dump(dict(digest=digest, stats=stats, areas=[sl[0] for sl in slices]), f)
        for k in totals:
            totals[k] += stats.get(k, 0)
        rows.append(dict(layout=lay["name"], key=key, bytes=size, page=[W, H], placements=nplace,
                         models=len(models_out), areas=[s[0] for s in slices], **stats))
        print("%-40s %s %6d B page %dx%d placements %d tile %d pal %d refloored %d unresolved %d" % (
            lay["name"], key, size, W, H, nplace, stats["tile"], stats["palette"],
            stats.get("refloored", 0), stats["missing"]))
    lost = sorted(u for u in walked if u not in found and (scope is None or u[0] in scope)
                  and not any(lays[first_lid[k]]["name"] == u[0] for k in held))
    if lost:
        raise SystemExit("frlg_models: walk_under spec matches no placement: %s" % ", ".join(
            "%s %d,%d %dx%d" % u for u in lost))
    listed = {}
    if os.path.exists(LIST):
        for line in open(LIST):
            if line.strip():
                k, name = line.split()[:2]
                listed[k] = name
    live = {key: lays[first_lid[key]]["name"] for key in by_key}
    for k, name in list(listed.items()):
        if k not in live and k not in held and (scope is None or name in scope) and set(names) <= set(frags):
            stale = os.path.join(OUT, k + ".models.bin")
            if os.path.exists(stale):
                os.remove(stale)
            del listed[k]
    listed.update({k: v for k, v in live.items() if scope is None or v in scope or k in listed})
    tmp = LIST + ".%d.tmp" % os.getpid()
    with open(tmp, "w") as f:
        f.write("".join("%s %s\n" % (k, listed[k]) for k in sorted(listed)))
    os.replace(tmp, LIST)
    swaps = os.path.join(OUT, "frlg_swaps.txt")
    with open(swaps + ".%d.tmp" % os.getpid(), "w") as f:
        f.write("".join(line + "\n" for line in em.swaps(tree, lays)))
    os.replace(swaps + ".%d.tmp" % os.getpid(), swaps)
    layout_slots(tree)
    print("frlg_models: %d layouts, texels tile %d palette %d refloored %d unresolved %d" % (
        len(rows), totals["tile"], totals["palette"], totals["refloored"], totals["missing"]))
    if report:
        with open(report, "w") as f:
            f.write(json.dumps(dict(totals=totals, layouts=rows), indent=1) + "\n")
    return totals


def layout_slots(tree, out=None):
    # data/maps/map_groups.json:1
    root = os.path.join(tree, "data", "maps")
    meta = json.load(open(os.path.join(tree, "data", "layouts", "layouts.json"), encoding="utf-8"))["layouts"]
    lid = {e["id"]: i for i, e in enumerate(meta, start=1) if "id" in e}
    groups = json.load(open(os.path.join(root, "map_groups.json"), encoding="utf-8"))
    first = {}
    for g, group in enumerate(groups["group_order"]):
        for n, name in enumerate(groups[group]):
            m = json.load(open(os.path.join(root, name, "map.json"), encoding="utf-8"))
            k = lid.get(m.get("layout"))
            if k is not None and k not in first:
                first[k] = "%d_%d" % (g, n)
    path = out or os.path.join(OUT, "frlg_layout_slots.txt")
    with open(path + ".%d.tmp" % os.getpid(), "w") as f:
        f.write("".join("%d %s\n" % (k, first[k]) for k in sorted(first)))
    os.replace(path + ".%d.tmp" % os.getpid(), path)
    return first


def touched(tree, area):
    lays = e3ds_export.layouts(tree)
    path = os.path.join(tree, "areas", area, "buildings.bin")
    if not os.path.exists(path):
        return set()
    B = em.read_buildings(path)
    return {lays[p[0]]["name"] for p in B["pls"] if p[0] in lays}


def modelled(tree):
    os.environ.pop("FRLG_AREAS", None)
    sys.path.insert(0, os.path.join(tree, "3ds_port", "scripts"))
    import voxel_building_specs as specs
    return {s["interior"]["layout"] for s in specs.SPECS if "interior" in s}


def walked_under(tree):
    modelled(tree)
    import voxel_building_specs as specs
    return {(s["layout"],) + tuple(s["rect"]) for s in specs.SPECS if s.get("walk_under")}


def engine_ids(repo):
    text = open(os.path.join(repo, "src", "import", "gba", "versions_frlg.lua"), encoding="utf-8").read()
    block = text[text.index("Versions.PRET_TO_FR = {"):]
    hand = dict(re.findall(r'(\w+) = "(\w+)"', block[:block.index("\n}")]))

    # src/import/gba/map_catalog.lua:29
    def convert(pret):
        if pret in hand:
            return hand[pret]
        s = re.sub(r"Route(\d+)", r"Route_\1", pret)
        s = re.sub(r"([a-z])([A-Z])", r"\1_\2", s)
        return "FR_" + re.sub("_+", "_", s.replace("-", "_").upper())
    return convert


def stops(tree, area, only):
    os.environ["FRLG_AREAS"] = area
    sys.path.insert(0, os.path.join(tree, "3ds_port", "scripts"))
    import voxel_building_specs as specs
    engine = engine_ids(os.path.abspath(os.path.join(MOD, "..", "..")))
    root = os.path.join(tree, "data", "maps")
    groups = json.load(open(os.path.join(root, "map_groups.json"), encoding="utf-8"))
    by_layout, by_const, warps = {}, {}, {}
    for group in groups["group_order"]:
        for name in groups[group]:
            m = json.load(open(os.path.join(root, name, "map.json"), encoding="utf-8"))
            by_layout.setdefault(m["layout"], name)
            by_const[m["id"]] = name
            warps[name] = m.get("warp_events") or []
    lays = json.load(open(os.path.join(tree, "data", "layouts", "layouts.json"), encoding="utf-8"))["layouts"]
    heights = {e["id"]: e.get("height", 0) for e in lays if "id" in e}
    out, bad = [], []
    for spec in specs.SPECS:
        if only and not spec["name"].startswith(only):
            continue
        if spec.get("components"):
            continue
        stop = spec.get("stop")
        if isinstance(stop, str):
            mid, x, y = stop.split(":")[:3]
            stop = (mid, int(x), int(y))
        if stop and not stop[0]:
            stop = None
        if stop is None and spec.get("interior"):
            name = by_layout.get(spec["interior"]["layout"])
            door = (warps.get(name) or [None])[0]
            tall = heights.get(spec["interior"]["layout"], 0)
            stop = door and (name, door["x"], door["y"] + (-1 if door["y"] * 2 >= tall else 1))
        elif stop is None and spec.get("rect") and spec.get("layout"):
            x, y, w, h = spec["rect"]
            stop = (by_layout.get(spec["layout"]), x + w // 2, y + h + 1)
        if not stop or not stop[0]:
            bad.append(spec["name"])
            continue
        mid = stop[0]
        if mid.startswith("MAP_"):
            mid = by_const.get(mid, mid)
        if not re.match(r"(FR|LG|SEVII)_", mid):
            mid = engine(mid)
        out.append("%s:%d:%d:%s" % (mid, stop[1], stop[2], "".join(c for c in spec["name"] if c.isalnum())))
    if bad:
        raise SystemExit("frlg_models: no driver stop for %s (give the spec stop=(map, x, y))" % ", ".join(bad))
    return ",".join(out)


def main():
    global OUT, LIST
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default=None)
    ap.add_argument("--area", default=None)
    ap.add_argument("--preview", action="store_true")
    ap.add_argument("--no-verify", action="store_true")
    ap.add_argument("--report", default=None)
    ap.add_argument("--tree", default=frlg_patch.TREE)
    ap.add_argument("--stops", action="store_true")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--out", default=None)
    args = ap.parse_args()
    args.out = args.out or OUT
    OUT, LIST = args.out, os.path.join(args.out, "frlg_models.txt")
    tree = frlg_patch.build(args.tree, frlg_patch.E3DS, frlg_patch.DECOMP)
    if args.stops:
        print(stops(tree, args.area or "", args.only))
        return 0
    names = area_names()
    failed = []
    verify = not args.no_verify
    from concurrent.futures import ThreadPoolExecutor
    if args.area:
        if args.area not in names:
            raise SystemExit("frlg_models: no area %s in %s" % (args.area, frlg_patch.SPECS))
        before = touched(tree, args.area)
        boot = [a for a in names if a != args.area
                and not os.path.exists(os.path.join(tree, "areas", a, "buildings.bin"))]
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            for a, ok in zip(boot, pool.map(lambda a: export_area(tree, a, verify=False), boot)):
                if not ok:
                    print("frlg_models: export of %s failed (see %s); its layouts keep their files" % (
                        a, area_dir(tree, a)))
        if not export_area(tree, args.area, args.only, args.preview, verify):
            print("frlg_models: generator failed (see %s)" % area_dir(tree, args.area))
            return 1
        scope = before | touched(tree, args.area)
    else:
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            oks = list(pool.map(lambda a: export_area(tree, a, None, args.preview, verify), names))
        failed = [a for a, ok in zip(names, oks) if not ok]
        if failed:
            print("frlg_models: generator failed for %s" % ", ".join(failed))
        scope = None
    totals = merge(tree, scope, args.report, modelled(tree), walked_under(tree))
    return 1 if totals["missing"] or (not args.area and failed) else 0


if __name__ == "__main__":
    sys.exit(main())
