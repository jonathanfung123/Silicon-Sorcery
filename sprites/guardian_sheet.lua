-- Made by tools/guardian_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { "S", "SE", "E", "NE", "N" },
         frames = { "idle", "walk1", "walk2", "bash_a", "bash_b", "bash_c", "block", "bash_a_walk1", "bash_b_walk1", "bash_c_walk1", "block_walk1", "bash_a_walk2", "bash_b_walk2", "bash_c_walk2", "block_walk2" },
         -- the middle of each eye in the body art, for each row that shows the face
         eyes = { S = { { 13.5, 11.5 }, { 18.5, 11.5 } }, SE = { { 15.5, 11.5 }, { 20.5, 11.5 } }, E = { { 19.5, 11.5 } } },
         -- for previews only (tools/sheet_gif.py): where attacks hit (arc, reach)
         -- and the effect frame shown with each (effect, row, frame, flip)
         hits = { bash_b = { 100, 60 } },
         shows = {  },
         holds = { bash_b = 0.1 } }
