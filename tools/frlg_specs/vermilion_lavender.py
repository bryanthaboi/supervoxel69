"""Vermilion City, Lavender Town and Routes 6, 8, 11 and 12: houses, gates and the Pokemon Tower."""

import _kit as kit
from voxel_building import Band, LayoutArt, Prism, Proj, ProjDome, ProjLathe, Strip, Tile
from voxel_building_specs_hoenn import own_shell, piece, plain_room, room_shell

VERMILION = "LAYOUT_VERMILION_CITY"
V_GROUND = [0x008, 0x001, 0x010, 0x115, 0x12b]


def v_house(name, rect, width, side):
    return kit.building(
        name, VERMILION, rect, V_GROUND,
        walls=dict(x=(0, width), front=64, back=16, rows=(42, 64), top=22,
                   side=side, post=(0, 42, 3, 64)),
        roof=dict(shape="flat", x=(0, width), cornice=(39, 42), top=(12, 39), course=(16, 32), tail=(8, 12),
                  rim=(0, 39, 8, 42)),
        match_rows=(1, 4),
        exact=[(0, 42, width, 64), (0, 12, width, 42)])


V_HOUSE1 = v_house("vermilion_house1", (8, 3, 5, 4), 80, (7, 44, 15, 56))
V_HOUSE_N = v_house("vermilion_house_n", (18, 3, 4, 4), 64, (7, 44, 15, 56))
V_HOUSE_NE = v_house("vermilion_house_ne", (25, 3, 5, 4), 80, (32, 46, 40, 54))
V_HOUSE2 = v_house("vermilion_house2", (18, 14, 4, 4), 64, (7, 44, 15, 56))

def fan_club_parts():
    wall = Tile(4, 42, 12, 62, top=24)
    post = Tile(0, 40, 2, 64, top=24)
    shade = Tile(8, 20, 16, 28, top=44)
    eave = Tile(40, 34, 48, 40, top=30)
    grey = Tile(14, 44, 16, 48, top=24)
    red = Tile(20, 35, 21, 36, top=38)
    roof = [(70, 30), (70, 36), (53, 44), (16, 44), (16, 24), (64, 24), (64, 30)]
    out = []
    for name, x0, x1, west, east in (("w", 0, 18, True, False), ("m", 18, 36, False, False),
                                     ("e", 36, 80, False, True)):
        lip = eave if name == "m" else Proj(34, 40)
        out.append(Prism("canopy_" + name, x0, x1, roof,
                         edges={0: lip, 1: Proj(9, 34), 2: Strip((1, 9), repeat=(2, 8)), 3: shade, 5: eave, 6: eave},
                         skip=(4,), west=west, east=east, caps=[Band(24, 45, shade, 70, z1=16)]))
        if name == "m":
            out.append(Prism("wall_m", x0, x1, [(64, 0), (64, 18), (16, 18), (16, 0)],
                             edges={0: Proj(46, 64), 2: wall}, skip=(1, 3), west=False, east=False))
            out.append(Prism("wall_arch", x0, x1, [(64, 18), (64, 24), (16, 24), (16, 18)],
                             edges={0: grey, 2: wall}, skip=(1, 3), west=False, east=False))
        else:
            out.append(Prism("wall_" + name, x0, x1, [(64, 0), (64, 24), (16, 24), (16, 0)],
                             edges={0: Proj(40, 64), 2: wall}, skip=(1, 3), west=west, east=east,
                             caps=[Band(0, 25, wall, 64, front=post, back=post, z1=16)]))
    out.append(Prism("emblem", 18, 36, [(72, 26), (72, 38), (70, 38), (70, 26)],
                     edges={0: Proj(34, 46), 2: red, 3: red},
                     caps=[Band(26, 39, red, 72, z1=70)]))
    return out


V_FAN_CLUB = dict(name="vermilion_fan_club", layout=VERMILION, rect=(11, 14, 5, 4), ground=V_GROUND,
                  parts=fan_club_parts, exact=[(0, 40, 80, 64), (0, 10, 80, 40)])


LAVENDER = "LAYOUT_LAVENDER_TOWN"
L_GROUND = [0x008, 0x001, 0x009, 0x010, 0x011]

