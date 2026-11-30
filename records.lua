-- Accomplishments: totals and the best single run, overall and for each class, kept
-- in the game's save folder. main.lua reports runs, kills and cleared rounds.

local Classes = require 'classes'

local Records = {}

local FILE = "records"
-- Table columns, in the order of the class tiles
local CLASS_IDS = { "wizard", "cyber", "brawler", "warrior", "ranger", "golemancer" }

-- Overall values are saved as "totalKills", a class's as "wizard.totalKills"
local KEYS = { "totalKills", "bestKills", "totalRounds", "bestRounds" }
local CLASS_KEYS = { "runs", "totalKills", "bestKills", "totalRounds", "bestRounds" }
for _, id in ipairs(CLASS_IDS) do
    for _, key in ipairs(CLASS_KEYS) do table.insert(KEYS, id .. "." .. key) end
end

local data = {}
local runKills, runRounds = 0, 0
local dirty = false

-- Missing or damaged values count as 0
function Records.load()
    local text = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE) or ""
    local saved = {}
    for key, value in text:gmatch("([%a%.]+)=(%d+)") do saved[key] = tonumber(value) end
    for _, key in ipairs(KEYS) do data[key] = saved[key] or 0 end
    dirty = false
end

function Records.save()
    if not dirty then return end
    local lines = {}
    for _, key in ipairs(KEYS) do
        table.insert(lines, key .. "=" .. data[key])
    end
    if love.filesystem.write(FILE, table.concat(lines, "\n")) then dirty = false end
end

function Records.newRun()
    runKills, runRounds = 0, 0
end

-- Adds to a total and raises a best, both overall and for the class
local function count(classId, totalKey, bestKey, runValue)
    for _, prefix in ipairs({ "", classId .. "." }) do
        data[prefix .. totalKey] = data[prefix .. totalKey] + 1
        data[prefix .. bestKey] = math.max(data[prefix .. bestKey], runValue)
    end
    dirty = true
end

-- Called as a run's first round begins
function Records.startRun(classId)
    if Records.disabled then return end     -- dev runs don't count
    data[classId .. ".runs"] = data[classId .. ".runs"] + 1
    dirty = true
    Records.save()
end

-- Kills are only written out by Records.save(), not on every kill
function Records.addKill(classId)
    if Records.disabled then return end
    runKills = runKills + 1
    count(classId, "totalKills", "bestKills", runKills)
end

function Records.addRound(classId)
    if Records.disabled then return end
    runRounds = runRounds + 1
    count(classId, "totalRounds", "bestRounds", runRounds)
    Records.save()
end

function Records.get(key)
    return data[key]
end

local ROWS = {
    { "Runs played", "runs" },
    { "Best run (rounds)", "bestRounds" },
    { "Most kills in a run", "bestKills" },
    { "Total kills", "totalKills" },
    { "Total rounds", "totalRounds" },
}

-- Runs were only ever counted per class, so the overall figure is their sum
local function overall(key)
    if key ~= "runs" then return data[key] end
    local sum = 0
    for _, id in ipairs(CLASS_IDS) do sum = sum + data[id .. ".runs"] end
    return sum
end

-- Draws the screen's contents over whatever background is already there
local headerFonts = {}          -- by column width, so it is only made once

-- The largest font in which the longest class name fits its column
local function headerFont(width)
    if not headerFonts[width] then
        for size = 14, 8, -1 do
            headerFonts[width] = love.graphics.newFont(size)
            local widest = 0
            for _, id in ipairs(CLASS_IDS) do
                widest = math.max(widest, headerFonts[width]:getWidth(Classes.get(id).name))
            end
            if widest <= width - 4 then break end
        end
    end
    return headerFonts[width]
end

function Records.draw(titleFont, textFont)
    local screenWidth, screenHeight = love.graphics.getDimensions()
    local x, w = 40, screenWidth - 80
    local labelWidth = 150
    local columnWidth = (w - labelWidth) / (#CLASS_IDS + 1)

    love.graphics.setColor(0, 0, 0, 0.82)
    love.graphics.rectangle("fill", x - 20, 60, w + 40, screenHeight - 120, 8, 8)

    love.graphics.setFont(titleFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("ACCOMPLISHMENTS", 0, 85, screenWidth, "center")

    local function cell(text, column, y)
        love.graphics.printf(text, x + labelWidth + columnWidth * column, y, columnWidth, "center")
    end

    local y = 170
    love.graphics.setFont(headerFont(math.floor(columnWidth)))
    love.graphics.setColor(0.6, 0.85, 1, 1)
    cell("All", 0, y)
    for i, id in ipairs(CLASS_IDS) do cell(Classes.get(id).name, i, y) end
    love.graphics.rectangle("fill", x, y + 26, w, 1)
    love.graphics.setFont(textFont)
    y = y + 44

    for _, row in ipairs(ROWS) do
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.print(row[1], x, y)
        love.graphics.setColor(1, 0.85, 0.4, 1)
        cell(tostring(overall(row[2])), 0, y)
        for i, id in ipairs(CLASS_IDS) do cell(tostring(data[id .. "." .. row[2]]), i, y) end
        y = y + 40
    end

    love.graphics.setColor(1, 1, 1, 0.6)
    love.graphics.printf("Runs and class columns count only games played since class tracking was added.",
        0, y + 20, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.printf("Press Escape or click to return", 0, screenHeight - 90, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return Records
