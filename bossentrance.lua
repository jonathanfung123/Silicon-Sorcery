-- The boss's arrival: the arena darkens under a growing shadow, the boss drops out
-- of the sky and slams down, then roars while a card names it. The fight waits for
-- it (main.lua only lets the player walk), and main.lua spawns the real boss where
-- and when this says.
-- Uses the globals `player`, `screenWidth` and `screenHeight` from main.lua.

local C = require 'constants'
local Anim = require 'anim'
local Monsters = require 'monsters'
local Levels = require 'levels'
local Sfx = require 'sfx'

local Heroes = require 'heroes'

local World = require 'world'
local Effects = require 'effects'

local BossEntrance = {}

-- When each part starts, in seconds
local FALL, IMPACT, ROAR, LENGTH = 0.8, 1.4, 1.65, 3.4
local SKIP_DELAY = 0.25         -- so a press already on its way can't skip it
local SETTLE = 2.2              -- how long the crater takes to fade afterwards
local TOP_SPOT, LOW_SPOT = 215, 420
local CLEAR = 170               -- it won't aim to land this close to the player

-- By monster level, as the boss's looks are (see monsters.lua)
local NAMES = {
    { "THE SIEGE BREAKER",  "A walking battering ram" },
    { "THE STORM OVERLORD", "Master of the live wire" },
    { "THE BLIGHT DEMON",   "Nothing grows where it steps" },
    { "THE EMBER COLOSSUS", "A furnace on legs" },
    { "THE FROST WARDEN",   "Keeper of the long winter" },
}
local PLAIN = { 1, 0.25, 0.2 }  -- the colour for a level that has none

local scene                     -- the arrival being played, or the crater it left
local font

local function radius()
    return C.ENEMY_TYPES.boss.radius
end

local function random(from, to)
    return from + love.math.random() * (to - from)
end

function BossEntrance.reset()
    scene = nil
end

-- True while the fight should wait
function BossEntrance.active()
    return scene ~= nil and not scene.done
end

local function landingSpot()
    if World.big then                   -- on open ground in view, away from the hero
        local _, top = World.view(player)       -- not the camera: both computers must agree
        local above = player.y - top > 300 and -200 or 200
        return World.open(player.x, player.y + above, radius())
    end
    local x, y = screenWidth / 2, TOP_SPOT
    local function near() return (player.x - x)^2 + (player.y - y)^2 < CLEAR^2 end
    if near() then y = LOW_SPOT end
    if near() then x = player.x < screenWidth / 2 and screenWidth * 0.7 or screenWidth * 0.3 end
    return x, y
end

function BossEntrance.start(level)
    local x, y = landingSpot()
    scene = { level = level or 1, x = x, y = y, t = 0, cue = 0, done = false, hit = false,
              debris = {}, cracks = {}, actor = { x = x, y = y, radius = radius() } }
    for i = 1, 40 do
        table.insert(scene.debris, { angle = random(0, 2 * math.pi), speed = random(110, 380),
            lift = random(30, 130), size = random(4, 11), dust = i % 4 == 0 })
    end
    for i = 1, 13 do        -- jagged splits in the ground
        local a = i * 2 * math.pi / 13 + random(-0.2, 0.2)
        local points, cx, cy = {}, x + math.cos(a) * 20, y + 40 + math.sin(a) * 10
        table.insert(points, cx)
        table.insert(points, cy)
        for _ = 1, 4 do
            local turn, step = a + random(-0.5, 0.5), random(18, 34)
            cx, cy = cx + math.cos(turn) * step, cy + math.sin(turn) * step * 0.7
            table.insert(points, cx)
            table.insert(points, cy)
        end
        table.insert(scene.cracks, points)
    end
    Sfx.play("rumble")
end

-- Where the boss will stand, and its level
function BossEntrance.landing()
    return scene.x, scene.y, scene.level
end

-- Nobody stays under (or inside) it; no harm done
local function pushClear()
    local dx, dy = player.x - scene.x, player.y - scene.y
    local d = math.sqrt(dx * dx + dy * dy)
    local reach = radius() + player.radius + 6
    if d >= reach then return end
    if d < 1 then dx, dy, d = 0, 1, 1 end
    player.x, player.y = World.clamp(scene.x + dx / d * reach, scene.y + dy / d * reach, player.radius)
end

local CUES = { { IMPACT, "smash" }, { ROAR, "roar" } }

-- Returns true on the frame the boss should be spawned
function BossEntrance.update(dt)
    if not scene then return false end
    if scene.done then
        scene.settled = scene.settled + dt
        if scene.settled >= SETTLE then scene = nil end
        return false
    end
    scene.t = scene.t + dt
    local nextCue = CUES[scene.cue + 1]
    if nextCue and scene.t >= nextCue[1] then
        Sfx.play(nextCue[2])
        scene.cue = scene.cue + 1
    end
    if scene.t >= IMPACT then
        scene.hit = true
        Heroes.standing(function() pushClear() end)
    end
    if scene.t >= LENGTH or scene.skipped then
        scene.done, scene.settled = true, 0
        Heroes.standing(function() pushClear() end)
        return true
    end
    return false