L_HOUSE = kit.building(
    "lavender_house", LAVENDER, (8, 8, 5, 4), L_GROUND,
    walls=dict(x=(0, 80), front=64, back=16, rows=(41, 64), top=23,
               side=(15, 42, 17, 64), post=(0, 41, 2, 64)),
    roof=dict(shape="flat", x=(0, 80), cornice=(35, 41), top=(16, 35), course=(16, 30), tail=(9, 16),
              rim=(8, 35, 12, 41)),
    match_rows=(1, 4),
    exact=[(0, 41, 80, 64), (0, 16, 80, 41)])


def tower_parts():
    return [
        kit.Bevel("base", [(0, 240), (112, 240), (112, 169), (104, 161), (8, 161), (0, 169)], 0, 31,
                  (4, 36, 239)),
        kit.Bevel("tower", [(21, 229), (90, 229), (104, 215), (104, 175), (90, 161), (21, 161), (7, 175),
                            (7, 215)], 31, 144, (22, 28, 197)),
        ProjDome("dome", 56, 196, 39, 30, 32, y0=144, seg=16, rings=4),
        ProjLathe("spire", 56, 196, [(174, 8), (180, 8), (180, 2), (196, 2), (198, 0)], seg=8),
    ]


L_TOWER = dict(name="lavender_pokemon_tower", layout=LAVENDER, rect=(15, -8, 7, 15), ground=L_GROUND,
               across="LAYOUT_ROUTE10", parts=tower_parts, exact=[(0, 209, 112, 240), (8, 92, 104, 209)])

GATE_GROUND = [0x001, 0x008, 0x009, 0x010, 0x011]


def own(w, h):
    return {(i, j) for i in range(w) for j in range(h)}


def with_parts(spec, extra):
    base = spec["parts"]
    spec["parts"] = lambda: base() + extra()
    return spec


class Lifted:
    def __init__(self, part, dz, dy):
        self.part, self.name, self.dz, self.dy = part, part.name, dz, dy

    def emit(self, mesh):
        tmp = kit.Mesh()
        kit.emit_prism(tmp, self.part)
        for tri, shade, tag in tmp.tris:
            mesh.tri(*[(p[0], p[1] + self.dy, p[2] + self.dz) + tuple(p[3:]) for p in tri], shade, tag)


def canopy(name, x0, x1, zw, vt, vb, t=4, posts=(), lift=None):
    d = (vb - vt - t) / 2.0
    zf = zw + d
    y_hi, y_ft, y_lo = zw - vt, zf - (vb - t), zf - vb
    end = Tile(x0 + 2, vb - t, x0 + 6, vb, top=y_ft)
    out = [Prism(name, x0, x1, [(zf, y_lo), (zf, y_ft), (zw, y_hi), (zw, y_lo)],
                 edges={0: Proj(vb - t, vb), 1: Proj(vt, vb - t), 3: Proj(vb - 1, vb)}, skip=(2,),
                 caps=[Band(y_lo, y_hi + 1, end, zf)])]
    if lift:
        out = [Lifted(part, *lift) for part in out]
        y_lo += lift[1]
    for i, (pa, pb, foot) in enumerate(posts):
        post = Tile(pa, vb, pb, foot, top=y_lo)
        out.append(Prism("%s_post_%d" % (name, i), pa, pb, [(zf, 0), (zf, y_lo), (zf - 2, y_lo), (zf - 2, 0)],
                         edges={0: Proj(vb, foot), 2: post}, skip=(1, 3), caps=[Band(0, y_lo + 1, post, zf)]))
    return out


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
        front = [(x, y, z, 10.5, 30.5) for x, y, z, _, _ in
                 (p(xo, yo - t, zf), p(xi, yi - t, zf), p(xi, yi, zf), p(xo, yo, zf))]
        under = [(x, y, z, 12.5, 30.5) for x, y, z, _, _ in
                 (p(xo, yo - t, zb), p(xi, yi - t, zb), p(xi, yi - t, zf), p(xo, yo - t, zf))]
        edge = [(x, y, z, 10.5, 30.5) for x, y, z, _, _ in
                (p(xo, yo - t, zb), p(xo, yo - t, zf), p(xo, yo, zf), p(xo, yo, zb))]
        if not west:
            top, front, under = top[::-1], front[::-1], under[::-1]
        else:
            edge = edge[::-1]
        mesh.poly(top, kit.SHADE_ART, self.name + ".top~proj")
        mesh.poly(front, kit.SHADE_ART, self.name + ".front~clamp")
        mesh.poly(under, kit.SHADE_BACK, self.name + ".under~clamp")
        mesh.poly(edge, kit.SHADE_WEST if west else kit.SHADE_EAST, self.name + ".edge~clamp")


