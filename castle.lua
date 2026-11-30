-- The castle hall where a run's character is chosen: you walk up to one of them,
-- read about it in a popup and confirm. It only says which was picked; the order of
-- CHARACTERS matches the choices in scripts/intro.ink, which decide what follows.

local Anim = require 'anim'
local Classes = require 'classes'
local Skills = require 'skills'
local Skins = require 'skins'
local C = require 'constants'
local Sfx = require 'sfx'

local Castle = {}

local CHARACTERS = {
    {
        id = "wizard", name = "Wizard", skin = "Wizard", color = { 0.45, 0.6, 1 },
        shot = "sprites/fireball.png", weapon = "Wand",
        weaponText = "Shoots toward your cursor twice a second. Magic damage.",
        classText = "You trust the old magic. Upgrades boost magic, not physical.",
    },
    {
        id = "cyber", name = "Gunslinger", skin = "Cybernetic", color = { 1, 0.45, 0.35 },
        shot = "sprites/simple_bullet.png", weapon = "Gun",
        weaponText = "Shoots toward your cursor twice a second. Physical damage.",
        classText = "You embrace the machines. Upgrades boost physical, not magic.",
    },
    {
        id = "brawler", name = "Brawler", skin = "Brawler", color = { 0.55, 0.85, 0.95 },
        weapon = "Fists",
        weaponText = "Fast punches up close; every third hits hard. Your dash hurts too.",
        classText = "Metal arms, no gun. 190 HP and armor. Physical damage.",
    },
    {
        id = "warrior", name = "Warrior", skin = "Warrior", color = { 0.95, 0.75, 0.35 },
        weapon = "Sword",
        weaponText = "Swings in a wide arc toward your cursor. Heavy physical damage.",
        classText = "Tough, with 220 HP and armor. Never shoots. Learns its own skills.",
    },
    {
        id = "ranger", name = "Ranger", skin = "Ranger", color = { 0.5, 0.85, 0.45 },
        shot = "sprites/arrow.png", weapon = "Bow",
        weaponText = "Fast arrows toward your cursor. Physical damage.",
        classText = "Explosive and ice arrows. Masteries add arrows and bounces.",
    },
    {
        id = "golemancer", name = "Golemancer", skin = "Golemancer", color = { 0.75, 0.55, 1 },
        shot = "sprites/orb.png", weapon = "Focus",
        weaponText = "Magic orbs toward your cursor. Magic damage.",
        classText = "Summons golems that fight beside her and buff allies.",
    },
}

-- Where each stands: two rows of three
local SPOTS = { { 150, 230 }, { 400, 230 }, { 650, 230 }, { 150, 410 }, { 400, 410 }, { 650, 410 } }
local START_X, START_Y = 400, 535       -- just inside the entrance
local WALL = 150                        -- the back wall ends here
local WALK_SPEED = 230
local TALK_RANGE = 78
local BLOCK_RADIUS = 34                 -- the pedestal you can't walk through
local INPUT_DELAY = 0.4                 -- so skipping through the story doesn't open anything
local SCALE = 2.2                       -- characters in the hall

local BACK = { x = 10, y = 10, w = 84, h = 30 }
local PANEL = { x = 90, y = 60, w = 620, h = 480 }
local CONFIRM = { x = 360, y = 488, w = 160, h = 38 }
local CANCEL = { x = 534, y = 488, w = 140, h = 38 }
local PREV = { x = 116, y = 384, w = 32, h = 30 }
local NEXT = { x = 292, y = 384, w = 32, h = 30 }

local walker            -- you: { x, y, radius, anim }
local near              -- the character within talking range, or nil
local popup             -- the character whose popup is open, or nil
local hover             -- the button the mouse is over
local openedAt, clock = 0, 0
local fonts, shots, travellerImage, swordImage

local function load()
    if fonts then return end
    fonts = {
        title = love.graphics.newFont(30), name = love.graphics.newFont(28),
        heading = love.graphics.newFont(17), text = love.graphics.newFont(14),
        plate = love.graphics.newFont(15),
    }
    shots = {}
    for i, c in ipairs(CHARACTERS) do
        if c.shot then
            local image = love.graphics.newImage(c.shot)
            image:setFilter("nearest", "nearest")
            local w, h = image:getDimensions()
            -- the first of the two frames, whichever way they are laid out
            local fw, fh = w > h and w / 2 or w, h > w and h / 2 or h
            shots[i] = { image = image, quad = love.graphics.newQuad(0, 0, fw, fh, w, h), w = fw, h = fh }
        end
    end
    travellerImage = love.graphics.newImage("sprites/traveller.png")
    Anim.register(travellerImage, "sprites/traveller.png")
    swordImage = love.graphics.newImage("sprites/sword.png")
    swordImage:setFilter("nearest", "nearest")
