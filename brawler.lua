-- The Brawler's fists, dash and skills. Nothing here fires a projectile.
-- Uses the globals `player`, `enemies`, `enemyShots`, `blasts`, `screenWidth` and `screenHeight`
-- from main.lua.

local C = require 'constants'
local Skills = require 'skills'
local Skins = require 'skins'
local Anim = require 'anim'
local Levels = require 'levels'
local Sfx = require 'sfx'

local Brawler = {}

local PUNCH_TIME = 0.25             -- seconds between punches
local PUNCH_DAMAGE_PCT = 0.9        -- x physical power
local PUNCH_REACH = 50              -- from the player to an enemy's edge (pixels)
local PUNCH_ARC = math.rad(80)
local COMBO_EVERY = 3               -- every third punch is the heavy one
local COMBO_DAMAGE_MULT = 2
local KNOCKBACK = 30                -- pixels; tanks and bosses don't budge
local PUNCH_SHOW_TIME = 0.18

local DASH_DAMAGE_PCT = 2.0
local DASH_MARGIN = 14              -- how close the dash has to pass an enemy

local LUNGE_RANGE = 200
local LUNGE_RADIUS = 70
local LUNGE_DAMAGE_PCT = 4.0
local SEISMIC_RANGE = 170
local SEISMIC_ARC = math.rad(70)
local SEISMIC_DAMAGE_PCT = 3.0
local SEISMIC_SLOW_MULT = 0.4       -- 60% slower
local SEISMIC_SLOW_DURATION = 2.5
local OVERDRIVE_TIME = 5
local OVERDRIVE_ATTACK_SPEED = 0.6
local OVERDRIVE_HEAL = 1            -- per punch that lands
local SHOCKWAVE_RADIUS = 80
local SHOCKWAVE_DAMAGE_PCT = 1.5
local HYDRAULIC_REACH = 1.35
local HYDRAULIC_KNOCKBACK = 2
local PLATING_RADIUS = 90
local PLATING_DAMAGE_PCT = 2.0
local PLATING_COOLDOWN = 1          -- seconds between bursts
local BLAST_TIME = 0.25             -- matches the blast fade in main.lua

local damageEnemy, getPower         -- from main.lua
local punch = nil                   -- the punch being shown
local smash = nil                   -- the Final Smash shockwave being shown
local dashHits = {}                 -- enemies already struck by the current dash

function Brawler.setup(deps)
    damageEnemy, getPower = deps.damageEnemy, deps.getPower
end

-- Clears anything still going when a round starts
function Brawler.reset()
    punch = nil
    smash = nil
    dashHits = {}
    player.overdriveTimer = 0
    player.punchCount = 0
    player.platingTimer = 0
    player.platingPending = false
end

local function distanceTo(thing)
    return math.sqrt((thing.x - player.x)^2 + (thing.y - player.y)^2)
end

local function inArc(e, angle, arc, reach)
    local d = distanceTo(e)
    if d >= reach + e.radius then return false end
    if arc >= 2 * math.pi or d <= e.radius then return true end
    local diff = math.atan2(e.y - player.y, e.x - player.x) - angle
    diff = math.abs((diff + math.pi) % (2 * math.pi) - math.pi)
    return diff <= arc / 2 + math.asin(e.radius / d)    -- touching the arc counts
end

-- Damages every enemy in the area, running `each` on it first. Returns how many.
local function hitEnemies(damage, angle, arc, reach, each)
    local hits = 0
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if inArc(e, angle, arc, reach) then
            hits = hits + 1
            if each then each(e) end
            damageEnemy(i, damage, "physical")
        end
    end
    return hits
end

local function showBlast(radius, color)
    table.insert(blasts, { x = player.x, y = player.y, radius = radius, timer = BLAST_TIME, color = color })
end

--
-- The basic attack
--

function Brawler.attackInterval()
    local speed = player.attackSpeed + (player.overdriveTimer > 0 and OVERDRIVE_ATTACK_SPEED or 0)
    return PUNCH_TIME / speed
end

