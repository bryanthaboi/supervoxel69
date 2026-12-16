#!/usr/bin/env python3
"""Build the FireRed/LeafGreen tree the Emerald 3DS building generator runs in."""

import argparse
import glob
import json
import os
import re
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
TREE = os.path.join(REPO, ".bazinga", "voxel", "frlg_tree")
E3DS = os.path.join(REPO, ".bazinga", "voxel", "e3ds_tree")
DECOMP = os.path.abspath(os.path.join(REPO, "..", "pokefirered"))
SPECS = os.path.join(HERE, "frlg_specs")

NUM_PRIMARY = 640
PRIMARY_PALS = 7

PATCHES = {
    "dump_region_art.py": [
        ('    snake = re.sub(r"(?<!^)(?=[A-Z])", "_", name[len("gTileset_"):]).lower()\n    for kind in ("primary", "secondary"):\n        path = os.path.join(ROOT, "data", "tilesets", kind, snake)\n        if os.path.isdir(path):\n            return path\n    return None',
         '    path = os.path.join(ROOT, "frlg_tilesets", name)\n    return path if os.path.isdir(path) else None'),
        ("NUM_PRIMARY = 512\nTILES_PER_TILESET = 512", "NUM_PRIMARY = 640\nTILES_PER_TILESET = 640"),
        ("palettes = self.pp if palette_id < 6 else self.sp", "palettes = self.pp if palette_id < 7 else self.sp"),
    ],
    "voxel_art.py": [
        ('    snake = re.sub(r"(?<!^)(?=[A-Z])", "_", symbol[len("gTileset_"):]).lower()\n    for kind in ("primary", "secondary"):\n        path = os.path.join(ROOT, "data", "tilesets", kind, snake)\n        if os.path.isdir(path):\n            return path\n    return None',
         '    path = os.path.join(ROOT, "frlg_tilesets", symbol)\n    return path if os.path.isdir(path) else None'),
        ("TILES_PER_TILESET = 512", "TILES_PER_TILESET = 640"),
        ("palettes = self.gfx[0 if palette_id < 6 else 1].palettes",
         "palettes = self.gfx[0 if palette_id < 7 else 1].palettes"),
    ],
    "voxel_building.py": [
        ("""                 inward=False, art=None):""", """                 inward=False, art=None, plain_diagonal=False):
        self.plain_diagonal = plain_diagonal"""),
        ("""            if nz > 0.02 and abs(nx) < 0.995:""",
         """            if nz > 0.02 and abs(nx) < 0.995 and not (self.plain_diagonal and abs(nx) > 0.1):"""),
        ("NUM_PRIMARY = 512\n", "NUM_PRIMARY = 640\n"),
        ("""    def metatile(self, x, y):
        return self.blocks[y * self.w + x] & 0x3FF
""", """    def metatile(self, x, y):
        if not (0 <= x < self.w and 0 <= y < self.h) and (self.id, x, y) in ACROSS:
            return ACROSS[(self.id, x, y)]
        return self.blocks[y * self.w + x] & 0x3FF
"""),
        ("class LayoutArt:\n", """ACROSS = {}


def _connection(lid, other, here, there):
    import glob
    maps = {}
    for path in glob.glob(os.path.join(ROOT, "data", "maps", "*", "map.json")):
        m = json.load(open(path, encoding="utf-8"))
        maps[m["id"]] = m
    for m in maps.values():
        if m.get("layout") != lid:
            continue
        for c in m.get("connections") or ():
            n = maps.get(c["map"])
            if not n or n.get("layout") != other:
                continue
            o, d = int(c["offset"]), c["direction"]
            if d == "up":
                return -o, there.h
            if d == "down":
                return -o, -here.h
            if d == "left":
                return there.w, -o
            if d == "right":
                return -here.w, -o
    raise SystemExit("across: %s does not connect to %s" % (lid, other))


def _commonest(art, cells):
    seen = {}
    for (x, y) in cells:
        if 0 <= x < art.w and 0 <= y < art.h:
            m = art.metatile(x, y)
            seen[m] = seen.get(m, 0) + 1
    return max(seen, key=seen.get) if seen else None


def across(spec):
    lid, other = spec["layout"], spec["across"]
    here, there = LayoutArt(lid), LayoutArt(other)
    dx, dy = _connection(lid, other, here, there)
    x, y, w, h = spec["rect"]
    rect = {(x + i, y + j) for j in range(h) for i in range(w)}
    out = []
    for (X, Y) in sorted(rect, key=lambda c: (c[1], c[0])):
        if not (0 <= X < here.w and 0 <= Y < here.h):
            ACROSS[(lid, X, Y)] = there.metatile(X + dx, Y + dy)
            out.append((X - x, Y - y))
        elif not (0 <= X + dx < there.w and 0 <= Y + dy < there.h):
            ACROSS[(other, X + dx, Y + dy)] = here.metatile(X, Y)
    ring = {(X + a, Y + b) for (X, Y) in rect for a in (-1, 0, 1) for b in (-1, 0, 1)} - rect
    painted = set(here.blocks[k] & 0x3FF for k in range(here.w * here.h))
    g0 = next((g for g in spec["ground"] if g in painted), None)
    if g0 is None:
        g0 = _commonest(here, ring)
    painted = set(there.blocks[k] & 0x3FF for k in range(there.w * there.h))
    g1 = next((g for g in spec["ground"] if g in painted), None)
    if g1 is None:
        g1 = _commonest(there, {(X + dx, Y + dy) for (X, Y) in ring})
    spec["placed"] = [(lid, x, y, g0)]
    spec["across_at"] = (other, x + dx, y + dy, out, g1)


class LayoutArt:
"""),
        ("palettes = self.ts.pp if palette_id < 6 else self.ts.sp",
         "palettes = self.ts.pp if palette_id < 7 else self.ts.sp"),
        ("""        if m < NUM_PRIMARY:
            return self.pm[m * 8:m * 8 + 8]
        return self.sm[(m - NUM_PRIMARY) * 8:(m - NUM_PRIMARY) * 8 + 8]""",
         """        if m < NUM_PRIMARY:
            return (self.pm[m * 8:m * 8 + 8] + [0] * 8)[:8]
        return (self.sm[(m - NUM_PRIMARY) * 8:(m - NUM_PRIMARY) * 8 + 8] + [0] * 8)[:8]"""),
    ],
    "voxel_cells.py": [
        ("NUM_PRIMARY = 512\n", "NUM_PRIMARY = 640\n"),
        ('"MB_CLOSED_SOOTOPOLIS_DOOR")}', '"MB_CLOSED_SOOTOPOLIS_DOOR", "MB_WARP_DOOR")}'),
    ],
    "gen_voxel_buildings.py": [
        ("    decal_of = {}\n    for k, rect in enumerate(rects):\n",
         "    decal_of = {}\n    for k, rect in sorted(enumerate(rects), key=lambda e: not pieces[e[0]].get(\"clear_floor\")):\n"),
        ("""                    left.update((x, y) for (x, y) in part if inside[y][x])""",
         """                    left.update((x, y) for (x, y) in part if inside[y][x]
                                and not (pc.get("card") and pc.get("clear_floor") and not ground[y][x]))"""),
        ("""            wa, wb = wall[0], wall[1]
            tall = wall[2] if len(wall) > 2 else pc["height"]""", """            wa, wb = ((_floor_end(layout, wall[0]), _floor_end(layout, wall[1]))
                      if wall[0][0] == wall[1][0] else (wall[0], wall[1]))
            tall = wall[2] if len(wall) > 2 else pc["height"]"""),
        ("""def drawn_as(layout_id, draw=None):""", """def _floor_end(layout, p):
    x, z = p
    cols = {c for c in (int(x) // 16, int(math.ceil(x)) // 16 - 1) if 0 <= c < layout.w}
    end = 0
    for c in cols:
        for r in range(layout.h - 1, -1, -1):
            if layout.cell_image(layout.metatile(c, r)).convert("RGB").getextrema() != ((0, 0), (0, 0), (0, 0)):
                end = max(end, (r + 1) * 16)
                break
    return (x, min(z, end)) if cols and end else p


def drawn_as(layout_id, draw=None):"""),
        ("""                    found.append((index + 1, px, py, model.ground_metatile, entry["id"], odd))
                    continue""", """                    g = model.ground_metatile
                    bare = [(_cell_rgb(entry["id"], blocks[(py + j) * lw + px + i] & 0x3FF), _bare(model, i, j))
                            for (i, j) in sorted(model.owned)] if len(model.spec["ground"]) > 1 else []
                    bare = [(rgb, m) for rgb, m in bare if m is not None]
                    if bare:
                        g = max(model.spec["ground"], key=lambda c: (
                            sum(_drawn_alike(rgb, _cell_rgb(entry["id"], c), m) for rgb, m in bare), c == g))
                    found.append((index + 1, px, py, g, entry["id"], odd))
                    continue"""),
        ("""    pixels, cells = set(), set()
    painted = {cell & 0x3FF for cell in layout.blocks}""", """    pixels, cells = set(), set()
    painted = {cell & 0x3FF for cell in layout.blocks}
    claimed = own_cells(modelled)"""),
        ('''        if any(x0 <= u < x1 and y0 <= v < y1 for (u, v) in pts for (x0, y0, x1, y1) in modelled):
            print("  reuse: %s not stood in %s at %d,%d: the room's own there"''',
         '''        if any(x0 <= u < x1 and y0 <= v < y1 for (u, v) in pts for (x0, y0, x1, y1) in modelled) or (
                {(u // 16, v // 16) for (u, v) in pts} & claimed):
            print("  reuse: %s not stood in %s at %d,%d: the room's own there"'''),
        ("""def same_room(a, b):""", """def own_cells(rects):
    return {(x, y) for (x0, y0, x1, y1) in rects
            for y in range(int(y0) // 16, (int(math.ceil(y1)) - 1) // 16 + 1)
            for x in range(int(x0) // 16, (int(math.ceil(x1)) - 1) // 16 + 1)}


def rooms_modelled(modelled):
    arts = [_layout_art(m) for m in sorted(modelled)]
    out = set(modelled)
    for entry in json.load(open(os.path.join(vb.ROOT, "data", "layouts", "layouts.json"),
                                encoding="utf-8"))["layouts"]:
        lid = entry.get("id")
        if (lid and lid not in out and "blockdata_filepath" in entry
                and not {"0", "NULL"} & {entry.get("primary_tileset"), entry.get("secondary_tileset")}
                and os.path.exists(os.path.join(vb.ROOT, entry["blockdata_filepath"]))
                and any((entry.get("width"), entry.get("height")) == (a.w, a.h) for a in arts)):
            art = _layout_art(lid)
            if any(same_room(a, art) for a in arts):
                out.add(lid)
    return out


def same_room(a, b):"""),
        ("""        place_reused(vb.LayoutArt(lid), None)""", """        if lid in twins:
            continue
        place_reused(vb.LayoutArt(lid), None)"""),
        ("""    outdoor = vc.MapEvents().outdoor
    entries = json.load(""", """    outdoor = vc.MapEvents().outdoor
    twins = rooms_modelled(modelled) - modelled
    entries = json.load("""),
        ("""                    and (layout.blocks[y * layout.w + x] >> 10) & 3):
                print("  %s: blocked cell %d,%d is in no piece" % (spec["name"], x, y))""",
         """                    and (layout.blocks[y * layout.w + x] >> 10) & 3
                    and layout.metatile(x, y) not in water_metatiles(layout.primary, layout.secondary)):
                print("  %s: blocked cell %d,%d is in no piece" % (spec["name"], x, y))"""),
        ("""        models.append(model)
        if spec.get("bare_at"):""", """        models.append(model)
        if "across_at" in spec:
            other, ax, ay, cells, g1 = spec["across_at"]
            twin = vb.Model(spec["name"] + "_across", Image.new("RGBA", art.size, (0, 0, 0, 0)), [], (w, h), g1)
            twin.spec = dict(name=twin.name, layout=other, rect=(ax, ay, w, h), ground=[g1], area=spec.get("area"),
                             exact=[], tops=cell_heights(model), placed=[(other, ax, ay, g1)])
            if other not in layouts:
                layouts[other] = vb.LayoutArt(other)
            twin.owned, twin.layout, twin.live = set(cells), layouts[other], []
            models.append(twin)
        if spec.get("bare_at"):"""),
        ('        body += struct.pack("<HHHHHHI", *p)', '        body += struct.pack("<HHhhHHI", *p)'),
        ("""    modelled = {s["interior"]["layout"] for s in specs.SPECS if "interior" in s}
    outdoor = vc.MapEvents().outdoor""",
         """    modelled = {s["interior"]["layout"] for s in specs.SPECS if "interior" in s}
    others = getattr(specs, "OTHER_ROOMS", [])
    modelled |= getattr(specs, "ROOMS_ELSEWHERE", set())
    for room in others:
        own = tuple(r for pc in room["pieces"] if pc["name"].split("_")[0] not in SHELL_PIECES
                    for r in (pc.get("shape") or ()) if isinstance(r, tuple) and len(r) == 4
                    and all(isinstance(c, (int, float)) for c in r))
        place_reused(drawn_as(room["layout"], room.get("draw")), room["ground"][0], room.get("pit", ()),
                     tuple(room.get("modelled", ())) + own)
    outdoor = vc.MapEvents().outdoor"""),
        ("""    reused, reused_cells = place_reused(layout, room["ground"][0], room.get("pit", ()),
                                        room.get("modelled", ()))""",
         """    own_rects = tuple(r for pc in pieces if pc["name"].split("_")[0] not in SHELL_PIECES
                      for r in (pc.get("shape") or ()) if isinstance(r, tuple) and len(r) == 4
                      and all(isinstance(c, (int, float)) for c in r))
    reused, reused_cells = place_reused(layout, room["ground"][0], room.get("pit", ()),
                                        tuple(room.get("modelled", ())) + own_rects)"""),
        ('    ("high", dict(pitch=62.0, yaw=15.0, distance=8.0)),\n]',
         '    ("high", dict(pitch=62.0, yaw=15.0, distance=8.0)),\n    ("top", dict(pitch=80.0, yaw=0.0, distance=10.0)),\n]'),
        ("MAX_TEXTURE = (512, 512)   # one page in VRAM; ctr_voxel.c caches four\nMAX_TEXTURE_SIDE = 1024    # the GPU's largest texture",
         "MAX_TEXTURE = (1024, 1016)\nMAX_TEXTURE_SIDE = 1016"),
        ("            spots = _skyline(order, tw, MAX_TEXTURE_SIDE)",
         "            spots = _skyline(order, min(tw, MAX_TEXTURE_SIDE), MAX_TEXTURE_SIDE)"),
        ('        # what the proofs judge it against: its drawing, floor marks and all\n        drawing = art\n',
         '        _open_under(pc, mine, apx, x0, y0, uo, owner, ground, fpx, layout, room.get("ground", ()),\n'
         '                    cells)\n'
         '        # what the proofs judge it against: its drawing, floor marks and all\n        drawing = art\n'
         '        if pc.get("clear_floor"):\n'
         '            _clear_decal(room[\"layout\"], pc, apx, x0, y0, h, cells, owner, fpx, pieces, layout,\n'
         '                         room.get(\"ground\", ()))\n'
         '            drawing = art.copy()\n'),
        ("_REUSED_PIXELS = {}\n", "_REUSED_PIXELS = {}\n_CLEARED = {}\n_BASE_CLAIMED = {}\n"),
        ("            if (x, y) in hidden:\n                continue  # a top's rows behind the wall it stands against\n",
         "            if (x, y) in hidden:\n                continue  # a top's rows behind the wall it stands against\n"
         "            if (x, y) in _CLEARED.get(layout_id, ()):\n                continue\n"),
        ('        if exact:\n            # every cell of it drawn as in its own room',
         '        if "art" in p["spec"] and not _palette_holds(layout.id, p["spec"]["art"]):\n'
         '            print("  reuse: %s not stood in %s at %d,%d: its tilesets lack its colours"\n'
         '                  % (p["spec"]["name"], layout.id, x, y))\n'
         '            continue\n'
         '        if exact:\n            # every cell of it drawn as in its own room'),
        ('def _layout_art(layout_id):\n',
         '_PAL_RGB = {}\n'
         '\n'
         '\n'
         'def _palette_holds(lid, img):\n'
         '    if lid not in _PAL_RGB:\n'
         '        art = _layout_art(lid)\n'
         '        _PAL_RGB[lid] = {tuple(c[:3]) for p in range(13) for c in art.palette(p)[1:]}\n'
         '    return {tuple(c[:3]) for c in image_pixels(img) if c[3] >= 128} <= _PAL_RGB[lid]\n'
         '\n'
         '\n'
         'def _layout_art(layout_id):\n'),
        ('    rects = [side] if isinstance(side[0], (int, float)) else list(side)\n    width = rects[0][2] - rects[0][0]\n',
         '    rects = [side] if isinstance(side[0], (int, float)) else list(side)\n'
         '    if len(rects) == 1:\n'
         '        import _kit\n'
         '        rects = [_kit.plain_rect(filled.convert("RGBA"), tuple(rects[0]), (0, filled.width), None,\n'
         '                                 filled.width)]\n'
         '    width = rects[0][2] - rects[0][0]\n'),
        ('def ground_patch(model, layout, px, py, i, j):\n',
         'def _clear_decal(lid, pc, apx, x0, y0, h, cells, owner, fpx, pieces, layout, grounds=()):\n'
         '    W, H = layout.w * 16, layout.h * 16\n'
         '\n'
         '    def ok(x, y):\n'
         '        return ((x, y) not in cleared and owner[y][x] is None\n'
         '                and not (layout.blocks[(y // 16) * layout.w + x // 16] >> 10) & 3)\n'
         '\n'
         '    def box(p):\n'
         '        return {(x, y) for (a, b, c, d) in p["shape"] for y in range(b, d) for x in range(a, c)}\n'
         '    cleared = set().union(*[box(p) for p in pieces if p.get("clear_floor")])\n'
         '    cells = set(cells)\n'
         '\n'
         '    def votes(x, y):\n'
         '        found = []\n'
         '        for step in (32, 16):\n'
         '            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):\n'
         '                for n in range(1, max(W, H) // step + 1):\n'
         '                    nx, ny = x + dx * step * n, y + dy * step * n\n'
         '                    if not (0 <= nx < W and 0 <= ny < H):\n'
         '                        break\n'
         '                    if ok(nx, ny):\n'
         '                        found.append(fpx[nx, ny])\n'
         '                        break\n'
         '        return found\n'
         '\n'
         '    ground_px = [layout.cell_image(g).convert("RGBA") for g in grounds]\n'
         '    region = box(pc)\n'
         '    whole = {}\n'
         '\n'
         '    def cell_ground(cx, cy):\n'
         '        if (cx, cy) not in whole:\n'
         '            whole[cx, cy] = None\n'
         '            pts = [(x, y) for (x, y) in region if (x // 16, y // 16) == (cx, cy)]\n'
         '            for img in ground_px:\n'
         '                hits = sum(1 for (x, y) in pts if img.getpixel((x % 16, y % 16)) in votes(x, y))\n'
         '                if pts and 2 * hits > len(pts):\n'
         '                    whole[cx, cy] = img\n'
         '                    break\n'
         '        return whole[cx, cy]\n'
         '\n'
         '    def floor(x, y):\n'
         '        img = cell_ground(x // 16, y // 16)\n'
         '        if img is not None and img.getpixel((x % 16, y % 16))[3] >= 128:\n'
         '            return img.getpixel((x % 16, y % 16))\n'
         '        found = votes(x, y)\n'
         '        own = [g.getpixel((x % 16, y % 16)) for g in ground_px]\n'
         '        own = [o for o in own if o[3] >= 128 and found.count(o)]\n'
         '        if own:\n'
         '            return max(own, key=lambda c: (found.count(c), -own.index(c)))\n'
         '        return max(found, key=lambda c: (found.count(c), -found.index(c))) if found else None\n'
         '\n'
         '    foot = max((y for (x, y) in box(pc) if owner[y][x] is not None and owner[y][x] >= 0\n'
         '                and pieces[owner[y][x]] is pc), default=-1)\n'
         '    for (x, y) in box(pc):\n'
         '        if (x // 16, y // 16) in cells and owner[y][x] is None:\n'
         '            c = floor(x, y)\n'
         '            if c is not None:\n'
         '                apx[x - x0 * 16, y - y0 * 16] = c\n'
         '                apx[x - x0 * 16, y - y0 * 16 + h * 16] = c\n'
         '                _CLEARED.setdefault(lid, set()).add((x, y))\n'
         '        elif ((x // 16, y // 16) in cells and owner[y][x] >= 0 and pieces[owner[y][x]] is pc\n'
         '              and pc.get("card") and y < foot):\n'
         '            c = floor(x, y)\n'
         '            if c is not None:\n'
         '                apx[x - x0 * 16, y - y0 * 16 + h * 16] = c\n'
         '\n'
         '\n'
         'def _open_under(pc, mine, apx, x0, y0, uo, owner, ground, fpx, layout, grounds, cells):\n'
         '    if (pc.get("card") or pc.get("base") or not mine or pc.get("height") is None\n'
         '            or any(pc.get(k) for k in ("round", "plan", "run", "ribbon", "facet", "flat", "posts"))):\n'
         '        return\n'
         '    W, H = layout.w * 16, layout.h * 16\n'
         '    tall = int(pc["height"])\n'
         '    leave = set(pc.get("leave", ()))\n'
         '    top = {}\n'
         '    for (x, y) in mine:\n'
         '        top[x] = min(top.get(x, y), y)\n'
         '    grounds = pc.get("ground") or grounds\n'
         '    floor = layout.cell_image(grounds[0]).convert("RGBA") if grounds else None\n'
         '    cells = set(cells)\n'
         '\n'
         '    def mark(x, y):\n'
         '        return owner[y][x] is None and not ground[y][x] and "%02x%02x%02x" % fpx[x, y][:3] in leave\n'
         '\n'
         '    for x, t in top.items():\n'
         '        for y in (t - 1, t - 2):\n'
         '            if y >= 0 and mark(x, y) and (x // 16, y // 16) in cells:\n'
         '                apx[x - x0 * 16, y - y0 * 16 + uo] = fpx[x, y]\n'
         '    for (x, y) in mine:\n'
         '        lx, ly = x - x0 * 16, y - y0 * 16\n'
         '        if (x // 16, y // 16) not in cells or (y >= top[x] + tall and apx[lx, ly + uo][3] >= 128):\n'
         '            continue\n'
         '        best = None\n'
         '        for dx, dy in ((-16, 0), (16, 0), (0, -16), (0, 16)):\n'
         '            nx, ny, n = x + dx, y + dy, 1\n'
         '            while (0 <= nx < W and 0 <= ny < H and not (owner[ny][nx] is None and ground[ny][nx])\n'
         '                   and not mark(nx, ny)):\n'
         '                nx, ny, n = nx + dx, ny + dy, n + 1\n'
         '            if 0 <= nx < W and 0 <= ny < H and (best is None or n < best[0]):\n'
         '                best = (n, nx, ny)\n'
         '        if best is not None and mark(best[1], best[2]):\n'
         '            apx[lx, ly + uo] = fpx[best[1], best[2]]\n'
         '        elif floor is not None:\n'
         '            apx[lx, ly + uo] = floor.getpixel((x % 16, y % 16))\n'
         '\n'
         '\n'
         'def ground_patch(model, layout, px, py, i, j):\n'),
        ('''    for y in range(layout.h):
        for x in range(layout.w):
            if ((x, y) not in decal_of and (x, y) not in reused_cells
                    and (layout.blocks[y * layout.w + x] >> 10) & 3
                    and layout.metatile(x, y) not in water_metatiles(layout.primary, layout.secondary)):
                print("  %s: blocked cell %d,%d is in no piece" % (spec["name"], x, y))''',
         '''    claimed = set(decal_of) | copied | set(reused_cells)
    if room.get("draw"):
        claimed |= _BASE_CLAIMED.get(room["layout"], set())
    else:
        _BASE_CLAIMED[room["layout"]] = claimed
    for (x, y) in unclaimed_cells(layout, claimed):
        print("  %s: blocked cell %d,%d is in no piece" % (spec["name"], x, y))'''),
        ('''def drawn_as(layout_id, draw=None):''', '''def unclaimed_cells(layout, claimed):
    water = water_metatiles(layout.primary, layout.secondary)
    return [(x, y) for y in range(layout.h) for x in range(layout.w)
            if (x, y) not in claimed and (layout.blocks[y * layout.w + x] >> 10) & 3
            and layout.metatile(x, y) not in water]


def drawn_as(layout_id, draw=None):'''),
        ('    if side == "front":\n        return None, None\n',
         '    if side == "front":\n        return None, None\n'
         '    if side == "void":\n        return Image.new("RGBA", (16, 16), (0, 0, 0, 255)), frozenset()\n'),
        ('                    if not ground[y][x] and owner[y][x] is None and not opened[y][x]:\n',
         '                    if (not ground[y][x] or pc.get("ground")) and owner[y][x] is None and not opened[y][x]:\n'),
        ('"rect": (x0, y0, w, h), "ground": room["ground"], "art": art,',
         '"rect": (x0, y0, w, h), "ground": pc.get("ground", room["ground"]), "art": art,'),
        ("                        under = (mark_under(x, y) if y + 1 < H and owner[y + 1][x] is not None\n"
         "                                 else None)",
         "                        under = (mark_under(x, y) if y + 1 < H and owner[y + 1][x] is not None\n"
         "                                 and not pieces[owner[y][x]].get(\"clear_floor\") else None)"),
    ],
    "voxel_relief_fixes.py": [
        ("return primary if m < 512 else secondary", "return primary if m < 640 else secondary"),
    ],
}

