-- Relics: bonuses found after a round. They apply to every skill (and the basic attack)
-- that has the matching tag. Every relic can drop for every class, and each can only be
-- owned once: when a rarity runs out, the next one up (then down) is used instead.
-- When nothing is left, Ancient Scrap is given, which does nothing and can be had again.
--
-- A relic with a `tag` only drops for a character that uses that tag right now: their basic
-- attack or a skill they have learned (and can use with their weapon). A power relic
-- (`power`) also needs something they use to scale with that power: the Golemancer's
-- golems deal physical damage but scale with her magic power, so she finds no physical
-- power relics (though physical damage relics still help her golems). Mana relics only drop
-- for a class that uses mana, and cooldown relics never do. Relics without one,
-- like max HP, move speed, armor, regen, attack speed, crit chance and damage reduction, can drop for anyone,
-- except that attack speed relics never drop for a class with a fixed attack speed (the Dwarf).
--
-- Avoid [ ] { } | characters in names and effects, since they become ink source.
 
local Skills = require 'skills'
local C = require 'constants'
local Stats = require 'stats'

local Relics = {}
 
Relics.CHANCE = 0.35        -- chance an ordinary cleared round drops a random relic
 
Relics.rarities = {
    { id = "common",    name = "Common",    weight = 0.60 },
    { id = "rare",      name = "Rare",      weight = 0.25, color = { 0.55, 0.8, 1 } },
    { id = "epic",      name = "Epic",      weight = 0.10, color = { 0.8, 0.45, 1 } },
    { id = "legendary", name = "Legendary", weight = 0.05, color = { 1, 0.82, 0.2 } },
}
 
local function damage(tag, amount)
    return function(player)
        player.increasedDamage[tag] = player.increasedDamage[tag] + amount
    end
end
local function area(amount)
    return function(player) player.relicBonus.area = player.relicBonus.area + amount end
end
local function cooldown(amount)
    return function(player) player.relicBonus.cooldown = player.relicBonus.cooldown + amount end
end
local function moveSpeed(pct)
    return function(player) player.increasedMoveSpeed = player.increasedMoveSpeed + pct end
end
local function armor(amount)
    return function(player) player.defense = player.defense + amount end
end
local function regen(amount)
    return function(player) player.regen = player.regen + amount end
end
local function attackSpeed(pct)
    return function(player) player.attackSpeed = player.attackSpeed + pct end
end
local function crit(amount)
    return function(player) player.critChance = player.critChance + amount end
end
local function maxMana(amount)
    return function(player)
        player.maxMana = player.maxMana + amount
        player.mana = math.min(player.maxMana, player.mana + amount)
    end
end
local function manaRegen(amount)
    return function(player) player.manaRegen = player.manaRegen + amount end
end
-- Flat physical ("attack") or magic power
local function power(stat, amount)
    return function(player)
        if stat == "magic" then player.magicPower = player.magicPower + amount
        else player.attackPower = player.attackPower + amount end
    end
end
local function maxHp(amount)
    return function(player) Stats.addMaxHp(player, amount) end
end
 
