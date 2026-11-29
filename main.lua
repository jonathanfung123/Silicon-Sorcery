-- Made with help from AI - Claude
 
anim8 = require 'libraries/anim8'
local Skills = require 'skills'
local Relics = require 'relics'
local Progression = require 'progression'
local Music = require 'music'
local Classes = require 'classes'
local Menu = require 'menu'
local Records = require 'records'
 
local UI = {}
 
local Constants = {}
Constants.HIT_FLASH_TIME = 0.1          -- seconds to flash red when player, enemy is hit
Constants.PLAYER_INVULN_TIME = 0.5      -- seconds of invulnerability after being hit
Constants.PLAYER_NUMBER_COLOR = { 0.9, 0, 0 }   -- damage taken by the player
-- Health potions: a killed enemy leaves at most one. heal is a share of max HP,
-- chance is per kill in a wave of HEALTH_DROP_WAVE enemies (bigger waves lower it), scale is the sprite size, glow is the halo color. Listed rarest first.
Constants.HEALTH_DROPS = {
    { heal = 1.00, chance = 0.002, scale = 2.0, glow = { 1, 0.8, 0.1 }, rays = true },
    { heal = 0.50, chance = 0.006, scale = 1.5, glow = { 0.2, 0.5, 1 } },
    { heal = 0.25, chance = 0.02,  scale = 1.0 },
}
Constants.HEALTH_DROP_WAVE = 20         -- wave size the chances above are written for
Constants.HEALTH_DROP_RADIUS = 14       -- pickup size at scale 1
Constants.HEALTH_DROP_LIFETIME = 15     -- seconds of combat before a potion disappears
Constants.HEALTH_DROP_WARNING = 4       -- it blinks for this long before going
Constants.HEAL_NUMBER_COLOR = { 0.2, 1, 0.3 }
Constants.CRITICAL_HP_PCT = 0.3         -- at or below this share of max HP, hits flash harder
Constants.SCREEN_FLASH_NORMAL = 0.6     -- strength of the flash above that, as a share of the critical one
Constants.SCREEN_FLASH_TIME = 0.3       -- seconds the screen flash takes to fade
Constants.SCREEN_FLASH_TINT = 0.22      -- opacity of the red over the whole screen
Constants.SCREEN_FLASH_EDGE = 0.7       -- opacity of the red at the screen edges
Constants.SCREEN_FLASH_EDGE_WIDTH = 60  -- how far the edge glow reaches in (pixels)
Constants.MAX_DASH_DISTANCE = 150
Constants.BASE_SHOOT_RATE = 0.5         -- seconds between shots
Constants.BASE_SPEED = 200
 
Constants.DOUBLE_UPGRADE_CHANCE = 0.05   -- chance per offered minor upgrade to be doubled
 
Constants.RELIC_EVERY_ROUNDS = 5           -- a skill or augment is offered after every 5th round
Constants.MASTERY_EVERY_ROUNDS = 10        -- a mastery can be activated after every 10th round
Constants.MASTERY_MAX = 4                  -- ...up to this many times
Constants.MASTERY_CHOICES = 5              -- most masteries shown at once
Constants.MANA_SIPHON_MAX_MANA = 50        -- extra max mana from Mana Siphon
Constants.MANA_SIPHON_REGEN = 5            -- extra mana per second from Mana Siphon
-- Keys (and mouse buttons 1 and 2) that cast the active skills, in the order learned
Constants.CAST_KEYS = { ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, q = 3, r = 4, f = 5 }
Constants.CAST_LABELS = { "LMB / 1", "RMB / 2", "Q / 3", "R / 4", "F / 5" }
Constants.GIANT_FIREBALL_SCALE = 2.5
Constants.GIANT_FIREBALL_RADIUS = 40
Constants.CLOAK_REDUCTION = 0.5          -- extra damage reduction while the cloak is active
Constants.CLOAK_DAMAGE_PCT = 1        -- aura damage per second, as a fraction of magic power
Constants.CLOAK_RADIUS = 90              -- how far the aura reaches (pixels)
Constants.CLOAK_EXPIRE_DELAY = 1         -- seconds the cloak lasts after the player is hit
Constants.CLOAK_TINT = { 0.6, 0.85, 1 }  -- light blue
Constants.ORBIT_COUNT = 3
Constants.ORBIT_RADIUS = 120            -- distance from the player (pixels)
Constants.ORBIT_SPEED = 2              -- radians per second
Constants.ORBIT_ORB_RADIUS = 24        -- hitbox size of each orb
Constants.ORBIT_SPRITE_SCALE = 1.5    -- placeholder sprite scale
Constants.ORBIT_DAMAGE_PCT = 1.5       -- 1.5x magic damage
Constants.ORBIT_HIT_COOLDOWN = 0.5     -- seconds before the same orb can hit the same enemy again
Constants.ICICLE_COUNT = 7
Constants.ICICLE_CONE = math.rad(60)   -- total width of the cone
Constants.ICICLE_SPEED = 450
Constants.ICICLE_SCALE = 0.8
Constants.ICICLE_RADIUS = 12           -- hitbox
Constants.FROST_SLOW_MULT = 0.7        -- 30% slower
Constants.FROST_SLOW_DURATION = 2      -- seconds
Constants.ORBITAL_STRIKE_COUNT = 3     -- strikes per cast
Constants.ORBITAL_FALL_TIME = 1.0      -- seconds from cast to impact
Constants.ORBITAL_RADIUS = 75          -- blast radius (pixels)
Constants.ORBITAL_DAMAGE_PCT = 3.0     -- 3x attack power
Constants.ORBITAL_SPRITE_SCALE = 2     -- sprite scale
Constants.ORBITAL_BLAST_TIME = 0.2     -- how long the blast flash stays on screen
Constants.PLAGUE_COUNT = 5            -- enemies poisoned at once
Constants.PLAGUE_PCT = 0.2            -- per second, as a fraction of magic power and of physical power
Constants.PORTAL_RADIUS = 100         -- blast radius at the landing spot
Constants.PORTAL_DAMAGE_PCT = 1.5     -- 1.5x magic power
Constants.PORTAL_REDUCTION = 0.2      -- extra damage reduction after teleporting
Constants.PORTAL_BUFF_TIME = 1        -- seconds that reduction lasts
Constants.PORTAL_BLAST_TIME = 0.25    -- how long the blast flash stays on screen
Constants.IMMOLATE_RADIUS_BASE = 80        -- pixels at 0 max HP
Constants.IMMOLATE_RADIUS_PER_HP = 0.3     -- extra pixels per point of max HP
Constants.IMMOLATE_RADIUS_MAX = 260        -- the radius never grows past this
Constants.IMMOLATE_MAGIC_PCT = 0.5         -- 0.5x magic power
Constants.IMMOLATE_HP_PCT = 0.1            -- plus 10% of max HP
Constants.IMMOLATE_COLOR = { 1, 0.2, 0.15 }
Constants.SOUL_SIPHON_DAMAGE_MULT = 0.25   -- +25% damage multiplier
Constants.SOUL_SIPHON_HEAL = 3             -- HP restored per kill
Constants.SOUL_SIPHON_POWER = 1.5            -- magic power per kill
Constants.SOUL_SIPHON_DURATION = 10        -- seconds each bonus lasts
Constants.PIERCING_COUNT = 3           -- rounds per shot
Constants.PIERCING_CONE = math.rad(20) -- total spread of the shotgun blast
Constants.PIERCING_SPEED = 700
Constants.PIERCING_RANGE = 150         -- "short distance" in pixels
Constants.PIERCING_RADIUS = 8          -- hitbox
Constants.RICOCHET_BOUNCES = 2         -- bounces per bullet
Constants.RICOCHET_DAMAGE_MULT = 0.5   -- bounce hits deal 0.5x the bullet's damage
 
-- Enemies
-- Rounds
Constants.WAVE_BASE_SIZE = 10                -- enemies in round 1
Constants.WAVE_SIZE_STEP = 3                 -- extra enemies each round
Constants.BASE_SPAWNS_PER_SECOND = 2         -- spawn rate in round 1
Constants.SPAWN_RATE_PER_ROUND = 0.08        -- extra spawns per second each round
Constants.MAX_SPAWNS_PER_SECOND = 8          -- cap so it can't flood the screen
Constants.ENEMY_BASE_HP = 15
Constants.ENEMY_HP_PER_ROUND = 2
Constants.ENEMY_BASE_DAMAGE = 10
Constants.ROUNDS_PER_DAMAGE_POINT = 2        -- enemies gain 1 damage every this many rounds
-- Swarming
Constants.ENEMY_SPEED_VARIATION = 0.15       -- each enemy is up to this much faster or slower
Constants.ENEMY_MAX_FLANK = math.rad(75)     -- widest angle an enemy curves in at
Constants.ENEMY_MAX_LEAD = 0.6               -- seconds ahead of the player an enemy may aim
Constants.ENEMY_COMMIT_DIST = 60             -- closer than this, they head straight for the player
Constants.ENEMY_FLANK_DIST = 250             -- farther than this, flank and lead apply in full
Constants.ENEMY_GAP = 4                      -- space kept between two enemies, beyond their radii
Constants.ENEMY_PLAYER_OVERLAP = 6           -- how far into the player an enemy may press, so it can hit
Constants.SEPARATION_PASSES = 2
 
-- Enemy types. hp and damage multiply the round's grunt values.
-- A type joins waves at firstRound, taking `share` of the wave, growing by shareStep up to maxShare.
Constants.ENEMY_TYPES = {
    grunt   = { hp = 1,   damage = 1, speed = 150, radius = 16, tint = { 1, 1, 1 } },
    shooter = { hp = 0.8, damage = 1, speed = 120, radius = 16, tint = { 0.85, 0.45, 1 },
                firstRound = 3, share = 0.10, shareStep = 0.02, maxShare = 0.25 },
    tank    = { hp = 12,  damage = 2, speed = 60,  radius = 36, tint = { 0.8, 0.35, 0.35 },
                firstRound = 6, share = 0.05, shareStep = 0.01, maxShare = 0.15 },
}
Constants.SHOOTER_RANGE = 250                -- shooters approach until about this close
Constants.SHOOTER_RETREAT_RANGE = 180        -- and back away when the player is closer than this
Constants.SHOOTER_STRAFE_MULT = 0.5          -- sideways speed while holding range
Constants.SHOOTER_FIRE_INTERVAL = 2.5        -- seconds between shots
Constants.SHOOTER_FIRST_SHOT_MIN = 1.0       -- shortest wait before the first shot
Constants.ENEMY_SHOT_SPEED = 220
Constants.ENEMY_SHOT_RADIUS = 7
-- Tanks call in grunts and lob boulders once they are on screen
Constants.TANK_SUMMON_INTERVAL = 6           -- seconds between summons
Constants.TANK_SUMMON_COUNT = 2              -- grunts per summon
Constants.TANK_MAX_SUMMONS = 4               -- summons per tank, so a round can't go on forever
Constants.TANK_THROW_INTERVAL_MIN = 4        -- seconds between boulders, picked at random in this range
Constants.TANK_THROW_INTERVAL_MAX = 7
Constants.BOULDER_FLIGHT_TIME = 1.1          -- seconds from throw to landing
Constants.BOULDER_BLAST_RADIUS = 60          -- how close to the landing spot you get hit
Constants.BOULDER_DAMAGE_MULT = 1.5          -- times the tank's touch damage
Constants.BOULDER_ARC_HEIGHT = 120
Constants.DAMAGE_NUMBER_TIME = 0.7     -- seconds a damage number stays on screen
Constants.DAMAGE_NUMBER_RISE = 40      -- pixels per second it floats upward
Constants.MAGIC_NUMBER_COLOR = { 0.4, 0.6, 1 }
Constants.PHYSICAL_NUMBER_COLOR = { 1, 0.3, 0.3 }
 
-- Each projectile type: whcih power stat it scales with, and what % of player power it deals
Constants.PROJECTILES = {
    fireball = { stat = "magic", pct = 1.0 },
    bullet   = { stat = "attack", pct = 1.0 },
 
    giant_fireball = { stat = "magic", pct = 1.5},
    icicle = { stat = "magic", pct = 1.5 },
    piercing_round = { stat = "attack", pct = 0.5 },
}
 
-- Power stat * its own multiplier. With Armored Bullets, armor counts as extra physical power.
local function getPower(stat)
    if stat == "magic" then
        local bonus = #player.soulTimers * Constants.SOUL_SIPHON_POWER
        return (player.magicPower + bonus) * player.magicMult
    end
    local base = player.attackPower
    if player.armoredBullets then base = base + player.defense end
    return base * player.attackMult
end
--What a given projectile's damage deals right now
local function getProjectileDamage(kind)
    return getPower(kind.stat) * kind.damagePct * (kind.damageMult or 1)
end
 
-- Helper function to find the distance between two points
local function getDistance(x1, y1, x2, y2)
    return math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
end
 
local function hasSkill(id)
    return Skills.find(player, id) ~= nil
end
 
-- Learned, and the weapon it needs is equipped. Weapon-locked skills do nothing otherwise.
local function skillOn(id)
    return Skills.isActive(player, id)
end
 
-- The most mana the player can hold: max mana, less what passive skills have reserved
local function getManaCap()
    return player.maxMana * (1 - Skills.reservedFraction(player))
end
 
-- Seconds until the next dash. Portal Jump is sped up by cast speed, Rapid-fire Boots by attack speed.
local function getDashCooldown()
    local cooldown = player.dashDelay * Skills.dashCooldownMult(player)
    if hasSkill("portal_jump") then cooldown = cooldown / player.castSpeed end
    if hasSkill("rapid_boots") then cooldown = cooldown / player.attackSpeed end
    return cooldown
end
 
local function updateMana(dt)
    player.mana = math.min(getManaCap(), player.mana + player.manaRegen * dt)
end
 
-- Pushes overlapping enemies apart, and off the player's center, so they surround instead of stacking
local function separateEnemies()
    -- Unit vector from (x1, y1) to (x2, y2), and the distance; random direction if they coincide
    local function direction(x1, y1, x2, y2)
        local dx, dy = x2 - x1, y2 - y1
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 0 then return dx / d, dy / d, d end
        local a = math.random() * 2 * math.pi
        return math.cos(a), math.sin(a), 0
    end
 
    for _ = 1, Constants.SEPARATION_PASSES do
        for i = 1, #enemies - 1 do
            local a = enemies[i]
            for j = i + 1, #enemies do
                local b = enemies[j]
                local spacing = a.radius + b.radius + Constants.ENEMY_GAP
                -- cheap check first, since most pairs are far apart
                if math.abs(a.x - b.x) < spacing and math.abs(a.y - b.y) < spacing then
                    local nx, ny, d = direction(a.x, a.y, b.x, b.y)
                    if d < spacing then
                        -- bigger enemies are heavier, so they move less
                        local massA, massB = a.radius^2, b.radius^2
                        local pushA = (spacing - d) * massB / (massA + massB)
                        local pushB = (spacing - d) - pushA
                        a.x, a.y = a.x - nx * pushA, a.y - ny * pushA
                        b.x, b.y = b.x + nx * pushB, b.y + ny * pushB
                    end
                end
            end
        end
 
        for _, e in ipairs(enemies) do
            local spacing = e.radius + player.radius - Constants.ENEMY_PLAYER_OVERLAP
            local nx, ny, d = direction(player.x, player.y, e.x, e.y)
            if d < spacing then
                e.x = player.x + nx * spacing
                e.y = player.y + ny * spacing
            end
        end
    end
 
    -- A shooter that has walked on screen stays there, so it can always be reached
    for _, e in ipairs(enemies) do
        if e.entered then
            e.x = math.max(e.radius, math.min(screenWidth - e.radius, e.x))
            e.y = math.max(e.radius, math.min(screenHeight - e.radius, e.y))
        end
    end
