-- The Dwarf: the giant hammer's slam, its active skills (Fissure, Earthquake) and its
-- masteries (Small Body, Big Heart and Aftershock). Nothing here fires a projectile.
-- Uses the globals `player`, `enemies` and `blasts` from main.lua.
--
-- The hammer never speeds up: one slam every C.HAMMER_INTERVAL seconds, and attack speed
-- upgrades and relics are never offered to the Dwarf (see `fixedAttackSpeed` in classes.lua).

local Effects = require 'effects'
local Knock = require 'knock'
local C = require 'constants'
local World = require 'world'
local Skills = require 'skills'
local Levels = require 'levels'
local Anim = require 'anim'
local Sfx = require 'sfx'

local Dwarf = {}

local STRIKE_TIME = 0.07        -- the hammer coming down from overhead
local REST_TIME = 0.4           -- lying where it landed, then back up on the shoulder
local MARK_TIME = 0.3           -- how long a struck area is shown
local HAMMER_SCALE = 2          -- 64 pixels from grip to head: taller than the Dwarf
local LIFT_GROW = 0.25          -- held overhead it is nearer the camera, so drawn bigger
local GRIP_X, GRIP_Y = 16, 30   -- the end of the handle in hammer.png
local CRACK_LINES = 9           -- jagged lines in one Fissure
local KNOCKBACK = 180           -- pixels a slam sends monsters; tanks and bosses don't budge
local RECOIL = 48               -- pixels the Dwarf is thrown back by a slam that connects
local SLAM_SHAKE = 6            -- the screen, when a slam connects
local DUST = { 0.85, 0.65, 0.3 }

local damageEnemy, getPower     -- from main.lua
local hammerImage
local swing = nil               -- the hammer's motion: { angle, phase, t, from }
local marks = {}                -- struck areas being shown
local cracks = {}               -- Fissure's cracks: { x, y, angle, reach, timer, tick, damage, lines }
local echoes = {}               -- skills going off again later: { timer, run }

local function loadHammer()
    if hammerImage then return end
    hammerImage = love.graphics.newImage("sprites/hammer.png")
    hammerImage:setFilter("nearest", "nearest")
end

function Dwarf.setup(deps)
    damageEnemy, getPower = deps.damageEnemy, deps.getPower
    loadHammer()
end

local function isDwarf()
    return player.class.id == "dwarf"
end

-- Clears anything still going when a round starts
function Dwarf.reset()
    swing, marks, cracks, echoes = nil, {}, {}, {}
end

-- Always the same: attack speed doesn't touch the hammer
function Dwarf.attackInterval()
    return C.HAMMER_INTERVAL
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
local function hitWhere(inside, amount, each)
    World.cut(player.x, player.y, 90)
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

-- Touching a rectangle that starts at (x, y) and runs `length` along `angle`
local function inRect(e, x, y, angle, length, width)
    local dx, dy = math.cos(angle), math.sin(angle)
    local along = (e.x - x) * dx + (e.y - y) * dy
    local across = math.abs((e.x - x) * dy - (e.y - y) * dx)
    return along > -e.radius and along < length + e.radius and across < width / 2 + e.radius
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
-- The slam
--

