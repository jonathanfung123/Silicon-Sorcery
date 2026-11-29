-- The Cybernetic's active skills: Rocket Barrage, Auto Turret, EMP Blast and Rail Laser.
-- Rockets and turret shots are kept here, apart from main.lua's bullets, so Pulse Cannon
-- doesn't split them. Uses the globals `player`, `enemies`, `enemyShots`, `blasts`,
-- `screenWidth` and `screenHeight` from main.lua.

local Skills = require 'skills'
local Sfx = require 'sfx'

local Cyber = {}

local ROCKET_COUNT = 3
local ROCKET_SPREAD = math.rad(12)      -- angle between rockets
local ROCKET_SPEED = 380
local ROCKET_RADIUS = 6
local ROCKET_BLAST = 55
local ROCKET_DAMAGE_PCT = 2.0           -- x physical power

local TURRET_TIME = 6
local TURRET_INTERVAL = 0.4
local TURRET_DAMAGE_PCT = 0.8
local TURRET_SHOT_SPEED = 520
local TURRET_SHOT_RADIUS = 4

local EMP_RADIUS = 140
local EMP_DAMAGE_PCT = 1.5
local EMP_STUN = 1.5                    -- seconds; bosses recover in half

local LASER_WIDTH = 14
local LASER_DAMAGE_PCT = 4.0
local LASER_SHOW_TIME = 0.2

local BLAST_TIME = 0.25                 -- matches the blast fade in main.lua

local damageEnemy, getPower             -- from main.lua
local rockets, turretShots = {}, {}
local turret, beam = nil, nil

function Cyber.setup(deps)
    damageEnemy, getPower = deps.damageEnemy, deps.getPower
end

-- Clears anything still going when a round or run starts
function Cyber.reset()
    rockets, turretShots = {}, {}
    turret, beam = nil, nil
end

function Cyber.turretActive()
    return turret ~= nil
end

local function distance(x1, y1, x2, y2)
    return math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
end

local function offScreen(thing)
    return thing.x < 0 or thing.x > screenWidth or thing.y < 0 or thing.y > screenHeight
end

-- Damages every enemy within `radius` of a point, running `each` on it first
local function hitCircle(x, y, radius, damage, each)
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if distance(x, y, e.x, e.y) < radius + e.radius then
            if each then each(e) end
            damageEnemy(i, damage, "physical")
        end
    end
end

local function showBlast(x, y, radius, color)
    table.insert(blasts, { x = x, y = y, radius = radius, timer = BLAST_TIME, color = color })
end

--
-- Casts -----------------------------------------------------------------------
--

function Cyber.castRocketBarrage(aimX, aimY)
    local mods = Skills.mods(player, "rocket_barrage")
    local center = math.atan2(aimY - player.y, aimX - player.x)
    local count = ROCKET_COUNT + mods.projectiles
    local travel = math.max(40, distance(player.x, player.y, aimX, aimY))

    for i = 1, count do
        local angle = center + (i - (count + 1) / 2) * ROCKET_SPREAD
        table.insert(rockets, {
            x = player.x, y = player.y, angle = angle,
            left = travel,      -- explodes when it has gone this far
            blast = ROCKET_BLAST * mods.area,
            damage = getPower("attack") * ROCKET_DAMAGE_PCT * mods.damage,
        })
    end
    Sfx.play("swoosh", 1.3)
end

function Cyber.castAutoTurret()
    turret = { x = player.x, y = player.y, left = TURRET_TIME, timer = 0, angle = 0 }
end

function Cyber.castEmpBlast()
    local mods = Skills.mods(player, "emp_blast")
    local radius = EMP_RADIUS * mods.area
    hitCircle(player.x, player.y, radius, getPower("attack") * EMP_DAMAGE_PCT * mods.damage, function(e)
        e.stunTimer = e.kind == "boss" and EMP_STUN / 2 or EMP_STUN
    end)
    for i = #enemyShots, 1, -1 do
        local shot = enemyShots[i]
        if distance(player.x, player.y, shot.x, shot.y) < radius then table.remove(enemyShots, i) end
    end
    showBlast(player.x, player.y, radius, { 0.3, 0.8, 1 })
    Sfx.play("emp")
end

function Cyber.castRailLaser(aimX, aimY)
    local mods = Skills.mods(player, "rail_laser")
    local angle = math.atan2(aimY - player.y, aimX - player.x)
    local dx, dy = math.cos(angle), math.sin(angle)
    local width = LASER_WIDTH * mods.area
    local length = distance(0, 0, screenWidth, screenHeight)    -- always reaches the edge
    local damage = getPower("attack") * LASER_DAMAGE_PCT * mods.damage

    for i = #enemies, 1, -1 do
        local e = enemies[i]
        local along = (e.x - player.x) * dx + (e.y - player.y) * dy
        local across = math.abs((e.x - player.x) * dy - (e.y - player.y) * dx)
        if along > 0 and across < width / 2 + e.radius then damageEnemy(i, damage, "physical") end
    end
    beam = { x = player.x, y = player.y, x2 = player.x + dx * length, y2 = player.y + dy * length,
             width = width, left = LASER_SHOW_TIME }
    Sfx.play("laser")
end

--
-- Update ----------------------------------------------------------------------
--

