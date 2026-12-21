"""Fuchsia City, the Safari Zone, Routes 13-15 and 18-21, and Cinnabar Island."""

import math

import _kit as kit
from voxel_building import LayoutArt, PlanPrism, SectionPrism
from voxel_building_specs_hoenn import own_shell, piece, plain_room

FUCHSIA_GROUND = [0x008, 0x010, 0x011, 0x009, 0x001]


def own(w, h):
    return {(i, j) for i in range(w) for j in range(h)}


def fuchsia_house(name, rect, **extra):
    return kit.building(
        name, "LAYOUT_FUCHSIA_CITY", rect, FUCHSIA_GROUND,
        walls=dict(x=(1, 79), front=64, back=16, rows=(42, 64), top=22,
                   side=(6, 42, 12, 64), post=(1, 42, 3, 64)),
        roof=dict(shape="flat", x=(0, 80), cornice=(39, 42), top=(28, 39), course=(20, 28), tail=(8, 14),
                  rim=(16, 39, 24, 42)),
        exact=[(1, 42, 79, 64), (0, 14, 80, 42)], match_rows=(1, 4), owned=own(5, 4), **extra)


FUCHSIA_HOUSE = fuchsia_house("fuchsia_house", (13, 28, 5, 4), repeat_at=[(13, 28), (18, 28), (32, 28)])


def with_parts(spec, extra):
    base = spec["parts"]
    spec["parts"] = lambda: base() + extra()
    return spec


FUCHSIA_HOUSE_BACK_DOOR = with_parts(
    fuchsia_house("fuchsia_house_back_door", (37, 28, 5, 4), stop=("MAP_FUCHSIA_CITY", 39, 27)),
    lambda: [kit.Prism("threshold", 22, 57, [(16, 25), (16, 26), (13, 26), (13, 25)],
                       edges={0: kit.Proj(5, 7), 1: kit.Proj(5, 7)}, skip=(2, 3),
                       caps=[kit.Band(25, 27, kit.Tile(24, 5, 26, 7, top=26), 16, z1=13)])])


def porch(x, front, rows, top, back, roof_rows, side):
    return kit.Prism(
        "porch", x[0], x[1], [(front, 0), (front, top), (back, top), (back, 0)],
        edges={0: kit.Proj(*rows), 1: kit.Proj(*roof_rows)}, skip=(2, 3),
        caps=[kit.Band(0, top + 1, kit.Tile(*side, top=top), front, z1=back)])


def kanto_gym(name, layout, rect, ground, **extra):
    px = rect[2] * 16
    return with_parts(kit.building(
        name, layout, rect, ground,
        walls=dict(x=(2, px - 2), front=71, back=0, rows=(47, 71), top=24,
                   side=(24, 56, 38, 60), post=(2, 47, 4, 71)),
        roof=dict(shape="flat", x=(0, px), cornice=(42, 47), top=(38, 42), course=(6, 8), tail=(1, 6),
                  rim=(40, 42, 48, 47)),
        exact=[(2, 47, px - 2, 71), (1, 8, px - 1, 47), (42, 64, 70, 78)], **extra),
        lambda: [porch((42, 70), 78, (64, 78), 14, 62, (48, 64), (42, 64, 46, 78))])


FUCHSIA_GYM = kanto_gym("fuchsia_gym", "LAYOUT_FUCHSIA_CITY", (6, 28, 7, 5), FUCHSIA_GROUND)

def safari_gate(name, layout, rect, ground, back_row=0, **extra):
    return with_parts(kit.building(
        name, layout, rect, ground,
        walls=dict(x=(1, 95), front=95, back=0, rows=(64, 95), top=33,
                   side=(3, 64, 11, 95), post=(1, 64, 3, 95)),
        roof=dict(shape="flat_angled", x=(0, 96), top_x=(9, 87), eave_y=33, top_y=37,
                  top=(41, 60), course=(41, 49), end_rows=(41, 60)),
        exact=[(1, 64, 95, 95), (9, back_row, 87, 64), (24, 72, 56, 96)], owned=own(6, 6), **extra),
        lambda: [porch((24, 56), 96, (76, 96), 20, 92, (72, 76), (24, 76, 28, 96))])


SAFARI_ENTRANCE = safari_gate("fuchsia_safari_gate", "LAYOUT_FUCHSIA_CITY", (22, 0, 6, 6), FUCHSIA_GROUND,
                              match_rows=(1, 6))



def lifted(name, x0, x1, front, y0, rows, top_rows, side):
    y1, deep = y0 + rows[1] - rows[0], top_rows[1] - top_rows[0]
    tile = kit.Tile(*side, top=y1)
    return kit.Prism(
        name, x0, x1, [(front, y0), (front, y1), (front - deep, y1), (front - deep, y0)],
        edges={0: kit.Proj(*rows), 1: kit.Proj(*top_rows), 2: tile, 3: tile},
        caps=[kit.Band(y0, y1 + 1, tile, front)])


def center(name, layout, x, y, ground):
    return with_parts(kit.chamfered(kit.building(
        name, layout, (x, y, 5, 5), ground,
        walls=dict(x=(1, 79), front=80, back=16, rows=(52, 80), top=28,
                   side=(58, 62, 66, 80), post=None),
        roof=dict(shape="flat_angled", x=(0, 80), top_x=(8, 72), eave_y=28, top_y=38,
                  top=(14, 44), course=(16, 26), tail=(10, 12), end_rows=(18, 42)),
        exact=[(1, 52, 79, 80), (8, 14, 72, 52)], owned=own(5, 5))), lambda: [
        lifted("emblem", 24, 56, 83, 21, (49, 62), (46, 49), (30, 54, 34, 58)),
        lifted("post_w", 24, 32, 82, 0, (62, 82), (60, 62), (26, 66, 30, 76)),
        lifted("post_e", 48, 56, 82, 0, (62, 82), (60, 62), (50, 66, 54, 76)),
    ])