Relics.pool = {
    common = {
        { id = "ember_shard", name = "Ember Shard",    effect = "+5% increased magic damage",      tag = "magic", apply = damage("magic", 0.05) },
        { id = "copper_casing", name = "Copper Casing",  effect = "+5% increased physical damage",   tag = "physical", apply = damage("physical", 0.05) },
        { id = "bent_arrowhead", name = "Bent Arrowhead", effect = "+5% increased projectile damage", tag = "projectile", apply = damage("projectile", 0.05) },
        { id = "whetstone", name = "Whetstone",      effect = "+5% increased melee damage",      tag = "melee", apply = damage("melee", 0.05) },
        { id = "fletching", name = "Fletching",      effect = "+5% increased ranged damage",     tag = "ranged", apply = damage("ranged", 0.05) },
        { id = "loose_cog", name = "Loose Cog",      effect = "10% reduced cooldowns", tag = "cooldown", apply = cooldown(0.10) },
        { id = "cracked_lens", name = "Cracked Lens",   effect = "+10% increased area of effect", tag = "area", apply = area(0.10) },
        { id = "old_charm", name = "Old Charm",      effect = "+15 max HP",            apply = maxHp(15) },
        { id = "worn_boots", name = "Worn Boots",     effect = "+5% increased move speed",        apply = moveSpeed(0.05) },
        { id = "riveted_plate", name = "Riveted Plate",  effect = "+10 armor",             apply = armor(10) },
        { id = "mending_moss", name = "Mending Moss",   effect = "+1 HP regen per second", disabled = true, apply = regen(1) },
        { id = "quick_spring", name = "Quick Spring",   effect = "+6% increased attack speed",      attackSpeed = true, apply = attackSpeed(0.06) },
        { id = "mana_pearl", name = "Mana Pearl",     effect = "+15 max mana",          mana = true, apply = maxMana(15) },
        { id = "dripping_rune", name = "Dripping Rune",  effect = "+1 mana regen per second", mana = true, apply = manaRegen(1) },
        { id = "lucky_coin", name = "Lucky Coin",     effect = "+5% critical strike chance", apply = crit(0.05) },
        { id = "iron_filings", name = "Iron Filings",  effect = "+4 physical power",     tag = "physical", power = "physical", apply = power("attack", 4) },
        { id = "glowing_pebble", name = "Glowing Pebble", effect = "+4 magic power",    tag = "magic", power = "magic", apply = power("magic", 4) },
    },
    rare = {
        { id = "runed_crystal", name = "Runed Crystal",  effect = "+10% increased magic damage",      tag = "magic", apply = damage("magic", 0.10) },
        { id = "tungsten_core", name = "Tungsten Core",  effect = "+10% increased physical damage",   tag = "physical", apply = damage("physical", 0.10) },
        { id = "ballistic_lens", name = "Ballistic Lens", effect = "+10% increased projectile damage", tag = "projectile", apply = damage("projectile", 0.10) },
        { id = "brutal_gauntlet", name = "Brutal Gauntlet", effect = "+10% increased melee damage",   tag = "melee", apply = damage("melee", 0.10) },
        { id = "hawkeye_scope", name = "Hawkeye Scope",  effect = "+10% increased ranged damage",     tag = "ranged", apply = damage("ranged", 0.10) },
        { id = "clockwork_heart", name = "Clockwork Heart", effect = "15% reduced cooldowns", tag = "cooldown", apply = cooldown(0.15) },
        { id = "resonator", name = "Resonator",      effect = "+20% increased area of effect", tag = "area", apply = area(0.20) },
        { id = "plated_vial", name = "Plated Vial",    effect = "+30 max HP",             apply = maxHp(30) },
        { id = "windstep_anklet", name = "Windstep Anklet", effect = "+10% increased move speed",     apply = moveSpeed(0.10) },
        { id = "tempered_bulwark", name = "Tempered Bulwark", effect = "+20 armor",         apply = armor(20) },
        { id = "troll_sinew", name = "Troll Sinew",    effect = "+2.5 HP regen per second", disabled = true, apply = regen(2.5) },
        { id = "hummingbird_feather", name = "Hummingbird Feather", effect = "+12% increased attack speed", attackSpeed = true, apply = attackSpeed(0.12) },
        { id = "azure_chalice", name = "Azure Chalice",  effect = "+30 max mana",          mana = true, apply = maxMana(30) },
        { id = "wellspring_stone", name = "Wellspring Stone", effect = "+2 mana regen per second", mana = true, apply = manaRegen(2) },
        { id = "weighted_dice", name = "Weighted Dice",  effect = "+10% critical strike chance", apply = crit(0.10) },
        { id = "forged_ingot", name = "Forged Ingot",  effect = "+7 physical power",     tag = "physical", power = "physical", apply = power("attack", 7) },
        { id = "spellbound_tome", name = "Spellbound Tome", effect = "+7 magic power",   tag = "magic", power = "magic", apply = power("magic", 7) },
    },
    epic = {
        { id = "sorcerous_reactor", name = "Sorcerous Reactor", effect = "+15% increased magic damage", tag = "magic", apply = damage("magic", 0.15) },
        { id = "titan_anvil", name = "Titan Anvil",    effect = "+15% increased physical damage",   tag = "physical", apply = damage("physical", 0.15) },
        { id = "storm_quiver", name = "Storm Quiver",   effect = "+15% increased projectile damage", tag = "projectile", apply = damage("projectile", 0.15) },
        { id = "warlord_sigil", name = "Warlord Sigil",  effect = "+15% increased melee damage",      tag = "melee", apply = damage("melee", 0.15) },
        { id = "deadeye_monocle", name = "Deadeye Monocle", effect = "+15% increased ranged damage",  tag = "ranged", apply = damage("ranged", 0.15) },
        { id = "chronometer", name = "Chronometer",    effect = "20% reduced cooldowns",  tag = "cooldown", apply = cooldown(0.20) },
        { id = "world_lens", name = "World Lens",     effect = "+30% increased area of effect", tag = "area", apply = area(0.30) },
        { id = "colossus_heart", name = "Colossus Heart", effect = "+45 max HP",             apply = maxHp(45) },
        { id = "galeheart_treads", name = "Galeheart Treads", effect = "+15% increased move speed",   apply = moveSpeed(0.15) },
        { id = "aegis_core", name = "Aegis Core",     effect = "+30 armor",               apply = armor(30) },
        { id = "undying_seed", name = "Undying Seed",   effect = "+5 HP regen per second", disabled = true, apply = regen(5) },
        { id = "tempest_coil", name = "Tempest Coil",   effect = "+25% increased attack speed",      attackSpeed = true, apply = attackSpeed(0.25) },
        { id = "astral_reservoir", name = "Astral Reservoir", effect = "+45 max mana",      mana = true, apply = maxMana(45) },
        { id = "eternal_spring", name = "Eternal Spring", effect = "+3 mana regen per second", mana = true, apply = manaRegen(3) },
        { id = "fate_needle", name = "Fate Needle",    effect = "+15% critical strike chance", apply = crit(0.15) },
        { id = "titan_sinew", name = "Titan Sinew",    effect = "+10 physical power",    tag = "physical", power = "physical", apply = power("attack", 10) },
        { id = "archon_prism", name = "Archon Prism",  effect = "+10 magic power",       tag = "magic", power = "magic", apply = power("magic", 10) },
    },
    legendary = {
        { id = "splitter_prism", name = "Splitter Prism", effect = "+1 projectile to all projectile skills", tag = "projectile",
          apply = function(player) player.relicBonus.projectiles = player.relicBonus.projectiles + 1 end },
        { id = "earthshaker_crown", name = "Earthshaker Crown", effect = "+20% increased melee damage and +30% increased area of effect",
          tag = "melee", apply = function(player) damage("melee", 0.20)(player); area(0.30)(player) end },
        { id = "bastion_idol", name = "Bastion Idol",   effect = "10% damage reduction",
          apply = function(player) player.relicBonus.damageReduction = player.relicBonus.damageReduction + 0.10 end },
    },
}
 
