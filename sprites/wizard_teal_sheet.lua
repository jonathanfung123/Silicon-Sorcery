-- Made by tools/wizard_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { "S", "SE", "E", "NE", "N" },
         frames = { "idle", "walk1", "walk2", "cast1a", "cast1c", "raise2a", "raise2b", "raise2c", "slam3a", "slam3b", "cast1a_walk1", "cast1c_walk1", "raise2a_walk1", "raise2b_walk1", "raise2c_walk1", "slam3a_walk1", "slam3b_walk1", "cast1a_walk2", "cast1c_walk2", "raise2a_walk2", "raise2b_walk2", "raise2c_walk2", "slam3a_walk2", "slam3b_walk2" },
         -- the middle of each eye in the body art, for each row that shows the face
         eyes = {  },
         -- for previews only (tools/sheet_gif.py): where attacks hit (arc, reach)
         -- and the effect frame shown with each (effect, row, frame, flip)
         hits = { slam3b = { 359, 88 } },
         shows = {  },
         holds = { slam3b = 0.4, raise2c = 0.5 } }
