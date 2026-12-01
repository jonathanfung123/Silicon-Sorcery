-- The Stalker, the forest's mini boss (round 4): the iron archer, a machine copy of the
-- Ranger, who is caged behind it on the island of the Poacher's Crossing. Walking in
-- plays a scene (see bossentrance.lua) where the two of them are seen and speak; only
-- then do its escorts come, a tank and two shooters. It shoots bolts and reloads after every third, charges a
-- piercing shot, rains arrows, and leaps to crossbow perches, leaving snares behind.
-- Below half health its bolts come in fans of three. See ACT1.md.
--
-- Like the Warden it is an enemy of kind "boss", with `e.stalker` holding its state;
-- boss.lua leaves it alone. A perch is an enemy of kind "tap" with `fixed` set.
-- Uses the globals `player`, `enemies`, `bullets`, `blasts`, `waveSize`, `round` and
-- `screenWidth` from main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local World = require 'world'
local Collide = require 'collide'
local Golems = require 'golems'
local Cyber = require 'cyber'
local Effects = require 'effects'
local Sfx = require 'sfx'
local BossEntrance = require 'bossentrance'

local Stalker = {}

Stalker.ROUND = 4

local SPEED = 160
local RADIUS = 32
local HEALTH_SHARE = 18 / 60        -- of a boss's health...
local DAMAGE_SHARE = 1.5 / 3        -- ...and of its damage (see ACT1.md)
local WAKE_IN = 170                 -- how far into the area a hero walks to start the scene
local KEEP_AWAY = 210               -- it backs off from a hero nearer than this
local GAP = 0.9                     -- at least this long between two attacks
local STRIKE_TIME = 0.25            -- holding the pose after a shot

local BOLT = { windup = 0.4, speed = 520 }
local SHOTS_PER_LOAD, RELOAD = 3, 1.5
local FAN_STEP = math.rad(12)
local CHARGE = { windup = 1.0, locked = 0.3, every = 7, length = 900, width = 14, damage = 2 }
local RAIN = { windup = 0.5, every = 9, warn = 0.7, lasts = 1.5, tick = 0.4, radius = 75, damage = 0.6 }
local LEAP = { time = 0.7, every = 10, stay = 6, scare = 130, least = 3 }
local PERCH_EVERY = 1.3
local SNARE_RADIUS, ROOT_TIME, SNARES_KEPT = 16, 1.0, 4

local ESCORTS = { "shooter", "tank", "shooter" }    -- called as the scene ends, the tank in the middle

local FALL_TIME, READ_TIME = 0.9, 1.0

local spawnEnemy, hurt, hush            -- from main.lua
local bolts, rains = {}, {}
local beam                              -- a charged shot just loosed: { x1, y1, x2, y2, time }
local message, speech
local sheet, quads, titleFont

function Stalker.setup(deps)
    spawnEnemy, hurt, hush = deps.spawnEnemy, deps.hurt, deps.hush
end

-- Clears what is left over as a round starts
function Stalker.reset()
    bolts, rains, beam = {}, {}, nil
    message, speech = nil, nil
end

-- Whether a boss spawned now is the Stalker
function Stalker.claims()
    local map = World.map()
    return round == Stalker.ROUND and map ~= nil and map.den ~= nil and map.den(round) ~= nil
end

-- Where it stands waiting
function Stalker.lair()
    return World.map().den(round)
end

function Stalker.init(e)
    e.enemy_hp = e.enemy_hp * HEALTH_SHARE
    e.damage = e.damage * DAMAGE_SHARE
    e.radius = RADIUS
    e.speed = SPEED
    e.stalker = { mode = "asleep", time = 0, gap = 1, shots = 0, perches = {}, walked = 0,
                  charge = CHARGE.every / 2, rain = RAIN.every / 2, leap = LEAP.every, perched = 0,
                  homeX = e.x, homeY = e.y }
end

-- Nothing hurts it before the scene is over
function Stalker.damageTakenMult(e)
    local s = e.stalker
    return s and (s.mode == "asleep" or s.mode == "waking") and 0 or 1
