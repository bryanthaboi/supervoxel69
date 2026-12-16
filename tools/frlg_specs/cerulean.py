"""Cerulean City, Routes 5, 9, 10, 24 and 25."""

import _kit as kit
import math

from voxel_building_specs_hoenn import own_shell, piece, plain_room, room_shell
from voxel_building import (SHADE_ART, SHADE_BACK, SHADE_EAST, SHADE_WEST, Band, Prism, Proj, Strip,
                            Tile, strip_face)

GRASS = [0x008, 0x001, 0x009, 0x010, 0x011]
CITY = "LAYOUT_CERULEAN_CITY"


def own(w, h):
    return {(i, j) for i in range(w) for j in range(h)}


def with_parts(spec, extra):
    base = spec["parts"]
    spec["parts"] = lambda: base() + extra()
    return spec


def box(name, x0, x1, zf, deep, y_top, front_rows, top_rows, side, top=None):
    return Prism(
        name, x0, x1, [(zf, 0), (zf, y_top), (zf - deep, y_top), (zf - deep, 0)],
        edges={0: Proj(*front_rows), 1: top or Proj(*top_rows), 2: Tile(*side, top=y_top)}, skip=(3,),
        caps=[Band(-64, 200, Tile(*side, top=y_top), zf)])


def panel(name, x0, x1, wall, out, rows):
    v0, v1 = rows
    zf = wall + out
    yb, yt = zf - v1, zf - v0
    end = Tile(x0, v0, x0 + 2, v1, top=yt)
    return Prism(
        name, x0, x1, [(zf, yb), (zf, yt), (wall, yt), (wall, yb)],
        edges={0: Proj(v0, v1), 1: Proj(v0 - out, v0), 2: end}, skip=(3,),
        caps=[Band(yb, yt + 1, end, zf)])


class Sheet:
    def __init__(self, name, x0, x1, v0, v1, foot=None):
        self.name, self.x0, self.x1, self.v0, self.v1 = name, float(x0), float(x1), float(v0), float(v1)
        self.foot = float(v1 if foot is None else foot)

    def emit(self, mesh):
        x0, x1, z = self.x0, self.x1, self.foot
        ya, yb = z - self.v1, z - self.v0
        quad = [(x0, ya, z), (x1, ya, z), (x1, yb, z), (x0, yb, z)]
        mesh.poly([(x, y, zz, x, zz - y) for (x, y, zz) in quad], SHADE_ART, self.name + ".card")


def prop(name, layout, rect, parts, exact):
    return dict(name=name, layout=layout, rect=rect, ground=GRASS, parts=parts, exact=exact,
                owned=own(rect[2], rect[3]))


class Canopy:
    def __init__(self, name, x0, x1, wall, attach, front, low, top, valance, posts, foot, behind, post_z=None):
        self.name, self.x0, self.x1, self.wall, self.post_z = name, x0, x1, wall, post_z
        self.attach, self.front, self.low = attach, front, low
        self.top, self.valance, self.posts, self.foot, self.behind = top, valance, posts, foot, behind

    def emit(self, mesh):
        n, x0, x1, zw = self.name, self.x0, self.x1, self.wall
        ya, (zf, yf), yl = self.attach, self.front, self.low
        up = (0.0, 1.0, 0.0)
        L = math.hypot(zf - zw, ya - yf)
        slope = (0.0, (ya - yf) / L, -(zf - zw) / L)
        a, b = self.top
        strip_face(mesh, [(x0, yf, zf), (x1, yf, zf), (x1, ya, zw), (x0, ya, zw)],
                   (0.0, yf, zf), (1.0, 0.0, 0.0), slope, Strip((a + 1, b), repeat=(a + 1, b), tail=(a, a + 1)),
                   SHADE_ART, n + ".top")
        yw = ya - (yf - yl)
        U = math.hypot(zf - zw, yw - yl)
        under = (0.0, (yw - yl) / U, -(zf - zw) / U)
        strip_face(mesh, [(x0, yw, zw), (x1, yw, zw), (x1, yl, zf), (x0, yl, zf)],
                   (0.0, yl, zf), (1.0, 0.0, 0.0), under, Strip((self.valance[1] - 1, self.valance[1])),
                   SHADE_BACK, n + ".under")
        val = Strip(self.valance)
        strip_face(mesh, [(x0, yl, zf), (x1, yl, zf), (x1, yf, zf), (x0, yf, zf)],
                   (0.0, yl, zf), (1.0, 0.0, 0.0), up, val, SHADE_ART, n + ".valance")
        drop = yf - yl
        for x, shade, flip in ((x0, SHADE_WEST, False), (x1, SHADE_EAST, True)):
            quad = [(x, yl, zf), (x, yf, zf), (x, ya, zw), (x, ya - drop, zw)]
            if flip:
                quad = quad[::-1]
            strip_face(mesh, quad, (x, yl, zf), (0.0, 0.0, -1.0), up,
                       Strip(self.valance, offset=x0 - zf), shade, n + ".flank")
        zp = zf if self.post_z is None else self.post_z
        yp = yw + (yl - yw) * (zp - zw) / (zf - zw)
        for (pa, pb) in self.posts:
            strip_face(mesh, [(pa, 0, zp), (pb, 0, zp), (pb, yp, zp), (pa, yp, zp)],
                       (0.0, 0.0, zp), (1.0, 0.0, 0.0), up,
                       Strip(self.foot, repeat=(self.foot[0], self.foot[0] + 4)), SHADE_ART, n + ".post")
        r0, r1, ylo, yhi = self.behind
        strip_face(mesh, [(x0, ylo, zw + 0.25), (x1, ylo, zw + 0.25), (x1, yhi, zw + 0.25), (x0, yhi, zw + 0.25)],
                   (0.0, ylo, zw + 0.25), (1.0, 0.0, 0.0), up, Strip((r0, r1), repeat=(r0, r1)),
                   SHADE_ART, n + ".wall")


