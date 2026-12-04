-- The Brawler's fists, dash and skills. Nothing here fires a projectile.
-- Uses the globals `player`, `enemies`, `enemyShots`, `blasts`, `screenWidth` and `screenHeight`
-- from main.lua.

local Knock = require 'knock'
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
local Effects = require 'effects'
local CharSheet = require 'charsheet'

local Brawler = {}

-- Left click punches: a tap is one punch, and holding it runs the combo
local PUNCH_TIME = 0.24             -- seconds between punches
local FIST_REACH = 39               -- from the player to the front of the outstretched glove
local PUNCH_REACH = 105             -- ...and to where the energy wave off it dies (to an enemy's edge)
local PUNCH_WIDTH = 16              -- either side of the arm's line
local WAVE_SPREAD = 8               -- the wave widens by this much on each side by its end
local FIST_OUT_FROM = 20            -- where the glove starts out from
local FIST_TIME = 0.05              -- the glove getting to full stretch
local WAVE_TIME = 0.1               -- ...then the wave running on to its end
local SHOULDER_SIDE = 5             -- how far to the punching side the arm's line runs
local COMBO = 5                     -- punches in a held combo: right, left, right, left, hook
-- each blow of the combo, in order: four punches, then the hook
local COMBO_DAMAGE = { C.DAMAGE.fists, C.DAMAGE.fists_2, C.DAMAGE.fists_3, C.DAMAGE.fists_4, C.DAMAGE.fists_hook }
local HAYMAKER_HEAL = 0.05          -- Haymaker: share of the hook's damage healed
local BREAKER_SHRED = 1             -- Armor Breaker: armor each punch before the hook takes off an enemy, for good
local BREAKER_ARMOR = 1             -- ...and gives you, as a stack of its own
local BREAKER_TIME = 5              -- seconds each stack lasts
local HOOK_ARC = math.rad(160)
local HOOK_REACH = 80
local HOOK_TIME = 0.1               -- the arm swinging across the arc
local KNOCKBACK = 14                -- pixels; tanks and bosses don't budge
local HOOK_KNOCKBACK = 120
local PUNCH_SHAKE, HOOK_SHAKE = 4.8, 12.96   -- the screen, when a blow connects
local SKILL_SHAKE = 14.4            -- ...or a skill does
local PUNCH_RECOIL, HOOK_RECOIL = 14, 36    -- pixels the Brawler is thrown back by a blow that connects
local SKILL_RECOIL = 36             -- ...or an aimed skill
local SMASH_RECOIL = 64             -- ...or Final Smash
-- The waits between punches, as shares of the time between punches
local CLICK_WAIT = 0.85             -- before a fresh click
local HOOK_WAIT = 1.2               -- before the hook, within a held combo
local AFTER_HOOK_WAIT = 1.5         -- after it, before the next punch of any kind
local PUNCH_SHOW_TIME = 0.24        -- how long a punch and its wave are drawn
local HOOK_SHOW_TIME = 0.22
local POSE_TIME, HOOK_POSE_TIME = 0.17, 0.3    -- how long the sheet holds the blow's frames
local WINDUP_SHOW, HOOK_WINDUP_SHOW = 0.07, 0.12    -- ...and is drawn winding up before it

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
local punches = {}                  -- punches still out: their waves can overlap the next
local smash = nil                   -- the Final Smash being charged or shown (see below)
local retry = 0                     -- seconds until a cancelled Final Smash can be tried again
local dashHits = {}                 -- enemies already struck by the current dash

function Brawler.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
    CharSheet.pose("fists", Brawler.sheetPose)
end

-- Clears anything still going when a round starts
function Brawler.reset()
    punches = {}
    smash = nil
    retry = 0
    dashHits = {}
    player.overdriveTimer = 0
    player.punchCount = 0           -- the combo starts over
    player.punchIdle = PUNCH_TIME   -- ready to punch at once
    player.punchHeld = false
    player.punchQueued = false
    player.platingTimer = 0
    player.platingPending = false
    player.breakerStacks = {}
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

-- Throws the Brawler back, away from the way they struck
local function recoil(angle, distance)
    Knock.shove(player, player.x + math.cos(angle), player.y + math.sin(angle), distance)
end

-- Damages every enemy in the area, running `each` on it first. Returns how many.
local function hitEnemies(damage, angle, arc, reach, each)
    local ahead = arc >= 2 * math.pi and 0 or reach / 2
    World.cut(player.x + math.cos(angle) * ahead, player.y + math.sin(angle) * ahead, reach - ahead)
    local hits = 0
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if inArc(e, angle, arc, reach) and World.sameHeight(player, e) then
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

-- Whether the hero fights with their fists, which attack with left click
function Brawler.equipped()
    return player.weapon == "fists"
end

-- The punch that comes next, 1 to COMBO: a fresh click starts the combo, and only
-- holding the button on through each punch carries on to the next
local function nextStep()
    return player.punchHeld and player.punchCount % COMBO + 1 or 1
end

-- Seconds after the last punch before `step` can come
local function waitFor(step)
    local share = 1
    if not player.punchHeld then share = CLICK_WAIT
    elseif step == COMBO then share = HOOK_WAIT
    elseif step == 1 and player.punchCount == COMBO then share = AFTER_HOOK_WAIT end
    return Brawler.attackInterval() * share
end

-- The side of the aim a blow comes from on screen, 1 clockwise of it or -1: the combo
-- goes right, left, right, left, right, and the sheet's mirrored art swaps the hands
local function sideOf(step, angle)
    local _, mirror = CharSheet.facing(angle)
    return (step % 2 == 1 and 1 or -1) * mirror
end

-- How far out a straight punch has got: the glove first, then the wave off it
local function front(p)
    if p.age < FIST_TIME then
        return FIST_OUT_FROM + (p.fist - FIST_OUT_FROM) * p.age / FIST_TIME
    end
    return p.fist + (p.reach - p.fist) * math.min(1, (p.age - FIST_TIME) / WAVE_TIME)
end

-- Has the blow got to this enemy? The area follows the arm: out along it for a punch
-- (then on with the wave), round the arc with it for the hook.
local function touches(p, e)
    local dx, dy = e.x - player.x, e.y - player.y
    local c, s = math.cos(p.angle), math.sin(p.angle)
    if p.hook then
        local d = math.sqrt(dx * dx + dy * dy)
        if d >= p.reach + e.radius then return false end
        if d <= e.radius + player.radius then return true end
        -- the angle toward the side the arm starts from
        local from = ((math.atan2(dy, dx) - p.angle + math.pi) % (2 * math.pi) - math.pi) * p.side
        local size = math.asin(math.min(1, e.radius / d))
        local swept = math.min(1, p.age / HOOK_TIME)
        return from - size <= HOOK_ARC / 2 and from + size >= HOOK_ARC / 2 - HOOK_ARC * swept
    end
    local x = dx + s * SHOULDER_SIDE * p.side       -- from where the arm's line starts
    local y = dy - c * SHOULDER_SIDE * p.side
    local along = x * c + y * s
    local near = math.max(0, math.min(front(p), along))
    local width = PUNCH_WIDTH * p.wide
        + WAVE_SPREAD * math.max(0, math.min(1, (near - p.fist) / (p.reach - p.fist)))
    return (x - c * near)^2 + (y - s * near)^2 <= (width + e.radius)^2
end

-- Lands the blow on whatever it has newly got to, each enemy once
local function strike(p)
    local landed = false
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e and not p.struck[e] and touches(p, e) and World.sameHeight(player, e) then
            p.struck[e] = true
            landed = true
            if p.hook then
                p.bursts = p.bursts + 1
                if p.bursts <= 6 then
                    Effects.blast(e.x, e.y, e.radius, math.atan2(e.y - player.y, e.x - player.x))
                end
            end
            if e.kind ~= "tank" and e.kind ~= "boss" and e.kind ~= "worm" then
                Knock.shove(e, player.x, player.y, p.push)
            end
            -- Armor Breaker: the punches before the hook strip an enemy's armor and plate you with it
            if p.breaker then
                e.armor = math.max(0, (e.armor or 0) - BREAKER_SHRED)
                table.insert(player.breakerStacks, BREAKER_TIME)
            end
            local dealt = damageEnemy(i, p.damage, "physical")
            -- Haymaker: the hook heals for a share of what it took off
            if p.haymaker and player.hp > 0 then
                Stats.heal(player, dealt * HAYMAKER_HEAL)
            end
        end
    end
    if landed and not p.connected then      -- once for each blow
        p.connected = true
        Effects.hitShake(p.hook and HOOK_SHAKE or PUNCH_SHAKE)
        recoil(p.angle, p.hook and HOOK_RECOIL or PUNCH_RECOIL)
        if player.overdriveTimer > 0 then
            Stats.heal(player, OVERDRIVE_HEAL)
        end
    end
end

-- A punch toward `angle`: the combo's `step`, 1 to COMBO
function Brawler.punch(angle, step)
    player.punchCount = step
    player.punchIdle = 0
    local hook = step == COMBO

    -- Hydraulic Arms: increased area for punches, added to every other increase
    local hydraulic = Skills.on(player, "hydraulic_arms") and Skills.find(player, "hydraulic_arms")
    local mods = Skills.mods(player, "basic", hydraulic
        and { area = HYDRAULIC_AREA } or nil)
    local area = mods.area
    local push = hook and HOOK_KNOCKBACK or KNOCKBACK
    if hydraulic then push = push * HYDRAULIC_KNOCKBACK end

    local p = {
        angle = angle, step = step, hook = hook, age = 0, struck = {}, bursts = 0, push = push,
        side = sideOf(step, angle),
        haymaker = hook and Skills.on(player, "haymaker"),
        breaker = not hook and Skills.on(player, "armor_breaker"),
        damage = getDamage(hook and Skills.on(player, "haymaker") and C.DAMAGE.haymaker or COMBO_DAMAGE[step])
            * mods.damage,
        reach = (hook and HOOK_REACH or PUNCH_REACH) * area,
        fist = FIST_REACH,      -- the arm is only so long; area stretches the wave
        wide = math.max(1, mods.area),
    }
    p.fist = math.min(p.fist, p.reach - 1)
    table.insert(punches, p)
    -- cuts the vines where it reaches: all round for the hook, out ahead for a punch
    local ahead = hook and 0 or p.reach / 2
    World.cut(player.x + math.cos(angle) * ahead, player.y + math.sin(angle) * ahead, p.reach - ahead)
    if hook then World.crush(player.x, player.y, p.reach) end     -- the hook shatters thorns
    Sfx.play("swing", hook and 0.8 or 1.35)
    strike(p)

    if hook and Skills.on(player, "shockwave_combo") then
        local wave = Skills.mods(player, "shockwave_combo")
        local radius = SHOCKWAVE_RADIUS * wave.area
        if hitEnemies(getDamage(C.DAMAGE.shockwave_combo) * wave.damage, 0, 2 * math.pi, radius) > 0 then
            Effects.hitShake(SKILL_SHAKE)
        end
        showBlast(radius, { 0.55, 0.8, 1 })
    end
end

-- A left click: punches as soon as the last punch allows, even if let go before then
function Brawler.queue()
    if Brawler.equipped() then player.punchQueued = true end
end

-- The basic attack, each step of the fight: `held` is whether left click is down, and
-- nothing is thrown while `blocked` (rooted). Returns true when it punches.
function Brawler.attack(held, angle, blocked)
    if not held then player.punchHeld = false end   -- let go: the combo starts over
    if not (held or player.punchQueued) or blocked or Brawler.charging()
        or Levels.frozen(player.status) then
        return false
    end
    local step = nextStep()
    if player.punchIdle < waitFor(step) then return false end
    player.punchQueued = false
    Brawler.punch(angle, step)
    player.punchHeld = held
    return true
end

-- The frame and facing for the sheet: Final Smash, the punch being thrown, the wind-up
-- just before the next, or standing and walking
function Brawler.sheetPose()
    if Brawler.charging() then return "punch1a", player.rotation end
    if smash and smash.age < 0.4 then return "punch1c", smash.angle end
    local p = punches[#punches]
    if p and p.age < (p.hook and HOOK_POSE_TIME or POSE_TIME) then
        if p.hook then
            return p.age < 0.035 and "hook3b" or p.age < 0.09 and "hook3c" or "hook3d", p.angle
        end
        local hand = p.step % 2 == 1 and 1 or 2
        return "punch" .. hand .. (p.age < 0.1 and "c" or "d"), p.angle
    end
    -- winding up for the next punch of a held combo
    if not player.punchHeld or Levels.frozen(player.status) then return nil end
    local step = nextStep()
    local wait = waitFor(step)
    local left = wait - player.punchIdle
    local lead = math.min(step == COMBO and HOOK_WINDUP_SHOW or WINDUP_SHOW, wait * 0.4)
    if left < lead and left > -0.05 then
        if step == COMBO then return "hook3a" end
        return "punch" .. (step % 2 == 1 and 1 or 2) .. "a"
    end
    return nil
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
            if not next(dashHits) then Effects.hitShake(PUNCH_SHAKE) end      -- once a dash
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
    if hitEnemies(getDamage(C.DAMAGE.piston_lunge) * mods.damage, 0, 2 * math.pi, radius) > 0 then
        Effects.hitShake(SKILL_SHAKE)
        if dist > 1 then recoil(math.atan2(dy, dx), SKILL_RECOIL) end
    end
    showBlast(radius, { 1, 0.45, 0.3 })
    Sfx.play("explosion")
end

function Brawler.castSeismicFist(aimX, aimY)
    local mods = Skills.mods(player, "seismic_fist")
    local angle = math.atan2(aimY - player.y, aimX - player.x)
    local range = SEISMIC_RANGE * mods.area
    local hits = hitEnemies(getDamage(C.DAMAGE.seismic_fist) * mods.damage, angle, SEISMIC_ARC, range, function(e)
        e.slowTimer = SEISMIC_SLOW_DURATION
        e.slowMult = SEISMIC_SLOW_MULT
    end)
    if hits > 0 then
        Effects.hitShake(SKILL_SHAKE)
        recoil(angle, SKILL_RECOIL)
    end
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

-- Final Smash is thrown by holding Shift with the meter full. It plays in two parts: a
-- wind-up ("charge"), where the Brawler is rooted and can't be hurt, then the punch and
-- its explosion ("blast"). The aim follows the cursor until the punch is thrown, and
-- letting go before then calls it off with the meter kept.
local function ready()
    return player.class.id == "brawler" and player.smashCharge >= 1
        and player.hp > 0 and not Levels.frozen(player.status)
end

-- Shift went down: starts the wind-up, if the meter is full
function Brawler.press()
    if smash or retry > 0 or not ready() then return end
    player.dashing = false
    punches = {}
    smash = { phase = "charge", x = player.x, y = player.y, angle = player.rotation, age = 0 }
    Sfx.play("charge")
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
    local hits = 0
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if inArc(e, angle, C.SMASH_ARC, radius) then
            local damage = e.kind == "boss" and e.maxHp * C.SMASH_BOSS_PCT or e.enemy_hp
            damageEnemy(i, damage, "physical", true)    -- exactly this much
            hits = hits + 1
        end
    end
    for i = #enemyShots, 1, -1 do
        local shot = enemyShots[i]
        if inArc({ x = shot.x, y = shot.y, radius = C.ENEMY_SHOT_RADIUS }, angle, C.SMASH_ARC, radius) then table.remove(enemyShots, i) end
    end
    World.crush(player.x + math.cos(angle) * radius / 2, player.y + math.sin(angle) * radius / 2, radius / 2)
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
    if hits > 0 then recoil(angle, SMASH_RECOIL) end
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
    if smash.phase == "charge" then strength = 6 * (smash.age / C.SMASH_CHARGE_TIME) ^ 2
    else strength = 38.4 * math.max(0, 1 - smash.age / 0.6) ^ 2 end
    return Effects.sway(smash.age + (smash.stop or 0), strength)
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
    local text = full and "Final Smash ready - hold Shift"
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
    if hitEnemies(getDamage(C.DAMAGE.reactive_plating) * mods.damage, 0, 2 * math.pi, radius) > 0 then
        Effects.hitShake(SKILL_SHAKE)
    end
    showBlast(radius, { 1, 0.85, 0.3 })
end

function Brawler.update(dt)
    if player.platingPending then
        player.platingPending = false
        plateBurst()
    end
    if player.platingTimer > 0 then player.platingTimer = player.platingTimer - dt end
    -- Armor Breaker: each stack runs out on its own
    for i = #player.breakerStacks, 1, -1 do
        player.breakerStacks[i] = player.breakerStacks[i] - dt
        if player.breakerStacks[i] <= 0 then table.remove(player.breakerStacks, i) end
    end
    -- a freeze holds Overdrive where it is
    if player.overdriveTimer > 0 and not Levels.frozen(player.status) then
        player.overdriveTimer = player.overdriveTimer - dt
    end
    if retry > 0 then retry = retry - dt end
    player.punchIdle = player.punchIdle + dt
    if smash then
        smash.age = smash.age + dt
        if smash.phase == "charge" then
            -- only a frame or two ahead, so letting go ends the protection at once
            player.invulnTimer = math.max(player.invulnTimer, 0.1)
            if not Controls.down("shift") then
                smash = nil
                retry = C.SMASH_RETRY_TIME
            elseif smash.age >= C.SMASH_CHARGE_TIME then
                release()
            end
        elseif smash.age >= C.SMASH_SHOW_TIME then
            smash = nil
        end
    end
    for i = #punches, 1, -1 do
        local p = punches[i]
        p.age = p.age + dt
        -- the blow only lasts as long as the arm and its wave are travelling
        if p.age - dt < (p.hook and HOOK_TIME or FIST_TIME + WAVE_TIME) then strike(p) end
        if p.age >= (p.hook and HOOK_SHOW_TIME or PUNCH_SHOW_TIME) then table.remove(punches, i) end
    end
end

local WAVE_COLORS = {       -- by skin: the fire off a punch, from its edge to near its heart
    original  = { { 0.08, 0.25, 0.85 }, { 0.15, 0.65, 1 },    { 0.65, 0.95, 1 } },
    endoskeleton = { { 0.6, 0.02, 0.02 }, { 1, 0.3, 0.08 },   { 1, 0.82, 0.35 } },
    boxer     = { { 0.04, 0.4, 0.12 },  { 0.2, 0.85, 0.3 },   { 0.8, 1, 0.55 } },
    luchador  = { { 0.85, 0.22, 0.02 }, { 1, 0.62, 0.05 },    { 1, 0.93, 0.45 } },
}
-- Fire in the shape of a curved blade, drawn pixel by pixel from drifting noise so that
-- no edge of it is straight. The quad it is drawn on has x pointing ahead (for a straight
-- punch) with the blade's leading edge at 0; for the hook, it is centred on the Brawler.
local FLAME_SHADER = [[
    extern vec2 corner;     // of the quad, in pixels
    extern vec2 span;
    extern number time;
    extern number seed;
    extern number around;   // 0: a punch's front. 1: the hook's, curving round the Brawler
    extern number radius;   // of the curve
    extern number half_;    // a punch: half its width. The hook: how far round it trails
    extern number depth;    // how deep it burns in the middle
    extern number tongue;   // ...and how much farther its flames lick back
    extern vec3 outer;
    extern vec3 middle;
    extern vec3 inner;

    number hash(vec2 p) {
        p = fract(p * vec2(0.3183099, 0.3678794));
        p += dot(p, p.yx + 19.19);
        return fract((p.x + p.y) * p.x * 43.0);
    }
    number noise(vec2 p) {
        vec2 i = floor(p), f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
                   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
    }
    number rough(vec2 p) {
        return 0.57 * noise(p) + 0.29 * noise(p * 2.1 + 7.3) + 0.14 * noise(p * 4.3 + 2.9);
    }

    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 at = corner + uv * span;
        at = (floor(at / 2.0) + 0.5) * 2.0;     // in blocks, like the rest of the art
        // u runs along the blade from -1 to 1, v back from its leading edge
        number u, v, along;
        if (around < 0.5) {
            u = at.y / half_;
            number a = asin(clamp(at.y / radius, -1.0, 1.0));
            v = -radius * (1.0 - cos(a)) - at.x;
            along = at.y;
        } else {
            number a = atan(at.y, at.x);
            u = a / half_ * 2.0 - 1.0;
            v = radius - length(at);
            along = a * radius;
        }
        // the flames drift back off the edge, and the whole shape boils
        vec2 flow = vec2(along * 0.11 + seed * 3.7, v * 0.07 - time * 7.0);
        number big = rough(flow);
        number fine = rough(flow * 2.3 + vec2(time * 2.0, -time * 5.0));
        u += (fine - 0.5) * 0.34;
        v += (big - 0.5) * 11.0 + (fine - 0.5) * 5.0;

        number body = max(0.0, 1.0 - u * u);
        number reach = pow(body, 0.7) * (depth + tongue * smoothstep(0.3, 0.8, big) * 1.8) + 0.001;
        number front = smoothstep(-5.0, 2.0, v);
        number back = 1.0 - clamp(v / reach, 0.0, 1.0);
        number heat = front * back * smoothstep(0.0, 0.35, body) * (0.55 + 0.9 * fine)
                    * (0.6 + 0.6 * body) * 1.15;

        vec3 flame = mix(outer, middle, smoothstep(0.2, 0.48, heat));
        flame = mix(flame, inner, smoothstep(0.55, 0.82, heat));
        flame = mix(flame, vec3(1.0, 1.0, 0.96), smoothstep(0.92, 1.18, heat));
        return vec4(flame, smoothstep(0.02, 0.3, heat) * color.a);
    }
]]
local flameShader, blank

-- Draws a flame on the quad from (left, top), `width` by `height`, about (x, y) turned to
-- `angle` and flipped across it if `flip` is -1
local function flame(x, y, angle, flip, left, top, width, height, shape, colors, fade)
    if not flameShader then
        flameShader = love.graphics.newShader(FLAME_SHADER)
        local pixel = love.image.newImageData(1, 1)
        pixel:setPixel(0, 0, 1, 1, 1, 1)
        blank = love.graphics.newImage(pixel)
    end
    flameShader:send("corner", { left, top })
    flameShader:send("span", { width, height })
    flameShader:send("time", love.timer.getTime() % 100)
    for name, value in pairs(shape) do flameShader:send(name, value) end
    flameShader:send("outer", colors[1])
    flameShader:send("middle", colors[2])
    flameShader:send("inner", colors[3])

    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.rotate(angle)
    love.graphics.scale(1, flip)
    love.graphics.setShader(flameShader)
    love.graphics.setColor(1, 1, 1, fade)
    love.graphics.draw(blank, left, top, 0, width, height)
    love.graphics.setShader()
    love.graphics.pop()
end

-- A few sparks drifting off a flame. `place(i, run)` says where the `i`th is.
local function embers(place, colors, fade, seed)
    local t = love.timer.getTime()
    for i = 1, 10 do
        local run = (t * 3.2 + i * 0.618 + seed) % 1
        local x, y = place(i, run)
        local color = colors[2 + i % 2]
        love.graphics.setColor(color[1], color[2], color[3], (1 - run) * fade)
        love.graphics.circle("fill", x, y, (i % 3 == 0 and 2.6 or 1.7) * (1 - run * 0.5), 8)
    end
end

-- The energy wave thrown off the end of a punch: a curved front of fire running out
-- from the glove, as wide as it hits
local function drawWave(p, colors)
    if p.age < FIST_TIME * 0.6 then return end
    local c, s = math.cos(p.angle), math.sin(p.angle)
    local ox, oy = player.x - s * SHOULDER_SIDE * p.side, player.y + c * SHOULDER_SIDE * p.side
    local at = front(p)
    -- whole until it gets there, then burning out
    local fade = math.max(0, math.min(1, (PUNCH_SHOW_TIME - p.age) / (PUNCH_SHOW_TIME - FIST_TIME - WAVE_TIME * 0.8)))
    local grown = math.max(0, math.min(1, (at - p.fist) / (p.reach - p.fist)))
    local half = PUNCH_WIDTH * p.wide + WAVE_SPREAD * grown
    local radius = half * 1.15
    local tail = math.max(6, math.min(24, at - p.fist))
    local back, side = radius + tail * 2 + 20, half * 1.35
    flame(ox + c * at, oy + s * at, p.angle, 1, -back, -side, back + 8, side * 2,
        { seed = p.step, around = 0, radius = radius, half_ = half * 1.15, depth = 15, tongue = tail }, colors, fade)
    embers(function(i, run)
        local across = (love.math.noise(i * 3.3, p.step) - 0.5) * half * 2.4
        local along = at - 8 - run * (tail + 24)
        return ox + c * along - s * across, oy + s * along + c * across
    end, colors, fade, p.step)
end

-- The hook's swipe: fire dragged round behind the fist, curving along the edge of its reach
local function drawHookFire(p, colors)
    local swept = math.min(1, p.age / HOOK_TIME)
    local fade = math.min(1, (HOOK_SHOW_TIME - p.age) / 0.1)
    local head = p.angle + p.side * (HOOK_ARC / 2 - HOOK_ARC * swept)
    local trail = HOOK_ARC * swept
    if trail <= 0.05 then return end
    local radius = p.reach * 0.96
    local size = p.reach + 12
    -- turned so its front is at angle 0, trailing back toward where the swing began
    flame(player.x, player.y, head, p.side, -size, -size, size * 2, size * 2,
        { seed = 7, around = 1, radius = radius, half_ = trail * 1.05, depth = 24, tongue = 18 }, colors, fade)
    embers(function(i, run)
        local a = head + p.side * trail * love.math.noise(i * 3.3, 7) * 1.1
        local r = radius - run * 34
        return player.x + math.cos(a) * r, player.y + math.sin(a) * r
    end, colors, fade, 7)
end

function Brawler.draw()
    if player.overdriveTimer > 0 then
        local pulse = 0.5 + 0.5 * math.sin(love.timer.getTime() * 12)
        love.graphics.setColor(1, 0.3, 0.2, 0.5 + 0.4 * pulse)
        love.graphics.setLineWidth(3)
        love.graphics.circle("line", player.x, player.y, 24 + 2 * pulse)
        love.graphics.setLineWidth(1)
    end

    local skin = Skins.equipped("Brawler")
    local colors = skin and WAVE_COLORS[skin.id] or WAVE_COLORS.original
    for _, p in ipairs(punches) do
        if p.hook then drawHookFire(p, colors) else drawWave(p, colors) end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- What is under way for one hero (see heroes.lua)
function Brawler.export()
    return { punches, smash, retry, dashHits }
end

function Brawler.import(s)
    punches, smash, retry, dashHits = s[1], s[2], s[3], s[4]
end

function Brawler.fresh()
    return { {}, nil, 0, {} }
end

-- Armor Breaker: the armor its stacks give right now
function Brawler.armorBonus(p)
    p = p or player
    return #(p.breakerStacks or {}) * BREAKER_ARMOR
end

Buffs.add(function(p)
    local stacks = p.breakerStacks or {}
    if #stacks == 0 then return nil end
    local longest = 0
    for _, t in ipairs(stacks) do longest = math.max(longest, t) end
    return { { name = "Armor Breaker", icon = "shield", color = { 0.75, 0.75, 0.8 }, time = longest,
               text = "+" .. Brawler.armorBonus(p) .. " armor, from " .. #stacks .. " stacks that each last "
                   .. BREAKER_TIME .. " s." } }
end)

-- Overdrive (see stats.lua)
Stats.add("attackSpeed", "increased", function(p) return (p.overdriveTimer or 0) > 0 and OVERDRIVE_ATTACK_SPEED or 0 end)

Buffs.add(function(p)
    if (p.overdriveTimer or 0) <= 0 then return nil end
    return { { name = "Overdrive", icon = "chevrons", color = { 0.45, 0.8, 1 }, time = p.overdriveTimer,
               text = math.floor(OVERDRIVE_ATTACK_SPEED * 100 + 0.5) .. "% increased attack speed, and each punch that lands heals "
                   .. OVERDRIVE_HEAL .. "." } }
end)

return Brawler
