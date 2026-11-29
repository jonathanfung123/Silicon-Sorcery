-- How characters move: a walk cycle cut from the still sprites, the lunge of an
-- attack, the player's weapon, monsters' arm swings and the warnings before their attacks.
-- Nothing here changes hitboxes or damage. Uses the global `player` from main.lua.

local C = require 'constants'

local Anim = {}

local FRAME = 32                -- sprite frames are 32x32, four to a 2x2 sheet
local LEG_ROWS = 5              -- how much of the bottom of a figure is legs
local LEG_LIFT = 2.2            -- sprite pixels a foot comes off the ground
local STEP_LENGTH = 16          -- pixels walked per step, for something player sized
local LUNGE_TIME = 0.18         -- how long an attack's effects last
local FACE_MARGIN = 14          -- pixels past centre before a character turns round

local sheets = setmetatable({}, { __mode = "k" })   -- image -> its cut-up quads

-- Where the arms are in a player sprite's first frame, as { x, y, width, height },
-- with the point each turns about or is centred on
local function arms(left, right)
    return { left = { x = left[1], y = left[2], w = left[3], h = left[4], px = left[5], py = left[6] },
             right = { x = right[1], y = right[2], w = right[3], h = right[4], px = right[5], py = right[6] } }
end
local WARRIOR_ARMS = arms({ 5, 14, 5, 8, 9, 15 }, { 22, 14, 5, 8, 23, 15 })     -- turn at the shoulder
local PLAYER_ARMS = {       -- by image file; a Brawler's "arms" are the gloves
    warrior = WARRIOR_ARMS, warrior_black_knight = WARRIOR_ARMS,
    warrior_paladin = WARRIOR_ARMS, warrior_viking = WARRIOR_ARMS,
    brawler = arms({ 1, 20, 5, 6, 3.5, 23 }, { 20, 19, 8, 8, 24, 23 }),
    brawler_boxer = arms({ 2, 14, 8, 9, 6, 18.5 }, { 21, 17, 10, 9, 26, 21 }),
    brawler_endoskeleton = arms({ 2, 18, 8, 9, 6, 22 }, { 21, 18, 8, 9, 25, 22 }),
    brawler_luchador = arms({ 2, 19, 8, 8, 6, 22.5 }, { 21, 19, 8, 8, 25, 22.5 }),
}

-- Splits the first frame into each arm and the body without it
local function cutArms(data, boxes, filter)
    local cut = {}
    for side, box in pairs(boxes) do
        local arm, body = love.image.newImageData(FRAME, FRAME), love.image.newImageData(FRAME, FRAME)
        body:paste(data, 0, 0, 0, 0, FRAME, FRAME)
        arm:paste(data, box.x, box.y, box.x, box.y, box.w, box.h)
        for y = box.y, box.y + box.h - 1 do
            for x = box.x, box.x + box.w - 1 do body:setPixel(x, y, 0, 0, 0, 0) end
        end
        local armImage, bodyImage = love.graphics.newImage(arm), love.graphics.newImage(body)
        armImage:setFilter(filter)
        bodyImage:setFilter(filter)
        cut[side] = { arm = armImage, body = bodyImage, px = box.px, py = box.py }
    end
    return cut
end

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

    local boxes = PLAYER_ARMS[path:match("([%w_]+)%.png$")]
    if boxes then
        local quads = {     -- the same legs, for an image that is one frame
            body = love.graphics.newQuad(0, 0, FRAME, hip, FRAME, FRAME),
            left = love.graphics.newQuad(0, hip, split, FRAME - hip, FRAME, FRAME),
            right = love.graphics.newQuad(split, hip, FRAME - split, FRAME - hip, FRAME, FRAME),
        }
        sheets[image].cut, sheets[image].cutQuads = cutArms(data, boxes, (image:getFilter())), quads
    end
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
    if math.abs(lookX - actor.x) > FACE_MARGIN then a.face = lookX < actor.x and -1 or 1 end
    a.lunge = math.max(0, a.lunge - dt)
end

-- Starts the clock on an attack, for the muzzle flash and staff burst
function Anim.attack(actor)
    state(actor).lunge = LUNGE_TIME
end

-- Where a player sprite's arm rests, in sprite pixels
function Anim.armRest(image, side)
    local cut = sheets[image] and sheets[image].cut
    if cut then return cut[side].px, cut[side].py end
