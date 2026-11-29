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

## Run the game

Run one of these from inside the project folder (the one containing `main.lua`).

**macOS**

```sh
/Applications/love.app/Contents/MacOS/love .
```

**Windows** (adjust the path if you installed LÖVE elsewhere)

```bat
"C:\Program Files\LOVE\love.exe" .
```

You can also drag the project folder onto `love.exe`.

**Linux**

```sh
love .
```

## How to play

The main menu has **Start**, **Tutorial**, **Accomplishments**, **Skins**, **Replay story** (once you have seen the story) and **Quit**. Choose with **W** / **S** or the mouse, and confirm with **Enter**, **Space** or a click. **T** also opens the tutorial.

Going to the main menu from the pause screen keeps your run: the menu then offers **Resume** and **New game**. The run is held only while the game is open; quitting, or starting a new run, discards it.

**Skins** changes how each class looks, with a tab per class:

- **Wizard:** Original, Ember Mage, Frost Sage, Necromancer
- **Cybernetic:** Original, Visor, Half Machine, Neon Hood
- **Warrior:** Original, Black Knight, Viking, Paladin
- **Brawler:** Original, Endoskeleton, Boxer, Luchador

Click a tab and a skin, or use **W** / **S** to change class and **A** / **D** then **Enter** to choose; **Escape** goes back. Each class remembers its own skin, and skins change nothing but the look. Your class decides your look for the whole run, whichever list your skills come from.

**Accomplishments** shows your total kills and rounds cleared across all runs, and your best single run for each. These are saved between launches.

| Action | Control |
| --- | --- |
| Move | WASD or arrow keys |
| Aim | Mouse (attacks fire automatically toward the cursor) |
| Dash | Space (toward the cursor) |
| Cast active skills 1 and 2 | Left and right click, or 1 and 2 |
| Cast active skills 3, 4 and 5 | Q, R and F, or 3, 4 and 5 |
| Pause and view stats and skill tree | Escape or E |
| Switch pause screens | Tab, Left / Right, A / D, or click the tabs |
| Resume, restart or go to the main menu while paused | Click the button, or W / S then Enter |
| Mute music | M |
| Music volume down / up | - and = |
| Continue dialogue / confirm a choice | Space, Enter or left click |
| Pick a class or reward tile | Click it, or A / D then Enter or Space |
| Move the selection in menus | W (up) / S (down) |

The game is played in rounds. Defeat every enemy in a wave to clear it, choose an upgrade, and the next round starts right away. There is no automatic healing between rounds: defeated enemies sometimes drop potions that restore 25% of your max health, with rarer blue-glow ones restoring 50% and gold ones 100%. Walk over a potion to drink it before it disappears: it lasts 15 seconds and blinks when nearly gone. Rounds are endless and get harder. Every 5th round is a **boss round**: a giant cyborg with a health bar enters with a smaller wave, fires rings and fans of shots, throws three boulders at once and calls in grunts. Killing the boss ends the round, even with other enemies still standing, and after the first four boss rounds you also choose a class mastery or a new active skill (the Warrior has no masteries yet). The game ends when your health reaches 0; press **Enter** to start a new run or **Escape** to go to the main menu.

Boons, relics, skills and augments are offered as tiles. A light blue shimmer marks a rare boon or medium relic, and a gold one with sparkles marks a doubled boon or large relic.

**Skills**

Every new run begins by choosing a starting skill. After that, each of the first four boss rounds offers four choices: class masteries and new active skills. Each class learns only from its own list. Active skills take the cast buttons in the order you learn them, up to five. Every ability, including the dash, is ready again at the start of each round.

Only the Wizard uses mana: active skills cost 10, and some passives reserve part of the maximum (10%, or 25% for Mana Siphon). The other classes are limited by cooldowns alone.

### How to read the skill reference

- **P** and **M** are your physical and magic power (both start at 10). "2x M" means twice your magic power, before relics.
- **Cooldown** is the base time in seconds. It is divided by cast speed, or by attack speed where marked **(AS)**, and shortened by cooldown relics.
- **Type:** *Active* is cast by the player, *Passive* is always on. A **mastery** is only offered after boss rounds.
- Distances are in pixels.
- **Where the code is:** names, tags and cooldowns are in `skills.lua` (the source of truth if this page falls behind), class lists and starting stats in `classes.lua`. Effects are in `main.lua` (Wizard and most Gunslinger skills), `cyber.lua`, `warrior.lua` and `brawler.lua`.

