-- Made with help from AI - Claude

anim8 = require 'libraries/anim8'
 
local function loadSheet(path, frameTime)
    local image = love.graphics.newImage(path)
    local grid = anim8.newGrid(32, 32, image:getWidth(), image:getHeight())
    local animation = anim8.newAnimation(grid('1-2', 1, '1-2', 2), frameTime)
    return image, animation
end

local function loadFireball(path, frameTime)
    local image = love.graphics.newImage(path)
    local iw, ih = image:getDimensions()

    local grid, frames, fw, fh
    if iw > ih then
        fw, fh = iw / 2, ih
        grid = anim8.newGrid(fw, fh, iw, ih)
        frames = grid('1-2', 1)
    else                       -- 2 frames stacked
        fw, fh = iw, ih / 2
        grid = anim8.newGrid(fw, fh, iw, ih)
        frames = grid(1, '1-2')
    end

    return image, anim8.newAnimation(frames, frameTime), fw, fh
end

-- 2x2 sheet where only the first 3 slots hold frames (top row, then bottom left)
local function loadThreeFrameSheet(path, frameTime)
    local image = love.graphics.newImage(path)
    local iw, ih = image:getDimensions()
    local fw, fh = iw / 2, ih / 2
    local grid = anim8.newGrid(fw, fh, iw, ih)
    return image, anim8.newAnimation(grid('1-2', 1, 1, 2), frameTime), fw, fh
end

local HIT_FLASH_TIME = 0.1          -- seconds to flash red when player, enemy is hit
local PLAYER_INVULN_TIME = 0.5      -- seconds of invulnerability after being hit
local PLAYER_NUMBER_COLOR = { 0.9, 0, 0 }   -- damage taken by the player
-- Health potions: a killed enemy leaves at most one. heal is a share of max HP,
-- chance is per kill, scale is the sprite size, glow is the halo color. Listed rarest first.
local HEALTH_DROPS = {
    { heal = 1.00, chance = 0.003, scale = 2.0, glow = { 1, 0.8, 0.1 }, rays = true },
    { heal = 0.50, chance = 0.01,  scale = 1.5, glow = { 0.2, 0.5, 1 } },
    { heal = 0.25, chance = 0.03,  scale = 1.0 },
}
local HEALTH_DROP_RADIUS = 14       -- pickup size at scale 1
local HEAL_NUMBER_COLOR = { 0.2, 1, 0.3 }
local CRITICAL_HP_PCT = 0.3         -- at or below this share of max HP, hits flash the screen
local SCREEN_FLASH_TIME = 0.3       -- seconds the screen flash takes to fade
local SCREEN_FLASH_TINT = 0.22      -- opacity of the red over the whole screen
local SCREEN_FLASH_EDGE = 0.7       -- opacity of the red at the screen edges
local SCREEN_FLASH_EDGE_WIDTH = 60  -- how far the edge glow reaches in (pixels)
local MAX_DASH_DISTANCE = 150
local BASE_SHOOT_RATE = 0.5         -- seconds between shots
local BASE_SPEED = 200

local DOUBLE_UPGRADE_CHANCE = 0.05   -- chance per offered minor upgrade to be doubled

local MAX_MAJOR = 4
local MAJOR_EVERY_ROUNDS = 5           -- an ascension is offered after every 5th round
local GIANT_FIREBALL_SCALE = 2.5
local GIANT_FIREBALL_RADIUS = 40
local GIANT_FIREBALL_INTERVAL = 10       -- seconds between casts
local CLOAK_REDUCTION = 0.5          -- extra damage reduction while the cloak is active
local CLOAK_DAMAGE_PCT = 1.5        -- aura damage per second, as a fraction of magic power
local CLOAK_RADIUS = 90              -- how far the aura reaches (pixels)
local CLOAK_EXPIRE_DELAY = 1         -- seconds the cloak lasts after the player is hit
local CLOAK_RECAST_INTERVAL = 10     -- seconds until it returns after expiring
local CLOAK_TINT = { 0.6, 0.85, 1 }  -- light blue
local ORBIT_COUNT = 3
local ORBIT_RADIUS = 120            -- distance from the player (pixels)
local ORBIT_SPEED = 2              -- radians per second
local ORBIT_ORB_RADIUS = 24        -- hitbox size of each orb
local ORBIT_SPRITE_SCALE = 1.5    -- placeholder sprite scale
local ORBIT_DAMAGE_PCT = 2.0       -- 2x magic damage
local ORBIT_HIT_COOLDOWN = 0.5     -- seconds before the same orb can hit the same enemy again
local FROSTBITE_INTERVAL = 5       -- seconds between casts
local ICICLE_COUNT = 7
local ICICLE_CONE = math.rad(60)   -- total width of the cone
local ICICLE_SPEED = 450
local ICICLE_SCALE = 0.8
local ICICLE_RADIUS = 12           -- hitbox
local FROST_SLOW_MULT = 0.7        -- 30% slower
local FROST_SLOW_DURATION = 2      -- seconds
local ORBITAL_STRIKE_COUNT = 3     -- strikes per cast
local ORBITAL_INTERVAL = 15        -- seconds between strikes at 100% attack speed
local ORBITAL_FALL_TIME = 1.0      -- seconds from cast to impact
local ORBITAL_RADIUS = 75          -- blast radius (pixels)
local ORBITAL_DAMAGE_PCT = 3.0     -- 3x attack power
local ORBITAL_SPRITE_SCALE = 2     -- sprite scale
local ORBITAL_BLAST_TIME = 0.2     -- how long the blast flash stays on screen
local PLAGUE_COUNT = 5            -- enemies poisoned at once
local PLAGUE_PCT = 0.3            -- per second, as a fraction of magic power and of physical power
local PORTAL_RADIUS = 100         -- blast radius at the landing spot
local PORTAL_DAMAGE_PCT = 1.5     -- 1.5x magic power
local PORTAL_REDUCTION = 0.2      -- extra damage reduction after teleporting
local PORTAL_BUFF_TIME = 1        -- seconds that reduction lasts
local PORTAL_BLAST_TIME = 0.25    -- how long the blast flash stays on screen

-- Enemies
-- Rounds
local WAVE_BASE_SIZE = 10                -- enemies in round 1
local WAVE_SIZE_STEP = 3                 -- extra enemies each round
local BASE_SPAWNS_PER_SECOND = 2         -- spawn rate in round 1
local SPAWN_RATE_PER_ROUND = 0.08        -- extra spawns per second each round
local MAX_SPAWNS_PER_SECOND = 8          -- cap so it can't flood the screen
local ENEMY_BASE_HP = 15
local ENEMY_HP_PER_ROUND = 2
local ENEMY_BASE_DAMAGE = 10
local ROUNDS_PER_DAMAGE_POINT = 2        -- enemies gain 1 damage every this many rounds
-- Swarming
local ENEMY_SPEED_VARIATION = 0.15       -- each enemy is up to this much faster or slower
local ENEMY_MAX_FLANK = math.rad(75)     -- widest angle an enemy curves in at
local ENEMY_MAX_LEAD = 0.6               -- seconds ahead of the player an enemy may aim
local ENEMY_COMMIT_DIST = 60             -- closer than this, they head straight for the player
local ENEMY_FLANK_DIST = 250             -- farther than this, flank and lead apply in full
local ENEMY_GAP = 4                      -- space kept between two enemies, beyond their radii
local ENEMY_PLAYER_OVERLAP = 6           -- how far into the player an enemy may press, so it can hit
local SEPARATION_PASSES = 2

