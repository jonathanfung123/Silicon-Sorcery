-- Accomplishments: totals and the best single run, overall and for each class, kept
-- in the game's save folder. main.lua reports runs, kills and cleared rounds.
-- Co-op runs online have figures of their own, kept under "coop.".

local Classes = require 'classes'
local Skins = require 'skins'
local Statue = require 'statue'
local Bestiary = require 'bestiary'

local Records = {}

local FILE = "records"
-- The characters, in the order their cards are shown
local CLASS_IDS = { "wizard", "cyber", "brawler", "warrior", "ranger", "golemancer", "priest", "dwarf", "guardian" }

-- Overall values are saved as "totalKills", a class's as "wizard.totalKills"
local KEYS = { "totalKills", "bestKills", "totalRounds", "bestRounds" }
local CLASS_KEYS = { "runs", "totalKills", "bestKills", "totalRounds", "bestRounds" }
for _, id in ipairs(CLASS_IDS) do
    for _, key in ipairs(CLASS_KEYS) do table.insert(KEYS, id .. "." .. key) end
end
-- the same again for co-op
for i = 1, #KEYS do table.insert(KEYS, "coop." .. KEYS[i]) end

local view = ""             -- which figures the screen shows: "" alone, "coop." together
local TABS = { { name = "Solo", view = "", x = 300 }, { name = "Co-op", view = "coop.", x = 404 } }
local TAB_Y, TAB_W, TAB_H = 78, 96, 26

local data = {}
local runKills, runRounds = 0, 0
local dirty = false

-- Missing or damaged values count as 0
function Records.load()
    Bestiary.load()
    local text = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE) or ""
    local saved = {}
    for key, value in text:gmatch("([%a%.]+)=(%d+)") do saved[key] = tonumber(value) end
    for _, key in ipairs(KEYS) do data[key] = saved[key] or 0 end
    dirty = false
end

function Records.save()
    Bestiary.save()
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

-- Adds to a total and raises a best, both overall and for the class. `mode` is "" or "coop."
local function count(classId, totalKey, bestKey, runValue, mode)
    mode = mode or ""
    for _, prefix in ipairs({ mode, mode .. classId .. "." }) do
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

-- The same for a co-op run, which main.lua reports for the hero at this computer.
-- Kills and rounds are the pair's, put down to the character you played. These don't
-- look at Records.disabled, which is set to keep such runs out of the solo figures.
function Records.coopStart(classId)
    local key = "coop." .. classId .. ".runs"
    data[key] = data[key] + 1
    dirty = true
    Records.save()
end

function Records.coopKill(classId)
    runKills = runKills + 1
    count(classId, "totalKills", "bestKills", runKills, "coop.")
end

function Records.coopRound(classId)
    runRounds = runRounds + 1
    count(classId, "totalRounds", "bestRounds", runRounds, "coop.")
    Records.save()
end

-- The monster record (see bestiary.lua): `stat` is "seen", "killed" or "deaths"
function Records.monster(kind, level, stat)
    if Records.disabled then return end
    Bestiary.add(kind, level, stat)
end

function Records.get(key)
    return data[key]
end

local ROWS = {
    { "Runs played", "runs", "Runs" },
    { "Best run (rounds)", "bestRounds", "Best run" },
    { "Most kills in a run", "bestKills", "Most kills" },
    { "Total kills", "totalKills", "Total kills" },
    { "Total rounds", "totalRounds", "Total rounds" },
}

-- Runs were only ever counted per class, so the overall figure is their sum
local function overall(key)
    if key ~= "runs" then return data[view .. key] end
    local sum = 0
    for _, id in ipairs(CLASS_IDS) do sum = sum + data[view .. id .. ".runs"] end
    return sum
end

--
-- The screen: a trophy wall in the Hall of Glory, with a plaque for each overall
-- figure and a card for each character
--

-- skin: the class's name in skins.lua
local LOOKS = {
    wizard = { skin = "Wizard", color = { 0.45, 0.6, 1 } },
    cyber = { skin = "Cybernetic", color = { 1, 0.45, 0.35 } },
    brawler = { skin = "Brawler", color = { 0.55, 0.85, 0.95 } },
    warrior = { skin = "Warrior", color = { 0.95, 0.75, 0.35 } },
    ranger = { skin = "Ranger", color = { 0.5, 0.85, 0.45 } },
    golemancer = { skin = "Golemancer", color = { 0.75, 0.55, 1 } },
    priest = { skin = "Priest", color = { 1, 0.85, 0.45 } },
    dwarf = { skin = "Dwarf", color = { 0.85, 0.5, 0.3 } },
    guardian = { skin = "Guardian", color = { 0.6, 0.72, 0.95 } },
}

