-- The Warrior's sword and skills. Nothing here fires a projectile.
-- Uses the globals `player`, `enemies`, `enemyShots` and `blasts` from main.lua.

local Skills = require 'skills'
local Levels = require 'levels'
local Sfx = require 'sfx'

local Warrior = {}

local SWING_TIME = 0.7              -- seconds between swings
local SWING_DAMAGE_PCT = 2.5        -- 2.5x physical power
local SWING_REACH = 80              -- from the player to an enemy's edge (pixels)
local SWING_ARC = math.rad(120)
local KNOCKBACK = 25                -- pixels; tanks and bosses don't budge
local SWING_SHOW_TIME = 0.18        -- how long a swing is drawn, and can deflect shots
local BACKSWING_EVERY = 3           -- Whirling Backswing: every third swing is a full circle

local WHIRLWIND_TIME = 2
local WHIRLWIND_TICK = 0.25         -- seconds between hits while spinning
local WHIRLWIND_RADIUS = 75
local WHIRLWIND_DAMAGE_PCT = 1.0    -- per hit
local SLAM_RADIUS = 130
local SLAM_DAMAGE_PCT = 4.0
local SLAM_SLOW_MULT = 0.4          -- 60% slower
local SLAM_SLOW_DURATION = 3
local WARCRY_TIME = 5
local WARCRY_ATTACK_SPEED = 0.3
local BLAST_TIME = 0.25             -- matches the blast fade in main.lua

Warrior.WARCRY_REDUCTION = 0.3

local damageEnemy, getPower         -- from main.lua
local swordImage
local swing = nil                   -- the swing being shown: angle, arc, reach, timer

function Warrior.setup(deps)
    damageEnemy, getPower = deps.damageEnemy, deps.getPower
    swordImage = love.graphics.newImage("sprites/sword.png")
    swordImage:setFilter("nearest", "nearest")
end

-- Clears anything still going when a round starts
function Warrior.reset()
    swing = nil
    player.whirlwindTimer = 0
    player.whirlwindTick = 0
    player.warCryTimer = 0
end

local function distanceTo(thing)
    return math.sqrt((thing.x - player.x)^2 + (thing.y - player.y)^2)
end

-- Is a circle of `radius` at (thing.x, thing.y) within reach and inside the arc?
local function inArc(thing, radius, angle, arc, reach)
    local d = distanceTo(thing)
    if d >= reach + radius then return false end
    if arc >= 2 * math.pi or d <= radius then return true end

    local diff = math.atan2(thing.y - player.y, thing.x - player.x) - angle
    diff = math.abs((diff + math.pi) % (2 * math.pi) - math.pi)
    return diff <= arc / 2 + math.asin(radius / d)   -- touching the arc counts
end

-- Damages every enemy in the area, running `each` on it first
local function hitEnemies(damage, angle, arc, reach, each)
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if inArc(e, e.radius, angle, arc, reach) then
            if each then each(e) end
            damageEnemy(i, damage, "physical")
        end
    end
end

local function knockBack(e)
    if e.kind == "tank" or e.kind == "boss" then return end
    local d = distanceTo(e)
    if d > 0 then
        e.x = e.x + (e.x - player.x) / d * KNOCKBACK
        e.y = e.y + (e.y - player.y) / d * KNOCKBACK
    end
end

-- Deflect: destroys enemy shots inside the area
local function deflectShots(angle, arc, reach)
    if not Skills.find(player, "deflect") then return end
    reach = reach * Skills.mods(player, "deflect").area
    for i = #enemyShots, 1, -1 do
        if inArc(enemyShots[i], 7, angle, arc, reach) then table.remove(enemyShots, i) end
    end
end

function Warrior.attackInterval()
    local speed = player.attackSpeed + (player.warCryTimer > 0 and WARCRY_ATTACK_SPEED or 0)
    return SWING_TIME / speed
end

-- The basic attack
function Warrior.swing(angle)
    if player.whirlwindTimer > 0 then return end    -- already spinning

    Sfx.play("swing")
    local mods = Skills.mods(player, "basic")
    local arc = SWING_ARC
    if Skills.find(player, "whirling_backswing") then
        player.swingCount = player.swingCount + 1
        if player.swingCount % BACKSWING_EVERY == 0 then
            -- its own tags are the sword's, so relics still count once
            mods = Skills.mods(player, "whirling_backswing")
            arc = 2 * math.pi
        end
    end

    local reach = SWING_REACH * mods.area
    hitEnemies(getPower("attack") * SWING_DAMAGE_PCT * mods.damage, angle, arc, reach, knockBack)
    deflectShots(angle, arc, reach)
    swing = { angle = angle, arc = arc, reach = reach, timer = SWING_SHOW_TIME }