-- Relics awarded if no other relics can be awarded
Relics.placeholder = {
    id = "scrap",
    name = "Ancient Scrap",
    effect = "A worthless relic. It does nothing.",
    stackable = true,
    apply = function(player)
        player.scrapCount = (player.scrapCount or 0) + 1
    end
}
 
-- The running total of relic bonuses for a new run. Increased damage relics add to
-- player.increasedDamage, and move speed relics to player.increasedMoveSpeed, with boons.
function Relics.newBonus()
    return {
        area = 0,           -- increased area of effect
        cooldown = 0,       -- reduced cooldowns
        projectiles = 0,
        damageReduction = 0,
    }
end
 
-- The tags the player's attacks use right now, as a set
function Relics.usedTags(player)
    local used = {}
    for _, tag in ipairs(Skills.basic[player.weapon].tags) do used[tag] = true end
    for _, s in ipairs(player.skills) do
        if Skills.weaponOk(player, s.id) then
            for _, tag in ipairs(Skills.byId[s.id].tags) do used[tag] = true end
        end
    end
    return used
end

-- What each attack's damage is looked up under in C.DAMAGE, where it isn't its own id
local DAMAGE_KEY = { hammer = "hammer_sweep", stone_golem = "golem_melee", fire_golem = "golem_melee",
                     gold_golem = "golem_melee", water_golem = "golem_ranged", wind_golem = "golem_ranged" }