### Basic attacks (automatic, toward the cursor)

| Class | Attack |
| --- | --- |
| Wizard | A fireball every 0.5 s (AS), 1x M |
| Gunslinger | A bullet every 0.5 s (AS), 1x P |
| Brawler | A punch every 0.25 s (AS), 0.9x P, reach 50, 80° arc. Every third punch does double damage and knocks back. The dash hits everything it passes for 2x P, and you can't be hit while charging |
| Warrior | A swing every 0.7 s (AS), 2.5x P, reach 80, 120° arc, with knockback |

Tanks and bosses are never knocked back.

### Wizard (150 HP, 100 mana)

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Giant Fireball | Active | 5 | A large fireball (2x M) that pierces enemies and travels to the aimed point, where it bursts into 8 fireballs |
| Frostbite Staff | Active | 2.5 | A 60° cone of 7 icicles (1.5x M each) that slow by 30% for 2 s |
| Spreading Plague | Active | 6 | Poisons the 5 closest enemies. Each takes 0.3x M plus 0.3x P every second; the poison jumps to another enemy when its host dies |
| Arcane Orbit | Passive | - | 3 orbs circle you (radius 120), 2x M on touch, at most every 0.5 s per enemy. Spin speed follows cast speed |
| Immolate | Passive | - | +25 max HP. Burns nearby enemies every second for 0.5x M plus 10% of your max HP. Radius grows with max HP, from 80 up to 260 |
| Celestial Cloak | Mastery | 10 | Forms by itself: 50% damage reduction and 1.5x M per second within 90. Fades 1 s after you are hit, then recharges |
| Portal Jump | Mastery | dash | The dash becomes a teleport (up to 150) that blasts radius 100 for 1.5x M, then gives 20% damage reduction for 1 s. Dash cooldown is divided by cast speed |
| Mana Siphon | Mastery | - | +100% cast speed, +50 max mana, +5 mana regen. Each later reward you choose (not relics) adds 1 magic power |
| Soul Siphon | Mastery | - | No health regeneration, +25% damage. Each kill heals 3 and adds 1.5 magic power for 10 s |

### Gunslinger (150 HP)

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Orbital Strike | Active | 12 (AS) | 3 strikes on random spots after 1 s, radius 75, 3x P. One extra strike per 100% attack speed above normal |
| Piercing Round | Active | 2.5 (AS) | 3 short-range rounds (150) in a 20° spread, 0.5x P each, piercing |
| Rocket Barrage | Active | 6.5 (AS) | 3 rockets toward the cursor that explode (radius 55) for 2x P |
| Auto Turret | Active | 11 (AS) | A turret where you stand that shoots the nearest enemy every 0.4 s for 6 s, 0.8x P |
| EMP Blast | Active | 9.5 (AS) | Radius 140: 1.5x P, stuns for 1.5 s (bosses half) and destroys enemy shots |
| Rail Laser | Active | 7 (AS) | A beam to the screen edge, 4x P to everything in line |
| Pulse Cannon | Passive | - | 25% less damage. Bullets split into 2 fireballs on hit |
| Rapid-fire Boots | Mastery | dash | Dash cooldown is divided by attack speed; each dash fires 2 bullets at the closest enemy |
| Ricochet | Mastery | - | Bullets bounce to up to 2 more enemies at half damage |
| Reinforced Bullets | Mastery | - | +15 armor, and armor counts as physical power |
| Titanium Bioskeleton | Mastery | - | +30% damage reduction, +50 max HP, and 10 physical power for every skill you have when you take it, counting this one but not your starting skill |
| Overclocked Servos | Mastery | - | +100% attack speed and +100% move speed |

### Brawler (190 HP, 2 armor, 8% damage reduction)

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Piston Lunge | Active | 5 (AS) | Lunge up to 200 toward the cursor and hit radius 70 for 4x P |
| Seismic Fist | Active | 6.5 (AS) | A 70° shockwave reaching 170: 3x P and a 60% slow for 2.5 s |
| Overdrive | Active | 12 (AS) | 5 s of +60% attack speed; each punch that lands heals 1. Recharges after it ends |
| EMP Blast | Active | 9.5 (AS) | As for the Gunslinger |
| Shockwave Combo | Passive | - | Every third punch also hits radius 80 for 1.5x P |
| Hydraulic Arms | Mastery | - | Punches reach 35% farther and knock back twice as far |
| Reactive Plating | Mastery | - | When hit, bursts radius 90 for 2x P, at most once a second |
| Titanium Bioskeleton | Mastery | - | As for the Gunslinger |
| Overclocked Servos | Mastery | - | As for the Gunslinger |

