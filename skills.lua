-- Skill definitions, tags, augments, and the one place that works out what
-- augments and relics do to a skill. The effects themselves live in main.lua.
--
-- Avoid [ ] { } | characters in names and descriptions, since they become ink source.

local Skills = {}

local AUGMENT_DAMAGE = 0.30         -- +damage per augment
local AUGMENT_AREA = 0.25           -- +size per augment
local AUGMENT_COOLDOWN = 0.85       -- cooldown multiplier per augment
local MIN_COOLDOWN_MULT = 0.40      -- cooldowns never drop below this share of the original

Skills.list = {
    -- Wizard
    { id = "giant_fireball", name = "Giant Fireball", short = "Fireball", pool = "Wizard", type = "active",
      cooldown = 10, tags = { "projectile", "magic", "area", "cooldown" },
      text = "Your flames swell beyond reason.",
      desc = "Cast a giant fireball that pierces enemies and bursts into a ring of fireballs." },
    { id = "frostbite", name = "Frostbite Staff", short = "Frost", pool = "Wizard", type = "active",
      cooldown = 5, tags = { "projectile", "magic", "area", "cooldown" },
      text = "Cold creeps along your staff.",
      desc = "Cast a cone of icicles that damage and slow enemies." },
    { id = "celestial_cloak", shared = true, name = "Celestial Cloak", short = "Cloak", pool = "Wizard", type = "active",
      cooldown = 10, tags = { "magic", "area", "cooldown" },
      text = "Starlight settles over your shoulders.",
      desc = "Conjure a cloak that reduces damage and burns nearby enemies until shortly after you are hit." },
    { id = "spreading_plague", name = "Spreading Plague", short = "Plague", pool = "Wizard", type = "active",
      cooldown = 12, tags = { "projectile", "magic", "physical", "cooldown" },
      text = "A sickly green mist clings to your hands.",
      desc = "Poison the 5 closest enemies. The poison spreads when a poisoned enemy dies." },
    { id = "arcane_orbit", name = "Arcane Orbit", pool = "Wizard", type = "passive",
      tags = { "projectile", "magic", "area" },
      text = "Orbs of power circle you.",
      desc = "Three orbs circle you, damaging enemies they touch." },
    { id = "portal_jump", shared = true, name = "Portal Jump", pool = "Wizard", type = "passive",
      tags = { "magic", "area", "cooldown" },
      text = "Space folds open wherever you point.",
      desc = "Your dash becomes a teleport that blasts enemies where you land." },
    { id = "mana_siphon", name = "Mana Siphon", pool = "Wizard", type = "passive",
      tags = { "stat" }, statAugment = "+25% cast speed",
      text = "The magic around you begins to flow into you.",
      desc = "+100% cast speed. Upgrades also grant 1 magic power." },

    -- Cybernetic
    { id = "orbital_strike", name = "Orbital Strike", short = "Orbital", pool = "Cybernetic", type = "active",
      cooldown = 15, speedStat = "attackSpeed", tags = { "projectile", "physical", "area", "cooldown" },
      text = "Somewhere above, a satellite wakes.",
      desc = "Call down strikes on random spots. Attack speed means more strikes, more often." },
    { id = "pulse_cannon", name = "Pulse Cannon", pool = "Cybernetic", type = "passive",
      tags = { "projectile", "magic" },
      text = "Your arm whirs and splits into a cannon.",
      desc = "25% less damage. You fire bullets that split into fireballs on hit." },
    { id = "rapid_boots", name = "Rapid-fire Boots", pool = "Cybernetic", type = "passive",
      tags = { "projectile", "physical", "cooldown" },
      text = "Your boots hum with restless energy.",
      desc = "Dash more often, and fire 2 bullets at the closest enemy when you dash." },
    { id = "extra_arms", name = "Extra Arms", pool = "Cybernetic", type = "passive",
      tags = { "projectile" },
      text = "You wave your new appendages around.",
      desc = "25% less damage. Your basic attack fires 2 extra shots." },
    { id = "titanium_bio", shared = true, name = "Titanium Bioskeleton", pool = "Cybernetic", type = "passive",
      tags = { "stat" }, statAugment = "+5% damage reduction and +20 max HP",
      text = "Metal laces through your bones.",
      desc = "Take less damage and gain health and physical power." },
    { id = "overclocked_servos", shared = true, name = "Overclocked Servos", pool = "Cybernetic", type = "passive",
      tags = { "stat" }, statAugment = "+20% attack and move speed",
      text = "Your joints whine as the limiters come off.",
      desc = "Dramatically increase your attack and movement speed." },
    { id = "reinforced_bullets", name = "Reinforced Bullets", pool = "Cybernetic", type = "passive",
      tags = { "stat" }, statAugment = "+8 armor",
      text = "You load in your new ammunition.",
      desc = "Your physical power is increased by your armor. Gain 15 armor." },
    { id = "rocket_barrage", name = "Rocket Barrage", short = "Rockets", pool = "Cybernetic", type = "active",
      cooldown = 8, speedStat = "attackSpeed", tags = { "projectile", "physical", "area", "cooldown" },
      text = "Hatches open along your arm.",
      desc = "Fire 3 rockets toward the cursor that explode on impact." },
    { id = "auto_turret", name = "Auto Turret", short = "Turret", pool = "Cybernetic", type = "active",
      cooldown = 14, speedStat = "attackSpeed", tags = { "projectile", "physical", "cooldown" },
      text = "A little machine unfolds at your feet.",
      desc = "Drop a turret that shoots the nearest enemy for 6 seconds." },
    { id = "emp_blast", name = "EMP Blast", short = "EMP", pool = "Cybernetic", type = "active",
      cooldown = 12, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown" },
      text = "Static crackles across your plating.",
      desc = "Damage and stun enemies around you, and wipe out their shots." },
    { id = "rail_laser", name = "Rail Laser", short = "Laser", pool = "Cybernetic", type = "active",
      cooldown = 9, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown" },
      text = "Your arm hums, then glows white.",
      desc = "Fire a beam toward the cursor that pierces every enemy in line." },

    -- Warrior (no "projectile" tags: the Warrior never shoots)
    { id = "whirlwind", name = "Whirlwind", short = "Whirl", pool = "Warrior", type = "active",
      cooldown = 8, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown" },
      text = "Your blade begins to sing.",
      desc = "Spin for 2 seconds, striking everything around you while you move." },
    { id = "ground_slam", name = "Ground Slam", short = "Slam", pool = "Warrior", type = "active",
      cooldown = 10, speedStat = "attackSpeed", tags = { "physical", "area", "cooldown" },
      text = "The ground cracks under your heel.",
      desc = "Strike the ground, damaging and heavily slowing enemies around you." },
    { id = "war_cry", name = "War Cry", short = "War Cry", pool = "Warrior", type = "active",
      cooldown = 15, speedStat = "attackSpeed", tags = { "cooldown" },
      text = "A roar builds in your chest.",
      desc = "For 5 seconds, take 30% less damage and swing 30% faster." },
    { id = "deflect", name = "Deflect", pool = "Warrior", type = "passive",
      tags = { "area" },
      text = "You learn to watch the shot, not the shooter.",
      desc = "Your swings destroy enemy shots." },
    { id = "whirling_backswing", name = "Whirling Backswing", pool = "Warrior", type = "passive",
      tags = { "physical", "area" },
      text = "One swing flows into the next.",
      desc = "Every third swing strikes in a full circle." },
    { id = "bloodthirst", name = "Bloodthirst", pool = "Warrior", type = "passive",
      tags = { "stat" }, statAugment = "+1 HP per kill",
      text = "Victory tastes sweet.",
      desc = "Heal 2 HP for every enemy you defeat." },
    { id = "juggernaut", name = "Juggernaut", pool = "Warrior", type = "passive",
      tags = { "stat" }, statAugment = "+6 armor",
      text = "Your armor becomes a weapon.",
      desc = "Your physical power is increased by your armor. Gain 10 armor." },
}