function Brawler.punch(angle)
    player.punchCount = player.punchCount + 1
    local combo = player.punchCount % COMBO_EVERY == 0

    local mods = Skills.mods(player, "basic")
    local reach = PUNCH_REACH * mods.area
    local push = KNOCKBACK
    if Skills.on(player, "hydraulic_arms") then
        reach = reach * HYDRAULIC_REACH * Skills.mods(player, "hydraulic_arms").area
        push = push * HYDRAULIC_KNOCKBACK
    end

    local damage = getPower("attack") * PUNCH_DAMAGE_PCT * mods.damage
    local knockBack
    if combo then
        damage = damage * COMBO_DAMAGE_MULT
        knockBack = function(e)
            local d = distanceTo(e)
            if e.kind ~= "tank" and e.kind ~= "boss" and d > 0 then
                e.x = e.x + (e.x - player.x) / d * push
                e.y = e.y + (e.y - player.y) / d * push
            end
        end
    end
    local hits = hitEnemies(damage, angle, PUNCH_ARC, reach, knockBack)

    if combo and Skills.on(player, "shockwave_combo") then
        local wave = Skills.mods(player, "shockwave_combo")
        local radius = SHOCKWAVE_RADIUS * wave.area
        hits = hits + hitEnemies(getPower("attack") * SHOCKWAVE_DAMAGE_PCT * wave.damage, 0, 2 * math.pi, radius)
        showBlast(radius, { 0.55, 0.8, 1 })
    end
    if hits > 0 and player.overdriveTimer > 0 then
        player.hp = math.min(player.maxHp, player.hp + OVERDRIVE_HEAL)
    end

    Sfx.play("swing", combo and 0.8 or 1.35)
    punch = { angle = angle, reach = reach, timer = PUNCH_SHOW_TIME, combo = combo,
              side = player.punchCount % 2 == 0 and 1 or -1 }
end

--
-- The dash: it strikes whatever it passes through
--

function Brawler.dashStart()
    dashHits = setmetatable({}, { __mode = "k" })
end

-- Call after each step of a dash
function Brawler.dashStrike()
    local mods = Skills.mods(player, "basic")
    local damage = getPower("attack") * DASH_DAMAGE_PCT * mods.damage
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if not dashHits[e] and distanceTo(e) < e.radius + (player.radius + DASH_MARGIN) * mods.area then
            dashHits[e] = true
            damageEnemy(i, damage, "physical")
        end
    end
    -- charging through doesn't get you hit on the way
    player.invulnTimer = math.max(player.invulnTimer, 0.15)
end

--
-- Skills
--

function Brawler.castPistonLunge(aimX, aimY)
    local mods = Skills.mods(player, "piston_lunge")
    local dx, dy = aimX - player.x, aimY - player.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist > 1 then
        local travel = math.min(dist, LUNGE_RANGE)
        player.x = math.max(0, math.min(player.x + dx / dist * travel, screenWidth - player.radius))
        player.y = math.max(0, math.min(player.y + dy / dist * travel, screenHeight - player.radius))
    end
    player.dashing = false
    player.invulnTimer = math.max(player.invulnTimer, 0.3)

    local radius = LUNGE_RADIUS * mods.area
    hitEnemies(getPower("attack") * LUNGE_DAMAGE_PCT * mods.damage, 0, 2 * math.pi, radius)
    showBlast(radius, { 1, 0.45, 0.3 })
    Sfx.play("explosion")
end

function Brawler.castSeismicFist(aimX, aimY)
    local mods = Skills.mods(player, "seismic_fist")
    local angle = math.atan2(aimY - player.y, aimX - player.x)
    local range = SEISMIC_RANGE * mods.area
    hitEnemies(getPower("attack") * SEISMIC_DAMAGE_PCT * mods.damage, angle, SEISMIC_ARC, range, function(e)
        e.slowTimer = SEISMIC_SLOW_DURATION
        e.slowMult = SEISMIC_SLOW_MULT
    end)
    -- a line of dust bursts out along the cone
    for i = 1, 3 do
        local d = range * i / 3.3
        table.insert(blasts, { x = player.x + math.cos(angle) * d, y = player.y + math.sin(angle) * d,
                               radius = 16 + 12 * i, timer = BLAST_TIME, color = { 0.85, 0.65, 0.3 } })
    end
    Sfx.play("explosion", 0.7)
