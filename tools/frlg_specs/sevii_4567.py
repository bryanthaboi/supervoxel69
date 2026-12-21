import _kit as kit
from voxel_building import Band, LayoutArt, Prism, Proj, Strip, Tile
from voxel_building_specs_hoenn import own_shell, piece, plain_room, room_shell

GRASS = [0x008, 0x009, 0x010, 0x011]


def own(rect):
    return {(i, j) for i in range(rect[2]) for j in range(rect[3])}


def ground(first):
    return [first] + [g for g in GRASS if g != first]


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


def shed_house(name, layout, rect, first, w, top0, side, wall_side=None, x0=1, open_east=False, deep=True):
    rx1 = w if open_east else w - 0.1
    back = 16 if deep else 36
    walls = dict(x=(x0, w), front=64, back=back, rows=(45, 64), top=19, side=wall_side or side, post=(1, 45, 3, 64))
    roof = (deep_roof(0, rx1, 64, back, 19, 22, 28, (20, 42), (25, 41), (top0, 20), (42, 45), side) if deep
            else shed_roof(0, rx1, 64, back, 19, 22, (top0, 42), (42, 45), side))
    spec = kit.building(
        name, layout, rect, ground(first), walls=walls,
        roof=dict(shape="flat", x=(0, rx1), cornice=(42, 45), top=(top0, 42), rim=side),
        exact=[(x0, 45, w, 64)] + ([(0, 20, w, 45)] if deep else [(0, top0 + 2, w, 45), (0, top0 + 1, w - 1, top0 + 2)]),
        owned=own(rect))
    spec["parts"] = lambda: kit.walls_parts(walls) + [roof]
    return spec


PURPLE_SIDING = (72, 46, 76, 62)
RESORT_SIDING = (8, 46, 12, 62)
ROOF_BAND = (4, 44, 20, 45)


def purple_house(name, layout, rect, first, width=80, **kw):
    return shed_house(name, layout, rect, first, width, 9, ROOF_BAND, PURPLE_SIDING, **kw)


def orange_house(name, layout, rect, first):
    return shed_house(name, layout, rect, first, 64, 9, (2, 42, 4, 43), (4, 46, 8, 62))


def ornament(name, x0, x1, back, base, rows):
    high = rows[1] - rows[0]
    return Prism(
        name, x0, x1, [(back, base), (back, base + high), (back - 1, base + high), (back - 1, base)],
        edges={0: Proj(*rows), 1: Tile(x0 + 1, rows[0], x1 - 1, rows[0] + 1)}, skip=(2, 3))


def resort_house(name, layout, rect, first):
    return with_parts(shed_house(name, layout, rect, first, 80, 5, ROOF_BAND, RESORT_SIDING, deep=False), lambda: [
        ornament("ornament_%d" % k, 8 * k + 1, 8 * k + 7, 36, 31, (2, 5)) for k in range(10)])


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


def pokemon_center(name, layout, rect, first, dv=0):
    return with_parts(kit.chamfered(kit.building(
        name, layout, rect, ground(first),
        walls=dict(x=(1, 79), front=80 - dv, back=16 - dv, rows=(52 - dv, 80 - dv), top=28,
                   side=(60, 62 - dv, 76, 80 - dv), post=None),
        roof=dict(shape="flat_angled", x=(0, 80), top_x=(8, 72), eave_y=28, top_y=38,
                  top=(max(14 - dv, 0), 44 - dv), course=(16 - dv, 26 - dv) if dv < 16 else (0, 10),
                  tail=(10, 12) if dv == 0 else (0, 1), end_rows=(max(18 - dv, 1), 42 - dv)),
        exact=[(1, 52 - dv, 79, 80 - dv), (8, max(14 - dv, 0), 72, 52 - dv)], owned=own(rect))), lambda: [
        lifted("emblem", 24, 56, 83 - dv, 21, (49 - dv, 62 - dv), (46 - dv, 49 - dv), (30, 54 - dv, 34, 58 - dv)),
        lifted("post_w", 24, 32, 82 - dv, 0, (62 - dv, 82 - dv), (60 - dv, 62 - dv), (26, 66 - dv, 30, 76 - dv)),
        lifted("post_e", 48, 56, 82 - dv, 0, (62 - dv, 82 - dv), (60 - dv, 62 - dv), (50, 66 - dv, 54, 76 - dv)),
    ])