class BackDoor:
    def __init__(self, name, cx, door):
        self.name, self.cx, self.door = name, float(cx), door

    def emit(self, mesh):
        u0, v0, u1, v1 = self.door
        x0, x1, z = self.cx - (u1 - u0) / 2.0, self.cx + (u1 - u0) / 2.0, -0.25
        strip_face(mesh, [(x1, 0, z), (x0, 0, z), (x0, v1 - v0, z), (x1, v1 - v0, z)],
                   (0.0, 0.0, z), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), Strip((v0, v1), offset=u0 - x0),
                   SHADE_BACK, self.name + ".door")


class Retex:
    def __init__(self, part, suffix, uv):
        self.part, self.suffix, self.uv = part, suffix, uv

    def emit(self, mesh):
        tmp = kit.Mesh()
        self.part.emit(tmp)
        for (tri, shade, tag) in tmp.tris:
            if tag.endswith(self.suffix):
                tri = tuple(p[:3] + self.uv for p in tri)
                tag += "~clamp"
            mesh.tri(*tri, shade, tag)


class Ribs:
    def __init__(self, part, rows):
        self.part, self.rows = part, rows

    def emit(self, mesh):
        tmp = kit.Mesh()
        self.part.emit(tmp)
        for (tri, shade, tag) in tmp.tris:
            for end, v in self.rows.items():
                if end in tag:
                    tri = tuple(p[:3] + (p[0], v) for p in tri)
                    tag = tag.split("~")[0] + "~clamp"
            mesh.tri(*tri, shade, tag)


def clip_y(poly, y, above):
    out = []
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        dp, dq = (p[1] - y) * (1 if above else -1), (q[1] - y) * (1 if above else -1)
        if dp >= -1e-6:
            out.append(p)
        if (dp >= -1e-6) != (dq >= -1e-6):
            t = dp / (dp - dq)
            out.append(tuple(p[k] + (q[k] - p[k]) * t for k in range(len(p))))
    return out


class Courses:
    def __init__(self, part, suffix, rows, u, y0):
        self.part, self.suffix, self.rows, self.u, self.y0 = part, suffix, rows, u, float(y0)

    def emit(self, mesh):
        tmp = kit.Mesh()
        self.part.emit(tmp)
        a, b = self.rows
        for (tri, shade, tag) in tmp.tris:
            if self.suffix not in tag:
                mesh.tri(*tri, shade, tag)
                continue
            top = max(p[1] for p in tri)
            lo = self.y0
            while lo < top - 1e-6:
                hi = lo + (b - a)
                poly = clip_y(clip_y([p[:3] for p in tri], lo, True), hi, False)
                if len(poly) >= 3:
                    pts = [p + (self.u, b - (p[1] - lo)) for p in poly]
                    for k in range(1, len(pts) - 1):
                        kit.PlanPrism._tri(mesh, (pts[0], pts[k], pts[k + 1]), (0.0, 0.0, -1.0), shade,
                                           tag.split("~")[0] + "~clamp")
                lo = hi


class Skirt:
    def __init__(self, name, x0, x1, z0, z1, rows, wrap, y0=0):
        self.name, self.x0, self.x1, self.z0, self.z1 = name, float(x0), float(x1), float(z0), float(z1)
        self.rows, self.wrap, self.y0 = rows, wrap, float(y0)

    def emit(self, mesh):
        a, b = self.rows
        e, lo = 0.05, self.y0
        h = lo + b - a
        x0, x1, z0, z1 = self.x0 - e, self.x1 + e, self.z0 - e, self.z1
        faces = (([(x0, lo, z1), (x0, lo, z0), (x0, h, z0), (x0, h, z1)], (0.0, 0.0, -1.0), (-1.0, 0.0, 0.0),
                  SHADE_WEST),
                 ([(x1, lo, z0), (x1, lo, z1), (x1, h, z1), (x1, h, z0)], (0.0, 0.0, 1.0), (1.0, 0.0, 0.0), SHADE_EAST),
                 ([(x0, lo, z0), (x1, lo, z0), (x1, h, z0), (x0, h, z0)], (1.0, 0.0, 0.0), (0.0, 0.0, -1.0), SHADE_BACK))
        u = (self.wrap[0] + self.wrap[1]) / 2.0
        for pts, sdir, normal, shade in faces:
            q = [p + (u, b - (p[1] - lo)) for p in pts]
            for tri in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                kit.PlanPrism._tri(mesh, tri, normal, shade, self.name + ".skirt~clamp")


def house(name, x, y, cells, back=None, owned=None):
    w = cells * 16
    roof = dict(shape="flat_angled", x=(0, w + 1), top_x=(10, w - 10), eave_y=22, top_y=26,
                top=(0, 24), course=(4, 12), end_rows=(0, 24))
    spec = kit.building(
        name, CITY, (x, y, cells, 3), GRASS,
        walls=dict(x=(1, w), front=48, back=0, rows=(27, 48), top=21,
                   side=(8, 35, 16, 39), post=(1, 27, 6, 48)),
        roof=roof,
        exact=[(1, 27, w, 48), (10, 0, w - 11, 24)], **({"owned": owned} if owned else {}))
    base = spec["parts"]

    def parts():
        out = [Retex(p, ".back", (15.5, 23.5)) if isinstance(p, kit.FlatAngledRoof) else p for p in base()]
        out.append(Skirt("base", 1, w, 0, 48, (42, 48), (9, 16)))
        if back is not None:
            out.append(BackDoor("back", back, (32, 31, 48, 46)))
        return out

    spec["parts"] = parts
    return spec