end

-- True until the scene is over: no minions come before then
function Stalker.holding()
    for _, e in ipairs(enemies) do
        local s = e.stalker
        if s and (s.mode == "asleep" or s.mode == "waking") then return true end
    end
    return false
end

local function say(text, under, time)
    message = { text = text, under = under, time = time or 3, age = 0 }
end

--
-- The scene
--

local GREEN, STEEL = { 0.6, 0.9, 0.5 }, { 1, 0.45, 0.4 }

local function script(e)
    local x = (World.left + World.right) / 2
    local lines
    if player.class.id == "ranger" then     -- the cage stands empty: the copy was made already
        lines = {
            { who = "THE IRON ARCHER", colour = STEEL, text = "Original detected. Your draw, your stance, your aim: copied." },
            { who = "YOU", colour = GREEN, text = "That's my hood and my bow you've made a mockery of." },
            { who = "THE IRON ARCHER", colour = STEEL, text = "The original is no longer required." },
            { who = "YOU", colour = GREEN, text = "Three shots, then you reload. I always did." },
            { who = "THE IRON ARCHER", colour = STEEL, text = "Guards. Bring it down." },
        }
    else
        lines = {
            { who = "THE IRON ARCHER", colour = STEEL, text = "Intruder. This crossing is closed." },
            { who = "THE RANGER", colour = GREEN, text = "Over here, in the cage! That thing is wearing my face." },
            { who = "THE IRON ARCHER", colour = STEEL, text = "Your draw, your stance, your aim: copied. You are not required." },
            { who = "THE RANGER", colour = GREEN, text = "Three shots, then it reloads. Always three. Hit it then!" },
            { who = "THE IRON ARCHER", colour = STEEL, text = "Silence. Guards, bring the intruder down." },
        }
    end
    local at = 1.2
    for _, line in ipairs(lines) do
        line.at = at
        at = at + 2.8
    end
    return {
        name = "THE IRON ARCHER", under = "A machine copy of the Ranger", colour = STEEL,
        lines = lines, speechY = 455,
        stir = 0.9, roar = at, length = at + 2.4,
        look = { x = x, y = e.y - 50 },         -- between the cage and the archer
    }
end

local function wake(e)
    e.stalker.mode = "waking"
    hush()
    BossEntrance.wake(e.x, e.y, script(e))
end