end

local function ready()
    return love.timer.getTime() - openedAt >= INPUT_DELAY
end

function Castle.open()
    load()
    walker = { x = START_X, y = START_Y, radius = 16 }
    near, popup, hover = nil, nil, nil
    openedAt = love.timer.getTime()
end

-- The popup that is open, as the character's number, or nil
function Castle.popup()
    return popup
end

-- Where you are standing
function Castle.walker()
    return walker
end

local function findNear()
    local best, bestD = nil, TALK_RANGE
    for i, spot in ipairs(SPOTS) do
        local d = math.sqrt((walker.x - spot[1])^2 + (walker.y - spot[2])^2)
        if d < bestD then best, bestD = i, d end
    end
    return best
end

local function walk(dt)
    local x, y = 0, 0
    local down = love.keyboard.isDown
    if down("a", "left") then x = x - 1 end
    if down("d", "right") then x = x + 1 end
    if down("w", "up") then y = y - 1 end
    if down("s", "down") then y = y + 1 end
    local length = math.sqrt(x * x + y * y)
    if length > 0 then
        walker.x = walker.x + x / length * WALK_SPEED * dt
        walker.y = walker.y + y / length * WALK_SPEED * dt
    end

    -- the pedestals push you back out, then the walls have the last word
    for _, spot in ipairs(SPOTS) do
        local dx, dy = walker.x - spot[1], walker.y - (spot[2] + 22)
        local d = math.sqrt(dx * dx + dy * dy)
        if d < BLOCK_RADIUS and d > 0 then
            walker.x, walker.y = spot[1] + dx / d * BLOCK_RADIUS, spot[2] + 22 + dy / d * BLOCK_RADIUS
        end
    end
    walker.x = math.max(36, math.min(764, walker.x))
    walker.y = math.max(WALL + 24, math.min(566, walker.y))

    Anim.update(walker, dt, walker.x + x * 100)
end

function Castle.update(dt)
    clock = clock + dt
    if popup then return end
    walk(dt)
    near = findNear()
end

--
-- Input: each returns the chosen character's number, "back" for the main menu, or nil
--

local function openPopup(i)
    popup, hover = i, nil
    Sfx.play("swoosh", 1.6)
end

local function changeSkin(direction)
    Skins.step(CHARACTERS[popup].skin, direction)
end

function Castle.keypressed(key)
    if popup then
        if key == "escape" or key == "backspace" then
            popup = nil
        elseif key == "a" or key == "left" then
            changeSkin(-1)
        elseif key == "d" or key == "right" then
            changeSkin(1)
        elseif (key == "return" or key == "kpenter" or key == "space") and ready() then
            return popup
        end
        return
    end
    if key == "escape" or key == "backspace" then return "back" end
    if (key == "return" or key == "kpenter" or key == "space" or key == "e") and near and ready() then
        openPopup(near)
    end
end

local function inside(x, y, r)
    return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

function Castle.mousemoved(x, y)
    hover = nil
    local buttons = popup and { CONFIRM, CANCEL, PREV, NEXT } or { BACK }
    for _, button in ipairs(buttons) do
        if inside(x, y, button) then hover = button end
    end
end

function Castle.mousepressed(x, y, button)
    if button ~= 1 or not ready() then return end
    if popup then
        if inside(x, y, CONFIRM) then return popup end
        if inside(x, y, CANCEL) then popup = nil
        elseif inside(x, y, PREV) then changeSkin(-1)
        elseif inside(x, y, NEXT) then changeSkin(1) end
        return
    end
    if inside(x, y, BACK) then return "back" end
    -- clicking the one you are standing by talks to them
    if near and math.abs(x - SPOTS[near][1]) < 45 and math.abs(y - SPOTS[near][2]) < 55 then openPopup(near) end
end

--
-- Drawing the hall
--

local function color(r, g, b, a)
    love.graphics.setColor(r / 255, g / 255, b / 255, a or 1)
end

local function rect(x, y, w, h, r, g, b, a)
    color(r, g, b, a)
    love.graphics.rectangle("fill", x, y, w, h)
end

