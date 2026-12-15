-- The castle hall where a run's character is chosen: you walk up to one of them,
-- read about it in a popup and confirm, and a short scene summons it to the battlefield. It only says which was picked; the order of
-- CHARACTERS matches the choices in scripts/intro.ink, which decide what follows.
-- A doorway on the left leads to the achievements room, where a golden statue
-- shows the Accomplishments screen. Following its carpet off the bottom of the screen
-- leads on to the Hall of the Fallen, where an altar opens the record of monsters.
--
-- Online both walk the castle at once, each seeing the other. Confirming only notes the
-- choice (online.lua sends it on, and starts the run once both have one): there is no
-- summoning, and none of this is part of the game the two computers keep identical.

local Anim = require 'anim'
local Classes = require 'classes'
local Skills = require 'skills'
local Skins = require 'skins'
local C = require 'constants'
local Sfx = require 'sfx'
local Statue = require 'statue'
local Records = require 'records'
local Fallen = require 'fallen'
local MasteryTree = require 'masterytree'
local Gun = require 'gun'
local Dwarf = require 'dwarf'
local Effects = require 'effects'

local Castle = {}

local CHARACTERS = {
    {
        id = "wizard", name = "Wizard", skin = "Wizard", color = { 0.45, 0.6, 1 },
        shot = "sprites/orb.png", weapon = "Staff",
        weaponText = "Hold click and draw a spell on the ground; let go to cast it. Starts with a line that slashes everything along it. Magic.",
        classText = "You trust the old magic. Upgrades boost magic, not physical.",
    },
    {
        id = "cyber", name = "Gunslinger", skin = "Cybernetic", color = { 1, 0.45, 0.35 },
        shot = "bullet", weapon = "Gun and Launcher",
        weaponText = "Left click or hold fires the gun; bullets mark monsters. Right click or hold lobs grenades, which detonate the marks.",
        classText = "You embrace the machines. Upgrades boost physical, not magic.",
    },
    {
        id = "brawler", name = "Brawler", skin = "Brawler", color = { 0.55, 0.85, 0.95 },
        weapon = "Fists",
        weaponText = "Click to punch; hold for a five-hit combo ending in a hook. Your dash hurts too.",
        classText = "Metal arms, no gun. 190 HP and armor. Physical damage.",
    },
    {
        id = "warrior", name = "Warrior", skin = "Warrior", color = { 0.95, 0.75, 0.35 },
        weapon = "Sword",
        weaponText = "Click to slice toward your cursor; hold for a three-swing combo ending in a heavy slash.",
        classText = "Tough, with 220 HP and armor. Never shoots. Learns its own skills.",
    },
    {
        id = "ranger", name = "Ranger", skin = "Ranger", color = { 0.5, 0.85, 0.45 },
        shot = "sprites/arrow.png", weapon = "Bow",
        weaponText = "Click to loose an arrow; hold to charge a stronger one. Physical damage.",
        classText = "Explosive and ice arrows. Masteries add arrows and bounces.",
    },
    {
        id = "golemancer", name = "Golemancer", skin = "Golemancer", color = { 0.75, 0.55, 1 },
        shot = "sprites/orb.png", weapon = "Focus",
        weaponText = "Three small golems follow your cursor and punch the enemy nearest it, each back 3s after falling. Magic.",
        classText = "Summons golems that fight beside her and buff allies.",
    },
    {
        id = "priest", name = "Priest", skin = "Priest", color = { 1, 0.85, 0.45 },
        weapon = "Scepter",
        weaponText = "A holy beam locks onto the closest enemy, hitting it once a second. Magic damage.",
        classText = "Smites, heals and angels. Masteries add auras that bless you and punish enemies.",
    },
    {
        id = "dwarf", name = "Dwarf", skin = "Dwarf", color = { 0.85, 0.5, 0.3 },
        weapon = "Giant Hammer",
        weaponText = "Click to sweep; hold for two sweeps and a leaping smash. Physical.",
        classText = "Slow and sturdy, and its hammer hits hardest of all. Cracks the ground and shakes it in growing quakes.",
    },
    {
        id = "guardian", name = "Guardian", skin = "Guardian", color = { 0.6, 0.72, 0.95 },
        weapon = "Shield",
        weaponText = "Click to bash; hold to raise the shield and block hits from in front. Physical.",
        classText = "A wall on legs. Slams enemies senseless and shrugs off what gets through.",
    },
}

-- Where each stands: four along the back, four in front (leaving the middle clear)
local SPOTS = { { 125, 230 }, { 300, 230 }, { 500, 230 }, { 675, 230 },
                { 140, 410 }, { 310, 410 }, { 490, 410 }, { 660, 410 },
                { 400, 230 } }                  -- the Guardian, in the middle of the back row
local BACK_ROW = 4                      -- the first this many SPOTS are the back row
local START_X, START_Y = 400, 535       -- just inside the entrance
local WALL = 150                        -- the back wall ends here
local WALK_SPEED = 230
local DASH_SPEED = 1200         -- as in a fight
local DASH_COOLDOWN = 0.4       -- short: nothing here is chasing you
local TALK_RANGE = 78
local BLOCK_RADIUS = 34                 -- the pedestal you can't walk through
local INPUT_DELAY = 0.4                 -- so skipping through the story doesn't open anything
local SKIP_DELAY = 0.25         -- ...and so confirming doesn't skip the summoning at once

-- The summoning scene: when each part starts, in seconds
local RISE, SHOW, LEAVE, ARRIVE, LAND, DONE = 0.9, 2.2, 3.1, 3.7, 4.2, 5.2
local CIRCLE_X, CIRCLE_Y = 400, 400
local SCALE = 2.2                       -- characters in the hall