def cut(poly, a, b, c):
    out = []
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        dp, dq = a * p[0] + b * p[2] - c, a * q[0] + b * q[2] - c
        if dp >= -1e-6:
            out.append(p)
        if (dp >= -1e-6) != (dq >= -1e-6):
            t = dp / (dp - dq)
            out.append(tuple(p[k] + (q[k] - p[k]) * t for k in range(len(p))))
    return out


class RoundBackRoof(kit.FlatAngledRoof):
    def __init__(self, base, r, wall_x, wall_back, fill):
        self.__dict__.update(base.__dict__)
        self.r, self.wall_x, self.wall_back, self.fill = float(r), wall_x, float(wall_back), fill

    def emit(self, mesh):
        tmp = kit.Mesh()
        kit.FlatAngledRoof.emit(self, tmp)
        x0, x1, zb, yl, r = self.x0, self.x1, self.zb, self.yl, self.r
        planes = ((1.0, 1.0, x0 + zb + r), (-1.0, 1.0, -x1 + zb + r))
        for (tri, shade, tag) in tmp.tris:
            poly = list(tri)
            for a, b, c in planes:
                if len(poly) >= 3:
                    poly = cut(poly, a, b, c)
            if len(poly) >= 3:
                mesh.poly(poly, shade, tag)
        u, v = self.fill
        rise = r * (self.yt - yl) / (self.xa - x0)
        wx0, wx1 = self.wall_x
        zw = self.wall_back
        for sx, xe, xw in ((1.0, x0, wx0), (-1.0, x1, wx1)):
            a = (xe, yl, zb + r, u, v)
            b = (xe + sx * r, yl, zb, u, v)
            top = (xe + sx * r, yl + rise, zb, u, v)
            kit.PlanPrism._tri(mesh, (a, b, top), (-sx, 0.0, -1.0), kit.SHADE_WEST if sx > 0 else kit.SHADE_EAST,
                               self.name + ".corner~clamp")
            reach = r - sx * (xw - xe) - (zw - zb)
            if reach > 0:
                cap = [(xw, yl, zw, u, v), (xw + sx * reach, yl, zw, u, v), (xw, yl, zw + reach, u, v)]
                kit.PlanPrism._tri(mesh, tuple(cap), (0.0, 1.0, 0.0), SHADE_ART, self.name + ".cap~clamp")


def center(name, layout, x, y):
    walls = dict(x=(1, 79), front=80, back=16, rows=(52, 80), top=28, side=(56, 63, 72, 79), post=None)
    roof = dict(shape="flat_angled", x=(0, 80), top_x=(8, 72), eave_y=28, top_y=38,
                top=(12, 44), course=(16, 24), tail=(10, 12), end_rows=(18, 44))
    rect = (x, y, 5, 5)
    spec = kit.building(name, layout, rect, GRASS, walls=walls, roof=roof,
                        exact=[(1, 52, 79, 74), (6, 74, 74, 80), (8, 12, 72, 52)], owned=own(5, 5))

    def parts():
        w = dict(walls, front=74, side=kit.plain_rect(kit.rect_art(layout, rect), walls["side"], walls["x"],
                                                      walls["rows"]))
        facade = kit.Bevel("facade", [(1, 74), (7, 80), (73, 80), (79, 74)], 0, 28, (56, 72, 79), open_top=True)
        base = kit.roof_parts(roof, walls)[0]
        return (kit.walls_parts(w) + [facade, RoundBackRoof(base, 6, (1, 79), 16, (3.5, 30.5)),
                                      panel("entrance", 22, 56, 80, 4, (48, 64))])

    spec["parts"] = parts
    return spec


DAY_CARE = with_parts(kit.building(
    "route5_day_care", "LAYOUT_ROUTE5", (21, 21, 5, 5), GRASS,
    walls=dict(x=(1, 79), front=80, back=16, rows=(46, 80), top=34,
               side=(3, 46, 7, 80), post=(1, 46, 3, 80)),
    roof=dict(shape="flat_angled", x=(0, 80), top_x=(11, 67), eave_y=35, top_y=42,
              top=(14, 40), course=(20, 28), tail=(8, 9), end_rows=(14, 40)),
    exact=[(1, 46, 79, 80), (11, 14, 67, 46)]),
    lambda: [box("surround", 28, 52, 82, 2, 29, (53, 80), (51, 53), (29, 62, 31, 76))])

def ribbed(spec, rows):
    base = spec["parts"]
    spec["parts"] = lambda: [Courses(Ribs(p, rows), ".back", (39, 45), 25.5, 0) if isinstance(p, kit.FlatAngledRoof)
                             else p for p in base()]
    return spec


SEA_COTTAGE = ribbed(with_parts(kit.building(
    "route25_sea_cottage", "LAYOUT_ROUTE25", (49, 1, 5, 4), GRASS,
    walls=dict(x=(1, 79), front=64, back=0, rows=(45, 64), top=19,
               side=(18, 39, 33, 45), post=None),
    roof=dict(shape="flat_angled", x=(0, 80), top_x=(24, 55), eave_y=21, top_y=34,
              top=(30, 32), course=(30, 32), end_rows=(31, 33)),
    exact=[(1, 45, 79, 64), (24, 1, 55, 45)]),
    lambda: [box("chimney", 56, 72, 56.5, 13, 42.5, (14, 32), (1, 14), (60, 16, 62, 22)),
             Skirt("base", 1, 79, 0, 64, (61, 64), (16, 27)),
             Skirt("frieze", 1, 79, 0, 64, (42, 45), (18, 33), 19)]), {".end_w": 20.5, ".end_e": 31.5})

