-- Relics: bonuses sometimes offered after a round. They apply to every skill
-- (and the basic attack) that has the matching tag.
--
-- Avoid [ ] { } | characters in names and effects, since they become ink source.

local Relics = {}

Relics.CHANCE = 0.35        -- chance a cleared round offers a relic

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
        { id = "ember_shard", name = "Ember Shard",    effect = "+8% magic damage", apply = damage("magic", 0.08) },
        { id = "copper_casing", name = "Copper Casing",  effect = "+8% physical damage", apply = damage("physical", 0.08) },
        { id = "bent_arrowhead", name = "Bent Arrowhead", effect = "+8% projectile damage", apply = damage("projectile", 0.08) },
        { id = "loose_cog", name = "Loose Cog",      effect = "5% shorter cooldowns",  apply = cooldown(0.05) },
        { id = "old_charm", name = "Old Charm",      effect = "+15 max HP",            apply = maxHp(15) },
    },
    rare = {
        { id = "runed_crystal", name = "Runed Crystal",  effect = "+18% magic damage", apply = damage("magic", 0.18) },
        { id = "tungsten_core", name = "Tungsten Core",  effect = "+18% physical damage", apply = damage("physical", 0.18) },
        { id = "ballistic_lens", name = "Ballistic Lens", effect = "+18% projectile damage", apply = damage("projectile", 0.18) },
        { id = "resonator", name = "Resonator",      effect = "+20% skill size",        apply = area(0.20) },
        { id = "clockwork_heart", name = "Clockwork Heart", effect = "10% shorter cooldowns", apply = cooldown(0.10) },
        { id = "plated_vial", name = "Plated Vial",    effect = "+40 max HP",             apply = maxHp(40) },
    },
    epic = {
        
        { id = "sorcerous_reactor", name = "Sorcerous Reactor", effect = "+35% all damage",  apply = damage("all", 0.35) },
        { id = "chronometer", name = "Chronometer",    effect = "20% shorter cooldowns", apply = cooldown(0.20) },
        { id = "world_lens", name = "World Lens",     effect = "+40% skill size",     apply = area(0.40) },
    },
    legendary = {
        { id = "splitter_prism", name = "Splitter Prism", effect = "+1 projectile to all projectile skills",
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
        damage = { all = 0, magic = 0, physical = 0, projectile = 0 },
        area = 0,
        cooldown = 1,       -- multiplies cooldown times
        projectiles = 0,
    }
end

local function availableRelics(player, rarityId)
    local available = {}

    for _, relic in ipairs(Relics.pool[rarityId]) do
        if not player.ownedRelics[relic.id] then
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

-- Returns up to `count` different relics as { relic, rarity } entries. Draws from
-- rarityId first; when that pool runs out it moves to higher rarities, then lower ones.
-- If nothing at all is left, returns a single placeholder.
function Relics.pickChoices(player, rarityId, count)
    local choices = {}
    local used = {}
    local start = rarityIndex(rarityId)

    -- rarity search order: the requested one, then upward, then downward
    local order = {}
    for i = start, #Relics.rarities do table.insert(order, i) end
    for i = start - 1, 1, -1 do table.insert(order, i) end

    while #choices < count do
        local found = false

        for _, i in ipairs(order) do
            local rarity = Relics.rarities[i]
            local available = {}

            for _, relic in ipairs(Relics.pool[rarity.id]) do
                if not player.ownedRelics[relic.id] and not used[relic.id] then
                    table.insert(available, relic)
                end
            end

            if #available > 0 then
                local pick = available[math.random(#available)]
                used[pick.id] = true
                table.insert(choices, { relic = pick, rarity = rarity })
                found = true
                break
            end
        end

        if not found then break end
    end

    if #choices == 0 then
        table.insert(choices, {
            rarity = { id = "placeholder", name = "Placeholder" },
            relic = Relics.placeholder,
        })
    end

    return choices
end

function Relics.rollSpecific(player, rarityId)
    local rarity = Relics.findAvailableRarity(player, rarityId)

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