local CARD_W, CARD_GAP, CARD_TOP, CARD_H = 82, 4, 228, 298     -- nine across an 800 wide screen

local fonts, firstFrame

local function load()
    if fonts then return end
    fonts = {
        title = love.graphics.newFont(34), big = love.graphics.newFont(30),
        value = love.graphics.newFont(18), heading = love.graphics.newFont(15),
        text = love.graphics.newFont(13), small = love.graphics.newFont(11),
    }
    firstFrame = love.graphics.newQuad(0, 0, 32, 32, 64, 64)
end

local function color(r, g, b, a)
    love.graphics.setColor(r / 255, g / 255, b / 255, a or 1)
end

local function rect(x, y, w, h, r, g, b, a)
    color(r, g, b, a)
    love.graphics.rectangle("fill", x, y, w, h)
end

local function text(font, str, x, y, w)
    love.graphics.setFont(font)
    love.graphics.printf(str, x, y, w, "center")
end

local function torch(x, y, clock)
    local flicker = love.math.noise(x, clock * 7)
    color(255, 160, 50, 0.12 + 0.07 * flicker)
    love.graphics.circle("fill", x, y - 8, 40 + 8 * flicker)
    rect(x - 4, y, 8, 20, 70, 46, 30)
    rect(x - 7, y - 2, 14, 5, 40, 38, 44)
    local h = math.floor((14 + 10 * flicker) / 4) * 4
    rect(x - 6, y - 2 - h * 0.6, 12, h * 0.6, 240, 110, 30)
    rect(x - 4, y - 2 - h, 8, h * 0.6, 255, 160, 40)
    rect(x - 2, y - 2 - h * 0.7, 4, h * 0.5, 255, 230, 110)
end

local function banner(x)
    rect(x - 20, 8, 40, 5, 200, 160, 60)
    color(118, 30, 44)
    love.graphics.polygon("fill", x - 17, 13, x + 17, 13, x + 17, 92, x, 80, x - 17, 92)
    rect(x - 3, 26, 6, 28, 214, 176, 70)
    rect(x - 10, 34, 20, 6, 214, 176, 70)
end

local function drawWall(clock)
    for row = 0, 28 do
        for col = 0, 17 do
            local x, y = col * 48 - (row % 2) * 24, row * 21
            local shade = ((col * 5 + row * 11) % 4) * 3
            rect(x, y, 48, 21, 44 + shade, 37 + shade, 52 + shade)
            rect(x, y, 48, 2, 28, 23, 35)
            rect(x, y, 2, 21, 28, 23, 35)
        end
    end
    -- floor and carpet along the foot of the wall
    rect(0, 550, 800, 50, 74, 70, 82)
    rect(0, 550, 800, 4, 120, 104, 116)
    rect(0, 558, 800, 34, 128, 28, 40)
    rect(0, 561, 800, 2, 214, 176, 70)
    rect(0, 587, 800, 2, 214, 176, 70)

    banner(34)
    banner(766)
    torch(92, 66, clock)
    torch(708, 66, clock)
end

local function drawStatue(x, clock)
    love.graphics.push()
    love.graphics.translate(x, 100)
    love.graphics.scale(0.3)
    Statue.draw(0, 0, false, clock)
    love.graphics.pop()
end

-- A gold-framed dark panel
local function panel(x, y, w, h, bright)
    color(16, 12, 22, 0.94)
    love.graphics.rectangle("fill", x, y, w, h, 8, 8)
    if bright then color(255, 214, 90) else color(150, 118, 52) end
    love.graphics.setLineWidth(bright and 3 or 2)
    love.graphics.rectangle("line", x, y, w, h, 8, 8)
    love.graphics.setLineWidth(1)
    color(255, 214, 90, 0.18)
    love.graphics.rectangle("line", x + 4, y + 4, w - 8, h - 8, 5, 5)
end

local function crown(x, y)
    color(255, 214, 90)
    love.graphics.polygon("fill", x - 12, y, x - 14, y - 13, x - 6, y - 6, x, y - 15,
        x + 6, y - 6, x + 14, y - 13, x + 12, y)
    rect(x - 12, y, 24, 4, 214, 166, 40)
end

-- The class with the most rounds in one run (kills break a tie), or nil before any
local function champion()
    local best, bestScore = nil, 0
    for _, id in ipairs(CLASS_IDS) do
        local score = data[view .. id .. ".bestRounds"] * 1000000 + data[view .. id .. ".bestKills"]
        if score > bestScore then best, bestScore = id, score end
    end
    return best
