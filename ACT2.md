# Act 2: the Sunken Sands

First design. Nothing here is in the game yet, and all numbers are starting points for
play-testing. The story is in [STORY.md](STORY.md); the forest's design is in
[ACT1.md](ACT1.md).

## The act at a glance

Two phases: **the sands** outside, where the Sphinx guards the way in, then **the
temple** inside, full of traps, with the Storm Twins at the bottom of it.

| Round | Phase | What | Ground |
| --- | --- | --- | --- |
| 7 | sands | waves | generated: the Buried Road |
| 8 | sands | waves | generated |
| 9 | sands | **Ankhareth, the Storm Sphinx**, guarding the entrance | hand-built: the Court of Questions |
| | | *he is beaten, his chest opens: meet the Oracle* | the Oracle's chamber, no fighting |
| 10 | temple | waves and traps | generated chambers |
| 11 | temple | waves and traps | generated chambers |
| 12 | temple | **final boss: the Storm Twins**, two phases | hand-built: the Twin Sanctum |

Six rounds, as the forest has. It moves every later act up a round (see "What has to
change"). The desert has no separate mini boss: the Priest is freed by beating the
twins.

**What to read underfoot:** outside, sand is where worms travel and where you sink, and
stone is safe. Inside, the stone itself has been rigged.

## Phase 1: the sands

The desert is built from the run's seed the way the forest is (`generate.lua`): areas
side by side, joined by gates, each in an irregular outline, checked that it can be
walked, retried if not, with a plain clearing as the last resort.

### Kinds of area

Round 7 is always the Buried Road, which teaches the ground. The seed picks one of the
other three for round 8.

| Area | Outline | Main feature | Reuses from the forest | What it asks of the player |
| --- | --- | --- | --- | --- |
| **The Buried Road** | clearing | a paved road gate to gate, an oasis, quicksand pools | the worn path, lakes | learn: stone is safe, sand is not |
| **The Sunken Market** | bend or twins | buried houses: broken walls on paved floors, thornbrush alleys | ruin pieces, thorn walls | cover and corners, mummies round them |
| **The Dry River** | gorge | a river of quicksand crossed by two fallen columns | the river and bridges | hold a crossing, or dash it |
| **The Mesa** | crescent | tiered high ground with stairs, obelisks | cliffs, tiers, stairs | take the height: worms can't climb |

A mock of each is in `desert_areas.png`. They are sketches of the idea, not output from
the game's generator.

### Dunes

The forest's hill generation, in sand. Every sands area but the Mesa gets one to three
dunes, built by the same code as the forest's cliffs and stairs (`tiers` and `cliff` in
`generate.lua`).

- **Shape:** one tier or two, wide and low, the edge wandering.
- **The slip face:** the steep lower side. It can't be climbed.
- **The ramp:** where the forest has stairs, a slope of packed sand, five cells wide.
- **Height works as it does now:** shots from the top go down over the face, and shots
  from below break against it.
- **Dunes are sand.** Worms travel through them and come up on top, unlike the Mesa,
  which is rock and safe from them.
- No quicksand on a dune, and a dune never blocks the dry way through.

### Quicksand pits

Quicksand slows you and swallows you. **Sink too far and you die.**

| | |
| --- | --- |
| **Sinking** | a meter fills in 4 s of standing in it, moving or not |
| **Speed** | half as you step in, falling to a quarter as you near the top of the meter |
| **Getting out** | walk to the edge, or dash: a dash is never taken away, however deep |
| **Recovering** | out of the pit the meter drains in 2 s; stepping back in early starts where it was |
| **Warning** | you sink lower in the picture, a bar shows under you, and it flashes red from three quarters |
| **Full** | you die. In co-op you fall, and your partner can revive you from solid ground |

- **Pits are 4 to 7 cells wide**, so even the slowest hero who walks straight on gets
  out the far side with time to spare. Dying takes lingering, being knocked back in, or
  fighting from inside one.
