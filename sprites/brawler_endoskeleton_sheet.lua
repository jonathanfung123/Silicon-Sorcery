-- Made by tools/brawler_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { "S", "SE", "E", "NE", "N" },
         frames = { "idle", "walk1", "walk2", "punch1a", "punch1c", "punch1d", "punch2a", "punch2c", "punch2d", "hook3a", "hook3b", "hook3c", "hook3d", "punch1a_walk1", "punch1c_walk1", "punch1d_walk1", "punch2a_walk1", "punch2c_walk1", "punch2d_walk1", "hook3a_walk1", "hook3b_walk1", "hook3c_walk1", "hook3d_walk1", "punch1a_walk2", "punch1c_walk2", "punch1d_walk2", "punch2a_walk2", "punch2c_walk2", "punch2d_walk2", "hook3a_walk2", "hook3b_walk2", "hook3c_walk2", "hook3d_walk2" },
         -- the middle of each eye in the body art, for each row that shows the face
         eyes = {  },
         -- for previews only (tools/sheet_gif.py): where attacks hit (arc, reach)
         -- and the effect frame shown with each (effect, row, frame, flip)
         hits = { punch1c = { 24, 105 }, punch2c = { 24, 105 }, hook3b = { 160, 80 }, hook3c = { 160, 80 }, hook3d = { 160, 80 } },
         shows = {  },
         holds = { hook3d = 0.3 } }
