"""Pallet Town: the two houses and Professor Oak's lab."""

import _kit as kit
from voxel_building_specs_hoenn import own_shell, piece

GROUND = [0x296]

HOUSE = kit.building(
    "pallet_house", "LAYOUT_PALLET_TOWN", (5, 3, 5, 5), GROUND,
    walls=dict(x=(1, 79), front=80, back=16, rows=(44, 80), top=36,
               side=(8, 44, 16, 80), post=(1, 44, 8, 80)),
    roof=dict(shape="flat_angled", x=(0, 80), top_x=(11, 69), eave_y=36, top_y=42,
              top=(14, 40), course=(20, 28), tail=(8, 9), end_rows=(14, 40)),
    exact=[(1, 46, 79, 80), (11, 14, 69, 46)])

LAB = kit.building(
    "pallet_oak_lab", "LAYOUT_PALLET_TOWN", (13, 9, 7, 5), GROUND,
    walls=dict(x=(0, 112), front=80, back=16, rows=(47, 80), top=33,
               side=(40, 50, 48, 74), post=(0, 47, 3, 80)),
    roof=dict(shape="flat", x=(0, 112), cornice=(41, 47), top=(15, 41), course=(17, 25), tail=(8, 15),
              rim=(16, 41, 24, 47), pieces=[(0, 80, None), (80, 104, -48), (104, 112, None)]),
    units=[dict(x=(80, 84), front=76, deep=10, high=12, side=(81, 16, 83, 35)),
           dict(x=(84, 98), front=76, deep=15, high=12, side=(81, 16, 83, 35)),
           dict(x=(98, 102), front=76, deep=10, high=12, side=(81, 16, 83, 35))],
    exact=[(0, 15, 112, 80), (84, 10, 98, 15)])

HOUSE_FLOOR = ("c5b44a", "a49431", "837310")
HOUSE_WALL = ("d5d5ac", "c5c594", "8bb4de")
HOUSE_RUG = ("6ac56a", "e6eef6", "e6d57b")
LAB_FLOOR = ("cdcdd5", "a4a4ac", "eeeef6")
LAB_WALL = ("d5d5ac",)


def moved(r, dx):
    return (r[0] + dx, r[1], r[2] + dx, r[3])


def shell(x0, x1, w, h, side, void=()):
    return [piece("wall", [(x0, 0, x1, 32)], 32, fill=16, foot=32, side=side),
            piece("side_w", [], 32, side=side, walls=[((x0, h * 16), (x0, 32))], cells=void),
            piece("side_e", [], 32, side=side, walls=[((x1, 32), (x1, h * 16))]),
            kit.edge_s(w * 16, h * 16)]


def plants(spots, leave=HOUSE_FLOOR):
    return [kit.clear_floor(piece("plant_%s" % k, [(x, y, x + 16, y + 28)], 26, leave=leave, card=True))
            for k, (x, y) in spots]


def kitchen(dx):
    wf = HOUSE_WALL + HOUSE_FLOOR
    return [
        piece("sink", [moved((0, 16, 32, 39), dx)], 6, leave=wf, against=32),
        piece("cabinet", [moved((33, 12, 56, 40), dx)], 17, leave=wf, against=32),
        piece("vase", [moved((56, 24, 64, 40), dx)], 8, leave=wf, against=32),
        piece("fridge", [moved((80, 12, 96, 39), dx)], 17, leave=wf, against=32),
    ]


def dining(dx):
    rug = HOUSE_RUG + HOUSE_FLOOR
    return [
        piece("chair_nw", [moved((64, 64, 77, 76), dx)], 10, leave=rug, solid=True, side=moved((70, 69, 75, 74), dx)),
        piece("chair_sw", [moved((64, 80, 77, 92), dx)], 10, leave=rug, solid=True, side=moved((70, 85, 75, 90), dx)),
        piece("chair_ne", [moved((115, 64, 128, 76), dx)], 10, leave=rug, solid=True,
              side=moved((117, 69, 122, 74), dx)),
        piece("chair_se", [moved((115, 80, 128, 92), dx)], 10, leave=rug, solid=True,
              side=moved((117, 85, 122, 90), dx)),
        piece("table", [moved((81, 65, 111, 96), dx)], 8, leave=rug, solid=True, side=moved((84, 88, 104, 90), dx)),
    ]


def players_1f():
    steps = [(176, 0), (208, 0), (208, 17), (176, 3)]
    rail = [(176, 0), (208, 0), (208, 23), (176, 8)]
    return kitchen(16) + dining(16) + [
        piece("stairs", [(176, 16, 208, 55)], 24, leave=HOUSE_WALL + HOUSE_FLOOR,
              run=[("steps", steps, 32, 53), ("rail", rail, 53, 55)]),
    ] + plants([("w", (16, 100)), ("e", (192, 100))]) + shell(
        16, 208, 13, 10, (144, 0, 160, 32), void=[(0, y) for y in range(10)])