-- Raises the hammer; it lands, and hits, once the wind-up is over
function Dwarf.slam(angle)
    -- (a skill's swing has done its hitting already, so a slam can cut it short)
    if swing and not swing.cast and (swing.phase == "windup" or swing.phase == "strike") then return end
    swing = { angle = angle, phase = "windup", t = 0 }
    Sfx.play("swoosh", 0.6)
end

local function land(angle)
    local mods = Skills.mods(player, "basic")
    local length, width = C.HAMMER_LENGTH * mods.area, C.HAMMER_WIDTH * mods.area
    local x, y = player.x, player.y
    local struck = hitWhere(function(e) return inRect(e, x, y, angle, length, width) end,
        getPower("attack") * C.HAMMER_PCT * mods.damage,
        function(e)
            if e.kind ~= "tank" and e.kind ~= "boss" and e.kind ~= "worm" then
                Knock.shove(e, x, y, KNOCKBACK)
            end
        end)
    if #struck > 0 then
        Effects.shake(SLAM_SHAKE)
        Knock.shove(player, x + math.cos(angle), y + math.sin(angle), RECOIL)
    end
    table.insert(marks, { kind = "rect", x = x, y = y, angle = angle, length = length, width = width,
                          timer = MARK_TIME })
    dust(x + math.cos(angle) * length * 0.55, y + math.sin(angle) * length * 0.55, width * 0.45)
    Sfx.play("explosion", 0.5)
end

-- A skill swings the hammer too: a slam still on its way lands first, so it isn't lost
local function landPending()
    if swing and not swing.cast and (swing.phase == "windup" or swing.phase == "strike") then
        land(swing.angle)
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

-- The cone, and the cracks it leaves, from (x, y) along `angle`
local function fissureAt(x, y, angle, reach, power)
    hitWhere(function(e) return inCone(e, x, y, angle, C.FISSURE_ARC, reach) end, power * C.FISSURE_PCT)
    table.insert(cracks, { x = x, y = y, angle = angle, reach = reach, timer = C.FISSURE_TIME,
                           tick = C.FISSURE_TICK, damage = power * C.FISSURE_TICK_PCT,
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
    local power = getPower("attack") * mods.damage
    local x, y = player.x, player.y
    fissureAt(x, y, angle, reach, power)
    -- the hammer comes down from overhead; `cast` stops it landing again as a slam
    swing = { angle = angle, phase = "strike", t = 0, from = -math.pi / 2, cast = true }
    if aftershock() then
        later(C.AFTERSHOCK_DELAY, function()
            fissureAt(x, y, anotherAngle(x, y, angle, reach), reach, power)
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
    local damage = getPower("attack") * mods.damage * (C.QUAKE_PCT + C.QUAKE_PCT_GROWTH * step)
    hitWhere(function(e)        -- any part of the enemy inside the ring
        local d = math.sqrt((e.x - x)^2 + (e.y - y)^2)
        return d < outer + e.radius and d > inner - e.radius
    end, damage)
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
    -- straight down at the Dwarf's feet
    swing = { angle = math.pi / 2, phase = "strike", t = 0, from = -math.pi / 2, cast = true }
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

    if swing and not Levels.frozen(player.status) then    -- a freeze holds the hammer up
        swing.t = swing.t + dt
        if swing.phase == "windup" and swing.t >= C.HAMMER_WINDUP then
            swing.phase, swing.t, swing.from = "strike", 0, -math.pi / 2
        elseif swing.phase == "strike" and swing.t >= STRIKE_TIME then
            -- Fissure brings the hammer down too, but has already done its hitting
            if not swing.cast then land(swing.angle) end
            swing.phase, swing.t = "rest", 0
        elseif swing.phase == "rest" and swing.t >= REST_TIME then
            swing = nil
        end
    end
end

--
-- Drawing
--

-- The shortest turn from angle a to angle b, a share t of the way
local function turn(a, b, t)
    local diff = (b - a + math.pi) % (2 * math.pi) - math.pi
    return a + diff * math.max(0, math.min(1, t))
end

-- Where the hammer is: the angle its head points, its size, and the grip on screen
local function hammerPose()
    local _, face = Anim.pose(player)
    local rest = -math.pi / 2 - face * 0.5             -- on the shoulder, leaning back
    local gx, gy = player.x + face * 5, player.y + 6
    if not swing then return rest, HAMMER_SCALE, gx, gy end

    local lifted = HAMMER_SCALE * (1 + LIFT_GROW)
    local t = swing.t
    if swing.phase == "windup" then
        local p = t / C.HAMMER_WINDUP
        return turn(rest, -math.pi / 2, p * 1.4), HAMMER_SCALE + (lifted - HAMMER_SCALE) * p, gx, gy - 8 * p
    elseif swing.phase == "strike" then
        local p = t / STRIKE_TIME
        return turn(swing.from, swing.angle, p), lifted + (HAMMER_SCALE - lifted) * p, gx, gy - 8 * (1 - p)
    end
    -- rest: lying where it landed, then lifted back to the shoulder
    local back = math.max(0, (t / REST_TIME - 0.5) * 2)
    return turn(swing.angle, rest, back), HAMMER_SCALE, gx, gy
end

-- The hammer at a grip point with its head along `angle`. Also used by the castle.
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

local function drawMarks()
    for _, m in ipairs(marks) do
        local fade = m.timer / (m.life or MARK_TIME)
        love.graphics.setColor(1, 0.9, 0.7, 0.35 * fade)
        if m.kind == "rect" then
            love.graphics.push()
            love.graphics.translate(m.x, m.y)
            love.graphics.rotate(m.angle)
            love.graphics.rectangle("fill", 0, -m.width / 2, m.length, m.width)
            love.graphics.setColor(1, 0.95, 0.85, 0.8 * fade)
            love.graphics.setLineWidth(3)
            love.graphics.rectangle("line", 0, -m.width / 2, m.length, m.width)
            love.graphics.pop()
        else    -- a quake: a band of rubble (a disc for the first), edged at both sides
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

-- Under the Dwarf: cracks in the ground
function Dwarf.drawGround()
    drawCracks()
    love.graphics.setColor(1, 1, 1, 1)
end

-- Over the Dwarf: the struck areas and the hammer
function Dwarf.draw()
    drawMarks()
    if isDwarf() and player.weapon == "hammer" and player.hp > 0 then
        local angle, scale, x, y = hammerPose()
        Dwarf.drawHammer(x, y, angle, scale)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- One hero's swing, struck areas, cracks and repeats still to come (see heroes.lua)
function Dwarf.export()
    return { swing, marks, cracks, echoes }
end

function Dwarf.import(s)
    swing, marks, cracks, echoes = s[1], s[2], s[3], s[4]
end

function Dwarf.fresh()
    return { false, {}, {}, {} }
end

return Dwarf