def mart(name, layout, rect, first):
    return with_parts(kit.chamfered(kit.building(
        name, layout, rect, ground(first),
        walls=dict(x=(1, 63), front=64, back=16, rows=(42, 64), top=24,
                   side=(49, 45, 54, 62), post=None),
        roof=dict(shape="flat_angled", x=(0, 64), top_x=(8, 56), eave_y=24, top_y=36,
                  top=(6, 30), course=(10, 18), tail=(2, 4), end_rows=(8, 30)),
        exact=[(1, 42, 63, 64), (8, 6, 56, 42)], owned=own(rect))), lambda: [
        lifted("emblem", 16, 47, 67, 21, (34, 46), (30, 34), (20, 38, 24, 42)),
        lifted("pillar", 25, 31, 66, 0, (46, 66), (44, 46), (27, 50, 29, 60)),
    ])


def pylon(name, x0, x1, top, base, deep=3):
    side = Tile(x0 + 1, top + 4, x0 + 3, base - 12, top=base - top)
    return Prism(
        name, x0, x1, [(base, 0), (base, base - top), (base - deep, base - top), (base - deep, 0)],
        edges={0: Proj(top, base), 1: Tile(x0 + 1, top + 1, x1 - 1, top + 2)}, skip=(2, 3),
        caps=[Band(0, base - top + 1, side, base)])


def harbor(name, layout, rect, gnd, stop):
    spec = kit.building(
        name, layout, rect, gnd,
        walls=dict(x=(17, 95), front=72, back=16, rows=(48, 72), top=24,
                   side=(20, 48, 40, 72), post=None),
        roof=dict(shape="flat", x=(16, 96), cornice=(41, 48), top=(0, 41), course=(8, 24), tail=(0, 1),
                  rim=(17, 42, 21, 47)),
        exact=[(17, 48, 95, 72), (16, 1, 96, 48), (1, 10, 16, 34), (1, 42, 16, 66),
               (96, 10, 111, 34), (96, 42, 111, 66)],
        owned={(i, j) for (i, j) in own(rect) if 0 < i < rect[2] - 1}, stop=stop)
    spec["relief_bare"] = [(i, 0) for i in range(1, rect[2] - 1)]
    shell = spec["parts"]
    spec["parts"] = lambda: shell() + [
        pylon("pylon_nw", 1, 16, 10, 35), pylon("pylon_sw", 1, 16, 42, 67),
        pylon("pylon_ne", 96, 111, 10, 35), pylon("pylon_se", 96, 111, 42, 67)]
    return spec


def warehouse(name, layout, rect, first):
    walls = dict(x=(1, 95), front=80, back=44, rows=(56, 80), top=24, side=(66, 56, 94, 80), post=None)
    spec = kit.building(
        name, layout, rect, ground(first), walls=walls,
        roof=dict(shape="flat", x=(0, 96), cornice=(47, 56), top=(8, 47), rim=(1, 50, 9, 55)),
        exact=[(1, 56, 95, 80), (0, 12, 96, 56)], owned=own(rect))
    spec["parts"] = lambda: kit.walls_parts(walls) + [
        shed_roof(0, 96, 80, 44, 24, 33, (8, 47), (47, 56), (1, 50, 9, 55))]
    return spec


MOUNTAIN = [0x071, 0x070, 0x072, 0x073, 0x078, 0x079, 0x07a, 0x068, 0x069, 0x06a, 0x0ba, 0x0bb, 0x0b2, 0x0b3]


def trainer_tower():
    rect = (54, 0, 9, 8)

    def parts():
        body = kit.Bevel("tower", [(32, 104), (112, 104), (128, 88), (128, 24), (112, 8), (32, 8), (16, 24), (16, 88)],
                         6, 208, (40, 104, 98))
        plinth = kit.Bevel("plinth", [(29, 110), (115, 110), (128, 97), (128, 12), (16, 12), (16, 97)],
                           0, 7, (36, 58, 110))
        portal = Prism("portal", 59, 86, [(128, 0), (128, 15), (113, 15), (113, 0)],
                       edges={0: Proj(113, 128), 1: Proj(98, 113), 2: Tile(59, 100, 66, 127, top=15)}, skip=(3,),
                       caps=[Band(0, 16, Tile(59, 100, 66, 127, top=15), 128)])
        return [plinth, body, portal]

    owned = {(i, j) for i in range(1, 8) for j in range(7)} | {(i, 7) for i in range(3, 6)}
    return dict(name="seven_island_trainer_tower", layout="LAYOUT_SEVEN_ISLAND_TRAINER_TOWER", rect=rect,
                ground=MOUNTAIN, parts=parts, owned=owned,
                exact=[(33, 0, 111, 96), (60, 99, 85, 127)])


