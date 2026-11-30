-- The class selection screen: one tile per class. It only says which tile was
-- picked; the choices themselves (and what they do) are in scripts/intro.ink.

local anim8 = require 'libraries/anim8'

local ClassPick = {}

-- In the same order as the choices in scripts/intro.ink
local CLASSES = {
    {
        name = "Wizard",
        color = { 0.45, 0.6, 1 },
        sprite = "sprites/starter_wizard.png",
        projectile = "sprites/fireball.png",
        weapon = "Wand",
        weaponText = "Shoots toward your cursor twice a second. Magic damage.",
        classText = "You trust the old magic. Upgrades boost magic, not physical.",
    },
    {
        name = "Gunslinger",
        skin = "Cybernetic",    -- the name skins.lua and the skill pool use
        color = { 1, 0.45, 0.35 },
        sprite = "sprites/cyber_enforcer.png",
        projectile = "sprites/simple_bullet.png",
        weapon = "Gun",
        weaponText = "Shoots toward your cursor twice a second. Physical damage.",
        classText = "You embrace the machines. Upgrades boost physical, not magic.",
    },
    {
        name = "Brawler",
        color = { 0.55, 0.85, 0.95 },
        sprite = "sprites/brawler.png",
        projectile = "sprites/fist.png",
        still = true,
        weapon = "Fists",
        weaponText = "Fast punches up close; every third hits hard. Your dash hurts too.",
        classText = "Metal arms, no gun. 190 HP and armor. Physical damage.",
    },
    {
        name = "Warrior",
        color = { 0.95, 0.75, 0.35 },
        sprite = "sprites/warrior.png",
        projectile = "sprites/sword.png",
        still = true,           -- a single picture, not a two frame shot
        weapon = "Sword",
        weaponText = "Swings in a wide arc toward your cursor. Heavy physical damage.",
        classText = "Tough, with 220 HP and armor. Never shoots. Learns its own skills.",
    },
    {
        name = "Ranger",
        color = { 0.5, 0.85, 0.45 },
        sprite = "sprites/ranger.png",
        projectile = "sprites/arrow.png",
        weapon = "Bow",
        weaponText = "Fast arrows toward your cursor. Physical damage.",
        classText = "Explosive and ice arrows. Masteries add arrows and bounces.",
    },
    {
        name = "Golemancer",
        color = { 0.75, 0.55, 1 },
        sprite = "sprites/golemancer.png",
        projectile = "sprites/orb.png",
        weapon = "Focus",
        weaponText = "Magic orbs toward your cursor. Magic damage.",
        classText = "Summons golems that fight beside her and buff allies.",
    },
}

local MAX_WIDTH, HEIGHT, GAP = 185, 440, 8   -- tiles narrow to fit them all across
local EDGE = 8                  -- space kept at the sides of the screen
local TOP = 90
local INPUT_DELAY = 0.4         -- so skipping through the story can't pick a class by accident

local WEAPON_TOP = 190          -- where the text starts, below the tile's top
local HEADING_STEP = 26         -- a heading, down to its text
local SECTION_GAP = 14

local BACK = { x = 10, y = 30, w = 84, h = 32 }    -- the button back to the main menu

local selected = 1
local overBack = false
local openedAt = 0
local titleFont, nameFont, headingFont, textFont, footerFont
local classTop                  -- where the Class section starts, the same on every tile

local function load()
    if titleFont then return end
    titleFont = love.graphics.newFont(34)
    headingFont = love.graphics.newFont(17)
    footerFont = love.graphics.newFont(14)

    for _, c in ipairs(CLASSES) do
        -- separate copies, so the sharp scaling here doesn't change how they look in game
        c.spriteImage = love.graphics.newImage(c.sprite)
        c.spriteImage:setFilter("nearest", "nearest")
        local grid = anim8.newGrid(32, 32, c.spriteImage:getDimensions())
        c.spriteAnimation = anim8.newAnimation(grid('1-2', 1, '1-2', 2), 0.2)

        c.shotImage = love.graphics.newImage(c.projectile)
        c.shotImage:setFilter("nearest", "nearest")
        local shotGrid = anim8.newGrid(32, 32, c.shotImage:getDimensions())
        c.shotAnimation = anim8.newAnimation(shotGrid(1, c.still and 1 or '1-2'), 0.1)
    end
end

