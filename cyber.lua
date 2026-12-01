-- The Cybernetic's active skills: Rocket Barrage, Auto Turret, EMP Blast and Rail Laser.
-- Rockets and turret shots are kept here, apart from main.lua's bullets, so Pulse Cannon
-- doesn't split them. Uses the globals `player`, `enemies`, `enemyShots`, `blasts`,
-- `screenWidth` and `screenHeight` from main.lua.

local C = require 'constants'
local Skills = require 'skills'
local Sfx = require 'sfx'

local World = require 'world'

local Cyber = {}

local ROCKET_COUNT = 3
local ROCKET_SPREAD = math.rad(12)      -- angle between rockets
local ROCKET_SPEED = 380
local ROCKET_RADIUS = 6
local ROCKET_BLAST = 55
local ROCKET_DAMAGE_PCT = 2.0           -- x physical power

local TURRET_RADIUS = 14
local TURRET_INTERVAL = 0.4
local TURRET_DAMAGE_PCT = 0.8
local TURRET_SHOT_SPEED = 520
local TURRET_SHOT_RADIUS = 4

local EMP_RADIUS = 140
local EMP_DAMAGE_PCT = 1.5
local EMP_STUN = 1.5                    -- seconds; bosses recover in half

local LASER_WIDTH = 28
local LASER_DAMAGE_PCT = 8.0
local LASER_SHOW_TIME = 0.2

local BLAST_TIME = 0.25                 -- matches the blast fade in main.lua

local damageEnemy, getPower             -- from main.lua
local mark, lob                         -- gun.lua's Gun.mark and Gun.lobTurret, handed in
local rockets, turretShots = {}, {}
local turret, beam = nil, nil

function Cyber.setup(deps)
    damageEnemy, getPower = deps.damageEnemy, deps.getPower
    mark, lob = deps.mark, deps.lob
end

-- Clears everything, for a new run
function Cyber.reset()
    rockets, turretShots = {}, {}
    turret, beam = nil, nil
end

-- A new round clears what is in flight; the turret stays where it is, damage and all
function Cyber.startRound()
    rockets, turretShots, beam = {}, {}, nil
    if turret then turret.timer, turret.invuln = 0, 0 end
end

--
-- The turret as a target. Monsters hurt it through golems.lua, as they do a golem.
--

-- The turret, if a circle touches it
function Cyber.touching(x, y, radius)
    if turret and (turret.x - x)^2 + (turret.y - y)^2 < (turret.radius + radius)^2 then return turret end
end

-- The turret, if there is one
function Cyber.turret()
    return turret
end

local LURED = { grunt = true, tank = true, shooter = true, boss = true }

-- The turret, if this monster goes after it rather than the player: it is near, and
-- nearer than the player is
function Cyber.lure(e)
    if not turret or not LURED[e.kind] then return end
    local d = (turret.x - e.x)^2 + (turret.y - e.y)^2
    if d < C.TURRET_LURE_RANGE^2 and d < (player.x - e.x)^2 + (player.y - e.y)^2 then return turret end
end

function Cyber.hurtTurret(target, amount)
    -- a punch may have been aimed at one that has since gone
    if target ~= turret or turret.invuln > 0 then return end
    turret.hp = turret.hp - amount
    turret.invuln = C.GOLEM_INVULN_TIME
    turret.flash = C.HIT_FLASH_TIME
    if turret.hp <= 0 then
        table.insert(blasts, { x = turret.x, y = turret.y, radius = 45, timer = BLAST_TIME, color = { 0.65, 0.7, 0.8 } })
        Sfx.play("death", 0.9)
        turret = nil
    end
end

local function distance(x1, y1, x2, y2)
    return math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
end

local function offScreen(thing)
    return thing.x < 0 or thing.x > World.width or thing.y < 0 or thing.y > World.height
        or World.shotStopped(thing)
end

