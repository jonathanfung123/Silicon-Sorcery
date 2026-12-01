# Keeping the game playable online

Online play sends only each player's controls and choices. Both computers run the whole
game themselves, so the same input has to give exactly the same game. A change that breaks
this shows up as **OUT OF SYNC** online.

## In anything that decides what happens in a fight

| Don't use | Use instead |
| --- | --- |
| `love.keyboard.isDown`, `love.mouse.isDown`, `love.mouse.getPosition` | `Controls.down(name)`, `Controls.aim()` (see `controls.lua`) |
| Acting inside `love.keypressed` / `love.mousepressed` | `Controls.press(name, number)`, handled in `sim.applyEvent` in `main.lua` |
| `love.timer.getTime()` | a timer you add `dt` to, reset when a run starts |
| `love.math.random` | `math.random` |
| `pairs` where the order changes the result | `ipairs`, or a fixed list of keys |

## In anything only for looks or sound

It's the other way round: use `love.math.random`, never `math.random`. An extra
`math.random` call while drawing shifts every roll that follows. The clock, keyboard and
mouse are fine here.

Drawing and screens run for your own hero only, so the same goes for anything they call:
a function that rolls `math.random` must not be used to work out what to show. Online,
that rolls on one computer and not the other.

## Changes made on a menu

If a screen changes something that matters in a fight (as moving skills between buttons
does), record it too, with `Controls.press` or `Replay.menu`.

## State about the player

Online has two heroes, and `player` is switched between them (`heroes.lua`). A
module that keeps something about the player in its own locals (a swing in flight, a list
of golems) needs `export`, `import` and `fresh`, and to be registered in `main.lua`.
Otherwise the two heroes share it.

## Checking it

```sh
/Applications/love.app/Contents/MacOS/love . --record     # play a while, then close
/Applications/love.app/Contents/MacOS/love . --replay     # should say "in sync" to the end
```

Don't use `--dev` for this: its tools aren't recorded.

Menus work differently online (both choose at once, `sim.coopStep`): a new kind of menu or
purchase needs adding there too, and only reaching the other computer as `Controls.press`.

## Two heroes

Start with `--partner` (or `--partner warrior`) to fight beside a computer-played second
hero. While a monster acts, `player` is the hero nearest to it (`Heroes.target`); anything
that can hit more than one hero loops over them (`Heroes.standing`).

## Two limits in `main.lua`

LuaJIT allows 200 local names at the top of a file and 60 outside names inside one
function. If the game won't start with "more than 60 upvalues" or "more than 200 local
variables", move code into its own function or module, or onto the `sim` table.

## Character sprites

A skin can be drawn from a sheet instead of its one 32x32 picture: eight directions (the
Ranger's has sixteen),
standing, walking and the class's own attack frames, with what it holds in the art. If
`sprites/<picture>_sheet.png` and `_sheet.lua` are there, `charsheet.lua` draws it;
otherwise the skin is drawn as before.

The sheets are made by Python scripts in `tools/` (standard library only), never edited
by hand:

```sh
python3 tools/warrior_sheet.py                  # every Warrior skin
python3 tools/brawler_sheet.py                  # every Brawler skin
python3 tools/ranger_sheet.py                   # the Ranger
python3 tools/wizard_sheet.py                   # every Wizard skin, both forms
python3 tools/warrior_sheet.py --preview /tmp   # and enlarged copies to look at
python3 tools/sheet_gif.py gifs                 # animated GIFs of every sheet
python3 tools/sheet_gif.py --hits gifs          # with where each attack really hits
```

`tools/charsheet.py` holds what every character shares: the directions, the walk, the
layout, drawing held things and horns, wings or a halo in 3D. To give a class a sheet:

1. Copy `tools/warrior_sheet.py`. Draw the body for S, SE, E, NE and N as 32x32 grids
   without anything in hand, set its colors and skins, and write `held` (what is in hand,
   for a pose) and `attacks` (the frames after idle, walk1 and walk2). Copy the class's
   hit areas into `hits` and check the art against them with `sheet_gif.py --hits`.
2. Run it, look at the preview, and commit the sheets with the script.
3. In the class's module, register a pose for its weapon with `CharSheet.pose` to pick
   the attack frame and facing (return nothing to stand or walk toward the cursor).

The sheets are only for looks: a pose reads the fight, never changes it.
