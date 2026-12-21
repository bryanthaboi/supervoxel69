"""Sevii Islands 1-3: One, Two and Three Island, Kindle Road, Mt. Ember, Cape Brink, Bond Bridge, Navel Rock, Birth Island."""

import _kit as kit
from voxel_building import Band, Prism, Proj, Strip, Tile
from voxel_building_specs_hoenn import Awning, facet, piece, plain_room, room_shell

GRASS = [0x10, 0x11]



def shed_roof(x0, x1, front, back, wall, eave, rows, cornice, rim):
    top = back - rows[0]
    side = Tile(*rim, top=top)
    return Prism(
        "roof", x0, x1, [(front, wall), (front, eave), (back, top), (back, wall)],
        edges={0: Proj(*cornice), 1: Proj(*rows), 2: side}, skip=(3,),
        caps=[Band(wall, top + 1, side, front)])


def deep_roof(x0, x1, front, back, wall, eave, top, fixed, repeat, tail, cornice, rim):
    side = Tile(*rim, top=top)
    return Prism(
        "roof", x0, x1, [(front, wall), (front, eave), (back, top), (back, wall)],
        edges={0: Proj(*cornice), 1: Strip(fixed, repeat=repeat, tail=tail), 2: side}, skip=(3,),
        caps=[Band(wall, top + 1, side, front)])


def purple_house(name, layout, rect, ground, deep=True):
    walls = dict(x=(1, 80), front=64, back=16 if deep else 36, rows=(45, 64), top=19,
                 side=(4, 48, 8, 56), post=(1, 45, 3, 64))
    spec = kit.building(
        name, layout, rect, ground, walls=walls,
        roof=dict(shape="flat", x=(0, 79.9), cornice=(42, 45), top=(8, 42), rim=(2, 42, 6, 45)),
        exact=[(1, 45, 80, 64)] + ([(0, 20, 80, 45)] if deep else [(0, 10, 80, 45), (0, 9, 79, 10)]),
        match_rows=(1, 4))
    roof = (deep_roof(0, 79.9, 64, 16, 19, 22, 28, (20, 42), (25, 41), (9, 20), (42, 45), (4, 48, 8, 56)) if deep
            else shed_roof(0, 79.9, 64, 36, 19, 22, (8, 42), (42, 45), (4, 48, 8, 56)))
    spec["parts"] = lambda: kit.walls_parts(walls) + [roof]
    return spec


def log_posts(count, front=16, high=8, deep=6):
    bark = Tile(1, 7, 7, 8, top=high)
    back = front - deep

    def post(name, x0, x1, z0, z1):
        return Prism(
            name, x0, x1, [(z1, 0), (z1, high), (z0, high), (z0, 0)],
            edges={0: bark, 1: Proj(z0 - high, z1 - high), 2: bark}, skip=(3,),
            caps=[Band(0, high + 1, bark, z1)])
    return lambda: [p for k in range(count) for p in (
        post("post_%d" % k, 1 + 8 * k, 7 + 8 * k, back + 1, front),
        post("post_%d_lip" % k, 2 + 8 * k, 6 + 8 * k, back, back + 1))]


GAME_CORNER = dict(kit.building(
    "two_island_game_corner", "LAYOUT_TWO_ISLAND", (37, 6, 5, 4), GRASS,
    walls=dict(x=(0, 80), front=64, back=16, rows=(42, 64), top=22,
               side=(8, 42, 24, 64), post=(0, 42, 3, 64)),
    roof=dict(shape="flat", x=(0, 80), cornice=(34, 42), top=(6, 34), course=(8, 12), tail=(0, 6),
              rim=(2, 34, 8, 42)),
    exact=[(0, 42, 25, 64), (56, 42, 80, 64), (0, 6, 80, 36), (25, 39, 56, 47), (33, 48, 47, 64)]))


def own(w, h):
    return {(i, j) for i in range(w) for j in range(h)}


SEA = [0x273, 0x276, 0x265]

