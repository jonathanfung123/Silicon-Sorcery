-- The Brawler's fists, dash and skills. Nothing here fires a projectile.
-- Uses the globals `player`, `enemies`, `enemyShots`, `blasts`, `screenWidth` and `screenHeight`
-- from main.lua.

local C = require 'constants'
local World = require 'world'
local Controls = require 'controls'
local Skills = require 'skills'
local Stats = require 'stats'
local Buffs = require 'buffs'
local Skins = require 'skins'
local Anim = require 'anim'
local Levels = require 'levels'
local Sfx = require 'sfx'

local Brawler = {}

local PUNCH_TIME = 0.25             -- seconds between punches
local PUNCH_REACH = 50              -- from the player to an enemy's edge (pixels)
local PUNCH_ARC = math.rad(80)
local COMBO_EVERY = 3               -- every third punch is the heavy one
local COMBO_DAMAGE_MULT = 2
local KNOCKBACK = 30                -- pixels; tanks and bosses don't budge
local PUNCH_SHOW_TIME = 0.18

local DASH_MARGIN = 14              -- how close the dash has to pass an enemy

local LUNGE_RANGE = 200
local LUNGE_RADIUS = 70
local SEISMIC_RANGE = 170
local SEISMIC_ARC = math.rad(70)
local SEISMIC_SLOW_MULT = 0.4       -- 60% slower
local SEISMIC_SLOW_DURATION = 2.5
local OVERDRIVE_TIME = 5
local OVERDRIVE_ATTACK_SPEED = 0.6  -- increased
local OVERDRIVE_HEAL = 1            -- per punch that lands
local SHOCKWAVE_RADIUS = 80
local HYDRAULIC_AREA = 0.35         -- increased area of effect (reach) for punches
local HYDRAULIC_KNOCKBACK = 2
local PLATING_RADIUS = 90
local PLATING_COOLDOWN = 1          -- seconds between bursts
local BLAST_TIME = 0.25             -- matches the blast fade in main.lua

local damageEnemy, getDamage        -- from main.lua
local punch = nil                   -- the punch being shown
local smash = nil                   -- the Final Smash being charged or shown (see below)
local holding = nil                 -- left click is down with the meter full: { age, tap }
local retry = 0                     -- seconds until a cancelled Final Smash can be tried again
local dashHits = {}                 -- enemies already struck by the current dash

function Brawler.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
end

-- Clears anything still going when a round starts
function Brawler.reset()
    punch = nil
    smash = nil
    holding = nil
    retry = 0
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
    local ahead = arc >= 2 * math.pi and 0 or reach / 2
    World.cut(player.x + math.cos(angle) * ahead, player.y + math.sin(angle) * ahead, reach - ahead)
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
    return PUNCH_TIME / Stats.attackSpeed(player)
end

function Brawler.punch(angle)
    player.punchCount = player.punchCount + 1
    local combo = player.punchCount % COMBO_EVERY == 0

    -- Hydraulic Arms: increased area for punches, added to every other increase, plus its own augments
    local hydraulic = Skills.on(player, "hydraulic_arms") and Skills.find(player, "hydraulic_arms")
    local mods = Skills.mods(player, "basic", hydraulic
        and { area = HYDRAULIC_AREA + Skills.AUGMENT_AREA * hydraulic.augments.area } or nil)
    local reach = PUNCH_REACH * mods.area
    local push = KNOCKBACK
    if hydraulic then push = push * HYDRAULIC_KNOCKBACK end

    local damage = getDamage(C.DAMAGE.fists) * mods.damage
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
        hits = hits + hitEnemies(getDamage(C.DAMAGE.shockwave_combo) * wave.damage, 0, 2 * math.pi, radius)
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
    local damage = getDamage(C.DAMAGE.brawler_dash) * mods.damage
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
        player.x, player.y = World.clamp(player.x + dx / dist * travel, player.y + dy / dist * travel, player.radius)
    end
    player.dashing = false
    player.invulnTimer = math.max(player.invulnTimer, 0.3)

    local radius = LUNGE_RADIUS * mods.area
    hitEnemies(getDamage(C.DAMAGE.piston_lunge) * mods.damage, 0, 2 * math.pi, radius)
    showBlast(radius, { 1, 0.45, 0.3 })
    Sfx.play("explosion")
end

