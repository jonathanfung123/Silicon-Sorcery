-- Monster levels: how much harder each one is, how it looks, how many appear in a
-- wave, and the effects their hits leave on the player.

local Stats = require 'stats'
local Buffs = require 'buffs'

local Levels = {}

local FOREST_ROUNDS = 6         -- the first map is a round longer, for its mini boss
local ROUNDS_PER_LEVEL = 5      -- every map after it, each bringing a new level
local MIX_ROUND = 27            -- the steel arena, where every element fights together

-- hp, damage and speed multiply the round's values; color is the sheen
Levels.list = {
    { hp = 1.0, damage = 1.00, speed = 1.00 },
    { hp = 1.4, damage = 1.25, speed = 1.35, color = { 1, 0.9, 0.1 }, effect = "shock" },
    { hp = 1.8, damage = 1.50, speed = 1.10, color = { 0.2, 1, 0.2 }, effect = "poison" },
    { hp = 2.3, damage = 1.75, speed = 1.10, color = { 1, 0.15, 0.05 }, effect = "burn" },
    { hp = 2.9, damage = 2.00, speed = 1.10, color = { 0.6, 0.9, 1 }, effect = "freeze" },
}

-- Poison, burn and shock: each hit adds time, up to MAX_TIME. They never get any
-- stronger, however many hits land.
Levels.POISON_TIME = 4
Levels.BURN_TIME = 3
Levels.SHOCK_TIME = 4
Levels.MAX_TIME = 10
Levels.DOT_PCT = 0.04           -- share of max HP lost per second to poison or burn
Levels.PLAYER_POISON_PCT = 0.03 -- ...but poison is weaker on the player than on monsters
Levels.DOT_TAKEN_BONUS = 0.25   -- increased damage taken from hits while poisoned or burning
Levels.BURN_LESS_DAMAGE = 0.25  -- the player deals less damage while burning
Levels.SHOCK_LESS_DAMAGE = 0.5  -- ...and while shocked
Levels.FREEZE_TIME = 1
Levels.SLOW_TIME = 5            -- slow that follows a freeze
Levels.SLOW_SPEED = 5           -- move speed while slowed, whatever the player's bonuses
Levels.FREEZE_IMMUNITY = 2      -- after the slow ends, before another freeze can happen

-- How strongly the effects work on hero `p`: 1 normally, 0.5 for 50% reduced effect (and
-- half as long a freeze). Set by guardian.lua for Iron Will. The status functions below
-- are only ever given the current player's status, so they ask about the global `player`.
function Levels.resist(p)
    return 1
end

-- Which stretch of the run a round is in: 1 for the forest, then 2, 3 and so on, each
-- ending in a boss
function Levels.act(round)
    if round <= FOREST_ROUNDS then return 1 end
    return 2 + math.floor((round - FOREST_ROUNDS - 1) / ROUNDS_PER_LEVEL)
end

