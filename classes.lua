-- What each class starts with. Keys match the `origin` values in scripts/intro.ink.
--
-- weapon:    "wand", "gun", "bow", "sword", "fists", "focus", "scepter" or "hammer" (see Classes.weapons)
-- stats:     fields of the player table to overwrite at the start of the run
-- masteries: skill ids only this class can activate, one at a time at the mastery rounds.
--            The order sets where each branch sits on the mastery tree.
-- masteryParents: mastery id -> the mastery that must be taken first, or a list of masteries
--            of which any one will do. Masteries without
--            one branch straight from the tree's start node.
-- fixedAttackSpeed: attack speed upgrades and relics are never offered
 
local Classes = {}
 
-- What each weapon fires and which damage type it counts as.
-- projectile is a key of C.PROJECTILES; the sword doesn't shoot.
Classes.weapons = {
    wand  = { projectile = "wizard_orb", damageType = "magic" },
    gun   = { projectile = "bullet",   damageType = "physical" },
    bow   = { projectile = "arrow",    damageType = "physical" },
    sword = { damageType = "physical" },
    fists = { damageType = "physical" },
    focus = { projectile = "orb",      damageType = "magic" },
    scepter = { damageType = "magic" },     -- a beam, not a projectile (see priest.lua)
    hammer = { damageType = "physical" },   -- sweeps and a leaping smash (see dwarf.lua)
    shield = { damageType = "physical" },   -- bashes, and blocks while held up (see guardian.lua)
}
 