FC_FLOOR = ("c5b473", "cdcd73", "ded583", "e6e683")
FC_WALL = ("7bbdde", "a4def6", "bdeeee", "9c9c62", "7b7b62", "838383")
DC_RUG = ("cd94c5", "acac83", "dedeac", "eee6ac")


def room(name, layout, size, ground, stop, pieces, modelled=()):
    w, h = size
    spec = dict(name=name, rect=(0, 0, w, h),
                interior=dict(layout=layout, ground=ground, pieces=own_shell(pieces), modelled=list(modelled)))
    if stop:
        spec["stop"] = stop
    return spec


def day_care_room():
    fl, wall, rug = FC_FLOOR, FC_WALL, FC_FLOOR + DC_RUG
    on_rug = [piece("stool_%s" % n, [r], 5, leave=rug, solid=True)
              for n, r in (("nw", (113, 66, 127, 80)), ("ne", (161, 66, 175, 80)),
                           ("sw", (113, 82, 127, 96)), ("se", (161, 82, 175, 96)))]
    for pc in on_rug:
        pc["ground"] = [0x309]
    return [
        piece("stool_w", [(32, 66, 48, 80)], 5, leave=fl, solid=True),
    ] + on_rug + [
        piece("table", [(128, 64, 160, 96)], 8, leave=rug, solid=True),
        piece("case_nw", [(0, 64, 16, 96)], 22, leave=fl),
        piece("case_sw", [(0, 96, 16, 128)], 22, leave=fl),
        piece("terminal", [(160, 8, 176, 40)], 24, leave=wall + fl, back=32),
        piece("counter", [(0, 40, 80, 63), (64, 24, 80, 40)], 8, leave=fl + wall,
              plan=[(0, 48), (64, 48), (64, 32), (80, 32), (80, 63), (0, 63)]),
    ] + room_shell(192, 128, 32)


LH_FLOOR = ("9c9462", "cd9c73", "eeac73")
LH_RUG = ("6a6a6a", "eeb473", "d5dee6")
LH_WALL = ("a4b4bd", "ac9c73", "83734a", "d5dede", "acaca4", "7b7b7b")

def loreleis_room():
    fl, wall, rug = LH_FLOOR, LH_WALL, LH_FLOOR + LH_RUG
    return [
        piece("bed", [(12, 32, 37, 64)], 7, leave=fl, solid=True),
        piece("stool_w", [(66, 64, 70, 80), (66, 69, 78, 80)], 5, leave=rug, solid=True),
        piece("stool_e", [(122, 64, 126, 80), (114, 69, 126, 80)], 5, leave=rug, solid=True),
        piece("table", [(81, 65, 111, 96)], 8, leave=rug, solid=True),
        piece("side_table", [(144, 49, 176, 88)], 8, leave=fl, solid=True),
        piece("desk", [(49, 12, 72, 40)], 20, leave=wall + fl, back=32, side=(50, 26, 51, 38)),
        piece("lamp", [(72, 24, 79, 39)], 8, leave=wall + fl, back=32),
        piece("drawers", [(128, 18, 144, 40)], 14, leave=wall + fl, back=32),
        piece("shelf", [(145, 11, 176, 40)], 21, leave=wall + fl, back=32, side=(146, 25, 148, 38)),
    ] + room_shell(176, 128, 32)

WOOD_FLOOR = ("7b7b7b", "94835a", "ac9c73", "c5bd8b", "d5d594")
WOOD_RUG = ("5a7bb4", "ded583", "fff683")
WOOD_WALL = ("a4b4bd", "83734a", "acaca4", "d5dede", "94948b")
RG_WALL = ("d5d59c", "dee6ac", "f6f6ee", "62624a")

def plants(spots, leave=WOOD_FLOOR, high=26):
    return [kit.clear_floor(piece("plant_%d" % i, [box], high, leave=leave, card=True)) for i, box in enumerate(spots)]

