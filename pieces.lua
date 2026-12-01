-- The hand-made pieces the forest is put together from (see generate.lua). Each is a
-- little map, one letter to a 32 pixel cell:
--   W  ruined wall      V  vine thicket     T  tree      ~  water
--   .  ground that must be left clear       (a space: anything may be there)
-- Pieces are mirrored at random. Add your own: a piece is just a list of rows of the
-- same length. Leave two cells of "." between solids a boss has to get past.

return {
    -- ruins and thickets
    ruins = {
        { "WWWWWVVVV",
          "W........",
          "W........",
          "W........",
          "V........",
          "V........" },
        { "WWWW...WWWW",
          "W.........W",
          "...........",
          "...........",
          "W.........W",
          "WWWW...WWWW" },
        { "WWWWWWW",
          ".......",
          ".......",
          ".......",
          "VVVVVVV" },
        { "W....",
          "W....",
          "W....",
          "WVVVV",
          "W....",
          "W...." },
        { "VVVVVV",
          "......",
          "......",
          "......",
          "..WWWW",
          "..W..." },
    },
    -- stands of trees
    groves = {
        { "T...T",
          ".....",
          "..T..",
          ".....",
          "T...." },
        { "T.....",
          "...T..",
          "......",
          ".T...T" },
        { "..T..",
          ".....",
          "T...T" },
    },
    ponds = {
        { "..~~~~..",
          ".~~~~~~.",
          "~~~~~~~~",
          "~~~~~~~.",
          "..~~~~.." },
        { ".~~~..",
          "~~~~~.",
          "~~~~~~",
          ".~~~~~",
          "..~~~." },
    },
}
