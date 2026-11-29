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
- **Brawler:** Original, Endoskeleton, Boxer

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

Every new run begins by choosing a starting skill, picked at random in the same way as later ones. After that, each of the first four boss rounds offers four choices: class masteries and new active skills. Each class learns only from its own list.

The **Wizard**:

- **Active** (you cast them): Giant Fireball, Frostbite Staff, Spreading Plague.
- **Passive** (always on): Arcane Orbit, Immolate.
- **Masteries** (offered after each of the first 4 bosses): Celestial Cloak, Portal Jump, Mana Siphon, Soul Siphon.

The **Gunslinger** (the Cybernetic):

- **Active:** Orbital Strike, Piercing Round, Rocket Barrage (rockets toward the cursor that explode), Auto Turret (dropped where you stand, shoots for 6 seconds), EMP Blast (damages and stuns around you, and wipes enemy shots), Rail Laser (a beam toward the cursor that pierces everything). You can hold five of the six, one per cast button.
- **Passive:** Pulse Cannon.
- **Masteries:** Rapid-fire Boots, Overclocked Servos, Titanium Bioskeleton, Reinforced Bullets, Ricochet.

Only the Wizard uses mana: active skills cost it and some passives reserve part of it. The other classes are limited by cooldowns alone.

Active skills take the cast buttons in the order you learn them. Every ability, including the dash, is ready again at the start of each round.

The **Brawler** has metal fists instead of a gun. It punches about four times a second at short range, every third punch hits twice as hard and knocks back, and its dash damages everything it passes through (you can't be hit while charging).

- **Active:** Piston Lunge, Seismic Fist, Overdrive, EMP Blast.
- **Passive:** Shockwave Combo.
- **Masteries:** Hydraulic Arms, Reactive Plating, Titanium Bioskeleton, Overclocked Servos.

The **Warrior** never shoots, and learns from its own list instead:

- **Active:** Whirlwind, Ground Slam, War Cry.
- **Passive:** Deflect (swings destroy enemy shots), Whirling Backswing, Bloodthirst, Juggernaut.
- **Borrowed from the other classes:** Celestial Cloak, Portal Jump, Titanium Bioskeleton, Overclocked Servos.

Skills have tags (projectile, magic, physical, area, cooldown, stat) that decide which augments they can get: +1 projectile, bigger size, shorter cooldown, more damage, or a stronger stat bonus.

Upgrades and relics that boost the other damage type are not offered: a Fireball Wand run sees no physical buffs, and a Bullet Blaster or Sword run sees no magic buffs. A Sword run sees no projectile relics.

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
