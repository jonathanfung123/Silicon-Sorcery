-- Made by tools/warrior_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 80, origin = { 40, 46 }, rows = { "S", "SE", "E", "NE", "N" },
         frames = { "idle", "walk1", "walk2", "swing1a", "swing1b", "swing1c", "swing2a", "swing2b", "swing2c", "swing3a", "swing3b", "swing3c", "swing3d", "swing1a_walk1", "swing1b_walk1", "swing1c_walk1", "swing2a_walk1", "swing2b_walk1", "swing2c_walk1", "swing3a_walk1", "swing3b_walk1", "swing3c_walk1", "swing3d_walk1", "swing1a_walk2", "swing1b_walk2", "swing1c_walk2", "swing2a_walk2", "swing2b_walk2", "swing2c_walk2", "swing3a_walk2", "swing3b_walk2", "swing3c_walk2", "swing3d_walk2" },
         -- for previews only (tools/sheet_gif.py --hits): arc, reach
         hits = { swing1b = { 120, 80 }, swing1c = { 120, 80 }, swing2b = { 120, 80 }, swing2c = { 120, 80 }, swing3c = { 70, 96 }, swing3d = { 70, 96 } } }