-- Whether the basic attack or a skill the player can use scales with this power
-- ("physical" or "magic")
function Relics.usesPower(player, stat)
    local function scales(key)
        local spec = C.DAMAGE[DAMAGE_KEY[key] or key]
        return spec ~= nil and (spec[stat] or 0) > 0
    end
    if scales(player.weapon) then return true end
    for _, s in ipairs(player.skills) do
        if Skills.weaponOk(player, s.id) and scales(s.id) then return true end
    end
    return false
end

local function availableRelics(player, rarityId)
    local available = {}
    local used = Relics.usedTags(player)
 
    for _, relic in ipairs(Relics.pool[rarityId]) do
        -- mana relics only for classes with mana; the Wizard gets no cooldown relics
        local fits = not relic.disabled                     -- switched off for now (the HP regen relics)
            and (not relic.tag or used[relic.tag])
            and (not relic.mana or (Skills.usesMana(player) and not Skills.bloodMagic(player)))
            and not (relic.tag == "cooldown" and Skills.usesMana(player))
            and not (relic.attackSpeed and player.class.fixedAttackSpeed)
            and (not relic.power or Relics.usesPower(player, relic.power))
        if not player.ownedRelics[relic.id] and fits then
            table.insert(available, relic)
        end
    end
 
    return available
end
 
local function rarityIndex(id)
    for i, rarity in ipairs(Relics.rarities) do
        if rarity.id == id then
            return i
        end
    end
end
 
function Relics.findAvailableRarity(player, rarityId)
    local start = rarityIndex(rarityId)
 
    -- search upward first
    for i = start, #Relics.rarities do
        local id = Relics.rarities[i].id
 
        if #availableRelics(player, id) > 0 then
            return Relics.rarities[i]
        end
    end
 
    -- then downward
    for i = start - 1, 1, -1 do
        local id = Relics.rarities[i].id
 
        if #availableRelics(player, id) > 0 then
            return Relics.rarities[i]
        end
    end
 
    return nil
end
 
local function rollRarity()
    local roll = math.random()
 
    for _, rarity in ipairs(Relics.rarities) do
        if roll < rarity.weight then
            return rarity
        end
        roll = roll - rarity.weight
    end
 
    return Relics.rarities[1]
end
 
-- returns a relic from rarityId pool
function Relics.randomRelic(player, rarityId)
    local available = availableRelics(player, rarityId)
 
    if #available == 0 then
        return nil
    end
 
    return available[math.random(#available)]
end
 
--Picks and checks a random rarity, and gives a random available relic from that pool
function Relics.rollRandom(player)
    local initialRarity = rollRarity()
 
    local rarity = Relics.findAvailableRarity(
        player,
        initialRarity.id
    )
 
    if not rarity then
        return {
            rarity = {
                id = "placeholder",
                name = "Placeholder"
            },
            relic = Relics.placeholder
        }
    end
 
    return {
        rarity = rarity,
        relic = Relics.randomRelic(player, rarity.id)
    }
end
 
function Relics.grant(player, reward)
    local relic = reward.relic
 
    relic.apply(player)
 
    if not relic.stackable then
        player.ownedRelics[relic.id] = true
    end
 
    table.insert(player.relics, relic.name)
end
 
-- Up to `count` different relics for the shop, as { rarity, relic }: one rare or better
-- if any is left, the rest rolled like drops. Only relics the player could find.
function Relics.shopOffer(player, count)
    local pool = {}
    for tier, rarity in ipairs(Relics.rarities) do
        for _, relic in ipairs(availableRelics(player, rarity.id)) do
            table.insert(pool, { rarity = rarity, relic = relic, tier = tier })
        end
    end

    local offer = {}
    local function take(fits)
        local options = {}
        for i, entry in ipairs(pool) do
            if fits(entry) then table.insert(options, i) end
        end
        if #options == 0 then return false end
        table.insert(offer, table.remove(pool, options[math.random(#options)]))
        return true
    end

    take(function(entry) return entry.tier >= 2 end)
    while #offer < count and #pool > 0 do
        local rarity = rollRarity()
        if not take(function(entry) return entry.rarity == rarity end) then
            take(function() return true end)
        end
    end
    for i = #offer, 2, -1 do                -- so the rare one isn't always first
        local j = math.random(i)
        offer[i], offer[j] = offer[j], offer[i]
    end
    return offer
end

return Relics
 