- **Monsters** walk round pits. One knocked in sinks the same way; tanks and bosses
  don't.
- **One rule everywhere:** the sands, the temple and both arenas. Small patches left by
  a move (worm holes, Dune Wake) only slow, and never kill.

`dunes_and_quicksand.png` mocks both.

### What each forest thing becomes

| Cell | Forest | Desert | Rules |
| --- | --- | --- | --- |
| `.` | grass | sand | worms travel and surface |
| `,` | (new) | stone paving | **worms can't surface**; no quicksand |
| `Q` | (new) | quicksand | slows, and sinks you to death (see above); a dash crosses it |
| `~` | water | oasis | wading, as now |
| `=` | bridge | fallen column | as now |
| `W` | ruined wall | sandstone wall | as now |
| `B` | thorns | dry thornbrush | as thorns; a mummy's blast clears it |
| `T` | tree | palm | solid trunk |
| `R` `h` `s` | cliff | mesa, its top, stairs | as now |
| `#` | thick forest | high rock | the edge |

### Placement rules

- Order, as in the forest: outline, big feature (oasis, dry river or mesa), the path
  round it, then ruins, thornbrush, palms and obelisks.
- Quicksand pits: 2 to 4 per area, 4 to 7 cells wide, never within 5 cells of a gate.
- **There is always a dry way through:** from gate to gate without touching quicksand,
  three cells wide, so a boss or tank can walk it too.
- Paving: about a tenth of an area. Enough to retreat to, not enough to live on.
- Hand-built pieces go in `pieces.lua` as new groups (market stalls, collapsed arches,
  dig scaffolds), mirrored at random.
- Only the seeded generator is asked for chance, so replays and online play get the same
  land.

Waves, monsters and the shock level stay as they are. A walled map brings 1.5 times as
many monsters (`BIG_MAP_WAVE`), so expect to tune that.

## The Court of Questions (round 9)

**The idea:** the forecourt of the temple. A stone causeway crosses four sand courts,
each with an obelisk. The Sphinx lies on his plinth against the temple front: the only
way in is behind him.

New letters: `O` obelisk (2 x 2), `S` his plinth.

```
####################################
####################################
############............############
#########..................#########
#######.........,,,,.........#######
######..........,,,,..........######
#####...........,,,,.........QQ#####
####QQQ..OO.....,,,,.....OO.QQQQ####
###QQQQQ.OO.....,,,,.....OO.QQQQQ###
##.QQQQQ........,,,,.........QQQ..##
##..QQQ.........,,,,..............##
#...............,,,,........SSSSSS.#
#...............,,,,........SSSSSS.#
..,,,,,,,,,,,,,,,,,,,,,,,,,,SSSSSS.#
..,,,,,,,,,,,,,,,,,,,,,,,,,,SSSSSS.#
..,,,,,,,,,,,,,,,,,,,,,,,,,,SSSSSS.#
..,,,,,,,,,,,,,,,,,,,,,,,,,,SSSSSS.#
#...............,,,,........SSSSSS.#
#...............,,,,........SSSSSS.#
##..QQQ.........,,,,..............##
##.QQQQQ........,,,,.........QQQ..##
###QQQQQ.OO.....,,,,.....OO.QQQQQ###
####QQQ..OO.....,,,,.....OO.QQQQ####
#####...........,,,,.........QQ#####
######..........,,,,..........######
#######.........,,,,.........#######
#########..................#########
############............############
####################################
####################################
```

### Ankhareth, the Storm Sphinx

36 x 30 cells. HP 60, damage 3, speed 55, radius 64.

**Entrance:** he looks like one more statue. Reach the middle of the causeway, his eye
lights, he asks *"What wears a crown but has no head?"*, and stands.

