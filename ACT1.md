# Act 1: the Whispering Wood fights

First design. Nothing here is in the game yet, and all numbers are starting points for
play-testing. Story, and the Warden's full look, are in [STORY.md](STORY.md).

Both fights get a **hand-built arena** instead of a generated area: the Stalker's takes
the place of area 4 (round 4, a round of its own) and the Warden's of area 6 (round 6). It is the same every
run, so it can be learned. HP and damage are multiples of the round's grunt.

| Round | Fight | Arena | HP | Damage | Speed | Radius |
| --- | --- | --- | --- | --- | --- | --- |
| 4 | The Stalker | The Poacher's Crossing, 30 x 22 cells | 18 | 1.5 | 160 | 32 |
| 6 | The Hollow Warden | The Heartwood Grove, 36 x 30 cells | 60 | 3 | 35 | 64 |

A cell is 32 px. Letters: `.` ground, `F` thick forest, `W` stone, `V` thorns, `T` tree,
`~` water, `=` bridge. New ones are listed under each map.

## The Poacher's Crossing (round 4)

**The idea:** a hunt to an island. A lake sits in the middle of a clearing ringed
entirely by thorns. The Stalker starts on the island beside the Ranger's cage, in sight
from the way in.

- **The way in** (west) is shut with thorns behind you. The way out (east) opens when the
  round is won.
- **The edge** is thorns the whole way round, so there is nowhere to back into.
- **The lake:** two bridges, west and east. Wading is possible but slow and has no cover.
- **The island:** the cage, and open ground.
- **The shore:** snares and four crossbow perches. No stone cover: it cluttered the fight.

New letters: `S` snare, `P` perch, `G` cage.

```
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
FFFFFVVVVVVVVVVVVVVVVVVVVFFFFF
FFFVVV..................VVVFFF
FFVV......................VVFF
FVV.P.T...~~~~~~~~~~...T.P.VVF
FV.......~~~~~~~~~~~~.......VF
FV.S...~~~~~~GGGG~~~~~~...S.VF
.......~~~~~.GGGG.~~~~~.......
......~~~~~........~~~~~......
......====..........====......
......====..........====......
......~~~~~........~~~~~......
.......~~~~~......~~~~~.......
FV.....~~~~~~~~~~~~~~~~.....VF
FV.......~~~~~~~~~~~~.......VF
FV........~~~~~~~~~~........VF
FV..P....................P..VF
FVV........S......S........VVF
FFVV......................VVFF
FFFVVV..................VVVFFF
FFFFFVVVVVVVVVVVVVVVVVVVVFFFFF
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
```

- **Snares (`S`):** visible loops. Stepping in one roots you for 1 s. The Stalker steps
  over them. Any attack breaks one.
- **Perches (`P`):** a crossbow turret that fires only while the Stalker stands at it.
  It can be destroyed, which leaves it one fewer place to go.
- **Cage (`G`):** solid. It opens when the Stalker falls.

### The Stalker

**The scene:** a few steps in, the camera goes to the island, where the iron archer stands
in front of the Ranger's cage. They speak, the name card drops, and only then do the
escorts come: one tank and two shooters, with no wave behind them. Space or a click skips it.

A machine copy of the Ranger, **the iron archer**: broad black steel plate, a crested helm
with one red lens, a red core in the chest, two quivers of red-tipped bolts and a great bow
taller than it is.

| Move | Tell | What happens | Answer |
| --- | --- | --- | --- |
| Bolt | bow raised, 0.4 s | one fast aimed bolt | sidestep |
| Charged Shot | a red line on you, 1 s | piercing bolt that goes through thorns, not trees or the cage | step off the line |
| Arrow Rain | a circle under you | bolts fall in it for 1.5 s | leave the circle |
| Relocate | a puff of leaves | leaps from the island to a perch, or back, dropping a snare | chase while it moves |

**Below half:** bolts come in fans of three (her Multishot). **The weakness:** after
three bolts it reloads for 1.5 s, every time. A copy never changes its count.

**When it falls:** the cage's roots wither and the Ranger steps out. She is unlocked.

**The Warden's look:** the canopy bearer (see STORY.md).

**A redesign in progress** (art only; the game still draws the tree). Two drafts:

