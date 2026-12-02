-- Made by tools/gunslinger_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { "S", "SSE", "SE", "ESE", "E", "ENE", "NE", "NNE", "N", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW" },
         frames = { "idle", "walk1", "walk2", "aim", "fire", "kick", "aim_walk1", "fire_walk1", "kick_walk1", "aim_walk2", "fire_walk2", "kick_walk2" },
         -- the middle of each eye in the body art, for each row that shows the face
         eyes = {  },
         -- for previews only (tools/sheet_gif.py): where attacks hit (arc, reach)
         -- and the effect frame shown with each (effect, row, frame, flip)
         hits = {  },
         shows = {  },
         holds = {  } }
