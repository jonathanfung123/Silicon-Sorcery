-- How characters move: a walk cycle cut from the still sprites, the lunge of an
-- attack, the player's weapon, monsters' arm swings and the warnings before their attacks.
-- Nothing here changes hitboxes or damage. Uses the global `player` from main.lua.

local C = require 'constants'

local Anim = {}

local FRAME = 32                -- sprite frames are 32x32, four to a 2x2 sheet
local LEG_ROWS = 5              -- how much of the bottom of a figure is legs
local LEG_LIFT = 2.2            -- sprite pixels a foot comes off the ground
local STEP_LENGTH = 16          -- pixels walked per step, for something player sized
local LUNGE_TIME = 0.18
local LUNGE_REACH = 7           -- pixels the body is thrown forward

local sheets = setmetatable({}, { __mode = "k" })   -- image -> its cut-up quads

--
-- Walking and lunging
--

local ARM_UP, ARM_DOWN = -1.9, 0.9      -- radians; 0 is how the arm is drawn, level
local ARM_GROW = 1.3                    -- the swinging arm is drawn a little larger

-- Works out where the legs are in a sheet, so call once for each character image.
-- `arm`, for a sheet with an arm that can swing: the frame it is cleanest in, the
-- rectangle holding it, the shoulder it turns about and how far the hand is from it.
function Anim.register(image, path, arm)
    local data = love.image.newImageData(path)
    local bottom, columns, count = 0, 0, 0
    for y = 0, FRAME - 1 do
        for x = 0, FRAME - 1 do
            local _, _, _, a = data:getPixel(x, y)
            if a > 0.5 then bottom = math.max(bottom, y) end
        end
    end
    local hip = bottom - LEG_ROWS + 1
    for y = hip, bottom do
        for x = 0, FRAME - 1 do
            local _, _, _, a = data:getPixel(x, y)
            if a > 0.5 then columns, count = columns + x + 0.5, count + 1 end
        end
    end
    local split = count > 0 and math.floor(columns / count + 0.5) or FRAME / 2

    local w, h = image:getDimensions()
    local frames = {}
    for i = 1, 4 do
        local fx, fy = (i - 1) % 2 * FRAME, math.floor((i - 1) / 2) * FRAME
        frames[i] = {
            body = love.graphics.newQuad(fx, fy, FRAME, hip, w, h),
            left = love.graphics.newQuad(fx, fy + hip, split, FRAME - hip, w, h),
            right = love.graphics.newQuad(fx + split, fy + hip, FRAME - split, FRAME - hip, w, h),
        }
    end
    sheets[image] = { frames = frames, hip = hip, split = split }
    if not arm then return end

    -- the same frame again in pieces that leave the arm out
    local fx, fy = (arm.frame - 1) % 2 * FRAME, math.floor((arm.frame - 1) / 2) * FRAME
    local function piece(x, y, pw, ph)
        return { quad = love.graphics.newQuad(fx + x, fy + y, pw, ph, w, h), x = x, y = y }
    end
    sheets[image].arm = {
        quad = love.graphics.newQuad(fx + arm.x, fy + arm.y, arm.w, arm.h, w, h),
        x = arm.x, y = arm.y, px = arm.px, py = arm.py, length = arm.length,
        body = {
            piece(0, 0, FRAME, arm.y),
            piece(0, arm.y, arm.x, arm.h),
            piece(0, arm.y + arm.h, FRAME, hip - arm.y - arm.h),
        },
        frame = frames[arm.frame],
    }
end

local function mix(from, to, t)
    return from + (to - from) * math.max(0, math.min(1, t))
end

local function soon(timer, lead)
    return timer and timer > 0 and timer < lead and 1 - timer / lead
end

-- The tank's or boss's coming throw, from 0 to 1, or false
local function throwing(e)
    if (e.stunTimer or 0) > 0 or not e.onScreen then return false end
    if e.kind == "tank" then return soon(e.throwTimer, C.THROW_WARNING) end
    return e.kind == "boss" and soon(e.bossThrowTimer, C.THROW_WARNING)
end

-- Where a monster's swinging arm is, or nil while it just hangs as drawn. It rises,
-- then comes down at the end of the wind-up: the moment it is down is the hit.
function Anim.armAngle(e)
    local m = e.melee
    if m then
        if m.phase == "windup" then
            if m.time > C.ENEMY_SWING then
                return mix(0, ARM_UP, (C.ENEMY_WINDUP - m.time) / (C.ENEMY_WINDUP - C.ENEMY_SWING) * 1.5)
            end
            return mix(ARM_UP, ARM_DOWN, 1 - m.time / C.ENEMY_SWING)
        end
        local since = C.ENEMY_RECOVER - m.time
        if since < C.ENEMY_STRIKE_SHOW then return ARM_DOWN end
    end
    local t = throwing(e)
    if t then return mix(0, ARM_UP, t * 2) end