CARD_PATCHES = [
    ("    records, verts, heights, quarters = [], [], bytearray(), bytearray()\n",
     "    records, verts, heights, quarters = [], [], bytearray(), bytearray()\n    card_tris = bytearray()\n"),
    ("""        for (tri, shade, tag) in m.mesh.tris:
            for (x, y, z, u, v) in tri:
                verts += [x / 16.0, y / 16.0, z / 16.0, u, v, shade]
""", """        for (tri, shade, tag) in m.mesh.tris:
            card_tris.append(1 if tag.endswith(".card") or ".card~" in tag else 0)
            for (x, y, z, u, v) in tri:
                verts += [x / 16.0, y / 16.0, z / 16.0, u, v, shade]
"""),
    ('    open(path, "wb").write(blob)\n',
     '    open(path, "wb").write(blob)\n    open(path + ".cards", "wb").write(bytes(card_tris))\n'),
]
PATCHES["gen_voxel_buildings.py"] = PATCHES["gen_voxel_buildings.py"] + CARD_PATCHES

PLATE_PATCHES = [
    ('        if not mine and not pc.get("walls"):\n',
     '        if not mine and not pc.get("walls") and not pc.get("plate"):\n'),
    ('        pts += [(cx * 16, cy * 16) for (cx, cy) in pieces[k].get("cells", ())]\n',
     '        pts += [(cx * 16, cy * 16) for (cx, cy) in pieces[k].get("cells", ())]\n'
     '        pts += [p for (a, b, c, d) in pieces[k].get("plate", ()) for p in ((a, b), (c - 1, d - 1))]\n'),
    ('    for k, rect in sorted(enumerate(rects), key=lambda e: not pieces[e[0]].get("clear_floor")):\n'
     '        if rect is None:\n',
     '    for k, rect in sorted(enumerate(rects), key=lambda e: not pieces[e[0]].get("clear_floor")):\n'
     '        if rect is None or pieces[k].get("plate"):\n'),
    ('        elif not mine:\n            parts = []',
     '        elif pc.get("plate"):\n'
     '            parts = [vb.Plate("%s_plate%d" % (pc["name"], n), a - x0 * 16, b - y0 * 16, c - x0 * 16,\n'
     '                              d - y0 * 16, pc["height"], side) for n, (a, b, c, d) in enumerate(pc["plate"])]\n'
     '        elif not mine:\n            parts = []'),
]
PATCHES["gen_voxel_buildings.py"] = PATCHES["gen_voxel_buildings.py"] + PLATE_PATCHES
PATCHES["voxel_building.py"] = PATCHES["voxel_building.py"] + [
    ("class PlainWall:\n", '''class Plate:
    def __init__(self, name, x0, z0, x1, z1, y, tile):
        self.name, self.box, self.y, self.tile = name, (float(x0), float(z0), float(x1), float(z1)), float(y), tile

    def emit(self, mesh):
        x0, z0, x1, z1 = self.box
        y = self.y
        face = [(0.0, 0.0), (x1 - x0, 0.0), (x1 - x0, z1 - z0), (0.0, z1 - z0)]
        for piece in tile_pieces(face, self.tile, None, None):
            mesh.poly([(x0 + s, y, z0 + t + y, u, v) for s, t, u, v in piece], SHADE_ART,
                      self.name + ".plate~behind")


class PlainWall:
'''),
]

