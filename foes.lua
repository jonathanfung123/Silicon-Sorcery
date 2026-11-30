-- Two monsters with rules of their own. The Dark Mage heals the most hurt monster, and
-- only shoots once there is no one left to heal. The Sludge crawls after the player,
-- leaving puddles of acid, fire or ice behind it, spitting more and bursting into a pool.
-- Uses the globals `player`, `enemies`, `enemyShots`, `screenWidth` and `screenHeight`
-- from main.lua.

local C = require 'constants'
local Levels = require 'levels'
local Arenas = require 'arenas'
local Desert = require 'desert'
local Golems = require 'golems'
local Sfx = require 'sfx'
local Anim = require 'anim'
local Monsters = require 'monsters'
local Effects = require 'effects'
local Wave = require 'wave'

local Foes = {}

local hurtPlayer                    -- from main.lua
local puddles, blobs, beams = {}, {}, {}
local cooldowns = {}                -- by level: seconds until the floor can apply it again

-- A Sludge's color by its level: acid, fire, ice
local COLORS = {
    [3] = { 0.4, 0.85, 0.15 },
    [4] = { 1, 0.45, 0.08 },
    [5] = { 0.55, 0.85, 1 },
}

local ELEMENTS = { [3] = "acid", [4] = "fire", [5] = "ice" }
local PUDDLE_ART = 2                -- screen pixels to each pixel of the puddle art
local art = {}

local function picture(name)
    if not art[name] then
        art[name] = love.graphics.newImage("sprites/monsters/" .. name .. ".png")
        art[name]:setFilter("linear", "linear")
    end
    return art[name]
end

-- Draws pixel art centred on (x, y)
local function stamp(image, x, y, scale)
    Anim.crisp(image, function()
        love.graphics.draw(image, x, y, 0, scale, scale, image:getWidth() / 2, image:getHeight() / 2)
    end)
end

function Foes.setup(deps)
    hurtPlayer = deps.hurtPlayer
end

-- Clears the floor and everything in the air: a new round or run
function Foes.reset()
    puddles, blobs, beams, cooldowns = {}, {}, {}, {}
end

local function addPuddle(x, y, radius, level)
    table.insert(puddles, { x = x, y = y, radius = radius, level = level, left = C.PUDDLE_TIME })
end

-- Call as a monster dies
function Foes.onDeath(e)
    if e.kind == "sludge" then addPuddle(e.x, e.y, C.SLUDGE_DEATH_RADIUS, e.level) end
end

local function onScreen(e)
    return e.x >= 0 and e.x <= screenWidth and e.y >= 0 and e.y <= screenHeight
end

--
-- Dark Mage
--

-- True when there is nothing but Dark Mages left on the board
local function alone()
    if Desert.burrowed() > 0 then return false end
    for _, e in ipairs(enemies) do
        if e.kind ~= "darkmage" then return false end
    end
    return true
end

-- The monster with the smallest share of its health left, other than a Dark Mage
local function mostHurt()
    local worst, share = nil, 1
    for _, e in ipairs(enemies) do
        local left = e.enemy_hp / e.maxHp
        if e.kind ~= "darkmage" and left < share and onScreen(e) then worst, share = e, left end
    end
    return worst
end

local function updateMage(e, dt)
    local step = dt * (e.attackRate or 1)
    if alone() then
        e.shotTimer = (e.shotTimer or C.DARKMAGE_SHOT_INTERVAL / 2) - step
        if e.shotTimer <= 0 and player.smokeTimer <= 0 then
            e.shotTimer = C.DARKMAGE_SHOT_INTERVAL
            local a = math.atan2(player.y - e.y, player.x - e.x)
            table.insert(enemyShots, { x = e.x, y = e.y, dx = math.cos(a), dy = math.sin(a),
                                       damage = e.damage, level = e.level, kind = e.kind, from = e })
        end
        return
    end

    e.healTimer = (e.healTimer or C.DARKMAGE_HEAL_INTERVAL) - step
    if e.healTimer > 0 then return end
    local target = mostHurt()
    if not target then
        e.healTimer = 0             -- ready for the moment someone is hurt
        return
    end
    e.healTimer = C.DARKMAGE_HEAL_INTERVAL
    local pct = target.kind == "boss" and C.DARKMAGE_BOSS_HEAL_PCT or C.DARKMAGE_HEAL_PCT
    target.enemy_hp = math.min(target.maxHp, target.enemy_hp + target.maxHp * pct)
    table.insert(beams, { from = e, to = target, left = C.DARKMAGE_BEAM_TIME })
    Sfx.play("swoosh", 1.7)
