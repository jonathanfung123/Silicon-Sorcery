-- Monsters with rules of their own. The Dark Mage heals the most hurt monster, and
-- only shoots once there is no one left to heal. The Mecha Mage makes the monsters near
-- it hit harder and take less damage, and shoots once only mages are left. The Sludge crawls after the player,
-- leaving puddles of acid, fire or ice behind it, spitting more and bursting into a pool.
-- Uses the globals `player`, `enemies`, `enemyShots`, `screenWidth` and `screenHeight`
-- from main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local Levels = require 'levels'
local Arenas = require 'arenas'
local Desert = require 'desert'
local Golems = require 'golems'
local Sfx = require 'sfx'
local Anim = require 'anim'
local Monsters = require 'monsters'
local Effects = require 'effects'
local Wave = require 'wave'
local World = require 'world'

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
    return World.seen(e.x, e.y)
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

-- A single aimed shot every so often, for a mage with nothing else to do
local function shootPlayer(e, step)
    e.shotTimer = (e.shotTimer or C.DARKMAGE_SHOT_INTERVAL / 2) - step
    if e.shotTimer <= 0 and player.smokeTimer <= 0 then
        e.shotTimer = C.DARKMAGE_SHOT_INTERVAL
        local a = math.atan2(player.y - e.y, player.x - e.x)
        table.insert(enemyShots, { x = e.x, y = e.y, dx = math.cos(a), dy = math.sin(a),
                                   damage = e.damage, level = e.level, kind = e.kind, from = e })
    end
end

local function updateMage(e, dt)
    local step = dt * (e.attackRate or 1)
    if alone() then return shootPlayer(e, step) end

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
-- Mecha Mage
--

-- Gives or takes away the boost to a monster's own damage, once each way
local function empower(e, on)
    if on == (e.empowered == true) then return end
    e.empowered = on or nil
    e.damage = on and e.damage * C.MECHA_DAMAGE_MULT or e.damage / C.MECHA_DAMAGE_MULT
end

-- Who stands in a working Mecha Mage's aura. They don't strengthen each other, and
-- two auras are no stronger than one.
local function updateAuras()
    local mages = {}
    for _, e in ipairs(enemies) do
        if e.kind == "mechamage" and e.entered and (e.stunTimer or 0) <= 0 then table.insert(mages, e) end
    end
    for _, e in ipairs(enemies) do
        local near = false
        for _, m in ipairs(mages) do
            if e.kind ~= "mechamage" and (e.x - m.x)^2 + (e.y - m.y)^2 < (C.MECHA_AURA_RADIUS + e.radius)^2 then
                near = true
                break
            end
        end
        empower(e, near)
    end
end

-- The share of a hit that gets through the plating
function Foes.damageTakenMult(e)
    if not e.empowered then return 1 end
    return 1 - (e.kind == "boss" and C.MECHA_BOSS_ARMOR or C.MECHA_ARMOR)
end

-- True when only mages are left, with nothing for it to strengthen but a Dark Mage
local function onlyMages()
    if Desert.burrowed() > 0 then return false end
    for _, e in ipairs(enemies) do
        if e.kind ~= "darkmage" and e.kind ~= "mechamage" then return false end
    end
    return true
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
    Heroes.standing(function()
        if (player.x - e.x)^2 + (player.y - e.y)^2 < (player.radius + e.radius)^2 then
            hurtPlayer(e.damage, e.level, e)
        end
    end)
    local golem = Golems.touching(e.x, e.y, e.radius)
    if golem then Golems.hurt(golem, e.damage) end
end

-- Standing in a puddle applies its effect, as the map's hazards do. A dash crosses safely.
local function updateFloor(dt)
    for i = #puddles, 1, -1 do
        local p = puddles[i]
        p.left = p.left - dt
        if p.left <= 0 then table.remove(puddles, i) end
    end
    Heroes.standing(function()
        for level, left in pairs(cooldowns) do cooldowns[level] = left - dt end
        for i = #puddles, 1, -1 do
            local p = puddles[i]
            if not player.dashing and (cooldowns[p.level] or 0) <= 0
                and (player.x - p.x)^2 + (player.y - p.y)^2 < (p.radius + player.radius / 2)^2 then
                Levels.apply(player.status, p.level)
                player.lastHurtBy = { kind = "sludge", level = p.level }
                cooldowns[p.level] = Arenas.APPLY_EVERY
            end
        end
    end)
end

function Foes.update(dt)
    updateAuras()
    for _, e in ipairs(enemies) do
        Heroes.target(e.x, e.y)
        if e.asleep then
            -- waits until a hero comes near (see horde.lua)
        elseif e.kind == "sludge" then
            updateSludge(e, dt)
        elseif e.kind == "darkmage" and e.entered and (e.stunTimer or 0) <= 0 then
            updateMage(e, dt)
        elseif e.kind == "mechamage" and e.entered and (e.stunTimer or 0) <= 0 and onlyMages() then
            shootPlayer(e, dt * (e.attackRate or 1))
        end
    end
    Heroes.use(1)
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
    -- each Mecha Mage's reach: a slowly turning dashed ring
    local time = love.timer.getTime()
    for _, e in ipairs(enemies) do
        if e.kind == "mechamage" and e.entered and (e.stunTimer or 0) <= 0 then
            love.graphics.setColor(1, 0.6, 0.1, 0.07)
            love.graphics.circle("fill", e.x, e.y, C.MECHA_AURA_RADIUS)
            love.graphics.setColor(1, 0.65, 0.15, 0.7)
            love.graphics.setLineWidth(3)
            for i = 0, 15 do
                local a = time * 0.5 + i * math.pi / 8
                love.graphics.arc("line", "open", e.x, e.y, C.MECHA_AURA_RADIUS, a, a + math.pi / 14, 4)
            end
            love.graphics.setLineWidth(1)
        end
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
    -- a little orange shield over everyone the plating covers
    for _, e in ipairs(enemies) do
        if e.empowered then
            local x, y = e.x + e.radius * 0.85, e.y - e.radius
            local shield = { x - 6, y - 7, x + 6, y - 7, x + 6, y, x, y + 7, x - 6, y }
            love.graphics.setColor(1, 0.62, 0.1, 1)
            love.graphics.polygon("fill", shield)
            love.graphics.setColor(0.2, 0.08, 0, 1)
            love.graphics.setLineWidth(2)
            love.graphics.polygon("line", shield)
            love.graphics.setLineWidth(1)
            love.graphics.setColor(1, 0.95, 0.7, 1)
            love.graphics.rectangle("fill", x - 1, y - 4, 2, 7)      -- an arrow: stronger
            love.graphics.polygon("fill", x - 4, y - 1, x, y - 5, x + 4, y - 1)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- When a puddle can next catch one hero (see heroes.lua)
function Foes.export()
    return { cooldowns }
end

function Foes.import(s)
    cooldowns = s[1]
end

function Foes.fresh()
    return { {} }
end

return Foes
