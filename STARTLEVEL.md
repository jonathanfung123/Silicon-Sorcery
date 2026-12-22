# The Home field and the Mossy Trail: the first level

The map now begins with **the home field**: a 32 by 26 open meadow with a hut (the `H` letter,
drawn from `sprites/hut.png`, a free CC0 straw hut picture, see `sprites/hut_credit.txt`). The hero starts
in front of it, and an opening on its right edge leads east into the trail below. The columns
in the table below are counted from the trail's own start, which is now column 32 of the map.

The forest's first level, laid out by hand in `maps/trail.txt` (read by `startlevel.lua`), the same every run. It is 96
by 26 cells. See it as a picture with `python3 tools/startlevel_preview.py` (or
`design/startlevel.png`). The slimes are already there, asleep, and wake when one sees you
or is hurt. Nothing spawns. The way out at the east end is a shut thorn gate for now.

| Cols | Zone | What is there |
| --- | --- | --- |
| 0-18 | The Camp | a ruined stone ring round a campfire; one small slime near its east side |
| 19-38 | Mossy Trail | the trail through the trees, 2 small slimes; a nook off the north side behind a thorn gate (chest) |
| 39-58 | The Brook | a stream and plank bridge, 2 small slimes and a spitter on the far bank; a pond with an island (chest) reached by a second bridge |
| 59-78 | Old Ruins | broken walls and a shrine, 2 small slimes and a spitter; a walled-off nook behind thorns (chest) |
| 79-95 | King's Hollow | wide ground; a king slime and slimes about it; a chest by the way out |

Letters: `F` forest, `.` ground, `V` thorns (cut them), `T` tree, `W` wall, `~` water, `=` bridge,
`a` small slime, `s` spitter, `K` king slime, `C` chest, `f` campfire. Chests open when you
walk up to them and leave their loot on the ground; what each holds is `StartLevel.CHESTS`.
The code reading it is in `forest.lua` (`spawns`, `chests`, `fires`) and `horde.lua`
(`populate`).

## The map editor

Start with `love . --dev`, open Dev tools, press **E**. It edits the text files in `maps/`.
Press **H** in the editor for the controls (shown on open). In short: click a letter in the bar
(or press its key; Shift for capitals), drag to paint, Shift-drag fills a box, right click picks
what is there; click **Start** or **Exit** then a cell to place the hero or the way out; scroll
or arrows to move, Ctrl+scroll or +/- to zoom, Home to fit; **Ctrl+arrow adds a row or column at
that edge, Ctrl+Shift+arrow takes one away**; Ctrl+Z undo, Ctrl+S save, **Ctrl+P saves and plays
the map**, Tab next map, Ctrl+N new map.

`F` is blocked forest, so the map is whatever shape you leave open: wind it up, down or around
inside up to 38 rows. The world still runs left to right (the hero starts and the way out is at
the right edge), see `gate`, `exit` and `start` in the map file. Chests past the fourth hold
`StartLevel.CHEST_DEFAULT`.