local function torch(x, y)
    local flicker = love.math.noise(x, clock * 7)
    color(255, 160, 50, 0.13 + 0.07 * flicker)
    love.graphics.circle("fill", x, y - 8, 44 + 8 * flicker)
    rect(x - 4, y, 8, 22, 70, 46, 30)
    rect(x - 7, y - 2, 14, 5, 40, 38, 44)
    local h = math.floor((12 + 10 * flicker) / 4) * 4
    rect(x - 6, y - 2 - h * 0.6, 12, h * 0.6, 240, 110, 30)
    rect(x - 4, y - 2 - h, 8, h * 0.6, 255, 160, 40)
    rect(x - 2, y - 2 - h * 0.7, 4, h * 0.5, 255, 230, 110)
end

local function banner(x, tint)
    rect(x - 26, 22, 52, 6, 200, 160, 60)
    color(tint[1] * 150, tint[2] * 150, tint[3] * 150)
    love.graphics.polygon("fill", x - 22, 28, x + 22, 28, x + 22, 104, x, 90, x - 22, 104)
    rect(x - 4, 42, 8, 30, 214, 176, 70)
    rect(x - 12, 52, 24, 8, 214, 176, 70)
end

local function drawRoom()
    -- floor: big flagstones in two shades
    for row = 0, 9 do
        for col = 0, 12 do
            local x, y = col * 64 - (row % 2) * 32, WALL + row * 48
            local shade = ((col * 7 + row * 13) % 5) * 3
            rect(x, y, 64, 48, 92 + shade, 88 + shade, 100 + shade)
            rect(x, y, 64, 3, 70, 66, 78)
            rect(x, y, 3, 48, 70, 66, 78)
        end
    end
    -- the back wall, in bricks, with a ledge along its foot
    for row = 0, 6 do
        for col = 0, 17 do
            local x, y = col * 48 - (row % 2) * 24, row * 21
            local shade = ((col * 5 + row * 11) % 4) * 4
            rect(x, y, 48, 21, 62 + shade, 54 + shade, 70 + shade)
            rect(x, y, 48, 2, 42, 36, 50)
            rect(x, y, 2, 21, 42, 36, 50)
        end
    end
    rect(0, WALL - 8, 800, 8, 120, 104, 116)
    rect(0, WALL, 800, 6, 0, 0, 0, 0.3)
    -- red carpet from the entrance
    rect(358, WALL + 6, 84, 600 - WALL, 128, 28, 40)
    rect(364, WALL + 6, 4, 600 - WALL, 214, 176, 70)
    rect(432, WALL + 6, 4, 600 - WALL, 214, 176, 70)

    banner(120, { 0.45, 0.5, 1 })
    banner(680, { 1, 0.35, 0.35 })
    torch(210, 76)
    torch(590, 76)
    torch(34, 96)
    torch(766, 96)

    love.graphics.setFont(fonts.title)
    color(0, 0, 0, 0.7)
    love.graphics.printf("THE GREAT HALL", 2, 52, 800, "center")
    color(240, 214, 140)
    love.graphics.printf("THE GREAT HALL", 0, 50, 800, "center")
    love.graphics.setFont(fonts.text)
    color(255, 255, 255, 0.75)
    love.graphics.printf("Who will you be?", 0, 92, 800, "center")
end

--
-- Drawing the characters
--

local function sprite(c)
    return Skins.equipped(c.skin).sprites[1].game.image
end

local function drawShot(i, x, y, angle, size)
    local s = shots[i]
    love.graphics.draw(s.image, s.quad, x, y, angle, size, size, s.w / 2, s.h / 2)
end