- *Rooted* (`design/act1/warden_vines.png`, idle loop `anim_warden_vines.gif`, drawn by
  `warden_vines.py`): a mound of tangled thorn vines rooted to the spot in a heap of torn-up
  earth, surface roots spread out round it, two feelers tipped with red sensors, and the great
  red machine eye in the middle, wreathed in vines; its iris of steel blades shuts while it
  sleeps as one more thicket. Proposed fight: while any of the four root taps stands, red sap
  pulses along its roots and it can't be hurt at all (today the taps only heal it). Break all
  four and the eye tears loose from its socket, hanging out on its cables; the eye is then the
  only place it takes damage. The sheet shows the taps redrawn to match, lit and broken.
- *Vine ape* (`design/act1/warden_gorilla.png`, walk loop `anim_warden_gorilla_walk.gif`,
  drawn by `warden_gorilla.py`): a hulking body made entirely of braided vines, walking on its
  knuckles like a gorilla, with the eye for its head, set low between huge shoulders under a
  brow of vines. Poses: asleep, idle, walk, rear up, Root Eruption (a two-fisted pound), Vine Lash.

## The Heartwood Grove (round 6)

**The idea:** the Warden's own home, still beautiful, with the machine's pipes driven
into it. The way in closes with thorns behind you.

- **His hollow** (north): he sleeps in it, antlers folded into his canopy, looking like
  one more old tree. When you reach the middle he stands up. That is his entrance.
- **Standing stones:** the only cover from Seed Volley.
- **Shallows** east and west: slow, a bad place to be when roots erupt.
- **Four root taps:** machine pumps with cables running to his heart.

New letters: `R` root tap (2 x 2), `H` the hollow.

```
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
FFFFFFFFFFFFFFFF....FFFFFFFFFFFFFFFF
FFFFFFFFFFF..............FFFFFFFFFFF
FFFFFFFFF...VV........VV...FFFFFFFFF
FFFFFFF..T......HHHH......T..FFFFFFF
FFFFFF..........HHHH..........FFFFFF
FFFFF...........HHHH...........FFFFF
FFFF............................FFFF
FFF..T...RR..............RR...T..FFF
FF.......RR..............RR.......FF
FF................................FF
FF...........W........W...........FF
FF..~~.......W........W.......~~..FF
F..~~~.......W........W.......~~~..F
F..~~~........................~~~..F
FF..~~........................~~..FF
FF................................FF
FF..T.......WWW......WWW.......T..FF
FF.......RR..............RR.......FF
FFF......RR..............RR......FFF
FFFF............................FFFF
FFFFF..........................FFFFF
FFFFFF..T..................T..FFFFFF
FFFFFFF......................FFFFFFF
FFFFFFFFF..................FFFFFFFFF
FFFFFFFFFFF..............FFFFFFFFFFF
FFFFFFFFFFFFFFFF....FFFFFFFFFFFFFFFF
FFFFFFFFFFFFFFFF....FFFFFFFFFFFFFFFF
FFFFFFFFFFFFFFFF....FFFFFFFFFFFFFFFF
FFFFFFFFFFFFFFFF....FFFFFFFFFFFFFFFF
```

### The Hollow Warden

| Move | Tell | What happens | Answer |
| --- | --- | --- | --- |
| Seed Volley | arm drawn back | an aimed fan of five | get behind a stone |
| Spore Burst | core flares | a ring of spores | slip through the gaps |
| Root Eruption | cracks, 1 s | three eruptions, one under you; each leaves a thorn thicket until you cut it | move off the cracks |
| Call the Grove | crown shakes | drones drop from the trees | thin them out |
| Saw Sweep (below half) | saw revs | a wide swing of the saw arm | step back |

**The root taps** are the arena's puzzle. While a tap works, he heals a little. Destroy
one to stop its share and stun him for 2 s. With all four gone his heart is exposed and
takes 1.5x damage.

**Below half: the grove closes.** Thorns grow in a ring one cell inside the forest edge
and cover the shallows' far side, and eruption thorns crowd the floor.

**When he falls:** the taps go dark, the red drains from the grove, and the thorns wilt.
He speaks his line about the crown and the Oracle (see STORY.md).

## Building it

- A hand-built area: a map as rows of letters, loaded by `generate.lua` in place of
  areas 4 and 6.
- New things: root taps, snares, perches, the cage, thorns that grow mid-fight, and
  floor warnings (circle, line, cracks).
- The fight must stay deterministic for online play (see `CONTRIBUTING.md`).
- Built: both arenas and both fights (`stalker.lua`, `warden.lua`). Still to do for the
  Stalker: unlocking the Ranger (every class can be picked today) and a bestiary page.

## To decide

- Do the root taps come back if the fight is lost and retried? (Assumed yes.)