end

-- 1 just after an attack, 0 once it is over
function Anim.attackFade(actor)
    return state(actor).lunge / LUNGE_TIME
end

-- Bodies hold still, with no bobbing, leaning or lunging: only legs and arms move.
-- Returns how far through a step the legs are (-1 to 1) and which way the actor faces.
function Anim.pose(actor)
    local a = state(actor)
    return math.sin(a.phase) * a.walk, a.face
end

-- Runs `draw` in the pixel coordinates of the actor's sprite, following its movement
function Anim.inSpriteSpace(actor, scale, draw)
    local _, face = Anim.pose(actor)
    love.graphics.push()
    love.graphics.translate(actor.x, actor.y)
    love.graphics.scale(face * scale, scale)
    love.graphics.translate(-FRAME / 2, -FRAME / 2)
    draw()
    love.graphics.pop()
end

local function drawLegs(sheet, image, quads, step)
    love.graphics.draw(image, quads.left, 0, sheet.hip - math.max(0, step) * LEG_LIFT)
    love.graphics.draw(image, quads.right, sheet.split, sheet.hip - math.max(0, -step) * LEG_LIFT)
end

-- Draws a character's current frame centred on it, in the current color.
-- `pose` moves one of the player's own arms: { side = "left" or "right", turn, dx, dy, grow },
-- with dx and dy in sprite pixels.
function Anim.draw(actor, image, scale, pose)
    local sheet = sheets[image]
    local swing = sheet.arm
    local angle = swing and actor.kind and Anim.armAngle(actor)
    -- one frame is held: the sheet's idle loop shifts the whole figure about.
    -- Monsters use the frame with the arm level, the one the swing is cut from.
    local quads = swing and swing.frame or sheet.frames[1]
    local cut = pose and sheet.cut and sheet.cut[pose.side]
    local step, face = Anim.pose(actor)

    love.graphics.push()
    love.graphics.translate(actor.x, actor.y)
    love.graphics.scale(face * scale, scale)
    love.graphics.translate(-FRAME / 2, -FRAME / 2)
    -- legs first, so a lifted one tucks in behind the body
    if cut then
        drawLegs(sheet, cut.body, sheet.cutQuads, step)
        love.graphics.draw(cut.body, sheet.cutQuads.body, 0, 0)
        local grow = pose.grow or 1
        love.graphics.draw(cut.arm, cut.px + (pose.dx or 0), cut.py + (pose.dy or 0), pose.turn or 0,
            grow, grow, cut.px, cut.py)
    else
        drawLegs(sheet, image, quads, step)
        if angle then   -- the body without its arm, then the arm turned at the shoulder
            for _, p in ipairs(swing.body) do love.graphics.draw(image, p.quad, p.x, p.y) end
            love.graphics.draw(image, swing.quad, swing.px, swing.py, angle, ARM_GROW, ARM_GROW,
                swing.px - swing.x, swing.py - swing.y)
        else
            love.graphics.draw(image, quads.body, 0, 0)
        end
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

-- Drawn over the player. `charge` is how far back the bowstring is, 0 to 1.
function Anim.drawWeapon(charge)
    local angle, fade = player.rotation, Anim.attackFade(player)
    if player.weapon == "bow" then
        drawBow(player.x, player.y, angle, math.max(0, math.min(1, charge)))
    elseif fade > 0.45 and (player.weapon == "gun" or player.weapon == "wand" or player.weapon == "focus") then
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
        elseif player.weapon == "focus" then   -- a violet pulse from the orb
            love.graphics.setColor(0.75, 0.45, 1, 0.6 * size)
            love.graphics.circle("fill", x, y, 6 + 10 * (1 - size))
            love.graphics.setColor(0.95, 0.85, 1, size)
            love.graphics.circle("line", x, y, 8 + 14 * (1 - size))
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
    local _, face = Anim.pose(e)
    local scale = 1.5 * e.radius / C.ENEMY_TYPES.grunt.radius
    local angle, reach = Anim.armAngle(e), arm.length * ARM_GROW + 4
    local x = e.x + face * (arm.px - FRAME / 2 + math.cos(angle) * reach) * scale
    local y = e.y + (arm.py - FRAME / 2 + math.sin(angle) * reach) * scale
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