local function explode(rocket)
    hitCircle(rocket.x, rocket.y, rocket.blast, rocket.damage)
    showBlast(rocket.x, rocket.y, rocket.blast, { 1, 0.55, 0.15 })
    Sfx.play("explosion")
end

local function touching(thing, radius)
    for i, e in ipairs(enemies) do
        if distance(thing.x, thing.y, e.x, e.y) < radius + e.radius then return i end
    end
end

local function updateRockets(dt)
    for i = #rockets, 1, -1 do
        local r = rockets[i]
        local step = math.min(ROCKET_SPEED * dt, r.left)
        r.x = r.x + math.cos(r.angle) * step
        r.y = r.y + math.sin(r.angle) * step
        r.left = r.left - step
        if r.left <= 0 or offScreen(r) or touching(r, ROCKET_RADIUS) then
            table.remove(rockets, i)
            explode(r)
        end
    end
end

local function fireTurret()
    local target, best = nil, math.huge
    for _, e in ipairs(enemies) do
        local d = distance(turret.x, turret.y, e.x, e.y)
        -- only enemies that can be seen
        if d < best and not offScreen(e) then target, best = e, d end
    end
    if not target then return false end

    local mods = Skills.mods(player, "auto_turret")
    local count = 1 + mods.projectiles
    turret.angle = math.atan2(target.y - turret.y, target.x - turret.x)
    for i = 1, count do
        table.insert(turretShots, {
            x = turret.x, y = turret.y,
            angle = turret.angle + (i - (count + 1) / 2) * math.rad(8),
            damage = getPower("attack") * TURRET_DAMAGE_PCT * mods.damage,
        })
    end
    return true
end

local function updateTurret(dt)
    if turret then
        turret.timer = turret.timer - dt
        -- with nothing to shoot it stays ready
        if turret.timer <= 0 and fireTurret() then turret.timer = TURRET_INTERVAL end
        turret.left = turret.left - dt
        if turret.left <= 0 then turret = nil end
    end

    for i = #turretShots, 1, -1 do
        local s = turretShots[i]
        s.x = s.x + math.cos(s.angle) * TURRET_SHOT_SPEED * dt
        s.y = s.y + math.sin(s.angle) * TURRET_SHOT_SPEED * dt
        local hit = touching(s, TURRET_SHOT_RADIUS)
        if hit then damageEnemy(hit, s.damage, "physical") end
        if hit or offScreen(s) then table.remove(turretShots, i) end
    end
end

function Cyber.update(dt)
    updateRockets(dt)
    updateTurret(dt)
    if beam then
        beam.left = beam.left - dt
        if beam.left <= 0 then beam = nil end
    end
end

--
-- Drawing ---------------------------------------------------------------------
--

function Cyber.draw()
    if turret then
        love.graphics.setColor(0.2, 0.22, 0.28, 1)
        love.graphics.circle("fill", turret.x, turret.y, 14)
        love.graphics.setColor(0.65, 0.7, 0.8, 1)
        love.graphics.setLineWidth(7)
        love.graphics.line(turret.x, turret.y,
            turret.x + math.cos(turret.angle) * 20, turret.y + math.sin(turret.angle) * 20)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", turret.x, turret.y, 14)
        love.graphics.setColor(0.3, 0.9, 1, 1)
        love.graphics.circle("fill", turret.x, turret.y, 5)
        -- a ring that empties as its time runs out
        love.graphics.arc("line", "open", turret.x, turret.y, 19,
            -math.pi / 2, -math.pi / 2 + 2 * math.pi * turret.left / TURRET_TIME)
        love.graphics.setLineWidth(1)
    end

    love.graphics.setColor(1, 0.9, 0.35, 1)
    for _, s in ipairs(turretShots) do love.graphics.circle("fill", s.x, s.y, TURRET_SHOT_RADIUS) end

    for _, r in ipairs(rockets) do
        local dx, dy = math.cos(r.angle), math.sin(r.angle)
        love.graphics.setColor(1, 0.6, 0.15, 0.9)       -- flame behind
        love.graphics.circle("fill", r.x - dx * 12, r.y - dy * 12, 5)
        love.graphics.setColor(0.3, 0.32, 0.4, 1)
        love.graphics.setLineWidth(7)
        love.graphics.line(r.x - dx * 9, r.y - dy * 9, r.x + dx * 6, r.y + dy * 6)
        love.graphics.setColor(0.9, 0.25, 0.2, 1)
        love.graphics.circle("fill", r.x + dx * 7, r.y + dy * 7, 4)
        love.graphics.setLineWidth(1)
    end

    if beam then
        local fade = beam.left / LASER_SHOW_TIME
        love.graphics.setColor(0.2, 0.8, 1, 0.5 * fade)
        love.graphics.setLineWidth(beam.width)
        love.graphics.line(beam.x, beam.y, beam.x2, beam.y2)
        love.graphics.setColor(1, 1, 1, fade)
        love.graphics.setLineWidth(beam.width / 3)
        love.graphics.line(beam.x, beam.y, beam.x2, beam.y2)
        love.graphics.setLineWidth(1)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Live counts, for tests
function Cyber.state()
    return { rockets = #rockets, turretShots = #turretShots, turret = turret, beam = beam }
end

return Cyber