| Move | Tell | What happens | Answer |
| --- | --- | --- | --- |
| **Riddle of Storms** (every 5 s) | four glyphs light one after another, 1 s; one is under you | lightning strikes them **in the order they lit**, 0.25 s apart | step into one that has already struck |
| **Static Ring** (every 3.5 s) | sand whips up | a ring of 16 charged grains | slip through the gaps |
| **Sand Dive** (every 11 s) | he sinks; a mound follows you; cracks, 1 s | he bursts up under where you were | get onto stone, or bait an obelisk |
| **Wake the Tomb** (every 12 s) | the ground claws | three mummies, at most six alive | kill them away from you |
| **Glass Storm** (below half) | his coils arc over | each strike leaves crackling glass for 5 s (at most 8) | keep moving |

The flank glyphs fill like a progress bar before each Riddle and Dive.

**The obelisks** are the puzzle. If he bursts up at the foot of one he crashes into it:
stunned 3 s, 1.5x damage, and the obelisk falls. There are four, so there are four
openings to spend. He cannot surface through stone, so on the causeway he comes up at
the nearest sand.

**Below half:** besides the glass, the causeway cracks into sand from the outer ends in,
leaving only the cross in the middle.

### The fall

A scene, with the fight over (`sphinx_falls.png`):

1. The reactor gutters. He asks his riddle once more, quieter.
2. **His mechanical core crumbles**: the reactor cracks apart and falls out of his chest
   in pieces. His head stays exactly as it was; only its lights go out.
3. **His chest opens** where the core was, onto a stair going down, a torch on each
   side.
4. The player walks down it. That is the way to the next area, in place of the usual
   portal.

### The Oracle

A small, quiet chamber at the foot of the stair, with no fighting: sand falling upward,
the Oracle sitting in it. She answers the riddle and gives her prophecy (see
[STORY.md](STORY.md)). Then she asks for one thing: two spirits the diggers wired hold
her acolyte, the Priest, at the bottom of the temple. The stair down opens.

## Phase 2: the temple (rounds 10 and 11)

The old builders' defences, switched on by the machines. Stone halls, torchlight, no
sky.

### The traps

| Trap | Letter | Tell | What it does | Beating it |
| --- | --- | --- | --- | --- |
| **Spikes** | `^` | tips show 0.6 s | up for 1 s, down for 2 s; 10% of max HP | time it, or dash across |
| **Falling hammers** | `H` | the shadow grows, 0.8 s | slams its 2 x 2 spot; 20% of max HP and a knock back | get out of the shadow |
| **Still quicksand** | `Q` | always visible | the same pits as outside: you sink, and die if the meter fills | dash across |
| **Arrow plates** | `o` plate, `A` slit | the plate clicks, 0.4 s | arrows fly from the slits in line with it, across the whole chamber; 15% of max HP each; the plate rearms in 2 s | don't step on it, or step off the line at the click |
| **Moving floors** | `> < N V` | lit arrows, always running | carry you 60 px a second the way they point (`N` up, `V` down), **into another trap** | walk against it, step off the side, or dash |

- **A moving floor always ends at a trap**: spikes, a hammer, quicksand or an arrow
  plate, and you can see which before stepping on. On its own it does no harm; it is
  there to take you somewhere you don't want to go. It carries monsters too.
- **Plates** are always visible. Walking on one presses it, whether it is a hero or a
  monster; a dash passes over without pressing. Arrows stop at walls and hit anything
  in the way.
- **Traps hurt monsters too** (spikes, hammers and arrows at half strength, never a boss), so luring them in is a
  good play.
- Everything runs on the round's clock, like the steel arena's plates, so it is the same
  for both players and in a replay.
- Nothing is a trap in the first 1.5 s of a round, and there is none within 3 cells of a
  gate.

### Building a temple round

Not the open outline of the sands: **a chain of three or four chambers** joined by short
halls. Each chamber is a hand-made piece of about 14 x 14 cells, picked by the seed from
a set of ten or so, mirrored at random, its traps started at a random point of their
cycle.

