import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import frlg_props  # noqa: E402

ROOT = os.path.join(HERE, "..", "..", "..", "..", "pokefirered")
if not os.path.isfile(os.path.join(ROOT, "data", "layouts", "layouts.json")):
    print("[skip] frlg safari trees: no pokefirered")
    sys.exit(0)

failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


sets, keys, _, problems = frlg_props.build(ROOT)
shipped = open(os.path.join(HERE, "..", "gen3", "frlg_props.lua"), encoding="utf-8").read()
check(shipped == frlg_props.lua(sets, keys), "gen3/frlg_props.lua matches tools/frlg_props.py")
check(not problems, "frlg_props builds clean: %s" % "; ".join(problems))

S = sets["fuchsia_city"]
pair = frlg_props.Pair(ROOT, "fuchsia_city")
crown = set()
for name, g in S["groups"].items():
    if name.startswith("acacia"):
        for m in tuple(g["tip"]) + tuple(g["body"]):
            crown |= set(pair.composite(m).values())
for m in S["floors"]:
    crown -= set(pair.composite(m).values())
woody = set(S["parts"]) | set(S["tips"]) | set(S["lowers"]) | set(S["smalls"])
acacia = {m for m, p in S["parts"].items() if p[0].startswith("acacia")}

flat, slab = {}, {}
lays = frlg_props.outdoor_layouts(ROOT)
for lid in sorted(lays):
    if not lid.startswith("LAYOUT_SAFARI_ZONE_"):
        continue
    w, h, cells = frlg_props.grid(ROOT, lays[lid])
    for y in range(h):
        for x in range(w):
            v = cells[y * w + x]
            m = v & 0x3FF
            if m in woody:
                continue
            up = pair.layers(m)[1]
            if len(up) >= 12 and sum(1 for c in up.values() if c in crown) >= 0.9 * len(up):
                flat.setdefault(m, "%s %d,%d" % (lid, x, y))
            elif not up and v >> 10 & 3 and y > 0 and cells[(y - 1) * w + x] & 0x3FF in acacia:
                slab.setdefault(m, "%s %d,%d" % (lid, x, y))


def ids(d):
    return ", ".join("0x%03X (%s)" % (m, d[m]) for m in sorted(d))


check(not flat, "Safari cells drawing acacia crown art are tree parts, tips or lowers: " + ids(flat))
check(not slab, "blocked forest floor under a Safari acacia is tree ground, not a relief shelf: " + ids(slab))
check(S["parts"].get(0x323) == ("acacia", 0, 1), "0x323 under a west-edge 0x320 is the acacia base")

if failed:
    print("frlg_safari_trees_test: %d failed" % failed)
    sys.exit(1)
print("frlg_safari_trees_test: all passed")