MART = with_parts(kit.building(
    "cerulean_mart", CITY, (27, 25, 4, 4), GRASS,
    walls=dict(x=(1, 63), front=64, back=16, rows=(44, 64), top=20,
               side=(9, 55, 23, 62), post=None),
    roof=dict(shape="flat_angled", x=(0, 64), top_x=(8, 56), eave_y=22, top_y=32,
              top=(8, 34), course=(8, 16), tail=(2, 8), end_rows=(8, 34)),
    exact=[(1, 44, 63, 64), (8, 8, 56, 44)], owned=own(4, 4)),
    lambda: [panel("entrance", 14, 48, 64, 4, (30, 46))])

GYM = with_parts(kit.building(
    "cerulean_gym", CITY, (28, 17, 7, 5), GRASS,
    walls=dict(x=(1, 111), front=72, back=16, rows=(47, 72), top=25,
               side=(37, 47, 40, 72), post=(1, 47, 3, 72)),
    roof=dict(shape="flat", x=(0, 112), cornice=(41, 47), top=(4, 41), course=(10, 18), tail=(1, 4),
              rim=(8, 41, 16, 47)),
    exact=[(1, 47, 111, 72), (42, 64, 71, 80), (7, 4, 105, 47)], owned=own(7, 5)),
    lambda: [box("porch", 42, 71, 80, 8, 16, (64, 80), (56, 64), (37, 64, 41, 72), top=Proj(63, 64)),
             panel("emblem", 41, 71, 78, 2, (50, 64))])

BS_RECT = (12, 23, 4, 6)
BS_WALLS = dict(x=(1, 63), front=96, back=16, rows=(56, 96), top=40, side=(6, 55, 58, 64), post=(1, 56, 4, 96))
BS_ROOF = dict(shape="flat", x=(0, 64), cornice=(52, 56), top=(16, 52), course=(16, 32), tail=(10, 16),
               rim=(2, 52, 10, 56))


def bike_shop_parts():
    side = kit.plain_rect(kit.rect_art(CITY, BS_RECT), BS_WALLS["side"], BS_WALLS["x"], BS_WALLS["rows"])
    y0, y1 = BS_WALLS["top"], BS_WALLS["top"] + 4
    corners = ((1.0, -1.0, -93.0), (-1.0, -1.0, -157.0), (1.0, 1.0, 19.0), (-1.0, 1.0, -45.0))
    bevels = [((0, 93), (3, 96)), ((61, 96), (64, 93)), ((64, 19), (61, 16)), ((3, 16), (0, 19))]
    return (kit.walls_parts(dict(BS_WALLS, side=side))
            + [kit.Clipped(p, corners) for p in kit.roof_parts(BS_ROOF, BS_WALLS)]
            + [ProjWall("bevel_%d" % i, p, q, y0, y1) for i, (p, q) in enumerate(bevels)]
            + [Canopy("awning", 3, 61, 96, 24, (100, 19), 13, (72, 81), (81, 87),
                      ((5, 8), (56, 59)), (88, 96), (56, 64, 9, 24)),
               Patch("foot_w", 4, 14, 96.05, (87, 96), 20),
               Patch("foot_e", 51, 61, 96.05, (87, 96), 20)])


class Patch:
    def __init__(self, name, x0, x1, z, rows, u0):
        self.name, self.x0, self.x1, self.z, self.rows, self.u0 = name, float(x0), float(x1), z, rows, u0

    def emit(self, mesh):
        a, b = self.rows
        x0, x1, z = self.x0, self.x1, self.z
        strip_face(mesh, [(x0, 0, z), (x1, 0, z), (x1, b - a, z), (x0, b - a, z)], (x0, 0.0, z),
                   (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), Strip((a, b), offset=self.u0), SHADE_ART, self.name + ".patch")


BIKE_SHOP = dict(name="cerulean_bike_shop", layout=CITY, rect=BS_RECT, ground=GRASS, parts=bike_shop_parts,
                 exact=[(1, 56, 63, 68), (1, 68, 3, 96), (61, 68, 63, 96), (2, 16, 62, 56)], owned=own(4, 6))

def pylon(lo, hi, dv=0, cap=0, crown=None):
    top = dv - cap if crown is None else crown[1]
    extra = [] if crown is None else [Sheet("pylon_crown", 0, 16, crown[0], crown[1], 21 + dv)]
    return lambda: [Sheet("pylon_base", lo[0], lo[1], 11 + dv, 21 + dv),
                    Sheet("pylon_top", hi[0], hi[1], top, 11 + dv, 21 + dv)] + extra


VENTS = (16, 48, 80, 112)


class ProjWall:
    def __init__(self, name, p, q, y0, y1):
        self.name, self.p, self.q, self.y0, self.y1 = name, p, q, float(y0), float(y1)

    def emit(self, mesh):
        (xa, za), (xb, zb) = self.p, self.q
        L = math.hypot(xb - xa, zb - za)
        normal = (-(zb - za) / L, 0.0, (xb - xa) / L)
        quad = [(x, y, z, x, z - y) for (x, y, z) in
                [(xa, self.y0, za), (xb, self.y0, zb), (xb, self.y1, zb), (xa, self.y1, za)]]
        for tri in ((quad[0], quad[1], quad[2]), (quad[0], quad[2], quad[3])):
            kit.PlanPrism._tri(mesh, tri, normal, SHADE_ART, self.name + ".wall~proj")