function Brawler.castSeismicFist(aimX, aimY)
    local mods = Skills.mods(player, "seismic_fist")
    local angle = math.atan2(aimY - player.y, aimX - player.x)
    local range = SEISMIC_RANGE * mods.area
    hitEnemies(getDamage(C.DAMAGE.seismic_fist) * mods.damage, angle, SEISMIC_ARC, range, function(e)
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

-- Final Smash is thrown by holding left click with the meter full. It plays in two
-- parts: a wind-up ("charge"), where the Brawler is rooted and can't be hurt, then
-- the punch and its explosion ("blast"). The aim follows the cursor until the punch
-- is thrown, and letting go before then calls it off with the meter kept.
local function ready()
    return player.class.id == "brawler" and player.smashCharge >= 1
        and player.hp > 0 and not Levels.frozen(player.status)
end

local function windUp()
    if not ready() then return end
    player.dashing = false
    punch = nil
    smash = { phase = "charge", x = player.x, y = player.y, angle = player.rotation, age = 0 }
    Sfx.play("charge")
end

-- Left click went down. Returns true if Final Smash takes the click; `tap` is then
-- called if it turns out to be a quick click after all.
function Brawler.press(tap)
    if smash or retry > 0 or not ready() then return false end
    holding = { age = 0, tap = tap }
    return true
end

local function updateHold(dt)
    if retry > 0 then retry = retry - dt end
    if not holding then return end
    if not Controls.down("fire") then
        local tap = holding.tap
        holding = nil
        tap()
        return
    end
    holding.age = holding.age + dt
    if holding.age >= C.SMASH_TAP_TIME then
        holding = nil
        windUp()
    end
end

-- True during the wind-up: no walking, dashing, attacking or skills
function Brawler.charging()
    return smash ~= nil and smash.phase == "charge"
end

-- True until the explosion has played out, so a cleared round waits for it
function Brawler.smashing()
    return smash ~= nil
end

local function random(from, to)
    return from + love.math.random() * (to - from)
end

-- The punch lands: everything but a boss in the cone dies
local function release()
    local radius, angle = C.SMASH_RADIUS, player.rotation     -- rotation follows the cursor
    -- backwards, since a kill removes the enemy
    player.smashCharge = 0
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
    Anim.attack(player)

    smash = { phase = "blast", x = player.x, y = player.y, angle = angle, age = 0, stop = C.SMASH_HITSTOP,
              bx = player.x + math.cos(angle) * C.SMASH_BLAST_DIST,
              by = player.y + math.sin(angle) * C.SMASH_BLAST_DIST,
              debris = {}, smoke = {}, cracks = {} }
    for i = 1, 34 do
        table.insert(smash.debris, { angle = random(0, 2 * math.pi), speed = random(80, 330),
            lift = random(30, 130), size = random(3, 9), hot = i % 3 == 0 })
    end
    for _ = 1, 16 do
        table.insert(smash.smoke, { angle = random(0, 2 * math.pi), out = random(10, 85), size = random(16, 34) })
    end
    for i = 1, 11 do        -- jagged splits in the ground
        local a = i * 2 * math.pi / 11 + random(-0.2, 0.2)
        local points, x, y = { smash.bx, smash.by }, smash.bx, smash.by
        for _ = 1, 4 do
            local turn, step = a + random(-0.55, 0.55), random(16, 30)
            x, y = x + math.cos(turn) * step, y + math.sin(turn) * step
            table.insert(points, x)
            table.insert(points, y)
        end
        table.insert(smash.cracks, points)
    end
    Sfx.play("smash")
end

-- True while the game should hold still on the moment of impact. Call once a frame.
function Brawler.holdFrame(dt)
    if not smash or smash.phase ~= "blast" or smash.stop <= 0 then return false end
    smash.stop = smash.stop - dt
    return true
end

-- How far to jolt the picture this frame
function Brawler.shake()
    if not smash then return 0, 0 end
    local strength
    if smash.phase == "charge" then strength = 3 * (smash.age / C.SMASH_CHARGE_TIME) ^ 2
    else strength = 16 * math.max(0, 1 - smash.age / 0.6) ^ 2 end
    local t = smash.age + (smash.stop or 0)
    return math.sin(t * 97) * strength, math.cos(t * 131) * strength
end

-- Under everyone: the world dimming, the aim, and the ground the explosion breaks
function Brawler.drawGround()
    if not smash then return end
    if smash.phase == "charge" then
        local p = smash.age / C.SMASH_CHARGE_TIME
        love.graphics.setColor(0, 0, 0.05, 0.6 * math.min(1, p * 2))
        local left, top = World.camera()
        love.graphics.rectangle("fill", left - 40, top - 40, screenWidth + 80, screenHeight + 80)
        -- the cone it will hit, filling as the punch builds
        local from, to = player.rotation - C.SMASH_ARC / 2, player.rotation + C.SMASH_ARC / 2
        love.graphics.setColor(0.4, 0.75, 1, 0.14)
        love.graphics.arc("fill", player.x, player.y, C.SMASH_RADIUS, from, to)
        love.graphics.setColor(0.4, 0.75, 1, 0.32)
        love.graphics.arc("fill", player.x, player.y, C.SMASH_RADIUS * p, from, to)
        love.graphics.setColor(0.8, 0.95, 1, 0.5)
        love.graphics.arc("line", player.x, player.y, C.SMASH_RADIUS, from, to)
        -- the floor splitting under the Brawler's feet
        love.graphics.setColor(0.5, 0.85, 1, 0.8 * p)
        love.graphics.setLineWidth(2)
        for i = 0, 7 do
            local a = i * math.pi / 4 + 0.4
            local mx, my = player.x + math.cos(a) * 24 * p, player.y + 18 + math.sin(a) * 11 * p
            love.graphics.line(player.x, player.y + 18, mx, my,
                player.x + math.cos(a + 0.35) * 48 * p, player.y + 18 + math.sin(a + 0.35) * 22 * p)
        end
        love.graphics.setLineWidth(1)
    else
        local fade = math.min(1, (C.SMASH_SHOW_TIME - smash.age) / 0.5)
        love.graphics.setColor(0.07, 0.05, 0.04, 0.65 * fade)       -- scorched crater
        love.graphics.ellipse("fill", smash.bx, smash.by, 84, 62)
        love.graphics.setColor(0, 0, 0, 0.8 * fade)
        love.graphics.setLineWidth(4)
        for _, points in ipairs(smash.cracks) do love.graphics.line(points) end
        love.graphics.setColor(1, 0.55, 0.15, fade * math.max(0, 1 - smash.age))   -- still glowing
        love.graphics.setLineWidth(1.5)
        for _, points in ipairs(smash.cracks) do love.graphics.line(points) end
        love.graphics.setLineWidth(1)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Energy drawn into the raised fist
local function drawCharge()
    local p = smash.age / C.SMASH_CHARGE_TIME
    local a = player.rotation
    local fx, fy = player.x - math.cos(a) * 14, player.y - math.sin(a) * 14 - 4

    for i = 0, 2 do         -- rings closing in
        local run = (smash.age * 2.6 + i / 3) % 1
        love.graphics.setColor(0.45, 0.8, 1, run * 0.9)
        love.graphics.setLineWidth(2 + run * 3)
        love.graphics.circle("line", player.x, player.y, 22 + 80 * (1 - run))
    end
    for i = 1, 26 do        -- motes streaming to the fist
        local run = (smash.age * (1.6 + i % 3 * 0.5) + i * 0.618) % 1
        local from = i * 2.4
        local far = 130 * (1 - run)
        local x, y = fx + math.cos(from) * far, fy + math.sin(from) * far
        love.graphics.setColor(0.7, 0.92, 1, run)
        love.graphics.setLineWidth(2.5)
        love.graphics.line(x, y, x - math.cos(from) * 14 * run, y - math.sin(from) * 14 * run)
    end
    love.graphics.setColor(1, 0.95, 0.6, 0.9 * p)       -- lightning crawling over the Brawler
    love.graphics.setLineWidth(2)
    for bolt = 1, 3 do
        local turn = math.floor(smash.age * 18) * 2.3 + bolt * 2.1
        local points = { fx, fy }
        for step = 1, 3 do
            local jag = turn + math.sin(turn * step * 5) * 1.1
            table.insert(points, fx + math.cos(jag) * step * 13)
            table.insert(points, fy + math.sin(jag) * step * 13)
        end
        love.graphics.line(points)
    end
    love.graphics.setLineWidth(1)

    local pulse = 1 + 0.15 * math.sin(smash.age * 45)       -- the orb on the fist
    local size = (5 + 17 * p) * pulse
    love.graphics.setColor(0.25, 0.6, 1, 0.45)
    love.graphics.circle("fill", fx, fy, size * 1.7)
    love.graphics.setColor(0.55, 0.85, 1, 0.8)
    love.graphics.circle("fill", fx, fy, size)
    love.graphics.setColor(1, 1, 1, 0.95)
    love.graphics.circle("fill", fx, fy, size * 0.5)
end

-- Over everyone: the charge, or the punch's trail and the explosion
function Brawler.drawSmash()
    if not smash then return end
    if smash.phase == "charge" then
        drawCharge()
        love.graphics.setColor(1, 1, 1, 1)
        return
    end
    local age = smash.age

    local streak = math.max(0, 1 - age / 0.3)       -- the punch, from fist to impact
    if streak > 0 then
        local nx, ny = -math.sin(smash.angle), math.cos(smash.angle)
        for layer, tint in ipairs({ { 0.35, 0.7, 1 }, { 0.75, 0.92, 1 }, { 1, 1, 1 } }) do
            local half = (44 - layer * 12) * streak
            love.graphics.setColor(tint[1], tint[2], tint[3], streak)
            love.graphics.polygon("fill", smash.x, smash.y,
                smash.bx + nx * half, smash.by + ny * half, smash.bx - nx * half, smash.by - ny * half)
        end
    end

    local grow = 1 - (1 - math.min(1, age / 0.28)) ^ 3

    local smoke = math.min(1, age / 0.35) * math.max(0, 1 - (age - 0.35) / 1.0)
    for _, puff in ipairs(smash.smoke) do
        local out = puff.out * (0.5 + grow * 0.5 + age * 0.35)
        love.graphics.setColor(0.2, 0.17, 0.17, 0.55 * smoke)
        love.graphics.circle("fill", smash.bx + math.cos(puff.angle) * out,
            smash.by + math.sin(puff.angle) * out - age * 38, puff.size * (0.7 + age * 0.6))
    end

    local burn = math.max(0, 1 - age / 0.6)         -- the fireball: red outside, white at the heart
    if burn > 0 then
        local layers = { { 92, 0.85, 0.15, 0.05 }, { 70, 1, 0.45, 0.05 }, { 48, 1, 0.8, 0.15 }, { 26, 1, 1, 0.85 } }
        for n, layer in ipairs(layers) do
            love.graphics.setColor(layer[2], layer[3], layer[4], math.min(1, burn * 1.6))
            love.graphics.circle("fill", smash.bx, smash.by, layer[1] * grow * (0.7 + 0.3 * burn))
            for lick = 1, 7 do      -- ragged edges
                local a = lick * 0.898 + n * 0.7 + age * (n % 2 == 0 and 3 or -3)
                love.graphics.circle("fill", smash.bx + math.cos(a) * layer[1] * 0.82 * grow,
                    smash.by + math.sin(a) * layer[1] * 0.82 * grow, layer[1] * 0.3 * grow * burn)
            end
        end
    end

    for ring = 0, 2 do      -- shockwaves
        local t = (age - ring * 0.09) / 0.55
        if t > 0 and t < 1 then
            love.graphics.setColor(1, 0.95 - ring * 0.2, 0.8 - ring * 0.3, 1 - t)
            love.graphics.setLineWidth((1 - t) * (14 - ring * 3) + 1)
            love.graphics.circle("line", smash.bx, smash.by, 20 + (200 - ring * 35) * (1 - (1 - t) ^ 2))
        end
    end
    love.graphics.setLineWidth(1)

    for _, d in ipairs(smash.debris) do       -- rubble thrown up and falling back
        local t = math.min(1, age / 0.9)
        local out = d.speed * (1 - (1 - t) ^ 2) * 0.65
        local x = smash.bx + math.cos(d.angle) * out
        local y = smash.by + math.sin(d.angle) * out - d.lift * 4 * t * (1 - t)
        local fade = math.min(1, (C.SMASH_SHOW_TIME - age) / 0.5)
        if d.hot then love.graphics.setColor(1, 0.75 - t * 0.4, 0.15, fade)
        else love.graphics.setColor(0.28, 0.23, 0.2, fade) end
        love.graphics.rectangle("fill", x - d.size / 2, y - d.size / 2, d.size, d.size)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- The flash and the words, over the whole screen
function Brawler.drawShout(font)
    if not smash then return end
    local text, size, alpha, tint
    if smash.phase == "charge" then
        local p = smash.age / C.SMASH_CHARGE_TIME
        text, size, alpha, tint = "FINAL...", 1.1 + 0.3 * p, math.min(1, p * 3), { 0.65, 0.88, 1 }
    else
        local flash = math.max(0, 1 - smash.age / 0.22)
        love.graphics.setColor(1, 1, 1, 0.65 * flash)
        love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)
        text, tint = "SMASH!", { 1, 0.85, 0.2 }
        size = 1.8 + 1.4 * math.max(0, 1 - smash.age / 0.14)     -- slams down into place
        alpha = math.min(1, (C.SMASH_SHOW_TIME - smash.age) / 0.4)
    end
    love.graphics.setFont(font)
    love.graphics.push()
    love.graphics.translate(screenWidth / 2, 190)
    love.graphics.scale(size, size)
    local h = font:getHeight() / 2
    love.graphics.setColor(0, 0, 0, alpha)
    for _, o in ipairs({ { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 }, { 3, 3 } }) do
        love.graphics.printf(text, -200 + o[1], -h + o[2], 400, "center")
    end
    love.graphics.setColor(tint[1], tint[2], tint[3], alpha)
    love.graphics.printf(text, -200, -h, 400, "center")
    love.graphics.pop()
    love.graphics.setColor(1, 1, 1, 1)
