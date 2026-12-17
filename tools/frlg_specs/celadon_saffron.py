"""Celadon City, Saffron City, Routes 7 and 16: houses, gates, marts, gyms and towers."""

import collections

import _kit as kit
from voxel_building import SHADE_ART, LayoutArt, Mesh, PlanPrism, Proj, Vault
from voxel_building_specs_hoenn import own_shell, piece, plain_room, room_shell
from cerulean import Canopy, RoundBackRoof, box, panel, with_parts
from vermilion_lavender import ew_gate

SAFFRON = "LAYOUT_SAFFRON_CITY"
PLAZA = [0x2E9]


def own(w, h):
    return {(i, j) for i in range(w) for j in range(h)}


def saffron_house(name, x, y, cells, rows, right=True, drawn=None):
    w = cells * 16
    front = rows * 16
    drawn = drawn or front
    xb = w - 13 if right else w - 1
    return kit.building(
        name, SAFFRON, (x, y, cells, rows), PLAZA,
        walls=dict(x=(1, w - 1 if right else w), front=front, back=16, rows=(44, drawn), top=front - 44,
                   side=(3, 44, 8, 64), post=(1, 44, 3, 64)),
        roof=dict(shape="flat_angled", x=(0, w), top_x=(14, xb), eave_y=front - 44, top_y=front - 40,
                  top=(14, 42), course=(22, 30), tail=(9, 10), end_rows=(16, 42)),
        exact=[(1, 46, w - 1 if right else w, drawn), (14, 16, xb, 46)])


def center(name, layout, x, y, ground):
    walls = dict(x=(1, 79), front=80, back=16, rows=(52, 80), top=28, side=(57, 64, 71, 72), post=None)
    roof = dict(shape="flat_angled", x=(0, 80), top_x=(8, 72), eave_y=28, top_y=38,
                top=(14, 44), course=(16, 26), tail=(10, 12), end_rows=(30, 30))
    rect = (x, y, 5, 5)
    spec = kit.building(name, layout, rect, ground, walls=walls, roof=roof,
                        exact=[(1, 52, 79, 74), (6, 74, 74, 80), (8, 14, 72, 52)], owned=own(5, 5))

    def parts():
        w = dict(walls, front=74, side=kit.plain_rect(kit.rect_art(layout, rect), walls["side"], walls["x"],
                                                      walls["rows"]))
        facade = kit.Bevel("facade", [(1, 74), (7, 80), (73, 80), (79, 74)], 0, 28, (57, 71, 72), open_top=True)
        base = kit.roof_parts(roof, walls)[0]
        return kit.walls_parts(w) + [facade, RoundBackRoof(base, 6, (1, 79), 16, (3.5, 30.5)),
                                     panel("entrance", 22, 56, 80, 4, (48, 64))]

    spec["parts"] = parts
    return spec


def mart(name, layout, x, y, ground):
    walls = dict(x=(1, 63), front=64, back=16, rows=(44, 64), top=20, side=(9, 55, 23, 62), post=None)
    roof = dict(shape="flat_angled", x=(0, 64), top_x=(8, 56), eave_y=20, top_y=34,
                top=(4, 32), course=(8, 16), tail=(0, 2), end_rows=(4, 32))
    rect = (x, y, 4, 4)
    spec = kit.building(name, layout, rect, ground, walls=walls, roof=roof,
                        exact=[(1, 44, 63, 58), (6, 58, 58, 64), (8, 4, 56, 44)], owned=own(4, 4))

    def parts():
        w = dict(walls, front=58, side=kit.plain_rect(kit.rect_art(layout, rect), walls["side"], walls["x"],
                                                      walls["rows"]))
        facade = kit.Bevel("facade", [(1, 58), (7, 64), (57, 64), (63, 58)], 0, 20, (26, 31, 54), open_top=True)
        return kit.walls_parts(w) + [facade] + kit.roof_parts(roof, walls) + [
            panel("entrance", 14, 48, 64, 4, (30, 46))]

    spec["parts"] = parts
    return spec


SAFFRON_PC = center("saffron_pc", SAFFRON, 22, 34, PLAZA)

SAFFRON_GATE_EAST = ew_gate("saffron_gate_east", SAFFRON, (58, 24, 8, 5), own(8, 5) - {(0, 0), (7, 0)})

SAFFRON_MART = mart("saffron_mart", SAFFRON, 38, 18, PLAZA)

SAFFRON_FLATS = kit.building(
    "saffron_flats", SAFFRON, (19, 25, 5, 6), PLAZA,
    walls=dict(x=(0, 80), front=96, back=16, rows=(44, 96), top=52,
               side=(4, 62, 8, 86), post=None),
    roof=dict(shape="flat", x=(0, 80), cornice=(40, 44), top=(0, 40), course=(12, 20),
              rim=(0, 40, 4, 44), pieces=[(0, 46, None), (46, 68, -32), (68, 80, None)]),
    units=[dict(x=(46, 66), front=88, deep=16, high=14, side=(46, 18, 48, 32))],
    exact=[(0, 0, 80, 96)])

SILPH_ARCH = [(48, 0), (50, 3), (53, 6), (57, 8), (62, 10), (68, 12), (76, 12), (82, 10), (87, 8),
              (91, 6), (94, 3), (96, 0)]


class GlassVault(Vault):
    def __init__(self, name, profile, zf, zb, y0, glass, drawn=0):
        Vault.__init__(self, name, profile, zf, zb, y0)
        self.glass, self.drawn = glass, drawn

    def emit(self, mesh):
        top = Mesh()
        Vault.emit(self, top)
        g0, g1 = self.glass
        step = g1 - g0
        for (tri, shade, tag) in top.tris:
            if ".top" not in tag:
                mesh.tri(*tri, shade, tag)
        zf, zb, y0, n = self.zf, self.zb, self.y0, self.name
        for (xa, ha), (xb, hb) in zip(self.profile, self.profile[1:]):
            cut = y0 + (min(ha, hb) if self.drawn else max(ha, hb)) + self.drawn
            bands = [(max(cut, zb), zf, 0)]
            m = 1
            while cut > zb:
                bands.append((max(cut - step, zb), cut, g0 - self.drawn + m * step))
                cut -= step
                m += 1
            for (z0, z1, k) in bands:
                if z1 <= z0:
                    continue
                quad = [(xa, y0 + ha, z1), (xb, y0 + hb, z1), (xb, y0 + hb, z0), (xa, y0 + ha, z0)]
                mesh.poly([(x, y, z, x, z - y + k) for (x, y, z) in quad], SHADE_ART, n + ".top~proj")