local DOOR_Y, DOOR_HALF = 320, 52       -- the doorway between the two rooms
local STATUE_X, STATUE_Y = 400, 402     -- where the statue's feet are
local PLINTH = { x = 276, y = 398, w = 248, h = 62 }
local ALTAR = { x = 320, y = 420, w = 160, h = 62 }     -- in the Hall of the Fallen
local STAIR_HALF = 54                   -- half the width of the way between those two rooms

local BACK = { x = 10, y = 10, w = 84, h = 30 }
local PANEL = { x = 90, y = 60, w = 620, h = 480 }
local CONFIRM = { x = 360, y = 488, w = 160, h = 38 }
local CANCEL = { x = 534, y = 488, w = 140, h = 38 }
local MASTERIES = { x = 114, y = 488, w = 212, h = 38 }    -- opens the class's mastery page
local PAGE_BACK = { x = 290, y = 488, w = 220, h = 38 }
local PREV = { x = 116, y = 384, w = 32, h = 30 }
local NEXT = { x = 292, y = 384, w = 32, h = 30 }

local walker            -- you: { x, y, radius, anim }
local dash              -- the dash in progress: { x, y (its direction), left (distance) }, or nil
local dashWait = 0      -- seconds until you can dash again
local near              -- the character within talking range, or nil
local room              -- "hall", "achievements" or "fallen"
local atStatue          -- standing in front of it, or by the altar
local overStatue        -- the mouse is on it, or on the altar
local viewing           -- the room's screen (Accomplishments or the Fallen) is up
local popup             -- the character whose popup is open, or nil
local masteryPage       -- the popup's character's mastery tree is shown over it
local hover             -- the button the mouse is over
local summon            -- { who, t, cue } while the summoning scene plays
local openedAt, clock = 0, 0
local together          -- online: { chosen, partner, theirs, status }, nil when alone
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
        if c.shot and c.shot ~= "bullet" then      -- bullets are drawn by gun.lua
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

function Castle.open(online)
    together = online and {} or nil
    load()
    walker = { x = START_X, y = START_Y, radius = 16 }
    near, popup, hover, summon = nil, nil, nil, nil
    dash, dashWait = nil, 0
    Effects.reset()
    room, atStatue, overStatue, viewing = "hall", false, false, false
    openedAt = love.timer.getTime()
end

-- The popup that is open, as the character's number, or nil
function Castle.popup()
    return popup
end

-- "hall", "achievements" or "fallen"
function Castle.room()
    return room
end

function Castle.viewing()
    return viewing
end

-- Where you are standing
function Castle.walker()
    return walker
end

--
-- Online: what is told to and heard from the partner
--

-- The character's id, as classes.lua has it
function Castle.classId(i)
    return CHARACTERS[i] and CHARACTERS[i].id
end

function Castle.className(id)
    for _, c in ipairs(CHARACTERS) do
        if c.id == id then return c.name end
    end
    return id
end

-- Online, the id of the character you confirmed, or nil
function Castle.chosen()
    return together and together.chosen and CHARACTERS[together.chosen].id
end

-- The partner is in `theirRoom` at (x, y)
function Castle.setPartner(theirRoom, x, y)
    if not together then return end
    local p = together.partner
    if not p or p.room ~= theirRoom then
        p = { walker = { x = x, y = y, radius = 16 }, room = theirRoom }
        together.partner = p
    end
    p.x, p.y = x, y
end

-- The id of the character the partner confirmed, or nil
function Castle.setPartnerChoice(id)
    if together then together.theirs = id end
end

function Castle.setStatus(text)
    if together then together.status = text end
end

-- The partner walks toward where they were last heard to be
local function updatePartner(dt)
    local p = together and together.partner
    if not p then return end
    local w = p.walker
    local dx, dy = p.x - w.x, p.y - w.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 150 then
        w.x, w.y = p.x, p.y
    elseif d > 0 then
        local step = math.min(d, WALK_SPEED * 1.6 * dt)
        w.x, w.y = w.x + dx / d * step, w.y + dy / d * step
    end
    Anim.update(w, dt, math.abs(dx) > 1 and w.x + (dx > 0 and 100 or -100) or w.x)
end

local function findNear()
    local best, bestD = nil, TALK_RANGE
    for i, spot in ipairs(SPOTS) do
        local d = math.sqrt((walker.x - spot[1])^2 + (walker.y - spot[2])^2)
        if d < bestD then best, bestD = i, d end
    end
    return best
end

-- Toward the cursor, stopping at it if it's closer than a full dash
local function startDash()
    if dash or dashWait > 0 or not ready() then return end
    local mx, my = love.mouse.getPosition()
    local dx, dy = mx - walker.x, my - walker.y
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance <= 1 then return end
    dash = { x = dx / distance, y = dy / distance, left = math.min(distance, C.MAX_DASH_DISTANCE) }
    dashWait = DASH_COOLDOWN
    Effects.dashStart(walker, dash.x, dash.y)
end

-- Into another room: a dash ends there, and its whoosh is cleared
local function enter(name)
    room, dash = name, nil
    Effects.reset()
end