def chairs(x_w, x_e, rug, post=False):
    out = []
    for i, v in enumerate((64, 80)):
        out.append(piece("chair_w%d" % i, [(x_w, v, x_w + 4, v + 16), (x_w, v + 5, x_w + 12, v + 16)], 5,
                         leave=rug, solid=True, side=(x_w + 1, v + 1, x_w + 4, v + 6) if post else None))
        out.append(piece("chair_e%d" % i, [(x_e + 8, v, x_e + 12, v + 16), (x_e, v + 5, x_e + 12, v + 16)], 5,
                         leave=rug, solid=True, side=(x_e + 8, v + 1, x_e + 11, v + 6) if post else None))
    return out

def seven_house_room1(crates=((48, 96),), side=None):
    fl, wall = WOOD_FLOOR, WOOD_WALL
    return [
        piece("table", [(81, 65, 111, 96)], 8, leave=fl, solid=True),
        piece("shelf_w", [(1, 11, 32, 40)], 21, leave=LH_WALL + fl[1:], back=32, side=(2, 25, 4, 38)),
        piece("shelf_e", [(145, 11, 176, 40)], 21, leave=LH_WALL + fl[1:], back=32, side=(146, 25, 148, 38)),
    ] + [piece("crates_%d" % x0, [(x0, 16, x1, 40)], 16, leave=wall + fl, back=32) for x0, x1 in crates] + \
        plants([(0, 52, 16, 80), (0, 100, 16, 128)]) + room_shell(176, 128, 32, side)


ROOM1_MODELLED = [(0, 0, 32, 40), (144, 0, 176, 40), (32, 0, 144, 40), (80, 64, 112, 96), (0, 48, 16, 128)]

def seven_house_room2():
    return plants([(0, 34, 16, 64), (0, 98, 16, 128), (176, 34, 192, 64), (176, 98, 192, 128)]) + \
        room_shell(192, 128, 32)

def resort_house_room():
    fl, rug = WOOD_FLOOR, WOOD_FLOOR[1:] + WOOD_RUG
    return chairs(64, 116, rug, post=True) + [
        piece("table", [(81, 65, 111, 96)], 8, leave=rug, solid=True, side=(82, 70, 84, 86)),
        piece("shelf", [(129, 11, 160, 40)], 21, leave=WOOD_WALL + RG_WALL + fl, back=32, side=(130, 25, 132, 38)),
        piece("pillar_w", [(0, 0, 16, 40)], 32, leave=RG_WALL + fl, back=32),
        piece("pillar_e", [(160, 0, 176, 40)], 32, leave=RG_WALL + fl, back=32),
    ] + plants([(0, 68, 16, 96), (16, 68, 32, 96), (0, 100, 16, 128), (16, 100, 32, 128), (144, 68, 160, 96),
                (160, 68, 176, 96), (144, 100, 160, 128), (160, 100, 176, 128)], WOOD_FLOOR[1:]) + \
        room_shell(176, 128, 32)

TT_FLOOR = ("62b4e6", "6a94d5", "7bacde", "8bbdf6", "acd5ff")
TT_WALL = ("7b4a94", "946ab4", "cdacd5", "e6d5f6")
TT_SIDE = (208, 112, 224, 144)


def desk(name, box, high=9, fill=None, cut=(0, 0)):
    x0, v0, x1, v1 = box
    zb, cl, cr = v0 + high, cut[0], cut[1]
    plan = [(x0, zb + cl), (x0 + cl, zb), (x1 - cr, zb), (x1, zb + cr), (x1, v1 + 1), (x0, v1 + 1)]
    return piece(name, [box], high, leave=TT_FLOOR, fill=fill,
                 plan=[pt for i, pt in enumerate(plan) if i not in ((0,) if not cl else ()) + ((3,) if not cr else ())])


