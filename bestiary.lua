-- The record of monsters: for each one how many have been seen and killed, and how
-- often it has ended a run. Kept in its own file in the game's save folder. records.lua
-- loads, saves and reports to it, so dev runs don't count here either.

local Bestiary = {}

local FILE = "bestiary"
local STATS = { "seen", "killed", "deaths" }

-- Rows of the Hall of the Fallen's screen. Grunts, shooters, tanks, vampires and
-- bosses have one entry for each monster level (their designs are in monsters.lua);
-- shooters and tanks wear the grunt's design. The rest have one entry each.
local MINIONS = { "Sentry Drone", "Chrome Trooper", "Scrap Ghoul", "Furnace Imp", "Cryo Sentinel" }

local function levelled(label, kind, names, suffix)
    local row = { label = label }
    for level, name in ipairs(names) do
        table.insert(row, { id = kind .. "." .. level, kind = kind, level = level, name = name,
                            full = suffix and name .. " (" .. suffix .. ")" or name })
    end
    return row
end

local function single(kind, name)
    return { id = kind, kind = kind, level = 1, name = name, full = name }
end

Bestiary.rows = {
    levelled("Grunts", "grunt", MINIONS),
    levelled("Shooters", "shooter", MINIONS, "shooter"),
    levelled("Tanks", "tank", MINIONS, "tank"),
    levelled("Vampires", "vampire",
        { "Count", "Storm Baron", "Nosferatu", "Blood Lord", "Frost Countess" }),
    levelled("Bosses", "boss",
        { "Hollow Warden", "The Overlord", "Iron Demon", "Magma Colossus", "Frost Warden" }),
    { label = "Sludges",                -- acid, fire and ice: monster levels 3 to 5
      { id = "sludge.3", kind = "sludge", level = 3, name = "Acid Sludge", full = "Acid Sludge" },
      { id = "sludge.4", kind = "sludge", level = 4, name = "Fire Sludge", full = "Fire Sludge" },
      { id = "sludge.5", kind = "sludge", level = 5, name = "Ice Sludge", full = "Ice Sludge" } },
    { label = "Others", single("bat", "Bat"), single("worm", "Sand Worm"), single("mummy", "Mummy"),
      single("darkmage", "Dark Mage"), single("mechamage", "Mecha Mage") },
}

-- The kills each medal takes; bosses are far rarer
Bestiary.MEDALS = { "Bronze", "Silver", "Gold" }
local NEEDED = { 10, 100, 500 }
local BOSS_NEEDED = { 1, 5, 25 }
local ONE_ENTRY = { bat = true, worm = true, mummy = true, darkmage = true, mechamage = true }

local data = {}
local dirty = false

local function idFor(kind, level)
    return ONE_ENTRY[kind] and kind or kind .. "." .. (level or 1)
end

local function eachEntry(fn)
    for _, row in ipairs(Bestiary.rows) do
        for _, entry in ipairs(row) do fn(entry) end
    end
end

-- Missing or damaged values count as 0
function Bestiary.load()
    local text = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE) or ""
    local saved = {}
    for key, value in text:gmatch("([%a%d%.]+)=(%d+)") do saved[key] = tonumber(value) end
    data = {}
    eachEntry(function(entry)
        data[entry.id] = {}
        for _, stat in ipairs(STATS) do data[entry.id][stat] = saved[entry.id .. "." .. stat] or 0 end
    end)
    dirty = false
end

function Bestiary.save()
    if not dirty then return end
    local lines = {}
    eachEntry(function(entry)
        for _, stat in ipairs(STATS) do
            local value = data[entry.id][stat]
            if value > 0 then table.insert(lines, entry.id .. "." .. stat .. "=" .. value) end
        end
    end)
    if love.filesystem.write(FILE, table.concat(lines, "\n")) then dirty = false end
end

-- `stat` is "seen", "killed" or "deaths" (it killed you). Written out by save().
function Bestiary.add(kind, level, stat)
    local counts = data[idFor(kind, level)]
    if not counts then return end
    counts[stat] = counts[stat] + 1
    dirty = true
end

function Bestiary.get(entry)
    return data[entry.id]
end

-- Anything you have seen, killed or died to counts as met
function Bestiary.met(entry)
    local counts = data[entry.id]
    return counts.seen + counts.killed + counts.deaths > 0
end

-- The medal earned (0 for none, up to 3) and the kills the next one takes, if any
function Bestiary.medal(entry)
    local needed = entry.kind == "boss" and BOSS_NEEDED or NEEDED
    local killed, earned = data[entry.id].killed, 0
    while needed[earned + 1] and killed >= needed[earned + 1] do earned = earned + 1 end
    return earned, needed[earned + 1]
end

return Bestiary
