import ast
import glob
import json
import os
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SPECS = os.path.join(HERE, "..", "tools", "frlg_specs")
DECOMP = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", "pokefirered"))
LAYOUTS = os.path.join(DECOMP, "data", "layouts", "layouts.json")
HEADERS = os.path.join(DECOMP, "src", "data", "tilesets", "headers.h")
METATILES = os.path.join(DECOMP, "src", "data", "tilesets", "metatiles.h")
PRIMARY = 640

if not (os.path.exists(LAYOUTS) and os.path.exists(HEADERS) and os.path.exists(METATILES)):
    print("[skip] frlg spec metatiles: no ../pokefirered checkout")
    sys.exit(0)

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


def tileset_sizes():
    bins = {}
    for name, path in re.findall(r"const u16 (gMetatiles_\w+)\[\] = INCBIN_U16\(\"([^\"]+)\"\)", open(METATILES).read()):
        bins[name] = os.path.getsize(os.path.join(DECOMP, path)) // 16
    sizes = {}
    for ts, body in re.findall(r"const struct Tileset (gTileset_\w+) =\s*\{(.*?)\};", open(HEADERS).read(), re.S):
        m = re.search(r"\.metatiles = (gMetatiles_\w+)", body)
        if m and m.group(1) in bins:
            sizes[ts] = bins[m.group(1)]
    return sizes


SIZES = tileset_sizes()
LAYOUT = {l["id"]: l for l in json.load(open(LAYOUTS))["layouts"] if l and "primary_tileset" in l}


def fault(mid, layout):
    if layout.startswith("gTileset_"):
        n = SIZES.get(layout)
        if n is None:
            return "unknown tileset"
        return None if mid < PRIMARY + n else "past secondary %s (%d metatiles)" % (layout, n)
    lay = LAYOUT.get(layout)
    if lay is None:
        return "unknown layout"
    if mid < PRIMARY:
        n = SIZES.get(lay["primary_tileset"])
        return None if n is not None and mid < n else "past primary %s (%s)" % (lay["primary_tileset"], n)
    n = SIZES.get(lay["secondary_tileset"])
    if n is None:
        return "no secondary tileset size for %s" % lay["secondary_tileset"]
    return None if mid - PRIMARY < n else "past secondary %s (%d metatiles)" % (lay["secondary_tileset"], n)


BIT = (ast.BitAnd, ast.BitOr, ast.BitXor, ast.LShift, ast.RShift)


def literal_ids(src, tree):
    lines = src.splitlines()
    out = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Constant) and type(node.value) is int:
            text = lines[node.lineno - 1][node.col_offset:node.end_col_offset]
            if text.lower().startswith("0x"):
                out.append(node)
    return out


def parents_of(tree):
    up = {}
    for node in ast.walk(tree):
        for child in ast.iter_child_nodes(node):
            up[child] = node
    return up


def layout_patterns(node, strings):
    found = set()
    for sub in ast.walk(node):
        if isinstance(sub, ast.Constant) and isinstance(sub.value, str) and sub.value.startswith(("LAYOUT_", "gTileset_")):
            found.add(sub.value)
        elif isinstance(sub, ast.Name) and sub.id in strings:
            found.add(strings[sub.id])
    return found


def expand(patterns):
    out = set()
    for p in patterns:
        if p.startswith("LAYOUT_") and p.endswith("_") and p not in LAYOUT:
            out |= {k for k in LAYOUT if k.startswith(p)}
        elif "%" in p:
            rx = re.compile("^" + re.escape(p).replace("%s", r"\w+").replace("%d", r"\d+") + "$")
            out |= {k for k in LAYOUT if rx.match(k)}
        else:
            out.add(p)
    return out