def gate(name, layout, rect, width, foot, side, match_rows=None, x0=0, **extra):
    if match_rows:
        extra["match_rows"] = match_rows
    cornice = (35, 39) if foot == 64 else (43, 47)
    x1 = x0 + width
    return kit.building(
        name, layout, rect, GATE_GROUND,
        walls=dict(x=(x0, x1), front=foot, back=16, rows=(cornice[1], foot), top=foot - cornice[1],
                   side=(side[0] + x0, side[1], side[2] + x0, side[3]), post=(x0, cornice[1], x0 + 6, foot)),
        roof=dict(shape="flat", x=(x0, x1), cornice=cornice, top=(4, cornice[0]), course=(8, 32),
                  tail=(1, 4), rim=(x0, cornice[0], x0 + 6, cornice[1])),
        exact=[(x0, cornice[1], x1, foot), (x0, 4, x1, cornice[1])], **extra)


def porch_gate(name, layout, rect, width, **extra):
    spec = gate(name, layout, rect, width, 96, (8, 64, 16, 88), **extra)
    return with_parts(spec, lambda: canopy("porch", 16, width - 16, 96, 67, 76, t=2))


def ew_gate(name, layout, rect, owned):
    spec = gate(name, layout, rect, 96, 80, (8, 60, 16, 80), match_rows=(1, 5), x0=16, owned=owned)
    x0, x1 = 16, 112

    def wings():
        out = []
        for side, (xi, xo, pa, pb) in (("w", (x0, x0 - 8, x0 - 4, x0)), ("e", (x1, x1 + 8, x1, x1 + 4))):
            out.append(Canopy("canopy_" + side, xi, xo + (1 if side == "w" else -1), 41, 68, 26, 22))
            out.append(Prism(
                "frame_" + side, min(xo, xi), max(xo, xi), [(70, 0), (70, 22), (62, 22), (62, 0)],
                edges={0: Proj(52, 71), 1: Tile(pa, 52, pb, 53, top=22)}, skip=(3,),
                caps=[Band(0, 23, Tile(pa, 52, pb, 66, top=22), 70, z1=62)]))
            da, db = (xo - 0.3, xo) if side == "w" else (xo, xo + 0.3)
            door = Tile(8, 52, 9, 66, top=20)
            out.append(Prism("door_" + side, da, db, [(69, 0), (69, 20), (63, 20), (63, 0)],
                             edges={0: door, 1: door, 3: door}, caps=[Band(0, 21, door, 69, z1=63)]))
        return out
    spec["cell_ground"] = {(i, j): t for i in (0, 7) for j, t in ((1, 0x001), (2, 0x0d4), (3, 0x0dc), (4, 0x0e4))}
    return with_parts(spec, wings)


GATE_UG = gate("kanto_gate_ug", "LAYOUT_ROUTE6", (18, 10, 4, 4), 64, 64, (40, 43, 52, 64), match_rows=(1, 4))
GATE_NS = porch_gate("kanto_gate_ns", "LAYOUT_ROUTE6", (10, 0, 6, 6), 96)
GATE_EW = ew_gate("kanto_gate_ew", "LAYOUT_ROUTE8", (0, 7, 8, 5), own(8, 5) - {(0, 0), (7, 0)})
GATE_R11 = ew_gate("route11_gate", "LAYOUT_ROUTE11", (58, 7, 8, 5), own(8, 5) - {(0, 0), (7, 0)})
GATE_R7 = ew_gate("route7_gate_ew", "LAYOUT_ROUTE7", (15, 7, 8, 5), own(8, 5) - {(0, 0), (7, 0)})
GATE_SAFFRON = ew_gate("saffron_gate_ew", "LAYOUT_SAFFRON_CITY", (1, 24, 8, 5), own(8, 5) - {(0, 0), (7, 0)})
GATE_R12 = porch_gate("route12_north_gate", "LAYOUT_ROUTE12", (12, 16, 5, 6), 80)

FISHING_HOUSE = kit.building(
    "route12_fishing_house", "LAYOUT_ROUTE12", (11, 84, 5, 3), [0x008, 0x010, 0x011],
    walls=dict(x=(1, 79), front=48, back=16, rows=(28, 48), top=20,
               side=(10, 32, 14, 48), post=(1, 28, 8, 48)),
    roof=dict(shape="flat_angled", x=(0, 80), top_x=(10, 68), eave_y=20, top_y=25,
              top=(6, 25), course=(6, 14), tail=(1, 6), end_rows=(6, 25)),
    match_rows=(1, 3),
    exact=[(1, 30, 79, 48), (10, 6, 68, 30)], owned=own(5, 3))