end

function Brawler.castOverdrive()
    player.overdriveTimer = OVERDRIVE_TIME
    showBlast(50, { 1, 0.3, 0.2 })
end

--
-- Final Smash, the ultimate. `player.smashCharge` runs from 0 to 1 and carries over
-- between rounds.
--

local function charge(amount)
    if player.class.id ~= "brawler" then return end
    player.smashCharge = math.min(1, player.smashCharge + amount)
end

-- A hit removed `removed` health from this enemy. Tougher types are worth more:
-- a whole grunt counts 1, a whole tank 12.
function Brawler.chargeFromHit(e, removed)
    charge(removed / e.maxHp * C.ENEMY_TYPES[e.kind].hp / C.SMASH_FULL_KILLS)
end

-- Losing a share of max health fills the same share of the meter
function Brawler.chargeFromHurt(amount)
    charge(amount / player.maxHp)
end

function Brawler.fillSmash()
    charge(1)
end

-- Everything but a boss in a cone toward the cursor dies. Does nothing until the meter is full.
function Brawler.finalSmash()
    if player.class.id ~= "brawler" or player.smashCharge < 1
        or player.hp <= 0 or Levels.frozen(player.status) then return end
    player.smashCharge = 0

    local radius, angle = C.SMASH_RADIUS, player.rotation     -- rotation follows the cursor
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if inArc(e, angle, C.SMASH_ARC, radius) then
            local damage = e.kind == "boss" and e.maxHp * C.SMASH_BOSS_PCT or e.enemy_hp
            damageEnemy(i, damage, "physical", true)    -- exactly this much
        end
    end
    for i = #enemyShots, 1, -1 do
        local shot = enemyShots[i]
        if inArc({ x = shot.x, y = shot.y, radius = C.ENEMY_SHOT_RADIUS }, angle, C.SMASH_ARC, radius) then table.remove(enemyShots, i) end
    end
    player.invulnTimer = math.max(player.invulnTimer, C.SMASH_INVULN_TIME)
    smash = { x = player.x, y = player.y, angle = angle, age = 0 }
    Sfx.play("explosion", 0.5)
end

-- The meter, `y` pixels from the top
function Brawler.drawMeter(y)
    if player.class.id ~= "brawler" then return end
    local w, h = 240, 14
    local x = (screenWidth - w) / 2
    local full = player.smashCharge >= 1
    local alpha = full and 0.7 + 0.3 * math.sin(love.timer.getTime() * 8) or 1
    local text = full and "Final Smash ready - press Shift"
        or "Final Smash " .. math.floor(player.smashCharge * 100) .. "%"

    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", x, y, w, h, 4, 4)
    love.graphics.setColor(0.25, 0.7, 1, alpha)
    love.graphics.rectangle("fill", x, y, w * player.smashCharge, h, 4, 4)
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.rectangle("line", x, y, w, h, 4, 4)
    love.graphics.setColor(0, 0, 0, 1)
    love.graphics.printf(text, x + 1, y + 1, w, "center")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(text, x, y, w, "center")
end

-- Reactive Plating: called when a hit lands on the player. The burst happens on the
-- next update, so enemies aren't removed while their hits are still being checked.
function Brawler.onHurt()
    if not Skills.on(player, "reactive_plating") or player.platingTimer > 0 then return end
    player.platingTimer = PLATING_COOLDOWN * Skills.classCooldownMult(player)
    player.platingPending = true
end

local function plateBurst()
    local mods = Skills.mods(player, "reactive_plating")
    local radius = PLATING_RADIUS * mods.area
    hitEnemies(getPower("attack") * PLATING_DAMAGE_PCT * mods.damage, 0, 2 * math.pi, radius)
    showBlast(radius, { 1, 0.85, 0.3 })
end

function Brawler.update(dt)
    if player.platingPending then
        player.platingPending = false
        plateBurst()
    end
    if player.platingTimer > 0 then player.platingTimer = player.platingTimer - dt end
    -- a freeze holds Overdrive where it is
    if player.overdriveTimer > 0 and not Levels.frozen(player.status) then
        player.overdriveTimer = player.overdriveTimer - dt
    end
    if smash then
        smash.age = smash.age + dt
        if smash.age >= C.SMASH_SHOW_TIME then smash = nil end
    end
    if punch then
        punch.timer = punch.timer - dt
        if punch.timer <= 0 then punch = nil end
    end
