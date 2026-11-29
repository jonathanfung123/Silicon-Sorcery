-- Classes: chosen at the start of a run. A class sets the starting weapon, the
-- player's look, and any changes to the starting stats.
--
-- weapon: "wand" or "gun". See Classes.weapons for what each one fires.
-- stats:  fields of the player table to overwrite at the start of the run,
--         e.g. { maxHp = 120, speed = 220, attackPower = 12 }. Empty means the
--         default stats from resetGame() are used as they are.
 
local Classes = {}
 
-- What each weapon fires and which damage type it counts as.
-- projectile is a key of Constants.PROJECTILES in main.lua.
Classes.weapons = {
    wand = { projectile = "fireball", damageType = "magic" },
    gun  = { projectile = "bullet",   damageType = "physical" },
}
 
Classes.list = {
    wizard = {
        id = "wizard",
        name = "Wizard",
        weapon = "wand",
        spriteKey = "starter",
        stats = { maxMana = 100, manaRegen = 5 },
    },
    gunslinger = {
        id = "gunslinger",
        name = "Gunslinger",
        weapon = "gun",
        spriteKey = "Cybernetic",
        stats = { maxMana = 80, manaRegen = 3 },
    },
}
 
-- The class used before the player has picked one
Classes.default = "wizard"
 
-- Applies a class to a fresh player. Call it before any skills are learned.
function Classes.apply(player, id)
    local class = Classes.list[id] or Classes.list[Classes.default]
 
    player.class = class.id
    player.weapon = class.weapon
    player.startWeapon = class.weapon     -- stays the same when a skill changes player.weapon
    player.spriteKey = class.spriteKey
 
    for key, value in pairs(class.stats) do
        player[key] = value
    end
    -- keeps a changed max HP from leaving the player under or over full health
    if class.stats.maxHp then player.hp = player.maxHp end
    if class.stats.maxMana then player.mana = player.maxMana end
end
 
return Classes
 