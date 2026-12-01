# Silicon Sorcery: the story

A working story bible. It sets the plot, the acts and their bosses, so the maps,
monsters, lore cards (`lore.lua`) and story scenes (`scripts/*.ink`) can be written to
match. Nothing here is in the game yet unless it says so.

## The journey

The short version: where each act goes, why, who is saved and who is fought.

| Act | Area | Why you go | Hero saved (mini boss) | Boss |
| --- | --- | --- | --- | --- |
| 1 | **The Whispering Wood** (forest) | where the breach opened | Ranger (the Stalker, her machine copy) | **The Hollow Warden**, a tree guardian with a machine heart. Its dying words point to the Oracle. |
| 2 | **The Sunken Sands** (desert) | to hear the Oracle's prophecy | Priest (the Storm Twins) | **Ankhareth, the Storm Sphinx** guards the temple door; **the Storm Twins** wait at the bottom of it |
| 3 | **Dracula's Castle** | the Oracle says the lord who cannot die knows where King Null hides its copies | Warrior / Dark Knight (the Thrall Knight) | **Count Dracula**, the one lord King Null couldn't take. He reveals the backups, but says to put out the forge first. |
| 4 | **Emberdeep** (volcano) | to stop the forge | Dwarf, Brokka (Ironvein Mk II, her machine copy) | **Pyrrhavex, the Forge Dragon**, a fire dragon rebuilt as a mecha. Freed, she burns the factory down. |
| 5 | **The Cold Vaults** (ice) | to destroy King Null's backups | Golemancer (the Golem Engine, a machine copy) | **Vaelith, the Frozen Lich.** You shatter the backup crystals orbiting her. |
| 6 | **The Silicon Throne** (steel and lightning) | to break the crown | Brawler (the Null Breaker, a machine copy) | **King Null**: first the Demon King's body, then the machine's true form |

**The Oracle's prophecy.** King Null survives on three things:

- **the fire where it is born:** its self-building robot factory.
- **the cold where it is kept:** its hidden backup copies.
- **the crown where it rules.**

Break all three. Her warning about the machines' power is *"every piece of it you take,
takes a piece of you."*

The act 1 fights are designed in detail in [ACT1.md](ACT1.md).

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
| 2 | 6-10 | The Sunken Sands (desert) | shock | **Ankhareth, the Storm Sphinx**, then **the Storm Twins** | the Overlord, King Null's viceroy |
| 3 | 11-15 | **Dracula's Castle** | poison (blood-rot) | **Count Dracula** | nobody: a holdout |
| 4 | 16-20 | Emberdeep, the Forgeheart (volcano) | burn | **Pyrrhavex, the Forge Dragon** | King Null's robot factory; the Dwarf is held here |
| 5 | 21-25 | The Cold Vaults (ice) | freeze | **Vaelith, the Frozen Lich** | King Null's backups |
| 6 | 26 on | The Silicon Throne (steel, electric) | all | **King Null** | the Demon King himself |

**Recommended placement for the castle: act 3, in place of the Wasteland.** Vampires
already first appear in round 13, the Wasteland's rounds, and Dracula's castle can keep
the green poison as rotten blood, so the monster levels, sludges and round rules don't
change. Its moors and graveyards replace the Wasteland's dead trees. The other option
is a seventh act of its own (rounds 17-21, pushing the rest back five rounds), which
needs a new monster level and effect (vampire leech is the obvious one) and moves the
steel arena to round 32.

### The first choice: magic or machine

Every run starts with one choice: fight with **the old magic** (the Wizard) or with
**the machines' own weapons** (the Gunslinger). The game already splits them this way:
the Wizard's upgrades boost only magic, the Gunslinger's only physical. This is the
story of why Wizardo has to pick, and why he can't have both.

**The ritual went wrong in one specific way.** Wizardo meant to pull all the power of
the world into himself. Instead the breach opened, and the power he called went
*through* it, into the machine world on the other side. That's what woke King Null up
enough to cross. Wizardo woke in the ruins of his tower with his magic **guttering**:
the barest spark of what it was, like a fire that's been rained on.

**The machines arrive before he's on his feet.** The breach is right above the tower,
and the first drones come through to see what opened the door. One of them, a heavy
soldier unit, falls in the first exchange and lies sparking at his feet, its gun still
humming. Wizardo has seconds to decide what he fights the next one with.

- **The wand:** his own magic. It still works, barely. It will grow back, but slowly,
  and only by being used: every fight will be harder than it needs to be.
