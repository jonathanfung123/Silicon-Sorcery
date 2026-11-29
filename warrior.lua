-- The Warrior's sword and skills. Nothing here fires a projectile.
-- Uses the globals `player`, `enemies`, `enemyShots` and `blasts` from main.lua.

local Skills = require 'skills'
local Levels = require 'levels'
local Sfx = require 'sfx'
local Anim = require 'anim'

local Warrior = {}

local SWING_TIME = 0.7              -- seconds between swings
local SWING_DAMAGE_PCT = 2.5        -- 2.5x physical power
local SWING_REACH = 80              -- from the player to an enemy's edge (pixels)
local SWING_ARC = math.rad(120)
local KNOCKBACK = 25                -- pixels; tanks and bosses don't budge
local SWING_SHOW_TIME = 0.22        -- how long a swing is drawn, and can deflect shots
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

local EXECUTE_BELOW = 0.3           -- Executioner: share of an enemy's health
local EXECUTE_MULT = 2
local IRON_SKIN_COOLDOWN = 8
local LAST_STAND_BELOW = 0.35       -- share of the player's health
local LAST_STAND_REDUCTION = 0.3
local LAST_STAND_ATTACK_SPEED = 0.3
local CLEAVE_EVERY = 4              -- Cleaving Wave: every fourth swing
local CLEAVE_LENGTH = 260
local CLEAVE_WIDTH = 70
local CLEAVE_DAMAGE_PCT = 2.0
local CLEAVE_SHOW_TIME = 0.25
local RAGE_MAX = 30                 -- Berserk
local UNDYING_RAGE_MAX = 50         -- with Undying Rage
local RAGE_REDUCTION_PCT = 0.005    -- damage reduction per stack
local RAGE_DAMAGE_PCT = 0.01        -- more damage per stack
local RAGE_DURATION = 5             -- seconds each stack lasts
local UNDYING_RAGE_DURATION = 10    -- with Undying Rage

Warrior.WARCRY_REDUCTION = 0.3

local damageEnemy, getPower         -- from main.lua
local swordImage
local swing = nil                   -- the swing being shown: angle, arc, reach, timer
local wave = nil                    -- the Cleaving Wave being shown

function Warrior.setup(deps)
    damageEnemy, getPower = deps.damageEnemy, deps.getPower
    swordImage = love.graphics.newImage("sprites/sword.png")
    swordImage:setFilter("nearest", "nearest")
end

-- Clears anything still going when a round starts
function Warrior.reset()
    swing = nil
    wave = nil
    player.ironSkinTimer = 0        -- ready again each round
    player.cleaveCount = 0
    player.whirlwindTimer = 0
    player.whirlwindTick = 0
    player.warCryTimer = 0
    player.rage = {}                -- Rage starts empty each round
end

--
-- Rage (Berserk) ----------------------------------------------------------------
--

function Warrior.rageMax()
    return Skills.find(player, "undying_rage") and UNDYING_RAGE_MAX or RAGE_MAX
end

local function rageDuration()
    return Skills.find(player, "undying_rage") and UNDYING_RAGE_DURATION or RAGE_DURATION
end

local function rageStacks()
    return Skills.find(player, "berserk") and #player.rage or 0
end
Warrior.rageStacks = rageStacks

-- Any hit dealt or taken: 1 more stack, with its own timer. At the cap, the stack closest
-- to running out is renewed instead, so steady fighting keeps Rage full.
function Warrior.addRage()
    if not Skills.find(player, "berserk") then return end
    if #player.rage < Warrior.rageMax() then
        table.insert(player.rage, rageDuration())
        return
    end
    local oldest = 1
    for i, t in ipairs(player.rage) do
        if t < player.rage[oldest] then oldest = i end
    end
    player.rage[oldest] = rageDuration()
end

-- Rage aura: a flickering ki-style flame around the Warrior that grows with the stacks
local AURA_POINTS = 40
local auraMesh
local auraVerts = {}

