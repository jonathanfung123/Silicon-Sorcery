-- The desert's own monsters: sand worms, which travel underground and burst up, and
-- mummies, which run at the player and blow themselves up.
-- Uses the globals `player`, `enemies`, `blasts`, `screenWidth` and `screenHeight`
-- from main.lua.

local Effects = require 'effects'
local C = require 'constants'
local Heroes = require 'heroes'
local Levels = require 'levels'
local Arenas = require 'arenas'
local Sfx = require 'sfx'

local Desert = {}

local hurtPlayer                    -- from main.lua

local under = {}                    -- worms below ground: not in `enemies`, so nothing can touch them
local bombs = {}                    -- mummies killed while pulsing, about to go off where they fell

function Desert.setup(deps)
    hurtPlayer = deps.hurtPlayer
end

function Desert.reset()
    under, bombs = {}, {}
end

-- Worms below ground, which still take up room on the board
function Desert.burrowed()
    return #under
end

-- Monsters and blasts still to come that `enemies` doesn't hold
function Desert.pending()
    return #under + #bombs
end

local function distanceTo(thing)
    return math.sqrt((thing.x - player.x)^2 + (thing.y - player.y)^2)
end

local function burrow(e)
    e.state, e.time, e.hitFlash, e.melee = "under", 0, 0, nil
    table.insert(under, e)
end

-- A newly spawned worm starts below ground
function Desert.addWorm(e)
    burrow(e)
end

-- Fields a newly spawned mummy needs on top of the usual enemy ones
function Desert.initMummy(e)
    e.fuse = nil                    -- seconds until it goes off, once lit
    e.pulse = 0
end

local function explode(x, y, damage, level)
    local source = { kind = "mummy", level = level, x = x, y = y }
    Heroes.standing(function()
        if distanceTo({ x = x, y = y }) < C.MUMMY_BLAST_RADIUS + player.radius / 2 then
            hurtPlayer(damage, level, nil, source)
        end
    end)
    table.insert(blasts, { x = x, y = y, radius = C.MUMMY_BLAST_RADIUS,
                           timer = C.PORTAL_BLAST_TIME, color = { 1, 0.45, 0.1 } })
    Sfx.play("explosion")
end

-- Call when an enemy is killed: a lit mummy still goes off, where it fell
function Desert.onDeath(e)
    if e.kind == "mummy" and e.fuse then
        table.insert(bombs, { x = e.x, y = e.y, damage = e.damage, level = e.level,
                              time = C.MUMMY_DEATH_FUSE, total = C.MUMMY_DEATH_FUSE,
                              pulse = e.pulse })
    end
end

-- The pulse beats faster as `left` (from 1 to 0) runs down
local function beat(thing, left, dt)
    thing.pulse = thing.pulse + dt * (C.MUMMY_PULSE_SLOW + (C.MUMMY_PULSE_FAST - C.MUMMY_PULSE_SLOW) * (1 - left))
end

local function updateMummies(dt)
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e.kind == "mummy" and (e.stunTimer or 0) <= 0 then     -- a stun holds the fuse too
            Heroes.target(e.x, e.y)
            local onScreen = e.x > 0 and e.x < screenWidth and e.y > 0 and e.y < screenHeight
            if not e.fuse and onScreen and distanceTo(e) < C.MUMMY_FUSE_RANGE then
                e.fuse = C.MUMMY_FUSE
            elseif e.fuse then
                e.fuse = e.fuse - dt
                beat(e, math.max(0, e.fuse / C.MUMMY_FUSE), dt)
                if e.fuse <= 0 then
                    table.remove(enemies, i)        -- its own blast: no kill for the player
                    explode(e.x, e.y, e.damage, e.level)
                end
            end
        end
    end

    Heroes.use(1)
    for i = #bombs, 1, -1 do
        local b = bombs[i]
        b.time = b.time - dt
        beat(b, math.max(0, b.time / b.total), dt)
        if b.time <= 0 then
            table.remove(bombs, i)
            explode(b.x, b.y, b.damage, b.level)
        end
    end