def mart(name, layout, x, y, ground):
    return with_parts(kit.chamfered(kit.building(
        name, layout, (x, y, 4, 4), ground,
        walls=dict(x=(1, 63), front=64, back=16, rows=(42, 64), top=24,
                   side=(49, 48, 54, 54), post=None),
        roof=dict(shape="flat_angled", x=(0, 64), top_x=(8, 56), eave_y=24, top_y=36,
                  top=(6, 30), course=(10, 18), tail=(2, 4), end_rows=(6, 30)),
        exact=[(1, 42, 63, 64), (8, 6, 56, 42)], owned=own(4, 4))), lambda: [
        lifted("emblem", 16, 47, 67, 21, (34, 46), (30, 34), (20, 38, 24, 42)),
        lifted("pillar", 25, 31, 66, 0, (46, 66), (44, 46), (27, 50, 29, 60)),
    ])


CINNABAR = "LAYOUT_CINNABAR_ISLAND"
CINNABAR_GROUND = [0x008, 0x009, 0x010, 0x011, 0x001]

SAFARI_OFFICE = kit.building(
    "fuchsia_safari_office", "LAYOUT_FUCHSIA_CITY", (26, 12, 6, 5), FUCHSIA_GROUND + [0x0be],
    walls=dict(x=(1, 95), front=79, back=16, rows=(56, 79), top=25,
               side=(3, 57, 11, 78), post=(1, 56, 3, 79)),
    roof=dict(shape="flat_angled", x=(0, 96), top_x=(9, 87), eave_y=25, top_y=29,
              top=(37, 52), course=(37, 45), tail=(8, 9), end_rows=(10, 52)),
    exact=[(1, 56, 95, 79), (9, 10, 87, 56)])

MANSION = with_parts(kit.building(
    "cinnabar_mansion", "LAYOUT_CINNABAR_ISLAND", (5, 0, 7, 4), [0x008, 0x009, 0x010, 0x011, 0x001],
    walls=dict(x=(2, 110), front=63, back=0, rows=(30, 63), top=35,
               side=(4, 31, 7, 63), post=None),
    roof=dict(shape="flat_angled", x=(0, 112), top_x=(4, 108), eave_y=35, top_y=41,
              top=(0, 24), course=(0, 2), end_rows=(0, 24)),
    exact=[(2, 30, 110, 63), (4, 0, 108, 30)]), lambda: [
        lifted("dormer_%d" % i, x, x + 16, 64, 41, (12, 23), (2, 12), (x, 17, x + 2, 23))
        for i, x in enumerate((16, 48, 80))] + [
        lifted("steps", 40, 72, 72, 0, (69, 72), (64, 69), (40, 64, 42, 71))])



def ellipse_arc(cx, cy, rx, ry, a0, a1, n):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * k / n)),
             cy + ry * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]


class EndDome:
    def __init__(self, name, cx, zc, y0, rx, rz, ry, west, n=12, m=6):
        self.name, self.cx, self.zc, self.y0 = name, cx, zc, y0
        self.rx, self.rz, self.ry, self.west, self.n, self.m = rx, rz, ry, west, n, m

    def point(self, t, f):
        a = math.radians(90 + 180 * t / self.n) if self.west else math.radians(-90 + 180 * t / self.n)
        e = math.radians(90.0 * f / self.m)
        x = self.cx + self.rx * math.cos(a) * math.cos(e)
        z = self.zc + self.rz * math.sin(a) * math.cos(e)
        y = self.y0 + self.ry * math.sin(e)
        return (x, y, z, x, z - y)

    def emit(self, mesh):
        for t in range(self.n):
            for f in range(self.m):
                q = [self.point(t, f), self.point(t + 1, f), self.point(t + 1, f + 1), self.point(t, f + 1)]
                cx = sum(p[0] for p in q) / 4 - self.cx
                cy = sum(p[1] for p in q) / 4 - self.y0
                cz = sum(p[2] for p in q) / 4 - self.zc
                nrm = (cx / self.rx ** 2, cy / self.ry ** 2, cz / self.rz ** 2)
                front = nrm[1] + nrm[2] > 0
                shade = kit.SHADE_ART if front else kit.SHADE_BACK
                if not front:
                    q = [(x, y, z, u, 2 * self.zc - z - y) for (x, y, z, u, _) in q]
                lo, hi = self.cx - self.rx + 2, self.cx + self.rx - 2
                held = not front or any(not lo <= p[3] <= hi for p in q)
                q = [(x, y, z, min(max(u, lo), hi), v) for (x, y, z, u, v) in q]
                for tri in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                    PlanPrism._tri(mesh, tri, nrm, shade, self.name + ("~clamp" if held else "~proj"))


class HeldU:
    def __init__(self, part, lo, hi):
        self.part, self.lo, self.hi = part, lo, hi

    def emit(self, mesh):
        tmp = kit.Mesh()
        self.part.emit(tmp)
        for tri, shade, tag in tmp.tris:
            if tag.endswith("~proj") and any(not self.lo <= p[3] <= self.hi for p in tri):
                tri = [p[:3] + (min(max(p[3], self.lo), self.hi),) + p[4:] for p in tri]
                tag = tag[:-len("~proj")] + "~clamp"
            mesh.tri(*tri, shade, tag)


def lab_parts():
    zf, wall, rise, edge = 63.0, 24.0, 10.0, 0.0
    reach = zf - wall - edge
    rz = (reach * reach - rise * rise) / (2 * reach)
    zc = zf - rz
    plan = (ellipse_arc(16, zc, 16, rz, 90, 270, 12) + ellipse_arc(96, zc, 16, rz, -90, 90, 12))
    section = [(z, wall + h) for (z, h) in ellipse_arc(zc, 0, rz, rise, 0, 180, 16)]
    return [HeldU(kit.Bevel("body", plan, 0, wall, (17, 23, 62)), 2, 110),
            SectionPrism("vault", section, 16, 96, (17, 23, 62)),
            EndDome("dome_w", 16, zc, wall, 16, rz, rise, True),
            EndDome("dome_e", 96, zc, wall, 16, rz, rise, False),
            SectionPrism("back", [(16, 0), (30, 0), (30, 16), (16, 16)], 16, 96, (17, 23, 62))]