end

function BossEntrance.skip()
    if BossEntrance.active() and scene.t >= SKIP_DELAY then scene.skipped = true end
end

-- How far to jolt the picture this frame
function BossEntrance.shake()
    if not scene or scene.done then return 0, 0 end
    local t, strength = scene.t, 0
    if t < IMPACT then strength = 4 * (t / IMPACT) ^ 2
    else
        strength = 20 * math.max(0, 1 - (t - IMPACT) / 0.6) ^ 2
        if t > ROAR then strength = strength + 5 * math.max(0, 1 - (t - ROAR) / 1.1) end
    end
    return Effects.sway(t, strength)
end

local function progress(from, to)
    return math.max(0, math.min(1, (scene.t - from) / (to - from)))
end

local function colour()
    return Levels.list[scene.level].color or PLAIN
end

-- Under everyone: the dark, the shadow it casts, then the ground it breaks
function BossEntrance.drawGround()
    if not scene then return end
    local x, y = scene.x, scene.y
    if not scene.done then
        local dark = math.min(1, scene.t / 0.5) * (1 - progress(LENGTH - 0.4, LENGTH))
        love.graphics.setColor(0.02, 0, 0.04, 0.58 * dark)
        local left, top = World.camera()
        love.graphics.rectangle("fill", left - 40, top - 40, screenWidth + 80, screenHeight + 80)
    end

    if not scene.hit and not scene.done then
        local grow = progress(0, IMPACT)
        local pulse = 0.5 + 0.5 * math.sin(scene.t * 18)
        local c = colour()
        love.graphics.setColor(0, 0, 0, 0.35 + 0.4 * grow)
        love.graphics.ellipse("fill", x, y + 45, 20 + 75 * grow, 8 + 30 * grow)
        love.graphics.setColor(c[1], c[2], c[3], 0.35 + 0.5 * pulse)
        love.graphics.setLineWidth(3)
        love.graphics.ellipse("line", x, y + 45, 105 - 10 * pulse, 42 - 4 * pulse)
        love.graphics.setLineWidth(1)
    else
        local fade = scene.done and 1 - scene.settled / SETTLE or 1
        love.graphics.setColor(0.08, 0.05, 0.04, 0.55 * fade)
        love.graphics.ellipse("fill", x, y + 45, 100, 42)
        love.graphics.setColor(0, 0, 0, 0.8 * fade)
        love.graphics.setLineWidth(4)
        for _, points in ipairs(scene.cracks) do love.graphics.line(points) end
        local c = colour()
        love.graphics.setColor(c[1], c[2], c[3], 0.8 * fade * math.max(0, 1 - progress(IMPACT, LENGTH)))
        love.graphics.setLineWidth(1.5)
        for _, points in ipairs(scene.cracks) do love.graphics.line(points) end
        love.graphics.setLineWidth(1)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Over everyone: the boss falling and landing, and what its landing throws up