def girder(name, x0, x1, front, rows, top_rows, side, top=None):
    high, deep = rows[1] - rows[0], top_rows[1] - top_rows[0]
    return Prism(
        name, x0, x1, [(front, 0), (front, high), (front - deep, high), (front - deep, 0)],
        edges={0: Proj(*rows), 1: top or Proj(*top_rows), 2: Tile(*side, top=high)}, skip=(3,),
        caps=[Band(-64, 200, Tile(*side, top=high), front)])


def harbor_parts(base):
    def parts():
        out = base()
        for (x0, x1, sx) in ((1, 16, 3), (96, 111, 98)):
            for k, front in enumerate((34, 66)):
                out.append(girder("girder_%d_%d" % (x0, k), x0, x1, front, (front - 11, front),
                                  (front - 24, front - 11), (sx, front - 11, sx + 11, front)))
        return out
    return parts


def harbor_shed(spec, front, back, cornice, rows, rim, tail=None, wall=24, rise=6):
    base = spec["parts"]
    eave = wall + cornice[1] - cornice[0]
    top = eave + rise
    side = Tile(*rim, top=top)
    roof = Prism(
        "roof", 16, 96, [(front, wall), (front, eave), (back, top), (back, wall)],
        edges={0: Proj(*cornice), 1: Strip(rows, repeat=(2, 10), tail=tail), 2: side}, skip=(3,),
        caps=[Band(wall, top + 1, side, front)])
    return lambda: [p for p in base() if not p.name.startswith("roof")] + [roof]


def harbor(name, layout, x, y, stop, **extra):
    spec = kit.building(
        name, layout, (x, y, 7, 5), SEA,
        walls=dict(x=(16, 96), front=71, back=16, rows=(47, 71), top=24,
                   side=(19, 47, 43, 71), post=(16, 47, 19, 71)),
        roof=dict(shape="flat", x=(16, 96), cornice=(41, 47), top=(2, 41), course=(2, 10), tail=(0, 2),
                  rim=(18, 41, 26, 47)),
        exact=[(16, 47, 96, 71), (16, 2, 96, 47), (1, 23, 16, 34), (1, 55, 16, 66), (96, 23, 111, 34),
               (96, 55, 111, 66)],
        stop=stop, **extra)
    spec["parts"] = harbor_parts(harbor_shed(spec, 71, 16, (41, 47), (2, 41), (18, 41, 26, 47), tail=(0, 2)))
    return spec



def south_harbor():
    walls = dict(x=(16, 96), front=55, back=0, rows=(31, 55), top=24,
                 side=(19, 31, 43, 55), post=(16, 31, 19, 55))
    spec = kit.building(
        "one_island_harbor", "LAYOUT_ONE_ISLAND_TREASURE_BEACH", (9, 0, 7, 4), SEA, walls=walls,
        roof=dict(shape="flat", x=(16, 96), cornice=(25, 31), top=(0, 25), course=(2, 10),
                  rim=(18, 25, 26, 31)),
        exact=[(16, 31, 96, 55), (16, 0, 96, 31), (1, 7, 16, 18), (1, 39, 16, 50), (96, 7, 111, 18),
               (96, 39, 111, 50)],
        owned=own(7, 4), stop=("MAP_ONE_ISLAND", 11, 18))
    base = harbor_shed(spec, 55, 0, (25, 31), (0, 25), (18, 25, 26, 31))

    def parts():
        out = base()
        for (x0, x1, sx) in ((1, 16, 3), (96, 111, 98)):
            for k, front in enumerate((18, 50)):
                out.append(girder("girder_%d_%d" % (x0, k), x0, x1, front, (front - 11, front),
                                  (26, 39), (sx, 39, sx + 11, 50), top=Strip((26, 39))))
        return out
    spec["parts"] = parts
    return spec


def lifted(name, x0, x1, front, y0, rows, top_rows, side):
    y1, deep = y0 + rows[1] - rows[0], top_rows[1] - top_rows[0]
    tile = Tile(*side, top=y1)
    return Prism(
        name, x0, x1, [(front, y0), (front, y1), (front - deep, y1), (front - deep, y0)],
        edges={0: Proj(*rows), 1: Proj(*top_rows), 2: tile, 3: tile},
        caps=[Band(y0, y1 + 1, tile, front)])