POKEMON_LAB = dict(name="cinnabar_lab", layout=CINNABAR, rect=(5, 6, 7, 4), ground=CINNABAR_GROUND,
                   parts=lab_parts, exact=[(16, 4, 96, 56)])



def rest_house(name, layout, rect, ground):
    return kit.building(
        name, layout, rect, ground,
        walls=dict(x=(1, 79), front=63, back=16, rows=(40, 63), top=25,
                   side=(3, 41, 11, 62), post=(1, 40, 3, 63)),
        roof=dict(shape="flat_angled", x=(0, 80), top_x=(9, 71), eave_y=25, top_y=29,
                  top=(21, 36), course=(21, 29), tail=(8, 9), end_rows=(10, 36)),
        exact=[(1, 40, 79, 63), (9, 10, 71, 40)], match_rows=(1, 4), owned=own(5, 4))


SAFARI_GROUND = [0x008, 0x009, 0x010, 0x011, 0x001, 0x00d]


SAFARI_GATE_BACK = with_parts(kit.building(
    "safari_gate_back", "LAYOUT_SAFARI_ZONE_CENTER", (22, 30, 8, 6), SAFARI_GROUND,
    walls=dict(x=(1, 127), front=96, back=47, rows=(64, 96), top=33,
               side=(10, 64, 18, 96), post=None),
    roof=dict(shape="flat_angled", x=(0, 128), top_x=(9, 119), eave_y=33, top_y=37,
              top=(16, 61), course=(21, 29), end_rows=(16, 61)),
    exact=[(9, 16, 119, 96)], owned=own(8, 6) - {(i, 0) for i in range(8)}),
    lambda: [deck(1, 127, 18, 47, 8, (10, 64, 18, 72), kit.Strip((21, 29), repeat=(21, 29))),
             kit.Prism("riser", 1, 127, [(45.5, 8), (45.5, 33.5), (45, 33.5), (45, 8)],
                       edges={2: kit.Tile(9, 21, 113, 29, top=33)}, skip=(0, 1, 3), caps=None)])


def deck(x0, x1, zb, zf, h, side, top):
    tile = kit.Tile(*side, top=h)
    return kit.Prism("deck", x0, x1, [(zf, 0), (zf, h), (zb, h), (zb, 0)],
                     edges={1: top}, skip=(0, 2, 3), caps=[kit.Band(0, h + 1, tile, zf, z1=zb)])



class Canopy:
    def __init__(self, name, xi, xo, zb, zf, yi, yo, thick=2.0):
        self.name = name
        self.xi, self.xo, self.zb, self.zf, self.yi, self.yo, self.t = xi, xo, zb, zf, yi, yo, thick

    def emit(self, mesh):
        xi, xo, zb, zf, yi, yo, t = self.xi, self.xo, self.zb, self.zf, self.yi, self.yo, self.t

        def p(x, y, z):
            return (x, y, z, x, z - y)
        west = xo < xi
        top = [p(xo, yo, zf), p(xi, yi, zf), p(xi, yi, zb), p(xo, yo, zb)]
        front = [p(xo, yo - t, zf), p(xi, yi - t, zf), p(xi, yi, zf), p(xo, yo, zf)]
        under = [p(xo, yo - t, zb), p(xi, yi - t, zb), p(xi, yi - t, zf), p(xo, yo - t, zf)]
        edge = [p(xo, yo - t, zb), p(xo, yo - t, zf), p(xo, yo, zf), p(xo, yo, zb)]
        if not west:
            top, front, under = top[::-1], front[::-1], under[::-1]
        else:
            edge = edge[::-1]
        mesh.poly(top, kit.SHADE_ART, self.name + ".top~proj")
        mesh.poly(front, kit.SHADE_ART, self.name + ".front~proj")
        mesh.poly(under, kit.SHADE_BACK, self.name + ".under~proj")
        mesh.poly(edge, kit.SHADE_WEST if west else kit.SHADE_EAST, self.name + ".edge~proj")


def route_gate(name, layout, rect, ground, stop):
    w = rect[2] * 16
    x0, x1 = 16, w - 16
    spec = kit.building(
        name, layout, rect, ground,
        walls=dict(x=(x0, x1), front=80, back=16, rows=(47, 80), top=33,
                   side=(x0 + 8, 60, x0 + 16, 80), post=(x0, 47, x0 + 6, 80)),
        roof=dict(shape="flat", x=(x0, x1), cornice=(43, 47), top=(4, 43), course=(8, 32), tail=(1, 4),
                  rim=(x0, 43, x0 + 6, 47)),
        exact=[(x0, 47, x1, 80), (x0, 4, x1, 47)],
        owned=own(rect[2], rect[3]) - {(0, 0), (rect[2] - 1, 0)}, stop=stop)

    def wings():
        out = []
        for side, (xi, xo, pa, pb) in (("w", (x0, x0 - 8, x0 - 4, x0)), ("e", (x1, x1 + 8, x1, x1 + 4))):
            out.append(Canopy("canopy_" + side, xi, xo, 41, 68, 26, 22))
            out.append(kit.Prism(
                "frame_" + side, min(xo, xi), max(xo, xi), [(70, 0), (70, 22), (62, 22), (62, 0)],
                edges={0: kit.Proj(48, 71), 1: kit.Proj(40, 48)}, skip=(3,),
                caps=[kit.Band(0, 23, kit.Tile(pa, 52, pb, 66, top=22), 70, z1=62)]))
        return out
    return with_parts(spec, wings)