local function walk(dt)
    local x, y = 0, 0
    local down = love.keyboard.isDown
    if down("a", "left") then x = x - 1 end
    if down("d", "right") then x = x + 1 end
    if down("w", "up") then y = y - 1 end
    if down("s", "down") then y = y + 1 end
    dashWait = math.max(0, dashWait - dt)
    local dashing = dash ~= nil
    if dashing then     -- a dash takes over from walking until it is spent
        local step = math.min(DASH_SPEED * dt, dash.left)
        x, y = dash.x, dash.y
        walker.x, walker.y = walker.x + x * step, walker.y + y * step
        dash.left = dash.left - step
        if dash.left <= 0 then dash = nil end
    else
        local length = math.sqrt(x * x + y * y)
        if length > 0 then
            walker.x = walker.x + x / length * WALK_SPEED * dt
            walker.y = walker.y + y / length * WALK_SPEED * dt
        end
    end

    -- the pedestals push you back out, then the walls have the last word
    if room == "hall" then
        for _, spot in ipairs(SPOTS) do
            local dx, dy = walker.x - spot[1], walker.y - (spot[2] + 22)
            local d = math.sqrt(dx * dx + dy * dy)
            if d < BLOCK_RADIUS and d > 0 then
                walker.x, walker.y = spot[1] + dx / d * BLOCK_RADIUS, spot[2] + 22 + dy / d * BLOCK_RADIUS
            end
        end
    elseif room == "fallen" then
        -- the altar stands in the open: out by whichever side is nearest
        local left, right = ALTAR.x - 14, ALTAR.x + ALTAR.w + 14
        local top, bottom = ALTAR.y - 20, ALTAR.y + ALTAR.h
        if walker.x > left and walker.x < right and walker.y > top and walker.y < bottom then
            local toLeft, toRight = walker.x - left, right - walker.x
            local toTop, toBottom = walker.y - top, bottom - walker.y
            local nearest = math.min(toLeft, toRight, toTop, toBottom)
            if nearest == toTop then walker.y = top
            elseif nearest == toBottom then walker.y = bottom
            elseif nearest == toLeft then walker.x = left
            else walker.x = right end
        end
    else
        -- the statue's plinth stands against the back wall: out by the nearest side
        local left, right = PLINTH.x - 14, PLINTH.x + PLINTH.w + 14
        local bottom = PLINTH.y + PLINTH.h
        if walker.x > left and walker.x < right and walker.y < bottom then
            local toLeft, toRight, down = walker.x - left, right - walker.x, bottom - walker.y
            if down <= toLeft and down <= toRight then walker.y = bottom
            elseif toLeft < toRight then walker.x = left
            else walker.x = right end
        end
    end
    walker.x = math.max(36, math.min(764, walker.x))
    walker.y = math.max(WALL + 24, math.min(566, walker.y))

    Anim.update(walker, dt, walker.x + x * 100)
    if dashing then Effects.dashTrail(walker) end

    -- down the stairs at the foot of the carpet, and back up through the arch
    local onStairs = math.abs(walker.x - STATUE_X) < STAIR_HALF
    if room == "achievements" and y > 0 and walker.y >= 564 and onStairs then
        enter("fallen")
        walker.x, walker.y, atStatue, overStatue = 400, WALL + 34, false, false
        Sfx.play("swoosh", 0.8)
        return
    elseif room == "fallen" and y < 0 and walker.y <= WALL + 24 and onStairs then
        enter("achievements")
        walker.x, walker.y, atStatue, overStatue = 400, 552, false, false
        Sfx.play("swoosh", 0.8)
        return
    end

    -- walking on through the doorway takes you to the other room
    if math.abs(walker.y - DOOR_Y) < DOOR_HALF then
        if room == "hall" and x < 0 and walker.x <= 36 then
            enter("achievements")
            walker.x, near = 740, nil
            Sfx.play("swoosh", 1.2)
        elseif room == "achievements" and x > 0 and walker.x >= 764 then
            enter("hall")
            walker.x, atStatue, overStatue = 60, false, false
            Sfx.play("swoosh", 1.2)
        end
    end
end

-- The character being summoned, as its number, or nil
function Castle.summoning()
    return summon and summon.who
end

local function startSummon(i)
    popup, hover = nil, nil
    if together then            -- online: only noted, and can still be changed
        together.chosen = i
        Sfx.play("level")
        return
    end
    summon = { who = i, t = 0, cue = 0 }
    Sfx.play("swoosh", 0.6)
end

-- The scene's sounds, each played as its moment passes
local CUES = { { RISE, "emp", 1.3 }, { SHOW, "swoosh", 1.2 }, { LEAVE, "laser", 0.7 }, { LAND, "explosion", 0.9 } }

local function updateSummon(dt)
    summon.t = summon.t + dt
    local nextCue = CUES[summon.cue + 1]
    if nextCue and summon.t >= nextCue[1] then
        Sfx.play(nextCue[2], nextCue[3])
        summon.cue = summon.cue + 1
    end
    if summon.t >= DONE then
        local who = summon.who
        summon = nil
        return who
    end
end

-- Returns the chosen character's number once its summoning has played out
function Castle.update(dt)
    clock = clock + dt
    updatePartner(dt)
    if summon then return updateSummon(dt) end
    Effects.update(dt)
    if popup or viewing then return end
    walk(dt)
    if room == "hall" then
        near = findNear()
    elseif room == "fallen" then
        atStatue = math.abs(walker.x - 400) < ALTAR.w / 2 + 50
            and walker.y > ALTAR.y - 65 and walker.y < ALTAR.y + ALTAR.h + 45
    else
        atStatue = math.abs(walker.x - STATUE_X) < 165 and walker.y < PLINTH.y + PLINTH.h + 45
    end
end

--
-- Input: each returns the chosen character's number, "back" for the main menu, or nil
--

local function openPopup(i)
    popup, hover, masteryPage = i, nil, false
    Sfx.play("swoosh", 1.6)
end

local function openRecords()
    viewing, hover = true, nil
    Sfx.play("swoosh", 1.6)
end

local function changeSkin(direction)
    Skins.step(CHARACTERS[popup].skin, direction)
end

-- Any of the confirming keys, or a click, ends the scene early
local function skipSummon()
    if summon.t < SKIP_DELAY then return end
    local who = summon.who
    summon = nil
    return who
end

