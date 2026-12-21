local profile = {
  version = 3,

  vox = {
    gen2_cave_entrance = "crystal_cave_entrance",
    gen2_ledge_nw = "crystal_ledge_nw",
    gen2_ledge_n = "crystal_ledge_n",
    gen2_ledge_ne = "crystal_ledge_ne",
    gen2_ledge_w = "crystal_ledge_w",
    gen2_ledge_c = "crystal_ledge_c",
    gen2_ledge_e = "crystal_ledge_e",
    gen2_ledge_sw = "crystal_ledge_sw",
    gen2_ledge_s = "crystal_ledge_s",
    gen2_ledge_se = "crystal_ledge_se",
  },

  heights = {
    ground = 0,
    water = -2,
    void = 0,
    ledge = 6,
    fence = 10,
    sign = 12,
    wall = 16,
    cliff = 32,
    tree = 16,
    roof = 28,
    bed = 7,
    stool = 8,
    counter = 8,
    backrest = 12,
    table = 12,
    desk = 24,
    prop = 16,
    cutout = 16,
    bike = 16,
    planter = 32,
    relief = 3,
    bookcase = 32,
    stair_e = 16,
    stair_w = 16,
    stair_down_e = 16,
    stair_down_w = 16,
    terrace = 16,
    waterfall = 32,
    shell = 32,
    column = 32,
  },

  collision = {
    [18] = "cylinder",
    [21] = "cylinder",
    [24] = "grass",
    [51] = "cliff",
    [113] = "wall",
    [123] = "wall",
    [144] = "counter",
    [145] = "bookcase",
    [147] = "console",
    [148] = "console",
    [150] = "bookcase",
    [151] = "console",
    [159] = "cylinder",
    [160] = "ledge",
    [161] = "ledge",
    [162] = "ledge",
    [163] = "ledge",
    [164] = "ledge",
    [165] = "ledge",
    [166] = "ledge",
    [167] = "ledge",
  },

  tilesets = {

    OVERWORLD = {
      ledge = { 13, 29, 39, 54, 55 },
      cylinder = { 42, 43, 58, 59, 64, 65, 80, 81 },
      signpost = { 70, 71, 86, 87 },
      post = { 14, 85 },
      cylinder_vox = {
        [42] = "pole_stone",
      },
      fence_vox = {
        vertical = "poles_wood_horizontal",
        horizontal = "poles_wood_vertical",
        horizontal_tiles = { 57 },
      },
      wall = { 2, 36, 52 },
      when_above = {
        [52] = {
          { above = { 2, 36,
                      13, 29, 39, 54, 55, 57,
                      44, 45, 60 }, class = "ledge" },
        },
      },

      prop = { 45, 46, 61, 62 },
      prop_ground = { [45] = 44, [46] = 44, [61] = 44, [62] = 44 },
    },

    GYM = {
      wallDepth = 4,
      faceOnly = { [32] = 57, [33] = 57, [48] = 57, [49] = 57, [69] = 0, [70] = 0 },
      wall = {
        5, 13, 14, 15, 16, 29, 30, 32, 33, 34, 35, 36, 37, 38, 39, 41,
        42, 48, 49, 50, 51, 53, 62, 66, 68, 69, 70, 71, 84, 86, 87 },
      ground = { 4, 6, 22 },
      cylinder = { 7, 8, 23, 24, 44, 45, 46, 47 },
      can = { 11, 12, 27, 28 },
      can_cap = 9,
      can_base = 4,
      can_height = 9,
      can_well = 5,
      can_taper = 4,
      heights = { can = 9 },
      prop = { 2, 18, 19, 56, 64, 65, 80, 81 },
      counter = { 88, 89, 90 },
      billboard = { 54, 55, 85, 91, 92, 93, 94, 95 },
      prop_ground = { [2] = 17, [56] = 17, [18] = 17, [19] = 17,
                      [11] = 17, [12] = 17, [27] = 17, [28] = 17,
                      [64] = 43, [65] = 43, [80] = 43, [81] = 43 },
    },

    CAVERN = {
      wallEdge = "ledge", wallDepth = 4, wallBaseBlock = 0x7d,
      signpost = { 14, 15, 30, 31 },
      cliff = { 2, 3, 18, 19,
                12, 13, 28, 29,
                6, 39, 36, 1 },
      ledge = { 5, 41,
                21, 22,
                16, 17,
                49, 23,
                4, 7, 40,
                37, 38 },
      heights = { ledge = 16 },
      ground = { 32, 33, 42,
                 20,
                 47, 34 },
      ladder = { 10, 11, 26, 27, 8, 9, 24, 25 },
      relief = { 43, 44, 45, 46 },
    },

    FOREST = {
      ledge = { 46 },
      canopy = { 4 },
      cylinder = { 5, 6, 7, 21, 22, 23, 35, 36, 37, 38, 39, 53, 54 },
      stump = { 2, 3, 18, 19 },
      stump_cap = 7,
      ground = { 0 },
      signpost = { 33, 34, 49, 50 },
    },

    DOJO = {
      faceOnly = { [52] = 57, [67] = 57, [82] = 57, [83] = 57 },
      wallVoid = 15,
      wall = { 5, 15, 16, 36, 37, 38, 39, 52, 53, 62, 66, 67, 82, 83 },
      bookcase = { 13, 14, 29, 30 },
      table = { 41, 42, 57, 59, 78, 79 },
      can = { 11, 12, 27, 28 },
      can_ground = { 17, 17, 17, 17 },
      heights = { table = 6, can = 9 },
    },

    BEACH_HOUSE = {
      wall = { 0, 6, 7, 22, 23 },
      faceOnly = { [6] = 0, [7] = 0, [22] = 0, [23] = 0 },
      ground = { 1, 4, 17, 20 },
    },

    REDS_HOUSE_2 = {
      faceOnly = { [36] = 0, [37] = 0, [52] = 0, [53] = 0 },
      wall = { 0, 36, 37, 52, 53 },
      bed = { 45, 46, 47, 61, 62, 63 },
      stool = { 2, 3, 18, 19 },
      table = { 38, 39, 41, 42, 43, 44, 50, 51, 58, 59, 60, 66, 67 },
      billboard = { 6, 7, 22, 23, 32, 33, 64, 65 },
      prop = { 8, 9, 24, 25, 68, 69, 70, 71 },
      cutout = { 40, 54, 55, 56, 57 },
      relief = { 14, 15, 30, 31 },
      stair_down_w = { 10, 11, 26, 27 },
    },

    REDS_HOUSE_1 = {
      heights = { stool = 5, table = 6 },
      faceOnly = { [36] = 0, [37] = 0, [52] = 0, [53] = 0 },
      wall = { 0, 36, 37, 52, 53 },
      stool = { 2, 3, 18, 19 },
      table = { 38, 39, 41, 42, 43, 44, 58, 59, 60 },
      desk = { 34, 35, 48, 49, 50, 51 },
      billboard = { 6, 7, 22, 23 },
      cutout = { 40, 54, 55, 56, 57 },
      stair_e = { 12, 13, 28, 29 },
      ground = { 4, 20 },
    },

    HOUSE = {
      faceOnly = { [36] = 0, [52] = 0, [45] = 0, [46] = 0, [61] = 0, [62] = 0,
        [63] = 0, [72] = 0, [73] = 0, [75] = 0, [88] = 0, [89] = 0, [90] = 0, [91] = 0 },
      heights = { stool = 5, table = 6 },
      wall = { 0, 36, 45, 46, 52, 61, 62, 63, 72, 73, 75, 88, 89, 90, 91 },
      stool = { 2, 3, 18, 19 },
      table = { 38, 39, 41, 47, 54, 57, 58, 59, 60, 80, 81, 82, 83 },
      desk = { 14, 15, 30, 31, 48, 49 },
      prop = { 8, 9, 10, 11, 24, 25, 26, 27 },
      cutout = { 70, 71, 86, 87 },
      ground = { 4, 20 },
    },

    POKECENTER = {
      wallKeep = { [16] = true, [41] = true, [4] = true, [5] = true, [20] = true, [21] = true },
      wallBehind = { { w = 4, h = 2, tiles = { 40, 58, 59, 40, 40, 74, 75, 40 }, tile = 40 } },
      counterCap = { [8] = 61, [10] = 61, [56] = 61 },
      when_above = {
        [90] = { { above = { 76 }, class = "wall" } },
        [91] = { { above = { 77 }, class = "wall" } },
      },
      faceOnly = { [2] = 40, [3] = 40, [18] = 40, [19] = 40, [76] = 40, [77] = 40 },
      wall = { 2, 3, 4, 5, 6, 16, 18, 19, 20, 21, 22, 40, 41, 76, 77, 92, 93, 94, 95 },
      counter = { 8, 10, 24, 25, 56, 90, 91,
                  37, 39, 43, 53 },
      backrest = { 36, 38, 42, 52 },
      billboard = { 58, 59, 66, 70, 74, 75, 82, 86 },
      prop = { 7, 13, 72, 73,
               32, 33, 34, 35, 48, 49, 50, 51 },
      table = { 9, 88 },
      prop_bg = { { tiles = { 32, 33, 34, 35, 48, 49, 50, 51 },
                    shades = { "light", "white" } } },
      figures = {
        {
          w = 3,
          tiles = { 36, 37, 57, 52, 53, 60 },
          under = { 38, 39, 54, 38, 39, 26 },
          pixels = {
            "..........XXXXX.........",
            "........XXXXXXXX........",
            ".......XXXXXXXXXX.......",
            "......XXXXXXXXXXXX......",
            "......XXXXXXXXXXXX......",
            "......XXXXXXXXXXX.......",
            "......XXXXXXXXXXX.......",
            "......XXXXXXXXXXX.......",
            "........XXXXXXXXX.......",
            "........XXXXXXXX........",
            "........XXXXXXXX........",
            "........XXXXXXXX........",
            "........XXXXXXXXX.......",
            ".........XXXXXXXXX......",
            "...........XXXXXX.......",
            "..............XX........",
          },
        },
      },
    },

    MART = {
      counterCap = { [8] = 61, [10] = 61, [56] = 61 },
      faceOnly = { [2] = 40, [3] = 40, [18] = 40, [19] = 40, [76] = 40, [77] = 40 },
      wall = { 2, 3, 4, 5, 18, 19, 20, 21, 76, 77, 92, 93, 94, 95 },
      bookcase = { 23, 29, 40, 44, 45, 46, 47, 62, 63, 78, 79,
                   90, 91,
                   64, 65, 67, 68, 69, 71, 80, 81, 83, 84, 85, 87 },
      when_above = {
        [40] = { { above = { 40, 80, 81, 83, 90, 91 }, class = "wall" } },
        [76] = { { above = { 78 }, class = "bookcase" } },
        [77] = { { above = { 79 }, class = "bookcase" } },
        [90] = { { above = { 17, 76 }, class = "wall" } },
        [91] = { { above = { 27, 77 }, class = "wall" } },
      },
      when_below = {
        [40] = { { below = { 40 }, class = "wall" } },
        [16] = { { below = { 16, 4 }, class = "wall" } },
        [41] = { { below = { 41, 5 }, class = "wall" } },
      },
      counter = { 8, 10, 14, 15, 16, 24, 25, 30, 31, 41, 56, 89 },
      prop = { 32, 33, 34, 35, 48, 49, 50, 51 },
      prop_bg = { { tiles = { 32, 33, 34, 35, 48, 49, 50, 51 },
                    shades = { "light", "white" } } },
      figures = {
        {
          w = 2,
          depth = 12,
          thin = { rows = 4, depth = 2 },
          flat = { x = { 2, 8 }, rows = { 4, 11 } },
          tiles = { 14, 15, 30, 31 },
          under = { 16, 41 },
          pixels = {
            ".........XX.....",
            "........XXXX....",
            "........XXXXX...",
            "........XXXXXX..",
            "...XXXXXXXXXXX..",
            "..XXXXXXXXXXXX..",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
            "..XXXXXXXXXXX...",
          },
        },
      },
    },

    GATE = {
      wallDepth = 4,
      counterCap = { [7] = 23, [8] = 24, [9] = 58 },
      faceOnly = { [32] = 58, [33] = 58, [50] = 58, [51] = 58 },
      wall = { 0, 32, 33, 41, 43, 45, 50, 51, 58, 61, 62, 72, 74 },
      counter = { 7, 8, 9, 23, 24 },
      when_above = {
        [50] = { { above = { 7, 9, 23, 30 }, class = "counter" } },
        [51] = { { above = { 8, 9, 24, 31 }, class = "counter" } },
      },
      desk = { 34, 35 },
      billboard = { 2, 3, 18, 19, 36, 52, 57 },
      prop = { 5, 6, 14, 15, 21, 22, 30, 31, 37, 38, 53, 54 },
      ground = { 4, 20 },
      stair_e = { 12, 13, 28, 29 },
      stair_down_w = { 10, 11, 26, 27 },
    },

    FOREST_GATE = {
      wall = { 41, 43, 72, 74 },
      counter = { 7, 8, 23, 24, 50, 51 },
      prop = { 5, 6, 21, 22, 37, 38, 53, 54 },
      ground = { 4, 20 },
    },

    LOBBY = {
      wallDepth = 4,
      prop_ground = {
        [9] = 55, [39] = { 55, 69 }, [25] = 69,
        [54] = { [3] = 69 }, [55] = { 55, 69, 69, 55 }, [57] = { [4] = 55 },
        [70] = 55, [90] = { 55, 69, 69, 55 }, [71] = 69,
        [85] = 69, [86] = 55, [87] = 69,
      },
      wallExtra = { GAME_CORNER_PRIZE_ROOM = { [55] = true, [10] = true, [11] = true } },
      counterCap = { [38] = 54, [39] = 55, [41] = 57 },
      faceOnly = { [62] = 1, [63] = 1, [72] = 1, [73] = 1, [88] = 1, [89] = 1 },
      when_below = {
        [46] = { { below = { 21 }, class = "counter" } },
        [47] = { { below = { 49 }, class = "counter" } },
      },
      figures = {
        {
          w = 2, depth = 2,
          tiles = { 54, 57, 46, 47 }, under = { 54, 57, 55, 57 },
          pixels = {
            "................", "................", "................", "................",
            "................", "................", "................", "................",
            "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX",
            "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX",
          },
        },
      },
      ground = { 4, 20 },
      wall = {
        1, 2, 3, 6, 18, 19, 22, 33, 46, 47, 62, 63, 68, 70, 71, 72, 73,
        75, 76, 77, 78, 79, 84, 88, 89, 91, 92, 93 },
      billboard = { 14, 15, 30, 31 },
      counter = { 9, 21, 25, 36, 37, 38, 39, 41, 48, 49, 52, 53, 54, 57, 85, 86, 87 },
      bookcase = {
        34, 35, 42, 43, 44, 45, 50, 51, 58, 59, 60, 61, 64, 65, 66, 67,
        80, 81, 82, 83 },
      stool = { 7, 8, 23, 24 },
    },

    MUSEUM = {
      counterCap = { [8] = 24, [9] = 58 },
      faceOnly = { [78] = 72, [79] = 72 },
      ground = { 4, 20 },
      wall = { 72, 74, 78, 79 },
      counter = { 7, 8, 9, 23, 24 },
      when_above = {
        [50] = { { above = { 9, 23 }, class = "counter" } },
        [51] = { { above = { 8, 9, 24 }, class = "counter" } },
      },
      when_below = {
        [7] = { { below = { 34 }, class = "bookcase" } },
        [8] = { { below = { 35 }, class = "bookcase" } },
      },
      bookcase = {
        25, 34, 35, 39, 40, 44, 46, 48, 49, 50, 51, 58, 60,
        63, 64, 65, 66, 67, 68, 69, 70, 71, 80, 81, 82, 83, 84, 85, 86,
        87, 88, 89, 90, 91 },
      stool = { 2, 3, 18, 19 },
      prop = { 5, 6, 21, 22, 37, 38, 53, 54 },
      billboard = { 76, 77, 92, 93 },
      stair_e = { 12, 13, 28, 29 },
      stair_down_w = { 10, 11, 26, 27 },
    },

    LAB = {
      faceOnly = { [16] = 34, [17] = 34, [32] = 34, [33] = 34, [24] = 34, [25] = 34 },
      wall = {
        16, 17, 24, 25, 28, 29, 32, 33, 34, 35, 36, 37, 42, 43, 48, 49,
        71, 87, 88, 89 },
      bookcase = { 10, 11, 26, 27, 40, 41, 59, 64, 65, 66, 69, 70, 74, 75, 85, 86, 90, 91 },
      table = { 2, 3, 4, 5, 18, 19, 20, 21, 58, 72, 73, 80, 81, 82, 83, 84 },
      stool = { 6, 7, 14, 15, 22, 23, 30, 31 },
      prop = { 44, 45, 46, 47, 60, 61, 62, 63 },
      cylinder = { 50, 51, 67, 68 },
    },

    MANSION = {
      wall = {
        6, 7, 15, 22, 23, 30, 31, 33, 42, 43, 48, 49, 72, 73, 74, 75,
        76, 77, 78, 79, 80, 88, 89, 90, 91, 92, 93 },
      bookcase = { 21, 34, 35, 40, 45, 46, 47, 50, 51, 56, 61, 62, 63, 87 },
      table = { 36, 37, 38, 39, 41, 52, 53, 54, 55, 57, 58, 59, 60, 64, 65, 66, 67 },
      stool = { 2, 3, 18, 19 },
      prop = { 8, 9, 24, 25, 68, 69, 70, 71 },
      ground = { 4, 20 },
    },

    INTERIOR = {
      faceOnly = { [19] = 16, [20] = 16, [35] = 16, [36] = 16 },
      wall = {
        16, 19, 20, 32, 35, 36, 37, 38, 45, 46, 48, 49, 50, 51, 52, 53,
        54, 68, 87, 88, 89, 90, 93, 94 },
      bookcase = { 7, 8, 9, 10, 23, 24, 25, 26, 39, 40, 41, 42, 55, 56, 57, 58 },
      bookcase_relief = false,
      counter = { 17, 18, 33, 34, 63, 64, 72, 73, 74, 75, 76, 77, 78, 81, 91, 92 },
      figures = {
        {
          w = 2, depth = 10, thin = { rows = 16, depth = 4 },
          tiles = { 17, 18, 33, 34, 91, 92 }, under = { 64, 64, 64, 64, 64, 64 },
          pixels = {
            ".......XX.......", "..XX.XXXXXX.XX..", ".XXXXXXXXXXXXXX.", "..XXXXXXXXXXXX..",
            "...XXXXXXXXXX...", "..XXXXXXXXXXXX..", ".XXXXXXXXXXXXXX.", "XXXXXXXXXXXXXXXX",
            "XXXXXXXXXXXXXXXX", ".XXXXXXXXXXXXXX.", "..XXXXXXXXXXXX..", ".XXXXXXXXXXXXXX.",
            "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "...XXXXXXXXXX...",
            "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX",
            "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX",
          },
        },
      },
      table = { 11, 12, 13, 14, 27, 28, 29, 30 },
      heights = { table = 8, stool = 5 },
      stool = { 43, 44, 59, 60, 61, 62 },
      ground = { 1, 2, 31, 79, 82 },
    },

    CLUB = {
      faceOnly = { [1] = 6, [2] = 6, [3] = 6, [17] = 6, [18] = 6, [19] = 6,
        [48] = 6, [49] = 6, [50] = 6, [51] = 6, [63] = 6, [66] = 6, [67] = 6, [68] = 6, [69] = 6, [70] = 6 },
      wall = { 1, 2, 3, 6, 17, 18, 19, 48, 49, 50, 51, 52, 63, 66, 67, 68, 69, 70 },
      counter = { 5, 7, 8, 16, 23, 24, 54, 71, 72, 73, 74 },
      desk = { 55, 56, 57, 58, 59, 60, 61, 62, 64, 65 },
      stool = { 38, 39, 42, 43 },
      bike = { 9, 11, 12, 14, 27, 28 },
      billboard = { 13, 21, 22, 29 },
      ground = { 30 },
      mounted = {
        {
          w = 3,
          depth = 2,
          tiles = { 1, 2, 3, 17, 18, 19 },
          under = { 6 },
          pixels = {
            ".........XXX............",
            "..XXXXX.XXXX............",
            "..XXXXXXXXXX............",
            "..XXXXXXXXXX............",
            "..XXXXXXXXXXXXX.........",
            "..XXXXXXXXXXXXXX........",
            "..XXXXXXXXXXXXXX........",
            "..XXXXXXXXXXXXXX..XXX...",
            ".XXXXXXXXXXXXXXXXXXXXXX.",
            "XXXXXXXXX..XXXXXXXXXXXXX",
            "XXXXXXXXX.XXXXXXXXXXXXXX",
            "XXXXXXXXX.XXXXXXXXXXXXXX",
            "XXXXXXXXX.XXXXXXXXXXXXXX",
            "XXXXXXXXX..XXX..XXXXXXXX",
            ".XXXXXXX....X...XXXXXXX.",
            "...XXX.....XXX....XXX...",
          },
        },
      },
    },

    SHIP = {
      faceOnly = { [2] = 16, [3] = 16 },
      wall = {
        2, 3, 5, 6, 14, 15, 16, 17, 18, 19, 21, 22, 30, 31, 32, 33, 34,
        37, 38, 45, 46, 47, 48, 49, 50, 51, 61, 62, 63, 84, 85 },
      table = { 9, 10, 11, 12, 25, 26, 28, 44, 53, 59, 60, 64, 65, 68, 69, 80, 81 },
      bed = { 70, 71, 86, 87 },
      stool = { 7, 8, 23, 24, 66, 67 },
      bookcase = { 43, 54 },
      can = { 72, 73, 88, 89 },
      can_cap = 9,
      can_base = 4,
      can_height = 9,
      can_well = 5,
      can_taper = 4,
      heights = { can = 9 },
      stair_e = { 41, 42, 57, 58 },
      stair_down_w = { 39, 40, 55, 56 },
    },

    SHIP_PORT = {
      roof = {
        0, 2, 3, 4, 5, 6, 7, 9, 11, 12, 13, 14, 15, 16, 17, 18, 19, 21,
        22, 23, 24, 25, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39,
        40, 41, 44, 45, 46, 47, 48, 51, 52, 53, 54, 55, 56, 57, 61, 62,
        64, 65, 66, 67, 68, 69, 77, 78, 79, 81, 82, 83, 85, 90, 91, 93 },
      wall = { 1, 49, 80, 86, 87 },
      billboard = { 60, 72, 73, 74, 75, 76, 88, 89 },
    },

    FACILITY = {
      wallKeep = { [13] = true, [14] = true, [74] = true, [75] = true, [76] = true, [77] = true },
      faceOnly = { [9] = 53, [10] = 53, [13] = 29, [14] = 30, [25] = 53, [26] = 53 },
      when_below = {
        [13] = { { below = { 13, 29 }, class = "counter" } },
        [14] = { { below = { 14, 30 }, class = "counter" } },
      },
      wall = {
        8, 9, 10, 13, 14, 24, 25, 26, 36, 37, 42, 43, 44, 45, 46, 58, 59, 60,
        64, 65, 74, 75, 76, 77, 80, 81, 86, 87, 88, 89 },

      bookcase = { 40, 41, 56, 57 },

      counter = { 2, 18, 29, 30, 53, 68, 69 },

      prop = { 5, 6, 7, 15, 21, 22, 23, 31, 39, 47, 55, 61, 62, 63 },

      stair_e = { 3, 4, 19, 52, 67, 78, 90, 91 },
      stair_down_e = { 11, 12, 27, 28 },

      cylinder = { 38, 54, 83, 84 },

      ground = { 20 },

    },

    CEMETERY = {
      faceOnly = { [9] = 53, [10] = 53, [25] = 53, [26] = 53 },
      wallVoid = 17, wallDepth = 20,
      void = { 17 },
      wall = { 9, 10, 25, 26, 32, 48 },
      counter = { 2, 18, 29, 30 },
      post = { 5, 6, 21, 22 },
      stair_e = { 3, 4, 19, 20 },
      stair_down_e = { 11, 12, 27, 28 },
      prop = { 39, 47, 55, 61, 62, 63 },
    },

    UNDERGROUND = {
      wall = { 6, 9,
               2,
               22, 23 },
      stair_e = { 3, 4, 19, 20 },
    },

    PLATEAU = {
      cliff = { 3, 13, 32, 33, 46, 47 },
      bookcase = { 5, 6, 14, 15 },
      when_below = {
        [13] = { { below = { 15 }, class = "bookcase" } },
        [21] = { { below = { 5 }, class = "bookcase" } },
        [22] = { { below = { 6 }, class = "bookcase" } },
      },
      when_above = {
        [21] = { { above = { 5 }, class = "bookcase" } },
        [22] = { { above = { 6 }, class = "bookcase" } },
        [48] = { { above = { 5 }, class = "bookcase" } },
        [49] = { { above = { 6 }, class = "bookcase" } },
      },
      bookcase_backfill = "above",
      bookcase_relief = false,
      wall = { 21, 22, 48, 49 },
      prop = { 16, 18, 37, 38, 40, 41 },
      cylinder = { 7, 8, 23, 24, 29, 34, 42, 43 },
      signpost = { 9, 10, 25, 26 },
      roof = { 61, 62, 64, 65, 68 },
      prop_ground = { [16] = 35, [18] = 35, [40] = 35, [41] = 35,
                      [37] = 35, [38] = 35 },
    },


    TILESET_JOHTO = {
      cylinder = { 30, 31, 46, 47, 62, 63 },
      fence = { 74 },
      prop_ground = { [74] = 6, [89] = 6, [90] = 6 },
      flower = { 3 },
      ground = { 5, 6 },
      heights = {
        fence = 16,
      },
      ledge = { 43, 44, 45, 59, 60, 61, 75, 76, 77 },
      walk_flat = { 60 },
      when_beside = {
        [43] = { { beside = { 20, 88 }, class = "water" } },
        [44] = { { beside = { 20, 88 }, class = "water" } },
        [45] = { { beside = { 20, 88 }, class = "water" } },
        [59] = { { beside = { 20, 88 }, class = "water" } },
        [60] = { { beside = { 20, 88 }, class = "water" } },
        [61] = { { beside = { 20, 88 }, class = "water" } },
        [75] = { { beside = { 20, 88 }, class = "water" } },
        [76] = { { beside = { 20, 88 }, class = "water" } },
        [77] = { { beside = { 20, 88 }, class = "water" } },
      },
      post = { 89, 90 },
      prop_bg = {
        {
          shades = { "white" },
          tiles = { 78, 79, 94, 95 },
        },
      },
      rail_face = { 89, 90 },
      signpost = { 78, 79, 94, 95 },
      water = { 20, 88 },
    },

    TILESET_JOHTO_MODERN = {
      cylinder = { 30, 31, 62, 63 },
      prop_ground = { [74] = 6, [89] = 6, [90] = 6 },
      flower = { 3 },
      ground = { 5, 6 },
      ledge = { 43, 44, 45, 59, 60, 61, 75, 76, 77 },
      walk_flat = { 60 },
      when_beside = {
        [43] = { { beside = { 20, 88 }, class = "water" } },
        [44] = { { beside = { 20, 88 }, class = "water" } },
        [45] = { { beside = { 20, 88 }, class = "water" } },
        [59] = { { beside = { 20, 88 }, class = "water" } },
        [60] = { { beside = { 20, 88 }, class = "water" } },
        [61] = { { beside = { 20, 88 }, class = "water" } },
        [75] = { { beside = { 20, 88 }, class = "water" } },
        [76] = { { beside = { 20, 88 }, class = "water" } },
        [77] = { { beside = { 20, 88 }, class = "water" } },
      },
      post = { 74, 89, 90 },
      prop_bg = {
        {
          shades = { "white" },
          tiles = { 78, 79, 94, 95 },
        },
      },
      signpost = { 78, 79, 94, 95 },
      water = { 20, 88 },
    },

    TILESET_CAVE = {
      wallEdge = "cliff", wallDepth = 12, wallBaseBlock = 9, wallKeep = { [26] = true, [27] = true },
      cliff = { 5, 7, 10, 11, 16, 21, 23, 26, 27, 37, 38, 39 },
      cylinder = { 12, 13, 28, 29 },
      ground = { 1 },
      heights = {
        cliff = 16,
        terrace = 16,
      },
      hop_lips = true,
      terrace = { 22, 36 },
      water = { 20 },
      waterfall = { 64 },
      when_above = {
        [54] = {
          {
            above = { 22, 36, 54 },
            class = "terrace",
          },
        },
        [55] = {
          {
            above = { 22, 36, 55 },
            class = "terrace",
          },
        },
      },
    },

    TILESET_ELITE_FOUR_ROOM = {
      wall = { 7, 8, 16, 23, 24, 37, 38, 39, 42, 43, 53, 54, 55, 58, 59, 62, 63, 72, 73, 74, 75 },
      wallDepth = 6, wallKeep = { [57] = true },
      stair_down_e = { 64, 65, 66, 67 },
      stair_w = { 44, 45, 60, 61 },
      billboard = { 32, 33, 34, 35, 48, 49, 50, 51 },
      ground = { 1, 2, 14, 17, 30, 31, 36, 56, 57, 80, 90, 91, 92, 93 },
      when_above = { [57] = { { above = { 57 }, class = "wall" } } },
      when_below = { [57] = { { below = { 57 }, class = "wall" } } },
      prop = { 78, 79, 85, 86, 87, 88, 94, 95 },
      prop_ground = { [78] = 1, [79] = 1, [94] = 1, [95] = 1 },
      prop_bg = {
        {
          shades = { "none" },
          tiles = { 32, 33, 34, 35, 48, 49, 50, 51 },
        },
      },
      void = { 0 },
    },

    TILESET_FOREST = {
      canopy = { 12 },
      cylinder = { 13, 14, 15, 28, 29, 30, 31, 44, 45, 46, 47, 60, 61, 62, 63 },
      flower = { 3 },
      ground = { 5 },
      water = { 20 },
    },

    TILESET_HOUSE = {
      wall = { 36, 44, 45, 46, 52, 61, 62, 68, 69, 74 },
      faceOnly = { [36] = 0, [44] = 0, [45] = 0, [46] = 0, [52] = 0, [61] = 0, [62] = 0, [68] = 0, [69] = 0, [74] = 0 },
      stair_down_w = { 76, 77, 92, 93 },
      console = { 6, 7, 12, 13 },
      heights = {
        stool = 5,
        table = 6,
      },
      planter = { 8, 9, 10, 11, 24, 25, 26, 27 },
      planter_spray = false,
      stool = { 2, 3, 18, 19 },
      table = { 5, 21, 38, 39, 41, 47, 50, 51, 54, 57, 58, 59, 60 },
      when_above = {
        [59] = {
          {
            above = { 14, 15 },
            class = "bookcase",
          },
        },
        [60] = {
          {
            above = { 14, 15 },
            class = "bookcase",
          },
        },
      },
    },

    TILESET_KANTO = {
      cylinder = { 42, 43, 58, 59, 64, 65, 80, 81 },
      cylinder_vox = { [42] = "pole_stone" },
      flower = { 3, 4 },
      ground = { 16, 35, 44, 48, 57 },
      walk_flat = { 75 },
      ledge = { 13, 55 },
      prop = { 45, 46, 61, 62 },
      prop_ground = { [45] = 44, [46] = 44, [61] = 44, [62] = 44,
                      [14] = 57, [85] = 57 },
      post = { 14, 85 },
      signpost = { 70, 71, 86, 87 },
      terrace = { 17, 2, 18, 19, 30, 36, 39, 52, 53, 54 },
      water = { 20, 49, 51, 84 },
    },

    TILESET_LAB = {
      ground = { 55 },
      prop_ground = {
        [138] = 138, [157] = 138, [158] = 138,
        [176] = 176, [177] = 177, [178] = 178, [179] = 179,
        [192] = 192, [193] = 184, [194] = 184, [195] = 195,
        [208] = 208, [209] = 184, [210] = 184, [211] = 211,
        [180] = 180, [181] = 181, [182] = 182, [183] = 183,
      },
      wall = { 8, 9, 24, 25, 32, 33, 34, 35, 45, 46, 47, 48, 49, 50, 51, 61, 62, 63 },
      faceOnly = { [8] = 1, [9] = 1, [24] = 17, [25] = 17, [32] = 1, [33] = 1,
                   [34] = 1, [35] = 1, [48] = 17, [49] = 17, [50] = 17, [51] = 17,
                   [45] = 52, [46] = 52, [47] = 52, [61] = 52, [62] = 52, [63] = 52 },
      can = { 14, 15, 30, 31 },
      can_ground = { 16, 16, 16, 16 },
      can_height = 10, can_well = 4,
      console = { 10, 11, 12, 13, 26, 27, 28, 29, 66, 67, 68, 69, 70, 71, 73, 82, 83, 84, 85, 86, 87, 88, 89 },
      heights = {
        table = 6,
      },
      table = { 5, 6, 7, 21, 22, 23 },
    },

    TILESET_LIGHTHOUSE = {
      wallEdge = "wall", wallDepth = 8,
      wall = { 2, 3, 16, 18 },
      when_below = { [17] = { { below = { 2, 3, 16 }, class = "wall" } } },
      faceOnly = { [2] = 16, [3] = 16 },
      stair_down_w = { 39, 40, 55, 56 },
      stair_e = { 41, 42, 57, 58 },
      prop_ground = {},
      bed = { 70, 71, 86, 87, 99, 100, 101, 102 },
      ground = { 4, 13, 29, 35, 46, 47 },
      can = { 72, 73, 88, 89 },
      can_ground = { 13, 29, 29, 13 },
      can_height = 10, can_well = 4,
      stool = { 7, 8, 23, 24 },
      table = { 9, 10, 11, 12, 20, 25, 26, 28, 44, 53, 64, 65, 80, 81, 96, 97, 98 },
    },

    TILESET_MART = {
      ground = { 145 },
      prop_ground = { [129] = 145, [130] = 145, [144] = 145, [146] = 145,
                      [153] = 145, [154] = 145, [169] = 145, [170] = 145,
                      [150] = 150, [160] = 150, [161] = 150, [162] = 150 },
      wall = { 14, 15, 28, 29, 44, 45, 60, 61 },
      faceOnly = { [14] = 59, [15] = 59, [28] = 59, [29] = 59,
                   [44] = 59, [45] = 59, [60] = 59, [61] = 59 },
      stair_down_n = { 2, 3, 18, 19, 135, 136, 151, 152 },
      stair_n = { 4, 5, 20, 21 },
      bookcase = { 12, 13, 38, 39, 40, 41, 43, 54, 55, 56, 57, 64, 65, 66, 69, 80, 81, 82, 86, 87 },
    },

    TILESET_PARK = {
      signpost = { 69, 70, 85, 86 },
      can = { 90, 91, 19, 95, 130 },
      can_ground = { 0, 22, 6, 0 },
      can_height = 10, can_well = 4,
      fence = { 5, 27, 43, 67, 83 },
      prop_ground = { [5] = 1, [27] = 1, [43] = 1, [67] = 1, [83] = 1 },
      walk_flat = { 43 },
      canopy = { 12 },
      cylinder = { 13, 14, 15, 28, 29, 30, 31, 44, 45, 46, 47, 60, 61, 62, 63 },
      grass = { 58, 59, 74, 75 },
      ground = { 1 },
      water = { 20, 21 },
    },

    TILESET_PLAYERS_HOUSE = {
      wall = { 17 },
      stair_down_n = { 78, 79, 94, 95 },
      stair_n = { 76, 77, 92, 93 },
      bookcase = { 10, 11, 24, 25, 26, 27, 42, 43, 67, 69, 80, 81, 82, 83 },
      heights = {
        stool = 5,
        table = 6,
      },
      stool = { 2, 3, 18, 19 },
      table = { 21, 34, 35, 36, 37, 50, 51, 52, 53 },
    },

    TILESET_PLAYERS_ROOM = {
      wallBehind = { { w = 2, h = 2, tiles = { 2, 2, 59, 60 }, tile = 2 } },
      stair_down_n = { 64, 65, 80, 81 },
      wall = { 68, 69, 84, 85, 78, 79, 94, 95, 14, 15, 30, 31, 46, 47, 62, 63 },
      faceOnly = { [68] = 2, [69] = 2, [84] = 2, [85] = 2, [78] = 2, [79] = 2, [94] = 2, [95] = 2,
        [14] = 2, [15] = 2, [30] = 2, [31] = 2, [46] = 2, [47] = 2, [62] = 2, [63] = 2 },
      prop_ground = { [39] = 1, [40] = 1, [55] = 1, [56] = 1, [71] = 1, [72] = 1,
        [87] = 1, [88] = 1, [7] = 1, [8] = 1, [23] = 1, [24] = 1, [70] = 1, [86] = 1,
        [16] = 1, [17] = 1, [18] = 1, [32] = 1, [33] = 1, [34] = 1 },
      bed = { 16, 17, 18, 32, 33, 34 },
      billboard = { 59, 60, 75, 76, 91, 92 },
      console = { 11, 12, 27, 28, 43, 44 },
      prop = { 66, 67, 82, 83 },
    },

    TILESET_POKECENTER = {
      wallEdge = "wall",
      stair_down_w = { 66, 67, 82, 83 },
      stair_w = { 68, 69, 84, 85 },
      bookcase = { 4, 5, 10, 11, 20, 21, 26, 27, 28, 29, 30, 31, 32, 33,
                   44, 45, 46, 47, 48, 49, 60, 61, 62, 63, 64, 65,
                   76, 77, 78, 79 },
      counter = { 12, 36, 52 },
      bed = { 72, 73, 88, 89 },
      ground = { 1, 17, 80, 81 },
      prop = { 19, 53, 70, 71 },
      wall = { 2, 3, 15, 37 },
    },

    TILESET_RUINS_OF_ALPH = {
      wallEdge = "wall",
      billboard = { 14, 15, 30, 31, 46, 47, 62, 63 },
      ground = { 2, 3, 84, 85, 86, 87, 88, 89 },
      when_above = { [1] = { { above = { 71, 72, 73, 74 }, class = "ground" } } },
      when_below = { [1] = { { below = { 16, 17 }, class = "ground" } } },
      table = { 80, 81, 82, 83 },
      heights = { table = 8 },
    },

    TILESET_TOWER = {
      wallEdge = "fence",
      wall = { 4, 5, 20, 21, 72, 73, 88, 89 },
      faceOnly = { [72] = 17, [73] = 17, [88] = 33, [89] = 33 },
      stair_down_n = { 14, 15, 30, 31 },
      stair_n = { 12, 13, 28, 29 },
      billboard = { 18, 19, 34, 35, 50, 51, 54, 55, 74, 75, 76, 90, 91, 92 },
      cliff = { 45, 46, 47, 60, 61, 62, 63, 77, 78, 79, 93, 94, 95 },
      fence = { 32, 49, 64, 65 },
      ground = { 2, 10, 11, 26, 27 },
      heights = {
        fence = 16,
      },
      post = { 17, 33 },
      prop_bg = {
        {
          shades = { "none" },
          tiles = { 18, 19, 34, 35, 50, 51, 54, 55, 74, 75, 76, 90, 91, 92 },
        },
      },
      rail_face = { 17, 33 },
      void = { 1 },
    },


    TILESET_BATTLE_TOWER_INSIDE = {
      wallEdge = "wall",
      ground = { 37 },
      wall = { 2, 3, 4, 5, 18, 19, 20, 21 },
      faceOnly = { [2] = 84, [3] = 85, [18] = 80, [19] = 81,
                   [4] = 37, [5] = 37, [20] = 37, [21] = 37 },
      console = { 8, 9, 24, 25, 40, 41, 56, 57 },
      counter = { 6, 10, 12, 13, 22, 26, 27, 28, 29, 42, 43, 97 },
      shell = { 44, 45, 46, 47, 58, 59, 60, 61, 62, 63, 64, 65 },
    },

    TILESET_BATTLE_TOWER_OUTSIDE = {
      ground = { 5, 6 },
    },

    TILESET_GATE = {
      actorHeight = { [62] = 6 },
      wall = { 2, 3, 16, 18, 19, 23, 53, 92, 93 },
      faceOnly = { [2] = 16, [3] = 16, [18] = 16, [19] = 16, [23] = 16, [53] = 16,
                   [92] = 16, [93] = 16 },
      void = { 0 },
      stair_w = { 80, 81, 82, 83 },
      stair_down_e = { 88, 89, 90, 91 },
    },

    TILESET_PORT = {
      wall = { 15 },
      stair_w = { 3, 4, 30, 31 },
      water = { 1, 2, 17, 18, 20 },
    },

    TILESET_FACILITY = {
      wallEdge = "wall",
      stair_n = { 50, 51, 67, 68 },
      stair_e = { 16, 17, 32, 33 },
      stair_down_e = { 24, 25, 48, 49 },
    },

    TILESET_MANSION = {
      prop_ground = { [74] = 17, [75] = 17, [76] = 17, [77] = 17, [90] = 17, [91] = 17,
                      [191] = 197, [197] = 197 },
      wall = { 5, 21, 32, 33, 48, 49 },
      faceOnly = { [21] = 19, [32] = 18, [33] = 18, [48] = 18, [49] = 18 },
      heights = { roof = 24 },
      roof = { 54, 55, 56, 70, 71, 72, 86, 87, 88, 92, 93 },
      stair_n = { 10, 11, 26, 27 },
      stair_down_n = { 8, 9, 24, 25, 163, 164, 179, 180 },
    },

    TILESET_GAME_CORNER = {
      wallEdge = "wall",
      wall = { 6, 7, 8, 9, 135, 136, 151, 152 },
      faceOnly = { [6] = 2, [7] = 2, [8] = 2, [9] = 2, [135] = 77, [136] = 77, [151] = 77, [152] = 77 },
      prop_ground = {},
      can_ground = { 1, 16, 17, 18 },
      can = { 70, 71, 86, 87 },
      can_cap = 8, can_base = 4, can_height = 10, can_well = 4, can_taper = 3,
      void = { 45 },
      when_below = {
        [77] = { { below = { 91 }, class = "wall" } },
      },
    },

    TILESET_TRADITIONAL_HOUSE = {
      wallEdge = "wall",
      wall = { 71, 72, 73, 74, 78, 79, 87, 88, 89, 90, 94 },
      faceOnly = { [71] = 17, [72] = 17, [73] = 17, [74] = 17, [87] = 17, [88] = 17, [89] = 17, [90] = 17,
                   [78] = 0, [79] = 0, [94] = 0 },
      stair_down_w = { 76, 77, 92, 93 },
      heights = { terrace = 8 },
      terrace = { 15, 95 },
      walk_flat = { 95 },
    },

    TILESET_TRAIN_STATION = {
      wallEdge = "wall",
      prop_ground = { [76] = 87, [77] = 87, [92] = 87, [93] = 87 },
      faceOnly = { [78] = 48, [79] = 48, [94] = 48, [95] = 48 },
      wall = { 78, 79, 94, 95 },
      counter = { 2, 3, 18, 19, 33 },
      void = { 49 },
    },

    TILESET_CHAMPIONS_ROOM = {
      wallEdge = "wall",
      wall = { 75, 76, 91, 92 },
      faceOnly = { [75] = 73, [76] = 73, [91] = 73, [92] = 73 },
      prop_ground = {},
      terrace = { 64, 66, 67, 68, 69, 72, 74, 80, 81, 82, 90 },
      walk_flat = { 72, 74, 81, 90 },
      fence = { 23, 37, 38, 39, 53, 88, 89 },
    },

    TILESET_RADIO_TOWER = {
      prop_ground = { [41] = 66, [42] = 67, [50] = 66, [51] = 67, [64] = { [1] = 66, [3] = 66 } },
      wall = { 3, 4, 19, 20 },
      faceOnly = { [3] = 17, [4] = 17, [19] = 16, [20] = 16 },
      void = { 0, 43, 57, 68, 69, 91, 92, 93 },
      stair_n = { 12, 13, 28, 29 },
      stair_down_n = { 14, 15, 30, 31 },
    },

    TILESET_UNDERGROUND = {
      wallEdge = "wall",
      void = { 0, 1 },
      stair_e = { 42, 43, 58, 59 },
      stair_down_w = { 44, 45, 60, 61 },
    },

    TILESET_POKECOM_CENTER = {
      wall = { 131, 138, 139, 176, 178, 196, 197, 212, 213 },
      when_above = { [2] = { { above = { 131 }, class = "wall" } } },
      when_left = {
        [1] = { { left = { 182 }, class = "ground" } },
        [17] = { { left = { 151 }, class = "ground" } },
      },
      faceOnly = { [131] = 2, [138] = 2, [139] = 2, [176] = 2, [178] = 2,
                   [196] = 2, [197] = 2, [212] = 2, [213] = 2 },
      stair_w = { 68, 69, 84, 85 },
      void = { 61 },
    },

    TILESET_HO_OH_WORD_ROOM = {
      wallEdge = "wall",
      void = { 1 },
    },

    TILESET_ICE_PATH = {
      wallEdge = "wall", wallDepth = 4, wallBaseBlock = 0x19,
      prop_ground = { [38] = 12, [39] = 13, [54] = 28, [55] = 29, [69] = 12, [70] = 13 },
      heights = { cliff = 16 },
      cliff = { 1, 2, 3, 17, 19, 33, 34, 35, 36, 37 },
      terrace = { 18 },
      walk_flat = { 18 },
      void = { 16 },
    },
  },

  buildings = {
    LOBBY = {
      {
        id = "gen1_vending_machine",
        tiles = { { 38, 41 }, { 34, 35 }, { 34, 35 }, { 50, 51 } },
        roofRows = 0, slab = 0, panes = false, seal = "nsew",
        desk = { fascia = { 8, 9 }, base = { 10, 31 }, top = { 0, 7 }, depthPx = 16, z = 16 },
        parts = {},
      },
    },

    OVERWORLD = {
      {
        id = "kanto_ledge_13", vox = "kanto_ledge_13",
        requireClass = "ledge", support = 7,
        tiles = { { 13 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "kanto_ledge_29", vox = "kanto_ledge_29",
        requireClass = "ledge", support = 7,
        tiles = { { 29 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "kanto_ledge_39", vox = "kanto_ledge_39",
        requireClass = "ledge", support = 7,
        tiles = { { 39 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "kanto_ledge_54", vox = "kanto_ledge_54",
        requireClass = "ledge", support = 7,
        tiles = { { 54 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "kanto_ledge_55", vox = "kanto_ledge_55",
        requireClass = "ledge", support = 7,
        tiles = { { 55 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "kanto_ledge_52", vox = "kanto_ledge_52",
        requireClass = "ledge", support = 7,
        tiles = { { 52 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "pokemon_tower",
        topRows = {
          {  5,  6, 83, 83, 83, 83, 83, 83, 83, 83,  8,  9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 34, 34, 34, 34, 34, 34, 34, 34, 40, 41 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
        },
        tiles = {
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 79, 17 },
        },
        roofRows = 64, roofBack = 8, roofFront = 8, roofCycle = { 8, 31 },
        slab = 4, frontEave = 4, ledge = nil,
      },
      {
        id = "pokemon_tower_top",
        claimOnly = true,
        tiles = {
          {  5,  6, 83, 83, 83, 83, 83, 83, 83, 83,  8,  9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 34, 34, 34, 34, 34, 34, 34, 34, 40, 41 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
        },
      },
      {
        id = "gabled_house",
        tiles = {
          {  5,  6,  7,  7,  7,  7,  8,  9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 34, 10, 10, 40, 41 },
          { 92, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 34, 11, 12, 10, 10, 34, 31 },
          { 78, 26, 27, 28, 26, 26, 26, 79 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 1, ledge = { 24, 31 },
      },

      {
        id = "oaks_lab",
        tiles = {
          {  5,  6, 83, 83, 83, 83, 83, 83, 83, 83,  8,  9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 10, 75, 75, 10, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 11, 12, 10, 10, 10, 10, 10, 31 },
          { 78, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "flat_commercial",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 75, 75, 75, 31 },
          { 78, 26, 27, 28, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "pokecenter",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 66, 67, 75, 31 },
          { 78, 26, 27, 28, 74, 74, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "pokemart",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 68, 69, 75, 31 },
          { 78, 26, 27, 28, 74, 74, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "flat_block_4x4",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "flat_block_4x6",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "flat_block_6x4",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "flat_block_6x6",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "flat_block_8x4",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "game_corner",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 75, 75, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "celadon_mansion",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 75, 75, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "route_2_gate",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "fuchsia_gym",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 34, 47, 63, 34, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 34, 34, 34, 34, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 10, 10, 10, 10, 75, 75, 75, 31 },
          { 78, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "route_5_gate",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 75, 75, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "route_22_gate",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 75, 75, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "power_plant",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 75, 75, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "celadon_mart",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 75, 75, 10, 10, 75, 75, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 11, 12, 10, 10, 68, 69, 75, 31 },
          { 78, 26, 26, 26, 27, 28, 26, 26, 27, 28, 26, 26, 74, 74, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "silph_co",
        tiles = {
          { 76, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 77 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 90, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 90 },
          { 92, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 75, 75, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "museum",
        tiles = {
          {  5,  6, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83,  8,  9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 40, 41 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 75, 75, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 64, roofBack = 8, roofFront = 8, roofCycle = { 8, 31 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "gym",
        tiles = {
          {  5,  6, 83, 83, 83, 83, 83, 83, 83, 83,  8,  9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 34, 47, 63, 34, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 11, 12, 10, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "gym_large",
        tiles = {
          {  5,  6, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83,  8,  9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 34, 47, 63, 34, 34, 47, 63, 34, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 11, 12, 10, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "gabled_block_4x3",
        tiles = {
          {  5,  6,  7,  7,  7,  7,  8,  9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 31 },
          { 78, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 1, ledge = nil,
      },

      {
        id = "gabled_cottage",
        tiles = {
          {  5,  6,  7,  7,  7,  7,  8,  9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 11, 12, 10, 10, 40, 41 },
          { 78, 26, 27, 28, 26, 26, 26, 79 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 1, ledge = nil,
      },

      {
        id = "gabled_house_wide",
        tiles = {
          {  5,  6,  7,  7,  7,  7,  7,  7,  7,  7,  8,  9 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 11, 12, 35, 10, 10, 35, 10, 10, 40, 41 },
          { 78, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 1, ledge = nil,
      },

      {
        id = "gabled_block_6x2",
        tiles = {
          {  5,  6,  7,  7,  7,  7,  7,  7,  7,  7,  8,  9 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 34, 35, 10, 10, 35, 10, 10, 40, 41 },
          { 78, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 1, ledge = nil,
      },

      {
        id = "gabled_block_4x2",
        tiles = {
          {  5,  6,  7,  7,  7,  7,  8,  9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 34, 10, 10, 40, 41 },
          { 78, 26, 26, 26, 26, 26, 26, 79 },
        },
        roofRows = 16, roofBack = 7, roofFront = 9, roofCycle = { 5, 8 },
        slab = 4, frontEave = 1, ledge = nil,
      },

      {
        id = "daycare",
        tiles = {
          {  5,  6, 83, 83, 83, 83,  8,  9 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 10, 31 },
          { 78, 26, 26, 26, 27, 28, 26, 79 },
        },
        roofRows = 32, roofBack = 7, roofFront = 8, roofCycle = { 5, 12 },
        slab = 4, frontEave = 4, ledge = nil,
      },

      {
        id = "gabled_block_6x6",
        tiles = {
          {  5,  6, 83, 83, 83, 83, 83, 83, 83, 83,  8,  9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 34, 34, 34, 34, 34, 34, 34, 34, 40, 41 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
        },
        roofRows = 64, roofBack = 8, roofFront = 8, roofCycle = { 8, 31 },
        slab = 4, frontEave = 4, ledge = nil, seal = "s",
      },
    },

    PLATEAU = {
      {
        id = "indigo_entry",
        maps = { "INDIGO_PLATEAU" },
        roofRows = 48, roofBack = 2, roofFront = 2, roofCycle = { 2, 9 },
        slab = 3, frontEave = 0, seal = "nsew", panes = false,
        tiles = {
          { 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3 },
          { 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3 },
          { 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3 },
          { 32, 33, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 32, 33 },
          { 46, 47, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 46, 47 },
          { 46, 47, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 46, 47 },
          { 37, 38, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 37, 38 },
          { 40, 41, 13, 13, 13, 13, 13, 13, 13, 13, 13, 13, 13, 13, 40, 41 },
          { 21, 22, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 21, 22 },
          { 5, 6, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 5, 6 },
          { 5, 6, 15, 15, 15, 15, 11, 12, 11, 12, 15, 15, 15, 15, 5, 6 },
          { 21, 22, 14, 14, 14, 14, 27, 28, 27, 28, 14, 14, 14, 14, 21, 22 },
        },
      },
      {
        id = "indigo_west",
        maps = { "INDIGO_PLATEAU" },
        roofRows = 16, roofBack = 2, roofFront = 2, roofCycle = { 2, 9 },
        slab = 3, frontEave = 0, seal = "nsew", panes = false,
        tiles = {
          { 46, 47, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3 },
          { 46, 47, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3 },
          { 37, 38, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3 },
          { 40, 41, 13, 13, 13, 13, 13, 13, 13, 13, 13, 13 },
          { 21, 22, 15, 15, 15, 15, 15, 15, 21, 22, 15, 15 },
          { 5, 6, 15, 15, 15, 15, 15, 15, 5, 6, 15, 15 },
          { 5, 6, 15, 15, 15, 15, 15, 15, 5, 6, 15, 15 },
          { 21, 22, 14, 14, 14, 14, 14, 14, 21, 22, 14, 14 },
        },
      },
      {
        id = "indigo_east",
        maps = { "INDIGO_PLATEAU" },
        roofRows = 16, roofBack = 2, roofFront = 2, roofCycle = { 2, 9 },
        slab = 3, frontEave = 0, seal = "nsew", panes = false,
        tiles = {
          { 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 46, 47 },
          { 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 46, 47 },
          { 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 37, 38 },
          { 13, 13, 13, 13, 13, 13, 13, 13, 13, 13, 40, 41 },
          { 15, 15, 21, 22, 15, 15, 15, 15, 15, 15, 21, 22 },
          { 15, 15, 5, 6, 15, 15, 15, 15, 15, 15, 5, 6 },
          { 15, 15, 5, 6, 15, 15, 15, 15, 15, 15, 5, 6 },
          { 14, 14, 21, 22, 14, 14, 14, 14, 14, 14, 21, 22 },
        },
      },
    },

    FOREST = {
      {
        id = "safari_rest_house",
        tiles = {
          {  8,  9,  9,  9,  9,  9,  9, 12 },
          { 24, 25, 25, 25, 25, 25, 25, 28 },
          { 40, 41, 42, 43,  1,  1, 41, 44 },
          { 56, 41, 58, 59, 41, 41, 41, 60 },
        },
        roofRows = 17, roofBack = 5, roofFront = 3, roofCycle = { 5, 9 },
        slab = 4, frontEave = 1, ledge = nil,
      },
    },

    DOJO = {
      {
        id = "lab_table",
        tiles = {
          { 41, 59, 59, 59, 59, 42 },
          { 78, 57, 57, 57, 57, 79 },
          { 88, 89, 89, 89, 89, 90 },
        },
        roofRows = 19, roofBack = 16, roofFront = 0, roofCycle = { 2, 13 },
        slab = 3, frontEave = 0, ledge = nil, depth = 2,
      },
      {
        id = "lab_computers",
        tiles = {
          { 91, 92, 93, 94 },
          { 54, 55, 85, 95 },
          { 88, 89, 89, 90 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 2,
        desk = { fascia = { 16, 18 }, base = { 19, 21 } },
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 0, 2 },
            facade = { 3, 10 }, depth = 4 },
          { kind = "flat", x = { 1, 13 }, rows = { 11, 14 } },
          { kind = "upright", x = { 14, 21 }, top = { 0, 3 },
            facade = { 4, 10 }, depth = 6 },
          { kind = "flat", x = { 14, 21 }, rows = { 11, 14 } },
          { kind = "flat", x = { 22, 30 }, rows = { 1, 14 } },
        },
      },
      {
        id = "lab_table_small",
        tiles = {
          { 41, 59, 59, 42 },
          { 78, 57, 57, 79 },
          { 88, 89, 89, 90 },
        },
        roofRows = 19, roofBack = 16, roofFront = 0, roofCycle = { 2, 13 },
        slab = 3, frontEave = 0, ledge = nil, depth = 2,
      },
    },

    POKECENTER = {
      {
        id = "center_pc",
        tiles = {
          { 66, 70 },
          { 82, 86 },
          {  9, 88 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 2,
        desk = { fascia = { 20, 21 }, base = { 22, 23 }, lid = "white" },
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 0, 3 },
            facade = { 4, 14 }, depth = 6 },
          { kind = "flat", x = { 2, 13 }, rows = { 17, 19 },
            z = 13 },
        },
      },
      {
        id = "center_heal_machine_w",
        tiles = {
          { 40, 58, 59, 40 },
          { 40, 74, 75, 40 },
          { 72, 76, 77,  7 },
          { 72,  6, 22, 13 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 4,
        panes = false,
        wall = { h = 16, depthPx = 16, x = 0, cycle = { 0, 3 } },
        desk = { x = { 8, 23 }, fascia = { 29, 31 }, base = { 26, 31 },
                 z = 16, depthPx = 16, top = { 16, 29 } },
        parts = {
          { kind = "flat", x = { 8, 23 }, rows = { 16, 31 }, z = 16, at = 9 },
          { kind = "upright", x = { 10, 21 }, top = { 1, 3 },
            facade = { 4, 13 }, z = 12, depth = 4, rise = 6,
            inset = { x = { 13, 18 }, rows = { 6, 8 } } },
          { kind = "box", x = { 3, 7 }, rows = { 24, 26 },
            z = 18, depth = 3 },
          { kind = "box", x = { 2, 7 }, rows = { 27, 31 },
            z = 18, depth = 3 },
          { kind = "box", x = { 3, 7 }, rows = { 24, 26 },
            z = 24, depth = 3 },
          { kind = "box", x = { 2, 7 }, rows = { 27, 31 },
            z = 24, depth = 3 },
          { kind = "flat", x = { 24, 29 }, rows = { 16, 31 },
            z = 16, at = 8, thick = 3 },
        },
      },
      {
        id = "center_heal_machine_e",
        tiles = {
          { 40, 58, 59, 40 },
          { 40, 74, 75, 40 },
          { 72, 76, 77, 73 },
          { 72,  6, 22, 73 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 4,
        panes = false,
        wall = { h = 16, depthPx = 16, x = 0, cycle = { 0, 3 } },
        desk = { x = { 8, 23 }, fascia = { 29, 31 }, base = { 26, 31 },
                 z = 16, depthPx = 16, top = { 16, 29 } },
        parts = {
          { kind = "flat", x = { 8, 23 }, rows = { 16, 31 }, z = 16, at = 9 },
          { kind = "upright", x = { 10, 21 }, top = { 1, 3 },
            facade = { 4, 13 }, z = 12, depth = 4, rise = 6,
            inset = { x = { 13, 18 }, rows = { 6, 8 } } },
          { kind = "box", x = { 3, 7 }, rows = { 24, 26 },
            z = 18, depth = 3 },
          { kind = "box", x = { 2, 7 }, rows = { 27, 31 },
            z = 18, depth = 3 },
          { kind = "box", x = { 3, 7 }, rows = { 24, 26 },
            z = 24, depth = 3 },
          { kind = "box", x = { 2, 7 }, rows = { 27, 31 },
            z = 24, depth = 3 },
          { kind = "box", x = { 24, 28 }, rows = { 24, 26 },
            z = 18, depth = 3 },
          { kind = "box", x = { 24, 29 }, rows = { 27, 31 },
            z = 18, depth = 3 },
          { kind = "box", x = { 24, 28 }, rows = { 24, 26 },
            z = 24, depth = 3 },
          { kind = "box", x = { 24, 29 }, rows = { 27, 31 },
            z = 24, depth = 3 },
        },
      },
    },

    MART = {
      {
        id = "center_pc",
        tiles = {
          { 66, 70 },
          { 82, 86 },
          {  9, 88 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 2,
        desk = { fascia = { 20, 21 }, base = { 22, 23 }, lid = "white" },
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 0, 3 },
            facade = { 4, 14 }, depth = 6 },
          { kind = "flat", x = { 2, 13 }, rows = { 17, 19 },
            z = 13 },
        },
      },
      {
        id = "center_heal_machine_w",
        tiles = {
          { 40, 58, 59, 40 },
          { 40, 74, 75, 40 },
          { 72, 76, 77,  7 },
          { 72,  6, 22, 13 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 4,
        panes = false,
        wall = { h = 16, depthPx = 16, x = 0, cycle = { 0, 3 } },
        desk = { x = { 8, 23 }, fascia = { 29, 31 }, base = { 26, 31 },
                 z = 16, depthPx = 16, top = { 16, 29 } },
        parts = {
          { kind = "flat", x = { 8, 23 }, rows = { 16, 31 }, z = 16, at = 9 },
          { kind = "upright", x = { 10, 21 }, top = { 1, 3 },
            facade = { 4, 13 }, z = 12, depth = 4, rise = 6,
            inset = { x = { 13, 18 }, rows = { 6, 8 } } },
          { kind = "box", x = { 3, 7 }, rows = { 24, 26 },
            z = 18, depth = 3 },
          { kind = "box", x = { 2, 7 }, rows = { 27, 31 },
            z = 18, depth = 3 },
          { kind = "box", x = { 3, 7 }, rows = { 24, 26 },
            z = 24, depth = 3 },
          { kind = "box", x = { 2, 7 }, rows = { 27, 31 },
            z = 24, depth = 3 },
          { kind = "flat", x = { 24, 29 }, rows = { 16, 31 },
            z = 16, at = 8, thick = 3 },
        },
      },
      {
        id = "center_heal_machine_e",
        tiles = {
          { 40, 58, 59, 40 },
          { 40, 74, 75, 40 },
          { 72, 76, 77, 73 },
          { 72,  6, 22, 73 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 4,
        panes = false,
        wall = { h = 16, depthPx = 16, x = 0, cycle = { 0, 3 } },
        desk = { x = { 8, 23 }, fascia = { 29, 31 }, base = { 26, 31 },
                 z = 16, depthPx = 16, top = { 16, 29 } },
        parts = {
          { kind = "flat", x = { 8, 23 }, rows = { 16, 31 }, z = 16, at = 9 },
          { kind = "upright", x = { 10, 21 }, top = { 1, 3 },
            facade = { 4, 13 }, z = 12, depth = 4, rise = 6,
            inset = { x = { 13, 18 }, rows = { 6, 8 } } },
          { kind = "box", x = { 3, 7 }, rows = { 24, 26 },
            z = 18, depth = 3 },
          { kind = "box", x = { 2, 7 }, rows = { 27, 31 },
            z = 18, depth = 3 },
          { kind = "box", x = { 3, 7 }, rows = { 24, 26 },
            z = 24, depth = 3 },
          { kind = "box", x = { 2, 7 }, rows = { 27, 31 },
            z = 24, depth = 3 },
          { kind = "box", x = { 24, 28 }, rows = { 24, 26 },
            z = 18, depth = 3 },
          { kind = "box", x = { 24, 29 }, rows = { 27, 31 },
            z = 18, depth = 3 },
          { kind = "box", x = { 24, 28 }, rows = { 24, 26 },
            z = 24, depth = 3 },
          { kind = "box", x = { 24, 29 }, rows = { 27, 31 },
            z = 24, depth = 3 },
        },
      },
    },

    GYM = {
      {
        id = "lab_computers",
        tiles = {
          { 91, 92, 93, 94 },
          { 54, 55, 85, 95 },
          { 88, 89, 89, 90 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 2,
        desk = { fascia = { 16, 18 }, base = { 19, 21 } },
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 0, 2 },
            facade = { 3, 10 }, depth = 4 },
          { kind = "flat", x = { 1, 13 }, rows = { 11, 14 } },
          { kind = "upright", x = { 14, 21 }, top = { 0, 3 },
            facade = { 4, 10 }, depth = 6 },
          { kind = "flat", x = { 14, 21 }, rows = { 11, 14 } },
          { kind = "flat", x = { 22, 30 }, rows = { 1, 14 } },
        },
      },
    },

    CLUB = {
      {
        id = "bike_shop_toolbox",
        tiles = {
          { 29, 13 },
          { 21, 22 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depthPx = 14,
        tray = { top = { 4, 11 }, front = { 12, 15 }, x = { 2, 11 },
                 inner = { 3, 9 }, floor = 0 },
        parts = {
          { kind = "upright", x = { 11, 14 }, top = { 0 },
            facade = { 0, 11 }, z = 0, depth = 14 },
        },
      },
    },

    MANSION = {
      {
        id = "celadon_roof_house",
        maps = { "CELADON_MANSION_ROOF" },
        roofRows = 48, roofBack = 8, roofFront = 0, roofCycle = { 8, 15 },
        slab = 2, frontEave = 0, seal = "nsew", panes = false,
        tiles = {
          { 38, 39, 39, 39, 39, 41 },
          { 54, 55, 55, 55, 55, 57 },
          { 54, 55, 55, 55, 55, 57 },
          { 54, 55, 55, 55, 55, 57 },
          { 54, 55, 55, 55, 55, 57 },
          { 54, 55, 55, 55, 55, 57 },
          { 48, 30, 81, 82, 30, 93 },
          { 48, 30, 83, 84, 6, 7 },
        },
      },
      {
        id = "mansion_long_table",
        tiles = {
          { 38, 39, 39, 39, 39, 39, 39, 41 },
          { 54, 55, 55, 55, 55, 55, 55, 57 },
          { 54, 55, 55, 55, 55, 55, 55, 57 },
          { 60, 58, 58, 58, 58, 58, 58, 59 },
        },
        roofRows = 28, roofBack = 24, roofFront = 0, roofCycle = { 2, 23 },
        slab = 3, frontEave = 0, ledge = nil,
      },
    },

    HOUSE = {
      {
        id = "house_table",
        tiles = {
          { 38, 39, 39, 41 },
          { 54, 47, 47, 57 },
          { 54, 47, 47, 57 },
          { 60, 58, 58, 59 },
        },
        roofRows = 28, roofBack = 24, roofFront = 0, roofCycle = { 2, 23 },
        slab = 3, frontEave = 0, ledge = nil,
      },
      {
        id = "house_stool",
        tiles = {
          { 2, 3 },
          { 18, 19 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
        panes = false,
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 5, 10 },
            facade = { 11, 15 }, z = 3, depth = 11,
            stretch = true },
        },
      },
    },

    REDS_HOUSE_2 = {
      {
        id = "reds_pc",
        tiles = { { 64, 65 }, { 32, 33 }, { 66, 67 }, { 50, 51 } },
        roofRows = 0, slab = 0, panes = false, seal = "nsew",
        desk = { fascia = { 22, 23 }, base = { 24, 31 }, depthPx = 22, lid = "white" },
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 1, 3 }, facade = { 4, 14 }, depth = 10, stretch = true },
          { kind = "flat", x = { 2, 13 }, rows = { 16, 21 }, z = 13, thick = 1 },
        },
      },
      {
        id = "reds_room_tv",
        tiles = { { 6, 7 }, { 22, 23 } },
        roofRows = 0, slab = 0, panes = false,
        parts = {
          { kind = "upright", x = { 0, 15 }, top = { 0, 4 }, facade = { 5, 15 }, z = 2, depth = 12, stretch = true },
        },
      },
      {
        id = "reds_console",
        tiles = { { 14, 15 }, { 30, 31 } },
        roofRows = 0, slab = 0, panes = false,
        parts = {
          { kind = "upright", x = { 1, 9 }, top = { 1, 6 }, facade = { 6, 9 }, z = 1, depth = 9, stretch = true },
          { kind = "flat", x = { 3, 7 }, rows = { 10, 12 }, at = 0 },
          { kind = "flat", x = { 8, 15 }, rows = { 8, 15 }, at = 0, thick = 1 },
        },
      },
    },

    REDS_HOUSE_1 = {
      {
        id = "reds_tv",
        tiles = { { 6, 7 }, { 22, 23 } },
        roofRows = 0, slab = 0, panes = false,
        parts = {
          { kind = "upright", x = { 0, 15 }, top = { 0, 4 }, facade = { 5, 15 }, z = 2, depth = 12, stretch = true },
        },
      },
      {
        id = "house_stool",
        tiles = {
          { 2, 3 },
          { 18, 19 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
        panes = false,
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 5, 10 },
            facade = { 11, 15 }, z = 3, depth = 11,
            stretch = true },
        },
      },
    },

    INTERIOR = {
      {
        id = "bills_desk",
        tiles = {
          { 11, 12, 13, 14 },
          { 27, 28, 29, 30 },
          { 43, 44, 91, 92 },
          { 59, 60, 31, 31 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil, depth = 4,
        panes = false,
        desk = { fascia = { 16, 18 }, base = { 19, 23 }, depth = 2 },
        parts = {
          { kind = "flat", x = { 2, 15 }, rows = { 3, 7 } },
          { kind = "upright", x = { 4, 15 }, top = { 8, 12 },
            facade = { 12, 13 }, z = 8, depth = 6 },
          { kind = "upright", x = { 16, 19 }, top = { 8 },
            facade = { 8, 9 }, z = 8, depth = 2 },
          { kind = "upright", x = { 19, 26 }, top = { 14 }, facade = { 14, 20 }, z = 5, depth = 9 },
          { kind = "upright", x = { 19, 19 }, top = { 4 }, facade = { 4, 10 }, z = 14, depth = 1 },
          { kind = "upright", x = { 20, 21 }, top = { 5 }, facade = { 5, 11 }, z = 14, depth = 1 },
          { kind = "upright", x = { 22, 23 }, top = { 6 }, facade = { 6, 12 }, z = 14, depth = 1 },
          { kind = "upright", x = { 24, 26 }, top = { 7 }, facade = { 7, 13 }, z = 14, depth = 1 },
          { kind = "flat", x = { 0, 15 }, rows = { 18, 18 }, z = 15, at = 4, thick = 5 },
          { kind = "upright", x = { 2, 13 }, top = { 20, 25 },
            facade = { 26, 31 }, rise = -8, z = 22, depth = 10, stretch = true },
          { kind = "flat", x = { 13, 13 }, rows = { 21, 22 }, z = 22, at = 5 },
        },
      },
      {
        id = "club_stool",
        tiles = {
          { 61, 62 },
          { 59, 60 },
        },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
        panes = false,
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 5, 10 },
            facade = { 11, 15 }, z = 3, depth = 11,
            stretch = true },
        },
      },
    },


    TILESET_JOHTO = {
      {
        id = "gen2_cave_entrance", vox = "crystal_cave_entrance",
        voxScale = 2, voxOffset = { -8, -4, 8 },
        blockIds = { [0x73] = true }, blockOffset = { 0, 2 },
        tiles = { { 70, 71 }, { 86, 87 } },
      },
      {
        frontEave = 4,
        id = "gen2_lighthouse",
        depth = 8,
        roofBack = 2,
        roofCycle = { 2, 23 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 54, 54, 54, 54, 54, 54, 52 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 38, 38, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_lighthouse",
        depth = 8,
        roofBack = 2,
        roofCycle = { 2, 23 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 54, 54, 54, 54, 54, 54, 52 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 128, 129, 129, 129, 129, 129, 129, 130 },
          { 131, 132, 147, 133, 134, 147, 135, 136 },
          { 137, 138, 139, 140, 141, 139, 142, 143 },
          { 144, 145, 145, 145, 145, 145, 145, 146 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_pagoda",
        depth = 8,
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        keep = { 59, 61 },
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 59, 26, 39, 40, 27, 27, 28, 61 },
          { 59, 1, 41, 42, 2, 2, 22, 61 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_pagoda",
        depth = 8,
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        keep = { 59, 61 },
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 59, 26, 39, 40, 149, 150, 28, 61 },
          { 59, 151, 41, 42, 152, 152, 153, 61 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_pagoda_tall",
        depth = 8,
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        keep = { 59, 61 },
        tiles = {
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 27, 27, 27, 27, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 59, 26, 39, 40, 27, 27, 28, 61 },
          { 59, 1, 41, 42, 2, 2, 22, 61 },
        },
        topRows = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_pagoda_tall",
        depth = 8,
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        keep = { 59, 61 },
        tiles = {
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 34, 65, 148, 149, 149, 150, 68, 37 },
          { 80, 81, 82, 82, 82, 82, 84, 85 },
          { 59, 26, 39, 40, 149, 150, 28, 61 },
          { 59, 151, 41, 42, 152, 152, 153, 61 },
        },
        topRows = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
        },
      },
      {
        id = "gen2c_burned_tower",
        depth = 4,
        roofRows = 32, roofBack = 2, roofFront = 4, roofCycle = { 2, 27 },
        slab = 4, frontEave = 1,
        keep = { 59, 61 },
        tiles = {
          { 160, 161, 162, 163, 164, 165, 166, 167 },
          { 176, 177, 178, 179, 180, 181, 182, 183 },
          { 168, 169, 170, 171, 172, 173, 174, 175 },
          { 184, 185, 186, 187, 188, 189, 190, 191 },
          { 156, 81, 82, 82, 82, 82, 82, 84 },
          { 59, 155, 39, 40, 149, 150, 28, 61 },
          { 59, 151, 41, 42, 152, 152, 153, 61 },
        },
      },
      {
        id = "gen2_ledge_nw", vox = "crystal_ledge_nw",
        requireClass = "ledge", support = 7,
        tiles = { { 43 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_n", vox = "crystal_ledge_n",
        requireClass = "ledge", support = 7,
        tiles = { { 44 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_ne", vox = "crystal_ledge_ne",
        requireClass = "ledge", support = 7,
        tiles = { { 45 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_w", vox = "crystal_ledge_w",
        requireClass = "ledge", support = 7,
        tiles = { { 59 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_c", vox = "crystal_ledge_c",
        requireClass = "ledge", support = 7,
        tiles = { { 60 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_e", vox = "crystal_ledge_e",
        requireClass = "ledge", support = 7,
        tiles = { { 61 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_sw", vox = "crystal_ledge_sw",
        requireClass = "ledge", support = 7,
        tiles = { { 75 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_s", vox = "crystal_ledge_s",
        requireClass = "ledge", support = 7,
        tiles = { { 76 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        id = "gen2_ledge_se", vox = "crystal_ledge_se",
        requireClass = "ledge", support = 7,
        tiles = { { 77 } },
        roofRows = 0, roofBack = 0, roofFront = 0, roofCycle = { 0 },
        slab = 0, frontEave = 0, ledge = nil,
      },
      {
        frontEave = 1,
        id = "gen2_ecruteak_hall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 27, 27, 39, 40, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 41, 42, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2c_ecruteak_hall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 148, 149, 150, 39, 40, 148, 149, 149, 149, 150, 28 },
          { 151, 152, 152, 152, 41, 42, 152, 152, 152, 152, 152, 153 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_ecruteak_wall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2c_ecruteak_wall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 148, 149, 150, 149, 149, 150, 28 },
          { 151, 152, 152, 152, 152, 152, 152, 153 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_ecruteak_house",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 39, 40, 27, 27, 27, 28 },
          { 1, 2, 41, 42, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2c_ecruteak_house",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 149, 39, 40, 149, 149, 150, 28 },
          { 151, 152, 41, 42, 152, 152, 152, 153 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_ecruteak_gallery_block",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 54, 54, 54, 54, 54, 54, 52 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 38, 38, 27, 27, 38, 38, 28 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_violet_hall",
        roofBack = 2,
        roofCycle = { 2, 43 },
        roofFront = 4,
        roofRows = 48,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 27, 27, 27, 39, 40, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 41, 42, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2c_violet_hall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 52 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 65, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 148, 149, 150, 39, 40, 148, 149, 149, 149, 150, 28 },
          { 151, 152, 152, 152, 41, 42, 152, 152, 152, 152, 152, 153 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_gate",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 49, 54, 54, 54, 54, 54, 54, 52 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 65, 72, 72, 72, 72, 72, 72, 68 },
          { 81, 82, 82, 82, 82, 82, 82, 84 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_gate_brick",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_mart",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 55, 56, 24, 25, 7, 28 },
          { 1, 2, 57, 58, 23, 23, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_pokecenter",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 55, 56, 8, 9, 7, 28 },
          { 1, 2, 57, 58, 23, 23, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_house",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 55, 56, 27, 27, 27, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_gym",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 35, 36, 27, 27, 27, 27, 27, 28 },
          { 26, 38, 38, 27, 27, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 27, 27, 55, 56, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 57, 58, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_hall",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 38, 38, 27, 27, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 27, 27, 55, 56, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 57, 58, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_block_brick",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 55, 56, 27, 27, 27, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_block_plain",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_house_4x2",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_house_3x2",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 18 },
          { 10, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_house_2x2",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 16, 17, 17, 18 },
          { 10, 11, 11, 12 },
          { 26, 27, 27, 28 },
          { 1, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_block_plain_clipped",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
        topRows = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_block_brick_clipped",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 55, 56, 27, 27, 27, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
        topRows = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
        },
      },
    },

    TILESET_JOHTO_MODERN = {
      {
        id = "gen2_modern_cave", vox = "crystal_cave_entrance",
        voxScale = 2, voxOffset = { -8, -4, 8 },
        blockIds = { [0x73] = true }, blockOffset = { 2, 2 },
        tiles = { { 69, 34 }, { 39, 40 } },
      },
      {
        id = "gen2_route34_wing",
        maps = { "ROUTE_34" },
        roofRows = 32, roofBack = 2, roofFront = 4, roofCycle = { 2, 27 },
        slab = 4, frontEave = 1,
        seal = "e",
        tiles = {
          { 49, 50, 50, 50 },
          { 65, 70, 70, 70 },
          { 65, 70, 70, 70 },
          { 81, 82, 82, 82 },
          { 26, 27, 27, 27 },
          { 26, 38, 38, 27 },
          { 26, 27, 27, 27 },
          { 1, 2, 2, 2 },
        },
      },
      {
        frontEave = 0,
        id = "gen2_goldenrod_radio_tower_west",
        depth = 8,
        panes = false,
        topRows = { { 80, 33, 29, 83 } },
        roofBack = 0,
        roofCycle = { 1, 1 },
        roofFront = 0,
        roofRows = 8,
        seal = "ne",
        slab = 4,
        tiles = {
          { 46, 86, 66, 67 },
          { 80, 48, 51, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 83 },
          { 80, 38, 38, 83 },
          { 80, 33, 29, 33 },
          { 80, 38, 38, 38 },
          { 80, 33, 29, 33 },
          { 80, 38, 38, 38 },
          { 80, 33, 29, 33 },
          { 80, 38, 38, 38 },
          { 80, 33, 29, 33 },
          { 80, 83, 53, 53 },
          { 80, 83, 53, 53 },
          { 32, 37, 6, 6 },
        },
      },
      {
        frontEave = 0,
        id = "gen2_goldenrod_radio_tower_east",
        depth = 8,
        panes = false,
        topRows = { { 80, 33, 29, 83 } },
        roofBack = 0,
        roofCycle = { 1, 1 },
        roofFront = 0,
        roofRows = 8,
        seal = "nw",
        slab = 4,
        tiles = {
          { 46, 86, 66, 67 },
          { 29, 48, 51, 83 },
          { 29, 33, 29, 83 },
          { 38, 38, 38, 83 },
          { 29, 33, 29, 83 },
          { 38, 38, 38, 83 },
          { 29, 33, 29, 83 },
          { 38, 38, 38, 83 },
          { 29, 33, 29, 83 },
          { 80, 33, 29, 83 },
          { 80, 33, 29, 83 },
          { 32, 33, 29, 37 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_dept_store",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 38, 38, 38, 38, 38, 38, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 38, 38, 38, 38, 38, 38, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 55, 56, 7, 7, 24, 25, 7, 28 },
          { 1, 2, 2, 2, 57, 58, 2, 2, 23, 23, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_hall_plain",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 55, 56, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 2, 2, 57, 58, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_hall_plain_w",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 7, 7, 38, 38, 28 },
          { 26, 7, 55, 56, 7, 7, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_block_plain_2bay",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 26, 38, 38, 7, 7, 38, 38, 28 },
          { 26, 7, 7, 7, 7, 7, 7, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_goldenrod_block_brick_2bay",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 38, 38, 27, 27, 38, 38, 28 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 1, 2, 2, 2, 2, 2, 2, 22 },
        },
      },
    },

    TILESET_KANTO = {
      {
        id = "gen2_kanto_cave", vox = "crystal_cave_entrance",
        voxScale = 2, voxOffset = { -8, -4, 8 },
        blockIds = { [0x06] = true, [0x70] = true }, blockOffset = { 0, 2 },
        tiles = { { 72, 73 }, { 88, 89 } },
      },
      {
        id = "gen2_kanto_plant",
        roofRows = 32, roofBack = 8, roofFront = 8, roofCycle = { 8, 15 },
        slab = 4, frontEave = 1,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 10, 50, 10, 10, 10, 50, 10, 10, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        id = "gen2_kanto_league",
        roofRows = 32, roofBack = 8, roofFront = 8, roofCycle = { 8, 15 },
        slab = 4, frontEave = 1,
        topRows = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
        },
        tiles = {
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 10, 75, 75, 50, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 10, 50, 11, 12, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 27, 28, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        id = "gen2_kanto_center_north",
        maps = { "ROUTE_10_NORTH" },
        roofRows = 32, roofBack = 8, roofFront = 8, roofCycle = { 8, 15 },
        slab = 4, frontEave = 1,
        topRows = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
        },
        tiles = {
          { 15, 10, 50, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 66, 67, 75, 31 },
          { 29, 26, 27, 28, 74, 74, 26, 60 },
        },
      },
      {
        id = "gen2_kanto_gate_south",
        maps = { "ROUTE_6" },
        roofRows = 32, roofBack = 8, roofFront = 8, roofCycle = { 8, 15 },
        slab = 4, frontEave = 1,
        topRows = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
        },
        tiles = {
          { 15, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        id = "gen2_kanto_office_2x4_clipped_w",
        maps = { "ROUTE_15", "ROUTE_18" },
        roofRows = 32, roofBack = 8, roofFront = 8, roofCycle = { 8, 15 },
        slab = 4, frontEave = 1,
        seal = "w",
        tiles = {
          { 78, 78, 78, 77 },
          { 94, 94, 94, 90 },
          { 94, 94, 94, 90 },
          { 95, 95, 95, 93 },
          { 50, 10, 50, 31 },
          { 75, 75, 75, 31 },
          { 75, 75, 75, 31 },
          { 26, 26, 26, 60 },
        },
      },
      {
        id = "gen2_kanto_cleanse_house",
        roofRows = 16, roofBack = 2, roofFront = 4, roofCycle = { 5, 8 },
        slab = 4, frontEave = 1,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 10, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        id = "gen2_kanto_route7_house",
        roofRows = 16, roofBack = 2, roofFront = 4, roofCycle = { 5, 8 },
        slab = 4, frontEave = 1,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 50, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 50, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_museum",
        roofBack = 2,
        roofCycle = { 2, 51 },
        roofFront = 4,
        roofRows = 56,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 40, 41 },
          { 15, 50, 10, 10, 10, 50, 10, 10, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_gym_wide",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 34, 47, 63, 34, 34, 47, 63, 34, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 11, 12, 10, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_silph",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_dept_store",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 68, 69, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 74, 74, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_office_6x6",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_office_8x4",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 50, 10, 10, 10, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_office_4x6",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_office_4x4_door",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 75, 75, 75, 31 },
          { 29, 26, 27, 28, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_office_4x4",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_lab",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_civic",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_civic_blank",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 50, 10, 10, 10, 50, 10, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_gym",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 34, 47, 63, 34, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 10, 10, 10, 10, 11, 12, 10, 31 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_gym_small",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 10, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 10, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_gym_small_shutter",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 5, 6, 83, 83, 83, 83, 8, 9 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 56, 18, 18, 18, 18, 56, 25 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 10, 50, 10, 40, 41 },
          { 15, 34, 34, 34, 34, 34, 34, 31 },
          { 15, 10, 10, 10, 11, 12, 50, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_mart",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 68, 69, 75, 31 },
          { 29, 26, 27, 28, 74, 74, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_center",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 10, 10, 10, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 11, 12, 66, 67, 75, 31 },
          { 29, 26, 27, 28, 74, 74, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_house",
        ledge = { 24, 31 },
        roofBack = 7,
        roofCycle = { 5, 8 },
        roofFront = 9,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 50, 34, 50, 50, 40, 41 },
          { 92, 23, 23, 23, 23, 23, 23, 93 },
          { 15, 34, 11, 12, 10, 10, 34, 31 },
          { 29, 26, 27, 28, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_row_8x2_door",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 11, 12, 35, 50, 10, 35, 35, 50, 10, 35, 10, 10, 40, 41 },
          { 29, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_row_6x2_door",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 11, 12, 35, 50, 10, 35, 10, 10, 40, 41 },
          { 29, 26, 27, 28, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_row_6x2_window",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 34, 35, 50, 10, 35, 10, 10, 40, 41 },
          { 29, 26, 26, 26, 26, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_cottage_door",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 11, 12, 10, 10, 40, 41 },
          { 29, 26, 27, 28, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 1,
        id = "gen2_kanto_cottage_window",
        roofBack = 2,
        roofCycle = { 2, 11 },
        roofFront = 4,
        roofRows = 16,
        slab = 4,
        tiles = {
          { 5, 6, 7, 7, 7, 7, 8, 9 },
          { 21, 22, 23, 23, 23, 23, 24, 25 },
          { 37, 38, 10, 34, 10, 10, 40, 41 },
          { 29, 26, 26, 26, 26, 26, 26, 60 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_tower_clipped",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 10, 50, 75, 75, 50, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 75, 75, 75, 11, 12, 10, 10, 75, 75, 75, 31 },
          { 29, 26, 26, 26, 27, 28, 26, 26, 26, 26, 26, 60 },
        },
        topRows = {
          { 76, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 77 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 90, 94, 94, 94, 94, 94, 94, 94, 94, 94, 94, 90 },
          { 92, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 93 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 10, 50, 50, 50, 10, 50, 10, 50, 10, 50, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
          { 15, 50, 10, 50, 10, 50, 50, 10, 10, 50, 10, 31 },
          { 15, 75, 75, 75, 75, 75, 75, 75, 75, 75, 75, 31 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_kanto_office_2x4_clipped_e",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 76, 78, 78, 78 },
          { 90, 94, 94, 94 },
          { 90, 94, 94, 94 },
          { 92, 95, 95, 95 },
          { 15, 50, 10, 10 },
          { 15, 75, 75, 75 },
          { 15, 75, 75, 75 },
          { 29, 26, 26, 26 },
        },
      },
    },


    TILESET_FOREST = {
      {
        frontEave = 4,
        id = "gen2_forest_gate",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 48,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 32, 33, 33, 33, 33, 33, 33, 33, 33, 33, 33, 34 },
          { 32, 33, 33, 33, 33, 33, 33, 33, 33, 33, 33, 34 },
          { 32, 33, 33, 33, 33, 33, 33, 33, 33, 33, 33, 34 },
          { 32, 33, 33, 33, 33, 33, 33, 33, 33, 33, 33, 34 },
          { 48, 49, 49, 49, 49, 49, 49, 49, 49, 49, 49, 50 },
          { 35, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 37 },
          { 35, 4, 4, 36, 36, 4, 4, 36, 36, 4, 4, 37 },
          { 35, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 37 },
          { 35, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 37 },
          { 35, 36, 7, 8, 36, 36, 36, 36, 36, 36, 36, 37 },
          { 51, 52, 23, 24, 52, 52, 52, 52, 52, 52, 52, 53 },
        },
      },
      {
        frontEave = 4,
        id = "gen2_forest_gate_side",
        roofBack = 8,
        roofCycle = { 8, 15 },
        roofFront = 8,
        roofRows = 48,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 18 },
          { 32, 33, 33, 33, 33, 33, 33, 33, 33, 33, 33, 34 },
          { 32, 33, 33, 33, 33, 33, 33, 33, 33, 33, 33, 34 },
          { 32, 33, 33, 33, 33, 33, 33, 33, 33, 33, 33, 34 },
          { 32, 33, 33, 33, 33, 33, 33, 33, 33, 33, 33, 34 },
          { 48, 49, 49, 49, 49, 49, 49, 49, 49, 49, 49, 50 },
          { 35, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 37 },
          { 35, 4, 4, 36, 36, 4, 4, 36, 36, 4, 4, 37 },
          { 35, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 37 },
          { 35, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 37 },
          { 35, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 37 },
          { 51, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 53 },
        },
      },
    },


    TILESET_BATTLE_TOWER_OUTSIDE = {
      {
        frontEave = 4,
        id = "gen2c_battle_tower",
        depth = 10,
        roofStrip = { left = 48, right = 111, source = 32 },
        roofBack = 8,
        roofCycle = { 8, 13 },
        roofFront = 8,
        roofRows = 32,
        seal = "n",
        slab = 4,
        tiles = {
          { 192, 193, 193, 193, 193, 193, 194, 131, 132, 133, 134, 132, 139, 197, 193, 193, 193, 193, 193, 198 },
          { 199, 200, 0, 0, 0, 0, 201, 147, 148, 149, 150, 148, 156, 202, 0, 0, 0, 0, 203, 204 },
          { 158, 174, 196, 196, 196, 196, 206, 131, 132, 133, 134, 132, 139, 207, 195, 195, 195, 195, 175, 157 },
          { 128, 158, 205, 205, 205, 205, 205, 147, 148, 149, 150, 148, 156, 205, 205, 205, 205, 205, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 158, 128, 129, 141, 141, 141, 130, 131, 132, 133, 134, 132, 139, 129, 141, 141, 141, 130, 140, 157 },
          { 128, 158, 144, 145, 145, 145, 146, 147, 148, 149, 150, 148, 156, 144, 145, 145, 145, 146, 157, 140 },
          { 128, 128, 129, 141, 167, 160, 0, 161, 162, 163, 164, 162, 165, 0, 166, 168, 141, 143, 140, 140 },
          { 187, 128, 129, 141, 169, 176, 177, 178, 178, 178, 178, 178, 178, 179, 180, 170, 142, 143, 140, 191 },
          { 6, 187, 188, 189, 171, 159, 208, 185, 181, 182, 181, 182, 185, 211, 173, 172, 189, 190, 191, 6 },
          { 6, 6, 6, 6, 6, 6, 209, 186, 183, 184, 183, 184, 186, 210, 6, 6, 6, 6, 6, 6 },
        },
      },
      {
        frontEave = 4,
        id = "gen2c_battle_tower_gate",
        roofBack = 2,
        roofCycle = { 2, 27 },
        roofFront = 4,
        roofRows = 32,
        slab = 4,
        tiles = {
          { 16, 17, 17, 17, 17, 17, 17, 18 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 13, 14, 14, 14, 14, 14, 14, 15 },
          { 10, 11, 11, 11, 11, 11, 11, 12 },
          { 26, 27, 27, 27, 27, 27, 27, 28 },
          { 26, 27, 27, 27, 27, 38, 38, 28 },
          { 26, 27, 55, 56, 27, 27, 27, 28 },
          { 1, 2, 57, 58, 2, 2, 2, 22 },
        },
      },
    },

    TILESET_MART = {
      {
        id = "gen2_mart_register",
        tiles = {
          { 62, 63 }, { 62, 63 }, { 32, 33 }, { 48, 49 },
          { 62, 63 }, { 62, 63 }, { 30, 47 }, { 26, 25 },
        },
        roofRows = 0, slab = 0, panes = false, seal = "nsew", support = 8,
        desk = { fascia = { 56, 58 }, base = { 59, 63 }, top = { 0, 55 }, depthPx = 56 },
        parts = {
          { kind = "upright", x = { 2, 13 }, top = { 29 }, facade = { 29, 31 }, z = 16, depth = 14 },
          { kind = "flat", x = { 0, 15 }, rows = { 0, 15 }, z = 16, at = 7 },
          { kind = "upright", x = { 3, 13 }, top = { 15 }, facade = { 16, 22 }, z = 16, depth = 7, rise = 2 },
          { kind = "flat", x = { 2, 13 }, rows = { 23, 28 }, z = 23, at = 10 },
        },
      },
    },

    TILESET_PLAYERS_ROOM = {
      {
        id = "gen2_room_pc",
        tiles = {
          { 11, 12, 2, 2 },
          { 27, 28, 66, 67 },
          { 43, 44, 82, 83 },
          { 48, 49, 49, 50 },
        },
        roofRows = 0, slab = 0, panes = false, seal = "nsew", keep = { 2 },
        parts = {
          { kind = "upright", x = { 1, 5 }, top = { 25 }, facade = { 25, 29 }, z = 7, depth = 4 },
          { kind = "upright", x = { 26, 30 }, top = { 25 }, facade = { 25, 29 }, z = 7, depth = 4 },
          { kind = "upright", x = { 1, 5 }, top = { 25 }, facade = { 25, 29 }, z = 24, depth = 4 },
          { kind = "upright", x = { 26, 30 }, top = { 25 }, facade = { 25, 29 }, z = 24, depth = 4 },
          { kind = "flat", x = { 0, 31 }, rows = { 24, 24 }, z = 6, at = 6, thick = 2 },
          { kind = "upright", x = { 0, 31 }, top = { 24 }, facade = { 24, 25 }, z = 7, depth = 22, rise = 5 },
          { kind = "upright", x = { 2, 13 }, top = { 0, 3 }, facade = { 4, 14 }, z = 8, depth = 10, rise = 7, stretch = true },
          { kind = "flat", x = { 2, 13 }, rows = { 16, 21 }, z = 20, at = 7 },
          { kind = "upright", x = { 16, 31 }, top = { 16 }, facade = { 16, 22 }, z = 15, depth = 11, rise = 7 },
          { kind = "flat", x = { 17, 20 }, rows = { 14, 14 }, z = 17, at = 14 },
          { kind = "flat", x = { 18, 21 }, rows = { 13, 13 }, z = 17, at = 15 },
          { kind = "flat", x = { 20, 23 }, rows = { 12, 12 }, z = 17, at = 16 },
          { kind = "flat", x = { 22, 25 }, rows = { 11, 11 }, z = 17, at = 17 },
          { kind = "flat", x = { 24, 27 }, rows = { 10, 10 }, z = 17, at = 18 },
          { kind = "flat", x = { 25, 28 }, rows = { 9, 9 }, z = 17, at = 19 },
          { kind = "flat", x = { 2, 13 }, rows = { 4, 4 }, z = 8, at = 16, thick = 9 },
          { kind = "flat", x = { 16, 31 }, rows = { 16, 16 }, z = 15, at = 12, thick = 5 },
        },
      },
    },

    TILESET_PLAYERS_HOUSE = {
      {
        id = "gen2_living_tv",
        tiles = { { 6, 7 }, { 22, 23 }, { 8, 9 } },
        roofRows = 0, slab = 0, panes = false, seal = "nsew",
        parts = {
          { kind = "upright", x = { 0, 15 }, top = { 16 }, facade = { 16, 23 }, z = 7, depth = 16 },
          { kind = "upright", x = { 0, 15 }, top = { 0, 4 }, facade = { 5, 15 }, z = 8, depth = 13, rise = 8, stretch = true },
          { kind = "flat", x = { 0, 15 }, rows = { 3, 3 }, z = 8, at = 17, thick = 9 },
          { kind = "flat", x = { 0, 15 }, rows = { 16, 16 }, z = 7, at = 6, thick = 6 },
        },
      },
      {
        id = "gen2_drawers",
        tiles = { { 14, 15 }, { 58, 59 } },
        roofRows = 0, slab = 0, panes = false, seal = "nsew",
        parts = {
          { kind = "upright", x = { 0, 15 }, top = { 0, 7 }, facade = { 8, 15 }, depth = 15, stretch = true },
          { kind = "flat", x = { 0, 15 }, rows = { 7, 7 }, z = 0, at = 6, thick = 6 },
        },
      },
      {
        id = "gen2_fridge",
        tiles = { { 10, 11 }, { 26, 27 }, { 42, 43 } },
        roofRows = 0, slab = 0, panes = false, seal = "nsew",
        parts = {
          { kind = "upright", x = { 1, 15 }, top = { 1, 5 }, facade = { 6, 23 }, z = 6, depth = 16, stretch = true },
          { kind = "flat", x = { 1, 15 }, rows = { 2, 2 }, z = 6, at = 16, thick = 16 },
        },
      },
      {
        id = "gen2_players_house_table",
        tiles = { { 35, 34, 34, 36 }, { 37, 21, 21, 53 }, { 37, 21, 21, 53 }, { 51, 50, 50, 52 }, { 28, 64, 64, 29 } },
        roofRows = 0, slab = 0, panes = false, seal = "nsew", depth = 4,
        parts = {
          { kind = "flat", x = { 0, 31 }, rows = { 0, 31 }, z = 0, at = 6, thick = 2 },
          { kind = "upright", x = { 1, 5 }, top = { 33 }, facade = { 33, 37 }, z = 2, depth = 4 },
          { kind = "upright", x = { 26, 30 }, top = { 33 }, facade = { 33, 37 }, z = 2, depth = 4 },
          { kind = "upright", x = { 1, 5 }, top = { 33 }, facade = { 33, 37 }, z = 26, depth = 4 },
          { kind = "upright", x = { 26, 30 }, top = { 33 }, facade = { 33, 37 }, z = 26, depth = 4 },
        },
      },
    },
  },
}

do
  local function upright(left, right, lid, face, last, z, depth, rise)
    return { kind = "upright", x = { left, right }, top = { lid, math.max(lid, face - 1) },
      facade = { face, last }, z = z, depth = depth, rise = rise, stretch = true }
  end

  local function flat(left, right, first, last, z, at, thick)
    return { kind = "flat", x = { left, right }, rows = { first, last }, z = z, at = at, thick = thick }
  end

  local function prop(set, name, tiles, parts, masked, support)
    local list = profile.buildings[set] or {}
    profile.buildings[set] = list
    list[#list + 1] = { id = "gen1_" .. name, tiles = tiles, parts = parts, support = support,
      roofRows = 0, slab = 0, panes = false, seal = not masked and "nsew" or nil }
  end

  local function shelf(set, name, tiles, face, depth)
    prop(set, name, tiles, {
      upright(0, #tiles[1] * 8 - 1, 0, face, #tiles * 8 - 1, #tiles * 8 - depth, depth),
    })
  end

  for _, set in ipairs({ "GYM", "DOJO" }) do
    shelf(set, set .. "_books", { { 41, 42 }, { 13, 14 }, { 13, 14 }, { 29, 30 } }, 8, 16)
    prop(set, set .. "_statue", { { 2, 56 }, { 18, 19 }, { 34, 35 }, { 50, 51 } }, {
      upright(0, 15, 16, 18, 31, 16, 16),
      upright(2, 13, 6, 6, 15, 19, 9, 14),
      upright(4, 11, 6, 6, 6, 21, 5, 24),
      upright(0, 15, 0, 0, 15, 27, 2, 14),
      upright(4, 11, 6, 7, 14, 28, 3, 15),
    }, true)
  end
  for _, set in ipairs({ "GATE", "MUSEUM" }) do
    shelf(set, set .. "_books", { { 7, 8 }, { 34, 35 }, { 34, 35 }, { 34, 35 } }, 8, 16)
  end
  prop("CEMETERY", "marker", { { 5, 6 }, { 21, 22 } }, {
    upright(1, 14, 12, 12, 15, 3, 11),
    upright(3, 12, 2, 4, 11, 6, 5, 4),
  })
  shelf("REDS_HOUSE_1", "reds_bookcase", { { 38, 41 }, { 48, 49 }, { 34, 35 }, { 50, 51 } }, 8, 16)
  prop("REDS_HOUSE_2", "bedroom_table", {
    { 38, 39, 39, 41 }, { 44, 42, 42, 43 }, { 60, 58, 58, 59 },
  }, {
    flat(0, 31, 0, 14, 0, 6, 3),
    flat(0, 31, 8, 15, 15, 6, 3),
    upright(0, 31, 16, 16, 18, 23, 1, 4),
    upright(1, 5, 19, 19, 22, 2, 22),
    upright(26, 30, 19, 19, 22, 2, 22),
    upright(6, 25, 19, 19, 20, 23, 1, 2),
  }, false, 7)
  prop("REDS_HOUSE_1", "reds_house_table", {
    { 38, 39, 40, 41 }, { 54, 55, 56, 57 }, { 44, 42, 42, 43 }, { 60, 58, 58, 59 },
  }, {
    flat(0, 31, 0, 4, 0, 6, 3),
    flat(0, 31, 16, 22, 5, 6, 3),
    flat(0, 31, 16, 22, 12, 6, 3),
    flat(0, 31, 16, 22, 19, 6, 3),
    upright(0, 31, 24, 24, 26, 26, 1, 4),
    upright(1, 5, 27, 27, 30, 2, 25),
    upright(26, 30, 27, 27, 30, 2, 25),
    upright(6, 25, 27, 27, 28, 26, 1, 2),
    flat(11, 20, 10, 13, 12, 7, 2),
    flat(12, 19, 14, 15, 16, 7, 2),
    flat(10, 15, 8, 11, 10, 9, 2),
    flat(16, 21, 5, 10, 9, 10, 3),
    flat(13, 18, 11, 14, 13, 9, 2),
  }, false, 7)
  shelf("HOUSE", "house_bookcase_bowls", { { 38, 41 }, { 14, 15 }, { 14, 15 }, { 30, 31 } }, 8, 16)
  shelf("HOUSE", "house_bookcase_books", { { 38, 41 }, { 48, 49 }, { 48, 49 }, { 30, 31 } }, 8, 16)
  shelf("MANSION", "mansion_trophy_case", { { 38, 41 }, { 40, 21 }, { 56, 87 }, { 50, 51 } }, 8, 16)
  shelf("MANSION", "mansion_bookcase", { { 38, 41 }, { 34, 35 }, { 50, 51 } }, 8, 16)
  shelf("MART", "glass_case", { { 90, 91 }, { 44, 45 }, { 46, 47 }, { 62, 63 } }, 8, 16)

  local function withPapers(row, z, y, parts)
    parts[#parts + 1] = flat(8, 16, row, row + 7, z, y)
    for i, radius in ipairs({ 0, 1, 2, 3, 3, 2, 1, 0 }) do
      parts[#parts + 1] = flat(19 - radius, 19 + radius, row + i - 1, row + i - 1, z + i - 1, y)
    end
    return parts
  end
  prop("LAB", "papers", {
    { 64, 65, 65, 66 }, { 80, 81, 81, 82 }, { 80, 72, 73, 82 }, { 83, 58, 58, 84 },
  }, withPapers(16, 13, 8, {
    flat(0, 31, 0, 15, 0, 7, 3),
    flat(0, 31, 8, 15, 16, 7, 3),
    upright(0, 31, 24, 24, 26, 24, 1, 5),
    upright(0, 4, 26, 26, 30, 2, 22),
    upright(27, 31, 26, 26, 30, 2, 22),
  }), false, 8)
  local wardenTop = upright(0, 31, 0, 16, 21, 0, 18)
  wardenTop.top[2] = 7
  prop("LAB", "warden_desk", {
    { 64, 65, 65, 66 }, { 80, 72, 73, 82 }, { 6, 7, 8, 9 }, { 22, 23, 38, 1 },
  }, withPapers(8, 6, 6, {
    wardenTop,
    flat(0, 17, 18, 18, 17, 2, 3),
    upright(4, 15, 20, 26, 31, 22, 10),
    flat(4, 4, 21, 22, 22, 5),
    flat(15, 15, 21, 22, 22, 5),
  }))
  for _, fixture in ipairs(profile.buildings.POKECENTER) do
    if fixture.id == "center_heal_machine_w" or fixture.id == "center_heal_machine_e" then
      fixture.wall = nil
    end
  end
  for _, set in ipairs({ "POKECENTER", "MART" }) do
    local list = profile.tilesets[set].figures
    list[#list + 1] = {
      w = 1, depth = 4, tiles = { 10 }, under = { 8 },
      pixels = {
        "........", "........", "...XXX..", "..XXXXX.",
        ".XXXXXXX", ".XXXXXXX", "..XXXXX.", "...XXX..",
      },
    }
  end
  prop("HOUSE", "fallen_plant", {
    { 42, 43, 44, 37 }, { 12, 13, 53, 56 },
  }, {
    flat(0, 16, 0, 15, 0, 2, 3),
    flat(3, 13, 3, 12, 3, 3, 4),
    flat(14, 22, 8, 11, 8, 3, 4),
    upright(19, 30, 2, 7, 13, 4, 7),
  }, true)
  local tilted = {
    upright(1, 3, 8, 9, 11, 6, 4),
    upright(11, 13, 8, 9, 11, 6, 4),
    upright(6, 9, 12, 13, 15, 10, 4),
  }
  for i, inset in ipairs({ 5, 4, 3, 2, 1, 1, 2, 3, 4, 5, 6, 6 }) do
    tilted[#tilted + 1] = flat(inset, 14 - inset, i + 1, i + 1, i + 1, 4, 2)
  end
  prop("HOUSE", "tilted_stool", { { 28, 29 }, { 68, 69 } }, tilted, true, 5)
  prop("HOUSE", "damaged_table", {
    { 38, 39, 39, 41 }, { 54, 47, 47, 57 }, { 80, 81, 47, 57 }, { 82, 83, 58, 59 },
  }, {
    flat(0, 31, 0, 23, 0, 6, 3),
    upright(0, 31, 24, 24, 30, 24, 2),
    upright(26, 30, 27, 27, 30, 2, 22),
  }, false, 7)
  local diner = { flat(0, 31, 7, 17, 7, 7, 2) }
  for row = 0, 6 do
    local inset = 7 - row
    diner[#diner + 1] = flat(inset, 31 - inset, row, row, row, 7, 2)
    diner[#diner + 1] = flat(inset, 31 - inset, 24 - row, 24 - row, 24 - row, 7, 2)
  end
  for y, inset in ipairs({ 12, 11, 10, 9, 8, 8 }) do
    diner[#diner + 1] = upright(inset, 31 - inset, 32 - y, 32 - y, 32 - y, 6, 19, y - 1)
  end
  for _, top in ipairs({ 55, 90 }) do
    prop("LOBBY", top == 55 and "diner" or "diner_alias", {
      { 9, 39, 39, 25 }, { 54, top, top, 57 }, { 70, top, top, 71 }, { 85, 86, 87, 55 },
    }, diner, false, 8)
  end

  local function stock(set, name, tiles, depth)
    local last = #tiles * 8 - 1
    local z = last + 1 - depth
    local parts = {
      upright(0, 31, 7, 8, last, z, depth),
      upright(0, 31, 7, 2, 6, z + 3, 8, last - 7),
      upright(1, 30, 7, 1, 1, z + 3, 8, last - 2),
    }
    local tops = set == "LOBBY" and { { 3, 7 }, { 11, 13 }, { 15, 17 }, { 19, 23 }, { 26, 29 } }
      or { { 3, 7 }, { 11, 14 }, { 19, 22 }, { 26, 29 } }
    for _, span in ipairs(tops) do
      parts[#parts + 1] = upright(span[1], span[2], 7, 0, 0, z + 3, 8, last - 1)
    end
    prop(set, name, tiles, parts)
  end
  stock("MART", "shop_stock", {
    { 64, 65, 65, 67 }, { 80, 81, 81, 83 }, { 68, 69, 69, 71 }, { 84, 85, 85, 87 },
  }, 18)
  stock("MART", "shop_back", { { 64, 65, 65, 67 }, { 80, 81, 81, 83 } }, 14)
  stock("LOBBY", "department_stock", {
    { 42, 43, 44, 45 }, { 58, 59, 60, 61 }, { 64, 65, 66, 67 }, { 80, 81, 82, 83 },
  }, 18)
  shelf("LAB", "lab_books", { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 40, 41 } }, 8, 16)
  shelf("LAB", "lab_machine", { { 64, 66 }, { 10, 11 }, { 10, 11 }, { 26, 27 } }, 8, 16)
  local slots = { { 38, 41 } }
  for i = 2, 10 do slots[i] = { 54, 57 } end
  for i = 11, 13 do slots[i] = { 75, 76 } end
  slots[14] = { 77, 78 }
  local body = upright(0, 15, 0, 96, 111, 0, 112)
  body.top = { 0, 79 }
  local machines = { body }
  for z = 15, 95, 16 do
    for _, edge in ipairs({ 0, 15 }) do
      machines[#machines + 1] = flat(edge, edge, 0, 0, z, 14, 15)
    end
  end
  prop("LOBBY", "slots", slots, machines)
  prop("LOBBY", "phone", { { 2, 3 }, { 18, 19 }, { 34, 35 }, { 50, 51 } }, {
    upright(0, 15, 16, 16, 31, 13, 18),
    upright(3, 12, 1, 2, 15, 16, 10, 16),
    flat(4, 11, 0, 0, 16, 29),
    upright(13, 13, 2, 2, 14, 25, 1, 17),
    upright(1, 5, 3, 3, 11, 24, 3, 20),
    upright(2, 4, 2, 2, 2, 24, 3, 29),
    upright(2, 4, 12, 12, 12, 24, 3, 19),
  })
  prop("LOBBY", "display", { { 14, 15 }, { 30, 31 }, { 34, 35 }, { 50, 51 } }, {
    upright(0, 15, 16, 16, 31, 13, 18),
    upright(0, 15, 3, 4, 15, 15, 13, 16),
  })
  prop("LOBBY", "demo_counter", { { 39, 39 }, { 55, 55 }, { 21, 21 } }, {
    upright(0, 15, 16, 16, 23, 0, 24),
  }, false, 8)
  for _, last in ipairs({ 21, 49 }) do
    prop("LOBBY", "demo_" .. last, { { 14, 15 }, { 30, 31 }, { 21, last } }, {
      upright(0, 15, 16, 16, 23, 0, 24),
      upright(0, 15, 3, 4, 15, 4, 13, 8),
    })
  end
  for _, left in ipairs({ 48, 21 }) do
    prop("LOBBY", "console_" .. left, { { 36, 37 }, { 52, 53 }, { left, 21 } }, {
      upright(0, 15, 16, 16, 23, 0, 24),
      upright(2, 10, 1, 5, 9, 3, 10, 8),
      upright(7, 7, 11, 11, 11, 13, 3, 8),
      flat(12, 13, 8, 8, 13, 8),
      flat(11, 14, 9, 9, 14, 8),
      flat(10, 15, 10, 10, 15, 8),
      flat(7, 15, 11, 11, 16, 8),
      flat(8, 14, 12, 12, 17, 8),
      flat(8, 12, 13, 13, 18, 8),
      flat(9, 12, 14, 14, 19, 8),
      flat(10, 11, 15, 15, 20, 8),
    }, false, 8)
  end

  local function workstation(set, tiles)
    local parts = {
      upright(0, 31, 14, 15, 21, 0, 19),
      flat(0, 17, 18, 18, 18, 2, 3),
      flat(3, 15, 3, 7, 5, 7),
      flat(4, 15, 8, 13, 10, 7),
      upright(4, 15, 20, 26, 31, 22, 10),
      flat(4, 4, 21, 22, 22, 5),
      flat(15, 15, 21, 22, 22, 5),
    }
    for z = 6, 14 do parts[#parts + 1] = flat(19, 27, 14, 14, z, 13, 8) end
    for i, row in ipairs({ 4, 5, 5, 6, 6, 7, 7, 7, 5 }) do
      parts[#parts + 1] = upright(18 + i, 18 + i, row, row, row + 6, 14, 1, 6)
    end
    prop(set, set .. "_workstation", tiles, parts)
  end
  workstation("LAB", { { 2, 3, 4, 5 }, { 18, 19, 20, 21 }, { 6, 7, 8, 9 }, { 22, 23, 38, 1 } })
  workstation("MANSION", { { 36, 37, 52, 53 }, { 64, 65, 66, 67 }, { 2, 3, 85, 86 }, { 18, 19, 17, 17 } })
  prop("LAB", "LAB_seat", { { 14, 15 }, { 30, 31 } }, {
    upright(2, 13, 2, 8, 13, 3, 11),
  }, true, 6)
  for _, set in ipairs({ "GATE", "MUSEUM", "LOBBY" }) do
    local lobby = set == "LOBBY"
    local tiles = lobby and { { 7, 8 }, { 23, 24 } } or { { 2, 3 }, { 18, 19 } }
    prop(set, set .. "_seat", tiles, {
      upright(2, 13, lobby and 4 or 5, lobby and 10 or 11, lobby and 14 or 15, 3, 11),
    }, true, 5)
  end
  for _, set in ipairs({ "CEMETERY", "FACILITY", "GATE" }) do
    local tiles = set == "GATE" and { { 14, 15 }, { 30, 31 }, { 50, 51 } }
      or { { 39, 47 }, { 55, 63 }, { 61, 62 } }
    prop(set, set .. "_statue", tiles, {
      upright(0, 15, 16, 17, 23, 8, 16),
      upright(2, 13, 6, 6, 15, 11, 9, 7),
      upright(4, 11, 6, 6, 6, 13, 5, 17),
      upright(0, 15, 0, 0, 15, 19, 2, 7),
      upright(4, 11, 6, 7, 14, 20, 3, 8),
    }, true)
  end
  shelf("LAB", "lab_bank", { { 69, 69 }, { 85, 85 }, { 10, 11 }, { 26, 27 } }, 1, 16)
  for _, column in ipairs({ { 69, 85, 74, 90 }, { 70, 86, 75, 91 }, { 59, 59, 59, 59 } }) do
    shelf("LAB", "lab_column_" .. column[1], {
      { column[1] }, { column[2] }, { column[3] }, { column[4] },
    }, 1, 16)
  end
  prop("INTERIOR", "transporter", {
    { 7, 8, 9, 10 }, { 23, 24, 25, 26 }, { 39, 40, 41, 42 }, { 55, 56, 57, 58 },
    { 80, 1, 2, 15 },
  }, {
    upright(0, 31, 0, 14, 39, 7, 25),
    upright(4, 27, 13, 14, 39, 32, 4),
    upright(10, 21, 13, 14, 39, 36, 2),
  })
  local bed = {
    upright(0, 15, 0, 2, 9, 0, 3),
    flat(0, 15, 8, 23, 3, 4, 5),
    flat(0, 15, 17, 23, 19, 4, 5),
    flat(2, 13, 4, 8, 4, 6, 2),
    upright(0, 15, 24, 26, 31, 26, 5),
  }
  prop("FACILITY", "bed", { { 40, 41 }, { 56, 57 }, { 56, 57 }, { 25, 26 } }, bed)
  for _, set in ipairs({ "MANSION", "REDS_HOUSE_2" }) do
    prop(set, set .. "_bed", { { 45, 46 }, { 61, 62 }, { 61, 62 }, { 63, 47 } }, bed)
  end
  local function smallTable(leg, ...)
    return {
      flat(0, 31, 0, 7, 0, 6, 3),
      flat(0, 31, 2, 7, 8, 6, 3),
      flat(0, 31, 2, 3, 14, 6, 3),
      upright(0, 31, 24, 24, 26, 24, 1, 4),
      upright(1, leg, 27, 27, 30, 2, 22),
      upright(31 - leg, 30, 27, 27, 30, 2, 22),
      ...
    }
  end
  prop("HOUSE", "book_table", {
    { 38, 39, 39, 41 }, { 70, 71, 47, 57 }, { 86, 87, 47, 57 }, { 60, 58, 58, 59 },
  }, smallTable(5,
    flat(0, 31, 2, 7, 16, 6, 3),
    flat(0, 31, 2, 3, 22, 6, 3),
    upright(6, 25, 27, 27, 28, 22, 2, 2),
    flat(5, 12, 8, 10, 8, 7),
    flat(13, 13, 9, 9, 9, 7),
    flat(3, 7, 12, 12, 12, 7),
    flat(9, 13, 12, 12, 12, 7),
    flat(2, 14, 13, 20, 13, 7),
    flat(3, 13, 21, 21, 21, 7)), false, 6)

  prop("CLUB", "trade", { { 71, 72, 73, 74 }, { 23, 24, 23, 24 } }, {
    upright(0, 31, 0, 8, 15, 4, 9),
    flat(3, 10, 1, 6, 5, 8),
    flat(21, 28, 1, 6, 5, 8),
  })
  local battle = {
    upright(7, 24, 22, 22, 23, 9, 12),
    upright(0, 31, 19, 19, 21, 8, 14, 2),
    flat(0, 7, 8, 18, 9, 5),
    flat(24, 31, 8, 18, 9, 5),
    upright(12, 19, 20, 0, 18, 10, 11, 5),
  }
  for i, row in ipairs({ 6, 4, 2, 1 }) do
    for _, x in ipairs({ 7 + i, 24 - i }) do
      battle[#battle + 1] = upright(x, x, 20, row, 18, 10, 11, 5)
    end
  end
  prop("CLUB", "battle", { { 15, 64, 65, 15 }, { 59, 60, 61, 62 }, { 55, 56, 57, 58 } }, battle)
  prop("CAVERN", "cave_sign", { { 14, 15 }, { 30, 31 } }, {
    upright(6, 9, 12, 12, 15, 5, 4),
    upright(0, 15, 2, 2, 11, 7, 4, 4),
    upright(7, 8, 0, 0, 1, 7, 2, 14),
  })
  prop("FOREST", "stump", { { 2, 3 }, { 18, 19 } }, {
    upright(1, 14, 12, 13, 14, 6, 5),
    upright(2, 13, 10, 11, 14, 5, 7),
    upright(3, 12, 5, 9, 15, 4, 8),
    upright(5, 10, 3, 9, 15, 3, 10),
  })
  prop("CLUB", "bike", { { 11, 12, 14 }, { 27, 28, 9 } }, {
    upright(0, 23, 0, 0, 15, 6, 4),
  }, true)
  prop("CLUB", "bike_counter", { { 54, 16, 16, 5 }, { 23, 24, 23, 24 } }, {
    flat(0, 31, 0, 7, 0, 7, 8),
    flat(0, 31, 2, 7, 8, 7, 8),
    upright(0, 31, 7, 8, 15, 14, 2),
  })
  prop("GATE", "binoculars", { { 36, 36 }, { 52, 52 }, { 57, 57 } }, {
    upright(1, 6, 17, 18, 23, 12, 6),
    upright(9, 14, 17, 18, 23, 12, 6),
    upright(3, 4, 13, 13, 20, 13, 3, 4),
    upright(11, 12, 13, 13, 20, 13, 3, 4),
    upright(1, 6, 1, 9, 14, 6, 13, 11),
    upright(9, 14, 1, 9, 14, 6, 13, 11),
  }, true)

  local function plant(set, tiles)
    local entry = profile.tilesets[set] or {}
    profile.tilesets[set] = entry
    entry.trees = {
      { id = "palm", tiles = tiles, palm = true, stem = 16, rise = 16, ground = set == "HOUSE" and 1 or false },
    }
  end
  plant("POKECENTER", { { 32, 33 }, { 48, 49 }, { 34, 35 }, { 50, 51 } })
  plant("REDS_HOUSE_2", { { 68, 69 }, { 8, 9 }, { 70, 71 }, { 24, 25 } })
  plant("MANSION", { { 68, 69 }, { 8, 9 }, { 70, 71 }, { 24, 25 } })
  plant("MART", { { 32, 33 }, { 48, 49 }, { 34, 35 }, { 50, 51 } })
  plant("HOUSE", { { 10, 11 }, { 8, 9 }, { 26, 27 }, { 24, 25 } })
  plant("FACILITY", { { 5, 6 }, { 21, 22 }, { 7, 15 }, { 23, 31 } })
  plant("LAB", { { 44, 45 }, { 60, 61 }, { 46, 47 }, { 62, 63 } })
  plant("BEACH_HOUSE", { { 68, 69 }, { 8, 9 }, { 70, 71 }, { 24, 25 } })
  for _, set in ipairs({ "GATE", "FOREST_GATE", "MUSEUM" }) do
    plant(set, { { 5, 6 }, { 21, 22 }, { 37, 38 }, { 53, 54 } })
  end
  local printerDesk = upright(0, 15, 15, 22, 31, 7, 24)
  printerDesk.top[2] = 15
  prop("BEACH_HOUSE", "printer", { { 64, 65 }, { 32, 33 }, { 66, 67 }, { 50, 51 } }, {
    printerDesk,
    upright(2, 13, 0, 4, 14, 9, 13, 10),
    flat(2, 13, 16, 21, 22, 10),
  })
  prop("BEACH_HOUSE", "table", {
    { 38, 39, 39, 41 }, { 54, 55, 56, 57 }, { 44, 42, 42, 43 }, { 60, 58, 58, 59 },
  }, smallTable(4,
    flat(0, 31, 16, 23, 16, 6, 3),
    flat(13, 18, 8, 8, 8, 7),
    flat(12, 19, 9, 9, 9, 7),
    flat(11, 20, 10, 13, 10, 7),
    flat(12, 19, 14, 14, 14, 7),
    flat(13, 18, 15, 15, 15, 7)), false, 6)
  prop("BEACH_HOUSE", "seat", { { 2, 3 }, { 18, 19 } }, {
    upright(2, 13, 5, 11, 14, 3, 11),
  }, true)
  prop("MUSEUM", "shuttle", {
    { 64, 65, 66, 67, 68, 69 }, { 80, 81, 82, 82, 84, 85 },
    { 86, 87, 88, 89, 90, 91 }, { 50, 51, 50, 51, 50, 51 },
  }, {
    upright(0, 47, 24, 24, 31, 4, 25),
    flat(0, 47, 0, 23, 4, 9, 2),
    flat(2, 45, 8, 15, 12, 12, 3),
  }, true)
  local function displayBase(right, face, z, depth)
    local part = upright(0, right, 0, face, face + 7, z, depth)
    part.top[2] = 7
    part.stretch = false
    return part
  end
  for _, rock in ipairs({ 70, 46 }) do
    local edge = rock == 70 and 71 or 46
    local parts = {
      displayBase(63, 24, 0, 32),
      upright(2, 2, 6, 6, 6, 8, 23, 7),
      upright(17, 30, 16, 16, 23, 26, 2, 8),
    }
    local first = rock == 70 and { 4, 2, 1, 0, 0, 1, 3, 1, 0, 1, 0, 1, 0, 1, 2, 3 }
      or { 3, 2, 2, 1, 1, 1, 2, 3 }
    local last = rock == 70 and { 5, 7, 7, 5, 7, 7, 6, 7, 6, 7, 6, 7, 6, 7, 7, 6 }
      or { 5, 6, 7, 7, 7, 7, 7, 6 }
    for _, x in ipairs({ 8, 40 }) do
      for col = 0, 15 do
        local i = col % #first + 1
        local z = 8 + math.floor(first[i] / 2)
        local sample = upright(x + col, x + col, 7, 8 + first[i], 8 + last[i], z, 13 - z, 15 - last[i])
        sample.top[2] = 7
        parts[#parts + 1] = sample
      end
    end
    prop("MUSEUM", "exhibit_" .. rock, {
      { 39, 40, 40, 40, 40, 40, 40, 25 }, { 48, rock, edge, 58, 58, rock, edge, 44 },
      { 49, 60, 83, 63, 60, 60, 60, 44 }, { 50, 51, 50, 51, 50, 51, 50, 51 },
    }, parts)
  end
  local goods = {
    displayBase(31, 24, 0, 32),
    upright(2, 2, 6, 6, 6, 8, 23, 7),
    upright(9, 22, 16, 16, 23, 26, 2, 8),
  }
  for _, x in ipairs({ 8, 16 }) do
    goods[#goods + 1] = upright(x + 2, x + 5, 10, 8, 15, 6, 7, 8)
    for _, side in ipairs({ x + 1, x + 6 }) do
      goods[#goods + 1] = upright(side, side, 10, 9, 15, 7, 6, 8)
    end
    for _, side in ipairs({ x, x + 7 }) do
      goods[#goods + 1] = upright(side, side, 10, 10, 14, 8, 4, 9)
    end
  end
  prop("LAB", "warden_case", {
    { 87, 88, 88, 89 }, { 28, 71, 71, 29 }, { 36, 24, 25, 37 }, { 42, 34, 34, 43 },
  }, goods)
  prop("POKECENTER", "counter_gate", { { 90, 91 }, { 25, 24 } }, {
    upright(0, 15, 0, 8, 15, 0, 16),
  })
  for _, tile in ipairs({ 20, 40 }) do
    prop("MART", "divider_" .. tile, { { 90, 91 }, { tile, 40 } }, {
      upright(0, 15, 8, 8, 15, 0, 16),
      upright(0, 15, 0, 8, 15, 0, 16, 8),
    })
  end
  local saleCase = upright(0, 15, 0, 8, 31, 16, 16)
  saleCase.top = { 0, 0 }
  prop("MART", "sale", {
    { 40, 40 }, { 78, 79 }, { 76, 77 }, { 23, 29 }, { 90, 91 }, { 25, 24 },
  }, {
    saleCase,
    upright(0, 15, 32, 40, 47, 32, 16),
  })
  prop("MART", "sale_case", {
    { 40, 40 }, { 78, 79 }, { 76, 77 }, { 23, 29 },
  }, { saleCase })
  shelf("MANSION", "mansion_books", { { 38, 41 }, { 34, 35 }, { 34, 35 }, { 50, 51 } }, 8, 16)
  shelf("SHIP", "captain_books", { { 9, 12 }, { 54, 43 }, { 54, 43 }, { 54, 43 } }, 8, 16)
  for _, lower in ipairs({ false, true }) do
    prop("SHIP", lower and "lower_bed" or "cabin_bed", {
      { 70, 71 }, { 86, 87 }, { 86, 87 }, lower and { 59, 60 } or { 86, 87 },
    }, {
      flat(0, 15, 0, 23, 0, 4, 5),
      flat(2, 13, 1, 6, 1, 6, 2),
      upright(0, 15, 23, 27, 31, 24, 7),
    })
  end
  local function outcrop(set, tiles, name)
    prop(set, set .. name, tiles, {
      upright(1, 14, 2, 12, 15, 3, 11),
      upright(2, 13, 1, 8, 11, 2, 10, 4),
      flat(4, 11, 1, 7, 3, 9, 2),
    })
  end
  outcrop("GYM", { { 7, 8 }, { 23, 24 } }, "_boulder")
  local function monument(name, tiles, base, y, z)
    prop("PLATEAU", name, tiles, {
      base,
      upright(2, 13, 6, 6, 15, z, 9, y),
      upright(4, 11, 6, 6, 6, z + 2, 5, y + 10),
      upright(0, 15, 0, 0, 15, z + 8, 2, y),
      upright(4, 11, 6, 7, 14, z + 9, 3, y + 1),
    }, true)
  end
  monument("PLATEAU_statue", { { 16, 18 }, { 40, 41 }, { 21, 22 }, { 48, 49 } },
    upright(0, 15, 16, 18, 31, 16, 16), 14, 19)
  for _, last in ipairs({ { 21, 22 }, { 48, 49 } }) do
    monument("pillar_" .. last[1], { { 37, 38 }, { 40, 41 }, { 21, 22 }, { 5, 6 }, { 5, 6 }, last },
      upright(0, 15, 26, 16, 47, 0, 48), 32, 34)
  end
  monument("wall_statue", { { 37, 38 }, { 40, 41 }, { 46, 47 }, { 46, 47 }, { 46, 47 }, { 46, 47 } },
    upright(0, 15, 16, 16, 47, 0, 48), 32, 3)
  local function boulder(set, tiles, left, right)
    prop(set, set .. "_boulder", tiles, {
      upright(left, right, 10, 11, 13, 3, 11),
      upright(2, 13, 2, 6, 10, 3, 11, 3),
      flat(4, 11, 1, 7, 3, 9, 2),
    })
  end
  boulder("PLATEAU", { { 42, 43 }, { 34, 29 } }, 4, 13)
  boulder("FACILITY", { { 83, 84 }, { 54, 38 } }, 3, 13)
  boulder("LAB", { { 50, 51 }, { 67, 68 } }, 2, 12)
  for _, set in ipairs({ "SHIP", "CLUB" }) do
    local parts = { upright(5, 10, 10, 11, 15, 5, 5) }
    local tiles = set == "SHIP" and { { 7, 8 }, { 23, 24 } } or { { 42, 43 }, { 38, 39 } }
    local pads = set == "SHIP" and { 4, 3, 2, 2, 2, 2, 2, 3, 4 } or { 6, 4, 3, 2, 2, 2, 2, 3, 4 }
    for i, pad in ipairs(pads) do
      local row = (set == "SHIP" and 1 or 3) + i
      parts[#parts + 1] = flat(pad, 15 - pad, row, row, i + 1, 5, 2)
    end
    prop(set, set .. "_round_seat", tiles, parts, false, 6)
  end
  local function cup(parts, x, row, z)
    parts[#parts + 1] = upright(x + 2, x + 4, row, row + 4, row + 7, z, 6, 8)
    for _, side in ipairs({ x + 1, x + 5 }) do
      parts[#parts + 1] = upright(side, side, row + 1, row + 4, row + 6, z + 1, 5, 9)
    end
    parts[#parts + 1] = upright(x, x, row + 2, row + 3, row + 5, z + 2, 4, 9)
    parts[#parts + 1] = upright(x + 6, x + 6, row + 2, row + 4, row + 6, z + 2, 3, 9)
    parts[#parts + 1] = upright(x + 7, x + 7, row + 3, row + 3, row + 5, z + 2, 2, 9)
  end
  local function dish(parts, row, z)
    for i, pad in ipairs({ 5, 3, 2, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 2, 3, 5 }) do
      parts[#parts + 1] = flat(8 + pad, 23 - pad, row + i - 1, row + i - 1, z + i - 1, 8)
    end
  end
  local board, mug = { 9, 10, 10, 12 }, { 25, 26, 44, 28 }
  local rim, foot = { 25, 44, 44, 28 }, { 11, 59, 60, 11 }
  local function shipTop(right, face)
    return displayBase(right, face, 0, face + 7)
  end
  local small = { shipTop(31, 24) }
  cup(small, 8, 8, 12)
  prop("SHIP", "tea_table", { board, mug, rim, foot }, small)
  local function worktop(depth)
    local parts = { flat(0, 31, 0, 7, 0, 7, 8) }
    for z = 8, depth - 1 do parts[#parts + 1] = flat(0, 31, 7, 7, z, 7, 8) end
    return parts
  end
  local short = worktop(16)
  cup(short, 8, 8, 6)
  prop("SHIP", "short_table", { board, mug }, short)
  local ship = profile.buildings.SHIP
  ship[#ship].maps = { "SS_ANNE_1F_ROOMS" }
  prop("SHIP", "logbook", {
    { 9, 10, 10, 10, 10, 12 }, { 25, 44, 68, 69, 44, 28 },
    { 25, 44, 44, 44, 44, 28 }, { 59, 60, 11, 11, 59, 60 },
  }, {
    shipTop(47, 24),
    flat(16, 31, 8, 15, 10, 8),
  })
  local meal, plate, second = { 25, 64, 65, 28 }, { 25, 80, 81, 28 }, { 25, 44, 26, 28 }
  local mess = { shipTop(31, 88) }
  cup(mess, 8, 8, 10)
  for _, row in ipairs({ 16, 48 }) do
    dish(mess, row, row)
    cup(mess, 16, row + 16, row + 17)
  end
  prop("SHIP", "mess", { board, mug, meal, plate, second, rim, meal, plate, second, rim, rim, foot }, mess)
  local service = worktop(32)
  dish(service, 8, 4)
  cup(service, 16, 24, 23)
  prop("SHIP", "service", {
    { 10, 10, 10, 10 }, { 44, 64, 65, 44 }, { 44, 80, 81, 44 }, { 44, 44, 26, 44 },
  }, service)
  local range = worktop(32)
  range[#range + 1] = flat(8, 23, 8, 23, 8, 8)
  prop("SHIP", "range", {
    { 10, 10, 10, 10 }, { 44, 53, 53, 44 }, { 44, 53, 53, 44 }, { 44, 44, 44, 44 },
  }, range)
  local drawers = { displayBase(31, 16, 2, 21) }
  cup(drawers, 8, 8, 9)
  prop("SHIP", "cabin_drawers", { { 9, 10, 10, 12 }, { 25, 26, 44, 28 }, { 11, 11, 11, 11 } }, drawers)
  prop("SHIP", "captain_chair", { { 84, 85 }, { 66, 67 }, { 23, 24 } }, {
    upright(2, 13, 10, 17, 23, 9, 13),
    upright(3, 12, 0, 1, 10, 7, 3, 7),
  }, true)
end

do
  local north = {
    gen2_kanto_center_north = "ROUTE_9",
    gen2_kanto_gate_south = "SAFFRON_CITY",
    gen2_kanto_tower_clipped = "ROUTE_10_SOUTH",
  }
  local list = profile.buildings.TILESET_KANTO
  for i = 1, #list do
    local south = list[i]
    local map = north[south.id]
    if map then
      list[#list + 1] = {
        id = south.id .. "_rear", maps = { map },
        tiles = south.topRows, bottomRows = south.tiles,
        roofRows = south.roofRows, roofCycle = south.roofCycle,
        roofBack = south.roofBack, roofFront = 0, frontEave = 0, slab = south.slab,
      }
      south.joinBack, south.roofBack = true, 0
    end
  end
end

do
  local extra = profile.buildings.TILESET_JOHTO_MODERN
  local shared = profile.buildings.TILESET_JOHTO
  local merged = {}
  for i = 1, #extra do merged[#merged + 1] = extra[i] end
  for i = 1, #shared do merged[#merged + 1] = shared[i] end
  profile.buildings.TILESET_JOHTO_MODERN = merged
end

local tilesets = profile.tilesets
tilesets.TILESET_DARK_CAVE = tilesets.TILESET_CAVE
for _, id in ipairs({ "BETA", "KABUTO", "OMANYTE", "AERODACTYL" }) do
  tilesets["TILESET_" .. id .. "_WORD_ROOM"] = tilesets.TILESET_HO_OH_WORD_ROOM
end

do
  local small = { id = "kanto_tree", tiles = { { 64, 65 }, { 80, 81 } }, stem = 3, rise = 5, ground = 44 }
  local cut = { id = "cut_tree", tiles = { { 45, 46 }, { 61, 62 } }, stem = 7, rise = 7, fork = true, ground = 44 }
  tilesets.OVERWORLD.trees = { small, cut }
  tilesets.TILESET_KANTO.trees = { small, cut }
  tilesets.FOREST.trees = {
    { id = "viridian_tree", stem = 6, rise = 9, ground = 48, tiles = {
      { 4, 5, 6, 7 }, { 35, 21, 22, 23 }, { 36, 37, 38, 39 }, { 0, 53, 54, 48 },
    } },
  }
  tilesets.GYM.trees = {
    { id = "gym_cut", tiles = small.tiles, stem = 7, rise = 7, fork = true, ground = 43 },
    { id = "gym_bush", tiles = { { 44, 45 }, { 46, 47 } }, stem = 3, rise = 3, ground = 43 },
  }
  tilesets.TILESET_TRAIN_STATION.trees = {
    { id = "celadon_bush", tiles = { { 76, 77 }, { 92, 93 } }, stem = 3, rise = 3, ground = 87 },
  }
  tilesets.TILESET_ELITE_FOUR_ROOM.trees = {
    { id = "koga_tree", tiles = { { 11, 12, 13 }, { 27, 28, 29 }, { 46, 47, 10 } },
      stem = 7, rise = 8, inset = 6, ground = 31, crownScale = 1.15 },
  }
  local function pine(id, mid)
    local rows = { { 30, 31 }, { 62, 63 } }
    if mid then rows = { rows[1], mid, mid, rows[2] } end
    return { id = id, tiles = rows, stem = 3, trimRoot = 1, rise = 6, ground = 5 }
  end
  local short = pine("headbutt")
  local johto = { pine("pine", { 46, 47 }), short }
  for _, spec in ipairs({ { 0x5b, 2, 0 }, { 0x5f, 2, 2 }, { 0x63, 0, 2 }, { 0x67, 0, 0 } }) do
    johto[#johto+1] = {
      id = "johto_cut_" .. spec[1], blockIds = { [spec[1]] = true }, blockOffset = { spec[2], spec[3] },
      tiles = { { 19, 21 }, { 69, 29 } }, stem = 7, rise = 7, fork = true, ground = 5,
    }
  end
  tilesets.TILESET_JOHTO.trees = johto
  local modern = { pine("modern_pine", { 19, 21 }), short }
  tilesets.TILESET_JOHTO_MODERN.trees = modern
  tilesets.TILESET_BATTLE_TOWER_OUTSIDE.trees = modern
  local canopy = { { 12, 13, 14, 15 }, { 28, 29, 30, 31 }, { 44, 45, 46, 47 }, { 60, 61, 62, 63 } }
  tilesets.TILESET_FOREST.trees = {
    { id = "ilex_tree", tiles = canopy, stem = 8, rise = 10, inset = 8, ground = 5 },
    { id = "ilex_headbutt", tiles = { { 38, 39 }, { 54, 55 } }, stem = 3, trimRoot = 1, rise = 6, ground = 5 },
    { id = "ilex_cut", tiles = { { 40, 57 }, { 56, 58 } }, stem = 7, rise = 7, fork = true, ground = 5 },
  }
  tilesets.TILESET_PARK.trees = {
    { id = "park_tree", tiles = canopy, stem = 15, rise = 10, inset = 8, ground = 1, crownScale = 1.25 },
  }
end

local function without(base, drop)
  local gone, out = {}, {}
  for _, t in ipairs(drop) do gone[t] = true end
  for k, v in pairs(base) do
    if type(v) == "table" and v[1] ~= nil and type(v[1]) == "number" then
      local list = {}
      for _, t in ipairs(v) do
        if not gone[t] then list[#list + 1] = t end
      end
      out[k] = list
    else
      out[k] = v
    end
  end
  return out
end

-- gfx/tilesets/radio_tower.png
tilesets["TILESET_RADIO_TOWER@crystal"] = without(tilesets.TILESET_RADIO_TOWER,
  { 68, 69, 91, 92 })
tilesets["TILESET_PARK@crystal"] = without(tilesets.TILESET_PARK, { 95 })

do
  local function upright(left, right, top, face, last, z, depth, rise)
    return { kind = "upright", x = { left, right }, top = { top, math.max(top, face - 1) },
      facade = { face, last }, z = z, depth = depth, rise = rise, stretch = true }
  end

  local function flat(left, right, first, last, z, at, thick)
    return { kind = "flat", x = { left, right }, rows = { first, last }, z = z, at = at, thick = thick }
  end

  local function prop(set, name, tiles, parts, masked, support, maps)
    local key = "TILESET_" .. set
    local entry, floor = profile.tilesets[key]
    if set == "GAME_CORNER" or set == "LIGHTHOUSE" then
      floor = entry.can_ground
    elseif name == "bike_side" or name == "bike_front" or name == "bike_basket" then
      floor = 32
    end
    if floor then
      for _, row in ipairs(tiles) do
        for _, tile in ipairs(row) do entry.prop_ground[tile] = floor end
      end
    end
    local list = profile.buildings[key] or {}
    profile.buildings[key] = list
    list[#list + 1] = { id = "gen2_" .. name, tiles = tiles, parts = parts, maps = maps,
      roofRows = 0, slab = 0, panes = false, seal = not masked and "nsew" or nil, support = support }
    return list[#list]
  end

  local function cushion(rows, rim, y, foot)
    local parts = {}
    local inset = { 5, 4, 3, 2, 2, 2, 2, 2, 2, 3, 4, 5 }
    for i, row in ipairs(rows) do
      local x = foot and inset[i] or math.max(3, inset[i])
      parts[#parts + 1] = flat(x, 15 - x, rim, rim, i + 1, y - 1)
      parts[#parts + 1] = flat(x, 15 - x, row, row, i + 1, y)
    end
    if foot then
      for _, x in ipairs({ 3, 11 }) do
        for _, z in ipairs({ 4, 5, 10, 11 }) do
          parts[#parts + 1] = flat(x, x + 1, foot, foot, z, y - 2, y - 1)
        end
      end
    else
      for z = 5, 10 do
        parts[#parts + 1] = flat(5, 10, 9, 9, z, 0)
        parts[#parts + 1] = flat(6, 9, 11, 11, z, y - 2, y - 2)
      end
    end
    return parts
  end

  prop("HOUSE", "house_stool", { { 2, 3 }, { 18, 19 } },
    cushion({ 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 10 }, 11, 4, 11))
  prop("PLAYERS_HOUSE", "players_house_stool", { { 2, 3 }, { 18, 19 } },
    cushion({ 3, 3, 4, 5, 5, 6, 6, 7, 7, 8, 8, 8 }, 9, 4, 11))

  local function cabinet(width, face, last, z, depth, panel, sideRow)
    local right, h = width - 1, last - face + 1
    local parts = {
      upright(0, right, 0, face, last, z + depth - 1, 1),
      flat(0, right, panel or 0, panel or 0, z, h - 1, h),
    }
    for i = 1, depth - 2 do
      local row = panel or math.floor(i * face / depth)
      local side = sideRow or row
      parts[#parts + 1] = flat(1, right - 1, side, side, z + i, h - 2, h - 2)
      parts[#parts + 1] = flat(0, right, panel or 0, panel or 0, z + i, 0)
      parts[#parts + 1] = flat(0, right, row, row, z + i, h - 1)
    end
    return parts
  end

  local function surface(parts, left, right, row, start, last, height)
    for z = start, last do
      parts[#parts + 1] = flat(left, right, row, row, z, height)
    end
    return parts
  end

  do
    local function framed(set, name, tiles, left, first, last)
      local parts = { upright(0, 15, 0, 0, 15, 15, 1) }
      local right = 15 - left
      parts[#parts + 1] = upright(left, right, first, first, last, 16, 1, 15 - last)
      parts[#parts + 1] = flat(left, right, first, first, 17, 15 - first)
      parts[#parts + 1] = flat(left, right, last, last, 17, 15 - last)
      for _, x in ipairs({ left, right }) do
        parts[#parts + 1] = upright(x, x, first, first, last, 17, 1, 15 - last)
      end
      prop(set, name, tiles, parts).depthPx = 18
    end
    framed("HOUSE", "house_picture", { { 45, 46 }, { 61, 62 } }, 1, 1, 12)
    framed("RADIO_TOWER", "radio_sign", { { 3, 4 }, { 19, 20 } }, 1, 2, 12)
    framed("MART", "store_directory", { { 44, 45 }, { 60, 61 } }, 2, 0, 12)
    local signs = {}
    signs[#signs + 1] = upright(0, 15, 8, 8, 15, 15, 1)
    signs[#signs + 1] = upright(0, 15, 8, 8, 15, 15, 1, 8)
    signs[#signs + 1] = upright(1, 14, 2, 2, 7, 16, 1, 8)
    prop("HOUSE", "club_sign", { { 68, 69 }, { 0, 0 } }, signs).depthPx = 17

    local notice = { upright(0, 15, 0, 0, 15, 15, 1) }
    notice[#notice + 1] = upright(1, 14, 1, 1, 7, 16, 1, 8)
    prop("GATE", "gate_notice", { { 23, 53 }, { 16, 16 } }, notice).depthPx = 17

    local prize = {}
    prize[1] = flat(0, 15, 0, 0, 15, 15, 16)
    prize[#prize + 1] = upright(1, 14, 1, 1, 14, 14, 3, 9)
    prop("GAME_CORNER", "prize_notice", { { 135, 136 }, { 151, 152 } }, prize).depthPx = 17

    local lift = {
      upright(0, 15, 0, 0, 15, 13, 1),
      upright(0, 0, 0, 0, 15, 14, 2),
      upright(15, 15, 0, 0, 15, 14, 2),
      upright(1, 14, 0, 0, 2, 14, 2, 13),
      flat(1, 14, 15, 15, 14, 0),
      flat(1, 14, 15, 15, 15, 0),
    }
    prop("MART", "lift_doors", { { 6, 7 }, { 22, 23 } }, lift)
    local gate = {
      upright(0, 15, 0, 0, 15, 12, 1),
      upright(0, 2, 0, 0, 15, 13, 3),
      upright(13, 15, 0, 0, 15, 13, 3),
      upright(3, 12, 0, 0, 3, 13, 3, 12),
      upright(4, 11, 5, 5, 8, 13, 1, 7),
    }
    surface(gate, 3, 12, 15, 13, 15, 0)
    prop("GATE", "gate_door", { { 2, 3 }, { 18, 19 } }, gate)

    local hatch = {
      upright(0, 15, 0, 0, 15, 13, 1),
      upright(0, 0, 0, 0, 15, 14, 2),
      upright(15, 15, 0, 0, 15, 14, 2),
      upright(1, 14, 0, 0, 0, 14, 2, 15),
      upright(10, 12, 8, 8, 12, 14, 1, 3),
    }
    surface(hatch, 1, 14, 15, 14, 15, 0)
    prop("LIGHTHOUSE", "cabin_hatch", { { 14, 15 }, { 30, 31 } }, hatch, false, nil,
      { "FAST_SHIP_CABINS_NNW_NNE_NE", "FAST_SHIP_CABINS_SW_SSW_NW" })

    local hall = {
      upright(0, 15, 0, 8, 23, 23, 1),
      upright(16, 31, 0, 8, 23, 21, 1),
      upright(16, 16, 8, 8, 23, 22, 2),
      upright(31, 31, 8, 8, 23, 22, 2),
      flat(0, 31, 24, 31, 24, 0),
    }
    surface(hall, 17, 30, 23, 22, 23, 0)
    prop("BATTLE_TOWER_INSIDE", "hall_lift", {
      { 67, 69, 69, 69 }, { 84, 85, 2, 3 }, { 80, 81, 18, 19 }, { 1, 1, 1, 1 },
    }, hall)
  end

  do
    local up, down = {}, {}
    for z = 3, 4 do
      up[#up + 1] = flat(3, 4, 4, 4, z, 15, 16)
      up[#up + 1] = flat(9, 10, 7, 7, z, 15, 16)
      for y = 2, 14, 4 do
        up[#up + 1] = flat(5, 8, 2, 2, z, y - 1)
        for x = 5, 8 do
          local row = x - 2
          up[#up + 1] = flat(x, x, row, row, z, y)
        end
      end
    end
    for i, inset in ipairs({ 5, 3, 2, 1, 1, 0, 0, 0, 1, 1, 2, 3, 5 }) do
      local z = i + 2
      down[#down + 1] = flat(inset, 15 - inset, 14, 14, z, 0)
      down[#down + 1] = flat(6, 6, 15, 15, z, 0)
      if inset < 3 then
        local edge = 9 + i % 3
        down[#down + 1] = flat(inset, 2, edge, edge, z, 0)
        down[#down + 1] = flat(13, 15 - inset, edge, edge, z, 0)
      end
    end
    for z = 4, 5 do
      down[#down + 1] = flat(5, 6, 4, 4, z, 8, 9)
      down[#down + 1] = flat(10, 11, 8, 8, z, 8, 9)
      for y = 3, 7, 4 do
        down[#down + 1] = flat(7, 9, 14, 14, z, y - 1)
        for x = 7, 9 do
          local row = x - 2
          down[#down + 1] = flat(x, x, row, row, z, y)
        end
      end
    end
    for _, set in ipairs({ "CAVE", "DARK_CAVE" }) do
      local name = set:lower()
      prop(set, name .. "_ladder_up", { { 40, 41 }, { 56, 57 } }, up)
      prop(set, name .. "_light_ladder_up", { { 42, 43 }, { 58, 59 } }, up)
      prop(set, name .. "_ladder_down", { { 32, 33 }, { 48, 49 } }, down)
      prop(set, name .. "_light_ladder_down", { { 34, 35 }, { 50, 51 } }, down)
    end
    prop("ICE_PATH", "ice_path_ladder_up", { { 10, 11 }, { 26, 27 } }, up)
    prop("ICE_PATH", "ice_path_ladder_down", { { 42, 43 }, { 58, 59 } }, down)
    prop("RUINS_OF_ALPH", "alph_ladder_up", { { 38, 39 }, { 40, 41 } }, up)
    prop("TOWER", "tower_ladder_down", { { 68, 69 }, { 84, 85 } }, down)
  end

  local wood = { flat(0, 15, 8, 8, 11, 15, 16) }
  wood[#wood + 1] = upright(0, 15, 0, 0, 6, 12, 2, 8)
  wood[#wood + 1] = upright(0, 15, 8, 8, 15, 12, 4)
  for _, x in ipairs({ 0, 7, 14 }) do
    wood[#wood + 1] = upright(x, x + 1, 0, 0, 6, 14, 1, 8)
  end
  wood[#wood + 1] = flat(0, 15, 12, 15, 12, 15)
  surface(wood, 0, 15, 7, 12, 15, 7)
  prop("PLAYERS_HOUSE", "wood_window", { { 44, 45 }, { 17, 17 } }, wood)

  local curtains = {}
  curtains[#curtains + 1] = upright(0, 15, 0, 0, 15, 12, 2)
  curtains[#curtains + 1] = upright(7, 8, 0, 0, 9, 14, 1, 6)
  curtains[#curtains + 1] = upright(0, 15, 9, 9, 15, 14, 2)
  for row, width in ipairs({ 4, 4, 4, 3, 3, 2, 3, 3, 4, 5, 3, 2 }) do
    for _, x in ipairs({ 0, 16 - width }) do
      surface(curtains, x, x + width - 1, row - 1, 14, 15, 16 - row)
    end
  end
  prop("HOUSE", "house_window", { { 36, 74 }, { 52, 44 } }, curtains)

  for _, offset in ipairs({ 0, 2 }) do
    local pane = {}
    pane[#pane + 1] = upright(0, 15, 0, 0, 15, 12, 1)
    pane[#pane + 1] = upright(2, 13, 2, 2, offset == 0 and 8 or 3, 13, 1, offset == 0 and 7 or 12)
    if offset == 2 then surface(pane, 2, 13, 4, 13, 14, 11) end
    for _, x in ipairs({ 0, 14 }) do
      pane[#pane + 1] = upright(x, x + 1, 0, 0, 8, 13, 3, 7)
    end
    pane[#pane + 1] = upright(0, 15, 9, 9, 15, 13, 3)
    surface(pane, 0, 15, 0, 13, 15, 15)
    surface(pane, 0, 15, 1, 13, 15, 14)
    prop("LAB", offset == 0 and "lab_window" or "lab_open_window", {
      { 32 + offset, 33 + offset }, { 48 + offset, 49 + offset },
    }, pane)
  end

  local function deskMonitor(parts, left, front, base, casing, rows)
    local right = left + #rows - 1
    for z = front - 8, front do
      parts[#parts + 1] = flat(left, right, casing, casing, z, base + 7, 8)
    end
    for i, row in ipairs(rows) do
      local x = left + i - 1
      parts[#parts + 1] = upright(x, x, row, row, row + 6, front, 1, base)
    end
    return parts
  end

  local function workstation()
    local parts = {
      upright(0, 31, 0, 16, 21, 0, 22),
      flat(4, 15, 8, 13, 12, 7, 2),
    }
    surface(parts, 0, 31, 14, 2, 19, 5)
    return deskMonitor(parts, 19, 14, 6, 14, { 4, 5, 5, 6, 6, 7, 7, 7, 5 })
  end

  local function statue(ball)
    local parts = {
      upright(1, 14, 16, 19, 29, 17, 14),
      upright(0, 15, 29, 30, 31, 16, 16),
      upright(0, 15, 16, 17, 18, 16, 16, 11),
    }
    if ball then
      for z = 17, 30 do
        local dz = z - 23.5
        for row = 1, 14 do
          local r = 49 - dz * dz - (row - 7.5) ^ 2
          if r > 0 then
            local half = math.floor(math.sqrt(r) + 0.5)
            if half > 0 then parts[#parts + 1] = flat(8 - half, 7 + half, row, row, z, 27 - row) end
          end
        end
      end
    else
      parts[4] = upright(2, 13, 2, 4, 15, 20, 8, 13)
      parts[5] = upright(4, 11, 6, 7, 14, 27, 4, 14)
      parts[6] = upright(3, 12, 0, 3, 7, 21, 8, 21)
      parts[7] = upright(2, 4, 0, 1, 4, 22, 4, 24)
      parts[8] = upright(11, 13, 0, 1, 4, 22, 4, 24)
    end
    return parts
  end

  local function terminal(center)
    if center then
      return {
        upright(0, 15, 19, 19, 23, 7, 17),
        upright(2, 13, 0, 4, 14, 8, 10, 5),
        flat(2, 13, 4, 4, 8, 14, 9),
        flat(2, 13, 15, 18, 19, 5),
      }
    end
    return {
      upright(0, 15, 20, 20, 23, 7, 17),
      upright(0, 15, 15, 15, 15, 7, 17, 4),
      upright(2, 13, 0, 4, 14, 8, 10, 5),
      flat(2, 13, 4, 4, 8, 14, 9),
      flat(2, 13, 16, 20, 18, 5),
    }
  end

  local function bed()
    return {
      upright(0, 15, 0, 2, 9, 0, 4),
      flat(0, 15, 4, 25, 4, 4, 5),
      flat(2, 13, 4, 8, 4, 6, 2),
      upright(0, 15, 24, 26, 31, 26, 5),
    }
  end

  local function plate(parts, row, z, insets)
    for i, inset in ipairs(insets) do
      local y = row + i - 1
      parts[#parts + 1] = flat(8 + inset, 23 - inset, y, y, z + i - 1, 8)
      if inset < 4 then
        parts[#parts + 1] = flat(11 + inset, 20 - inset, y, y, z + i - 1, 9)
      end
    end
  end

  local function cafe(meal)
    local edge = meal and 30 or 22
    local parts = {
      flat(0, 31, 7, edge - 7, 8, 7, 3),
      upright(9, 22, edge, edge + 1, edge + 5, 8, 12),
    }
    if meal then plate(parts, 8, 9, { 6, 4, 3, 2, 2, 1, 1, 1, 1, 1, 2, 2, 3, 4, 6 }) end
    for row = 0, 6 do
      local inset = 7 - row
      parts[#parts + 1] = flat(inset, 31 - inset, row, row, row + 1, 7, 3)
      parts[#parts + 1] = flat(inset, 31 - inset, edge - row, edge - row, edge - row + 1, 7, 3)
    end
    return parts
  end

  local function foliage(parts, start, base, radius, center)
    for dz = -radius, radius - 1 do
      local half = math.floor(math.sqrt(radius * radius - (dz + 0.5) ^ 2) + 0.5)
      local inset = math.floor(math.abs(dz + 0.5) * 3 / radius)
      local z = center + dz
      parts[#parts + 1] = upright(8 - half, 7 + half, start, start + 2 + inset,
        start + 7 - inset, z, 1, base + inset)
      local crown = math.max(1, half - 1 - math.floor(math.abs(dz + 0.5) / 3))
      local row = start + math.floor((dz + radius) * 7 / (2 * radius))
      parts[#parts + 1] = flat(8 - crown, 7 + crown, row, row, z, base + 7 - inset, 2)
    end
  end

  local function topiary(parts, z, leaves, pot)
    parts, z, leaves, pot = parts or {}, z or 21, leaves or 0, pot or 24
    parts[#parts + 1] = upright(2, 13, pot, pot + 2, pot + 7, z - 6, 12)
    for layer = 0, 2 do
      local radius, center = 8 - layer, 10 + 7 * layer
      for dy = -4, 4 do
        local r = radius * math.sqrt(1 - (dy / 4.3) ^ 2)
        for dz = -radius, radius - 1 do
          local span = r * r - (dz + 0.5) ^ 2
          if span > 0 then
            local half = math.floor(math.sqrt(span) + 0.5)
            local row = leaves + 16 - layer * 8 + math.max(0, math.min(7, 4 - dy))
            if half > 0 then parts[#parts + 1] = flat(8 - half, 7 + half, row, row, z + dz, center + dy) end
          end
        end
      end
    end
    return parts
  end

  local function slots(front)
    local parts = {}
    for x = 0, 16, 16 do
      for z = 0, 80, 16 do
        local h, back = 112 - front, z + 16
        local body = upright(math.max(1, x), math.min(30, x + 15), 0, front, 111, back, 16)
        body.top = { 0, 15 }
        parts[#parts + 1] = body
        parts[#parts + 1] = flat(x, x + 15, 0, 15, back, h - 1)
        local side = x == 0 and 0 or 31
        parts[#parts + 1] = flat(side, side, 0, 15, back, 1, 2)
        parts[#parts + 1] = flat(side, side, 0, 0, back, h - 2, h - 2)
        parts[#parts + 1] = upright(side, side, 0, front, 111, back + 15, 1)
        for y = h - 6, h - 2, 2 do
          parts[#parts + 1] = flat(side, side, 3, 10, back + 4, y)
        end
      end
    end
    return parts
  end

  prop("CHAMPIONS_ROOM", "champions_room_ball", { { 46, 47 }, { 62, 63 }, { 78, 79 }, { 94, 95 } }, statue(true), true)
  local sideBike = {
    upright(2, 27, 0, 0, 6, 7, 2, 7),
    upright(11, 16, 3, 3, 4, 6, 4, 9),
    upright(19, 20, 0, 0, 1, 5, 7, 12),
  }
  for i, spans in ipairs({
    { 2, 3, 5, 11, 13, 13, 18, 27 },
    { 2, 4, 7, 11, 14, 14, 17, 22, 24, 27 },
    { 2, 3, 6, 7, 10, 11, 14, 16, 18, 22, 24, 24, 26, 27 },
    { 2, 8, 10, 15, 18, 19, 22, 23, 26, 27 },
    { 2, 4, 8, 11, 14, 14, 18, 20, 23, 23, 25, 27 },
    { 4, 10, 19, 25 },
    { 5, 8, 21, 24 },
  }) do
    local row = 6 + i
    for j = 1, #spans, 2 do
      sideBike[#sideBike + 1] = upright(spans[j], spans[j + 1], row, row, row, 7, 2, 13 - row)
    end
  end
  prop("CHAMPIONS_ROOM", "bike_side", { { 12, 13, 14, 15 }, { 28, 29, 30, 31 } }, sideBike, true)
  local bike = {
    upright(1, 14, 8, 8, 13, 10, 3, 10),
    upright(5, 11, 14, 14, 16, 11, 3, 7),
    upright(2, 6, 18, 18, 20, 8, 2, 3),
    upright(10, 12, 17, 17, 19, 8, 2, 3),
    flat(6, 10, 9, 11, 4, 12, 2),
    flat(7, 9, 22, 22, 6, 10, 7),
  }
  for z = 5, 12 do
    bike[#bike + 1] = flat(7, 9, 16, 16, z, 9, 2)
    bike[#bike + 1] = flat(7, 9, 22, 22, z, 4, 2)
  end
  for _, z in ipairs({ 1, 12 }) do
    for i, inset in ipairs({ 2, 1, 0, 0, 0, 0, 1, 2 }) do
      local at = z + i - 1
      if inset == 2 then
        bike[#bike + 1] = flat(7, 9, 23, 23, at, 5, 4)
      else
        bike[#bike + 1] = flat(7, 9, 23, 23, at, 1 + inset, 2)
        bike[#bike + 1] = flat(7, 9, 16, 16, at, 7 - inset, 2)
      end
      if i == 4 or i == 5 then
        bike[#bike + 1] = flat(6, 10, 22, 22, at, 4, 2)
        bike[#bike + 1] = flat(7, 9, 19, 19, at, 5)
      end
    end
  end
  prop("CHAMPIONS_ROOM", "bike_front", { { 43, 44 }, { 5, 6 }, { 21, 22 } }, bike, true)
  prop("CHAMPIONS_ROOM", "bike_rack", { { 37, 38, 38, 39 }, { 54, 55, 55, 58 },
    { 34, 35, 35, 36 }, { 50, 51, 51, 52 } }, cabinet(32, 8, 31, 15, 16))
  prop("CHAMPIONS_ROOM", "bike_wall", { { 2, 3, 18, 19 } }, {
    upright(0, 31, 0, 0, 7, 3, 3, 17),
    flat(7, 10, 6, 6, 2, 16, 17),
    flat(23, 26, 6, 6, 2, 16, 17),
    flat(7, 10, 0, 0, 3, 16, 17),
    flat(23, 26, 0, 0, 3, 16, 17),
    flat(7, 10, 0, 0, 4, 16, 17),
    flat(23, 26, 0, 0, 4, 16, 17),
    flat(5, 12, 5, 6, 4, 1, 2),
    flat(21, 28, 5, 6, 4, 1, 2),
  }, true)
  local toolbox = { flat(0, 4, 12, 15, 12, 0), flat(4, 13, 8, 8, 11, 4, 5) }
  for z = 4, 10 do
    toolbox[#toolbox + 1] = flat(4, 13, 8, 8, z, 2, 3)
    toolbox[#toolbox + 1] = flat(4, 4, 7, 7, z, 4, 2)
    toolbox[#toolbox + 1] = flat(13, 13, 7, 7, z, 4, 2)
  end
  for x = 4, 13 do
    local top = x == 4 and 1 or math.floor((x - 5) / 2)
    toolbox[#toolbox + 1] = upright(x, x, top, top, top + 3, 3, 2, 5)
    toolbox[#toolbox + 1] = flat(x, x, 8, 8, 4, 4, 2)
    local rim = math.min(12, 9 + math.floor((x - 4) / 2))
    toolbox[#toolbox + 1] = flat(x, x, rim, rim, 11, 3, 2)
  end
  prop("CHAMPIONS_ROOM", "bike_basket", { { 40, 41 }, { 56, 57 } }, toolbox, true)
  prop("CHAMPIONS_ROOM", "bike_register", {
    { 37, 39 }, { 8, 9 }, { 24, 25 }, { 53, 23 }, { 53, 23 },
    { 53, 23 }, { 53, 23 }, { 53, 23 }, { 48, 49 },
  }, surface({
    flat(0, 15, 0, 1, 0, 7, 8),
    flat(1, 14, 24, 63, 2, 6, 7),
    flat(1, 14, 24, 52, 42, 6, 7),
    upright(0, 15, 64, 64, 71, 71, 1),
    upright(3, 13, 19, 19, 21, 5, 15, 8),
    upright(2, 7, 4, 8, 15, 5, 7, 11),
    flat(7, 13, 12, 18, 12, 11),
  }, 0, 15, 4, 2, 70, 7), false, 8)
  prop("CHAMPIONS_ROOM", "bike_counter_end", { { 38, 38 }, { 7, 7 } }, {
    upright(0, 15, 0, 8, 11, 0, 16),
    upright(0, 15, 0, 8, 11, 0, 16, 4),
  }, false, 8)

  prop("ELITE_FOUR_ROOM", "underground_switch", {
    { 37, 39 }, { 53, 55 }, { 76, 77 }, { 16, 16 },
  }, {
    upright(0, 15, 0, 16, 31, 0, 32),
    flat(0, 15, 14, 14, 0, 14, 7),
    flat(0, 15, 0, 15, 0, 15),
    flat(0, 15, 8, 15, 16, 15),
    flat(0, 15, 8, 15, 24, 15),
  }, false, 16)
  prop("ELITE_FOUR_ROOM", "underground_gate", { { 72, 73 }, { 74, 75 } },
    cabinet(16, 0, 15, 0, 16, 0), false, 16, { "GOLDENROD_UNDERGROUND_SWITCH_ROOM_ENTRANCES" })

  prop("ELITE_FOUR_ROOM", "elite_four_room_ball", { { 32, 33 }, { 48, 49 }, { 34, 35 }, { 50, 51 } }, statue(true), true)

  prop("FACILITY", "research_pc", { { 2, 3, 4, 5 }, { 18, 19, 20, 21 }, { 6, 7, 8, 9 } }, workstation())
  prop("FACILITY", "research_notes", { { 64, 65, 65, 66 }, { 80, 72, 73, 82 }, { 6, 7, 8, 9 } }, {
    upright(0, 31, 0, 16, 21, 0, 22),
    upright(8, 23, 7, 7, 7, 10, 11, 5),
    flat(8, 22, 8, 15, 11, 6),
  })

  prop("GAME_CORNER", "game_corner_statue", { { 66, 67 }, { 82, 83 }, { 68, 69 }, { 84, 85 } }, statue(false))
  prop("GAME_CORNER", "crystal_cafe", {
    { 46, 13, 13, 47 },
    { 28, 12, 12, 29 },
    { 62, 80, 80, 63 },
    { 168, 78, 79, 169 },
  }, cafe(false), true)
  prop("GAME_CORNER", "cafe", {
    { 46, 13, 13, 47 },
    { 28, 12, 12, 29 },
    { 62, 80, 80, 63 },
    { 17, 78, 79, 18 },
  }, cafe(false), true)
  prop("GAME_CORNER", "crystal_meal", {
    { 46, 13, 13, 47 },
    { 28, 32, 33, 29 },
    { 28, 48, 49, 29 },
    { 62, 80, 80, 63 },
    { 168, 78, 79, 169 },
  }, cafe(true), true)
  prop("GAME_CORNER", "meal", {
    { 46, 13, 13, 47 },
    { 28, 32, 33, 29 },
    { 28, 48, 49, 29 },
    { 62, 80, 80, 63 },
    { 17, 78, 79, 18 },
  }, cafe(true), true)
  local function chair(row, stool)
    local parts = { upright(2, 13, row - 5, row, row + (stool and 2 or 1), 2, 12, 3) }
    for _, x in ipairs({ 2, 11 }) do
      for _, z in ipairs({ 2, 11 }) do
        parts[#parts + 1] = upright(x, x + 2, row + 1, row + 2, row + 4, z, 3)
      end
    end
    if not stool then
      parts[#parts + 1] = upright(2, 13, row, row, row + 4, 12, 3, 5)
    end
    return parts
  end
  prop("GAME_CORNER", "corner_chair", { { 10, 11 }, { 26, 27 } }, chair(10, true))
  prop("GAME_CORNER", "crystal_slots", {
    { 128, 129, 130, 131 },
    { 144, 145, 146, 147 },
    { 160, 161, 162, 163 },
    { 144, 145, 146, 147 },
    { 160, 161, 162, 163 },
    { 144, 145, 146, 147 },
    { 160, 161, 162, 163 },
    { 144, 145, 146, 147 },
    { 160, 161, 162, 163 },
    { 144, 145, 146, 147 },
    { 160, 161, 162, 163 },
    { 144, 145, 146, 147 },
    { 176, 177, 178, 179 },
    { 192, 193, 194, 195 },
  }, slots(96))
  prop("GAME_CORNER", "slots", {
    { 4, 5, 4, 5 },
    { 20, 21, 20, 21 },
    { 4, 5, 4, 5 },
    { 20, 21, 20, 21 },
    { 4, 5, 4, 5 },
    { 20, 21, 20, 21 },
    { 4, 5, 4, 5 },
    { 20, 21, 20, 21 },
    { 4, 5, 4, 5 },
    { 20, 21, 20, 21 },
    { 4, 5, 4, 5 },
    { 34, 35, 34, 35 },
    { 42, 43, 34, 35 },
    { 58, 59, 50, 51 },
  }, slots(88))
  local rose = {
    upright(6, 9, 16, 17, 23, 18, 4, 6),
    upright(6, 9, 12, 13, 17, 18, 4, 13),
    upright(2, 5, 12, 13, 15, 18, 4, 14),
    upright(10, 13, 12, 13, 15, 18, 4, 14),
  }
  for i, inset in ipairs({ 6, 4, 3, 3, 2, 2, 2, 2, 3, 3, 4, 6 }) do
    local z = 13 + i
    if inset < 6 then
      local edge = math.max(4, inset + 1)
      rose[#rose + 1] = upright(edge, 15 - edge, 26, 26, 30, z, 1)
    end
    rose[#rose + 1] = upright(inset, 15 - inset, 23, 23, 25, z, 1, 5)
  end
  foliage(rose, 4, 17, 7, 20)
  foliage(rose, 0, 21, 5, 20)
  prop("GAME_CORNER", "rose", { { 25, 44 }, { 41, 60 }, { 57, 15 }, { 36, 37 } }, rose)

  prop("PLAYERS_HOUSE", "kitchen", { { 80, 81, 67, 69 }, { 82, 83, 24, 25 } }, {
    upright(0, 15, 0, 7, 15, 0, 16),
    upright(16, 31, 0, 8, 15, 0, 16),
    flat(22, 25, 0, 4, 0, 10, 3),
  })
  prop("PLAYERS_HOUSE", "red_drawer", { { 14, 15 }, { 46, 47 }, { 8, 9 }, { 58, 59 } },
    cabinet(16, 8, 31, 14, 17))
  prop("PLAYERS_HOUSE", "copy_tv", { { 6, 7 }, { 22, 23 }, { 24, 25 } }, {
    upright(0, 15, 16, 16, 23, 7, 16),
    upright(0, 15, 0, 5, 15, 8, 13, 8),
    flat(0, 15, 3, 3, 8, 17, 9),
    flat(0, 15, 18, 18, 7, 6, 6),
  })
  local function leggedTable(w, d)
    local parts = { flat(0, w - 1, 0, d - 1, 0, 6, 2), upright(0, w - 1, d, d, d + 1, d - 1, 1, 4) }
    for _, x in ipairs({ 1, w - 6 }) do
      for _, z in ipairs({ 1, d - 5 }) do
        parts[#parts + 1] = upright(x, x + 4, d, d + 1, d + 5, z, 4)
      end
    end
    return parts
  end
  prop("PLAYERS_HOUSE", "side_table", {
    { 35, 34, 34, 36 }, { 51, 50, 50, 52 }, { 28, 64, 64, 29 },
  }, leggedTable(32, 16), false, 7)
  prop("PLAYERS_HOUSE", "copy_table", {
    { 35, 34, 34, 36 }, { 37, 21, 21, 53 }, { 51, 50, 50, 52 }, { 28, 64, 64, 29 },
  }, leggedTable(32, 24), false, 7)
  prop("MANSION", "mansion_table", {
    { 54, 55, 55, 56 }, { 70, 71, 71, 72 }, { 70, 71, 71, 72 }, { 86, 87, 87, 88 },
  }, leggedTable(32, 24), false, 7)
  do
    local roof = { "CELADON_MANSION_ROOF" }
    prop("MANSION", "roof_door", {
      { 54, 55, 55, 55, 55, 56 }, { 70, 71, 71, 71, 71, 72 },
      { 70, 71, 71, 71, 71, 72 }, { 70, 71, 71, 71, 71, 72 },
      { 92, 18, 32, 33, 18, 93 }, { 92, 18, 48, 49, 18, 93 },
    }, {
      flat(2, 45, 2, 31, 1, 15, 16),
      flat(2, 45, 17, 31, 31, 15, 16),
      upright(2, 45, 32, 32, 47, 46, 1),
      flat(0, 47, 0, 31, 0, 17, 2),
      flat(0, 47, 16, 31, 32, 17, 2),
    }, false, nil, roof)
    local function rail(name, first, middle, last, count, joins, rooms)
      local rows = { {}, {} }
      for col = 1, count do
        local pair = col == 1 and first or col == count and last or middle
        rows[1][col], rows[2][col] = pair[1], pair[2]
      end
      local right = name == "crystal_inner" and 82 or count * 8 - 1
      local parts = {
        upright(0, right, 0, 3, 15, 6, 4),
        flat(0, right, 0, 2, 5, 13, 2),
        flat(0, right, 2, 2, 8, 13, 2),
        flat(0, right, 0, 1, 9, 13, 2),
      }
      for _, join in ipairs(joins) do
        local x, width, depth = join[1], join[2], join[3] or 5
        for z = 0, depth - 1 do
          parts[#parts + 1] = flat(x, x + width - 1, 1, 1, z, 13, 14)
        end
      end
      prop("MANSION", (rooms and "mobile_rail_" or "roof_rail_") .. name, rows, parts, false, nil, rooms or roof)
    end
    rail("inner", { 41, 57 }, { 68, 84 }, { 73, 89 }, 10, { { 69, 6 } })
    rail("outer", { 41, 57 }, { 68, 84 }, { 73, 89 }, 16, { { 5, 6 }, { 117, 6 } })
    rail("crystal_inner", { 131, 147 }, { 192, 144 }, { 193, 198 }, 11, { { 0, 3, 16 }, { 80, 3 } })
    rail("crystal_outer", { 131, 147 }, { 192, 144 }, { 132, 148 }, 16, { { 0, 3 }, { 125, 3 } })
    local rooms = { "MOBILE_TRADE_ROOM", "MOBILE_BATTLE_ROOM" }
    rail("exit", { 131, 147 }, { 192, 144 }, { 132, 148 }, 6, {}, rooms)
    rail("west", { 131, 147 }, { 192, 144 }, { 192, 144 }, 4, {}, rooms)
    rail("east", { 192, 144 }, { 192, 144 }, { 132, 148 }, 4, {}, rooms)
    for _, count in ipairs({ 18, 14 }) do
      local rows = { { 69, 85 } }
      for i = 2, count do rows[i] = { 14, 15 } end
      local parts = {
        flat(5, 10, 0, count * 8 - 1, 0, 13, 2),
        flat(6, 9, 0, count * 8 - 1, 0, 11, 12),
      }
      if count == 18 then
        parts[#parts + 1] = flat(0, 15, 116, 123, 116, 13, 14)
      end
      prop("MANSION", "roof_side_" .. count, rows, parts, false, nil, roof)
    end
    for _, tile in ipairs({ 195, 196 }) do
      local x = tile == 195 and 0 or 5
      prop("MANSION", "roof_edge_" .. tile, { { tile }, { tile } }, {
        flat(x, x + 2, 0, 15, 0, 13, 2),
        flat(x + 1, x + 1, 0, 15, 0, 11, 12),
      }, false, nil, roof)
    end
  end
  prop("FACILITY", "conference_table", {
    { 64, 65, 65, 65, 65, 66 }, { 80, 81, 81, 81, 81, 82 },
    { 80, 81, 81, 81, 81, 82 }, { 83, 58, 58, 58, 58, 84 },
  }, leggedTable(48, 24), false, 7)
  local function archedFeet(parts, w, z, h, row)
    row = row or 28
    parts[#parts + 1] = flat(0, 6, row, row, z, h - 1, h - 3)
    parts[#parts + 1] = flat(w - 7, w - 1, row, row, z, h - 1, h - 3)
    parts[#parts + 1] = flat(0, 4, row + 1, row + 1, z, 2)
    parts[#parts + 1] = flat(w - 5, w - 1, row + 1, row + 1, z, 2)
    parts[#parts + 1] = flat(1, 3, row + 2, row + 2, z, 1, 2)
    parts[#parts + 1] = flat(w - 4, w - 2, row + 2, row + 2, z, 1, 2)
  end

  local houseTable = { upright(0, 31, 0, 24, 27, 0, 32, 6) }
  for _, z in ipairs({ 0, 1, 2, 3, 28, 29, 30, 31 }) do
    archedFeet(houseTable, 32, z, 6)
  end
  prop("HOUSE", "house_table", {
    { 38, 39, 39, 41 }, { 54, 47, 47, 57 }, { 5, 47, 47, 21 }, { 60, 58, 58, 59 },
  }, houseTable, false, 10)

  local flowerTable = { upright(0, 31, 0, 16, 19, 0, 16, 6) }
  for _, z in ipairs({ 0, 1, 2, 3, 12, 13, 14, 15 }) do
    archedFeet(flowerTable, 32, z, 6, 20)
  end
  prop("HOUSE", "flower_shop_table", {
    { 50, 39, 39, 51 }, { 54, 47, 47, 57 }, { 60, 58, 58, 59 },
  }, flowerTable)

  local function houseCabinet(arch)
    local lift = arch and 4 or 2
    local parts = cabinet(16, 8, 31 - lift, 14, 17)
    for _, part in ipairs(parts) do
      if part.at then part.at = part.at + lift else part.rise = lift end
    end
    for _, z in ipairs({ 14, 15, 16, 28, 29, 30 }) do
      if arch then
        archedFeet(parts, 16, z, lift)
      else
        for _, x in ipairs({ 0, 13 }) do
          parts[#parts + 1] = flat(x, x + 2, 30, 30, z, 1)
          parts[#parts + 1] = flat(x, x + 2, 31, 31, z, 0)
        end
      end
    end
    return parts
  end

  prop("HOUSE", "fuji_books", { { 50, 51 }, { 48, 49 }, { 48, 49 }, { 30, 31 } }, houseCabinet(false))
  prop("HOUSE", "fuji_drawer", { { 50, 51 }, { 48, 49 }, { 14, 15 }, { 30, 31 } }, houseCabinet(false))
  prop("MANSION", "mansion_books", { { 54, 56 }, { 34, 35 }, { 50, 51 } }, cabinet(16, 8, 23, 7, 16))
  prop("MANSION", "mansion_display", { { 54, 56 }, { 36, 37 }, { 52, 53 }, { 50, 51 } },
    cabinet(16, 8, 31, 14, 17))
  prop("FACILITY", "facility_books", { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 42, 43 } },
    cabinet(16, 8, 31, 14, 17))
  prop("FACILITY", "facility_stack", { { 64, 66 }, { 40, 41 }, { 40, 41 }, { 40, 41 } },
    cabinet(16, 8, 31, 14, 17))
  local crate = { upright(0, 15, 0, 8, 15, 0, 16) }
  for z = 0, 15 do
    local row = math.floor(z / 2)
    crate[#crate + 1] = flat(0, 15, row, row, z, 8)
  end
  for _, z in ipairs({ 1, 14 }) do
    for _, x in ipairs({ 0, 15 }) do
      crate[#crate + 1] = flat(x, x, 0, 0, z, 7, 8)
    end
  end
  prop("UNDERGROUND", "shipping_crate", { { 67, 68 }, { 83, 84 } }, crate)
  prop("UNDERGROUND", "rocket_books", { { 64, 66 }, { 26, 27 }, { 26, 27 }, { 28, 29 } },
    cabinet(16, 8, 31, 14, 17))
  prop("LIGHTHOUSE", "ship_books", { { 19, 62 }, { 54, 43 }, { 54, 43 }, { 59, 60 } },
    cabinet(16, 8, 31, 14, 17))
  prop("LIGHTHOUSE", "ship_pc", { { 45, 61 }, { 82, 83 }, { 92, 93 } }, terminal())
  prop("TRADITIONAL_HOUSE", "traditional_books", { { 35, 36 }, { 8, 9 }, { 82, 83 } },
    cabinet(16, 8, 23, 7, 16, nil, 4))
  prop("TRADITIONAL_HOUSE", "traditional_drawers", { { 35, 36 }, { 30, 31 }, { 46, 47 }, { 24, 25 } },
    cabinet(16, 8, 31, 14, 17, nil, 4))
  prop("TRADITIONAL_HOUSE", "gift_case", { { 35, 36 }, { 41, 42 }, { 57, 58 }, { 82, 83 } },
    cabinet(16, 8, 31, 14, 17, nil, 4))
  prop("TRADITIONAL_HOUSE", "gift_books", { { 35, 36 }, { 62, 63 }, { 24, 25 } }, cabinet(16, 8, 23, 7, 16))
  prop("MART", "mart_end", { { 12, 13 }, { 14, 15 }, { 28, 29 } }, cabinet(16, 8, 23, 7, 16))
  prop("MART", "lift_inside", { { 17, 10 }, { 73, 73 } }, { upright(0, 15, 0, 0, 15, 15, 1) })
  prop("MART", "lift_outside", { { 10, 17 }, { 73, 73 } }, { upright(0, 15, 0, 0, 15, 15, 1) })
  prop("MART", "mart_side", { { 38, 39 }, { 54, 55 }, { 40, 41 }, { 56, 57 } }, {
    upright(0, 15, 0, 26, 31, 0, 32),
    upright(3, 12, 0, 2, 12, 0, 14, 6),
    upright(3, 12, 13, 15, 25, 15, 14, 6),
  })
  prop("GAME_CORNER", "wall_slots", { { 4, 5 }, { 34, 35 }, { 34, 35 }, { 50, 51 } },
    cabinet(16, 8, 31, 14, 17))
  prop("GAME_CORNER", "crystal_wall_slots", { { 166, 167 }, { 34, 35 }, { 42, 43 }, { 58, 59 } },
    cabinet(16, 8, 31, 14, 17))
  prop("GAME_CORNER", "corner_shelf", {
    { 22, 23, 23, 24 }, { 38, 39, 39, 40 }, { 54, 55, 55, 56 },
  }, cabinet(32, 1, 23, 7, 16, 15))
  local drinks = {
    upright(0, 31, 0, 0, 7, 0, 16),
    upright(0, 31, 0, 0, 7, 0, 16, 8),
    flat(0, 31, 0, 7, 0, 15),
    flat(0, 31, 0, 7, 8, 15),
    flat(0, 31, 8, 23, 16, 7, 2),
    flat(0, 31, 24, 24, 31, 6),
    flat(0, 31, 25, 25, 31, 5),
  }
  for _, x in ipairs({ 3, 26 }) do
    for _, z in ipairs({ 17, 29 }) do
      drinks[#drinks + 1] = upright(x, x + 2, 25, 25, 30, z, 2)
    end
  end
  surface(drinks, 2, 7, 21, 19, 28, 7)
  surface(drinks, 24, 28, 21, 20, 26, 7)
  for _, glass in ipairs({ { 3, 19, 11 }, { 2, 25, 15 }, { 24, 22, 13 } }) do
    local x, z, row = glass[1], glass[2], glass[3]
    for i = 0, 4 do
      local inset = (i == 0 or i == 4) and 1 or 0
      local left, right = x + inset, x + 4 - inset
      drinks[#drinks + 1] = flat(left, right, row + 2, row + 2, z + i, 11, 4)
      local rim = row + math.floor(i / 2) - 1
      drinks[#drinks + 1] = flat(left, right, rim, rim, z + i, 12)
    end
  end
  prop("GAME_CORNER", "drinks", {
    { 2, 2, 2, 2 }, { 137, 138, 138, 139 }, { 140, 141, 141, 142 }, { 153, 154, 155, 156 },
  }, drinks)
  prop("GAME_CORNER", "corner_terminal", { { 164, 165 }, { 180, 181 }, { 50, 51 } }, {
    upright(0, 15, 15, 16, 23, 6, 18),
    upright(4, 11, 1, 1, 14, 8, 10, 8),
    flat(4, 11, 1, 1, 8, 20, 12),
    upright(12, 13, 1, 2, 13, 9, 9, 9),
    upright(2, 4, 3, 3, 12, 10, 10, 10),
    upright(1, 5, 3, 3, 6, 17, 4, 16),
    upright(1, 5, 9, 9, 12, 17, 4, 10),
  })
  prop("BATTLE_TOWER_INSIDE", "lift_controls", { { 91, 91 }, { 77, 93 } }, { upright(0, 15, 0, 0, 15, 15, 1) })
  prop("MART", "roof_dolls", {
    { 196, 197, 198, 199 }, { 212, 213, 214, 215 }, { 200, 201, 202, 203 },
  }, cabinet(32, 2, 19, 1, 15))
  prop("RADIO_TOWER", "studio_rack", {
    { 48, 49 }, { 32, 33 }, { 34, 35 }, { 50, 51 }, { 50, 51 },
  }, cabinet(16, 8, 39, 21, 18))
  prop("RADIO_TOWER", "studio_speaker", {
    { 48 }, { 32 }, { 65 }, { 64 }, { 64 },
  }, cabinet(8, 8, 39, 21, 18, nil, 5))
  prop("RADIO_TOWER", "studio_glass", {
    { 48, 49 }, { 32, 33 }, { 32, 33 }, { 41, 42 },
  }, cabinet(16, 8, 31, 8, 16, nil, 5))
  prop("RADIO_TOWER", "studio_glass_end", {
    { 49 }, { 33 }, { 33 }, { 42 },
  }, cabinet(8, 8, 31, 8, 16, nil, 5))
  local backdrop = cabinet(32, 0, 23, 8, 16, 0, 5)
  for i = 1, 14 do
    local row = math.floor(i / 2)
    backdrop[#backdrop + 1] = flat(0, 31, row, row, 8 + i, 23)
  end
  backdrop[#backdrop + 1] = upright(0, 31, 0, 8, 23, 23, 1, 8)
  backdrop[#backdrop + 1] = flat(0, 31, 7, 7, 23, 7, 8)
  prop("RADIO_TOWER", "studio_backdrop", {
    { 48, 49, 48, 49 }, { 32, 33, 32, 33 }, { 32, 33, 32, 33 },
  }, backdrop)
  prop("POKECENTER", "link_machine", { { 31, 92 }, { 45, 46 } }, { upright(0, 15, 0, 0, 15, 15, 1) })
  prop("POKECENTER", "link_display", { { 86, 87 }, { 34, 35 }, { 50, 51 } }, cabinet(16, 2, 23, 7, 16))
  prop("POKECENTER", "link_records", { { 54, 55 }, { 54, 55 }, { 56, 57 }, { 70, 71 } },
    cabinet(16, 16, 31, 0, 32, 4))
  prop("POKECENTER", "link_divider", { { 54, 55 }, { 54, 55 }, { 54, 55 }, { 70, 71 } },
    cabinet(16, 16, 31, 0, 32, 4))
  local booth = cabinet(16, 0, 23, 0, 24, 28)
  for _, part in ipairs(cabinet(16, 32, 47, 24, 24, 28)) do booth[#booth + 1] = part end
  prop("POKECENTER", "link_left", {
    { 6, 54 }, { 6, 54 }, { 58, 62 }, { 54, 55 }, { 54, 55 }, { 70, 71 },
  }, booth)
  prop("POKECENTER", "link_right", {
    { 55, 7 }, { 55, 7 }, { 62, 59 }, { 54, 55 }, { 54, 55 }, { 70, 71 },
  }, booth)
  local seat = { upright(1, 14, 9, 9, 11, 2, 12, 4) }
  for _, x in ipairs({ 2, 10 }) do
    for _, z in ipairs({ 3, 10 }) do
      seat[#seat + 1] = upright(x, x + 3, 12, 12, 15, z, 3)
    end
  end
  for z = 2, 13 do
    local row = math.floor((z - 2) * 10 / 12)
    local inset = (z == 2 or z == 13) and 2 or 1
    seat[#seat + 1] = flat(inset, 15 - inset, row, row, z, 6)
  end
  prop("POKECENTER", "center_seat", { { 72, 73 }, { 88, 89 } }, seat)
  local function desk(width, balls)
    local counter = surface({ upright(0, width - 1, 0, 8, 15, 0, 16) }, 0, width - 1, 1, 1, 14, 7)
    for _, x in ipairs(balls) do
      counter[#counter + 1] = flat(x + 3, x + 5, 2, 2, 5, 8)
      counter[#counter + 1] = flat(x + 2, x + 6, 3, 6, 6, 9, 2)
      counter[#counter + 1] = flat(x + 1, x + 7, 4, 5, 7, 9, 2)
      counter[#counter + 1] = flat(x + 3, x + 5, 7, 7, 10, 8)
      counter[#counter + 1] = flat(x + 2, x + 6, 5, 5, 7, 10)
      counter[#counter + 1] = flat(x + 3, x + 5, 5, 5, 6, 10)
      counter[#counter + 1] = flat(x + 3, x + 5, 5, 5, 8, 10)
      counter[#counter + 1] = flat(x + 3, x + 5, 5, 5, 7, 11)
    end
    return counter
  end
  prop("POKECENTER", "center_desk", {
    { 52, 52, 52, 52, 12, 12, 52, 52, 52, 12 },
    { 36, 36, 36, 36, 36, 36, 36, 36, 36, 36 },
  }, desk(80, { 32, 40, 72 }), false, 8)
  prop("POKECENTER", "link_pads", { { 8, 9 }, { 24, 25 } }, { upright(0, 15, 0, 0, 15, 15, 1) })
  prop("POKECENTER", "link_screen", { { 34, 35 }, { 50, 51 } }, { upright(0, 15, 0, 0, 15, 15, 1) })
  prop("POKECENTER", "link_console", { { 38, 39 }, { 40, 41 } }, { upright(0, 15, 0, 0, 15, 15, 1) })
  local function counterMonitor()
    local parts = surface({ upright(0, 15, 16, 16, 23, 8, 16) }, 1, 13, 15, 9, 22, 7)
    for z = 11, 19 do
      parts[#parts + 1] = flat(3, 11, 15, 15, z, 14, 7)
      parts[#parts + 1] = flat(3, 3, 5, 5, z, 14, 7)
      parts[#parts + 1] = flat(11, 11, 6, 6, z, 14, 7)
    end
    for x = 3, 11 do
      local row = x == 11 and 6 or math.min(7, 5 + math.floor((x - 4) / 2))
      parts[#parts + 1] = upright(x, x, row, row, row + 6, 20, 1, 8)
    end
    return surface(parts, 3, 11, 15, 11, 20, 15)
  end
  prop("POKECENTER", "link_monitor", { { 3, 37 }, { 19, 53 }, { 36, 36 } }, counterMonitor())
  prop("BATTLE_TOWER_INSIDE", "tower_seat", { { 14, 15 }, { 30, 31 } }, seat, true)
  prop("BATTLE_TOWER_INSIDE", "tower_terminal", { { 8, 9 }, { 24, 25 }, { 12, 13 }, { 28, 29 } }, {
    upright(0, 15, 0, 8, 31, 10, 16),
    flat(0, 15, 7, 7, 10, 22, 22),
    flat(3, 12, 21, 26, 26, 10, 2),
    upright(3, 12, 27, 27, 28, 26, 6, 7),
    flat(3, 12, 27, 27, 25, 6, 2),
  })
  prop("BATTLE_TOWER_INSIDE", "tower_pc", { { 40, 41 }, { 56, 57 }, { 42, 43 }, { 26, 27 } }, surface({
    upright(0, 15, 23, 24, 31, 9, 23),
    upright(1, 14, 6, 8, 18, 11, 12, 8),
    flat(1, 14, 8, 8, 11, 17, 9),
    flat(2, 13, 19, 22, 24, 9, 2),
  }, 2, 13, 6, 9, 30, 7))

  prop("TRADITIONAL_HOUSE", "kurt_books", { { 35, 36 }, { 62, 63 }, { 62, 63 }, { 24, 25 } },
    cabinet(16, 8, 31, 14, 17, nil, 4))
  local tree = {
    upright(2, 13, 24, 26, 30, 17, 11),
    upright(6, 9, 16, 17, 24, 21, 4, 5),
  }
  foliage(tree, 8, 12, 8, 23)
  foliage(tree, 0, 18, 6, 23)
  local function roundPot(center, foot, radii)
    local parts = {}
    for i, radius in ipairs(radii) do
      local row = foot - i + 1
      for dz = -radius, radius - 1 do
        local half = math.floor(math.sqrt(radius * radius - (dz + 0.5) ^ 2) + 0.5)
        parts[#parts + 1] = flat(8 - half, 7 + half, row, row, center + dz, i - 1)
      end
    end
    return parts
  end
  tilesets.TILESET_HOUSE.trees = tilesets.HOUSE.trees
  prop("FACILITY", "facility_plant", { { 44, 45 }, { 60, 61 }, { 46, 47 }, { 62, 63 } }, tree, true)
  local function mobilePot(center, foot)
    return roundPot(center, foot, { 4, 5, 5, 5, 6, 6, 6 })
  end
  local mobilePalm, mobileTree = mobilePot(23, 30), mobilePot(23, 30)
  mobilePalm[#mobilePalm + 1] = upright(6, 9, 16, 17, 21, 21, 4, 7)
  foliage(mobileTree, 16, 7, 7, 23)
  for _, parts in ipairs({ mobilePalm, mobileTree }) do
    foliage(parts, 8, 12, 8, 23)
    foliage(parts, 0, 18, 6, 23)
  end
  prop("POKECOM_CENTER", "mobile_palm", { { 174, 175 }, { 190, 191 }, { 206, 207 }, { 222, 223 } }, mobilePalm, true)
  prop("POKECOM_CENTER", "mobile_tree", { { 174, 175 }, { 190, 191 }, { 190, 191 }, { 222, 223 } }, mobileTree, true)
  local function officePlant(foot, radii)
    local parts = roundPot(16, foot, radii)
    parts[#parts + 1] = upright(5, 10, 11, 12, 15, 14, 4, 7)
    foliage(parts, 8, 10, 7, 16)
    foliage(parts, 0, 16, 5, 16)
    return parts
  end
  local mobilePlant = officePlant(22, { 3, 4, 4, 5, 5, 5, 6 })
  for _, x in ipairs({ 5, 10 }) do
    for z = 11, 20 do mobilePlant[#mobilePlant + 1] = flat(x, x, 17, 17, z, 6) end
  end
  prop("POKECOM_CENTER", "mobile_plant", { { 174, 175 }, { 190, 191 }, { 94, 95 } }, mobilePlant, true)
  prop("GATE", "gate_plant", { { 56, 57 }, { 5, 6 }, { 5, 6 }, { 21, 22 } }, topiary())
  local function planter(rows)
    local foot = rows * 8
    local parts = { upright(1, 14, foot, foot + 2, foot + 7, 1, foot + 6) }
    for i = 0, rows - 1 do
      foliage(parts, i * 8, 6, 5, 7 + i * 8)
    end
    return parts
  end
  local mobileShrub = mobilePot(7, 14)
  foliage(mobileShrub, 0, 7, 5, 7)
  prop("POKECOM_CENTER", "mobile_shrub", { { 174, 175 }, { 222, 223 } }, mobileShrub)
  prop("POKECOM_CENTER", "mobile_seat", { { 72, 73 }, { 88, 89 } }, seat)
  local mobilePC = {
    upright(0, 31, 16, 17, 23, 7, 17),
    flat(17, 29, 9, 14, 15, 7),
    upright(5, 11, 15, 15, 15, 11, 8, 7),
  }
  for z = 11, 19 do
    mobilePC[#mobilePC + 1] = flat(4, 12, 15, 15, z, 15, 8)
  end
  for i, row in ipairs({ 8, 8, 7, 7, 6, 6, 5 }) do
    mobilePC[#mobilePC + 1] = upright(i + 4, i + 4, row, row, row + 3, 19, 1, 11)
  end
  prop("POKECOM_CENTER", "mobile_pc", { { 40, 41, 36, 36 }, { 56, 57, 198, 199 }, { 58, 59, 214, 215 } }, mobilePC)
  prop("POKECOM_CENTER", "mobile_window", { { 138, 139 }, { 6, 7 }, { 176, 178 } },
    { upright(0, 15, 0, 0, 23, 23, 1) })
  local bay = { upright(0, 31, 0, 0, 31, 31, 1) }
  prop("POKECOM_CENTER", "mobile_window_lights", {
    { 131, 2, 2, 131 }, { 2, 138, 139, 2 }, { 2, 176, 178, 2 }, { 2, 2, 2, 2 },
  }, bay)
  do
    prop("POKECOM_CENTER", "mobile_wall_screen", { { 34, 35 }, { 50, 51 } },
      { upright(0, 15, 0, 0, 15, 15, 1) })
    local panel = { upright(4, 23, 0, 0, 15, 15, 1) }
    prop("POKECOM_CENTER", "mobile_side_panel", { { 196, 197, 128 }, { 212, 213, 62 } }, panel)
    local post = { upright(0, 7, 0, 0, 31, 31, 1) }
    prop("POKECOM_CENTER", "mobile_display_post", { { 131 }, { 2 }, { 2 }, { 2 } }, post)
    local back = desk(96, { 0, 88 })
    for z = 15, 22 do back[#back + 1] = flat(0, 95, 1, 1, z, 7, 8) end
    back[#back + 1] = flat(0, 95, 0, 0, 23, 7, 8)
    back[#back + 1] = upright(8, 23, 1, 10, 21, 23, 1, 32)
    for z = 20, 22 do
      back[#back + 1] = flat(14, 17, 0, 0, z, 31, 24)
      back[#back + 1] = flat(8, 23, 0, 0, z, 43, 12)
    end
    prop("POKECOM_CENTER", "mobile_link_counter", {
      { 12, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 12 },
      { 177, 164, 165, 36, 36, 36, 36, 36, 36, 36, 36, 177 },
      { 177, 180, 181, 166, 166, 166, 166, 166, 166, 166, 135, 177 },
    }, back, false, 8)
    for _, x in ipairs({ 0, 8 }) do
      local arm = { upright(0, 15, 0, 0, 7, 15, 1, 8) }
      for z = 0, 14 do arm[#arm + 1] = flat(0, 15, z % 2, z % 2, z, 15, 16) end
      for y = 0, 7, 2 do arm[#arm + 1] = upright(0, 15, 0, 0, 1, 15, 1, y) end
      for z = 16, 24, 8 do arm[#arm + 1] = flat(x, x + 7, 8, 15, z, 7, 8) end
      prop("POKECOM_CENTER", "mobile_arm_" .. x, {
        { 2, x == 0 and 2 or 131 }, x == 0 and { 177, 2 } or { 2, 177 }, x == 0 and { 177, 1 } or { 1, 177 },
      }, arm).depthPx = 32
    end
    prop("POKECOM_CENTER", "mobile_return", { { 177 } }, { flat(0, 7, 0, 7, 0, 7, 8) }, false, 8)
    prop("POKECOM_CENTER", "mobile_corner_end", { { 132, 133 }, { 148, 149 } },
      { flat(0, 15, 0, 15, 0, 7, 8) }, false, 8)
  end
  prop("POKECOM_CENTER", "mobile_corner", { { 16, 12 }, { 132, 133 } }, desk(16, { 8 }), false, 8)
  prop("POKECOM_CENTER", "mobile_left", { { 12, 12, 52, 22 }, { 36, 36, 36, 149 } }, desk(32, { 0, 8 }), false, 8)
  prop("POKECOM_CENTER", "mobile_right", { { 23, 52, 12, 12 }, { 148, 36, 36, 36 } }, desk(32, { 16, 24 }), false, 8)
  prop("POKECOM_CENTER", "mobile_desk", { { 52, 52 }, { 36, 36 } }, desk(16, {}), false, 8)
  prop("POKECOM_CENTER", "mobile_desk_end", { { 52 }, { 36 } }, desk(8, {}), false, 8)
  prop("POKECOM_CENTER", "mobile_balls", { { 12, 12 }, { 36, 36 } }, desk(16, { 0, 8 }), false, 8)
  prop("POKECOM_CENTER", "mobile_terminal", { { 32, 33 }, { 48, 49 }, { 64, 65 } }, terminal(true))
  prop("POKECOM_CENTER", "mobile_monitor", { { 3, 37 }, { 19, 53 }, { 36, 36 } }, counterMonitor())
  prop("POKECOM_CENTER", "mobile_cabinet", { { 4, 5 }, { 20, 21 }, { 10, 11 }, { 26, 27 } },
    cabinet(16, 4, 31, 16, 16))
  prop("POKECOM_CENTER", "mobile_notice", { { 194, 195 }, { 210, 211 } }, {
    upright(2, 13, 0, 1, 9, 6, 3, 6),
    upright(7, 8, 10, 10, 13, 6, 3, 2),
    flat(4, 11, 13, 14, 6, 1, 2),
  })
  for _, pad in ipairs({ { 38, 39 }, { 160, 161 } }) do
    local link = cabinet(16, 8, 39, 8, 24, 3)
    link[#link + 1] = flat(0, 15, 40, 47, 32, 1, 2)
    prop("POKECOM_CENTER", "mobile_link_" .. pad[1], {
      { 167, 167 }, { 44, 47 }, { 76, 79 }, { 92, 93 }, { 144, 145 }, pad, { 17, 17 },
    }, link)
  end
  local function raisedPanel(width, last, z, depth, height, row)
    local parts = cabinet(width, row, last, z, depth, row)
    for _, part in ipairs(parts) do
      if part.kind == "flat" then part.at = part.at + height else part.rise = height end
    end
    for i = z, z + depth - 1 do parts[#parts + 1] = flat(0, width - 1, row, row, i, height - 1, height) end
    return parts
  end
  prop("POKECOM_CENTER", "mobile_phone", { { 74, 75 }, { 90, 91 } }, raisedPanel(16, 15, 7, 9, 10, 1))
  local display = raisedPanel(80, 47, 31, 17, 24, 2)
  for z = 0, 30 do display[#display + 1] = flat(0, 79, 2, 2, z, 31, 32) end
  prop("POKECOM_CENTER", "mobile_display", {
    { 134, 166, 166, 166, 166, 166, 166, 166, 166, 135 },
    { 183, 142, 142, 142, 142, 142, 142, 142, 142, 182 },
    { 183, 142, 142, 142, 142, 142, 142, 142, 142, 182 },
    { 183, 142, 142, 142, 142, 142, 142, 142, 142, 182 },
    { 183, 142, 142, 142, 142, 142, 142, 142, 142, 182 },
    { 150, 167, 167, 167, 167, 167, 167, 167, 167, 151 },
  }, display)
  local kiosk = {
    flat(8, 87, 0, 95, 0, 23, 3),
    flat(16, 79, 0, 95, 0, 25, 2),
    flat(40, 55, 16, 79, 16, 26),
  }
  for z = 0, 95 do
    kiosk[#kiosk + 1] = flat(12, 83, 3, 3, z, 20, 21)
    if z % 16 < 2 then kiosk[#kiosk + 1] = flat(10, 85, 6, 6, z, 20, 21) end
  end
  prop("POKECOM_CENTER", "mobile_kiosk", {
    { 158, 137, 134, 166, 166, 166, 166, 166, 166, 135, 140, 159 },
    { 152, 154, 183, 143, 8, 167, 167, 9, 143, 182, 155, 157 },
    { 136, 137, 183, 143, 182, 66, 67, 183, 143, 182, 140, 141 },
    { 152, 154, 183, 143, 182, 162, 83, 183, 143, 182, 155, 157 },
    { 136, 137, 183, 143, 182, 146, 147, 183, 143, 182, 140, 141 },
    { 152, 154, 183, 143, 182, 162, 163, 183, 143, 182, 155, 157 },
    { 136, 137, 183, 143, 182, 192, 193, 183, 143, 182, 140, 141 },
    { 152, 154, 183, 143, 182, 208, 209, 183, 143, 182, 155, 157 },
    { 136, 137, 183, 143, 182, 146, 147, 183, 143, 182, 140, 141 },
    { 152, 154, 183, 143, 182, 162, 163, 183, 143, 182, 155, 157 },
    { 136, 137, 183, 143, 24, 166, 166, 25, 143, 182, 140, 141 },
    { 152, 153, 150, 167, 167, 167, 167, 167, 167, 151, 156, 157 },
  }, kiosk)
  local controls = {
    upright(16, 79, 0, 1, 31, 19, 1),
  }
  for z = 0, 18 do
    local edge = math.max(8, z - 3)
    controls[#controls + 1] = flat(edge, 95 - edge, 3, 3, z, 23, 24)
    controls[#controls + 1] = flat(16, 79, 3, 3, z, 30, 7)
  end
  prop("POKECOM_CENTER", "mobile_controls", {
    { 168, 169, 170, 171, 170, 171, 170, 171, 170, 171, 172, 173 },
    { 184, 185, 186, 187, 186, 187, 186, 187, 186, 187, 188, 189 },
    { 200, 201, 202, 203, 202, 203, 202, 203, 202, 203, 204, 205 },
    { 216, 217, 218, 219, 218, 219, 218, 219, 218, 219, 220, 221 },
  }, controls)
  local console = cabinet(32, 1, 63, 0, 48, 17)
  console[#console + 1] = flat(0, 15, 46, 46, 47, 11, 12)
  for z = 48, 62 do
    console[#console + 1] = flat(16, 31, 17, 17, z, 23, 24)
  end
  console[#console + 1] = upright(16, 31, 17, 40, 63, 63, 1)
  prop("MANSION", "mobile_trade", {
    { 170, 6, 7, 170 }, { 186, 38, 39, 186 },
    { 136, 137, 137, 136 }, { 184, 185, 188, 189 }, { 200, 201, 204, 205 },
    { 175, 175, 140, 141 }, { 191, 191, 206, 220 }, { 197, 197, 222, 218 },
  }, console)
  prop("MANSION", "mobile_battle", {
    { 6, 167, 167, 7 }, { 38, 183, 183, 39 },
    { 136, 137, 137, 136 }, { 184, 185, 168, 169 }, { 200, 201, 172, 173 },
    { 175, 175, 152, 202 }, { 191, 191, 221, 220 }, { 197, 197, 153, 218 },
  }, console)
  prop("MANSION", "trade_left", {
    { 138, 139 }, { 154, 155 }, { 223, 171 }, { 221, 187 },
    { 223, 203 }, { 220, 207 }, { 219, 216 }, { 218, 217 },
  }, cabinet(16, 2, 63, 0, 64, 1))
  prop("MANSION", "trade_right", {
    { 138, 139 }, { 154, 155 }, { 174, 223 }, { 190, 221 },
    { 203, 223 }, { 207, 220 }, { 216, 219 }, { 217, 218 },
  }, cabinet(16, 2, 63, 0, 64, 1))
  prop("MART", "dept_plant", { { 74, 75 }, { 8, 9 }, { 137, 138 }, { 167, 168 } }, planter(3))
  prop("MART", "long_plant", {
    { 74, 75 }, { 8, 9 }, { 8, 9 }, { 8, 9 }, { 8, 9 }, { 8, 9 }, { 8, 9 }, { 24, 25 },
  }, planter(7))
  prop("GATE", "gate_seat", { { 56, 57 }, { 21, 22 } }, planter(1))

  do
    local function rail(name, tiles, row, first, last, join)
      local parts = {}
      for z = first, last do
        parts[#parts + 1] = flat(1, 5, row + 3, row + 3, z, 9, 2)
        parts[#parts + 1] = flat(1, 5, row, row, z, 10)
      end
      for z = first + 2, last - 1, 8 do
        for i = z, z + 4 do
          parts[#parts + 1] = flat(2, 4, row + 3, row + 3, i, 14, 15)
          local lid = row + ((i == z or i == z + 4) and 2 or 1)
          parts[#parts + 1] = flat(1, 5, lid, lid, i, 15)
        end
      end
      if join then
        local y = join - 4
        parts[#parts + 1] = upright(0, 7, y, y, y + 2, join, 6, 8)
      end
      local modern = profile.buildings.TILESET_JOHTO_MODERN
      modern[#modern + 1] = prop("JOHTO", "johto_rail_" .. name, tiles, parts)
    end
    rail("junction", { { 74 }, { 90 }, { 74 } }, 0, 0, 23, 17)
    rail("north", { { 90 }, { 74 } }, 8, 8, 15, 9)
    rail("south", { { 74 }, { 90 }, { 89 } }, 0, 0, 22, 17)
    rail("run", { { 74 } }, 0, 0, 7)
  end

  do
    local post = {}
    for z = 5, 10 do
      local edge = z == 5 or z == 10
      local x, cap = edge and 2 or 1, edge and 3 or 4
      post[#post + 1] = flat(x, 7 - x, 7, 7, z, 10, 11)
      post[#post + 1] = flat(x, 7 - x, cap, cap, z, 11)
    end
    prop("KANTO", "kanto_post", { { 14 }, { 85 } }, post)
  end

  do
    local buoy = {
      flat(3, 6, 3, 5, 3, 2, 3),
      flat(4, 5, 2, 3, 3, 4, 2),
    }
    for _, set in ipairs({ "JOHTO", "JOHTO_MODERN" }) do
      prop(set, "buoy", { { 88 } }, buoy).keep = { 88 }
    end
    prop("PORT", "breakwater", { { 1, 2 }, { 17, 18 } }, {
      flat(4, 10, 1, 2, 1, 5, 6),
      flat(2, 12, 3, 4, 3, 7, 8),
      flat(1, 13, 5, 10, 5, 2, 3),
      flat(2, 12, 5, 10, 5, 7, 5),
      upright(2, 12, 8, 9, 14, 11, 2),
      upright(4, 10, 11, 12, 14, 13, 2),
      upright(3, 11, 3, 5, 7, 4, 5, 8),
      upright(4, 8, 2, 3, 4, 4, 4, 11),
    }).keep = { 1, 2, 17, 18 }
  end

  do
    local function lining(set, tile, left, right, offset, blocks)
      local back = prop(set, set:lower() .. "_cave_back", { { tile, tile } }, {
        flat(2, 13, 14, 14, 15, 16, 17),
        flat(0, 1, 15, 15, 18, 13, 14),
        flat(2, 13, 14, 14, 18, 15, 16),
        flat(14, 15, 14, 14, 18, 13, 14),
      })
      back.blockIds, back.blockOffset = blocks, { offset, 1 }
      back.keep, back.bottomRows, back.depthPx = { tile }, { { left, right } }, 19
      local list = profile.buildings["TILESET_" .. set]
      table.insert(list, 1, table.remove(list))
    end
    lining("JOHTO", 60, 70, 71, 0, { [0x73] = true })
    lining("JOHTO_MODERN", 60, 69, 34, 2, { [0x73] = true })
    lining("KANTO", 17, 72, 73, 0, { [0x06] = true, [0x70] = true })
  end

  do
    local kanto = profile.buildings.TILESET_KANTO
    local function edge(side, tile, block, x, y)
      kanto[#kanto + 1] = {
        id = "gen2_seafoam_" .. side .. "_" .. tile, maps = { "ROUTE_20" },
        vox = "crystal_ledge_" .. side, tiles = { { tile } },
        blockIds = block and { [block] = true }, blockOffset = block and { x, y },
      }
    end
    edge("nw", 17, 0x3e, 0, 0)
    edge("ne", 17, 0x3b, 3, 0)
    edge("sw", 54, 0x24, 0, 3)
    edge("se", 52, 0x25, 3, 3)
    edge("n", 30, 0x3e, 1, 0)
    edge("n", 2, 0x3b, 2, 0)
    edge("s", 54, 0x24, 1, 2)
    edge("s", 52, 0x25, 2, 2)
    edge("w", 30)
    edge("w", 39)
    edge("e", 2)
    edge("e", 36)
    edge("n", 1)
    edge("s", 55)
    edge("c", 17)
  end

  do
    local well = {
      flat(16, 31, 24, 31, 12, 0),
      flat(16, 31, 24, 31, 20, 0),
      flat(16, 31, 24, 27, 28, 0),
    }
    local function stone(left, right, z, depth, row, height)
      well[#well + 1] = upright(left, right, 0, 16 - height, 15, z, depth)
      well[#well + 1] = flat(left, right, row, row + depth - 1, z, height - 1)
    end
    stone(12, 35, 0, 2, 0, 16)
    stone(8, 39, 2, 3, 2, 16)
    stone(5, 42, 5, 3, 5, 16)
    stone(3, 44, 8, 4, 8, 16)
    stone(16, 31, 12, 4, 12, 16)
    well[#well + 1] = upright(16, 31, 16, 16, 31, 15, 1)
    for _, span in ipairs({ { 12, 4, 2, 15 }, { 16, 10, 1, 15 }, { 26, 4, 3, 15 },
                            { 30, 2, 5, 15 }, { 32, 3, 7, 13 }, { 35, 3, 10, 11 } }) do
      local z, depth, x, height = span[1], span[2], span[3], span[4]
      local row = z < 16 and z or z < 32 and z - 16 or 10
      stone(x, 15, z, depth, row, height)
      stone(32, 47 - x, z, depth, row, height)
    end
    for i = 0, 3 do
      local z, h = 32 + i * 4, 7 - i * 2
      well[#well + 1] = flat(16, 31, z, z + 3, z, h, h + 1)
    end
    prop("JOHTO_MODERN", "slowpoke_well", {
      { 41, 42, 41, 42, 41, 42 }, { 75, 72, 75, 72, 71, 72 },
      { 41, 42, 85, 87, 41, 42 }, { 75, 72, 53, 53, 71, 72 },
      { 59, 76, 91, 91, 76, 61 }, { 75, 76, 91, 91, 76, 77 },
    }, well)
    local modern = profile.buildings.TILESET_JOHTO_MODERN
    table.insert(modern, 1, table.remove(modern))
  end

  for _, set in ipairs({ "CAVE", "DARK_CAVE" }) do
    local mouth = prop(set, set:lower() .. "_passage", { { 14, 15 }, { 30, 31 } }, {
      upright(0, 15, 0, 0, 15, 0, 14, 4),
      upright(0, 15, 8, 8, 11, 0, 14),
      flat(2, 13, 6, 6, 13, 16, 17),
      upright(0, 1, 0, 0, 15, 14, 2),
      upright(14, 15, 0, 0, 15, 14, 2),
      upright(0, 4, 0, 0, 3, 14, 2, 16),
      upright(11, 15, 0, 0, 3, 14, 2, 16),
      upright(5, 10, 0, 0, 1, 14, 2, 18),
      flat(2, 13, 8, 9, 14, 0),
      flat(0, 15, 16, 31, 0, 19),
    })
    mouth.bottomRows = { { 38, 38 }, { 38, 38 } }
    mouth.blockIds, mouth.blockOffset = { [0x13] = true, [0x37] = true }, { 2, 2 }
  end

  local function headstone()
    local parts = { upright(0, 13, 13, 13, 15, 1, 10), upright(2, 11, 0, 2, 12, 3, 5, 3) }
    surface(parts, 0, 9, 14, 1, 9, 2)
    return parts
  end
  prop("HOUSE", "headstone", { { 55, 40 }, { 56, 78 } }, headstone(), true)
  local offering = headstone()
  offering[#offering + 1] = upright(8, 15, 16, 19, 23, 11, 5)
  prop("HOUSE", "headstone_offering", { { 55, 40 }, { 56, 63 }, { 1, 79 } }, offering, true)
  local function flowerBox(face)
    local parts = {
      upright(1, 14, face, face, face + 7, 1, face + 6),
      flat(2, 13, 1, face - 1, 5, 8),
    }
    for row = 2, face - 1, 8 do
      local bloom, leaf = 2, 8
      if row > 2 then bloom, leaf = leaf, bloom end
      for i, inset in ipairs({ 2, 1, 0, 0, 1, 2 }) do
        local r = row + i - 1
        local h = inset == 2 and 9 or 10
        parts[#parts + 1] = flat(bloom + inset, bloom + 5 - inset, r, r, r + 4, h, h - 8)
        parts[#parts + 1] = flat(leaf + inset, leaf + 5 - inset, r, r, r + 4, 9)
      end
      parts[#parts + 1] = flat(bloom + 1, bloom + 4, row + 2, row + 3, row + 6, 11)
    end
    return parts
  end
  prop("HOUSE", "flower_box", { { 42, 43 }, { 94, 95 } }, flowerBox(8))
  prop("HOUSE", "flower_box_stack", { { 42, 43 }, { 84, 85 }, { 84, 85 }, { 94, 95 } }, flowerBox(24))
  prop("TRAIN_STATION", "short_plant", { { 80, 81 }, { 84, 85 } }, flowerBox(8))
  prop("TRAIN_STATION", "medium_plant", { { 80, 81 }, { 82, 83 }, { 84, 85 } }, flowerBox(16))
  prop("TRAIN_STATION", "station_plant", { { 80, 81 }, { 82, 83 }, { 82, 83 }, { 84, 85 } }, flowerBox(24))
  prop("HOUSE", "house_pc", { { 64, 65 }, { 32, 33 }, { 66, 67 } }, terminal())
  prop("HOUSE", "house_books", { { 50, 51 }, { 48, 49 }, { 14, 15 }, { 60, 59 } }, houseCabinet(true))
  prop("HOUSE", "house_books_drawer", { { 50, 51 }, { 14, 15 }, { 14, 15 }, { 30, 31 } }, houseCabinet(false))
  local function houseStand(unit, panel)
    local parts = {
      upright(0, 15, 16, 16, 21, 7, 16, 1),
      flat(0, 15, 17, 17, 7, 5, 4),
      unit, panel,
    }
    for _, z in ipairs({ 7, 8, 9, 20, 21, 22 }) do
      parts[#parts + 1] = flat(0, 2, 22, 22, z, 0)
      parts[#parts + 1] = flat(13, 15, 22, 22, z, 0)
    end
    return parts
  end
  prop("HOUSE", "house_tv", { { 6, 7 }, { 22, 23 }, { 30, 31 } },
    houseStand(upright(0, 15, 3, 4, 15, 8, 13, 7), flat(0, 15, 5, 5, 8, 17, 10)))
  local radio = houseStand(upright(0, 15, 6, 6, 15, 8, 13, 7), flat(0, 15, 15, 15, 8, 15, 8))
  surface(radio, 1, 14, 5, 8, 20, 17)
  radio[#radio + 1] = upright(12, 14, 1, 1, 3, 10, 2, 18)
  radio[#radio + 1] = flat(13, 13, 0, 0, 10, 21)
  prop("HOUSE", "house_radio", { { 12, 13 }, { 28, 29 }, { 30, 31 } }, radio)
  local trophy = surface({ upright(1, 14, 24, 26, 31, 14, 14, 6) }, 0, 15, 0, 0, 31, 5)
  for y = 0, 14 do
    for z = 14, 27 do
      local span = 49 - (z - 20.5) ^ 2 - (y - 6) ^ 2 * 0.7
      if span > 0 then
        local half = math.floor(math.sqrt(span) + 0.5)
        trophy[#trophy + 1] = flat(8 - half, 7 + half, 23 - y, 23 - y, z, 12 + y)
      end
    end
  end
  prop("HOUSE", "club_statue", { { 47, 47 }, { 34, 35 }, { 82, 83 }, { 37, 53 } }, trophy)
  prop("HOUSE", "club_table_edge", {
    { 5, 47, 47, 47, 47, 47, 47, 21 }, { 60, 58, 58, 58, 58, 58, 58, 59 },
  }, { upright(0, 63, 0, 8, 13, 0, 8), flat(0, 63, 0, 7, 0, 5) })
  local trainerDesk = {
    flat(0, 31, 0, 23, 0, 7),
    upright(0, 31, 24, 24, 27, 0, 24, 3),
    flat(2, 14, 12, 21, 12, 8),
    flat(5, 12, 8, 10, 8, 8),
  }
  for _, z in ipairs({ 0, 1, 2, 3, 20, 21, 22, 23 }) do
    archedFeet(trainerDesk, 32, z, 4)
  end
  prop("HOUSE", "trainer_book", {
    { 38, 39, 39, 41 }, { 70, 71, 47, 57 }, { 86, 87, 47, 21 }, { 60, 58, 58, 59 },
  }, trainerDesk)

  local board = {
    upright(0, 15, 0, 0, 11, 7, 3, 4),
    upright(1, 4, 12, 12, 15, 7, 3),
    upright(11, 14, 12, 12, 15, 7, 3),
  }
  prop("FOREST", "forest_sign", { { 1, 6 }, { 21, 22 } }, board)
  prop("BATTLE_TOWER_OUTSIDE", "tower_sign", { { 78, 79 }, { 94, 95 } }, board)
  local shrine = {
    upright(1, 4, 20, 20, 23, 5, 9),
    upright(11, 14, 20, 20, 23, 5, 9),
    upright(0, 15, 12, 12, 19, 4, 11, 4),
    upright(0, 15, 11, 3, 11, 5, 9, 12),
  }
  for i = 0, 2 do
    shrine[#shrine + 1] = upright(6 - i * 2, 9 + i * 2, 11, i, i, 5, 9, 23 - i)
  end
  prop("FOREST", "forest_shrine", { { 16, 18 }, { 48, 50 }, { 21, 22 } }, shrine)

  prop("LAB", "lab_statue", { { 76, 77 }, { 92, 93 }, { 78, 79 }, { 94, 95 } }, statue(false))
  local dragon = {
    upright(0, 6, 0, 0, 23, 0, 16),
    upright(25, 31, 0, 0, 23, 0, 16),
    upright(7, 24, 0, 0, 2, 0, 16, 21),
    upright(7, 24, 31, 31, 31, 0, 16),
  }
  for z = 0, 15 do
    dragon[#dragon + 1] = flat(7, 24, 7, 7, z, 20, 20)
    dragon[#dragon + 1] = flat(0, 31, 6, 6, z, 23)
  end
  local function carve(left, right, row, back, front)
    dragon[#dragon + 1] = upright(left, right, row, row, row, back, front - back + 1, 34 - row)
  end
  for row = 3, 8 do
    local x = 9 + math.floor((row - 3) / 3)
    local w = math.floor((row - 2) / 2)
    carve(x, x + w, row, 18 - w, 19 + w)
    carve(31 - x - w, 31 - x, row, 18 - w, 19 + w)
  end
  local snout = { 20, 21, 22, 23, 25, 25, 24, 24, 25, 26, 27, 28, 29,
    30, 31, 31, 31, 31, 30, 28, 29, 28, 26, 24, 21 }
  for i, tip in ipairs(snout) do
    local row = i + 5
    local half = math.min(9, row - 1, 2 + math.floor((30 - row) * 0.75))
    local width = math.min(half - 1, row < 15 and 7 or 5)
    carve(16 - half, 15 + half, row, 15, math.min(tip - 1, 21))
    if tip > 22 then carve(17 - half, 14 + half, row, 22, math.min(tip - 1, 24)) end
    if tip > 25 then carve(15 - width, 16 + width, row, 25, tip - 1) end
    carve(16 - width, 15 + width, row, tip, tip)
  end
  for i = 0, 3 do
    carve(4 + i, 7 + i, 9 + i, 17 + i, 18 + i)
    carve(24 - i, 27 - i, 9 + i, 17 + i, 18 + i)
  end
  prop("LAB", "shrine_dragon", {
    { 136, 139, 140, 135 }, { 152, 155, 156, 151 }, { 168, 141, 142, 167 }, { 138, 157, 158, 138 },
  }, dragon)
  local lamp = {}
  for y, radius in ipairs({ 2, 3, 3, 2, 1, 1, 1, 1, 2, 3, 2 }) do
    local depth = math.min(radius, 2)
    surface(lamp, 15 - radius, 15 + radius, 19 - y, 15 - depth, 15 + depth, y - 1)
  end
  surface(lamp, 13, 17, 20, 14, 16, 10)
  prop("LAB", "shrine_lamp", {
    { 176, 177, 178, 179 }, { 192, 193, 194, 195 }, { 208, 209, 210, 211 }, { 180, 181, 182, 183 },
  }, lamp)
  prop("LAB", "teacher_desk", { { 42, 44 }, { 58, 60 } }, { upright(0, 15, 0, 8, 15, 0, 16) })
  prop("LAB", "teacher_cabinet", { { 5, 7 }, { 19, 20 } }, cabinet(16, 8, 15, 0, 16))
  prop("LAB", "school_desk", { { 42, 43, 43, 44 }, { 58, 59, 59, 60 } }, {
    upright(0, 31, 0, 8, 15, 0, 16),
  })
  prop("LAB", "school_chair", { { 64, 65 }, { 80, 81 } }, chair(9))
  prop("ICE_PATH", "hall_healer", {
    { 40, 83, 44, 45, 45, 46, 83, 41 }, { 62, 56, 73, 14, 15, 74, 57, 63 },
    { 40, 84, 72, 30, 31, 75, 86, 41 }, { 62, 84, 88, 89, 90, 91, 85, 63 },
    { 76, 77, 56, 47, 47, 57, 78, 79 }, { 92, 93, 87, 71, 71, 71, 94, 95 },
  }, {
    flat(0, 63, 0, 47, 0, 1, 2),
    upright(14, 49, 12, 24, 31, 0, 32, 2),
    flat(10, 13, 8, 27, 8, 9, 8),
    flat(50, 53, 8, 27, 8, 9, 8),
    upright(16, 47, 0, 8, 14, 0, 8, 10),
    flat(14, 49, 0, 11, 8, 10),
    upright(10, 14, 9, 22, 24, 8, 20, 10),
    upright(49, 53, 9, 22, 24, 8, 20, 10),
  })
  prop("ICE_PATH", "hall_pc", { { 38, 39 }, { 54, 55 }, { 69, 70 } }, cabinet(16, 5, 23, 1, 14, nil, 3))
  local function healer()
    local parts = {
      upright(1, 30, 24, 25, 31, 1, 30),
      upright(0, 31, 0, 2, 10, 1, 6, 10),
      upright(8, 23, 0, 2, 8, 0, 8, 13),
      flat(8, 23, 1, 1, 0, 18, 5),
      flat(6, 25, 10, 23, 10, 9, 3),
      flat(6, 25, 21, 24, 24, 9, 3),
      flat(6, 25, 26, 27, 28, 9, 3),
      upright(12, 19, 25, 26, 30, 27, 5, 5),
    }
    for z = 1, 9 do parts[#parts + 1] = flat(6, 25, 14, 14, z, 9, 3) end
    for _, x in ipairs({ 0, 26 }) do
      parts[#parts + 1] = upright(x, x + 5, 0, 2, 14, 1, 7, 7)
      parts[#parts + 1] = flat(x, x + 5, 1, 1, 1, 18, 11)
      parts[#parts + 1] = upright(x, x + 5, 10, 25, 29, 8, 21, 7)
      parts[#parts + 1] = upright(x + 1, x + 4, 11, 24, 28, 8, 17, 8)
    end
    return parts
  end
  prop("POKECOM_CENTER", "mobile_machine", {
    { 28, 29, 30, 31 }, { 44, 45, 46, 47 }, { 60, 61, 61, 63 }, { 76, 77, 78, 79 },
  }, healer())
  prop("LAB", "lab_healer", {
    { 66, 67, 68, 69 },
    { 82, 83, 84, 85 },
    { 70, 71, 71, 73 },
    { 86, 87, 88, 89 },
  }, healer())
  prop("LAB", "lab_shelves", { { 5, 7 }, { 3, 4 }, { 3, 4 }, { 19, 20 } }, cabinet(16, 8, 31, 14, 17))
  prop("LAB", "lab_pc", { { 10, 11, 12, 13 }, { 26, 27, 28, 29 }, { 37, 38, 38, 39 } }, surface({
    upright(0, 31, 0, 16, 21, 0, 23),
    upright(2, 13, 1, 3, 10, 2, 11, 6),
    upright(14, 21, 1, 4, 10, 2, 11, 6),
    upright(22, 30, 2, 5, 11, 2, 10, 6),
    flat(2, 13, 11, 15, 15, 7, 2),
    flat(17, 21, 11, 14, 15, 6),
  }, 0, 31, 17, 0, 21, 5))
  prop("LAB", "lab_bench", {
    { 5, 6, 6, 6, 6, 7 },
    { 21, 22, 22, 22, 22, 23 },
    { 37, 38, 38, 38, 38, 39 },
  }, {
    upright(0, 47, 0, 16, 21, 0, 21),
  }, false, 6)
  prop("LAB", "elm_workstation", {
    { 16, 16, 133, 134 },
    { 129, 130, 131, 132 },
    { 145, 146, 147, 148 },
    { 161, 162, 163, 164 },
  }, surface({
    upright(0, 31, 13, 27, 31, 8, 23),
    flat(0, 31, 13, 26, 16, 4),
    upright(18, 29, 4, 5, 12, 9, 9, 5),
    flat(16, 28, 15, 21, 18, 6, 2),
    flat(4, 13, 14, 20, 17, 5),
    flat(7, 11, 15, 19, 18, 6),
  }, 0, 31, 13, 8, 15, 4))

  prop("LIGHTHOUSE", "crystal_cot", { { 70, 71 }, { 86, 87 }, { 131, 132 }, { 133, 134 } }, bed())
  prop("LIGHTHOUSE", "cot", { { 70, 71 }, { 86, 87 }, { 86, 87 }, { 59, 60 } }, bed())
  local function shipCup(parts, x, row, z)
    for i, inset in ipairs({ 2, 1, 0, 0, 0, 1, 2 }) do
      local y = i >= 6 and row + 1 or row + i - 1
      local left, right, depth = x + inset, x + 6 - inset, z + i - 1
      parts[#parts + 1] = flat(left, right, y, y, depth, 9, 2)
      parts[#parts + 1] = flat(left, right, row + 3, row + 3, depth, 10)
      if inset == 2 then
        parts[#parts + 1] = flat(left, right, row + 1, row + 1, depth, 11)
      else
        parts[#parts + 1] = flat(left, left, row + 2, row + 2, depth, 11)
        parts[#parts + 1] = flat(right, right, row + 2, row + 2, depth, 11)
      end
    end
    parts[#parts + 1] = flat(x + 7, x + 8, 0, 0, z + 3, 10)
    parts[#parts + 1] = flat(x + 8, x + 8, 0, 0, z + 3, 9)
    parts[#parts + 1] = flat(x + 7, x + 8, 0, 0, z + 3, 8)
    return parts
  end

  local function shipTable(edge)
    local parts = {
      upright(0, 31, 0, edge, edge + 2, 0, edge + 1, 5),
      upright(8, 23, edge + 3, edge + 3, edge + 7, 5, edge - 10),
    }
    for _, z in ipairs({ 16, 48 }) do
      if z + 16 < edge then
        plate(parts, z + 1, z + 1, { 6, 4, 3, 2, 2, 1, 1, 1, 2, 2, 3, 4, 6 })
      end
    end
    surface(parts, 8, 15, 6, 8, 15, 7)
    shipCup(parts, 8, 8, 8)
    if edge >= 56 then
      surface(parts, 16, 23, 40, 32, 39, 7)
      shipCup(parts, 16, 32, 32)
    end
    return parts
  end

  prop("LIGHTHOUSE", "crystal_lighthouse_table", {
    { 9, 10, 10, 12 },
    { 25, 26, 44, 28 },
    { 25, 64, 65, 28 },
    { 25, 80, 81, 28 },
    { 20, 130, 130, 53 },
    { 11, 128, 129, 11 },
  }, shipTable(40))
  prop("LIGHTHOUSE", "lighthouse_table", {
    { 9, 10, 10, 12 },
    { 25, 26, 44, 28 },
    { 25, 64, 65, 28 },
    { 25, 80, 81, 28 },
    { 20, 44, 44, 53 },
    { 11, 59, 60, 11 },
  }, shipTable(40))

  prop("MANSION", "mansion_bed", { { 6, 7 }, { 22, 23 }, { 22, 23 }, { 38, 39 } }, bed())
  local mansionDesk = workstation()
  mansionDesk[#mansionDesk + 1] = upright(4, 15, 20, 26, 27, 22, 10, 3)
  mansionDesk[#mansionDesk + 1] = upright(4, 15, 26, 27, 31, 30, 2, 5)
  for _, x in ipairs({ 4, 13 }) do
    for _, z in ipairs({ 22, 30 }) do
      mansionDesk[#mansionDesk + 1] = upright(x, x + 2, 27, 28, 30, z, 2)
    end
  end
  prop("MANSION", "mansion_pc", {
    { 42, 43, 44, 45 }, { 58, 59, 60, 61 }, { 74, 75, 76, 77 }, { 90, 91, 17, 17 },
  }, mansionDesk)

  prop("MART", "mart_display", {
    { 64, 65, 66, 43 },
    { 80, 81, 82, 69 },
    { 67, 68, 92, 93 },
    { 83, 84, 31, 85 },
  }, cabinet(32, 8, 31, 14, 17))
  local vending = cabinet(16, 8, 31, 16, 16)
  vending[#vending + 1] = flat(0, 15, 8, 8, 16, 22, 22)
  prop("MART", "vending_machine", { { 12, 13 }, { 76, 77 }, { 76, 77 }, { 78, 79 } }, vending)
  prop("MART", "mart_shelf", { { 12, 13 }, { 80, 81 }, { 80, 81 }, { 94, 95 } }, cabinet(16, 8, 31, 14, 17))
  prop("MART", "mart_glass", { { 12, 13 }, { 86, 87 }, { 88, 89 }, { 90, 91 } }, cabinet(16, 8, 31, 14, 17))
  local function counterArm(name, cap, rows, floor)
    local tiles = { cap }
    for i = 2, rows do tiles[i] = { 62, 63 } end
    local last = rows * 8 - 1
    prop("MART", name, tiles, {
      flat(0, 15, 0, last, 0, 7),
      flat(0, 15, 0, 1, 0, 6, 7),
      flat(1, 14, 2, last, 2, 6, 7),
    }, false, 8, { "GOLDENROD_DEPT_STORE_" .. floor, "CELADON_DEPT_STORE_" .. floor })
  end
  counterArm("dept_left", { 42, 59 }, 5, "5F")
  counterArm("dept_right", { 59, 43 }, 5, "5F")
  counterArm("dept_short", { 42, 59 }, 4, "4F")
  prop("MART", "dept_register", { { 32, 33 }, { 48, 49 }, { 30, 47 }, { 26, 25 } }, {
    upright(0, 15, 16, 24, 31, 0, 32),
    upright(2, 13, 13, 13, 15, 1, 15, 8),
    upright(3, 13, 16, 0, 6, 1, 8, 10),
    flat(2, 13, 7, 12, 9, 10),
  }, false, 8)

  prop("PLAYERS_HOUSE", "tv_console", { { 6, 7 }, { 22, 23 }, { 74, 75 }, { 90, 91 } }, {
    upright(0, 15, 0, 3, 15, 1, 13),
    flat(0, 15, 3, 3, 1, 11, 11),
    flat(2, 13, 16, 23, 16, 3, 4),
    flat(2, 13, 24, 31, 24, 1, 2),
  }, true)
  prop("PLAYERS_HOUSE", "red_bed", { { 40, 41 }, { 56, 57 }, { 72, 73 }, { 88, 89 } }, bed())
  prop("PLAYERS_HOUSE", "red_pc", { { 32, 33 }, { 48, 49 }, { 12, 13 } }, terminal())
  prop("PLAYERS_HOUSE", "red_shelves", { { 14, 15 }, { 30, 31 }, { 46, 47 }, { 24, 25 } }, cabinet(16, 8, 31, 14, 17))

  prop("PLAYERS_ROOM", "room_tv", { { 2, 2 }, { 59, 60 }, { 75, 76 }, { 91, 92 } }, {
    upright(0, 15, 24, 24, 31, 16, 15),
    upright(1, 14, 9, 9, 23, 17, 12, 8),
  })
  prop("PLAYERS_ROOM", "room_shelves", { { 5, 6 }, { 21, 22 }, { 37, 38 }, { 53, 54 } }, cabinet(16, 8, 31, 14, 17))
  for _, row in ipairs({ 19, 9, 41, 73 }) do
    prop("PLAYERS_ROOM", "room_bed_" .. row, {
      { 3, 4 }, { row, row + 1 }, { row + 16, row + 17 }, { 51, 52 },
    }, bed())
  end
  local dollTable = { flat(0, 31, 0, 15, 0, 6, 2) }
  for _, z in ipairs({ 1, 11 }) do
    dollTable[#dollTable + 1] = upright(1, 5, 17, 17, 21, z, 4)
    dollTable[#dollTable + 1] = upright(26, 30, 17, 17, 21, z, 4)
  end
  prop("PLAYERS_ROOM", "doll_table", {
    { 16, 17, 17, 18 }, { 32, 33, 33, 34 }, { 48, 49, 49, 50 },
  }, dollTable, false, 7)
  for _, row in ipairs({ 39, 71, 7 }) do
    local tiles = { { row, row + 1 }, { row + 16, row + 17 } }
    if row == 7 then tiles[3] = { 23, 24 } end
    local h = #tiles * 8
    tiles[#tiles + 1] = { 70, 86 }
    local plant, center = {}, row == 7 and 22 or 8
    for y = 0, h + 6 do
      local radius = y < 2 and 3 or y < 5 and 4 or 5
      if y >= 7 then
        local t = (y - 6.5) / h
        local width = row == 7 and 9 - 4 * t or 8
        radius = width * math.sqrt(4 * t * (1 - t))
      end
      for dz = -math.ceil(radius), math.ceil(radius) - 1 do
        local span = radius * radius - (dz + 0.5) ^ 2
        if span > 0 then
          local half = math.floor(math.sqrt(span) + 0.5)
          local sy = h + 6 - y
          if half > 0 then plant[#plant + 1] = flat(8 - half, 7 + half, sy, sy, center + dz, y) end
        end
      end
    end
    prop("PLAYERS_ROOM", "room_plant_" .. row, tiles, plant)
  end

  prop("POKECENTER", "center_healer", {
    { 28, 29, 30, 31 },
    { 44, 45, 46, 47 },
    { 60, 61, 61, 63 },
    { 76, 77, 78, 79 },
  }, healer())
  prop("POKECENTER", "center_cabinet", { { 4, 5 }, { 20, 21 }, { 10, 11 }, { 26, 27 } }, {
    upright(0, 15, 0, 6, 31, 14, 16),
    flat(0, 15, 5, 5, 14, 24, 24),
  })
  prop("POKECENTER", "center_pc", { { 32, 33 }, { 48, 49 }, { 64, 65 } }, terminal(true))
  prop("POKECENTER", "center_monitor", { { 3, 37 }, { 19, 53 }, { 70, 71 } }, counterMonitor())

  prop("PORT", "port_statue", { { 6, 7 }, { 22, 23 }, { 8, 9 }, { 24, 25 } }, statue(false))

  prop("RADIO_TOWER", "radio_pc", { { 46, 47 }, { 62, 63 }, { 58, 59 } }, terminal())
  local function studioDesk(width, unit, pad, top)
    local parts = { upright(0, width - 1, 0, 8, 15, 0, 16) }
    surface(parts, unit, unit + 7, top or 8, 0, 14, 7)
    for z = 3, 9 do
      parts[#parts + 1] = flat(unit, unit + 7, 0, 0, z, 15, 8)
    end
    parts[#parts + 1] = upright(unit, unit + 7, 0, 0, 7, 10, 1, 8)
    if pad then
      surface(parts, pad, pad + 7, 9, 1, 14, 7)
      parts[#parts + 1] = flat(pad, pad + 6, 2, 7, 5, 8)
    end
    return parts
  end
  prop("RADIO_TOWER", "radio_console", { { 5, 7, 36, 6 }, { 21, 22, 76, 77 } }, studioDesk(32, 16))
  prop("RADIO_TOWER", "crystal_mixer", { { 5, 7, 90, 36 }, { 21, 23, 23, 140 } }, studioDesk(32, 24, 16))
  prop("RADIO_TOWER", "mixer", { { 5, 7, 90, 36 }, { 21, 23, 23, 64 } }, studioDesk(32, 24, 16))
  local reader = {
    flat(0, 7, 0, 7, 0, 15, 16),
    flat(0, 7, 0, 7, 8, 15, 16),
    upright(0, 7, 0, 8, 23, 16, 2),
  }
  prop("RADIO_TOWER", "card_reader", { { 17 }, { 84 }, { 85 } }, reader)
  prop("RADIO_TOWER", "crystal_card_reader", { { 17 }, { 91 }, { 92 } }, reader)
  prop("RADIO_TOWER", "lobby_return", {
    { 5, 6 }, { 8, 9 }, { 8, 9 }, { 8, 9 }, { 8, 9 }, { 21, 22 },
  }, surface({
    flat(0, 15, 0, 39, 0, 7),
    flat(1, 14, 2, 39, 0, 6, 7),
    flat(1, 14, 31, 39, 38, 6, 7),
    upright(0, 15, 39, 40, 47, 47, 1),
  }, 0, 15, 39, 40, 46, 7), false, 8)
  prop("RADIO_TOWER", "lobby_counter", {
    { 7, 7, 7, 7, 7, 7, 7, 7 }, { 23, 23, 23, 23, 23, 23, 23, 23 },
  }, { upright(0, 63, 0, 8, 15, 0, 16) })
  prop("RADIO_TOWER", "lobby_unit", {
    { 7, 7, 7, 7, 7, 36 }, { 23, 23, 23, 23, 23, 23 },
  }, studioDesk(48, 40, nil, 9))
  prop("RADIO_TOWER", "director_unit", { { 7, 7, 7, 36 }, { 23, 23, 23, 22 } }, studioDesk(32, 24, nil, 9))
  prop("RADIO_TOWER", "lavender_unit", {
    { 7, 7, 90, 7, 36, 6 }, { 23, 23, 23, 23, 23, 22 },
  }, studioDesk(48, 32, 16, 9))
  local broadcast = {
    flat(0, 31, 0, 40, 2, 8, 3),
    upright(0, 31, 40, 41, 47, 42, 2),
    upright(12, 19, 40, 41, 47, 5, 36),
  }
  surface(broadcast, 0, 15, 16, 3, 17, 8)
  broadcast[#broadcast + 1] = flat(7, 11, 11, 14, 10, 9)
  broadcast[#broadcast + 1] = upright(9, 10, 10, 10, 14, 11, 2, 10)
  for row, span in ipairs({ { 7, 11 }, { 6, 12 }, { 5, 13 }, { 4, 12 }, { 3, 12 },
                            { 2, 11 }, { 2, 11 }, { 2, 10 }, { 3, 10 }, { 4, 10 } }) do
    local inset = (row == 1 or row == 10) and 1 or 0
    broadcast[#broadcast + 1] = upright(span[1], span[2], row, row, row, 10 + inset, 4 - 2 * inset, 24 - row)
  end
  prop("RADIO_TOWER", "broadcast_table", {
    { 37, 38, 7, 6 }, { 53, 54, 25, 9 }, { 8, 25, 25, 9 },
    { 78, 79, 25, 9 }, { 94, 95, 25, 9 }, { 21, 24, 24, 22 },
  }, broadcast)
  prop("RADIO_TOWER", "broadcast_stool", { { 39, 40 }, { 55, 56 } },
    cushion({ 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 7 }, 8, 5))
  for _, tile in ipairs({ 83, 52 }) do
    local parts = {
      upright(5, 10, 9, 10, 15, 5, 6),
      flat(4, 11, 13, 13, 5, 0),
      flat(4, 11, 13, 13, 10, 0),
    }
    for z = 1, 14 do
      local half = math.floor(math.sqrt(49 - (z - 7.5)^2) + 0.5)
      local row = math.floor((z - 1) * 9 / 14)
      parts[#parts + 1] = flat(8 - half, 7 + half, row, row, z, 7, 2)
    end
    if tile == 52 then
      surface(parts, 8, 13, 6, 5, 10, 7)
      parts[#parts + 1] = flat(14, 14, 5, 5, 8, 7, 2)
      parts[#parts + 1] = flat(13, 13, 6, 6, 11, 7)
      parts[#parts + 1] = flat(9, 11, 2, 2, 5, 11, 4)
      parts[#parts + 1] = flat(8, 12, 3, 4, 6, 10, 3)
      parts[#parts + 1] = flat(8, 8, 3, 4, 6, 11)
      parts[#parts + 1] = flat(9, 11, 5, 5, 8, 8)
      parts[#parts + 1] = flat(9, 11, 4, 4, 8, 11, 3)
      for z = 6, 7 do
        parts[#parts + 1] = flat(12, 12, 5, 5, z, 11, 4)
        parts[#parts + 1] = flat(13, 13, 3, 3, z, 10)
        parts[#parts + 1] = flat(13, 13, 3, 3, z, 8)
        parts[#parts + 1] = flat(14, 14, 2, 2, z, 10, 3)
      end
    end
    prop("RADIO_TOWER", tile == 83 and "round_table" or "cup_table", { { 82, tile }, { 80, 81 } }, parts)
    if tile == 83 then
      prop("RADIO_TOWER", "studio_table", { { 141, 142 }, { 80, 81 } }, parts)
    end
  end
  prop("RADIO_TOWER", "studio_stool", { { 44, 45 }, { 60, 61 } },
    cushion({ 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 7 }, 8, 5))
  local topiaryRow = {}
  for i = 0, 2 do topiary(topiaryRow, 12 + i * 20, i * 16, 56) end
  prop("RADIO_TOWER", "topiary_row", {
    { 70, 71 }, { 72, 73 }, { 70, 71 }, { 72, 73 }, { 70, 71 }, { 72, 73 }, { 72, 73 }, { 74, 75 },
  }, topiaryRow, true)
  prop("RADIO_TOWER", "crystal_topiary_row", {
    { 128, 129 }, { 130, 131 }, { 132, 133 }, { 134, 135 }, { 136, 137 }, { 130, 131 }, { 68, 69 }, { 74, 75 },
  }, topiaryRow, true)
  prop("RADIO_TOWER", "crystal_topiary", { { 70, 71 }, { 72, 73 }, { 68, 69 }, { 74, 75 } }, topiary(), true)
  prop("RADIO_TOWER", "crystal_topiary_side", { { 128, 129 }, { 130, 131 }, { 68, 69 }, { 74, 75 } }, topiary(), true)
  prop("RADIO_TOWER", "topiary", { { 70, 71 }, { 72, 73 }, { 72, 73 }, { 74, 75 } }, topiary(), true)
  for _, z in ipairs({ 0, 8 }) do
    prop("RADIO_TOWER", z == 0 and "reception" or "director_terminal",
      { { 86, 87 }, { 88, 89 }, { 76, 77 } }, {
        upright(0, 15, 14, 16, 23, z, 16),
        upright(1, 14, 0, 4, 11, z, 10, 8),
        flat(1, 14, 4, 4, z, 14, 6),
        flat(0, 15, 18, 18, z, 6, 6),
        flat(2, 13, 12, 14, z + 12, 8),
      }, false, nil, { z == 0 and "RADIO_TOWER_1F" or "RADIO_TOWER_5F" })
  end

  prop("TOWER", "tower_ball", { { 40, 41 }, { 56, 57 }, { 42, 43 }, { 58, 59 } }, statue(true), true)
  prop("TOWER", "sprout_statue", { { 74, 75 }, { 90, 91 }, { 76, 92 }, { 54, 55 } }, statue(true), true)
  prop("TOWER", "tower_statue", { { 34, 35 }, { 50, 51 }, { 38, 39 }, { 54, 55 } }, statue(false))

  local function timberRail(parts, z)
    parts[#parts + 1] = upright(0, 15, 5, 5, 8, z + 7, 3, 5)
    parts[#parts + 1] = upright(2, 6, 1, 1, 13, z + 6, 5)
    parts[#parts + 1] = upright(10, 14, 1, 1, 13, z + 6, 5)
    return parts
  end
  local corner = timberRail(timberRail({}, 0), 16)
  corner[#corner + 1] = upright(11, 13, 5, 5, 8, 11, 11, 5)
  prop("TRADITIONAL_HOUSE", "trio_rail", { { 64, 64 }, { 65, 65 }, { 64, 64 }, { 65, 65 } }, corner)
  prop("TRADITIONAL_HOUSE", "barn_rail", { { 64, 64 }, { 65, 65 } }, timberRail({}, 0))
  prop("TRAIN_STATION", "station_rail", { { 8, 8 }, { 24, 24 } }, {
    upright(0, 15, 6, 6, 7, 7, 3, 6),
    upright(2, 6, 4, 4, 13, 6, 5),
    upright(10, 14, 4, 4, 13, 6, 5),
  })
  prop("TRADITIONAL_HOUSE", "kurt_bench", {
    { 35, 34, 34, 34, 34, 34, 34, 36 },
    { 51, 50, 50, 12, 13, 50, 7, 52 },
    { 66, 21, 21, 50, 50, 28, 29, 67 },
    { 35, 36, 81, 81, 81, 81, 81, 38 },
  }, {
    flat(0, 63, 0, 23, 0, 7, 2),
    flat(0, 15, 24, 31, 24, 7, 2),
    upright(16, 63, 24, 26, 31, 21, 3),
    upright(1, 4, 24, 26, 31, 1, 4),
    upright(59, 62, 24, 26, 31, 1, 4),
    flat(27, 31, 8, 12, 8, 9, 2),
    flat(34, 38, 10, 14, 10, 9, 2),
    flat(41, 47, 16, 22, 16, 8),
    upright(48, 55, 8, 12, 19, 9, 11, 8),
  })
  prop("TRADITIONAL_HOUSE", "kurt_side", {
    { 35, 34, 34, 36 }, { 51, 50, 50, 52 }, { 35, 36, 81, 38 },
  }, {
    flat(0, 31, 0, 15, 0, 7, 2),
    flat(0, 15, 16, 23, 16, 7, 2),
    upright(16, 31, 16, 18, 23, 13, 3),
    upright(1, 4, 16, 18, 23, 1, 4),
    upright(27, 30, 16, 18, 23, 1, 4),
  })
  for _, count in ipairs({ 4, 1 }) do
    local rows = {}
    for i = 1, count do rows[i] = { 51, 52 } end
    rows[count + 1] = { 37, 38 }
    local edge = count * 8
    prop("TRADITIONAL_HOUSE", "kurt_return_" .. count, rows, {
      flat(0, 15, 0, edge - 1, 0, 7, 2),
      upright(0, 15, edge, edge + 2, edge + 7, edge - 3, 3),
    })
  end
  prop("TRADITIONAL_HOUSE", "low_table", {
    { 35, 34, 34, 36 },
    { 66, 21, 21, 67 },
    { 66, 21, 21, 67 },
    { 51, 50, 50, 52 },
    { 37, 81, 81, 38 },
  }, {
    flat(0, 31, 0, 31, 0, 5, 2),
    upright(1, 5, 32, 33, 36, 2, 5),
    upright(26, 30, 32, 33, 36, 2, 5),
    upright(1, 5, 32, 33, 36, 25, 5),
    upright(26, 30, 32, 33, 36, 25, 5),
  })

  prop("TRAIN_STATION", "train_station_statue", { { 72, 73 }, { 88, 89 }, { 74, 75 }, { 90, 91 } }, statue(false))
  prop("TRAIN_STATION", "train_station_dojo", { { 72, 73 }, { 88, 89 }, { 16, 1 }, { 90, 91 } }, statue(false))
  prop("TRAIN_STATION", "station_seat", { { 64, 65 }, { 66, 67 } }, {
    upright(1, 14, 4, 10, 14, 2, 13),
    upright(1, 14, 0, 1, 5, 1, 4, 5),
  })
  prop("TRAIN_STATION", "turnstile", { { 53, 54 }, { 55, 56 }, { 57, 58 }, { 59, 60 } }, {
    upright(1, 14, 0, 24, 31, 0, 32),
    flat(5, 10, 4, 18, 4, 9, 2),
  })
  prop("TRAIN_STATION", "magnet_train", {
    { 31, 5, 6, 10, 10, 10, 9, 10, 10, 10, 10, 10, 10, 9, 10, 10, 10, 11, 12, 31 },
    { 20, 21, 22, 26, 26, 26, 25, 26, 26, 26, 26, 26, 26, 25, 26, 26, 26, 27, 28, 29 },
    { 36, 37, 38, 39, 7, 47, 41, 39, 40, 40, 40, 40, 42, 41, 7, 47, 42, 43, 44, 45 },
    { 32, 31, 46, 31, 23, 0, 46, 31, 31, 31, 31, 31, 31, 46, 23, 0, 31, 46, 31, 15 },
  }, {
    upright(20, 139, 0, 12, 31, 3, 26),
    upright(8, 19, 7, 11, 31, 6, 20),
    upright(140, 151, 7, 11, 31, 6, 20),
    upright(0, 7, 12, 15, 28, 9, 14),
    upright(152, 159, 12, 15, 28, 9, 14),
    flat(28, 131, 1, 8, 9, 21, 2),
  })

  prop("UNDERGROUND", "underground_statue", { { 7, 8 }, { 23, 24 }, { 9, 25 }, { 48, 49 } }, statue(false))

  prop("CHAMPIONS_ROOM", "lance_statue", { { 152, 153 }, { 154, 155 }, { 156, 157 }, { 158, 159 } }, {
    upright(1, 14, 16, 18, 25, 16, 15),
    upright(0, 15, 13, 15, 17, 16, 16, 8),
    upright(2, 13, 0, 3, 12, 19, 9, 11),
    upright(6, 15, 3, 5, 9, 23, 7, 14),
  })
  local giftShelves = cabinet(32, 0, 31, 12, 18, 9)
  for _, row in ipairs({ 8, 16, 23 }) do
    for z = 30, 31 do
      giftShelves[#giftShelves + 1] = flat(0, 31, row, row, z, 31 - row)
      giftShelves[#giftShelves + 1] = flat(0, 31, row + 1, row + 1, z, 30 - row)
    end
  end
  prop("TRADITIONAL_HOUSE", "gift_shelves", {
    { 6, 7, 7, 32 }, { 22, 23, 23, 48 }, { 33, 39, 39, 40 }, { 49, 55, 55, 56 },
  }, giftShelves)
  prop("TRADITIONAL_HOUSE", "theater_screen", { { 43, 44, 45, 75 }, { 59, 60, 61, 91 }, { 37, 81, 81, 38 } }, {
    upright(2, 5, 17, 18, 21, 10, 6),
    upright(26, 29, 17, 18, 21, 10, 6),
    upright(0, 31, 0, 3, 17, 9, 8, 4),
  })
  prop("LAB", "oak_shelves", { { 5, 7 }, { 3, 4 }, { 3, 4 }, { 53, 54 } }, cabinet(16, 8, 31, 14, 17))
  prop("RADIO_TOWER", "studio_shelves", { { 48, 49 }, { 26, 27 }, { 26, 27 }, { 10, 11 } }, cabinet(16, 8, 31, 14, 17))
  prop("FACILITY", "specimen_case", { { 64, 66 }, { 10, 11 }, { 10, 11 }, { 26, 27 } }, cabinet(16, 8, 31, 14, 17))
  prop("FACILITY", "sofa", { { 35, 36, 36, 37 }, { 87, 88, 88, 89 } }, {
    upright(1, 30, 0, 2, 6, 1, 5, 5),
    upright(1, 30, 8, 11, 15, 1, 14),
    upright(0, 3, 4, 5, 8, 4, 10, 5),
    upright(28, 31, 4, 5, 8, 4, 10, 5),
  })
  prop("FACILITY", "study_table", {
    { 64, 65, 65, 66 }, { 80, 81, 81, 82 }, { 80, 72, 73, 82 }, { 83, 58, 58, 84 },
  }, {
    flat(0, 31, 0, 26, 1, 6, 3),
    flat(8, 23, 16, 23, 17, 7),
    upright(1, 4, 26, 27, 31, 2, 4),
    upright(27, 30, 26, 27, 31, 2, 4),
    upright(1, 4, 26, 27, 31, 23, 4),
    upright(27, 30, 26, 27, 31, 23, 4),
  })
  prop("TOWER", "sprout_altar", { { 66, 67 }, { 90, 91 }, { 76, 92 }, { 54, 55 } }, statue(true), true)
  prop("TOWER", "tin_guardian", { { 34, 35 }, { 50, 51 }, { 18, 19 }, { 54, 55 } }, statue(false))
  prop("RUINS_OF_ALPH", "alph_guardian", { { 14, 15 }, { 30, 31 }, { 46, 47 }, { 62, 63 } }, statue(false))
  local puzzle = cabinet(32, 0, 15, 0, 16, 15)
  puzzle[#puzzle + 1] = flat(0, 31, 0, 6, 8, 15)
  prop("RUINS_OF_ALPH", "alph_puzzle", { { 6, 6, 6, 6 }, { 71, 72, 73, 74 } }, puzzle)
  prop("RUINS_OF_ALPH", "alph_pedestal", { { 80, 81 }, { 82, 83 } }, {
    upright(0, 15, 0, 8, 15, 0, 16),
  }, false, 8)
  prop("UNDERGROUND", "rocket_guardian", { { 69, 70 }, { 85, 86 }, { 9, 25 }, { 48, 49 } }, statue(false))
  prop("UNDERGROUND", "rocket_desk", { { 64, 65, 78, 79 }, { 80, 93, 94, 95 }, { 38, 39, 54, 55 } }, deskMonitor({
    upright(0, 31, 15, 16, 22, 3, 20),
    upright(19, 25, 15, 15, 15, 6, 8, 7),
    flat(10, 15, 9, 14, 14, 7),
  }, 18, 14, 8, 15, { 4, 5, 5, 6, 6, 7, 7, 7, 5 }))
  prop("UNDERGROUND", "rocket_chair", { { 40, 41 }, { 56, 57 } }, chair(11))
  prop("UNDERGROUND", "passage_plant", { { 30, 31 }, { 46, 47 }, { 62, 63 }, { 16, 16 } },
    officePlant(23, { 3, 4, 4, 4, 5, 5, 5 }), true)
  local mansionPlant = roundPot(8, 14, { 3, 4, 5, 5, 5, 6, 6 })
  foliage(mansionPlant, 0, 7, 7, 8)
  prop("MANSION", "mansion_plant", { { 46, 47 }, { 94, 95 } }, mansionPlant, true)
  prop("POKECENTER", "indigo_shelves", { { 92, 93 }, { 94, 95 }, { 94, 95 }, { 42, 43 } },
    cabinet(16, 8, 31, 14, 17, 8))
  prop("RADIO_TOWER", "studio_files", {
    { 144, 145, 146, 147 }, { 148, 149, 150, 151 }, { 152, 153, 154, 155 }, { 156, 157, 158, 159 },
  }, cabinet(32, 8, 31, 12, 18))
  prop("TRADITIONAL_HOUSE", "tatami_radio", { { 10, 11 }, { 26, 27 } }, {
    upright(0, 14, 13, 8, 14, 4, 9),
    flat(1, 13, 13, 13, 7, 7),
    flat(2, 4, 5, 5, 7, 8), flat(4, 6, 4, 4, 7, 9), flat(6, 8, 3, 3, 7, 10),
    flat(8, 10, 2, 2, 7, 11), flat(10, 12, 1, 1, 7, 12),
  })
  local cornerTill = {
    upright(0, 15, 16, 16, 23, 8, 16),
    upright(2, 15, 15, 12, 15, 9, 13, 8),
    upright(7, 15, 15, 5, 11, 16, 1, 12),
    flat(2, 7, 6, 11, 14, 12),
  }
  for z = 10, 15 do cornerTill[#cornerTill + 1] = flat(7, 15, 15, 15, z, 18, 7) end
  surface(cornerTill, 0, 15, 15, 8, 22, 7)
  prop("GAME_CORNER", "corner_register", { { 52, 53 }, { 64, 65 }, { 30, 30 } }, cornerTill)
  prop("FACILITY", "alph_printer", { { 92, 93 }, { 94, 95 }, { 22, 23 } }, {
    upright(0, 15, 10, 12, 22, 6, 17),
    upright(2, 13, 0, 3, 9, 7, 11, 11),
    flat(3, 12, 9, 11, 18, 11),
  })
  local function generator(name, top, face)
    local mid, foot = {}, {}
    for i, tile in ipairs(top) do
      mid[i] = tile == 59 and tile or tile + 16
      foot[i] = face[i] == 59 and face[i] or face[i] + 16
    end
    local parts = cabinet(32, 16, 31, 0, 32)
    for i, tile in ipairs(top) do
      if tile == 70 then
        local x = (i - 1) * 8
        parts[#parts + 1] = upright(x, x + 7, 0, 16, 31, 0, 32, 2)
      end
    end
    prop("FACILITY", name, { top, mid, face, foot }, parts)
  end
  generator("signal_left", { 69, 69, 70, 69 }, { 10, 11, 75, 10 })
  generator("signal_middle", { 69, 70, 69, 69 }, { 11, 75, 10, 11 })
  generator("signal_end", { 69, 70, 69, 59 }, { 74, 75, 74, 59 })
  for _, tile in ipairs({ 7, 62 }) do
    local bed = { upright(1, 14, 8, 8, 15, 1, 14), flat(2, 13, 1, 7, 5, 9, 2) }
    if tile == 7 then
      for _, x in ipairs({ 2, 8 }) do
        bed[#bed + 1] = flat(x, x + 5, 2, 5, 6, 10)
        bed[#bed + 1] = flat(x + 1, x + 4, 2, 5, 6, 11)
      end
    else
      for _, center in ipairs({ { 4, 4 }, { 9, 3 }, { 11, 5 } }) do
        local x, y = center[1], center[2]
        bed[#bed + 1] = flat(x, x + 1, y, y + 1, y + 4, 11, 2)
      end
    end
    prop("ELITE_FOUR_ROOM", tile == 7 and "hedge" or "flower_hedge", {
      { tile, tile + 1 }, { 23, 24 },
    }, bed)
  end
  local rail = { upright(0, 15, 9, 9, 14, 5, 6) }
  for x = 2, 13 do
    local row = math.max(0, math.abs(7.5 - x) - 2.5)
    local last = (x < 5 or x > 10) and 8 or row + 2
    rail[#rail + 1] = upright(x, x, row, row, last, 7, 2, 14 - last)
  end
  prop("PARK", "park_rail", { { 35, 36 }, { 51, 52 } }, rail)
  prop("PARK", "park_south_rail", { { 37, 38 }, { 53, 54 } }, {
    upright(0, 15, 2, 1, 3, 6, 4, 8),
    upright(2, 3, 4, 4, 11, 7, 2),
    upright(12, 13, 4, 4, 11, 7, 2),
    upright(4, 4, 4, 4, 10, 7, 2, 1),
    upright(11, 11, 4, 4, 10, 7, 2, 1),
    upright(5, 10, 5, 5, 7, 7, 2, 5),
  })
  do
    local function sideRail(west, section, rows)
      local tiles = {}
      for i, tile in ipairs(rows) do tiles[i] = west and { tile, 5 } or { 5, tile } end
      local x = west and 9 or 1
      local parts = { upright(x, x + 5, 1, 1, 6, 0, 32) }
      for z = 0, 31, 8 do
        parts[#parts + 1] = flat(x, x + 5, 32, 32, z, 5, 6)
      end
      for z = 0, 16, 16 do
        for i = 2, #rail do
          local part = rail[i]
          local col = part.x[1]
          local row = (col == 3 or col == 12) and 32 or 0
          local h = part.facade[2] - part.facade[1] + 1
          parts[#parts + 1] = flat(x + 2, x + 3, row, row, z + col, part.rise + h - 1, h)
        end
      end
      local left, right = west and 0 or 6, west and 9 or 15
      if section == "north" then
        parts[#parts + 1] = upright(left, right, 26, 25, 30, 21, 6)
      elseif section == "south" then
        parts[#parts + 1] = upright(left, right, 2, 1, 3, 6, 4, 8)
        parts[#parts + 1] = upright(west and 7 or 6, west and 9 or 8, 1, 1, 3, 6, 4, 5)
      end
      local fence = prop("PARK", (west and "park_west_" or "park_east_") .. section, tiles, parts)
      fence.bottomRows = { { 43, 43 } }
    end
    for _, west in ipairs({ true, false }) do
      sideRail(west, "north", { 27, 67, 83, 43 })
      sideRail(west, "south", { 43, 27, 67, 83 })
      sideRail(west, "run", { 27, 67, 67, 83 })
    end
  end
  local function parkBed(name, tiles)
    local parts = {
      upright(0, 31, 24, 24, 31, 2, 27),
      flat(0, 31, 1, 23, 2, 7),
      flat(0, 31, 1, 3, 25, 7),
    }
    for r = 2, 3 do
      for c, tile in ipairs(tiles[r]) do
        if tile == 3 then
          local x, y = (c - 1) * 8, (r - 1) * 8
          parts[#parts + 1] = flat(x + 1, x + 4, y + 3, y + 6, y + 4, 8)
          parts[#parts + 1] = flat(x + 3, x + 6, y + 1, y + 4, y + 2, 9, 2)
        end
      end
    end
    prop("PARK", "park_bed_" .. name, tiles, parts)
  end
  parkBed("left", {
    { 55, 56, 56, 56 }, { 71, 3, 1, 3 }, { 71, 3, 3, 3 }, { 87, 88, 88, 88 },
  })
  parkBed("middle", {
    { 56, 56, 56, 56 }, { 3, 3, 1, 3 }, { 3, 1, 3, 3 }, { 88, 88, 88, 88 },
  })
  parkBed("right", {
    { 56, 56, 56, 57 }, { 1, 3, 3, 73 }, { 3, 1, 3, 73 }, { 88, 88, 88, 89 },
  })
  prop("PARK", "park_bench", { { 7, 8, 9, 10 }, { 23, 24, 25, 26 }, { 39, 40, 41, 42 } }, {
    upright(0, 31, 0, 1, 7, 4, 3, 6),
    flat(0, 31, 8, 17, 7, 6, 2),
    upright(1, 4, 17, 17, 21, 5, 11),
    upright(27, 30, 17, 17, 21, 5, 11),
  })
  local basin = {}
  for z = 0, 15 do
    local half = math.floor(math.sqrt(64 - (z - 7.5) ^ 2) + 0.5)
    basin[#basin + 1] = flat(12 - half, 11 + half, z, z, z, 4, 5)
    if half > 4 then basin[#basin + 1] = flat(15 - half, 8 + half, z, z, z, 6, 2) end
  end
  prop("PARK", "park_basin", { { 76, 77, 78 }, { 92, 93, 94 } }, basin)
  local cushions = {
    flat(0, 15, 0, 12, 1, 6, 3),
    flat(0, 15, 13, 25, 17, 6, 3),
    upright(1, 14, 27, 27, 29, 2, 27, 1),
  }
  for _, x in ipairs({ 2, 10 }) do
    for _, z in ipairs({ 3, 26 }) do
      cushions[#cushions + 1] = upright(x, x + 3, 30, 30, 31, z, 3)
    end
  end
  prop("MART", "dept_seats", { { 34, 35 }, { 50, 51 }, { 36, 37 }, { 52, 53 } }, cushions)
  prop("MART", "roof_seats", { { 34, 35 }, { 50, 51 }, { 36, 37 }, { 139, 140 } }, cushions)
  local shrubs = { upright(0, 31, 8, 8, 15, 0, 13) }
  for _, x in ipairs({ 9, 22 }) do
    for z = 2, 13 do
      local half = math.floor(math.sqrt(42 - (z - 7.5)^2))
      local row = math.floor((z - 2) / 2) + 1
      shrubs[#shrubs + 1] = flat(x - half, x + half, row, row, z - 1, 10, 3)
      if half >= 5 then
        shrubs[#shrubs + 1] = flat(x - half + 2, x + half - 2, row, row, z - 1, 12, 2)
      end
    end
  end
  prop("MART", "roof_planter", { { 131, 132, 133, 134 }, { 147, 148, 148, 149 } }, shrubs)
  prop("MART", "sale_stand", {
    { 176, 177, 178 }, { 185, 186, 179 }, { 187, 188, 181 }, { 189, 190, 184 },
    { 145, 145, 145 }, { 145, 145, 145 }, { 176, 177, 178 }, { 182, 183, 184 },
  }, {
    upright(0, 23, 48, 56, 63, 0, 8),
    upright(0, 7, 9, 23, 31, 8, 16),
    upright(8, 15, 9, 23, 31, 8, 16),
    upright(0, 7, 9, 23, 27, 9, 8, 9),
    upright(8, 15, 16, 23, 27, 16, 8, 9),
    upright(16, 23, 8, 24, 31, 8, 20),
    upright(0, 23, 48, 56, 63, 48, 16),
  })
  prop("MART", "roof_panel", { { 192, 193, 194, 195 }, { 208, 209, 210, 211 } },
    cabinet(32, 2, 15, 0, 15, 1))
  prop("MART", "roof_unit", { { 217, 218 }, { 219, 220 } }, {
    upright(6, 15, 1, 3, 15, 0, 13),
    flat(7, 14, 5, 6, 13, 9, 2),
  })
  do
    local roof = { "GOLDENROD_DEPT_STORE_ROOF" }
    local north, south, base = {}, {}, {}
    for i = 1, 24 do north[i] = i == 24 and 130 or 129 end
    for i = 1, 32 do
      south[i] = i == 1 and 160 or i == 32 and 162 or 161
      base[i] = 150
    end
    local function bar(right)
      return {
        upright(0, right, 0, 2, 7, 1, 2),
        flat(0, right, 0, 2, 0, 7, 2),
        flat(0, right, 0, 0, 3, 7, 2),
      }
    end
    local back = bar(191)
    back[#back + 1] = flat(188, 191, 4, 7, 4, 7, 8)
    prop("MART", "dept_rail_north", { north }, back, false, nil, roof)
    prop("MART", "dept_rail_south", { south, base }, bar(255), false, nil, roof)
    local function side(name, tile, count, x)
      local rows = {}
      for i = 1, count do rows[i] = { tile } end
      prop("MART", "dept_rail_" .. name, rows, {
        flat(x, x + 3, 0, count * 8 - 1, 0, 7, 2),
        flat(x + 1, x + 2, 0, count * 8 - 1, 0, 5, 6),
      }, false, nil, roof)
    end
    side("west", 144, 12, 0)
    side("east", 146, 5, 4)
    side("between", 146, 2, 4)
  end
  prop("MART", "roof_binoculars", { { 153, 154 }, { 169, 170 } }, {
    flat(12, 15, 8, 15, 0, 7, 2),
    flat(12, 15, 8, 15, 8, 7, 2),
    flat(13, 14, 8, 15, 0, 5, 6),
    flat(13, 14, 8, 15, 8, 5, 6),
    flat(1, 10, 9, 15, 5, 2, 3),
    upright(4, 7, 7, 7, 13, 7, 4, 3),
    upright(1, 12, 1, 3, 6, 3, 5, 10),
    upright(1, 12, 1, 3, 6, 10, 5, 10),
    flat(4, 9, 5, 6, 8, 12, 3),
  })
  prop("FACILITY", "office_chair", { { 14, 15 }, { 30, 31 } }, chair(8))
  prop("GATE", "gate_chair", { { 84, 85 }, { 86, 87 } }, chair(8))
  prop("GATE", "gate_pc", { { 72, 73 }, { 74, 75 }, { 78, 79 } }, terminal())
  prop("GATE", "gate_side_register", { { 24, 25 }, { 14, 15 }, { 32, 33 }, { 24, 25 }, { 36, 37 } }, {
    upright(0, 15, 24, 24, 31, 0, 39),
    upright(0, 15, 24, 32, 39, 39, 1),
    upright(2, 13, 5, 7, 13, 7, 8, 8),
    flat(2, 13, 14, 23, 15, 9, 2),
  }, false, 8)
  prop("GATE", "gate_register", { { 8, 9 }, { 14, 15 }, { 32, 33 }, { 24, 25 } }, {
    upright(0, 15, 24, 25, 31, 0, 32),
    upright(2, 13, 5, 7, 13, 7, 8, 7),
    flat(2, 13, 14, 23, 15, 8, 2),
  }, false, 7)
  do
    local parts = { upright(5, 10, 11, 12, 15, 5, 6) }
    for row, inset in ipairs({ 6, 4, 3, 3, 2, 2, 2, 3, 3, 4, 6 }) do
      parts[#parts + 1] = flat(inset, 15 - inset, row + 2, row + 2, row + 1, 5, 2)
    end
    prop("GATE", "link_stool", { { 64, 65 }, { 62, 63 } }, parts, false, 6)
  end
  prop("GATE", "trade_desk", { { 48, 49, 50, 51 }, { 36, 37, 36, 37 } }, {
    upright(0, 31, 0, 8, 15, 0, 16),
    flat(3, 11, 0, 6, 4, 9, 2),
    flat(20, 28, 0, 6, 4, 9, 2),
  })
  prop("GATE", "battle_desk", { { 52, 46, 47, 52 }, { 42, 43, 44, 45 }, { 58, 59, 60, 61 } }, {
    upright(0, 31, 9, 16, 22, 8, 16),
    upright(8, 23, 0, 5, 16, 10, 11, 7),
    upright(12, 19, 0, 2, 14, 10, 8, 8),
  })
  prop("LIGHTHOUSE", "ship_stool", { { 7, 8 }, { 23, 24 } },
    cushion({ 2, 2, 3, 4, 4, 5, 5, 6, 6, 7, 7, 7 }, 8, 6, 8))
  local captain = cushion({ 11, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15, 15 }, 16, 6, 16)
  captain[#captain + 1] = upright(3, 12, 1, 1, 10, 5, 3, 7)
  captain[#captain + 1] = upright(4, 11, 0, 0, 0, 5, 3, 17)
  prop("LIGHTHOUSE", "captain_chair", { { 84, 85 }, { 66, 67 }, { 23, 24 } }, captain)
  for _, crystal in ipairs({ false, true }) do
    local edge = crystal and { 20, 130, 130, 53 } or { 20, 44, 44, 53 }
    local foot = crystal and { 11, 128, 129, 11 } or { 11, 59, 60, 11 }
    local prefix = crystal and "crystal_" or ""
    local trim = edge[2]
    prop("LIGHTHOUSE", prefix .. "cabin_drawers", {
      { 9, 10, 10, 12 }, { 20, 26, trim, 53 }, { 59, 60, 59, 60 },
    }, shipCup({
      upright(0, 31, 0, 16, 23, 6, 17),
      flat(0, 31, 0, 7, 0, 7, 8),
      upright(8, 15, 7, 7, 7, 8, 14, 7),
    }, 8, 8, 14))
    prop("LIGHTHOUSE", prefix .. "captain_desk", {
      { 9, 10, 10, 10, 10, 12 }, { 25, 44, 68, 69, 44, 28 },
      { 20, trim, trim, trim, trim, 53 }, { 59, 60, 11, 11, 59, 60 },
    }, {
      flat(0, 47, 0, 23, 4, 8, 2),
      upright(0, 15, 24, 25, 31, 5, 22),
      upright(32, 47, 24, 25, 31, 5, 22),
      flat(16, 31, 8, 15, 12, 9),
    })
    local rows = {
      { 9, 10, 10, 12 }, { 25, 26, 44, 28 }, { 25, 64, 65, 28 }, { 25, 80, 81, 28 },
      { 25, 44, 26, 28 }, { 25, 44, 44, 28 }, edge, foot,
    }
    prop("LIGHTHOUSE", prefix .. "ship_small", { rows[1], rows[2], edge, foot }, shipTable(24))
    prop("LIGHTHOUSE", prefix .. "cabin_table", rows, shipTable(56))
    prop("LIGHTHOUSE", prefix .. "mess_table", {
      rows[1], rows[2], rows[3], rows[4], rows[5], rows[6], rows[3], rows[4], edge, foot,
    }, shipTable(72))
  end
end

return profile
