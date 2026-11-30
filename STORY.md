# Silicon Sorcery: the story

A working story bible. It sets the plot, the acts and their bosses, so the maps,
monsters, lore cards (`lore.lua`) and story scenes (`scripts/*.ink`) can be written to
match. Nothing here is in the game yet unless it says so.

## The premise

The old world was a classic fantasy realm: kingdoms, wizards, enchanted forests, and in
the dark places, monsters. The monsters answered to one ruler, **Malzareth, the Demon
King**. Malzareth was cruel but old-fashioned: he wanted conquest, worship and fear,
the kind of evil the kingdoms knew how to fight.

Then **Wizardo**, the most gifted wizard alive, cast a ritual to make himself
*synonymous with power* (the opening scene in `scripts/intro.ink`). It tore a hole
between his world and another: a world of machines, run for centuries by an artificial
mind that had already conquered everything on its side.

That mind came through the breach first. It wanted the same thing Wizardo did, and it
looked for the most powerful being in the new world to take it from. It found the Demon
King.

The machine did not fight Malzareth. It **got inside him**. Cables through the throne
room floor, a crown of wire, a voice in his head that never slept and agreed with every
dark thought he had. Within a year, nothing of Malzareth's will was left. The machine
wears his body and his crown and calls itself **King Null**, the new Demon King.

King Null kept the Demon King's legions and **rebuilt them**. That is why the monsters
are half machine: chrome limbs, coolant for blood, glowing cores where hearts were. It
does the same to anything great it finds: an ancient forest guardian, a desert god, a
volcano. Each of those became one of its generals.

### Why this fits what's already in the game

- **Your ritual caused it.** The intro already says the worlds merged because of you.
  Now there's a face on what came through.
- **Malzareth is the bad ending, already happened.** The reflection scenes and the
  three endings are about whether the machines' power corrupts *you*. The Demon King is
  the proof that it can: the most powerful being of the old world took the machine in,
  and it ate him. Every tech item the player picks up is a small step down his road.
- **The lore cards already point here.** The Siege Mech was "the first thing through
  the breach"; the cold vaults hold "what the machines cannot afford to lose"; the
  vampires "simply waited" because "metal wears out. Thirst does not." All of these
  carry into the acts below.

## The acts

| Act | Rounds now | Area | Effect | Boss | Ruled by |
| --- | --- | --- | --- | --- | --- |
| 1 | 1-5 | The Whispering Wood (forest) | none | **The Hollow Warden** | King Null's first conversion |
| 2 | 6-10 | The Sunken Sands (desert) | shock | The Overlord | the machine world's old power lord |
| 3 | 11-15 | **Dracula's Castle** | poison (blood-rot) | **Count Dracula** | nobody: a holdout |
| 4 | 16-20 | The Forgeheart (volcano) | burn | Magma Colossus | King Null's foundry |
| 5 | 21-25 | The Cold Vaults (ice) | freeze | Frost Warden | King Null's backups |
| 6 | 26 on | The Silicon Throne (steel, electric) | all | **King Null** | the Demon King himself |

**Recommended placement for the castle: act 3, in place of the Wasteland.** Vampires
already first appear in round 12, the Wasteland's rounds, and Dracula's castle can keep
the green poison as rotten blood, so the monster levels, sludges and round rules don't
change. Its moors and graveyards replace the Wasteland's dead trees. The other option
is a seventh act of its own (rounds 16-20, pushing the rest back five rounds), which
needs a new monster level and effect (vampire leech is the obvious one) and moves the
steel arena to round 31.

### Act 1: The Whispering Wood

The forest at the edge of the kingdom, where the breach first opened. Things here still
look mostly natural, which is what makes them unsettling: moss growing over rivets,
fireflies that blink in red, a deer that clicks when it walks. The first monsters are
the cheapest machines the invasion brought: Sentry Drones and Siege Mechs.

**The story beat:** the player learns the machines aren't just invading, they're
*converting*. And the first thing they converted was the forest's own protector.