function Castle.keypressed(key)
    if summon then
        if key == "return" or key == "kpenter" or key == "space" or key == "escape" then return skipSummon() end
        return
    end
    -- Space dashes while you are walking about; on a popup or screen it confirms
    if key == "space" and not popup and not viewing then return startDash() end
    local confirm = key == "return" or key == "kpenter" or key == "space"
    if viewing then
        local screen = room == "fallen" and Fallen or Records
        if screen.keypressed(key) == "close" then viewing = false end
        return
    end
    if room == "fallen" then
        if key == "escape" or key == "backspace" then       -- back up to the Hall of Glory
            enter("achievements")
            walker.x, walker.y, atStatue, overStatue = 400, 552, false, false
        elseif (confirm or key == "e") and atStatue and ready() then
            Fallen.open()
            openRecords()
        end
        return
    end
    if room == "achievements" then
        if key == "escape" or key == "backspace" then
            enter("hall")
            walker.x, walker.y, atStatue, overStatue = 60, DOOR_Y, false, false
        elseif (confirm or key == "e") and atStatue and ready() then
            openRecords()
        end
        return
    end
    if popup and masteryPage then
        if key == "escape" or key == "backspace" or key == "tab" or confirm then masteryPage = false end
        return
    end
    if popup then
        if key == "tab" then
            masteryPage, hover = true, nil
        elseif key == "escape" or key == "backspace" then
            popup = nil
        elseif key == "a" or key == "left" then
            changeSkin(-1)
        elseif key == "d" or key == "right" then
            changeSkin(1)
        elseif (key == "return" or key == "kpenter" or key == "space") and ready() then
            startSummon(popup)
        end
        return
    end
    if key == "escape" or key == "backspace" then return "back" end
    if (key == "return" or key == "kpenter" or key == "e") and near and ready() then
        openPopup(near)
    end
end

local function inside(x, y, r)
    return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

local function onStatue(x, y)
    local left, top, w, h = Statue.bounds(STATUE_X, STATUE_Y)
    return inside(x, y, { x = left, y = top, w = w, h = h }) or inside(x, y, PLINTH)
end

function Castle.mousemoved(x, y)
    hover = nil
    if summon then return end
    local buttons = masteryPage and { PAGE_BACK } or popup and { CONFIRM, CANCEL, PREV, NEXT, MASTERIES } or { BACK }
    for _, button in ipairs(buttons) do
        if inside(x, y, button) then hover = button end
    end
    if viewing and room == "fallen" then Fallen.mousemoved(x, y) end
    overStatue = not viewing and (room == "achievements" and onStatue(x, y)
        or room == "fallen" and inside(x, y, ALTAR))
end

function Castle.mousepressed(x, y, button)
    if button ~= 1 or not ready() then return end
    if summon then return skipSummon() end
    if viewing then
        local screen = room == "fallen" and Fallen or Records
        if screen.mousepressed(x, y) == "close" then viewing = false end
        return
    end
    if room == "fallen" then
        if inside(x, y, BACK) then return "back" end
        if inside(x, y, ALTAR) then
            Fallen.open()
            openRecords()
        end
        return
    end
    if room == "achievements" then
        if inside(x, y, BACK) then return "back" end
        if onStatue(x, y) then openRecords() end
        return
    end
    if popup and masteryPage then
        if inside(x, y, PAGE_BACK) then masteryPage, hover = false, nil end
        return
    end
    if popup then
        if inside(x, y, MASTERIES) then masteryPage, hover = true, nil
        elseif inside(x, y, CONFIRM) then startSummon(popup)
        elseif inside(x, y, CANCEL) then popup = nil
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

-- The floor and back wall that both rooms share
local function drawShell()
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
end

local function title(text, subtitle, y)
    y = y or 50
    love.graphics.setFont(fonts.title)
    color(0, 0, 0, 0.7)
    love.graphics.printf(text, 2, y + 2, 800, "center")
    color(240, 214, 140)
    love.graphics.printf(text, 0, y, 800, "center")
    love.graphics.setFont(fonts.text)
    color(255, 255, 255, 0.75)
    love.graphics.printf(subtitle, 0, 92, 800, "center")
end

-- An arched way through the side wall. `side` is -1 for the left, 1 for the right.
local function doorway(side)
    local x = side < 0 and 0 or 800 - 30
    local top, height = DOOR_Y - DOOR_HALF, DOOR_HALF * 2
    local frame = side < 0 and x + 30 or x - 8
    rect(x, top - 10, 30, height + 20, 14, 10, 20)
    rect(frame, top - 14, 8, height + 28, 176, 168, 184)
    rect(x, top - 18, 38, 10, 176, 168, 184)
    rect(x, top + height + 8, 38, 10, 130, 122, 138)
    for i = 0, 3 do         -- light spilling from the next room
        rect(side < 0 and x + i * 7 or x + 23 - i * 7, top, 7, height, 255, 200, 90, 0.26 - i * 0.06)
    end
end

local function drawRoom()
    drawShell()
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

    title("THE GREAT HALL", "Who will you be?")
    doorway(-1)
end

local function drawTrophyRoom()
    drawShell()
    -- red carpet from the doorway to the statue
    rect(STATUE_X - 42, DOOR_Y - 34, 842 - STATUE_X, 68, 128, 28, 40)
    rect(STATUE_X - 42, DOOR_Y - 28, 842 - STATUE_X, 4, 214, 176, 70)
    rect(STATUE_X - 42, DOOR_Y + 24, 842 - STATUE_X, 4, 214, 176, 70)
    rect(STATUE_X - 60, DOOR_Y - 34, 120, 634 - DOOR_Y, 128, 28, 40)
    rect(STATUE_X - 54, DOOR_Y - 34, 4, 634 - DOOR_Y, 214, 176, 70)
    rect(STATUE_X + 50, DOOR_Y - 34, 4, 634 - DOOR_Y, 214, 176, 70)

    banner(120, { 1, 0.8, 0.3 })
    banner(680, { 1, 0.8, 0.3 })
    torch(210, 96)
    torch(590, 96)
    torch(34, 96)
    torch(766, 96)
    doorway(1)
end

--
-- Drawing the characters
--

local function sprite(c)
    return Skins.equipped(c.skin).sprites[1].game.image
end

