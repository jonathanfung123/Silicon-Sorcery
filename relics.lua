-- Relics: bonuses found after a round. They apply to every skill (and the basic attack)
-- that has the matching tag. Every relic can drop for every class, and each can only be
-- owned once: when a rarity runs out, the next one up (then down) is used instead.
-- When nothing is left, Ancient Scrap is given, which does nothing and can be had again.
--
-- A relic with a `tag` only drops for a character that uses that tag right now: their basic
-- attack or a skill they have learned (and can use with their weapon). Relics without one,
-- like max HP and all damage, can drop for anyone.
--
-- Avoid [ ] { } | characters in names and effects, since they become ink source.
 
local Skills = require 'skills'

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
        player.relicBonus.damage[tag] = player.relicBonus.damage[tag] + amount
    end
end
local function area(amount)
    return function(player) player.relicBonus.area = player.relicBonus.area + amount end
end
local function cooldown(amount)
    return function(player) player.relicBonus.cooldown = player.relicBonus.cooldown * (1 - amount) end
end
local function maxHp(amount)
    return function(player)
        player.maxHp = player.maxHp + amount
        player.hp = math.min(player.maxHp, player.hp + amount)
    end
end
 
Relics.pool = {
    common = {
        { id = "ember_shard", name = "Ember Shard",    effect = "+8% magic damage", tag = "magic", apply = damage("magic", 0.08) },
        { id = "copper_casing", name = "Copper Casing",  effect = "+8% physical damage", tag = "physical", apply = damage("physical", 0.08) },
        { id = "bent_arrowhead", name = "Bent Arrowhead", effect = "+8% projectile damage", tag = "projectile", apply = damage("projectile", 0.08) },
        { id = "loose_cog", name = "Loose Cog",      effect = "5% shorter cooldowns",  tag = "cooldown", apply = cooldown(0.05) },
        { id = "old_charm", name = "Old Charm",      effect = "+15 max HP",            apply = maxHp(15) },
        { id = "whetstone", name = "Whetstone",      effect = "+10% melee damage",     tag = "melee", apply = damage("melee", 0.10) },
        { id = "fletching", name = "Fletching",      effect = "+10% ranged damage",    tag = "ranged", apply = damage("ranged", 0.10) },
    },
    rare = {
        { id = "runed_crystal", name = "Runed Crystal",  effect = "+18% magic damage", tag = "magic", apply = damage("magic", 0.18) },
        { id = "tungsten_core", name = "Tungsten Core",  effect = "+18% physical damage", tag = "physical", apply = damage("physical", 0.18) },
        { id = "ballistic_lens", name = "Ballistic Lens", effect = "+18% projectile damage", tag = "projectile", apply = damage("projectile", 0.18) },
        { id = "resonator", name = "Resonator",      effect = "+20% skill size",        tag = "area", apply = area(0.20) },
        { id = "clockwork_heart", name = "Clockwork Heart", effect = "10% shorter cooldowns", tag = "cooldown", apply = cooldown(0.10) },
        { id = "plated_vial", name = "Plated Vial",    effect = "+40 max HP",             apply = maxHp(40) },
        { id = "brutal_gauntlet", name = "Brutal Gauntlet", effect = "+22% melee damage",   tag = "melee", apply = damage("melee", 0.22) },
        { id = "hawkeye_scope", name = "Hawkeye Scope",  effect = "+22% ranged damage",     tag = "ranged", apply = damage("ranged", 0.22) },
    },
    epic = {
        { id = "sorcerous_reactor", name = "Sorcerous Reactor", effect = "+35% all damage",  apply = damage("all", 0.35) },
        { id = "chronometer", name = "Chronometer",    effect = "20% shorter cooldowns", tag = "cooldown", apply = cooldown(0.20) },
        { id = "world_lens", name = "World Lens",     effect = "+40% skill size",     tag = "area", apply = area(0.40) },
        { id = "warlord_sigil", name = "Warlord Sigil", effect = "+50% melee damage",  tag = "melee", apply = damage("melee", 0.50) },
        { id = "deadeye_monocle", name = "Deadeye Monocle", effect = "+50% ranged damage", tag = "ranged", apply = damage("ranged", 0.50) },
    },
    legendary = {
        { id = "splitter_prism", name = "Splitter Prism", effect = "+1 projectile to all projectile skills", tag = "projectile",
          apply = function(player) player.relicBonus.projectiles = player.relicBonus.projectiles + 1 end },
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
 
-- The running total of relic bonuses for a new run
function Relics.newBonus()
    return {
        damage = { all = 0, magic = 0, physical = 0, projectile = 0, melee = 0, ranged = 0 },
        area = 0,
        cooldown = 1,       -- multiplies cooldown times
        projectiles = 0,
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

local function availableRelics(player, rarityId)
    local available = {}
    local used = Relics.usedTags(player)
 
    for _, relic in ipairs(Relics.pool[rarityId]) do
        if not player.ownedRelics[relic.id] and (not relic.tag or used[relic.tag]) then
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
 
return Relics
 