def panel(name, x0, x1, wall, out, rows, plain):
    v0, v1 = rows
    zf = wall + out
    yb, yt = zf - v1, zf - v0
    end = Tile(*plain, top=yt)
    return Prism(
        name, x0, x1, [(zf, yb), (zf, yt), (wall, yt), (wall, yb)],
        edges={0: Proj(v0, v1), 1: Proj(v0 - out, v0), 2: end}, skip=(3,),
        caps=[Band(yb, yt + 1, end, zf)])


def center(name, layout, x, y, ground, w=5):
    px = w * 16
    spec = kit.building(
        name, layout, (x, y, w, w), ground,
        walls=dict(x=(1, px - 1), front=px, back=16, rows=(52, px), top=28,
                   side=(px - 22, 62, px - 14, px), post=None),
        roof=dict(shape="flat_angled", x=(0, px), top_x=(8, px - 8), eave_y=28, top_y=38,
                  top=(14, 44), course=(16, 26), tail=(10, 12), end_rows=(14, 44)),
        exact=[(1, 52, px - 1, px), (8, 14, px - 8, 52)], owned=own(w, w))
    return with_parts(kit.chamfered(spec), lambda: [panel("entrance", 22, 56, px, 4, (48, 64), (28, 55, 30, 58))])


def mart(name, layout, x, y, ground):
    spec = kit.building(
        name, layout, (x, y, 4, 4), ground,
        walls=dict(x=(1, 63), front=64, back=16, rows=(42, 64), top=22,
                   side=(26, 49, 31, 57), post=None),
        roof=dict(shape="flat_angled", x=(0, 64), top_x=(8, 56), eave_y=22, top_y=36,
                  top=(6, 30), course=(10, 18), tail=(2, 4), end_rows=(6, 30)),
        exact=[(1, 42, 63, 64), (8, 6, 56, 42)], owned=own(4, 4))
    return with_parts(kit.chamfered(spec), lambda: [panel("entrance", 16, 48, 64, 4, (30, 47), (27, 49, 30, 53))])


def gym(name, layout, x, y, w, ground):
    px = w * 16
    spec = kit.building(
        name, layout, (x, y, w, 5), ground,
        walls=dict(x=(1, px - 1), front=72, back=16, rows=(48, 72), top=24,
                   side=(px - 24, 64, px - 6, 70), post=None),
        roof=dict(shape="flat_angled", x=(0, px), top_x=(8, px - 8), eave_y=25, top_y=32,
                  top=(4, 42), course=(10, 18), tail=(1, 3), end_rows=(4, 42)),
        exact=[(1, 48, px - 1, 72), (8, 4, px - 8, 48)], owned=own(w, 5))
    return with_parts(kit.chamfered(spec), lambda: canopy("canopy", 41, 71, 72, 50, 64))


def dock_canopy(name, rect, curbs=False, layout=VERMILION, cell_ground=None):
    spec = dict(name=name, layout=layout, rect=rect, ground=[0x1c1, 0x2ec],
                parts=lambda: canopy("canopy", 1, 47, 38.5, 12, 32, t=5, posts=[(2, 4, 46), (44, 46, 46)],
                                     lift=(10, 20)),
                exact=[(2, 32, 4, 46), (44, 32, 46, 46)], owned=own(3, 3), walk_under=True)
    if curbs:
        spec["cell_ground"] = {(i, j): t for i, t in enumerate((0x1c0, 0x1c1, 0x1c2)) for j in range(3)}
    if cell_ground:
        spec["cell_ground"] = cell_ground
    return spec


V_HARBOR = dock_canopy("vermilion_harbor_canopy", (22, 34, 3, 3))
V_PIER = dock_canopy("vermilion_pier_canopy", (35, 21, 3, 3), curbs=True)
S_ANNE_CANOPY = dock_canopy("ssanne_exterior_canopy", (31, 3, 3, 3), layout="LAYOUT_SSANNE_EXTERIOR",
                            cell_ground={(i, j): (0x302, 0x1c1, 0x303)[i] if j == 0 else 0x1c1
                                         for i in range(3) for j in range(3)})

