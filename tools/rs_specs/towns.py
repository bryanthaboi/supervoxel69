from voxel_building_specs_hoenn import *  # noqa: F401,F403

GRASS = 0x001


def contest_hall():
    plan = [(7, 80), (73, 80), (80, 73), (80, 28), (72, 20), (8, 20), (0, 28), (0, 73)]
    return [Frustum("hall", plan, wall_top=36, wall_side=Strip((44, 80), wrap=(8, 24)), band_rise=0,
                    band_side=Strip((44, 56), wrap=(8, 24)),
                    top=Strip((10, 44), repeat=(10, 18), tail=(0, 10)))]


SPECS = [
    {
        "name": "rs_contest_hall",
        "layout": "LAYOUT_SLATEPORT_CITY",
        "rect": (8, 8, 5, 5),
        "anywhere": True,
        "match_rows": (1, 5),
        "ground": [GRASS],
        "parts": contest_hall,
        "exact": [(8, 10, 72, 80), (0, 16, 80, 80)],
    },
    {
        "name": "rs_game_corner",
        "layout": "LAYOUT_MOSSDEEP_CITY",
        "rect": (35, 20, 5, 5),
        "ground": [GRASS, 0x004, 0x119],
        "ground_px": True,
        "parts": lambda: pitched_house(80, (8, 12), (12, 16), (16, 42), (16, 30), (42, 53), 79,
                                       (12, 28), (12, 28), (1, 7)),
        "exact": [(4, 53, 76, 78), (16, 16, 64, 42)],
    },
    {
        "name": "rs_space_center",
        "layout": "LAYOUT_MOSSDEEP_CITY",
        "rect": (60, 6, 9, 8),
        "ground": [GRASS, 0x004, 0x002],
        "parts": lambda: flat_block(144, 125, ((8, 31), (4, 8), (1, 4)), (31, 33), 33),
        "exact": [(0, 8, 144, 125)],
    },
]
