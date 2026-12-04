-- How modifiers combine, for every stat. Two kinds, as in Path of Exile:
--
--   "increased" and "reduced": added together first (25% increased and 10% reduced make
--                              15% increased), then applied once
--   "more" and "less":         each a separate multiplier, multiplied together
--
--   total = base * (1 + sum of increased) * product of (1 + each more)
--
-- Damage reduction is its own stat: its sources add up (capped at 95%) and it is applied
-- once, as is armor.
--
-- Modules register the modifiers that come and go with what is happening (a golem alive,
-- Rage, a status effect) with Stats.add. Permanent ones from boons and relics live on the
-- player (player.attackSpeed, player.increasedMoveSpeed, player.increasedDamage) and are
-- added by whoever reads the stat. Values are fractions: 0.25 is 25% increased (or more),
-- -0.25 is 25% reduced (or less).
--
-- Stats used: "damage" (all damage you deal), "damageTaken" (hits on you),
-- "damageReduction", "attackSpeed", "moveSpeed", "manaRegen", and "blockChance", whose
-- "increased" sources are flat chances added to player.blockChance (0.25 is +25%).

local Stats = {}

local sources = { increased = {}, more = {} }

-- `fn(player)` returns the modifier's value right now (0 when it is not active)
function Stats.add(stat, kind, fn)
    assert(sources[kind], "kind must be 'increased' or 'more'")
    sources[kind][stat] = sources[kind][stat] or {}
    table.insert(sources[kind][stat], fn)
end

-- The sum of every registered increase and reduction to `stat` right now
function Stats.increased(stat, player)
    local total = 0
    for _, fn in ipairs(sources.increased[stat] or {}) do total = total + fn(player) end
    return total
end

-- The product of every registered more and less multiplier to `stat` right now
function Stats.more(stat, player)
    local total = 1
    for _, fn in ipairs(sources.more[stat] or {}) do total = total * (1 + fn(player)) end
    return total
end

-- 1 plus a sum of increases, never below 0
function Stats.incMult(increased)
    return math.max(0, 1 + increased)
end

-- Attack speed as a multiplier of the base rate. player.attackSpeed is 1 plus the
-- permanent increases (boons, relics, Overclocked Servos).
function Stats.attackSpeed(player)
    return math.max(0.05, player.attackSpeed + Stats.increased("attackSpeed", player))
        * Stats.more("attackSpeed", player)
end

-- Move speed in pixels a second, before monster effects and terrain. player.speed is the
-- class's base speed and player.increasedMoveSpeed the permanent increases.
function Stats.moveSpeed(player)
    return player.speed * Stats.incMult(player.increasedMoveSpeed + Stats.increased("moveSpeed", player))
        * Stats.more("moveSpeed", player)
end

-- The chance a hit on you is blocked (taken with C.BLOCK_ARMOR times your armor), from 0 to the cap
function Stats.blockChance(player)
    local C = require 'constants'     -- here, not at the top: constants needs modules that need Stats
    return math.max(0, math.min(C.BLOCK_CAP, (player.blockChance or 0) + Stats.increased("blockChance", player)))
end

-- Heals up to max HP, without taking away health already above it (Bloodgorged)
function Stats.heal(p, amount)
    if p.hp < p.maxHp then p.hp = math.min(p.maxHp, p.hp + amount) end
end

-- Adds max HP (and heals the same), raised by any more max HP (Blood Magic). Returns the gain.
function Stats.addMaxHp(player, amount)
    local gain = amount * Stats.more("maxHp", player)
    player.maxHp = player.maxHp + gain
    Stats.heal(player, gain)
    return gain
end

-- Damage reduction from every source, capped at 95%. player.damageReduction holds the
-- permanent part (boons, Titanium Bioskeleton).
function Stats.damageReduction(player)
    return math.min(0.95, player.damageReduction + Stats.increased("damageReduction", player))
end

return Stats