PP_CHAMFERS = [((0, 91), (10, 96)), ((134, 96), (144, 91))]

PP_RECT = (3, 35, 9, 7)
PP_WALLS = dict(x=(0, 144), front=96, back=0, rows=(58, 96), top=38, side=(13, 59, 29, 96), post=None)
PP_ROOF = dict(shape="flat", x=(0, 144), cornice=(48, 58), top=(9, 48), course=(40, 44), tail=(0, 9),
               rim=(13, 48, 21, 58))
PP_UNITS = [dict(x=(x - 5, x + 22), front=86, deep=14, high=8, side=(x - 5, 20, x - 3, 30)) for x in VENTS]


def can_plan(x, front, deep, n=10):
    back = front - deep
    arc = [(x + 8 - 8 * math.cos(math.pi * k / n), back + deep * math.sin(math.pi * k / n)) for k in range(n + 1)]
    return arc


def power_plant_parts():
    side = kit.plain_rect(kit.rect_art("LAYOUT_ROUTE10", PP_RECT), PP_WALLS["side"], PP_WALLS["x"],
                          PP_WALLS["rows"])
    corners = ((0.5, -1.0, -91.0), (-0.5, -1.0, -163.0))
    top = PP_WALLS["top"] + PP_ROOF["cornice"][1] - PP_ROOF["cornice"][0]
    return (kit.walls_parts(dict(PP_WALLS, front=91, side=side))
            + [kit.Clipped(p, corners) for p in kit.roof_parts(PP_ROOF, PP_WALLS)]
            + [kit.BevelFace("cornice_%d" % i, p, q, PP_WALLS["top"], top) for i, (p, q) in enumerate(PP_CHAMFERS)]
            + [kit.Bevel("front", [(0, 91), (10, 96), (134, 96), (144, 91)], 0, PP_WALLS["top"], (13, 29, 96),
                         open_top=True),
               kit.Bevel("bay", [(30, 96), (38, 104), (106, 104), (114, 96)], 0, 44, (13, 19, 72))]
            + kit.unit_parts(PP_UNITS, top)
            + [kit.PlanPrism("can_%d" % i, can_plan(x, 86, 9), top, top + 29, (x + 1, x + 3, 38))
               for i, x in enumerate(VENTS)])


POWER_PLANT = dict(name="route10_power_plant", layout="LAYOUT_ROUTE10", rect=PP_RECT, ground=GRASS,
                   parts=power_plant_parts, owned=own(9, 7),
                   exact=[(0, 9, 144, 96), (38, 96, 106, 104)] + [(x, 0, x + 16, 9) for x in VENTS])

WOOD_FLOOR = ("7b7b7b", "94835a", "ac9c73", "c5bd8b", "d5d594")
WOOD_RUG = ("5a7bb4", "ded583", "fff683")
SHOP_FLOOR = ("d5ded5", "eeeede", "acbdac", "83948b")
SHOP_WALL = ("deac7b", "cdcdb4", "acac8b", "bd9462")
COTTAGE_FLOOR = ("bdac5a", "a49c5a", "838b5a", "9c8b5a")
DC_FLOOR = ("e6e683", "ded583", "9c9c62", "7b7b62")
DC_RUG = ("cd94c5", "acac83", "dedeac", "eee6ac")


def edge(w, h, side):
    return kit.edge_s(w * 16, h * 16)


def room(layout, size, ground, stop, plain_x, pieces, name=None, foot=32, side=None):
    w, h = size
    if side is None and foot == 32:
        side = (plain_x * 16, 0, plain_x * 16 + 16, 32)
        shell = plain_room(w, h, plain_x, True)
    else:
        side = side or (plain_x * 16, 0, plain_x * 16 + 16, foot)
        shell = room_shell(w * 16, h * 16, foot, side)
    return dict(name=name or layout[len("LAYOUT_"):].lower() + "_room", rect=(0, 0, w, h), stop=stop,
                interior=dict(layout=layout, ground=[ground],
                              pieces=own_shell(pieces + shell + [edge(w, h - 1, side)])))


def table(x, y, leave, name="table"):
    return piece(name, [(x, y, x + 30, y + 30)], 10, leave=leave, solid=True)


def plant(name, x, y, leave, clear=True):
    pc = piece(name, [(x, y - 2, x + 16, y + 28)], 28, leave=leave, card=True)
    return kit.clear_floor(pc) if clear else pc


def bike(name, x, y):
    return piece(name, [(x, y, x + 21, y + 15)], 14, leave=SHOP_FLOOR, card=True)


GYM_SIDE = (32, 16, 48, 48)
GYM_POOL = ("9ccdf6", "bdcde6", "dee6f6", "ffffff", "948b83")


def gym_shell():
    return [
        piece("wall", [(16, 0, 256, 48)], 48, fill=16, foot=48, side=GYM_SIDE),
        piece("side_w", [], 48, side=GYM_SIDE, walls=[((16, 320), (16, 48))],
              cells=[(0, y) for y in range(20)]),
        piece("side_e", [], 48, side=GYM_SIDE, walls=[((256, 48), (256, 320))],
              cells=[(16, y) for y in range(20)]),
        piece("statue_w", [(96, 256, 112, 288)], 24, solid=True),
        piece("statue_e", [(160, 256, 176, 288)], 24, solid=True),
        kit.clear_floor(piece("ladder_w", [(48, 280, 64, 293)], 13, leave=GYM_POOL, card=True)),
        kit.clear_floor(piece("ladder_e", [(208, 280, 224, 293)], 13, leave=GYM_POOL, card=True)),
        kit.edge_s(272, 320),
    ]


