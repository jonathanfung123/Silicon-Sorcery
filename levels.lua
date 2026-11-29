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
    { hp = 1.4, damage = 1.25, speed = 1.05, color = { 1, 0.9, 0.1 } },
    { hp = 1.8, damage = 1.50, speed = 1.10, color = { 0.2, 1, 0.2 }, effect = "poison" },
    { hp = 2.3, damage = 1.75, speed = 1.10, color = { 1, 0.15, 0.05 }, effect = "burn" },
    { hp = 2.9, damage = 2.00, speed = 1.10, color = { 0.6, 0.9, 1 }, effect = "freeze" },
}

Levels.POISON_TIME = 4
Levels.BURN_TIME = 3
Levels.DOT_PCT = 0.02           -- share of max HP lost per second to poison or burn
Levels.BURN_DAMAGE_MULT = 0.75  -- the player deals this much damage while burning
Levels.FREEZE_TIME = 1
Levels.SLOW_TIME = 3            -- slow that follows a freeze
Levels.SLOW_MULT = 0.5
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
    return { poison = 0, burn = 0, freeze = 0, slow = 0, immune = 0, poisonTick = 0, burnTick = 0 }
end

-- A hit landed from an enemy of this level
function Levels.apply(status, level)
    local effect = Levels.list[level or 1].effect
    if effect == "poison" then
        status.poison = Levels.POISON_TIME      -- restarts, never stacks
    elseif effect == "burn" then
        status.burn = Levels.BURN_TIME
    elseif effect == "freeze" and status.immune <= 0 then
        status.freeze = Levels.FREEZE_TIME
        status.slow = Levels.SLOW_TIME
        status.immune = Levels.FREEZE_TIME + Levels.SLOW_TIME + Levels.FREEZE_IMMUNITY
    end
end

-- Runs the timers; returns how many poison and burn damage ticks came due
function Levels.update(status, dt)
    local ticks = 0
    for _, name in ipairs({ "poison", "burn" }) do
        if status[name] > 0 then
            local step = math.min(dt, status[name])
            local clock = name .. "Tick"
            status[name] = status[name] - step
            -- the tick clock survives a restart, so being hit often can't delay damage
            status[clock] = status[clock] + step
            if status[clock] >= 1 - 1e-6 then
                status[clock] = status[clock] - 1
                ticks = ticks + 1
            end
            if status[name] <= 1e-6 then status[name], status[clock] = 0, 0 end
        end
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

function Levels.moveMult(status)
    if status.freeze > 0 then return 0 end
    return status.slow > 0 and Levels.SLOW_MULT or 1
end

function Levels.damageMult(status)
    return status.burn > 0 and Levels.BURN_DAMAGE_MULT or 1
end

-- What to show under the health bar, as { text, color } entries
function Levels.describe(status)
    local list = {}
    local function add(time, text, level)
        if time > 0 then
            table.insert(list, { text = text .. " " .. math.ceil(time - 1e-6) .. "s", color = Levels.list[level].color })
        end
    end
    add(status.poison, "Poisoned", 3)
    add(status.burn, "Burning", 4)
    if status.freeze > 0 then
        table.insert(list, { text = "Frozen", color = Levels.list[5].color })
    else
        add(status.slow, "Slowed", 5)
    end
    return list
end

return Levels
