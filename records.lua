-- Accomplishments: totals across every run and the best single run, kept in the
-- game's save folder. main.lua reports kills and cleared rounds as they happen.

local Records = {}

local FILE = "records"
local KEYS = { "totalKills", "bestKills", "totalRounds", "bestRounds" }

local data = { totalKills = 0, bestKills = 0, totalRounds = 0, bestRounds = 0 }
local runKills, runRounds = 0, 0
local dirty = false

-- Missing or damaged values count as 0
function Records.load()
    local text = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE) or ""
    for _, key in ipairs(KEYS) do
        data[key] = tonumber(text:match(key .. "=(%d+)")) or 0
    end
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

-- Kills are only written out by Records.save(), not on every kill
function Records.addKill()
    if Records.disabled then return end     -- dev runs don't count
    runKills = runKills + 1
    data.totalKills = data.totalKills + 1
    data.bestKills = math.max(data.bestKills, runKills)
    dirty = true
end

function Records.addRound()
    if Records.disabled then return end
    runRounds = runRounds + 1
    data.totalRounds = data.totalRounds + 1
    data.bestRounds = math.max(data.bestRounds, runRounds)
    dirty = true
    Records.save()
end

function Records.get(key)
    return data[key]
end

local SECTIONS = {
    { title = "Kills",
      rows = { { "Total, all runs", "totalKills" }, { "Most in one run", "bestKills" } } },
    { title = "Rounds cleared",
      rows = { { "Total, all runs", "totalRounds" }, { "Most in one run", "bestRounds" } } },
}

-- Draws the screen's contents over whatever background is already there
function Records.draw(titleFont, textFont)
    local screenWidth, screenHeight = love.graphics.getDimensions()
    local x, w = 150, screenWidth - 300

    love.graphics.setColor(0, 0, 0, 0.82)
    love.graphics.rectangle("fill", x - 30, 60, w + 60, screenHeight - 120, 8, 8)

    love.graphics.setFont(titleFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("ACCOMPLISHMENTS", 0, 85, screenWidth, "center")

    local y = 160
    for _, section in ipairs(SECTIONS) do
        love.graphics.setFont(titleFont)
        love.graphics.setColor(0.6, 0.85, 1, 1)
        love.graphics.print(section.title, x, y)
        y = y + 42
        for _, row in ipairs(section.rows) do
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.print(row[1], x + 20, y)
            love.graphics.setColor(1, 0.85, 0.4, 1)
            love.graphics.printf(tostring(data[row[2]]), x, y, w, "right")
            y = y + 34
        end
        y = y + 24
    end

    love.graphics.setFont(textFont)
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.printf("Press Escape or click to return", 0, screenHeight - 90, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return Records