GYM_ROOM = dict(name="cerulean_city_gym_room", rect=(0, 0, 17, 20), stop=("MAP_CERULEAN_CITY_GYM", 8, 17),
                interior=dict(layout="LAYOUT_CERULEAN_CITY_GYM", ground=[0x281],
                              pieces=own_shell(gym_shell())))

PP_BLOCKS = [
    (21, 6, 23), (25, 6, 30), (11, 7, 14), (16, 7, 20), (1, 8, 4), (6, 8, 7),
    (1, 14, 10), (11, 14, 20), (21, 14, 23), (25, 14, 30), (33, 14, 39), (41, 14, 48),
    (21, 19, 44), (1, 20, 5), (4, 24, 10), (14, 24, 20), (21, 28, 45), (1, 29, 6),
    (8, 29, 10), (11, 29, 17), (11, 34, 14), (16, 34, 32), (33, 34, 36), (39, 34, 48),
]

PP_COLUMNS = [
    (7, 8, 12), (8, 8, 12), (8, 28, 29), (9, 8, 12),
    (9, 28, 29), (10, 3, 5), (10, 7, 17), (10, 20, 39), (11, 13, 14),
    (13, 13, 14), (18, 6, 7), (19, 3, 4), (19, 6, 7), (20, 3, 12),
    (20, 14, 22), (20, 24, 31), (24, 33, 34), (25, 33, 34), (28, 36, 38), (29, 36, 38),
    (30, 6, 19), (30, 36, 38), (32, 34, 39), (33, 3, 14), (34, 3, 4), (34, 33, 34),
    (35, 33, 34), (39, 33, 34), (40, 33, 34), (41, 33, 34), (42, 33, 34), (43, 33, 34),
    (44, 19, 28), (44, 33, 34), (45, 13, 14), (45, 33, 34), (46, 13, 14), (46, 33, 34),
    (47, 3, 4), (47, 13, 14), (47, 33, 34),
]

PP_COILS = {
    'coil_a': [
        (1, 16), (2, 16), (3, 16), (4, 3), (4, 16), (5, 3), (6, 3), (7, 3), (7, 26), (8, 3),
        (8, 26), (9, 26), (11, 9), (11, 31), (11, 36), (12, 9), (12, 31), (12, 36), (14, 3), (15, 3),
        (16, 3), (16, 16), (17, 3), (17, 9), (17, 16), (18, 3), (18, 9), (18, 16), (19, 9), (19, 16),
        (19, 36), (20, 36), (21, 21), (21, 36), (22, 21), (22, 36), (23, 21), (27, 8), (28, 8), (29, 8),
        (29, 30), (30, 30), (31, 30), (31, 36), (32, 30), (35, 3), (36, 3), (37, 3), (39, 30), (44, 3),
        (45, 3), (46, 3), (46, 36), (47, 36),
    ],
    'coil_b': [
        (2, 17), (2, 34), (2, 35), (7, 4), (8, 4), (8, 27), (8, 33), (8, 34), (8, 35), (9, 27),
        (9, 33), (9, 34), (9, 35), (9, 36), (12, 10), (12, 11), (12, 20), (12, 21), (13, 11), (13, 12),
        (13, 20), (13, 21), (17, 4), (18, 4), (18, 5), (18, 10), (18, 17), (18, 37), (19, 4), (19, 5),
        (19, 10), (19, 17), (19, 18), (19, 19), (19, 37), (20, 37), (21, 37), (23, 22), (23, 23), (24, 31),
        (24, 32), (25, 25), (25, 31), (25, 32), (26, 25), (28, 9), (29, 9), (29, 10), (30, 31), (31, 37),
        (34, 32), (35, 4), (35, 5), (35, 7), (35, 8), (35, 31), (35, 32), (36, 4), (36, 7), (36, 8),
        (36, 25), (36, 31), (36, 32), (36, 33), (37, 4), (37, 25), (37, 33), (37, 34), (38, 6), (38, 7),
        (38, 25), (39, 7), (39, 8), (39, 9), (39, 10), (39, 25), (39, 32), (40, 7), (40, 8), (40, 9),
        (40, 23), (40, 25), (40, 32), (41, 7), (41, 23), (41, 32), (42, 6), (42, 9), (42, 10), (42, 32),
        (43, 6), (43, 9), (43, 10), (43, 11), (43, 32), (44, 4), (44, 5), (44, 9), (44, 10), (44, 11),
        (44, 32), (45, 12), (45, 32), (46, 4), (46, 12), (46, 31), (46, 32), (47, 4), (47, 5), (47, 6),
        (47, 7), (47, 8), (47, 12), (47, 29), (47, 30), (47, 31), (47, 32),
    ],
    'wall_rock': [
        (34, 4), (34, 5), (34, 6), (34, 7), (34, 8), (34, 9), (11, 10), (11, 11), (11, 12), (1, 17),
        (1, 18), (11, 20), (11, 21), (11, 22), (1, 33), (1, 34), (1, 35), (1, 36), (11, 37),
    ],
    'coil_c': [
        (24, 22), (25, 22), (27, 22), (28, 22), (29, 22), (30, 22), (31, 22), (32, 22), (33, 22), (34, 22),
        (35, 22), (36, 22), (37, 22), (38, 4), (38, 22), (39, 4), (39, 5), (39, 22), (40, 4), (40, 5),
        (41, 4), (41, 5), (42, 4), (43, 4), (44, 36), (45, 10), (45, 36), (46, 10), (47, 10),
    ],
    'coil_d': [
        (24, 23), (25, 23), (26, 23), (27, 23), (27, 25), (28, 23), (28, 25), (29, 23), (29, 25), (30, 23),
        (30, 25), (31, 23), (31, 25), (32, 23), (32, 25), (33, 23), (33, 25), (34, 23), (34, 25), (34, 37),
        (35, 23), (35, 25), (35, 37), (36, 23), (37, 23), (38, 5), (38, 23), (38, 37), (39, 6), (39, 23),
        (39, 37), (40, 6), (40, 37), (41, 6), (42, 5), (43, 5), (44, 37), (45, 11), (45, 37), (46, 11),
        (47, 11),
    ],
}
PP_FLOOR = ("a49ca4", "cdc5bd", "e6dec5")
PP_SHADE = ("d5cdac",)
PP_BLOCK_SIDE = (48, 240, 64, 256)
PP_COLUMN_SIDE = (32, 472, 48, 496)
PP_SIDE = (64, 8, 80, 48)


