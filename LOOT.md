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