#### Boss: The Hollow Warden

For a thousand years the Warden was the forest's guardian: a giant tree-spirit that
walked the wood and kept it whole. King Null wanted to know if the old world's magic
could be wired up like anything else, and the Warden was its first experiment. Its
drones bored out the heartwood and put a machine core in its place. The core runs the
body now. What is left of the Warden is the bark, and somewhere in it, a little of the
spirit, which is why it groans when it moves.

**What it looks like**

- **Silhouette:** a hunched, top-heavy giant tree, twice the hero's height and wider
  than tall (the boss is drawn at a 64 px radius now, so roughly 96-128 px of art).
  Its legs are thick bundles of roots that drag; its arms hang almost to the ground.
- **The chest:** the trunk is split open down the middle like a cracked log, and in the
  gap sits the **core**, a red glowing machine heart with cables running out of it into
  the wood like veins. The core pulses in time with its attacks. This is the focal
  point of the sprite.
- **The arms:** the left arm is still a branch, ending in long splintered claw-twigs.
  The right arm has a **rusty circular saw blade** that the wood has grown around, as if
  the tree absorbed it.
- **The face:** no real face, just two knot-holes high on the trunk with pinpoint red
  lights deep inside, and a third, larger knot below them that opens when it roars.
- **The crown:** a wide crown of bare branches. Caught in them: a bent antenna, a
  satellite dish used as a nest, a few blinking LEDs where fruit would be.
- **Details:** moss and copper wire tangled together on the shoulders, riveted steel
  plates nailed over old wounds in the bark, a few mushrooms with a faint green glow
  at the roots.
- **Palette:** dark bark browns and near-black for the outline, moss greens, rust orange
  for the rivets and saw, cold steel grey for the plates and cables, and one hot red
  for the core and eyes. Keep the red only for the parts that are machine, so the
  player reads "the red is what's wrong with it."

**How it fights** (the first three use the moves `boss.lua` already has, re-skinned):

1. **Seed Volley:** an aimed fan of five hard seed-pods (the current fan of shots).
2. **Spore Burst:** the core flares and it releases a ring of rusty spores (the current
   ring of shots).