def runs(cells, axis):
    out = []
    for c in cells:
        prev = (c[0] - 1, c[1]) if axis == 0 else (c[0], c[1] - 1)
        if out and out[-1][1] == prev:
            out[-1][1] = c
        else:
            out.append([c, c])
    return out


def power_plant_room():
    out = []
    for i, (x0, y, x1) in enumerate(PP_BLOCKS):
        out.append(piece("block_%d" % i, [(x0 * 16, y * 16, x1 * 16, y * 16 + 32)], 24,
                         foot=y * 16 + 32, back=y * 16 + 24, side=PP_BLOCK_SIDE))
    for i, (x, y0, y1) in enumerate(PP_COLUMNS):
        high = min(24, (y1 - y0) * 16 - 4)
        out.append(piece("partition_%d" % i, [(x * 16, y0 * 16, x * 16 + 16, y1 * 16)], high,
                         foot=y1 * 16, back=y0 * 16 + high, side=PP_COLUMN_SIDE))
    rocks = sorted({c for k in ("coil_a", "coil_b", "wall_rock") for c in PP_COILS[k]}, key=lambda c: (c[1], c[0]))
    for (x, y) in rocks:
        out.append(piece("rocks_%d_%d" % (x, y), [(x * 16, y * 16, x * 16 + 16, y * 16 + 16)],
                         8, back=y * 16 + 8, leave=PP_FLOOR + PP_SHADE, solid=True, side="plain"))
    cans = sorted({c for k in ("coil_c", "coil_d") for c in PP_COILS[k]})
    for (x, y0), (_, y1) in runs(cans, 1):
        out.append(piece("cans_%d_%d" % (x, y0), [(x * 16, y0 * 16 - 8, x * 16 + 16, y1 * 16 + 16)], 16,
                         round="lathe", posts=(16, 16), turn=(12, 3), leave=PP_FLOOR))
    return out