-- Enemy types. hp and damage multiply the round's grunt values.
-- A type joins waves at firstRound, taking `share` of the wave, growing by shareStep up to maxShare.
local ENEMY_TYPES = {
    grunt   = { hp = 1,   damage = 1, speed = 150, radius = 16, tint = { 1, 1, 1 } },
    shooter = { hp = 0.8, damage = 1, speed = 120, radius = 16, tint = { 0.85, 0.45, 1 },
                firstRound = 3, share = 0.10, shareStep = 0.02, maxShare = 0.25 },
    tank    = { hp = 8,   damage = 2, speed = 60,  radius = 36, tint = { 0.8, 0.35, 0.35 },
                firstRound = 6, share = 0.05, shareStep = 0.01, maxShare = 0.15 },
}
local SHOOTER_RANGE = 250                -- shooters approach until about this close
local SHOOTER_RETREAT_RANGE = 180        -- and back away when the player is closer than this
local SHOOTER_STRAFE_MULT = 0.5          -- sideways speed while holding range
local SHOOTER_FIRE_INTERVAL = 2.5        -- seconds between shots
local SHOOTER_FIRST_SHOT_MIN = 1.0       -- shortest wait before the first shot
local ENEMY_SHOT_SPEED = 220
local ENEMY_SHOT_RADIUS = 7
local DAMAGE_NUMBER_TIME = 0.7     -- seconds a damage number stays on screen
local DAMAGE_NUMBER_RISE = 40      -- pixels per second it floats upward
local MAGIC_NUMBER_COLOR = { 0.4, 0.6, 1 }
local PHYSICAL_NUMBER_COLOR = { 1, 0.3, 0.3 }

-- Each projectile type: whcih power stat it scales with, and what % of player power it deals
local PROJECTILES = {
    fireball = { stat = "magic", pct = 1.0 },
    bullet   = { stat = "attack", pct = 1.0 },

    giant_fireball = { stat = "magic", pct = 2.0},
    icicle = { stat = "magic", pct = 1.5 },
}

-- Power stat * its own multiplier. With Armored Bullets, armor counts as extra physical power.
local function getPower(stat)
    if stat == "magic" then
        return player.magicPower * player.magicMult
    end
    local base = player.attackPower
    if player.armoredBullets then base = base + player.defense end
    return base * player.attackMult
end
--What a given projectile's damage deals right now
local function getProjectileDamage(kind)
    return getPower(kind.stat) * kind.damagePct
end
 
-- Helper function to find the distance between two points
local function getDistance(x1, y1, x2, y2)
    return math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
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

    for _ = 1, SEPARATION_PASSES do
        for i = 1, #enemies - 1 do
            local a = enemies[i]
            for j = i + 1, #enemies do
                local b = enemies[j]
                local spacing = a.radius + b.radius + ENEMY_GAP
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
            local spacing = e.radius + player.radius - ENEMY_PLAYER_OVERLAP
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
    local roll = math.random()
    for _, kind in ipairs(HEALTH_DROPS) do
        if roll < kind.chance then
            table.insert(healthDrops, {
                kind = kind,
                x = math.max(30, math.min(screenWidth - 30, x)),
                y = math.max(30, math.min(screenHeight - 60, y)),
            })
            return
        end
        roll = roll - kind.chance
    end
end

-- Drinks any potion the player is touching. At full health it stays on the ground.
local function collectHealthDrops()
    for i = #healthDrops, 1, -1 do
        local drop = healthDrops[i]
        local reach = player.radius + HEALTH_DROP_RADIUS * drop.kind.scale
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
        end
    end
end

local function drawHealthDrops()
    local time = love.timer.getTime()
    for _, drop in ipairs(healthDrops) do
        local kind = drop.kind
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

local function damageEnemy(index, amount, stat)
    local e = enemies[index]
    e.enemy_hp = e.enemy_hp - amount
    e.hitFlash = HIT_FLASH_TIME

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
        rollHealthDrop(e.x, e.y)
        -- the poison moves to the closest unpoisoned enemy
        if e.poisoned and player.hasPlague then poisonClosest(e.x, e.y) end
    end
end

local function updateDamageNumbers(dt)
    for i = #damageNumbers, 1, -1 do
        local n = damageNumbers[i]
        n.timer = n.timer + dt
        n.y = n.y - DAMAGE_NUMBER_RISE * dt
        if n.timer >= DAMAGE_NUMBER_TIME then table.remove(damageNumbers, i) end
    end
end

-- Total damage reduction, including any temporary, capped at 95%
local function getDamageReduction()
    local r = player.damageReduction
    if player.cloakActive then r = r + CLOAK_REDUCTION end
    if player.portalBuffTimer > 0 then r = r + PORTAL_REDUCTION end
    return math.min(0.95, r)
end

-- Seconds between enemy spawns, shrinking each round. Capped at a minimum spawn interval.
local function getSpawnInterval()
    local rate = math.min(MAX_SPAWNS_PER_SECOND, BASE_SPAWNS_PER_SECOND + SPAWN_RATE_PER_ROUND * (round - 1))
    return 1 / rate
end

-- A hit on the player from an enemy's touch or shot. Ignored while invulnerable.
local function hurtPlayer(amount)
    if player.invulnTimer > 0 then return end

    -- percent reduction first, then flat defense (minimum 1)
    local damage = math.max(1, amount * (1 - getDamageReduction()) - player.defense)
    player.hp = player.hp - damage
    player.hitFlashTimer = HIT_FLASH_TIME
    player.invulnTimer = PLAYER_INVULN_TIME

    table.insert(damageNumbers, {
        x = player.x,
        y = player.y - 50,
        text = "-" .. math.floor(damage),
        stat = "player",
        timer = 0,
    })
    if player.hp <= player.maxHp * CRITICAL_HP_PCT then
        player.screenFlashTimer = SCREEN_FLASH_TIME
    end

    -- The hit that breaks the cloak is still reduced; the cloak fades 1 second later
    if player.cloakActive and not player.cloakExpiring then
        player.cloakExpiring = true
        player.cloakExpireTimer = CLOAK_EXPIRE_DELAY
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
    elseif dist < SHOOTER_RETREAT_RANGE then
        angle = toPlayer + math.pi
    elseif dist > SHOOTER_RANGE then
        angle = toPlayer
    else
        angle = toPlayer + e.strafeDir * math.pi / 2
        speed = speed * SHOOTER_STRAFE_MULT
    end

    e.x = e.x + math.cos(angle) * speed * dt
    e.y = e.y + math.sin(angle) * speed * dt

    if not e.entered then return end
    e.fireTimer = e.fireTimer - dt
    if e.fireTimer <= 0 then
        e.fireTimer = SHOOTER_FIRE_INTERVAL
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
        shot.x = shot.x + shot.dx * ENEMY_SHOT_SPEED * dt
        shot.y = shot.y + shot.dy * ENEMY_SHOT_SPEED * dt

        if getDistance(player.x, player.y, shot.x, shot.y) < player.radius + ENEMY_SHOT_RADIUS then
            hurtPlayer(shot.damage)
            table.remove(enemyShots, i)
        elseif shot.x < 0 or shot.x > screenWidth or shot.y < 0 or shot.y > screenHeight then
            table.remove(enemyShots, i)
        end
    end
end

-- Fires 2 bullets at the closest enemy, each dealing 100% of the player's attack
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

    local angle = math.atan2(target.y - player.y, target.x - player.x)
    local dirX, dirY = math.cos(angle), math.sin(angle)

    -- Spawn the pair side by side so they don't overlap
    for _, offset in ipairs({ -6, 6 }) do
        table.insert(bullets, {
            kind = "bullet",
            x = player.x - dirY * offset,
            y = player.y + dirX * offset,
            dx = dirX,
            dy = dirY,
            angle = angle,
            speed = 500,
            radius = 4,
            stat = PROJECTILES.bullet.stat,
            damagePct = PROJECTILES.bullet.pct,
        })
    end