-- One flame layer: a fan from the middle out to an outline whose top licks upward
local function auraLayer(cx, cy, rx, ry, height, t, seed, inner, outer)
    auraVerts[1] = { cx, cy + ry * 0.2, 0, 0, inner[1], inner[2], inner[3], inner[4] }
    for i = 0, AURA_POINTS do
        local a = (i % AURA_POINTS) / AURA_POINTS * 2 * math.pi
        local c, s = math.cos(a), math.sin(a)
        local up = math.max(0, -s)          -- 1 at the top, 0 from the sides down
        local wobble = 1 + 0.15 * (love.math.noise(c * 2 + seed, s * 2, t * 3) - 0.5)
        local tongue = love.math.noise(c * 3.5 + seed, s * 3.5, t * 4.5)
        auraVerts[i + 2] = { cx + c * rx * wobble,
                             cy + s * ry * wobble - up ^ 1.5 * height * (0.3 + tongue * tongue * 1.4),
                             0, 0, outer[1], outer[2], outer[3], outer[4] }
    end
    auraMesh:setVertices(auraVerts)
    love.graphics.draw(auraMesh)
end

-- Drawn under the player sprite while the Warrior has any Rage
function Warrior.drawAura()
    local stacks = rageStacks()
    if stacks == 0 then return end
    if not auraMesh then auraMesh = love.graphics.newMesh(AURA_POINTS + 2, "fan", "stream") end

    local f = stacks / Warrior.rageMax()     -- 0 to 1: how full Rage is
    local t = love.timer.getTime()
    local cx, cy = player.x, player.y + 4
    local rx, ry = 18 + 6 * f, 24 + 6 * f
    local height = 14 + 30 * f
    local alpha = 0.3 + 0.45 * f
    local pulse = 1 + 0.06 * math.sin(t * 9)
    -- red at a few stacks, burning toward gold as Rage fills
    local outer = { 1, 0.25 + 0.4 * f, 0.1 + 0.05 * f, alpha }
    local core = { 1, 0.9, 0.55, alpha * 0.9 }

    love.graphics.setBlendMode("add")
    auraLayer(cx, cy, rx * pulse, ry * pulse, height, t, 0, { outer[1], outer[2], outer[3], alpha * 0.15 }, outer)
    auraLayer(cx, cy + 3, rx * 0.7, ry * 0.75, height * 0.6, t * 1.3, 7, { core[1], core[2], core[3], 0 }, core)

    -- sparks streaking upward through the flame
    local lineWidth = love.graphics.getLineWidth()
    love.graphics.setLineWidth(2)
    for i = 1, math.floor(4 + 10 * f) do
        local run = t * 1.4 + i * 0.618
        local phase = run % 1
        local side = love.math.noise(i * 3.1, math.floor(run)) - 0.5
        local x = cx + side * 1.8 * rx
        local y = cy + ry * 0.6 - phase * (ry * 1.6 + height)
        love.graphics.setColor(1, 0.8, 0.4, (1 - phase) * alpha)
        love.graphics.line(x, y, x, y + 5 + 6 * f)
    end
    love.graphics.setLineWidth(lineWidth)
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(1, 1, 1, 1)
end

-- Each stack runs out on its own
local function updateRage(dt)
    for i = #player.rage, 1, -1 do
        player.rage[i] = player.rage[i] - dt
        if player.rage[i] <= 0 then table.remove(player.rage, i) end
    end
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

local function lastStanding()
    return Skills.on(player, "last_stand") and player.hp < player.maxHp * LAST_STAND_BELOW
end

-- Last Stand's and Rage's share of damage ignored right now
function Warrior.damageReduction()
    return (lastStanding() and LAST_STAND_REDUCTION or 0) + rageStacks() * RAGE_REDUCTION_PCT
end

-- Executioner and Rage: how much harder to hit this enemy
function Warrior.damageMult(e)
    local mult = 1 + rageStacks() * RAGE_DAMAGE_PCT
    if e.maxHp and e.enemy_hp < e.maxHp * EXECUTE_BELOW and Skills.on(player, "executioner") then
        mult = mult * EXECUTE_MULT
    end
    return mult
end