def lobby_room():
    fl, wall = TT_FLOOR, TT_WALL
    return [
        piece("statue_w", [(120, 128, 136, 148)], 10, base=9, leave=fl + ("ff8373",), solid=True),
        piece("statue_e", [(168, 128, 184, 148)], 10, base=9, leave=fl + ("ff8373",), solid=True),
        piece("pole", [(245, 130, 251, 164)], 31, base=9, leave=fl + wall + ("ff8373",), solid=True,
              round="lathe", squash=1.0, turn=(12, 2)),
        piece("kiosk", [(128, 155, 143, 178)], 14, leave=fl, solid=True),
        desk("desk_w_end", (16, 135, 32, 175)),
        desk("desk_w", (32, 156, 113, 175)),
        desk("desk_w_arm", (113, 124, 128, 175)),
        desk("desk_w_col", (128, 76, 143, 160), fill="column", cut=(0, 2.5)),
        desk("desk_w_top", (113, 76, 128, 95)),
        desk("desk_e_col", (160, 76, 176, 160), cut=(3.5, 0)),
        desk("desk_e_top", (176, 76, 192, 95)),
        desk("desk_e_arm", (176, 124, 192, 175), fill="column", cut=(0, 1.5)),
        desk("desk_e", (192, 156, 240, 175)),
        desk("desk_e_pole", (240, 140, 256, 175)),
        desk("desk_e_end", (256, 156, 272, 175), cut=(0, 1.5)),
        desk("desk_far_e", (288, 156, 304, 175), cut=(1.5, 0)),
        desk("bench", (272, 160, 287, 175), 6, cut=(0, 1.5)),
        piece("terminal", [(0, 152, 16, 178)], 12, leave=fl, solid=True),
        piece("machine", [(33, 128, 64, 151)], 16, leave=fl + wall, back=144),
        piece("med_box", [(97, 136, 112, 156)], 12, leave=fl + wall, card=True),
        piece("stairs", [(157, 10, 193, 62)], 22, leave=fl + wall, back=32),
        piece("wall_top", [(112, 0, 192, 32)], 32, fill=16, foot=32, side=TT_SIDE),
        piece("wall_w", [(0, 112, 112, 144)], 32, fill=16, foot=144, side=TT_SIDE),
        piece("wall_e", [(192, 112, 304, 144)], 32, fill=16, foot=144, side=TT_SIDE),
        piece("side_w", [], 32, side=TT_SIDE, walls=[((0, 272), (0, 144))]),
        piece("side_e", [], 32, side=TT_SIDE, walls=[((304, 144), (304, 272))]),
        piece("hall_w", [], 32, side=TT_SIDE, walls=[((112, 144), (112, 32))]),
        piece("hall_e", [], 32, side=TT_SIDE, walls=[((192, 32), (192, 144))]),
    ] + plants([(x, 226, x + 16, 256) for x in (0, 32, 64, 224, 256, 288)], fl, 28)


RW = "LAYOUT_FIVE_ISLAND_ROCKET_WAREHOUSE"
RW_SIDE = (304, 0, 320, 32)
RW_SPOTS = dict(floor=(96, 48, 112, 64), glass=(64, 5, 112, 9), wall=(64, 0, 112, 32), pc_top=(96, 130, 112, 138),
                crate_lid=(17, 145, 31, 148), crate_base=(17, 169, 31, 175), lid=(17, 145, 18, 146),
                strap=(22, 145, 23, 146), seam=(17, 152, 18, 153), ink=(16, 144, 17, 145),
                arrow_bg=(33, 146, 34, 147), void=(0, 431, 1, 432), white=(64, 1, 65, 2))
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
                    cells[m] = ["%02x%02x%02x" % p for p in art.cell_image(m).convert("RGB").get_flattened_data()]
                for j in range(16):
                    rows[cy * 16 + j][cx * 16:cx * 16 + 16] = cells[m][j * 16:j * 16 + 16]
        PIXELS[layout] = (art, rows)
    return PIXELS[layout]


def spot(layout, name, spots=RW_SPOTS):
    rows = pixels(layout)[1]
    x0, y0, x1, y1 = spots[name]
    out = []
    for y in range(y0, y1):
        for x in range(x0, x1):
            if rows[y][x] not in out:
                out.append(rows[y][x])
    return tuple(out)


RW_FLOOR = spot(RW, "floor")
RW_TEAL = spot(RW, "glass")
RW_FACE = spot(RW, "wall") + tuple(c for c in spot(RW, "pc_top") if c not in spot(RW, "wall"))
RW_CRATE = spot(RW, "crate_lid") + tuple(c for c in spot(RW, "crate_base") if c not in spot(RW, "crate_lid"))
(RW_LID,), (RW_STRAP,), (RW_SEAM,), (RW_INK,) = (spot(RW, n) for n in ("lid", "strap", "seam", "ink"))
(RW_ARROW_BG,), (RW_VOID,), (RW_WHITE,) = (spot(RW, n) for n in ("arrow_bg", "void", "white"))