local function rect(i)
    local screen = love.graphics.getWidth()
    local width = math.min(MAX_WIDTH, (screen - 2 * EDGE - (#CLASSES - 1) * GAP) / #CLASSES)
    local total = #CLASSES * width + (#CLASSES - 1) * GAP
    return (screen - total) / 2 + (i - 1) * (width + GAP), TOP, width, HEIGHT
end

-- Picks the largest fonts that fit the tiles, however many classes there are, and
-- places the Class section below the longest weapon description
local function fit()
    local _, _, width = rect(1)
    for size = 20, 10, -1 do        -- the longest name must fit inside its tile
        nameFont = love.graphics.newFont(size)
        local widest = 0
        for _, c in ipairs(CLASSES) do widest = math.max(widest, nameFont:getWidth(c.name)) end
        if widest <= width - 10 then break end
    end
    for size = 14, 9, -1 do
        textFont = love.graphics.newFont(size)
        local weaponLines, classLines = 0, 0
        for _, c in ipairs(CLASSES) do
            local _, weapon = textFont:getWrap(c.weaponText, width - 18)
            local _, class = textFont:getWrap(c.classText, width - 18)
            weaponLines, classLines = math.max(weaponLines, #weapon), math.max(classLines, #class)
        end
        local line = textFont:getHeight()
        classTop = WEAPON_TOP + HEADING_STEP + weaponLines * line + SECTION_GAP
        if classTop + HEADING_STEP + classLines * line <= HEIGHT - 8 then break end
    end
end

local function tileAt(x, y)
    for i in ipairs(CLASSES) do
        local tx, ty, w, h = rect(i)
        if x >= tx and x <= tx + w and y >= ty and y <= ty + h then return i end
    end
end

local function onBack(x, y)
    return x >= BACK.x and x <= BACK.x + BACK.w and y >= BACK.y and y <= BACK.y + BACK.h
end

local function ready()
    return love.timer.getTime() - openedAt >= INPUT_DELAY
end

-- Changes a class's picture, for skins. Takes effect at the next open().
function ClassPick.setSprite(name, path, shot)
    for _, c in ipairs(CLASSES) do
        if (c.skin or c.name) == name and c.sprite ~= path then
            c.sprite = path
            c.projectile = shot or c.projectile
            titleFont = nil         -- makes load() read the pictures again
        end
    end
end

function ClassPick.open()
    load()
    fit()
    selected = 1
    overBack = false
    openedAt = love.timer.getTime()
end

function ClassPick.update(dt)
    for _, c in ipairs(CLASSES) do
        c.spriteAnimation:update(dt)
        c.shotAnimation:update(dt)
    end
end

-- Returns the picked tile's number, or nil
function ClassPick.keypressed(key)
    if key == "a" or key == "w" then
        selected = (selected - 2) % #CLASSES + 1
    elseif key == "d" or key == "s" then
        selected = selected % #CLASSES + 1
    elseif (key == "return" or key == "kpenter" or key == "space") and ready() then
        return selected
    end
end

function ClassPick.mousemoved(x, y)
    overBack = onBack(x, y)
    selected = tileAt(x, y) or selected
end

-- Returns the clicked tile's number, "back" for the Back button, or nil
function ClassPick.mousepressed(x, y, button)
    if button ~= 1 or not ready() then return end
    if onBack(x, y) then return "back" end
    local i = tileAt(x, y)
    if i then selected = i end
    return i
end

local function drawTile(i, c)
    local x, y, w, h = rect(i)
    local chosen = i == selected

    if chosen then
        love.graphics.setColor(0.18, 0.15, 0.08, 0.97)
    else
        love.graphics.setColor(0.08, 0.08, 0.12, 0.94)
    end
    love.graphics.rectangle("fill", x, y, w, h, 12, 12)
    if chosen then
        love.graphics.setColor(1, 0.82, 0.25, 1)
        love.graphics.setLineWidth(4)
    else
        love.graphics.setColor(0.45, 0.45, 0.55, 1)
        love.graphics.setLineWidth(2)
    end
    love.graphics.rectangle("line", x, y, w, h, 12, 12)
    love.graphics.setLineWidth(1)

    -- icon: the character, with the weapon's shot beside it, on a light panel
    -- so the black blaster and bullet show up
    love.graphics.setColor(0.72, 0.75, 0.82, 1)
    love.graphics.rectangle("fill", x + 8, y + 16, w - 16, 132, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
    local scale = math.min(3, (w - 24) / 52)        -- the character and its shot, side by side
    c.spriteAnimation:draw(c.spriteImage, x + w / 2 - 26 * scale, y + 82 - 16 * scale, 0, scale, scale)
    c.shotAnimation:draw(c.shotImage, x + w / 2 + 8 * scale, y + 82 - 9 * scale, 0, scale * 0.55, scale * 0.55)

    love.graphics.setFont(nameFont)
    love.graphics.setColor(c.color)
    love.graphics.printf(c.name, x, y + 158, w, "center")

    local tx, tw = x + 10, w - 18
    local function section(top, heading, text)
        love.graphics.setFont(headingFont)
        love.graphics.setColor(1, 0.85, 0.4, 1)
        love.graphics.printf(heading, tx, top, tw, "left")
        love.graphics.setFont(textFont)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf(text, tx, top + HEADING_STEP, tw, "left")
    end
    section(y + WEAPON_TOP, c.weapon, c.weaponText)
    section(y + classTop, "Class", c.classText)
end

function ClassPick.draw()
    local screenWidth = love.graphics.getWidth()

    love.graphics.setFont(titleFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("Choose your class", 0, 28, screenWidth, "center")

    for i, c in ipairs(CLASSES) do drawTile(i, c) end

    love.graphics.setColor(0.08, 0.08, 0.12, 0.94)
    love.graphics.rectangle("fill", BACK.x, BACK.y, BACK.w, BACK.h, 8, 8)
    if overBack then love.graphics.setColor(1, 0.82, 0.25, 1) else love.graphics.setColor(0.45, 0.45, 0.55, 1) end
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", BACK.x, BACK.y, BACK.w, BACK.h, 8, 8)
    love.graphics.setLineWidth(1)
    love.graphics.setFont(footerFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("Back", BACK.x, BACK.y + (BACK.h - footerFont:getHeight()) / 2, BACK.w, "center")

    love.graphics.setFont(footerFont)
    love.graphics.setColor(1, 1, 1, 0.9)
    love.graphics.printf("Each class learns its own skills.", 0, TOP + HEIGHT + 14, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 0.6)
    love.graphics.printf("Click a tile, or use A / D then Enter. Escape goes back.", 0, TOP + HEIGHT + 38, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return ClassPick