end

local function drawCard(id, x, isChampion)
    local look = LOOKS[id]
    local mine = view .. id .. "."
    local played = data[mine .. "runs"] + data[mine .. "totalKills"] + data[mine .. "totalRounds"] > 0
    panel(x, CARD_TOP, CARD_W, CARD_H, isChampion)

    love.graphics.setColor(look.color)
    -- the longest name is a little too wide for the heading font
    local name = Classes.get(id).name
    local font = fonts.heading:getWidth(name) <= CARD_W - 12 and fonts.heading or fonts.text
    text(font, name, x, CARD_TOP + 9, CARD_W)

    -- the character in the skin you have equipped, dimmed until first played
    local cx = x + CARD_W / 2
    color(0, 0, 0, 0.5)
    love.graphics.ellipse("fill", cx, CARD_TOP + 105, 30, 7)
    rect(cx - 24, CARD_TOP + 103, 48, 6, 130, 122, 138)
    if played then love.graphics.setColor(1, 1, 1, 1) else love.graphics.setColor(0.3, 0.3, 0.38, 1) end
    love.graphics.draw(Skins.equipped(look.skin).sprites[1].preview.image, firstFrame, cx - 40, CARD_TOP + 27, 0, 2.5, 2.5)
    if isChampion then crown(x + CARD_W - 20, CARD_TOP + 44) end

    local y = CARD_TOP + 115
    for _, row in ipairs(ROWS) do
        rect(x + 12, y, CARD_W - 24, 1, 150, 118, 52, 0.45)
        color(190, 180, 200)
        text(fonts.small, row[3], x, y + 3, CARD_W)
        if played then color(255, 224, 130) else color(120, 110, 130) end
        text(fonts.value, tostring(data[mine .. row[2]]), x, y + 15, CARD_W)
        y = y + 36
    end
end

local function switch(to)
    view = to or (view == "" and "coop." or "")
end

-- Returns "close" for the keys that leave the screen
function Records.keypressed(key)
    if key == "tab" or key == "a" or key == "d" or key == "left" or key == "right" then
        switch()
    elseif key == "escape" or key == "backspace" or key == "return" or key == "kpenter" or key == "space" then
        return "close"
    end
end

-- A click on a tab shows it; anywhere else returns "close"
function Records.mousepressed(x, y)
    for _, tab in ipairs(TABS) do
        if x >= tab.x and x <= tab.x + TAB_W and y >= TAB_Y and y <= TAB_Y + TAB_H then
            switch(tab.view)
            return
        end
    end
    return "close"
end

-- Draws the whole screen, background included
function Records.draw()
    load()
    local clock = love.timer.getTime()
    drawWall(clock)

    drawStatue(196, clock)
    drawStatue(604, clock)
    color(0, 0, 0, 0.8)
    text(fonts.title, "ACCOMPLISHMENTS", 3, 41, 800)
    color(255, 224, 130)
    text(fonts.title, "ACCOMPLISHMENTS", 0, 38, 800)

    for _, tab in ipairs(TABS) do
        local shown = view == tab.view
        panel(tab.x, TAB_Y, TAB_W, TAB_H, shown)
        if shown then color(255, 224, 130) else color(170, 160, 185) end
        text(fonts.heading, tab.name, tab.x, TAB_Y + 4, TAB_W)
    end

    -- overall figures
    for i, row in ipairs(ROWS) do
        local x = 20 + (i - 1) * 153
        panel(x, 112, 148, 78)
        color(255, 224, 130)
        text(fonts.big, tostring(overall(row[2])), x, 120, 148)
        color(220, 212, 230)
        text(fonts.text, row[1], x, 163, 148)
    end

    color(240, 214, 140)
    text(fonts.heading, "BY CHARACTER", 0, 201, 800)
    rect(20, 209, 320, 2, 150, 118, 52)
    rect(460, 209, 320, 2, 150, 118, 52)

    local best = champion()
    for i, id in ipairs(CLASS_IDS) do
        drawCard(id, 18 + (i - 1) * (CARD_W + CARD_GAP), id == best)
    end

    color(255, 255, 255, 0.55)
    text(fonts.small, view == "" and "Runs and character cards count only games played since class tracking was added."
        or "Online runs with a partner. Kills and rounds are the two of yours together.", 0, 531, 800)
    color(255, 255, 255)
    text(fonts.text, "Tab switches between Solo and Co-op  -  Escape or click to return", 0, 567, 800)
    love.graphics.setColor(1, 1, 1, 1)
end

return Records