end
 
-- Poisons the closest unpoisoned enemy to a point. Returns false if there is none.
local function poisonClosest(x, y)
    local best, bestD = nil, math.huge
    for _, e in ipairs(enemies) do
        if not e.poisoned then
            local d = getDistance(x, y, e.x, e.y)
            if d < bestD then best, bestD = e, d end
        end
    end
    if best then best.poisoned = true end
    return best ~= nil
end
 
-- Maybe leaves a potion where an enemy died, kept on screen and above the bottom bar
local function rollHealthDrop(x, y)
    -- spread over the wave, so every round averages the same number of potions
    local plannedSize = Constants.WAVE_BASE_SIZE + Constants.WAVE_SIZE_STEP * (round - 1)
    local scale = Constants.HEALTH_DROP_WAVE / plannedSize
 
    local roll = math.random()
    for _, kind in ipairs(Constants.HEALTH_DROPS) do
        local chance = kind.chance * scale
        if roll < chance then
            table.insert(healthDrops, {
                kind = kind,
                age = 0,
                x = math.max(30, math.min(screenWidth - 30, x)),
                y = math.max(30, math.min(screenHeight - 60, y)),
            })
            return
        end
        roll = roll - chance
    end
end
 
-- Drinks any potion the player is touching (at full health it is left there),
-- and removes potions that have been lying around too long
local function updateHealthDrops(dt)
    for i = #healthDrops, 1, -1 do
        local drop = healthDrops[i]
        drop.age = drop.age + dt
        local reach = player.radius + Constants.HEALTH_DROP_RADIUS * drop.kind.scale
        local dx, dy = drop.x - player.x, drop.y - player.y
        if player.hp < player.maxHp and dx * dx + dy * dy < reach * reach then
            local healed = math.min(player.maxHp - player.hp, player.maxHp * drop.kind.heal)
            player.hp = player.hp + healed
            table.insert(damageNumbers, {
                x = player.x,
                y = player.y - 50,
                text = "+" .. math.ceil(healed),
                stat = "heal",
                timer = 0,
            })
            table.remove(healthDrops, i)
        elseif drop.age >= Constants.HEALTH_DROP_LIFETIME then
            table.remove(healthDrops, i)
        end
    end
end
 
local function drawHealthDrops()
    local time = love.timer.getTime()
    for _, drop in ipairs(healthDrops) do
        local kind = drop.kind
        -- blink when nearly gone, by hiding it every other eighth of a second
        local left = Constants.HEALTH_DROP_LIFETIME - (drop.age or 0)
        local visible = left > Constants.HEALTH_DROP_WARNING or math.floor(left * 8) % 2 == 0
        if visible then
            if kind.glow then
                local r, g, b = kind.glow[1], kind.glow[2], kind.glow[3]
                local radius = 13 * kind.scale * (1 + 0.15 * math.sin(time * 5))
                if kind.rays then
                    love.graphics.setColor(r, g, b, 0.9)
                    love.graphics.setLineWidth(3)
                    for i = 0, 7 do
                        local a = time + i * math.pi / 4
                        love.graphics.line(drop.x + math.cos(a) * radius, drop.y + math.sin(a) * radius,
                            drop.x + math.cos(a) * radius * 1.6, drop.y + math.sin(a) * radius * 1.6)
                    end
                end
                love.graphics.setColor(r, g, b, 0.45)
                love.graphics.circle("fill", drop.x, drop.y, radius)
                love.graphics.setColor(r, g, b, 1)
                love.graphics.setLineWidth(2)
                love.graphics.circle("line", drop.x, drop.y, radius)
                love.graphics.setLineWidth(1)
            end
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(healthDropImage, drop.x, drop.y, 0, kind.scale, kind.scale, 16, 16)
        end
    end
end
 
-- Ricochet: closest enemy this bullet hasn't already hit. Returns nil if none.
local function findRicochetTarget(b)
    local best, bestD = nil, math.huge
    for _, e in ipairs(enemies) do
        if not (b.hitEnemies and b.hitEnemies[e]) then
            local d = getDistance(b.x, b.y, e.x, e.y)
            if d < bestD then best, bestD = e, d end
        end
    end
    return best
end
 
local function damageEnemy(index, amount, stat)
    local e = enemies[index]
    e.enemy_hp = e.enemy_hp - amount
    e.hitFlash = Constants.HIT_FLASH_TIME
 
    table.insert(damageNumbers, {
        x = e.x + math.random(-10, 10),
        y = e.y - e.radius,
        text = tostring(math.floor(amount)),
        stat = stat,
        timer = 0,
    })
 
    if e.enemy_hp <= 0 then
        table.remove(enemies, index)
        score = score + 1
        if skillOn("soul_siphon") then
            player.hp = math.min(player.maxHp, player.hp + Constants.SOUL_SIPHON_HEAL)
            table.insert(player.soulTimers, Constants.SOUL_SIPHON_DURATION)
        end
        Records.addKill()
        -- grunts called in by tanks are extras, so they leave nothing
        if not e.summoned then rollHealthDrop(e.x, e.y) end
        -- the poison moves to the closest unpoisoned enemy
        if e.poisoned and skillOn("spreading_plague") then poisonClosest(e.x, e.y) end
    end
end
 
local function updateDamageNumbers(dt)
    for i = #damageNumbers, 1, -1 do
        local n = damageNumbers[i]
        n.timer = n.timer + dt
        n.y = n.y - Constants.DAMAGE_NUMBER_RISE * dt
        if n.timer >= Constants.DAMAGE_NUMBER_TIME then table.remove(damageNumbers, i) end
    end
end
 
-- Total damage reduction, including any temporary, capped at 95%
local function getDamageReduction()
    local r = player.damageReduction
    if player.cloakActive then r = r + Constants.CLOAK_REDUCTION end
    if player.portalBuffTimer > 0 then r = r + Constants.PORTAL_REDUCTION end
    return math.min(0.95, r)
end
 
-- Seconds between enemy spawns, shrinking each round. Capped at a minimum spawn interval.
local function getSpawnInterval()
    local rate = math.min(Constants.MAX_SPAWNS_PER_SECOND, Constants.BASE_SPAWNS_PER_SECOND + Constants.SPAWN_RATE_PER_ROUND * (round - 1))
    return 1 / rate
end
 
-- A hit on the player from an enemy's touch or shot. Ignored while invulnerable.
local function hurtPlayer(amount)
    if player.invulnTimer > 0 then return end
 
    -- percent reduction first, then flat defense (minimum 1)
    local damage = math.max(1, amount * (1 - getDamageReduction()) - player.defense)
    player.hp = player.hp - damage
    player.hitFlashTimer = Constants.HIT_FLASH_TIME
    player.invulnTimer = Constants.PLAYER_INVULN_TIME
 
    table.insert(damageNumbers, {
        x = player.x,
        y = player.y - 50,
        text = "-" .. math.floor(damage),
        stat = "player",
        timer = 0,
    })
    player.screenFlashTimer = Constants.SCREEN_FLASH_TIME
    player.screenFlashStrength = player.hp <= player.maxHp * Constants.CRITICAL_HP_PCT and 1 or Constants.SCREEN_FLASH_NORMAL
    Music.hurt()
 
    -- The hit that breaks the cloak is still reduced; the cloak fades 1 second later
    if player.cloakActive and not player.cloakExpiring then
        player.cloakExpiring = true
        player.cloakExpireTimer = Constants.CLOAK_EXPIRE_DELAY
    end
end
 
-- Shooters walk on screen, hold their range while drifting sideways, and fire at the player
local function updateShooter(e, dt, speed)
    if not e.entered then
        e.entered = e.x >= e.radius and e.x <= screenWidth - e.radius
            and e.y >= e.radius and e.y <= screenHeight - e.radius
    end
 
    local toPlayer = math.atan2(player.y - e.y, player.x - e.x)
    local dist = getDistance(player.x, player.y, e.x, e.y)
    local angle
 
    if not e.entered then
        -- head for the middle of the screen, which is sure to bring it into view
        angle = math.atan2(screenHeight / 2 - e.y, screenWidth / 2 - e.x)
    elseif dist < Constants.SHOOTER_RETREAT_RANGE then
        angle = toPlayer + math.pi
    elseif dist > Constants.SHOOTER_RANGE then
        angle = toPlayer
    else
        angle = toPlayer + e.strafeDir * math.pi / 2
        speed = speed * Constants.SHOOTER_STRAFE_MULT
    end
 
    e.x = e.x + math.cos(angle) * speed * dt
    e.y = e.y + math.sin(angle) * speed * dt
 
    if not e.entered then return end
    e.fireTimer = e.fireTimer - dt
    if e.fireTimer <= 0 then
        e.fireTimer = Constants.SHOOTER_FIRE_INTERVAL
        local aim = math.atan2(player.y - e.y, player.x - e.x)
        table.insert(enemyShots, {
            x = e.x,
            y = e.y,
            dx = math.cos(aim),
            dy = math.sin(aim),
            damage = e.damage,
        })
    end
end
 
local function updateEnemyShots(dt)
    for i = #enemyShots, 1, -1 do
        local shot = enemyShots[i]
        shot.x = shot.x + shot.dx * Constants.ENEMY_SHOT_SPEED * dt
        shot.y = shot.y + shot.dy * Constants.ENEMY_SHOT_SPEED * dt
 
        if getDistance(player.x, player.y, shot.x, shot.y) < player.radius + Constants.ENEMY_SHOT_RADIUS then
            hurtPlayer(shot.damage)
            table.remove(enemyShots, i)
        elseif shot.x < 0 or shot.x > screenWidth or shot.y < 0 or shot.y > screenHeight then
            table.remove(enemyShots, i)
        end
    end
end
 
-- Angles for `count` shots fanned around a center, `step` apart
local function fanAngles(center, count, step)
    local angles = {}
    for i = 1, count do angles[i] = center + (i - (count + 1) / 2) * step end
    return angles
end
 
local function addProjectile(kind, x, y, angle, speed, radius, damageMult, extra)
    local proj = Constants.PROJECTILES[kind]
    local b = {
        kind = kind,
        x = x,
        y = y,
        dx = math.cos(angle),
        dy = math.sin(angle),
        angle = angle,
        speed = speed,
        radius = radius,
        stat = proj.stat,
        damagePct = proj.pct * damageMult,
    }
    for k, v in pairs(extra or {}) do b[k] = v end
    table.insert(bullets, b)
end
 
-- Rapid-fire Boots: bullets at the closest enemy
local function fireBulletVolley()
    local target, shortest = nil, math.huge
    for _, e in ipairs(enemies) do
        local d = getDistance(player.x, player.y, e.x, e.y)
        if d < shortest then
            shortest = d
            target = e
        end
    end
    if not target then return end
 
    local mods = Skills.mods(player, "rapid_boots")
    local angle = math.atan2(target.y - player.y, target.x - player.x)
    local dirX, dirY = math.cos(angle), math.sin(angle)
 
    -- Spawn side by side so they don't overlap
    for _, offset in ipairs(fanAngles(0, 2 + mods.projectiles, 12)) do
        addProjectile("bullet", player.x - dirY * offset, player.y + dirX * offset, angle, 500, 4, mods.damage)
    end
end
 
-- Piercing Round: fires PIERCING_COUNT rounds at once in a tight cone around the aim point.
-- Each round passes through enemies, hitting each once, and stops after PIERCING_RANGE pixels.
local function firePiercingRound(aimX, aimY)
    local center = math.atan2(aimY - player.y, aimX - player.x)
    local mods = Skills.mods(player, "piercing_round")
    local count = Constants.PIERCING_COUNT + mods.projectiles
    local step = Constants.PIERCING_CONE / (count - 1)
 
    for i = 0, count - 1 do
        local a = center + (i - (count - 1) / 2) * step
        table.insert(bullets, {
            kind = "piercing_round",
            x = player.x,
            y = player.y,
            dx = math.cos(a),
            dy = math.sin(a),
            angle = a,
            speed = Constants.PIERCING_SPEED,
            radius = Constants.PIERCING_RADIUS,
            stat = Constants.PROJECTILES.piercing_round.stat,
            damagePct = Constants.PROJECTILES.piercing_round.pct,
            damageMult = mods.damage,
            travelRemaining = Constants.PIERCING_RANGE,
            hitEnemies = {},
        })
    end
end
 
-- Pulse Cannon: when a bullet hits an enemy, split into fireballs
local function spawnPulseFireballs(b, hitEnemy)
    local mods = Skills.mods(player, "pulse_cannon")
    local count = 2 + mods.projectiles
    -- spread across 120 degrees
    for _, a in ipairs(fanAngles(b.angle, count, math.rad(120) / (count - 1))) do
        addProjectile("fireball", b.x, b.y, a, 400, 5, mods.damage,
            { ignoreEnemy = hitEnemy })  -- so they don't instantly hit the enemy they came from
    end
end
 
-- Giant fireballs toward a point; each bursts when it has gone that far
local function castGiantFireball(aimX, aimY)
    local mods = Skills.mods(player, "giant_fireball")
    local dx, dy = aimX - player.x, aimY - player.y
    local dist = math.sqrt(dx * dx + dy * dy)
 
    for _, a in ipairs(fanAngles(math.atan2(dy, dx), 1 + mods.projectiles, math.rad(18))) do
        addProjectile("giant_fireball", player.x, player.y, a, 300, Constants.GIANT_FIREBALL_RADIUS * mods.area, mods.damage, {
            scale = Constants.GIANT_FIREBALL_SCALE * mods.area,
            travelRemaining = dist,  -- distance to where the mouse was
            hitEnemies = {},         -- enemies already damaged, so each is hit only once
        })
    end
end
 
-- On impact, release 8 regular fireballs in a ring
local function spawnFireballRing(b, hitEnemy)
    local mods = Skills.mods(player, "giant_fireball")
    for i = 0, 7 do
        addProjectile("fireball", b.x, b.y, i * (math.pi / 4), 400, 5, mods.damage, { ignoreEnemy = hitEnemy })
    end