TOWN_SHOPS = [
    center("vermilion_pc", VERMILION, 13, 2, V_GROUND),
    mart("vermilion_mart", VERMILION, 27, 14, V_GROUND),
    gym("vermilion_gym", VERMILION, 11, 21, 7, V_GROUND),
    center("lavender_pc", LAVENDER, 4, 1, L_GROUND),
    mart("lavender_mart", LAVENDER, 18, 12, L_GROUND),
]

FC_FLOOR = ("c5b473", "cdcd73", "ded583", "e6e683")
FC_WALL = ("7bbdde", "a4def6", "bdeeee", "9c9c62", "7b7b62", "838383")
FC_MAT = ("6aac6a", "7bcd7b", "4a8b62")


def volunteer_room():
    fl, wall = FC_FLOOR, FC_WALL
    return [
        piece("stool_nw", [(65, 67, 79, 80)], 5, leave=fl, solid=True),
        piece("stool_ne", [(113, 67, 127, 80)], 5, leave=fl, solid=True),
        piece("stool_sw", [(65, 83, 79, 96)], 5, leave=fl, solid=True),
        piece("stool_se", [(113, 83, 127, 96)], 5, leave=fl, solid=True),
        piece("table", [(80, 64, 113, 96)], 8, leave=fl, solid=True),
        kit.clear_floor(piece("plant_w", [(0, 100, 16, 128)], 26, leave=fl, card=True)),
        kit.clear_floor(piece("plant_e", [(176, 100, 192, 128)], 26, leave=fl, card=True)),
        piece("case_w", [(0, 64, 16, 96)], 22, leave=fl),
        piece("case_e", [(176, 64, 192, 96)], 22, leave=fl),
        piece("bench", [(174, 50, 192, 62)], 8, leave=fl + FC_MAT, solid=True),
        piece("divider", [(136, 24, 147, 62)], 10, leave=fl + FC_MAT + wall, solid=True, back=32),
        piece("counter", [(16, 16, 48, 40)], 16, leave=wall + fl, back=32),
        piece("rack", [(49, 11, 80, 40)], 21, leave=wall + fl, back=32),
        piece("fridge", [(81, 13, 97, 40)], 19, leave=wall + fl, back=32),
    ] + room_shell(192, 128, 32)


VOLUNTEER_ROOM = dict(name="lavender_volunteer_room", rect=(0, 0, 12, 9),
                      stop=("MAP_LAVENDER_TOWN_VOLUNTEER_POKEMON_HOUSE", 5, 6), interior=dict(
                          layout="LAYOUT_LAVENDER_TOWN_VOLUNTEER_POKEMON_HOUSE", ground=[0x287],
                          pieces=own_shell(volunteer_room())))

CLUB_FLOOR = ("acb4cd", "c5cdde", "cdd5e6", "e6e6f6")
CLUB_RUG = ("7b7b62", "cd94c5", "9c9c62")


def fan_club_room():
    fl, rug = CLUB_FLOOR, CLUB_RUG
    out = [
        piece("chair_n", [(80, 56, 112, 80)], 10, leave=rug, solid=True),
        piece("chair_w", [(64, 81, 80, 112)], 10, leave=rug, solid=True),
        piece("chair_e", [(112, 81, 128, 112)], 10, leave=rug, solid=True),
        piece("table", [(80, 81, 112, 112)], 8, leave=rug, solid=True),
    ]
    for side, x in (("w", 0), ("e", 176)):
        out += [
            piece("case_%s_n" % side, [(x, 80, x + 16, 112)], 22, leave=fl),
            piece("case_%s_s" % side, [(x, 112, x + 16, 144)], 22, leave=fl),
        ]
    return out + room_shell(192, 176, 32)


FAN_CLUB_ROOM = dict(name="vermilion_fan_club_room", rect=(0, 0, 12, 12),
                     stop=("MAP_VERMILION_CITY_POKEMON_FAN_CLUB", 6, 9), interior=dict(
                         layout="LAYOUT_VERMILION_CITY_POKEMON_FAN_CLUB", ground=[0x288],
                         pieces=own_shell(fan_club_room())))

TOWER_FLOOR = ("6a9c6a", "5a835a", "83ac83")
TOWER_SHADE = ("527b52", "416a41")
TOWER_SIDE = (176, 0, 192, 32)
TOWER_STEPS = [(2, 3, 128), (3, 4, 96), (4, 5, 80), (5, 7, 64), (7, 9, 48), (9, 14, 32),
               (14, 16, 48), (16, 18, 64), (18, 19, 80), (19, 20, 96), (20, 21, 128)]


