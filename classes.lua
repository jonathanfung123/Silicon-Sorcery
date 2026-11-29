-- What each class starts with. Keys match the `origin` values in scripts/intro.ink.
--
-- weapon:    "wand", "gun", "sword" or "fists" (see Classes.weapons)
-- stats:     fields of the player table to overwrite at the start of the run
-- masteries: skill ids only this class can activate, one at a time at the mastery rounds
 
local Classes = {}
 
-- What each weapon fires and which damage type it counts as.
-- projectile is a key of C.PROJECTILES; the sword doesn't shoot.
Classes.weapons = {
    wand  = { projectile = "fireball", damageType = "magic" },
    gun   = { projectile = "bullet",   damageType = "physical" },
    sword = { damageType = "physical" },
    fists = { damageType = "physical" },
}
 
Classes.byId = {
    wizard = {
        id = "wizard",
        name = "Wizard",
        weapon = "wand",
        sprite = "starter",
        skilledSprite = "Wizard",   -- the look once a first skill is learned
        usesMana = true,            -- the only class whose skills cost or reserve mana
        skillGroups = { "Wizard" },
        fillSkillChoices = true,    -- offer 2 skills from the one group
        stats = { maxMana = 100, manaRegen = 5 },
        masteries = { "celestial_cloak", "portal_jump", "mana_siphon", "soul_siphon" },
    },
    cyber = {
        id = "cyber",
        name = "Gunslinger",
        weapon = "gun",
        sprite = "Cybernetic",
        skillGroups = { "Cybernetic" },
        fillSkillChoices = true,    -- offer 2 skills from the one group
        stats = { maxMana = 80, manaRegen = 3 },
        masteries = { "rapid_boots", "overclocked_servos", "titanium_bio", "reinforced_bullets", "ricochet" },
    },
    brawler = {
        id = "brawler",
        name = "Brawler",
        weapon = "fists",
        sprite = "Brawler",
        skillGroups = { "Brawler" },
        masteries = { "hydraulic_arms", "reactive_plating", "titanium_bio", "overclocked_servos" },
        stats = { maxHp = 190, defense = 2, damageReduction = 0.08, speed = 215,
                  maxMana = 80, manaRegen = 4 },
        pool = "Cybernetic",        -- every skill raises this pool's multiplier (physical)
        fillSkillChoices = true,
        upgradeText = {
            fire_rate = { name = "Quick Hands", text = "Your fists blur." },
            attack_power = { name = "Iron Knuckles", text = "Your blows land harder." },
        },
    },
    warrior = {
        id = "warrior",
        name = "Warrior",
        weapon = "sword",
        masteries = { "executioner", "iron_skin", "last_stand", "cleaving_wave" },
        sprite = "Warrior",
        -- "Shared" is the skills from other pools that don't shoot (see skills.lua)
        skillGroups = { "Warrior", "Shared" },
        stats = { maxHp = 220, defense = 2, damageReduction = 0.10, speed = 210,
                  maxMana = 80, manaRegen = 4 },   -- the mana numbers are placeholders
        pool = "Cybernetic",        -- every skill raises this pool's multiplier (physical)
        fillSkillChoices = true,    -- offer 2 skills even once one group is used up
        -- upgrade names and flavour text that would otherwise mention a staff or ammunition
        upgradeText = {
            fire_rate = { name = "Quick Hands", text = "Your blade feels lighter." },
            attack_power = { name = "Honed Edge", text = "Your blade bites deeper." },
        },
    },
}
 
-- Other names the intro script or other code may use for a class
local ALIASES = { gunslinger = "cyber", cybernetic = "cyber" }
 
-- The class for an id, whatever its capitals or alias
function Classes.get(id)
    id = tostring(id):lower()
    return Classes.byId[ALIASES[id] or id]
end
 
-- Sets a fresh player up as this class
function Classes.apply(player, id)
    local class = Classes.get(id)
    if not class then return end
    player.class = class
    player.weapon = class.weapon
    player.startWeapon = class.weapon
    player.spriteKey = class.sprite
    for stat, value in pairs(class.stats or {}) do player[stat] = value end
    player.hp = player.maxHp
    player.mana = player.maxMana
end
 
return Classes
 