def wall_blocks(layout, face, floor, side, tops, white):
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
            if (tx, ty) in top or (ty == 0 and kind[tx, ty] == "F"):
                y0 = ty
                while ty < th and (tx, ty) in top:
                    ty += 1
                f0 = ty
                while ty < th and ty - f0 < 4 and kind[tx, ty] == "F" and (tx, ty) not in top:
                    ty += 1
                foot = H if ty >= th else ty * 8
                start = f0 * 8 if ty > f0 else max(y0 * 8, foot - 32)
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
            if t == cur[-1] + 1:
                cur.append(t)
            else:
                groups.append(cur)
                cur = [t]
        groups.append(cur)
        for g in groups:
            x0, x1 = g[0] * 8, g[-1] * 8 + 8
            out.append(piece("block_%d_%d" % (x0, y0), [(x0, y0, x1, foot)], foot - start, fill=16, foot=foot,
                             side=side))
    return out


def crates(layout):
    art, rows = pixels(layout)
    W, H = art.w * 16, art.h * 16
    seen, out = set(), []
    for y in range(H):
        for x in range(W):
            if (x, y) in seen or rows[y][x] not in RW_CRATE:
                continue
            comp, todo = [], [(x, y)]
            seen.add((x, y))
            while todo:
                px, py = todo.pop()
                comp.append((px, py))
                for nx, ny in ((px + 1, py), (px - 1, py), (px, py + 1), (px, py - 1)):
                    if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and rows[ny][nx] in RW_CRATE:
                        seen.add((nx, ny))
                        todo.append((nx, ny))
            if len(comp) < 60 or not any(rows[py][px] == RW_STRAP for px, py in comp):
                continue
            xs, ys = [p[0] for p in comp], [p[1] for p in comp]
            x0, v0, x1, v1 = min(xs) - 1, min(ys) - 1, max(xs) + 2, max(ys) + 2
            lid = max(py for px, py in comp if rows[py][px] == RW_LID)
            out.append(piece("crate_%d_%d" % (x0, v0), [(x0, v0, x1, v1)], v1 - lid - 1, leave=RW_FLOOR, solid=True))
    return out


def flat_side(box):
    art, rows = pixels(RW)
    x0, v0, x1, v1 = box
    best, area = None, 0
    for x in range(x0, x1 - 1):
        for y in range(v0, v1):
            c = rows[y][x]
            if c in RW_FLOOR + RW_TEAL + (RW_INK, RW_ARROW_BG, RW_VOID) or rows[y][x + 1] != c:
                continue
            h = 0
            while y + h < v1 and rows[y + h][x] == c and rows[y + h][x + 1] == c:
                h += 1
            if h * 2 > area:
                best, area = (x, y, x + 2, y + h), h * 2
    return best


def thing(name, cells, high, to=None, **kw):
    art, rows = pixels(RW)
    cx0, cy0, cx1, cy1 = cells
    pts = [(x, y) for y in range(cy0 * 16, cy1 * 16) for x in range(cx0 * 16, cx1 * 16)
           if rows[y][x] not in RW_FLOOR + RW_TEAL + (RW_SEAM,)]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    box = (min(xs), min(ys), max(xs) + 1, max(ys) + 1)
    kw.setdefault("leave", RW_FLOOR)
    kw.setdefault("side", flat_side(box))
    return piece(name, [box], to - box[1] if to else high, **kw)


def warehouse_room():
    furniture = [
        piece("robot", [(17, 8, 55, 48)], 24, leave=RW_FLOOR + RW_TEAL, solid=True, side=flat_side((17, 8, 55, 48))),
        thing("desk_n1", (7, 1, 9, 3), 0, 32), thing("desk_n2", (9, 1, 11, 3), 0, 32),
        thing("desk_n3", (11, 1, 13, 3), 0, 32),
        thing("desk_c", (4, 3, 6, 5), 12), thing("desk_w", (2, 4, 4, 6), 12),
        thing("desk_s1", (7, 4, 9, 6), 12), thing("desk_s2", (10, 4, 12, 6), 12),
        thing("pc_w", (5, 8, 7, 10), 0, 144, solid=True),
        thing("table", (16, 3, 18, 6), 10, solid=True),
        thing("stool_table", (18, 3, 19, 5), 6, solid=True),
        thing("pc_ne", (22, 1, 24, 3), 0, 32, solid=True),
        thing("stool_ne_w", (24, 3, 25, 5), 6, solid=True),
        thing("desk_ne", (25, 3, 27, 6), 12),
        thing("stool_ne_e", (27, 3, 28, 5), 6, solid=True),
        thing("sofa", (24, 8, 26, 10), 0, 144, solid=True),
        thing("stool_e", (25, 10, 26, 12), 6, solid=True),
        thing("desk_e", (26, 10, 28, 13), 12),
        thing("pc_se", (27, 15, 28, 17), 0, 256, solid=True),
    ]
    shell = plain_room(29, 27, 0, True)[1:]
    for pc in shell:
        pc["side"] = RW_SIDE
    walls = [b for b in wall_blocks(RW, RW_FACE, RW_FLOOR, RW_SIDE, (RW_VOID,), RW_WHITE) if not (b["shape"][0][1] == 0 and 16 <= b["shape"][0][0] < 208)]
    walls.append(piece("block_north", [(16, 0, 208, 32)], 32, fill=16, foot=32, side=RW_SIDE))
    south = pixels(RW)[0].h * 16 - 16
    walls = [dict(b, shape=[b["shape"][0][:3] + (min(b["shape"][0][3], south),)], foot=min(b["foot"], south))
             for b in walls if b["shape"][0][1] < south]
    return furniture + crates(RW) + walls + shell