SILPH = kit.cut_corners(with_parts(kit.building(
    "saffron_silph", SAFFRON, (29, 16, 9, 15), PLAZA,
    walls=dict(x=(0, 144), front=240, back=16, rows=(84, 240), top=156,
               side=(8, 96, 16, 112), post=None),
    roof=dict(shape="flat", x=(0, 144), cornice=(80, 84), top=(10, 80), course=(40, 56), tail=(8, 10),
              rim=(0, 80, 8, 84), pieces=[(0, 48, None), (48, 72, -36), (72, 96, -60), (96, 144, None)]),
    exact=[(0, 88, 144, 240), (8, 10, 48, 88), (96, 10, 136, 88), (48, 10, 96, 88, True)], owned=own(9, 15)),
    lambda: [GlassVault("vault", SILPH_ARCH, zf=240, zb=24, y0=160, glass=(21, 37), drawn=10)]), 8, 160)

DOJO = with_parts(kit.building(
    "saffron_dojo", SAFFRON, (37, 8, 6, 5), PLAZA,
    walls=dict(x=(0, 96), front=80, back=16, rows=(46, 80), top=34,
               side=(73, 54, 79, 63), post=None),
    roof=dict(shape="flat_angled", x=(0, 96), top_x=(6, 90), eave_y=34, top_y=42,
              top=(9, 40), course=(22, 38), tail=(10, 17), end_rows=(24, 40)),
    exact=[(0, 48, 96, 80), (6, 9, 90, 48)], owned=own(6, 5)),
    lambda: [panel("entrance", 42, 70, 80, 4, (48, 62))])

GYM = with_parts(kit.building(
    "saffron_gym", SAFFRON, (43, 8, 7, 5), PLAZA,
    walls=dict(x=(1, 111), front=80, back=16, rows=(46, 80), top=34,
               side=(32, 50, 40, 60), post=None),
    roof=dict(shape="flat_angled", x=(0, 112), top_x=(6, 106), eave_y=34, top_y=42,
              top=(4, 40), course=(8, 16), tail=(0, 4), end_rows=(4, 40)),
    exact=[(1, 46, 111, 80), (6, 4, 106, 46)], owned=own(7, 5)),
    lambda: [panel("entrance", 42, 70, 80, 4, (50, 64))])

CELADON = "LAYOUT_CELADON_CITY"
GRASS = [0x8]


