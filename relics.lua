-- Relics: bonuses sometimes offered after a round. They apply to every skill
-- (and the basic attack) that has the matching tag.
--
-- Avoid [ ] { } | characters in names and effects, since they become ink source.

local Relics = {}

Relics.CHANCE = 0.35        -- chance a cleared round offers a relic

Relics.sizes = {
    { id = "small",  name = "Small",  weight = 0.65 },
    { id = "medium", name = "Medium", weight = 0.27, color = { 0.55, 0.8, 1 } },
    { id = "large",  name = "Large",  weight = 0.08, color = { 1, 0.82, 0.2 } },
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
    small = {
        { name = "Ember Shard",    effect = "+8% magic damage",      needs = "magic", apply = damage("magic", 0.08) },
        { name = "Copper Casing",  effect = "+8% physical damage",   needs = "physical", apply = damage("physical", 0.08) },
        { name = "Bent Arrowhead", effect = "+8% projectile damage", needs = "projectile", apply = damage("projectile", 0.08) },
        { name = "Loose Cog",      effect = "5% shorter cooldowns",  apply = cooldown(0.05) },
        { name = "Old Charm",      effect = "+15 max HP",            apply = maxHp(15) },
    },
    medium = {
        { name = "Runed Crystal",  effect = "+18% magic damage",      needs = "magic", apply = damage("magic", 0.18) },
        { name = "Tungsten Core",  effect = "+18% physical damage",   needs = "physical", apply = damage("physical", 0.18) },
        { name = "Ballistic Lens", effect = "+18% projectile damage", needs = "projectile", apply = damage("projectile", 0.18) },
        { name = "Resonator",      effect = "+20% skill size",        apply = area(0.20) },
        { name = "Clockwork Heart", effect = "10% shorter cooldowns", apply = cooldown(0.10) },
        { name = "Plated Vial",    effect = "+40 max HP",             apply = maxHp(40) },
    },
    large = {
        { name = "Splitter Prism", effect = "+1 projectile", needs = "projectile",
          apply = function(player) player.relicBonus.projectiles = player.relicBonus.projectiles + 1 end },
        { name = "Sorcerous Reactor", effect = "+35% all damage",  apply = damage("all", 0.35) },
        { name = "Chronometer",    effect = "20% shorter cooldowns", apply = cooldown(0.20) },
        { name = "World Lens",     effect = "+40% skill size",     apply = area(0.40) },
    },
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

local function rollSize()
    local roll = math.random()
    for _, size in ipairs(Relics.sizes) do
        if roll < size.weight then return size end
        roll = roll - size.weight
    end
    return Relics.sizes[1]
end

-- `n` different relics, each rolling its own size. `types` holds the damage types
-- (and "projectile") the player uses; relics for anything else are left out.
function Relics.roll(n, types)
    local picked, used = {}, {}
    while #picked < n do
        local size = rollSize()
        local list = {}
        for _, r in ipairs(Relics.pool[size.id]) do
            if not used[r.name] and (not r.needs or not types or types[r.needs]) then
                table.insert(list, r)
            end
        end
        -- every size has at least 3 relics for every class, enough for a menu;
        -- if one ever ran out, the size is simply rolled again
        if #list > 0 then
            local relic = list[math.random(#list)]
            used[relic.name] = true
            table.insert(picked, { size = size, relic = relic })
        end
    end
    return picked
end

return Relics