end

local function state(actor)
    actor.anim = actor.anim or { x = actor.x, y = actor.y, phase = 0, walk = 0, face = 1,
                                 lunge = 0, angle = 0, strength = 0 }
    return actor.anim
end

-- Once a frame. Steps are paced by the distance actually covered, so anything
-- stunned or frozen stands still. `lookX` is what the actor is facing.
function Anim.update(actor, dt, lookX)
    local a = state(actor)
    local moved = math.sqrt((actor.x - a.x)^2 + (actor.y - a.y)^2)
    a.x, a.y = actor.x, actor.y
    local walking = dt > 0 and moved / dt > 20
    a.walk = math.max(0, math.min(1, a.walk + (walking and dt or -dt) * 8))
    if walking then
        local stride = STEP_LENGTH * math.max(1, (actor.radius or 16) / 16)
        a.phase = (a.phase + math.min(moved, stride) / stride * math.pi) % (2 * math.pi)
    end
    if math.abs(lookX - actor.x) > 3 then a.face = lookX < actor.x and -1 or 1 end
    a.lunge = math.max(0, a.lunge - dt)
end

-- Throws the body toward `angle`; a negative strength rocks it back instead
function Anim.attack(actor, angle, strength)
    local a = state(actor)
    a.lunge, a.angle, a.strength = LUNGE_TIME, angle, strength or 1
end

-- 1 just after an attack, 0 once it is over
function Anim.attackFade(actor)
    return state(actor).lunge / LUNGE_TIME
end

-- Where the body is drawn relative to the actor, and how it leans
function Anim.offset(actor)
    local a = state(actor)
    local step = math.sin(a.phase) * a.walk
    local push = math.sin(math.pi * a.lunge / LUNGE_TIME) * a.strength
    local size = math.max(1, (actor.radius or 16) / 16)
    local ox = math.cos(a.angle) * LUNGE_REACH * push * size
    local oy = math.sin(a.angle) * LUNGE_REACH * push * size - math.abs(step) * 2 * size
    local lean = step * 0.07 + math.cos(a.angle) * push * 0.16
    return ox, oy, lean, step, a.face
end

-- Runs `draw` in the pixel coordinates of the actor's sprite, following its movement
function Anim.inSpriteSpace(actor, scale, draw)
    local ox, oy, lean, _, face = Anim.offset(actor)
    love.graphics.push()
    love.graphics.translate(actor.x + ox, actor.y + oy)
    love.graphics.rotate(lean)
    love.graphics.scale(face * scale, scale)
    love.graphics.translate(-FRAME / 2, -FRAME / 2)
    draw()
    love.graphics.pop()
end

-- Draws a character's current frame centred on it, in the current color
function Anim.draw(actor, image, animation, scale)
    local sheet = sheets[image]
    local arm = sheet.arm
    local angle = arm and actor.kind and Anim.armAngle(actor)
    local quads = angle and arm.frame or sheet.frames[animation.position]
    local ox, oy, lean, step, face = Anim.offset(actor)

    love.graphics.push()
    love.graphics.translate(actor.x + ox, actor.y + oy)
    love.graphics.rotate(lean)
    love.graphics.scale(face * scale, scale)
    love.graphics.translate(-FRAME / 2, -FRAME / 2)
    -- legs first, so a lifted one tucks in behind the body
    love.graphics.draw(image, quads.left, 0, sheet.hip - math.max(0, step) * LEG_LIFT)
    love.graphics.draw(image, quads.right, sheet.split, sheet.hip - math.max(0, -step) * LEG_LIFT)
    if angle then       -- the body without its arm, then the arm turned at the shoulder
        for _, p in ipairs(arm.body) do love.graphics.draw(image, p.quad, p.x, p.y) end
        love.graphics.draw(image, arm.quad, arm.px, arm.py, angle, ARM_GROW, ARM_GROW,
            arm.px - arm.x, arm.py - arm.y)
    else
        love.graphics.draw(image, quads.body, 0, 0)
    end
    love.graphics.pop()
end

--
-- The player's weapon (the sword and fists are drawn by warrior.lua and brawler.lua)
--