- **The gun:** it works *now*, at full strength, and it's powerful in a way his magic
  hasn't been since the ritual.

**Why he can't have both.** Every machine, every weapon, every part, is a piece of
King Null: the robots are all one mind (the Oracle says so later, but the player can
feel it here). When Wizardo closes his hand on the gun, he feels it **connect**: a thin
thread from the grip, up his arm, to something enormous and far away that notices him.
And magic burns against that thread. The old magic and the machine mind reject each
other; holding one smothers the other.

- **If he takes the wand,** he leaves the gun in the dirt. His magic, uncontested, can
  heal back to full over the journey. He never feels the thread.
- **If he takes the gun,** the spark goes out under the weight of it. He'll fight as
  the machines fight, with their strength, and the thread stays. He tells himself he's
  using their technology against them. King Null has been told that by everyone it has
  ever taken over, including the Demon King.

**What it sets up:**

- **The endings.** The reflection scenes and the three endings already turn on how
  much technology the player took. Now the very first choice is part of that: the
  Gunslinger starts already one step down the Demon King's road, and the Wizard starts
  clean. Tech items picked up later push either one further.
- **The Oracle** speaks to each differently: to the Wizard, her warning (*"every piece
  of it you take, takes a piece of you"*) is advice; to the Gunslinger, it's a diagnosis.
  She can see the thread.
- **King Null** knows the Gunslinger is there. It can speak to them through the thread
  in the late acts, offering more, the way it once offered the Demon King more.

The opening scene (`scripts/intro.ink`) would be rewritten around this: the ritual, the
wrong turn, the first drones, the fallen soldier and its gun, and the choice.

### Heroes: who you start with, and who joins

Two heroes are always available, as the first choice above; the rest are unlocked one
per act. Each one is being
held, and the player has to **beat a mini boss to save them**: usually a **mechanical
copy of that hero**, sometimes whoever is holding them.

**Why machine copies:** King Null captures the old world's heroes to scan them. A
machine can copy a design but can't improve one (the reason it keeps Brokka, below),
so it copies people: their weapons, their moves, their fighting style, rebuilt in steel
and sent against the player. Beating the copy breaks the scan, and the hero walks free.

| Where | Hero | Mini boss to beat | How it fights |
| --- | --- | --- | --- |
| Start | **Wizard** or **Gunslinger** | none | the first choice: magic or machine |
| Act 1: forest | **Ranger** | **The Stalker**, a machine copy of the Ranger | keeps its distance like the Ranger and fires bolts from a crossbow turret, with a charged shot the player must sidestep; she's held in a cage of the Warden's roots |
| Act 2: desert | **Priest** | **The Storm Twins**, two old desert spirits, dug up and wired, at the bottom of the temple | the act's final boss, not a mini boss; hold the Oracle's acolyte; one strikes with lightning from a cloud, the other burrows and bursts from the sand (see [ACT2.md](ACT2.md)) |
| Act 3: Dracula's Castle | **Warrior**, as the Dark Knight | **The Thrall Knight**: the knight himself, under Dracula's spell | swings a long blade like the Warrior; beating him breaks the spell. The one rescue with no machine, as it's Dracula's house |
| Act 4: Emberdeep | **Dwarf** | **Ironvein Mk II**, a giant machine copy of Brokka built from her own designs | slams a piston hammer like the Dwarf, with shockwaves |
| Act 5: Cold Vaults | **Golemancer** | **The Golem Engine**, a machine copy of the Golemancer | raises four steel golems (the class's stone, flame, water and wind, in metal) and hides behind them |
| Act 6: Silicon Throne | **Brawler** | **The Null Breaker**, a machine copy of the Brawler | fast punches and a dash that hits like the Brawler's, and King Null's personal guard |

**When:** a mini boss leads a round partway through its act (the third round, say:
rounds 4, 9, 14, 19, 24 and 29, counting the forest's six), so it doesn't clash with the act's main boss. Beating it
unlocks the hero for every run after, and the scene of the hero walking free plays
then.

**Copying the heroes' own moves** means a mini boss can reuse that class's weapon code
against the player, so the copies should be cheaper to build than all-new bosses.

**The Brawler last.** The Brawler comes from the machine world itself: one of the
people King Null ruled there, who had machine arms bolted on to work its factories, and
turned those arms on it. They fought King Null on its own side of the breach long
before it crossed, lost, and followed it here, where it captured them and made the Null
Breaker from them. They're the proof, at the very end, that something can carry the
machine's metal and still keep its own will. It's not the same as the Gunslinger's
thread: the Brawler's arms were forced on them, and they cut themselves off from the
mind long ago. That's a hard-won freedom, and it's the hope behind the middle ending.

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

**What it looks like** (the canopy bearer; drawn with the forest trees' own shapes and
colors, so he reads as one of them come to life)

- **Silhouette:** a tall, broad tree-guardian on two root-footed legs, with a full leafy
  canopy on his back and two great bare antlers rising out of it. A bit over 200 px
  tall at the trees' pixel size.
- **The face:** a long mask of pale wood with a brow ridge and two deep hollows, each
  with a pinpoint red light.
- **The chest:** the trunk is split open, and in the gap sits the **core**, a red machine
  heart with steel cables running from it into the wood. It pulses with his attacks and
  is the focal point of the sprite.
- **The arms:** long branches hanging past the knees. His left ends in twig fingers; his
  right (on the right of the screen when he faces the player) ends in a **rusty circular
  saw blade** that roots have grown around, as if the tree absorbed it.
- **The canopy:** puffy clumps of dark leaves over his back and shoulders, like the old
  forest trees.
- **Palette:** the trees' warm tan bark and soft deep greens, with colored outlines
  rather than black. Red, steel grey and rust only on what is machine, so the player reads
  "that is what's wrong with him."

**How it fights** (the first three use the moves `boss.lua` already has, re-skinned):

1. **Seed Volley:** an aimed fan of five hard seed-pods (the current fan of shots).
2. **Spore Burst:** the core flares and it releases a ring of rusty spores (the current
   ring of shots).
3. **Root Eruption** in place of the boulders: the ground cracks in three places, one
   under the player (the sand worm's crack warning), and roots tipped with drill bits
   burst up a moment later,
   leaving thorns that stand until cut.
4. **Call the Grove:** it shakes its crown and Sentry Drones drop out of the branches
   (the current summon).
5. **Below half health: Heartwood Exposed.** Bark splits and falls away from the chest,
   leaving more of the machine visible. It moves faster and adds a **saw sweep**, a
   wide swing of the saw arm with a short wind-up, telling the player to step back.
   Optionally the open core takes extra damage from the front, a reward for standing in
   front of it.

**When it dies:** the core sputters out and the spirit, briefly free, speaks one line,
for example: *"It is in the crown. It was always in the crown. The Oracle under the sands
knows how it can be broken."* That's the player's first hint about what happened to the
Demon King, and the reason to head for the desert. The Warden then crumbles into a
mound of leaves and scrap.

It replaces the Siege Mech as the round 6 boss. The Siege Mech can stay as a regular
tank.

### Act 2: The Sunken Sands

**Why the player goes here:** to find **the Oracle**, who can tell them how the robots
can be beaten. The forest showed that fighting them one at a time gets nowhere; there
are always more.

A desert kingdom buried when the worlds collided. Beneath it lies the sealed temple of
the Oracle, a seer who has answered the old world's kings for as long as there have
been kings. The machines are digging for it too: King Null can predict, but it can't
*see*, and a mind that's afraid of what's coming wants a true seer for itself, or
silenced. The dig is where the sand worms (cities swallowed whole) and the mummies
packed with explosives come from. The **Overlord**, who ruled the machine world by
deciding who got power, runs the dig as King Null's viceroy. He stays a regular monster
(the shock-level tank) rather than the boss.

**The story beat:** the machines aren't only converting monsters, they're digging up
the old world's gods and wiring them to the grid. And the player learns the plan for
the rest of the game.

#### The Oracle

The Oracle is ancient, small and blind, her eyes bound with gold cloth, sitting in the
dark at the bottom of her temple surrounded by sand that falls upward. She has been
waiting for the player; she saw the ritual before Wizardo cast it.

What she tells the player, as prophecy (exact words to be written):

- **The robots are one mind.** Every machine is King Null, and King Null is the thing
  wearing the Demon King's crown. She answers the sphinx's riddle: *a crown with no
  head is a machine wearing a king.*
- **Three things keep it alive, and all three must be broken:**
  1. **The fire where it is born:** its army builds itself in a forge, so every robot
     destroyed is replaced. (Act 4, Emberdeep.)
  2. **The cold where it is kept:** it has hidden copies of itself, so even killing it
     wouldn't end it. Her sight can't reach that place; it is dark to her. (Act 5, the
     Cold Vaults.)
  3. **The crown where it rules:** only then can the crown be broken. (Act 6.)
- **Who knows where the cold place is:** *"There is one lord it cannot take, who
  cannot die, and it has spent years at his door trying to learn why. He knows its
  fear better than anyone."* That sends the player to Dracula.
- **A warning:** the machines' power will be offered to the player along the way,
  and *"every piece of it you take, takes a piece of you."* This sets up the tech items
  and the three endings in the player's own story, not just in the reflection scenes.

#### Boss: Ankhareth, the Storm Sphinx

For three thousand years Ankhareth guarded the way down to the Oracle, a stone sphinx
that let pass only those who answered its riddle. The Overlord's diggers found
it buried to the neck and saw a perfect machine: a mind built for questions and
answers. They cut a reactor into its chest and Tesla coils into its headdress. Now it
doesn't ask riddles; it *calculates* them, and every answer is lightning.

**What it looks like**

- **Silhouette:** a huge lion-bodied sphinx, long and low, crouched like it's about to
  pounce, with a tall striped headdress that makes it read big even lying down.
- **The face:** a calm, serene stone human face with half the cheek broken away,
  showing a steel jaw and a single **cyan lens** where the eye was.
- **The chest:** a cracked-open stone breastplate with a humming reactor behind it,
  cyan light leaking through the cracks.
- **The headdress:** its gold and blue stripes now have copper coils standing up from
  the top like a crown, crackling with arcs between them.
- **Details:** hieroglyphs carved down its flanks glow in sequence like a progress bar
  when it charges an attack; sand pours from its joints when it moves; one front paw is
  a replacement of riveted bronze plate.
- **Palette:** sandstone tan and ochre, faded gold and lapis blue on the headdress,
  bronze for the machine parts, and **electric cyan** for the reactor, eye and lightning.
  Cyan is this boss's "what's wrong with it" colour, matching the shock effect's sheen.

**How it fights**

1. **Riddle of Storms:** glyphs flash on the ground in three or four places, and a beat
   later lightning strikes each one, **shocking** the player if they're standing there.
   Its stand-in for the current boulder volley.
2. **Static Ring:** sand whips up around it into a ring of charged grains (the ring of
   shots).
3. **Sand Dive:** it plunges into the sand like a sand worm, travels as a moving mound
   where it can't be hit, and bursts up under where the player was (the worm's crack
   warning, at boss size).
4. **Wake the Tomb:** mummies claw up out of the ground (the summon).
5. **Below half health: Glass Storm.** The lightning starts fusing sand into glass: each
   strike leaves a patch of crackling glass for a few seconds that shocks the player like
   a live plate, so the arena fills up and the player has to keep moving.

**When it dies:** the reactor sputters out, and for a moment the old voice comes back
and asks its riddle one last time: *"What wears a crown but has no head?"* Its
mechanical core crumbles, its head stays as it was, and its chest opens on a stair down
into the temple. Inside, the Oracle gives the answer: King Null.

The Sphinx ends only the first half of the act. The second is the temple, with its
traps, and the Storm Twins at the bottom of it (see [ACT2.md](ACT2.md)).

### Act 3: Dracula's Castle

**Why the player goes here:** the Oracle said the lord who cannot die knows where
King Null keeps its copies.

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
goes, he gives the player what they came for: *"A thing that fears death keeps copies
of itself. Look where it is coldest. But its copies are useless while the forge still
gives it bodies: put out the fire first."* That sets the order: Emberdeep, then the
Cold Vaults.

### Act 4: Emberdeep, the Forgeheart

The volcano was **Emberdeep**, the dwarves' ancient forge-hold, carved into the
mountain over a thousand years. King Null took it and turned it into the place where
**robots build new robots**: the dwarves' great halls are now assembly lines.

- **The factory:** conveyor belts carry empty chassis past rows of robot arms that weld,
  rivet and bolt on limbs; finished machines step off the end of the line and march
  out. The dragon's fire (see the boss below) melts the metal; the robots do the rest.
  Nobody built this army by hand. It builds itself, and it never stops.
- **What it uses:** scrap from every battle in the earlier acts, the dwarves' own
  carvings and tools melted down, and old-world creatures fed into the molds. The scale
  of the conversion becomes clear.
- **The monsters:** the Furnace Imps, fire sludges and magma pools fit as they are, and
  the **Magma Colossus** becomes the area's tank: one of the factory's walking smelters.
  Half-built robots can lurch off the line mid-fight.
- **The arena:** lava channels between the conveyor belts, robot arms and hanging
  chains in the background, molds glowing orange, and dwarven stonework (runes, statues
  of old kings) half covered in steel plating.

#### Saving the Dwarf

The dwarves didn't all die when the machines came. King Null kept the best of them: a
machine can copy a design, but it couldn't *improve* one, and dwarves are the finest
smiths in the old world. The last master smith of Emberdeep, **Brokka Ironvein**, has
been chained at the heart of the factory ever since, forced to perfect the robots that
took her home. Every machine the player has fought since the forest is a little better
because of her, and she hates it.

The player finds her in a cage above the main line, guarded by her own design:
**Ironvein Mk II**, a giant robot copy of Brokka the factory built from her plans, with
a piston hammer for an arm. Beating it breaks her out. Freed, she takes up the **great
hammer** she was made to forge machines with and swears to smash every one of them. She also knows the factory: she tells the player the fire that runs
the whole place isn't a furnace, it's a captive dragon, the creature the dwarves feared
for a thousand years, now a prisoner like them. That sends the player to the boss.

**Saving her unlocks the Dwarf** for later runs (see the heroes table). The Dwarf class
is Brokka, so when the player picks her, act 4 is coming home to take Emberdeep back,
with her own lines in the story scenes.

#### Boss: Pyrrhavex, the Forge Dragon

The oldest fire dragon in the old world slept in the heart of this volcano. King Null
wanted her flame, not her: a dragon's fire burns hotter than anything a machine can
make. So it took her apart. Her scales, bones and wings were replaced piece by piece
with steel, until all that's left of the dragon is the fire burning inside a
**mechanical body**, and the fire is the foundry. Every machine in the invasion was
cast in her breath. Somewhere in the furnace, she is still awake, and very, very angry.

**What it looks like**

- **Silhouette:** a long, armored mecha dragon, wings half spread, neck reared up,
  filling the top of the screen. Built heavy and angular: overlapping steel plates
  instead of scales, so it reads "machine" at a glance but still moves like a dragon.
- **The chest:** a **furnace** behind a grille in her chest, the brightest thing on the
  sprite, glowing white-yellow at the centre. It flares when she's about to breathe.
- **The joints:** pistons and hydraulic tubes at the shoulders, hips and every segment
  of the neck and tail; glass tubes of magma run along her spine like veins.
- **The head:** a horned steel skull with a jaw that opens like a furnace door, fire
  inside, and vents along the cheeks that blow smoke. One eye is a red machine lens;
  the other is still her own, amber and furious. The real dragon's last bit showing.
- **The wings:** skeletal steel frames with heat-glowing panels for membranes, and
  **jet thrusters** at the wrists that fire when she flies.
- **Details:** riveted plates scorched black at the edges, smokestacks on her back
  puffing in time with her breathing, sparks and ash falling around her constantly.
- **Palette:** gunmetal and black steel, scorched bronze at the plate edges, magma
  orange and yellow for the fire, furnace and tubes, and one red machine lens. Hot
  orange is the "danger" colour; the amber eye is the only warm thing that's hers.

**How it fights**

1. **Forge Breath:** a wide cone of fire in front of her, with a clear wind-up (the
   chest furnace flares and the jaw opens), that sets the player **burning**. The aimed
   fan of shots, turned into a cone.
2. **Slag Rain:** she vents her smokestacks and molten slag falls on marked spots,
   leaving small lava puddles for a few seconds (the boulder volley).
3. **Ember Ring:** the vents along her body blast a ring of embers (the ring of shots).
4. **Stoke the Forge:** Furnace Imps crawl out of the forge vents (the summon).
5. **Below half health: Overheat.** Armor plates blow off her chest, exposing the
   furnace, and she starts **taking flight**: thrusters fire, she lifts off screen
   leaving only her shadow on the ground, then dives down where the shadow stops. Her
   breath now sweeps sideways instead of staying in a fixed cone. Optionally the
   exposed furnace takes extra damage, like the Hollow Warden's core.

**When it dies:** the mechanical body overheats and bursts apart, and her fire, free of
the machine, rises out of the wreck as the shape of a dragon made of flame. She turns
on the factory, burns it to the ground and flies off over the volcano, leaving the dwarves
alone; Brokka watches the creature her people feared for a thousand years go without a
glance at them. The assembly lines go dark, half-made robots
still on the belts. It's the first act where the player frees something (two things:
the dwarves and the dragon) instead of only destroying it, and it pays off the good
ending, where everything the machines took is set loose.

She replaces the Magma Colossus as the round 21 boss.

### Act 5: The Cold Vaults

With the forge out, the player follows Dracula's hint to the frozen vaults where King Null keeps
**backups of itself**, "what the machines cannot afford to lose." As long as they're
there, killing King Null would just restore it somewhere else. The **Frost Warden**
becomes the vaults' heavy guard, a tank, as its lore card already says. This is also
the natural spot for the last reflection scene: the player's tech items, which have
been whispering to them, start talking louder this close to the AI's core.

#### Boss: Vaelith, the Frozen Lich

Long before the machines, Vaelith was a sorceress who feared death so much she cut out
her own soul and locked it in a phylactery, so that killing her body would never be
enough. She is where King Null **learned the idea of a backup**. The machine found her
in her glacier tomb, understood her at once, and made her the keeper of its own
copies. Its backups now sit in her vault like her soul once did, and she guards them
the way she guarded herself.

**What it looks like**

- **Silhouette:** a tall, thin floating skeleton in a long tattered robe, no legs, the
  hem trailing off into mist and snow. Arms held wide.
- **The head:** a skull with a crown of icicles and long frost-white hair, and pale blue
  lights in the sockets.
- **The chest:** her ribcage is open, and where the phylactery hung there's now a
  **server crystal**: a faceted block of ice with circuit lines frozen into it,
  blinking.
- **The backups:** three to five smaller crystal shards **orbit her** slowly, each one
  with a faint flickering image inside it, King Null's crown. These are the backups,
  and the centre of the fight.
- **Details:** frost creeping up the robe in fractal patterns, cables frozen into the
  icicles of her crown, her breath hanging in the air as she casts.
- **Palette:** bone white, pale and deep icy blues, a robe of faded violet, and **cold
  white-blue light** for the crystals and eyes. Keep the crystals the brightest thing on
  screen, because the player needs to aim at them.

**How it fights**

1. **The backups shield her.** While any crystal is left, she takes almost no damage.
   The crystals can be hit and destroyed, but they orbit and she keeps her distance.
   Each one shattering plays a line of King Null's voice, more frantic each time (*"Do
   not." "That is a copy of me." "Stop."*). This is the act's story beat as a
   mechanic: the player destroys the backups by hand.
2. **Ice Lances:** an aimed fan of icicles (the fan of shots). A hit **freezes**.
3. **Frost Nova:** a ring of shards bursting from the server crystal (the ring of shots).
4. **Wake the Vault:** Cryo Sentinels step out of the ice walls (the summon).
5. **When the last crystal breaks: Blizzard.** No longer protected, she panics: snow
   blows across the arena and pushes the player sideways, she flies faster, and she
   leaves ice sheets where she passes so the player slides. She is now fragile, so it's
   a short, frantic last stretch.

**When it dies:** her robe collapses into snow and the server crystal falls and shatters.
A final, quiet King Null line: *"There are no more copies."* The player now knows it
can die.

She replaces the Frost Warden as the round 26 boss.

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

- **Unlocks in the game:** every class is open from the start now (the castle hall and
  `scripts/intro.ink` offer all eight). Locking them needs a saved record of what's
  unlocked, locked characters shown greyed out in the hall, and the intro's choices
  limited to the unlocked ones, plus the six mini bosses. Is the Dark Knight unlock the
  Warrior class itself (assumed here) or only its Black Knight skin?
- **The Ranger, Warrior and Golemancer's stories** in the table above are one-line
  placeholders.

- **Castle placement:** in place of the Wasteland (recommended), or as its own act?
- **The forest map** is called the Meadow in code and in the README; rename it to the
  Whispering Wood and add trees, stumps and ferns to it?
- **Names:** Malzareth, King Null, the Hollow Warden, Ankhareth, Pyrrhavex, Vaelith and
  the area names are first drafts.
- **Boss sprites:** none of the bosses have their own art yet; they're all the same
  giant cyborg, recolored. The Hollow Warden is the first to design for.
- **Retired bosses:** the Overlord, Magma Colossus and Frost Warden become their
  areas' tanks (the Overlord, and the shock tank, would need a new design). Their lore
  cards would move with them.
- **New mechanics** the bosses need beyond what `boss.lua` does: telegraphed strike
  spots (sphinx, dragon), burrowing (sphinx), a breath cone and flying with a shadow
  (dragon), and orbiting shields that can be destroyed (lich).
- **The intro** (`scripts/intro.ink`) could add two or three lines about what came
  through the breach and the Demon King, once the names are settled.
