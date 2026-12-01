-- The Warrior's sword and skills. Nothing here fires a projectile.
-- Uses the globals `player`, `enemies`, `enemyShots` and `blasts` from main.lua.

local Effects = require 'effects'
local Knock = require 'knock'
local Skills = require 'skills'
local Stats = require 'stats'
local Buffs = require 'buffs'
local Levels = require 'levels'
local Sfx = require 'sfx'
local World = require 'world'
local C = require 'constants'
local Skins = require 'skins'
local Desert = require 'desert'
local Anim = require 'anim'
local CharSheet = require 'charsheet'

local Warrior = {}

-- Left click swings: a tap is one slice, and holding it runs the combo
local SWING_TIME = 0.7              -- seconds between swings
local SWING_REACH = 80              -- from the player to an enemy's edge (pixels)
local SWING_ARC = math.rad(120)
local KNOCKBACK = 100               -- pixels; tanks and bosses don't budge
local SWING_SHAKE, HEAVY_SHAKE = 4.8, 12.96-- the screen, when a swing connects
local SKILL_SHAKE = 14.4                   -- ...or a skill does (a Whirlwind hit counts as a swing)
local RECOIL, HEAVY_RECOIL = 24, 48     -- pixels the Warrior is thrown back by a swing that connects
local SWING_SHOW_TIME = 0.22        -- how long a swing is drawn, and can deflect shots
local COMBO = 3                     -- swings in a held combo; the last is a heavy overhead slash
-- The waits between swings, as shares of the time between swings
local CLICK_WAIT = 0.4              -- before a fresh click: quicker than holding the button
-- ...and within a held combo:
local SECOND_WAIT = 0.65            -- before the second swing
local HEAVY_WAIT = 0.75             -- before the last
local AFTER_HEAVY_WAIT = 5 / 7      -- after the last, before the next swing of any kind (0.5 s)
local HEAVY_DAMAGE_MULT = 2         -- the heavy slash, against an ordinary swing
local HEAVY_ARC = math.rad(70)
local HEAVY_REACH_MULT = 1.2
local HEAVY_KNOCKBACK = 180
local HEAVY_SHOW_TIME = 0.2
local HEAVY_HOLD = 0.08             -- its pose stays this much longer, only for looks (no deflecting)
-- Whirling Backswing: the combo's last swing is a full circle instead of the heavy slash

local WHIRLWIND_TIME = 2
local WHIRLWIND_TICK = 0.25         -- seconds between hits while spinning
local WHIRLWIND_RADIUS = 75
local SLAM_RADIUS = 130
local SLAM_SLOW_MULT = 0.4          -- 60% slower
local SLAM_SLOW_DURATION = 3
local WARCRY_TIME = 5
local WARCRY_ATTACK_SPEED = 0.3     -- increased
local WARCRY_REDUCTION = 0.3        -- damage reduction
local CRY_BURST_TIME = 0.6          -- the shockwave as War Cry goes out
local CRY_BURST_RADIUS = 170        -- how far it travels (for show: it hits nothing)
local BLAST_TIME = 0.25             -- matches the blast fade in main.lua

local EXECUTE_BELOW = 0.3           -- Executioner: share of an enemy's health
local EXECUTE_MORE = 1              -- 100% more damage
local IRON_SKIN_COOLDOWN = 8
local LAST_STAND_BELOW = 0.35       -- share of the player's health
local LAST_STAND_LESS_TAKEN = 0.2   -- less damage taken
local LAST_STAND_MORE_DAMAGE = 0.2  -- more damage
local CLEAVE_EVERY = 4              -- Cleaving Wave: every fourth swing
local CLEAVE_LENGTH = 260
local CLEAVE_WIDTH = 70
local CLEAVE_SHOW_TIME = 0.25
-- Rage: every Warrior's power-up. Hits dealt and taken fill the meter; Shift spends it.
local RAGE_MAX = 30                 -- points to fill, one per hit
local RAGE_DURATION = 7             -- seconds of Rage, as the meter drains
local UNDYING_RAGE_DURATION = 15    -- with Undying Rage
local RAGE_LOCKOUT = 5              -- seconds after Rage before the meter fills again
local RAGE_MOVE_SPEED = 0.5         -- increased move speed while raging
local RAGE_ATTACK_SPEED = 0.5       -- increased attack speed
local RAGE_KILL_HEAL_PCT = 0.01     -- max health restored for each kill once Rage ends
local RAGE_DAMAGE = 1               -- increased damage
local BERSERK_REDUCTION_PCT = 0.005 -- Berserk: damage reduction per point on the meter while building
local BERSERK_DAMAGE_PCT = 0.01     -- ...and increased damage
local RAGE_BURST_TIME = 0.8         -- the eruption of flame as Rage starts
local RAGE_TEXT_TIME = 1.2

-- Where the eyes are in a Warrior sprite's own pixels
-- The sword arm in a Warrior sprite: where it turns, how far the hand is and where it hangs
local SHOULDER_X, SHOULDER_Y = 23, 15
local HAND_LENGTH = 5
local ARM_REST = math.rad(72)
local GRIP = 15                     -- pixels from the middle of the sword image to the hand