SPECS = [FUCHSIA_HOUSE, FUCHSIA_HOUSE_BACK_DOOR, FUCHSIA_GYM, SAFARI_ENTRANCE, SAFARI_OFFICE,
         center("fuchsia_pc", "LAYOUT_FUCHSIA_CITY", 23, 27, FUCHSIA_GROUND),
         mart("fuchsia_mart", "LAYOUT_FUCHSIA_CITY", 9, 12, FUCHSIA_GROUND),
         center("cinnabar_pc", CINNABAR, 12, 7, CINNABAR_GROUND),
         mart("cinnabar_mart", CINNABAR, 17, 8, CINNABAR_GROUND),
         rest_house("safari_rest_a", "LAYOUT_SAFARI_ZONE_CENTER", (28, 22, 5, 4), SAFARI_GROUND),
         rest_house("safari_rest_b", "LAYOUT_SAFARI_ZONE_EAST", (39, 11, 5, 4), SAFARI_GROUND),
         rest_house("safari_rest_west", "LAYOUT_SAFARI_ZONE_WEST", (18, 15, 5, 4), SAFARI_GROUND),
         rest_house("safari_rest_north", "LAYOUT_SAFARI_ZONE_NORTH", (42, 5, 5, 4), SAFARI_GROUND),
         safari_gate("safari_west_gate", "LAYOUT_SAFARI_ZONE_WEST", (10, 2, 6, 6), SAFARI_GROUND, back_row=16),
         SAFARI_GATE_BACK,
         route_gate("route15_gate", "LAYOUT_ROUTE15", (9, 8, 8, 5), FUCHSIA_GROUND + [0x0d4],
                    ("MAP_ROUTE15", 6, 11)),
         route_gate("route18_gate", "LAYOUT_ROUTE18", (41, 6, 8, 5), FUCHSIA_GROUND + [0x0d4],
                    ("MAP_ROUTE18", 39, 9)),
         MANSION, POKEMON_LAB,
         kanto_gym("cinnabar_gym", CINNABAR, (17, 0, 6, 5), CINNABAR_GROUND, owned=own(6, 5) - {(5, 4)})]


SPECS.append({
    "name": "fuchsia_pen_hedge",
    "components": {
        "secondary": "gTileset_FuchsiaCity",
        "tiles": {0x290, 0x291, 0x292, 0x293, 0x294, 0x295, 0x296, 0x29b, 0x29c},
        "height": 12,
    },
    "ground": FUCHSIA_GROUND + [0x0c7, 0x0c5],
    "stop": ("MAP_FUCHSIA_CITY", 12, 11),
})


def room(name, layout, ground, pieces):
    return dict(name=name, interior=dict(layout=layout, ground=ground, pieces=own_shell(pieces)))


HOUSE_FLOOR = ("c5bd8b", "d5d594", "ac9c73", "94835a")
HOUSE_RUG = ("fff683", "ded583", "5a7bb4", "7b7b7b")
SAFARI_FLOOR = ("9c9462", "6a7b4a", "5a5a31")
SAFARI_CARPET = ("eeac73", "cd9c73")


def plants(fl, *spots, tall=28):
    return [kit.clear_floor(piece("plant_%d" % i, [(x, y, x + 16, y + tall)], tall - 2, leave=fl, card=True))
            for i, (x, y) in enumerate(spots)]


def units(fl, name, *rects):
    return [piece("%s_%d" % (name, i), [r], min(22, r[3] - r[1] - 8), leave=fl, against=32, side="plain")
            for i, r in enumerate(rects)]


def shelves(fl, y, *xs):
    return [piece("shelf_%d" % i, [(x, y, x + 32, 40)], 22, leave=fl, against=32)
            for i, x in enumerate(xs)]


def wardens_room():
    fl = HOUSE_FLOOR
    return shelves(fl, 12, 0, 32) + [
        piece("cabinet", [(65, 14, 80, 40)], 22, leave=fl, against=32),
        piece("tv", [(0, 64, 32, 97)], 16, leave=fl, solid=True),
        piece("cases", [(64, 57, 128, 89)], 20, leave=fl + HOUSE_RUG, solid=True),
        piece("desk", [(160, 61, 208, 74), (160, 74, 176, 96), (192, 74, 208, 96)], 12,
              leave=fl, solid=True, side="plain"),
        piece("chair", [(2, 96, 6, 112), (6, 101, 14, 112)], 10, leave=fl, solid=True, side="plain"),
    ] + plants(fl, (0, 132), (192, 132)) + plain_room(13, 10, 6, True)


def shell(width, height, side):
    w, h = width * 16, height * 16
    return [piece("wall", [(0, 0, w, 32)], 32, fill=16, foot=32, side=side),
            piece("side_w", [], 32, side=side, walls=[((0, h), (0, 32))]),
            piece("side_e", [], 32, side=side, walls=[((w, 32), (w, h))])]


def house2_room():
    fl = HOUSE_FLOOR
    return plants(fl, (128, 12), (144, 12), (0, 52), (0, 100)) + [
        piece("cabinet", [(0, 12, 24, 40)], 22, leave=fl, against=32),
        piece("bin", [(24, 26, 32, 40)], 10, leave=fl, against=32),
        piece("table", [(113, 81, 143, 111)], 10, leave=fl + HOUSE_RUG, solid=True),
    ] + shell(10, 9, (32, 0, 44, 32))


def rest_room():
    fl = SAFARI_FLOOR
    return shelves(fl, 10, 144, 176) + plants(fl, (0, 18), (16, 18), (112, 18), (128, 18)) + [
        piece("stool_%d" % i, [(x, y, x + 14, y + 13)], 6, leave=fl + ("7b7b83",), solid=True)
        for i, (x, y) in enumerate([(33, 66), (81, 66), (33, 114), (81, 114)])
    ] + [
        piece("counter", [(128, 89, 208, 111), (128, 111, 144, 159)], 14, leave=fl + ("7b7b83",), solid=True),
        piece("crates", [(176, 104, 208, 128), (160, 128, 208, 159)], 18, leave=fl + ("7b7b83",), solid=True),
    ] + plain_room(13, 10, 5, True)