-- The highest level that appears in a round
function Levels.newest(round)
    return math.min(#Levels.list, Levels.act(round))
end

-- How many of each level a wave of `size` holds: { [level] = count }. Each map has only
-- its own level; the steel arena splits the wave between the four with an effect.
function Levels.counts(round, size)
    local newest = Levels.newest(round)
    local counts = {}
    if round < MIX_ROUND then
        counts[newest] = size
        return counts
    end

    local mixed = newest - 1                    -- levels 2 and up
    for level = 2, newest do
        counts[level] = math.floor(size / mixed)
        -- rounding leftovers go to the highest levels
        if newest - level < size % mixed then counts[level] = counts[level] + 1 end
    end
    return counts
end

-- One level per enemy of the wave, in random order
function Levels.queue(round, size)
    local queue = {}
    local counts = Levels.counts(round, size)
    for level = 1, #Levels.list do      -- in a fixed order, so a replay shuffles the same list
        for _ = 1, counts[level] or 0 do table.insert(queue, level) end
    end
    for i = #queue, 2, -1 do
        local j = math.random(i)
        queue[i], queue[j] = queue[j], queue[i]
    end
    return queue
end

--
-- Effects on the player. Times are seconds left.
--

function Levels.newStatus()
    return { poison = 0, burn = 0, shock = 0, freeze = 0, slow = 0, immune = 0,
             poisonTick = 0, burnTick = 0 }
end

local function build(status, name, time)
    status[name] = math.min(Levels.MAX_TIME, status[name] + time)
end

-- A hit landed from an enemy of this level
function Levels.apply(status, level)
    local effect = Levels.list[level or 1].effect
    if effect == "poison" then
        build(status, "poison", Levels.POISON_TIME)
    elseif effect == "burn" then
        build(status, "burn", Levels.BURN_TIME)
    elseif effect == "shock" then
        build(status, "shock", Levels.SHOCK_TIME)
    elseif effect == "freeze" and status.immune <= 0 then
        local freeze = Levels.FREEZE_TIME * Levels.resist(player)     -- Iron Will: half as long
        status.freeze = freeze
        status.slow = Levels.SLOW_TIME
        status.immune = freeze + Levels.SLOW_TIME + Levels.FREEZE_IMMUNITY
    end
end

-- Runs the timers; returns a list with one entry per poison or burn damage tick that
-- came due: the share of max HP it takes
function Levels.update(status, dt, onPlayer)
    local ticks = {}
    for _, name in ipairs({ "poison", "burn" }) do
        if status[name] > 0 then
            local step = math.min(dt, status[name])
            local clock = name .. "Tick"
            status[name] = status[name] - step
            -- the tick clock survives a restart, so being hit often can't delay damage
            status[clock] = status[clock] + step
            if status[clock] >= 1 - 1e-6 then
                status[clock] = status[clock] - 1
                local base = name == "poison" and onPlayer and Levels.PLAYER_POISON_PCT or Levels.DOT_PCT
                table.insert(ticks, base * (onPlayer and Levels.resist(player) or 1))
            end
            if status[name] <= 1e-6 then
                status[name], status[clock] = 0, 0
            end
        end
    end

    if status.shock > 0 then
        status.shock = status.shock - dt
        if status.shock <= 1e-6 then status.shock = 0 end
    end

    status.immune = math.max(0, status.immune - dt)
    if status.freeze > 0 then
        status.freeze = math.max(0, status.freeze - dt)
    else
        status.slow = math.max(0, status.slow - dt)     -- starts once the freeze ends
    end
    return ticks
end

function Levels.frozen(status)
    return status.freeze > 0
end

-- The player's move speed after any freeze or slow. Reduced effect takes back that share
-- of the speed the slow would take away.
function Levels.moveSpeed(status, speed)
    if status.freeze > 0 then return 0 end
    if status.slow <= 0 then return speed end
    return speed - (speed - math.min(speed, Levels.SLOW_SPEED)) * Levels.resist(player)
end

-- What the effects do to the player's stats (see stats.lua): burning and shocked are less
-- damage dealt; poisoned or burning is increased damage taken from hits, the same with both
Stats.add("damage", "more", function(p) return p.status.burn > 0 and -Levels.BURN_LESS_DAMAGE * Levels.resist(p) or 0 end)
Stats.add("damage", "more", function(p) return p.status.shock > 0 and -Levels.SHOCK_LESS_DAMAGE * Levels.resist(p) or 0 end)
Stats.add("damageTaken", "increased", function(p)
    return (p.status.poison > 0 or p.status.burn > 0) and Levels.DOT_TAKEN_BONUS * Levels.resist(p) or 0
end)

-- What to show under the health bar, as { text, color } entries
function Levels.describe(status)
    local list = {}
    local function add(time, text, level)
        if time > 0 then
            text = text .. " " .. math.ceil(time - 1e-6) .. "s"
            table.insert(list, { text = text, color = Levels.list[level].color })
        end
    end
    add(status.shock, "Shocked", 2)
    add(status.poison, "Poisoned", 3)
    add(status.burn, "Burning", 4)
    if status.bloodLeech then       -- a vampire's bite; see vampire.lua
        table.insert(list, { text = "Leeched " .. math.ceil(status.bloodLeech.time - 1e-6) .. "s",
                             color = { 1, 0.3, 0.45 } })
    end
    if status.freeze > 0 then
        table.insert(list, { text = "Frozen", color = Levels.list[5].color })
    else
        add(status.slow, "Slowed", 5)
    end
    return list
end

-- The effects on the status bar's second row
Buffs.add(function(p)
    local s, list = p.status, {}
    local function add(time, name, icon, level, text)
        if time > 0 then
            table.insert(list, { name = name, icon = icon, color = Levels.list[level].color, time = time,
                                 text = text, debuff = true })
        end
    end
    local r = Levels.resist(p)          -- Iron Will
    local function pct(x) return (math.floor(x * r * 1000 + 0.5) / 10) .. "%" end
    add(s.shock, "Shocked", "chevrons", 2, "You deal " .. pct(Levels.SHOCK_LESS_DAMAGE) .. " less damage.")
    add(s.poison, "Poisoned", "mana", 3, "You lose " .. pct(Levels.PLAYER_POISON_PCT) .. " of max HP a second, and take "
        .. pct(Levels.DOT_TAKEN_BONUS) .. " increased damage from hits.")
    add(s.burn, "Burning", "burst", 4, "You lose " .. pct(Levels.DOT_PCT) .. " of max HP a second, take "
        .. pct(Levels.DOT_TAKEN_BONUS) .. " increased damage from hits and deal " .. pct(Levels.BURN_LESS_DAMAGE) .. " less damage.")
    if s.bloodLeech then
        table.insert(list, { name = "Leeched", icon = "heart", color = { 1, 0.3, 0.45 }, time = s.bloodLeech.time,
                             text = r < 1 and "The vampire that bit you heals for " .. pct(1) .. " of the health you lose."
                                 or "The vampire that bit you heals for all the health you lose.", debuff = true })
    end
    if s.freeze > 0 then
        add(s.freeze, "Frozen", "gem", 5, "You can't move, dash, attack or cast.")
    else
        add(s.slow, "Slowed", "boot", 5, r < 1 and "You lose " .. pct(1) .. " of the speed a slow to "
            .. Levels.SLOW_SPEED .. " would take." or "You crawl at a move speed of " .. Levels.SLOW_SPEED .. ".")
    end
    return list
end)

return Levels
