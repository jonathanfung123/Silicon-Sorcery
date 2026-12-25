# Loot

Step 1 of turning Silicon Sorcery into more of an RPG (see the plan in the conversation
history: loot, crafting, gear and relics, XP levels, an open world, saved characters).

Monsters drop **materials**. They land on the ground where the monster fell, glow in their
rarity's color, and are taken by walking over them (they are drawn in when you are close).
In co-op a pickup goes to every hero, as scrap does. Anything still lying about when the next
round starts is taken at once. The pause screen's **Bag** tab lists every material.

Nothing uses materials yet except slime, which the Wizard spends on spells (`spellbook.lua`).
Crafting is the next step.

| Drops from | Material (rarity) |
| --- | --- |
| Slimes (act 1 grunt, shooter, tank) | Slime (common), Gel Bead (uncommon), Slime Core (rare, kings) |
| Bats | Bat Wing |
| Sand worms | Worm Silk, Chitin Plate (uncommon) |
| Mummies | Linen Wrap, Ancient Coin (rare) |
| Vampires | Fang (uncommon) |
| Machines (grunt, shooter, tank elsewhere) | Iron Scrap, Cog (uncommon) |
| Sludges | Sludge Ooze (uncommon) |
| Dark and mecha mages | Arcane Dust (uncommon) |
| Each boss | its trophy, always (epic) |

Monsters a tank calls up drop nothing. The chances are in `loot.lua`, which holds the whole
system; `bag.lua` draws the tab. Drops are rolled in the kill with `math.random`, and ground
items move and are taken by where the heroes stand, so replays and online play agree. The
counts are part of the state check partners compare.

## Gear

Each hero has eight gear slots: a weapon, a trinket (in the other hand), a helmet, a chest piece,
leggings, boots and two rings, and a pack of
16 for what they carry. Both are on the pause screen's **Inventory** tab. Drag an item onto its
slot to equip it (what was there goes into the pack in its place), drag a worn one into the pack
to take it off (dropped on a packed item of the same kind, the two swap), or drag within the
pack to rearrange it. A click without dragging picks an item up, and the next click puts it
down. Hover an item for its affixes. A hero starts with their class's basic weapon (the Wizard's Apprentice's Wand,
the Warrior's Iron Sword, and so on), which has no affixes, and nothing else. A weapon can only
be wielded by its class. `gear.lua` holds the system; `inventory.lua` draws the tab.

**Tiers** set an item's frame color and how many affixes it rolls:

| Tier | Frame | Affixes |
| --- | --- | --- |
| Normal | grey | 1 |
| Uncommon | green | 2 |
| Rare | blue | 3 |
| Epic | purple | 4 |
| Legendary | orange | its own powers (none drop yet) |

An item never rolls the same affix twice, so one whose kind has fewer affixes than its tier
gets them all.

**Affixes** each kind can roll (`Gear.BASES`, `Gear.AFFIXES`):

| Kind | Affixes |
| --- | --- |
| Wand (the only weapon that drops) | +3-5 Magic Power, +5-10% Cast Speed, 20-25% increased Spell Damage, +3-5% Critical Strike Chance, +5-8% Critical Strike Damage, and one of 20-25% increased Lightning / Ground / Air / Water / Fire / Ice Damage |
| Helmet, chest, leggings | +10-15 Maximum Life, +10-15 Armor, +5-8 Maximum Life and +5-8 Armor (a hybrid, each rolled on its own), 50-55% increased Armor, +5-8 Armor and 25-28% increased Armor (a hybrid), +1-2 Life Regen per second |
| Boots | the same, and +5-10% Movement Speed |
| Trinket (no base armor) | +10-15 Maximum Life, the Life and Armor hybrid, +1-2 Life Regen per second, +5-10% Movement Speed |
| Ring | +5-7 Maximum Life, one of +1-4 Magic Power / Physical Power, +3-5% Cast Speed, +3-5% Attack Speed, 5-10% increased Spell Damage, +1-3% Critical Strike Chance, +3-5% Critical Strike Damage, one of 5-7% increased Lightning / Ground / Air / Water / Fire / Ice / Physical Damage |

A ring goes in either ring slot: double-clicked it fills the empty one (or the first, if both
are full), and a worn ring dragged onto the other ring slot moves there, swapping if it is
taken.

Equipped affixes are added to the hero's stats (`Gear.refresh`); more max life raises the cap
without healing.

**Armor is local.** Every helmet, chest, pair of leggings and boots has a base armor of 5. Its
flat armor affixes add to that, its increased armor multiplies the total (rounded down), and
the result is the armor it gives the hero, shown on the item as "Armor: N". So boots with +15
Armor, the hybrid's +8 and 55% increased give (5 + 15 + 8) x 1.55 = 43.

**Drops** (`Gear.dropsFor`, `Gear.chestDrops`), only in the forest (act 1) so far: each monster
has an 8% chance of a normal item and 1.5% of an uncommon one. The king slime always leaves a
normal item, and every chest holds one; each also has a 12% chance of an uncommon item besides.
Gear lies on the ground in a square framed in its tier's color. Walking over it puts a copy in
every hero's pack; a hero whose pack is full goes without, and if every pack is full it stays
on the ground. Equipping and taking off are noted with the controls (as `gear` events), so
replays and online play see them.