def celadon_block(name, x, y, cells, rows, roof_front, vent=None, back=16, course=(24, 32), top0=14,
                  tail=(8, 14), plain=(26, 34), **extra):
    w, front = cells * 16, rows * 16
    top = front - roof_front
    pieces, units = None, []
    if vent:
        v0, v1 = vent
        shift = -((v0 - 8) // 8) * 8
        pieces = [(0, v0, None), (v0, v1, shift), (v1, w, None)]
        units = [dict(x=(v0 + 2, v1 - 2), front=top + 4 + top0 + 16, deep=14, high=6,
                      side=(v0 + 2, top0 + 10, v0 + 4, top0 + 16))]
    return kit.building(
        name, CELADON, (x, y, cells, rows), GRASS,
        walls=dict(x=(0, w), front=front, back=back, rows=(roof_front, front), top=top,
                   side=(plain[0], roof_front + 4, plain[1], roof_front + 16), post=None),
        roof=dict(shape="flat", x=(0, w), cornice=(roof_front - 4, roof_front), top=(top0, roof_front - 4),
                  course=course, tail=tail, rim=(0, roof_front - 4, 4, roof_front), pieces=pieces),
        units=units,
        exact=[(0, top0, w, front)], **extra)


CELADON_PC = center("celadon_pc", CELADON, 46, 7, GRASS)

CG_WALLS = dict(x=(1, 127), front=72, back=16, rows=(46, 72), top=26, side=(32, 50, 40, 60), post=None)
CG_ROOF = dict(shape="flat_angled", x=(0, 128), top_x=(6, 122), eave_y=26, top_y=34,
               top=(4, 40), course=(8, 16), tail=(0, 4), end_rows=(4, 40))
CG_RECT = (8, 26, 8, 5)


def celadon_gym_parts():
    w = dict(CG_WALLS, front=68, side=kit.plain_rect(kit.rect_art(CELADON, CG_RECT), CG_WALLS["side"], CG_WALLS["x"],
                                                     CG_WALLS["rows"]))
    facade = kit.Bevel("facade", [(1, 68), (5, 72), (123, 72), (127, 68)], 0, 26, (8, 36, 71), open_top=True)
    return kit.walls_parts(w) + [facade] + kit.roof_parts(CG_ROOF, CG_WALLS) + [
        box("porch", 40, 70, 80, 8, 16, (64, 80), (56, 64), (40, 64, 43, 72), top=Proj(63, 64)),
        panel("emblem", 40, 70, 78, 2, (50, 64))]


CELADON_GYM = kit.building("celadon_gym", CELADON, CG_RECT, GRASS, walls=CG_WALLS, roof=CG_ROOF,
                           exact=[(1, 46, 127, 72), (40, 64, 70, 80), (6, 4, 122, 46)], owned=own(8, 5))
CELADON_GYM["parts"] = celadon_gym_parts

CELADON_HALL = kit.building(
    "celadon_hall", CELADON, (24, 16, 6, 3), GRASS,
    walls=dict(x=(1, 95), front=48, back=16, rows=(32, 48), top=16,
               side=(16, 34, 22, 44), post=None),
    roof=dict(shape="flat_angled", x=(0, 96), top_x=(11, 82), eave_y=16, top_y=24,
              top=(2, 26), course=(10, 18), tail=(0, 2), end_rows=(2, 26)),
    exact=[(1, 33, 95, 48), (11, 2, 82, 30)], owned=own(6, 3))


ROUTE16_HOUSE = kit.building(
    "route16_house", "LAYOUT_ROUTE16", (9, 3, 5, 3), [0x9],
    walls=dict(x=(1, 79), front=48, back=0, rows=(32, 48), top=16,
               side=(24, 34, 30, 42), post=None),
    roof=dict(shape="flat_angled", x=(0, 80), top_x=(11, 66), eave_y=16, top_y=24,
              top=(2, 26), course=(10, 18), tail=(0, 2), end_rows=(8, 26)),
    exact=[(1, 33, 79, 48), (11, 2, 66, 30)], owned=own(5, 3))

ROUTE16_GATE = kit.building(
    "route16_gate", "LAYOUT_ROUTE16", (21, 3, 6, 12), [0x9],
    walls=dict(x=(0, 96), front=192, back=0, rows=(144, 192), top=48,
               side=(12, 160, 28, 176), post=(0, 144, 8, 192)),
    roof=dict(shape="flat", x=(0, 96), cornice=(138, 144), top=(2, 138), course=(16, 32), tail=(0, 2),
              rim=(0, 138, 8, 144)),
    exact=[(0, 2, 96, 192)], owned=own(6, 12))


def game_corner(name, x, y, cells, rows):
    w, front = cells * 16, rows * 16
    upper = front - 6
    return with_parts(kit.building(
        name, CELADON, (x, y, cells, rows), GRASS,
        walls=dict(x=(0, w), front=upper, back=16, rows=(10, upper), top=upper - 10,
                   side=(17, 14, 23, front - 34), post=None),
        roof=dict(shape="flat", x=(0, w), cornice=(8, 10), top=(6, 8), course=(8, 9), rim=(4, 8, 8, 10),
                  pieces=[(0, 8, 8), (8, w - 8, None), (w - 8, w, -8)]),
        exact=[(0, 14, w, front), (2, 10, w - 2, 14)], owned=own(cells, rows)),
        lambda: [kit.Bevel("ground_floor", [(1, upper), (7, front), (w - 7, front), (w - 1, upper)], 0, 24,
                           (8, 15, front - 1))])


DEPT_STORE = with_parts(kit.building(
    "celadon_dept_store", CELADON, (9, 5, 9, 10), GRASS,
    walls=dict(x=(0, 144), front=160, back=16, rows=(72, 160), top=88,
               side=(2, 90, 8, 150), post=None),
    roof=dict(shape="flat", x=(0, 144), cornice=(64, 72), top=(6, 64), course=(24, 40), tail=(2, 6),
              rim=(0, 64, 4, 72),
              pieces=[(0, 32, None), (32, 56, -24), (56, 80, -48), (80, 104, -72), (104, 112, -96),
                      (112, 144, None)]),
    units=[dict(x=(32, 112), front=152, deep=34, high=16, side=(32, 40, 36, 56))],
    exact=[(0, 16, 144, 136), (0, 136, 32, 160), (48, 136, 96, 160), (112, 136, 144, 160), (2, 6, 142, 16)],
    owned=own(9, 10)),
    lambda: [Canopy("awning_%d" % x, x, x + 16, 160, 24, (170, 17), 14, (137, 141), (141, 144), (), (144, 152),
                    (128, 136, 14, 24)) for x in (32, 96)])


PRIZE_FLOOR = ("d5a400", "e6b400", "e6c541", "b46200", "cd8b00", "c57b00")
PRIZE_WALL = ("ffffff", "b4b4a4", "d5e6ee", "accdee", "7ba4ee")


def prize_room():
    fl, wall = PRIZE_FLOOR, PRIZE_WALL
    return [
        piece("case_nw", [(16, 6, 48, 42)], 22, leave=wall + fl, back=28, side="plain"),
        piece("case_ne", [(96, 6, 128, 42)], 22, leave=wall + fl, back=28, side="plain"),
        piece("counter", [(0, 24, 16, 63), (128, 24, 144, 63), (14, 44, 130, 63)], 10, leave=fl,
              plan=[(0, 34), (16, 34), (16, 54), (128, 54), (128, 34), (144, 34), (144, 63), (0, 63)]),
        piece("case_sw", [(0, 82, 31, 121)], 22, leave=fl, solid=True, side="plain"),
        piece("case_se", [(112, 82, 143, 121)], 22, leave=fl, solid=True, side="plain"),
    ] + room_shell(144, 144, 28, side=(128, 0, 144, 24))


PRIZE_ROOM = dict(name="celadon_prize_room_inside", rect=(0, 0, 9, 9),
                  stop=("MAP_CELADON_CITY_GAME_CORNER_PRIZE_ROOM", 4, 7), interior=dict(
                      layout="LAYOUT_CELADON_CITY_GAME_CORNER_PRIZE_ROOM", ground=[0x291],
                      pieces=own_shell(prize_room())))


def inset_room(x0, x1, h, plain_x):
    side = (plain_x * 16, 0, plain_x * 16 + 16, 32)
    a, b, d = x0 * 16, x1 * 16, h * 16
    return [piece("wall", [(a, 0, b, 32)], 32, fill=16, foot=32, side=side),
            piece("side_w", [], 32, side=side, walls=[((a, d), (a, 32))]),
            piece("side_e", [], 32, side=side, walls=[((b, 32), (b, d))])]


def split_room(w, h, px):
    pieces = plain_room(w, h, px, True)
    if w * 16 <= 288:
        return pieces
    wall = pieces[0]
    half = w // 2 * 16
    return [piece("wall_w", [(0, 0, half, 32)], 32, fill=16, foot=32, side=wall["side"]),
            piece("wall_e", [(half, 0, w * 16, 32)], 32, fill=16, foot=32, side=wall["side"])] + pieces[1:]


SILPH_FACE = ("ffffff", "d5d5b4", "b473a4", "b4b4a4", "9494a4", "7b7b7b", "eeb4de", "52526a")
SILPH_FLOOR = ("83bdc5", "acdee6", "6a9ca4")


PIXELS = {}


def pixels(layout):
    if layout not in PIXELS:
        art = LayoutArt(layout)
        cells = {}
        rows = [[None] * (art.w * 16) for _ in range(art.h * 16)]
        for cy in range(art.h):
            for cx in range(art.w):
                m = art.metatile(cx, cy)
                if m not in cells:
                    data = list(art.cell_image(m).convert("RGB").get_flattened_data())
                    cells[m] = ["%02x%02x%02x" % p for p in data]
                px = cells[m]
                for j in range(16):
                    rows[cy * 16 + j][cx * 16:cx * 16 + 16] = px[j * 16:j * 16 + 16]
        PIXELS[layout] = (art, rows)
    return PIXELS[layout]


def maze_blocks(layout, face, floor, side, most=288, tops=("000000",), white="ffffff", bare=False, minrun=1):
    art, rows = pixels(layout)
    W, H = art.w * 16, art.h * 16
    tw, th = W // 8, H // 8

    def count(tx, ty, cols):
        return sum(rows[ty * 8 + j][tx * 8 + i] in cols for j in range(8) for i in range(8))

    kind = {}
    for ty in range(th):
        for tx in range(tw):
            if count(tx, ty, tops) >= 32:
                kind[tx, ty] = "B"
            elif count(tx, ty, floor) >= 40:
                kind[tx, ty] = "."
            elif count(tx, ty, face) >= 16:
                kind[tx, ty] = "F"
            else:
                kind[tx, ty] = "o"
    top = {k for k, v in kind.items() if v == "B"}
    top |= {(tx, ty) for (tx, ty), v in kind.items() if v == "F" and count(tx, ty, (white,)) >= 32
            and ((tx - 1, ty) in top or (tx + 1, ty) in top)}
    runs = {}
    for tx in range(tw):
        ty = 0
        while ty < th:
            fresh = bare and kind[tx, ty] == "F" and (tx, ty) not in top and (
                ty == 0 or kind[tx, ty - 1] not in "FB")
            if (tx, ty) in top or (ty == 0 and kind[tx, ty] == "F") or fresh:
                y0 = ty
                while ty < th and (tx, ty) in top:
                    ty += 1
                if 0 < ty - y0 < minrun and ty < th:
                    continue
                f0 = ty
                while ty < th and ty - f0 < 4 and kind[tx, ty] == "F" and (tx, ty) not in top:
                    ty += 1
                foot = H if ty >= th else ty * 8
                start = f0 * 8 if ty > f0 else max(y0 * 8, foot - 32)
                if fresh and f0 == y0 and ty - f0 > 1:
                    start = y0 * 8 + 4
                runs.setdefault((y0 * 8, start, foot), []).append(tx)
            else:
                ty += 1
    out = []
    for (y0, start, foot), txs in sorted(runs.items()):
        if foot - start < 12:
            continue
        txs.sort()
        groups, cur = [], [txs[0]]
        for t in txs[1:]:
            if t == cur[-1] + 1 and (t - cur[0] + 1) * 8 <= most:
                cur.append(t)
            else:
                groups.append(cur)
                cur = [t]
        groups.append(cur)
        for g in groups:
            x0, x1 = g[0] * 8, g[-1] * 8 + 8
            out.append(piece("block_%d_%d" % (x0, y0), [(x0, y0, x1, foot)], foot - start, fill=16, foot=foot,
                             side=side, solid=True))
    return out


def maze_room(name, layout, ground, side, face, floor, stop=None, drop=(), extra=(), zw=None, ze=None, cap=False, **kw):
    art = LayoutArt(layout)
    blocks = [b for b in maze_blocks(layout, face, floor, side, **kw)
              if not any(b["shape"][0][0] < d[2] and b["shape"][0][2] > d[0]
                         and b["shape"][0][1] < d[3] and b["shape"][0][3] > d[1] for d in drop)]
    W, H = art.w * 16, art.h * 16
    for b in blocks:
        x0, y0, x1, _ = b["shape"][0]
        if cap and y0 == 0 and b["foot"] == 32:
            b.update(back=0, top=DEPT_CAP)
    zw = zw or max([b["foot"] for b in blocks if b["shape"][0][0] == 0] + [32])
    ze = ze or max([b["foot"] for b in blocks if b["shape"][0][2] == W] + [32])
    shell = ([piece("side_w", [], 32, side=side, walls=[((0, H), (0, zw))])] if zw < H else []) + \
        ([piece("side_e", [], 32, side=side, walls=[((W, ze), (W, H))])] if ze < H else [])
    spec = dict(name=name, rect=(0, 0, art.w, art.h),
                interior=dict(layout=layout, ground=[ground], pieces=own_shell(blocks + list(extra) + shell)))
    if stop:
        spec["stop"] = stop
    return spec


def silph_room(n, stop):
    layout = "LAYOUT_SILPH_CO_%s" % n
    art = LayoutArt(layout)
    side = next((16 * x, 16 * y, 16 * x + 16, 16 * y + 32) for y in range(art.h - 1) for x in range(art.w)
                if art.metatile(x, y) == 0x330 and art.metatile(x, y + 1) == 0x338)
    shell = plain_room(art.w, art.h, 0, True)[1:]
    for pc in shell:
        pc["side"] = side
    blocks = maze_blocks(layout, SILPH_FACE, SILPH_FLOOR, side)
    back = [b for b in blocks if b["shape"][0][1] == 0]
    for b in back:
        x0, _, x1, foot = b["shape"][0]
        nbr = [o for o in back if o["foot"] > foot and (o["shape"][0][2] == x0 or o["shape"][0][0] == x1)]
        deep = min(nbr, key=lambda o: o["foot"]) if nbr else None
        if deep and x1 - x0 == 16:
            b.update(shape=[(x0, 0, x1, deep["foot"])], foot=deep["foot"], height=deep["height"])
    return dict(name="cs_room_silph_co_%s" % n.lower(), rect=(0, 0, art.w, art.h), stop=("MAP_SILPH_CO_%s" % n,) + stop,
                interior=dict(layout=layout, ground=[0x334], pieces=own_shell(blocks + shell)))


SILPH_DOORS = {
    "2F": [(5, 8, "H"), (5, 15, "H")], "3F": [(9, 11, "V"), (20, 11, "V")], "4F": [(3, 16, "H"), (14, 11, "H")],
    "5F": [(7, 8, "V"), (7, 17, "V"), (18, 12, "V")], "6F": [(5, 14, "V")],
    "7F": [(11, 8, "H"), (24, 7, "H"), (25, 13, "H")], "8F": [(5, 9, "V")],
    "9F": [(2, 9, "V"), (12, 15, "V"), (21, 6, "H"), (21, 12, "H")], "10F": [(12, 11, "H")], "11F": [(5, 16, "H")],
}


def silph_doors(n):
    # data/scripts/silphco_doors.inc:11
    draw, pieces = {}, []
    for (x, y, kind) in SILPH_DOORS[n]:
        X, Y = x * 16, y * 16
        if kind == "H":
            draw.update({(x, y): 0x3B0, (x + 1, y): 0x3B1, (x, y + 1): 0x3B8, (x + 1, y + 1): 0x3B9,
                         (x + 1, y + 2): 0x335})
            pieces.append(piece("gate_%d_%d" % (x, y), [(X, Y + 4, X + 32, Y + 28)], 20, solid=True, side="plain",
                                when=(x, y, 0x3B0)))
        else:
            draw.update({(x + i, y + j): 0x3C0 + 2 * j + i for j in range(3) for i in range(2)})
            pieces += [piece("gate_%d_%d" % (x, y), [(X + 12, Y, X + 20, Y + 40)], 16, solid=True,
                             side="plain", when=(x, y, 0x3C0)),
                       piece("gate_%d_%d_foot" % (x, y), [(X, Y + 40, X + 32, Y + 48)], 8, solid=True,
                             side="plain", when=(x, y + 2, 0x3C4))]
    art = LayoutArt("LAYOUT_SILPH_CO_%s" % n)
    return dict(name="cs_room_silph_co_%s_doors" % n.lower(), rect=(0, 0, art.w, art.h),
                interior=dict(layout="LAYOUT_SILPH_CO_%s" % n, ground=[0x334], pieces=pieces, draw=draw))


SILPH_ROOMS = [silph_room(n, xy) for n, xy in (
    ("1F", (18, 7)), ("2F", (18, 12)), ("3F", (24, 11)), ("4F", (23, 6)), ("5F", (16, 13)), ("6F", (15, 10)),
    ("7F", (4, 17)), ("8F", (25, 10)), ("9F", (22, 16)), ("10F", (6, 10)), ("11F", (6, 9)))]

DEPT_FACE = ("9c8bac", "f6ffff", "52526a", "737b83", "d5cde6", "cdacde", "e6e6ee")
DEPT_FLOOR = ("e6c5ee", "cdb4d5", "eea452", "eeb452", "cd9452", "ac7b52", "cd8341", "d59441", "838383")
CONDO_FACE = ("cdcdd5", "ffffff", "acaca4", "eeeef6", "6aac73", "7b7b7b", "9ccd8b", "52526a")
CONDO_FLOOR = ("739cc5", "5a7bb4", "41629c")
SGYM_FACE = ("cdacf6", "ffffff", "b48bde", "decdff", "7b7b83", "f6a473", "ffe694", "94949c")
SGYM_FLOOR = ("8394c5", "6a7bac", "9cace6")

DEPT_CAP = (1, 0, 7, 28)
DEPT_LIFT = piece("block_96_0", [(96, 0, 112, 32)], 28, fill=16, foot=32, side=(48, 0, 64, 32), solid=True,
                  top=DEPT_CAP, back=0)

D2_ARM = [(32, 83), (48, 83)]


def dept_corner(side, foot, notch=None):
    h = foot - 60
    if side == "w":
        plan = [(0, h), (16, h), (16, 52 + h), (48, 52 + h)] + (
            [(48, notch + 0.1), (32, notch + 0.1), (32, foot)] if notch else [(48, foot)]) + [(0, foot)]
        return piece("corner_w", [(0, 0, 16, 52), (0, 52, 48, foot)], h, side=(48, 0, 64, 32), plan=plan)
    return piece("corner_e", [(192, 0, 208, 52), (160, 52, 208, foot)], h, side=(48, 0, 64, 32),
                 plan=[(192, h), (208, h), (208, foot), (160, foot), (160, 52 + h), (192, 52 + h)])


DEPT_EAST_FOOT = {"2F": 71, "3F": 87, "4F": 71, "5F": 71}
DEPT_CORNER_DROP = [(0, 33, 48, 80), (0, 0, 16, 33), (160, 33, 208, 80), (192, 0, 208, 33)]
DEPT_WELL = {"2F": (16, 32, 32, 40), "3F": (176, 32, 192, 40), "4F": (16, 32, 32, 40), "5F": (176, 32, 192, 40)}


def dept_plates(f):
    return [kit.plate("plate_well_w", [(16, 52, 48, 79)], side=DEPT_WELL[f]),
            kit.plate("plate_well_e", [(160, 52, 192, DEPT_EAST_FOOT[f] - 8)], side=DEPT_WELL[f])]


DEPT_COUNTERS = {
    "2F": dict(drop=[(0, 136, 48, 160)], extra=[
        piece("counter", [(32, 75, 48, 160), (0, 139, 32, 160)], 8, leave=DEPT_FLOOR,
              plan=D2_ARM + [(48, 160), (0, 160), (0, 147), (32, 147)])]),
    "3F": dict(drop=[(128, 120, 208, 192)], extra=[
        piece("counter", [(128, 123, 208, 144), (128, 144, 144, 192), (192, 144, 208, 192), (144, 171, 192, 192)],
              8, leave=DEPT_FLOOR,
              plan=[(128, 136), (129, 136), (129, 134), (130, 134), (130, 133), (131, 133), (131, 132), (133, 132),
                    (133, 131), (203, 131), (203, 132), (205, 132), (205, 133), (206, 133), (206, 134), (207, 134),
                    (207, 136), (208, 136), (208, 192), (128, 192), (128, 179), (192, 179), (192, 144), (144, 144),
                    (144, 178.9), (128, 178.9)])]),
}

MAZE_ROOMS = [
    maze_room("cs_room_celadon_city_department_store_%s" % f.lower(), "LAYOUT_CELADON_CITY_DEPARTMENT_STORE_" + f,
              0x2c0, (48, 0, 64, 32), DEPT_FACE, DEPT_FLOOR, white="f6ffff", bare=True,
              drop=DEPT_COUNTERS.get(f, {}).get("drop", []) + [(96, 0, 112, 40)] + DEPT_CORNER_DROP,
              extra=DEPT_COUNTERS.get(f, {}).get("extra", []) + [
                  DEPT_LIFT, dept_corner("w", 87, 83 if f == "2F" else None),
                  dept_corner("e", DEPT_EAST_FOOT[f])] + dept_plates(f), zw=87, ze=DEPT_EAST_FOOT[f], cap=True)
    for f in ("2F", "3F", "4F", "5F")
] + [
    maze_room("cs_room_celadon_city_condominiums_%s" % f.lower(), "LAYOUT_CELADON_CITY_CONDOMINIUMS_" + f,
              0x281, (48, 0, 64, 32), CONDO_FACE, CONDO_FLOOR)
    for f in ("1F", "2F", "3F")
] + [
    maze_room("cs_room_saffron_city_gym", "LAYOUT_SAFFRON_CITY_GYM", 0x281, (32, 0, 48, 32), SGYM_FACE, SGYM_FLOOR,
              tops=("52526a",), bare=True, minrun=3),
]

ROOM_STOPS = {
    "LAYOUT_ENTRANCE_2F": ("MAP_ROUTE16_NORTH_ENTRANCE_2F", 10, 8),
}

ROOM_DEPTH = {"LAYOUT_CELADON_CITY_GYM": 19}

ROOMS = [
    dict(name="cs_room_" + layout[len("LAYOUT_"):].lower(), rect=(0, 0, w, h),
         interior=dict(layout=layout, ground=[ground],
                       pieces=own_shell(split_room(w, ROOM_DEPTH.get(layout, h), px) if (x0, x1) == (0, w)
                                        else inset_room(x0, x1, h, px))),
         **({"stop": ROOM_STOPS[layout]} if layout in ROOM_STOPS else {}))
    for layout, w, h, ground, x0, x1, px in (
        ("LAYOUT_CELADON_CITY_HOTEL", 17, 11, 0x29e, 0, 17, 3),
        ("LAYOUT_CELADON_CITY_RESTAURANT", 15, 11, 0x2d4, 0, 15, 4),
        ("LAYOUT_SAFFRON_CITY_COPYCATS_HOUSE_1F", 13, 10, 0xa9, 1, 13, 6),
        ("LAYOUT_SAFFRON_CITY_COPYCATS_HOUSE_2F", 12, 9, 0xa9, 1, 12, 9),
        ("LAYOUT_SAFFRON_CITY_POKEMON_TRAINER_FAN_CLUB", 11, 17, 0x288, 0, 11, 5),
        ("LAYOUT_ENTRANCE_2F", 13, 11, 0x281, 1, 12, 2),
        ("LAYOUT_CELADON_CITY_CONDOMINIUMS_ROOF_ROOM", 10, 9, 0x29e, 0, 10, 1),
        ("LAYOUT_CELADON_CITY_GYM", 13, 20, 0x2a5, 0, 13, 2),
    )
]

DOJO_FLOOR = ("ded58b", "b4ac62", "9c9452")
DOJO_WALL = ("9cbd83", "73a46a", "eeffee", "cde6c5")
R16_FLOOR = ("dec56a", "bda452", "e6de9c", "739cb4")
LIFT_FLOOR = ("e69441", "b46218", "ffcd8b", "e6ac5a")
DR_FLOOR = ("d5debd", "b4bda4", "bdc5d5", "9cacac")
CR_FLOOR = ("b4bd83", "8b945a", "737373")


def room(name, layout, w, h, ground, pieces, stop=None):
    spec = dict(name=name, rect=(0, 0, w, h), interior=dict(layout=layout, ground=[ground], pieces=own_shell(pieces)))
    if stop:
        spec["stop"] = stop
    return spec


D1_SIDE = (64, 0, 80, 32)
D1_LEDGE = (16, 62, 32, 84)
D1_FLOOR = ("eea452", "d59441", "cd8341", "eeb452")

B7_ROOMS = [
    room("cs_room_celadon_city_department_store_1f", "LAYOUT_CELADON_CITY_DEPARTMENT_STORE_1F", 13, 16, 0x2c0, [
        piece("machines", [(176, 72, 208, 104)], 16, back=88, leave=D1_FLOOR, solid=True, side="plain"),
        piece("ledge_w", [(0, 52, 64, 84)], 22, fill=16, foot=84, side=D1_LEDGE),
        piece("ledge_e", [(160, 52, 208, 72), (160, 72, 176, 84)], 22, fill=16, foot=84, side=(162, 62, 176, 84)),
        piece("wall", [(16, 0, 176, 32)], 32, fill=16, foot=32, side=D1_SIDE),
        piece("side_w", [], 32, side=D1_SIDE, walls=[((16, 74), (16, 32))]),
        piece("side_e", [], 32, side=D1_SIDE, walls=[((176, 32), (176, 74))]),
    ]),
    room("cs_room_saffron_city_dojo", "LAYOUT_SAFFRON_CITY_DOJO", 13, 16, 0x2c0, [
        piece("rail_w", [(64, 22, 80, 108)], 24, leave=DOJO_FLOOR + DOJO_WALL, against=32, solid=True, side="plain"),
        piece("rail_e", [(128, 22, 144, 108)], 24, leave=DOJO_FLOOR + DOJO_WALL, against=32, solid=True,
              side="plain"),
    ] + inset_room(1, 12, 16, 1)),
    room("cs_room_route16_north_entrance_1f", "LAYOUT_ROUTE16_NORTH_ENTRANCE_1F", 13, 18, 0x284, [
        piece("partition", [(16, 88, 208, 128)], 30, fill=16, foot=128, side=(32, 100, 48, 124)),
        piece("counter_n", [(16, 136, 208, 160)], 10, leave=R16_FLOOR, solid=True, side="plain"),
        piece("counter_s", [(16, 232, 128, 256), (112, 232, 128, 288)], 10, leave=R16_FLOOR, solid=True,
              side="plain"),
    ] + inset_room(1, 12, 18, 1)),
    room("cs_room_celadon_city_department_store_elevator", "LAYOUT_CELADON_CITY_DEPARTMENT_STORE_ELEVATOR", 5, 7,
         0x2ee, [
             piece("rail", [(12, 36, 68, 48)], 12, foot=52, back=48, leave=("52526a",), through=True,
                   side="plain"),
             piece("panel", [(2, 22, 14, 48)], 26, foot=52, back=48, side="plain"),
             piece("wall", [(0, 0, 80, 48)], 48, fill=16, foot=48, side=(70, 0, 80, 48)),
             piece("side_w", [], 48, side=(70, 0, 80, 48), walls=[((0, 112), (0, 48))]),
             piece("side_e", [], 48, side=(70, 0, 80, 48), walls=[((80, 48), (80, 112))]),
         ]),
    room("cs_room_celadon_city_department_store_roof", "LAYOUT_CELADON_CITY_DEPARTMENT_STORE_ROOF", 19, 14, 0x2b8, [
        piece("rail_n", [(12, 24, 160, 40)], 12, card=True, through=True, leave=DR_FLOOR + ("9cd5ff",)),
        piece("rail_s", [(8, 138, 288, 162)], 16, card=True, through=True, leave=DR_FLOOR),
        piece("vending", [(160, 32, 208, 64)], 24, leave=DR_FLOOR, solid=True, side="plain", back=56,
              top=(161, 32, 207, 34)),
        piece("stairhouse_a", [(208, 8, 256, 64)], 28, solid=True, side="plain", leave=("9cd5ff",)),
        piece("stairhouse_b", [(256, 0, 288, 128)], 28, fill=16, foot=128, side="plain", leave=("9cd5ff",)),
    ], stop=("MAP_CELADON_CITY_DEPARTMENT_STORE_ROOF", 8, 6)),
    room("cs_room_celadon_city_condominiums_roof", "LAYOUT_CELADON_CITY_CONDOMINIUMS_ROOF", 14, 23, 0x306, [
        piece("rim_n", [(0, 0, 224, 24)], 8, fill=16, foot=24, side=(16, 16, 32, 24)),
        piece("vent", [(116, 20, 124, 252)], 10, leave=CR_FLOOR, solid=True, side="plain"),
        piece("roof_house", [(16, 96, 80, 208)], 32, fill=16, foot=208, side="plain"),
        piece("fence", [(16, 240, 128, 264)], 14, card=True, through=True, leave=CR_FLOOR),
        piece("planter", [(176, 64, 208, 96)], 12, leave=CR_FLOOR, solid=True, side="plain",
              at=[(11, 6), (11, 8), (11, 10), (1, 16)]),
    ], stop=("MAP_CELADON_CITY_CONDOMINIUMS_ROOF", 9, 14)),
]

GC_SIDE = (160, 0, 176, 32)
GCF = ("d5a400", "e6b400", "e6c541", "b46200", "c57b00", "cd8b00")
GC_WALL = ("accdee", "838383", "52526a", "8b5ac5", "7ba4ee", "d5e6ee")
GC_CHAIRS = [(x, y) for x in (1, 4, 7, 10, 13, 16) for y in (6, 7, 8, 9, 10)]

GAME_CORNER_ROOM = dict(name="cs_room_celadon_city_game_corner", rect=(0, 0, 18, 15), interior=dict(
    layout="LAYOUT_CELADON_CITY_GAME_CORNER", ground=[0x291], pieces=own_shell([
        piece("slots", [(80, 82, 112, 176)], 20, leave=GCF, solid=True, side="plain", at=[(11, 5)]),
        piece("slots_w", [(0, 82, 16, 176)], 20, leave=GCF, solid=True, side="plain"),
        piece("slots_e", [(272, 82, 288, 176)], 20, leave=GCF, solid=True, side="plain"),
        piece("chair", [(17, 95, 31, 112)], 8, leave=GCF, solid=True, side="plain",
              at=[c for c in GC_CHAIRS[1:] if c[0] % 6 == 1]),
        piece("chair_w", [(65, 95, 79, 112)], 10, leave=GCF, solid=True, side="plain",
              at=[c for c in GC_CHAIRS[1:] if c[0] % 6 == 4 and c != (4, 6)]),
        piece("counter", [(16, 24, 32, 63), (144, 24, 160, 63), (30, 44, 146, 63)], 10,
              leave=tuple(c for c in GCF if c != "b46200"), claim=[(63, 44, 64, 45), (112, 44, 113, 45)],
              plan=[(16, 34), (32, 34), (32, 54), (144, 54), (144, 34), (160, 34), (160, 63), (16, 63)]),
        piece("case_w", [(32, 6, 64, 42)], 22, leave=PRIZE_WALL + GCF, back=28, side="plain"),
        piece("case_e", [(112, 6, 144, 42)], 22, leave=PRIZE_WALL + GCF, back=28, side="plain"),
        piece("counter_e", [(224, 48, 288, 76)], 14, leave=GCF, solid=True, side="plain"),
        kit.clear_floor(piece("plant_n", [(0, 16, 16, 48)], 26, card=True, leave=GCF + GC_WALL)),
        kit.clear_floor(piece("plant_s", [(0, 196, 16, 224)], 26, card=True, leave=GCF)),
        piece("poster", [(272, 194, 288, 224)], 20, leave=GCF, solid=True, side="plain"),
        piece("wall_c", [(16, 0, 160, 28)], 28, fill=16, foot=28, side=GC_SIDE),
        piece("wall", [(0, 0, 16, 32), (160, 0, 288, 32)], 32, fill=16, foot=32, side=GC_SIDE),
        piece("side_w", [], 32, side=GC_SIDE, walls=[((0, 240), (0, 32))]),
        piece("side_e", [], 32, side=GC_SIDE, walls=[((288, 32), (288, 240))])])))

LEAF = ("a4ffb4", "6ac56a")


def plants_in(layout, ground, extra=()):
    art, rows = pixels(layout)
    floor = {"%02x%02x%02x" % p for p in art.cell_image(ground).convert("RGB").get_flattened_data()} | set(extra)

    def px(x, y):
        return rows[y][x]

    def leaves(cx, cy):
        return sum(px(cx * 16 + i, cy * 16 + j) in LEAF for j in range(16) for i in range(16))

    out, used = [], set()
    for cy in range(2, art.h):
        for cx in range(art.w):
            if (cx, cy) in used or leaves(cx, cy) < 40:
                continue
            cells = [(cx, cy)]
            if cy + 1 < art.h and leaves(cx, cy + 1) >= 8:
                cells.append((cx, cy + 1))
            used.update(cells)
            pts = [(x, y) for (a, b) in cells for y in range(b * 16, b * 16 + 16) for x in range(a * 16, a * 16 + 16)
                   if px(x, y) not in floor]
            if not pts:
                continue
            x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)
            x1, y1 = max(p[0] for p in pts) + 1, max(p[1] for p in pts) + 1
            out.append(kit.clear_floor(piece("plant_%d_%d" % (cx, cy), [(x0, y0, x1, y1)], 26, card=True,
                                             leave=tuple(floor))))
    return out