-- Iron Skin: true if this hit is blocked entirely
function Warrior.blocks()
    if not Skills.on(player, "iron_skin") or player.ironSkinTimer > 0 then return false end
    player.ironSkinTimer = IRON_SKIN_COOLDOWN * Skills.mods(player, "iron_skin").cooldown
    table.insert(blasts, { x = player.x, y = player.y, radius = 32,
                           timer = BLAST_TIME, color = { 0.75, 0.8, 0.9 } })
    return true
end

-- A shockwave in a straight line, hitting everything in it
local function cleave(angle)
    local mods = Skills.mods(player, "cleaving_wave")
    local width = CLEAVE_WIDTH * mods.area
    local damage = getPower("attack") * CLEAVE_DAMAGE_PCT * mods.damage
    local dx, dy = math.cos(angle), math.sin(angle)
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        local along = (e.x - player.x) * dx + (e.y - player.y) * dy
        local across = math.abs((e.x - player.x) * dy - (e.y - player.y) * dx)
        if along > 0 and along < CLEAVE_LENGTH + e.radius and across < width / 2 + e.radius then
            damageEnemy(i, damage, "physical")
        end
    end
    wave = { x = player.x, y = player.y, angle = angle, width = width, timer = CLEAVE_SHOW_TIME }
end

function Warrior.attackInterval()
    local speed = player.attackSpeed + (player.warCryTimer > 0 and WARCRY_ATTACK_SPEED or 0)
        + (lastStanding() and LAST_STAND_ATTACK_SPEED or 0)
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

    if Skills.on(player, "cleaving_wave") then
        player.cleaveCount = player.cleaveCount + 1
        if player.cleaveCount % CLEAVE_EVERY == 0 then cleave(angle) end
    end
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
    updateRage(dt)
    if player.ironSkinTimer > 0 then player.ironSkinTimer = player.ironSkinTimer - dt end
    if wave then
        wave.timer = wave.timer - dt
        if wave.timer <= 0 then wave = nil end
    end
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
        angle + math.rad(45), reach / 68, reach / 68, 16, 16)
end

function Warrior.draw()
    if wave then        -- a crescent travelling outward
        local t = 1 - wave.timer / CLEAVE_SHOW_TIME
        local d = 30 + (CLEAVE_LENGTH - 30) * t
        local half = math.atan2(wave.width / 2, d)
        love.graphics.setColor(0.9, 0.95, 1, 0.9 * (1 - t * 0.6))
        love.graphics.setLineWidth(8)
        love.graphics.arc("line", "open", wave.x, wave.y, d, wave.angle - half, wave.angle + half)
        love.graphics.setLineWidth(1)
    end
    if Skills.on(player, "iron_skin") and player.ironSkinTimer <= 0 then
        love.graphics.setColor(0.75, 0.8, 0.9, 0.8)     -- the block is ready
        love.graphics.circle("line", player.x, player.y, 20, 6)
    end
    if lastStanding() then
        love.graphics.setColor(1, 0.2, 0.15, 0.5 + 0.4 * math.sin(love.timer.getTime() * 8))
        love.graphics.circle("line", player.x, player.y, 28)
    end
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
        local at = swing.angle - swing.arc / 2 + swing.arc * (1 - fade)
        -- the bright edge trailing the blade
        love.graphics.setColor(1, 1, 1, 0.85 * fade)
        love.graphics.setLineWidth(4)
        love.graphics.arc("line", "open", player.x, player.y, swing.reach * 0.85,
            math.max(swing.angle - swing.arc / 2, at - 1.3), at)
        love.graphics.setLineWidth(1)
        love.graphics.setColor(1, 1, 1, 1)
        drawSword(at, swing.reach)
    elseif player.weapon == "sword" then
        -- at rest in front, tipped up and toward the cursor
        local side = math.cos(player.rotation) < 0 and -1 or 1
        local ox, oy = Anim.offset(player)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(swordImage, player.x + ox + side * 24, player.y + oy - 6,
            side > 0 and math.rad(-15) or math.rad(-75), 1, 1, 16, 16)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Warrior