local EYES = { { 14.5, 9.5 }, { 17.5, 9.5 } }

local WINDUP_SHOW = 0.1             -- seconds before a swing that it is drawn winding up
local FOLLOW_THROUGH = 0.45         -- share of a swing shown striking, before the follow-through
local SLASH_INNER = 0.55            -- the slash over a sheet's swing starts at this share of the reach
local SLASH_SPEED = 2.5             -- ...and sweeps the whole arc in this share of the time shown
local SLASH_SEGMENTS = 16
local SLASH_ALPHA = 0.55
local SLAM_TIP = 0.5                -- the sheet's heavy slash lands at this share of its reach
local HEAVY_WINDUP_SHOW = 0.125     -- the heavy slash raises the sword for a little longer
local SKIN_EYES = { black_knight = { { 14, 10.5 }, { 18, 10.5 } } }

local damageEnemy, getDamage        -- from main.lua
local swordImage
local swing = nil                   -- the swing being shown: angle, arc, reach, timer
local wave = nil                    -- the Cleaving Wave being shown
local cryAge = nil                  -- seconds since War Cry went out, while its shockwave shows
local rageFont

function Warrior.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
    swordImage = love.graphics.newImage("sprites/sword.png")
    swordImage:setFilter("nearest", "nearest")
    CharSheet.pose("sword", Warrior.sheetPose)
    rageFont = love.graphics.newFont(96)
end

-- Rage is over: heal for what it killed
local function endRage()
    player.rageTime, player.rageCharge = 0, 0
    if player.hp > 0 and player.rageKills > 0 then
        player.hp = math.min(player.maxHp, player.hp + player.maxHp * RAGE_KILL_HEAL_PCT * player.rageKills)
    end
    player.rageKills = 0
end

-- Clears anything still going when a round starts
function Warrior.reset()
    swing = nil
    wave = nil
    cryAge = nil
    player.ironSkinTimer = 0        -- ready again each round
    player.swingCount = 0           -- the combo starts over
    player.swingIdle = SWING_TIME   -- ready to swing at once
    player.swingHeld = false
    player.swingQueued = false
    player.cleaveCount = 0
    player.whirlwindTimer = 0
    player.whirlwindTick = 0
    player.warCryTimer = 0
    -- the meter carries over, but a Rage still running ends with the round
    if player.rageTime > 0 then endRage() end
    player.rageAge = 0              -- seconds since Rage began, for its animations
end

--
-- Rage --------------------------------------------------------------------------
--
-- On the player: rageCharge is the meter, rageTime the seconds of Rage left (0 when
-- not raging), rageDuration how long this one lasts and rageLockout the wait after it.

Warrior.RAGE_MAX = RAGE_MAX

local function isWarrior()
    return player.class.id == "warrior"
end

function Warrior.raging()
    return isWarrior() and player.rageTime > 0
end

-- Any hit dealt or taken: 1 more point, unless raging or just after
function Warrior.addRage()
    if not isWarrior() or player.rageTime > 0 or player.rageLockout > 0 then return end
    player.rageCharge = math.min(RAGE_MAX, player.rageCharge + 1)
end

-- For the dev tools
function Warrior.fillRage()
    if not isWarrior() or player.rageTime > 0 then return end
    player.rageCharge, player.rageLockout = RAGE_MAX, 0
end

