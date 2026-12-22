-- Looks for each class: which one is picked (kept in the game's save folder)
-- and the screen for picking it. A skin changes nothing but the picture.

local anim8 = require 'libraries/anim8'

local Skins = {}

local FILE = "skin"             -- one "Class=skin_id" line per class

-- `sprites` maps main.lua's sprite keys to pictures. The first one is shown on the
-- class tile. The Wizard has two: "starter" (stick) and "Wizard" (staff).
local function wizardSkin(id, name, suffix)
    return { id = id, name = name, sprites = {
        { key = "starter", path = "sprites/starter_wizard" .. suffix .. ".png" },
        { key = "Wizard",  path = "sprites/wizard" .. suffix .. ".png" },
    } }
end

local function oneSkin(key, id, name, path)
    return { id = id, name = name, sprites = { { key = key, path = "sprites/" .. path .. ".png" } } }
end

-- A Gunslinger skin: besides its sheet (holding the gun), one for each other weapon,
-- named after it (see gun.lua's Gun.look)
local GUN_LOOKS = { "machine", "launcher", "siege" }
local function gunSkin(id, name, path)
    local skin = oneSkin("Cybernetic", id, name, path)
    for _, look in ipairs(GUN_LOOKS) do
        table.insert(skin.sprites, { key = "Cybernetic_" .. look, path = "sprites/" .. path .. "_" .. look .. ".png",
                                     variant = true })      -- not shown on the skin screen
    end
    return skin
end

-- `glove` and `band` are the colors of its fists; `shot` is the fist on the class tile
local function brawlerSkin(id, name, suffix, glove, band)
    local skin = oneSkin("Brawler", id, name, "brawler" .. suffix)
    skin.glove, skin.band, skin.shot = glove, band, "sprites/fist" .. suffix .. ".png"
    return skin
end

local CLASSES = {
    { name = "Wizard", skins = {
        wizardSkin("teal", "Tallow", "_teal"),
        wizardSkin("original", "Wizardo", ""),
        wizardSkin("druid", "Druid", "_druid"),
        wizardSkin("desert_mystic", "Desert Mystic", "_desert_mystic"),
        wizardSkin("battle_mage", "Battle Mage", "_battle_mage"),
    } },
    { name = "Cybernetic", label = "Gunslinger", skins = {
        gunSkin("enforcer", "Enforcer", "cyber_enforcer"),
        gunSkin("visor", "Visor", "cyber_wizard_visor"),
        gunSkin("endoskeleton", "Endoskeleton", "cyber_endoskeleton"),
        gunSkin("neon_hood", "Neon Hood", "cyber_wizard_neon_hood"),
    } },
    { name = "Brawler", skins = {
        brawlerSkin("original", "Original", "", { 0.72, 0.75, 0.82 }, { 0.88, 0.28, 0.24 }),
        brawlerSkin("endoskeleton", "Endoskeleton", "_endoskeleton", { 0.73, 0.76, 0.82 }, { 1, 0.16, 0.16 }),
        brawlerSkin("boxer", "Boxer", "_boxer", { 0.24, 0.81, 0.35 }, { 0.96, 0.96, 0.96 }),
        brawlerSkin("luchador", "Luchador", "_luchador", { 0.96, 0.96, 0.96 }, { 0.85, 0.15, 0.18 }),
    } },
    { name = "Warrior", skins = {
        oneSkin("Warrior", "original", "Original", "warrior"),
        oneSkin("Warrior", "black_knight", "Black Knight", "warrior_black_knight"),
        oneSkin("Warrior", "mercenary", "Mercenary", "warrior_mercenary"),
        oneSkin("Warrior", "paladin", "Paladin", "warrior_paladin"),
    } },
    { name = "Ranger", skins = {
        oneSkin("Ranger", "original", "Original", "ranger"),
    } },
    { name = "Golemancer", skins = {
        oneSkin("Golemancer", "original", "Original", "golemancer"),
    } },
    { name = "Priest", skins = {
        oneSkin("Priest", "original", "High Priest", "priest_high"),
        oneSkin("Priest", "cleric", "Cleric", "priest_cleric"),
        oneSkin("Priest", "inquisitor", "Inquisitor", "priest_inquisitor"),
        oneSkin("Priest", "classic", "Priesto", "priest"),
    } },
    { name = "Dwarf", skins = {
        oneSkin("Dwarf", "original", "Original", "dwarf"),
    } },
    { name = "Guardian", skins = {
        oneSkin("Guardian", "original", "Original", "guardian"),      -- a copy of the Warrior's picture for now
    } },
}

local WIDTH, HEIGHT, GAP = 170, 240, 20
local TOP = 170
local TAB_W, TAB_H, TAB_TOP = 170, 36, 122
local BACK_W, BACK_H, BACK_TOP = 200, 40, 470

local tab = 1                   -- which class is shown
local selected = 1              -- a tile's number, or one past the tiles for the Back button
local titleFont, textFont

local Anim = require 'anim'

local function sprite(path, nearest)
    local image = love.graphics.newImage(path)
    -- in game they are sampled smoothly and sharpened by the shader in anim.lua
    image:setFilter(nearest and "nearest" or "linear", nearest and "nearest" or "linear")
    local grid = anim8.newGrid(32, 32, image:getDimensions())
    Anim.register(image, path)
    return { image = image, path = path, animation = anim8.newAnimation(grid('1-2', 1, '1-2', 2), 0.2) }
end

-- The Priest in Demon Form, whatever skin is on (drawn by tools/priest_demon.py)
local demonPriest
function Skins.demonPriest()
    demonPriest = demonPriest or sprite("sprites/priest_demon.png")
    return demonPriest
end

-- Call after the save folder has been named
function Skins.load()
    titleFont = love.graphics.newFont(34)
    textFont = love.graphics.newFont(18)

    local saved = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE) or ""
    -- the first version saved only the Cybernetic skin's id
    if saved ~= "" and not saved:find("=") then saved = "Cybernetic=" .. saved end

    for _, class in ipairs(CLASSES) do
        local id = saved:match(class.name .. "=([%w_]+)")
        class.equipped = 1
        for i, skin in ipairs(class.skins) do
            if skin.id == id then class.equipped = i end
            for _, s in ipairs(skin.sprites) do
                s.game = sprite(s.path)
                s.preview = sprite(s.path, true)    -- sharp when drawn large
            end
        end
    end
end

local function equippedSkin(class)
    return class.skins[class.equipped]
end

-- The picked looks for every class, keyed like main.lua's playerSprites
-- `choices` (from Skins.choices) shows someone else's skins instead of yours
function Skins.sprites(choices)
    local picked = {}
    for n in (choices or ""):gmatch("%d+") do table.insert(picked, tonumber(n)) end
    local list = {}
    for i, class in ipairs(CLASSES) do
        local skin = class.skins[picked[i]] or equippedSkin(class)
        for _, s in ipairs(skin.sprites) do list[s.key] = s.game end
    end
    return list
end

-- Which skin is equipped for each class, as a short string
function Skins.choices()
    local picked = {}
    for _, class in ipairs(CLASSES) do table.insert(picked, class.equipped) end
    return table.concat(picked, ",")
end

-- The picked skin of a class
function Skins.equipped(className)
    for _, class in ipairs(CLASSES) do
        if class.name == className then return equippedSkin(class) end
    end
end

-- The picture for a class's tile on the class screen
function Skins.tilePath(className)
    for _, class in ipairs(CLASSES) do
        if class.name == className then return equippedSkin(class).sprites[1].path end
    end
end

local function showTab(i)
    tab = (i - 1) % #CLASSES + 1
    selected = CLASSES[tab].equipped
end

function Skins.open()
    showTab(1)
end

function Skins.update(dt)
    for _, skin in ipairs(CLASSES[tab].skins) do
        for _, s in ipairs(skin.sprites) do s.preview.animation:update(dt) end
    end
end

local function rect(i)
    local count = #CLASSES[tab].skins
    if i > count then
        return (love.graphics.getWidth() - BACK_W) / 2, BACK_TOP, BACK_W, BACK_H
    end
    local total = count * WIDTH + (count - 1) * GAP
    return (love.graphics.getWidth() - total) / 2 + (i - 1) * (WIDTH + GAP), TOP, WIDTH, HEIGHT
end

local function tabRect(i)
    local screen = love.graphics.getWidth()
    local gap = math.min(GAP, 10)
    local w = math.min(TAB_W, (screen - 20 - (#CLASSES - 1) * gap) / #CLASSES)
    local total = #CLASSES * w + (#CLASSES - 1) * gap
    return (screen - total) / 2 + (i - 1) * (w + gap), TAB_TOP, w, TAB_H
end

local function inside(x, y, rx, ry, w, h)
    return x >= rx and x <= rx + w and y >= ry and y <= ry + h
end

local function itemAt(x, y)
    for i = 1, #CLASSES[tab].skins + 1 do
        if inside(x, y, rect(i)) then return i end
    end
end

local function save()
    local lines = {}
    for _, class in ipairs(CLASSES) do
        table.insert(lines, class.name .. "=" .. equippedSkin(class).id)
    end
    love.filesystem.write(FILE, table.concat(lines, "\n"))     -- if it fails, the picks just aren't remembered
end

local function choose(i)
    if i > #CLASSES[tab].skins then return "back" end
    CLASSES[tab].equipped = i
    save()
    return "equipped"
end

-- Moves a class on to its next or previous skin, and remembers it
function Skins.step(className, direction)
    for _, class in ipairs(CLASSES) do
        if class.name == className then
            class.equipped = (class.equipped - 1 + direction) % #class.skins + 1
            save()
        end
    end
end

-- Returns "equipped", "back" or nil
function Skins.keypressed(key)
    local count = #CLASSES[tab].skins + 1
    if key == "a" or key == "left" then
        selected = (selected - 2) % count + 1
    elseif key == "d" or key == "right" then
        selected = selected % count + 1
    elseif key == "w" or key == "up" or key == "q" then
        showTab(tab - 1)
    elseif key == "s" or key == "down" or key == "tab" or key == "e" then
        showTab(tab + 1)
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
    for i = 1, #CLASSES do
        if inside(x, y, tabRect(i)) then
            showTab(i)
            return
        end
    end
    local i = itemAt(x, y)
    if i then
        selected = i
        return choose(i)
    end
end

-- A framed box, gold when highlighted
local function box(chosen, x, y, w, h)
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
end

local function label(text, x, y, w, h)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(text, x, y + (h - textFont:getHeight()) / 2, w, "center")
end

-- Draws the screen's contents over whatever background is already there
function Skins.draw()
    local screenWidth = love.graphics.getWidth()
    local class = CLASSES[tab]

    love.graphics.setColor(0, 0, 0, 0.82)
    love.graphics.rectangle("fill", 10, 45, screenWidth - 20, 510, 8, 8)

    love.graphics.setFont(titleFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("SKINS", 0, 66, screenWidth, "center")

    love.graphics.setFont(textFont)
    for i, other in ipairs(CLASSES) do
        local x, y, w, h = tabRect(i)
        box(i == tab, x, y, w, h)
        label(other.label or other.name, x, y, w, h)
    end

    for i, skin in ipairs(class.skins) do
        local x, y, w, h = rect(i)
        box(i == selected, x, y, w, h)
        -- a light backing, so the dark skins show up
        love.graphics.setColor(0.72, 0.75, 0.82, 1)
        love.graphics.rectangle("fill", x + 12, y + 12, w - 24, 150, 8, 8)
        love.graphics.setColor(1, 1, 1, 1)
        local first = skin.sprites[1].preview
        if skin.sprites[2] and not skin.sprites[2].variant then     -- both of the Wizard's forms, side by side
            local second = skin.sprites[2].preview
            first.animation:draw(first.image, x + 15, y + 55, 0, 2, 2)
            second.animation:draw(second.image, x + w - 79, y + 55, 0, 2, 2)
        else
            first.animation:draw(first.image, x + w / 2 - 64, y + 23, 0, 4, 4)
        end

        love.graphics.printf(skin.name, x, y + 176, w, "center")
        if i == class.equipped then
            love.graphics.setColor(0.4, 1, 0.5, 1)
            love.graphics.printf("Equipped", x, y + 205, w, "center")
        end
    end

    local x, y, w, h = rect(#class.skins + 1)
    box(selected > #class.skins, x, y, w, h)
    label("Back", x, y, w, h)

    love.graphics.setColor(1, 1, 1, 0.7)
    love.graphics.printf("Click, or A / D then Enter. W / S or Tab changes class. Escape returns.", 0, 428, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return Skins