def players_2f():
    wf = HOUSE_WALL + HOUSE_FLOOR
    rug = HOUSE_RUG + HOUSE_FLOOR
    return [
        piece("pc", [(16, 11, 32, 31)], 12, base=9, leave=wf, back=32),
        piece("desk", [(16, 31, 32, 40), (32, 18, 50, 40)], 9, leave=wf, against=32),
        piece("stool", [(19, 37, 30, 48)], 5, leave=HOUSE_FLOOR, solid=True),
        piece("drawers", [(48, 18, 64, 40)], 14, leave=wf, back=32, side="plain"),
        piece("shelf", [(65, 11, 96, 40)], 21, leave=wf, back=32),
        piece("rail_w", [(128, 25, 133, 59)], 7, leave=HOUSE_FLOOR),
        piece("rail_s", [(133, 53, 160, 59)], 5, leave=HOUSE_FLOOR, cells=[(9, 2)]),
        piece("tv", [(96, 61, 112, 87)], 19, leave=rug, solid=True),
        piece("console", [(97, 89, 112, 95)], 4, leave=rug, solid=True),
        piece("pad", [(97, 98, 110, 103)], 2, leave=rug),
        piece("bed_head", [(27, 78, 53, 88)], 6, base=6, leave=HOUSE_FLOOR),
        piece("bed", [(27, 88, 53, 112)], 6, leave=HOUSE_FLOOR, solid=True),
    ] + shell(16, 192, 12, 9, (96, 0, 112, 32), void=[(0, y) for y in range(9)])


def rivals_house():
    wf = HOUSE_WALL + HOUSE_FLOOR
    return kitchen(0) + dining(16) + [
        piece("shelf", [(177, 11, 208, 40)], 21, leave=wf, back=32),
    ] + plants([("w", (0, 116)), ("e", (192, 116))]) + shell(0, 208, 13, 10, (64, 0, 80, 32))


def oaks_lab():
    fl = LAB_FLOOR
    wf = LAB_WALL + fl
    return [
        piece("machine_w", [(0, 12, 16, 40)], 18, leave=wf, against=32),
        piece("machine_c", [(16, 17, 32, 40)], 14, leave=wf, against=32),
        piece("pc", [(32, 17, 47, 30)], 12, base=8, leave=wf, back=32, top=(33, 18, 45, 20)),
        piece("tower", [(48, 14, 57, 32)], 16, base=8, leave=wf, back=32),
        piece("desk_w", [(32, 29, 64, 40)], 8, leave=wf, against=32),
        piece("desk_e", [(64, 21, 96, 40)], 8, leave=wf, against=32),
        piece("shelf_nw", [(144, 11, 176, 40)], 21, leave=wf, back=32),
        piece("shelf_ne", [(176, 11, 208, 40)], 21, leave=wf, back=32),
        piece("monitor_n", [(1, 48, 15, 63)], 8, leave=fl, solid=True),
        piece("monitor_s", [(1, 64, 15, 80)], 8, leave=fl, solid=True),
        piece("transporter", [(16, 57, 51, 96)], 22, leave=fl, solid=True, side="plain"),
        piece("table", [(128, 67, 176, 93)], 6, leave=fl, solid=True),
    ] + [piece("shelf_%s" % k, [(x0, 121, x1, 152)], 19, leave=fl, solid=True)
         for k, (x0, x1) in (("sw0", (0, 16)), ("sw1", (16, 48)), ("sw2", (48, 80)),
                             ("se0", (128, 160)), ("se1", (160, 192)), ("se2", (192, 208)))
         ] + plants([("w", (0, 180)), ("e", (192, 180))], fl) + shell(0, 208, 13, 14, (64, 0, 80, 20))


def room(name, layout, ground, stop, pieces):
    for pc in pieces:
        pc["alone"] = True
    return dict(name=name, stop=stop,
                interior=dict(layout=layout, ground=ground, pieces=own_shell(pieces)))


ROOMS = [
    room("pallet_players_1f_room", "LAYOUT_PALLET_TOWN_PLAYERS_HOUSE_1F", [0x001],
         ("MAP_PALLET_TOWN_PLAYERS_HOUSE_1F", 6, 6), players_1f()),
    room("pallet_players_2f_room", "LAYOUT_PALLET_TOWN_PLAYERS_HOUSE_2F", [0x001],
         ("MAP_PALLET_TOWN_PLAYERS_HOUSE_2F", 9, 6), players_2f()),
    room("pallet_rivals_house_room", "LAYOUT_PALLET_TOWN_RIVALS_HOUSE", [0x001],
         ("MAP_PALLET_TOWN_RIVALS_HOUSE", 6, 6), rivals_house()),
    room("pallet_oaks_lab_room", "LAYOUT_PALLET_TOWN_PROFESSOR_OAKS_LAB", [0x289],
         ("MAP_PALLET_TOWN_PROFESSOR_OAKS_LAB", 6, 10), oaks_lab()),
]

SPECS = [HOUSE, LAB] + ROOMS