SPEC_LOADER = '''import glob
import importlib.util
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from voxel_building_specs_hoenn import *  # noqa: F401,F403,E402

SPEC_DIR = os.environ.get("FRLG_SPEC_DIR", %r)
AREAS = [a for a in os.environ.get("FRLG_AREAS", "").split(",") if a]
sys.path.insert(0, SPEC_DIR)

SPECS = []
BRIDGES = {}
OTHER_ROOMS = []
ROOMS_ELSEWHERE = set()
_names = []
for _path in sorted(glob.glob(os.path.join(SPEC_DIR, "*.py"))):
    _area = os.path.splitext(os.path.basename(_path))[0]
    if _area.startswith("_"):
        continue
    _spec = importlib.util.spec_from_file_location("frlg_specs_" + _area, _path)
    _mod = importlib.util.module_from_spec(_spec)
    _spec.loader.exec_module(_mod)
    _names += [_s["name"] for _s in _mod.SPECS]
    if AREAS and _area not in AREAS:
        ROOMS_ELSEWHERE.update(_s["interior"]["layout"] for _s in _mod.SPECS if "interior" in _s)
        if _area > max(AREAS):
            OTHER_ROOMS += [_s["interior"] for _s in _mod.SPECS if "interior" in _s]
        continue
    for _s in _mod.SPECS:
        _s.setdefault("area", _area)
        SPECS.append(_s)
    BRIDGES.update(getattr(_mod, "BRIDGES", {}))
_dup = sorted({_n for _n in _names if _names.count(_n) > 1})
if _dup:
    raise SystemExit("frlg specs: duplicate names %%s" %% ", ".join(_dup))

import voxel_bridge  # noqa: E402
import voxel_fortree  # noqa: E402
import voxel_building  # noqa: E402

for _s in SPECS:
    if "across" in _s:
        voxel_building.across(_s)

voxel_bridge.BRIDGES.clear()
voxel_bridge.BRIDGES.update(BRIDGES)
voxel_fortree.deck_table = lambda: []
'''