def with_parts(spec, extra):
    base = spec["parts"]
    spec["parts"] = lambda: base() + extra()
    return spec


def bevelled(spec, cut, side):
    w, r = spec["walls"], spec["roof"]
    (x0, x1), front, back = w["x"], w["front"], w["back"]
    plan = [(x0, back), (x1, back), (x1, front - cut), (x1 - cut, front), (x0 + cut, front), (x0, front - cut)]
    spec["parts"] = lambda: [kit.Bevel("walls", plan, 0, w["top"], side, open_top=True)] + kit.roof_parts(r, w)
    return spec


NET_CENTER = with_parts(bevelled(kit.building(
    "one_island_net_center", "LAYOUT_ONE_ISLAND", (11, 0, 7, 6), GRASS,
    walls=dict(x=(2, 110), front=96, back=50, rows=(68, 96), top=28,
               side=(36, 68, 44, 96), post=None),
    roof=dict(shape="flat_angled", x=(0, 112), top_x=(7, 104), eave_y=30, top_y=37,
              top=(12, 61), course=(16, 24), tail=(10, 12), end_rows=(12, 61)),
    exact=[(2, 68, 110, 88), (10, 88, 102, 96), (7, 12, 104, 68)],
    owned={(i, j) for i in range(7) for j in range(6)}), 8, (36, 44, 96)), lambda: [
        lifted("canopy", 40, 72, 99, 18, (72, 81), (69, 72), (50, 74, 54, 78)),
        lifted("column_w", 40, 48, 98, 0, (81, 98), (79, 81), (42, 84, 46, 92)),
        lifted("column_e", 64, 72, 98, 0, (81, 98), (79, 81), (66, 84, 70, 92)),
    ])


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
                   side=(50, 48, 56, 64), post=None),
        roof=dict(shape="flat_angled", x=(0, 64), top_x=(8, 56), eave_y=24, top_y=36,
                  top=(6, 30), course=(10, 18), tail=(2, 4), end_rows=(6, 30)),
        exact=[(1, 42, 63, 64), (8, 6, 56, 42)], owned=own(4, 4))), lambda: [
        lifted("emblem", 16, 47, 67, 21, (34, 46), (30, 34), (20, 38, 24, 42)),
        lifted("pillar", 25, 31, 66, 0, (46, 66), (44, 46), (27, 50, 29, 60)),
    ])


def box(name, x0, x1, front, rows, top_rows, side):
    high, deep = rows[1] - rows[0], top_rows[1] - top_rows[0]
    return Prism(
        name, x0, x1, [(front, 0), (front, high), (front - deep, high), (front - deep, 0)],
        edges={0: Proj(*rows), 1: Proj(*top_rows), 2: Tile(*side, top=high)}, skip=(3,),
        caps=[Band(-64, 200, Tile(*side, top=high), front)])


def market_parts():
    crate = (2, 42, 14, 46)
    return [
        Awning("canopy", 32, 96, top_v=0, valance_v=25, post_v=32, foot_v=47, back=22, lift=0,
               repeat=(4, 8), posts=[(34, 38), (90, 94)], shaft=(32, 40), foot=(40, 47)),
        box("counter", 16, 31, 47, (17, 47), (15, 17), (17, 34, 19, 46)),
        box("crate_w", 0, 16, 47, (39, 47), (32, 39), crate),
        box("crates_n", 96, 112, 31, (15, 31), (8, 15), (98, 26, 110, 30)),
        box("crate_e", 112, 128, 47, (39, 47), (32, 39), (114, 42, 126, 46)),
        box("crate_s", 80, 96, 63, (55, 63), (48, 55), (82, 58, 94, 62)),
        box("planter_n", 96, 112, 47, (40, 47), (32, 40), (99, 41, 101, 47)),
        box("planter_s", 96, 112, 63, (56, 63), (48, 56), (99, 57, 101, 63)),
    ]