local function drawShot(i, x, y, angle, size)
    if CHARACTERS[i].shot == "bullet" then return Gun.drawBullet(x, y, angle, size) end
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

    -- the Dwarf's hammer: up overhead, then slammed down in front
    local hammer
    if c.id == "dwarf" then
        local rest, overhead, down = math.rad(-120), math.rad(-90), math.rad(10)
        hammer = rest
        if showing then
            if t < 0.35 then hammer = rest + (overhead - rest) * t / 0.35
            elseif t < 0.42 then hammer = overhead + (down - overhead) * (t - 0.35) / 0.07
            elseif t < 0.8 then hammer = down
            else hammer = down + (rest - down) * (t - 0.8) / 0.2 end
        end
    end

    love.graphics.setColor(1, 1, 1, 1)
    Anim.draw(actor, sprite(c), scale, pose)
    if hammer then
        if showing and t >= 0.42 and t < 0.75 then      -- the ground it struck
            love.graphics.setColor(1, 0.9, 0.7, 0.4 * (1 - (t - 0.42) / 0.33))
            love.graphics.ellipse("fill", x + 32 * k, y + 14 * k, 30 * k, 16 * k)
        end
        Dwarf.drawHammer(x + 4 * k, y + 6 * k, hammer, 2.6 * k)
    end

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
        -- shots leave the Gunslinger's muzzle (column 31, row 18.5 of the sheet)
        local from, flash, level = x + 26 * k, x + 28 * k, y + 2 * k
        if c.id == "cyber" then
            from, flash, level = x + 15 * scale, x + 15 * scale, y + 2.5 * scale
        end
        if t < 0.6 then
            drawShot(i, from + 100 * t * k, level, 0, k)
        end
        if t < 0.15 then
            love.graphics.setColor(1, 0.8, 0.3, 0.9)
            love.graphics.circle("fill", flash, level, (4 + 40 * t) * k)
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
    elseif c.id == "priest" then
        -- the beam reaching out from the scepter's tip, brightest as it hits
        local tx, ty = x + 9 * scale, y - 4 * scale
        local reach = 70 * k * math.min(1, t * 4)
        local glow = t < 0.5 and 1 - t * 2 or 0
        love.graphics.setBlendMode("add")
        love.graphics.setColor(1, 0.8, 0.3, 0.3 + 0.4 * glow)
        love.graphics.setLineWidth((6 + 4 * glow) * k)
        love.graphics.line(tx, ty, tx + reach, ty + 10 * k)
        love.graphics.setColor(1, 0.95, 0.7, 0.9)
        love.graphics.setLineWidth(2 * k)
        love.graphics.line(tx, ty, tx + reach, ty + 10 * k)
        love.graphics.circle("fill", tx + reach, ty + 10 * k, (3 + 4 * glow) * k)
        love.graphics.setBlendMode("alpha")
        love.graphics.setLineWidth(1)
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

    if not together then return end
    -- who has confirmed this one
    local mine = together.chosen == i
    local theirs = together.theirs == c.id
    if mine or theirs then
        local text = mine and theirs and "You + Partner" or mine and "You" or "Partner"
        local tw = fonts.plate:getWidth(text) + 14
        rect(x - tw / 2, y + 52, tw, 20, 20, 16, 24, 0.9)
        if mine then color(255, 224, 130) else color(150, 215, 255) end
        love.graphics.printf(text, x - 70, y + 53, 140, "center")
    end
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
    if skillNames(c) ~= "" then section("Active skills", skillNames(c)) end

    button(CONFIRM, "Confirm  (Enter)")
    button(CANCEL, "Cancel  (Esc)")
    button(MASTERIES, "Masteries  (Tab)")
end

-- The popup's character's mastery tree, over the popup
local function drawMasteryPage()
    local c = CHARACTERS[popup]
    rect(0, 0, 800, 600, 0, 0, 0, 0.55)
    color(24, 22, 34, 0.99)
    love.graphics.rectangle("fill", PANEL.x, PANEL.y, PANEL.w, PANEL.h, 14, 14)
    love.graphics.setColor(c.color)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", PANEL.x, PANEL.y, PANEL.w, PANEL.h, 14, 14)
    love.graphics.setLineWidth(1)

    love.graphics.setFont(fonts.name)
    love.graphics.setColor(c.color)
    love.graphics.printf(c.name .. " masteries", PANEL.x, PANEL.y + 14, PANEL.w, "center")

    local mx, my = love.mouse.getPosition()
    MasteryTree.drawPreview(Classes.byId[c.id], PANEL.x + 16, PANEL.y + 56, PANEL.w - 32, 360, mx, my)
    button(PAGE_BACK, "Back  (Esc)")
end

--
-- The summoning scene
--

local function progress(from, to)
    return math.max(0, math.min(1, (summon.t - from) / (to - from)))
end