- Round 10 teaches: one kind of trap to a chamber. Round 11 brings the moving floors,
  which join them up.
- Every chamber has a way through that can be walked with good timing and no damage.
- At least half of each chamber is plain floor, so there is room to fight.
- Monsters rise only on plain floor. No sand worms indoors.

A sample (`temple_traps.png`): three single-trap chambers as in round 10, then a
moving floor chamber as in round 11.

```
######################################################################
########################################AA##AA#AA########AA###########
#,,,,,,,,,,,,,,####,,,,,,,,,,,,,,####,,,,,,,,,,,,,,####,,,,,,,,,,,,,,#
#,,,,,,,,,,,,,,####,,,,,,,,,,,,,,####,,,,,,,,,,,,,,####,,,,,,,,,,,,,,#
#,,,^^,,,,^^,,,####,,,QQQ,,,HH,,,####,,,,,,,,,,,,,,####,,>>>>>>^^,VV,#
#,,,^^,,,,^^,,,####,,,QQQ,,,HH,,,####,,,oo,,,,,oo,,####,,>>>>>>^^,VV,#
#,,,,,,,,,,,,,,####,,,QQQ,,,,,,,,####,,,oo,,,,,oo,,####,,oo,,,,,,,VV,#
,,,,,,,,,,,,,,,,,,,,,,QQQ,,,,,,,,,,,,,,,,,,^^,,,,,,,,,,,,oo,,,,,,,VV,,
,,,,,,,^^,,,,,,,,,,,,,,,,HH,,,,,,,,,,,,,,,,^^,,,,,,,,,,,,NN,,,,,,,VV,,
,,,,,,,^^,,,,,,,,,,,,,,,,HH,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,NN,,,,,,,VV,,
,,,,,,,,,,,,,,,,,,,,,,,,,,,QQQ,,,,,,,,,,,,,,oo,,,,,,,,,,,NN,,,,,,QQQ,,
#,,,,,,,,,,,,,,####,,,HH,,,QQQ,,,####,,,,,,,oo,,,,,####,,NN,,,,,,QQQ,#
#,,,^^,,,,^^,,,####,,,HH,,,QQQ,,,####,,,,,,,,,,,,,,####,,,HH<<<<<QQQ,#
#,,,^^,,,,^^,,,####,,,,,,,,QQQ,,,####,,,,,,,,,,,,,,####,,,HH<<<<<QQQ,#
#,,,,,,,,,,,,,,####,,,,,,,,,,,,,,####,,,,,,,,,,,,,,####,,,,,,,,,,,,,,#
#,,,,,,,,,,,,,,####,,,,,,,,,,,,,,####,,,,,,,,,,,,,,####,,,,,,,,,,,,,,#
########################################AA##AA#AA########AA###########
######################################################################
```

## The Twin Sanctum (round 12)

**The idea:** the deepest room, open to the sky where the roof has broken, with sand on
the floor: the storm has room above and the sand below. The Priest is chained at the
inner door. **No cover stones**; four stone slabs are the only footing the sand can't
come up through.

New letters: `D` the inner door, `K` the Priest's chains.

```
##############################
##########..DDDDDD..##########
#######.....DDDDDD.....#######
#####.......DDDDDD.......#####
####.......,,,KK,,,.......####
###........,,,,,,,,........###
##....,,,,..........,,,,....##
##....,,,,..........,,,,....##
#.....,,,,..........,,,,.....#
...QQ....................QQ...
..QQQQ..................QQQQ..
..QQQQ..................QQQQ..
...QQ....................QQ...
#............................#
##....,,,,..........,,,,....##
##....,,,,..........,,,,....##
###...,,,,...QQQQ...,,,,...###
####.........QQQQ.........####
#####........QQQQ........#####
#######................#######
##########..........##########
##############################
```

### The Storm Twins

