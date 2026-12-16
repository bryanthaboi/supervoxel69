import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import frlg_patch  # noqa: E402

maps = os.path.join(frlg_patch.DECOMP, "data", "maps")
if not os.path.isdir(maps):
    print("[skip] frlg swaps: no pokefirered")
    sys.exit(0)

E3DS = os.path.join(HERE, "..", "gen3", "e3ds")
failed = 0


def check(cond, msg):
    global failed
    print(("[ok] " if cond else "[FAIL] ") + msg)
    failed += 0 if cond else 1


key_of = {}
for line in open(os.path.join(E3DS, "frlg_models.txt")):
    k, name = line.split()[:2]
    key_of[name] = k
ids = [l.get("id") for l in json.load(open(os.path.join(frlg_patch.DECOMP, "data", "layouts", "layouts.json")))["layouts"]]
rows = set(l.strip() for l in open(os.path.join(E3DS, "frlg_swaps.txt")) if l.strip())

wanted = []
for d in sorted(os.listdir(maps)):
    script, header = os.path.join(maps, d, "scripts.inc"), os.path.join(maps, d, "map.json")
    if not (os.path.exists(script) and os.path.exists(header)):
        continue
    own = json.load(open(header)).get("layout")
    for alt in re.findall(r"setmaplayoutindex\s+(LAYOUT_\w+)", open(script).read()):
        if own in key_of and alt in key_of and alt != own:
            wanted.append((own, alt, "%s %d %s" % (key_of[own], ids.index(alt) + 1, key_of[alt])))

check(any(own == "LAYOUT_SEVEN_ISLAND_HOUSE_ROOM1" for own, _, _ in wanted),
      "Seven Island Room 1's door-open swap is a modelled pair")
for own, alt, row in wanted:
    check(row in rows, "frlg_swaps.txt offers %s -> %s" % (own, alt))

if failed:
    print("frlg_swaps_test: %d failed" % failed)
    sys.exit(1)
print("frlg_swaps_test: all passed")
