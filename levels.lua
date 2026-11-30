-- Monster levels: how much harder each one is, how it looks, how many appear in a
-- wave, and the effects their hits leave on the player.

local Levels = {}

local ROUNDS_PER_LEVEL = 5      -- a new level joins every this many rounds
local NEWEST_SHARE = 0.20       -- share of a wave the newest level starts with
local NEWEST_STEP = 0.10        -- growing by this each round
local NEWEST_MAX = 0.60

-- hp, damage and speed multiply the round's values; color is the sheen
Levels.list = {
    { hp = 1.0, damage = 1.00, speed = 1.00 },
    { hp = 1.4, damage = 1.25, speed = 1.35, color = { 1, 0.9, 0.1 }, effect = "shock" },
    { hp = 1.8, damage = 1.50, speed = 1.10, color = { 0.2, 1, 0.2 }, effect = "poison" },
    { hp = 2.3, damage = 1.75, speed = 1.10, color = { 1, 0.15, 0.05 }, effect = "burn" },
    { hp = 2.9, damage = 2.00, speed = 1.10, color = { 0.6, 0.9, 1 }, effect = "freeze" },
}

-- Poison, burn and shock: each hit adds time, up to MAX_TIME. Once there, every further
-- hit refreshes it and adds a stack, which makes it STACK_STEP stronger until it wears off.
Levels.POISON_TIME = 4
Levels.BURN_TIME = 3
Levels.SHOCK_TIME = 4
Levels.MAX_TIME = 10
Levels.STACK_STEP = 0.01
Levels.DOT_PCT = 0.04           -- share of max HP lost per second to poison or burn
Levels.PLAYER_POISON_PCT = 0.03 -- ...but poison is weaker on the player than on monsters
Levels.DOT_TAKEN_BONUS = 0.5    -- poison and burn each make hits on the player this much stronger
Levels.BURN_DAMAGE_MULT = 0.75  -- the player deals this much damage while burning
Levels.SHOCK_DAMAGE_MULT = 0.5  -- and this much while shocked
Levels.MIN_DAMAGE_MULT = 0.1    -- shock stacks can't take it below this
Levels.FREEZE_TIME = 1
Levels.SLOW_TIME = 5            -- slow that follows a freeze
Levels.SLOW_SPEED = 5           -- move speed while slowed, whatever the player's bonuses
Levels.FREEZE_IMMUNITY = 2      -- after the slow ends, before another freeze can happen

-- The highest level that appears in a round
function Levels.newest(round)
    return math.min(#Levels.list, 1 + math.floor((math.max(1, round) - 1) / ROUNDS_PER_LEVEL))
end

-- How many of each level a wave of `size` holds: { [level] = count }.
-- The newest takes a growing share; older ones split the rest, higher ones getting more.
function Levels.counts(round, size)
    local newest = Levels.newest(round)
    local counts = {}
    if newest == 1 then
        counts[1] = size
        return counts
    end

    local since = round - ((newest - 1) * ROUNDS_PER_LEVEL + 1)
    local share = math.min(NEWEST_MAX, NEWEST_SHARE + NEWEST_STEP * since)
    counts[newest] = math.floor(size * share + 0.5)

    local rest = size - counts[newest]
    local weights = newest * (newest - 1) / 2      -- 1 + 2 + ... + (newest - 1)
    local left = rest
    for level = 1, newest - 1 do
        counts[level] = math.floor(rest * level / weights)
        left = left - counts[level]
    end
    -- rounding leftovers go to the highest of the older levels
    counts[newest - 1] = counts[newest - 1] + left
    return counts
end

-- One level per enemy of the wave, in random order
function Levels.queue(round, size)
    local queue = {}
    for level, count in pairs(Levels.counts(round, size)) do
        for _ = 1, count do table.insert(queue, level) end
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
             poisonTick = 0, burnTick = 0,
             poisonStacks = 0, burnStacks = 0, shockStacks = 0 }
end

local function build(status, name, time)
    if status[name .. "Maxed"] then
        status[name .. "Stacks"] = status[name .. "Stacks"] + 1
        status[name] = Levels.MAX_TIME
    else
        status[name] = math.min(Levels.MAX_TIME, status[name] + time)
        status[name .. "Maxed"] = status[name] >= Levels.MAX_TIME
    end
end

-- One dose of poison, as an enemy's hit gives the player (Spreading Plague uses it on enemies)
function Levels.poison(status)
    build(status, "poison", Levels.POISON_TIME)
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
        status.freeze = Levels.FREEZE_TIME
        status.slow = Levels.SLOW_TIME
        status.immune = Levels.FREEZE_TIME + Levels.SLOW_TIME + Levels.FREEZE_IMMUNITY
    end
end

local function expire(status, name)
    status[name], status[name .. "Stacks"], status[name .. "Maxed"] = 0, 0, false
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
                table.insert(ticks, base + Levels.STACK_STEP * status[name .. "Stacks"])
            end
            if status[name] <= 1e-6 then
                expire(status, name)
                status[clock] = 0
            end
        end
    end

    if status.shock > 0 then
        status.shock = status.shock - dt
        if status.shock <= 1e-6 then expire(status, "shock") end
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

-- The player's move speed after any freeze or slow
function Levels.moveSpeed(status, speed)
    if status.freeze > 0 then return 0 end
    return status.slow > 0 and math.min(speed, Levels.SLOW_SPEED) or speed
end

-- Multiplies the damage the player deals
function Levels.damageMult(status)
    local mult = status.burn > 0 and Levels.BURN_DAMAGE_MULT or 1
    if status.shock > 0 then
        mult = mult * (Levels.SHOCK_DAMAGE_MULT - Levels.STACK_STEP * status.shockStacks)
    end
    return math.max(Levels.MIN_DAMAGE_MULT, mult)
end

-- Multiplies the damage of hits on the player; poison and burn add together
function Levels.takenMult(status)
    local mult = 1
    for _, name in ipairs({ "poison", "burn" }) do
        if status[name] > 0 then
            mult = mult + Levels.DOT_TAKEN_BONUS + Levels.STACK_STEP * status[name .. "Stacks"]
        end
    end
    return mult
end

-- What to show under the health bar, as { text, color } entries
function Levels.describe(status)
    local list = {}
    local function add(time, text, level, stacks)
        if time > 0 then
            text = text .. " " .. math.ceil(time - 1e-6) .. "s"
            if (stacks or 0) > 0 then text = text .. " +" .. math.floor(stacks * Levels.STACK_STEP * 100 + 0.5) .. "%" end
            table.insert(list, { text = text, color = Levels.list[level].color })
        end
    end
    add(status.shock, "Shocked", 2, status.shockStacks)
    add(status.poison, "Poisoned", 3, status.poisonStacks)
    add(status.burn, "Burning", 4, status.burnStacks)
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

return Levels