function BossEntrance.drawBoss()
    if not scene or scene.done or scene.t < FALL then return end
    local x, y, t = scene.x, scene.y, scene.t
    local since = t - IMPACT
    local c = colour()
    local image = Monsters.image({ kind = "boss", level = scene.level })
    local scale = 1.5 * radius() / C.ENEMY_TYPES.grunt.radius

    local height = (y + 160) * (1 - progress(FALL, IMPACT) ^ 2)
    local squash = since > 0 and math.max(0, 1 - since / 0.22) or 0
    local roar = t > ROAR and math.sin(math.min(1, (t - ROAR) / 1.1) * math.pi) or 0
    local swell = 1 + roar * (0.16 + 0.03 * math.sin(t * 40))

    if height > 1 then      -- streaks above it as it falls
        love.graphics.setColor(c[1], c[2], c[3], 0.45)
        for i = -2, 2 do love.graphics.rectangle("fill", x + i * 24 - 4, y - height - 190 + math.abs(i) * 18, 8, 140) end
    end

    local level = Levels.list[scene.level].color
    if level and since > 0 then
        love.graphics.setColor(level[1], level[2], level[3], 0.28)
        love.graphics.circle("fill", x, y, radius() * C.HALO_SCALE * swell)
    end

    love.graphics.push()
    love.graphics.translate(x, y + 45)      -- it squashes and swells about its feet
    love.graphics.scale(swell * (1 + 0.28 * squash), swell * (1 - 0.24 * squash))
    love.graphics.translate(-x, -(y + 45))
    scene.actor.y = y - height
    scene.actor.anim = nil                  -- held still however it moves
    love.graphics.setColor(1, 1, 1, 1)
    Anim.draw(scene.actor, image, scale)
    love.graphics.pop()

    if since > 0 then
        for ring = 0, 2 do                  -- shockwaves along the ground
            local p = (since - ring * 0.12) / 0.7
            if p > 0 and p < 1 then
                love.graphics.setColor(1, 0.93 - ring * 0.2, 0.75 - ring * 0.25, 1 - p)
                love.graphics.setLineWidth((1 - p) * (14 - ring * 3) + 1)
                local out = 40 + (360 - ring * 60) * (1 - (1 - p) ^ 2)
                love.graphics.ellipse("line", x, y + 45, out, out * 0.55)
            end
        end
        love.graphics.setLineWidth(1)
        local p = math.min(1, since / 1.0)
        for _, d in ipairs(scene.debris) do
            local out = 50 + d.speed * (1 - (1 - p) ^ 2) * 0.6
            local dx = x + math.cos(d.angle) * out
            local dy = y + 45 + math.sin(d.angle) * out * 0.55 - d.lift * 4 * p * (1 - p)
            if d.dust then
                love.graphics.setColor(0.72, 0.64, 0.52, 0.6 * (1 - p))
                love.graphics.circle("fill", dx, dy, d.size * (1 + 2 * p))
            else
                love.graphics.setColor(0.27, 0.22, 0.19, math.min(1, (1 - p) * 3))
                love.graphics.rectangle("fill", dx - d.size / 2, dy - d.size / 2, d.size, d.size)
            end
        end
    end

    if t > ROAR and roar > 0 then          -- the roar going out
        for ring = 0, 2 do
            local p = ((t - ROAR) * 1.6 + ring / 3) % 1
            love.graphics.setColor(c[1], c[2], c[3], (1 - p) * roar)
            love.graphics.setLineWidth(4)
            for side = 0, 1 do
                local from = side * math.pi - 0.6
                love.graphics.arc("line", "open", x, y - 12, 60 + 130 * p, from, from + 1.2)
            end
        end
        love.graphics.setLineWidth(1)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

local function printOutlined(text, x, y, scale, tint, alpha)
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.scale(scale, scale)
    love.graphics.setColor(0, 0, 0, alpha)
    for _, o in ipairs({ { -1.5, 0 }, { 1.5, 0 }, { 0, -1.5 }, { 0, 1.5 }, { 2.5, 2.5 } }) do
        love.graphics.printf(text, -400 + o[1], o[2], 800, "center")
    end
    love.graphics.setColor(tint[1], tint[2], tint[3], alpha)
    love.graphics.printf(text, -400, 0, 800, "center")
    love.graphics.pop()
end

-- Over the whole screen: the flash of landing and the name card
function BossEntrance.drawTitle()
    if not scene or scene.done then return end
    local t = scene.t
    local flash = t >= IMPACT and math.max(0, 1 - (t - IMPACT) / 0.2) or 0
    if flash > 0 then
        love.graphics.setColor(1, 1, 1, 0.6 * flash)
        love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)
    end

    font = font or love.graphics.newFont(24)
    local previous = love.graphics.getFont()
    love.graphics.setFont(font)

    if t >= ROAR then
        local c = colour()
        local into = 1 - (1 - progress(ROAR, ROAR + 0.28)) ^ 3
        local alpha = 1 - progress(LENGTH - 0.35, LENGTH)
        local top = scene.y < screenHeight / 2 and 352 or 84     -- clear of the boss
        local slide = (1 - into) * -screenWidth
        love.graphics.setColor(0.04, 0.01, 0.05, 0.88 * alpha)
        love.graphics.rectangle("fill", slide, top, screenWidth, 104)
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        love.graphics.rectangle("fill", slide, top, screenWidth, 5)
        love.graphics.rectangle("fill", slide, top + 99, screenWidth, 5)
        for i = 0, 5 do      -- hazard slashes at each end
            for _, edge in ipairs({ 12 + i * 16, screenWidth - 36 - i * 16 }) do
                love.graphics.setColor(c[1], c[2], c[3], alpha * (0.75 - i * 0.11))
                love.graphics.polygon("fill", slide + edge, top + 90, slide + edge + 8, top + 90,
                    slide + edge + 24, top + 14, slide + edge + 16, top + 14)
            end
        end
        local name = NAMES[scene.level]
        -- the words arrive from the other side
        printOutlined(name[1], screenWidth / 2 - slide, top + 16, 1.9, c, alpha)
        printOutlined(name[2], screenWidth / 2 - slide, top + 68, 0.85, { 0.9, 0.9, 0.95 }, alpha)
    end

    -- small, low on the right, where neither place of the card reaches
    printOutlined("Space or click to skip", screenWidth - 90, screenHeight - 118, 0.55, { 1, 1, 1 }, 0.85)
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

return BossEntrance