-- A character at (x, y). With `showing`, it demonstrates its attack on a loop.
local function drawCharacter(i, x, y, scale, showing)
    local c = CHARACTERS[i]
    local actor = { x = x, y = y, anim = { x = x, y = y, phase = 0, walk = 0, face = 1, lunge = 0 } }
    local t = showing and (clock % 1.1) / 1.1 or 0
    local out = math.sin(math.min(1, t * 2) * math.pi)      -- out and back in the first half
    local k = scale / SCALE
    local pose

    if showing and c.id == "brawler" then
        pose = { side = "right", dx = 8 * out, dy = -3 * out, grow = 1 + 0.4 * out }
    elseif showing and c.id == "warrior" then
        local blade = math.rad(-80) + math.rad(130) * math.min(1, t * 2.2)
        pose = { side = "right", turn = blade - math.rad(72) }
    end

    love.graphics.setColor(1, 1, 1, 1)
    Anim.draw(actor, sprite(c), scale, pose)

    if c.id == "warrior" then
        local blade = showing and math.rad(-80) + math.rad(130) * math.min(1, t * 2.2) or math.rad(-75)
        local arm = showing and blade or math.rad(72)
        local hx = x + (23 + math.cos(arm) * 5 - 16) * scale
        local hy = y + (15 + math.sin(arm) * 5 - 16) * scale
        love.graphics.draw(swordImage, hx + math.cos(blade) * 14 * k, hy + math.sin(blade) * 14 * k,
            blade + math.rad(45), k, k, 16, 16)
    end
    if not showing then return end

    if c.id == "wizard" or c.id == "cyber" then
        if t < 0.6 then
            drawShot(i, x + (26 + 100 * t) * k, y + 2 * k, 0, k)
        end
        if t < 0.15 then
            love.graphics.setColor(1, 0.8, 0.3, 0.9)
            love.graphics.circle("fill", x + 28 * k, y + 2 * k, (4 + 40 * t) * k)
        end
    elseif c.id == "brawler" and t > 0.15 and t < 0.5 then
        love.graphics.setColor(1, 1, 1, 1 - (t - 0.15) / 0.35)
        love.graphics.setLineWidth(3)
        love.graphics.arc("line", "open", x + 30 * k, y + 6 * k, 14 * k, -1.1, 1.1)
        love.graphics.setLineWidth(1)
    elseif c.id == "ranger" then
        local pull = math.min(1, t * 2)
        love.graphics.setColor(0.72, 0.46, 0.18)
        love.graphics.setLineWidth(3)
        love.graphics.arc("line", "open", x + 20 * k, y, 18 * k, -1.2, 1.2)
        love.graphics.setLineWidth(1)
        love.graphics.setColor(1, 1, 1, 0.9)
        local tip = x + (20 + 18 * math.cos(1.2)) * k
        local nock = tip - (t < 0.5 and 14 * pull or 0) * k
        love.graphics.line(tip, y - 17 * k, nock, y, tip, y + 17 * k)
        love.graphics.setColor(1, 1, 1, 1)
        drawShot(i, (t < 0.5 and nock + 16 * k or x + (36 + 160 * (t - 0.5)) * k), y, 0, k)
    elseif c.id == "golemancer" then
        local rise = math.min(1, t * 2.5)
        love.graphics.setColor(0.75, 0.55, 1, 0.35 + 0.25 * math.sin(clock * 6))
        love.graphics.circle("fill", x + 20 * k, y - 4 * k, 9 * k)
        -- a little stone golem climbing out of the floor
        local gx, gy, h = x + 40 * k, y + 30 * k, 26 * k * rise
        rect(gx - 9 * k, gy - h, 18 * k, h, 130, 118, 104)
        if rise > 0.7 then
            rect(gx - 6 * k, gy - h - 10 * k, 12 * k, 10 * k, 150, 138, 122)
            rect(gx - 4 * k, gy - h - 6 * k, 3 * k, 3 * k, 255, 220, 120)
            rect(gx + 1 * k, gy - h - 6 * k, 3 * k, 3 * k, 255, 220, 120)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

local function drawStation(i)
    local c, spot = CHARACTERS[i], SPOTS[i]
    local x, y = spot[1], spot[2]
    local chosen = near == i

    -- pedestal
    color(0, 0, 0, 0.3)
    love.graphics.ellipse("fill", x, y + 44, 48, 12)
    if chosen then
        love.graphics.setColor(c.color[1], c.color[2], c.color[3], 0.35 + 0.15 * math.sin(clock * 5))
        love.graphics.ellipse("fill", x, y + 34, 54, 22)
    end
    rect(x - 34, y + 32, 68, 14, 130, 122, 138)
    rect(x - 34, y + 32, 68, 4, 176, 168, 184)
    rect(x - 28, y + 46, 56, 4, 84, 78, 94)

    drawCharacter(i, x, y + (chosen and 8 or 0), SCALE, chosen)

    love.graphics.setFont(fonts.plate)
    local w = fonts.plate:getWidth(c.name) + 18
    rect(x - w / 2, y - 60, w, 22, 20, 16, 24, 0.85)     -- above, where you never stand over it
    if chosen then love.graphics.setColor(c.color) else color(220, 214, 224) end
    love.graphics.printf(c.name, x - 70, y - 58, 140, "center")
end

local function button(r, label, font)
    rect(r.x, r.y, r.w, r.h, 24, 20, 32, 0.96)
    if hover == r then color(255, 209, 64) else color(130, 126, 148) end
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", r.x, r.y, r.w, r.h, 6, 6)
    love.graphics.setLineWidth(1)
    love.graphics.setFont(font or fonts.heading)
    color(255, 255, 255)
    love.graphics.printf(label, r.x, r.y + (r.h - (font or fonts.heading):getHeight()) / 2, r.w, "center")
