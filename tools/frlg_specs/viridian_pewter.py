"""Viridian City, Pewter City and the routes between them up to Indigo Plateau."""

import math

import _kit as kit
from voxel_building import Band, PlanPrism, Prism, Proj, Strip, Tile
from voxel_building_specs_hoenn import GableRoof, center_escalator, facet, own_shell, piece, plain_room

VIRIDIAN_GROUND = [0x008, 0x001, 0x009, 0x010, 0x011, 0x004, 0x176, 0x16e, 0x166]
PEWTER_GROUND = [0x008, 0x001, 0x009, 0x010, 0x011, 0x004, 0x1b9, 0x1c1, 0x1c9]
ROUTE_GROUND = [0x008, 0x001, 0x009, 0x010, 0x011, 0x004]


def own(w, h):
    return {(i, j) for i in range(w) for j in range(h)}


def panel(name, x0, x1, wall, out, rows):
    v0, v1 = rows
    zf = wall + out
    yb, yt = zf - v1, zf - v0
    end = Tile(x0, v0, x0 + 2, v1, top=yt)
    return Prism(
        name, x0, x1, [(zf, yb), (zf, yt), (wall, yt), (wall, yb)],
        edges={0: Proj(v0, v1), 1: Proj(v0 - out, v0), 2: end}, skip=(3,),
        caps=[Band(yb, yt + 1, end, zf)])


def center(name, layout, x, y, ground, w=5):
    px = w * 16
    spec = kit.building(
        name, layout, (x, y, w, w), ground,
        walls=dict(x=(1, px - 1), front=px, back=16, rows=(52, px), top=28,
                   side=(px - 24, 60, px - 8, px - 2), post=None),
        roof=dict(shape="flat_angled", x=(0, px), top_x=(8, px - 8), eave_y=28, top_y=38,
                  top=(14, 44), course=(16, 26), tail=(10, 12), end_rows=(14, 44)),
        exact=[(1, 52, px - 1, px), (8, 14, px - 8, 52)])
    return with_parts(kit.chamfered(spec), lambda: [panel("entrance", 22, 56, px, 4, (48, 64))])


def mart(name, layout, x, y, ground):
    spec = kit.building(
        name, layout, (x, y, 4, 4), ground,
        walls=dict(x=(1, 63), front=64, back=16, rows=(42, 64), top=24,
                   side=(49, 46, 55, 62), post=None),
        roof=dict(shape="flat_angled", x=(0, 64), top_x=(8, 56), eave_y=24, top_y=36,
                  top=(6, 30), course=(10, 18), tail=(2, 4), end_rows=(6, 30)),
        exact=[(1, 42, 63, 64), (8, 6, 56, 42)])
    return with_parts(kit.chamfered(spec), lambda: [panel("entrance", 16, 48, 64, 4, (30, 47))])


def gym(name, layout, x, y, w, ground):
    px = w * 16
    spec = kit.building(
        name, layout, (x, y, w, 5), ground,
        walls=dict(x=(1, px - 1), front=72, back=16, rows=(48, 72), top=24,
                   side=(px - 24, 64, px - 6, 70), post=None),
        roof=dict(shape="flat_angled", x=(0, px), top_x=(8, px - 8), eave_y=26, top_y=32,
                  top=(4, 42), course=(10, 18), tail=(1, 3), end_rows=(4, 42)),
        exact=[(1, 48, px - 1, 72), (8, 4, px - 8, 48), (41, 72, 71, 80)])
    spec = with_canopy(spec, 41, 71, 72, 50, 64)
    return with_parts(spec, lambda: [box("vestibule", 41, 71, 80, 8, 13, (67, 80), (59, 67), (41, 64, 43, 72))])


def box(name, x0, x1, zf, deep, y_top, front_rows, top_rows, side):
    return Prism(
        name, x0, x1, [(zf, 0), (zf, y_top), (zf - deep, y_top), (zf - deep, 0)],
        edges={0: Proj(*front_rows), 1: Proj(*top_rows), 2: Tile(*side, top=y_top)}, skip=(3,),
        caps=[Band(-64, 200, Tile(*side, top=y_top), zf)])


def canopy(name, x0, x1, zw, vt, vb, t=4, posts=()):
    d = (vb - vt - t) / 2.0
    zf = zw + d
    y_hi, y_ft, y_lo = zw - vt, zf - (vb - t), zf - vb
    end = Tile(x0 + 2, vb - t, x0 + 6, vb, top=y_ft)
    out = [Prism(name, x0, x1, [(zf, y_lo), (zf, y_ft), (zw, y_hi), (zw, y_lo)],
                 edges={0: Proj(vb - t, vb), 1: Proj(vt, vb - t), 3: Proj(vb - 1, vb)}, skip=(2,),
                 caps=[Band(y_lo, y_hi + 1, end, zf)])]
    for i, (pa, pb, foot) in enumerate(posts):
        post = Tile(pa, vb, pb, foot, top=y_lo)
        out.append(Prism("%s_post_%d" % (name, i), pa, pb, [(zf, 0), (zf, y_lo), (zf - 2, y_lo), (zf - 2, 0)],
                         edges={0: Proj(vb, foot), 2: post}, skip=(1, 3), caps=[Band(0, y_lo + 1, post, zf)]))
    return out


def with_canopy(spec, *args, **kw):
    return with_parts(spec, lambda: canopy("canopy", *args, **kw))


def with_parts(spec, extra):
    base = spec["parts"]
    spec["parts"] = lambda: base() + extra()
    return spec


def back_door(name, x0, x1, art, deep=2):
    h = art[3] - art[1]
    door = Tile(*art, top=h)
    return Prism(name, x0, x1, [(0, 0), (0, h), (-deep, h), (-deep, 0)],
                 edges={1: Tile(art[0], art[1], art[2], art[1] + deep, top=h), 2: door}, skip=(0, 3),
                 caps=[Band(0, h + 1, Tile(art[0], art[1], art[0] + 2, art[3], top=h), 0)])


def gable_house(name, layout, rect, ground, cap, teeth, slope, fascia, facade, side, gable, ridge_end,
                front=None, ridge_wrap=None, **extra):
    x, y, w, h = rect
    px = w * 16
    front = front or h * 16
    top = front - facade
    return kit.building(
        name, layout, rect, ground,
        walls=dict(x=(1, px - 1), front=front, back=16, rows=(facade, front), top=top,
                   side=side, post=None),
        roof=dict(shape="gable", x=(0, px), eave_y=top + 2, fascia=fascia, slope=slope,
                  course=(slope[0], slope[0] + 8), teeth=teeth, cap=cap, pitch=22.0,
                  ridge_end=ridge_end, gable=gable, ridge_wrap=ridge_wrap),
        exact=[(1, facade, px - 1, front), (0, slope[0], px, facade)], **extra)


def kanto_house(name, rect, planters=False):
    spec = gable_house(name, "LAYOUT_VIRIDIAN_CITY", rect, VIRIDIAN_GROUND,
                       cap=(8, 16), teeth=(16, 20), slope=(20, 42), fascia=(42, 46), facade=46,
                       side=(32, 48, 40, 64), gable=(32, 48, 40, 64), ridge_end=(2, 16, 10, 20),
                       front=64, ridge_wrap=(16, 48))
    orange = (65, 12, 67, 22)

    def extra():
        out = [box("chimney", 49, 63, 62, 16, 38, (24, 42), (8, 24), orange)]
        if planters:
            out += [box("planter_w", 1, 16, 74, 10, 10, (64, 74), (54, 64), (2, 66, 4, 72)),
                    box("planter_e", 33, 79, 74, 10, 10, (64, 74), (54, 64), (34, 66, 36, 72))]
        return out
    return with_parts(spec, extra)