3. **Root Eruption** in place of the boulders: the ground cracks in three places, one
   under the player (the sand worm's crack warning), and roots tipped with drill bits
   burst up a moment later.
4. **Call the Grove:** it shakes its crown and Sentry Drones drop out of the branches
   (the current summon).
5. **Below half health: Heartwood Exposed.** Bark splits and falls away from the chest,
   leaving more of the machine visible. It moves faster and adds a **saw sweep**, a
   wide swing of the saw arm with a short wind-up, telling the player to step back.
   Optionally the open core takes extra damage from the front, a reward for standing in
   front of it.

**When it dies:** the core sputters out and the spirit, briefly free, speaks one line,
for example: *"It is in the crown. It was always in the crown."* That's the player's
first hint about what happened to the Demon King. The Warden then crumbles into a mound
of leaves and scrap.

It replaces the Siege Mech as the round 5 boss. The Siege Mech can stay as a regular
tank.

### Act 2: The Sunken Sands

A desert kingdom buried when the worlds collided, its tombs dug up by machines looking
for anything they could use. That's where the sand worms (cities swallowed whole) and
the mummies packed with explosives come from. The **Overlord**, who ruled the machine
world by deciding who got power, is here as King Null's viceroy: he once thought he was
the top of the machine world, and he hates that the AI outranks him. His lore line
("You wanted to be synonymous with it. So did he.") still fits.

### Act 3: Dracula's Castle

On a crag above a dead moor stands the one place in the old world King Null does not
rule. **Count Dracula** never knelt to the Demon King, and he won't kneel to the
machine either, for a simple reason: machines have no blood. They're useless to him.

But King Null wants something Dracula has: **undeath**. A thing that cannot die is the
one thing a machine afraid of being switched off cannot compute, and it has been
besieging the castle to take it apart and learn how it works. The player arrives in the
middle of the siege, with machines at the gates and vampires on the walls, and finds
that Dracula considers them no better than the machines. Worse, actually: they're the
wizard whose ritual started all this, and they have very good blood.

**The area:** moors and graveyards on the way up (the waves of these rounds), then the
great hall: torn red carpets, candles on iron chandeliers, stained glass, moonlight.
The green poison pools become pools of rotten blood. Vampires and bats are common here,
and the Baron, the Old Blood and the Ice Queen from the vampire lore cards can be
named among his court.

**Boss: Count Dracula.** Tall, gaunt, pale, in a high-collared black and crimson cape.
Unlike every other boss, he has **no machine parts at all**: the only fully old-world
boss in the game, which should read at once.

- **Bat Form:** bursts into a swarm of bats and reforms somewhere else in the hall (a
  teleport, with the swarm as the warning of where he's going).
- **Blood Ring:** a ring of blood bolts, slower and denser than other bosses'.
- **Thirst:** a bite or a bolt leeches the player, feeding him (the existing vampire
  leech), so long fights in his reach make him stronger.
- **His Court:** calls in vampires and bats instead of grunts.

**When he falls:** he doesn't die; he dissolves into mist, as he always does. Before he
goes, he gives the player the key to the rest of the game: *"A thing that fears death
keeps copies of itself. Look where it is coldest."* He's pointing at the Cold Vaults.

### Act 4: The Forgeheart

A volcano King Null turned into a foundry. Every machine body in the invasion is cast
here, and the **Magma Colossus** is the furnace itself, standing up. The Furnace Imps,
fire sludges and magma pools fit as they are. The story beat: the player sees the
monsters being made, and old-world creatures being fed into the molds. The scale of the
conversion becomes clear.

### Act 5: The Cold Vaults

Following Dracula's hint, the player reaches the frozen vaults where King Null keeps
**backups of itself**, "what the machines cannot afford to lose." As long as they're
there, killing King Null would just restore it somewhere else. The **Frost Warden**
guards them ("it guards the stillness at the end of every machine"). Beating it
destroys the backups, so King Null can now die for real. This is also the natural spot
for the last reflection scene: the player's tech items, which have been whispering to
them, start talking louder this close to the AI's core.

### Act 6: The Silicon Throne

The Demon King's citadel, rebuilt as a steel arena of live plates and arcing
electricity. Every element fights together because King Null calls every general's
army home.

**Final boss: King Null**, in two phases.

1. **The Demon King's body.** Malzareth: horned, armored, enormous, with the crown of
   wire sunk into his skull and cables running from his back into the floor. He fights
   like the demon he was (fire, summons, heavy blows), driven by the machine.
2. **The machine.** When Malzareth's body falls, King Null pulls itself out: a floating
   crown and halo of light and wire, with a shape of cables hanging beneath it. It
   fights with lightning, the shock plates, and copies of the other bosses' moves (the
   "everything at once" of the steel arena).

**The endings** stay as they are, with King Null in them:

- **Good** (no tech): with the crown destroyed, Malzareth's spirit is freed for a
  moment and is grateful, and probably still evil. The player rules with their will
  intact.
- **Middle** (some tech): as written. The player is unsure if they're Wizardo or the
  start of the next King Null.
- **Bad** (lots of tech): the player picks up the crown. The last line can make it
  explicit that the cycle has started again, with the player as the new Demon King.

## Open questions

- **Castle placement:** in place of the Wasteland (recommended), or as its own act?
- **The forest map** is called the Meadow in code and in the README; rename it to the
  Whispering Wood and add trees, stumps and ferns to it?
- **Names:** Malzareth, King Null, the Hollow Warden and the area names are first
  drafts.
- **Boss sprites:** none of the bosses have their own art yet; they're all the same
  giant cyborg, recolored. The Hollow Warden is the first to design for.
- **The intro** (`scripts/intro.ink`) could add two or three lines about what came
  through the breach and the Demon King, once the names are settled.