end

-- Upgrade for Pulse Cannon. When a bullet hits an enemy, split into 2 fireballs
local function spawnPulseFireballs(b, hitEnemy)
    for _, offset in ipairs({ -math.pi / 3, math.pi / 3 }) do  -- +/- 60 degrees
        local a = b.angle + offset
        table.insert(bullets, {
            kind = "fireball",
            x = b.x,
            y = b.y,
            dx = math.cos(a),
            dy = math.sin(a),
            angle = a,
            speed = 400,
            radius = 5,
            stat = PROJECTILES.fireball.stat,
            damagePct = PROJECTILES.fireball.pct,
            ignoreEnemy = hitEnemy,  -- so they don't instantly hit the enemy they came from
        })
    end
end

-- Fires the giant fireball toward a point; it bursts when it gets there
local function castGiantFireball(aimX, aimY)
    local dx, dy = aimX - player.x, aimY - player.y
    local dist = math.sqrt(dx * dx + dy * dy)
    local angle = math.atan2(dy, dx)

    table.insert(bullets, {
        kind = "giant_fireball",
        x = player.x,
        y = player.y,
        dx = math.cos(angle),
        dy = math.sin(angle),
        angle = angle,
        speed = 300,
        radius = GIANT_FIREBALL_RADIUS,
        stat = PROJECTILES.giant_fireball.stat,
        damagePct = PROJECTILES.giant_fireball.pct,
        travelRemaining = dist,  -- distance to where the mouse was
        hitEnemies = {},         -- enemies already damaged, so each is hit only once
    })
end

-- On impact, release 8 regular fireballs in a ring
local function spawnFireballRing(b, hitEnemy)
    for i = 0, 7 do
        local a = i * (math.pi / 4)  -- 8 directions
        table.insert(bullets, {
            kind = "fireball",
            x = b.x,
            y = b.y,
            dx = math.cos(a),
            dy = math.sin(a),
            angle = a,
            speed = 400,
            radius = 5,
            stat = PROJECTILES.fireball.stat,
            damagePct = PROJECTILES.fireball.pct,
            ignoreEnemy = hitEnemy,  -- so they don't instantly hit the enemy they came from
        })
    end
end

-- Celestial Cloak: aura damage, expiry after a hit, and recasting
local function updateCloak(dt)
    if not player.hasCloak then return end

    if player.cloakActive then
        -- Once per second, hit every enemy in range
        player.cloakAuraTimer = player.cloakAuraTimer + dt
        if player.cloakAuraTimer >= 1 then
            player.cloakAuraTimer = player.cloakAuraTimer - 1
            local damage = getPower("magic") * CLOAK_DAMAGE_PCT
            for i = #enemies, 1, -1 do
                local e = enemies[i]
                if getDistance(player.x, player.y, e.x, e.y) < CLOAK_RADIUS then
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
                player.cloakRecastTimer = 0
            end
        end
    else
        -- Recharging. The interval is checked every frame, so cooldown reduction
        -- picked up mid-recharge applies right away.
        player.cloakRecastTimer = player.cloakRecastTimer + dt
        if player.cloakRecastTimer >= CLOAK_RECAST_INTERVAL / player.castSpeed then
            player.cloakActive = true
            player.cloakAuraTimer = 0
        end
    end
end

-- Current position of each orb
local function getOrbPositions()
    local list = {}
    for i = 0, ORBIT_COUNT - 1 do
        local a = player.orbitAngle + i * (2 * math.pi / ORBIT_COUNT)
        list[i + 1] = {
            x = player.x + math.cos(a) * ORBIT_RADIUS,
            y = player.y + math.sin(a) * ORBIT_RADIUS,
        }
    end
    return list
end

-- Arcane Orbit: spin the orbs and damage enemies they touch
local function updateOrbit(dt)
    if not player.hasOrbit then return end

    player.orbitAngle = player.orbitAngle + ORBIT_SPEED * player.castSpeed * dt

    -- Tick down each orb's per-enemy hit cooldowns
    for i = 1, ORBIT_COUNT do
        for enemy, t in pairs(player.orbitHits[i]) do
            t = t - dt
            player.orbitHits[i][enemy] = (t > 0) and t or nil
        end
    end

    local damage = getPower("magic") * ORBIT_DAMAGE_PCT
    for i, orb in ipairs(getOrbPositions()) do
        for e_idx = #enemies, 1, -1 do
            local e = enemies[e_idx]
            if not player.orbitHits[i][e]
                and getDistance(orb.x, orb.y, e.x, e.y) < ORBIT_ORB_RADIUS + e.radius then
                player.orbitHits[i][e] = ORBIT_HIT_COOLDOWN
                damageEnemy(e_idx, damage, "magic")
            end
        end
    end
end

-- Sprays a cone of icicles centered on the aim point
local function castIcicles(aimX, aimY)
    local center = math.atan2(aimY - player.y, aimX - player.x)
    local step = ICICLE_CONE / (ICICLE_COUNT - 1)

    for i = 0, ICICLE_COUNT - 1 do
        local a = center + (i - (ICICLE_COUNT - 1) / 2) * step
        table.insert(bullets, {
            kind = "icicle",
            x = player.x,
            y = player.y,
            dx = math.cos(a),
            dy = math.sin(a),
            angle = a,
            speed = ICICLE_SPEED,
            radius = ICICLE_RADIUS,
            stat = PROJECTILES.icicle.stat,
            damagePct = PROJECTILES.icicle.pct,
        })
    end
end

-- Orbital Strike: mark random spots; each strike lands after ORBITAL_FALL_TIME.
-- No strike's center may sit inside another strike's radius (the radii can overlap).
-- Casts one extra strike for every full 100% of attack speed above the base.
local function castOrbitalStrike()
    local extra = math.floor(math.max(0, player.attackSpeed - 1) + 1e-6)
    local count = ORBITAL_STRIKE_COUNT + extra

    local margin = ORBITAL_RADIUS   -- keeps the blast circle mostly on screen
    local centers = {}

    for _ = 1, count do
        for _ = 1, 50 do   -- retry a limited number of times so it can never loop forever
            local x = margin + math.random() * (screenWidth - 2 * margin)
            local y = margin + math.random() * (screenHeight - 2 * margin)

            local ok = true
            for _, c in ipairs(centers) do
                if getDistance(x, y, c.x, c.y) < ORBITAL_RADIUS then
                    ok = false
                    break
                end
            end

            if ok then
                table.insert(centers, { x = x, y = y })
                table.insert(strikes, { x = x, y = y, timer = 0, landed = false, blastTimer = 0 })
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
            if s.timer >= ORBITAL_FALL_TIME then
                -- Impact: damage everything in the blast radius
                s.landed = true
                s.blastTimer = ORBITAL_BLAST_TIME
                local damage = getPower("attack") * ORBITAL_DAMAGE_PCT
                for e_idx = #enemies, 1, -1 do
                    local e = enemies[e_idx]
                    if getDistance(s.x, s.y, e.x, e.y) < ORBITAL_RADIUS + e.radius then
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

