-- The Wizard's skill masteries: Meteor and Cluster Bomb (Giant Fireball), Deep
-- Freeze and Shatter (Frostbite Staff). Epidemic and Corrosion, for Spreading
-- Plague, are single rules in main.lua.
-- Uses the globals `player`, `enemies`, `blasts`, `screenWidth` and `screenHeight`.

local C = require 'constants'
local Skills = require 'skills'
local Sfx = require 'sfx'

local Sorcery = {}

local damageEnemy, getPower, addProjectile      -- from main.lua
local meteors, bombs, fires, shatters = {}, {}, {}, {}

function Sorcery.setup(deps)
    damageEnemy, getPower, addProjectile = deps.damageEnemy, deps.getPower, deps.addProjectile
end

-- Clears everything in flight: a new round or run
function Sorcery.reset()
    meteors, bombs, fires, shatters = {}, {}, {}, {}
end

local function has(id)
    return Skills.find(player, id) ~= nil
end

-- What one Giant Fireball hit deals
local function fireballDamage()
    local mods = Skills.mods(player, "giant_fireball")
    return getPower("magic") * C.PROJECTILES.giant_fireball.pct * mods.damage
end

local function hitCircle(x, y, radius, damage)
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if (e.x - x)^2 + (e.y - y)^2 < (radius + e.radius)^2 then damageEnemy(i, damage, "magic") end
    end
end

local function flash(x, y, radius, color)
    table.insert(blasts, { x = x, y = y, radius = radius, timer = C.PORTAL_BLAST_TIME, color = color })
end

--
-- Giant Fireball
--

-- Meteor: instead of flying out, it falls on the cursor
function Sorcery.castMeteor(aimX, aimY)
    local mods = Skills.mods(player, "giant_fireball")
    local count = 1 + mods.projectiles
    for i = 1, count do
        local off = (i - (count + 1) / 2) * C.METEOR_SPREAD
        table.insert(meteors, { x = aimX + off, y = aimY, age = 0, radius = C.METEOR_RADIUS * mods.area,
                                burnRadius = C.METEOR_BURN_RADIUS * mods.area,
                                damage = fireballDamage() * C.METEOR_DAMAGE })
    end
    Sfx.play("swoosh", 0.45)
end

-- Cluster Bomb: the burst throws out smaller bombs
function Sorcery.cluster(x, y)
    local mods = Skills.mods(player, "giant_fireball")
    local turn = math.random() * 2 * math.pi     -- it decides what is hit, so it has to replay
    for i = 0, C.CLUSTER_COUNT - 1 do
        local a = turn + i * 2 * math.pi / C.CLUSTER_COUNT
        table.insert(bombs, { fromX = x, fromY = y, x = x + math.cos(a) * C.CLUSTER_REACH,
                              y = y + math.sin(a) * C.CLUSTER_REACH, age = 0,
                              radius = C.CLUSTER_RADIUS * mods.area, damage = fireballDamage() * C.CLUSTER_DAMAGE })
    end
end

--
-- Frostbite Staff
--

-- An icicle from the staff (not a shard) hit this monster
function Sorcery.iceHit(e)
    e.frosted = true
    if not has("deep_freeze") then return end
    e.iceHits = (e.iceHitTime and e.iceHitTime > 0) and e.iceHits + 1 or 1
    e.iceHitTime = C.DEEP_FREEZE_WINDOW
    if e.iceHits >= C.DEEP_FREEZE_HITS then
        local time = C.DEEP_FREEZE_TIME * (e.kind == "boss" and 0.5 or 1)
        e.stunTimer, e.iceBlock, e.iceHits = time, time, 0
        Sfx.play("hit", 2.8)
    end
end

-- Shatter: called as a monster dies. Its shards fly on the next update, so none of
-- main.lua's loops over the monsters is disturbed.
function Sorcery.died(e)
    if has("shatter") and e.frosted and e.slowTimer > 0 then
        table.insert(shatters, { x = e.x, y = e.y })
    end
end

local function release(s)
    local mods = Skills.mods(player, "frostbite")
    for i = 0, C.SHATTER_SHARDS - 1 do
        -- shards slow, but what they kill doesn't shatter in turn
        addProjectile("icicle", s.x, s.y, i * 2 * math.pi / C.SHATTER_SHARDS, C.ICICLE_SPEED,
            C.ICICLE_RADIUS, mods.damage, { scale = C.ICICLE_SCALE * 0.8, shard = true,
                                           travelRemaining = C.SHATTER_RANGE })
    end
    flash(s.x, s.y, 45, { 0.6, 0.85, 1 })
end

--
-- Update and drawing
--