-- The perches become things a hero can break
local function manPerches(e)
    for _, perch in ipairs(World.map().perches(round)) do
        spawnEnemy("tap", perch.x, perch.y, 1)
        local it = enemies[#enemies]
        it.fixed, it.summoned = true, true          -- it drops nothing
        it.homeX, it.homeY = perch.x, perch.y
        waveSize = waveSize + 1                     -- keeps the round progress bar honest
        table.insert(e.stalker.perches, { enemy = it, perch = perch })
    end
end

local function callEscorts(e)
    for i, kind in ipairs(ESCORTS) do
        local radius = World.footprint({ radius = C.ENEMY_TYPES[kind].radius })
        local x, y = World.open(e.x + (i - (#ESCORTS + 1) / 2) * 80, e.y + 60, radius)
        spawnEnemy(kind, x, y, e.level)
        local escort = enemies[#enemies]
        escort.summoned, escort.fromBoss = true, true
        waveSize = waveSize + 1
        table.insert(blasts, { x = escort.x, y = escort.y, radius = 30, timer = 0.25, color = { 0.8, 0.3, 0.3 } })
    end
end

-- The scene is over: the perches arm and the escorts arrive
function Stalker.arise()
    for _, e in ipairs(enemies) do
        if e.stalker and e.stalker.mode == "waking" then
            e.stalker.mode, e.stalker.gap = "fight", 1.2
            manPerches(e)
            callEscorts(e)
            say("The Iron Archer", "It reloads after every third bolt", 2.5)
        end
    end
end

--
-- Attacks
--

local function loose(x, y, angle, damage, level)
    table.insert(bolts, { x = x, y = y, dx = math.cos(angle), dy = math.sin(angle),
                          damage = damage, level = level })
end

-- Hurts every hero, golem and turret for which `inside` is true
local function strike(damage, level, inside, source)
    local was = Heroes.current()
    Heroes.standing(function()
        if inside(player.x, player.y, player.radius) then hurt(damage, level, nil, source) end
        for _, g in ipairs(Golems.list()) do
            if inside(g.x, g.y, g.radius) then Golems.hurt(g, damage) end
        end
        local turret = Cyber.turret()
        if turret and inside(turret.x, turret.y, turret.radius) then Cyber.hurtTurret(turret, damage) end
    end)
    Heroes.use(was)
end

-- Where a charged shot along `angle` ends: through thorns, stopped by anything else
local function reachOf(e, angle)
    local x2, y2 = e.x + math.cos(angle) * CHARGE.length, e.y + math.sin(angle) * CHARGE.length
    local t = Collide.ray(e.x, e.y, x2, y2, 0, nil, true, true)
    if t then x2, y2 = e.x + (x2 - e.x) * t, e.y + (y2 - e.y) * t end
    return x2, y2
end

local BLOWS = {}

function BLOWS.bolt(e)
    local s = e.stalker
    local aim = math.atan2(player.y - e.y, player.x - e.x)
    local hit = e.damage / (C.ENEMY_TYPES.boss.damage * DAMAGE_SHARE)    -- one grunt hit
    local side = s.enraged and 1 or 0
    for i = -side, side do loose(e.x, e.y, aim + i * FAN_STEP, hit, e.level) end
    Sfx.play("shot")
    s.shots = s.shots + 1
end

function BLOWS.charge(e)
    local s = e.stalker
    local x2, y2 = reachOf(e, s.angle)
    local x1, y1 = e.x, e.y
    local dx, dy = x2 - x1, y2 - y1
    local long = math.max(1e-6, dx * dx + dy * dy)
    local d = math.sqrt(long)
    strike(e.damage * CHARGE.damage / 1.5, e.level, function(x, y, radius)
        local t = math.max(0, math.min(1, ((x - x1) * dx + (y - y1) * dy) / long))
        return (x - x1 - dx * t) ^ 2 + (y - y1 - dy * t) ^ 2 < (CHARGE.width + radius * 0.6) ^ 2
    end, { x = x1, y = y1, dx = dx / d, dy = dy / d })
    World.cut((x1 + x2) / 2, (y1 + y2) / 2, 20)
    beam = { x1 = x1, y1 = y1, x2 = x2, y2 = y2, time = 0.2 }
    Effects.shake(4)
    Sfx.play("laser")
end

function BLOWS.rain(e)
    local x, y = World.clamp(player.x, player.y)
    table.insert(rains, { x = x, y = y, time = 0, tick = 0, damage = e.damage * RAIN.damage / 1.5, level = e.level })
    Sfx.play("launch")
end

local function begin(e, name, windup)
    local s = e.stalker
    s.mode, s.attack, s.time = "windup", name, windup
    s.angle = math.atan2(player.y - e.y, player.x - e.x)
end

local function choose(e)
    local s = e.stalker
    if s.gap > 0 or player.smokeTimer > 0 then return end
    if s.charge <= 0 then
        s.charge = CHARGE.every
        return begin(e, "charge", CHARGE.windup)
    end
    if s.rain <= 0 then
        s.rain = RAIN.every
        return begin(e, "rain", RAIN.windup)
    end
    begin(e, "bolt", BOLT.windup)
end

--
-- Moving about
--

-- Leaps to a standing perch, or home to the island, leaving a snare where it stood
local function relocate(e)
    local s = e.stalker
    local tx, ty, perch
    if s.at then
        tx, ty = s.homeX, s.homeY
    else
        -- the standing perch farthest from the hero
        local far = -1
        for _, p in ipairs(s.perches) do
            local d = (p.perch.x - player.x) ^ 2 + (p.perch.y - player.y) ^ 2
            if p.enemy.enemy_hp > 0 and d > far then far, perch = d, p end
        end
        if perch then
            local middle = (World.left + World.right) / 2
            tx = perch.perch.x + (perch.perch.x < middle and 52 or -52)
            ty = perch.perch.y + 8
        else
            tx, ty = s.homeX, s.homeY
        end
    end
    tx, ty = World.open(tx, ty, World.footprint(e))
    s.leap, s.perched = LEAP.every, 0
    if (tx - e.x) ^ 2 + (ty - e.y) ^ 2 < 40 ^ 2 then s.at = perch return end
    World.map().addSnare(round, e.x, e.y, SNARES_KEPT)
    table.insert(blasts, { x = e.x, y = e.y, radius = 40, timer = 0.3, color = { 0.45, 0.7, 0.4 } })
    s.at = perch
    e.leap = { x0 = e.x, y0 = e.y, x1 = tx, y1 = ty, t = 0, time = LEAP.time }
    Sfx.play("swoosh")
end

-- Keeps its distance, like the Ranger, without stepping into the lake
local function keepAway(e, dt)
    local s = e.stalker
    s.moving = false
    local dx, dy = e.x - player.x, e.y - player.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d >= KEEP_AWAY or d < 1 then return end
    local step = e.speed * (e.slowTimer > 0 and e.slowMult or 1) * dt
    -- straight away if it can, else sideways
    for _, turn in ipairs({ 0, 1.2, -1.2 }) do
        local a = math.atan2(dy, dx) + turn
        local x, y = e.x + math.cos(a) * step, e.y + math.sin(a) * step
        local ahead = World.footprint(e)
        if Collide.free(x, y, ahead) and not Collide.inWater(x + math.cos(a) * ahead, y + math.sin(a) * ahead) then
            e.x, e.y = x, y
            s.moving, s.walked = true, s.walked + step
            return
        end
    end
end

local function perchFire(e, dt)
    local s = e.stalker
    if not s.at or s.at.enemy.enemy_hp <= 0 or e.leap then return end
    s.at.perch.armed = true
    s.perchTimer = (s.perchTimer or PERCH_EVERY) - dt
    if s.perchTimer > 0 or player.smokeTimer > 0 then return end
    s.perchTimer = PERCH_EVERY
    local p = s.at.perch
    loose(p.x, p.y, math.atan2(player.y - p.y, player.x - p.x), e.damage / 1.5, e.level)
    Sfx.play("shot")
end

--
-- Each fight step
--

local function run(e, dt)
    local s = e.stalker
    Heroes.target(e.x, e.y)
    if s.mode == "asleep" then
        local reached = false
        Heroes.standing(function() reached = reached or player.x >= World.left + WAKE_IN end)
        Heroes.target(e.x, e.y)
        if reached then wake(e) end
        return
    end
    if s.mode == "waking" then return end       -- the scene is playing
    for _, p in ipairs(s.perches) do
        p.perch.armed = false
        if p.enemy.enemy_hp <= 0 then p.perch.broken = true end
    end
    if not s.enraged and e.enemy_hp <= e.maxHp / 2 then
        s.enraged = true
        say("Multishot", "Its bolts come in threes", 2)
        Sfx.play("roar", 1.4)
    end
    if (e.stunTimer or 0) > 0 then          -- a stun breaks the wind-up
        if s.mode == "windup" then s.mode = "fight" end
        s.moving = false
        return
    end
    if e.leap then s.moving = false return end

    local step = dt * (e.attackRate or 1)
    s.charge, s.rain, s.gap = s.charge - step, s.rain - step, s.gap - step
    s.leap = s.leap - dt
    if s.at then s.perched = s.perched + dt end
    perchFire(e, dt)

    if s.mode == "fight" then
        local close = (player.x - e.x) ^ 2 + (player.y - e.y) ^ 2 < LEAP.scare ^ 2
        if s.leap <= 0 or s.perched >= LEAP.stay or (close and s.leap <= LEAP.every - LEAP.least) then
            return relocate(e)
        end
        if not s.at then keepAway(e, dt) end
        choose(e)
        return
    end

    s.moving = false
    s.time = s.time - dt * (s.mode == "windup" and (e.attackRate or 1) or 1)
    if s.mode == "windup" then
        -- a charged shot follows its target until just before it goes
        if s.attack ~= "charge" or s.time > CHARGE.locked then
            s.angle = math.atan2(player.y - e.y, player.x - e.x)
        end
        if s.time > 0 then return end
        BLOWS[s.attack](e)
        s.mode, s.time = "strike", STRIKE_TIME
    elseif s.time <= 0 then
        if s.mode == "strike" and s.shots >= SHOTS_PER_LOAD then
            s.mode, s.time, s.shots = "reload", RELOAD, 0
        else
            s.mode, s.gap = "fight", GAP
        end
    end
end

local function fly(dt)
    for i = #bolts, 1, -1 do
        local b = bolts[i]
        b.x, b.y = b.x + b.dx * BOLT.speed * dt, b.y + b.dy * BOLT.speed * dt
        local struck = false
        local golem = Golems.touching(b.x, b.y, 5)
        Heroes.standing(function()
            if (player.x - b.x) ^ 2 + (player.y - b.y) ^ 2 < (player.radius + 5) ^ 2 then
                hurt(b.damage, b.level, nil, b)
                struck = true
                return true
            end
        end)
        if golem and not struck then Golems.hurt(golem, b.damage) end
        if struck or golem or b.x < World.left or b.x > World.right or b.y < 0 or b.y > World.height
            or World.shotStopped(b) then
            table.remove(bolts, i)
        end
    end
end

local function pour(dt)
    for i = #rains, 1, -1 do
        local r = rains[i]
        r.time = r.time + dt
        if r.time >= RAIN.warn then
            r.tick = r.tick - dt
            if r.tick <= 0 then
                r.tick = RAIN.tick
                strike(r.damage, r.level, function(x, y, radius)
                    return (x - r.x) ^ 2 + (y - r.y) ^ 2 < (RAIN.radius + radius * 0.4) ^ 2
                end, { x = r.x, y = r.y })
            end
        end
        if r.time >= RAIN.warn + RAIN.lasts then table.remove(rains, i) end
    end
end

-- Snares root whoever steps in one; any attack breaks one. The Stalker steps over them.
local function snares(dt)
    local list = World.map() and World.map().snares and World.map().snares(round) or {}
    local was = Heroes.current()
    Heroes.each(function() player.rootTime = math.max(0, (player.rootTime or 0) - dt) end)
    for _, snare in ipairs(list) do
        if not snare.broken then
            for _, b in ipairs(bullets) do
                if (b.x - snare.x) ^ 2 + (b.y - snare.y) ^ 2 < (SNARE_RADIUS + 6) ^ 2 then snare.broken = true end
            end
        end
        if not snare.broken then
            Heroes.standing(function()
                if not snare.broken and not player.dashing
                    and (player.x - snare.x) ^ 2 + (player.y + 10 - snare.y) ^ 2 < SNARE_RADIUS ^ 2 then
                    snare.broken = true
                    player.rootTime = ROOT_TIME
                    Sfx.play("hit")
                end
            end)
        end
    end
    Heroes.use(was)
end

-- A blow that would cut thorns here breaks any snare it reaches (see world.lua)
local function cutSnares(x, y, radius)
    local list = World.map() and World.map().snares and World.map().snares(round) or {}
    for _, snare in ipairs(list) do
        if (x - snare.x) ^ 2 + (y - snare.y) ^ 2 < (radius + SNARE_RADIUS) ^ 2 then snare.broken = true end
    end
end
World.onCut = cutSnares

function Stalker.update(dt)
    local stalkers = {}         -- collected first, since it adds to `enemies`
    for _, e in ipairs(enemies) do
        if e.stalker then stalkers[#stalkers + 1] = e end
    end
    for _, e in ipairs(stalkers) do run(e, dt) end
    fly(dt)
    pour(dt)
    if Stalker.claims() then snares(dt) end
    Heroes.use(1)
    if beam then
        beam.time = beam.time - dt
        if beam.time <= 0 then beam = nil end
    end
    if speech then speech.age = speech.age + dt end
    if message then
        message.age = message.age + dt
        if message.age >= message.time then message = nil end
    end
end

-- Called as it falls: the perches go dark, the cage opens and the Ranger has a word,
-- which holds the end of the round until closed
function Stalker.onDeath(e)
    bolts, rains, beam = {}, {}, nil
    for _, p in ipairs(e.stalker.perches) do p.perch.broken, p.perch.armed = true, false end
    World.map().openCage(round)
    Heroes.each(function() player.rootTime = 0 end)
    message, speech = nil, { age = 0, ranger = player.class.id == "ranger" }
end

function Stalker.speaking()
    return speech ~= nil
end

function Stalker.dismiss()
    if speech and speech.age >= FALL_TIME + READ_TIME then speech = nil end
end

--
-- Drawing (looks only)
--

local CELL = 80
local FRAMES = { "idle", "walk1", "walk2", "aim", "charge", "rain", "reload" }  -- tools/stalker_sheet.py
local SCALE = 1.5                   -- as the heroes are drawn

local function pictures()
    if sheet then return end
    sheet = love.graphics.newImage("sprites/monsters/stalker.png")
    sheet:setFilter("nearest", "nearest")
    quads = {}
    for i, name in ipairs(FRAMES) do
        quads[name] = love.graphics.newQuad((i - 1) * CELL, 0, CELL, CELL, sheet:getDimensions())
    end
end

local function frameOf(e)
    local s = e.stalker
    if s.mode == "windup" or s.mode == "strike" then
        return s.attack == "bolt" and "aim" or s.attack
    end
    if s.mode == "reload" or (e.stunTimer or 0) > 0 then return "reload" end
    if s.moving then return math.floor(s.walked / 18) % 2 == 0 and "walk1" or "walk2" end
    return "idle"
end

function Stalker.draw(e)
    pictures()
    local lift = 0
    if e.leap then lift = math.sin(math.min(1, e.leap.t / e.leap.time) * math.pi) * 70 end
    love.graphics.draw(sheet, quads[frameOf(e)], math.floor(e.x + 0.5), math.floor(e.y - lift + 0.5),
        0, SCALE, SCALE, CELL / 2, 52)
end

-- Snares and the warnings painted on the ground
function Stalker.drawGround()
    local map = World.map()
    if map and map.allSnares then
        for _, snare in ipairs(map.allSnares()) do
            if not snare.broken then
                local x, y = math.floor(snare.x), math.floor(snare.y)
                love.graphics.setLineWidth(2)
                love.graphics.setColor(0.31, 0.26, 0.21, 1)
                love.graphics.ellipse("line", x, y + 2, 14, 9)
                love.graphics.setColor(0.91, 0.87, 0.75, 1)
                love.graphics.ellipse("line", x, y, 14, 9)
                love.graphics.line(x + 12, y - 5, x + 20, y - 15)
                love.graphics.setColor(0.68, 0.4, 0.25, 1)
                love.graphics.rectangle("fill", x - 3, y - 3, 6, 6)
                love.graphics.rectangle("fill", x + 18, y - 20, 6, 8)
            end
        end
    end
    for _, r in ipairs(rains) do
        local p = math.min(1, r.time / RAIN.warn)
        love.graphics.setColor(0.85, 0.15, 0.1, 0.12 + 0.16 * p)
        love.graphics.circle("fill", r.x, r.y, RAIN.radius * (0.3 + 0.7 * p))
        love.graphics.setColor(0.85, 0.15, 0.1, 0.9)
        love.graphics.circle("line", r.x, r.y, RAIN.radius)
    end
    for _, e in ipairs(enemies) do
        local s = e.stalker
        if s and s.mode == "windup" and s.attack == "charge" then
            local x2, y2 = reachOf(e, s.angle)
            love.graphics.setColor(1, 0.15, 0.12, s.time > CHARGE.locked and 0.45 or 0.95)
            love.graphics.setLineWidth(s.time > CHARGE.locked and 3 or 6)
            love.graphics.line(e.x, e.y, x2, y2)
        end
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

local function drawBolt(x, y, dx, dy)
    love.graphics.setLineWidth(5)
    love.graphics.setColor(0.08, 0.06, 0.1, 1)
    love.graphics.line(x - dx * 18, y - dy * 18, x, y)
    love.graphics.setLineWidth(2)
    love.graphics.setColor(0.66, 0.7, 0.8, 1)
    love.graphics.line(x - dx * 18, y - dy * 18, x, y)
    love.graphics.setColor(1, 0.16, 0.14, 1)
    love.graphics.polygon("fill", x + dx * 8, y + dy * 8, x - dy * 5, y + dx * 5, x + dy * 5, y - dx * 5)
end

-- Bolts in flight, the charged shot and the falling arrows, over everyone
function Stalker.drawAir()
    for _, b in ipairs(bolts) do drawBolt(b.x, b.y, b.dx, b.dy) end
    local time = love.timer.getTime()
    for _, r in ipairs(rains) do
        if r.time >= RAIN.warn then
            for i = 1, 14 do
                local a, far = i * 2.4, RAIN.radius * math.sqrt((i - 0.5) / 14)
                local fall = (time * 2.2 + i * 0.37) % 1
                drawBolt(r.x + math.cos(a) * far, r.y + math.sin(a) * far - (1 - fall) * 90, 0, 1)
            end
        end
    end
    if beam then
        local fade = beam.time / 0.2
        love.graphics.setColor(1, 0.2, 0.15, 0.8 * fade)
        love.graphics.setLineWidth(CHARGE.width)
        love.graphics.line(beam.x1, beam.y1, beam.x2, beam.y2)
        love.graphics.setColor(1, 0.9, 0.85, fade)
        love.graphics.setLineWidth(4)
        love.graphics.line(beam.x1, beam.y1, beam.x2, beam.y2)
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

local function drawSpeech()
    local shown = math.min(1, (speech.age - FALL_TIME) * 3)
    if shown <= 0 then return end
    local width, height = 800, 600
    love.graphics.setColor(0, 0, 0, 0.55 * shown)
    love.graphics.rectangle("fill", 0, 0, width, height)
    love.graphics.setColor(0.05, 0.1, 0.08, 0.95 * shown)
    love.graphics.rectangle("fill", 60, 200, width - 120, 190, 10, 10)
    love.graphics.setColor(GREEN[1], GREEN[2], GREEN[3], shown)
    love.graphics.rectangle("line", 60, 200, width - 120, 190, 10, 10)
    love.graphics.printf(speech.ranger and "You" or "The Ranger", 80, 220, width - 160, "center")
    love.graphics.setColor(0.92, 0.96, 0.9, shown)
    love.graphics.printf(speech.ranger and "\"There was only ever one of me.\""
        or "\"You broke it. The roots are letting go. My bow is yours.\"", 90, 270, width - 180, "center")
    if speech.age >= FALL_TIME + READ_TIME then
        love.graphics.setColor(1, 0.86, 0.55, 0.7 + 0.3 * math.sin(love.timer.getTime() * 4))
        love.graphics.printf("Click or press Space to continue", 80, 350, width - 160, "center")
    end
end

function Stalker.drawTitle()
    if not (message or speech) then return end
    titleFont = titleFont or love.graphics.newFont(22)
    local previous = love.graphics.getFont()
    love.graphics.setFont(titleFont)
    if speech then
        drawSpeech()
    else
        local fade = math.min(1, message.age * 4, (message.time - message.age) * 2)
        local function line(text, y, r, g, b)
            love.graphics.setColor(0, 0, 0, 0.85 * fade)
            love.graphics.printf(text, 2, y + 2, screenWidth, "center")
            love.graphics.setColor(r, g, b, fade)
            love.graphics.printf(text, 0, y, screenWidth, "center")
        end
        line(message.text, 112, 1, 0.86, 0.55)
        if message.under then line(message.under, 142, 0.9, 0.95, 0.92) end
    end
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

return Stalker