local function drawBow(x, y, angle, pull)
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.rotate(angle)
    local bend = 1 - 0.25 * pull        -- the limbs draw in as the string comes back
    local tipX, tipY = 15 - 6 * pull, 15 * bend
    local limbs = { tipX, -tipY, 21, -9 * bend, 23, 0, 21, 9 * bend, tipX, tipY }
    love.graphics.setLineWidth(5)
    love.graphics.setColor(0.15, 0.08, 0.02, 1)
    love.graphics.line(limbs)
    love.graphics.setLineWidth(3)
    love.graphics.setColor(0.72, 0.46, 0.18, 1)
    love.graphics.line(limbs)

    local nock = tipX - 13 * pull
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 0.9)
    love.graphics.line(tipX, -tipY, nock, 0, tipX, tipY)
    if pull > 0.15 then     -- the next arrow, on the string
        love.graphics.setColor(0.9, 0.85, 0.7, 1)
        love.graphics.setLineWidth(2)
        love.graphics.line(nock, 0, nock + 26, 0)
        love.graphics.setColor(0.8, 0.85, 0.9, 1)
        love.graphics.polygon("fill", nock + 31, 0, nock + 24, -4, nock + 24, 4)
        love.graphics.setColor(0.95, 0.8, 0.6, 1)
        love.graphics.circle("fill", nock, 0, 3)   -- the drawing hand
    end
    love.graphics.pop()
    love.graphics.setLineWidth(1)
end

-- Drawn over the player. `charge` runs from 0 just after a shot to 1 when the next is due.
function Anim.drawWeapon(charge)
    local angle, fade = player.rotation, Anim.attackFade(player)
    if player.weapon == "bow" then
        local ox, oy = Anim.offset(player)
        drawBow(player.x + ox, player.y + oy, angle, math.max(0, math.min(1, charge)))
    elseif fade > 0.45 and (player.weapon == "gun" or player.weapon == "wand") then
        local x, y = player.x + math.cos(angle) * 26, player.y + math.sin(angle) * 26
        local size = (fade - 0.45) / 0.55
        if player.weapon == "gun" then      -- muzzle flash
            love.graphics.setColor(1, 0.85, 0.25, 0.95)
            for spike = -1, 1 do
                local a = angle + spike * 0.7
                local length = (spike == 0 and 20 or 11) * size
                love.graphics.polygon("fill", x + math.cos(a) * length, y + math.sin(a) * length,
                    x - math.sin(angle) * 4, y + math.cos(angle) * 4,
                    x + math.sin(angle) * 4, y - math.cos(angle) * 4)
            end
            love.graphics.setColor(1, 1, 0.9, 1)
            love.graphics.circle("fill", x, y, 5 * size)
        else                                -- a burst at the staff
            love.graphics.setColor(1, 0.5, 0.15, 0.6 * size)
            love.graphics.circle("fill", x, y, 6 + 10 * (1 - size))
            love.graphics.setColor(1, 0.95, 0.7, size)
            love.graphics.circle("line", x, y, 8 + 14 * (1 - size))
            love.graphics.circle("fill", x, y, 4)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

--
-- Monsters: warnings. Punches are the arm swing in Anim.draw.
--

-- A rock in the raised hand, ready to throw
local function heldRock(e, image)
    local arm = sheets[image].arm
    local ox, oy, _, _, face = Anim.offset(e)
    local scale = 1.5 * e.radius / C.ENEMY_TYPES.grunt.radius
    local angle, reach = Anim.armAngle(e), arm.length * ARM_GROW + 4
    local x = e.x + ox + face * (arm.px - FRAME / 2 + math.cos(angle) * reach) * scale
    local y = e.y + oy + (arm.py - FRAME / 2 + math.sin(angle) * reach) * scale
    love.graphics.setColor(0.35, 0.27, 0.22, 1)
    love.graphics.circle("fill", x, y, e.radius * 0.4, 7)
    love.graphics.setColor(0, 0, 0, 1)
    love.graphics.circle("line", x, y, e.radius * 0.4, 7)
end

-- Shown just before shots and throws, read from the timers that fire them
function Anim.drawWarnings(e, image)
    if (e.stunTimer or 0) > 0 then return end
    if e.kind == "shooter" and e.entered then
        local t = soon(e.fireTimer, C.SHOT_WARNING)
        if t then
            local a = math.atan2(player.y - e.y, player.x - e.x)
            local x, y = e.x + math.cos(a) * e.radius * 1.2, e.y + math.sin(a) * e.radius * 1.2
            love.graphics.setColor(1, 0.2, 0.25, 0.5)
            love.graphics.circle("fill", x, y, 4 + 10 * t)
            love.graphics.setColor(1, 0.9, 0.9, 1)
            love.graphics.circle("fill", x, y, 2 + 4 * t)
        end
    elseif e.kind == "boss" and e.onScreen then
        local t = soon(e.ringTimer, C.VOLLEY_WARNING) or soon(e.fanTimer, C.VOLLEY_WARNING)
        if t then       -- a ring closing in on the boss
            love.graphics.setColor(1, 0.25, 0.2, 0.4 + 0.6 * t)
            love.graphics.setLineWidth(5)
            love.graphics.circle("line", e.x, e.y, e.radius * (2 - 0.9 * t))
            love.graphics.setLineWidth(1)
        end
    end
    if throwing(e) then heldRock(e, image) end
    love.graphics.setColor(1, 1, 1, 1)
end

return Anim