30 x 22 cells. Two old desert spirits, dug up and wired. The names are first drafts,
both desert winds.

**The look:** spirits, not robots, with the heads of the old tomb gods. They share a
gold circlet, collar and sash. **Sirocco** has a **falcon's head** with a fan of plumes,
is sky blue, thins into a dark cloud at the waist and holds lightning in its bare hands.
**Simoom** has a **jackal's head**, is made of sand, wrapped in old linen, pouring into
the dune from the waist, with claws of glass and stone; underground, only its ears
show. The only machine in either
is a plug in the chest and one cable, on opposite sides: that is what is wrong with
them.

**The scene** (walk in, the camera goes to the door, Sirocco comes down from above and
Simoom rises out of the sand, name card; Space or a click skips). Draft lines:

> **Sirocco:** "She sent you down here alone?"
> **Simoom:** "Then you stay down here."
> **Priest:** "One strikes from above, one from below. Make one hit the other!"

### Phase one: apart

Two health bars, each 18 times the round's grunt; damage 1.5, radius 30.

**Sirocco, in the cloud.** Floats over everything. Aloft, only shots and spells reach
it, at half damage; melee can't. Speed 90.

| Move | Tell | What happens | Answer |
| --- | --- | --- | --- |
| Arc Bolt | a hand points at you, 0.5 s | a bolt that shocks | sidestep |
| Downpour (every 6 s) | three rings, 0.8 s; one under you | lightning strikes all three | step out |
| Recharge (every third move) | the cloud sags to the ground | 2.5 s grounded, full damage, anything reaches it | **the opening** |

**Simoom, in the sand.** Burrows as the sand worms do; nothing can touch it below.
Mound speed 110.

| Move | Tell | What happens | Answer |
| --- | --- | --- | --- |
| Burst | cracks where you stand, 0.8 s | it comes up there and stays 2.5 s, **the opening** | step off, then hit it |
| Claw Sweep | claws drawn back, 0.5 s, only while up | a swing all round it | step back |
| Dune Wake | the mound speeds up | a straight rush that leaves quicksand for 4 s | cross it or dash |

**Turning them on each other:** a Burst under the cloud knocks Sirocco out of the air,
and a Downpour on Simoom fuses the sand round it. Either stuns for 3 s.

**Fairness:** the two never start a warned attack within 0.6 s of each other.

A twin brought to nothing falls and lies still. The other fights on alone, no stronger,
until it falls too. Then the second phase begins.

### Phase two: together, the Haboob

Both rise, the two cables join, and they are **one being**: two heads, four arms, the
storm above and a whirl of sand below (`twins_joined.png`). A haboob is the wall of sand
a desert storm drives ahead of it. One health bar, 36 times the grunt; radius 56, speed
70. The temple's traps wake: the four slabs sprout spikes on their cycle.

| Move | Tell | What happens | Answer |
| --- | --- | --- | --- |
| **Sand Wall** | wind and a line along one side, 1.2 s | a wall of sand sweeps the room, with one gap | find the gap, or dash through |
| **Thunder Dive** | it pours into the floor; cracks, 0.8 s | bursts up under you, with a ring of lightning round it | move, then move out further |
| **Four Hands** | arms spread | claws if you are near, a fan of bolts if you are far | pick your distance |
| **Eye of the Storm** (every 20 s) | the room darkens, 1 s | it drags you inward while strikes fall everywhere but close beside it | **go to it** |

**The opening:** after a Sand Wall or an Eye of the Storm the two strain apart for 3 s,
plugs sparking, and take 1.5x damage.

**When it falls:** the plugs burn out. For a moment they are two again and themselves,
then they scatter into wind and sand. The chains drop, the Priest is freed, and the
portal to act 3 opens.

## Art

Concepts in [design/act2](design/act2), drawn by `act2_concepts.py`,
`twins_refined.py` and `twins_moves.py` (Python with Pillow; run them from that folder).

