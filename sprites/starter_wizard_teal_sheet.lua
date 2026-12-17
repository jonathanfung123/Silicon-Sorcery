-- Made by tools/tallow_sheet.py; the layout of the sheet beside it, for charsheet.lua
return { cell = 160, origin = { 80, 90 }, body = { 64, 74 }, rows = { "S", "SE", "E", "NE", "N" },
         frames = { "idle", "walk1", "walk2", "cast1a", "cast1c", "raise2a", "raise2b", "raise2c", "slam3a", "slam3b", "cast1a_walk1", "cast1c_walk1", "raise2a_walk1", "raise2b_walk1", "raise2c_walk1", "slam3a_walk1", "slam3b_walk1", "cast1a_walk2", "cast1c_walk2", "raise2a_walk2", "raise2b_walk2", "raise2c_walk2", "slam3a_walk2", "slam3b_walk2", "step1", "step2", "step3", "step4", "step5", "step6" },
         cycle = { S = { "step1", "step2", "step3", "step4", "step5", "step6" } },
         eyes = {  }, hits = {  }, shows = {  }, holds = {  } }