end
 
-- Celestial Cloak: aura damage and fading after a hit
local function updateCloak(dt)
    if not player.cloakActive then return end
    local mods = Skills.mods(player, "celestial_cloak")
 
    -- Once per second, hit every enemy in range
    player.cloakAuraTimer = player.cloakAuraTimer + dt
    if player.cloakAuraTimer >= 1 then
        player.cloakAuraTimer = player.cloakAuraTimer - 1
        local damage = getPower("magic") * Constants.CLOAK_DAMAGE_PCT * mods.damage
        for i = #enemies, 1, -1 do
            local e = enemies[i]
            if getDistance(player.x, player.y, e.x, e.y) < Constants.CLOAK_RADIUS * mods.area then
                damageEnemy(i, damage, "magic")
            end
        end
    end
 
    -- After the player is hit, the cloak fades once the delay runs out
    if player.cloakExpiring then
        player.cloakExpireTimer = player.cloakExpireTimer - dt
        if player.cloakExpireTimer <= 0 then
            player.cloakActive = false
            player.cloakExpiring = false
        end
    end
end
 
local function castCloak()
    player.cloakActive = true
    player.cloakExpiring = false
    player.cloakAuraTimer = 0
end
 
local function getImmolateRadius()
    return math.min(Constants.IMMOLATE_RADIUS_MAX,
        (Constants.IMMOLATE_RADIUS_BASE + Constants.IMMOLATE_RADIUS_PER_HP * player.maxHp) * Skills.mods(player, "immolate").area)
end
 
-- Immolate: once per second, burn every enemy in range
local function updateImmolate(dt)
    if not skillOn("immolate") then return end
 
    player.immolateTimer = player.immolateTimer + dt
    if player.immolateTimer < 1 then return end
    player.immolateTimer = player.immolateTimer - 1
 
    local damage = (getPower("magic") * Constants.IMMOLATE_MAGIC_PCT + player.maxHp * Constants.IMMOLATE_HP_PCT)
        * Skills.mods(player, "immolate").damage
    local radius = getImmolateRadius()
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if getDistance(player.x, player.y, e.x, e.y) < radius then
            damageEnemy(i, damage, "magic")
        end
    end
end
 
-- Current position of each orb
local function getOrbPositions()
    local count = Constants.ORBIT_COUNT + Skills.mods(player, "arcane_orbit").projectiles
    local list = {}
    for i = 0, count - 1 do
        local a = player.orbitAngle + i * (2 * math.pi / count)
        list[i + 1] = {
            x = player.x + math.cos(a) * Constants.ORBIT_RADIUS,
            y = player.y + math.sin(a) * Constants.ORBIT_RADIUS,
        }
    end
    return list
end
 
-- Arcane Orbit: spin the orbs and damage enemies they touch
local function updateOrbit(dt)
    if not skillOn("arcane_orbit") then return end
    local mods = Skills.mods(player, "arcane_orbit")
 
    player.orbitAngle = player.orbitAngle + Constants.ORBIT_SPEED * player.castSpeed * dt
 
    local damage = getPower("magic") * Constants.ORBIT_DAMAGE_PCT * mods.damage
    for i, orb in ipairs(getOrbPositions()) do
        -- weak keys, so dead enemies don't pile up in the table
        local hits = player.orbitHits[i] or setmetatable({}, { __mode = "k" })
        player.orbitHits[i] = hits
 
        -- tick down this orb's per-enemy hit cooldowns
        for enemy, t in pairs(hits) do
            t = t - dt
            hits[enemy] = (t > 0) and t or nil
        end
 
        for e_idx = #enemies, 1, -1 do
            local e = enemies[e_idx]
            if not hits[e] and getDistance(orb.x, orb.y, e.x, e.y) < Constants.ORBIT_ORB_RADIUS * mods.area + e.radius then
                hits[e] = Constants.ORBIT_HIT_COOLDOWN
                damageEnemy(e_idx, damage, "magic")
            end
        end
    end
end
 
-- Sprays a cone of icicles centered on the aim point
local function castIcicles(aimX, aimY)
    local mods = Skills.mods(player, "frostbite")
    local center = math.atan2(aimY - player.y, aimX - player.x)
    local count = Constants.ICICLE_COUNT + mods.projectiles
 
    for _, a in ipairs(fanAngles(center, count, Constants.ICICLE_CONE / (count - 1))) do
        addProjectile("icicle", player.x, player.y, a, Constants.ICICLE_SPEED, Constants.ICICLE_RADIUS * mods.area, mods.damage,
            { scale = Constants.ICICLE_SCALE * mods.area })
    end
end
 
-- Orbital Strike: mark random spots; each strike lands after ORBITAL_FALL_TIME.
-- No strike's center may sit inside another strike's radius (the radii can overlap).
-- Casts one extra strike for every full 100% of attack speed above the base.
local function castOrbitalStrike()
    local mods = Skills.mods(player, "orbital_strike")
    local extra = math.floor(math.max(0, player.attackSpeed - 1) + 1e-6)
    local count = Constants.ORBITAL_STRIKE_COUNT + extra + mods.projectiles
    local radius = Constants.ORBITAL_RADIUS * mods.area
 
    -- keeps the blast circle mostly on screen, however large it gets
    local marginX = math.min(radius, screenWidth / 3)
    local marginY = math.min(radius, screenHeight / 3)
    local centers = {}
 
    for _ = 1, count do
        for attempt = 1, 50 do   -- retry a limited number of times so it can never loop forever
            local x = marginX + math.random() * (screenWidth - 2 * marginX)
            local y = marginY + math.random() * (screenHeight - 2 * marginY)
 
            local ok = true
            for _, c in ipairs(centers) do
                if getDistance(x, y, c.x, c.y) < radius then
                    ok = false
                    break
                end
            end
 
            -- on the last attempt, overlap rather than lose a strike
            if ok or attempt == 50 then
                table.insert(centers, { x = x, y = y })
                table.insert(strikes, { x = x, y = y, radius = radius, damageMult = mods.damage,
                                        timer = 0, landed = false, blastTimer = 0 })
                break
            end
        end
    end
end
 
local function updateStrikes(dt)
    for i = #strikes, 1, -1 do
        local s = strikes[i]
        if not s.landed then
            s.timer = s.timer + dt
            if s.timer >= Constants.ORBITAL_FALL_TIME then
                -- Impact: damage everything in the blast radius
                s.landed = true
                s.blastTimer = Constants.ORBITAL_BLAST_TIME
                local damage = getPower("attack") * Constants.ORBITAL_DAMAGE_PCT * s.damageMult
                for e_idx = #enemies, 1, -1 do
                    local e = enemies[e_idx]
                    if getDistance(s.x, s.y, e.x, e.y) < s.radius + e.radius then
                        damageEnemy(e_idx, damage, "physical")
                    end
                end
            end
        else
            s.blastTimer = s.blastTimer - dt
            if s.blastTimer <= 0 then table.remove(strikes, i) end
        end
    end
end
 
-- Spreading Plague: poison the closest enemies. Returns false if there was no one to poison.
local function castPlague()
    local count = Constants.PLAGUE_COUNT + Skills.mods(player, "spreading_plague").projectiles
    local poisoned = false
    for _ = 1, count do
        if not poisonClosest(player.x, player.y) then break end
        poisoned = true
    end
    return poisoned
end
 
-- Damages poisoned enemies once per second
local function updatePlague(dt)
    if not skillOn("spreading_plague") then return end
 
    player.plagueTimer = player.plagueTimer + dt * player.castSpeed
    if player.plagueTimer < 1 then return end
    player.plagueTimer = player.plagueTimer - 1
 
    local damageMult = Skills.mods(player, "spreading_plague").damage
    local hosts = {}
    for _, e in ipairs(enemies) do
        if e.poisoned then table.insert(hosts, e) end
    end
 
    local function hit(host, stat)
        for i, e in ipairs(enemies) do
            if e == host then
                damageEnemy(i, getPower(stat) * Constants.PLAGUE_PCT * damageMult, stat)
                return
            end
        end
    end
 
    for _, host in ipairs(hosts) do
        hit(host, "magic")     -- blue number
        hit(host, "attack")    -- red number (skipped if the magic hit already killed it)
    end
end
 
-- Portal Jump: blast around the landing spot
local function portalBlast()
    local mods = Skills.mods(player, "portal_jump")
    local radius = Constants.PORTAL_RADIUS * mods.area
    local damage = getPower("magic") * Constants.PORTAL_DAMAGE_PCT * mods.damage
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if getDistance(player.x, player.y, e.x, e.y) < radius + e.radius then
            damageEnemy(i, damage, "magic")
        end
    end
    player.portalBuffTimer = Constants.PORTAL_BUFF_TIME
    table.insert(blasts, { x = player.x, y = player.y, radius = radius,
                           timer = Constants.PORTAL_BLAST_TIME, color = { 0.7, 0.4, 1 } })
end
 
-- Active skills -------------------------------------------------------------
 
local function activeSkills()
    local list = {}
    for _, s in ipairs(player.skills) do
        if Skills.byId[s.id].type == "active" then table.insert(list, s) end
    end
    return list
end
 
-- Seconds to recharge. Read every frame, so bonuses picked up mid-recharge apply right away.
local function cooldownTime(id)
    local def = Skills.byId[id]
    return def.cooldown * Skills.mods(player, id).cooldown / player[def.speedStat or "castSpeed"]
end
 
local function updateCharges(dt)
    for _, s in ipairs(player.skills) do
        if Skills.byId[s.id].cooldown then
            -- the cloak only starts recharging once it has faded
            if not (s.id == "celestial_cloak" and player.cloakActive) then
                s.charge = math.min(1, s.charge + dt / cooldownTime(s.id))
            end
 
            -- the cloak is a passive, so it forms again by itself once it has recharged
            if s.id == "celestial_cloak" and s.charge >= 1 and not player.cloakActive and skillOn(s.id) then
                castCloak()
                s.charge = 0
            end
        end
    end
end
 
-- Each returns false if nothing happened, so the cooldown isn't spent
local casts = {
    piercing_round = firePiercingRound,
    giant_fireball = castGiantFireball,
    frostbite = castIcicles,
    orbital_strike = castOrbitalStrike,
    spreading_plague = castPlague,
}
 
local function castSlot(slot)
    local s = activeSkills()[slot]
    if not s or s.charge < 1 or player.hp <= 0 then return end
 
    -- wrong weapon, or not enough mana
    local cost = Skills.byId[s.id].manaCost or 0
    if not Skills.weaponOk(player, s.id) or player.mana < cost then return end
 
    local mouseX, mouseY = love.mouse.getPosition()
    if casts[s.id](mouseX, mouseY) ~= false then
        s.charge = 0
        player.mana = player.mana - cost
    end
end
 
local function updateBlasts(dt)
    for i = #blasts, 1, -1 do
        blasts[i].timer = blasts[i].timer - dt
        if blasts[i].timer <= 0 then table.remove(blasts, i) end
    end
end
 
-- Soul Siphon: each kill's magic power bonus expires on its own timer
local function updateSoulSiphon(dt)
    for i = #player.soulTimers, 1, -1 do
        player.soulTimers[i] = player.soulTimers[i] - dt
        if player.soulTimers[i] <= 0 then table.remove(player.soulTimers, i) end
    end
end
 
--
-- Upgrades -------------------------------------------------------------------
--
-- Random multiplier between 0.8 and 1.2 to add some variety to the upgrades
local function rollMultiplier()
    return 0.8 + math.random() * 0.4
end
 
local function roundTo(x, decimals)
    local m = 10 ^ decimals
    return math.floor(x * m + 0.5) / m
end
 
-- Raises both multipliers (for upgrades that boost all damage)
local function addDamageMult(amount)
    player.attackMult = roundTo(player.attackMult + amount, 3)
    player.magicMult = roundTo(player.magicMult + amount, 3)
end
 
 
-- Adds to attack or magic power.
local function addPower(stat, amount)
    if stat == "magic" then
        player.magicPower = roundTo(player.magicPower + amount, 1)
    else
        player.attackPower = roundTo(player.attackPower + amount, 1)
    end
end
 
--Formats a number with at most 1 decimal
local function fmt(n)
    local s = string.format("%.1f", n)
    return (s:gsub("%.0$", ""))  -- remove trailing .0
end
 
-- Add a new entry here and it automatically joins the random pool.
-- Avoid [ ] { } | characters in label/text, since they become ink source.
local upgradePool = {
    { id = "max_hp", base = 30, decimals = 0,
      label = function(v) return "Vitality - +" .. fmt(v) .. " max HP" end,
      text = "Your body hardens against the wastes.",
      apply = function(v)
          player.maxHp = player.maxHp + v
          player.hp = math.min(player.maxHp, player.hp + v)
      end },
    { id = "regen", base = 1.5,
      label = function(v) return "Regeneration - +" .. fmt(v) .. " HP per second" end,
      text = "Your wounds begin to close on their own.",
      apply = function(v) player.regen = roundTo(player.regen + v, 1) end },
    { id = "fire_rate", base = 15, decimals = 0,   -- percent
      label = function(v) return "Firing rate - +" .. fmt(v) .. "% attack speed" end,
      text = "Your staff hums with eager energy.",
      apply = function(v) player.attackSpeed = roundTo(player.attackSpeed + v / 100, 2) end },
    { id = "defense", base = 3,
      label = function(v) return "Warding - +" .. fmt(v) .. " armor" end,
      text = "A faint barrier shimmers around you.",
      apply = function(v) player.defense = roundTo(player.defense + v, 1) end },
    { id = "attack_power", base = 3, needs = { "physical" },
      label = function(v) return "Hardened Rounds - +" .. fmt(v) .. " physical power" end,
      text = "Your ammunition hits like a hammer.",
      apply = function(v) addPower("attack", v) end },    
    { id = "magic_power", base = 3, needs = { "magic" },
      label = function(v) return "Arcane Might - +" .. fmt(v) .. " magic power" end,
      text = "Raw magic surges through you.",
      apply = function(v) addPower("magic", v) end },    
    { id = "all_power", base = 2.25, needs = { "physical", "magic" },
      label = function(v) return "Balanced Might - +" .. fmt(v) .. " physical and magic power" end,
      text = "Steel and sorcery rise together.",
      apply = function(v)
        addPower("attack", v)
        addPower("magic", v)
    end },
    { id = "speed", base = 15, decimals = 0,       -- percent
      label = function(v) return "Fleet of Foot - +" .. fmt(v) .. "% move speed" end,
      text = "The ground slips away beneath your boots.",
      apply = function(v) player.speed = player.speed + v / 100 * Constants.BASE_SPEED end },
    --rare 3% chance upgrades
      { id = "damage_mult", base = 7, rare = 0.03,
      label = function(v) return "Overwhelming Force - +" .. fmt(v) .. "% damage multiplier" end,
      text = "Every strike lands harder than it should.",
      apply = function(v) addDamageMult(v / 100) end },
    { id = "damage_reduction", base = 7, rare = 0.03,
      label = function(v) return "Aegis - +" .. fmt(v) .. "% damage reduction" end,
      text = "Blows seem to glance off you.",
      apply = function(v) player.damageReduction = math.min(0.95, roundTo(player.damageReduction + v / 100, 3)) end },
    { id = "cast_speed", base = 15, decimals = 0, rare = 0.03,   -- percent
      label = function(v) return "Arcane Tempo - +" .. fmt(v) .. "% cast speed" end,
      text = "Your spells come faster than thought.",
      apply = function(v) player.castSpeed = roundTo(player.castSpeed + v / 100, 2) end },
}
 
