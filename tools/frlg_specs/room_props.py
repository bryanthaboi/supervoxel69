from voxel_building_specs_hoenn import piece


def room(layout, ground, pieces):
    return dict(name="props_" + layout.removeprefix("LAYOUT_").lower(),
                interior=dict(layout=layout, ground=[ground], pieces=pieces))


def prop(name, box, height, **kw):
    return dict(piece(name, [box], height, **kw), alone=True)


def cabin(first):
    floor = ("83b431", "accd31", "5a9c39") if first else ("ffc562", "ffde9c", "eeac41")
    glass = (24, 100, 32, 109) if first else (24, 44, 32, 53)
    table = (8, 85, 32, 128) if first else (0, 37, 48, 64)
    z = 83 if first else 35
    return [
        prop("glass", glass, 5, base=8, solid=True, side="plain", leave=("e6dea4", "c5ac6a")),
        prop("table", table, 8, leave=floor),
        prop("chair", (35, 96, 48, 113) if first else (16, 64, 29, 81), 9, leave=floor, solid=True, side="plain"),
        prop("pillow", (65, z, 79, z + 6), 3, base=6, leave=floor, solid=True),
        prop("bed", (62, z + 6, 82, z + 29), 6, leave=floor, solid=True),
        dict(prop("plant", (80, 20, 96, 48) if first else (0, 100, 16, 128), 26, leave=floor + ("ffffff", "dedee6"),
                  card=True), clear_floor=True),
    ]


WOOD = ("cdb47b", "a48b52", "836229")
OFFICE = [
    prop("book", (33, 58, 47, 68), 2, base=11, solid=True),
    prop("desk", (16, 53, 64, 80), 11, leave=WOOD, side=(18, 56, 30, 68)),
    prop("chair", (32, 26, 48, 46), 14, leave=WOOD + ("ffffff", "ffff62", "8383d5"), solid=True),
    prop("bookcase", (112, 19, 128, 48), 20, solid=True, side="plain"),
    prop("bin", (81, 49, 95, 63), 9, leave=WOOD, solid=True, side="plain"),
    prop("seat_n", (116, 96, 128, 112), 9, leave=WOOD, solid=True, side="plain"),
    prop("seat_s", (116, 112, 128, 128), 9, leave=WOOD, solid=True, side="plain"),
]


def kitchen():
    out = []
    for x in (48, 112, 176):
        out.append(prop("counter_%d" % x, (x, 61, x + 32, 144), 8, leave=WOOD, solid=True, side="plain"))
    for y in (64, 96, 128):
        out.append(prop("bin_%d" % y, (226, y + 1, 238, y + 16), 10, leave=WOOD, solid=True, side="plain"))
    out.append(prop("counter_s", (16, 173, 240, 209), 8, solid=True, side="plain"))
    return out


TRADE = [
    prop("terminal", (77, 67, 115, 104), 16, leave=("7b9cb4", "52738b"), solid=True, side="plain"),
    prop("chair_w", (65, 83, 77, 101), 9, leave=("7b9cb4",), solid=True, side="plain"),
    prop("chair_e", (115, 83, 127, 101), 9, leave=("7b9cb4",), solid=True, side="plain"),
]

RECORD = [
    prop("screen", (178, 86, 190, 102), 11, base=9, solid=True, side="plain", leave=("d5cdf6", "a4a4b4", "f6ffff")),
    prop("desk", (128, 67, 192, 112), 9, solid=True, side="plain"),
] + [prop("terminal_%d_%d" % (x, y), (x, y, x + 16, y + 28), 13, solid=True, side="plain",
          leave=("e6eeff", "d5cdf6")) for x in (112, 192) for y in (52, 84)]


def deck():
    out = []
    for x, y in ((128, 112), (192, 112), (160, 192)):
        out.append(dict(prop("stand_%d" % x, (x, y, x + 16, y + 16), 6, leave=WOOD + ("73738b",),
                        side=(x + 5, y + 3, x + 11, y + 8), solid=True), clear_floor=True))
    for y in (96, 176):
        out.append(prop("chair_%d" % y, (144, y + 1, 160, y + 32), 10, leave=WOOD, side=(148, y + 3, 156, y + 10), solid=True))
    return out


SPECS = [
    room("LAYOUT_SSANNE_DECK", 0x350, deck()),
    room("LAYOUT_SSANNE_ROOM1", 0x31c, cabin(True)),
    room("LAYOUT_SSANNE_ROOM2", 0x324, cabin(False)),
    room("LAYOUT_SSANNE_CAPTAINS_OFFICE", 0x298, OFFICE),
    room("LAYOUT_SSANNE_KITCHEN", 0x299, kitchen()),
    room("LAYOUT_TRADE_CENTER", 0x288, TRADE),
    room("LAYOUT_RECORD_CORNER", 0x344, RECORD),
]