def link(src, dst):
    if os.path.islink(dst):
        if os.readlink(dst) == src:
            return
        os.unlink(dst)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    os.symlink(src, dst)


def patch_file(src, dst, edits):
    text = open(src, encoding="utf-8").read()
    for old, new in edits:
        assert text.count(old) == 1, (os.path.basename(src), old)
        text = text.replace(old, new)
    write(dst, text)


def write(path, data):
    mode = "wb" if isinstance(data, bytes) else "w"
    old = None
    if os.path.exists(path):
        old = open(path, "rb" if mode == "wb" else "r").read()
    if old != data:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        tmp = "%s.%d.tmp" % (path, os.getpid())
        with open(tmp, mode) as f:
            f.write(data)
        os.replace(tmp, path)


def attributes(decomp, tree):
    # src/fieldmap.c:63
    text = open(os.path.join(decomp, "src", "data", "tilesets", "metatiles.h"), encoding="utf-8").read()
    out = []
    for line in text.splitlines():
        m = re.match(r'const u32 gMetatileAttributes_(\w+)\[\] = INCBIN_U32\("([^"]+)"\);', line)
        if not m:
            out.append(line)
            continue
        name, rel = m.groups()
        raw = open(os.path.join(decomp, rel), "rb").read()
        vals = struct.unpack("<%dI" % (len(raw) // 4), raw[:len(raw) // 4 * 4])
        packed = struct.pack("<%dH" % len(vals), *[(v & 0xFF) | ((v >> 29) & 3) << 12 for v in vals])
        dst = os.path.join("frlg_attr", name + ".bin")
        write(os.path.join(tree, dst), packed)
        out.append('const u16 gMetatileAttributes_%s[] = INCBIN_U16("%s");' % (name, dst))
    write(os.path.join(tree, "src", "data", "tilesets", "metatiles.h"), "\n".join(out) + "\n")


def tilesets(decomp, tree):
    # src/data/tilesets/headers.h:1
    base = os.path.join(decomp, "src", "data", "tilesets")
    graphics = open(os.path.join(base, "graphics.h"), encoding="utf-8").read() + \
        open(os.path.join(decomp, "src", "graphics.c"), encoding="utf-8").read()
    metatiles = open(os.path.join(base, "metatiles.h"), encoding="utf-8").read()
    headers = open(os.path.join(base, "headers.h"), encoding="utf-8").read()
    tiles = dict(re.findall(r'(gTilesetTiles_\w+)\[\] = INCBIN_U32\("([^"]+)/tiles\.4bpp(?:\.lz)?"\)', graphics))
    pals = dict(re.findall(r'(gTilesetPalettes_\w+)\[\]\[16\] =\s*\{\s*INCBIN_U16\("([^"]+)/\d+\.gbapal"\)', graphics))
    files = dict(re.findall(r'(gMeta\w+)\[\] = INCBIN_U(?:16|32)\("([^"]+)"\)', metatiles))
    out = {}
    for name, body in re.findall(r"const struct Tileset (gTileset_\w+) =\s*\{(.*?)\};", headers, re.S):
        f = dict(re.findall(r"\.(\w+) = (\w+),", body))
        assert f.get("tiles") in tiles and f.get("palettes") in pals, name
        d = os.path.join(tree, "frlg_tilesets", name)
        t = os.path.join(decomp, tiles[f["tiles"]])
        for leaf in ("tiles.4bpp", "tiles.png", "anim"):
            if os.path.exists(os.path.join(t, leaf)):
                link(os.path.join(t, leaf), os.path.join(d, leaf))
        link(os.path.join(decomp, pals[f["palettes"]]), os.path.join(d, "palettes"))
        for key, leaf in (("metatiles", "metatiles.bin"), ("metatileAttributes", "metatile_attributes.bin")):
            if f.get(key) in files:
                link(os.path.join(decomp, files[f[key]]), os.path.join(d, leaf))
        out[name] = d
    return out


def layouts(decomp, tree):
    base = os.path.join(decomp, "data", "layouts")
    if os.path.islink(os.path.join(tree, "data", "layouts")):
        os.unlink(os.path.join(tree, "data", "layouts"))
    for name in sorted(os.listdir(base)):
        if os.path.isdir(os.path.join(base, name)):
            link(os.path.join(base, name), os.path.join(tree, "data", "layouts", name))
    doc = json.load(open(os.path.join(base, "layouts.json"), encoding="utf-8"))
    write(os.path.join(tree, "frlg_attr", "empty.bin"), b"")
    for i, e in enumerate(doc["layouts"]):
        if "id" not in e:
            e.update(id="LAYOUT_FRLG_UNUSED_%d" % (i + 1), name="FrlgUnused%d" % (i + 1), width=0, height=0,
                     primary_tileset="0", secondary_tileset="0", border_filepath="frlg_attr/empty.bin",
                     blockdata_filepath="frlg_attr/empty.bin")
    write(os.path.join(tree, "data", "layouts", "layouts.json"), json.dumps(doc, indent=2) + "\n")


def behaviours(decomp, tree):
    # include/constants/metatile_behaviors.h:1
    text = open(os.path.join(decomp, "include", "constants", "metatile_behaviors.h"), encoding="utf-8").read()
    rows = ["    %s = %s," % m for m in re.findall(r"#define (MB_\w+)\s+(0x[0-9A-Fa-f]+|\d+)", text)]
    write(os.path.join(tree, "include", "constants", "metatile_behaviors.h"),
          "enum {\n" + "\n".join(rows) + "\n};\n")


def build(tree, e3ds, decomp):
    for rel in ("data/maps", "data/tilesets", "graphics"):
        link(os.path.join(decomp, rel), os.path.join(tree, rel))
    if os.path.islink(os.path.join(tree, "include")):
        os.unlink(os.path.join(tree, "include"))
    layouts(decomp, tree)
    tilesets(decomp, tree)
    behaviours(decomp, tree)
    link(os.path.join(decomp, "src", "data", "tilesets", "headers.h"),
         os.path.join(tree, "src", "data", "tilesets", "headers.h"))
    attributes(decomp, tree)
    src = os.path.join(e3ds, "3ds_port", "scripts")
    dst = os.path.join(tree, "3ds_port", "scripts")
    for path in sorted(glob.glob(os.path.join(src, "*.py"))):
        name = os.path.basename(path)
        if name == "voxel_building_specs.py":
            text = open(path, encoding="utf-8").read()
            cut = text.index("\nSPECS = [\n")
            write(os.path.join(dst, "voxel_building_specs_hoenn.py"), text[:cut + 1])
        else:
            patch_file(path, os.path.join(dst, name), PATCHES.get(name, []))
    write(os.path.join(dst, "voxel_building_specs.py"), SPEC_LOADER % SPECS)
    assets = os.path.join(tree, "3ds_port", "assets", "voxel")
    write(os.path.join(assets, "relief_fixes.json"), json.dumps({"furniture": {}, "layouts": {}}) + "\n")
    allow = os.path.join(SPECS, "interior_lint_allow.toml")
    write(os.path.join(assets, "interior_lint_allow.toml"),
          open(allow, encoding="utf-8").read() if os.path.exists(allow) else "")
    os.makedirs(os.path.join(tree, "3ds_port", "build", "buildings"), exist_ok=True)
    os.makedirs(os.path.join(tree, "3ds_port", "romfs", "voxel"), exist_ok=True)
    return tree


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tree", default=TREE)
    ap.add_argument("--e3ds", default=E3DS)
    ap.add_argument("--decomp", default=DECOMP)
    a = ap.parse_args()
    if not os.path.isfile(os.path.join(a.decomp, "data", "layouts", "layouts.json")):
        sys.exit("frlg_patch: no pokefirered at %s" % a.decomp)
    print("frlg tree:", build(a.tree, a.e3ds, a.decomp))


if __name__ == "__main__":
    main()