def flat_block(name, layout, rect, ground, front, back, facade, cornice, roof0, side, course=(8, 24)):
    x, y, w, h = rect
    px = w * 16
    top = front - facade
    return kit.building(
        name, layout, rect, ground,
        walls=dict(x=(0, px), front=front, back=back, rows=(facade, front), top=top,
                   side=side, post=None),
        roof=dict(shape="flat", x=(0, px), cornice=cornice, top=(roof0 + 1, cornice[0]), course=course,
                  tail=(roof0, roof0 + 2), rim=(8, cornice[0], 16, cornice[1])),
        exact=[(0, facade, px, front), (0, roof0 + 2, px, facade)])


def roof_piece(name, layout, rect, ground, height, side):
    x, y, w, h = rect
    px, front = w * 16, h * 16
    return flat_block(name, layout, rect, ground, front, 0, front - height + 6,
                      (front - height, front - height + 6), 2, side)


def wall_run(name, x, y, tops, foot):
    dx, dz = x * 16, y * 16
    parts, i = [], 0
    while i < len(tops):
        j = i
        while j < len(tops) and tops[j] == tops[i]:
            j += 1
        height = foot - tops[i] - 8
        plan = [(dx + i * 16, dz + foot), (dx + j * 16, dz + foot), (dx + j * 16, dz + tops[i] + height),
                (dx + i * 16, dz + tops[i] + height)]
        parts.append(PlanPrism("%s_%d" % (name, i), plan, 0, height, (dx + 18, dx + 26, dz + foot)))
        i = j
    return (parts,
            [(dx + i * 16, dz + t, dx + i * 16 + 16, dz + foot) for i, t in enumerate(tops)],
            {(x + i, y + j) for i, t in enumerate(tops) for j in range(t // 16, foot // 16)})


def bar(name, dx, dz, v, top, t=6):
    zb, zf = dz + v + top, dz + v + top + 6
    return kit.Bevel(name, [(dx + 16, zf), (dx + 64, zf), (dx + 63, zf - 1), (dx + 58, zb), (dx + 22, zb),
                            (dx + 17, zf - 1)], top - t, top, (dx + 30, dx + 40, zf))


def bar_zone(dx, dz, v):
    return [(dx + 22 - k, dz + v + k, dx + 58 + k, dz + v + k + 1) for k in range(6)] + [
        (dx + 16, dz + v + 6, dx + 64, dz + v + 12)]


def arch_run(name, x, y, face):
    dx, dz = x * 16, y * 16
    zf = dz + face
    parts = [bar(name + "_n", dx, dz, 4, face - 10), bar(name + "_s", dx, dz, 28, face - 34)] + [
        PlanPrism("%s_strut%d" % (name, i), [(dx + u, zf), (dx + u + 6, zf), (dx + u + 6, zf - 2), (dx + u, zf - 2)],
                  face - 28, face - 16, (dx + u, dx + u + 6, zf))
        for i, u in enumerate((29, 46))]
    exact = bar_zone(dx, dz, 4) + [(dx + 29, dz + 16, dx + 35, dz + 28), (dx + 46, dz + 16, dx + 52, dz + 28)] + bar_zone(
        dx, dz, 28)
    return parts, exact, {(x + i, y + j) for i in (1, 2, 3) for j in (0, 1, 2)}


def merged(name, runs, ground, stop):
    built = list(runs)
    cells = set().union(*(o for _, _, o in built))
    zones = [z for _, e, _ in built for z in e]
    x0 = min(z[0] for z in zones) // 16
    y0 = min(z[1] for z in zones) // 16
    x1 = max((z[2] + 15) // 16 for z in zones)
    y1 = max((z[3] + 15) // 16 for z in zones)
    ox, oy = x0 * 16, y0 * 16

    def shift(pt):
        return (float(pt[0] - ox), float(pt[1] - oy))

    def moved(t):
        a, b, c, d = t.rect
        t.rect, t.s0 = (a - ox, b - oy, c - ox, d - oy), t.s0 - ox
        return t

    def parts():
        out = []
        for ps, _, _ in built:
            for pr in ps:
                if isinstance(pr, Prism):
                    pr.x0, pr.x1 = pr.x0 - ox, pr.x1 - ox
                    pr.poly = [(z - oy, yy) for z, yy in pr.poly]
                    for t in pr.edges.values():
                        moved(t)
                    for band in pr.caps:
                        band.z0 -= oy
                        moved(band.tile)
                else:
                    pr.plan = [shift(pt) for pt in pr.plan]
                    u0, u1, f = pr.side
                    pr.side = (u0 - ox, u1 - ox, f - oy)
                out.append(pr)
        return out
    done = parts()
    return dict(name=name, layout="LAYOUT_ROUTE23", rect=(x0, y0, x1 - x0, y1 - y0), ground=ground, stop=stop,
                parts=lambda: done,
                exact=[(z[0] - ox, z[1] - oy, z[2] - ox, z[3] - oy) for z in zones if len(z) == 4],
                owned={(i - x0, j - y0) for i, j in cells})


CHECKPOINTS = [
    ("route23_wall_14_2", 2, 5, [8, 8, 8, 8], 178),
    ("route23_wall_14_18", 18, 5, [8, 8, 8, 8], 178),
    ("route23_wall_50_2", 2, 44, [8, 8, 8, 8, 40, 40, 40], 130),
    ("route23_wall_59_8", 8, 54, [8, 8, 8, 8], 114),
    ("route23_wall_59_15", 15, 51, [8, 8, 8, 8], 162),
    ("route23_wall_71_19", 19, 51, [8, 8, 8], 354),
    ("route23_wall_81_2", 2, 54, [8, 8, 8, 8, 8, 8], 466),
    ("route23_wall_81_16", 16, 78, [8, 8, 8, 8, 8, 8], 82),
    ("route23_wall_92_5", 5, 89, [8, 8], 82),
    ("route23_wall_92_10", 10, 89, [8, 8, 8, 8, 8, 8, 8, 8, 8], 82),
    ("route23_wall_101_2", 2, 89, [8, 8, 8], 226),
    ("route23_wall_110_2", 2, 107, [8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8], 82),
    ("route23_wall_110_16", 16, 89, [296, 296, 296, 8, 8, 8], 370),
    ("route23_wall_121_2", 2, 117, [8, 8, 8, 8, 8, 8, 8, 8, 8, 8], 98),
    ("route23_wall_121_15", 15, 117, [8, 8, 8, 8, 8, 8, 8], 98),
    ("route23_wall_129_5", 5, 126, [8, 8, 8, 8], 82),
    ("route23_wall_129_12", 12, 126, [8, 8, 8, 8, 8, 8, 8, 8, 8, 8], 82),
    ("route23_wall_138_2", 2, 135, [8, 8, 8, 8], 82),
    ("route23_wall_138_9", 9, 135, [8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8], 82),
    ("route23_wall_147_6", 6, 144, [8, 8, 8, 8, 8, 8, 8], 82),
    ("route23_wall_147_16", 16, 144, [8, 8, 8, 8], 82),
]

ARCHES = [(11, 55, ROUTE_GROUND, 98), (6, 89, [0x12b], 82), (12, 107, [0x12b], 82), (11, 118, ROUTE_GROUND, 82),
          (5, 135, ROUTE_GROUND, 82), (12, 144, ROUTE_GROUND, 82)]


def ridge_poly(zf, zb, fascia, slope, cap, pitch, foot=None):
    h = fascia[1] - fascia[0]
    y_e = zf - fascia[1]
    run = (slope[1] - slope[0]) / (1.0 + math.tan(math.radians(pitch)))
    z_rf, yr = zf - run, y_e + h + run * math.tan(math.radians(pitch))
    y0 = y_e if foot is None else foot
    return [(zf, y0), (zf, y_e + h), (z_rf, yr), (zb, yr), (zb, y0)], yr, y_e + h


def ridge_roof(name, x0, x1, zf, zb, fascia, slope, cap, pitch, end, back):
    poly, yr, y_w = ridge_poly(zf, zb, fascia, slope, cap, pitch)
    return Prism(name, x0, x1, poly,
                 edges={0: Proj(*fascia), 1: Proj(*slope), 2: Proj(*cap), 3: Tile(*end, top=yr)},
                 skip=(4,), caps=[Band(-64, 200, Tile(*end, top=yr), zf)])


MUSEUM_GROUND = PEWTER_GROUND + [0x01c, 0x01d, 0x014, 0x015, 0x024, 0x025, 0x01e, 0x01f, 0x016, 0x017]


def museum_parts():
    front_z, wall_top = 96, 24
    stone = Tile(20, 74, 28, 88, top=wall_top)
    band = Tile(16, 51, 24, 60)
    pent = math.tan(math.radians(25.0))
    inset = 7.0 / (1.0 + pent)
    z_front = 98 - inset
    y_base = 31 + inset * pent
    y_top = z_front - 51
    base = Prism(
        "ground_floor", 0, 176,
        [(front_z, 0), (front_z, wall_top), (0, wall_top), (0, 0)],
        edges={0: Proj(72, 96), 1: Proj(29, 72), 2: stone}, skip=(3,),
        caps=[Band(0, wall_top + 1, stone, front_z)])
    pent_roof = Prism(
        "roof_lo", 8, 168, [(98, 26), (98, 31), (z_front, y_base), (z_front, 26)],
        edges={0: Proj(67, 72), 1: Proj(60, 67), 3: Proj(71, 72)}, skip=(2,),
        caps=[Band(-64, 200, Tile(16, 67, 24, 72, top=31), 98)])
    storey = Prism(
        "storey", 8, 168, [(z_front, wall_top), (z_front, y_top), (0, y_top), (0, wall_top)],
        edges={0: Proj(51, 60), 2: Tile(*band.rect, top=y_top)}, skip=(1, 3),
        caps=[Band(-64, 200, Tile(*band.rect, top=y_top), z_front)])
    poly, yr, _ = ridge_poly(z_front, -2, (48, 51), (24, 48), (9, 24), 30.0)
    z_cut = poly[2][0] - 15
    poly = poly[:3] + [(z_cut, yr)] + poly[3:]

    def hip(name, x0, x1, end):
        return Prism(name, x0, x1, poly,
                     edges={0: Proj(48, 51), 1: Proj(24, 48), 2: Proj(9, 24), 3: Tile(x0, 9, x1, 24),
                            4: Tile(*end, top=yr)},
                     skip=(5,), caps=[Band(-64, 200, Tile(*end, top=yr), z_front)])
    roof = hip("roof_hi", 16, 160, (16, 51, 24, 60))
    yr -= 0.5
    deep = front_z - yr - 9
    post = Tile(2, 30, 7, 66, top=yr)
    pillars = [Prism(
        "pier_%d" % i, x0, x1, [(front_z, 0), (front_z, yr), (front_z - deep, yr), (front_z - deep, 0)],
        edges={0: Proj(9 + deep, front_z), 1: Proj(9, 9 + deep), 2: post}, skip=(3,),
        caps=[Band(-64, 200, post, front_z)]) for i, (x0, x1) in enumerate(((0, 8), (168, 176)))]
    steps = box("steps", 64, 112, 128, 10, 3, (125, 128), (118, 125), (80, 124, 90, 127))
    portico_side = Tile(66, 100, 70, 116, top=24)
    portico = Prism(
        "portico", 64, 112, [(118, 0), (118, 24), (front_z, 24), (front_z, 0)],
        edges={0: Proj(94, 118), 1: Proj(72, 94)}, skip=(2, 3),
        caps=[Band(-64, 200, portico_side, 118)])
    posts = [hip("post_%d" % i, x0, x1, (10, 26, 14, 50)) for i, (x0, x1) in enumerate(((8, 16), (160, 168)))]
    return [base, pent_roof, storey, roof, portico, steps] + pillars + posts


MUSEUM = dict(name="pewter_museum", layout="LAYOUT_PEWTER_CITY", rect=(12, 0, 11, 8), ground=MUSEUM_GROUND,
              parts=museum_parts,
              owned={(i, j) for i in range(11) for j in range(6)} | {(i, j) for i in (4, 5, 6) for j in (6, 7)},
              exact=[(1, 73, 176, 96), (8, 9, 168, 72), (1, 29, 8, 70), (168, 29, 175, 70), (64, 72, 112, 114),
                     (64, 118, 112, 128)])


def annex_parts():
    stone = Tile(16, 48, 32, 62, top=14)
    base = Prism(
        "ground_floor", 1, 80, [(64, 0), (64, 14), (16, 14), (16, 0)],
        edges={0: Proj(50, 64), 2: stone}, skip=(1, 3), caps=[Band(0, 15, stone, 64)])
    roof = ridge_roof("roof", 0, 76, 64, 14, (42, 50), (16, 42), (2, 16), 30.0,
                      (16, 48, 32, 62), (20, 20, 28, 36))
    poly, yr, y_w = ridge_poly(64, 14, (42, 50), (16, 42), (2, 16), 30.0)
    grey = Tile(76, 20, 79, 30, top=yr)
    parapet = Prism("parapet", 76, 80, poly,
                    edges={0: Proj(42, 50), 1: Proj(16, 42), 2: Proj(2, 16), 3: grey},
                    skip=(4,), caps=[Band(-64, 200, grey, 64)])
    return [base, roof, parapet]


ANNEX = dict(name="pewter_museum_annex", layout="LAYOUT_PEWTER_CITY", rect=(23, 1, 5, 4), ground=PEWTER_GROUND,
             parts=annex_parts, exact=[(1, 50, 80, 64), (0, 2, 76, 50)])


def indigo_lobby():
    spec = flat_block("indigo_plateau_lobby", "LAYOUT_INDIGO_PLATEAU_EXTERIOR", (6, 0, 11, 7), ROUTE_GROUND,
                      104, 0, 64, (60, 64), 0, (16, 86, 32, 102))
    spec["exact"] = [(0, 64, 176, 96), (0, 96, 32, 104), (48, 96, 128, 104), (144, 96, 176, 104),
                     (0, 2, 176, 64), (64, 64, 112, 110)]
    shutters = (32, 88, 48, 96)

    def extra():
        out = [box("entrance", 64, 112, 110, 6, 40, (70, 110), (64, 70), (66, 80, 70, 100))]
        for i, x0 in enumerate((32, 128)):
            t = Tile(*shutters, top=8)
            out.append(Prism("base_%d" % i, x0, x0 + 16, [(104.5, 0), (104.5, 8), (104, 8), (104, 0)],
                             edges={0: t}, skip=(1, 2, 3)))
        return out
    return with_parts(spec, extra)


INDIGO_LOBBY = indigo_lobby()


SPECS = [
    center("viridian_pc", "LAYOUT_VIRIDIAN_CITY", 24, 22, VIRIDIAN_GROUND),
    mart("viridian_mart", "LAYOUT_VIRIDIAN_CITY", 34, 16, VIRIDIAN_GROUND),
    gym("viridian_gym", "LAYOUT_VIRIDIAN_CITY", 33, 6, 6, VIRIDIAN_GROUND),
    kanto_house("viridian_house", (24, 8, 5, 4)),
    kanto_house("viridian_school", (24, 15, 5, 5), planters=True),
    center("pewter_pc", "LAYOUT_PEWTER_CITY", 15, 21, PEWTER_GROUND),
    mart("pewter_mart", "LAYOUT_PEWTER_CITY", 26, 15, PEWTER_GROUND),
    gym("pewter_gym", "LAYOUT_PEWTER_CITY", 12, 12, 7, PEWTER_GROUND),
    gable_house("pewter_house1", "LAYOUT_PEWTER_CITY", (32, 8, 5, 4), PEWTER_GROUND,
                cap=(8, 18), teeth=(18, 22), slope=(22, 44), fascia=(44, 48), facade=48,
                side=(58, 46, 72, 64), gable=(58, 46, 72, 64), ridge_end=(6, 18, 14, 22),
                repeat_at=[(32, 8), (8, 27)]),
    MUSEUM,
    ANNEX,
    center("route4_pc", "LAYOUT_ROUTE4", 10, 1, ROUTE_GROUND),
    kit.building(
        "route2_house", "LAYOUT_ROUTE2", (14, 20, 5, 3), ROUTE_GROUND,
        walls=dict(x=(1, 79), front=48, back=16, rows=(30, 48), top=18,
                   side=(2, 32, 8, 46), post=None),
        roof=dict(shape="flat_angled", x=(0, 80), top_x=(15, 64), eave_y=20, top_y=26,
                  top=(1, 24), course=(11, 19), tail=(0, 1), end_rows=(4, 24)),
        exact=[(1, 30, 79, 48), (15, 1, 64, 30)]),
    with_parts(with_canopy(flat_block("route2_east_building", "LAYOUT_ROUTE2", (16, 42, 6, 5), ROUTE_GROUND,
                                      80, 0, 48, (43, 48), 1, (10, 56, 22, 76)), 22, 74, 80, 50, 61),
               lambda: [back_door("door_n", 22, 74, (22, 51, 74, 80))]),
    flat_block("route2_forest_north_gate", "LAYOUT_ROUTE2", (2, 14, 8, 6), ROUTE_GROUND,
               96, 0, 64, (59, 64), 1, (16, 75, 32, 87)),
    with_canopy(flat_block("route2_forest_south_gate", "LAYOUT_ROUTE2", (2, 45, 8, 7), ROUTE_GROUND,
                           112, 16, 64, (59, 64), 1, (16, 75, 32, 104)), 38, 90, 112, 83, 93),
    with_canopy(flat_block("viridian_forest_north_gate", "LAYOUT_VIRIDIAN_FOREST", (0, 0, 11, 10), ROUTE_GROUND,
                           160, 0, 112, (107, 112), 0, (16, 123, 32, 152)), 54, 122, 160, 131, 141),
    roof_piece("viridian_forest_south_gate", "LAYOUT_VIRIDIAN_FOREST", (24, 63, 11, 6), ROUTE_GROUND,
               10, (16, 8, 32, 40)),
    with_canopy(flat_block("route22_gate", "LAYOUT_ROUTE22", (4, 0, 9, 6), ROUTE_GROUND,
                           96, 0, 56, (50, 56), 0, (16, 57, 32, 70)), 53, 91, 96, 59, 79, t=7),
    roof_piece("route23_gate", "LAYOUT_ROUTE23", (4, 154, 9, 6), ROUTE_GROUND,
               10, (16, 8, 32, 40)),
    INDIGO_LOBBY,
] + [
    merged(name, [wall_run(*r) for r in CHECKPOINTS if lo <= r[2] < hi] + [
        arch_run("arch_%d" % y, x, y, f) for x, y, g, f in ARCHES if lo <= y < hi and g is ROUTE_GROUND],
        ground + [0x11d, 0x12b], ("MAP_ROUTE23", sx, sy))
    for name, lo, hi, sx, sy, ground in (("route23_walls_0", 0, 40, 4, 19, ROUTE_GROUND),
                                         ("route23_walls_1", 40, 85, 13, 59, ROUTE_GROUND),
                                         ("route23_walls_2", 85, 100, 14, 94, ROUTE_GROUND),
                                         ("route23_walls_107", 100, 117, 7, 112, ROUTE_GROUND),
                                         ("route23_walls_gate", 117, 118, 13, 118, [0x12b] + ROUTE_GROUND),
                                         ("route23_walls_3", 118, 160, 13, 123, ROUTE_GROUND))
] + [
    merged("route23_surf_arches", [arch_run("arch_%d" % y, x, y, f) for x, y, g, f in ARCHES if g is not ROUTE_GROUND],
           [0x12b], ("MAP_ROUTE23", 12, 100)),
]

SCHOOL_FLOOR = ("c5b44a", "a49431", "837310")

MART_FLOOR = ("9ccdff", "6aa4ee", "4a8be6", "3983cd", "2962bd", "5a94de", "4a83c5")
MART_WALL = ("f6ee94", "ffffff", "d5c56a", "6ac56a", "a4ffb4", "b4b4a4", "7b7b7b")
MART_SIDE = (16, 4, 24, 36)


def mart_room():
    return [
        piece("counter", [(48, 24, 64, 80), (0, 58, 48, 80)], 15, fill=1, back=64,
              leave=MART_FLOOR),
        kit.clear_floor(piece("plant", [(16, 18, 32, 48)], 26, leave=MART_WALL + MART_FLOOR, card=True)),
        piece("shelf_1", [(112, 58, 128, 112)], 14, back=64, leave=MART_FLOOR),
        piece("shelf_2", [(128, 58, 144, 112)], 14, back=64, leave=MART_FLOOR),
        piece("shelf_3", [(160, 58, 176, 112)], 14, back=64, leave=MART_FLOOR),
        piece("case", [(16, 92, 48, 112)], 12, leave=MART_FLOOR, solid=True),
        facet("corner_w", (0, 12, 44), (12, 0, 36), 32, walls=[((0, 128), (0, 44))],
              side=MART_SIDE, cells=[(0, 7)]),
        facet("corner_e", (164, 0, 36), (176, 12, 44), 32, walls=[((176, 44), (176, 128))],
              side=MART_SIDE, cells=[(10, 7)]),
        piece("wall", [(12, 0, 164, 36)], 32, fill=16, foot=36, side=MART_SIDE),
    ] + edge(11, 9, MART_SIDE)


CENTER_FLOOR = ("f6f6cd", "e6de9c", "eeeeac", "d5cd9c", "c5b48b")
CENTER_WALL = ("e68b62", "f6eea4", "ffffff", "b4b4a4")
CENTER_SIDE = (40, 2, 48, 30)


def center_room():
    return [
        piece("counter", [(64, 40, 176, 64)], 10, leave=CENTER_FLOOR),
        piece("healer", [(80, 14, 112, 45)], 14, leave=CENTER_WALL + CENTER_FLOOR, foot=54, against=32,
              side=(82, 29, 85, 31)),
        piece("pc", [(176, 8, 192, 40)], 24, leave=CENTER_WALL + CENTER_FLOOR, back=32),
        piece("bookcase", [(32, 11, 64, 40)], 21, leave=CENTER_WALL + CENTER_FLOOR, back=32),
        kit.clear_floor(piece("plant", [(16, 10, 32, 40)], 26, card=True, through=True,
                              leave=CENTER_WALL + CENTER_FLOOR)),
        piece("stool_1", [(176, 78, 192, 96)], 6, leave=CENTER_FLOOR),
        piece("stool_2", [(192, 78, 208, 96)], 6, leave=CENTER_FLOOR),
        piece("stool_3", [(224, 94, 240, 112)], 6, leave=CENTER_FLOOR),
        piece("stool_4", [(224, 110, 240, 128)], 6, leave=CENTER_FLOOR),
        piece("table", [(177, 97, 207, 127)], 8, leave=CENTER_FLOOR, solid=True, side=(184, 120, 200, 122)),
        facet("corner_w", (0, 16, 48), (16, 0, 32), 32, walls=[((0, 144), (0, 48))],
              side=CENTER_SIDE, cells=[(0, 8)]),
        facet("corner_e", (224, 0, 32), (240, 16, 48), 32, walls=[((240, 48), (240, 144))],
              side=CENTER_SIDE, cells=[(14, 8)]),
        piece("wall", [(16, 0, 224, 32)], 32, fill=16, side=CENTER_SIDE),
    ] + edge(15, 10, CENTER_SIDE)


def side_room(w, h, side):
    return [piece("wall", [(0, 0, w * 16, 32)], 32, fill=16, foot=32, side=side),
            piece("side_w", [], 32, side=side, walls=[((0, h * 16), (0, 32))]),
            piece("side_e", [], 32, side=side, walls=[((w * 16, 32), (w * 16, h * 16))])] + edge(w, h, side)


def edge(w, h, side):
    return [kit.edge_s(w * 16, h * 16)]


def plants(name, rects, leave):
    return [kit.clear_floor(piece("%s_%d" % (name, i), [r], 26, card=True, through=True, leave=leave))
            for i, r in enumerate(rects)]


def pots(name, rects, leave, foot=None):
    return [kit.clear_floor(piece("%s_%d" % (name, i), [(x0, y0, x1, y1 - 1)], 26, round="lathe", solid=True,
                                  through=True, leave=leave, squash=0.5, foot=foot and y1 - foot))
            for i, (x0, y0, x1, y1) in enumerate(rects)]


ROOMS = [
    dict(name="kanto_pc1f_room",
         interior=dict(layout="LAYOUT_POKEMON_CENTER_1F", ground=[0x281], pieces=own_shell(center_room()),
                       open=[[(0, 128), (16, 144), (0, 144)], [(240, 128), (224, 144), (240, 144)]])),
    dict(name="kanto_mart_room",
         interior=dict(layout="LAYOUT_MART", ground=[0x281], pieces=own_shell(mart_room()))),
    dict(name="viridian_school_room",
         interior=dict(layout="LAYOUT_VIRIDIAN_CITY_SCHOOL", ground=[0x29e],
                       pieces=[
                           piece("bookcase", [(128, 16, 160, 48)], 18, leave=SCHOOL_FLOOR, against=32),
                           piece("desk", [(64, 60, 96, 80)], 8, leave=SCHOOL_FLOOR, solid=True),
                           piece("stools", [(64, 86, 96, 100)], 6, leave=SCHOOL_FLOOR),
                       ] + pots("plant", [(0, 100, 16, 128), (144, 100, 160, 128)], SCHOOL_FLOOR) + own_shell(side_room(10, 9, (0, 0, 5, 32))))),
]


def inset_room(x0, x1, h, plain_x, void_w=(), void_e=()):
    side = (plain_x * 16, 0, plain_x * 16 + 16, 32)
    a, b, d = x0 * 16, x1 * 16, h * 16
    return [piece("wall", [(a, 0, b, 32)], 32, fill=16, foot=32, side=side),
            piece("side_w", [], 32, side=side, walls=[((a, d), (a, 32))], cells=void_w),
            piece("side_e", [], 32, side=side, walls=[((b, 32), (b, d))], cells=void_e)]


CENTER2_SIDE = (24, 2, 32, 30)
CENTER2_FLOOR = ("f6f6cd", "e6de9c", "eeeeac")
CENTER2_WALL = ("f6eea4", "e68b62", "e6bd73")
HOUSE_FLOOR = ("c5b44a", "a49431", "837310")
HOUSE_WALL = ("d5d5ac", "c5c594", "8bb4de")
HOUSE_RUG = ("6ac56a", "e6eef6", "e6d57b")
GATE_FLOOR = ("dec56a", "e6de9c", "bda452")
GATE_MAT = ("739cb4", "f6eebd", "d5cd9c")
GATE_WALL = ("d5dec5", "c5deee", "739cb4")
VGYM_FLOOR = ("8bbdb4", "b4ded5", "6a9c94")
PGYM_FLOOR = ("c5bd8b", "acacac", "a48b73", "836a52", "cdde94", "acbd73")
MUSEUM_FLOOR = ("9c836a", "73736a", "5a5a62")
MUSEUM_WALL = ("dee6ac", "d5d59c", "f6f6ee")
INDIGO_FLOOR = ("f6f6cd", "e6de9c", "eeeeac", "c5b48b", "d5cd9c")


def cells(name, cs, height, leave):
    return piece(name, [(x * 16, y * 16, x * 16 + 16, y * 16 + 16) for x, y in cs], height,
                 leave=leave, solid=True)


def house_room():
    wf = HOUSE_WALL + HOUSE_FLOOR
    rug = HOUSE_RUG + HOUSE_FLOOR
    return [
        piece("sink", [(0, 16, 32, 39)], 6, leave=wf, against=32),
        piece("cabinet", [(33, 12, 56, 40)], 17, leave=wf, against=32),
        piece("vase", [(56, 24, 64, 40)], 8, leave=wf, against=32),
        piece("fridge", [(80, 12, 96, 39)], 17, leave=wf, against=32),
        piece("chair_nw", [(64, 64, 77, 76)], 10, leave=rug, solid=True, side=(70, 69, 75, 74)),
        piece("chair_sw", [(64, 80, 77, 92)], 10, leave=rug, solid=True, side=(70, 85, 75, 90)),
        piece("chair_ne", [(115, 64, 128, 76)], 10, leave=rug, solid=True, side=(117, 69, 122, 74)),
        piece("chair_se", [(115, 80, 128, 92)], 10, leave=rug, solid=True, side=(117, 85, 122, 90)),
        piece("table", [(81, 65, 111, 96)], 8, leave=rug, solid=True, side=(84, 88, 104, 90)),
    ] + pots("plant", [(0, 100, 16, 128), (160, 100, 176, 128)], HOUSE_FLOOR, 4) + plain_room(11, 9, 4, True) + edge(11, 9, (64, 0, 80, 32))


PC2F_FLOOR = ("f6f6cd", "e6de9c", "eeeeac", "d5cd9c", "c5b48b")
PC2F_WALL = ("e68b62", "f6eea4", "ffffff", "b4b4a4")


def kept(pieces):
    for pc in pieces:
        pc["alone"] = True
    return pieces


def pc2f_room():
    fl, wl = PC2F_FLOOR, PC2F_WALL
    stools = [(81, 112), (97, 112), (113, 112), (145, 112), (161, 112), (177, 112)]
    out = [
        piece("terminal", [(48, 42, 64, 72)], 14, leave=wl + fl, solid=True),
        piece("pillar_w", [(48, 6, 64, 44)], 32, leave=wl + fl, back=32),
        piece("pillar_e", [(208, 6, 224, 64)], 32, leave=wl + fl, back=32),
    ]
    for k, x in enumerate((128, 192)):
        out += [piece("machine_%d" % k, [(x, 44, x + 15, 72)], 12, leave=wl + fl, solid=True),
                piece("pole_%d" % k, [(x + 4, 18, x + 12, 46)], 26, leave=wl + fl, card=True)]
    out += [
        piece("counter", [(0, 44, 208, 62)], 10, leave=fl),
        piece("escalator", [(0, 86, 34, 122)], 8, leave=fl + ("949494",), run=center_escalator(14, -1)),
        piece("sofa", [(224, 84, 240, 120)], 10, leave=fl, solid=True),
    ] + pots("plant", [(48, 114, 64, 144), (208, 114, 224, 144)], fl) + [piece("stool_%d" % i, [(x, y, x + 15, y + 16)], 6, leave=fl) for i, (x, y) in enumerate(stools)] + [
        facet("corner_w", (0, 16, 48), (16, 0, 32), 32, walls=[((0, 144), (0, 48))], side=CENTER2_SIDE,
              cells=[(0, 8)]),
        facet("corner_e", (224, 0, 32), (240, 16, 48), 32, walls=[((240, 48), (240, 144))], side=CENTER2_SIDE,
              cells=[(14, 8)]),
        piece("wall", [(16, 0, 224, 32)], 32, fill=16, side=CENTER2_SIDE),
    ] + edge(15, 10, CENTER2_SIDE)
    return kept(out)


def route2_gate_room():
    fl = GATE_FLOOR
    return [
        piece("table_n", [(177, 65, 207, 95)], 8, leave=fl, solid=True, side=(184, 88, 200, 90)),
        piece("table_s", [(177, 113, 207, 143)], 8, leave=fl, solid=True, side=(184, 136, 200, 138)),
        piece("chair_nw", [(160, 64, 172, 78)], 10, leave=fl, solid=True, side=(165, 69, 170, 74)),
        piece("chair_sw", [(160, 80, 172, 94)], 10, leave=fl, solid=True, side=(165, 85, 170, 90)),
        piece("chair_ne", [(211, 80, 224, 94)], 10, leave=fl, solid=True, side=(213, 85, 217, 89)),
        piece("chair_se", [(211, 128, 224, 142)], 10, leave=fl, solid=True, side=(213, 133, 217, 137)),
    ] + plants("plant", [(16, 68, 32, 96), (32, 68, 48, 96), (16, 116, 32, 144), (32, 116, 48, 144)], fl) + plants(
        "plant_n", [(x, 20, x + 16, 48) for x in (16, 80, 144, 208)], fl + GATE_WALL) + inset_room(1, 14, 12, 4, [(0, y) for y in range(12)], [(14, 0), (14, 1)]) + edge(15, 12, (64, 0, 80, 32))


def route22_gate_room():
    return [
    ] + [piece("statue_%d" % i, [(x, y, x + 16, y + 32)], 24, leave=GATE_FLOOR + GATE_MAT, solid=True)
         for i, (x, y) in enumerate(((64, 31), (160, 31), (48, 79), (176, 79), (64, 127), (160, 127)))] + plants("plant", [(0, 147, 16, 176), (16, 147, 32, 176), (208, 147, 224, 176), (224, 147, 240, 176)], GATE_FLOOR) + plants(
        "plant_n", [(x, 20, x + 16, 48) for x in (0, 16, 208, 224)], GATE_FLOOR + GATE_WALL) + plain_room(15, 12, 4, True) + edge(15, 12, (64, 0, 80, 32))


VGYM_WALLS = [
    [(0, 2), (0, 3), (0, 4), (0, 5), (0, 6), (0, 7), (0, 8), (1, 8), (2, 8), (3, 8), (4, 8), (5, 8), (0, 9),
     (1, 9), (2, 9), (3, 9), (4, 9), (5, 9), (5, 10), (5, 11), (5, 12), (5, 13)],
    [(4, 2), (4, 3), (4, 4), (5, 4), (6, 4), (4, 5), (5, 5), (6, 5)],
    [(8, 4), (9, 4), (8, 5), (9, 5), (8, 6), (7, 7), (8, 7), (9, 7), (7, 8), (8, 8), (9, 8), (10, 8), (11, 8),
     (12, 8), (13, 8), (14, 8), (7, 9), (9, 9), (10, 9), (11, 9), (12, 9), (13, 9), (14, 9), (7, 10), (7, 11),
     (7, 12), (7, 13), (7, 14)] + [(x, y) for y in (15, 16) for x in range(5, 14)],
    [(x, y) for y in (4, 5) for x in range(11, 18)] + [(11, 6)] + [(17, y) for y in range(6, 15)],
    [(14, 11), (15, 11), (14, 12), (15, 12), (15, 13), (15, 14)],
    [(x, y) for y in range(12, 19) for x in (2, 3)] + [(x, y) for y in (19, 20) for x in range(2, 14)],
]


def viridian_gym_room():
    return [cells("partition_%d" % i, cs, 16, VGYM_FLOOR) for i, cs in enumerate(VGYM_WALLS)] + [
        piece("statue_w", [(240, 304, 256, 336)], 22, leave=VGYM_FLOOR, solid=True),
        piece("statue_e", [(304, 304, 320, 336)], 22, leave=VGYM_FLOOR, solid=True),
    ] + plain_room(20, 24, 5, True) + edge(20, 24, (80, 0, 96, 32))


def pewter_gym_room():
    side = (48, 0, 64, 32)
    block = (8, 96, 14, 128)
    return [
        piece("rock", [(80, 49, 96, 64)], 10, leave=PGYM_FLOOR, solid=True, variants=True,
              at=[(7, 3), (4, 5), (8, 5), (3, 7), (5, 7), (7, 7), (9, 7), (1, 8), (11, 8), (4, 9), (8, 9),
                  (1, 10), (11, 10)]),
        piece("statue", [(64, 176, 80, 208)], 22, leave=PGYM_FLOOR, solid=True, at=[(8, 11)]),
        piece("wall", [(16, 0, 192, 48)], 48, fill=16, foot=48, side=side),
        piece("block_w", [(0, 0, 16, 240)], 48, solid=True, side=block),
        piece("block_e", [(192, 0, 208, 240)], 48, solid=True, side=block),
    ] + edge(13, 16, side)


def museum_1f_room():
    wf = MUSEUM_WALL + MUSEUM_FLOOR
    fl = MUSEUM_FLOOR
    return [
        piece("case_n", [(48, 56, 112, 88)], 12, leave=fl, solid=True),
        piece("case_s", [(48, 104, 112, 136)], 12, leave=fl, solid=True),
        piece("shelf_w", [(272, 11, 336, 40)], 21, leave=wf, back=32),
        piece("shelf_e", [(384, 11, 448, 40)], 21, leave=wf, back=32),
        piece("seat", [(352, 56, 368, 72)], 8, leave=fl, solid=True),
        piece("stool_1", [(257, 50, 271, 64)], 6, leave=fl, solid=True),
        piece("stool_2", [(257, 82, 271, 96)], 6, leave=fl, solid=True),
        piece("stool_3", [(417, 66, 431, 80)], 6, leave=fl, solid=True),
        piece("stool_4", [(417, 114, 431, 128)], 6, leave=fl, solid=True),
        piece("viewer_n", [(432, 49, 448, 88)], 16, leave=wf, solid=True),
        piece("viewer_s", [(432, 97, 448, 136)], 16, leave=wf, solid=True),
        piece("desk", [(240, 32, 256, 112), (240, 112, 288, 128), (272, 128, 288, 160)], 12, leave=fl,
              solid=True),
        piece("partition", [(176, 80, 192, 160)], 30, leave=fl, solid=True),
        piece("stairs", [(144, 104, 176, 160)], 16, leave=fl, solid=True),
    ] + pots("plant", [(0, 130, 16, 160), (256, 130, 272, 160), (384, 130, 400, 160),
                         (400, 130, 416, 160)], fl) + plain_room(28, 11, 2, True) + edge(28, 11, (32, 0, 48, 32))


def museum_2f_room():
    fl = MUSEUM_FLOOR
    return [
        piece("case", [(32, 72, 96, 120)], 14, leave=fl, solid=True),
        piece("shuttle", [(224, 64, 272, 96)], 8, leave=fl, solid=True),
        piece("partition", [(128, 80, 144, 160)], 30, leave=fl, solid=True),
        piece("rail_n", [(144, 120, 177, 128)], 6, leave=fl, solid=True),
        piece("rail_s", [(144, 152, 177, 160)], 6, leave=fl, solid=True),
        piece("stairs", [(144, 128, 176, 152)], 12, leave=fl, solid=True),
    ] + pots("plant", [(0, 132, 16, 160), (16, 132, 32, 160), (272, 132, 288, 160),
                         (288, 132, 304, 160)], fl) + plain_room(19, 10, 2, True)


def indigo_pc_room():
    fl = INDIGO_FLOOR
    wf = CENTER2_WALL + fl
    side = (24, 2, 32, 30)
    stools = [(369, 208, 384, 224), (369, 224, 384, 240), (289, 240, 304, 256), (305, 240, 320, 256),
              (337, 240, 352, 256), (353, 240, 368, 256), (1, 160, 16, 176), (1, 176, 16, 192),
              (33, 192, 48, 208)]
    return kept([
        piece("statue_w", [(32, 15, 48, 32)], 16, base=12, round="lathe", leave=wf),
        piece("statue_w_base", [(32, 32, 48, 48)], 12, leave=wf, back=32),
        piece("statue_e", [(96, 15, 112, 32)], 16, base=12, round="lathe", leave=wf),
        piece("statue_e_base", [(96, 32, 112, 48)], 12, leave=wf, back=32),
    ]) + [
        piece("desk", [(0, 76, 32, 144)], 10, leave=fl, solid=True),
        piece("counter", [(160, 168, 272, 192)], 10, leave=fl),
        piece("healer", [(176, 142, 208, 173)], 14, leave=wf, foot=182, against=160, side=(178, 157, 181, 159)),
        piece("pc", [(272, 136, 288, 168)], 24, leave=wf, back=160),
        piece("bookcase", [(352, 139, 384, 168)], 21, leave=wf, back=160),
        piece("table_w", [(17, 161, 47, 191)], 8, leave=fl, solid=True, side=(24, 184, 40, 186)),
        piece("table_c", [(289, 209, 319, 239)], 8, leave=fl, solid=True, side=(296, 232, 312, 234)),
        piece("table_e", [(337, 209, 367, 239)], 8, leave=fl, solid=True, side=(344, 232, 360, 234)),
    ] + [piece("stool_%d" % i, [r], 6, leave=fl, solid=True) for i, r in enumerate(stools)] + plants(
        "plant", [(128, 52, 144, 80), (128, 84, 144, 112), (128, 116, 144, 144)], fl) + [
        facet("corner_w", (0, 16, 48), (16, 0, 32), 32, walls=[((0, 272), (0, 48))], side=side, cells=[(0, 16)]),
        facet("corner_n", (128, 0, 32), (144, 16, 48), 32, walls=[((144, 48), (144, 111))], side=side,
              cells=[(8, 2)]),
        facet("corner_d", (144, 111, 143), (160, 127, 159), 32, side=side, cells=[(9, 8)]),
        facet("corner_e", (384, 128, 160), (400, 144, 176), 32, walls=[((400, 176), (400, 272))], side=side,
              cells=[(24, 16)]),
        piece("wall_w", [(16, 0, 128, 32)], 32, fill=16, side=side),
        piece("wall_e", [(160, 128, 384, 160)], 32, fill=16, side=side,
              cells=[(x, y) for x in range(10, 25) for y in range(8)]),
    ] + edge(25, 18, side)


ROOMS += [
    dict(name=name, stop=extra.pop("stop", None),
         interior=dict(layout=layout, ground=ground, pieces=own_shell(pieces), **extra))
    for name, layout, ground, pieces, extra in (
        ("kanto_pc2f_room", "LAYOUT_POKEMON_CENTER_2F", [0x281], pc2f_room(),
         dict(open=[[(0, 128), (16, 144), (0, 144)], [(240, 128), (224, 144), (240, 144)]])),
        ("house2_room", "LAYOUT_HOUSE2", [0x001], house_room(), {}),
        ("viridian_city_house_room", "LAYOUT_VIRIDIAN_CITY_HOUSE", [0x001], house_room(), {}),
        ("route2_entrance_room", "LAYOUT_ROUTE2_ENTRANCE", [0x281], route2_gate_room(), {}),
        ("route22_north_entrance_room", "LAYOUT_ROUTE22_NORTH_ENTRANCE", [0x281], route22_gate_room(), {}),
        ("viridian_city_gym_room", "LAYOUT_VIRIDIAN_CITY_GYM", [0x281], viridian_gym_room(), {}),
        ("pewter_city_gym_room", "LAYOUT_PEWTER_CITY_GYM", [0x294], pewter_gym_room(), {}),
        ("pewter_city_museum_1f_room", "LAYOUT_PEWTER_CITY_MUSEUM_1F", [0x281], museum_1f_room(), {}),
        ("pewter_city_museum_2f_room", "LAYOUT_PEWTER_CITY_MUSEUM_2F", [0x281], museum_2f_room(), {}),
        ("indigo_pc1f_room", "LAYOUT_INDIGO_PLATEAU_POKEMON_CENTER_1F", [0x281], indigo_pc_room(),
         dict(open=[[(0, 256), (16, 272), (0, 272)], [(400, 256), (384, 272), (400, 272)]],
              stop=("MAP_INDIGO_PLATEAU_POKEMON_CENTER_1F", 4, 5))),
    )
]

LEAGUE_SIDE = (5, 16, 11, 48)
LEAGUE_PILLARS = ((33, 72), (73, 112), (121, 160))
LANCE_HORNS = ((32, 72), (72, 112), (120, 160))
LANCE_FLOOR = ("398b8b", "52a4a4", "6abdbd")
DOOR_SHUT, DOOR_OPEN = 0x293, 0x296
ENTRY_SHUT = 0x29E


def league_draw(dy):
    r = dy // 16
    # data/scripts/pokemon_league.inc:20
    draw = {(6, 1 + r): 0x28E, (6, 2 + r): DOOR_OPEN}
    for i, x in enumerate((5, 6, 7)):
        draw[(x, 11 + r)] = 0x29D + i
        draw[(x, 12 + r)] = 0x2A5 + i
    if r:
        # data/maps/PokemonLeague_LancesRoom/scripts.inc:58
        draw[(6, 16)] = draw[(7, 16)] = 0x311
    return draw


def league_side(dy):
    return (LEAGUE_SIDE[0], LEAGUE_SIDE[1] + dy, LEAGUE_SIDE[2], LEAGUE_SIDE[3] + dy)


def league_arena(floor, entry_open, dy=0, x1=208, spans=LEAGUE_PILLARS, south=None):
    side = league_side(dy)
    r = dy // 16
    out = [piece("pillar_%s%d" % (s, i), [(x, y0 + dy, x + 16, y1 + dy)], 28, leave=floor, solid=True)
           for i, (y0, y1) in enumerate(spans) for s, x in (("w", 32), ("e", 160))]
    return out + [
        piece("wall", [(0, dy, 208, dy + 48)], 32, fill=16, foot=dy + 48, side=side, solid=True,
              when=(6, 2 + r, DOOR_SHUT)),
        piece("wall_front_w", [(0, 160 + dy, 80, 208 + dy)], 32, fill=16, foot=208 + dy, side=side, solid=True),
        piece("wall_front_e", [(128, 160 + dy, x1, 208 + dy)], 32, fill=16, foot=208 + dy, side=side, solid=True),
        kit.clear_floor(piece("wall_front_jamb_w", [(80, 160 + dy, 92, 208 + dy)], 32, fill=16, foot=208 + dy,
                              side=side, solid=True, when=(5, 11 + r, entry_open[0]))),
        kit.clear_floor(piece("wall_front_jamb_e", [(116, 160 + dy, 128, 208 + dy)], 32, fill=16, foot=208 + dy,
                              side=side, solid=True, when=(7, 11 + r, entry_open[2]))),
        kit.clear_floor(piece("wall_front_lintel", [(92, 160 + dy, 116, 177 + dy)], 4, base=28, side=side,
                              solid=True, when=(6, 11 + r, entry_open[1]), cells=[(6, 12 + r)])),
        piece("side_w", [], 32, side=side, walls=[((0, south or 160 + dy), (0, 48 + dy))]),
        piece("side_e", [], 32, side=side, walls=[((208, 48 + dy), (208, 160 + dy))],
              cells=[(12, y) for y in range(3 + r, 11 + r)]),
    ]


def league_switched(dy=0):
    side = league_side(dy)
    r = dy // 16
    return [
        piece("wall", [(0, dy, 208, dy + 48)], 32, fill=16, foot=dy + 48, side=side, solid=True,
              when=(6, 2 + r, DOOR_OPEN)),
        kit.clear_floor(piece("wall_front_door", [(80, 160 + dy, 128, 208 + dy)], 32, fill=16, foot=208 + dy,
                              side=side, solid=True, when=(6, 11 + r, ENTRY_SHUT))),
    ]


def lance_room():
    side = league_side(48)
    fl = LANCE_FLOOR
    out = league_arena(fl, (0x336, 0x337, 0x340), 48, 240, LANCE_HORNS, 384)
    return out + [
        piece("edge_void_n", [], 0, side="void", walls=[((0, 48), (240, 48))],
              cells=[(x, y) for x in range(15) for y in range(3)]),
        piece("edge_void_e", [], 0, side="void", walls=[((240, 48), (240, 144))],
              cells=[(x, y) for x in (13, 14) for y in range(13)]),
    ] + [
        piece("statue_%d" % i, [(x, y, x + 16, y + 32)], 28, leave=fl, solid=True,
              **(dict(at=[(1, 20), (4, 20), (8, 20), (11, 20)]) if i == 4 else {}))
        for i, (x, y) in enumerate(((16, 256), (64, 256), (128, 256), (176, 256), (336, 192), (400, 192)))
    ] + [
        piece("wall_s", [(0, 336, 320, 384)], 32, fill=16, foot=384, side=side, solid=True),
        piece("wall_n", [(240, 96, 432, 144)], 32, fill=16, foot=144, side=side, solid=True,
              cells=[(x, y) for x in range(15, 28) for y in range(6)] + [(27, y) for y in range(6, 14)]),
        piece("side_alcove_w", [], 32, side=side, walls=[((240, 240), (240, 144))]),
        piece("side_alcove_e", [], 32, side=side, walls=[((432, 144), (432, 224))]),
        piece("side_hall_e", [], 32, side=side, walls=[((320, 224), (320, 384))]),
        piece("edge_alcove", [], 0, side="void", walls=[((432, 224), (320, 224))],
              cells=[(x, y) for x in range(20, 28) for y in range(14, 24)]),
    ]


def league_rooms():
    out = []
    for name, layout, ground, floor, entry, dy, pieces in (
            ("league_lorelei_room", "LAYOUT_POKEMON_LEAGUE_LORELEIS_ROOM", 0x2a8, ("6294c5", "83acde", "8bc5e6"),
             (0x29a, 0x29b, 0x29c), 0, None),
            ("league_bruno_room", "LAYOUT_POKEMON_LEAGUE_BRUNOS_ROOM", 0x2d0, ("bdb45a", "d5cd6a", "e6de7b"),
             (0x330, 0x331, 0x332), 0, None),
            ("league_agatha_room", "LAYOUT_POKEMON_LEAGUE_AGATHAS_ROOM", 0x2f0, ("a483cd", "bd94e6", "cdb4ee"),
             (0x333, 0x334, 0x335), 0, None),
            ("league_lance_room", "LAYOUT_POKEMON_LEAGUE_LANCES_ROOM", 0x310, LANCE_FLOOR, None, 48, lance_room())):
        out += [dict(name=name, interior=dict(layout=layout, ground=[ground],
                                              pieces=own_shell(pieces or league_arena(floor, entry)))),
                dict(name=name + "_advance", interior=dict(layout=layout, ground=[ground],
                                                           pieces=own_shell(league_switched(dy)),
                                                           draw=league_draw(dy)))]
    return out


CHAMPION_FLOOR = ("83a4a4", "a4c5c5")
CHAMPION_SIDE = (48, 6, 64, 55)
HOF_FLOOR = ("6aa494", "83bdac", "528b7b")
HOF_SIDE = (48, 9, 64, 40)


def champion_room():
    side = CHAMPION_SIDE
    fl = CHAMPION_FLOOR
    void = [(x, y) for y in range(13, 20) for x in (0, 1, 2, 3, 4, 8, 9, 10, 11, 12)]
    return [
        piece("lamp_%d" % i, [(x, y, x + 12, y + 24)], 14, leave=fl, solid=True)
        for i, (x, y) in enumerate(((26, 72), (170, 72), (26, 184), (170, 184)))
    ] + [
        piece("post_%d" % i, [(x, y, x + 10, y + 9)], 4, leave=("000000",), solid=True)
        for i, (x, y) in enumerate((x, y) for y in (245, 277, 309) for x in (67, 131))
    ] + [
        piece("rail_w", [(80, 222, 86, 320)], 2, leave=("000000",), solid=True),
        piece("rail_e", [(122, 222, 128, 320)], 2, leave=("000000",), solid=True),
        piece("wall", [(37, 0, 171, 55)], 49, fill=16, foot=55, side=side, solid=True),
        facet("corner_w", (0, 43, 92), (37, 6, 55), 49, walls=[((0, 188), (0, 92))], side=side,
              cells=[(0, y) for y in range(3)]),
        facet("corner_e", (171, 6, 55), (208, 43, 92), 49, walls=[((208, 92), (208, 188))], side=side,
              cells=[(12, y) for y in range(3)]),
        piece("edge_void", [], 0, side="void", walls=[((208, 224), (0, 224))], cells=void),
    ]


def hall_of_fame_room():
    side = HOF_SIDE
    fl = HOF_FLOOR
    return [
        piece("pillar_%s%d" % (s, i), [(x, y, x + 12, y + 28)], 26, leave=fl, solid=True)
        for i, y in enumerate((51, 99, 147)) for s, x in (("w", 34), ("e", 130))
    ] + [
        piece("machine", [(77, 46, 99, 75)], 10, leave=fl, solid=True),
        piece("wall", [(0, 0, 176, 40)], 31, fill=16, foot=40, side=side, solid=True),
        piece("side_w", [], 31, side=side, walls=[((0, 192), (0, 40))]),
        piece("side_e", [], 31, side=side, walls=[((176, 40), (176, 192))]),
        kit.edge_s(176, 208, cells=[(x, 12) for x in (0, 1, 2, 3, 7, 8, 9, 10)]),
    ]


ROOMS += league_rooms() + [
    dict(name="league_champion_room", interior=dict(layout="LAYOUT_POKEMON_LEAGUE_CHAMPIONS_ROOM", ground=[0x38f],
                                                    pieces=own_shell(champion_room()))),
    dict(name="league_hall_of_fame_room", interior=dict(layout="LAYOUT_POKEMON_LEAGUE_HALL_OF_FAME", ground=[0x2b0],
                                                        pieces=own_shell(hall_of_fame_room()))),
]

for _spec in SPECS:
    _spec.setdefault("owned", own(_spec["rect"][2], _spec["rect"][3]))

SPECS += ROOMS