-- A turning magic circle seen at an angle, `size` from 0 to 1
local function magicCircle(tint, size, alpha)
    if size <= 0 or alpha <= 0 then return end
    love.graphics.push()
    love.graphics.translate(CIRCLE_X, CIRCLE_Y + 50)
    love.graphics.scale(size, size * 0.38)
    love.graphics.setColor(tint[1], tint[2], tint[3], 0.18 * alpha)
    love.graphics.circle("fill", 0, 0, 170)
    love.graphics.setColor(tint[1], tint[2], tint[3], alpha)
    love.graphics.setLineWidth(6)
    love.graphics.circle("line", 0, 0, 170)
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", 0, 0, 142)
    -- two triangles make the star, turning slowly
    for turn = 0, 1 do
        local points = {}
        for k = 0, 2 do
            local a = clock * 0.8 + turn * math.pi / 3 + k * 2 * math.pi / 3
            points[#points + 1] = math.cos(a) * 142
            points[#points + 1] = math.sin(a) * 142
        end
        love.graphics.polygon("line", points)
    end
    for k = 0, 11 do        -- runes going round the other way
        local a = -clock * 1.4 + k * math.pi / 6
        love.graphics.rectangle("fill", math.cos(a) * 156 - 6, math.sin(a) * 156 - 6, 12, 12)
    end
    love.graphics.setLineWidth(1)
    love.graphics.pop()
end

local function lightPillar(tint, width, alpha)
    if width <= 0 then return end
    for layer = 3, 1, -1 do
        local w = width * layer / 3
        love.graphics.setColor(tint[1], tint[2], tint[3], alpha * 0.16)
        love.graphics.rectangle("fill", CIRCLE_X - w / 2, 0, w, CIRCLE_Y + 55)
    end
    love.graphics.setColor(1, 1, 1, alpha * 0.28)
    love.graphics.rectangle("fill", CIRCLE_X - width / 12, 0, width / 6, CIRCLE_Y + 55)
end

-- Sparks rising from the circle
local function sparks(tint, alpha)
    for i = 1, 36 do
        local run = (clock * (0.5 + (i % 5) * 0.12) + i * 0.618) % 1
        local x = CIRCLE_X + math.sin(i * 12.9) * 150 * (1 - run * 0.5)
        local y = CIRCLE_Y + 55 - run * 300
        love.graphics.setColor(tint[1], tint[2], tint[3], alpha * (1 - run))
        local size = 3 + i % 4
        love.graphics.rectangle("fill", x, y, size, size)
    end
end

local function caption(text, y, tint, alpha)
    love.graphics.setFont(fonts.title)
    love.graphics.setColor(0, 0, 0, 0.8 * alpha)
    love.graphics.printf(text, 2, y + 2, 800, "center")
    love.graphics.setColor(tint[1], tint[2], tint[3], alpha)
    love.graphics.printf(text, 0, y, 800, "center")
end

local function white(alpha)
    if alpha <= 0 then return end
    love.graphics.setColor(1, 1, 1, alpha)
    love.graphics.rectangle("fill", 0, 0, 800, 600)
end

-- In the hall: the circle, the character appearing in it, then leaving as a streak
local function drawSummoning(c)
    local t = summon.t
    drawRoom()
    for i = 1, #SPOTS do drawStation(i) end
    love.graphics.setColor(0, 0, 0, 0.75 * progress(0, 0.6))
    love.graphics.rectangle("fill", 0, 0, 800, 600)

    local leaving = progress(LEAVE, ARRIVE)
    magicCircle(c.color, 1 - (1 - progress(0, RISE))^3, 1 - leaving * 0.5)
    lightPillar(c.color, 220 * progress(RISE * 0.7, RISE + 0.3) * (1 - leaving * 0.7), 1)
    sparks(c.color, progress(0.2, RISE))

    if t >= RISE and leaving < 1 then
        local up = progress(RISE, SHOW)
        love.graphics.push()
        -- on leaving it thins, stretches and shoots upward
        love.graphics.translate(CIRCLE_X, CIRCLE_Y - 20 - 520 * leaving^2)
        love.graphics.scale(1 - 0.85 * leaving, 1 + 1.6 * leaving)
        love.graphics.translate(-CIRCLE_X, -(CIRCLE_Y - 20))
        if up < 1 then      -- it materializes from the feet up
            love.graphics.setScissor(CIRCLE_X - 200, CIRCLE_Y + 60 - 200 * up, 400, 200 * up + 1)
        end
        drawCharacter(summon.who, CIRCLE_X, CIRCLE_Y - 20, 4.4, t >= SHOW)
        love.graphics.setScissor()
        love.graphics.pop()
        if up < 1 then      -- the bright edge it appears along
            love.graphics.setColor(1, 1, 1, 0.9)
            love.graphics.rectangle("fill", CIRCLE_X - 70, CIRCLE_Y + 60 - 200 * up, 140, 4)
        end
    end

    caption("The " .. c.name .. " answers the summons", 110, c.color, progress(SHOW, SHOW + 0.3) * (1 - leaving))
    white(progress(LEAVE + 0.3, ARRIVE))
end

-- On the battlefield: it drops out of the sky onto the spot the run starts from
local function drawArrival(c, battlefield)
    local fall = progress(ARRIVE, LAND)
    local landed = progress(LAND, LAND + 0.5)
    local x, y = player.x, player.y
    local shake = summon.t >= LAND and (1 - landed) * 2 or 0

    love.graphics.push()
    love.graphics.translate((love.math.random() - 0.5) * shake, (love.math.random() - 0.5) * shake)
    love.graphics.setColor(1, 1, 1, 1)
    battlefield()

    love.graphics.setColor(0, 0, 0, 0.35 * fall)
    love.graphics.ellipse("fill", x, y + 22, 8 + 10 * fall, 3 + 3 * fall)
    local height = (y + 80) * (1 - fall^2)
    if fall < 1 then
        love.graphics.setColor(c.color[1], c.color[2], c.color[3], 0.6)
        love.graphics.rectangle("fill", x - 5, y - height - 90, 10, 90)
    end
    love.graphics.setColor(1, 1, 1, 1)
    drawCharacter(summon.who, x, y - height, 1.5, false)

    if summon.t >= LAND and landed < 1 then     -- the shockwave and dust of landing
        love.graphics.setColor(c.color[1], c.color[2], c.color[3], 1 - landed)
        love.graphics.setLineWidth(5 * (1 - landed) + 1)
        love.graphics.ellipse("line", x, y + 18, 20 + 130 * landed, 8 + 50 * landed)
        love.graphics.setLineWidth(1)
        love.graphics.setColor(0.86, 0.78, 0.6, 1 - landed)
        for i = 0, 9 do
            local a = i * math.pi / 5
            love.graphics.circle("fill", x + math.cos(a) * (18 + 55 * landed),
                y + 20 + math.sin(a) * (7 + 20 * landed), 6 * (1 - landed) + 2)
        end
    end
    love.graphics.pop()

    caption("To battle!", 150, c.color, progress(LAND, LAND + 0.2))
    white(1 - progress(ARRIVE, ARRIVE + 0.3))
end

local function drawScene(battlefield)
    local c = CHARACTERS[summon.who]
    if summon.t < ARRIVE then drawSummoning(c) else drawArrival(c, battlefield) end
    love.graphics.setFont(fonts.text)
    love.graphics.setColor(0, 0, 0, 0.7)
    love.graphics.printf("Enter or click to skip", 1, 575, 794, "right")
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.printf("Enter or click to skip", 0, 574, 794, "right")
    love.graphics.setColor(1, 1, 1, 1)
end

-- One of you walking about; online they are tinted and named apart
local function drawWalker(who, name, tint)
    color(0, 0, 0, 0.3)
    love.graphics.ellipse("fill", who.x, who.y + 22, 16, 5)
    love.graphics.setColor(tint[1], tint[2], tint[3], 1)
    if who == walker then Effects.drawDash(walker) end
    Anim.draw(who, travellerImage, 1.6)
    if together then
        love.graphics.setFont(fonts.text)
        color(0, 0, 0, 0.8)
        love.graphics.printf(name, who.x - 39, who.y - 43, 80, "center")
        love.graphics.setColor(tint[1], tint[2], tint[3], 1)
        love.graphics.printf(name, who.x - 40, who.y - 44, 80, "center")
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- You, and your partner if they are in this room. With `test`, only those it is true
-- of, so that some can be drawn behind a thing and the rest in front.
local function drawWalkers(test)
    local p = together and together.partner
    if p and p.room == room and (not test or test(p.walker)) then
        drawWalker(p.walker, "Partner", { 0.6, 0.85, 1 })
    end
    if not test or test(walker) then
        drawWalker(walker, "You", together and { 1, 0.92, 0.65 } or { 1, 1, 1 })
    end
end

-- Online: how the choosing stands, in the corner
local function drawStatus()
    if not (together and together.status) or viewing then return end
    love.graphics.setFont(fonts.text)
    local w = fonts.text:getWidth(together.status) + 20
    rect(790 - w, 10, w, 24, 0, 0, 0, 0.75)
    color(255, 255, 255)
    love.graphics.printf(together.status, 790 - w, 14, w, "center")
end

-- `aside` puts the hint at the right, clear of the stairs at the bottom
local function drawFooter(hint, aside)
    button(BACK, together and "Leave" or "Back", fonts.text)
    love.graphics.setFont(fonts.text)
    local x = aside and 480 or 250
    rect(x, 574, 300, 22, 0, 0, 0, 0.6)
    color(255, 255, 255)
    love.graphics.printf(hint, x, 577, 300, "center")
end

-- The stairs down from the Hall of Glory, at the foot of its carpet
local function drawStairsDown()
    local x, w = STATUE_X - STAIR_HALF, STAIR_HALF * 2
    rect(x - 8, 560, 8, 40, 176, 168, 184)
    rect(x + w, 560, 8, 40, 176, 168, 184)
    for i = 0, 3 do                                 -- each step darker than the last
        local shade = 70 - i * 18
        rect(x + i * 5, 564 + i * 9, w - i * 10, 9, shade, shade - 4, shade + 10)
        rect(x + i * 5, 564 + i * 9, w - i * 10, 2, 150 - i * 30, 142 - i * 30, 160 - i * 30)
    end
end

local function drawFallenRoom()
    drawShell()
    rect(0, 0, 800, 600, 10, 22, 34, 0.5)           -- colder and darker than upstairs

    -- the arch you came down through, and its carpet leading to the altar
    local x, w = 400 - STAIR_HALF, STAIR_HALF * 2
    rect(x - 10, 70, w + 20, WALL - 70, 150, 146, 166)
    rect(x, 80, w, WALL - 80, 8, 6, 14)
    for i = 0, 4 do rect(x + i * 4, WALL - 10 - i * 11, w - i * 8, 4, 90 - i * 16, 86 - i * 16, 104 - i * 16) end
    rect(358, WALL, 84, ALTAR.y - WALL + 20, 70, 38, 104)
    rect(364, WALL, 4, ALTAR.y - WALL + 20, 150, 200, 190)
    rect(432, WALL, 4, ALTAR.y - WALL + 20, 150, 200, 190)

    -- gravestones down both sides
    for i, spot in ipairs({ { 120, 230 }, { 210, 330 }, { 105, 450 }, { 215, 520 },
                            { 680, 230 }, { 590, 330 }, { 695, 450 }, { 585, 520 } }) do
        local gx, gy = spot[1], spot[2]
        color(0, 0, 0, 0.35)
        love.graphics.ellipse("fill", gx, gy + 2, 30, 7)
        color(112, 116, 128)
        love.graphics.rectangle("fill", gx - 20, gy - 40, 40, 42, 16, 16)
        rect(gx - 24, gy - 4, 48, 8, 78, 80, 92)
        rect(gx - 2, gy - 32, 4, 20, 58, 60, 72)
        rect(gx - 8, gy - 27, 16, 4, 58, 60, 72)
        if i % 3 == 0 then rect(gx + 4, gy - 40, 2, 14, 40, 40, 50) end     -- a crack
    end

    -- green flames
    for _, spot in ipairs({ { 210, 96 }, { 590, 96 }, { 34, 96 }, { 766, 96 } }) do
        local fx, fy = spot[1], spot[2]
        local flicker = love.math.noise(fx, clock * 7)
        color(90, 255, 200, 0.1 + 0.07 * flicker)
        love.graphics.circle("fill", fx, fy - 8, 44 + 8 * flicker)
        rect(fx - 4, fy, 8, 22, 60, 52, 46)
        rect(fx - 7, fy - 2, 14, 5, 40, 38, 44)
        local h = math.floor((12 + 10 * flicker) / 4) * 4
        rect(fx - 6, fy - 2 - h * 0.6, 12, h * 0.6, 30, 140, 120)
        rect(fx - 4, fy - 2 - h, 8, h * 0.6, 60, 210, 170)
        rect(fx - 2, fy - 2 - h * 0.7, 4, h * 0.5, 200, 255, 230)
    end
end

-- A low stone altar with the book of the fallen open on it
local function drawAltar(lit)
    local x, y, w, h = ALTAR.x, ALTAR.y, ALTAR.w, ALTAR.h
    color(0, 0, 0, 0.4)
    love.graphics.ellipse("fill", 400, y + h, w / 2 + 18, 12)
    if lit then
        color(90, 255, 200, 0.14 + 0.05 * math.sin(clock * 4))
        love.graphics.ellipse("fill", 400, y + 18, w / 2 + 26, 54)
    end
    rect(x, y + 14, w, h - 14, 92, 96, 110)
    rect(x - 8, y + 8, w + 16, 14, 140, 144, 160)
    rect(x - 8, y + h - 8, w + 16, 8, 62, 64, 78)

    -- the book
    color(86, 40, 34)
    love.graphics.polygon("fill", 352, y - 4, 400, y + 2, 448, y - 4, 454, y + 20, 400, y + 26, 346, y + 20)
    color(232, 222, 196)
    love.graphics.polygon("fill", 355, y - 6, 399, y, 399, y + 20, 350, y + 15)
    love.graphics.polygon("fill", 445, y - 6, 401, y, 401, y + 20, 450, y + 15)
    for i = 0, 2 do
        rect(360, y + 1 + i * 5, 32, 1, 120, 100, 80)
        rect(408, y + 1 + i * 5, 32, 1, 120, 100, 80)
    end

    -- a candle at either end
    for _, cx in ipairs({ x + 4, x + w - 12 }) do
        rect(cx, y - 8, 8, 18, 222, 214, 190)
        local flicker = love.math.noise(cx, clock * 6)
        color(120, 255, 200, 0.9)
        love.graphics.ellipse("fill", cx + 4, y - 14 - flicker * 2, 3, 6 + flicker * 2)
    end

    -- a skull on the front, and the name
    color(214, 208, 188)
    love.graphics.circle("fill", x + 22, y + 37, 9)
    rect(x + 17, y + 42, 10, 8, 214, 208, 188)
    rect(x + 16, y + 34, 5, 5, 30, 26, 30)
    rect(x + 23, y + 34, 5, 5, 30, 26, 30)
    rect(x + 38, y + 28, w - 48, 22, 30, 34, 42)
    love.graphics.setFont(fonts.plate)
    color(180, 255, 225)
    love.graphics.printf("THE FALLEN", x + 38, y + 30, w - 48, "center")
end

local function drawFallenHall()
    drawFallenRoom()
    -- whoever is above the altar stands behind it
    drawWalkers(function(who) return who.y < ALTAR.y + 10 end)
    drawAltar(overStatue or atStatue)
    drawWalkers(function(who) return who.y >= ALTAR.y + 10 end)
    title("HALL OF THE FALLEN", "", 24)
    drawFooter(atStatue and "Press Enter or click the altar" or "Click the altar to see the fallen", true)
    if viewing then Fallen.draw() end
    drawStatus()
    love.graphics.setColor(1, 1, 1, 1)
end

local function drawAchievements()
    drawTrophyRoom()
    drawStairsDown()

    -- marble plinth with a gold plate
    color(0, 0, 0, 0.35)
    love.graphics.ellipse("fill", STATUE_X, PLINTH.y + PLINTH.h, PLINTH.w / 2 + 20, 14)
    rect(PLINTH.x, PLINTH.y, PLINTH.w, PLINTH.h, 150, 142, 160)
    rect(PLINTH.x - 8, PLINTH.y - 6, PLINTH.w + 16, 14, 196, 188, 204)
    rect(PLINTH.x - 8, PLINTH.y + PLINTH.h - 10, PLINTH.w + 16, 10, 110, 102, 122)
    Statue.draw(STATUE_X, STATUE_Y - 4, overStatue or atStatue, clock)
    rect(STATUE_X - 76, PLINTH.y + 8, 152, 26, 214, 176, 70)
    rect(STATUE_X - 73, PLINTH.y + 11, 146, 20, 46, 32, 12)
    love.graphics.setFont(fonts.plate)
    color(255, 224, 130)
    love.graphics.printf("ACHIEVEMENTS", STATUE_X - 76, PLINTH.y + 12, 152, "center")

    -- the title goes over the statue's glow
    title("HALL OF GLORY", "")
    drawWalkers()
    drawFooter((atStatue and "Press Enter or click the statue") or "Click the statue to see your deeds", true)
    if viewing then Records.draw() end
    drawStatus()
    love.graphics.setColor(1, 1, 1, 1)
end

-- `battlefield` draws the first map, for the end of the summoning
function Castle.draw(battlefield)
    if summon then return drawScene(battlefield) end
    if room == "achievements" then return drawAchievements() end
    if room == "fallen" then return drawFallenHall() end
    drawRoom()

    -- back to front, with you among them
    for i = 1, BACK_ROW do drawStation(i) end
    drawWalkers(function(who) return who.y < SPOTS[BACK_ROW + 1][2] end)
    for i = BACK_ROW + 1, #SPOTS do drawStation(i) end
    drawWalkers(function(who) return who.y >= SPOTS[BACK_ROW + 1][2] end)

    drawFooter(near and ("Press Enter to talk to the " .. CHARACTERS[near].name)
        or "WASD to walk, Space to dash")

    if popup then drawPopup() end
    if popup and masteryPage then drawMasteryPage() end
    drawStatus()
    love.graphics.setColor(1, 1, 1, 1)
end

return Castle