-- Does nothing until the meter is full, or with no monsters left to spend it on
function Warrior.activateRage()
    if not isWarrior() or player.rageCharge < RAGE_MAX or player.rageTime > 0
        or player.hp <= 0 or Levels.frozen(player.status)
        or (#enemies == 0 and toSpawn == 0 and Desert.pending() == 0) then return end
    player.rageDuration = Skills.find(player, "undying_rage") and UNDYING_RAGE_DURATION or RAGE_DURATION
    player.rageTime = player.rageDuration
    player.rageAge = 0
    player.rageKills = 0
    Sfx.play("explosion", 0.6)
end

-- A monster died: counted toward the heal when Rage ends
function Warrior.onKill()
    if Warrior.raging() then player.rageKills = player.rageKills + 1 end
end

-- Rage: the most health a hit can take, since the Warrior can't drop below 1
function Warrior.capDamage(damage)
    if not Warrior.raging() then return damage end
    return math.max(0, math.min(damage, player.hp - 1))
end

-- Berserk's share: the meter's points, while it is building
local function berserkPoints()
    return Skills.find(player, "berserk") and player.rageTime <= 0 and player.rageCharge or 0
end

local function updateRage(dt)
    if player.rageTime > 0 then
        player.rageAge = player.rageAge + dt
        player.rageTime = player.rageTime - dt
        if player.rageTime <= 1e-6 then
            endRage()
            player.rageLockout = RAGE_LOCKOUT
        else
            player.rageCharge = RAGE_MAX * player.rageTime / player.rageDuration
        end
    elseif player.rageLockout > 0 then
        player.rageLockout = math.max(0, player.rageLockout - dt)
    end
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

-- One flame around the player. `size` scales it and `alpha` fades it.
local function flame(size, alpha)
    local t = love.timer.getTime()
    local cx, cy = player.x, player.y + 4
    local rx, ry = 24 * size, 30 * size
    local height = 44 * size
    local pulse = 1 + 0.06 * math.sin(t * 9)
    local outer = { 1, 0.65, 0.15, 0.75 * alpha }
    local core = { 1, 0.9, 0.55, 0.68 * alpha }

    -- a solid red tongue behind, so it reads as fire on light floors too
    auraLayer(cx, cy, rx * 1.15 * pulse, ry * 1.1 * pulse, height * 1.2, t * 0.9, 3,
        { 0.9, 0.25, 0, 0.55 * alpha }, { 0.75, 0.05, 0, 0.5 * alpha })

    love.graphics.setBlendMode("add")
    auraLayer(cx, cy, rx * pulse, ry * pulse, height, t, 0, { outer[1], outer[2], outer[3], 0.12 * alpha }, outer)
    auraLayer(cx, cy + 3, rx * 0.7, ry * 0.75, height * 0.6, t * 1.3, 7, { core[1], core[2], core[3], 0 }, core)

    -- sparks streaking upward through the flame
    local lineWidth = love.graphics.getLineWidth()
    love.graphics.setLineWidth(2)
    for i = 1, math.floor(14 * size) do
        local run = t * 1.4 + i * 0.618
        local phase = run % 1
        local side = love.math.noise(i * 3.1, math.floor(run)) - 0.5
        local x = cx + side * 1.8 * rx
        local y = cy + ry * 0.6 - phase * (ry * 1.6 + height)
        love.graphics.setColor(1, 0.8, 0.4, (1 - phase) * 0.75 * alpha)
        love.graphics.line(x, y, x, y + 11 * size)
    end
    love.graphics.setLineWidth(lineWidth)
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(1, 1, 1, 1)
end

-- Drawn under the player sprite while raging: a great eruption of flame that
-- shrinks down into the aura
function Warrior.drawAura()
    if not Warrior.raging() then return end
    if not auraMesh then auraMesh = love.graphics.newMesh(AURA_POINTS + 2, "fan", "stream") end

    local left = math.max(0, 1 - player.rageAge / RAGE_BURST_TIME)
    if left > 0 then
        flame(1 + 3 * left, left)
        love.graphics.setColor(1, 0.55, 0.15, left)
        love.graphics.setLineWidth(6 * left + 1)
        love.graphics.circle("line", player.x, player.y, 30 + 150 * (1 - left))
        love.graphics.setLineWidth(1)
    end
    flame(1, 1)
end

-- Glowing red eyes, drawn over the player's sprite
function Warrior.drawEyes()
    if not Warrior.raging() then return end
    local skin = Skins.equipped("Warrior")
    local glow = 0.8 + 0.2 * math.sin(love.timer.getTime() * 11)
    local eyes, inSpace = skin and SKIN_EYES[skin.id] or EYES, Anim.inSpriteSpace
    if CharSheet.drewHero() then        -- a sheet says where its eyes are
        eyes = CharSheet.eyes()
        if not eyes then return end         -- facing away
        inSpace = function(_, _, draw) CharSheet.inBody(draw) end
    end

    inSpace(player, 1.5, function()
        for _, eye in ipairs(eyes) do
            local x, y = eye[1], eye[2]
            love.graphics.setBlendMode("add")
            love.graphics.setColor(1, 0, 0, 0.3 * glow)
            love.graphics.circle("fill", x, y, 2.6, 16)
            love.graphics.setColor(1, 0.1, 0.05, 0.6 * glow)
            love.graphics.circle("fill", x, y, 1.4, 12)
            love.graphics.setBlendMode("alpha")
            love.graphics.setColor(1, 0.15, 0.1, 1)
            love.graphics.rectangle("fill", x - 0.7, y - 0.5, 1.4, 1)
        end
    end)
    love.graphics.setColor(1, 1, 1, 1)
end

-- The big red RAGE that punches in as it starts
function Warrior.drawRageText()
    if not Warrior.raging() or player.rageAge >= RAGE_TEXT_TIME then return end
    local t = player.rageAge / RAGE_TEXT_TIME
    local scale = 1 + 1.2 * math.max(0, 1 - t * 6)      -- slams down to size
    local alpha = math.min(1, (1 - t) * 2.5)
    local shake = math.max(0, 1 - t * 2.5) * 6
    local x = screenWidth / 2 + (love.math.random() - 0.5) * shake
    local y = 150 + (love.math.random() - 0.5) * shake

    local previous = love.graphics.getFont()
    love.graphics.setFont(rageFont)
    local width, height = rageFont:getWidth("RAGE"), rageFont:getHeight()
    local function word(dx, dy)
        love.graphics.print("RAGE", x + dx, y + dy, 0, scale, scale, width / 2, height / 2)
    end
    love.graphics.setColor(0, 0, 0, alpha)
    for _, o in ipairs({ { -4, 0 }, { 4, 0 }, { 0, -4 }, { 0, 4 }, { 5, 6 } }) do word(o[1], o[2]) end
    love.graphics.setColor(0.95, 0.05, 0.02, alpha)
    word(0, 0)
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

-- The meter, `y` pixels from the top
function Warrior.drawMeter(y)
    if not isWarrior() then return end
    local w, h = 240, 14
    local x = (screenWidth - w) / 2
    local fill, color = player.rageCharge / RAGE_MAX, { 0.85, 0.15, 0.1 }
    local text = "Rage " .. math.floor(player.rageCharge) .. " / " .. RAGE_MAX
    local alpha = 1
    if player.rageTime > 0 then
        color = { 1, 0.4, 0.05 }
        text = "RAGE " .. math.ceil(player.rageTime - 1e-6) .. "s"
    elseif player.rageLockout > 0 then
        color, fill = { 0.4, 0.4, 0.4 }, player.rageLockout / RAGE_LOCKOUT
        text = "Exhausted " .. math.ceil(player.rageLockout - 1e-6) .. "s"
    elseif player.rageCharge >= RAGE_MAX then
        alpha = 0.7 + 0.3 * math.sin(love.timer.getTime() * 8)
        text = "RAGE ready - press Shift"
    end

    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", x, y, w, h, 4, 4)
    love.graphics.setColor(color[1], color[2], color[3], alpha)
    love.graphics.rectangle("fill", x, y, w * math.min(1, fill), h, 4, 4)
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.rectangle("line", x, y, w, h, 4, 4)
    love.graphics.setColor(0, 0, 0, 1)
    love.graphics.printf(text, x + 1, y + 1, w, "center")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(text, x, y, w, "center")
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
    local ahead = arc >= 2 * math.pi and 0 or reach / 2
    World.cut(player.x + math.cos(angle) * ahead, player.y + math.sin(angle) * ahead, reach - ahead)
    -- backwards, since a kill removes the enemy
    local hits = 0
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if inArc(e, e.radius, angle, arc, reach) and World.sameHeight(player, e) then
            hits = hits + 1
            if each then each(e) end
            damageEnemy(i, damage, "physical")
        end
    end
    return hits
end

local function knockBack(e, distance)
    if e.kind == "tank" or e.kind == "boss" or e.kind == "worm" then return end
    Knock.shove(e, player.x, player.y, distance or KNOCKBACK)
end

local function heavyKnockBack(e)
    knockBack(e, HEAVY_KNOCKBACK)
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

-- Executioner: more damage against this enemy if it is low. (Rage, Last Stand and Berserk
-- apply to every hit and are registered with Stats at the end of this file.)
function Warrior.moreAgainst(e)
    if e.maxHp and e.enemy_hp < e.maxHp * EXECUTE_BELOW and Skills.on(player, "executioner") then
        return 1 + EXECUTE_MORE
    end
    return 1
end

-- Iron Skin: true if this hit is blocked entirely
function Warrior.blocks()
    if not Skills.on(player, "iron_skin") or player.ironSkinTimer > 0 then return false end
    player.ironSkinTimer = IRON_SKIN_COOLDOWN * Skills.mods(player, "iron_skin").cooldown
        * Skills.classCooldownMult(player)
    table.insert(blasts, { x = player.x, y = player.y, radius = 32,
                           timer = BLAST_TIME, color = { 0.75, 0.8, 0.9 } })
    return true
end

-- A shockwave in a straight line, hitting everything in it
local function cleave(angle)
    local mods = Skills.mods(player, "cleaving_wave")
    local width = CLEAVE_WIDTH * mods.area
    local damage = getDamage(C.DAMAGE.cleaving_wave) * mods.damage
    local dx, dy = math.cos(angle), math.sin(angle)
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        local along = (e.x - player.x) * dx + (e.y - player.y) * dy
        local across = math.abs((e.x - player.x) * dy - (e.y - player.y) * dx)
        if along > 0 and along < CLEAVE_LENGTH + e.radius and across < width / 2 + e.radius then
            damageEnemy(i, damage, "physical")
            Effects.hitShake(SKILL_SHAKE)
        end
    end
    -- the wave cuts down enemy shots in its path too
    for i = #enemyShots, 1, -1 do
        local shot = enemyShots[i]
        local along = (shot.x - player.x) * dx + (shot.y - player.y) * dy
        local across = math.abs((shot.x - player.x) * dy - (shot.y - player.y) * dx)
        if along > 0 and along < CLEAVE_LENGTH + C.ENEMY_SHOT_RADIUS and across < width / 2 + C.ENEMY_SHOT_RADIUS then
            table.remove(enemyShots, i)
        end
    end
    wave = { x = player.x, y = player.y, angle = angle, width = width, timer = CLEAVE_SHOW_TIME }
end

-- Carnage: one step for every 10 health missing (0 without the mastery)
function Warrior.carnageSteps()
    if not Skills.find(player, "carnage") then return 0 end
    return math.floor(math.max(0, player.maxHp - player.hp) / C.CARNAGE_HEALTH_STEP)
end

function Warrior.carnageAttackSpeed()
    return Warrior.carnageSteps() * C.CARNAGE_ATTACK_SPEED
end

function Warrior.attackInterval()
    return SWING_TIME / Stats.attackSpeed(player)
end

-- Whether the hero swings a sword, which attacks with left click
function Warrior.equipped()
    return player.weapon == "sword"
end

-- A left click: swings as soon as the last swing allows, even if let go before then
function Warrior.press()
    if Warrior.equipped() then player.swingQueued = true end
end

-- The swing that comes next, 1 to COMBO: a fresh click starts the combo, and only
-- holding the button on through each swing carries on to the next
local function nextStep()
    return player.swingHeld and player.swingCount % COMBO + 1 or 1
end

-- Seconds after the last swing before `step` can come
local function waitFor(step)
    local share = 1
    if not player.swingHeld then share = CLICK_WAIT      -- let go since the last swing
    elseif step == COMBO then share = HEAVY_WAIT
    elseif step > 1 then share = SECOND_WAIT
    elseif player.swingCount == COMBO then share = AFTER_HEAVY_WAIT end
    return Warrior.attackInterval() * share
end

-- The basic attack, each step of the fight: `held` is whether left click is down, and
-- nothing swings while `blocked` (rooted). Returns true when it swings.
function Warrior.attack(held, angle, blocked)
    if not held then player.swingHeld = false end   -- let go: the combo starts over
    if not (held or player.swingQueued) or blocked or player.whirlwindTimer > 0
        or Levels.frozen(player.status) then
        return false
    end
    local step = nextStep()
    if player.swingIdle < waitFor(step) then return false end
    player.swingQueued = false
    Warrior.swing(angle, step)
    player.swingHeld = held
    return true
end

-- A swing toward `angle`: the combo's `step`, 1 to COMBO
function Warrior.swing(angle, step)
    player.swingCount = step
    player.swingIdle = 0

    local mods = Skills.mods(player, "basic")
    local arc, reachMult, damageMult, push, show = SWING_ARC, 1, 1, knockBack, SWING_SHOW_TIME
    local spin = step == COMBO and Skills.find(player, "whirling_backswing")
    if spin then
        -- its own tags are the sword's, so relics still count once
        mods = Skills.mods(player, "whirling_backswing")
        arc = 2 * math.pi
    elseif step == COMBO then      -- the heavy slash
        arc, reachMult, damageMult = HEAVY_ARC, HEAVY_REACH_MULT, HEAVY_DAMAGE_MULT
        push, show = heavyKnockBack, HEAVY_SHOW_TIME
    end
    Sfx.play("swing", step == COMBO and not spin and 0.8 or 1)

    local reach = SWING_REACH * reachMult * mods.area
    local struck = push
    if step == COMBO then       -- the last of the combo bursts out of whatever it hits
        local bursts = 0
        struck = function(e)
            bursts = bursts + 1
            if bursts <= 6 then     -- enough to fill the screen
                Effects.blast(e.x, e.y, e.radius, math.atan2(e.y - player.y, e.x - player.x))
            end
            push(e)
        end
    end
    if hitEnemies(getDamage(C.DAMAGE.sword) * damageMult * mods.damage, angle, arc, reach, struck) > 0 then
        Effects.hitShake(step == COMBO and HEAVY_SHAKE or SWING_SHAKE)
        -- back along the way he swung; a full circle has no one way to go
        if not spin then
            Knock.shove(player, player.x + math.cos(angle), player.y + math.sin(angle),
                        step == COMBO and HEAVY_RECOIL or RECOIL)
        end
    end
    if step == COMBO then       -- the heavy end of the combo shatters thorns
        local ahead = spin and 0 or reach / 2
        World.crush(player.x + math.cos(angle) * ahead, player.y + math.sin(angle) * ahead, reach - ahead + 12)
    end
    deflectShots(angle, arc, reach)
    -- timer runs down past 0 for the hold, while the pose shows but the swing does nothing
    swing = { angle = angle, arc = arc, reach = reach, timer = show, show = show, step = step,
              spin = spin or nil, hold = step == COMBO and not spin and HEAVY_HOLD or 0 }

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
    local hits = hitEnemies(getDamage(C.DAMAGE.ground_slam) * mods.damage, 0, 2 * math.pi, radius, function(e)
        e.slowTimer = SLAM_SLOW_DURATION
        e.slowMult = SLAM_SLOW_MULT
    end)
    if hits > 0 then Effects.hitShake(SKILL_SHAKE) end
    table.insert(blasts, { x = player.x, y = player.y, radius = radius,
                           timer = BLAST_TIME, color = { 0.85, 0.65, 0.3 } })
end

function Warrior.castWarCry()
    player.warCryTimer = WARCRY_TIME
    cryAge = 0
    Sfx.play("roar", 1.5)       -- the boss's roar, pitched up to a man's
end

-- A jagged ring, so the shout reads as noise and not as a blast
local function shoutRing(radius, turn)
    local points = {}
    for i = 0, 47 do
        local a = turn + i / 48 * 2 * math.pi
        local r = radius * (i % 2 == 0 and 1.08 or 0.92)
        table.insert(points, player.x + math.cos(a) * r)
        table.insert(points, player.y + math.sin(a) * r)
    end
    love.graphics.polygon("line", points)
end

-- The shockwave as it goes out, then embers rising for as long as it lasts
local function drawWarCry()
    local width = love.graphics.getLineWidth()
    if cryAge then
        local t = cryAge / CRY_BURST_TIME
        love.graphics.setColor(1, 0.5, 0.15, 0.3 * math.max(0, 1 - t * 3))
        love.graphics.circle("fill", player.x, player.y, 30 + 60 * t)
        for i = 0, 2 do                 -- three rings, one after another
            local p = (t - i * 0.18) / (1 - i * 0.18)
            if p > 0 then
                local out = 1 - (1 - p)^2           -- fast at first
                love.graphics.setColor(1, 0.75 - 0.2 * i, 0.25, 1 - p)
                love.graphics.setLineWidth(6 * (1 - p) + 1)
                shoutRing(20 + (CRY_BURST_RADIUS - 20) * out, i * 0.07)
            end
        end
    end
    if player.warCryTimer > 0 then
        local time = love.timer.getTime()
        local fade = math.min(1, player.warCryTimer)        -- dies down over the last second
        local pulse = 0.5 + 0.5 * math.sin(time * 9)
        love.graphics.setColor(1, 0.35, 0.2, (0.6 + 0.35 * pulse) * fade)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", player.x, player.y, 24 + 3 * pulse)
        for i = 1, 18 do
            local phase = (time * 1.1 + i * 0.618) % 1
            local x = player.x + math.sin(i * 2.4) * 30
            local y = player.y + 22 - phase * 64
            love.graphics.setColor(1, 0.6 - 0.5 * phase, 0.05, math.min(1, (1 - phase) * 1.6) * fade)
            love.graphics.rectangle("fill", x - 2.5, y - 4, 5, 8)
        end
    end
    love.graphics.setLineWidth(width)
    love.graphics.setColor(1, 1, 1, 1)
end

local function whirlwindReach()
    return WHIRLWIND_RADIUS * Skills.mods(player, "whirlwind").area
end

function Warrior.update(dt)
    updateRage(dt)
    player.swingIdle = player.swingIdle + dt
    if player.ironSkinTimer > 0 then player.ironSkinTimer = player.ironSkinTimer - dt end
    if wave then
        wave.timer = wave.timer - dt
        if wave.timer <= 0 then wave = nil end
    end
    if player.warCryTimer > 0 then player.warCryTimer = player.warCryTimer - dt end
    if cryAge then
        cryAge = cryAge + dt
        if cryAge >= CRY_BURST_TIME then cryAge = nil end
    end

    -- a freeze holds the spin where it is; it carries on afterwards
    if player.whirlwindTimer > 0 and not Levels.frozen(player.status) then
        local reach = whirlwindReach()
        player.whirlwindTick = player.whirlwindTick - dt
        -- the half tick stops a rounding leftover from adding a ninth hit at the very end
        if player.whirlwindTick <= 0 and player.whirlwindTimer > WHIRLWIND_TICK / 2 then
            player.whirlwindTick = player.whirlwindTick + WHIRLWIND_TICK
            local damage = getDamage(C.DAMAGE.whirlwind) * Skills.mods(player, "whirlwind").damage
            Sfx.play("swing", 1.15)
            if hitEnemies(damage, 0, 2 * math.pi, reach) > 0 then Effects.hitShake(SWING_SHAKE) end
            World.crush(player.x, player.y, reach)      -- Whirlwind mows thorns down
        end
        deflectShots(0, 2 * math.pi, reach)
        player.whirlwindTimer = player.whirlwindTimer - dt
    end

    if swing then
        if swing.timer > 0 then deflectShots(swing.angle, swing.arc, swing.reach) end
        swing.timer = swing.timer - dt
        if swing.timer <= -swing.hold then swing = nil end
    end
end

-- The sword image points up and to the right, so turn it to point along `angle`
local function drawSword(angle, reach)
    local d = reach * 0.48
    love.graphics.draw(swordImage, player.x + math.cos(angle) * d, player.y + math.sin(angle) * d,
        angle + math.rad(45), reach / 68, reach / 68, 16, 16)
end

-- The forehand's or backhand's slash, over a sheet-drawn blade with no swipe sheet: a
-- crescent out to the swing's real reach, sweeping across the area hit the way the blade swings
local function drawSlash(fade)
    local _, mirror = CharSheet.facing(swing.angle)
    -- the forehand sweeps from the sword hand across, the backhand back; mirrored
    -- art holds the sword in the other hand
    local sweep = (swing.step == 2 and 1 or -1) * mirror
    local from = swing.angle - sweep * swing.arc / 2
    local swept = math.min(1, (1 - fade) * SLASH_SPEED)
    local inner, outer = swing.reach * SLASH_INNER, swing.reach
    for i = 0, SLASH_SEGMENTS - 1 do
        local t0, t1 = i / SLASH_SEGMENTS, (i + 1) / SLASH_SEGMENTS
        if t1 > swept then break end
        local a0, a1 = from + sweep * swing.arc * t0, from + sweep * swing.arc * t1
        local c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        -- brightest at the leading edge, thinning toward where it started
        love.graphics.setColor(1, 1, 1, SLASH_ALPHA * fade * (0.25 + 0.75 * t1 / swept))
        love.graphics.polygon("fill", player.x + c0 * inner, player.y + s0 * inner,
            player.x + c0 * outer, player.y + s0 * outer, player.x + c1 * outer, player.y + s1 * outer,
            player.x + c1 * inner, player.y + s1 * inner)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- The angle of the blade partway through the swing being shown
local function bladeAngle()
    return swing.angle - swing.arc / 2 + swing.arc * (1 - swing.timer / swing.show)
end

-- `angle` as the sprite sees it, which may be mirrored
local function inSprite(angle)
    local _, face = Anim.pose(player)
    if face < 0 then return math.pi - angle, face end
    return angle, face
end

local function swinging()
    return swing and swing.timer > 0 and player.weapon == "sword" and player.whirlwindTimer <= 0
end

-- How the Warrior's own arm is held for Anim.draw, or nil while it hangs
function Warrior.armPose()
    if player.class.id ~= "warrior" or not swinging() then return end
    return { side = "right", turn = inSprite(bladeAngle()) - ARM_REST }
end

-- The hand holding the sword, on screen. `angle` is where the arm points in the sprite.
local function hand(angle, face)
    return player.x + face * (SHOULDER_X + math.cos(angle) * HAND_LENGTH - 16) * 1.5,
           player.y + (SHOULDER_Y + math.sin(angle) * HAND_LENGTH - 16) * 1.5
end

--
-- Drawn from a sheet (see charsheet.lua)
--

-- The frame and facing for the sheet: the swing being shown (turning with it for
-- Whirling Backswing), the wind-up just before the next, or standing and walking.
-- A swing is two frames: wound up before it, then already through the moment it hits,
-- so the blade snaps across. False while Whirlwind spins, which draws the sword itself.
function Warrior.sheetPose()
    if player.whirlwindTimer > 0 then return false end
    if swing and swing.step then
        local through = 1 - swing.timer / swing.show
        if swing.spin then return "swing1c", swing.angle + 2 * math.pi * through end
        if swing.step == COMBO then return "swing3d", swing.angle end
        -- struck, then carried on through, the body turning after the blade
        return ("swing%d%s"):format(swing.step, through < FOLLOW_THROUGH and "c" or "d"), swing.angle
    end
    -- winding up for the next swing of a held combo
    if not player.swingHeld or Levels.frozen(player.status) then return nil end
    local step = nextStep()
    local wait = waitFor(step)
    local left = wait - player.swingIdle
    local heavy = step == COMBO and not Skills.find(player, "whirling_backswing")
    local lead = math.min(heavy and HEAVY_WINDUP_SHOW or WINDUP_SHOW, wait * 0.4)
    if left < lead and left > -0.05 then
        if heavy then return "swing3b" end
        return step == COMBO and "swing1a" or "swing" .. step .. "a"
    end
    return nil      -- standing or walking, toward the cursor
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
    drawWarCry()

    if player.whirlwindTimer > 0 then
        local reach = whirlwindReach()
        love.graphics.setColor(0.85, 0.9, 1, 0.22)
        love.graphics.circle("fill", player.x, player.y, reach)
        love.graphics.setColor(1, 1, 1, 1)
        local spin = love.timer.getTime() * 18
        drawSword(spin, reach)
        drawSword(spin + math.pi, reach)
    elseif swing and swing.timer > 0 then
        local fade = swing.timer / swing.show
        local sheet = CharSheet.drewHero()
        local swipe = sheet and CharSheet.effect("slash")
        if swipe then       -- the swipe shows the whole area the swing reaches
            local _, mirror = CharSheet.facing(swing.angle)
            local kind, flip = "sweep", 1
            if swing.spin then kind = "spin"
            elseif swing.step == COMBO then kind = "chop"
            -- the forehand sweeps from the sword hand across, the backhand back; mirrored
            -- art holds the sword in the other hand
            else flip = (swing.step == 2 and 1 or -1) * mirror end
            love.graphics.setColor(1, 1, 1, 1)
            CharSheet.drawEffect(swipe, kind, 1 - fade, swing.angle, flip, swing.reach)
            return
        end
        -- the whole area hit, faint under the slash when the sheet draws the blade
        love.graphics.setColor(0.9, 0.95, 1, (sheet and 0.18 or 0.4) * fade)
        if swing.arc >= 2 * math.pi then
            love.graphics.circle("fill", player.x, player.y, swing.reach)
        else
            love.graphics.arc("fill", player.x, player.y, swing.reach,
                swing.angle - swing.arc / 2, swing.angle + swing.arc / 2)
        end
        love.graphics.setColor(1, 1, 1, 1)
        if swing.step == COMBO and not swing.spin then      -- the heavy slash lands
            local t = 1 - fade
            local d = swing.reach * (sheet and SLAM_TIP or 0.7)
            love.graphics.setColor(1, 0.95, 0.85, 0.8 * fade)
            love.graphics.setLineWidth(3)
            love.graphics.circle("line", player.x + math.cos(swing.angle) * d,
                player.y + math.sin(swing.angle) * d, 8 + 26 * t)
            love.graphics.setLineWidth(1)
            love.graphics.setColor(1, 1, 1, 1)
        end
        if sheet then       -- the sheet has the blade; the slash shows how far it reaches
            if swing.step < COMBO then drawSlash(fade) end
            return
        end
        local at = bladeAngle()
        -- the bright edge trailing the blade
        love.graphics.setColor(1, 1, 1, 0.85 * fade)
        love.graphics.setLineWidth(4)
        love.graphics.arc("line", "open", player.x, player.y, swing.reach * 0.85,
            math.max(swing.angle - swing.arc / 2, at - 1.3), at)
        love.graphics.setLineWidth(1)
        love.graphics.setColor(1, 1, 1, 1)
        local armAngle, face = inSprite(at)
        local hx, hy = hand(armAngle, face)
        local size = swing.reach / 68
        love.graphics.draw(swordImage, hx + math.cos(at) * GRIP * size, hy + math.sin(at) * GRIP * size,
            at + math.rad(45), size, size, 16, 16)
    elseif player.weapon == "sword" and not CharSheet.drewHero() then
        -- at rest in the hand, tipped up and outward
        local _, face = Anim.pose(player)
        local hx, hy = hand(ARM_REST, face)
        local up = face > 0 and math.rad(-75) or math.rad(-105)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(swordImage, hx + math.cos(up) * GRIP, hy + math.sin(up) * GRIP,
            up + math.rad(45), 1, 1, 16, 16)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- What is in flight for one hero (see heroes.lua)
function Warrior.export()
    return { swing, wave, cryAge }
end

function Warrior.import(s)
    swing, wave, cryAge = s[1], s[2], s[3]
end

function Warrior.fresh()
    return {  }
end

-- The Warrior's modifiers (see stats.lua). Last Stand is more and less; Rage, Berserk,
-- Carnage and War Cry's attack speed are increases; War Cry also gives damage reduction.
local function warCry(p) return (p.warCryTimer or 0) > 0 end
Stats.add("damage", "increased", function() return Warrior.raging() and RAGE_DAMAGE or 0 end)
Stats.add("damage", "more", function() return lastStanding() and LAST_STAND_MORE_DAMAGE or 0 end)
Stats.add("damage", "increased", function() return berserkPoints() * BERSERK_DAMAGE_PCT end)
Stats.add("damageReduction", "increased", function(p) return warCry(p) and WARCRY_REDUCTION or 0 end)
Stats.add("damageTaken", "more", function() return lastStanding() and -LAST_STAND_LESS_TAKEN or 0 end)
Stats.add("damageReduction", "increased", function() return berserkPoints() * BERSERK_REDUCTION_PCT end)
Stats.add("attackSpeed", "increased", function() return Warrior.carnageAttackSpeed() end)
Stats.add("attackSpeed", "increased", function(p) return warCry(p) and WARCRY_ATTACK_SPEED or 0 end)
Stats.add("attackSpeed", "increased", function() return Warrior.raging() and RAGE_ATTACK_SPEED or 0 end)
Stats.add("moveSpeed", "increased", function() return Warrior.raging() and RAGE_MOVE_SPEED or 0 end)

-- On the status bar
Buffs.add(function(p)
    local list = {}
    local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end
    if Warrior.raging() then
        table.insert(list, { name = "Rage", icon = "burst", color = { 1, 0.3, 0.15 }, time = p.rageTime,
            text = pct(RAGE_DAMAGE) .. " increased damage, " .. pct(RAGE_ATTACK_SPEED) .. " increased attack speed and "
                .. pct(RAGE_MOVE_SPEED) .. " increased move speed. You can't drop below 1 health." })
    end
    if warCry(p) then
        table.insert(list, { name = "War Cry", icon = "aegis", color = { 1, 0.6, 0.25 }, time = p.warCryTimer,
            text = pct(WARCRY_REDUCTION) .. " damage reduction and " .. pct(WARCRY_ATTACK_SPEED) .. " increased attack speed." })
    end
    local points = berserkPoints()
    if points > 0 then
        table.insert(list, { name = "Berserk", icon = "sword", color = { 1, 0.4, 0.3 }, count = points,
            text = pct(points * BERSERK_DAMAGE_PCT) .. " increased damage and " .. pct(points * BERSERK_REDUCTION_PCT)
                .. " damage reduction, while Rage builds." })
    end
    if lastStanding() then
        table.insert(list, { name = "Last Stand", icon = "heart", color = { 1, 0.35, 0.4 },
            text = pct(LAST_STAND_MORE_DAMAGE) .. " more damage and " .. pct(LAST_STAND_LESS_TAKEN)
                .. " less damage taken, while below " .. pct(LAST_STAND_BELOW) .. " health." })
    end
    local steps = Warrior.carnageSteps()
    if steps > 0 then
        table.insert(list, { name = "Carnage", icon = "chevrons", color = { 1, 0.5, 0.35 }, count = steps,
            text = "+" .. steps * C.CARNAGE_POWER .. " physical power and " .. pct(Warrior.carnageAttackSpeed())
                .. " increased attack speed, from missing health." })
    end
    if Skills.on(p, "iron_skin") and (p.ironSkinTimer or 0) <= 0 then
        table.insert(list, { name = "Iron Skin", icon = "shield", color = { 0.75, 0.8, 0.9 },
            text = "The next hit against you is blocked completely." })
    end
    if isWarrior() and (p.rageLockout or 0) > 0 then
        table.insert(list, { name = "Exhausted", icon = "hourglass", color = { 0.8, 0.5, 0.4 }, time = p.rageLockout,
            text = "Rage can't build until this wears off.", debuff = true })
    end
    return list
end)

return Warrior