-- Spreading Plague: keep 5 enemies poisoned and damage them once per second
local function updatePlague(dt)
    if not player.hasPlague then return end

    -- top up to PLAGUE_COUNT, choosing the enemies closest to the player
    local count = 0
    for _, e in ipairs(enemies) do
        if e.poisoned then count = count + 1 end
    end
    while count < PLAGUE_COUNT do
        if not poisonClosest(player.x, player.y) then break end
        count = count + 1
    end

    player.plagueTimer = player.plagueTimer + dt * player.castSpeed
    if player.plagueTimer < 1 then return end
    player.plagueTimer = player.plagueTimer - 1

    local hosts = {}
    for _, e in ipairs(enemies) do
        if e.poisoned then table.insert(hosts, e) end
    end

    local function hit(host, stat)
        for i, e in ipairs(enemies) do
            if e == host then
                damageEnemy(i, getPower(stat) * PLAGUE_PCT, stat)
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
    local damage = getPower("magic") * PORTAL_DAMAGE_PCT
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if getDistance(player.x, player.y, e.x, e.y) < PORTAL_RADIUS + e.radius then
            damageEnemy(i, damage, "magic")
        end
    end
    player.portalBuffTimer = PORTAL_BUFF_TIME
    table.insert(blasts, { x = player.x, y = player.y, radius = PORTAL_RADIUS,
                           timer = PORTAL_BLAST_TIME, color = { 0.7, 0.4, 1 } })
end

local function updateBlasts(dt)
    for i = #blasts, 1, -1 do
        blasts[i].timer = blasts[i].timer - dt
        if blasts[i].timer <= 0 then table.remove(blasts, i) end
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

local pendingEnding = false  -- true after the final major pick, until the ending screen is shown
local inEnding = false       -- true while the ending screen is open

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
    { id = "attack_power", base = 3,
      label = function(v) return "Hardened Rounds - +" .. fmt(v) .. " physical power" end,
      text = "Your ammunition hits like a hammer.",
      apply = function(v) addPower("attack", v) end },    
    { id = "magic_power", base = 3,
      label = function(v) return "Arcane Might - +" .. fmt(v) .. " magic power" end,
      text = "Raw magic surges through you.",
      apply = function(v) addPower("magic", v) end },    
    { id = "all_power", base = 2.25,
      label = function(v) return "Balanced Might - +" .. fmt(v) .. " physical and magic power" end,
      text = "Steel and sorcery rise together.",
      apply = function(v)
        addPower("attack", v)
        addPower("magic", v)
    end },
    { id = "speed", base = 15, decimals = 0,       -- percent
      label = function(v) return "Fleet of Foot - +" .. fmt(v) .. "% move speed" end,
      text = "The ground slips away beneath your boots.",
      apply = function(v) player.speed = player.speed + v / 100 * BASE_SPEED end },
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

-- The effects aren't implemented yet; the text lines are placeholder flavor.
local majorPools = {
    { name = "Wizard", upgrades = {
        { id = "frostbite",      name = "Frostbite Staff",        
          text = "Cold creeps along your staff.", 
          desc = "Every 5 seconds, cast a cone of icicles that deal damage and slow enemies"},
        { id = "giant_fireball", name = "Giant fireball",   
          text = "Your flames swell beyond reason.",
          desc = "Every 10 seconds, cast a giant fireball that pierces enemies and bursts into a ring of fireballs" },
        { id = "celestial_cloak", name = "Celestial Cloak",
          text = "Starlight settles over your shoulders.",
          desc = "Conjure a cloak that reduces damage and deals magic damage to nearby enemies, lingering for 1 second after you take damage. Replenishes after 10 seconds." },
        { id = "mana_siphon", name = "Mana Siphon",
          text = "The magic around you begins to flow into you.",
          desc = "Increase the rate at which you cast spells. Upgrades now also grant 1 magic power." },
        { id = "arcane_orbit", name = "Arcane Orbit",
          text = "Orbs of power circle you.",
          desc = "Conjure three orbs around you, dealing magic damage to enemies they touch." },
        { id = "spreading_plague", name = "Spreading Plague",
          text = "A sickly green mist clings to your hands.",
          desc = "Poisons the 5 closest enemies, dealing magic and physical damage over time. When a poisoned enemy dies, the poison spreads to another enemy." },
        { id = "portal_jump", name = "Portal Jump",
          text = "Space folds open wherever you point.",
          desc = "Your dash becomes a teleport spell that blasts enemies around where you land with magic damage. Gain damage reduction for a moment after teleporting." },
    }},
    { name = "Cybernetic", upgrades = {
        { id = "pulse_cannon",   name = "Pulse Cannon arm",  
          text = "Your arm whirs and splits into a cannon.",
          desc = "Deal 25% reduced damage. Bullets that hit an enemy split into 2 fireballs. Swap your primary weapon is now the blaster" },
        { id = "titanium_bio",   name = "Titanium Bioskeleton", 
          text = "Metal laces through your bones.",
          desc = "Take less damage and gain health and physical power." },
        { id = "orbital_strike", name = "Orbital Strike Uplink",
          text = "Somewhere above, a satellite wakes.",
          desc = "Periodically calls down random strikes, dealing large physical damage to enemies in the blasts. Attack speed increases the rate and number of strikes." },        
        { id = "overclocked_servos", name = "Overclocked Servos",
          text = "Your joints whine as the limiters come off.",
          desc = "Dramatically increase your attack and movement speed." },
        { id = "rapid_boots", name = "Rapid-fire Boots",
          text = "Your boots hum with restless energy.",
          desc = "Dash more often, and fire 2 bullets at the closest enemy when you dash." },
        { id = "extra_arms", name = "Extra Arms",
          text = "You wave your new appendages around.",
          desc = "Deal 25% reduced damage. Your basic attack fires 2 additional projectiles." },
        { id = "reinforced_bullets", name = "Reinforced Bullets",
          text = "You load in your new ammunition.",
          desc = "Your physical power is increased by your armor. Gain 15 Armor." },
    }},
}

local function hasMajor(id)
    for _, m in ipairs(player.majorUpgrades) do
        if m.id == id then return true end
    end
    return false
end
-- Effects that run once, when a major upgrade is picked
local majorEffects = {
    rapid_boots = function()
        player.dashDelay = player.dashDelay * 0.5
    end,
    pulse_cannon = function()
        addDamageMult(-0.25)
        player.weapon = "bullet" -- basic attack becomes bullets
    end,
    titanium_bio = function(order)
        -- +30% damage reduction, capped at 95%
        player.damageReduction = math.min(0.95, roundTo(player.damageReduction + 0.30, 3))
        -- +25 max HP
        player.maxHp = player.maxHp + 50
        player.hp = math.min(player.maxHp, player.hp + 50)
        -- Attack power scales with when the upgrade was picked
        addPower("attack", 10 * order)
    end,
    overclocked_servos = function()
        player.attackSpeed = player.attackSpeed + 1.0            -- +100% attack speed
        player.speed = player.speed + BASE_SPEED                 -- +100% movement speed
    end,
    giant_fireball = function()
        player.giantFireballTimer = GIANT_FIREBALL_INTERVAL
    end,
    mana_siphon = function()
        player.castSpeed = player.castSpeed + 1.0                -- + 100% cast speed
    end,
    celestial_cloak = function()
        player.hasCloak = true
        player.cloakActive = true
        player.cloakAuraTimer = 0
        player.cloakExpiring = false
    end,
    arcane_orbit = function()
        player.hasOrbit = true
        player.orbitAngle = 0
        player.orbitHits = {}
        for i = 1, ORBIT_COUNT do
            -- weak keys, so dead enemies don't pile up in the table
            player.orbitHits[i] = setmetatable({}, { __mode = "k" })
        end
    end,
    frostbite = function()
        player.frostbiteTimer = FROSTBITE_INTERVAL
    end,
    orbital_strike = function()
        player.orbitalTimer = ORBITAL_INTERVAL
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
    portal_jump = function() end,   -- no setup; the dash code checks for the upgrade
}