def power_plant_shell(w, h):
    return [
        piece("wall", [(0, 0, w, 48)], 48, fill=16, foot=48, side=(64, 0, 80, 48)),
        piece("side_w", [], 40, side=PP_SIDE, walls=[((16, h - 8), (16, 48))],
              cells=[(0, y) for y in range(h // 16)]),
        piece("side_e", [], 40, side=PP_SIDE, walls=[((w - 16, 48), (w - 16, h - 8))],
              cells=[(w // 16 - 1, y) for y in range(h // 16)]),
        kit.edge_s(w, h - 16),
    ]


PP_ROOM = dict(name="power_plant_room", rect=(0, 0, 49, 40), stop=("MAP_POWER_PLANT", 5, 37),
               interior=dict(layout="LAYOUT_POWER_PLANT", ground=[0x29f],
                             pieces=own_shell(power_plant_room() + power_plant_shell(784, 640))))


ROOMS = [
    GYM_ROOM,
    PP_ROOM,
    room("LAYOUT_CERULEAN_CITY_HOUSE1", (10, 10), 0x109, ("MAP_CERULEAN_CITY_HOUSE1", 3, 7), 5,
         [table(113, 82, WOOD_FLOOR + WOOD_RUG)], side=(33, 0, 35, 32)),
    room("LAYOUT_CERULEAN_CITY_HOUSE2", (10, 9), 0x109, ("MAP_CERULEAN_CITY_HOUSE2", 3, 6), 0,
         [table(49, 66, WOOD_FLOOR + WOOD_RUG),
          piece("book", [(129, 39, 144, 52)], 1, leave=WOOD_FLOOR, solid=True),
          piece("fallen_plant", [(131, 107, 160, 124)], 8, leave=WOOD_FLOOR, solid=True, side="plain")],
         side=(88, 0, 90, 32)),
    room("LAYOUT_CERULEAN_CITY_HOUSE5", (11, 9), 0x109, ("MAP_CERULEAN_CITY_HOUSE5", 4, 6), 0,
         [table(129, 50, WOOD_FLOOR, "table_n"), table(129, 82, WOOD_FLOOR, "table_s"),
          plant("plant_n", 16, 68, WOOD_FLOOR), plant("plant_s", 16, 100, WOOD_FLOOR),
          plant("plant_nw", 0, 68, WOOD_FLOOR), plant("plant_sw", 0, 100, WOOD_FLOOR)]
         + [plant("plant_b%d" % i, i * 16, 12, WOOD_FLOOR, False) for i in range(3)]
         + [dict(piece("shelf_w", [(113, 11, 144, 40)], 21, leave=WOOD_FLOOR, back=32, side="plain"), alone=True),
            dict(piece("shelf_e", [(144, 11, 176, 40)], 21, leave=WOOD_FLOOR, back=32, side="plain"), alone=True)],
         side=(79, 0, 81, 32)),
    room("LAYOUT_HOUSE1", (11, 9), 0x109, ("MAP_CERULEAN_CITY_HOUSE3", 4, 6), 4,
         [table(81, 66, WOOD_FLOOR + WOOD_RUG)], side=(64, 0, 66, 32)),
    room("LAYOUT_CERULEAN_CITY_BIKE_SHOP", (11, 10), 0x29e, ("MAP_CERULEAN_CITY_BIKE_SHOP", 5, 7), 0,
         [plant("plant", 81, 36, SHOP_FLOOR + SHOP_WALL),
          piece("machine", [(128, 35, 144, 80)], 26, leave=SHOP_FLOOR + SHOP_WALL, solid=True),
          piece("desk", [(144, 61, 176, 80)], 12, leave=SHOP_FLOOR, solid=True),
          piece("toolbox_n", [(128, 96, 143, 112)], 8, leave=SHOP_FLOOR, solid=True),
          piece("toolbox_s", [(144, 128, 159, 144)], 8, leave=SHOP_FLOOR, solid=True)]
         + [bike("bike_%d" % i, x, y) for i, (x, y) in enumerate(
             [(27, 49), (59, 49), (11, 65), (59, 65), (27, 81), (59, 81), (27, 113), (27, 129)])], foot=48),
    room("LAYOUT_ROUTE25_SEA_COTTAGE", (15, 11), 0x288, ("MAP_ROUTE25_SEA_COTTAGE", 7, 8), 5,
         [piece("pod_w", [(34, 16, 78, 64)], 32, leave=COTTAGE_FLOOR, solid=True),
          piece("pod_e", [(146, 16, 190, 64)], 32, leave=COTTAGE_FLOOR, solid=True),
          piece("rail", [(78, 33, 146, 40)], 6, leave=COTTAGE_FLOOR, against=32),
          piece("crate_1", [(16, 48, 32, 64)], 10, leave=COTTAGE_FLOOR, solid=True),
          piece("crates_5", [(80, 48, 112, 64)], 10, leave=COTTAGE_FLOOR, solid=True),
          piece("crate_7", [(114, 48, 125, 64)], 10, leave=COTTAGE_FLOOR, solid=True),
          piece("box_8", [(128, 48, 144, 64)], 10, leave=COTTAGE_FLOOR, solid=True),
          piece("crate_13", [(208, 48, 224, 64)], 10, leave=COTTAGE_FLOOR, solid=True),
          piece("desk", [(64, 78, 96, 105)], 12, leave=COTTAGE_FLOOR, solid=True),
          plant("plant_sw0", 16, 132, COTTAGE_FLOOR), plant("plant_sw1", 32, 132, COTTAGE_FLOOR),
          plant("plant_se0", 208, 132, COTTAGE_FLOOR), plant("plant_se1", 224, 132, COTTAGE_FLOOR)]),
    room("LAYOUT_ROUTE5_POKEMON_DAY_CARE", (12, 9), 0x287, ("MAP_ROUTE5_POKEMON_DAY_CARE", 4, 6), 1,
         [piece("table", [(112, 64, 144, 96)], 8, leave=DC_FLOOR + DC_RUG, solid=True),
          piece("post", [(65, 25, 72, 48), (61, 48, 72, 62)], 30, leave=DC_FLOOR, solid=True)]
         + [piece("planter_%s" % k, [(x, y, x + 16, y + 32)], 9, leave=DC_FLOOR, solid=True, side="plain")
            for k, x, y in (("nw", 0, 64), ("sw", 0, 96), ("e", 176, 96))], side=(50, 0, 52, 32)),
]

SPECS = [
    house("cerulean_house7", 8, 9, 7, back=40, owned=own(7, 3)),
    house("cerulean_house2", 28, 9, 7, back=56, owned=own(7, 3)),
    house("cerulean_house3", 13, 15, 7, owned=own(7, 3)),
    house("cerulean_house6", 15, 9, 6),
    house("cerulean_house_win6", 38, 8, 6),
    house("cerulean_house_win5", 31, 26, 5),
    center("cerulean_pc", CITY, 20, 15),
    MART,
    GYM,
    BIKE_SHOP,
    center("route10_pc", "LAYOUT_ROUTE10", 11, 16),
    DAY_CARE,
    SEA_COTTAGE,
    POWER_PLANT,
    prop("route10_pylon_w", "LAYOUT_ROUTE10", (2, 35, 1, 3), pylon((0, 12), (1, 16), 16, crown=(10, 16)), [(0, 10, 16, 37)]),
    prop("route10_pylon_e", "LAYOUT_ROUTE10", (12, 35, 1, 3), pylon((4, 16), (0, 15), 16, crown=(10, 16)), [(0, 10, 16, 37)]),
    prop("route10_pylon_sw", "LAYOUT_ROUTE10", (2, 38, 1, 2), pylon((0, 12), (1, 16), 8, 6), [(0, 2, 16, 29)]),
    prop("route10_pylon_se", "LAYOUT_ROUTE10", (12, 39, 1, 2), pylon((4, 16), (0, 15)), [(0, 0, 16, 21)]),
    prop("cerulean_bike_rack", CITY, (11, 25, 1, 3),
         lambda: [Sheet("bike_%d_%d" % (i, d), 0, 16, v, v + 16 - d) for i, v in enumerate((0, 16, 32))
                  for d in range(3)],
         [(0, 0, 16, 48)]),
] + ROOMS