end

local function emerge(worm)
    worm.state, worm.time = "up", 0
    table.insert(enemies, worm)
    Arenas.addHole(worm.x, worm.y)
    Heroes.standing(function()
        if distanceTo(worm) < C.WORM_STRIKE_RADIUS + player.radius then
            hurtPlayer(worm.damage, worm.level, nil, worm)
        end
    end)
    table.insert(blasts, { x = worm.x, y = worm.y, radius = C.WORM_STRIKE_RADIUS,
                           timer = C.PORTAL_BLAST_TIME, color = { 0.8, 0.65, 0.35 } })
    Sfx.play("explosion", 1.4)
end

local function updateWorms(dt)
    -- above ground: bite whatever touches, then dig back down
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e.kind == "worm" and (e.stunTimer or 0) <= 0 then
            e.time = e.time + dt
            Heroes.standing(function()
                if distanceTo(e) < e.radius + player.radius then hurtPlayer(e.damage, e.level, nil, e) end
            end)
            if e.time >= C.WORM_UP_TIME then
                table.remove(enemies, i)
                burrow(e)
            end
        end
    end

    for i = #under, 1, -1 do
        local e = under[i]
        e.time = e.time + dt
        Heroes.target(e.x, e.y)         -- it tunnels after whoever is nearest
        if e.state == "under" then
            local dx, dy = player.x - e.x, player.y - e.y
            local d = math.sqrt(dx * dx + dy * dy)
            if d > 1 then
                local step = math.min(d, e.speed * dt)
                e.x, e.y = e.x + dx / d * step, e.y + dy / d * step
            end
            local onScreen = e.x >= e.radius and e.x <= screenWidth - e.radius
                and e.y >= e.radius and e.y <= screenHeight - e.radius
            if onScreen and e.time >= C.WORM_UNDER_MIN
                and (d < C.WORM_STRIKE_RADIUS or e.time >= C.WORM_UNDER_MAX) then
                e.state, e.time = "warn", 0         -- it stops here, and can be dodged
            end
        elseif e.time >= C.WORM_WARN_TIME then
            table.remove(under, i)
            emerge(e)
        end
    end
    Heroes.use(1)
end

function Desert.update(dt)
    updateMummies(dt)
    updateWorms(dt)
end

--
-- Drawing
--

-- On the ground, under everyone: moving mounds, the cracks where a worm is about to
-- come up, and the reach of a lit mummy
function Desert.drawGround()
    local now = love.timer.getTime()
    for _, e in ipairs(under) do
        if e.state == "under" then
            local wobble = math.sin(now * 14 + e.x * 0.1) * 2
            love.graphics.setColor(0.45, 0.32, 0.16, 0.9)
            love.graphics.ellipse("fill", e.x, e.y + 6, 22 + wobble, 11)
            love.graphics.setColor(0.68, 0.52, 0.28, 1)
            love.graphics.ellipse("fill", e.x, e.y + 2, 15 + wobble, 8)
            love.graphics.setColor(0.45, 0.32, 0.16, 1)
            for i = 1, 3 do
                local a = now * 6 + i * 2.1
                love.graphics.rectangle("fill", e.x + math.cos(a) * 24, e.y + 6 + math.sin(a) * 10, 4, 4)
            end
        else
            local p = e.time / C.WORM_WARN_TIME
            local x = e.x + math.sin(now * 60) * 2
            love.graphics.setColor(0.85, 0.15, 0.1, 0.18 + 0.2 * p)
            love.graphics.circle("fill", e.x, e.y, C.WORM_STRIKE_RADIUS)
            love.graphics.setColor(0.85, 0.15, 0.1, 0.9)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", e.x, e.y, C.WORM_STRIKE_RADIUS)
            love.graphics.setColor(0.25, 0.16, 0.08, 1)
            for i = 1, 6 do
                local a = i * math.pi / 3 + 0.3
                local r = C.WORM_STRIKE_RADIUS * (0.3 + 0.7 * p)
                love.graphics.line(x, e.y, x + math.cos(a + 0.2) * r * 0.5, e.y + math.sin(a + 0.2) * r * 0.5,
                    x + math.cos(a) * r, e.y + math.sin(a) * r)
            end
            love.graphics.setLineWidth(1)
        end
    end

    local function reach(x, y, left)
        love.graphics.setColor(1, 0.3, 0.05, 0.12 + 0.15 * (1 - left))
        love.graphics.circle("fill", x, y, C.MUMMY_BLAST_RADIUS)
        love.graphics.setColor(1, 0.3, 0.05, 0.8)
        love.graphics.circle("line", x, y, C.MUMMY_BLAST_RADIUS)
    end
    for _, e in ipairs(enemies) do
        if e.kind == "mummy" and e.fuse then reach(e.x, e.y, math.max(0, e.fuse / C.MUMMY_FUSE)) end
    end
    for _, b in ipairs(bombs) do reach(b.x, b.y, math.max(0, b.time / b.total)) end
    love.graphics.setColor(1, 1, 1, 1)