MARKET = {
    "name": "two_island_market",
    "layout": "LAYOUT_TWO_ISLAND",
    "rect": (25, 1, 8, 4),
    "ground": GRASS + [0x8, 0x9, 0x79],
    "parts": market_parts,
    "exact": [(32, 25, 96, 32), (34, 32, 38, 47), (90, 32, 94, 47), (16, 17, 31, 32), (16, 33, 31, 47), (0, 39, 16, 47),
              (96, 15, 112, 31), (112, 39, 128, 47), (80, 55, 96, 63)],
    "owned": own(8, 4) - {(0, 0), (1, 0), (7, 0), (3, 2), (4, 2), (0, 3), (1, 3), (2, 3), (3, 3), (4, 3), (7, 3)},
    "stop": ("MAP_TWO_ISLAND", 29, 5),
}


_gc_base = GAME_CORNER["parts"]
GAME_CORNER["parts"] = lambda: _gc_base() + [
    Awning("marquee", 25, 56, top_v=37, valance_v=41, post_v=47, foot_v=63, back=64, lift=6,
           repeat=(38, 41), posts=[(27, 32), (48, 53)], shaft=(47, 59), foot=(59, 63))]


THREE_HOUSE1 = with_parts(purple_house("three_island_house1", "LAYOUT_THREE_ISLAND", (2, 28, 5, 4), GRASS, deep=False),
                          log_posts(10))
THREE_HOUSE1["exact"] = THREE_HOUSE1["exact"] + [z for k in range(10) for z in (
    (2 + 8 * k, 2, 6 + 8 * k, 3), (1 + 8 * k, 3, 7 + 8 * k, 8))]
THREE_HOUSE1["ground_fixed"] = True

SPECS = [
    purple_house("one_island_house1", "LAYOUT_ONE_ISLAND", (18, 6, 5, 4), GRASS),
    THREE_HOUSE1,
    GAME_CORNER,
    harbor("sevii_harbor", "LAYOUT_TWO_ISLAND", 7, 9, ("MAP_TWO_ISLAND", 10, 7)),
    harbor("birth_island_harbor", "LAYOUT_BIRTH_ISLAND_EXTERIOR", 12, 25, ("MAP_BIRTH_ISLAND_EXTERIOR", 15, 23),
           owned=own(7, 5)),
    south_harbor(),
    dict(name="one_island_harbor_n", layout="LAYOUT_ONE_ISLAND", rect=(9, 19, 7, 1), ground=SEA,
         parts=lambda: [], exact=[], owned=own(7, 1), stop=("MAP_ONE_ISLAND", 12, 17)),
    NET_CENTER,
    center("two_island_pc", "LAYOUT_TWO_ISLAND", 19, 3, GRASS),
    center("three_island_pc", "LAYOUT_THREE_ISLAND", 12, 23, GRASS + [0x9, 0xd4]),
    MARKET,
    mart("three_island_mart", "LAYOUT_THREE_ISLAND", 16, 9, GRASS + [0x4, 0x8]),
]

HOUSE_FLOOR = ("c5bd8b", "d5d594", "ac9c73", "94835a")


def edge(w, h, side):
    return [kit.edge_s(w * 16, h * 16)]


def house_shell(plain_x):
    return plain_room(11, 9, plain_x, True) + edge(11, 9, (plain_x * 16, 0, plain_x * 16 + 16, 32))


def kept(pieces):
    for pc in pieces:
        pc["alone"] = True
    return pieces


def kitchen(fl):
    return [
        piece("sink", [(128, 20, 160, 40)], 16, leave=fl, back=32),
        piece("fridge", [(161, 12, 176, 40)], 22, leave=fl, against=32),
        piece("chair_nw", [(66, 64, 70, 69), (66, 69, 78, 80)], 10, leave=fl, solid=True),
        piece("chair_sw", [(66, 80, 70, 85), (66, 85, 78, 96)], 10, leave=fl, solid=True),
        piece("table", [(81, 64, 112, 96)], 8, leave=fl, solid=True),
    ]


