-- Looks for the Cybernetic character: which one is picked (kept in the game's save
-- folder) and the screen for picking it. A skin changes nothing but the picture.

local anim8 = require 'libraries/anim8'

local Skins = {}

local FILE = "skin"

local LIST = {
    { id = "original",     name = "Original",     path = "sprites/cyber_wizard.png" },
    { id = "visor",        name = "Visor",        path = "sprites/cyber_wizard_visor.png" },
    { id = "half_machine", name = "Half Machine", path = "sprites/cyber_wizard_half_machine.png" },
    { id = "neon_hood",    name = "Neon Hood",    path = "sprites/cyber_wizard_neon_hood.png" },
}

local WIDTH, HEIGHT, GAP = 170, 240, 20
local TOP = 170
local BACK_W, BACK_H, BACK_TOP = 200, 40, 470

local equipped = 1
local selected = 1              -- a tile's number, or #LIST + 1 for the Back button
local titleFont, textFont

local function sprite(path, nearest)
    local image = love.graphics.newImage(path)
    if nearest then image:setFilter("nearest", "nearest") end
    local grid = anim8.newGrid(32, 32, image:getDimensions())
    return { image = image, animation = anim8.newAnimation(grid('1-2', 1, '1-2', 2), 0.2) }
end

-- Call after the save folder has been named
function Skins.load()
    titleFont = love.graphics.newFont(34)
    textFont = love.graphics.newFont(18)

    local saved = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE)
    equipped = 1
    for i, skin in ipairs(LIST) do
        skin.game = sprite(skin.path)
        skin.preview = sprite(skin.path, true)      -- sharp when drawn large
        if skin.id == saved then equipped = i end
    end
end

-- The picked look, for drawing in game
function Skins.current()
    return LIST[equipped].game
end

function Skins.currentPath()
    return LIST[equipped].path
end

function Skins.open()
    selected = equipped
end

function Skins.update(dt)
    for _, skin in ipairs(LIST) do skin.preview.animation:update(dt) end
end

local function rect(i)
    if i > #LIST then
        return (love.graphics.getWidth() - BACK_W) / 2, BACK_TOP, BACK_W, BACK_H
    end
    local total = #LIST * WIDTH + (#LIST - 1) * GAP
    return (love.graphics.getWidth() - total) / 2 + (i - 1) * (WIDTH + GAP), TOP, WIDTH, HEIGHT
end

local function itemAt(x, y)
    for i = 1, #LIST + 1 do
        local rx, ry, w, h = rect(i)
        if x >= rx and x <= rx + w and y >= ry and y <= ry + h then return i end
    end
end

local function choose(i)
    if i > #LIST then return "back" end
    equipped = i
    love.filesystem.write(FILE, LIST[i].id)     -- if it fails, the pick just isn't remembered
    return "equipped"
end

-- Returns "equipped", "back" or nil
function Skins.keypressed(key)
    local count = #LIST + 1
    if key == "a" or key == "left" or key == "w" then
        selected = (selected - 2) % count + 1
    elseif key == "d" or key == "right" or key == "s" then
        selected = selected % count + 1
    elseif key == "return" or key == "kpenter" or key == "space" then
        return choose(selected)
    elseif key == "escape" then
        return "back"
    end
end

function Skins.mousemoved(x, y)
    selected = itemAt(x, y) or selected
end

-- Returns "equipped", "back" or nil
function Skins.mousepressed(x, y, button)
    if button ~= 1 then return end
    local i = itemAt(x, y)
    if i then
        selected = i
        return choose(i)
    end
end

local function panel(i)
    local x, y, w, h = rect(i)
    local chosen = i == selected
    if chosen then
        love.graphics.setColor(0.18, 0.15, 0.08, 0.97)
    else
        love.graphics.setColor(0.08, 0.08, 0.12, 0.94)
    end
    love.graphics.rectangle("fill", x, y, w, h, 10, 10)
    if chosen then
        love.graphics.setColor(1, 0.82, 0.25, 1)
        love.graphics.setLineWidth(4)
    else
        love.graphics.setColor(0.45, 0.45, 0.55, 1)
        love.graphics.setLineWidth(2)
    end
    love.graphics.rectangle("line", x, y, w, h, 10, 10)
    love.graphics.setLineWidth(1)
    return x, y, w, h
end

-- Draws the screen's contents over whatever background is already there
function Skins.draw()
    local screenWidth = love.graphics.getWidth()

    love.graphics.setColor(0, 0, 0, 0.82)
    love.graphics.rectangle("fill", 10, 60, screenWidth - 20, 480, 8, 8)

    love.graphics.setFont(titleFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("CYBERNETIC SKINS", 0, 90, screenWidth, "center")

    for i, skin in ipairs(LIST) do
        local x, y, w = panel(i)
        -- a light backing, so the dark skins show up
        love.graphics.setColor(0.72, 0.75, 0.82, 1)
        love.graphics.rectangle("fill", x + 12, y + 12, w - 24, 150, 8, 8)
        love.graphics.setColor(1, 1, 1, 1)
        skin.preview.animation:draw(skin.preview.image, x + w / 2 - 64, y + 23, 0, 4, 4)

        love.graphics.setFont(textFont)
        love.graphics.printf(skin.name, x, y + 176, w, "center")
        if i == equipped then
            love.graphics.setColor(0.4, 1, 0.5, 1)
            love.graphics.printf("Equipped", x, y + 205, w, "center")
        end
    end

    local x, y, w, h = panel(#LIST + 1)
    love.graphics.setFont(textFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("Back", x, y + (h - textFont:getHeight()) / 2, w, "center")

    love.graphics.setColor(1, 1, 1, 0.7)
    love.graphics.printf("Click a skin, or use A / D then Enter. Escape returns.", 0, 428, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return Skins
