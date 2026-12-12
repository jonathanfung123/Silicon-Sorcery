-- Enemy spawning and behaviour: shooters, tanks and their shots and boulders.
-- Uses the globals `player`, `enemies`, `enemyShots`, `boulders`, `blasts`, `round`,
-- `waveSize`, `toSpawn`, `screenWidth`, `screenHeight` and `cyborgAnimation` from main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local Records = require 'records'
local Boss = require 'boss'
local Warden = require 'warden'
local Stalker = require 'stalker'
local Twins = require 'twins'
local Levels = require 'levels'
local Vampire = require 'vampire'
local Desert = require 'desert'
local Arenas = require 'arenas'
local World = require 'world'
local Golems = require 'golems'
local Cyber = require 'cyber'
local Collide = require 'collide'

local Enemies = {}

local hurtPlayer, getDistance       -- from main.lua

function Enemies.setup(deps)
    hurtPlayer, getDistance = deps.hurtPlayer, deps.getDistance
end

-- Pushes overlapping enemies apart, and off the player's center, so they surround instead of stacking
function Enemies.separate()
    -- Unit vector from (x1, y1) to (x2, y2), and the distance; random direction if they coincide
    local function direction(x1, y1, x2, y2)
        local dx, dy = x2 - x1, y2 - y1
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 0 then return dx / d, dy / d, d end
        local a = math.random() * 2 * math.pi
        return math.cos(a), math.sin(a), 0
    end

    -- bats are left out: they fly through the crowd and the player
    local walkers = {}
    for _, e in ipairs(enemies) do
        if e.kind ~= "bat" and e.kind ~= "worm" and not e.leap and not e.fixed and not e.flies then walkers[#walkers + 1] = e end
    end

    for _ = 1, C.SEPARATION_PASSES do
        for i = 1, #walkers - 1 do
            local a = walkers[i]
            for j = i + 1, #walkers do
                local b = walkers[j]
                local spacing = a.radius + b.radius + C.ENEMY_GAP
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

        Heroes.standing(function()      -- nobody can be walked through
            for _, e in ipairs(walkers) do
                local spacing = e.radius + player.radius - C.ENEMY_PLAYER_OVERLAP
                local nx, ny, d = direction(player.x, player.y, e.x, e.y)
                if d < spacing then
                    e.x = player.x + nx * spacing
                    e.y = player.y + ny * spacing
                end
            end
        end)
    end

    -- An enemy that has walked fully on screen stays there, whether it moves, is pushed
    -- or is knocked back, so it can always be seen and reached
    for _, e in ipairs(walkers) do
        e.entered = e.entered or World.seen(e.x, e.y, e.radius)
        if e.entered then e.x, e.y = World.clamp(e.x, e.y, e.radius) end
    end
end

-- Seconds between enemy spawns, shrinking each round. Capped at a minimum spawn interval.
function Enemies.getSpawnInterval()
    local rate = math.min(C.MAX_SPAWNS_PER_SECOND, C.BASE_SPAWNS_PER_SECOND + C.SPAWN_RATE_PER_ROUND * (round - 1))
    return 1 / rate
end

--
-- The cap on how many are on the board
--

local closed = false    -- full: the wave waits until a batch's worth of room opens up
local batching = false  -- that room has opened, and the wave is rushing back in

local function slots(kind)
    return C.ENEMY_TYPES[kind].slots or 1
end

function Enemies.slotsUsed()
    local used = Desert.burrowed()      -- only worms burrow, 1 slot each
    if Enemies.pending then used = used + Enemies.pending() end      -- still rising (horde.lua)
    for _, e in ipairs(enemies) do used = used + slots(e.kind) end
    return used
end

-- Slots that summons may fill. None while the wave is waiting for its batch.
function Enemies.room()
    if closed and toSpawn > 0 then return 0 end
    return math.max(0, C.MAX_ON_BOARD - Enemies.slotsUsed())
end

function Enemies.resetCrowd()
    closed, batching = false, false
end

-- Whether the next of the wave comes in now, `waited` seconds after the last one
function Enemies.waveReady(kind, waited)
    local free = C.MAX_ON_BOARD - Enemies.slotsUsed()
    if closed then
        if free < C.BATCH_SIZE then return false end
        closed, batching = false, true
    end
    if slots(kind) > free then
        closed, batching = true, false
        return false
    end
    return waited >= (batching and C.BATCH_INTERVAL or Enemies.getSpawnInterval())
end

-- Bullets in a shooter's volley: 1 in the first act, 2 in the second, and so on
function Enemies.shotCount(atRound)
    return math.min(C.SHOOTER_MAX_SHOTS, Levels.act(atRound))
end

-- Shooters walk on screen, hold their range while drifting sideways, and fire at the player.
-- Vampires move the same way but don't fire.
function Enemies.updateShooter(e, dt, speed)
    if not e.entered then
        e.entered = World.seen(e.x, e.y, e.radius)
    end

    local target = e.lure or player    -- a shooter may go for the turret instead
    local toPlayer = math.atan2(target.y - e.y, target.x - e.x)
    local dist = getDistance(target.x, target.y, e.x, e.y)
    local angle

    if not e.entered then
        -- head for the middle of the screen, which is sure to bring it into view
        -- (on a bigger map, for its target)
        angle = World.big and toPlayer or math.atan2(screenHeight / 2 - e.y, screenWidth / 2 - e.x)
    elseif dist < C.SHOOTER_RETREAT_RANGE then
        angle = toPlayer + math.pi
    elseif dist > C.SHOOTER_RANGE then
        angle = toPlayer
    else
        angle = toPlayer + e.strafeDir * math.pi / 2
        speed = speed * C.SHOOTER_STRAFE_MULT
    end

    e.x = e.x + math.cos(angle) * speed * dt
    e.y = e.y + math.sin(angle) * speed * dt

    if not e.entered or e.kind ~= "shooter" then return end
    e.fireTimer = e.fireTimer - dt * (e.attackRate or 1)
    -- Smoke Bomb: it holds fire while it can't see the player
    if e.fireTimer <= 0 and not (target == player and player.smokeTimer > 0)
        and World.sight(e.x, e.y, target.x, target.y) then
        e.fireTimer = C.SHOOTER_FIRE_INTERVAL
        local aim = math.atan2(target.y - e.y, target.x - e.x)
        for i = 1, Enemies.shotCount(round) do
            -- the first goes straight at the player, the rest alternate to either side
            local a = aim + (i % 2 == 0 and 1 or -1) * math.floor(i / 2) * C.SHOOTER_SHOT_SPREAD
            table.insert(enemyShots, {
                x = e.x,
                y = e.y,
                dx = math.cos(a),
                dy = math.sin(a),
                damage = e.damage,
                level = e.level,
                kind = e.kind,
                from = e,                       -- who fired it (for Repentance)
            })
        end
    end
end

function Enemies.updateShots(dt)
    for i = #enemyShots, 1, -1 do
        local shot = enemyShots[i]
        shot.x = shot.x + shot.dx * C.ENEMY_SHOT_SPEED * dt
        shot.y = shot.y + shot.dy * C.ENEMY_SHOT_SPEED * dt

        local golem = Golems.touching(shot.x, shot.y, C.ENEMY_SHOT_RADIUS)
        local struck = false
        Heroes.standing(function()
            if getDistance(player.x, player.y, shot.x, shot.y) < player.radius + C.ENEMY_SHOT_RADIUS then
                hurtPlayer(shot.damage, shot.level, nil, shot)
                struck = true
                return true             -- one shot, one hero
            end
        end)
        if struck then
            table.remove(enemyShots, i)
        elseif golem then               -- golems block shots too
            Golems.hurt(golem, shot.damage)
            table.remove(enemyShots, i)
        elseif shot.x < 0 or shot.x > World.width or shot.y < 0 or shot.y > World.height
            or World.shotStopped(shot) then
            table.remove(enemyShots, i)
        end
    end
end

-- The types in a wave, in random spawn order
function Enemies.buildSpawnQueue(size)
    local queue = {}
    local rules = C.WAVE_RULES[round] or {}
    for _, name in ipairs({ "shooter", "tank", "vampire", "darkmage", "mechamage", "sludge" }) do
        local t = C.ENEMY_TYPES[name]
        if round >= t.firstRound then
            local share = math.min(t.maxShare, t.share + t.shareStep * (round - t.firstRound))
            local rule = rules[name] or {}
            local count = math.max(rule.min or 1, math.floor(size * share + 0.5))
            if rule.max then count = math.min(count, rule.max) end
            for _ = 1, count do table.insert(queue, name) end
        end
    end
    if Arenas.themes[Arenas.forRound(round)].name == "Desert" then
        for _, name in ipairs({ "worm", "mummy" }) do
            local count = math.max(1, math.floor(size * C.ENEMY_TYPES[name].share + 0.5))
            for _ = 1, count do table.insert(queue, name) end
        end
    end
    while #queue < size do table.insert(queue, "grunt") end

    for i = #queue, 2, -1 do
        local j = math.random(i)
        queue[i], queue[j] = queue[j], queue[i]
    end
    return queue
end

local function armorTier(kind, mini)
    return kind == "boss" and (mini and "mini" or "boss") or C.ENEMY_ARMOR_TIER[kind] or "weak"
end

-- A new monster's armor: its tier's range, a step further up it for each world after the
-- forest (forest, desert, wasteland, volcano, ice, steel arena)
function Enemies.armorFor(kind, mini)
    local range = C.ENEMY_ARMOR[armorTier(kind, mini)]
    local world = math.min(C.ENEMY_ARMOR_WORLDS, Levels.act(round))
    local progress = (world - 1) / (C.ENEMY_ARMOR_WORLDS - 1)
    return math.floor(range[1] + (range[2] - range[1]) * progress + 0.5)
end

-- What a monster's health is scaled by to make up for its armor: the share of a hit that
-- gets through armor in the middle of its tier's range. So it takes as much to kill as it
-- did before monsters had armor when its armor is mid-range: a little less early on, more
-- later.
function Enemies.armorHealthMult(kind, mini)
    local range = C.ENEMY_ARMOR[armorTier(kind, mini)]
    return C.ARMOR_SCALE / (C.ARMOR_SCALE + (range[1] + range[2]) / 2)
end

function Enemies.spawn(kind, x, y, level)
    local enemyType = C.ENEMY_TYPES[kind]
    level = level or 1
    if kind == "darkmage" or kind == "mechamage" then level = 1 end   -- only the one kind of each
    if kind == "sludge" and level < 3 then          -- acid, fire or ice, as far as the round goes
        level = math.random(3, math.max(3, Levels.newest(round)))
    end
    -- (the Stalker and the Storm Twins have no pages in the bestiary yet)
    if kind ~= "tap" and not (kind == "boss" and (Stalker.claims() or Twins.claims())) then
        Records.monster(kind, level, "seen")
    end
    local power = Levels.list[level]
    local newEnemy = {
        kind = kind,
        level = level,
        x = x,
        y = y,
        enemy_hp = (C.ENEMY_BASE_HP + C.ENEMY_HP_PER_ROUND * (round - 1)) * enemyType.hp * power.hp,
        damage = (C.ENEMY_BASE_DAMAGE + math.floor((round - 1) / C.ROUNDS_PER_DAMAGE_POINT)) * enemyType.damage * power.damage,
        speed = enemyType.speed * power.speed * (1 + (math.random() * 2 - 1) * C.ENEMY_SPEED_VARIATION),
        -- only grunts flank and cut the player off
        flank = kind == "grunt" and (math.random() * 2 - 1) * C.ENEMY_MAX_FLANK or 0,
        lead = kind == "grunt" and math.random() * C.ENEMY_MAX_LEAD or 0,
        radius = enemyType.radius,

        -- shooters only
        entered = false,
        strafeDir = math.random() < 0.5 and -1 or 1,
        fireTimer = C.SHOOTER_FIRST_SHOT_MIN + math.random() * (C.SHOOTER_FIRE_INTERVAL - C.SHOOTER_FIRST_SHOT_MIN),

        -- tanks only
        onScreen = false,
        summonTimer = C.TANK_SUMMON_INTERVAL / 2,
        summonsLeft = C.TANK_MAX_SUMMONS,
        throwTimer = C.TANK_THROW_INTERVAL_MIN / 2,

        slowTimer = 0,                          -- time left on a slow
        hitFlash = 0,                           -- Time left for hit flash effect
        animation = cyborgAnimation:clone()     -- each enemy gets its own animation clock
    }
    newEnemy.animation:gotoFrame(math.random(1, 4)) -- so they don't all animate in sync
    if kind == "boss" and Heroes.partnered() then newEnemy.enemy_hp = newEnemy.enemy_hp * C.COOP_BOSS_HP end
    if kind == "boss" then Boss.init(newEnemy) end
    if kind == "boss" and Warden.claims() then Warden.init(newEnemy) end
    if kind == "boss" and Stalker.claims() then Stalker.init(newEnemy) end
    if kind == "boss" and Twins.claims() then Twins.init(newEnemy) end
    newEnemy.armor = Enemies.armorFor(kind, kind == "boss" and Stalker.claims())
    newEnemy.enemy_hp = newEnemy.enemy_hp * Enemies.armorHealthMult(kind, kind == "boss" and Stalker.claims())
    if kind == "vampire" then Vampire.init(newEnemy) end
    if kind == "bat" then newEnemy.wingPhase = math.random() * 2 * math.pi end
    newEnemy.maxHp = newEnemy.enemy_hp
    if kind == "mummy" then Desert.initMummy(newEnemy) end
    if kind == "worm" then
        Desert.addWorm(newEnemy)        -- starts underground, outside `enemies`
        return
    end
    table.insert(enemies, newEnemy)
end

-- Lands at (x, y), or where the player is now, so moving dodges it
function Enemies.throwBoulder(tank, x, y)
    table.insert(boulders, {
        fromX = tank.x,
        fromY = tank.y,
        x = x or player.x,
        y = y or player.y,
        damage = tank.damage * C.BOULDER_DAMAGE_MULT,
        level = tank.level,
        kind = tank.kind,
        from = tank,                -- who threw it (for Repentance)
        timer = 0,
    })
end

function Enemies.updateBoulders(dt)
    for i = #boulders, 1, -1 do
        local rock = boulders[i]
        rock.timer = rock.timer + dt
        if rock.timer >= C.BOULDER_FLIGHT_TIME then
            Heroes.standing(function()      -- everyone under it, with their golems and turret
                if getDistance(player.x, player.y, rock.x, rock.y) < C.BOULDER_BLAST_RADIUS then
                    hurtPlayer(rock.damage, rock.level, nil, rock)
                end
                for _, g in ipairs(Golems.list()) do
                    if getDistance(g.x, g.y, rock.x, rock.y) < C.BOULDER_BLAST_RADIUS then Golems.hurt(g, rock.damage) end
                end
                local turret = Cyber.turret()
                if turret and getDistance(turret.x, turret.y, rock.x, rock.y) < C.BOULDER_BLAST_RADIUS then
                    Cyber.hurtTurret(turret, rock.damage)
                end
            end)
            table.insert(blasts, { x = rock.x, y = rock.y, radius = C.BOULDER_BLAST_RADIUS,
                                   timer = C.PORTAL_BLAST_TIME, color = { 0.75, 0.55, 0.35 } })
            table.remove(boulders, i)
        end
    end
end

-- Summoning and throwing, for every tank that has walked on screen
function Enemies.updateTanks(dt)
    local summoners = {}
    for _, e in ipairs(enemies) do
        if e.kind == "tank" and not e.asleep and (e.stunTimer or 0) <= 0 then
            Heroes.target(e.x, e.y)
            e.onScreen = e.onScreen or World.seen(e.x, e.y)
            if e.onScreen then
                e.throwTimer = e.throwTimer - dt * (e.attackRate or 1)
                if e.throwTimer <= 0 and player.smokeTimer <= 0 then     -- not into Smoke Bomb
                    e.throwTimer = C.TANK_THROW_INTERVAL_MIN
                        + math.random() * (C.TANK_THROW_INTERVAL_MAX - C.TANK_THROW_INTERVAL_MIN)
                    Enemies.throwBoulder(e)
                end

                e.summonTimer = e.summonTimer - dt * (e.attackRate or 1)
                if e.summonTimer <= 0 and e.summonsLeft > 0 then
                    e.summonTimer = C.TANK_SUMMON_INTERVAL
                    table.insert(summoners, e)
                end
            end
        end
    end

    Heroes.use(1)
    -- added after the loop, since summoning grows the list being walked
    for _, tank in ipairs(summoners) do
        local start = math.random() * 2 * math.pi
        local count = math.min(C.TANK_SUMMON_COUNT, Enemies.room())
        if count > 0 then tank.summonsLeft = tank.summonsLeft - 1 end     -- a full board doesn't use one up
        for i = 1, count do
            local a = start + i * (2 * math.pi / count)
            local reach = tank.radius + 24
            Enemies.spawn("grunt", tank.x + math.cos(a) * reach, tank.y + math.sin(a) * reach, tank.level)
            local grunt = enemies[#enemies]
            grunt.summoned = true
            -- one called up behind a thorn barrier stays on its caller's side
            if Collide.free(grunt.x, grunt.y, grunt.radius * 0.85) then grunt.settledX, grunt.settledY = grunt.x, grunt.y end
            waveSize = waveSize + 1       -- keeps the round progress bar honest
        end
        if count > 0 then
            table.insert(blasts, { x = tank.x, y = tank.y, radius = tank.radius + 30,
                                   timer = C.PORTAL_BLAST_TIME, color = { 1, 0.3, 0.3 } })
        end
    end
end

return Enemies
