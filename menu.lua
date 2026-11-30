-- The start menu: its buttons, which one is selected, and drawing them.
-- It only says which button was chosen; main.lua does what the button means.

local Menu = {}

local WIDTH, HEIGHT, GAP = 260, 30, 5     -- nine buttons have to fit
local TOP = 252                 -- below the title painted on the background

local ITEMS = {
    { id = "resume",   label = "Resume", needsRun = true },
    { id = "start",    label = "Start", labelWithRun = "New game" },
    { id = "online",   label = "Online", notDev = true },     -- dev changes can't be sent
    { id = "tutorial", label = "Tutorial" },
    { id = "records",  label = "Accomplishments" },
    { id = "skins",    label = "Skins" },
    { id = "replay",   label = "Replay story", needsStory = true },
    { id = "dev",      label = "Dev tools", needsDev = true },
    { id = "quit",     label = "Quit" },
}

local selected = 1
local storySeen = false         -- "Replay story" only makes sense once it has been seen
local devMode = false           -- started with --dev
local runPaused = false         -- a run was left from the pause screen and can be resumed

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
    local count = #visible()
    if key == "w" then
        selected = (selected - 2) % count + 1
    elseif key == "s" then
        selected = selected % count + 1
    elseif key == "return" or key == "kpenter" or key == "space" then
        return visible()[selected].id
    elseif key == "t" then
        return "tutorial"
    end
end

function Menu.mousemoved(x, y)
    selected = itemAt(x, y) or selected
end

-- Returns the clicked button's id, or nil
function Menu.mousepressed(x, y, button)
    if button ~= 1 then return end
    local i = itemAt(x, y)
    if i then
        selected = i
        return visible()[i].id
    end
end

function Menu.draw(font)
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