def island_house_room():
    fl = HOUSE_FLOOR
    return kept([
        kit.clear_floor(piece("plant_n", [(0, 12, 16, 40)], 26, leave=fl, card=True)),
        kit.clear_floor(piece("plant_w1", [(0, 52, 16, 80)], 26, leave=fl, card=True)),
        kit.clear_floor(piece("plant_w2", [(0, 100, 16, 128)], 26, leave=fl, card=True)),
        piece("bookcase", [(16, 14, 32, 40)], 22, leave=fl, against=32),
        piece("cabinet", [(33, 12, 56, 40)], 22, leave=fl, against=32),
        piece("chair_ne", [(122, 64, 126, 69), (114, 69, 126, 80)], 10, leave=fl, solid=True),
        piece("chair_se", [(122, 80, 126, 85), (114, 85, 126, 96)], 10, leave=fl, solid=True),
    ] + kitchen(fl) + house_shell(5))


def three_island_house1_room():
    fl = HOUSE_FLOOR
    return kept([
        piece("shelf", [(2, 12, 32, 40)], 22, leave=fl, against=32),
        piece("stand", [(33, 20, 48, 40)], 14, leave=fl, against=32),
        kit.clear_floor(piece("plant_w1", [(0, 68, 16, 96)], 26, leave=fl, card=True)),
        kit.clear_floor(piece("plant_w2", [(0, 100, 16, 128)], 26, leave=fl, card=True)),
    ] + kitchen(fl) + house_shell(3))


JOYFUL_FLOOR = ("e6e6cd", "c5c5ac", "acaca4", "acac9c", "bdbda4", "7b7b7b")


def joyful_room():
    fl = JOYFUL_FLOOR
    return kept([
        piece("counter_w", [(31, 20, 48, 47), (32, 47, 80, 63)], 10, leave=fl, solid=True, against=32),
        piece("counter_e", [(127, 20, 144, 44), (96, 44, 144, 63)], 10, leave=fl, solid=True, against=32),
        piece("stool", [(80, 48, 96, 62)], 6, leave=fl, solid=True),
        piece("machine", [(160, 8, 176, 40)], 24, leave=fl, against=32),
        kit.clear_floor(piece("plant_ne", [(176, 20, 192, 47)], 26, leave=fl, card=True)),
        kit.clear_floor(piece("plant_sw", [(0, 116, 16, 144)], 26, leave=fl, card=True)),
        kit.clear_floor(piece("plant_se", [(176, 116, 192, 144)], 26, leave=fl, card=True)),
        piece("table", [(129, 82, 159, 111)], 8, leave=fl, solid=True),
        piece("sofa", [(176, 81, 192, 112)], 10, leave=fl, solid=True, side=(180, 92, 186, 100)),
    ] + room_shell(192, 160, 32, side=(62, 0, 68, 11)) + edge(12, 10, (62, 0, 68, 11)))


HARBOR_SEE = ("b4bdbd", "949c9c", "cdd5d5", "417bbd", "3162b4", "4a7bde", "4a94de",
              "7b4a4a", "946a6a", "bd948b", "5a3941", "dec5a4")


def harbor_room():
    see = HARBOR_SEE
    return kept([
        piece("rail_w", [(96, 64, 104, 112)], 12, through=True, flank=True, leave=see),
        piece("rail_e", [(168, 64, 176, 112)], 12, through=True, flank=True, leave=see),
        piece("rail_nw", [(0, 64, 96, 80)], 12, card=True, leave=see),
        piece("rail_ne", [(176, 64, 272, 80)], 12, card=True, leave=see),
        piece("rail_sw", [(104, 96, 126, 112)], 12, card=True, leave=see),
        piece("rail_se", [(146, 96, 168, 112)], 12, card=True, leave=see),
        piece("rail_s", [(0, 192, 272, 204)], 12, card=True, leave=see),
        piece("wall", [(0, 0, 272, 52)], 52, fill=16, foot=52, side=(40, 30, 48, 40)),
    ])



NET_FLOOR = ("f6f6cd", "e6de9c", "eeeeac", "d5cd9c", "c5b48b")


NET_WALL = ("e68b62", "f6eea4", "ffffff", "b4b4a4")
NET_SIDE = (16, 2, 32, 30)
NET_COUNTER = ("ff8373", "cd5241")


def net_escalator():
    rail = [(0, 0), (32, 0), (32, 7), (16, 7), (0, 15)]
    steps = [(0, 8), (16, 0), (32, 0), (32, 0.5), (16, 0.5), (0, 8.5)]
    return [("rail_n", rail, 78, 80), ("rail_s", rail, 102, 104), ("steps", steps, 80, 102)]