def furnish(spec, extra=()):
    it = spec["interior"]
    it["pieces"] = plants_in(it["layout"], it["ground"][0], extra) + it["pieces"]
    return spec


def blocked_cells(art):
    import voxel_building as vb
    import voxel_cells as vc
    water = set()
    for which, ts in enumerate((art.primary, art.secondary)):
        if ts in vc.ATTRIBUTES:
            water |= {k + which * vb.NUM_PRIMARY for k, a in enumerate(vc.read_u16(vc.ATTRIBUTES[ts]))
                      if (a & 0xFF) in vc.WATER}
    return {(x, y) for y in range(art.h) for x in range(art.w)
            if (art.blocks[y * art.w + x] >> 10) & 3 and art.metatile(x, y) not in water}


def covered_cells(pieces, W, H):
    out = set()
    for pc in pieces:
        boxes = list(pc.get("shape") or [])
        for wall in pc.get("walls", ()):
            (xa, za), (xb, zb) = wall[0], wall[1]
            xa, xb = min(int(xa), W - 1), min(int(xb), W - 1)
            za, zb = min(int(za), H - 1), min(int(zb), H - 1)
            boxes.append((min(xa, xb), min(za, zb), max(xa, xb) + 1, max(za, zb) + 1))
        for (a, b, c, d) in boxes:
            for cy in range(int(b) // 16, (int(d) - 1) // 16 + 1):
                for cx in range(int(a) // 16, (int(c) - 1) // 16 + 1):
                    out.add((cx, cy))
            for (ax, ay) in pc.get("at", ()):
                out |= {(ax + i, ay + j) for j in range((int(d) - int(b) + 15) // 16)
                        for i in range((int(c) - int(a) + 15) // 16)}
        out |= set(pc.get("cells", ()))
    return out


def fill_blocked(spec, outside=None):
    it = spec["interior"]
    art, rows = pixels(it["layout"])
    W, H = art.w * 16, art.h * 16
    tiles = [["%02x%02x%02x" % p for p in art.cell_image(g).convert("RGB").get_flattened_data()] for g in it["ground"]]
    floor = {c for t in tiles for c in t}
    covered = covered_cells(it["pieces"], W, H)
    blocked = blocked_cells(art)
    todo = sorted((blocked - covered) | {c for c in blocked if outside and outside(*c)}, key=lambda c: (c[1], c[0]))

    def plain(x, y):
        px = [rows[y * 16 + j][x * 16 + i] for j in range(16) for i in range(16)]
        if sum(c == "000000" for c in px) >= 200 or (outside and outside(x, y)) or y == art.h - 1:
            return True
        return any(sum(px[k] == t[k] for k in range(256)) >= 240 for t in tiles)

    void = [c for c in todo if plain(*c)]
    things = set(todo) - set(void)
    out = []
    for y in sorted({c[1] for c in void}):
        xs = sorted(c[0] for c in void if c[1] == y)
        runs = [[xs[0], xs[0]]]
        for x in xs[1:]:
            if x == runs[-1][1] + 1:
                runs[-1][1] = x
            else:
                runs.append([x, x])
        for (x0, x1) in runs:
            z = y * 16 + 8
            out.append(dict(piece("void_%d_%d" % (x0, y), [], 0, side="void", walls=[((x1 * 16 + 15, z), (x0 * 16, z))]),
                            alone=True))
    groups = []
    for y in sorted({c[1] for c in things}):
        xs = sorted(c[0] for c in things if c[1] == y)
        runs = [[xs[0], xs[0]]]
        for x in xs[1:]:
            if x == runs[-1][1] + 1:
                runs[-1][1] = x
            else:
                runs.append([x, x])
        for (x0, x1) in runs:
            prev = next((g for g in groups if g[0] == (x0, x1) and g[2] == y - 1), None)
            if prev:
                prev[2] = y
            else:
                groups.append([(x0, x1), y, y])
    for ((gx0, gx1), gy0, gy1) in groups:
        group = [(x, y) for y in range(gy0, gy1 + 1) for x in range(gx0, gx1 + 1)]
        pts = [(x * 16 + i, y * 16 + j) for (x, y) in group for j in range(16) for i in range(16)
               if rows[y * 16 + j][x * 16 + i] not in floor]
        if not pts:
            z = gy1 * 16 + 8
            out.append(dict(piece("void_%d_%d" % (gx0, gy0), [], 0, side="void",
                                  walls=[((gx1 * 16 + 15, z), (gx0 * 16, z)), ((gx0 * 16, gy0 * 16), (gx0 * 16, z))]),
                            alone=True))
            continue
        x0, x1 = min(p[0] for p in pts), max(p[0] for p in pts) + 1
        y0, y1 = min(p[1] for p in pts), max(p[1] for p in pts) + 1
        top = y0
        ring = {(x, y) for (gx, gy) in group for x in range(gx - 1, gx + 2) for y in range(gy - 2, gy + 2)
                if 0 <= x < art.w and 0 <= y < art.h and (x, y) not in blocked}
        around = collections.Counter(rows[y * 16 + j][x * 16 + i] for (x, y) in ring for j in range(16) for i in range(16))
        inside = collections.Counter(rows[y * 16 + j][x * 16 + i] for (x, y) in group for j in range(16) for i in range(16))
        na, ni = max(1, sum(around.values())), sum(inside.values())
        near = {c for c, n in around.items() if n * 33 >= na and inside[c] * na <= n * ni * 1.5}
        leave = floor | near
        room = floor | {c for c, n in around.items() if n * 33 >= na}
        core = [(x, y) for (x, y) in pts if rows[y][x] not in room]
        if core:
            x0, x1 = min(p[0] for p in core), max(p[0] for p in core) + 1
            top, y1 = min(p[1] for p in core), max(p[1] for p in core) + 1
        while y1 - top > 12 and sum(rows[y][x] in leave for y in range(y1 - 4, y1) for x in range(x0, x1)) * 5 >= (x1 - x0) * 4:
            y1 -= 1
        deep = len({y for (_, y) in group}) * 16
        high = max(6, min(28, y1 - top - deep))
        if all(rows[y][x] in leave for (x, y) in pts):
            z = gy1 * 16 + 8
            out.append(dict(piece("void_%d_%d" % (gx0, gy0), [], 0, side="void",
                                  walls=[((gx1 * 16 + 15, z), (gx0 * 16, z)), ((gx0 * 16, gy0 * 16), (gx0 * 16, z))]),
                            alone=True))
            continue
        name = "furn_%d_%d" % (x0, top)
        how = FURN_FIX.get((spec["name"], name))
        if how == "void" or (x1 - x0) * (y1 - top) < 64:
            z = gy1 * 16 + 8
            out.append(dict(piece("void_%d_%d" % (gx0, gy0), [], 0, side="void",
                                  walls=[((gx1 * 16 + 15, z), (gx0 * 16, z)), ((gx0 * 16, gy0 * 16), (gx0 * 16, z))]),
                            alone=True))
        elif how == "card":
            out.append(dict(kit.clear_floor(piece(name, [(x0, top, x1, y1)], 26, card=True, leave=tuple(sorted(leave)),
                                                  cells=group)), alone=True))
        else:
            kw = dict(dict(side="plain"), **(how or {}))
            kw.setdefault("leave", tuple(sorted(leave)))
            box, high = kw.pop("box", (x0, top, x1, y1)), kw.pop("high", high)
            out.append(dict(piece(name, [box], high, solid=True, cells=group, **kw), alone=True))
    it["pieces"] = it["pieces"] + out
    return spec


FURN_FIX = {
    ("cs_room_celadon_city_department_store_roof", "furn_64_80"): dict(side=(70, 96, 90, 104), leave=("cdacde",)),
    ("cs_room_silph_co_2f", "furn_128_64"): dict(through=True),
    ("cs_room_silph_co_11f", "furn_112_176"): dict(box=(112, 170, 192, 223), high=8),
    ("cs_room_celadon_city_gym", "furn_176_160"): "card",
    ("cs_room_saffron_city_dojo", "furn_144_32"): "void",
    ("cs_room_route16_north_entrance_1f", "furn_0_192"): "void",
    ("cs_room_celadon_city_department_store_3f", "furn_185_46"): "void",
}

ROOF_OUTSIDE = {
    "cs_room_celadon_city_department_store_roof": lambda x, y: y < 2 or y >= 10 or x in (0, 18),
    "cs_room_celadon_city_condominiums_roof": lambda x, y: y >= 18 or x in (0, 13),
}


SPECS = [
    celadon_block("celadon_flats", 32, 25, 4, 5, 42, course=(20, 28)),
    celadon_block("celadon_flats_vent", 38, 7, 4, 5, 42, vent=(32, 56), course=(20, 28)),
    celadon_block("celadon_flats_door", 36, 25, 4, 5, 42, vent=(32, 56), course=(20, 28)),
    celadon_block("celadon_hotel", 48, 25, 4, 5, 42, vent=(32, 56), course=(20, 28)),
    celadon_block("celadon_flats_east", 42, 7, 4, 5, 42, course=(20, 28)),
    celadon_block("celadon_flats_north", 44, 17, 4, 5, 42, vent=(32, 56), course=(20, 28)),
    celadon_block("celadon_flats_north_end", 48, 17, 4, 5, 42, course=(20, 28)),
    celadon_block("celadon_flats_hedge", 4, 25, 4, 5, 42, course=(20, 28)),
    celadon_block("celadon_tower_west", 4, 4, 5, 8, 56, vent=(48, 72)),
    celadon_block("celadon_tower_mid", 18, 4, 7, 8, 56, vent=(80, 104), plain=(40, 47)),
    celadon_block("celadon_condos", 27, 4, 7, 8, 56, vent=(80, 104), plain=(40, 47), owned=own(7, 8)),
    celadon_block("celadon_stack_back", 20, 26, 4, 4, 48, course=(20, 28), owned=own(4, 4)),
    celadon_block("celadon_stack_front", 20, 30, 4, 5, 32, vent=(32, 56), top0=2, tail=None, course=(8, 16),
                  owned=own(4, 5)),
    PRIZE_ROOM, ROUTE16_HOUSE, ROUTE16_GATE, CELADON_PC, CELADON_GYM, CELADON_HALL, DEPT_STORE,
    game_corner("celadon_game_corner", 31, 17, 7, 5),
    game_corner("celadon_prize_room", 38, 17, 3, 4),
    SILPH, DOJO, GYM, SAFFRON_GATE_EAST,
    SAFFRON_PC, SAFFRON_MART, SAFFRON_FLATS,
    saffron_house("saffron_house_ne", 50, 8, 4, 4),
    saffron_house("saffron_house", 17, 10, 4, 5),
    saffron_house("saffron_house_door", 21, 10, 4, 5),
    saffron_house("saffron_house_low", 22, 18, 4, 4),
    saffron_house("saffron_house_back", 19, 41, 4, 4, drawn=52),
    saffron_house("saffron_house_wide", 41, 34, 5, 5),
    saffron_house("saffron_house_cut", 26, 17, 3, 5, right=False),
] + [furnish(r, SILPH_FACE if "silph" in r["name"] else ()) for r in ROOMS + SILPH_ROOMS + MAZE_ROOMS + B7_ROOMS] + \
    [silph_doors(n) for n in SILPH_DOORS] + \
    [GAME_CORNER_ROOM]

for _spec in SPECS:
    if "interior" in _spec and not _spec["interior"].get("draw"):
        fill_blocked(_spec, ROOF_OUTSIDE.get(_spec["name"]))