end

function Warrior.castWhirlwind()
    player.whirlwindTimer = WHIRLWIND_TIME
    player.whirlwindTick = 0        -- first hit right away
end

function Warrior.castGroundSlam()
    local mods = Skills.mods(player, "ground_slam")
    local radius = SLAM_RADIUS * mods.area
    hitEnemies(getPower("attack") * SLAM_DAMAGE_PCT * mods.damage, 0, 2 * math.pi, radius, function(e)
        e.slowTimer = SLAM_SLOW_DURATION
        e.slowMult = SLAM_SLOW_MULT
    end)
    table.insert(blasts, { x = player.x, y = player.y, radius = radius,
                           timer = BLAST_TIME, color = { 0.85, 0.65, 0.3 } })
end

function Warrior.castWarCry()
    player.warCryTimer = WARCRY_TIME
    table.insert(blasts, { x = player.x, y = player.y, radius = 60,
                           timer = BLAST_TIME, color = { 1, 0.35, 0.2 } })
end

local function whirlwindReach()
    return WHIRLWIND_RADIUS * Skills.mods(player, "whirlwind").area
end

function Warrior.update(dt)
    if player.warCryTimer > 0 then player.warCryTimer = player.warCryTimer - dt end

    -- a freeze holds the spin where it is; it carries on afterwards
    if player.whirlwindTimer > 0 and not Levels.frozen(player.status) then
        local reach = whirlwindReach()
        player.whirlwindTick = player.whirlwindTick - dt
        -- the half tick stops a rounding leftover from adding a ninth hit at the very end
        if player.whirlwindTick <= 0 and player.whirlwindTimer > WHIRLWIND_TICK / 2 then
            player.whirlwindTick = player.whirlwindTick + WHIRLWIND_TICK
            local damage = getPower("attack") * WHIRLWIND_DAMAGE_PCT * Skills.mods(player, "whirlwind").damage
            Sfx.play("swing", 1.15)
            hitEnemies(damage, 0, 2 * math.pi, reach)
        end
        deflectShots(0, 2 * math.pi, reach)
        player.whirlwindTimer = player.whirlwindTimer - dt
    end

    if swing then
        deflectShots(swing.angle, swing.arc, swing.reach)
        swing.timer = swing.timer - dt
        if swing.timer <= 0 then swing = nil end
    end
end

-- The sword image points up and to the right, so turn it to point along `angle`
local function drawSword(angle, reach)
    local d = reach * 0.48
    love.graphics.draw(swordImage, player.x + math.cos(angle) * d, player.y + math.sin(angle) * d,
        angle + math.rad(45), reach / 112, reach / 112, 16, 16)
end

function Warrior.draw()
    if player.warCryTimer > 0 then
        love.graphics.setColor(1, 0.35, 0.2, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", player.x, player.y, 24)
        love.graphics.setLineWidth(1)
    end

    if player.whirlwindTimer > 0 then
        local reach = whirlwindReach()
        love.graphics.setColor(0.85, 0.9, 1, 0.22)
        love.graphics.circle("fill", player.x, player.y, reach)
        love.graphics.setColor(1, 1, 1, 1)
        local spin = love.timer.getTime() * 18
        drawSword(spin, reach)
        drawSword(spin + math.pi, reach)
    elseif swing then
        local fade = swing.timer / SWING_SHOW_TIME
        love.graphics.setColor(0.9, 0.95, 1, 0.4 * fade)
        if swing.arc >= 2 * math.pi then
            love.graphics.circle("fill", player.x, player.y, swing.reach)
        else
            love.graphics.arc("fill", player.x, player.y, swing.reach,
                swing.angle - swing.arc / 2, swing.angle + swing.arc / 2)
        end
        love.graphics.setColor(1, 1, 1, 1)
        drawSword(swing.angle - swing.arc / 2 + swing.arc * (1 - fade), swing.reach)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Warrior