def tower_shell():
    out = []
    for x0, x1, foot in TOWER_STEPS:
        out.append(piece("wall_%d" % x0, [(x0 * 16, foot - 32, x1 * 16, foot)], 32, fill=16, foot=foot,
                         side=TOWER_SIDE))
    for (_, b, fa), (_, _, fb) in zip(TOWER_STEPS, TOWER_STEPS[1:]):
        x = b * 16
        wall = ((x, fa), (x, fb)) if fb < fa else ((x, fa), (x, fb))
        out.append(piece("side_%d" % b, [], 32, side=TOWER_SIDE, walls=[wall]))
    return out


def grave(name, x, y):
    return piece(name, [(x * 16, y * 16 + 1, x * 16 + 16, y * 16 + 16)], 10, leave=TOWER_FLOOR, solid=True)


def step_grave(floor):
    art = LayoutArt("LAYOUT_POKEMON_TOWER_%dF" % floor)
    mt = {2: 0x2D6, 4: 0x2DA}[floor]
    x, y = next((x, y) for y in range(art.h) for x in range(art.w) if art.blocks[y * art.w + x] & 0x3FF == mt)
    x0, y0 = x * 16, y * 16
    return piece("grave_step", [[(x0, y0 + 1), (x0 + 16, y0 + 1), (x0 + 16, y0 + 16), (x0 + 2, y0 + 9), (x0, y0 + 9)]],
                 10, leave=TOWER_FLOOR + TOWER_SHADE, solid=True, when=(x, y, mt))


def tower_graves(floor):
    art = LayoutArt("LAYOUT_POKEMON_TOWER_%dF" % floor)

    def cells(mt, *taken):
        return [(x, y) for y in range(art.h) for x in range(art.w)
                if art.blocks[y * art.w + x] & 0x3FF == mt and (x, y) not in taken]
    if floor == 2:
        source, name, ids = (4, 13), "grave", (0x291, 0x293, 0x2D8, 0x2D9)
        out = [grave(name, *source), step_grave(2)]
    else:
        source, name, ids = (3, 13), "grave_gold", (0x289, 0x2DC, 0x2DD)
        out = [dict(grave(name, *source), at=cells(ids[0], source))]
        ids = ids[1:]
    for mt in ids:
        rest = cells(mt, source)
        if rest:
            out.append(dict(grave("%s_%x" % (name, mt), *rest[0]), at=rest[1:]))
    return out


def tower_room(floor, extra):
    return dict(name="pokemon_tower_%df_room" % floor, rect=(0, 0, 24, 20),
                stop=("MAP_POKEMON_TOWER_%dF" % floor, 12, 14),
                interior=dict(layout="LAYOUT_POKEMON_TOWER_%dF" % floor, ground=[0x282],
                              pieces=own_shell(extra + tower_shell())))


TOWER_ROOMS = [
    tower_room(1, [piece("counter", [(240, 188, 336, 208), (240, 208, 256, 272)], 9, leave=TOWER_FLOOR,
                         plan=[(240, 197), (336, 197), (336, 208), (256, 208), (256, 272), (240, 272)])]),
    tower_room(2, tower_graves(2)),
    tower_room(3, []),
    tower_room(4, [step_grave(4)]),
    tower_room(5, []),
    tower_room(6, []),
    tower_room(7, tower_graves(7) + [piece("statue_w", [(128, 36, 144, 96)], 40, leave=TOWER_FLOOR, solid=True),
                                     piece("statue_e", [(208, 36, 224, 96)], 40, leave=TOWER_FLOOR, solid=True)]),
]

GYM_FLOOR = ("cdc57b", "a4a462", "bdb46a", "dede94")
GYM_SIDE = (16, 8, 32, 32)
GYM_CANS = [(x, y) for y in (10, 12, 14) for x in (1, 3, 5, 7, 9)]