def spec_ids(path):
    src = open(path).read()
    tree = ast.parse(src)
    up = parents_of(tree)
    strings = {}
    for node in tree.body:
        if isinstance(node, ast.Assign):
            for t in node.targets:
                if isinstance(t, ast.Name) and isinstance(node.value, ast.Constant) and isinstance(node.value.value, str):
                    strings[t.id] = node.value.value

    uses = {}
    for node in ast.walk(tree):
        if isinstance(node, ast.Name) and isinstance(node.ctx, ast.Load):
            uses.setdefault(node.id, []).append(node)

    def resolve(node, depth=0):
        if depth > 8:
            return set()
        cur = up.get(node)
        while cur is not None and not isinstance(cur, ast.Module):
            if isinstance(cur, ast.FunctionDef):
                found = layout_patterns(cur, strings)
                if found:
                    return expand(found)
                out = set()
                for use in uses.get(cur.name, []):
                    out |= resolve(use, depth + 1)
                return out
            if isinstance(cur, ast.Assign) and up.get(cur) is tree:
                names = []
                for t in cur.targets:
                    if isinstance(t, ast.Name):
                        names.append(t.id)
                    elif isinstance(t, ast.Tuple) and isinstance(cur.value, ast.Tuple):
                        for el, val in zip(t.elts, cur.value.elts):
                            if isinstance(el, ast.Name) and any(n is node for n in ast.walk(val)):
                                names.append(el.id)
                out = set()
                for name in names:
                    for use in uses.get(name, []):
                        out |= resolve(use, depth + 1)
                return out
            found = layout_patterns(cur, strings)
            if found:
                return expand(found)
            cur = up.get(cur)
        return set()

    pairs = []
    for node in literal_ids(src, tree):
        parent = up.get(node)
        if isinstance(parent, ast.BinOp) and isinstance(parent.op, BIT):
            continue
        if isinstance(parent, ast.UnaryOp) and isinstance(parent.op, ast.Invert):
            continue
        layouts = resolve(node)
        pairs.append((node.value, node.lineno, tuple(sorted(layouts))))
    return pairs


check(len(SIZES) > 60 and SIZES.get("gTileset_General") == PRIMARY, "pret FRLG tileset sizes load")
check(fault(0x296, "LAYOUT_PALLET_TOWN") is None, "Pallet's ground 0x296 is a Pallet Town metatile")
check(fault(PRIMARY + SIZES["gTileset_PalletTown"], "LAYOUT_PALLET_TOWN") is not None,
      "an id one past the Pallet Town secondary tileset is caught")

with tempfile.TemporaryDirectory() as tmp:
    fake = os.path.join(tmp, "fake.py")
    with open(fake, "w") as f:
        f.write("GROUND = [0x296]\nBAD = [0x%X]\nA = building(\"LAYOUT_PALLET_TOWN\", GROUND)\n"
                "B = room(\"LAYOUT_PALLET_TOWN\", BAD, mask=x & 0xFFF)\n" % (PRIMARY + SIZES["gTileset_PalletTown"]))
    got = spec_ids(fake)
check([(m, l) for m, _, l in got] == [(0x296, ("LAYOUT_PALLET_TOWN",)),
                                      (PRIMARY + SIZES["gTileset_PalletTown"], ("LAYOUT_PALLET_TOWN",))]
      and fault(got[1][0], "LAYOUT_PALLET_TOWN") is not None,
      "a spec constant is traced to the layout it is used with and a bad id is flagged; bit masks are skipped")

bad, total = [], 0
for path in sorted(glob.glob(os.path.join(SPECS, "*.py"))):
    if os.path.basename(path).startswith("_"):
        continue
    for mid, line, layouts in spec_ids(path):
        total += 1
        if not layouts:
            bad.append("%s:%d 0x%03X has no layout" % (os.path.basename(path), line, mid))
        for layout in layouts:
            why = fault(mid, layout)
            if why:
                bad.append("%s:%d 0x%03X %s %s" % (os.path.basename(path), line, mid, layout, why))
print("[info] %d literal metatile ids checked" % total)
for b in bad:
    print("[bad] " + b)
check(total > 100, "spec literals were collected")
check(not bad, "every literal metatile id in tools/frlg_specs is in range for its layout's tilesets")

print("ALL PASS" if failed == 0 else "FAILED %d" % failed)
sys.exit(1 if failed else 0)