end

--
-- Sludge
--

local function updateSludge(e, dt)
    -- a puddle every few pixels it has crawled
    if not e.dripX then e.dripX, e.dripY = e.x, e.y end
    if (e.x - e.dripX)^2 + (e.y - e.dripY)^2 >= C.SLUDGE_TRAIL_STEP^2 then
        e.dripX, e.dripY = e.x, e.y
        addPuddle(e.x, e.y + e.radius * 0.5, C.SLUDGE_TRAIL_RADIUS, e.level)
    end

    if (e.stunTimer or 0) <= 0 then
        e.spitTimer = (e.spitTimer or C.SLUDGE_SPIT_INTERVAL / 2) - dt * (e.attackRate or 1)
        local near = (player.x - e.x)^2 + (player.y - e.y)^2 <= C.SLUDGE_SPIT_RANGE^2
        if e.spitTimer <= 0 and near and onScreen(e) and player.smokeTimer <= 0 then
            e.spitTimer = C.SLUDGE_SPIT_INTERVAL
            table.insert(blobs, { fromX = e.x, fromY = e.y, x = player.x, y = player.y,
                                  level = e.level, age = 0 })
        end
    end

    -- it hurts to touch, unless stunned
    if (e.stunTimer or 0) > 0 then return end
    if (player.x - e.x)^2 + (player.y - e.y)^2 < (player.radius + e.radius)^2 then
        hurtPlayer(e.damage, e.level, e)
    end
    local golem = Golems.touching(e.x, e.y, e.radius)
    if golem then Golems.hurt(golem, e.damage) end
end

-- Standing in a puddle applies its effect, as the map's hazards do. A dash crosses safely.
local function updateFloor(dt)
    for level, left in pairs(cooldowns) do cooldowns[level] = left - dt end
    for i = #puddles, 1, -1 do
        local p = puddles[i]
        p.left = p.left - dt
        if p.left <= 0 then
            table.remove(puddles, i)
        elseif not player.dashing and (cooldowns[p.level] or 0) <= 0
            and (player.x - p.x)^2 + (player.y - p.y)^2 < (p.radius + player.radius / 2)^2 then
            Levels.apply(player.status, p.level)
            player.lastHurtBy = { kind = "sludge", level = p.level }
            cooldowns[p.level] = Arenas.APPLY_EVERY
        end
    end
end

function Foes.update(dt)
    for _, e in ipairs(enemies) do
        if e.kind == "sludge" then
            updateSludge(e, dt)
        elseif e.kind == "darkmage" and e.entered and (e.stunTimer or 0) <= 0 then
            updateMage(e, dt)
        end
    end
    for i = #blobs, 1, -1 do
        local b = blobs[i]
        b.age = b.age + dt
        if b.age >= C.SLUDGE_SPIT_FLIGHT then
            table.remove(blobs, i)
            addPuddle(b.x, b.y, C.SLUDGE_SPIT_RADIUS, b.level)
        end
    end
    for i = #beams, 1, -1 do
        beams[i].left = beams[i].left - dt
        if beams[i].left <= 0 then table.remove(beams, i) end
    end
    updateFloor(dt)
end

--
-- Drawing
--

-- Under everyone: puddles, and where each blob is about to land
function Foes.drawGround()
    -- every edge first, then every middle over them, so overlapping puddles run together
    for _, layer in ipairs({ "", "_core" }) do
        for _, p in ipairs(puddles) do
            local size = p.radius >= C.SLUDGE_DEATH_RADIUS and "large"
                or p.radius >= C.SLUDGE_SPIT_RADIUS and "medium" or "small"
            love.graphics.setColor(1, 1, 1, math.min(1, p.left / C.PUDDLE_FADE))
            stamp(picture("puddle_" .. ELEMENTS[p.level] .. "_" .. size .. layer), p.x, p.y, PUDDLE_ART)
        end
    end
    for _, b in ipairs(blobs) do
        local c, t = COLORS[b.level], b.age / C.SLUDGE_SPIT_FLIGHT
        love.graphics.setColor(c[1], c[2], c[3], 0.15 + 0.2 * t)
        love.graphics.circle("fill", b.x, b.y, C.SLUDGE_SPIT_RADIUS * t)
        love.graphics.setColor(c[1], c[2], c[3], 0.9)
        love.graphics.circle("line", b.x, b.y, C.SLUDGE_SPIT_RADIUS)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- A monster's size on screen, from its hitbox, as the other monsters are scaled
