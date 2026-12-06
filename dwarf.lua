-- The Dwarf: the giant hammer's combo, its active skills (Fissure, Earthquake) and its
-- masteries (Small Body, Big Heart and Aftershock). Nothing here fires a projectile.
-- Uses the globals `player`, `enemies` and `blasts` from main.lua.
--
-- Left click swings: a tap is one sweep, and holding it runs the combo of a sweep from the
-- left, a sweep back from the right and a leaping smash. The hammer never speeds up, and
-- attack speed upgrades and relics are never offered to the Dwarf (see `fixedAttackSpeed`
-- in classes.lua).

local Effects = require 'effects'
local Knock = require 'knock'
local C = require 'constants'
local World = require 'world'
local Skills = require 'skills'
local Levels = require 'levels'
local Anim = require 'anim'
local Sfx = require 'sfx'
local CharSheet = require 'charsheet'
local Barrier = require 'barrier'

local Dwarf = {}

local MARK_TIME = 0.3           -- how long a struck area is shown
local SMASH_MARK_TIME = 0.7     -- ...and the ground where the smash landed
local COMBO = 3                 -- swings in a held combo; the last is the leaping smash
-- Seconds from the start of a sweep: the wind-up, the swing across, then the hit
local SWEEP_SWING, SWEEP_HIT = 0.28, 0.39
local SWEEP_FOLLOW = 0.50       -- ...carried on through from here
local SWEEP_END = 0.75
local SWEEP_NEXT = 0.70         -- when the next swing can start (the Warrior's: about 0.5)
-- ...and of the smash: crouch, leap with the hammer overhead, come down
local LEAP_START, LEAP_TOP, LEAP_FALL, LEAP_LAND = 0.22, 0.36, 0.47, 0.58
local SMASH_END = 1.02
local SMASH_NEXT = 1.10
local SWEEP_KNOCKBACK = 120     -- pixels; tanks and bosses don't budge
local SMASH_KNOCKBACK = 180
local RECOIL = 24               -- pixels the Dwarf is thrown back by a sweep that connects
local SWEEP_SHAKE, SMASH_SHAKE = 5.5, 14    -- the screen, when a blow connects
local SKILL_SHAKE = 14.4                   -- ...or a skill does
local HAMMER_SCALE = 2          -- the castle's hammer (see Dwarf.drawHammer)
local GRIP_X, GRIP_Y = 16, 30   -- the end of the handle in hammer.png
local CRACK_LINES = 9           -- jagged lines in one Fissure
local DUST = { 0.85, 0.65, 0.3 }

local damageEnemy, getDamage    -- from main.lua

-- Stoneblood: each enemy a basic attack (a sweep or the smash) strikes adds barrier, up to
-- a share of max health. Skills give none. It lasts until the round ends.
local function stoneblood(struck)
    if struck == 0 or not Skills.find(player, "stoneblood") then return end
    Barrier.gain(player, "stoneblood", C.STONEBLOOD_BARRIER * struck, player.maxHp * C.STONEBLOOD_CAP)
end
local hammerImage
-- The swing under way: { step, angle, t, hit, travel, moved }; step is 1 to COMBO, or
-- "cast" for a skill's blow
local swing = nil
-- The combo: the last step swung, whether the button has been down since, and a click
-- still waiting to be swung
local combo = { count = 0, held = false, queued = false, idle = 10, wait = 0 }
local marks = {}                -- struck areas being shown
local cracks = {}               -- Fissure's cracks: { x, y, angle, reach, timer, tick, damage, lines }
local echoes = {}               -- skills going off again later: { timer, run }

local function loadHammer()
    if hammerImage then return end
    hammerImage = love.graphics.newImage("sprites/hammer.png")
    hammerImage:setFilter("nearest", "nearest")
end

function Dwarf.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
    loadHammer()
    CharSheet.pose("hammer", Dwarf.sheetPose)
end

-- Clears anything still going when a round starts
function Dwarf.reset()
    swing, marks, cracks, echoes = nil, {}, {}, {}
    combo = { count = 0, held = false, queued = false, idle = 10, wait = 0 }
end

-- Whether the hero holds the hammer, which attacks with left click
function Dwarf.equipped()
    return player.weapon == "hammer"
end

-- Small Body, Big Heart: physical power from max health
function Dwarf.powerBonus()
    if not Skills.find(player, "big_heart") then return 0 end
    return player.maxHp * C.BIG_HEART_POWER_PCT
end

--
-- Hitting
--

-- damageEnemy wants an index, which a kill elsewhere in the list can shift
local function hit(e, amount)
    for i, current in ipairs(enemies) do
        if current == e then
            damageEnemy(i, amount, "physical")
            return
        end
    end
end

-- Hits every enemy for which `inside` is true, choosing them first since kills shorten the list
local function hitWhere(inside, amount, each, reach)
    World.cut(player.x, player.y, reach or 90)
    local struck = {}
    for _, e in ipairs(enemies) do
        if inside(e) and World.sameHeight(player, e) then table.insert(struck, e) end
    end
    for _, e in ipairs(struck) do
        if each then each(e) end
        hit(e, amount)
    end
    return struck
end

-- Touching a cone from (x, y)
local function inCone(e, x, y, angle, arc, reach)
    local d = math.sqrt((e.x - x)^2 + (e.y - y)^2)
    if d >= reach + e.radius then return false end
    if d <= e.radius then return true end
    local diff = math.atan2(e.y - y, e.x - x) - angle
    diff = math.abs((diff + math.pi) % (2 * math.pi) - math.pi)
    return diff <= arc / 2 + math.asin(e.radius / d)
end

local function dust(x, y, radius)
    table.insert(blasts, { x = x, y = y, radius = radius, timer = 0.25, color = DUST })
end

--
-- The combo
--

local function shoves(e)
    return e.kind ~= "tank" and e.kind ~= "boss" and e.kind ~= "worm"
end

local function sweep(angle)
    local mods = Skills.mods(player, "basic")
    local reach = C.SWEEP_REACH * mods.area
    local x, y = player.x, player.y
    local struck = hitWhere(function(e) return inCone(e, x, y, angle, C.SWEEP_ARC, reach) end,
        getDamage(C.DAMAGE.hammer_sweep) * mods.damage,
        function(e)
            if shoves(e) then Knock.shove(e, x, y, SWEEP_KNOCKBACK) end
        end, reach)
    stoneblood(#struck)
    if #struck > 0 then
        Effects.hitShake(SWEEP_SHAKE)
        Knock.shove(player, x + math.cos(angle), y + math.sin(angle), RECOIL)
    end
end

-- The ground splitting from where the hammer landed: a few uneven cracks that wander,
-- fork and thin out to nothing, as pieces { x1, y1, x2, y2, width } (only for looks)
local function shatter(radius)
    local random = love.math.random
    local pieces = {}
    local function crack(x, y, heading, length, width, forks)
        local gone, a = 0, heading
        while gone < length do
            local step = 4 + random() * 6
            -- kinks either way, but never straying far from where it set out
            a = heading + (a - heading) * 0.3 + (random() - 0.5) * 1.5
            local nx, ny = x + math.cos(a) * step, y + math.sin(a) * step
            local thin = math.max(0.6, width * (1 - gone / length))
            table.insert(pieces, { x, y, nx, ny, thin })
            x, y, gone = nx, ny, gone + step
            if forks > 0 and gone < length * 0.7 and random() < 0.3 then
                forks = forks - 1
                local side = random() < 0.5 and -1 or 1
                crack(x, y, a + side * (0.6 + random() * 0.5), (length - gone) * 0.7, thin * 0.6, 0)
            end
        end
    end
    local count = 5
    local turn = random() * 2 * math.pi
    for i = 1, count do
        local a = turn + (i + (random() - 0.5) * 0.8) / count * 2 * math.pi
        crack(math.cos(a) * 4, math.sin(a) * 4, a, radius * (0.55 + random() * 0.5), 2.5 + random() * 1.5, 2)
    end
    return pieces
end

-- The smash lands: everything round the hammer's head
local function smash(angle)
    local mods = Skills.mods(player, "basic")
    local radius = C.SMASH_RADIUS * mods.area
    local x, y = player.x + math.cos(angle) * C.SMASH_AT, player.y + math.sin(angle) * C.SMASH_AT
    local struck = hitWhere(function(e) return (e.x - x)^2 + (e.y - y)^2 < (radius + e.radius)^2 end,
        getDamage(C.DAMAGE.hammer_smash) * mods.damage,
        function(e)
            if shoves(e) then Knock.shove(e, x, y, SMASH_KNOCKBACK) end
        end, C.SMASH_AT + radius)
    World.crush(x, y, radius + 12)      -- the leaping smash shatters thorns
    stoneblood(#struck)
    if #struck > 0 then Effects.hitShake(SMASH_SHAKE) end
    table.insert(marks, { kind = "smash", x = x, y = y, radius = radius, cracks = shatter(radius),
                          timer = SMASH_MARK_TIME, life = SMASH_MARK_TIME })
    dust(x, y, radius * 0.5)
    Sfx.play("explosion", 0.5)
end

-- A left click: swings as soon as the last swing allows, even if let go before then
function Dwarf.press()
    if Dwarf.equipped() then combo.queued = true end
end

-- Starts the combo's `step` toward `angle`. `distance` is how far off the aim is: the
-- smash leaps to bring the hammer down there, as far as it can.
function Dwarf.swing(angle, step, distance)
    combo.count, combo.idle = step, 0
    combo.wait = step == COMBO and SMASH_NEXT or SWEEP_NEXT
    swing = { step = step, angle = angle, t = 0, moved = 0,
              travel = math.max(0, math.min(C.SMASH_LEAP, (distance or 0) - C.SMASH_AT)) }
    if step == COMBO then player.dashing = false end
    Sfx.play("swoosh", step == COMBO and 0.5 or 0.7)
end

-- The basic attack, each step of the fight: `held` is whether left click is down, and
-- nothing swings while `blocked` (rooted). Returns true when it swings.
function Dwarf.attack(held, angle, distance, blocked)
    if not held then combo.held = false end     -- let go: the combo starts over
    if not (held or combo.queued) or blocked or Levels.frozen(player.status) or combo.idle < combo.wait then
        return false
    end
    local step = combo.held and combo.count % COMBO + 1 or 1
    combo.queued = false
    Dwarf.swing(angle, step, distance)
    combo.held = held
    return true
end

-- In the air or about to be: no walking or dashing until the hammer lands
function Dwarf.leaping()
    return Dwarf.equipped() and swing and swing.step == COMBO and not swing.hit
end

local function land()
    swing.hit = true
    if swing.step == COMBO then smash(swing.angle) else sweep(swing.angle) end
end

-- A skill swings the hammer too: a blow still on its way lands first, so it isn't lost
local function landPending()
    if swing and swing.step ~= "cast" and not swing.hit then land() end
end

-- The hammer brought straight down for a skill, which does its own hitting
local function castBlow(angle)
    swing = { step = "cast", angle = angle, t = 0 }
end

local function updateSwing(dt)
    combo.idle = combo.idle + dt
    if not swing then return end
    local before = swing.t
    swing.t = before + dt
    if swing.step == "cast" then
        if swing.t >= SMASH_END - LEAP_FALL then swing = nil end
    elseif swing.step == COMBO then
        if not swing.hit then       -- carried forward while in the air
            local share = math.max(0, math.min(1, (swing.t - LEAP_START) / (LEAP_LAND - LEAP_START)))
            local step = swing.travel * share - swing.moved
            swing.moved = swing.moved + step
            player.x, player.y = World.clamp(player.x + math.cos(swing.angle) * step,
                player.y + math.sin(swing.angle) * step, player.radius)
            if swing.t >= LEAP_LAND then land() end
        end
        if swing.t >= SMASH_END then swing = nil end
    else
        if not swing.hit and swing.t >= SWEEP_HIT then land() end
        if swing.t >= SWEEP_END then swing = nil end
    end
end

--
-- Fissure: a cone, and cracks left in it that slow and hurt
--

-- Jagged lines fanning out across the cone, as flat lists of points
local function crackLines(angle, reach)
    local lines = {}
    for i = 1, CRACK_LINES do
        local a = angle - C.FISSURE_ARC / 2 + C.FISSURE_ARC * (i - 0.5) / CRACK_LINES
        local points = { 0, 0 }
        local steps = 5
        for j = 1, steps do
            local d = reach * j / steps * (0.85 + love.math.random() * 0.15)
            local wobble = a + (love.math.random() - 0.5) * 0.25
            table.insert(points, math.cos(wobble) * d)
            table.insert(points, math.sin(wobble) * d)
        end
        table.insert(lines, points)
    end
    return lines
end

-- Aftershock: every skill goes off a second time
local function aftershock()
    return Skills.find(player, "aftershock") ~= nil
end

-- Runs `run` after `delay` seconds
local function later(delay, run)
    table.insert(echoes, { timer = delay, run = run })
end

-- The cone, and the cracks it leaves, from (x, y) along `angle`. `mult` is the skill's damage modifier.
local function fissureAt(x, y, angle, reach, mult)
    local struck = hitWhere(function(e) return inCone(e, x, y, angle, C.FISSURE_ARC, reach) end,
        getDamage(C.DAMAGE.fissure) * mult)
    if #struck > 0 then Effects.hitShake(SKILL_SHAKE) end
    table.insert(cracks, { x = x, y = y, angle = angle, reach = reach, timer = C.FISSURE_TIME,
                           tick = C.FISSURE_TICK, damage = getDamage(C.DAMAGE.fissure_cracks) * mult,
                           lines = crackLines(angle, reach) })
    for i = 1, 3 do
        local d = reach * i / 3.4
        dust(x + math.cos(angle) * d, y + math.sin(angle) * d, 14 + 10 * i)
    end
    Sfx.play("explosion", 0.4)
end

-- Aftershock's second Fissure: toward the closest enemy near (x, y) that the first one
-- missed, else the closest at all, else the same way again
local function anotherAngle(x, y, angle, reach)
    local outside, any, outsideD, anyD
    for _, e in ipairs(enemies) do
        local d = math.sqrt((e.x - x)^2 + (e.y - y)^2) - e.radius
        if d <= reach * C.AFTERSHOCK_RANGE then
            if not anyD or d < anyD then any, anyD = e, d end
            if not inCone(e, x, y, angle, C.FISSURE_ARC, reach) and (not outsideD or d < outsideD) then
                outside, outsideD = e, d
            end
        end
    end
    local e = outside or any
    return e and math.atan2(e.y - y, e.x - x) or angle
end

function Dwarf.castFissure(aimX, aimY)
    landPending()
    local mods = Skills.mods(player, "fissure")
    local angle = math.atan2(aimY - player.y, aimX - player.x)
    local reach = C.FISSURE_REACH * mods.area
    local x, y = player.x, player.y
    fissureAt(x, y, angle, reach, mods.damage)
    castBlow(angle)
    if aftershock() then
        later(C.AFTERSHOCK_DELAY, function()
            fissureAt(x, y, anotherAngle(x, y, angle, reach), reach, mods.damage)
        end)
    end
end

local function updateCracks(dt)
    for i = #cracks, 1, -1 do
        local c = cracks[i]
        c.timer = c.timer - dt
        if c.timer <= 0 then
            table.remove(cracks, i)
        else
            local function onCracks(e) return inCone(e, c.x, c.y, c.angle, C.FISSURE_ARC, c.reach) end
            for _, e in ipairs(enemies) do      -- a stronger slow already on them wins
                if onCracks(e) then
                    if e.slowTimer <= 0.1 then e.slowMult = C.FISSURE_SLOW_MULT end
                    e.slowTimer = math.max(e.slowTimer, 0.1)
                end
            end
            c.tick = c.tick - dt
            if c.tick <= 0 then
                c.tick = c.tick + C.FISSURE_TICK
                hitWhere(onCracks, c.damage)
            end
        end
    end
end

--
-- Earthquake: rings around the Dwarf, each bigger and harder than the last
--

-- Quake number `step` (0 for the first), around (x, y): where the Dwarf stood when casting
-- The first is a full circle; each repeat is a ring just outside the last, overlapping it a little
local function quake(step, mods, x, y)
    local outer = (C.QUAKE_RADIUS + C.QUAKE_GROWTH * step) * mods.area
    local inner = step == 0 and 0
        or math.max(0, (C.QUAKE_RADIUS + C.QUAKE_GROWTH * (step - 1) - C.QUAKE_OVERLAP) * mods.area)
    local damage = (getDamage(C.DAMAGE.earthquake) + getDamage(C.DAMAGE.earthquake_growth) * step) * mods.damage
    local struck = hitWhere(function(e)     -- any part of the enemy inside the ring
        local d = math.sqrt((e.x - x)^2 + (e.y - y)^2)
        return d < outer + e.radius and d > inner - e.radius
    end, damage)
    if #struck > 0 then Effects.hitShake(SKILL_SHAKE) end
    table.insert(marks, { kind = "ring", x = x, y = y, inner = inner, outer = outer,
                          timer = MARK_TIME * 1.5, life = MARK_TIME * 1.5 })
    Sfx.play("explosion", 0.45 - 0.05 * step)
end

function Dwarf.castEarthquake()
    landPending()
    local mods = Skills.mods(player, "earthquake")
    local x, y = player.x, player.y
    quake(0, mods, x, y)
    local repeats = C.QUAKE_REPEATS + (aftershock() and 1 or 0)
    for step = 1, repeats do
        later(C.QUAKE_INTERVAL * step, function() quake(step, mods, x, y) end)
    end
    castBlow(math.pi / 2)           -- straight down, toward the viewer
end

--
-- Each frame
--

function Dwarf.update(dt)
    for i = #marks, 1, -1 do
        marks[i].timer = marks[i].timer - dt
        if marks[i].timer <= 0 then table.remove(marks, i) end
    end
    updateCracks(dt)
    for i = #echoes, 1, -1 do
        local echo = echoes[i]
        echo.timer = echo.timer - dt
        if echo.timer <= 0 then
            table.remove(echoes, i)
            echo.run()
        end
    end

    -- a freeze holds the hammer, and the Dwarf, where they are
    if not Levels.frozen(player.status) then updateSwing(dt) end
end

--
-- Drawing
--

-- The frame and facing for the sheet (see charsheet.lua), and true where the legs
-- shouldn't step; nothing while standing or walking
function Dwarf.sheetPose()
    if not swing then return nil end
    local t = swing.t
    if swing.step == "cast" then
        return t < 0.06 and "smash_d" or "smash_e", swing.angle, true
    elseif swing.step == COMBO then
        local frame = t < LEAP_START and "a" or t < LEAP_TOP and "b" or t < LEAP_FALL and "c"
            or t < LEAP_LAND and "d" or "e"
        return "smash_" .. frame, swing.angle, true
    end
    local frame = t < SWEEP_SWING and "a" or t < SWEEP_HIT and "b" or t < SWEEP_FOLLOW and "c" or "d"
    return ("swing%d%s"):format(swing.step, frame), swing.angle
end

-- The hammer at a grip point with its head along `angle`, for the castle
function Dwarf.drawHammer(x, y, angle, scale)
    loadHammer()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(hammerImage, x, y, angle + math.pi / 2, scale, scale, GRIP_X, GRIP_Y)
end

local function drawCracks()
    for _, c in ipairs(cracks) do
        local fade = math.min(1, c.timer / 0.4)
        love.graphics.push()
        love.graphics.translate(c.x, c.y)
        love.graphics.setColor(0.35, 0.2, 0.1, 0.18 * fade)
        love.graphics.arc("fill", 0, 0, c.reach, c.angle - C.FISSURE_ARC / 2, c.angle + C.FISSURE_ARC / 2)
        -- a molten glow under each crack, then the crack itself
        local glow = 0.5 + 0.2 * math.sin(love.timer.getTime() * 9)
        love.graphics.setLineJoin("bevel")
        for _, line in ipairs(c.lines) do
            love.graphics.setColor(1, 0.45, 0.15, glow * fade)
            love.graphics.setLineWidth(5)
            love.graphics.line(line)
            love.graphics.setColor(0.12, 0.07, 0.05, 0.95 * fade)
            love.graphics.setLineWidth(2.5)
            love.graphics.line(line)
        end
        love.graphics.setLineJoin("miter")
        love.graphics.pop()
    end
    love.graphics.setLineWidth(1)
end

-- Where the smash landed: a flash, a shockwave out to its edge, and the broken ground
local function drawSmash(m)
    local age = m.life - m.timer
    local fade = math.min(1, m.timer / 0.35)
    love.graphics.push()
    love.graphics.translate(m.x, m.y)
    -- each split is dark, with a lit lip along its lower side to give it depth
    for _, p in ipairs(m.cracks) do
        love.graphics.setColor(1, 0.9, 0.7, 0.3 * fade)
        love.graphics.setLineWidth(1)
        love.graphics.line(p[1], p[2] + p[5] / 2 + 0.5, p[3], p[4] + p[5] / 2 + 0.5)
    end
    love.graphics.setColor(0.1, 0.06, 0.04, 0.85 * fade)
    for _, p in ipairs(m.cracks) do
        love.graphics.setLineWidth(p[5])
        love.graphics.line(p[1], p[2], p[3], p[4])
        love.graphics.circle("fill", p[3], p[4], p[5] / 2)      -- no gaps at the kinks
    end

    local flash = math.max(0, 1 - age / 0.12)
    love.graphics.setColor(1, 0.95, 0.8, 0.75 * flash)
    love.graphics.circle("fill", 0, 0, m.radius * (0.4 + 0.6 * (1 - flash)))
    local out = math.min(1, age / 0.18)
    local edge = m.radius * (1 - (1 - out)^2)
    local ring = math.max(0, 1 - age / 0.4)
    love.graphics.setColor(1, 0.8, 0.45, 0.9 * ring)
    love.graphics.setLineWidth(3 + 8 * ring)
    love.graphics.circle("line", 0, 0, edge, 48)
    -- chunks of rock thrown up and out
    for i = 1, 10 do
        local p = age / 0.45
        if p < 1 then
            local a = i * 2.4
            local d = m.radius * (0.35 + 0.65 * p) * (0.7 + 0.3 * (i % 3) / 2)
            local size = 5 - i % 3
            love.graphics.setColor(0.5, 0.38, 0.27, 1 - p * p)
            love.graphics.rectangle("fill", math.cos(a) * d - size / 2,
                math.sin(a) * d - size / 2 - 22 * math.sin(p * math.pi), size, size)
        end
    end
    love.graphics.pop()
    love.graphics.setLineWidth(1)
end

local function drawMarks()
    for _, m in ipairs(marks) do
        local fade = m.timer / (m.life or MARK_TIME)
        if m.kind == "ring" then    -- a quake: a band of rubble (a disc for the first), edged at both sides
            local mid, width = (m.inner + m.outer) / 2, m.outer - m.inner
            love.graphics.setColor(0.6, 0.42, 0.25, 0.4 * fade)
            if m.inner <= 0 then
                love.graphics.circle("fill", m.x, m.y, m.outer)
            else
                love.graphics.setLineWidth(width)
                love.graphics.circle("line", m.x, m.y, mid, 64)
            end
            love.graphics.setColor(0.95, 0.8, 0.55, 0.85 * fade)
            love.graphics.setLineWidth(4)
            love.graphics.circle("line", m.x, m.y, m.outer, 64)
            if m.inner > 0 then love.graphics.circle("line", m.x, m.y, m.inner, 64) end
        end
    end
    love.graphics.setLineWidth(1)
end

-- Under the Dwarf: cracks in the ground, where the smash landed, and his shadow mid-leap
function Dwarf.drawGround()
    drawCracks()
    for _, m in ipairs(marks) do
        if m.kind == "smash" then drawSmash(m) end
    end
    if Dwarf.leaping() and swing.t >= LEAP_START and player.hp > 0 then
        love.graphics.setColor(0, 0, 0, 0.3)
        love.graphics.ellipse("fill", player.x, player.y + 21, 15, 6)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- The streak over a sweep, out to its real reach
local function drawSweep()
    if not (swing and (swing.step == 1 or swing.step == 2)) or swing.t < SWEEP_SWING then return end
    local streak = CharSheet.drewHero() and CharSheet.effect("slash")
    if not streak or player.hp <= 0 then return end
    local _, mirror = CharSheet.facing(swing.angle)
    -- the first sweeps from his left to his right, the second back; mirrored art swaps them
    local flip = (swing.step == 1 and 1 or -1) * mirror
    local through = math.min(0.99, (swing.t - SWEEP_SWING) / (SWEEP_END - 0.1 - SWEEP_SWING))
    love.graphics.setColor(1, 1, 1, 1)
    CharSheet.drawEffect(streak, "sweep", through, swing.angle, flip,
        C.SWEEP_REACH * Skills.mods(player, "basic").area)
end

-- Over the Dwarf: the quakes' rings and the sweep (the sheet has the hammer)
function Dwarf.draw()
    drawMarks()
    if Dwarf.equipped() then drawSweep() end
    love.graphics.setColor(1, 1, 1, 1)
end

-- One hero's swing and combo, struck areas, cracks and repeats still to come (see heroes.lua)
function Dwarf.export()
    return { swing, marks, cracks, echoes, combo }
end

function Dwarf.import(s)
    swing, marks, cracks, echoes, combo = s[1], s[2], s[3], s[4], s[5]
end

function Dwarf.fresh()
    return { false, {}, {}, {}, { count = 0, held = false, queued = false, idle = 10, wait = 0 } }
end

return Dwarf
