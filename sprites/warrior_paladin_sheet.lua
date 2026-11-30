-- Made by tools/warrior_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { "S", "SE", "E", "NE", "N" },
         frames = { "idle", "walk1", "walk2", "swing1a", "swing1b", "swing1c", "swing2a", "swing2b", "swing2c", "swing3a", "swing3b", "swing3c", "swing3d", "swing1a_walk1", "swing1b_walk1", "swing1c_walk1", "swing2a_walk1", "swing2b_walk1", "swing2c_walk1", "swing3a_walk1", "swing3b_walk1", "swing3c_walk1", "swing3d_walk1", "swing1a_walk2", "swing1b_walk2", "swing1c_walk2", "swing2a_walk2", "swing2b_walk2", "swing2c_walk2", "swing3a_walk2", "swing3b_walk2", "swing3c_walk2", "swing3d_walk2" },
         -- the middle of each eye in the body art, for each row that shows the face
         eyes = { S = { { 13.5, 11.5 }, { 18.5, 11.5 } }, SE = { { 15.5, 11.5 }, { 20.5, 11.5 } }, E = { { 19.5, 11.5 } } },
         -- for previews only (tools/sheet_gif.py): where attacks hit (arc, reach)
         -- and the effect frame shown with each (effect, row, frame, flip)
         hits = { swing1b = { 120, 80 }, swing1c = { 120, 80 }, swing2b = { 120, 80 }, swing2c = { 120, 80 }, swing3c = { 70, 96 }, swing3d = { 70, 96 } },
         shows = { swing1b = { "slash", "sweep", 2, -1 }, swing1c = { "slash", "sweep", 3, -1 }, swing2b = { "slash", "sweep", 2, 1 }, swing2c = { "slash", "sweep", 3, 1 }, swing3c = { "slash", "chop", 2, 1 }, swing3d = { "slash", "chop", 3, 1 } } }