end

-- The meter, `y` pixels from the top
function Brawler.drawMeter(y)
    if player.class.id ~= "brawler" then return end
    local w, h = 240, 14
    local x = (screenWidth - w) / 2
    local full = player.smashCharge >= 1
    local alpha = full and 0.7 + 0.3 * math.sin(love.timer.getTime() * 8) or 1
    local text = full and "Final Smash ready - hold left click"
        or "Final Smash " .. math.floor(player.smashCharge * 100) .. "%"
    local fill, tint = player.smashCharge, { 0.25, 0.7, 1 }
    if Brawler.charging() then      -- the bar fills again, in gold, as the punch winds up
        fill, tint, alpha = math.min(1, smash.age / C.SMASH_CHARGE_TIME), { 0.95, 0.7, 0.1 }, 1
        text = "Keep holding..."
    end

    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", x, y, w, h, 4, 4)
    love.graphics.setColor(tint[1], tint[2], tint[3], alpha)
    love.graphics.rectangle("fill", x, y, w * fill, h, 4, 4)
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
    hitEnemies(getDamage(C.DAMAGE.reactive_plating) * mods.damage, 0, 2 * math.pi, radius)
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
    updateHold(dt)
    if smash then
        smash.age = smash.age + dt
        if smash.phase == "charge" then
            -- only a frame or two ahead, so letting go ends the protection at once
            player.invulnTimer = math.max(player.invulnTimer, 0.1)
            if not Controls.down("fire") then
                smash = nil
                retry = C.SMASH_RETRY_TIME
            elseif smash.age >= C.SMASH_CHARGE_TIME then
                release()
            end
        elseif smash.age >= C.SMASH_SHOW_TIME then
            smash = nil
        end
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
    if player.class.id ~= "brawler" then return end
    -- Final Smash: the fist drawn back and swelling, then thrown huge
    local charging = Brawler.charging()
    if charging or (smash and smash.age < 0.4) then
        local px = Anim.armRest(image, "right")
        if not px then return end
        local _, face = Anim.pose(player)
        local cx, cy = math.cos(smash.angle) * face, math.sin(smash.angle)
        if charging then
            local p = smash.age / C.SMASH_CHARGE_TIME
            cx, cy = math.cos(player.rotation) * face, math.sin(player.rotation)
            return { side = "right", dx = -cx * 7 * p, dy = -cy * 7 * p - 3 * p, grow = 1 + 1.3 * p }
        end
        local back = math.min(1, (0.4 - smash.age) / 0.15)
        return { side = "right", dx = cx * 20 * back, dy = cy * 20 * back, grow = 1 + 2 * back }
    end
    if not punch then return end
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

-- What is under way for one hero (see heroes.lua)
function Brawler.export()
    return { punch, smash, holding, retry, dashHits }
end

function Brawler.import(s)
    punch, smash, holding, retry, dashHits = s[1], s[2], s[3], s[4], s[5]
end

function Brawler.fresh()
    return { nil, nil, nil, 0, {} }
end

-- Overdrive (see stats.lua)
Stats.add("attackSpeed", "increased", function(p) return (p.overdriveTimer or 0) > 0 and OVERDRIVE_ATTACK_SPEED or 0 end)

Buffs.add(function(p)
    if (p.overdriveTimer or 0) <= 0 then return nil end
    return { { name = "Overdrive", icon = "chevrons", color = { 0.45, 0.8, 1 }, time = p.overdriveTimer,
               text = math.floor(OVERDRIVE_ATTACK_SPEED * 100 + 0.5) .. "% increased attack speed, and each punch that lands heals "
                   .. OVERDRIVE_HEAL .. "." } }
end)

return Brawler