end

local function lit(pulse)
    return pulse % 1 < 0.5
end

local function drawMummyBody(x, y, s, r, g, b, step, hot)
    local function color(cr, cg, cb)
        if hot then love.graphics.setColor(1, cg * 0.25, cb * 0.15, 1)
        else love.graphics.setColor(cr * r, cg * g, cb * b, 1) end
    end
    -- outline
    love.graphics.setColor(0.16, 0.12, 0.08, 1)
    love.graphics.rectangle("fill", x - s * 0.6, y - s * 0.5, s * 1.2, s * 1.15, 3, 3)
    love.graphics.circle("fill", x, y - s * 0.75, s * 0.52)
    -- legs, stepping
    for side = -1, 1, 2 do
        local lift = math.max(0, step * side) * s * 0.3
        love.graphics.setColor(0.16, 0.12, 0.08, 1)
        love.graphics.rectangle("fill", x + side * s * 0.28 - s * 0.24, y + s * 0.55 - lift, s * 0.48, s * 0.7)
        color(0.72, 0.65, 0.48)
        love.graphics.rectangle("fill", x + side * s * 0.28 - s * 0.16, y + s * 0.55 - lift, s * 0.32, s * 0.6)
    end
    color(0.84, 0.78, 0.6)
    love.graphics.rectangle("fill", x - s * 0.5, y - s * 0.4, s, s, 2, 2)
    love.graphics.circle("fill", x, y - s * 0.75, s * 0.42)
    -- arms held out ahead
    love.graphics.rectangle("fill", x - s * 0.95, y - s * 0.28, s * 0.5, s * 0.24)
    love.graphics.rectangle("fill", x + s * 0.45, y - s * 0.28, s * 0.5, s * 0.24)
    -- wrappings
    color(0.6, 0.52, 0.36)
    for i = 0, 3 do
        love.graphics.line(x - s * 0.5, y - s * 0.3 + i * s * 0.25, x + s * 0.5, y - s * 0.15 + i * s * 0.22)
    end
    love.graphics.line(x - s * 0.4, y - s * 0.95, x + s * 0.4, y - s * 0.85)
    -- eyes in the gap
    love.graphics.setColor(0.12, 0.08, 0.05, 1)
    love.graphics.rectangle("fill", x - s * 0.32, y - s * 0.78, s * 0.64, s * 0.18)
    love.graphics.setColor(1, 0.85, 0.2, 1)
    love.graphics.rectangle("fill", x - s * 0.22, y - s * 0.74, 3, 3)
    love.graphics.rectangle("fill", x + s * 0.12, y - s * 0.74, 3, 3)
end