-- The basic attack takes part in tag bonuses too; which entry applies depends on the weapon
Skills.basic = {
    fireball = { tags = { "projectile", "magic" } },
    bullet   = { tags = { "projectile", "physical" } },
    sword    = { tags = { "physical", "area" } },
}

local function tagSet(tags)
    local set = {}
    for _, t in ipairs(tags) do set[t] = true end
    return set
end

Skills.byId = {}
for _, def in ipairs(Skills.list) do
    def.has = tagSet(def.tags)
    Skills.byId[def.id] = def
end
for _, def in pairs(Skills.basic) do def.has = tagSet(def.tags) end

-- Whether a skill is offered under this group: its pool, or "Shared" for the Warrior
function Skills.inGroup(def, group)
    if group == "Shared" then return def.shared == true end
    return def.pool == group
end

-- The player's copy of a skill, or nil if not learned
function Skills.find(player, id)
    for _, s in ipairs(player.skills) do
        if s.id == id then return s end
    end
end

function Skills.newEntry(id)
    return {
        id = id,
        charge = 1,     -- actives: 1 means ready to cast
        augments = { damage = 0, area = 0, cooldown = 0, projectile = 0, stat = 0 },
    }
end

local NO_AUGMENTS = Skills.newEntry("none").augments

local function cooldownMult(augmentCount, relicMult)
    return math.max(MIN_COOLDOWN_MULT, AUGMENT_COOLDOWN ^ augmentCount * relicMult)