local function artScale(e)
    return 1.5 * e.radius / C.ENEMY_TYPES.grunt.radius
end

-- Squashes and stretches as it crawls, from its base
local function drawSludge(e, scale)
    local image = Monsters.sludge(e.level)
    local _, face = Anim.pose(e)
    local squash = (e.stunTimer or 0) > 0 and 0 or math.sin(love.timer.getTime() * 5 + e.maxHp) * 0.07
    Anim.crisp(image, function()
        love.graphics.draw(image, e.x, e.y + e.radius, 0, face * scale * (1 + squash), scale * (1 - squash), 16, 30)
    end)
end

function Foes.drawEnemy(e, r, g, b, flash)
    local function draw()
        if e.kind == "sludge" then drawSludge(e, artScale(e))
        else Anim.draw(e, Monsters.image(e), artScale(e)) end
    end
    love.graphics.setColor(r, g, b, 1)
    draw()
    Effects.drawHitPulse(flash, draw)
    love.graphics.setColor(1, 1, 1, 1)
end

local function plus(x, y, arm, a)
    love.graphics.setColor(0.04, 0.22, 0.1, a)
    love.graphics.rectangle("fill", x - arm / 2 - 1.5, y - arm * 1.5 - 1.5, arm + 3, arm * 3 + 3)
    love.graphics.rectangle("fill", x - arm * 1.5 - 1.5, y - arm / 2 - 1.5, arm * 3 + 3, arm + 3)
    love.graphics.setColor(0.65, 1, 0.7, a)
    love.graphics.rectangle("fill", x - arm / 2, y - arm * 1.5, arm, arm * 3)
    love.graphics.rectangle("fill", x - arm * 1.5, y - arm / 2, arm * 3, arm)
end

-- The healing wave from the staff to the target, then a ripple and rising plus signs where it lands
local function drawHeal(beam)
    local p = 1 - beam.left / C.DARKMAGE_BEAM_TIME         -- 0 to 1 over its life
    local from, to = beam.from, beam.to
    -- from the green stone on the mage's staff
    local _, face = Anim.pose(from)
    local sx, sy = from.x + face * 12 * artScale(from), from.y - 9 * artScale(from)
    Wave.draw(sx, sy, to.x, to.y, Wave.COLORS.heal, {
        swell = 13,
        head = math.min(1, p / 0.45),                       -- the front runs out...
        tail = math.max(0, math.min(1, (p - 0.3) / 0.5)),   -- ...and the back follows it in
    })

    if p >= 0.4 then
        local q = (p - 0.4) / 0.6
        love.graphics.setColor(0.4, 1, 0.55, 1 - q)
        love.graphics.setLineWidth(3)
        love.graphics.ellipse("line", to.x, to.y + to.radius * 0.7, to.radius * (0.6 + q), to.radius * (0.3 + q * 0.5))
        love.graphics.setLineWidth(1)
        for i = -1, 1 do                -- the middle one leads
            local rise = math.max(0, q - math.abs(i) * 0.15)
            plus(to.x + i * to.radius * 0.8, to.y - to.radius * 0.4 - rise * 34, i == 0 and 4 or 3,
                 math.min(1, (1 - q) * 2))
        end
    end
end

-- Over everyone: blobs in the air and healing waves
function Foes.draw()
    for _, b in ipairs(blobs) do
        local t = b.age / C.SLUDGE_SPIT_FLIGHT
        local x = b.fromX + (b.x - b.fromX) * t
        local y = b.fromY + (b.y - b.fromY) * t - math.sin(t * math.pi) * C.SLUDGE_SPIT_ARC
        love.graphics.setColor(1, 1, 1, 1)
        stamp(picture("blob_" .. ELEMENTS[b.level]), x, y, 2.5)
    end
    for _, beam in ipairs(beams) do drawHeal(beam) end
    love.graphics.setColor(1, 1, 1, 1)
end

return Foes
