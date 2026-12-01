-- The Ranger's bow: a click of the left button looses an arrow, and holding it charges
-- a stronger shot that goes when the button is let go. Nothing shoots by itself.
-- Uses the global `player` from main.lua. On the player: bowHold is the seconds the
-- button has been held (nil when it isn't), bowQueued the multiplier of a shot
-- waiting for the reload, and bowReload the seconds until the next can go.
-- Rain of Arrows is here too; it also uses the globals `enemies`, `screenWidth` and
-- `screenHeight`.

local Anim = require 'anim'
local C = require 'constants'
local CharSheet = require 'charsheet'
local World = require 'world'
local Controls = require 'controls'
local Levels = require 'levels'
local Skills = require 'skills'
local Stats = require 'stats'
local Sfx = require 'sfx'

local Effects = require 'effects'

local Bow = {}

local damageEnemy, getDamage        -- from main.lua
local rains = {}                    -- Rains of Arrows still going

-- The sheet's frames (see tools/ranger_sheet.py)
local LOOSE_TIME, FOLLOW_TIME = 0.07, 0.08      -- after an ordinary shot...
local CHARGED_LOOSE_TIME, CHARGED_FOLLOW_TIME = 0.16, 0.14    -- ...and after a charged one
-- Where the full draw's arrow point is, in the sheet's own pixels: ahead of the Ranger,
-- and above the ground
local SHEET_TIP_FORWARD, SHEET_TIP_HEIGHT = 15.4, 12

-- Which frame of the sheet to show, or nothing to stand or walk
local function sheetPose()
    if player.hp <= 0 then return end
    local hold = player.bowHold
    if hold then
        return hold < C.BOW_SLOW_AFTER and "nock" or hold < C.BOW_MEDIUM_TIME and "half" or "full"
    end
    if player.bowQueued then return player.bowQueued > 1 and "full" or "half" end
    local reload = player.bowReload or 0
    if reload <= 0 then return end
    local interval = C.BASE_SHOOT_RATE / Stats.attackSpeed(player)
    local since, charged = interval - reload, (player.bowShot or 1) > 1
    local loose = math.min(charged and CHARGED_LOOSE_TIME or LOOSE_TIME, interval * 0.4)
    if since < loose then return "loose" end
    if since < loose + math.min(charged and CHARGED_FOLLOW_TIME or FOLLOW_TIME, interval * 0.3) then
        return "follow"
    end
end

function Bow.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
    CharSheet.pose("bow", sheetPose)
end

-- Where the point of the drawn arrow is on screen, for the Ranger just drawn
local function arrowTip()
    if CharSheet.drewHero() then
        -- the sheet's arrow points the way it is drawn facing, not quite the aim
        local a = CharSheet.drewAngle()
        return player.x + math.cos(a) * SHEET_TIP_FORWARD * 1.5,
               player.y + (math.sin(a) * SHEET_TIP_FORWARD + 14 - SHEET_TIP_HEIGHT) * 1.5
    end
    local reach = Anim.arrowTip(Bow.pull())
    return player.x + math.cos(player.rotation) * reach, player.y + math.sin(player.rotation) * reach
end

function Bow.equipped()
    return player.weapon == "bow"
end

-- Drops any charge: at a new round, on pausing, and when frozen
function Bow.cancel()
    player.bowHold, player.bowQueued = nil, nil
end

function Bow.reset()
    Bow.cancel()
    player.bowReload = 0
    player.bowShot = nil
    rains = {}
end

-- The left button went down during a fight
function Bow.press()
    if Levels.frozen(player.status) then return end
    player.bowHold, player.bowQueued = 0, nil
end

-- 1 for an ordinary shot, 2 for a medium one, 3 at full charge
local function tier(hold)
    if hold >= C.BOW_MAX_TIME then return 3 end
    return hold >= C.BOW_MEDIUM_TIME and 2 or 1
end

-- `fire(multiplier)` is main.lua's: it looses the volley
function Bow.update(dt, fire)
    player.bowReload = math.max(0, (player.bowReload or 0) - dt)
    if not Bow.equipped() or Levels.frozen(player.status) then
        Bow.cancel()
        return
    end

    if player.bowHold then
        local before = tier(player.bowHold)
        player.bowHold = player.bowHold + dt
        local now = tier(player.bowHold)
        if now > before then Sfx.play("hit", now == 3 and 2.6 or 2) end    -- a click at each step
        if not Controls.down("fire") then
            player.bowQueued = C.BOW_MULT[now]      -- let go: the arrow is on its way
            player.bowHold = nil
        end
    end

    -- the arrow waits for the reload, so clicking never beats the fire rate
    if not player.bowHold and player.bowQueued and player.bowReload <= 1e-6 then
        local mult = player.bowQueued
        player.bowQueued = nil
        player.bowReload = C.BASE_SHOOT_RATE / Stats.attackSpeed(player)
        player.bowShot = mult           -- for how hard the release looks
        fire(mult)
    end
end

-- Less move speed while holding; a quick click doesn't slow (see stats.lua)
Stats.add("moveSpeed", "more", function(p)
    local hold = p.weapon == "bow" and p.bowHold
    return hold and hold >= C.BOW_SLOW_AFTER and C.BOW_MOVE_MULT - 1 or 0
end)

-- The screen shakes as an arrow strikes a monster: harder for a charged shot, and harder
-- still for a full one or a skill's arrow
local SHAKE, CHARGED_SHAKE, FULL_SHAKE = 3.5, 6, 9
local RAIN_SHAKE = 3            -- each volley of the rain that hits something

function Bow.hit(b)
    local power = b.power or 1
    local full = b.kind ~= "arrow" or power >= C.BOW_MULT[3]
    Effects.hitShake(full and FULL_SHAKE or power > 1 and CHARGED_SHAKE or SHAKE)
end

--
-- Rain of Arrows
--

function Bow.castRain(aimX, aimY)
    local mods = Skills.mods(player, "rain_of_arrows")
    local ticks = C.RAIN_TICKS + mods.projectiles
    local radius = C.RAIN_RADIUS * mods.area
    local arrows = {}       -- where each falling arrow lands, for the look only
    for i = 1, 22 do
        local a, d = love.math.random() * 2 * math.pi, math.sqrt(love.math.random()) * radius
        arrows[i] = { x = math.cos(a) * d, y = math.sin(a) * d, offset = love.math.random() }
    end
    table.insert(rains, {
        x = aimX, y = aimY, fromX = player.x, fromY = player.y, radius = radius, arrows = arrows,
        age = 0, nextTick = C.RAIN_DELAY, ticksLeft = ticks,
        length = C.RAIN_DELAY + ticks * C.RAIN_TICK,
        damage = getDamage(C.DAMAGE.rain_of_arrows) * mods.damage,
    })
    Sfx.play("swoosh", 2.2)
end

function Bow.updateRain(dt)
    for r = #rains, 1, -1 do
        local rain = rains[r]
        rain.age = rain.age + dt
        if rain.ticksLeft > 0 and rain.age >= rain.nextTick - 1e-6 then
            rain.nextTick = rain.nextTick + C.RAIN_TICK
            World.cut(rain.x, rain.y, rain.radius)
            rain.ticksLeft = rain.ticksLeft - 1
            -- backwards, since a kill removes the enemy
            for i = #enemies, 1, -1 do
                local e = enemies[i]
                local reach = rain.radius + e.radius
                if (e.x - rain.x)^2 + (e.y - rain.y)^2 < reach * reach then
                    damageEnemy(i, rain.damage, "physical", false, rain.x, rain.y)
                    Effects.hitShake(RAIN_SHAKE)
                end
            end
            Sfx.play("hit", 1.6)
        end
        if rain.age >= rain.length then table.remove(rains, r) end
    end
end

local function arrow(x, y, dx, dy)
    love.graphics.setColor(0.25, 0.15, 0.05, 1)
    love.graphics.setLineWidth(2)
    love.graphics.line(x - dx * 18, y - dy * 18, x, y)
    love.graphics.setColor(0.85, 0.9, 0.95, 1)
    love.graphics.circle("fill", x, y, 2.5)
end

function Bow.drawRain()
    for _, rain in ipairs(rains) do
        love.graphics.setColor(0.35, 0.25, 0.1, 0.22)
        love.graphics.circle("fill", rain.x, rain.y, rain.radius)
        love.graphics.setColor(1, 0.85, 0.4, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", rain.x, rain.y, rain.radius)
        if rain.age < C.RAIN_DELAY then     -- the volley climbing away from the bow
            local up = rain.age / C.RAIN_DELAY
            for i = -3, 3 do
                arrow(rain.fromX + i * 8 * up, rain.fromY - up * 320, i * 0.03, -1)
            end
        else
            for _, a in ipairs(rain.arrows) do      -- falling over and over
                local fall = (rain.age * 2.8 + a.offset) % 1
                local x, y = rain.x + a.x, rain.y + a.y
                arrow(x - (1 - fall) * 25, y - (1 - fall) * 140, 0.18, 0.98)
            end
        end
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

-- How far back the string is drawn, 0 to 1
function Bow.pull()
    if player.bowQueued then return 1 end
    if not player.bowHold then return 0 end
    return 0.35 + 0.65 * math.min(1, player.bowHold / C.BOW_MAX_TIME)
end

-- Energy gathering on the point of the arrow once a charge is worth something: a soft
-- glow with motes drawn into it, a little bigger at full charge, and a ring as each step
-- is reached. Looks only; it is timed by how long the string has been held.
local FLASH_TIME = 0.2
local ENERGY = {        -- by tier: the glow's size, and how many motes
    [2] = { size = 3.5, motes = 2 },
    [3] = { size = 5.2, motes = 4 },
}

local function drawEnergy(step, since, clock)
    local look, color = ENERGY[step], C.BOW_COLORS[step]
    local r, g, b = color[1], color[2], color[3]
    local x, y = arrowTip()
    local size = look.size * (1 + 0.1 * math.sin(clock * 16))

    love.graphics.setColor(r, g * 0.8, b * 0.5, 0.17)
    love.graphics.circle("fill", x, y, size * 2)
    love.graphics.setColor(r, g, b, 0.45)
    love.graphics.circle("fill", x, y, size * 1.25)
    love.graphics.setColor(1, 1, 0.9, 0.85)
    love.graphics.circle("fill", x, y, size * 0.55)

    -- motes falling in toward the point, over and over
    for i = 1, look.motes do
        local through = (clock * 2 + i / look.motes) % 1
        local angle = i * 2.4 + math.floor(clock * 2 + i / look.motes) * 1.7
        local out = size * (1.3 + 2.2 * (1 - through))
        love.graphics.setColor(r, g, b, 0.65 * math.min(1, through * 2))
        love.graphics.rectangle("fill", x + math.cos(angle) * out - 1, y + math.sin(angle) * out - 1, 2, 2)
    end

    if since < FLASH_TIME then      -- the step has just been reached
        local through = since / FLASH_TIME
        love.graphics.setLineWidth(1 + 1.5 * (1 - through))
        love.graphics.setColor(r, g, b, 0.6 * (1 - through))
        love.graphics.circle("line", x, y, size + (step == 3 and 13 or 9) * through)
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

-- A charged shot leaving the bow: a puff of air ahead of it, wider for a full charge
local BURST_TIME = 0.16

local function drawBurst()
    local mult = player.bowShot or 1
    if mult <= 1 or (player.bowReload or 0) <= 0 then return end
    local since = C.BASE_SHOOT_RATE / Stats.attackSpeed(player) - player.bowReload
    if since < 0 or since >= BURST_TIME then return end
    local full = mult == C.BOW_MULT[3]
    local through, a = since / BURST_TIME, player.rotation
    local fade, spread = 1 - through, full and 1.4 or 1
    local x, y = player.x + math.cos(a) * 24, player.y + math.sin(a) * 24
    love.graphics.setLineWidth(1 + (full and 2 or 1) * fade)
    love.graphics.setColor(1, 1, 1, 0.55 * fade)
    love.graphics.arc("line", "open", x, y, 9 + 20 * through * spread, a - 0.8, a + 0.8)
    love.graphics.setLineWidth(1.5)
    for side = -1, 1, 2 do          -- and a streak kicked out to each side
        local way = a + side * 0.6
        local from, to = 12 + 22 * through * spread, 20 + 34 * through * spread
        love.graphics.line(x + math.cos(way) * from, y + math.sin(way) * from,
                           x + math.cos(way) * to, y + math.sin(way) * to)
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

-- The energy on the arrow, the puff as it goes, and a small bar under the Ranger:
-- white, then yellow at medium and orange at full
function Bow.draw()
    if Bow.equipped() and player.hp > 0 then drawBurst() end
    if Bow.equipped() and player.hp > 0 then
        local held = player.bowHold
        if held and tier(held) > 1 then
            local step = tier(held)
            drawEnergy(step, held - (step == 3 and C.BOW_MAX_TIME or C.BOW_MEDIUM_TIME), held)
        elseif (player.bowQueued or 1) > 1 then     -- let go, and waiting on the reload
            drawEnergy(player.bowQueued == C.BOW_MULT[3] and 3 or 2, FLASH_TIME, love.timer.getTime())
        end
    end
    local hold = Bow.equipped() and player.bowHold
    if not hold or hold < C.BOW_SLOW_AFTER then return end
    local w, h = 40, 6
    local x, y = player.x - w / 2, player.y + 28
    love.graphics.setColor(0, 0, 0, 0.75)
    love.graphics.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
    love.graphics.setColor(C.BOW_COLORS[tier(hold)])
    love.graphics.rectangle("fill", x, y, w * math.min(1, hold / C.BOW_MAX_TIME), h)
    love.graphics.setColor(1, 1, 1, 0.9)
    local mark = x + w * C.BOW_MEDIUM_TIME / C.BOW_MAX_TIME
    love.graphics.line(mark, y - 2, mark, y + h + 2)
    love.graphics.setColor(1, 1, 1, 1)
end

-- What is in flight for one hero (see heroes.lua)
function Bow.export()
    return { rains }
end

function Bow.import(s)
    rains = s[1]
end

function Bow.fresh()
    return { {} }
end

return Bow