-- Damages every enemy within `radius` of a point, running `each` on it first
local function hitCircle(x, y, radius, damage, each)
    World.cut(x, y, radius)
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if distance(x, y, e.x, e.y) < radius + e.radius then
            if each then each(e) end
            damageEnemy(i, damage, "physical", false, x, y)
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
    -- one at a time: casting again replaces it with a fresh one here
    local hp = player.maxHp * C.TURRET_HP_PCT
    if Skills.find(player, "turret_upgrade") then hp = hp * C.TURRET_UPGRADE_HP end
    turret = { x = player.x, y = player.y, radius = TURRET_RADIUS, timer = 0, angle = 0,
               hp = hp, maxHp = hp, invuln = 0, flash = 0, isTurret = true }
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
    local length = distance(0, 0, World.width, World.height)    -- always reaches the edge
    local damage = getPower("attack") * LASER_DAMAGE_PCT * mods.damage
    -- it ends at the first wall, trunk or cliff face in the way
    local endX, endY = World.beamEnd(player.x, player.y, player.x + dx * length, player.y + dy * length)
    local reach = distance(player.x, player.y, endX, endY)

    for i = #enemies, 1, -1 do
        local e = enemies[i]
        local along = (e.x - player.x) * dx + (e.y - player.y) * dy
        local across = math.abs((e.x - player.x) * dy - (e.y - player.y) * dx)
        if along > 0 and along < reach + e.radius and across < width / 2 + e.radius then
            damageEnemy(i, damage, "physical")
        end
    end
    World.cut(endX, endY, 24)
    beam = { x = player.x, y = player.y, x2 = endX, y2 = endY,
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

-- The grenade turret stands beside the gun turret and shares its fate
local function grenadeSpot()
    local side = turret.x > screenWidth - 60 and -34 or 34
    return turret.x + side, turret.y
end

-- The marked monster with the most to detonate; tanks and bosses are left to build up
local function grenadeTarget()
    local best, most = nil, 0
    for _, e in ipairs(enemies) do
        local marks = e.marks or 0
        local tough = e.kind == "tank" or e.kind == "boss"
        if marks > most and not offScreen(e) and (not tough or marks >= C.GRENADE_TURRET_TOUGH_MARKS) then
            best, most = e, marks
        end
    end
    return best
end

local function updateGrenadeTurret(dt)
    if not (turret and Skills.find(player, "grenade_turret")) then return end
    turret.lobTimer = (turret.lobTimer or C.GRENADE_TURRET_INTERVAL / 2) - dt
    if turret.lobTimer > 0 then return end
    local target = grenadeTarget()
    if not target then return end       -- it waits, ready, for a mark
    local x, y = grenadeSpot()
    turret.lobAngle = math.atan2(target.y - y, target.x - x)
    lob(x, y, target, Skills.mods(player, "auto_turret"))
    turret.lobTimer = C.GRENADE_TURRET_INTERVAL
end

local function updateTurret(dt)
    updateGrenadeTurret(dt)
    if turret then
        turret.timer = turret.timer - dt
        -- with nothing to shoot it stays ready
        if turret.timer <= 0 and fireTurret() then
            turret.timer = Skills.find(player, "turret_upgrade") and C.TURRET_UPGRADE_INTERVAL or TURRET_INTERVAL
        end
        turret.invuln = turret.invuln - dt
        turret.flash = turret.flash - dt
    end

    for i = #turretShots, 1, -1 do
        local s = turretShots[i]
        s.x = s.x + math.cos(s.angle) * TURRET_SHOT_SPEED * dt
        s.y = s.y + math.sin(s.angle) * TURRET_SHOT_SPEED * dt
        local hit = touching(s, TURRET_SHOT_RADIUS)
        if hit then
            mark(enemies[hit])          -- for a grenade to detonate
            damageEnemy(hit, s.damage, "physical", false,
                enemies[hit].x - math.cos(s.angle), enemies[hit].y - math.sin(s.angle))
        end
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

local function drawGrenadeTurret()
    local x, y = grenadeSpot()
    local angle = turret.lobAngle or -math.pi / 2
    love.graphics.setColor(0.16, 0.2, 0.12, 1)
    love.graphics.circle("fill", x, y + 3, 12)
    love.graphics.setColor(0.35, 0.55, 0.25, 1)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", x, y + 3, 12)
    love.graphics.setLineWidth(11)      -- a stubby mortar tube
    love.graphics.line(x, y, x + math.cos(angle) * 9, y - 8 + math.sin(angle) * 5)
    love.graphics.setColor(0.08, 0.1, 0.06, 1)
    love.graphics.circle("fill", x + math.cos(angle) * 9, y - 8 + math.sin(angle) * 5, 5)
    love.graphics.setColor(1, 0.75, 0.25, 1)
    love.graphics.circle("fill", x, y + 6, 3)
    love.graphics.setLineWidth(1)
end

function Cyber.draw()
    if turret and Skills.find(player, "grenade_turret") then drawGrenadeTurret() end
    if turret then
        love.graphics.setColor(0.2, 0.22, 0.28, 1)
        if turret.flash > 0 then love.graphics.setColor(0.7, 0.15, 0.12, 1) end
        love.graphics.circle("fill", turret.x, turret.y, 14)
        love.graphics.setColor(0.65, 0.7, 0.8, 1)
        love.graphics.setLineWidth(7)
        love.graphics.line(turret.x, turret.y,
            turret.x + math.cos(turret.angle) * 20, turret.y + math.sin(turret.angle) * 20)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", turret.x, turret.y, 14)
        love.graphics.setColor(0.3, 0.9, 1, 1)
        love.graphics.circle("fill", turret.x, turret.y, 5)
        love.graphics.setLineWidth(1)
        -- health bar
        local w, x, y = 34, turret.x - 17, turret.y - 26
        love.graphics.setColor(0, 0, 0, 0.7)
        love.graphics.rectangle("fill", x - 1, y - 1, w + 2, 7)
        love.graphics.setColor(0.3, 0.9, 1, 1)
        love.graphics.rectangle("fill", x, y, w * math.max(0, turret.hp / turret.maxHp), 5)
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

-- One hero's rockets and turret (see heroes.lua)
function Cyber.export()
    return { rockets, turretShots, turret, beam }
end

function Cyber.import(s)
    rockets, turretShots, turret, beam = s[1], s[2], s[3], s[4]
end

function Cyber.fresh()
    return { {}, {} }
end

return Cyber