Classes.byId = {
    wizard = {
        id = "wizard",
        name = "Wizard",
        weapon = "wand",
        sprite = "starter",
        skilledSprite = "Wizard",   -- the look once a first skill is learned
        usesMana = true,            -- the only class whose skills cost mana
        skillGroups = { "Wizard" },
        fillSkillChoices = true,    -- offer 2 skills from the one group
        stats = { maxMana = 100, manaRegen = 5, defense = 25 },     -- ranged classes start with 25 armor
        masteries = { "mana_siphon", "archmage", "soul_siphon", "blood_magic", "tranquility",
                      "mana_barrier", "backlash", "meteor", "cluster_bomb",
                      "tranquil_draw", "unstable_rift" },
        masteryParents = { archmage = "mana_siphon", blood_magic = "soul_siphon",
                           mana_barrier = "tranquility", backlash = "tranquility" },
        -- each pair is a fork: taking one closes the other
        masteryExclusive = { mana_barrier = "backlash", backlash = "mana_barrier",
                             blood_magic = "archmage", archmage = "blood_magic",
                             meteor = "cluster_bomb", cluster_bomb = "meteor" },
        -- these upgrade an active skill, and only show on the tree (under that skill)
        -- once it is learned
        masteryRequires = { meteor = "giant_fireball", cluster_bomb = "giant_fireball",
                            tranquil_draw = "serenity_siphon", unstable_rift = "portal_jump" },
        skillBranches = true,
    },
    cyber = {
        id = "cyber",
        name = "Gunslinger",
        weapon = "gun",
        sprite = "Cybernetic",
        skillGroups = { "Cybernetic" },
        fillSkillChoices = true,    -- offer 2 skills from the one group
        stats = { defense = 25 },
        masteries = { "ricochet", "marksman", "smoke_bomb",
                      "gunsmith", "machine_gun", "siege_launcher", "turret_upgrade", "grenade_turret" },
        masteryParents = { machine_gun = "gunsmith", siege_launcher = "gunsmith",
                           grenade_turret = "turret_upgrade" },
        -- the turret path only opens once the Auto Turret skill is learned
        masteryRequires = { turret_upgrade = "auto_turret" },
        -- the gun fork: taking one of these closes the other
        masteryExclusive = { machine_gun = "siege_launcher", siege_launcher = "machine_gun" },
    },
    brawler = {
        id = "brawler",
        name = "Brawler",
        weapon = "fists",
        sprite = "Brawler",
        skillGroups = { "Brawler" },
        masteries = { "hydraulic_arms", "overclocked_servos", "reactive_plating", "titanium_bio", "armor_breaker", "haymaker" },
        masteryParents = { overclocked_servos = "hydraulic_arms", titanium_bio = "reactive_plating",
                           haymaker = "armor_breaker" },
        -- armor: hits deal 100 / (100 + armor) of their damage, so 40 armor takes about 71%
        stats = { maxHp = 190, defense = 40, speed = 215 },
        pool = "Cybernetic",        -- every skill raises this pool's multiplier (physical)
        fillSkillChoices = true,
        upgradeText = {
            fire_rate = { name = "Quick Hands", text = "Your fists blur." },
            attack_power = { name = "Iron Knuckles", text = "Your blows land harder." },
        },
    },
    ranger = {
        id = "ranger",
        name = "Ranger",
        weapon = "bow",
        sprite = "Ranger",
        skillGroups = { "Ranger" },
        fillSkillChoices = true,
        masteries = { "multi_shot", "precision", "chain_arrow", "lucky_volley", "steel_tipped_arrows", "master_trapper" },
        -- a list means any one of them opens the node; the first is the branch it is drawn on
        masteryParents = { lucky_volley = { "precision", "multi_shot", "chain_arrow" } },
        -- an arrow, drawn pointing up and turned to point up and to the left: Lucky Volley
        -- at the tip, the three that open it across the head, the start on the shaft, and
        -- Steel-tipped Arrows and Master Trapper as the fletching (see masterytree.lua)
        masteryLayout = { scale = 120, rotate = 45,
                          lucky_volley = { 0, -1.45 },
                          multi_shot = { -0.9, -0.5 }, precision = { 0, -0.5 }, chain_arrow = { 0.9, -0.5 },
                          start = { 0, 0.35 },
                          steel_tipped_arrows = { -0.55, 1.0 }, master_trapper = { 0.55, 1.0 } },
        stats = { speed = 215, critChance = 0.05, defense = 25 },
        pool = "Cybernetic",        -- every skill raises this pool's multiplier (physical)
        upgradeText = {
            fire_rate = { name = "Quick Draw", text = "Your bowstring sings." },
            attack_power = { name = "Broadheads", text = "Your arrows bite deeper." },
        },
    },
    golemancer = {
        id = "golemancer",
        name = "Golemancer",
        weapon = "focus",
        sprite = "Golemancer",
        skillGroups = { "Golemancer" },
        fillSkillChoices = true,
        stats = { defense = 25 },
        -- each mastery also offers another golem (see skillEffects in main.lua)
        masteries = { "elementalist", "rock_solid", "volatile_golems", "empowered_cores", "splintering" },
    },
    warrior = {
        id = "warrior",
        name = "Warrior",
        weapon = "sword",
        masteries = { "cleaving_wave", "executioner", "last_stand", "berserk", "undying_rage", "vampirism", "bloodgorged", "carnage" },
        masteryParents = { executioner = "cleaving_wave", last_stand = "carnage", undying_rage = "berserk",
                           bloodgorged = "vampirism" },
        sprite = "Warrior",
        skillGroups = { "Warrior" },
        stats = { maxHp = 220, defense = 50, speed = 210 },     -- 50 armor: hits deal 67%
        pool = "Cybernetic",        -- every skill raises this pool's multiplier (physical)
        fillSkillChoices = true,    -- offer 2 skills even once one group is used up
        -- upgrade names and flavour text that would otherwise mention a staff or ammunition
        upgradeText = {
            fire_rate = { name = "Quick Hands", text = "Your blade feels lighter." },
            attack_power = { name = "Honed Edge", text = "Your blade bites deeper." },
        },
    },
    priest = {
        id = "priest",
        name = "Priest",
        weapon = "scepter",
        sprite = "Priest",
        skillGroups = { "Priest" },
        fillSkillChoices = true,
        stats = { maxHp = 160, defense = 25 },
        -- the three auras open the tree; the last two need any one of them
        masteries = { "divinity", "transcendence", "sanctity", "repentance", "pious", "demon_form" },
        masteryParents = { repentance = { "divinity", "transcendence", "sanctity" },
                           pious = { "divinity", "transcendence", "sanctity" },
                           demon_form = { "pious", "repentance" } },
        -- an upside-down regular pentagon: the start at the bottom point, Divinity and
        -- Transcendence on the side points with Sanctity between them, Pious and Repentance
        -- on the top two with Demon Form between them (see masterytree.lua)
        masteryLayout = { scale = 150,
                          start = { 0, 1 },
                          divinity = { -0.951, 0.309 }, sanctity = { 0, 0.309 }, transcendence = { 0.951, 0.309 },
                          pious = { -0.588, -0.809 }, repentance = { 0.588, -0.809 },
                          demon_form = { 0, -0.809 } },
        upgradeText = {
            fire_rate = { name = "Swift Prayer", text = "Your scepter's light pulses faster." },
        },
    },
    dwarf = {
        id = "dwarf",
        name = "Dwarf",
        weapon = "hammer",
        sprite = "Dwarf",
        skillGroups = { "Dwarf" },
        fillSkillChoices = true,
        fixedAttackSpeed = true,    -- the hammer never speeds up
        stats = { maxHp = 200, defense = 30, speed = 170 },
        pool = "Cybernetic",        -- every skill raises this pool's multiplier (physical)
        masteries = { "big_heart", "aftershock", "stoneblood" },
        upgradeText = {
            attack_power = { name = "Heavier Head", text = "Your hammer lands like a rockfall." },
        },
    },
    guardian = {
        id = "guardian",
        name = "Guardian",
        weapon = "shield",
        sprite = "Guardian",
        skillGroups = { "Guardian" },
        fillSkillChoices = true,
        stats = { maxHp = 200, defense = 50, speed = 195, blockChance = 0.25 },
        pool = "Cybernetic",        -- every skill raises this pool's multiplier (physical)
        masteries = { "unbreakable", "bulwark_of_steel", "stalwart", "shared_burden", "second_wind", "shrug_it_off", "iron_will", "retribution" },
        masteryParents = { shrug_it_off = "second_wind", bulwark_of_steel = "unbreakable",
                           shared_burden = "stalwart" },
        upgradeText = {
            attack_power = { name = "Reinforced Rim", text = "Your shield hits like a door slammed shut." },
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
 