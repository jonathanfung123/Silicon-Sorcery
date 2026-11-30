-- The boss that leads every 5th round: a giant cyborg that fires volleys,
-- lobs boulders and calls in grunts.
-- Uses the globals `player`, `enemies`, `enemyShots`, `blasts`, `waveSize`,
-- `screenWidth` and `screenHeight` from main.lua.

local Boss = {}

Boss.EVERY_ROUNDS = 5
Boss.ESCORT_SHARE = 0.5             -- escorts, as a share of a normal wave

-- Stats. hp and damage multiply the round's grunt values, like the other enemy types.
Boss.TYPE = { hp = 60, damage = 3, speed = 45, radius = 64, tint = { 0.75, 0.2, 0.2 } }

local RING_INTERVAL = 3.5           -- seconds between rings
local RING_SHOTS = 16
local FAN_INTERVAL = 2              -- seconds between aimed fans
local FAN_SHOTS = 5
local FAN_STEP = math.rad(12)       -- angle between shots in a fan
local THROW_INTERVAL = 5            -- seconds between boulder volleys
local THROW_COUNT = 3               -- one at the player, the rest nearby
local THROW_SPREAD_MIN = 90         -- how far the others land from the player
local THROW_SPREAD_MAX = 160
local SUMMON_INTERVAL = 6
local SUMMON_COUNT = 4
local SUMMON_MAX_ALIVE = 8          -- so a long fight can't flood the screen
local BANNER_TIME = 2.5

local spawnEnemy, throwBoulder, room    -- from main.lua
local bannerTimer = 0

function Boss.setup(deps)
    spawnEnemy, throwBoulder, room = deps.spawnEnemy, deps.throwBoulder, deps.room
end

function Boss.isBossRound(round)
    return round % Boss.EVERY_ROUNDS == 0
end

-- Called as each round starts
function Boss.startRound(round)
    bannerTimer = Boss.isBossRound(round) and BANNER_TIME or 0
end

-- Fields a newly spawned boss needs on top of the usual enemy ones
function Boss.init(e)
    e.maxHp = e.enemy_hp
    e.onScreen = false
    e.ringTimer = RING_INTERVAL / 2
    e.fanTimer = FAN_INTERVAL / 2
    e.bossThrowTimer = THROW_INTERVAL / 2
    e.bossSummonTimer = 1
    e.ringTurn = 0
end

local function shoot(e, angle)
    table.insert(enemyShots, {
        x = e.x,
        y = e.y,
        dx = math.cos(angle),
        dy = math.sin(angle),
        damage = e.damage / Boss.TYPE.damage,    -- one grunt hit
        level = e.level,
        kind = e.kind,
        from = e,                                -- who fired it (for Repentance)
    })
end

local function fireRing(e)
    local step = 2 * math.pi / RING_SHOTS
    -- every other ring is turned half a step, so standing still isn't safe
    e.ringTurn = (e.ringTurn + 1) % 2
    for i = 0, RING_SHOTS - 1 do
        shoot(e, (i + e.ringTurn / 2) * step)
    end
end

local function fireFan(e)
    local aim = math.atan2(player.y - e.y, player.x - e.x)
    for i = 1, FAN_SHOTS do
        shoot(e, aim + (i - (FAN_SHOTS + 1) / 2) * FAN_STEP)
    end
end

local function throwVolley(e)
    throwBoulder(e)     -- at the player
    local start = math.random() * 2 * math.pi
    for i = 1, THROW_COUNT - 1 do
        local a = start + i * (2 * math.pi / (THROW_COUNT - 1))
        local d = THROW_SPREAD_MIN + math.random() * (THROW_SPREAD_MAX - THROW_SPREAD_MIN)
        throwBoulder(e,
            math.max(0, math.min(screenWidth, player.x + math.cos(a) * d)),
            math.max(0, math.min(screenHeight, player.y + math.sin(a) * d)))
    end
end

local function summon(e)
    local alive = 0
    for _, other in ipairs(enemies) do
        if other.fromBoss then alive = alive + 1 end
    end
    local count = math.min(SUMMON_COUNT, SUMMON_MAX_ALIVE - alive, room())
    if count <= 0 then return end

    local start = math.random() * 2 * math.pi
    for i = 1, count do
        local a = start + i * (2 * math.pi / count)
        local reach = e.radius + 24
        spawnEnemy("grunt", e.x + math.cos(a) * reach, e.y + math.sin(a) * reach, e.level)
        local grunt = enemies[#enemies]
        grunt.summoned = true       -- extras, so they leave no potions
        grunt.fromBoss = true
        waveSize = waveSize + 1     -- keeps the round progress bar honest
    end
    table.insert(blasts, { x = e.x, y = e.y, radius = e.radius + 30,
                           timer = 0.25, color = { 1, 0.3, 0.3 } })
end

function Boss.update(dt)
    if bannerTimer > 0 then bannerTimer = bannerTimer - dt end

    local bosses = {}   -- collected first, since summoning grows `enemies`
    for _, e in ipairs(enemies) do
        if e.kind == "boss" then table.insert(bosses, e) end
    end

    for _, e in ipairs(bosses) do
        -- attacks start once it has walked on screen
        e.onScreen = e.onScreen or (e.x >= 0 and e.x <= screenWidth and e.y >= 0 and e.y <= screenHeight)
        if e.onScreen and (e.stunTimer or 0) <= 0 then
            local function ready(timer, interval)
                e[timer] = e[timer] - dt
                if e[timer] > 0 then return false end
                e[timer] = interval
                return true
            end

            -- Smoke Bomb: no attacks while the player is hidden
            local hidden = player.smokeTimer > 0
            if not hidden and ready("ringTimer", RING_INTERVAL) then fireRing(e) end
            if not hidden and ready("fanTimer", FAN_INTERVAL) then fireFan(e) end
            if not hidden and ready("bossThrowTimer", THROW_INTERVAL) then throwVolley(e) end
            if ready("bossSummonTimer", SUMMON_INTERVAL) then summon(e) end
        end
    end
end

-- Health bar under the top HUD, and a warning as the round starts
function Boss.draw(font)
    local previous = love.graphics.getFont()
    love.graphics.setFont(font)

    for _, e in ipairs(enemies) do
        if e.kind == "boss" then
            local w, h = 400, 16
            local x, y = (screenWidth - w) / 2, 78
            love.graphics.setColor(0, 0, 0, 0.6)
            love.graphics.rectangle("fill", x, y, w, h, 4, 4)
            love.graphics.setColor(0.85, 0.15, 0.15, 1)
            love.graphics.rectangle("fill", x, y, w * math.max(0, e.enemy_hp / e.maxHp), h, 4, 4)
            love.graphics.setColor(1, 1, 1, 0.8)
            love.graphics.rectangle("line", x, y, w, h, 4, 4)
        end
    end

    if bannerTimer > 0 then
        local alpha = math.min(1, bannerTimer)
        love.graphics.setColor(0, 0, 0, alpha)
        love.graphics.printf("BOSS ROUND", 2, 112, screenWidth, "center")
        love.graphics.setColor(1, 0.25, 0.25, alpha)
        love.graphics.printf("BOSS ROUND", 0, 110, screenWidth, "center")
    end

    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

return Boss