-- Effects that run once, when a skill is learned. `order` is how many skills the player now has.
local skillEffects = {
    pulse_cannon = function()
        addDamageMult(-0.25)
        player.weapon = "gun" -- basic attack becomes bullets
    end,
    titanium_bio = function(order)
        -- +30% damage reduction, capped at 95%
        player.damageReduction = math.min(0.95, roundTo(player.damageReduction + 0.30, 3))
        -- +50 max HP
        player.maxHp = player.maxHp + 50
        player.hp = math.min(player.maxHp, player.hp + 50)
        -- Attack power scales with when the upgrade was picked
        addPower("attack", 10 * order)
    end,
    overclocked_servos = function()
        player.attackSpeed = player.attackSpeed + 1.0            -- +100% attack speed
        player.speed = player.speed + Constants.BASE_SPEED                 -- +100% movement speed
    end,
    mana_siphon = function()
        player.castSpeed = player.castSpeed + 1.0                -- + 100% cast speed
        player.maxMana = player.maxMana + Constants.MANA_SIPHON_MAX_MANA
        player.manaRegen = player.manaRegen + Constants.MANA_SIPHON_REGEN
    end,
    arcane_orbit = function()
        player.hasOrbit = true
        player.orbitAngle = 0
        player.orbitHits = {}
    end,
    extra_arms = function()
        addDamageMult(-0.25)
    end,
    reinforced_bullets = function()
        player.armoredBullets = true
        player.defense = player.defense + 15
    end,
    spreading_plague = function()
        player.hasPlague = true
        player.plagueTimer = 0
    end,
    immolate = function()
        player.hasImmolate = true
        player.immolateTimer = 0
        player.maxHp = player.maxHp + 25          -- +25 max HP, healing the same amount
        player.hp = math.min(player.maxHp, player.hp + 25)
    end,
    soul_siphon = function()
        player.regen = 0
        addDamageMult(Constants.SOUL_SIPHON_DAMAGE_MULT)
    end,
    ricochet = function()
        player.weapon = "gun" -- basic attack becomes bullets
    end,
}
 
-- What each repeatable augment of a "stat" skill adds
local statAugments = {
    mana_siphon = function() player.castSpeed = roundTo(player.castSpeed + 0.25, 2) end,
    titanium_bio = function()
        player.damageReduction = math.min(0.95, roundTo(player.damageReduction + 0.05, 3))
        player.maxHp = player.maxHp + 20
        player.hp = math.min(player.maxHp, player.hp + 20)
    end,
    overclocked_servos = function()
        player.attackSpeed = roundTo(player.attackSpeed + 0.20, 2)
        player.speed = player.speed + Constants.BASE_SPEED * 0.20
    end,
    reinforced_bullets = function() player.defense = player.defense + 8 end,
}
 
-- `starting` is the skill picked at the very start of the run. It isn't counted in `order`,
-- so the first skill after a round still decides the look and the ending still comes at the same time.
local function learnSkill(id, starting)
    local def = Skills.byId[id]
    table.insert(player.skills, Skills.newEntry(id))
    if starting then player.startingSkill = id end
    local order = #player.skills - (player.startingSkill and 1 or 0)
 
    -- The first skill picked after a round decides the player's look
    if order == 1 then player.spriteKey = def.pool end
    -- Every skill also grants 5% to its pool's multiplier
    if def.pool == "Cybernetic" then
        player.attackMult = roundTo(player.attackMult + 0.05, 3)
    else
        player.magicMult = roundTo(player.magicMult + 0.05, 3)
    end
    if skillEffects[id] then skillEffects[id](order) end
 
end
 
local function augmentSkill(skill, kind)
    skill.augments[kind] = skill.augments[kind] + 1
    if kind == "stat" then statAugments[skill.id]() end
end
 
local function unlearnedSkills(pool)
    local list = {}
    for _, def in ipairs(Skills.list) do
        if (not pool or def.pool == pool) and not def.mastery and not hasSkill(def.id) then table.insert(list, def) end
    end
    return list
end
 