FOUR = "LAYOUT_FOUR_ISLAND"
FIVE = "LAYOUT_FIVE_ISLAND"
SIX = "LAYOUT_SIX_ISLAND"
SEVEN = "LAYOUT_SEVEN_ISLAND"
WATER_PATH = "LAYOUT_SIX_ISLAND_WATER_PATH"
TANOBY = "LAYOUT_SEVEN_ISLAND_TANOBY_RUINS"


def chamber(name, layout, x, y, floor, copies):
    rect = (x, y, 3, 4)

    def parts():
        stone = Tile(3, 44, 7, 55, top=21)
        lintel = Tile(16, 36, 32, 43, top=28)
        post = Tile(10, 47, 14, 58, top=21)
        return [
            Prism("entry", 2, 46, [(60, 0), (60, 21), (36, 21), (36, 0)],
                  edges={0: Proj(39, 60), 2: stone}, skip=(1, 3), caps=[Band(0, 22, stone, 60)]),
            Prism("crown", 0, 48, [(64, 21), (64, 28), (20, 28), (20, 21)],
                  edges={0: Proj(36, 43), 1: kit.Strip((0, 36), repeat=(0, 8)),
                         2: lintel}, skip=(3,),
                  caps=[Band(21, 29, lintel, 64)]),
            Prism("steps", 16, 32, [(64, 0), (64, 2), (62, 2), (62, 4), (60, 4), (60, 0)],
                  edges={0: Proj(62, 64), 1: Proj(60, 62), 2: Proj(58, 60), 3: Proj(56, 58)},
                  skip=(4, 5), caps=[Band(0, 5, stone, 64)]),
        ] + [Prism("column", a, a + 8, [(64, 0), (64, 21), (60, 21), (60, 0)],
                   edges={0: Proj(43, 64)}, skip=(1, 2, 3), caps=[Band(0, 22, post, 64)]) for a in (8, 32)]

    return dict(name=name, layout=layout, rect=rect, ground=[floor],
                owned=own(rect), repeat_at=[(x, y)] + copies, parts=parts,
                exact=[(0, 8, 48, 43), (2, 43, 46, 60), (8, 60, 40, 64)])


