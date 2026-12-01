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
local BRAWLER_ARMS = arms({ 1, 18, 9, 7, 6, 21 }, { 22, 18, 9, 7, 26, 21 })
local PLAYER_ARMS = {       -- by image file; a Brawler's "arms" are the gloves
    warrior = WARRIOR_ARMS, warrior_black_knight = WARRIOR_ARMS,
    warrior_paladin = WARRIOR_ARMS, warrior_mercenary = WARRIOR_ARMS,
    brawler = BRAWLER_ARMS, brawler_boxer = BRAWLER_ARMS,
    brawler_endoskeleton = BRAWLER_ARMS, brawler_luchador = BRAWLER_ARMS,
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

-- Where a figure's legs are: the row they start at and the column between them
local function findLegs(data)
    local size = data:getWidth()
    local function solid(x, y)
        local _, _, _, alpha = data:getPixel(x, y)
        return alpha > 0.5
    end
    local bottom, columns, count = 0, 0, 0
    for y = 0, size - 1 do
        for x = 0, size - 1 do
            if solid(x, y) then bottom = math.max(bottom, y) end
        end
    end
    local hip = bottom - math.floor(LEG_ROWS * size / FRAME + 0.5) + 1
    for y = hip, bottom do
        for x = 0, size - 1 do
            if solid(x, y) then columns, count = columns + x + 0.5, count + 1 end
        end
    end
    return hip, count > 0 and math.floor(columns / count + 0.5) or size / 2
end

-- The leg and body pieces of a one frame image
local function pieces(size, hip, split)
    return {
        body = love.graphics.newQuad(0, 0, size, hip, size, size),
        left = love.graphics.newQuad(0, hip, split, size - hip, size, size),
        right = love.graphics.newQuad(split, hip, size - split, size - hip, size, size),
    }
end

-- Call once for each of the player's sheets
function Anim.register(image, path)
    -- the first frame is the one held; legs are measured from it
    local data = love.image.newImageData(path)
    local first = love.image.newImageData(FRAME, FRAME)
    first:paste(data, 0, 0, 0, 0, FRAME, FRAME)
    local hip, split = findLegs(first)

    local w, h = image:getDimensions()
    sheets[image] = { hip = hip, split = split, size = FRAME, quads = {
        body = love.graphics.newQuad(0, 0, FRAME, hip, w, h),
        left = love.graphics.newQuad(0, hip, split, FRAME - hip, w, h),
        right = love.graphics.newQuad(split, hip, FRAME - split, FRAME - hip, w, h),
    } }

    local boxes = PLAYER_ARMS[path:match("([%w_]+)%.png$")]
    if boxes then
        sheets[image].cut = cutArms(data, boxes, (image:getFilter()))
        sheets[image].cutQuads = pieces(FRAME, hip, split)     -- the same legs, for a one frame image
    end
end

-- A monster: its body, and its arm drawn apart so it can swing. `spec` is from monsters.lua.
function Anim.registerMonster(body, armImage, path, spec)
    body:setFilter("linear", "linear")
    armImage:setFilter("linear", "linear")
    local size = body:getWidth()
    local hip, split = findLegs(love.image.newImageData(path))
    sheets[body] = { hip = hip, split = split, size = size, quads = pieces(size, hip, split),
                     arm = armImage, spec = spec }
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
function Anim.armAngle(e, up, down)
    up, down = up or ARM_UP, down or ARM_DOWN
    local m = e.melee
    if m then
        if m.phase == "windup" then
            if m.time > C.ENEMY_SWING then
                return mix(0, up, (C.ENEMY_WINDUP - m.time) / (C.ENEMY_WINDUP - C.ENEMY_SWING) * 1.5)
            end
            return mix(up, down, 1 - m.time / C.ENEMY_SWING)
        end
        local since = C.ENEMY_RECOVER - m.time
        if since < C.ENEMY_STRIKE_SHOW then return down end
    end
    local t = throwing(e)
    if t then return mix(0, up, t * 2) end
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

-- Keeps pixel art sharp and even at any size: each art pixel stays one flat square,
-- with only the single screen pixel on its edge blended. Plain enlarging would smear
-- the art, and nearest-neighbour makes some pixels wider than others.
local CRISP = [[
    extern vec2 size;
    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 pixel = uv * size;
        vec2 edge = floor(pixel + 0.5);
        pixel = edge + clamp((pixel - edge) / fwidth(pixel), -0.5, 0.5);
        return Texel(tex, pixel / size) * color;
    }
]]
local crisp