local function drawWormBody(e, r, g, b)
    local x, y, s = e.x, e.y, e.radius
    local now = love.timer.getTime()
    -- rises out of the hole, and sinks back at the end
    local rise = math.min(1, e.time * 6, (C.WORM_UP_TIME - e.time) * 4)
    rise = math.max(0.15, rise)
    local sway = math.sin(now * 5 + e.x) * 4

    love.graphics.setColor(0.45, 0.32, 0.16, 1)
    love.graphics.ellipse("fill", x, y + s * 0.8, s * 1.25, s * 0.5)
    local top
    for i = 0, 4 do
        local f = i / 4
        local cy = y + s * 0.7 - f * s * 1.7 * rise
        local cx = x + sway * f * f
        local radius = s * (0.72 - 0.08 * i)
        love.graphics.setColor(0.25, 0.1, 0.08, 1)
        love.graphics.circle("fill", cx, cy, radius + 2)
        love.graphics.setColor((i % 2 == 0 and 0.78 or 0.68) * r, (i % 2 == 0 and 0.45 or 0.36) * g, 0.32 * b, 1)
        love.graphics.circle("fill", cx, cy, radius)
        top = { cx, cy, radius }
    end
    -- the maw, ringed with teeth
    local cx, cy, radius = top[1], top[2], top[3]
    love.graphics.setColor(0.2, 0.02, 0.04, 1)
    love.graphics.circle("fill", cx, cy, radius * 0.7)
    love.graphics.setColor(1, 0.96, 0.85, 1)
    for i = 1, 7 do
        local a = i * 2 * math.pi / 7 + now
        local c, sn = math.cos(a), math.sin(a)
        love.graphics.polygon("fill", cx + c * radius * 0.75 - sn * 3, cy + sn * radius * 0.75 + c * 3,
            cx + c * radius * 0.75 + sn * 3, cy + sn * radius * 0.75 - c * 3,
            cx + c * radius * 0.25, cy + sn * radius * 0.25)
    end
    love.graphics.setColor(0.55, 0.4, 0.2, 1)
    love.graphics.ellipse("fill", x, y + s * 0.95, s * 0.95, s * 0.28)
end

-- (r, g, b) carries the poison, slow and stun tints; `flash` runs 1 to 0 after a hit
function Desert.drawEnemy(e, r, g, b, flash)
    local sheen = Levels.list[e.level].color
    if sheen then       -- glow around it, in the level's color
        local glow = 0.5 + 0.5 * math.sin(love.timer.getTime() * 5)
        love.graphics.setColor(sheen[1], sheen[2], sheen[3], 0.3 + 0.15 * glow)
        love.graphics.circle("fill", e.x, e.y, e.radius * C.HALO_SCALE)
        love.graphics.setColor(sheen[1], sheen[2], sheen[3], 0.9)
        love.graphics.circle("line", e.x, e.y, e.radius * C.HALO_SCALE)
    end
    local function body()
        if e.kind == "worm" then
            drawWormBody(e, r, g, b)
        else
            local step = math.sin(love.timer.getTime() * 16 + e.maxHp)
            if (e.stunTimer or 0) > 0 then step = 0 end
            drawMummyBody(e.x, e.y, e.radius, r, g, b, step, e.fuse and lit(e.pulse))
        end
    end
    body()
    Effects.drawHitPulse(flash, body)
    love.graphics.setColor(1, 1, 1, 1)
end

-- Fallen mummies that haven't gone off yet, slumped and still pulsing
function Desert.drawBombs()
    for _, bomb in ipairs(bombs) do
        local s = C.ENEMY_TYPES.mummy.radius
        love.graphics.push()
        love.graphics.translate(bomb.x, bomb.y + s * 0.4)
        love.graphics.rotate(math.pi / 2)
        drawMummyBody(0, 0, s * (lit(bomb.pulse) and 1.15 or 1), 1, 1, 1, 0, lit(bomb.pulse))
        love.graphics.pop()
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Desert