def secret_room():
    fl = SAFARI_FLOOR
    on_carpet = [
        piece("computer_w", [(48, 70, 80, 96)], 14, leave=fl + SAFARI_CARPET, solid=True),
        piece("computer_e", [(128, 70, 160, 96)], 14, leave=fl + SAFARI_CARPET, solid=True),
        piece("stool_w", [(49, 99, 63, 112)], 6, leave=fl + SAFARI_CARPET + ("7b7b83",), solid=True),
        piece("stool_e", [(129, 99, 143, 112)], 6, leave=fl + SAFARI_CARPET + ("7b7b83",), solid=True,
              side=(134, 104, 138, 111)),
    ]
    for pc in on_carpet:
        pc["ground"] = [0x286]
    return shelves(fl, 10, 16, 48, 128, 160) + plants(fl, (0, 18), (192, 18)) + on_carpet + [
        piece("crates_w", [(0, 96, 16, 128), (0, 128, 32, 160)], 18, leave=fl + ("7b7b83",), solid=True),
        piece("crates_e", [(192, 80, 208, 128), (176, 128, 208, 160)], 18, leave=fl + ("7b7b83",), solid=True),
    ] + plain_room(13, 10, 6, True)


def gate_room():
    fl = ("cd9c73", "9c9462", "eeac73")
    return [
        piece("counter_w", [(32, 25, 48, 128)], 12, leave=fl, against=32, solid=True),
        piece("counter_e", [(96, 25, 112, 128)], 12, leave=fl, against=32, solid=True),
        piece("crates_w", [(0, 48, 16, 128)], 18, leave=fl + ("7b7b83",), solid=True),
        piece("crates_e", [(128, 48, 144, 80), (128, 96, 144, 128)], 18, leave=fl + ("7b7b83",), solid=True),
    ] + [
        piece("stool_%d" % i, [(x, y, x + 12, y + 14)], 6, leave=fl + ("7b7b83",), solid=True)
        for i, (x, y) in enumerate([(19, 50), (19, 98), (113, 50), (113, 98)])
    ] + plants(fl, (0, 17), (16, 17), (112, 17), (128, 17), tall=31) + plain_room(9, 8, 3, True)


def office_room():
    fl = SAFARI_FLOOR
    side = (112, 0, 128, 32)
    return shelves(fl, 10, 0, 32, 64) + [
        piece("desk_%d" % i, [(x, 49, x + 30, 80)], 10, leave=fl, solid=True, side="plain")
        for i, x in enumerate([113, 145, 225, 257])
    ] + [
        piece("partition_w", [(0, 96, 48, 128)], 32, fill=16, foot=128, side=side),
        piece("partition_e", [(96, 96, 320, 128)], 32, fill=16, foot=128, side=side),
    ] + plants(fl, (0, 132), (16, 132), (288, 132), (304, 132)) + plain_room(20, 10, 7, True)


FUCHSIA_GYM_FLOOR = ("eeb4a4", "cda49c", "ffdec5", "c59c94", "b48b7b", "ac8373")


def fuchsia_gym_room():
    fl = FUCHSIA_GYM_FLOOR
    return [piece("statue_%d" % x, [(x, 288, x + 16, 320)], 24, leave=fl, solid=True) for x in (64, 160)] + \
        plain_room(15, 22, 4, True)


CINNABAR_GYM_FLOOR = ("d5ac5a", "ac835a", "947352", "e6b45a", "6a5a52")