end

-- Where the punching glove is: how far out it has got (0 to 1) and its place on screen
local function glove()
    local t = 1 - punch.timer / PUNCH_SHOW_TIME     -- 0 to 1 over the punch
    -- out fast, held a moment, then pulled back
    local ext = t < 0.35 and t / 0.35 or t < 0.65 and 1 or 1 - (t - 0.65) / 0.35
    local d = punch.reach * 0.75
    -- left and right take turns
    local ox, oy = -math.sin(punch.angle) * 7 * punch.side, math.cos(punch.angle) * 7 * punch.side
    return t, ext, player.x + math.cos(punch.angle) * d + ox, player.y + math.sin(punch.angle) * d + oy
end

-- How the Brawler's own glove is thrown for Anim.draw, or nil between punches.
-- `arm` is where it rests: { px, py } in the sprite, from Anim.armRest.
function Brawler.armPose(image)
    if player.class.id ~= "brawler" or not punch then return end
    local side = punch.side > 0 and "right" or "left"
    local px, py = Anim.armRest(image, side)
    if not px then return end
    local _, face = Anim.pose(player)
    local _, ext, x, y = glove()
    return { side = side,
             dx = (face * (x - player.x) / 1.5 + 16 - px) * ext,
             dy = ((y - player.y) / 1.5 + 16 - py) * ext,
             grow = 1 + (punch.combo and 0.6 or 0.25) * ext }
end

function Brawler.draw()
    if smash then       -- a flash over the cone, then waves racing down it
        local t = smash.age / C.SMASH_SHOW_TIME
        local out = 1 - (1 - math.min(1, t * 1.8)) ^ 3
        love.graphics.setColor(0.6, 0.85, 1, 0.55 * (1 - t))
        local from, to = smash.angle - C.SMASH_ARC / 2, smash.angle + C.SMASH_ARC / 2
        love.graphics.arc("fill", smash.x, smash.y, C.SMASH_RADIUS * out, from, to)
        for ring = 0, 2 do
            love.graphics.setColor(1, 1, 1, (1 - t) * (1 - ring * 0.3))
            love.graphics.setLineWidth(14 - ring * 4)
            love.graphics.arc("line", "open", smash.x, smash.y, C.SMASH_RADIUS * out * (1 - ring * 0.22), from, to)
        end
        love.graphics.setLineWidth(1)
    end

    if player.overdriveTimer > 0 then
        local pulse = 0.5 + 0.5 * math.sin(love.timer.getTime() * 12)
        love.graphics.setColor(1, 0.3, 0.2, 0.5 + 0.4 * pulse)
        love.graphics.setLineWidth(3)
        love.graphics.circle("line", player.x, player.y, 24 + 2 * pulse)
        love.graphics.setLineWidth(1)
    end

    if punch then     -- the glove itself is the sprite's own, moved by armPose
        local t, ext, gx, gy = glove()
        local x, y = player.x + (gx - player.x) * ext, player.y + (gy - player.y) * ext
        local size = punch.combo and 13 or 9
        if t < 0.35 then    -- speed lines behind the fist
            love.graphics.setColor(1, 1, 1, 0.7 * (1 - t * 2))
            for line = -1, 1 do
                local sx, sy = -math.sin(punch.angle) * 5 * line, math.cos(punch.angle) * 5 * line
                love.graphics.line(player.x + sx, player.y + sy, x + sx, y + sy)
            end
        end
        if t > 0.3 then     -- impact
            local burst = (t - 0.3) / 0.7
            love.graphics.setColor(1, punch.combo and 0.85 or 1, punch.combo and 0.3 or 1, 1 - burst)
            love.graphics.setLineWidth(punch.combo and 4 or 2)
            love.graphics.arc("line", "open", x, y, size + (punch.combo and 18 or 10) * burst,
                punch.angle - 1.2, punch.angle + 1.2)
            love.graphics.setLineWidth(1)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Brawler