- The Sphinx: `storm_sphinx.png`, `sphinx_falls.png`, `sphinx_court.png`
- The twins: `storm_twins_sirocco.png`, `storm_twins_simoom.png`, `twins_joined.png`,
  `twin_sanctum.png`
- Idle loops: `anim_sirocco.gif`, `anim_simoom.gif`, `anim_haboob.gif`, and all three
  in `anim_twins.gif`
- Their moves, drawn by `twins_moves.py`, each thrown with the whole body (coiled away,
  unwound through the blow, and turned on past it): Simoom's Claw Sweep
  (`anim_simoom_swipe.gif`, a rake with each claw) and its run under the sand
  (`anim_simoom_burrow.gif`, only the ears above a mound that leaves a furrow); Sirocco's
  Arc Bolt (`anim_sirocco_bolt.gif`, thrown overhand like a pitch, the hand raised beside
  the head, then whipped forward and down, the bolt let go out in front and the arm
  carried on across the body) and a thrown tornado (`anim_sirocco_tornado.gif`); and the Haboob spinning like
  a top on its whirl until it becomes a tornado, then slowing back into the twins
  (`anim_haboob_spin.gif`); the Haboob pitching lightning from both of the storm's upper hands,
  the left then the right (`anim_haboob_storm_throw.gif`) or both at once
  (`anim_haboob_storm_both.gif`), then all four hands swung round together to fling a
  tornado with lightning in its cloud; and a combination with the jackal's lower arms,
  a swipe with the left and the right, then a smash into the ground with each
  (`anim_haboob_combo.gif`)
- The head options that were weighed: `twins_pairings.png` (the third was chosen)
- The ground: `desert_areas.png`, `dunes_and_quicksand.png`, `temple_traps.png`

![The twins and their joined form](design/act2/anim_twins.gif)

## What has to change

- **A desert module** (`sands.lua`) giving what `world.lua` expects of a walled map, as
  `forest.lua` does, with its own art. `generate.lua` takes a theme. A `temple.lua`
  builds the chambers and runs the traps; `court.lua` and `sanctum.lua` hold the
  hand-built arenas.
- **The round to area mapping:** the desert's first area is round 7, not 1.
- **`desert.lua` assumes one screen.** Worms and mummies check `screenWidth` and
  `screenHeight` to decide they are on screen; they must use `World.seen`. Worms also
  need to come up only on open sand.
- **Hazards** (`arenas.lua`) are fixed ellipses now; they have to come from the map.
- **Sinking:** a meter for each hero, part of the fight (so the same in a replay), with
  the picture cut off lower as it fills, much as `wading.lua` does for water.
- **New rules:** paving stops worms, worms can't climb the mesa, a mummy's blast clears
  thornbrush, traps that hurt monsters, arrow plates, moving floors, and a flying enemy that melee
  can't reach.
- **Six rounds:** `levels.lua` (the act's length), `MIX_ROUND` and `FINAL_ROUND` 27 to
  28, and the round numbers in `constants.lua` (`WAVE_RULES`, `firstRound`) each up one.
- **A boss partway through an act:** `Boss.isBossRound` assumes only the last round of
  an act has one. Round 9 needs its own entry, as the Stalker's has.
- **The bosses:** the Sphinx and the twins each get a file, like `stalker.lua`. The
  Overlord stops being a boss and stays on as a regular tank.
- All of it deterministic (see `CONTRIBUTING.md`).

**Suggested order:** the sands' generator and drawing; the Court and the fall; the
temple chambers and traps; the twins.

## To decide

- Where the Oracle is met. This has her at the foot of the stair in the chest, before the temple; the
  other choice is at the very bottom, as the reward for beating the twins.
- Six rounds (assumed), or more now there are two phases?
- Does the Sphinx give a reward as an act boss does (mastery, relic)?
- The twins' names.
- Unlocking the Priest needs the unlock system the Ranger is also waiting for.
