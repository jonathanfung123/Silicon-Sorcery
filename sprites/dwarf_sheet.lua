-- Made by tools/dwarf_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { "S", "SE", "E", "NE", "N" },
         frames = { "idle", "walk1", "walk2", "swing1a", "swing1b", "swing1c", "swing1d", "swing2a", "swing2b", "swing2c", "swing2d", "smash_a", "smash_b", "smash_c", "smash_d", "smash_e", "swing1a_walk1", "swing1b_walk1", "swing1c_walk1", "swing1d_walk1", "swing2a_walk1", "swing2b_walk1", "swing2c_walk1", "swing2d_walk1", "smash_a_walk1", "smash_b_walk1", "smash_c_walk1", "smash_d_walk1", "smash_e_walk1", "swing1a_walk2", "swing1b_walk2", "swing1c_walk2", "swing1d_walk2", "swing2a_walk2", "swing2b_walk2", "swing2c_walk2", "swing2d_walk2", "smash_a_walk2", "smash_b_walk2", "smash_c_walk2", "smash_d_walk2", "smash_e_walk2" },
         -- the middle of each eye in the body art, for each row that shows the face
         eyes = { S = { { 13.5, 13.5 }, { 18.5, 13.5 } }, SE = { { 15.5, 13.5 }, { 19.5, 13.5 } }, E = { { 18.5, 13.5 } } },
         -- for previews only (tools/sheet_gif.py): where attacks hit (arc, reach)
         -- and the effect frame shown with each (effect, row, frame, flip)
         hits = { swing1c = { 150, 65 }, swing2c = { 150, 65 } },
         shows = { swing1b = { "slash", "sweep", 2, 1 }, swing1c = { "slash", "sweep", 3, 1 }, swing1d = { "slash", "sweep", 4, 1 }, swing2b = { "slash", "sweep", 2, -1 }, swing2c = { "slash", "sweep", 3, -1 }, swing2d = { "slash", "sweep", 4, -1 } },
         holds = { swing1a = 0.28, swing1b = 0.11, swing1c = 0.11, swing1d = 0.25, swing2a = 0.28, swing2b = 0.11, swing2c = 0.11, swing2d = 0.25, smash_a = 0.22, smash_b = 0.14, smash_c = 0.11, smash_d = 0.11, smash_e = 0.44 } }