end

-- What augments and relics currently do to a skill ("basic" for the basic attack):
-- damage and area are multipliers, projectiles is a count to add, cooldown multiplies the time
function Skills.mods(player, id)
    local def = id == "basic" and Skills.basic[player.weapon] or Skills.byId[id]
    local owned = Skills.find(player, id)
    local augments = owned and owned.augments or NO_AUGMENTS
    local bonus = player.relicBonus
    local has = def.has

    local relicDamage = 0
    if has.magic or has.physical then
        relicDamage = bonus.damage.all
        for _, tag in ipairs({ "magic", "physical", "projectile" }) do
            if has[tag] then relicDamage = relicDamage + bonus.damage[tag] end
        end
    end

    return {
        damage = (1 + AUGMENT_DAMAGE * augments.damage) * (1 + relicDamage),
        area = has.area and (1 + AUGMENT_AREA * augments.area) * (1 + bonus.area) or 1,
        projectiles = has.projectile and augments.projectile + bonus.projectiles or 0,
        cooldown = has.cooldown and cooldownMult(augments.cooldown, bonus.cooldown) or 1,
    }
end

-- The dash is shared by Rapid-fire Boots and Portal Jump, so relics apply to it only once
function Skills.dashCooldownMult(player)
    local count, owned = 0, false
    for _, id in ipairs({ "rapid_boots", "portal_jump" }) do
        local s = Skills.find(player, id)
        if s then
            owned = true
            count = count + s.augments.cooldown
        end
    end
    return owned and cooldownMult(count, player.relicBonus.cooldown) or 1
end

-- Every augment that would currently do something, as { skill, kind, label }
function Skills.augmentOptions(player)
    local options = {}
    for _, s in ipairs(player.skills) do
        local def = Skills.byId[s.id]
        local function add(kind, text)
            table.insert(options, { skill = s, kind = kind, label = def.name .. " - " .. text })
        end

        if def.has.projectile then add("projectile", "+1 projectile") end
        if def.has.area then add("area", "+" .. AUGMENT_AREA * 100 .. "% size") end
        if def.has.cooldown and Skills.mods(player, s.id).cooldown > MIN_COOLDOWN_MULT then
            add("cooldown", math.floor((1 - AUGMENT_COOLDOWN) * 100 + 0.5) .. "% shorter cooldown")
        end
        if def.has.magic or def.has.physical then add("damage", "+" .. AUGMENT_DAMAGE * 100 .. "% damage") end
        if def.has.stat then add("stat", def.statAugment) end
    end
    return options
end

return Skills