-- One random unlearned skill from each pool
-- Choice text for a skill: name, kind, tags, what it needs and costs, then its description
local function skillLabel(def)
    local kind = def.mastery and "Mastery" or (def.type == "active" and "Active" or "Passive")
    local notes = {}
    if def.weapon then table.insert(notes, (def.weapon == "wand" and "Wand" or "Gun") .. " only.") end
    if def.manaCost then table.insert(notes, "Costs " .. def.manaCost .. " mana.") end
    if def.reserve then table.insert(notes, "Reserves " .. fmt(def.reserve * 100) .. "% of your mana.") end
    return def.name .. " - " .. kind
        .. (#def.tags > 0 and (" (" .. table.concat(def.tags, ", ") .. ")") or "")
        .. ": " .. def.desc
        .. (#notes > 0 and (" " .. table.concat(notes, " ")) or "")
end
 
local function pickNewSkills()
    local choices = {}
    for _, pool in ipairs({ "Wizard", "Cybernetic" }) do
        local available = unlearnedSkills(pool)
        if #available > 0 then
            local def = available[math.random(#available)]
            table.insert(choices, {
                id = def.id,
                label = skillLabel(def),
                text = def.text,
                apply = function() learnSkill(def.id) end,
            })
        end
    end
    return choices
end
 
-- Up to 3 random skills, active or passive, that work with the weapon the player started with.
-- Masteries are left out, since they come later.
local function pickStartingSkills()
    local usable = {}
    for _, def in ipairs(Skills.list) do
        if not def.mastery and (def.weapon == nil or def.weapon == player.weapon) then
            table.insert(usable, def)
        end
    end
 
    local choices = {}
    while #choices < 3 and #usable > 0 do
        local def = table.remove(usable, math.random(#usable))
        table.insert(choices, {
            id = def.id,
            label = skillLabel(def),
            text = def.text,
            noSiphon = true,
            apply = function() learnSkill(def.id, true) end,
        })
    end
    return choices
end
 
-- The masteries of the player's class that they haven't activated yet, at most MASTERY_CHOICES of them
local function pickMasteries()
    local options = {}
    for _, def in ipairs(Skills.list) do
        if def.mastery == player.class and not hasSkill(def.id) then table.insert(options, def) end
    end
 
    local choices = {}
    while #choices < Constants.MASTERY_CHOICES and #options > 0 do
        local def = table.remove(options, math.random(#options))
        table.insert(choices, {
            id = def.id,
            label = skillLabel(def),
            text = def.text,
            apply = function() learnSkill(def.id) end,
        })
    end
    return choices
end
 
local function pickAugments(n)
    local options = Skills.augmentOptions(player)
    local choices = {}
    while #choices < n and #options > 0 do
        local o = table.remove(options, math.random(#options))
        table.insert(choices, {
            id = o.skill.id .. ":" .. o.kind,
            label = o.label,
            text = "Your power sharpens.",
            apply = function() augmentSkill(o.skill, o.kind) end,
        })
    end
    return choices
end
 
-- The damage types the player uses: the starting set, current weapon, and learned skills.
local function damageTypes()
    local types = {
        [Classes.weapons[player.startWeapon].damageType] = true,
        [Classes.weapons[player.weapon].damageType] = true,
    }
    for _, skill in ipairs(player.skills) do
        local tags = Skills.byId[skill.id].has
        if tags.magic then types.magic = true end
        if tags.physical then types.physical = true end
    end
    return types
end
 
 
local pendingUpgrade = nil  -- set by the ink observer, applied when the dialogue closes
local ignoreDash = false    -- stops a held space (used to close the dialogue) from dashing
 
local function pickUpgrades(n)
    local common, chosen = {}, {}
 
    -- Roll each rare upgrade separately; everything else goes in the normal pool
    local types = damageTypes()
    for _, u in ipairs(upgradePool) do
        local useful = true
        for _, needed in ipairs(u.needs or {}) do
            if not types[needed] then useful = false end
        end
 
        if not useful or (u.id == "regen" and skillOn("soul_siphon")) then
            -- Skip upgrades that do not apply to this run.
        elseif u.rare then
            if #chosen < n and math.random() < u.rare then
                table.insert(chosen, u)
            end
        else
            table.insert(common, u)
        end
    end
 
    -- Fill the remaining slots from the normal pool
    while #chosen < n and #common > 0 do
        table.insert(chosen, table.remove(common, math.random(#common)))
    end
 
    -- Shuffle so a rare upgrade isn't always the first option
    for i = #chosen, 2, -1 do
        local j = math.random(i)
        chosen[i], chosen[j] = chosen[j], chosen[i]
    end
 
    local picked = {}
    for _, u in ipairs(chosen) do
        local value = roundTo(u.base * rollMultiplier(), u.decimals or 1)
 
        -- 1% chance to double the upgrade
        local doubled = math.random() < Constants.DOUBLE_UPGRADE_CHANCE
        if doubled then value = roundTo(value * 2, u.decimals or 1) end
 
        -- golden wins over light blue, even for a rare upgrade
        local color = nil
        if doubled then
            color = { 1, 0.82, 0.2 }
        elseif u.rare then
            color = { 0.55, 0.8, 1 }
        end
 
        table.insert(picked, {
            id = u.id,
            label = u.label(value),
            text = u.text,
            color = color,
            apply = function() u.apply(value) end,
        })
    end
    return picked
end
 
-- Builds ink source containing only the chosen upgrades
local function buildUpgradeScript(choices, intro)
    local lines = {
        'VAR upgrade = ""',
        "",
        intro,
        "",
    }
    for _, u in ipairs(choices) do
        table.insert(lines, "* [" .. u.label .. "]")
        table.insert(lines, "    " .. u.text)
        if u.desc then
            table.insert(lines, "    " .. u.desc)
        end
        table.insert(lines, '    ~ upgrade = "' .. u.id .. '"')
        table.insert(lines, "    -> END")
        table.insert(lines, "")
    end
    return table.concat(lines, "\n")
end
 
local quietNextMenu = false   -- set when the next menu isn't a new reward, so it shouldn't chime
 
local function startUpgrade(choices, intro)
    pendingUpgrade = nil
    if not quietNextMenu then Music.chime() end
    quietNextMenu = false
 
    local byId, colors = {}, {}
    for _, u in ipairs(choices) do
        byId[u.id] = u
        if u.color then colors[u.label] = u.color end
    end
 
    narrator:startScript("upgrade", {
        content = buildUpgradeScript(choices, intro),
        colors = colors,
        observe = {
            upgrade = function(value)
                if value and value ~= "" then pendingUpgrade = byId[value] end
            end,
        },
    })
    love.update = love.upgrade
end
 
--
-- Save data ------------------------------------------------------------------
--
 
-- Written to LÖVE's save folder once the opening story has been finished
Constants.INTRO_SEEN_FILE = "intro_seen"
 
local function hasSeenIntro()
    return love.filesystem.getInfo(Constants.INTRO_SEEN_FILE) ~= nil
end
 
local function markIntroSeen()
    -- if the write fails, the story just plays again next time
    love.filesystem.write(Constants.INTRO_SEEN_FILE, "1")
end
 
-- The intro with the story removed, leaving only the starting set choice.
-- Built from intro.ink so the choice labels and values stay in one place.
local function buildStartChoiceScript()
    local lines = { 'VAR origin = ""', "", "Choose your starting set.", "" }
    for line in love.filesystem.lines("scripts/intro.ink") do
        if line:match("^%s*%*") or line:match("^%s*~") then
            table.insert(lines, line)
        elseif line:match("^%s*%->") then
            table.insert(lines, line)
            table.insert(lines, "")
        end
    end
    return table.concat(lines, "\n")
end
 
--
-- Rounds ---------------------------------------------------------------------
--
 
-- The types in a wave, in random spawn order
local function buildSpawnQueue(size)
    local queue = {}
    for _, name in ipairs({ "shooter", "tank" }) do
        local t = Constants.ENEMY_TYPES[name]
        if round >= t.firstRound then
            local share = math.min(t.maxShare, t.share + t.shareStep * (round - t.firstRound))
            for _ = 1, math.max(1, math.floor(size * share + 0.5)) do table.insert(queue, name) end
        end
    end
    while #queue < size do table.insert(queue, "grunt") end
 
    for i = #queue, 2, -1 do
        local j = math.random(i)
        queue[i], queue[j] = queue[j], queue[i]
    end
    return queue
end
 
-- Sets up the next wave
local function startRound()
    round = round + 1
    waveSize = Constants.WAVE_BASE_SIZE + Constants.WAVE_SIZE_STEP * (round - 1)
    toSpawn = waveSize
    spawnQueue = buildSpawnQueue(waveSize)
    enemySpawnTimer = math.huge   -- the first enemy appears right away
    shootTimer = 0
 
    bullets = {}
    strikes = {}
    blasts = {}
    enemyShots = {}
    boulders = {}
    player.dashing = false
    player.screenFlashTimer = 0
end
 
-- Offers a new skill or an augment, asking which first when both are possible
local function startSkillReward()
    local canLearn = #unlearnedSkills() > 0
    local canAugment = #Skills.augmentOptions(player) > 0
 
    if canLearn and canAugment then
        local function route(id, label, text)
            return { id = id, label = label, text = text, noSiphon = true,
                     apply = function()
                         quietNextMenu = true      -- second step of the same reward
                         table.insert(pendingRewards, 1, id)
                     end }
        end
        startUpgrade({
            route("learn", "Learn a new skill", "You reach for something new."),
            route("augment", "Augment a skill you have", "You turn your focus inward."),
        }, "A greater power calls to you. Choose your path.")
        return true
    end
 
    if canLearn then table.insert(pendingRewards, 1, "learn")
    elseif canAugment then table.insert(pendingRewards, 1, "augment") end
    return false
end
 
-- Opens the next reward earned this round, or starts the next round when none are left
local function nextReward()
    while #pendingRewards > 0 do
        local reward = table.remove(pendingRewards, 1)
 
        if reward == "start_skill" then
            startUpgrade(pickStartingSkills(), "Choose your starting skill.")
            return
        elseif reward == "mastery" then
            local choices = pickMasteries()
            if #choices > 0 then
                startUpgrade(choices, "Your training bears fruit. Choose a mastery.")
                return
            end
        elseif reward == "skill" then
            if startSkillReward() then return end
        elseif reward == "learn" then
            startUpgrade(pickNewSkills(), "Choose a new skill.")
            return
        elseif reward == "augment" then
            startUpgrade(pickAugments(3), "Choose an augment.")
            return
        elseif reward == "minor" then
            startUpgrade(pickUpgrades(3), "Power surges through you. Choose your boon.")
            return
        elseif reward == "epic_relic" then
            local choices = {}
            for _, data in ipairs(Relics.pickChoices(player, "epic", 3)) do
                table.insert(choices, {
                    id = data.relic.id,
                    label = data.rarity.name .. " relic - " .. data.relic.name .. ": " .. data.relic.effect,
                    text = "The relic hums in your hand.",
                    color = data.rarity.color,
                    noSiphon = true,
                    apply = function() Relics.grant(player, data) end,
                })
            end
            startUpgrade(choices, "A powerful relic lies before you. Choose one.")
            return
        elseif reward == "relic" then
            local rewardData = Relics.rollRandom(player)
 
            if rewardData then
                Relics.grant(player, rewardData)
 
                startUpgrade({
                    {
                        id = "continue",
                        label = rewardData.rarity.name .. " relic - " .. rewardData.relic.name,
                        text = rewardData.relic.effect,
                        noSiphon = true,
                        apply = function() end,
                    }
                }, "You found a relic.")
                return
            end
        end
    end
 
    startRound()
    love.update = love.gameplay
end
 
local function finishRound()
    Records.addRound()
    if round % Constants.RELIC_EVERY_ROUNDS == 0 then
        table.insert(pendingRewards, "minor")
        table.insert(pendingRewards, "epic_relic")
    else
        table.insert(pendingRewards, "minor")
 
        if math.random() < Relics.CHANCE then
            table.insert(pendingRewards, "relic")
        end
    end
 
    -- every 10th round, up to 4 times
    if round % Constants.MASTERY_EVERY_ROUNDS == 0 and round <= Constants.MASTERY_EVERY_ROUNDS * Constants.MASTERY_MAX then
        table.insert(pendingRewards, "mastery")
    end
    damageNumbers = {}
    nextReward()
end
 
--
-- Input ----------------------------------------------------------------------
--
 
-- What each start menu button does
local function runMenuAction(action)
    if action == "start" then
        startGame()
    elseif action == "replay" then
        startGame()
        replayIntro = true
    elseif action == "tutorial" then
        love.update = love.tutorial
    elseif action == "records" then
        love.update = love.records
    elseif action == "quit" then
        love.event.quit()
    end
end

local function openMenu()
    Menu.reset()
    Menu.setStorySeen(hasSeenIntro())
    love.update = love.menu
end

function love.keypressed(key)
    -- mute and volume work on every screen
    if Music.keypressed(key) then return end

    --Game over: Enter starts a new run, Escape goes to the main menu
    if love.update == love.gameover then
        if key == "return" or key == "kpenter" then
            startGame()
        elseif key == "escape" then
            openMenu()
        end
        return
    end
 
    -- Tutorial: close it and return to the main menu
    if love.update == love.tutorial then
        if key == "escape" or key == "return" or key == "kpenter" or key == "t" then
            love.update = love.menu
        end
        return
    end

    if love.update == love.records then
        if key == "escape" or key == "return" or key == "kpenter" then
            love.update = love.menu
        end
        return
    end

    -- Main menu: W/S select, Enter or Space confirm, T opens the tutorial
    if love.update == love.menu then
        runMenuAction(Menu.keypressed(key))
        return
    end
    --Pause / resume 
    if key == "escape" or key == "tab" then
        if love.update == love.gameplay then
            love.update = love.paused
            pauseTab = "stats"
        elseif love.update == love.paused then
            love.update = love.gameplay
        end
        return
    end
    if love.update == love.paused then
        if key == "tab" or key == "left" or key == "right" or key == "a" or key == "d" then
            switchPauseTab()
        end
        return
    end
 
    if love.update == love.gameplay then
        if Constants.CAST_KEYS[key] then castSlot(Constants.CAST_KEYS[key]) end
        return
    end
 
    -- Dialogue controls (intro and upgrade screens)
    local inDialogue = (love.update == love.introDialogue or love.update == love.upgrade)
        and narrator:isOpen()
    if not inDialogue then return end
 
    if key == "space" or key == "return" then
        narrator:onAction()
        if not narrator:isOpen() then
            if love.update == love.upgrade then
                if pendingUpgrade then
                    -- checked first, and skipped on the conversion screen, so neither pays out Mana Siphon
                    local siphon = hasSkill("mana_siphon") and not pendingUpgrade.noSiphon
                    pendingUpgrade.apply()
                    pendingUpgrade = nil
                    if siphon then addPower("magic", 1) end
                end
                ignoreDash = true
                nextReward()
            else
                -- the intro just closed
                markIntroSeen()
                table.insert(pendingRewards, "start_skill")
                nextReward()
            end
        end
    elseif key == "w" then
        narrator:prevOption()
    elseif key == "s" then
        narrator:nextOption()
    end
end
 
function love.mousemoved(x, y)
    if love.update == love.menu then Menu.mousemoved(x, y) end
end

function love.mousepressed(x, y, button)
    if love.update == love.menu then
        runMenuAction(Menu.mousepressed(x, y, button))
    elseif love.update == love.records then
        if button == 1 then love.update = love.menu end
    elseif love.update == love.paused then
        if button == 1 then clickPauseTab(x, y) end
    elseif love.update == love.gameplay then
        if button == 1 or button == 2 then castSlot(button) end
    elseif button == 1 and (love.update == love.introDialogue or love.update == love.upgrade)
        and narrator:isOpen() and narrator:onClick(x, y) then
        love.keypressed("space")   -- confirm exactly as the keyboard does
    end
end
 
--
-- Setup ----------------------------------------------------------------------
--
 
function love.load()
    local function loadSpriteSheet(path, frameTime, layout)
        local image = love.graphics.newImage(path)
        local grid, frames, fw, fh
        local iw, ih = image:getDimensions()
 
        if layout == "fireball" then
            if iw > ih then
                fw, fh = iw / 2, ih
                grid = anim8.newGrid(fw, fh, iw, ih)
                frames = grid('1-2', 1)
            else
                fw, fh = iw, ih / 2
                grid = anim8.newGrid(fw, fh, iw, ih)
                frames = grid(1, '1-2')
            end
        elseif layout == "threeFrame" then
            fw, fh = iw / 2, ih / 2
            grid = anim8.newGrid(fw, fh, iw, ih)
            frames = grid('1-2', 1, 1, 2)
        else
            grid = anim8.newGrid(32, 32, iw, ih)
            frames = grid('1-2', 1, '1-2', 2)
        end
 
        return image, anim8.newAnimation(frames, frameTime), fw, fh
    end
 
    sti = require 'libraries/sti'
    narrator = require 'libraries/narrator'
    camera = require 'libraries/camera'
 
    math.randomseed(os.time())
 
    -- Names the save folder, so it doesn't depend on what the game folder is called
    love.filesystem.setIdentity("SiliconSorcery")
    Music.load()
    Records.load()
    cam = camera()
 
    -- Get the screen dimensions so we know where to spawn things
    screenWidth = love.graphics.getWidth()
    screenHeight = love.graphics.getHeight()
 
    gameMap = sti('maps/testMap.lua')
    gameMap:resize(love.graphics.getWidth() * 2, love.graphics.getHeight())
 
    -- Set custom cursor
    local customCursor = love.mouse.newCursor("sprites/cursor.png", 16, 16)
    love.mouse.setCursor(customCursor)
 
    local function newSprite(path)
        local image, animation = loadSpriteSheet(path, 0.2)
        return { image = image, animation = animation }
    end
 
    -- Keys match the skill pool names ("Wizard" and "Cybernetic")
    playerSprites = {
        starter    = newSprite("sprites/starter_wizard.png"),
        Wizard     = newSprite("sprites/wizard.png"),
        Cybernetic = newSprite("sprites/cyber_wizard.png"),
    }    
 
    cyborgImage, cyborgAnimation = loadSpriteSheet("sprites/cyborg.png", 0.2)
 
    fireballImage, fireballAnimation, fireballW, fireballH = loadSpriteSheet("sprites/fireball.png", 0.1, "fireball")
    bulletImage, bulletAnimation, bulletW, bulletH = loadSpriteSheet("sprites/simple_bullet.png", 0.1, "fireball")
    giantFireballImage, giantFireballAnimation, giantFireballW, giantFireballH =
        loadSpriteSheet("sprites/giant_fireball.png", 0.1, "fireball")
    bigHurtyImage, bigHurtyAnimation, bigHurtyW, bigHurtyH =
        loadSpriteSheet("sprites/big_hurty.png", 0.1, "threeFrame")
    mediumBulletImage, mediumBulletAnimation, mediumBulletW, mediumBulletH =
        loadSpriteSheet("sprites/mediumbullet.png", 0.1, "fireball")
 
    background = love.graphics.newImage("sprites/background.png")
    healthDropImage = love.graphics.newImage("sprites/potion.png")
 
    defaultFont = love.graphics.getFont()
    menuFont = love.graphics.newFont(24)
    hudFont = love.graphics.newFont(24)
    damageFont = love.graphics.newFont(14)
    playerDamageFont = love.graphics.newFont(24)
    tutorialFont = love.graphics.newFont(14)
 
    narrator:init()
 
    resetGame()
    openMenu()
end
 
--Resets everything that changes during a run
function resetGame()
    -- Set up the player
    player = {
        x = screenWidth / 2,
        y = screenHeight / 2,
        rotation = 0,
        speed = 200,
        radius = 16,
        hp = 150,                   -- current HP
        maxHp = 150,
        regen = 0,                  -- HP per second
        mana = 100,                 -- current mana
        maxMana = 100,              -- set by the class
        manaRegen = 5,              -- mana per second; set by the class
        defense = 0,                -- flat reduction from upgrades
        attackPower = 10,            -- flat attack added from upgrades
        magicPower = 10,             -- flat magic added from upgrades
        attackMult = 1.0,  -- 1.0 = 100%; scales attack power (bullets)
        magicMult = 1.0,   -- 1.0 = 100%; scales magic power (fireballs, cloak) and magic power
        damageReduction = 0,        -- 0 = 0% damage reduction
        attackSpeed = 1.0,          -- 1.0 = 100% attack speed
        castSpeed = 1.0,             -- 1.0 = 100% cast speed; 2.0 casts spells twice as often
 
        hitFlashTimer = 0,          -- Time left for hit flash effect
        invulnTimer = 0,            -- Time left before player can be hit again (after taking damage)
        screenFlashTimer = 0,       -- time left on the red screen flash from a hit
        screenFlashStrength = 1,    -- stronger at critical health
        --Upgrade variables
        skills = {},                -- learned skills, in order (see skills.lua)
        relics = {},                -- names of relics taken
        ownedRelics = {},            -- ids for duplicate prevention
        relicBonus = Relics.newBonus(),
        scrapCount = 0,
        -- Celestial Cloak
        cloakActive = false,
        cloakAuraTimer = 0,
        cloakExpiring = false,      -- true once the player has been hit while it was active
        cloakExpireTimer = 0,
        -- Arcane Orbit
        startingSkill = nil,        -- id of the skill picked at the start of the run
        hasOrbit = false,
        orbitAngle = 0,
        orbitHits = {},   -- one table per orb, filled as the orbs appear
        -- Armored Bullets
        armoredBullets = false,
        -- Spreading Plague
        hasPlague = false,
        plagueTimer = 0,
        -- Portal Jump
        portalBuffTimer = 0,
        -- Immolate
        hasImmolate = false,
        immolateTimer = 0,
        soulTimers = {},   -- one remaining-time entry per active +magic power stack
 
        -- Dash variables
        dashForce = 1200,    -- dash speed in pixels per second
        dashCooldown = 0,    -- timer until the next dash
        dashDelay = 1.0,     -- seconds between dashes
        dashing = false,     -- true while a dash is in progress
        dashDirX = 0,
        dashDirY = 0,
        dashRemaining = 0,   -- distance left to travel
 
        spriteKey = "starter",  -- which entry of playerSprites to draw
        class = "wizard",     -- set by the class choice in the intro
        weapon = "wand",      -- wand or gun; set by the class, and a skill may change it
        startWeapon = "wand", -- the class's weapon, shown at the root of the skill tree
    }
 
    -- Lists to keep track of all active objects on screen
    enemies = {}
    bullets = {}
    strikes = {}
    damageNumbers = {}
    blasts = {}
    enemyShots = {}
    boulders = {}
    spawnQueue = {}
    healthDrops = {}
 
    -- Timers for enemies
    enemySpawnTimer = 0
 
    -- Round progress; startRound() moves to round 1 when the intro closes
    round = 0
    waveSize = 0
    toSpawn = 0                 -- enemies of this wave that haven't appeared yet
    pendingRewards = {}
 
    shootTimer = 0
 
    score = 0
    Records.newRun()
    pendingUpgrade = nil
    ignoreDash = false
    replayIntro = false         -- set by the menu's "Replay story"
    pauseTab = "stats"
    Music.set("stop")     -- a new run starts the track from the beginning
end
 
local function spawnEnemy(kind, x, y)
    local enemyType = Constants.ENEMY_TYPES[kind]
    local newEnemy = {
        kind = kind,
        x = x,
        y = y,
        enemy_hp = (Constants.ENEMY_BASE_HP + Constants.ENEMY_HP_PER_ROUND * (round - 1)) * enemyType.hp,
        damage = (Constants.ENEMY_BASE_DAMAGE + math.floor((round - 1) / Constants.ROUNDS_PER_DAMAGE_POINT)) * enemyType.damage,
        speed = enemyType.speed * (1 + (math.random() * 2 - 1) * Constants.ENEMY_SPEED_VARIATION),
        -- only grunts flank and cut the player off
        flank = kind == "grunt" and (math.random() * 2 - 1) * Constants.ENEMY_MAX_FLANK or 0,
        lead = kind == "grunt" and math.random() * Constants.ENEMY_MAX_LEAD or 0,
        radius = enemyType.radius,
 
        -- shooters only
        entered = false,
        strafeDir = math.random() < 0.5 and -1 or 1,
        fireTimer = Constants.SHOOTER_FIRST_SHOT_MIN + math.random() * (Constants.SHOOTER_FIRE_INTERVAL - Constants.SHOOTER_FIRST_SHOT_MIN),
 
        -- tanks only
        onScreen = false,
        summonTimer = Constants.TANK_SUMMON_INTERVAL / 2,
        summonsLeft = Constants.TANK_MAX_SUMMONS,
        throwTimer = Constants.TANK_THROW_INTERVAL_MIN / 2,
 
        slowTimer = 0,                          -- time left on the frostbite slow
        hitFlash = 0,                           -- Time left for hit flash effect
        animation = cyborgAnimation:clone()     -- each enemy gets its own animation clock
    }
    newEnemy.animation:gotoFrame(math.random(1, 4)) -- so they don't all animate in sync
    table.insert(enemies, newEnemy)
end
 
local function throwBoulder(tank)
    table.insert(boulders, {
        fromX = tank.x,
        fromY = tank.y,
        x = player.x,           -- lands where the player is now, so moving dodges it
        y = player.y,
        damage = tank.damage * Constants.BOULDER_DAMAGE_MULT,
        timer = 0,
    })
end
 
local function updateBoulders(dt)
    for i = #boulders, 1, -1 do
        local rock = boulders[i]
        rock.timer = rock.timer + dt
        if rock.timer >= Constants.BOULDER_FLIGHT_TIME then
            if getDistance(player.x, player.y, rock.x, rock.y) < Constants.BOULDER_BLAST_RADIUS then
                hurtPlayer(rock.damage)
            end
            table.insert(blasts, { x = rock.x, y = rock.y, radius = Constants.BOULDER_BLAST_RADIUS,
                                   timer = Constants.PORTAL_BLAST_TIME, color = { 0.75, 0.55, 0.35 } })
            table.remove(boulders, i)
        end
    end
end
 
-- Summoning and throwing, for every tank that has walked on screen
local function updateTanks(dt)
    local summoners = {}
    for _, e in ipairs(enemies) do
        if e.kind == "tank" then
            e.onScreen = e.onScreen or (e.x >= 0 and e.x <= screenWidth and e.y >= 0 and e.y <= screenHeight)
            if e.onScreen then
                e.throwTimer = e.throwTimer - dt
                if e.throwTimer <= 0 then
                    e.throwTimer = Constants.TANK_THROW_INTERVAL_MIN
                        + math.random() * (Constants.TANK_THROW_INTERVAL_MAX - Constants.TANK_THROW_INTERVAL_MIN)
                    throwBoulder(e)
                end
 
                e.summonTimer = e.summonTimer - dt
                if e.summonTimer <= 0 and e.summonsLeft > 0 then
                    e.summonTimer = Constants.TANK_SUMMON_INTERVAL
                    e.summonsLeft = e.summonsLeft - 1
                    table.insert(summoners, e)
                end
            end
        end
    end
 
    -- added after the loop, since summoning grows the list being walked
    for _, tank in ipairs(summoners) do
        local start = math.random() * 2 * math.pi
        for i = 1, Constants.TANK_SUMMON_COUNT do
            local a = start + i * (2 * math.pi / Constants.TANK_SUMMON_COUNT)
            local reach = tank.radius + 24
            spawnEnemy("grunt", tank.x + math.cos(a) * reach, tank.y + math.sin(a) * reach)
            enemies[#enemies].summoned = true
            waveSize = waveSize + 1       -- keeps the round progress bar honest
        end
        table.insert(blasts, { x = tank.x, y = tank.y, radius = tank.radius + 30,
                               timer = Constants.PORTAL_BLAST_TIME, color = { 1, 0.3, 0.3 } })
    end
end
 
--
-- Update states --------------------------------------------------------------
--
 
function startGame()
    resetGame()
    love.update = love.introDialogue
end
 
function love.menu(dt)
    -- Menu input is handled in love.keypressed
end

function love.records(dt)
    -- Accomplishments input is handled in love.keypressed
end

-- Closing the game mid-run still keeps that run's kills
function love.quit()
    Records.save()
end

function love.tutorial(dt)
    -- Tutorial input is handled in love.keypressed
end
 
function love.gameover(dt)
    -- Game over input is handled in love.keypressed
end
 
function love.paused(dt)
    -- Paused input is handled in love.keypressed
end
 
function love.introDialogue(dt)
    if not narrator:isOpen() then
        narrator:startScript("intro", {
            -- nil makes the narrator read the full intro.ink
            content = hasSeenIntro() and not replayIntro and buildStartChoiceScript() or nil,
            observe = {
                -- the ink variable keeps its old name; "cyber" is the old value for the Gunslinger
                origin = function(value)
                    if value == "wizard" then
                        Classes.apply(player, "wizard")
                    elseif value == "gunslinger" or value == "cyber" then
                        Classes.apply(player, "gunslinger")
                    end
                end,
            },
        })
    end
    narrator:update(dt)
end
 
function love.upgrade(dt)
    -- Input is handled in love.keypressed
    narrator:update(dt)
end
 
function love.gameplay(dt)
    if player.hp <= 0 then
        Records.save()
        love.update = love.gameover
        return
    end
 
    playerSprites[player.spriteKey].animation:update(dt)
    fireballAnimation:update(dt)
    bulletAnimation:update(dt)
    giantFireballAnimation:update(dt)
    bigHurtyAnimation:update(dt)
    mediumBulletAnimation:update(dt)
 
    -- Update the hit flash timer
    if player.hitFlashTimer > 0 then
        player.hitFlashTimer = player.hitFlashTimer - dt
    end
 
    if player.screenFlashTimer > 0 then
        player.screenFlashTimer = player.screenFlashTimer - dt
    end
 
    -- Update the invulnerability timer
    if player.invulnTimer > 0 then
        player.invulnTimer = player.invulnTimer - dt
    end
 
    updateCharges(dt)
    updateCloak(dt)
    updateImmolate(dt)
    updateOrbit(dt)
    updateStrikes(dt)
    updatePlague(dt)
    updateBlasts(dt)
    updateSoulSiphon(dt)
    updateMana(dt)
 
    if player.portalBuffTimer > 0 then player.portalBuffTimer = player.portalBuffTimer - dt end
    
    updateDamageNumbers(dt)
    
    -- Health regeneration
    if player.regen > 0 and not skillOn("soul_siphon") then
        player.hp = math.min(player.maxHp, player.hp + player.regen * dt)
    end
 
    -- Keep track of player rotation based on mouse position
    local mouseX, mouseY = love.mouse.getPosition()
    player.rotation = math.atan2(mouseY - player.y, mouseX - player.x)
 
    -- Player movement
    local moveX, moveY = 0, 0
    if love.keyboard.isDown("w", "up") then moveY = moveY - 1 end
    if love.keyboard.isDown("s", "down") then moveY = moveY + 1 end
    if love.keyboard.isDown("a", "left") then moveX = moveX - 1 end
    if love.keyboard.isDown("d", "right") then moveX = moveX + 1 end
 
    local moveLength = math.sqrt(moveX^2 + moveY^2)
    if moveLength > 0 then
        moveX = moveX / moveLength
        moveY = moveY / moveLength
    end
 
    player.x = player.x + (moveX * player.speed * dt)
    player.y = player.y + (moveY * player.speed * dt)
 
    -- Dash toward the mouse, stopping at the cursor if it's closer than the max distance
    if player.dashCooldown > 0 then
        player.dashCooldown = player.dashCooldown - dt
    end
    if not love.keyboard.isDown("space") then
        ignoreDash = false
    end
 
    if love.keyboard.isDown("space") and not ignoreDash
        and not player.dashing and player.dashCooldown <= 0 then
        local dx, dy = mouseX - player.x, mouseY - player.y
        local dist = math.sqrt(dx * dx + dy * dy)
 
        if dist > 1 then  -- ignore the dash if the cursor is right on top of the player
            local travel = math.min(dist, Constants.MAX_DASH_DISTANCE)
            if hasSkill("portal_jump") then
                -- teleport straight to the cursor (or the max distance toward it)
                player.x = math.max(0, math.min(player.x + dx / dist * travel, screenWidth - player.radius))
                player.y = math.max(0, math.min(player.y + dy / dist * travel, screenHeight - player.radius))
                player.dashCooldown = getDashCooldown()
                portalBlast()
                if hasSkill("rapid_boots") then fireBulletVolley() end
            else
                player.dashing = true
                player.dashDirX = dx / dist
                player.dashDirY = dy / dist
                player.dashRemaining = travel
                player.dashCooldown = getDashCooldown()
            end
        end
    end
 
    if player.dashing then
        local step = math.min(player.dashForce * dt, player.dashRemaining)
        player.x = player.x + player.dashDirX * step
        player.y = player.y + player.dashDirY * step
        player.dashRemaining = player.dashRemaining - step
 
        if player.dashRemaining <= 0 then
            player.dashing = false
            --with Rapid-fire Boots, fire bullets at the closest enemy after dashing
            if hasSkill("rapid_boots") then
                fireBulletVolley()
            end
        end
    end
 
    -- Keep player on screen
    player.x = math.max(0, math.min(player.x, screenWidth - player.radius))
    player.y = math.max(0, math.min(player.y, screenHeight - player.radius))
 
    updateHealthDrops(dt)
 
    -- Spawn the rest of this wave
    enemySpawnTimer = enemySpawnTimer + dt
    if toSpawn > 0 and enemySpawnTimer >= getSpawnInterval() then
        enemySpawnTimer = 0
        toSpawn = toSpawn - 1
 
        -- Randomize which side the enemies come from
        local side = math.random(1, 4)
        local spawnX, spawnY
 
        local kind = table.remove(spawnQueue) or "grunt"
        local enemyType = Constants.ENEMY_TYPES[kind]
        local margin = 14 + enemyType.radius   -- far enough out that big enemies don't pop into view
 
        if side == 1 then       -- Top
            spawnX = math.random(0, screenWidth)
            spawnY = -margin
        elseif side == 2 then   -- Bottom
            spawnX = math.random(0, screenWidth)
            spawnY = screenHeight + margin
        elseif side == 3 then   -- Left
            spawnX = -margin
            spawnY = math.random(0, screenHeight)
        else                    -- Right
            spawnX = screenWidth + margin
            spawnY = math.random(0, screenHeight)
        end
 
        spawnEnemy(kind, spawnX, spawnY)
    end
 
    -- Enemy movement
    local playerVX, playerVY = moveX * player.speed, moveY * player.speed
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        e.animation:update(dt)
 
        -- Update the hit flash timer
        if e.hitFlash > 0 then
            e.hitFlash = math.max(0, e.hitFlash - dt)
        end
 
        local speedMult = 1
        if e.slowTimer > 0 then
            e.slowTimer = e.slowTimer - dt
            speedMult = Constants.FROST_SLOW_MULT
        end
 
        if e.kind == "shooter" then
            updateShooter(e, dt, e.speed * speedMult)
        else
            -- 0 when close (charge straight in), 1 when far (flank and cut the player off)
            local spread = (getDistance(player.x, player.y, e.x, e.y) - Constants.ENEMY_COMMIT_DIST)
                / (Constants.ENEMY_FLANK_DIST - Constants.ENEMY_COMMIT_DIST)
            spread = math.max(0, math.min(1, spread))
 
            local targetX = math.max(0, math.min(screenWidth, player.x + playerVX * e.lead * spread))
            local targetY = math.max(0, math.min(screenHeight, player.y + playerVY * e.lead * spread))
            local angle = math.atan2(targetY - e.y, targetX - e.x) + e.flank * spread
            e.x = e.x + math.cos(angle) * e.speed * speedMult * dt
            e.y = e.y + math.sin(angle) * e.speed * speedMult * dt
        end
    end
 
    separateEnemies()
 
    -- Contact damage
    for _, e in ipairs(enemies) do
        if getDistance(player.x, player.y, e.x, e.y) < player.radius + e.radius then
            hurtPlayer(e.damage)
        end
    end
 
    updateEnemyShots(dt)
    updateTanks(dt)
    updateBoulders(dt)
 
    -- Automatic shooting toward the mouse
    shootTimer = shootTimer + dt
    if shootTimer >= Constants.BASE_SHOOT_RATE / player.attackSpeed then
        shootTimer = 0
 
        local aimAngle = math.atan2(mouseY - player.y, mouseX - player.x)
        local mods = Skills.mods(player, "basic")
        local angles = fanAngles(aimAngle, 1 + mods.projectiles, math.rad(10))
 
        -- Extra Arms: more shots out to either side, 30 degrees and then wider
        local arms = Skills.find(player, "extra_arms")
        if arms then
            for i = 1, 2 + arms.augments.projectile do
                local side = (i % 2 == 1) and -1 or 1
                table.insert(angles, aimAngle + side * math.rad(30 + 15 * math.floor((i - 1) / 2)))
            end
        end
 
        for _, a in ipairs(angles) do
            addProjectile(Classes.weapons[player.weapon].projectile, player.x, player.y, a, 400, 5, mods.damage)
        end
    end
 
    -- Movement of bullets + enemy collision
    for b_idx = #bullets, 1, -1 do
        local b = bullets[b_idx]
 
        if b.kind == "giant_fireball" then
            -- Move, but never past the point the mouse was at
            local step = math.min(b.speed * dt, b.travelRemaining)
            b.x = b.x + b.dx * step
            b.y = b.y + b.dy * step
            b.travelRemaining = b.travelRemaining - step
 
            -- Damage every enemy it passes through, once each
            for e_idx = #enemies, 1, -1 do
                local e = enemies[e_idx]
                if not b.hitEnemies[e]
                    and getDistance(b.x, b.y, e.x, e.y) < b.radius + e.radius then
                    b.hitEnemies[e] = true
                    damageEnemy(e_idx, getProjectileDamage(b), b.stat)
                end
            end
 
            -- Burst when it reaches the target point or the edge of the screen
            local atEdge = b.x <= 0 or b.x >= screenWidth or b.y <= 0 or b.y >= screenHeight
            if b.travelRemaining <= 0 or atEdge then
                b.x = math.max(0, math.min(screenWidth, b.x))   -- keep the ring on screen
                b.y = math.max(0, math.min(screenHeight, b.y))
                spawnFireballRing(b, nil)
                table.remove(bullets, b_idx)
            end
 
        elseif b.kind == "piercing_round" then
            local step = math.min(b.speed * dt, b.travelRemaining)
            b.x = b.x + b.dx * step
            b.y = b.y + b.dy * step
            b.travelRemaining = b.travelRemaining - step
 
            -- Damage every enemy it passes through, once each
            for e_idx = #enemies, 1, -1 do
                local e = enemies[e_idx]
                if not b.hitEnemies[e]
                    and getDistance(b.x, b.y, e.x, e.y) < b.radius + e.radius then
                    b.hitEnemies[e] = true
                    damageEnemy(e_idx, getProjectileDamage(b), b.stat)
                end
            end
 
            local offScreen = b.x < 0 or b.x > screenWidth or b.y < 0 or b.y > screenHeight
            if b.travelRemaining <= 0 or offScreen then
                table.remove(bullets, b_idx)
            end
        else
            b.x = b.x + b.dx * b.speed * dt
            b.y = b.y + b.dy * b.speed * dt
 
            -- Remove bullet if it goes off screen
            if b.x < 0 or b.x > screenWidth or b.y < 0 or b.y > screenHeight then
                table.remove(bullets, b_idx)
            else
                local hit = false
                for e_idx = #enemies, 1, -1 do
                    local e = enemies[e_idx]
                    -- skip the enemy a fireball came from and any enemy this bullet already hit
                    if e ~= b.ignoreEnemy
                        and not (b.hitEnemies and b.hitEnemies[e])
                        and getDistance(b.x, b.y, e.x, e.y) < b.radius + e.radius then
                        -- Pulse Cannon: bullets split into 2 fireballs on impact
                        if b.kind == "bullet" and skillOn("pulse_cannon") then
                            spawnPulseFireballs(b, e)
                        end
 
                        -- Frostbite: icicles slow the enemy they hit
                        if b.kind == "icicle" then
                            e.slowTimer = Constants.FROST_SLOW_DURATION
                        end
 
                        damageEnemy(e_idx, getProjectileDamage(b), b.stat)
                        hit = true
 
                        -- Ricochet: redirect to the next closest unhit enemy instead of vanishing
                        if b.kind == "bullet" and hasSkill("ricochet") then
                            b.hitEnemies = b.hitEnemies or {}
                            b.hitEnemies[e] = true
                            b.bounces = b.bounces or 0
                            local mods = Skills.mods(player, "ricochet")
                            local basicDamage = Skills.mods(player, "basic").damage
                            b.ricochetDamageMult = b.ricochetDamageMult or b.damageMult or 1
 
                            if b.bounces < Constants.RICOCHET_BOUNCES + mods.projectiles then
                                local target = findRicochetTarget(b)
                                if target then
                                    local a = math.atan2(target.y - b.y, target.x - b.x)
                                    b.dx, b.dy, b.angle = math.cos(a), math.sin(a), a
                                    b.bounces = b.bounces + 1
                                    b.damageMult = b.ricochetDamageMult * Constants.RICOCHET_DAMAGE_MULT
                                        * mods.damage / basicDamage
                                    hit = false   -- keep the bullet alive
                                end
                            end
                        end
                        break
                    end
                end
                if hit then
                    table.remove(bullets, b_idx)
                end
            end
        end
    end
 
    -- Wave cleared (a player who died on this frame gets the game over screen instead)
    if player.hp > 0 and toSpawn == 0 and #enemies == 0 then
        finishRound()
    end
end
 
--
-- Drawing --------------------------------------------------------------------
--
 
function UI.printShadowed(text, y)
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.printf(text, 2, y + 2, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(text, 0, y, screenWidth, "center")
end
 
function UI.drawMenu()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(background, 0, 0, 0,
        screenWidth / background:getWidth(),
        screenHeight / background:getHeight())
    Menu.draw(menuFont)
    love.graphics.setFont(defaultFont)
    printShadowed("W / S to choose, Enter or click to confirm", screenHeight - 30)
end
 
function UI.drawTutorial()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(background, 0, 0, 0,
        screenWidth / background:getWidth(),
        screenHeight / background:getHeight())
    love.graphics.setColor(0, 0, 0, 0.82)
    love.graphics.rectangle("fill", 30, 20, screenWidth - 60, screenHeight - 40, 8, 8)
 
    local x, w = 55, screenWidth - 110
    local y = 25
 
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setFont(menuFont)
    love.graphics.printf("TUTORIAL", 0, y, screenWidth, "center")
    y = y + 42
    love.graphics.setFont(tutorialFont)
 
    local function heading(text)
        love.graphics.setColor(0.6, 0.85, 1, 1)
        love.graphics.print(text, x, y)
        y = y + tutorialFont:getHeight() + 4
    end
 
    local function entry(name, desc)
        local _, lines = tutorialFont:getWrap(name .. ": " .. desc, w)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf({ { 1, 0.85, 0.4 }, name .. ": ", { 1, 1, 1 }, desc }, x, y, w, "left")
        y = y + tutorialFont:getHeight() * #lines + 4
    end
 
    heading("CONTROLS")
    entry("Move", "WASD.")
    entry("Aim and attack", "Aim with the mouse. You attack automatically toward your cursor.")
    entry("Dash", "Space dashes toward your cursor, stopping there if it is close. It has a short cooldown.")
    entry("Cast skills", "Left click, right click, Q, R and F (or 1 to 5) cast your active skills at the cursor.")
    entry("Pause", "Escape or E pauses and shows your stats and skill tree. Tab switches between them.")
    entry("Dialogue", "Click a choice, or use W and S then Space or Enter.")
    entry("Music", "M mutes. The - and = keys change the volume.")
 
    y = y + 8
    heading("UPGRADES")
    entry("Rounds", "Defeat every enemy to clear the round and choose 1 of 3 upgrades. Enemies sometimes drop potions that heal; they vanish if left too long.")
    entry("Skills", "After every 5th round, learn a new skill or augment one you have. Actives are cast by you; passives are always on.")
    entry("Relics", "Clearing a round sometimes offers a relic, which boosts every skill with a matching tag.")
 
    y = y + 8
    heading("STATS")
    entry("Health", "You lose when it reaches 0. Health regen restores some every second.")
    entry("Armor", "Flat damage removed from every hit, after damage reduction. Hits always deal at least 1.")
    entry("Damage reduction", "Percent of incoming damage ignored, up to 95%.")
    entry("Physical and magic power", "The base damage of physical and magic attacks. Multipliers add a percent bonus.")
    entry("Attack and cast speed", "How fast you fire your basic attack, and how fast your spells recharge.")
 
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.printf("Press Escape to return", 0, screenHeight - 40, screenWidth, "center")
 
    love.graphics.setFont(defaultFont)
    love.graphics.setColor(1, 1, 1, 1)
end
 
-- The two pause screens and where their tab buttons sit
UI.pauseTabs = {
    { id = "stats", name = "Stats", x = 36, w = 80 },
    { id = "tree", name = "Skill tree", x = 122, w = 100 },
}
UI.pauseTabY, UI.pauseTabH = 20, 24
 
function switchPauseTab()
    pauseTab = pauseTab == "stats" and "tree" or "stats"
end
 
function clickPauseTab(x, y)
    for _, tab in ipairs(UI.pauseTabs) do
        if x >= tab.x and x <= tab.x + tab.w and y >= UI.pauseTabY and y <= UI.pauseTabY + UI.pauseTabH then
            pauseTab = tab.id
        end
    end
end
 
-- One box per active skill: its key, name, and how far it has recharged
function drawSkillBar()
    local actives = activeSkills()
    local w, h, gap = 66, 36, 6
    local x = (screenWidth - (#actives * (w + gap) - gap)) / 2
    local y = screenHeight - 28 - h - 6
 
    love.graphics.setFont(defaultFont)
    for i, s in ipairs(actives) do
        local ready = s.charge >= 1
        love.graphics.setColor(0.1, 0.1, 0.15, 0.85)
        love.graphics.rectangle("fill", x, y, w, h, 4, 4)
        love.graphics.setColor(0.25, 0.55, 0.9, ready and 0.9 or 0.45)
        love.graphics.rectangle("fill", x, y + h * (1 - s.charge), w, h * s.charge)
        love.graphics.setColor(1, 1, 1, ready and 1 or 0.4)
        love.graphics.rectangle("line", x, y, w, h, 4, 4)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf(Skills.byId[s.id].short, x, y + 3, w, "center")
        love.graphics.printf(Constants.CAST_LABELS[i], x, y + 19, w, "center")
 
        if not Skills.weaponOk(player, s.id) then
            -- wrong weapon: darkened and crossed out
            love.graphics.setColor(0, 0, 0, 0.6)
            love.graphics.rectangle("fill", x, y, w, h, 4, 4)
            love.graphics.setColor(0.9, 0.2, 0.2, 0.9)
            love.graphics.line(x + 4, y + 4, x + w - 4, y + h - 4)
            love.graphics.line(x + w - 4, y + 4, x + 4, y + h - 4)
        elseif player.mana < (Skills.byId[s.id].manaCost or 0) then
            -- not enough mana: red outline
            love.graphics.setColor(0.9, 0.2, 0.2, 0.9)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", x, y, w, h, 4, 4)
            love.graphics.setLineWidth(1)
        end
        x = x + w + gap
    end
    love.graphics.setColor(1, 1, 1, 1)
end
 
function drawPauseMenu()
    -- Dim the frozen game underneath
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)
 
    local boxW, boxH = 760, 580
    local boxX = (screenWidth - boxW) / 2
    local boxY = (screenHeight - boxH) / 2
    love.graphics.setColor(0.1, 0.1, 0.15, 0.95)
    love.graphics.rectangle("fill", boxX, boxY, boxW, boxH, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("line", boxX, boxY, boxW, boxH, 8, 8)
 
    love.graphics.setFont(menuFont)
    love.graphics.printf("PAUSED", boxX, boxY + 10, boxW, "center")
    love.graphics.setFont(defaultFont)
 
    for _, tab in ipairs(UI.pauseTabs) do
        local selected = tab.id == pauseTab
        love.graphics.setColor(0.25, 0.55, 0.9, selected and 0.9 or 0.15)
        love.graphics.rectangle("fill", tab.x, UI.pauseTabY, tab.w, UI.pauseTabH, 5, 5)
        love.graphics.setColor(1, 1, 1, selected and 1 or 0.6)
        love.graphics.rectangle("line", tab.x, UI.pauseTabY, tab.w, UI.pauseTabH, 5, 5)
        love.graphics.printf(tab.name, tab.x, UI.pauseTabY + 5, tab.w, "center")
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    local footer = "Tab or Left / Right to switch screens  -  Escape or E to resume"
    if pauseTab == "tree" then
        Progression.draw(player, boxX, boxY + 45, boxW)
        love.graphics.printf(footer, boxX, boxY + boxH - 22, boxW, "center")
        return
    end
 
    local function pct(x) return fmt(x * 100) .. "%" end
 
    local stats = {
        "Health: " .. math.floor(math.max(0, player.hp)) .. " / " .. fmt(player.maxHp),
        string.format("Health regen: %.1f HP/s", player.regen),
        "Mana: " .. math.floor(player.mana) .. " / " .. fmt(getManaCap())
            .. (Skills.reservedFraction(player) > 0 and (" (" .. fmt(player.maxMana) .. " max, "
                .. fmt(Skills.reservedFraction(player) * 100) .. "% reserved)") or ""),
        string.format("Mana regen: %.1f per second", player.manaRegen),
        "Speed: " .. pct(player.speed / Constants.BASE_SPEED),
        "",
        "Defense",
        "    Armor: " .. fmt(player.defense),
        "    Damage reduction: " .. pct(getDamageReduction()),
        "",
        "Damage",
        "    Physical power: " .. fmt(player.attackPower + (player.armoredBullets and player.defense or 0)),
        "    Physical multiplier: " .. pct(player.attackMult),
        "    Magic power: " .. fmt(player.magicPower + #player.soulTimers * Constants.SOUL_SIPHON_POWER),
        "    Magic multiplier: " .. pct(player.magicMult),
        "    Attack speed: " .. pct(player.attackSpeed),
        "    Cast speed: " .. pct(player.castSpeed),
        "",
        "Relics (" .. #player.relics .. ")",
    }
    local bonus = player.relicBonus
    local function relicLine(value, text)
        if value > 0.0001 then table.insert(stats, "    " .. text) end
    end
    for _, tag in ipairs({ "all", "magic", "physical", "projectile" }) do
        relicLine(bonus.damage[tag], "+" .. pct(bonus.damage[tag]) .. " " .. tag .. " damage")
    end
    relicLine(bonus.area, "+" .. pct(bonus.area) .. " skill size")
    relicLine(1 - bonus.cooldown, pct(1 - bonus.cooldown) .. " shorter cooldowns")
    relicLine(bonus.projectiles, "+" .. bonus.projectiles .. " projectile")
 
    for i, line in ipairs(stats) do
        love.graphics.print(line, boxX + 24, boxY + 55 + (i - 1) * 18)
    end
 
    -- Skills, actives first: name and tags, then any augments on a second line
    local x, y = boxX + 270, boxY + 45
    local width = boxW - 270 - 16
    local augmentNames = { damage = "damage", area = "size", cooldown = "cooldown", projectile = "projectile", stat = "boost" }
 
    local function section(kind, title)
        love.graphics.setColor(0.6, 0.85, 1, 1)
        love.graphics.print(title, x, y)
        y = y + 16
        love.graphics.setColor(1, 1, 1, 1)
        local slot, count = 0, 0
        for _, s in ipairs(player.skills) do
            local def = Skills.byId[s.id]
            if def.type == kind then
                slot, count = slot + 1, count + 1
                local line = def.name
                if kind == "active" then line = Constants.CAST_LABELS[slot] .. "  " .. line end
                love.graphics.print(line, x, y)
                love.graphics.setColor(0.65, 0.65, 0.7, 1)
                love.graphics.printf(table.concat(def.tags, ", "), x, y, width, "right")
                y = y + 15
 
                local augments = {}
                for _, key in ipairs({ "projectile", "damage", "area", "cooldown", "stat" }) do
                    if s.augments[key] > 0 then
                        table.insert(augments, augmentNames[key] .. " x" .. s.augments[key])
                    end
                end
                if #augments > 0 then
                    love.graphics.setColor(1, 0.85, 0.4, 1)
                    love.graphics.print("augments: " .. table.concat(augments, ", "), x + 16, y)
                    y = y + 15
                end
                love.graphics.setColor(1, 1, 1, 1)
            end
        end
        if count == 0 then
            love.graphics.print("(none yet)", x, y)
            y = y + 15
        end
        y = y + 8
    end
 
    section("active", "Active skills")
    section("passive", "Passive skills")
 
    love.graphics.printf(footer, boxX, boxY + boxH - 22, boxW, "center")
end
 
function UI.drawScreen()
    love.graphics.setFont(defaultFont)
 
    --draw game over screen if player is dead
    if love.update == love.gameover then
        love.graphics.clear(0, 0, 0)
        love.graphics.setColor(1, 0, 0)
        love.graphics.printf("GAME OVER", 0, screenHeight / 2 - 30, screenWidth, "center")
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("Reached round " .. round .. "  -  Kills: " .. score, 0, screenHeight / 2, screenWidth, "center")
        love.graphics.printf("Press Enter for a new run, or Escape for the main menu", 0, screenHeight / 2 + 30, screenWidth, "center")
        return
    end
    --draw main menu if in main menu state
    if love.update == love.menu then
        UI.drawMenu()
        return
    end
    if love.update == love.records then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(background, 0, 0, 0,
            screenWidth / background:getWidth(),
            screenHeight / background:getHeight())
        Records.draw(menuFont, tutorialFont)
        return
    end
    -- draw tutorial if in tutorial state
    if love.update == love.tutorial then
        UI.drawTutorial()
        return
    end
 
    love.graphics.setColor(1, 1, 1, 1)
 
    cam:attach()
        gameMap:drawLayer(gameMap.layers["Ground"])
        gameMap:drawLayer(gameMap.layers["Trees"])
    cam:detach()
 
    -- Boulder landing spots, filling in as the rock comes down
    for _, rock in ipairs(boulders) do
        local p = rock.timer / Constants.BOULDER_FLIGHT_TIME
        love.graphics.setColor(0.8, 0.1, 0.1, 0.15)
        love.graphics.circle("fill", rock.x, rock.y, Constants.BOULDER_BLAST_RADIUS)
        love.graphics.setColor(0.8, 0.1, 0.1, 0.35)
        love.graphics.circle("fill", rock.x, rock.y, Constants.BOULDER_BLAST_RADIUS * p)
        love.graphics.setColor(0.8, 0.1, 0.1, 0.9)
        love.graphics.circle("line", rock.x, rock.y, Constants.BOULDER_BLAST_RADIUS)
    end
 
    -- Orbital Strike warning circles
    for _, s in ipairs(strikes) do
        if not s.landed then
            local p = s.timer / Constants.ORBITAL_FALL_TIME
            love.graphics.setColor(0, 0, 0, 0.25 + 0.3 * p)   -- gets darker as the strike nears
            love.graphics.circle("fill", s.x, s.y, s.radius)
            love.graphics.setColor(0, 0, 0, 0.8)
            love.graphics.circle("line", s.x, s.y, s.radius)
        end
    end
 
    -- Celestial Cloak damage radius
    if player.cloakActive then
        local radius = Constants.CLOAK_RADIUS * Skills.mods(player, "celestial_cloak").area
        love.graphics.setColor(Constants.CLOAK_TINT[1], Constants.CLOAK_TINT[2], Constants.CLOAK_TINT[3], 0.15)
        love.graphics.circle("fill", player.x, player.y, radius)
        love.graphics.setColor(Constants.CLOAK_TINT[1], Constants.CLOAK_TINT[2], Constants.CLOAK_TINT[3], 0.6)
        love.graphics.circle("line", player.x, player.y, radius)
    end
 
    drawHealthDrops()
 
    -- Immolate radius
    if skillOn("immolate") then
        local r = getImmolateRadius()
        love.graphics.setColor(Constants.IMMOLATE_COLOR[1], Constants.IMMOLATE_COLOR[2], Constants.IMMOLATE_COLOR[3], 0.12)
        love.graphics.circle("fill", player.x, player.y, r)
        love.graphics.setColor(Constants.IMMOLATE_COLOR[1], Constants.IMMOLATE_COLOR[2], Constants.IMMOLATE_COLOR[3], 0.6)
        love.graphics.circle("line", player.x, player.y, r)
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Draw player (light blue while the cloak is active, red flash on top when hit)
    local flash = player.hitFlashTimer / Constants.HIT_FLASH_TIME
    local tr, tg, tb = 1, 1, 1
    if player.cloakActive then tr, tg, tb = Constants.CLOAK_TINT[1], Constants.CLOAK_TINT[2], Constants.CLOAK_TINT[3] end
    love.graphics.setColor(tr, tg * (1 - 0.8 * flash), tb * (1 - 0.8 * flash), 1)
    local sprite = playerSprites[player.spriteKey]
    sprite.animation:draw(sprite.image, player.x, player.y, 0, 1.5, 1.5, 16, 16)
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Arcane Orbit orbs (giant fireball sprite as a placeholder)
    if skillOn("arcane_orbit") then
        love.graphics.setColor(1, 1, 1, 1)
        local orbScale = Constants.ORBIT_SPRITE_SCALE * Skills.mods(player, "arcane_orbit").area
        for _, orb in ipairs(getOrbPositions()) do
            giantFireballAnimation:draw(giantFireballImage, orb.x, orb.y, 0,
                orbScale, orbScale, giantFireballW / 2, giantFireballH / 2)
        end
    end
 
    -- Draw enemies (light blue while slowed, red flash on top when hit)
    for _, e in ipairs(enemies) do
        local flash = e.hitFlash / Constants.HIT_FLASH_TIME
        local r, g, b = 1, 1, 1
        if e.poisoned and e.slowTimer > 0 then r, g, b = 0.3, 0.9, 0.9        -- poisoned and slowed: teal
        elseif e.poisoned then r, g, b = 0.5, 1, 0.5                          -- poisoned: green
        elseif e.slowTimer > 0 then r, g, b = 0.35, 0.6, 1 end                -- slowed: blue
        local enemyType = Constants.ENEMY_TYPES[e.kind]
        local tint = enemyType.tint
        local scale = 1.5 * enemyType.radius / Constants.ENEMY_TYPES.grunt.radius
        love.graphics.setColor(r * tint[1], g * tint[2] * (1 - 0.8 * flash), b * tint[3] * (1 - 0.8 * flash), 1)
        e.animation:draw(cyborgImage, e.x, e.y, 0, scale, scale, 16, 16)
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Enemy shots: red orbs with a pale core
    for _, shot in ipairs(enemyShots) do
        love.graphics.setColor(0.9, 0.1, 0.2, 1)
        love.graphics.circle("fill", shot.x, shot.y, Constants.ENEMY_SHOT_RADIUS)
        love.graphics.setColor(1, 0.85, 0.85, 1)
        love.graphics.circle("fill", shot.x, shot.y, Constants.ENEMY_SHOT_RADIUS * 0.4)
    end
 
    -- Boulders in the air, arcing from the tank to the landing spot
    for _, rock in ipairs(boulders) do
        local p = rock.timer / Constants.BOULDER_FLIGHT_TIME
        local x = rock.fromX + (rock.x - rock.fromX) * p
        local y = rock.fromY + (rock.y - rock.fromY) * p - math.sin(p * math.pi) * Constants.BOULDER_ARC_HEIGHT
        love.graphics.setColor(0.35, 0.27, 0.22, 1)
        love.graphics.circle("fill", x, y, 18, 7)
        love.graphics.setColor(0.55, 0.45, 0.36, 1)
        love.graphics.circle("fill", x - 4, y - 5, 8, 5)
        love.graphics.setColor(0, 0, 0, 1)
        love.graphics.circle("line", x, y, 18, 7)
    end
 
    -- Draw bullets (yellow)
    love.graphics.setColor(1, 1, 1, 1)
    for _, b in ipairs(bullets) do
        if b.kind == "bullet" then
            bulletAnimation:draw(bulletImage, b.x, b.y, b.angle, 1, 1, bulletW / 2, bulletH / 2)
        elseif b.kind == "giant_fireball" then
            giantFireballAnimation:draw(giantFireballImage, b.x, b.y, b.angle, b.scale, b.scale, giantFireballW / 2, giantFireballH / 2)
        elseif b.kind == "icicle" then
            love.graphics.setColor(0.35, 0.6, 1, 1)  -- light blue, so they read as ice
            giantFireballAnimation:draw(giantFireballImage, b.x, b.y, b.angle, b.scale, b.scale, giantFireballW / 2, giantFireballH / 2)
            love.graphics.setColor(1, 1, 1, 1)
        elseif b.kind == "piercing_round" then
            mediumBulletAnimation:draw(mediumBulletImage, b.x, b.y, b.angle, 1, 1, mediumBulletW / 2, mediumBulletH / 2)
        else
            fireballAnimation:draw(fireballImage, b.x, b.y, b.angle, 1, 1, fireballW / 2, fireballH / 2)
        end
    end
 
    -- Orbital Strike: falling sprite, then the blast flash
    for _, s in ipairs(strikes) do
        if s.landed then
            local a = s.blastTimer / Constants.ORBITAL_BLAST_TIME
            love.graphics.setColor(1, 0.7, 0.2, 0.6 * a)
            love.graphics.circle("fill", s.x, s.y, s.radius)
        else
            local p = s.timer / Constants.ORBITAL_FALL_TIME
            local startY = -bigHurtyW * Constants.ORBITAL_SPRITE_SCALE   -- once rotated, its width is the vertical length
            local y = startY + (s.y - startY) * p * p
            love.graphics.setColor(1, 1, 1, 1)
            bigHurtyAnimation:draw(bigHurtyImage, s.x, y, math.pi / 2, Constants.ORBITAL_SPRITE_SCALE, Constants.ORBITAL_SPRITE_SCALE, bigHurtyW / 2, bigHurtyH / 2)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    for _, bl in ipairs(blasts) do
        local a = bl.timer / Constants.PORTAL_BLAST_TIME
        love.graphics.setColor(bl.color[1], bl.color[2], bl.color[3], 0.35 * a)
        love.graphics.circle("fill", bl.x, bl.y, bl.radius)
        love.graphics.setColor(bl.color[1], bl.color[2], bl.color[3], 0.9 * a)
        love.graphics.circle("line", bl.x, bl.y, bl.radius)
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Floating damage numbers (blue for magic, red for physical)
    love.graphics.setFont(damageFont)
    for _, n in ipairs(damageNumbers) do
        if n.stat ~= "player" and n.stat ~= "heal" then
            local alpha = 1 - (n.timer / Constants.DAMAGE_NUMBER_TIME)
            local c = (n.stat == "magic") and Constants.MAGIC_NUMBER_COLOR or Constants.PHYSICAL_NUMBER_COLOR
            love.graphics.setColor(0, 0, 0, alpha * 0.8)              -- shadow, so the number reads on any background
            love.graphics.print(n.text, n.x + 1, n.y + 1)
            love.graphics.setColor(c[1], c[2], c[3], alpha)
            love.graphics.print(n.text, n.x, n.y)
        end
    end
    love.graphics.setFont(defaultFont)
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Red flash when hit, stronger at critical health (under the HUD, so HP stays readable)
    if player.screenFlashTimer > 0 and love.update == love.gameplay then
        local strength = player.screenFlashTimer / Constants.SCREEN_FLASH_TIME * player.screenFlashStrength
        love.graphics.setColor(1, 0, 0, Constants.SCREEN_FLASH_TINT * strength)
        love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)
 
        -- Edge glow: nested outlines that get fainter toward the middle
        local step = 4
        love.graphics.setLineWidth(step)
        for inset = 0, Constants.SCREEN_FLASH_EDGE_WIDTH - step, step do
            local fade = 1 - inset / Constants.SCREEN_FLASH_EDGE_WIDTH
            love.graphics.setColor(0.8, 0, 0, Constants.SCREEN_FLASH_EDGE * fade * strength)
            love.graphics.rectangle("line", inset + step / 2, inset + step / 2,
                screenWidth - 2 * inset - step, screenHeight - 2 * inset - step)
        end
        love.graphics.setLineWidth(1)
    end
 
    -- Damage taken and healing: large, outlined, and drawn over the flash
    love.graphics.setFont(playerDamageFont)
    for _, n in ipairs(damageNumbers) do
        if n.stat == "player" or n.stat == "heal" then
            local color = n.stat == "heal" and Constants.HEAL_NUMBER_COLOR or Constants.PLAYER_NUMBER_COLOR
            -- stays solid for the first half, then fades
            local alpha = math.min(1, 2 * (1 - n.timer / Constants.DAMAGE_NUMBER_TIME))
            local x, y = n.x - 50, n.y
            love.graphics.setColor(0, 0, 0, alpha)
            for ox = -2, 2, 2 do
                for oy = -2, 2, 2 do
                    love.graphics.printf(n.text, x + ox, y + oy, 100, "center")
                end
            end
            love.graphics.setColor(color[1], color[2], color[3], alpha)
            love.graphics.printf(n.text, x, y, 100, "center")
        end
    end
 
    -- Draw UI/text (black)
    love.graphics.setFont(hudFont)
    love.graphics.setColor(0, 0, 0)
    love.graphics.print("HP: " .. math.floor(math.max(0, player.hp)) .. " / " .. fmt(player.maxHp), 10, 10)
    love.graphics.print("Kills: " .. score, 10, 42)
    if round > 0 then
        love.graphics.printf("Round " .. round, 0, 10, screenWidth - 10, "right")
        love.graphics.printf("Enemies left: " .. (toSpawn + #enemies), 0, 42, screenWidth - 10, "right")
    end
    love.graphics.setFont(defaultFont)
 
    -- Mana bar under the kill count. The dark end is mana held back by passive skills.
    do
        local barX, barY, barW, barH = 10, 76, 200, 18
        local cap = getManaCap()
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", barX, barY, barW, barH, 4, 4)
        love.graphics.setColor(0.25, 0.5, 1, 1)
        love.graphics.rectangle("fill", barX, barY, barW * math.max(0, player.mana) / player.maxMana, barH, 4, 4)
        if cap < player.maxMana then
            local reservedW = barW * (player.maxMana - cap) / player.maxMana
            love.graphics.setColor(0.15, 0.15, 0.25, 1)
            love.graphics.rectangle("fill", barX + barW - reservedW, barY, reservedW, barH, 4, 4)
        end
        love.graphics.setColor(1, 1, 1, 0.8)
        love.graphics.rectangle("line", barX, barY, barW, barH, 4, 4)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf("Mana " .. math.floor(player.mana) .. " / " .. fmt(cap), barX, barY + 3, barW, "center")
    end
 
    -- Round progress bar along the bottom of the screen (fills as the wave is defeated)
    do
        local barX, barH = 10, 18
        local barW = screenWidth - 20
        local barY = screenHeight - barH - 10
 
        local frac = (waveSize > 0) and (waveSize - toSpawn - #enemies) / waveSize or 0
 
        love.graphics.setColor(0, 0, 0, 0.6)                  -- background
        love.graphics.rectangle("fill", barX, barY, barW, barH, 4, 4)
        love.graphics.setColor(0.3, 0.85, 0.35, 1)            -- green fill
        love.graphics.rectangle("fill", barX, barY, barW * frac, barH, 4, 4)
        love.graphics.setColor(1, 1, 1, 0.8)                  -- outline
        love.graphics.rectangle("line", barX, barY, barW, barH, 4, 4)
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    if love.update == love.gameplay or love.update == love.paused then
        drawSkillBar()
    end
 
    -- Dialogue UI is drawn last so it sits on top of everything
    love.graphics.setColor(1, 1, 1, 1)
    narrator:draw()
 
    --Draw pause menu if game is paused
    if love.update == love.paused then
        drawPauseMenu()
    end
end
 
-- love.update is swapped to change screens, so draw is the one place that runs every frame
function love.draw()
    if love.update == love.gameplay then
        Music.set("play")
    elseif love.update == love.gameover or love.update == love.menu or love.update == love.records then
        Music.set("stop")
    else
        Music.set("hold")     -- pause and upgrade screens: silent, keeping the position
    end
 
    UI.drawScreen()
    love.graphics.setFont(defaultFont)
    Music.drawNotice()
end
 