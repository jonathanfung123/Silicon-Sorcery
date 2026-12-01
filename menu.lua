-- The start menu: its buttons, which one is selected, and drawing them.
-- It only says which button was chosen; main.lua does what the button means. The one
-- exception is Options, whose panel (options.lua) opens right here over the buttons.

local Options = require 'options'

local Menu = {}
Menu.options = Options          -- the same panel goes on the pause screen (see main.lua)

local WIDTH, HEIGHT, GAP = 260, 30, 5     -- nine buttons have to fit
local TOP = 252                 -- below the title painted on the background

local ITEMS = {
    { id = "resume",   label = "Resume", needsRun = true },
    { id = "start",    label = "Start", labelWithRun = "New game" },
    { id = "online",   label = "Online", notDev = true },     -- dev changes can't be sent
    { id = "tutorial", label = "Tutorial" },
    { id = "records",  label = "Accomplishments" },
    { id = "skins",    label = "Skins" },
    { id = "options",  label = "Options" },
    { id = "replay",   label = "Replay story", needsStory = true },
    { id = "dev",      label = "Dev tools", needsDev = true },
    { id = "quit",     label = "Quit" },
}

local selected = 1
local storySeen = false         -- "Replay story" only makes sense once it has been seen
local devMode = false           -- started with --dev
local runPaused = false         -- a run was left from the pause screen and can be resumed
local showingOptions = false    -- the options panel is open over the buttons
local OPTIONS_W = 560

local function visible()
    local list = {}
    for _, item in ipairs(ITEMS) do
        if (not item.needsStory or storySeen) and (not item.needsRun or runPaused)
            and (not item.needsDev or devMode) and (not item.notDev or not devMode) then
            table.insert(list, item)
        end
    end
    return list
end

local function rect(i)
    return (love.graphics.getWidth() - WIDTH) / 2, TOP + (i - 1) * (HEIGHT + GAP), WIDTH, HEIGHT
end

local function itemAt(x, y)
    for i in ipairs(visible()) do
        local bx, by, w, h = rect(i)
        if x >= bx and x <= bx + w and y >= by and y <= by + h then return i end
    end
end

-- Call when arriving at the menu for a fresh start
function Menu.reset()
    selected = 1
    showingOptions = false
end

-- Opens the options panel; main.lua passes the Options button here
local function openOptions()
    showingOptions = true
    Options.reset()
end

function Menu.setStorySeen(seen)
    storySeen = seen
    selected = math.min(selected, #visible())
end

-- Adds the Dev tools button
function Menu.setDev(on)
    devMode = on
end

function Menu.setRunPaused(paused)
    runPaused = paused
    selected = math.min(selected, #visible())
end

-- Returns the chosen button's id, or nil
function Menu.keypressed(key)
    if showingOptions then
        if key == "escape" or key == "backspace" then showingOptions = false
        else Options.keypressed(key) end
        return nil
    end
    local count = #visible()
    if key == "w" then
        selected = (selected - 2) % count + 1
    elseif key == "s" then
        selected = selected % count + 1
    elseif key == "return" or key == "kpenter" or key == "space" then
        if visible()[selected].id == "options" then return openOptions() end
        return visible()[selected].id
    elseif key == "t" then
        return "tutorial"
    end
end

function Menu.mousemoved(x, y)
    if showingOptions then return Options.mousemoved(x, y) end
    selected = itemAt(x, y) or selected
end

-- The Back button under the options panel
local function backRect(panelBottom)
    return (love.graphics.getWidth() - 160) / 2, panelBottom + 18, 160, HEIGHT + 4
end
local optionsBottom = 0

-- Returns the clicked button's id, or nil
function Menu.mousepressed(x, y, button)
    if button ~= 1 then return end
    if showingOptions then
        local bx, by, bw, bh = backRect(optionsBottom)
        if x >= bx and x <= bx + bw and y >= by and y <= by + bh then showingOptions = false
        else Options.mousepressed(x, y) end
        return nil
    end
    local i = itemAt(x, y)
    if i then
        selected = i
        if visible()[i].id == "options" then return openOptions() end
        return visible()[i].id
    end
end

local function drawOptions(font)
    local w = OPTIONS_W
    local x = (love.graphics.getWidth() - w) / 2
    love.graphics.setColor(0.05, 0.05, 0.08, 0.85)
    love.graphics.rectangle("fill", x - 20, TOP - 54, w + 40, 300, 12, 12)
    love.graphics.setFont(font)
    love.graphics.setColor(1, 0.82, 0.25, 1)
    love.graphics.printf("Options", x, TOP - 44, w, "center")
    local used = Options.draw(x, TOP, w, font)
    optionsBottom = TOP + used
    local bx, by, bw, bh = backRect(optionsBottom)
    love.graphics.setColor(0.08, 0.08, 0.12, 0.9)
    love.graphics.rectangle("fill", bx, by, bw, bh, 8, 8)
    love.graphics.setColor(0.55, 0.55, 0.65, 1)
    love.graphics.rectangle("line", bx, by, bw, bh, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("Back", bx, by + (bh - font:getHeight()) / 2, bw, "center")
    love.graphics.setColor(1, 1, 1, 0.7)
    love.graphics.printf("W / S choose  -  A / D change  -  Escape goes back", x - 40, by + bh + 12, w + 80, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

function Menu.draw(font)
    if showingOptions then return drawOptions(font) end
    love.graphics.setFont(font)
    for i, item in ipairs(visible()) do
        local x, y, w, h = rect(i)
        local chosen = i == selected

        if chosen then
            love.graphics.setColor(0.32, 0.25, 0.08, 0.95)
        else
            love.graphics.setColor(0.08, 0.08, 0.12, 0.85)
        end
        love.graphics.rectangle("fill", x, y, w, h, 8, 8)

        if chosen then
            love.graphics.setColor(1, 0.82, 0.25, 1)
            love.graphics.setLineWidth(3)
        else
            love.graphics.setColor(0.55, 0.55, 0.65, 1)
            love.graphics.setLineWidth(1)
        end
        love.graphics.rectangle("line", x, y, w, h, 8, 8)
        love.graphics.setLineWidth(1)

        love.graphics.setColor(1, 1, 1, 1)
        local label = runPaused and item.labelWithRun or item.label
        love.graphics.printf(label, x, y + (h - font:getHeight()) / 2, w, "center")
    end
end

return Menu