SPECS = [
    chamber("tanoby_monean", TANOBY, 119, 7, 0x349, []),
    chamber("tanoby_chamber", TANOBY, 102, 7, 0x115, [(87, 5), (43, 8), (31, 6), (11, 12), (10, 3)]),
    pokemon_center("four_island_pokemon_center", FOUR, (16, 16, 5, 5), 0x008),
    orange_house("four_island_day_care", FOUR, (11, 10, 4, 4), 0x009),
    purple_house("four_island_house1", FOUR, (24, 11, 5, 4), 0x008),
    purple_house("four_island_loreleis_house", FOUR, (32, 20, 5, 4), 0x009),
    purple_house("four_island_house2", FOUR, (24, 23, 5, 4), 0x008),
    mart("four_island_mart", FOUR, (20, 23, 4, 4), 0x009),
    harbor("four_island_harbor", FOUR, (7, 29, 7, 5), [0x273, 0x115, 0x26b], ("FR_FOUR_ISLAND", 10, 26)),
    purple_house("five_island_house1", FIVE, (11, 3, 5, 4), 0x008),
    harbor("five_island_harbor", FIVE, (9, 15, 7, 5), [0x12b, 0x110, 0x111, 0x115], ("FR_FIVE_ISLAND", 12, 12)),
    pokemon_center("five_island_pokemon_center", FIVE, (16, 2, 5, 5), 0x008),
    dict(purple_house("five_island_house2", FIVE, (21, 6, 5, 4), 0x010), across="LAYOUT_FIVE_ISLAND_MEADOW",
         stop=("FR_FIVE_ISLAND", 22, 10)),
    pokemon_center("six_island_pokemon_center", SIX, (9, 7, 5, 5), 0x0c6),
    mart("six_island_mart", SIX, (18, 8, 4, 4), 0x0c6),
    purple_house("six_island_house", SIX, (15, 14, 5, 4), 0x0c6),
    harbor("six_island_harbor", SIX, (8, 24, 7, 5), [0x273, 0x115, 0x26b], ("FR_SIX_ISLAND", 11, 21)),
    purple_house("six_island_water_path_house1", WATER_PATH, (4, 10, 5, 4), 0x0d4),
    purple_house("six_island_water_path_house2", WATER_PATH, (10, 16, 5, 4), 0x0d5),
    dict(pokemon_center("seven_island_pokemon_center", SEVEN, (10, -1, 5, 5), 0x0c6),
         across="LAYOUT_SEVEN_ISLAND_TRAINER_TOWER"),
    mart("seven_island_mart", SEVEN, (3, 6, 4, 4), 0x0c6),
    purple_house("seven_island_house", SEVEN, (10, 6, 5, 4), 0x0c6),
    harbor("seven_island_harbor", SEVEN, (13, 14, 7, 5), [0x273, 0x115, 0x26b], ("FR_SEVEN_ISLAND", 16, 11)),
    resort_house("five_island_resort_gorgeous_house", "LAYOUT_FIVE_ISLAND_RESORT_GORGEOUS", (38, 5, 5, 4), 0x008),
    warehouse("five_island_rocket_warehouse", "LAYOUT_FIVE_ISLAND_MEADOW", (9, 17, 6, 5), 0x011),
    trainer_tower(),
    room("four_island_day_care_room", "LAYOUT_FOUR_ISLAND_POKEMON_DAY_CARE", (12, 9), [0x287],
         ("MAP_FOUR_ISLAND_POKEMON_DAY_CARE", 4, 6), day_care_room()),
    room("four_island_loreleis_room", "LAYOUT_FOUR_ISLAND_LORELEIS_HOUSE", (11, 9), [0x286],
         ("MAP_FOUR_ISLAND_LORELEIS_HOUSE", 5, 6), loreleis_room()),
    room("five_island_rocket_warehouse_room", RW, (29, 27), [0x281], ("MAP_FIVE_ISLAND_ROCKET_WAREHOUSE", 24, 24),
         warehouse_room()),
    room("trainer_tower_lobby_room", "LAYOUT_TRAINER_TOWER_LOBBY", (19, 17), [0x281],
         ("MAP_TRAINER_TOWER_LOBBY", 9, 14), lobby_room()),
    room("seven_island_house_room1", "LAYOUT_SEVEN_ISLAND_HOUSE_ROOM1", (11, 9), [0x109],
         ("MAP_SEVEN_ISLAND_HOUSE_ROOM1", 5, 6), seven_house_room1(), ROOM1_MODELLED),
    room("seven_island_house_room1_door_open", "LAYOUT_SEVEN_ISLAND_HOUSE_ROOM1_DOOR_OPEN", (11, 9), [0x109],
         ("MAP_SEVEN_ISLAND_HOUSE_ROOM1", 5, 6), seven_house_room1(((32, 48), (112, 144)), (84, 0, 100, 32)), ROOM1_MODELLED),
    room("seven_island_house_room2", "LAYOUT_SEVEN_ISLAND_HOUSE_ROOM2", (12, 9), [0x109],
         ("MAP_SEVEN_ISLAND_HOUSE_ROOM2", 5, 6), seven_house_room2()),
    room("five_island_resort_gorgeous_room", "LAYOUT_FIVE_ISLAND_RESORT_GORGEOUS_HOUSE", (11, 9), [0x109],
         ("MAP_FIVE_ISLAND_RESORT_GORGEOUS_HOUSE", 5, 6), resort_house_room(),
         [(128, 0, 160, 40), (0, 64, 32, 128), (144, 64, 176, 128)]),
    purple_house("seven_island_sevault_canyon_house", "LAYOUT_SEVEN_ISLAND_SEVAULT_CANYON", (13, 58, 5, 4), 0x345),
]