### Warrior (220 HP, 2 armor, 10% damage reduction)

| Skill | Type | Cooldown | What it does |
| --- | --- | --- | --- |
| Whirlwind | Active | 6.5 (AS) | Spin for 2 s while moving, hitting radius 75 every 0.25 s for 1x P |
| Ground Slam | Active | 8 (AS) | Radius 130: 4x P and a 60% slow for 3 s |
| War Cry | Active | 12 (AS) | 5 s of 30% damage reduction and +30% swing speed |
| Deflect | Passive | - | Swings and Whirlwind destroy enemy shots in their area |
| Whirling Backswing | Passive | - | Every third swing is a full circle |
| Bloodthirst | Passive | - | Heal 2 per kill |
| Juggernaut | Passive | - | +10 armor, and armor counts as physical power |
| Celestial Cloak, Portal Jump | Passive | - | As for the Wizard (offered to the Warrior as ordinary skills) |
| Titanium Bioskeleton, Overclocked Servos | Passive | - | As for the Gunslinger (offered as ordinary skills) |
| Executioner | Mastery | - | Double damage to enemies below 30% health |
| Iron Skin | Mastery | 8 (fixed) | Blocks one hit completely, including its monster effect. Not sped up by attack or cast speed; ready at each new round |
| Last Stand | Mastery | - | Below 35% health: 30% damage reduction and +30% swing speed |
| Cleaving Wave | Mastery | - | Every fourth swing sends a wave 260 long and 70 wide for 2x P |

### Tags and augments

Each skill has tags (projectile, magic, physical, area, cooldown, stat). Relics boost every skill with a matching tag, including the basic attack. The code for augmenting a skill (+1 projectile, size, cooldown, damage or a stronger stat bonus) still exists, but no reward currently offers augments.

Extra Arms is shelved: it is defined in `skills.lua` but not offered.

Boons that raise the other damage type are not offered: a Wizard run sees no physical boons, and the other classes see no magic boons. Relics are not filtered; any relic can drop for any class.

**Relics**

A cleared round has a 35% chance to offer 1 of 3 relics: small (white), medium (blue) or large (gold). A relic boosts every skill with the matching tag, including your basic attack.

**Enemies**

- **Shooters** (purple, from round 3) keep their distance and fire slow shots you can dodge.
- **Tanks** (large and red, from round 6) are slow, very tough and hit twice as hard. They call in grunts and throw boulders: move out of the red circle before it lands.

**Monster levels**

Every 5 rounds a tougher level joins the waves. All enemy types can have a level, shown by a pulsing glow. The newest level starts at a fifth of its first wave and grows to most of it.

| Level | From round | Glow | Effect when it hits you |
| --- | --- | --- | --- |
| 1 | 1 | none | none |
| 2 | 6 | yellow | none, just tougher |
| 3 | 11 | green | Poison: lose 2% of max HP a second for 4 seconds |
| 4 | 16 | red | Burn: lose 2% of max HP a second for 3 seconds, and deal 25% less damage |
| 5 | 21 | ice blue | Freeze: you can't move, dash, attack or cast for 1 second, then move at half speed for 3 seconds |

Poison and burn ignore armor. After a freeze you can't be frozen again for a short while. Effects clear when a new round starts. A boss has the highest level of its round.

Each run starts on the class screen, with a tile each for **Wizard** (wand, magic damage), **Gunslinger** (gun, physical damage), **Brawler** (fists, physical damage, 190 HP) and **Warrior** (sword, physical damage, 220 HP). Click a tile, or use **A** / **D** then **Enter**. The opening story plays before it only the first time. To see the story again, choose **Replay story** on the main menu.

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
| U | one random upgrade and skill or augment |

While running with `--dev`, nothing counts toward Accomplishments and the story is not marked as seen.

## Music

A short chime plays when a reward menu opens. You also grunt when you take damage. Sword swings, fireballs, hits on enemies and enemy deaths have their own sounds. The mute and volume keys control all of these too.

An enemy's body pulses red when you hit it, and it bursts apart when it dies.

The main menu and its screens, the opening story and the class choice play "Last Journey" by crocdent (CC0). Combat rounds play "16-bit - Battle Theme I" by HydroGene (CC0). See `music/CREDITS.md`. Your volume setting is remembered.
