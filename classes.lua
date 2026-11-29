-- What each class starts with. Keys match the `origin` values in scripts/intro.ink.

local Classes = {}

Classes.byId = {
    wizard = {
        id = "wizard",
        weapon = "fireball",
        sprite = "starter",
        skilledSprite = "Wizard",   -- the look once a first skill is learned
        skillGroups = { "Wizard" },
        fillSkillChoices = true,    -- offer 2 skills from the one group
    },
    cyber = {
        id = "cyber",
        weapon = "bullet",
        sprite = "Cybernetic",
        skillGroups = { "Cybernetic" },
        fillSkillChoices = true,
    },
    warrior = {
        id = "warrior",
        weapon = "sword",
        sprite = "Warrior",
        -- "Shared" is the skills from other pools that don't shoot (see skills.lua)
        skillGroups = { "Warrior", "Shared" },
        stats = { maxHp = 220, defense = 2, damageReduction = 0.10, speed = 210 },
        pool = "Cybernetic",        -- every skill raises this pool's multiplier (physical)
        fillSkillChoices = true,    -- offer 2 skills even once one group is used up
        -- upgrade names and flavour text that would otherwise mention a staff or ammunition
        upgradeText = {
            fire_rate = { name = "Quick Hands", text = "Your blade feels lighter." },
            attack_power = { name = "Honed Edge", text = "Your blade bites deeper." },
        },
    },
}

-- Sets a fresh player up as this class
function Classes.apply(player, id)
    local class = Classes.byId[id]
    if not class then return end
    player.class = class
    player.weapon = class.weapon
    player.startWeapon = class.weapon
    player.spriteKey = class.sprite
    for stat, value in pairs(class.stats or {}) do player[stat] = value end
    player.hp = player.maxHp
end

return Classes