-- Draws with that shader, unless the caller has one on already (the red hit flash)
local function sharply(image, draw)
    if love.graphics.getShader() then return draw() end
    crisp = crisp or love.graphics.newShader(CRISP)
    crisp:send("size", { image:getDimensions() })
    love.graphics.setShader(crisp)
    draw()
    love.graphics.setShader()
end

local function drawLegs(sheet, image, quads, step)
    local lift = LEG_LIFT * sheet.size / FRAME
    love.graphics.draw(image, quads.left, 0, sheet.hip - math.max(0, step) * lift)
    love.graphics.draw(image, quads.right, sheet.split, sheet.hip - math.max(0, -step) * lift)
end

Anim.crisp = sharply       -- for art drawn without legs or an arm

-- Draws a character centred on it, in the current color. `scale` is for 32 pixel art.
-- `pose` moves one of the player's own arms: { side = "left" or "right", turn, dx, dy, grow },
-- with dx and dy in sprite pixels.
function Anim.draw(actor, image, scale, pose)
    local sheet = sheets[image]
    local spec = sheet.spec
    local cut = pose and sheet.cut and sheet.cut[pose.side]
    local step, face = Anim.pose(actor)
    if spec then scale = scale * FRAME / sheet.size * (spec.shrink or 1) end

    love.graphics.push()
    love.graphics.translate(actor.x, actor.y)
    love.graphics.scale(face * scale, scale)
    love.graphics.translate(-sheet.size / 2, -sheet.size / 2)
    -- legs first, so a lifted one tucks in behind the body
    if cut then     -- one frame images, each with its own size for the shader
        sharply(cut.body, function()
            drawLegs(sheet, cut.body, sheet.cutQuads, step)
            love.graphics.draw(cut.body, sheet.cutQuads.body, 0, 0)
        end)
        local grow = pose.grow or 1
        sharply(cut.arm, function()
            love.graphics.draw(cut.arm, cut.px + (pose.dx or 0), cut.py + (pose.dy or 0), pose.turn or 0,
                grow, grow, cut.px, cut.py)
        end)
    else
        sharply(image, function()
            drawLegs(sheet, image, sheet.quads, step)
            love.graphics.draw(image, sheet.quads.body, 0, 0)
        end)
        if spec then    -- the arm over the body, turned at the shoulder when swinging
            local angle = Anim.armAngle(actor, spec.up, spec.down)
            local grow = angle and (spec.grow or ARM_GROW) or 1
            sharply(sheet.arm, function()
                love.graphics.draw(sheet.arm, spec.px, spec.py, angle or 0, grow, grow, spec.px, spec.py)
            end)
        end
    end
    love.graphics.pop()
end

--
-- The player's weapon (the sword and fists are drawn by warrior.lua and brawler.lua)
--

-- How far ahead of the bearer the point of the arrow on the string is, `pull` being how
-- far back the string is drawn (0 to 1); matches drawBow below
function Anim.arrowTip(pull)
    return 46 - 19 * math.max(0, math.min(1, pull))
end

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

-- Drawn over the player. `charge` is how far back the bowstring is, 0 to 1;
-- `muzzle` is where a gun's flash goes, as { x, y }.
function Anim.drawWeapon(charge, muzzle)
    local angle, fade = player.rotation, Anim.attackFade(player)
    if player.weapon == "bow" then
        drawBow(player.x, player.y, angle, math.max(0, math.min(1, charge)))
    elseif fade > 0.45 and (player.weapon == "gun" or player.weapon == "wand" or player.weapon == "focus") then
        local x, y = player.x + math.cos(angle) * 26, player.y + math.sin(angle) * 26
        if player.weapon == "gun" and muzzle then x, y = muzzle[1], muzzle[2] end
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
    local sheet = sheets[image]
    local spec = sheet.spec
    local _, face = Anim.pose(e)
    local scale = 1.5 * e.radius / C.ENEMY_TYPES.grunt.radius * FRAME / sheet.size * (spec.shrink or 1)
    local angle = spec.rest + Anim.armAngle(e, spec.up, spec.down)
    local reach = spec.length * (spec.grow or ARM_GROW) + 4
    local x = e.x + face * (spec.px - sheet.size / 2 + math.cos(angle) * reach) * scale
    local y = e.y + (spec.py - sheet.size / 2 + math.sin(angle) * reach) * scale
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
