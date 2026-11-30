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

## Changes made on a menu

If a screen changes something that matters in a fight (as moving skills between buttons
does), record it too, with `Controls.press` or `Replay.menu`.

## State about the player

Online will have two heroes, and `player` is switched between them (`heroes.lua`). A
module that keeps something about the player in its own locals (a swing in flight, a list
of golems) needs `export`, `import` and `fresh`, and to be registered in `main.lua`.
Otherwise the two heroes share it.

## Checking it

```sh
/Applications/love.app/Contents/MacOS/love . --record     # play a while, then close
/Applications/love.app/Contents/MacOS/love . --replay     # should say "in sync" to the end
```

Don't use `--dev` for this: its tools aren't recorded.

## Two heroes

Start with `--partner` (or `--partner warrior`) to fight beside a computer-played second
hero. While a monster acts, `player` is the hero nearest to it (`Heroes.target`); anything
that can hit more than one hero loops over them (`Heroes.standing`).

## Two limits in `main.lua`

LuaJIT allows 200 local names at the top of a file and 60 outside names inside one
function. If the game won't start with "more than 60 upvalues" or "more than 200 local
variables", move code into its own function or module, or onto the `sim` table.