def vermilion_gym_room():
    fl = GYM_FLOOR
    return [
        piece("can", [(16, 161, 32, 176)], 6, leave=fl, solid=True, at=GYM_CANS[1:]),
        piece("statue", [(48, 256, 64, 288)], 24, leave=fl, solid=True, at=[(7, 16)]),
        piece("post_w", [(32, 104, 48, 136)], 26, leave=fl, solid=True),
        piece("post_e", [(128, 104, 144, 136)], 26, leave=fl, solid=True),
        piece("pillar_w", [(48, 16, 64, 56)], 30, leave=fl, solid=True),
        piece("pillar_e", [(112, 16, 128, 56)], 30, leave=fl, solid=True),
        piece("dais", [(66, 28, 110, 52)], 4, leave=fl, solid=True),
        piece("wall", [(16, 0, 160, 32)], 32, fill=16, foot=32, side=GYM_SIDE),
        piece("wall_sw", [(0, 86, 56, 128)], 26, foot=128, back=112, side=GYM_SIDE),
        piece("wall_se", [(120, 86, 176, 128)], 26, foot=128, back=112, side=GYM_SIDE),
        piece("side_nw", [], 32, side=GYM_SIDE, walls=[((16, 112), (16, 32))]),
        piece("side_ne", [], 32, side=GYM_SIDE, walls=[((160, 32), (160, 112))]),
        piece("side_sw", [], 26, side=GYM_SIDE, walls=[((0, 320), (0, 128))]),
        piece("side_se", [], 26, side=GYM_SIDE, walls=[((176, 128), (176, 320))]),
    ]


GYM_ROOM = dict(name="vermilion_gym_room", rect=(0, 0, 11, 21), stop=("MAP_VERMILION_CITY_GYM", 5, 17),
                interior=dict(layout="LAYOUT_VERMILION_CITY_GYM", ground=[0x281],
                              pieces=own_shell(vermilion_gym_room())))

GATE_FLOOR = ("bda452", "dec56a", "e6de9c")
GATE_WALL = ("d5dec5", "c5deee", "739cb4", "52526a", "7b7b7b")


