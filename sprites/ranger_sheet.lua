-- Made by tools/ranger_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { "S", "SSE", "SE", "ESE", "E", "ENE", "NE", "NNE", "N" },
         frames = { "idle", "walk1", "walk2", "nock", "half", "full", "loose", "follow", "nock_walk1", "half_walk1", "full_walk1", "loose_walk1", "follow_walk1", "nock_walk2", "half_walk2", "full_walk2", "loose_walk2", "follow_walk2" },
         -- the middle of each eye in the body art, for each row that shows the face
         eyes = {  },
         -- for previews only (tools/sheet_gif.py): where attacks hit (arc, reach)
         -- and the effect frame shown with each (effect, row, frame, flip)
         hits = {  },
         shows = {  },
         holds = {  } }