-- One random not-yet-owned upgrade from each pool
local function pickMajorUpgrades()
    local choices = {}
    for _, pool in ipairs(majorPools) do
        local available = {}
        for _, u in ipairs(pool.upgrades) do
            if not hasMajor(u.id) then table.insert(available, u) end
        end
        if #available > 0 then
            local u = available[math.random(#available)]
            table.insert(choices, {
                id = u.id,
                label = u.name .. (u.desc and (" - " .. u.desc) or ""),
                text = u.text,
                apply = function()
                    table.insert(player.majorUpgrades, { id = u.id, name = u.name, pool = pool.name })
                    -- The first major upgrade decides the player's look
                    if #player.majorUpgrades == 1 then
                        player.spriteKey = pool.name
                    end
                    -- Every major upgrade also grants 5% to its pool's multiplier
                    if pool.name == "Cybernetic" then
                        player.attackMult = roundTo(player.attackMult + 0.05, 3)
                    elseif pool.name == "Wizard" then
                        player.magicMult = roundTo(player.magicMult + 0.05, 3)
                    end
                    if majorEffects[u.id] then majorEffects[u.id](#player.majorUpgrades) end
                    -- After the final major upgrade, show the ending text
                    if #player.majorUpgrades >= MAX_MAJOR then
                        pendingEnding = true
                    end
                end,
            })
        end
    end
    return choices
end

local pendingUpgrade = nil  -- set by the ink observer, applied when the dialogue closes
local ignoreDash = false    -- stops a held space (used to close the dialogue) from dashing
 
local function pickUpgrades(n)
    local common, chosen = {}, {}

    -- Roll each rare upgrade separately; everything else goes in the normal pool
    for _, u in ipairs(upgradePool) do
        if u.rare then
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
        local doubled = math.random() < DOUBLE_UPGRADE_CHANCE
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
 
local function startUpgrade(choices, intro)
    pendingUpgrade = nil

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

-- Shown after the final major upgrade; the text depends on which pools the player chose from
local function startEndingScript()
    local wizards, cybers = 0, 0
    for _, m in ipairs(player.majorUpgrades) do
        if m.pool == "Wizard" then wizards = wizards + 1 else cybers = cybers + 1 end
    end

    local text
    if wizards >= MAX_MAJOR then
        text = {
            "TEXT FOR FOUR WIZARDRY UPGRADES",
            "You walked the old path to its end, and the magic answered every time.",
            "The machines have never seen anything like you.",
        }
    elseif cybers >= MAX_MAJOR then
        text = {
            "TEXT FOR FOUR CYBERNETIC UPGRADES",
            "You gave yourself to the machines piece by piece, and they took everything you offered.",
            "There is very little left of the wizard.",
        }
    else
        text = {
            "TEXT FOR A MIX OF WIZARDRY AND CYBERNETICS",
            "Spell and circuit, ritual and code. You belong to neither world and both.",
            "Perhaps that is the power you were looking for.",
        }
    end

    inEnding = true
    startUpgrade({
        { id = "continue", label = "Continue", text = "You press on, changed.", apply = function() end },
    }, table.concat(text, "\n"))
end
 
--
-- Save data ------------------------------------------------------------------
--

-- Written to LÖVE's save folder once the opening story has been finished
local INTRO_SEEN_FILE = "intro_seen"

local function hasSeenIntro()
    return love.filesystem.getInfo(INTRO_SEEN_FILE) ~= nil
end

local function markIntroSeen()
    -- if the write fails, the story just plays again next time
    love.filesystem.write(INTRO_SEEN_FILE, "1")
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
        local t = ENEMY_TYPES[name]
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
    waveSize = WAVE_BASE_SIZE + WAVE_SIZE_STEP * (round - 1)
    toSpawn = waveSize
    spawnQueue = buildSpawnQueue(waveSize)
    enemySpawnTimer = math.huge   -- the first enemy appears right away
    shootTimer = 0

    bullets = {}
    strikes = {}
    blasts = {}
    enemyShots = {}
    player.dashing = false
    player.screenFlashTimer = 0
end

-- Opens the next upgrade earned this round, or starts the next round when none are left
local function nextReward()
    while #pendingRewards > 0 do
        local reward = table.remove(pendingRewards, 1)

        if reward == "minor" then
            startUpgrade(pickUpgrades(3), "Power surges through you. Choose your boon.")
            return
        end

        if #player.majorUpgrades < MAX_MAJOR then
            local choices = pickMajorUpgrades()
            if #choices > 0 then
                startUpgrade(choices, "A greater power calls to you. Choose your path.")
                return
            end
        end
    end

    startRound()
    love.update = love.gameplay
end

-- Queues the rewards for the wave that was just cleared
local function finishRound()
    if round % MAJOR_EVERY_ROUNDS == 0 then table.insert(pendingRewards, "major") end
    table.insert(pendingRewards, "minor")
    damageNumbers = {}
    nextReward()
end

--
-- Input ----------------------------------------------------------------------
--
 
function love.keypressed(key)
    --Game over: Enter returns to the main menu
    if love.update == love.gameover then
        if key == "return" or key == "kpenter" then
            startGame()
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

    -- Main menu: Enter starts the game, T opens the tutorial
    if love.update == love.menu then
        if key == "return" or key == "kpenter" then
            startGame()
        elseif key == "t" then
            love.update = love.tutorial
        end
        return
    end

    --Pause / resume 
    if key == "escape" or key == "e" then
        if love.update == love.gameplay then
            love.update = love.paused
        elseif love.update == love.paused then
            love.update = love.gameplay
        end
        return
    end
    if love.update == love.paused then return end
 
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
                    local siphon = hasMajor("mana_siphon") and not inEnding
                    pendingUpgrade.apply()
                    pendingUpgrade = nil
                    if siphon then addPower("magic", 1) end
                end
                ignoreDash = true

                -- The last major upgrade was just picked: show the ending text before returning to the game
                if pendingEnding and not inEnding then
                    pendingEnding = false
                    startEndingScript()
                    return
                end
                inEnding = false
                nextReward()
            else
                -- the intro just closed
                markIntroSeen()
                startRound()
                love.update = love.gameplay
            end
        end
    elseif key == "up" or key == "wu" then
        narrator:prevOption()
    elseif key == "down" or key == "wd" then
        narrator:nextOption()
    end
end
 
--
-- Setup ----------------------------------------------------------------------
--
 
function love.load()
    sti = require 'libraries/sti'
    narrator = require 'libraries/narrator'
    camera = require 'libraries/camera'
 
    math.randomseed(os.time())

    -- Names the save folder, so it doesn't depend on what the game folder is called
    love.filesystem.setIdentity("SiliconSorcery")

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
        local image, animation = loadSheet(path, 0.2)
        return { image = image, animation = animation }
    end

    -- Keys match the major upgrade pool names ("Wizard" and "Cybernetic")
    playerSprites = {
        starter    = newSprite("sprites/starter_wizard.png"),
        Wizard     = newSprite("sprites/wizard.png"),
        Cybernetic = newSprite("sprites/cyber_wizard.png"),
    }    

    cyborgImage, cyborgAnimation = loadSheet("sprites/cyborg.png", 0.2)

    fireballImage, fireballAnimation, fireballW, fireballH = loadFireball("sprites/fireball.png", 0.1)
    bulletImage, bulletAnimation, bulletW, bulletH = loadFireball("sprites/simple_bullet.png", 0.1)
    giantFireballImage, giantFireballAnimation, giantFireballW, giantFireballH = loadFireball("sprites/giant_fireball.png", 0.1)
    bigHurtyImage, bigHurtyAnimation, bigHurtyW, bigHurtyH = loadThreeFrameSheet("sprites/big_hurty.png", 0.1)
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
    love.update = love.menu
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
        screenFlashTimer = 0,       -- time left on the critical-health screen flash
        --Upgrade variables
        majorUpgrades = {},         -- list of major upgrades the player has chosen
        giantFireballTimer = 0,     -- timer for casting giant fireball if the player has that major upgrade
        frostbiteTimer = 0,         -- timer for casting frostbite 
        -- Celestial Cloak
        hasCloak = false,
        cloakActive = false,
        cloakAuraTimer = 0,
        cloakExpiring = false,      -- true once the player has been hit while it was active
        cloakExpireTimer = 0,
        cloakRecastTimer = 0,
        -- Arcane Orbit
        hasOrbit = false,
        orbitAngle = 0,
        orbitHits = {},   -- one table per orb, filled when the upgrade is picked
        -- Orbital Strike
        orbitalTimer = 0,
        -- Armored Bullets
        armoredBullets = false,
        -- Spreading Plague
        hasPlague = false,
        plagueTimer = 0,
        -- Portal Jump
        portalBuffTimer = 0,

        -- Dash variables
        dashForce = 1200,    -- dash speed in pixels per second
        dashCooldown = 0,    -- timer until the next dash
        dashDelay = 1.0,     -- seconds between dashes
        dashing = false,     -- true while a dash is in progress
        dashDirX = 0,
        dashDirY = 0,
        dashRemaining = 0,   -- distance left to travel

        spriteKey = "starter",  -- which entry of playerSprites to draw
        weapon = "fireball",  -- fireball or bullet; set by the intro choice
    }
 
    -- Lists to keep track of all active objects on screen
    enemies = {}
    bullets = {}
    strikes = {}
    damageNumbers = {}
    blasts = {}
    enemyShots = {}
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
    pendingUpgrade = nil
    pendingEnding = false
    inEnding = false
    ignoreDash = false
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
            content = hasSeenIntro() and buildStartChoiceScript() or nil,
            observe = {
                origin = function(value)
                    if value == "wizard" then
                        player.spriteKey = "starter"
                        player.weapon = "fireball"
                    elseif value == "cyber" then
                        player.spriteKey = "Cybernetic"
                        player.weapon = "bullet"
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
        love.update = love.gameover
        return
    end
 
    playerSprites[player.spriteKey].animation:update(dt)
    fireballAnimation:update(dt)
    bulletAnimation:update(dt)
    giantFireballAnimation:update(dt)
    bigHurtyAnimation:update(dt)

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

    updateCloak(dt)
    updateOrbit(dt)
    updateStrikes(dt)
    updatePlague(dt)
    updateBlasts(dt)
    if player.portalBuffTimer > 0 then player.portalBuffTimer = player.portalBuffTimer - dt end
    
    updateDamageNumbers(dt)
    
    -- Health regeneration
    if player.regen > 0 then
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
            local travel = math.min(dist, MAX_DASH_DISTANCE)
            if hasMajor("portal_jump") then
                -- teleport straight to the cursor (or the max distance toward it)
                player.x = math.max(0, math.min(player.x + dx / dist * travel, screenWidth - player.radius))
                player.y = math.max(0, math.min(player.y + dy / dist * travel, screenHeight - player.radius))
                player.dashCooldown = player.dashDelay / player.castSpeed
                portalBlast()
                if hasMajor("rapid_boots") then fireBulletVolley() end
            else
                player.dashing = true
                player.dashDirX = dx / dist
                player.dashDirY = dy / dist
                player.dashRemaining = travel
                player.dashCooldown = player.dashDelay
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
            --if the player has the rapid boots major upgrade, fire a pair of bullets at the closest enemy after dashing
            if hasMajor("rapid_boots") then
                fireBulletVolley()
            end
        end
    end
 
    -- Keep player on screen
    player.x = math.max(0, math.min(player.x, screenWidth - player.radius))
    player.y = math.max(0, math.min(player.y, screenHeight - player.radius))
 
    collectHealthDrops()

    -- Spawn the rest of this wave
    enemySpawnTimer = enemySpawnTimer + dt
    if toSpawn > 0 and enemySpawnTimer >= getSpawnInterval() then
        enemySpawnTimer = 0
        toSpawn = toSpawn - 1
 
        -- Randomize which side the enemies come from
        local side = math.random(1, 4)
        local spawnX, spawnY

        local kind = table.remove(spawnQueue) or "grunt"
        local enemyType = ENEMY_TYPES[kind]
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
 
        local newEnemy = {
            kind = kind,
            x = spawnX,
            y = spawnY,
            enemy_hp = (ENEMY_BASE_HP + ENEMY_HP_PER_ROUND * (round - 1)) * enemyType.hp,
            damage = (ENEMY_BASE_DAMAGE + math.floor((round - 1) / ROUNDS_PER_DAMAGE_POINT)) * enemyType.damage,
            speed = enemyType.speed * (1 + (math.random() * 2 - 1) * ENEMY_SPEED_VARIATION),
            -- only grunts flank and cut the player off
            flank = kind == "grunt" and (math.random() * 2 - 1) * ENEMY_MAX_FLANK or 0,
            lead = kind == "grunt" and math.random() * ENEMY_MAX_LEAD or 0,
            radius = enemyType.radius,

            -- shooters only
            entered = false,
            strafeDir = math.random() < 0.5 and -1 or 1,
            fireTimer = SHOOTER_FIRST_SHOT_MIN + math.random() * (SHOOTER_FIRE_INTERVAL - SHOOTER_FIRST_SHOT_MIN),

            slowTimer = 0,                          -- time left on the frostbite slow
            hitFlash = 0,                           -- Time left for hit flash effect
            animation = cyborgAnimation:clone()     -- each enemy gets its own animation clock
        }
        newEnemy.animation:gotoFrame(math.random(1, 4)) -- so they don't all animate in sync
        table.insert(enemies, newEnemy)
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
            speedMult = FROST_SLOW_MULT
        end

        if e.kind == "shooter" then
            updateShooter(e, dt, e.speed * speedMult)
        else
            -- 0 when close (charge straight in), 1 when far (flank and cut the player off)
            local spread = (getDistance(player.x, player.y, e.x, e.y) - ENEMY_COMMIT_DIST)
                / (ENEMY_FLANK_DIST - ENEMY_COMMIT_DIST)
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
 
    -- Automatic shooting toward the mouse
    shootTimer = shootTimer + dt
    if shootTimer >= BASE_SHOOT_RATE / player.attackSpeed then
        shootTimer = 0
 
        local aimAngle = math.atan2(mouseY - player.y, mouseX - player.x)
        local proj = PROJECTILES[player.weapon]

        -- Extra Arms: two more shots, 30 degrees to either side of the aim direction
        local angles = { aimAngle }
        if hasMajor("extra_arms") then
            table.insert(angles, aimAngle - math.rad(30))
            table.insert(angles, aimAngle + math.rad(30))
        end

        for _, a in ipairs(angles) do
            table.insert(bullets, {
                kind = player.weapon,
                x = player.x,
                y = player.y,
                dx = math.cos(a),
                dy = math.sin(a),
                angle = a,
                speed = 400,
                radius = 5,
                stat = proj.stat,
                damagePct = proj.pct,
            })
        end
    end

    -- Giant fireball cast automatically every 10 seconds
    if hasMajor("giant_fireball") then
        player.giantFireballTimer = player.giantFireballTimer + dt
        if player.giantFireballTimer >= GIANT_FIREBALL_INTERVAL / player.castSpeed then
            player.giantFireballTimer = 0
            castGiantFireball(mouseX, mouseY)
        end
    end

    -- Frostbite Staff: spray icicles every 5 seconds
    if hasMajor("frostbite") then
        player.frostbiteTimer = player.frostbiteTimer + dt
        if player.frostbiteTimer >= FROSTBITE_INTERVAL / player.castSpeed then
            player.frostbiteTimer = 0
            castIcicles(mouseX, mouseY)
        end
    end

    -- Orbital Strike: call down a strike every 15 seconds (sooner with attack speed)
    if hasMajor("orbital_strike") then
        player.orbitalTimer = player.orbitalTimer + dt
        if player.orbitalTimer >= ORBITAL_INTERVAL / player.attackSpeed then
            player.orbitalTimer = 0
            castOrbitalStrike()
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
                    --if bullet hits enemy, reduce enemy hp and remove bullet
                    if e ~= b.ignoreEnemy
                        and getDistance(b.x, b.y, e.x, e.y) < b.radius + e.radius then
                        -- Pulse Cannon: bullets split into 2 fireballs on impact
                        if b.kind == "bullet" and hasMajor("pulse_cannon") then
                            spawnPulseFireballs(b, e)
                        end

                        -- Frostbite: icicles slow the enemy they hit
                        if b.kind == "icicle" then
                            e.slowTimer = FROST_SLOW_DURATION
                        end

                        damageEnemy(e_idx, getProjectileDamage(b), b.stat)
                        hit = true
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
 
local function printShadowed(text, y)
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.printf(text, 2, y + 2, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(text, 0, y, screenWidth, "center")
end

local function drawMenu()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(background, 0, 0, 0,
        screenWidth / background:getWidth(),
        screenHeight / background:getHeight())
    love.graphics.setFont(menuFont)
    printShadowed("Press Enter to start", screenHeight - 70)
    printShadowed("Press T for tutorial", screenHeight - 35)
    love.graphics.setFont(defaultFont)
end

local function drawTutorial()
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
    entry("Pause", "Escape or E pauses the game and shows your stats and major upgrades.")
    entry("Dialogue", "Space or Enter continues. Up and Down or mouse wheel to change selection.")

    y = y + 8
    heading("UPGRADES")
    entry("Rounds", "Defeat every enemy to clear the round and choose 1 of 3 upgrades. Defeated enemies sometimes drop potions: walk over one to heal.")
    entry("Ascensions", "After every 5th round, ascend - choosing between a Wizard and a Cybernetic upgrade that changes how you fight.")

    y = y + 8
    heading("STATS")
    entry("Health", "How much damage you can take. You lose when it reaches 0.")
    entry("Health regen", "Restore health every second.")
    entry("Speed", "How fast you move.")
    entry("Armor", "Flat damage removed from every hit you take, after applying damage reduction. Cannot reduce damage below 1.")
    entry("Damage reduction", "Percent of incoming damage ignored, before applying armor. Damage reduction cannot exceed 95%.")
    entry("Physical power", "The base damage of physical attacks, such as bullets and many other cybernetic weapons.")
    entry("Magic power", "The base damage of magic attacks, such as fireballs and many other wizard spells.")
    entry("Physical and magic multipliers", "A percent bonus applied to that type of power.")
    entry("Attack speed", "How fast you fire your basic attack.")
    entry("Cast speed", "How fast your timed spells recharge.")

    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.printf("Press Escape to return", 0, screenHeight - 40, screenWidth, "center")

    love.graphics.setFont(defaultFont)
    love.graphics.setColor(1, 1, 1, 1)
end

function drawPauseMenu()
    -- Dim the frozen game underneath
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)

    local boxW, boxH = 380, 560
    local boxX = (screenWidth - boxW) / 2
    local boxY = (screenHeight - boxH) / 2
    love.graphics.setColor(0.1, 0.1, 0.15, 0.95)
    love.graphics.rectangle("fill", boxX, boxY, boxW, boxH, 8, 8)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("line", boxX, boxY, boxW, boxH, 8, 8)

    love.graphics.setFont(menuFont)
    love.graphics.printf("PAUSED", boxX, boxY + 15, boxW, "center")
    love.graphics.setFont(defaultFont)

    local function pct(x) return fmt(x * 100) .. "%" end

    local lines = {
        "Health: " .. math.floor(math.max(0, player.hp)) .. " / " .. fmt(player.maxHp),
        string.format("Health regen: %.1f HP/s", player.regen),
        "Speed: " .. pct(player.speed / BASE_SPEED),
        "",
        "Defense",
        "    Armor: " .. fmt(player.defense),
        "    Damage reduction: " .. pct(getDamageReduction()),
        "",
        "Damage",     
        "    Physical power: " .. fmt(player.attackPower + (player.armoredBullets and player.defense or 0)),            "    Magic power: " .. fmt(player.magicPower),
        "    Physical multiplier: " .. pct(player.attackMult),
        "    Magic multiplier: " .. pct(player.magicMult),
        "    Attack speed: " .. pct(player.attackSpeed),
        "    Cast speed: " .. pct(player.castSpeed), 
    }
    table.insert(lines, "")
    table.insert(lines, "Major upgrades")
    for i = 1, MAX_MAJOR do
        local m = player.majorUpgrades[i]
        table.insert(lines, "    " .. i .. ". " .. (m and (m.pool .. " - " .. m.name) or "(empty)"))
    end

    for i, line in ipairs(lines) do
        love.graphics.print(line, boxX + 24, boxY + 65 + (i - 1) * 20)
    end

    love.graphics.printf("Press Escape to resume", boxX, boxY + boxH - 35, boxW, "center")
end

function love.draw()
    love.graphics.setFont(defaultFont)

    --draw game over screen if player is dead
    if love.update == love.gameover then
        love.graphics.clear(0, 0, 0)
        love.graphics.setColor(1, 0, 0)
        love.graphics.printf("GAME OVER", 0, screenHeight / 2 - 30, screenWidth, "center")
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("Reached round " .. round .. "  -  Kills: " .. score, 0, screenHeight / 2, screenWidth, "center")
        love.graphics.printf("Press Enter to continue", 0, screenHeight / 2 + 30, screenWidth, "center")
        return
    end
    --draw main menu if in main menu state
    if love.update == love.menu then
        drawMenu()
        return
    end
    -- draw tutorial if in tutorial state
    if love.update == love.tutorial then
        drawTutorial()
        return
    end
 
    love.graphics.setColor(1, 1, 1, 1)
 
    cam:attach()
        gameMap:drawLayer(gameMap.layers["Ground"])
        gameMap:drawLayer(gameMap.layers["Trees"])
    cam:detach()

    -- Orbital Strike warning circles
    for _, s in ipairs(strikes) do
        if not s.landed then
            local p = s.timer / ORBITAL_FALL_TIME
            love.graphics.setColor(0, 0, 0, 0.25 + 0.3 * p)   -- gets darker as the strike nears
            love.graphics.circle("fill", s.x, s.y, ORBITAL_RADIUS)
            love.graphics.setColor(0, 0, 0, 0.8)
            love.graphics.circle("line", s.x, s.y, ORBITAL_RADIUS)
        end
    end
 
    -- Celestial Cloak damage radius
    if player.cloakActive then
        love.graphics.setColor(CLOAK_TINT[1], CLOAK_TINT[2], CLOAK_TINT[3], 0.15)
        love.graphics.circle("fill", player.x, player.y, CLOAK_RADIUS)
        love.graphics.setColor(CLOAK_TINT[1], CLOAK_TINT[2], CLOAK_TINT[3], 0.6)
        love.graphics.circle("line", player.x, player.y, CLOAK_RADIUS)
    end

    drawHealthDrops()
    love.graphics.setColor(1, 1, 1, 1)

    -- Draw player (light blue while the cloak is active, red flash on top when hit)
    local flash = player.hitFlashTimer / HIT_FLASH_TIME
    local tr, tg, tb = 1, 1, 1
    if player.cloakActive then tr, tg, tb = CLOAK_TINT[1], CLOAK_TINT[2], CLOAK_TINT[3] end
    love.graphics.setColor(tr, tg * (1 - 0.8 * flash), tb * (1 - 0.8 * flash), 1)
    local sprite = playerSprites[player.spriteKey]
    sprite.animation:draw(sprite.image, player.x, player.y, 0, 1.5, 1.5, 16, 16)
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Arcane Orbit orbs (giant fireball sprite as a placeholder)
    if player.hasOrbit then
        love.graphics.setColor(1, 1, 1, 1)
        for _, orb in ipairs(getOrbPositions()) do
            giantFireballAnimation:draw(giantFireballImage, orb.x, orb.y, 0,
                ORBIT_SPRITE_SCALE, ORBIT_SPRITE_SCALE, giantFireballW / 2, giantFireballH / 2)
        end
    end

    -- Draw enemies (light blue while slowed, red flash on top when hit)
    for _, e in ipairs(enemies) do
        local flash = e.hitFlash / HIT_FLASH_TIME
        local r, g, b = 1, 1, 1
        if e.poisoned and e.slowTimer > 0 then r, g, b = 0.3, 0.9, 0.9        -- poisoned and slowed: teal
        elseif e.poisoned then r, g, b = 0.5, 1, 0.5                          -- poisoned: green
        elseif e.slowTimer > 0 then r, g, b = 0.35, 0.6, 1 end                -- slowed: blue
        local enemyType = ENEMY_TYPES[e.kind]
        local tint = enemyType.tint
        local scale = 1.5 * enemyType.radius / ENEMY_TYPES.grunt.radius
        love.graphics.setColor(r * tint[1], g * tint[2] * (1 - 0.8 * flash), b * tint[3] * (1 - 0.8 * flash), 1)
        e.animation:draw(cyborgImage, e.x, e.y, 0, scale, scale, 16, 16)
    end
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Enemy shots: red orbs with a pale core
    for _, shot in ipairs(enemyShots) do
        love.graphics.setColor(0.9, 0.1, 0.2, 1)
        love.graphics.circle("fill", shot.x, shot.y, ENEMY_SHOT_RADIUS)
        love.graphics.setColor(1, 0.85, 0.85, 1)
        love.graphics.circle("fill", shot.x, shot.y, ENEMY_SHOT_RADIUS * 0.4)
    end

    -- Draw bullets (yellow)
    love.graphics.setColor(1, 1, 1, 1)
    for _, b in ipairs(bullets) do
        if b.kind == "bullet" then
            bulletAnimation:draw(bulletImage, b.x, b.y, b.angle, 1, 1, bulletW / 2, bulletH / 2)
        elseif b.kind == "giant_fireball" then
            giantFireballAnimation:draw(giantFireballImage, b.x, b.y, b.angle, GIANT_FIREBALL_SCALE, GIANT_FIREBALL_SCALE, giantFireballW / 2, giantFireballH / 2)
        elseif b.kind == "icicle" then
            love.graphics.setColor(0.35, 0.6, 1, 1)  -- light blue, so they read as ice
            giantFireballAnimation:draw(giantFireballImage, b.x, b.y, b.angle, ICICLE_SCALE, ICICLE_SCALE, giantFireballW / 2, giantFireballH / 2)
            love.graphics.setColor(1, 1, 1, 1)
        else
            fireballAnimation:draw(fireballImage, b.x, b.y, b.angle, 1, 1, fireballW / 2, fireballH / 2)
        end
    end

    -- Orbital Strike: falling sprite, then the blast flash
    for _, s in ipairs(strikes) do
        if s.landed then
            local a = s.blastTimer / ORBITAL_BLAST_TIME
            love.graphics.setColor(1, 0.7, 0.2, 0.6 * a)
            love.graphics.circle("fill", s.x, s.y, ORBITAL_RADIUS)
        else
            local p = s.timer / ORBITAL_FALL_TIME
            local startY = -bigHurtyW * ORBITAL_SPRITE_SCALE   -- once rotated, its width is the vertical length
            local y = startY + (s.y - startY) * p * p
            love.graphics.setColor(1, 1, 1, 1)
            bigHurtyAnimation:draw(bigHurtyImage, s.x, y, math.pi / 2, ORBITAL_SPRITE_SCALE, ORBITAL_SPRITE_SCALE, bigHurtyW / 2, bigHurtyH / 2)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)

    for _, bl in ipairs(blasts) do
        local a = bl.timer / PORTAL_BLAST_TIME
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
            local alpha = 1 - (n.timer / DAMAGE_NUMBER_TIME)
            local c = (n.stat == "magic") and MAGIC_NUMBER_COLOR or PHYSICAL_NUMBER_COLOR
            love.graphics.setColor(0, 0, 0, alpha * 0.8)              -- shadow, so the number reads on any background
            love.graphics.print(n.text, n.x + 1, n.y + 1)
            love.graphics.setColor(c[1], c[2], c[3], alpha)
            love.graphics.print(n.text, n.x, n.y)
        end
    end
    love.graphics.setFont(defaultFont)
    love.graphics.setColor(1, 1, 1, 1)
 
    -- Red flash when hit at critical health (under the HUD, so HP stays readable)
    if player.screenFlashTimer > 0 and love.update == love.gameplay then
        local strength = player.screenFlashTimer / SCREEN_FLASH_TIME
        love.graphics.setColor(1, 0, 0, SCREEN_FLASH_TINT * strength)
        love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)

        -- Edge glow: nested outlines that get fainter toward the middle
        local step = 4
        love.graphics.setLineWidth(step)
        for inset = 0, SCREEN_FLASH_EDGE_WIDTH - step, step do
            local fade = 1 - inset / SCREEN_FLASH_EDGE_WIDTH
            love.graphics.setColor(0.8, 0, 0, SCREEN_FLASH_EDGE * fade * strength)
            love.graphics.rectangle("line", inset + step / 2, inset + step / 2,
                screenWidth - 2 * inset - step, screenHeight - 2 * inset - step)
        end
        love.graphics.setLineWidth(1)
    end

    -- Damage taken and healing: large, outlined, and drawn over the flash
    love.graphics.setFont(playerDamageFont)
    for _, n in ipairs(damageNumbers) do
        if n.stat == "player" or n.stat == "heal" then
            local color = n.stat == "heal" and HEAL_NUMBER_COLOR or PLAYER_NUMBER_COLOR
            -- stays solid for the first half, then fades
            local alpha = math.min(1, 2 * (1 - n.timer / DAMAGE_NUMBER_TIME))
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
 
    -- Dialogue UI is drawn last so it sits on top of everything
    love.graphics.setColor(1, 1, 1, 1)
    narrator:draw()

    --Draw pause menu if game is paused
    if love.update == love.paused then
        drawPauseMenu()
    end
end
 