def net_center_room():
    fl = NET_FLOOR
    stools = [(33, 112), (49, 112), (82, 144), (82, 128), (241, 144), (257, 144), (273, 144)]
    return kept([
        piece("flowers_w", [(34, 38, 47, 53)], 10, base=10, card=True, leave=NET_COUNTER),
        piece("flowers_e", [(130, 38, 142, 53)], 10, base=10, card=True, leave=NET_COUNTER),
        piece("counter", [(32, 24, 48, 40), (128, 24, 144, 40), (32, 40, 144, 64)], 10, leave=fl),
        piece("healer", [(48, 14, 80, 46)], 14, leave=NET_WALL + fl, foot=54, against=32, side=(50, 29, 53, 31)),
        piece("phone", [(112, 23, 128, 44)], 12, leave=NET_WALL + fl, foot=54, against=32, side=(118, 35, 125, 38)),
        piece("pc", [(144, 8, 160, 40)], 24, leave=NET_WALL + fl, back=32),
        piece("tank", [(192, 15, 288, 62)], 17, leave=NET_WALL + fl + ("e6bd73",), foot=76, against=32),
        piece("console", [(192, 62, 288, 96)], 14, leave=fl, solid=True, side=(228, 66, 236, 72)),
        piece("pipes", [(288, 48, 304, 80)], 16, leave=fl, solid=True),
        piece("escalator", [(0, 64, 32, 104)], 8, leave=fl + ("949494",), run=net_escalator()),
        piece("table", [(33, 129, 63, 159)], 8, leave=fl, solid=True, side=(40, 154, 46, 156)),
    ] + [piece("stool_%d" % i, [(x, y, x + 15, y + 16)], 6, leave=fl) for i, (x, y) in enumerate(stools)] + [
        facet("corner_w", (0, 16, 48), (16, 0, 32), 32, walls=[((0, 160), (0, 48))], side=NET_SIDE, cells=[(0, 9)]),
        facet("corner_e", (288, 0, 32), (304, 16, 48), 32, walls=[((304, 48), (304, 160))], side=NET_SIDE,
              cells=[(18, 9)]),
        piece("wall", [(16, 0, 288, 32)], 32, fill=16, foot=32, side=NET_SIDE),
    ] + edge(19, 11, NET_SIDE))


ROOMS = [
    dict(name="net_center_room", rect=(0, 0, 19, 11), stop=("MAP_ONE_ISLAND_POKEMON_CENTER_1F", 9, 7),
         interior=dict(layout="LAYOUT_ONE_ISLAND_POKEMON_CENTER_1F", ground=[0x281], pieces=net_center_room(),
                       open=[[(0, 144), (16, 160), (0, 160)], [(304, 144), (288, 160), (304, 160)]])),
    dict(name="sevii_house_room", rect=(0, 0, 11, 9), stop=("MAP_TWO_ISLAND_HOUSE", 5, 6),
         interior=dict(layout="LAYOUT_HOUSE3", ground=[0x109], pieces=island_house_room())),
    dict(name="three_island_house1_room", rect=(0, 0, 11, 9), stop=("MAP_THREE_ISLAND_HOUSE1", 5, 6),
         interior=dict(layout="LAYOUT_THREE_ISLAND_HOUSE1", ground=[0x109], pieces=three_island_house1_room())),
    dict(name="joyful_game_corner_room", rect=(0, 0, 12, 10), stop=("MAP_TWO_ISLAND_JOYFUL_GAME_CORNER", 6, 7),
         interior=dict(layout="LAYOUT_TWO_ISLAND_JOYFUL_GAME_CORNER", ground=[0x2e0], pieces=joyful_room())),
    dict(name="island_harbor_room", rect=(0, 0, 17, 13), stop=("MAP_TWO_ISLAND_HARBOR", 8, 4),
         interior=dict(layout="LAYOUT_ISLAND_HARBOR", ground=[0x282], pieces=harbor_room())),
]

SPECS += ROOMS