end

--
-- The popup
--

-- The class's health, armor, speed and damage type, from classes.lua
local function stats(c)
    local class = Classes.byId[c.id]
    local own = class.stats or {}
    local lines = {
        "Health " .. (own.maxHp or 150) .. "    Armor " .. (own.defense or 0),
        "Move speed " .. math.floor((own.speed or C.BASE_SPEED) / C.BASE_SPEED * 100 + 0.5) .. "%    "
            .. (Classes.weapons[class.weapon].damageType == "magic" and "Magic" or "Physical") .. " damage",
    }
    if class.usesMana then table.insert(lines, "Mana " .. (own.maxMana or 100)) end
    return table.concat(lines, "\n")
end

-- The names of the actives it can learn, as the starting choice draws them
local function skillNames(c)
    local class = Classes.byId[c.id]
    local names = {}
    for _, def in ipairs(Skills.list) do
        for _, group in ipairs(class.skillGroups) do
            if def.type == "active" and not def.mastery and Skills.inGroup(def, group)
                and (def.weapon == nil or def.weapon == class.weapon) then
                table.insert(names, def.name)
                break
            end
        end
    end
    return table.concat(names, ", ")
end
Castle.stats, Castle.skillNames = stats, skillNames

local function drawPopup()
    local c = CHARACTERS[popup]
    rect(0, 0, 800, 600, 0, 0, 0, 0.65)
    color(24, 22, 34, 0.98)
    love.graphics.rectangle("fill", PANEL.x, PANEL.y, PANEL.w, PANEL.h, 14, 14)
    love.graphics.setColor(c.color)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", PANEL.x, PANEL.y, PANEL.w, PANEL.h, 14, 14)
    love.graphics.setLineWidth(1)

    -- the character, on a light panel so dark outfits show, with the skin picker under it
    color(184, 191, 209)
    love.graphics.rectangle("fill", 114, 86, 212, 284, 10, 10)
    love.graphics.setScissor(114, 86, 212, 284)     -- its shots stay inside the panel
    drawCharacter(popup, 196, 228, 4.6, true)
    love.graphics.setScissor()

    local skin = Skins.equipped(c.skin)
    button(PREV, "<")
    button(NEXT, ">")
    love.graphics.setFont(fonts.text)
    color(255, 255, 255)
    love.graphics.printf(skin.name, PREV.x + PREV.w, PREV.y + 7, NEXT.x - PREV.x - PREV.w, "center")
    color(255, 255, 255, 0.55)
    love.graphics.printf("Skin  (A / D)", 114, 420, 212, "center")

    local x, w, y = 350, 338, 76
    love.graphics.setFont(fonts.name)
    love.graphics.setColor(c.color)
    love.graphics.print(c.name, x, y)
    y = y + 42

    local function section(heading, text)
        love.graphics.setFont(fonts.heading)
        color(255, 217, 102)
        love.graphics.print(heading, x, y)
        y = y + 22
        love.graphics.setFont(fonts.text)
        color(255, 255, 255)
        love.graphics.printf(text, x, y, w, "left")
        local _, lines = fonts.text:getWrap(text, w)
        y = y + #lines * fonts.text:getHeight() + 10
    end
    section(c.weapon, c.weaponText)
    section("Class", c.classText)
    section("Stats", stats(c))
    section("Active skills", skillNames(c))

    button(CONFIRM, "Confirm  (Enter)")
    button(CANCEL, "Cancel  (Esc)")
end

function Castle.draw()
    drawRoom()

    -- back to front, with you among them
    for i = 1, 3 do drawStation(i) end
    local drawn = false
    local function you()
        color(0, 0, 0, 0.3)
        love.graphics.ellipse("fill", walker.x, walker.y + 22, 16, 5)
        love.graphics.setColor(1, 1, 1, 1)
        Anim.draw(walker, travellerImage, 1.6)
        drawn = true
    end
    if walker.y < SPOTS[4][2] then you() end
    for i = 4, 6 do drawStation(i) end
    if not drawn then you() end

    button(BACK, "Back", fonts.text)
    love.graphics.setFont(fonts.text)
    local hint = near and ("Press Enter to talk to the " .. CHARACTERS[near].name)
        or "Walk with WASD or the arrows"
    rect(250, 574, 300, 22, 0, 0, 0, 0.6)
    color(255, 255, 255)
    love.graphics.printf(hint, 0, 577, 800, "center")

    if popup then drawPopup() end
    love.graphics.setColor(1, 1, 1, 1)
end

return Castle