local function updateMeteors(dt)
    for i = #meteors, 1, -1 do
        local m = meteors[i]
        m.age = m.age + dt
        if m.age >= C.METEOR_FALL then
            table.remove(meteors, i)
            hitCircle(m.x, m.y, m.radius, m.damage)
            flash(m.x, m.y, m.radius, { 1, 0.55, 0.15 })
            table.insert(fires, { x = m.x, y = m.y, radius = m.burnRadius, left = C.METEOR_BURN_TIME,
                                  tick = 0, damage = getPower("magic") * C.METEOR_BURN_PCT })
            Sfx.play("explosion", 0.6)
        end
    end
    for i = #fires, 1, -1 do
        local f = fires[i]
        f.left, f.tick = f.left - dt, f.tick + dt
        if f.tick >= C.METEOR_BURN_TICK then
            f.tick = f.tick - C.METEOR_BURN_TICK
            hitCircle(f.x, f.y, f.radius, f.damage)
        end
        if f.left <= 0 then table.remove(fires, i) end
    end
end

function Sorcery.update(dt)
    updateMeteors(dt)
    for i = #bombs, 1, -1 do
        local b = bombs[i]
        b.age = b.age + dt
        if b.age >= C.CLUSTER_FUSE then
            table.remove(bombs, i)
            hitCircle(b.x, b.y, b.radius, b.damage)
            flash(b.x, b.y, b.radius, { 1, 0.45, 0.1 })
            Sfx.play("explosion", 1.4)
        end
    end
    local due = shatters
    shatters = {}
    for _, s in ipairs(due) do release(s) end
    for _, e in ipairs(enemies) do
        if e.iceHitTime then e.iceHitTime = e.iceHitTime - dt end
        if e.iceBlock then
            e.iceBlock = e.iceBlock - dt
            if e.iceBlock <= 0 then e.iceBlock = nil end
        end
    end
end

-- Under everyone: burning ground and where meteors will land
function Sorcery.drawGround()
    local time = love.timer.getTime()
    for _, f in ipairs(fires) do
        local fade = math.min(1, f.left)
        love.graphics.setColor(0.35, 0.08, 0.02, 0.45 * fade)
        love.graphics.circle("fill", f.x, f.y, f.radius)
        for i = 1, 22 do        -- little flames all over it
            local a, d = i * 2.4, f.radius * math.sqrt((i - 0.5) / 22)
            local x, y = f.x + math.cos(a) * d, f.y + math.sin(a) * d
            local flick = math.sin(time * 11 + i * 1.7) * 3
            love.graphics.setColor(1, 0.4, 0.05, 0.9 * fade)
            love.graphics.polygon("fill", x - 5, y, x + 5, y, x + flick * 0.5, y - 13 - flick)
            love.graphics.setColor(1, 0.85, 0.2, 0.9 * fade)
            love.graphics.polygon("fill", x - 2, y, x + 2, y, x + flick * 0.3, y - 6)
        end
    end
    for _, m in ipairs(meteors) do
        local p = m.age / C.METEOR_FALL
        love.graphics.setColor(1, 0.45, 0.1, 0.15 + 0.2 * p)
        love.graphics.circle("fill", m.x, m.y, m.radius * p)
        love.graphics.setColor(1, 0.55, 0.15, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", m.x, m.y, m.radius)
        love.graphics.setLineWidth(1)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Over everyone: meteors, bombs and ice blocks
function Sorcery.draw()
    for _, m in ipairs(meteors) do
        local left = 1 - m.age / C.METEOR_FALL
        local x, y = m.x + 140 * left, m.y - 420 * left
        for i = 4, 1, -1 do         -- its tail
            love.graphics.setColor(1, 0.35 + 0.1 * (4 - i), 0.05, 0.25 + 0.1 * (4 - i))
            love.graphics.circle("fill", x + i * 12, y - i * 34, 24 - i * 4)
        end
        love.graphics.setColor(0.25, 0.12, 0.08, 1)
        love.graphics.circle("fill", x, y, 24, 9)
        love.graphics.setColor(1, 0.55, 0.1, 1)
        love.graphics.circle("line", x, y, 24, 9)
        love.graphics.circle("fill", x - 6, y + 6, 8, 7)
    end
    for _, b in ipairs(bombs) do
        local p = math.min(1, b.age / C.CLUSTER_FUSE)
        local x = b.fromX + (b.x - b.fromX) * p
        local y = b.fromY + (b.y - b.fromY) * p - math.sin(p * math.pi) * 30
        love.graphics.setColor(1, 0.45, 0.05, 0.5)
        love.graphics.circle("fill", x, y, 12)
        love.graphics.setColor(1, 0.85, 0.3, 1)
        love.graphics.circle("fill", x, y, 6)
    end
    for _, e in ipairs(enemies) do
        if e.iceBlock then
            local r = e.radius * 1.25
            love.graphics.setColor(0.65, 0.88, 1, 0.5)
            love.graphics.rectangle("fill", e.x - r, e.y - r, r * 2, r * 2, 5, 5)
            love.graphics.setColor(0.92, 0.98, 1, 0.95)
            love.graphics.setLineWidth(2)
            love.graphics.rectangle("line", e.x - r, e.y - r, r * 2, r * 2, 5, 5)
            love.graphics.line(e.x - r + 5, e.y - r + 12, e.x - r + 12, e.y - r + 5)
            love.graphics.setLineWidth(1)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Sorcery