def box(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def gate_room(counters, plants, against=()):
    bare = [(x, y) for x in range(14) for y in range(14)]
    out = []
    for i, (rects, plan) in enumerate(counters):
        extra = dict(against=32) if i in against else {}
        out.append(piece("counter_%d" % i, rects, 10, leave=GATE_FLOOR, solid=True, skip=None, plan=plan, **extra))
    return out + [kit.clear_floor(piece("plant_%d" % i, [r], 26, leave=GATE_FLOOR + GATE_WALL[:3], card=True, skip=bare))
                  for i, r in enumerate(plants)]


def walk_skip(layout, pieces):
    art = LayoutArt(layout)
    for pc in pieces:
        if pc["name"].startswith("counter_") and pc.get("skip") is None:
            sh = pc["shape"]
            cells = {(x, y) for x in range(min(r[0] for r in sh) // 16, (max(r[2] for r in sh) + 15) // 16)
                     for y in range(min(r[1] for r in sh) // 16, (max(r[3] for r in sh) + 15) // 16)}
            pc["skip"] = sorted((x, y) for x, y in cells if not (art.blocks[y * art.w + x] >> 10) & 3)
    return pieces


def inset_room(x0, x1, h, plain_x):
    side = (plain_x * 16, 0, plain_x * 16 + 16, 32)
    a, b, d = x0 * 16, x1 * 16, h * 16
    return [piece("wall", [(a, 0, b, 32)], 32, fill=16, foot=32, side=side),
            piece("side_w", [], 32, side=side, walls=[((a, d), (a, 32))]),
            piece("side_e", [], 32, side=side, walls=[((b, 32), (b, d))])]


def bare_sides(pieces, w, h):
    for pc in pieces:
        if pc["name"].startswith("side_"):
            pc["skip"] = [(x, y) for x in range(w) for y in range(h)]
    return pieces


HOUSE4_FLOOR = ("94835a", "ac9c73", "c5bd8b", "d5d594", "7b7b7b")
HOUSE5_FLOOR = ("bda47b", "cdbd83", "f6ee9c", "94836a")
HOUSE5_WALL = ("e6eef6", "acaca4", "7b7b7b", "acc5b4")

CORNERS = {
    "LAYOUT_ENTRANCE_1F": [(32, 44), (175, 44), (16, 140), (127, 140)],
    "LAYOUT_ROUTE12_NORTH_ENTRANCE_1F": [(175, 108)],
    "LAYOUT_SAFFRON_CITY_EAST_WEST_ENTRANCE": [(32, 44), (175, 44), (32, 108), (175, 108)],
    "LAYOUT_UNDERGROUND_PATH_ENTRANCE": [(32, 44), (63, 44), (63, 92), (144, 44), (175, 44), (144, 92)],
}

SHELL_ROOMS = [
    dict(name=layout[len("LAYOUT_"):].lower() + "_room", rect=(0, 0, w, h),
         interior=dict(layout=layout, ground=ground, pieces=own_shell(walk_skip(layout, pieces)),
                       redrawn=[((x, y, x + 1, y + 1), "rounded counter corner") for x, y in CORNERS.get(layout, ())]))
    for layout, w, h, ground, pieces in (
        ("LAYOUT_HOUSE4", 11, 9, [0x109], plain_room(11, 9, 3, True) + [
            kit.clear_floor(piece("plant_%d" % i, [(0, y, 16, y + 32)], 26, leave=HOUSE4_FLOOR, card=True))
            for i, y in enumerate((64, 96))]),
        ("LAYOUT_HOUSE5", 11, 9, [0x0a9], plain_room(11, 9, 6, True) + [
            piece("sink", [(0, 16, 32, 39)], 6, leave=HOUSE5_WALL + HOUSE5_FLOOR, against=32)] + [
            kit.clear_floor(piece("plant_%d" % i, [(x, 96, x + 16, 128)], 26, leave=HOUSE5_FLOOR, card=True))
            for i, x in enumerate((0, 160))]),
        ("LAYOUT_ENTRANCE_1F", 13, 12, [0x282, 0x281], inset_room(1, 12, 12, 5) + gate_room(
            [([(32, 44, 176, 64)], box(32, 54, 176, 64)),
             ([(16, 140, 128, 160), (112, 160, 128, 192)],
              [(16, 150), (128, 150), (128, 192), (112, 192), (112, 160), (16, 160)])],
            [(16, 20, 32, 48), (176, 20, 192, 48)])),
        ("LAYOUT_UNDERGROUND_PATH_ENTRANCE", 13, 10, [0x282, 0x281], bare_sides(plain_room(13, 10, 4, True), 13, 10)
         + gate_room([([(32, 44, 64, 64), (32, 64, 48, 92), (32, 92, 64, 112)],
                       [(32, 54), (64, 54), (64, 64), (48, 64), (48, 102), (64, 102), (64, 112), (32, 112)]),
                      ([(144, 44, 176, 64), (160, 64, 176, 92), (144, 92, 176, 112)],
                       [(144, 54), (176, 54), (176, 112), (144, 112), (144, 102), (160, 102), (160, 64), (144, 64)])],
                     [(0, 20, 16, 48), (192, 20, 208, 48), (0, 116, 16, 144)])),
        ("LAYOUT_ROUTE12_NORTH_ENTRANCE_1F", 11, 13, [0x282, 0x281], bare_sides(plain_room(11, 13, 3, True), 11, 13)
         + gate_room([([(32, 16, 48, 192)], box(32, 26, 48, 192)),
                      ([(128, 16, 144, 128), (144, 108, 176, 128)],
                       [(128, 26), (144, 26), (144, 118), (176, 118), (176, 128), (128, 128)])],
                     [(0, y, 16, y + 28) for y in (36, 100, 164)], against=(0, 1))),
        ("LAYOUT_SAFFRON_CITY_NORTH_SOUTH_ENTRANCE", 9, 11, [0x282, 0x281], bare_sides(plain_room(9, 11, 2, True), 9, 11)
         + gate_room([([(32, 16, 48, 160)], box(32, 26, 48, 160)), ([(96, 16, 112, 160)], box(96, 26, 112, 160))],
                     [(0, y, 16, y + 28) for y in (36, 84, 132)], against=(0, 1))),
        ("LAYOUT_SAFFRON_CITY_EAST_WEST_ENTRANCE", 13, 9, [0x282, 0x281], inset_room(1, 12, 9, 5) + gate_room(
            [([(32, 44, 176, 64)], box(32, 54, 176, 64)), ([(32, 108, 176, 128)], box(32, 118, 176, 128))],
            [(16, 20, 32, 48), (176, 20, 192, 48), (16, 116, 32, 144)])),
    )
]

SPECS = [V_HOUSE1, V_HOUSE_N, V_HOUSE_NE, V_HOUSE2, V_FAN_CLUB, L_HOUSE, L_TOWER, GATE_UG, GATE_NS, GATE_EW, GATE_R11, GATE_R7, GATE_SAFFRON,
         GATE_R12, FISHING_HOUSE, VOLUNTEER_ROOM, FAN_CLUB_ROOM, GYM_ROOM] + TOWER_ROOMS + TOWN_SHOPS + [V_HARBOR, V_PIER, S_ANNE_CANOPY] + SHELL_ROOMS