def cinnabar_gym_room():
    fl = CINNABAR_GYM_FLOOR
    side = (96, 144, 112, 160)
    rows = [(8, 16, 160), (8, 208, 336), (8, 352, 464), (16, 16, 160), (15, 208, 336), (14, 352, 416)]
    machines = [(2, 16, 25), (2, 128, 25), (2, 240, 25), (10, 16, 160), (10, 208, 160), (10, 352, 160),
                (17, 208, 272), (18, 16, 288)]
    return [
        piece("quiz_%d_%d" % (x, r), [(x, r * 16 - 16, x + 32, r * 16 + 16)], 22, leave=fl, against=wall,
              side="plain")
        for r, x, wall in machines
    ] + [
        piece("statue_%d" % x, [(x, 303, x + 16, 336)], 24, leave=fl, solid=True) for x in (368, 432)
    ] + [
        piece("block_%d_%d" % (x0 // 16, r), [(x0, r * 16 - 3, x1, r * 16 + 32)], 17, side=side, solid=True)
        for r, x0, x1 in rows
    ] + [
        piece("block_edge_w", [(0, 0, 16, 384)], 20, side=side, solid=True),
        piece("block_edge_e", [(464, 0, 480, 384)], 20, side=side, solid=True),
        piece("block_mid", [(336, 77, 352, 384)], 20, side=side, solid=True),
        piece("block_pipe", [(160, 0, 208, 361)], 26, side=side, solid=True),
        piece("wall", [(16, 0, 464, 25)], 16, fill=16, foot=25, side=side),
    ]


LAB_FLOOR = ("eeeef6", "cdcdd5", "a4a4ac")
LAB_RUG = ("5a83b4", "b4b4a4", "7b7b7b")


def lab_shell(width, height, plain_x):
    w, h = width * 16, height * 16
    side = (plain_x * 16, 0, plain_x * 16 + 16, 32)
    return [piece("wall", [(0, 0, w, 32)], 32, fill=16, foot=32, side=side),
            piece("side_w", [], 32, side=side, walls=[((0, h), (0, 32))]),
            piece("side_e", [], 32, side=side, walls=[((w, 32), (w, h))])]


def lab_desks(x):
    fl = LAB_FLOOR
    return [piece("desks_%d" % x, [(x, 65, x + 32, 120)], 12, leave=fl + ("7b7b7b",), solid=True,
                  side="plain")] + [
        piece("stool_%d_%d" % (sx, sy), [(sx, sy, sx + 14, sy + 15)], 6, leave=fl + ("7b7b7b",), solid=True)
        for sx in (x - 14, x + 34) for sy in (81, 97)]


def lab_entrance_room():
    fl = LAB_FLOOR
    side = (48, 0, 64, 32)
    sh = fl + ("7b7b7b",)
    return plants(fl, (16, 20), (112, 20), *[(x, 132) for x in (176, 224, 272, 320, 368, 416)]) + [
        piece("seat_%d" % i, [r], 8, leave=fl, solid=True, side="plain")
        for i, r in enumerate([(97, 64, 112, 79), (97, 80, 112, 95), (65, 96, 80, 111), (81, 96, 96, 111)])
    ] + [
        piece("counter", [(0, 61, 32, 75), (16, 75, 32, 109), (0, 109, 32, 123)], 10, leave=sh, solid=True),
        piece("table", [(64, 64, 96, 96)], 12, leave=sh, solid=True),
        piece("wall_w", [(0, 0, 144, 32)], 32, fill=16, foot=32, side=side),
        piece("wall_e", [(144, 64, 448, 96)], 32, fill=16, foot=96, side=side),
        piece("side_w", [], 32, side=side, walls=[((0, 160), (0, 32))]),
        piece("side_mid", [], 32, side=side, walls=[((144, 32), (144, 64))]),
        piece("side_e", [], 32, side=side, walls=[((448, 96), (448, 160))]),
    ]


def lab_lounge_room():
    fl = LAB_FLOOR
    sh = fl + ("7b7b7b",)
    return [
        piece("sofa_w", [(0, 74, 16, 112)], 10, leave=sh, solid=True, side="plain"),
        piece("sofa_e", [(224, 74, 240, 112)], 10, leave=sh, solid=True, side="plain"),
        piece("table", [(96, 69, 146, 112)], 10, leave=fl + LAB_RUG, solid=True),
    ] + [
        piece("stool_%d_%d" % (x, y), [(x, y, x + 12, y + 15)], 6, leave=fl + LAB_RUG, solid=True)
        for x in (82, 150) for y in (65, 97)
    ] + plants(fl, (0, 132), (16, 132), (208, 132), (224, 132)) + \
        units(fl, "cabinet", (16, 10, 48, 40), (48, 10, 80, 40), (160, 10, 192, 40), (192, 10, 224, 40)) + \
        lab_shell(15, 10, 6)


def lab_research_room():
    fl = LAB_FLOOR
    sh = fl + ("7b7b7b",)
    return [
        piece("cabinet_w", [(176, 94, 208, 136)], 24, leave=sh, solid=True, side="plain"),
        piece("cabinet_e", [(208, 94, 240, 136)], 24, leave=sh, solid=True, side="plain"),
    ] + plants(fl, (192, 52), (208, 52), (224, 52)) + \
        units(fl, "unit", (16, 7, 32, 40), (48, 14, 80, 40), (96, 18, 112, 40), (144, 10, 176, 40),
              (176, 10, 208, 40), (208, 10, 240, 40)) + \
        lab_desks(32) + lab_desks(112) + lab_shell(15, 10, 7)


def lab_experiment_room():
    fl = LAB_FLOOR
    sh = fl + ("7b7b7b",)
    return [
        piece("reviver", [(192, 14, 224, 48)], 30, leave=fl, against=32, side="plain"),
        piece("crates_w", [(0, 48, 16, 80)], 18, leave=sh, solid=True),
        piece("crates_e", [(208, 48, 240, 64)], 10, leave=sh, solid=True),
        piece("pc_n", [(32, 54, 80, 80)], 12, leave=sh, solid=True, side="plain"),
        piece("pc_s", [(32, 102, 80, 128)], 12, leave=sh, solid=True, side="plain"),
        piece("stool_n", [(50, 80, 62, 94)], 6, leave=sh, solid=True),
        piece("stool_s", [(50, 128, 62, 143)], 6, leave=sh, solid=True),
        piece("table", [(176, 76, 224, 126)], 12, leave=sh, solid=True, side="plain"),
        piece("stool_ne", [(226, 80, 238, 95)], 6, leave=sh, solid=True),
        piece("stool_se", [(226, 112, 238, 127)], 6, leave=sh, solid=True),
    ] + units(fl, "machine", (16, 7, 32, 40), (48, 10, 80, 40), (80, 10, 112, 40), (112, 10, 144, 40),
              (144, 10, 176, 40), (176, 10, 192, 40)) + \
        lab_desks(112) + lab_shell(15, 10, 2)


BAND, TRIM, RIM, CREAM, GREY, VOID = "de947b", "8b5239", "a4624a", "ffeebd", "7b7b8b", "000000"


def mansion_art(layout):
    art = LayoutArt(layout)
    W, H = art.w * 16, art.h * 16
    px = [[None] * W for _ in range(H)]
    for cy in range(art.h):
        for cx in range(art.w):
            im = art.cell_image(art.metatile(cx, cy)).convert("RGB")
            for j in range(16):
                for i in range(16):
                    px[cy * 16 + j][cx * 16 + i] = "%02x%02x%02x" % im.getpixel((i, j))
    return art, px


def mansion_side(px, W):
    for x in range(16, W - 16, 16):
        if all(px[y][i] == CREAM for y in range(18, 35) for i in range(x, x + 16)) and \
                all(px[y][i] in (TRIM, RIM, BAND, "52526a") for y in range(35, 48) for i in range(x, x + 16)):
            return (x, 8, x + 16, 48)
    raise ValueError("no plain wall column")


MANSION_FLOOR_CELLS = (0x284, 0x285, 0x286, 0x287)
MANSION_GATES = (0x2F8, 0x2F9, 0x2FA, 0x300, 0x301, 0x302, 0x354, 0x355, 0x356)
MANSION_ROCKS = (0x2C7, 0x2CB, 0x2CC, 0x2CE, 0x2CF)
MANSION_STATUES = (0x314, 0x315, 0x316, 0x31C, 0x34D, 0x34E, 0x34F)
MANSION_PLANTS = (0x30B, 0x313, 0x323, 0x324)


def mansion_floor(art):
    cols = set()
    for m in MANSION_FLOOR_CELLS:
        im = art.cell_image(m).convert("RGB")
        cols |= {"%02x%02x%02x" % im.getpixel((i, j)) for j in range(16) for i in range(16)}
    return tuple(cols - {CREAM})


def mansion_columns(art, px):
    bare = set()
    for m in MANSION_FLOOR_CELLS:
        im = art.cell_image(m).convert("RGB")
        bare |= {"%02x%02x%02x" % im.getpixel((i, j)) for j in range(16) for i in range(16)}
    out, cells = [], set()
    for y in range(1, art.h):
        for x in range(art.w):
            if art.metatile(x, y) != 0x2BD or art.metatile(x, y - 1) != 0x2B5:
                continue
            yb = y + 1
            while yb < art.h and art.metatile(x, yb) == 0x2C5:
                yb += 1
            if yb >= art.h or art.metatile(x, yb) != 0x2CD:
                continue
            rows = [r for r in range((y - 1) * 16, (yb + 1) * 16)
                    if any(px[r][i] not in bare for i in range(x * 16, x * 16 + 16))]
            top, foot = rows[0], rows[-1] + 1
            cap = next(r for r in range(top, foot) if px[r][x * 16 + 8] in (TRIM, "52526a") and r > top + 2)
            out.append(piece("column_%d_%d" % (x, y), [(x * 16, top, x * 16 + 16, foot)], foot - cap,
                             leave=tuple(bare), solid=True))
            cells |= {(x, r) for r in range(y - 1, yb + 1)}
    return out, cells


def mansion_walls(art, px, W, H, side, floor, most=288, skip=()):
    tw, th = W // 8, H // 8

    def count(tx, ty, cols):
        return sum(px[ty * 8 + j][tx * 8 + i] in cols for j in range(8) for i in range(8))

    kind = {}
    for ty in range(th):
        for tx in range(tw):
            if (tx // 2, ty // 2) in skip:
                kind[tx, ty] = "."
            elif count(tx, ty, (VOID,)) >= 32:
                kind[tx, ty] = "B"
            elif count(tx, ty, (BAND,)) >= 20:
                kind[tx, ty] = "P"
            elif count(tx, ty, floor) < 32:
                kind[tx, ty] = "F"
            else:
                kind[tx, ty] = "."
    runs, cover = {}, set()
    for tx in range(tw):
        ty = 0
        while ty < th:
            if kind[tx, ty] != "P":
                ty += 1
                continue
            y0 = ty
            while ty < th and kind[tx, ty] == "P":
                ty += 1
            f0 = ty
            while ty < th and ty - f0 < 5 and kind[tx, ty] == "F":
                ty += 1
            foot = ty * 8
            start = f0 * 8 if ty > f0 else max(y0 * 8, foot - 32)
            runs.setdefault((y0 * 8, start, foot), []).append(tx)
            cover |= {(tx // 2, t // 2) for t in range(y0, ty)}
    out = []
    for (y0, start, foot), txs in sorted(runs.items()):
        groups, cur = [], [txs[0]]
        for t in txs[1:]:
            if t == cur[-1] + 1 and (t - cur[0] + 1) * 8 <= most:
                cur.append(t)
            else:
                groups.append(cur)
                cur = [t]
        groups.append(cur)
        for gr in groups:
            x0, x1 = gr[0] * 8, gr[-1] * 8 + 8
            out.append(piece("block_%d_%d" % (x0, y0), [(x0, y0, x1, foot)], max(16, foot - start), fill=16,
                             foot=foot, side=side, solid=True))
    return out, cover


def mansion_furniture(art, cover, floor):
    skip = set(MANSION_FLOOR_CELLS) | set(MANSION_PLANTS) | set(MANSION_GATES) | {0x008, 0x01A, 0x01B, 0x01C}
    skip |= set(range(0x2D0, 0x2E8))
    im = art.cell_image(0x2C0).convert("RGB")
    dirt = tuple({"%02x%02x%02x" % im.getpixel((i, j)) for j in range(16) for i in range(16)})

    def dark(x, y):
        im = art.cell_image(art.metatile(x, y)).convert("RGB")
        return sum(im.getpixel((i, j))[:3] == (0, 0, 0) for j in range(16) for i in range(16)) >= 16

    todo = {(x, y) for y in range(art.h) for x in range(art.w)
            if (art.blocks[y * art.w + x] >> 10) & 3 and art.metatile(x, y) not in skip and (x, y) not in cover
            and not any(dark(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)
                        if 0 <= x + i < art.w and 0 <= y + j < art.h)}
    out = [piece("gate_%d_%d" % (x, y), [(x * 16, y * 16, x * 16 + 16, y * 16 + 29)], 24, solid=True,
                 side="plain", when=(x, y, art.metatile(x, y)))
           for y in range(art.h) for x in range(art.w) if art.metatile(x, y) in (0x2F8, 0x2F9, 0x2FA)]
    while todo:
        seed = min(todo, key=lambda c: (c[1], c[0]))
        comp, stack = set(), [seed]
        rock = art.metatile(*seed) in MANSION_ROCKS
        while stack:
            c = stack.pop()
            if c not in todo or (art.metatile(*c) in MANSION_ROCKS) != rock:
                continue
            todo.discard(c)
            comp.add(c)
            if not rock:
                stack += [(c[0] + 1, c[1]), (c[0] - 1, c[1]), (c[0], c[1] + 1), (c[0], c[1] - 1)]
        x0 = min(c[0] for c in comp)
        x1 = max(c[0] for c in comp) + 1
        y0 = min(c[1] for c in comp)
        y1 = max(c[1] for c in comp) + 1
        ids = {art.metatile(*c) for c in comp}
        top = y0
        if y0 > 0 and all(art.metatile(x, y0 - 1) not in MANSION_FLOOR_CELLS and (x, y0 - 1) not in cover
                          and not (art.blocks[(y0 - 1) * art.w + x] >> 10) & 3 for x in range(x0, x1)):
            top = y0 - 1
        if rock:
            im = art.cell_image(art.metatile(x0, y0)).convert("RGB")
            pts = [(i, j) for j in range(16) for i in range(16)
                   if "%02x%02x%02x" % im.getpixel((i, j)) not in floor + dirt]
            if not pts:
                continue
            i0, i1 = min(p[0] for p in pts), max(p[0] for p in pts) + 1
            j0, j1 = min(p[1] for p in pts), max(p[1] for p in pts) + 1
            if j1 - j0 < 6:
                continue
            rest = ["%02x%02x%02x" % im.getpixel((i, j)) for j in range(16) for i in range(16)
                    if (i, j) not in pts]
            out.append(piece("rock_%d_%d" % (x0, y0), [(x0 * 16 + i0, y0 * 16 + j0, x0 * 16 + i1, y0 * 16 + j1)],
                             (j1 - j0) // 2, leave=floor + dirt, solid=True, side="plain"))
            if sum(c in dirt for c in rest) * 2 > len(rest):
                out[-1]["ground"] = [0x2CB]
            continue
        height = 24 if ids & set(MANSION_STATUES) else 12
        out.append(piece("thing_%d_%d" % (x0, y0), [(x0 * 16, top * 16, x1 * 16, y1 * 16)], height,
                         leave=floor, solid=True, side="plain"))
    return out


def mansion_switch(floor):
    import os
    import re
    import voxel_building as vb
    decomp = os.path.dirname(os.path.dirname(os.path.realpath(os.path.join(vb.ROOT, "data", "maps"))))
    labels = {}
    for line in open(os.path.join(decomp, "include", "constants", "metatile_labels.h")):
        m = re.match(r"#define\s+(METATILE_\w+)\s+(0x[0-9A-Fa-f]+)", line)
        if m:
            labels[m.group(1)] = int(m.group(2), 16)
    text = open(os.path.join(decomp, "data", "scripts", "pokemon_mansion.inc")).read()
    body = text.split("PokemonMansion_EventScript_PressSwitch_%s::" % floor)[1].split("return")[0]
    return {(int(x), int(y)): (labels[mt], int(c))
            for x, y, mt, c in re.findall(r"setmetatile\s+(\d+),\s*(\d+),\s*(\w+),\s*(\d)", body)}


SWITCH_STOPS = {"1F": (30, 22), "2F": (19, 10), "3F": (18, 8), "B1F": (27, 24)}
ROOM_STOPS = {"2F": (13, 31)}


def mansion_room(floor, switched=False):
    layout = "LAYOUT_POKEMON_MANSION_%s" % floor
    sets = mansion_switch(floor)
    art, _ = mansion_art(layout)
    state = {}
    if switched:
        art.blocks = list(art.blocks)
        for (x, y), (mt, c) in sets.items():
            k = y * art.w + x
            art.blocks[k] = (art.blocks[k] & ~0xFFF) | mt | (c << 10)
    for (x, y) in sets:
        state[(x, y)] = art.metatile(x, y)
    px = [[None] * (art.w * 16) for _ in range(art.h * 16)]
    for cy in range(art.h):
        for cx in range(art.w):
            im = art.cell_image(art.metatile(cx, cy)).convert("RGB")
            for j in range(16):
                for i in range(16):
                    px[cy * 16 + j][cx * 16 + i] = "%02x%02x%02x" % im.getpixel((i, j))
    W, H = art.w * 16, art.h * 16
    side = mansion_side(px, W)
    fl = mansion_floor(art)
    columns, held = mansion_columns(art, px)
    walls, cover = mansion_walls(art, px, W, H, side, fl, skip=held)
    pieces = walls + columns + mansion_furniture(art, cover | held, fl)
    kept = []
    for pc in pieces:
        x0, y0, x1, y1 = pc["shape"][0]
        hit = sorted((y, x) for (x, y) in sets
                     if x0 < (x + 1) * 16 and x * 16 < x1 and y0 < (y + 1) * 16 and y * 16 < y1)
        if hit:
            y, x = hit[0]
            pc["when"] = (x, y, state[(x, y)])
        if hit or not switched:
            kept.append(pc)
    ground = [0x286] if floor == "B1F" else [0x284]
    name = "cinnabar_mansion_%s_%sroom" % (floor.lower(), "switched_" if switched else "")
    spec = room(name, layout, ground, kept)
    if switched:
        spec["interior"]["draw"] = {c: m for c, (m, _) in sets.items()}
        spec["stop"] = ("MAP_POKEMON_MANSION_%s" % floor, *SWITCH_STOPS[floor])
    elif floor in ROOM_STOPS:
        spec["stop"] = ("MAP_POKEMON_MANSION_%s" % floor, *ROOM_STOPS[floor])
    return spec


ROOMS = [
    room("fuchsia_gym_room", "LAYOUT_FUCHSIA_CITY_GYM", [0x281], fuchsia_gym_room()),
    room("cinnabar_gym_room", "LAYOUT_CINNABAR_ISLAND_GYM", [0x281], cinnabar_gym_room()),
    room("cinnabar_lab_entrance_room", "LAYOUT_CINNABAR_ISLAND_POKEMON_LAB_ENTRANCE", [0x081],
         lab_entrance_room()),
    room("cinnabar_lab_lounge_room", "LAYOUT_CINNABAR_ISLAND_POKEMON_LAB_LOUNGE", [0x081], lab_lounge_room()),
    room("cinnabar_lab_research_room", "LAYOUT_CINNABAR_ISLAND_POKEMON_LAB_RESEARCH_ROOM", [0x081],
         lab_research_room()),
    room("cinnabar_lab_experiment_room", "LAYOUT_CINNABAR_ISLAND_POKEMON_LAB_EXPERIMENT_ROOM", [0x081],
         lab_experiment_room()),
    room("fuchsia_wardens_room", "LAYOUT_FUCHSIA_CITY_WARDENS_HOUSE", [0x109], wardens_room()),
    room("fuchsia_house2_room", "LAYOUT_FUCHSIA_CITY_HOUSE2", [0x109], house2_room()),
    room("safari_rest_room", "LAYOUT_SAFARI_ZONE_REST_HOUSE", [0x290], rest_room()),
    room("safari_secret_room", "LAYOUT_SAFARI_ZONE_SECRET_HOUSE", [0x290], secret_room()),
    room("safari_gate_room", "LAYOUT_FUCHSIA_CITY_SAFARI_ZONE_ENTRANCE", [0x2a2], gate_room()),
    room("safari_office_room", "LAYOUT_FUCHSIA_CITY_SAFARI_ZONE_OFFICE", [0x290], office_room()),
] + [mansion_room(f, switched) for switched in (False, True) for f in ("1F", "2F", "3F", "B1F")]

SPECS += ROOMS
