# Silicon Sorcery

A top-down survival game built with [LÖVE](https://love2d.org/) (Love2D). Fight off waves of enemies, collect upgrades, and ascend along the Wizard, Gunslinger, Brawler or Warrior path.

## Requirements

[LÖVE 11.5](https://love2d.org/). There are no other dependencies; the Lua libraries are included in `libraries/`.

## Install LÖVE

- **Windows:** download the installer or zip from [love2d.org](https://love2d.org/).
- **macOS:** download the macOS zip from [love2d.org](https://love2d.org/), unzip it, and move `love.app` to `/Applications`. If macOS blocks it from opening, go to **System Settings → Privacy & Security** and choose **Open Anyway**.
- **Linux:** install the `love` package from your package manager (check that it is version 11.x), or use the AppImage from [love2d.org](https://love2d.org/).

## Get the game

```sh
git clone https://github.com/brandonfung3/Silicon-Sorcery.git
cd Silicon-Sorcery
```

You can also use **Code → Download ZIP** on GitHub and unzip it.

To play a fork's version, clone or download from the fork's page instead. For example, `https://github.com/jonathanfung123/Silicon-Sorcery.git` has changes that may not be in the repository above.

To update a cloned copy later, run `git pull` inside the folder. With a ZIP, download it again.

## Run the game

Run one of these from inside the project folder (the one containing `main.lua`).

**macOS**

```sh
/Applications/love.app/Contents/MacOS/love .
```

**Windows**

Install LÖVE 11.5 (the 64-bit installer is the usual choice), then drag the folder that contains `main.lua` onto `love.exe` or a shortcut to it. Or run this from inside that folder (adjust the path if you installed LÖVE elsewhere):

```bat
"C:\Program Files\LOVE\love.exe" .
```

**Linux**

```sh
love .
```

The window opens at 1200x900 where there is room. Drag its edges to resize it, or go fullscreen; the game scales to fit, with black bars if the shape differs.

## Sharing it as a single file

Select everything *inside* the game folder (not the folder itself), compress it to a ZIP, and rename it to `SiliconSorcery.love`. `main.lua` must be at the top level of the ZIP. Anyone with LÖVE 11.5 installed can open that file to play.

## Playing online

Two players on two computers fight side by side against the same monsters.

1. Both install [Tailscale](https://tailscale.com) and get onto the same network (or share one computer with the other from Tailscale's website). On the same Wi-Fi you don't need it.
2. Both need the same version of the game. It won't connect otherwise.
3. One chooses **Online → Host a game** and passes on the address shown. The other chooses **Online → Join a game** and types or pastes it. Allow incoming connections if macOS asks.
4. You both arrive in the castle and can see each other. Each walks up to a character and confirms; the run starts once you've both chosen. You can change your mind until then.

While playing:

- Each of you picks your own skills, boons and relics, at the same time. The next round starts once you've both chosen.
- Scrap is given to both. Potions go to whoever picks them up.
- If one of you falls, the other can stand next to them for 3 seconds to get them back up. Otherwise they return at the next round. Either way they come back with less health. The run ends if you're both down.
- Portals open the way only when you're both standing in them.
- Either of you can pause, and either can resume.
- If one of you leaves, the other carries on alone.

Online runs have Accomplishments of their own: press **Tab** on that screen to switch between Solo and Co-op. They count for the character you played, while your partner is still there. The Hall of the Fallen doesn't count online runs, and there is no story yet.

It uses UDP port 22122. Online play isn't offered in dev mode.

## How to play

The main menu has **Start**, **Tutorial**, **Accomplishments**, **Skins**, **Options**, **Replay story** (once you have seen the story) and **Quit**. Choose with **W** / **S** or the mouse, and confirm with **Enter**, **Space** or a click. **T** also opens the tutorial.

**Options**, in the main menu and as a tab on the pause screen, sets the music volume, the sound effects volume and whether the screen shakes. Pick a row with **W** / **S** and change it with **A** / **D** (on the pause screen **Tab** moves between screens), or drag a slider and click the switch. The settings are remembered between games (in `music_settings` in LÖVE's save folder; see `options.lua`).

The pause screen's skill tree tab lists your class's active skills on the left and shows its mastery tree on the right, gold where taken. Hover over a skill or a mastery to read what it does, its cooldown and tags, and for a locked mastery what it needs first.

The pause screen's Controls tab sets which button casts each active skill: click a skill, then click the button you want (or press its key). A skill already there swaps places with it, and empty buttons can be used too. The choice lasts for the run.

The first pause screen lists the relics you have found, each with its icon; hover over one to read its effect. It also shows your kills this run, your increased damage of each type, and any golem and aura buffs that are up.

The **status bar** in the top left corner shows an icon for each buff you have right now from skills, golems, auras and effects (not relics or boons), with a timer or a stack count where it has one. Debuffs, such as monster effects and the Warrior's exhaustion, sit in a second row with a red rim. Hover over an icon to read what it does. Your golems' health bars sit under it.

Going to the main menu from the pause screen keeps your run: the menu then offers **Resume** and **New game**. The run is held only while the game is open; quitting, or starting a new run, discards it.

**Skins** changes how each class looks, with a tab per class:

- **Wizard:** Wizardo, Druid, Desert Mystic, Battle Mage
- **Cybernetic:** Enforcer, Visor, Endoskeleton, Neon Hood
- **Warrior:** Original, Black Knight, Mercenary, Paladin
- **Brawler:** Original, Endoskeleton, Boxer, Luchador

Click a tab and a skin, or use **W** / **S** to change class and **A** / **D** then **Enter** to choose; **Escape** goes back. Each class remembers its own skin, and skins change nothing but the look. Your class decides your look for the whole run, whichever list your skills come from.

**Accomplishments** is a trophy wall with plaques for your totals across all runs and a card for each character, crowning the one with your best run. It shows runs played, best run (most rounds cleared), most kills in a run, total kills and total rounds cleared. These are saved between launches. Runs and character cards only count games played since class tracking was added, so the overall totals can be higher than the cards add up to.

| Action | Control |
| --- | --- |
| Move | WASD or arrow keys |
| Aim | Mouse (some classes attack automatically toward the cursor; the Wizard, Gunslinger, Brawler, Ranger, Warrior and Dwarf attack on click) |
| Fire, or hold to keep firing (Gunslinger) | Left click |
| Fire the grenade launcher (Gunslinger) | Right click (hold to keep firing) |
| Charge a bow shot (Ranger) | Hold left click, then let go |
| Throw an orb (Wizard) | Left click |
| Raise the staff and slam (Wizard) | Hold left click, then let go |
| Slice, or hold for the three-swing combo (Warrior) | Left click |
| Cast skills (Wizard, Gunslinger, Ranger, Warrior and Brawler) | Right click or 1, then Q or 2, R or 3, F or 4, and 5 |
| Dash | Space (toward the cursor) |
| Fullscreen | Cmd or Alt with Enter, or F11 (Fn + F11 on a Mac) |
| Punch, or hold for the five-hit combo (Brawler) | Left click |
| Sweep, or hold for the hammer combo (Dwarf) | Left click |
| Final Smash (Brawler), when charged | Hold Shift |
| Rage (Warrior), when charged | Shift |
| Cast active skills 1 and 2 | Left and right click, or 1 and 2 |
| Cast active skills 3, 4 and 5 | Q, R and F, or 3, 4 and 5 |
| Pause and view stats, skill tree and controls | Escape or E |
| Move a skill to another button while paused | Controls tab: click the skill, then the button |
| Switch pause screens | Tab, Left / Right, A / D, or click the tabs |
| Resume, restart or go to the main menu while paused | Click the button, or W / S then Enter |
| Mute all sound | M |
| Music volume down / up | - and = (Options sets sound effects too) |
| Continue dialogue / confirm a choice | Space, Enter or left click |
| Pick a reward tile | Click it, or A / D then Enter or Space |
| Pick a character in the castle hall | Walk up with WASD, then Enter |
| Move the selection in menus | W (up) / S (down) |

A boss round (6, 11, 16 and every 5th after) has a boss that drops from the sky and is introduced by name. The fight waits while it arrives: you can walk, and **Space**, **Enter** or a click skips it.

The game is played in rounds. Defeat every enemy in a wave to clear it, choose an upgrade, and the next round starts right away. There is no automatic healing between rounds, even after a boss (the shop sells healing). Characters don't regenerate health on their own (only boons, relics and some skills give regen), and any regen stops while a portal is waiting for you. Defeated enemies sometimes drop potions that restore 25% of your max health, with rarer blue-glow ones restoring 50% and gold ones 100%. Walk over a potion to drink it before it disappears: it lasts 15 seconds and blinks when nearly gone. Rounds are endless and get harder. The board holds at most 20 monsters (tanks and vampires count as 3, Dark Mages, Mecha Mages and Sludges as 2, bats don't count). When it is full, the rest of the wave waits until there is room for 5, then rushes in together; grunts summoned by tanks and bosses follow the same limit. In the forest, monsters don't come in from the sides: waves of up to that limit are summoned out of the ground, the first anywhere over the area for you to search out and later ones close by, mostly ahead of you, where it strolls about until it is on a hero's screen with a clear view between them, is hurt, or has gone unnoticed too long (45 seconds for the first wave, 12 for later ones), and the next wave rises once the board is clear. Thorns there hurt you and knock you back if you touch them, and now and then they grow right across the way, to be cut through. A piece takes 2 blows, or 1 as your damage grows; heavy and charged attacks shatter them at once, as does anything once the round is won. Monsters just leap them. Water lies below the ground: step over the bank and you fall in, and can swim under the bridges. The forest's waves are half as big again. Round 6, and every 5th round after it, is a **boss round**: a giant cyborg with a health bar enters with a smaller wave, fires rings and fans of shots, throws three boulders at once and calls in grunts. Killing the boss ends the round, even with other enemies still standing, and after the first four boss rounds you also take a node on your class's mastery tree. Your health is the glass globe in the bottom left corner, filled to the share you have left (it pulses when health is critical). The filling is red, or shows what a monster has done to you: green and bubbling when poisoned, yellow and crackling when shocked, orange and burning when on fire, and icy blue when frozen. The game ends when your health reaches 0; press **Enter** to start a new run or **Escape** to go to the main menu.

Every monster has a thin red bar above it showing the health it has left (a vampire's is wider, and the boss has a second, large one at the top of the screen).

Boons, relics and skills are offered as tiles. A light blue shimmer marks a rare boon or rare relic, purple an epic relic, and a gold one with sparkles a doubled boon or legendary relic.

**Skills**

Every new run begins by choosing a starting skill. Only active skills are offered: three of them, drawn at random from your class's actives. After that, each of the first four boss rounds opens the **mastery tree**: your class's masteries as nodes on a round board, branching out from a start node. Glowing nodes can be taken; a node further along a branch unlocks once the one before it is taken. Two masteries joined by a dashed red line with an **OR** badge close each other: taking one crosses the other out for the rest of the run (`masteryExclusive`). Click a node, or use **A** / **D** then **Enter**. A mastery must be taken. The branches are set in `classes.lua` (`masteryParents`). Each class learns only from its own list. Active skills take the cast buttons in the order you learn them, up to five. Every ability, including the dash, is ready again at the start of each round.

Only the Wizard uses mana. Every active skill has a cooldown, but the Wizard mostly ignores it: Giant Fireball costs 4 mana per second of cooldown (20) and Stillwater Counter nothing to start (it drains mana while held), and each only has a short 0.75 s cooldown, divided by cast speed, so they can't be spammed. Mana Detonation (all your mana, at least 1) makes the Wizard wait out its cooldown too, and Serenity Siphon drains mana while held, faster the longer you hold it. Portal Jump costs 15, and Immolate nothing. Celestial Cloak costs 40 and, like Mana Detonation, also waits out its full cooldown. Mana regenerates over time and nothing reserves any of it. The Wizard never finds cooldown relics or the cast speed boon; instead only classes with mana are offered the Deep Reserves (about +20 max mana) and Flowing Thoughts (about +1.5 mana per second) boons and the max mana and mana regen relics. The other classes have no mana and are limited by cooldowns alone, so any of them could share these skills.

### How to read the skill reference

- **P** and **M** are your physical and magic power. Every class starts with 0 of both. Each attack and skill has its own **base damage**, and "20 + 2x M" means 20 plus twice your magic power. That total is then raised by modifiers (see **Increased and more** below). Every number is in `C.DAMAGE` in `constants.lua`. Base damage is large next to power on purpose, so early power upgrades add a modest share: an ordinary monster has 60 health on round 1 (2 more each round, then times its type and level).
- **Increased and more.** Every stat works the same way. All the increases and reductions to it are added together first: 25% increased physical damage and 10% reduced melee damage give a melee physical hit 15% increased damage. Each "more" or "less" is a separate multiplier, multiplied by the others: total = base x (1 + sum of increases) x (1 + more) x (1 + more)... A critical strike is a "more" (50% more damage, or 75% with Precision). Damage reduction is its own stat: its sources add up to at most 95%, and it applies after armor. The pause screen lists your increased damage of each type. The rules are in `stats.lua`.
- **Cooldown** is the base time in seconds. It is divided by cast speed, or by attack speed where marked **(AS)**, and shortened by reduced cooldown (relics and boons, which add up, never below 40% of the cooldown). **Every class except the Wizard recharges in half the time shown**, including the dash and Reactive Plating. **Active skills then take 1.5 times as long** (so a non-Wizard's active recharges in 0.75 of the time shown). The Wizard pays mana for actives instead (see above, which names the exceptions); their short spell cooldown is 0.75 s.
- **Type:** *Active* is cast by the player, *Passive* is always on. A **mastery** is only offered after boss rounds.
- Distances are in pixels.
- **Where the code is:** names, tags and cooldowns are in `skills.lua` (the source of truth if this page falls behind), class lists and starting stats in `classes.lua`. Effects are in `main.lua` (Wizard, Ranger and most Gunslinger skills), `cyber.lua`, `warrior.lua`, `brawler.lua`, `golems.lua` (the Golemancer's golems), `priest.lua` and `dwarf.lua`.

### Basic attacks (automatic, toward the cursor)

| Class | Attack |
| --- | --- |
| Wizard | A click throws an orb toward the cursor (40 + 1x M), at most one every 0.5 s (AS). Holding the left button raises the staff, with 40% less move speed, and letting go slams it down in a shockwave round the Wizard: from 0.45 s a weak one (1.2x an orb's hit, radius 48, knocking back 40), at 1.2 s the full one (1.5x an orb's hit, radius 88, knocking back 130). The Wizard can't dash while the button is down. Being hit doesn't stop the charge, being frozen does. The screen shakes when an orb hits and as a slam lands |
| Gunslinger | Not automatic: see Gunslinger weapons below |
| Brawler | Left click punches toward the cursor: 40 + 0.8x P, the glove reaching 39 and a curved wave of fiery energy off it carrying the hit on to 105. A click is one punch, and clicks can follow each other every 0.2 s (AS). Holding the button runs a combo of five: right, left, right, left (0.24 s apart; 40 + 0.8x P, 43 + 0.8x P, 46 + 0.9x P and 50 + 1x P), then a swinging hook 0.29 s later for 140 + 2.25x P, reach 80 and a 160° arc that knocks monsters back 120. The next punch comes 0.36 s after the hook (all AS). The hit area travels with the arm and its wave. A blow that connects throws the Brawler back too (14, or 36 for the hook). The dash hits everything it passes for 80 + 2x P, and you can't be hit while charging |
| Warrior | Left click swings toward the cursor: 50 + 1x P, reach 80, 120° arc, knocking monsters back 100 (and himself 24 when it connects), A click is one slice, and clicks can follow each other every 0.28 s (AS), faster than holding (a click during the wait swings as soon as it can). Holding the button runs a combo of three: a forehand, a backhand, then a heavy overhead slash for 2x the damage, reach 96 and a 70° arc that knocks them back 180 (and himself 48). The backhand comes 0.46 s after the forehand, the slash 0.53 s after that, and the next swing 0.5 s after the slash (all AS). The combo carries on round again while held and starts over when you let go |
| Ranger | Click for an arrow, at most one every 0.5 s (AS), 40 + 1x P. Arrows fly faster than bullets. Hold to charge (see below) |
| Golemancer | A magic orb every 0.5 s (AS), 40 + 1x M |
| Priest | Not aimed: a holy beam to the closest enemy within 320 hits it every 0.5 s (AS) for 20 + 0.5x M. Each extra projectile adds a beam to the next closest enemy |
| Dwarf | Click for one sweep of the hammer; hold for a three-blow combo: a sweep from the left, a sweep back from the right, then a leaping smash. A sweep hits a 150° arc out to 65 for 50 + 1x P (two sweeps fell an early grunt), knocking monsters back 120 (and the Dwarf 24 when it connects), 0.39 s after it starts, and the next blow can follow at 0.7 s. The smash leaps up to 90 toward the cursor and, 0.58 s after it starts, hits everything within 45 of where the head lands (32 in front of you) for 100 + 2x P, knocking them 180 out from it; the next combo can start 1.1 s after the smash began (2.5 s for the whole combo); no walking or dashing in the air. Attack speed never changes |

Tanks and bosses are never knocked back.

### Wizard (150 HP, 100 mana, 8 magic power)

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Giant Fireball | Active | 5 | A large fireball (100 + 2x M) that pierces enemies and travels to the aimed point, where it bursts into 8 fireballs |
| Mana Detonation | Active | 10 (Wizard too), all mana | Burns all mana: 4 s of invulnerability, cleanses every ailment, and hits within 200 pixels for 4 + 0.08x M per point of mana burned. A held Stillwater Counter is released first. Works while frozen |
| Serenity Siphon | Active | 0.5, 5+ mana a second | Held: tethers the enemy at the cursor and up to 2 beside it, deals 16 + 0.4x M to each every 0.5 s, heals you for 25% of the damage dealt and gives them 50% less attack speed (bats, worms and mummies excepted). Drains 5 mana a second at first, growing by 2.5 for each second it is held (10 after 2 s, 15 after 4 s), with 75% less mana regeneration while held |
| Stillwater Counter | Active | 2.5, 10% of max mana a second | Held: no moving, dashing, attacking or other casts (but Mana Detonation), 50% less damage taken (hits and damage over time), and 10% of max mana drained every second, with 75% less mana regeneration. Letting go, a freeze, or running out of mana releases a wave (radius 160) of 40 + 1.5x M, plus 2 for each point of mana spent while holding |
| Arcane Orbit | Passive | - | 3 orbs circle you (radius 120), 80 + 2x M on touch, at most every 0.5 s per enemy. Spin speed follows cast speed |
| Immolate | Active | 0.5 (fixed), no mana | +25 max HP. A toggle: cast to light it, cast again to put it out, at least 0.5 s apart for every class. While lit it burns nearby enemies every second for 20 + 0.5x M plus 40% of your max HP, and you lose 2.5% of max HP a second (it never takes you below 1). Radius grows with max HP, from 80 up to 260 |
| Celestial Cloak | Active | 10 (Wizard too), 40 mana | 50% damage reduction and 60 + 1.5x M per second within 90, until it fades 1 s after you are hit. It does not come back by itself: cast it again (casting while it is up refreshes it) |
| Portal Jump | Active | 4, 15 mana | Teleports up to 150 toward the cursor and blasts radius 100 for 100 + 2.5x M, then gives 20% damage reduction for 1 s. The dash is unchanged |
| Unstable Rift | Mastery | - | Needs Portal Jump. Portal Jump costs 10 mana and recharges twice as fast. Each cast adds a stack for 5 s, and each new stack refreshes them all. Each stack doubles the mana cost (10, 20, 40, 80...) and gives Portal Jump 50% more damage, added together (3 stacks: 150% more). The cost and damage use the stacks you have when you cast |
| Mana Siphon | Mastery | - | +50 max mana, +5 mana regen (nothing with Blood Magic) |
| Archmage | Mastery | - | After Mana Siphon; closes Blood Magic. Spells cost 5% of max mana for every 10 mana they would cost (Giant Fireball's 20 is 10% of max mana), and Serenity Siphon's drain is converted the same way. Mana Detonation (all of it) and Stillwater Counter (already a share) are unchanged. Gain magic power equal to 10% of max mana |
| Soul Siphon | Mastery | - | No prerequisite. 25% increased damage. Each kill heals 3 and adds 1.5 magic power for 10 s |
| Blood Magic | Mastery | - | After Soul Siphon; closes Archmage. Max mana and mana regen become 0, and mana boons and relics stop being offered. Each spell costs 5% of current health instead (Unstable Rift still doubles it per stack), and you can't cast one that would kill you. Serenity Siphon drains the same amount of health, Stillwater Counter 10% of max health a second, and neither takes your last point. Mana Detonation counts the health it cost as mana burned. 50% more max HP, including later gains, and 1% lifesteal |
| Tranquility | Mastery | - | No prerequisite. Half of all damage you take (hits and damage over time) comes out of your mana first; only the rest, plus whatever your mana can't cover, comes off your health |
| Mana Barrier | Mastery | - | After Tranquility; closes Backlash. 80% of damage comes from mana, and after 3 s unharmed you have 100% more mana regeneration |
| Backlash | Mastery | - | After Tranquility; closes Mana Barrier. Every 100 mana lost to damage bursts out: radius 170, 160 + 4x M, and destroys enemy shots there |
| Meteor / Cluster Bomb | Mastery | - | Needs Giant Fireball; take one. Meteor falls on the cursor (radius 100, 5x a fireball hit, about what a whole cast does to one target) and leaves ground burning for 4 s (24 + 0.6x M every 0.5 s). Cluster Bomb adds 3 bombs to each burst |
| Tranquil Draw | Mastery | - | Needs Serenity Siphon. The siphon drains no mana and restores 8 a second (+3 per extra enemy) and the 75% less mana regeneration no longer applies, but it deals 50% less damage and no longer heals |

### Gunslinger (150 HP)

**Gunslinger weapons.** Left click fires the gun and right click the grenade launcher: click for one shot, hold to keep firing. The two share the wait between shots. Skills are on Q, R, F and 4 (or 1 to 5). Each weapon has its own magazine, which reloads when empty and refills after 1.2 s unused. Attack speed shortens both the time between shots and reloading, and extra projectiles add bullets or grenades per shot. Damage is against one ordinary bullet (40 + 1x P).

| Weapon | Rounds | Between shots | Reload | Damage |
| --- | --- | --- | --- | --- |
| Gun | 10 | 0.12 s | 1 s | 0.65x |
| Machine Gun (mastery) | 50 | 0.075 s | 2.5 s | 0.55x, slight spread |
| Grenade Launcher | 4 | 0.6 s | 1.8 s | 1.1x, radius 60, plus 0.5x a mark |
| Siege Launcher (mastery) | 6 | 0.6 s | 2 s | 1.4x, radius 90, plus 0.7x a mark |

Grenades arc up to 300 toward the cursor, pass over monsters and explode where they land. Your character holds whichever weapon is in hand, and the Machine Gun and Siege Launcher look different again, in every Gunslinger skin.

**Mark and detonate.** Each bullet from your gun or Auto Turret that hits a monster leaves a mark on it, up to 10, shown as pips overhead; they fade 4 s after the last hit. A grenade that catches a marked monster detonates them, adding the launcher's bonus for each (5x for all 10, or 7x with the Siege Launcher). Early on, it takes about two grenades to kill an ordinary monster, or one if it is marked. So tag a crowd with a bullet each and finish them with one grenade, or empty the gun into a tough target and swap while it reloads.

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Orbital Strike | Active | 8.4 (AS) | 3 strikes after 1 s, evenly round the cursor so it is at their middle, radius 75, 120 + 3x P each. One extra strike per 100% attack speed above normal |
| Piercing Round | Active | 1.8 (AS) | 3 short-range rounds (150) in a 20° spread, 20 + 0.5x P each, piercing |
| Rocket Barrage | Active | 4.5 (AS) | 3 rockets toward the cursor that explode (radius 55) for 80 + 2x P each |
| Auto Turret | Active | 11 (AS) | A turret where you stand that shoots the nearest enemy every 0.4 s, 32 + 0.8x P. It stays, across rounds too, until destroyed. Grunts, shooters, tanks and bosses within 260 of it, and nearer to it than to you, go after it. It has 60% of your max HP, and monsters' punches, shots, boulders and bats damage it without it ever healing. Casting again replaces it |
| EMP Blast | Active | 9.5 (AS) | Radius 140: 60 + 1.5x P, stuns for 1.5 s (bosses half) and destroys enemy shots |
| Rail Laser | Active | 4.9 (AS) | A wide beam to the screen edge, 320 + 8x P to everything in line |
| Pulse Cannon | Passive | - | 25% less damage (all of your damage). Bullets split into 2 fireballs on hit |
| Ricochet | Mastery | - | Bullets bounce to up to 2 more enemies; bounce hits deal 50% less damage |
| Gunsmith | Mastery | - | Both weapons have 25% reduced reload time |
| Machine Gun | Mastery | - | After Gunsmith. Upgrades the gun; closes Siege Launcher |
| Siege Launcher | Mastery | - | After Gunsmith. Upgrades the grenade launcher; closes Machine Gun |
| Turret Upgrade | Mastery | - | Needs Auto Turret. The turret has 50% increased health and fires every 0.3 s |
| Grenade Turret | Mastery | - | After Turret Upgrade. A second turret lobs a shell every 2.5 s at the most marked monster (5 marks needed on tanks and bosses) |
| Marksman | Mastery | - | Detonated marks deal 50% increased damage, and each detonation has a 30% chance to leave the marks in place |
| Smoke Bomb | Mastery | - | Once per round, dropping below 50% health cleanses your status effects and makes you untargetable for 2 s: monsters hold their attacks and touching you does no harm |

### Brawler (190 HP, 40 armor)

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Piston Lunge | Active | 5 (AS) | Lunge up to 200 toward the cursor and hit radius 70 for 160 + 4x P |
| Seismic Fist | Active | 6.5 (AS) | A 70° shockwave reaching 170: 120 + 3x P and a 60% slow for 2.5 s |
| Overdrive | Active | 12 (AS) | 5 s of 60% increased attack speed; each punch that lands heals 1. Recharges after it ends |
| EMP Blast | Active | 9.5 (AS) | As for the Gunslinger |
| Shockwave Combo | Passive | - | The hook ending the combo also hits radius 80 for 60 + 1.5x P |
| Hydraulic Arms | Mastery | - | Punches have 35% increased area of effect (reach), added to your other area increases, and knock back twice as far |
| Reactive Plating | Mastery | - | When hit, bursts radius 90 for 80 + 2x P, at most once a second |
| Titanium Bioskeleton | Mastery | - | 30% damage reduction, +50 max HP and +25 physical power |
| Overclocked Servos | Mastery | - | 60% increased attack speed and move speed |
| Armor Breaker | Mastery | - | The first 4 punches of the combo remove 1 armor from each enemy hit, for good, and give you 1 armor for 5 s per hit (each stack lasts on its own) |
| Haymaker | Mastery | - | After Armor Breaker. The combo's finishing hook deals 200 + 3x P instead of 140 + 2.25x P, and heals 5% of the damage it deals |

### Warrior (220 HP, 50 armor)

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Whirlwind | Active | 6.5 (AS) | Spin for 2 s while moving, hitting radius 75 every 0.25 s for 40 + 1x P |
| Ground Slam | Active | 8 (AS) | Radius 130: 160 + 4x P and a 60% slow for 3 s |
| War Cry | Active | 12 (AS) | 5 s of 30% damage reduction and 30% increased attack speed. Goes out with a roar and a shockwave (for show, it hits nothing), and embers rise while it lasts |
| Deflect | Passive | - | Swings and Whirlwind destroy enemy shots in their area |
| Whirling Backswing | Passive | - | The third swing of the combo is a full circle instead of the heavy slash |
| Bloodthirst | Passive | - | Heal 2 per kill |
| Juggernaut | Passive | - | +40 armor, and 10% of your armor counts as physical power |
| Executioner | Mastery | - | 100% more damage to enemies below 30% health |
| Last Stand | Mastery | - | After Carnage. Below 35% health: 20% more damage and 20% less damage taken |
| Cleaving Wave | Mastery | - | Every fourth swing sends a wave 260 long and 70 wide for 80 + 2x P, destroying enemy shots in its path |
| Berserk | Mastery | - | While Rage builds, each point on the meter gives 1% increased damage and 0.5% damage reduction (see Rage below) |
| Undying Rage | Mastery | - | Needs Berserk. Rage lasts 15 s instead of 7 |
| Vampirism | Mastery | - | 1% lifesteal (see Lifesteal below) |
| Bloodgorged | Mastery | - | After Vampirism. Lifesteal can heal past max HP, up to 25% extra. Other healing still stops at max HP but doesn't take away the extra |
| Carnage | Mastery | - | For every 10 health you are missing: 1% increased attack speed and +1 physical power |

### Ranger (150 HP, 5% critical strike chance)

The bow doesn't shoot by itself: click to loose an arrow, with a range of 400, at most one every 0.5 s (AS). Hold the left button to charge instead: letting go after 0.5 s fires an arrow with 1.5x damage, speed and range, or after 1 s with 2x of each. A medium arrow pierces, hitting up to 3 monsters; a full one pierces any number. With Chain Arrow, a medium arrow bounces after its third; a full one never does. Let go sooner and nothing extra is fired. You have 30% less move speed while holding, a charged shot still waits for your reload, and a freeze or pause drops the charge. A soft glow gathers on the arrow's point as each threshold is reached: yellow at half a second, a little bigger and orange at a full second. The Ranger is drawn from a sheet (tools/ranger_sheet.py) that shows the string drawn back and the release, and a charged shot goes with a puff of air.

Bow only.

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Explosive Arrow | Active | 3.5 (AS) | An arrow toward the cursor (40 + 1x P) that explodes on the enemy it hits: 80 + 2x P to everything within 70 |
| Ice Arrow | Active | 5.6 (AS) | An arrow toward the cursor that hits the first enemy for 100 + 2.5x P, then bursts: 60 + 1.5x P to everything within 110. It leaves ice of that size for 10 s; enemies on it are 30% slower. One that misses bursts at the edge of the screen |
| Multi-shot | Mastery | - | +2 projectiles to the bow and every projectile skill |
| Rain of Arrows | Active | 6.3 (AS) | A volley into the air that rains on radius 90 around the cursor for 3 s: six hits of 32 + 0.8x P. Each extra projectile adds a hit |
| Fire Arrow | Active | 4.9 (AS) | An arrow toward the cursor that hits the first enemy for 120 + 3x P, then bursts: 60 + 1.5x P to everything within 110. It leaves a ring of fire of that size for 6 s; enemies in it catch fire, taking 24 + 0.6x P every second until 4 s after leaving. Burning doesn't stack. One that misses bursts at the edge of the screen |
| Chain Arrow | Mastery | - | Every arrow, from the bow or a skill, bounces once to the nearest other enemy after it hits, at full damage. Skill arrows explode, burn or leave ice again where they bounce to |
| Precision | Mastery | - | +50% critical strike chance, and critical strikes deal 75% more damage instead of 50% |
| Lucky Volley | Mastery | - | Needs any one of Precision, Multi-shot or Chain Arrow. Every arrow volley (bow or arrow skill) has a chance equal to your crit chance to fire 1 extra arrow. With Chain Arrow, each arrow also has that chance to bounce a second time |

### Golemancer (150 HP)

Focus only. Her skills each summon a golem. Only one of each kind can be out at once, and at most 4 golems in all: summoning a fifth kind replaces the oldest golem. Casting a skill whose golem is already out brings that golem back beside her at full health.

**Golems.** Each fights the enemies within 300 of it. Ranged golems back away from enemies that come within 120, edging toward her and still shooting. A golem that gets more than 380 from her walks back until it is close again (and one left far behind simply appears beside her). They attack as often as she does (her attack speed, plus the Wind Golem's bonus) and use her crit chance (plus the Gold Golem's bonus).

- **Melee golems** (Stone, Fire, Gold) slam everything within 45 of their target for 40 + 1x of their power; area of effect bonuses widen the slam. They ignore projectile bonuses and have 50 armor of their own.
- **Ranged golems** (Water, Wind) fire a bolt for 32 + 0.8x of their power (range 280), as many in a fan as her basic attack has projectiles. They have 25 armor of their own.
- **Power and health.** Their power, for physical and magic alike, is her magic power, which starts at 0 like hers. Their hits are scaled by relics matching the skill's tags. Max HP is 180 plus 6 per point of her magic power.
- Each has a health bar under it, and a copy on the left of the screen under the status bar. Monsters punch golems they reach when she is not in reach, and shots and boulders hit them too. At the start of each round living golems come along, healed.

While a golem lives, its buff goes to her and every golem:

| Skill | Type | Cooldown | Golem | Buff while it lives |
| --- | --- | --- | --- | --- |
| Stone Golem | Active | 8 | Melee, physical | +50 armor |
| Fire Golem | Active | 8 | Melee, magic | +25% increased damage (magic and physical) |
| Water Golem | Active | 8 | Ranged, magic | Regenerate 2% of max HP per second |
| Wind Golem | Active | 8 | Ranged, physical | 20% increased attack speed and 15% increased move speed |
| Gold Golem | Active | 8 | Melee, physical | 20% increased area of effect and +10% crit chance |
| Elementalist | Mastery | - | - | Golem buffs are 10% stronger for each golem out. |
| Rock Solid | Mastery | - | - | Golems take 25% reduced damage. |
| Empowered Cores | Mastery | - | - | Golems deal 25% increased damage. |
| Volatile Golems | Mastery | - | - | An enemy a golem kills has a 25% chance to explode, dealing 60 + 1.5x M (magic) to every enemy within 80. Explosion kills don't explode again. |

The run starts with a choice of 3 of the 5 golems. More come from the shop. The pause screen lists the golem buffs that are up.

### Priest (160 HP)

Scepter only. The scepter's beam needs no aiming (see Basic attacks). The Priest also learns the Wizard's **Immolate**. Auras reach every hero inside them, the Priest included and a partner online too, and every golem inside them (a golem in Divinity takes less damage, in Transcendence hits harder, in Sanctity heals and moves faster). Two Priests' copies of the same aura don't add up. Holy Blessing and Cleanse reach a partner nearby too.

| Skill | Type | Cooldown | Effect |
| --- | --- | --- | --- |
| Smite | Active | 6 | After 0.35 s, a holy blast at the cursor hits everything within 70 for 160 + 4x M |
| Summon Angel | Active | 30 | 2 angels drift around you, 80 to 150 away, for the rest of the run (they carry over between rounds), each beaming the enemy closest to it (range 280) every 0.5 s (AS) for 12 + 0.6x M. Extra projectiles add angels; casting again replaces them |
| Cleanse | Active | 16 | You and every partner within 220 lose every status effect and heal 50 + 1x M (the Priest's M; damage bonuses raise the heal) |
| Holy Blessing | Active | 12 | You and every partner within 150 get 30% damage reduction, fading to nothing over 2 s |
| Aegis Ward | Active | 10 | You and every partner within 150 gain 100 barrier for 2 s (see Barrier below). The Guardian can learn it too |
| Immolate | Active | 0.5 (fixed) | As for the Wizard |
| Divinity | Mastery | - | An aura (radius 150 around you) gives you and allies inside 20% damage reduction |
| Transcendence | Mastery | - | An aura gives you and allies inside +20 physical and +20 magic power |
| Sanctity | Mastery | - | An aura gives you and allies inside health regen of 1 + 0.05x M per second and 20% more move speed |
| Repentance | Mastery | - | After any aura. Each aura you have turns on enemies its own way: in Divinity they take 20% increased damage, in Transcendence they deal 20% reduced damage (punches, shots and boulders), and in Sanctity they burn for 20 + 0.5x M per second and have 20% reduced move speed |
| Pious | Mastery | - | After any aura. Aura buffs and debuffs are 25% stronger, and the auras are 25% wider (radius 187.5) |
| Demon Form | Mastery | - | After Pious or Repentance. Aura effects are 75% stronger (added to Pious's 25%, so 100% with both), but their buffs reach only the Priest, not allies or their golems. Enemy debuffs still apply. The Priest becomes a horned, winged demon (sprites/priest_demon.png, drawn by tools/priest_demon.py) whatever the skin, and the auras turn red |

### Dwarf (200 HP, 30 armor, slow)

Hammer only. The Dwarf hits hardest of all (its leaping smash has a base damage of 25) and moves at 170 (most classes move at 200). Its attack speed is fixed: attack speed boons and relics are never offered to it.

| Skill | Type | Cooldown | Effect |
| --- | --- | --- | --- |
| Fissure | Active | 8 | Brings the hammer down toward the cursor: 320 + 4x P to everything in a 70° cone out to 200. Cracks stay in the cone for 2 s, slowing enemies on them by 40% and dealing 40 + 0.5x P every 0.5 s |
| Earthquake | Active | 10 | Slams the ground: everything within 70 of you takes 160 + 2x P. It repeats 2 more times, 0.45 s apart and centred where you cast it. Each repeat is a ring from 15 inside the last one's edge out 40 further, hitting 80 + 1x P harder: 55 to 110 for 240 + 3x P, then 95 to 150 for 320 + 4x P. An enemy touching a ring is hit |
| Small Body, Big Heart | Mastery | - | +50 max HP. 10% of your max HP is added to your physical power |
| Aftershock | Mastery | - | Skills go off again 0.5 s later. The second Fissure starts where the first did and aims at the closest enemy within 300 (1.5 reaches) outside the first cone, else the closest enemy, else the same way. Earthquake gets a third repeat (135 to 190 for 400 + 5x P) instead |
| Stoneblood | Mastery | - | Each enemy your basic attacks hit gives 10 barrier, up to 25% of your max HP. It doesn't fade by itself, is spent after any timed barrier, and clears when the round ends |

### Tags

Each skill has tags (projectile, magic, physical, area, cooldown, stat, melee, ranged). Relics boost every skill with a matching tag, including the basic attack. **Melee** marks strikes up close (sword and fist attacks, EMP Blast); **ranged** marks skills that hit from afar (the wand and gun, and their shots, beams and strikes). Melee and ranged only decide which relics apply.

Extra Arms is shelved: it is defined in `skills.lua` but not offered.

The power boons give whole numbers: Hardened Rounds +4 to +6 physical power, Arcane Might +4 to +6 magic power, Balanced Might +3 to +5 of both. Boons that raise the other damage type are not offered: a Wizard run sees no physical boons, and the other classes see no magic boons. Relics are filtered by tag instead (see below).

**Relics**

A cleared round, boss rounds included, has a 35% chance to hand you a random relic: common (white), rare (blue), epic (purple) or legendary (gold). Each relic can only be owned once. A relic tied to a tag only drops if something you use right now has that tag: your basic attack, or a skill you have learned and can use with your weapon. A Warrior never finds projectile, ranged or magic relics, for example. Max HP, move speed, armor, health regen, attack speed, crit chance and damage reduction relics can drop for anyone, except that attack speed relics never drop for the Dwarf. Max mana and mana regen relics only drop for classes with mana (the Wizard), and cooldown relics never drop for them. Damage relics boost every skill with a matching tag, including your basic attack.

| Relic | Common | Rare | Epic |
|---|---|---|---|
| Increased magic damage | Ember Shard, +5% | Runed Crystal, +10% | Sorcerous Reactor, +15% |
| Increased physical damage | Copper Casing, +5% | Tungsten Core, +10% | Titan Anvil, +15% |
| Increased projectile damage | Bent Arrowhead, +5% | Ballistic Lens, +10% | Storm Quiver, +15% |
| Increased melee damage | Whetstone, +5% | Brutal Gauntlet, +10% | Warlord Sigil, +15% |
| Increased ranged damage | Fletching, +5% | Hawkeye Scope, +10% | Deadeye Monocle, +15% |
| Reduced cooldowns | Loose Cog, 10% | Clockwork Heart, 15% | Chronometer, 20% |
| Increased area of effect | Cracked Lens, +10% | Resonator, +20% | World Lens, +30% |
| Max HP | Old Charm, +15 | Plated Vial, +30 | Colossus Heart, +45 |
| Increased move speed | Worn Boots, +5% | Windstep Anklet, +10% | Galeheart Treads, +15% |
| Armor | Riveted Plate, +10 | Tempered Bulwark, +20 | Aegis Core, +30 |
| Health regen | Mending Moss, +1 HP/s | Troll Sinew, +2.5 HP/s | Undying Seed, +5 HP/s |
| Increased attack speed | Quick Spring, +6% | Hummingbird Feather, +12% | Tempest Coil, +25% |
| Critical strike chance | Lucky Coin, +5% | Weighted Dice, +10% | Fate Needle, +15% |
| Physical power | Iron Filings, +4 | Forged Ingot, +7 | Titan Sinew, +10 |
| Magic power | Glowing Pebble, +4 | Spellbound Tome, +7 | Archon Prism, +10 |
| Max mana (mana users) | Mana Pearl, +15 | Azure Chalice, +30 | Astral Reservoir, +45 |
| Mana regen (mana users) | Dripping Rune, +1/s | Wellspring Stone, +2/s | Eternal Spring, +3/s |

Legendary relics:
- **Splitter Prism** (projectile): +1 projectile to all projectile skills.
- **Earthshaker Crown** (melee): +20% increased melee damage and +30% increased area of effect.
- **Bastion Idol**: 10% damage reduction.

**Scrap and the shop**

Slain monsters sometimes drop scrap metal, which is collected at once (the bits fly to you; the count is at the top right, under the round). Stronger monsters drop it more often and in bigger amounts: tanks and vampires more than grunts, higher monster levels more than lower. Each round's monsters are worth about 36 scrap together, and a boss always drops 100, so a five-round stretch brings in roughly 280. Summoned extras (bats, grunts called in by tanks or the boss) drop nothing.

After each boss round a gold portal to the shop opens beside the usual purple portal onward. Step into it to trade your scrap with the Metal Collector; **Leave** (or **Escape**) puts you back beside it, and you can go in again until you take the purple portal. The wares stay the same for that visit, and each can be bought only once:

- **Top row:** three random relics you could find, at least one rare or better. Prices are about 50 / 100 / 150 / 200 for common / rare / epic / legendary, give or take 15%.
- **Extra Life** (rare): about one visit in seven stocks it in place of the third relic, for 300. When you would die, you get back up with half your max health, status effects cleared and 2 s of safety. You can carry only one; a heart above the health globe shows you have it.
- **Bottom left:** a boon for 50 - choose one of three, like the one after each round.
- **Bottom middle:** a choice of one of three active skills your character doesn't have, for 100.
- **Bottom right card:** reallocate a mastery for 100 - click any mastery on your tree to give it up (its effects are undone; the ones you can give up glow red), then choose another from your tree. **Keep my masteries** on the first step refunds the scrap. A mastery can't be given up while a mastery after it on the tree is taken.
- **Repairs** (the bar beside Leave): restore 50% of your max health for 50.

Click a ware or use **WASD** / the arrows and **Enter**. Prices you can't afford show in red.

**Critical strikes**

Every hit, including damage over time, has your critical strike chance to deal 50% more damage. Critical hits show as yellow numbers with a "!". Everyone starts at 0% except the Ranger, who starts at 5%; chance past 100% does nothing. Sources: the Keen Eye boon (about +5%, not offered once you reach 100%), the Lucky Coin, Weighted Dice and Fate Needle relics, and the Ranger's Precision mastery.

**Lifesteal**

**Barrier** takes damage before health does. Each grant is its own layer that fades when its time runs out, and damage eats the layer closest to fading first. It soaks damage after armor, block and damage reduction, so it is worth its full amount, and it takes damage over time too. For the Wizard it is spent before Tranquility draws from mana. Aegis Ward (Priest and Guardian) and Fortify (Guardian and Dwarf) grant it for a few seconds; the Dwarf's Stoneblood builds 10 with every basic-attack hit, up to 25% of max HP, and keeps it until the round ends (timed barrier is spent first).

Lifesteal heals you at once: each hit restores the damage it actually dealt times your lifesteal, so a 100 damage hit with 1% lifesteal heals 1. It can't heal past max HP (Bloodgorged lets it go 25% over). Vampirism and Blood Magic give it.

**Armor**

Armor scales every hit down: a hit deals 100 / (100 + armor) of its damage, so 50 armor takes a third off and 100 armor halves it. Each point is worth a little less than the one before, so armor never makes you immune. Percent damage reduction (Celestial Cloak, Aegis, Titanium Bioskeleton and so on) applies on top. The Brawler starts with 40 armor, the Warrior with 50 and the Dwarf with 30; the ranged classes (Wizard, Gunslinger, Ranger, Golemancer and Priest) start with 25. The Warding boon gives about 12 armor.

Monsters have armor too, which scales your hits on them the same way (Final Smash ignores it). Each kind has a range. Armor stays the same all through a world and steps up with each new one, from the bottom of the range in the forest to the top in the steel arena: grunts, shooters, bats, mummies and worms 0 to 20; tanks, vampires, Sludges and mages 25 to 50; the mini boss (the Stalker) 60 to 100; bosses 100 to 150. To make up for it, each monster's health is scaled down by the share of a hit that gets through the middle of its range (weak x0.91, strong x0.73, mini boss x0.56, boss x0.44), so it takes as much to kill as before when its armor is mid-range: a little less in the early worlds, more in the later ones. The ranges are `C.ENEMY_ARMOR` in `constants.lua`.

**Enemies**

- **Shooters** (purple, from round 3) keep their distance and fire slow shots you can dodge. Each new map adds a bullet to every volley, fanned out: 2 from round 7, 3 from 12, 4 from 17 and 5 from 22.
- **Tanks** (large and red, from round 3) are slow, very tough and hit twice as hard. They call in grunts and throw boulders: move out of the red circle before it lands.
- **Vampires** (caped, from round 13) keep their distance and summon swarms of very fast bats. The bats circle you, dive together, then circle again. A hit from a bat or vampire leeches you for 6 seconds, restarting on each new bite: all health you lose, from anything, goes to the vampire, even above its starting health. Killing the vampire ends the leech and its bats.

Monsters don't hurt you just by touching you (bats do). One in reach stops, raises its arm and brings it down a quarter of a second later, which is when you are hit: step or dash away before then and it misses. A stun cancels the wind-up. Shooters glow before firing, tanks and bosses raise a rock before throwing, bosses show a closing ring before a volley, and bats flash red before they dive.

**Dashing.** A dash leaves a quick whoosh of air behind your hero, with a few faint wisps of air peeling off both sides.

**Hits.** A monster that is hit flashes white, then red, and sparks fly out of the far side from the blow, whatever struck it. The Warrior's swings, the Dwarf's hammer and the Brawler's punches send monsters sliding back (tanks and bosses stand firm). When you are hit you are knocked back too, and the screen shakes; it also shakes as the Warrior's swings and skills, the Brawler's blows or the Dwarf's hammer connect (a sweep also throws him back a little) and when a tank or boss falls. The Ranger's arrows shake it as they strike too (harder the more the shot was charged), as do the Dwarf's skills. The last strike of the Warrior's combo bursts out of the far side of whatever it hits, with a roll of smoke. A monster that dies is thrown far back from the last blow, falls flat and then explodes.

**Monster levels**

Each map has only its own level of monster, and each boss opens the way to the next map, which brings a tougher one. The forest lasts six rounds and every map after it five. All enemy types except bats can have a level, shown by a pulsing glow. A vampire's level isn't passed on to its bats, so their hits never poison, burn, shock or freeze. From round 27 the steel arena mixes the shock, poison, burn and freeze levels in equal shares.

**Sludges** join from round 12, the first poison round, and **Dark Mages** from round 15. The first four poison rounds are set: round 12 has at least 1 Sludge and no vampires, round 13 at least 1 Sludge and at most 1 vampire, round 14 at least 2 vampires, and round 15 at least 1 Dark Mage.

- A Dark Mage comes in one version, with no level. It holds its range and every 2.5 s heals the most hurt monster on screen by 20% of its max health (3% for a boss), never another Dark Mage. Once only Dark Mages are left, it shoots every 2 s.
- A Mecha Mage joins from round 17, in one version with no level. Monsters within 130 pixels of it deal 30% more damage and take 40% less (a boss takes 20% less). Mecha Mages do not strengthen each other, two auras do not add up, and a stun switches the aura off. Once only mages are left, it shoots every 2 s.
- A Sludge is acid (poison), fire or ice, matching the map: acid in rounds 12-16, fire in 17-21, ice in 22-26, and any of the three from round 27. It crawls after you, hurts to touch, leaves puddles behind it, spits a blob at you every 3.5 s when within 350 pixels (the landing spot is marked) and bursts into a wide pool when it dies. Puddles and pools last 5 s, apply their effect while you stand in them, and can be dashed across.

Grunts, shooters, tanks and bosses look different at each level: Sentry Drone and Siege Mech (level 1), Chrome Trooper and The Overlord (shock), Scrap Ghoul and Iron Demon (poison), Furnace Imp and Magma Colossus (burn), Cryo Sentinel and Frost Warden (freeze). Shooters and tanks wear the grunt's design in purple and red.

| Level | Rounds | Glow | Effect when it hits you |
| --- | --- | --- | --- |
| 1 | 1-5 | none | none |
| 2 | 6-10, 26 on | yellow | Shock: deal 50% less damage for 4 seconds. These enemies are also noticeably faster |
| 3 | 11-15, 26 on | green | Poison: lose 3% of max HP a second for 4 seconds, and you take 25% increased damage from hits |
| 4 | 16-20, 26 on | red | Burn: lose 4% of max HP a second for 3 seconds, you take 25% increased damage from hits, and you deal 25% less damage |
| 5 | 21 on | ice blue | Freeze: you can't move, dash, attack or cast for 1 second, then crawl at move speed 5 for 5 seconds |

Each poison, burn or shock hit adds its time again, up to 10 seconds, but the effects never get stronger. The extra damage you take doesn't add up either: being poisoned, burning or both gives 25% increased damage taken from hits.

Poison and burn damage ignores armor (percent damage reduction still applies). After a freeze you can't be frozen again for a short while. Effects clear when a new round starts. A boss has the highest level of its round.

**Maps**

The arena changes with the monster level, and from round 27 the fight moves to a steel arena.

| Rounds | Map | Hazard |
| --- | --- | --- |
| 1-5 | Forest | See below: rivers, hills, walls and vines |
| 6-10 | Desert | Quicksand: you move at half speed |
| 11-15 | Wasteland | Poison pools: poison you |
| 16-20 | Volcano | Lava: burns you |
| 21-25 | Ice Land | Ice sheets: you slide |
| 26 on | Steel Arena | Shock plates: off for 4 seconds, flash a warning for 1, then shock you for 1.5 |

**The forest** is grown afresh for every run. Rounds 1-6 each have their own area, joined into one long land that the camera follows you across: clearings, crescents, gorges, bends and twin glades, walled in by raised, rocky ledges with trees on top. When you have cleared a round and taken your reward, the vine gate ahead opens. Walk through it and the next round starts; the gate shuts behind you, and your partner comes along. The fourth area is the Poacher's Crossing, a thorn-ringed lake laid out the same every run, where the **Iron Archer**, a machine copy of the Ranger, holds the Ranger caged on its island. After a short scene it shoots bolts (reloading after every third), charges a piercing shot along a red line, rains arrows on a red circle, and leaps to crossbow perches, dropping snares that root you; break a perch or a snare by attacking it. The boss waits in the sixth area. Red arrows at the edge point to monsters out of view.

- **Walls and trees** stop heroes, monsters and shots. You can walk behind or in front of trees, which turn see-through while they hide someone.
- **Rivers** run through two or three areas. Wading halves your speed; a bridge crosses at full speed. Shots and bats pass over water, and monsters prefer a bridge when it is worth the walk.
- **Hills** are climbed by their stairs. Walkers cannot cross a cliff; bats fly over. Shots and beams fired from up top go down over the edge, but from below they hit the cliff face. Melee only reaches your own level (stairs reach both), and blasts aimed with the cursor land on either.
- **Vine thickets** block the way until each piece is struck twice by shots, swings or blasts (once, for a hero with 10 or more attack or magic power). Every blow cuts a little wider than it hits. They grow back each round.
- A wind rolls across the land, swaying tree crowns, grass, reeds and flowers.

The same run seed always grows the same land, so replays and online play match. The land is made in `generate.lua` from hand-made pieces in `pieces.lua`, which you can edit or add to. `forest.lua` builds and draws it, collisions are in `collide.lua`, pathfinding in `nav.lua` and the camera in `world.lua`.

Portals appear only when the map changes. Once you have chosen your rewards after the last round on a map, a portal opens in the arena and you have to walk into it. A screen then shows the new map and a warning about its hazard, and waits for **Enter**, **Space** or a click. Otherwise the next round starts straight away.

**Desert monsters** (rounds 7-11 only, including the round 11 boss's escorts)

- **Sand worms** travel underground as a mound of sand, where nothing can hit them. The ground cracks and a red circle shows where one is about to come up. It strikes as it bursts out, stays put for 2.5 seconds, when you can kill it, then digs down again. It leaves a hole that halves your speed, like quicksand, for 10 seconds.
- **Mummies** run at you. One that gets close lights a 1.5 second fuse and keeps coming, pulsing red faster and faster, then explodes for five times a grunt's damage. Kill it while it is pulsing and it drops and explodes where it fell 1.2 seconds later. Killed before that, it just dies.

Hazards affect only you, and a dash crosses them safely. Poison, lava and live plates apply their effect as you step on and again every second, building up their time like monster hits. Hazards do nothing in a round's first 1.5 seconds. Cacti, trees, rocks and pillars are scenery you can walk through.

Each run starts in the castle's great hall, where all eight characters stand: **Wizard** (wand, magic damage), **Gunslinger** (gun, physical damage), **Brawler** (fists, physical damage, 190 HP), **Warrior** (sword, physical damage, 220 HP), **Ranger** (bow, physical damage), **Golemancer** (focus, magic damage), **Priest** (scepter, magic damage, 160 HP) and **Dwarf** (giant hammer, physical damage, 200 HP). Walk with **WASD** or the arrows (**Space** dashes toward the cursor, here and in the two rooms beyond), stand by one and press **Enter** to read about it, change its skin and confirm. **Masteries** (or **Tab**) in that popup shows the character's whole mastery tree; hover over a mastery to read what it does and what it needs first. A short scene then summons it onto the battlefield; **Enter** or a click skips it. **Back** or **Escape** returns to the main menu. Walk out of the doorway on the left to the **Hall of Glory**, where clicking the golden statue (or pressing **Enter** in front of it) shows your Accomplishments; walk back through the doorway or press **Escape** to return. From the Hall of Glory, walk down the stairs at the foot of the carpet to the **Hall of the Fallen**: its altar opens a record of every monster, greyed out until you have met it. Pick one to see how many you have seen and killed, how often it has ended a run, and its bronze, silver and gold medals (10, 100 and 500 kills; 1, 5 and 25 for bosses). Each monster's card also says what it does and tells a little of its story (the text is in lore.lua). Dev-tool runs aren't recorded. The opening story plays before the hall only the first time. To see the story again, choose **Replay story** on the main menu.

**Rage** (Warrior)

Every Warrior has it from the start. Each hit dealt or taken, including poison and burn damage, adds 1 point to the meter, up to 30. The meter carries over between rounds. Press **Shift** when it is full to rage for 7 seconds while the meter drains:

- 50% increased move speed
- 50% increased attack speed
- can't drop below 1 health
- 100% increased damage

When Rage ends, the Warrior restores 1% of max health for each monster killed during it.

Flame erupts around the Warrior, whose eyes glow red, and fire surrounds them until it ends. Afterwards the Warrior is exhausted for 5 seconds and the meter can't fill. A round that ends during Rage empties the meter, with no wait.

**Final Smash** (Brawler)

Every Brawler has it from the start. Dealing and taking damage fills a meter, which carries over between rounds; when it is full, **hold Shift** for 0.5 seconds. While you hold, the Brawler winds up: rooted and unhurtable, with the aim following your cursor. Let go early to call it off and keep the meter (you can try again a second later). Otherwise the punch lands with a huge explosion, hitting a narrow cone (35 degrees wide, 250 long). It kills every monster in it except bosses, which lose 35% of their max health, and wipes out enemy shots there. You can't be hurt for half a second afterwards.

## Dev tools

For play-testing, start the game with `--dev`:

```sh
/Applications/love.app/Contents/MacOS/love . --dev
```

The main menu then has a **Dev tools** button: choose a class, round, what to spawn (a normal wave, grunts, shooters, tanks or the boss), monster level, count, god mode and automatic upgrades. A normal wave carries on like a real run; a chosen monster comes back each time you clear it.

| Key during a fight | Does |
| --- | --- |
| [ and ] | previous / next round |
| T | cycle the monster type |
| Y | cycle the monster level |
| V | spawn one of that monster |
| X | clear all enemies and shots (the round waits until you spawn again or change round) |
| G | god mode |
| U | one random upgrade and skill |
| B | fill the Final Smash meter (Brawler) |

While running with `--dev`, nothing counts toward Accomplishments and the story is not marked as seen.

## Music

A short chime plays when a reward menu opens. You also grunt when you take damage. Sword swings, fireballs, hits on enemies and enemy deaths have their own sounds. M mutes these too, and the sound effects volume in Options sets how loud they are.

An enemy's body pulses red when you hit it, and it bursts apart when it dies.

The main menu and its screens, the opening story and the class choice play "Last Journey" by crocdent (CC0). Combat rounds play "16-bit - Battle Theme I" by HydroGene (CC0). See `music/CREDITS.md`. Your volume setting is remembered.
