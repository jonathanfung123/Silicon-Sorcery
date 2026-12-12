-- The Storm Twins, the desert's last boss: Sirocco, a falcon riding a storm cloud, and
-- Simoom, a jackal that hunts under the sand. Walking into the Twin Sanctum (see
-- sanctum.lua) plays a scene with the Priest chained at the door. They fight together;
-- when one falls the other takes up its power and fights on, stronger. See ACT2.md.
--
-- Each is an enemy of kind "boss" with `e.twin` holding its state; boss.lua leaves them
-- alone. They have `flies` set, so walls and the crowd don't push them: they are kept
-- on the floor here. A burrowed Simoom is taken out of `enemies`, like a sand worm, so
-- nothing can touch it. Every attack that is warned of is a `zone`, a circle that goes
-- off when its time runs out. None of them is marked on the ground: the poses and the
-- balls in the air are the tells.
-- Uses the globals `player`, `enemies`, `blasts`, `round`, `screenWidth` from main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local World = require 'world'
local Golems = require 'golems'
local Cyber = require 'cyber'
local Effects = require 'effects'
local Sfx = require 'sfx'
local BossEntrance = require 'bossentrance'
local Sanctum = require 'sanctum'
local Arenas = require 'arenas'
local Pix = require 'pix'

local Twins = {}

Twins.ROUND = Arenas.SANCTUM_ROUND

local HEALTH = 18 / 60                      -- a share of a boss's, for each
local RISEN = 36 / 60                       -- what the survivor is restored to
local TURNING = 2.4                         -- seconds it takes to change
local DAMAGE_SHARE = 1.5 / 3                -- of a boss's damage: a hit and a half
local RADIUS = { sky = 34, sand = 34 }
local FEET = { sky = 78, sand = 58 }     -- how far below its middle it stands
local WAKE_IN = 200                         -- how far in a hero walks to start the scene
local QUIET = 0.6                           -- between one twin's warning and the other's
local SINK_TIME, RISE_TIME = 4, 2           -- seconds to go under, and to shake it off

local SKY = { speed = 90, keep = 220, lift = 28, gap = 1.0, downpour = 6, ring = 9 }
-- Balls of lightning: how fast each throw flies
local FAN = { count = 3, step = math.rad(14), speed = 320 }     -- a row, as the Warden's seeds
local RING = { count = 12, hurt = 16, speed = 210 }             -- all round; `hurt` below half
local LOB = { flight = 0.95, peak = 130 }                       -- up and over, then the strike
-- Simoom: `dive` under the sand for `least` to `most` seconds; above it for up to `up`,
-- walking at a hero within `near` and striking one within `reach`
local SAND = { dive = 250, least = 0.6, most = 1.6, burst = 0.65, up = 5, walk = 150, near = 300,
               reach = 130, gap = 0.45 }
local LUNGE = { every = 6, charge = 0.75, from = 130, to = 340, past = 90, long = 380, half = 30, dash = 0.18 }
local WHIRL = { every = 8, wind = 0.55, time = 1.35, tick = 0.45, r = 150, within = 140, speed = 180 }
-- The quicksand it leaves: along its path underground, and where it comes up
local MIRE = { step = 12, trail = { rx = 24, ry = 17, time = 3.5 }, pool = { rx = 68, ry = 46, time = 6 },
               walk = { rx = 22, ry = 14, time = 3 }, stride = 15 }     -- and wherever it walks above ground
local DIVE, SURFACE = 0.55, 0.3             -- seconds to go down into the sand, and to come up out of it
-- Where the spear lands. The thrust along the ground is for a hero off to one side; the
-- stab downward for one nearer or below. It can't be aimed behind or above.
local SPEAR = { warn = 0.4,
                level = { from = 40, to = 140, half = 20, flat = 28 },     -- a lane to the side
                down = { near = 40, far = 105, above = 10, below = 50, r = 48 } }
-- The survivor's own attacks
local CALL = { every = 7, count = 6, first = 70, step = 62, r = 40, warn = 0.55, gap = 0.12 }  -- a march
-- Balls thrown round after round, each volley turned on from the last and every ball
-- curving as it flies. `ways` are the directions the arms wind.
local SPIRAL = { every = 7, arms = 2, volleys = 20, gap = 0.1, turn = math.rad(11), ways = { 1 } }
local CROSS = { every = 11, arms = 2, volleys = 10, gap = 0.22, turn = math.rad(17), ways = { 1, -1 } }
local ROUNDS = { count = 3, balls = 7, gap = 0.4 }      -- the survivor's ring, several times over
-- Left alone, Sirocco comes after the hero: to within `keep` of them, slower while casting
local CHASE = { speed = 160, keep = 90, casting = 0.55 }
local CURL = { speed = 175, turn = 0.35, hurts = 0.7 }  -- how those balls fly, and what each does
local AFTER = { step = 56, r = 36, delay = 0.55 }       -- the lightning a lunge leaves
local SPUN = { balls = 5, speed = 230 }                 -- thrown off by the whirl, each turn
local SHOCK = { every = 0.8, share = 0.5 }              -- standing in charged quicksand

local spawnEnemy, hurt, hush            -- from main.lua
local zones, bolts, mires, flashes = {}, {}, {}, {}
local pair                              -- { sky, sand } once they are here
local down                              -- which of the two has fallen
local burrowed                          -- Simoom while it is under the sand
local rising                            -- the survivor changing: { who, time }
local quiet = 0
local message, speech

function Twins.setup(deps)
    spawnEnemy, hurt, hush = deps.spawnEnemy, deps.hurt, deps.hush
end

-- Clears what is left over as a round starts
function Twins.reset()
    zones, bolts, mires, flashes = {}, {}, {}, {}
    pair, down, burrowed, rising = nil, {}, nil, nil
    quiet, message, speech = 0, nil, nil
    Heroes.each(function() player.sink, player.shock = 0, 0 end)
end

-- Whether a boss spawned now is one of the twins
function Twins.claims()
    local map = World.map()
    return round == Twins.ROUND and map ~= nil and map.sanctum == true
end

local spawning                          -- which one Enemies.spawn is making

function Twins.init(e)
    local who = spawning or "sky"
    e.enemy_hp = e.enemy_hp * HEALTH
    e.damage = e.damage * DAMAGE_SHARE
    e.radius = RADIUS[who]
    e.feet = FEET[who]              -- drawn in order of where it stands
    e.flies = true
    e.twin = { who = who, mode = "asleep", age = 0, gap = 1.5, time = 0, moves = 0,
               downpour = SKY.downpour / 2, ring = SKY.ring / 2,
               call = 3, spiral = 1, cross = 6, lunge = LUNGE.every / 3, whirl = WHIRL.every / 2 }
end

local function appear(who, x, y, level)
    spawning = who
    spawnEnemy("boss", x, y, level)
    spawning = nil
    local e = enemies[#enemies]
    pair[who] = e
    return e
end

-- Both of them, waiting before the door
function Twins.arrive(level)
    pair = {}
    local x, y = Sanctum.middle.x, Sanctum.middle.y
    appear("sky", x + 130, y - 90, level)
    appear("sand", x - 90, y - 70, level)
end

local function asleep(s)
    return s.mode == "asleep" or s.mode == "waking"
end

-- Nothing hurts them before the scene is over or while one is changing
function Twins.damageTakenMult(e)
    local s = e.twin
    if s and (asleep(s) or s.mode == "turning") then return 0 end
    return 1
end

-- True until the scene is over
function Twins.holding()
    for _, e in ipairs(enemies) do
        if e.twin and asleep(e.twin) then return true end
    end
    return false
end

-- Whether any of them is still to come, though `enemies` doesn't hold it
function Twins.pending()
    return burrowed and 1 or 0
end

local function say(text, under, time)
    message = { text = text, under = under, time = time or 3, age = 0 }
end

--
-- The scene
--

local BLUE, SANDY, WHITE = { 0.55, 0.78, 1 }, { 1, 0.72, 0.38 }, { 0.96, 0.92, 0.75 }

local function script()
    local who = player.class.id == "priest" and "THE ACOLYTE" or "THE PRIEST"
    local lines = {
        { who = "SIROCCO", colour = BLUE, text = "The Oracle sends you down here?" },
        { who = "SIMOOM", colour = SANDY, text = "Then down here you stay." },
        { who = who, colour = WHITE, text = "One strikes from above, one from below. Make one hit the other!" },
        { who = "SIROCCO", colour = BLUE, text = "From above." },
        { who = "SIMOOM", colour = SANDY, text = "And below." },
    }
    local at = 1.2
    for _, line in ipairs(lines) do
        line.at = at
        at = at + 2.5
    end
    return {
        name = "THE STORM TWINS", under = "Sirocco above, Simoom below", colour = BLUE,
        lines = lines, speechY = 455, stir = 0.9, roar = at, length = at + 2.4,
        look = { x = Sanctum.middle.x, y = Sanctum.middle.y - 80 },
    }
end

local function wake()
    for _, e in ipairs(enemies) do
        if e.twin then e.twin.mode = "waking" end
    end
    hush()
    BossEntrance.wake(Sanctum.middle.x, Sanctum.middle.y - 80, script())
end

function Twins.arise()
    for _, e in ipairs(enemies) do
        local s = e.twin
        if s and s.mode == "waking" then
            s.mode = s.who == "sand" and "up" or "float"
            s.time = s.who == "sand" and SAND.up or 1.2
            s.gap = s.who == "sand" and 1.2 or 1.8
        end
    end
    if pair and pair.sky then say("The Storm Twins", "Bait one into the other", 2.8) end
end

--
-- Hurting
--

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

local function within(cx, cy, r)
    return function(x, y, radius) return (x - cx) ^ 2 + (y - cy) ^ 2 < (r + radius * 0.4) ^ 2 end
end

local function hitOf(e)             -- one grunt hit
    return e.damage / (C.ENEMY_TYPES.boss.damage * DAMAGE_SHARE)
end

local function zone(e, kind, x, y, r, warn, hits)
    table.insert(zones, { kind = kind, x = x, y = y, r = r, time = warn, warn = warn,
                          damage = hitOf(e) * hits, level = e.level, by = e.twin.who })
    quiet = QUIET
end

local function groundOf(e)
    return e.x, e.y + FEET[e.twin.who]
end

-- Keeps a spot on the floor, clear of the rock
local function onFloor(x, y)
    return math.max(150, math.min(Sanctum.width - 150, x)), math.max(180, math.min(Sanctum.height - 100, y))
end

local function place(e, gx, gy)
    gx, gy = onFloor(gx, gy)
    e.x, e.y = gx, gy - FEET[e.twin.who]
end

local function knockDown(e, why)
    local s = e.twin
    e.stunTimer = 3
    s.steps = nil
    s.mode = s.who == "sky" and "float" or "up"
    s.time = 3
    say(why, nil, 1.8)
    Sfx.play("roar", 1.5)
end

-- A patch of quicksand with a ragged edge: three waves laid round an ellipse
local function addMire(x, y, shape)
    if Sanctum.stone(x, y) then return end
    local live = pair and pair.sand and pair.sand.twin.empowered     -- charged, it shocks
    local size = 0.8 + math.random() * 0.4
    table.insert(mires, {
        x = x + (math.random() - 0.5) * 10, y = y + (math.random() - 0.5) * 8,
        rx = shape.rx * size, ry = shape.ry * size, time = shape.time, age = 0, live = live,
        a = math.random() * 6.28, b = math.random() * 6.28, c = math.random() * 6.28,
    })
end

-- How much of its full size it has: quick to open, slow to close up
local function spread(m)
    return math.min(1, 0.5 + m.age * 3) * math.min(1, 0.3 + m.time * 0.7)
end

local function covers(m, x, y)
    local k = spread(m)
    local dx, dy = (x - m.x) / (m.rx * k), (y - m.y) / (m.ry * k)
    local d = dx * dx + dy * dy
    if d > 1.8 then return false end
    local t = math.atan2(dy, dx)
    local edge = 1 + 0.14 * math.sin(2 * t + m.a) + 0.11 * math.sin(3 * t + m.b) + 0.08 * math.sin(5 * t + m.c)
    return d <= edge * edge
end

local function mireAt(x, y)
    for _, m in ipairs(mires) do
        if covers(m, x, y) then return m end
    end
end

-- Whether a point is within `r` of the line a lunge takes
local function along(z)
    local dx, dy = z.seg.x - z.x, z.seg.y - z.y
    local long = math.max(1, dx * dx + dy * dy)
    return function(x, y, radius)
        local k = math.max(0, math.min(1, ((x - z.x) * dx + (y - z.y) * dy) / long))
        return (x - z.x - dx * k) ^ 2 + (y - z.y - dy * k) ^ 2 < (z.r + radius * 0.4) ^ 2
    end
end

-- A ball of lightning along `angle`
local function shootBall(e, fromX, fromY, angle, speed)
    table.insert(bolts, { x = fromX, y = fromY, dx = math.cos(angle), dy = math.sin(angle), speed = speed,
                          damage = hitOf(e), level = e.level, life = 3, age = 0 })
end

-- A warned attack goes off
local function resolve(z)
    local inside = within(z.x, z.y, z.r)
    if z.half then              -- a lane: `half` long each way, `r` to either side
        inside = function(x, y, radius)
            return math.abs(x - z.x) < z.half + radius * 0.4 and math.abs(y - z.y) < z.r + radius * 0.4
        end
    end
    if z.seg then inside = along(z) end
    strike(z.damage, z.level, inside, { x = z.x, y = z.y })
    if z.kind == "burst" then addMire(z.x, z.y, MIRE.pool) end
    local at = z.seg or z               -- a lunge kicks up where it ends
    table.insert(flashes, { kind = z.kind, x = at.x, y = at.y, r = z.r, time = 0.3, seed = #flashes + 1 })
    -- turned on each other
    if pair and z.kind == "lightning" and z.by == "sky" and pair.sand and pair.sand.enemy_hp > 0 and not down.sky
        and not burrowed and not down.sand then
        local gx, gy = groundOf(pair.sand)
        if (gx - z.x) ^ 2 + (gy - z.y) ^ 2 < (z.r + 20) ^ 2 and (pair.sand.stunTimer or 0) <= 0 then
            knockDown(pair.sand, "The sand fuses round Simoom")
        end
    end
    if pair and z.kind == "burst" and pair.sky and not down.sky and not down.sand then
        local gx, gy = groundOf(pair.sky)
        if (gx - z.x) ^ 2 + (gy - z.y) ^ 2 < (z.r + 40) ^ 2 and (pair.sky.stunTimer or 0) <= 0 then
            knockDown(pair.sky, "Sirocco is stunned")
        end
    end
    if z.kind == "lightning" or z.kind == "after" then Sfx.play("laser")
    else
        Sfx.play("explosion", (z.kind == "claw" or z.kind == "spear" or z.kind == "lunge") and 1.6 or 1.1)
        if z.kind == "smash" then Effects.shake(3) end
        World.cut(z.x, z.y, z.r * 0.5)
    end
end

-- A ball thrown high that comes down at (x, y), where the lightning follows it
local function lob(e, fromX, fromY, x, y)
    zone(e, "lightning", x, y, 48, LOB.flight, 1.5)
    zones[#zones].lob = { x = fromX, y = fromY }
end

--
-- A move is a list of steps: { pose, seconds, what happens as it begins }
--

local function begin(e, steps, after)
    local s = e.twin
    s.steps, s.step, s.after = steps, 0, after
    s.mode, s.time = "move", 0
end

local function runMove(e, dt)
    local s = e.twin
    s.time = s.time - dt * (e.attackRate or 1)
    if s.time > 0 then return end
    s.step = s.step + 1
    local step = s.steps[s.step]
    if not step then
        s.steps = nil
        return s.after(e)
    end
    s.pose, s.time = step[1], step[2]
    if step[3] then step[3](e) end
end

--
-- Sirocco, in the cloud
--

local function skyDone(e)
    e.twin.mode, e.twin.gap = "float", SKY.gap
end

-- Lightning marching along the ground from under it to the hero
local function spearCall(e)
    e.twin.call = CALL.every
    begin(e, {
        { "cast", 0.4 },
        { "cast", 0.9, function()
            local gx, gy = groundOf(e)
            local a = math.atan2(player.y + 10 - gy, player.x - gx)
            for i = 0, CALL.count - 1 do
                local d = CALL.first + i * CALL.step
                zone(e, "lightning", gx + math.cos(a) * d, gy + math.sin(a) * d, CALL.r,
                    CALL.warn + i * CALL.gap, 1.3)
            end
        end },
        { "through", 0.4 },
    }, skyDone)
end

-- A ball that curves as it goes, `way` round
local function curlBall(e, angle, way)
    shootBall(e, e.x, e.y, angle, CURL.speed)
    local b = bolts[#bolts]
    b.curl, b.damage = CURL.turn * way, b.damage * CURL.hurts
end

-- Volley on volley, each turned on from the last, so the balls wind out in arms
local function spiral(e, shape)
    local from = math.random() * 2 * math.pi
    local steps = { { "cast", 0.55 } }
    for n = 1, shape.volleys do
        steps[#steps + 1] = { "gather", shape.gap, function()
            for _, way in ipairs(shape.ways) do
                for k = 0, shape.arms - 1 do
                    curlBall(e, from + way * n * shape.turn + k * 2 * math.pi / shape.arms, way)
                end
            end
            if n % 3 == 1 then Sfx.play("shot", 1.3) end
        end }
    end
    steps[#steps + 1] = { "through", 0.45 }
    quiet = QUIET
    begin(e, steps, skyDone)
end

-- The ring, over and over, each turned half a step and winding the other way
local function rounds(e)
    local steps = { { "cast", 0.6 } }
    for n = 1, ROUNDS.count do
        steps[#steps + 1] = { "gather", ROUNDS.gap, function()
            for i = 0, ROUNDS.balls - 1 do
                curlBall(e, (i + n % 2 / 2) * 2 * math.pi / ROUNDS.balls, n % 2 == 0 and -1 or 1)
            end
            Sfx.play("laser")
        end }
    end
    steps[#steps + 1] = { "sweep", 0.4 }
    quiet = QUIET
    begin(e, steps, skyDone)
end

local function skyChoose(e)
    local s = e.twin
    if s.gap > 0 or quiet > 0 or player.smokeTimer > 0 then return end
    local side = player.x < e.x and -1 or 1
    if s.empowered and quiet <= 0 then
        if s.cross <= 0 then
            s.cross = CROSS.every
            return spiral(e, CROSS)
        end
        if s.spiral <= 0 then
            s.spiral = SPIRAL.every
            return spiral(e, SPIRAL)
        end
        if s.call <= 0 then return spearCall(e) end
    end
    local function hand() return e.x + side * 48, e.y - 12 end
    if s.downpour <= 0 then                         -- three lobbed: one at the hero, two about
        s.downpour = SKY.downpour
        return begin(e, {
            { "wind", 0.18 }, { "cock", 0.3 },
            { "hurl", 0.12, function()
                local fx, fy = hand()
                local px, py = player.x, player.y + 10
                lob(e, fx, fy, px, py)
                local turn = math.random() * 2 * math.pi
                for i = 0, 1 do
                    local a = turn + i * math.pi + (math.random() - 0.5)
                    local x, y = onFloor(px + math.cos(a) * 130, py + math.sin(a) * 110)
                    lob(e, fx, fy, x, y)
                end
                Sfx.play("swoosh")
            end },
            { "through", 0.28 }, { "recover", 0.18 },
        }, skyDone)
    end
    if s.ring <= 0 then                             -- a ring all round, every other one turned
        s.ring = SKY.ring
        if s.empowered then return rounds(e) end
        quiet = QUIET
        return begin(e, {
            { "cast", 0.75 },
            { "gather", 0.15, function()
                local count = e.enemy_hp <= e.maxHp / 2 and RING.hurt or RING.count
                s.turn = ((s.turn or 0) + 1) % 2
                for i = 0, count - 1 do
                    shootBall(e, e.x, e.y, (i + s.turn / 2) * 2 * math.pi / count, RING.speed)
                end
                Sfx.play("laser")
            end },
            { "sweep", 0.35 },
        }, skyDone)
    end
    quiet = QUIET
    begin(e, {
        { "wind", 0.2 }, { "cock", 0.3 },
        { "hurl", 0.12, function()                  -- a row of three
            local fx, fy = hand()
            local aim = math.atan2(player.y - fy, player.x - fx)
            for i = 1, FAN.count do shootBall(e, fx, fy, aim + (i - (FAN.count + 1) / 2) * FAN.step, FAN.speed) end
            Sfx.play("shot")
        end },
        { "through", 0.28 }, { "recover", 0.18 },
    }, skyDone)
end

local function skyFloat(e, dt, speed)
    local gx, gy = groundOf(e)
    local dx, dy = gx - player.x, gy - player.y
    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
    local pull = d < SKY.keep - 30 and 1 or d > SKY.keep + 50 and -1 or 0
    -- drifting round the hero as it holds its distance
    local side = math.floor(e.twin.age / 3.5) % 2 == 0 and 1 or -1
    local mx = dx / d * pull - dy / d * side * 0.6
    local my = dy / d * pull + dx / d * side * 0.6
    place(e, gx + mx * speed * dt, gy + my * speed * dt)
end

-- Straight at the hero, then circling close. It may go nearer the walls than the others do.
local function skyChase(e, dt, speed)
    local gx, gy = groundOf(e)
    local dx, dy = player.x - gx, player.y + 10 - gy
    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
    if d > CHASE.keep then
        local go = math.min(speed * dt, d - CHASE.keep)
        gx, gy = gx + dx / d * go, gy + dy / d * go
    else
        local side = math.floor(e.twin.age / 3.5) % 2 == 0 and 1 or -1
        gx, gy = gx - dy / d * side * speed * 0.35 * dt, gy + dx / d * side * speed * 0.35 * dt
    end
    gx = math.max(60, math.min(Sanctum.width - 60, gx))
    gy = math.max(150, math.min(Sanctum.height - 50, gy))
    e.x, e.y = gx, gy - FEET.sky
end

local function runSky(e, dt)
    local s = e.twin
    local step = dt * (e.attackRate or 1)
    s.downpour, s.ring, s.gap = s.downpour - step, s.ring - step, s.gap - step
    s.call, s.spiral, s.cross = s.call - step, s.spiral - step, s.cross - step
    if (e.stunTimer or 0) > 0 then              -- stunned, it hangs where it is
        s.steps, s.mode, s.gap = nil, "float", SKY.gap
        return
    end
    local slow = e.slowTimer > 0 and e.slowMult or 1
    if s.mode == "move" then
        if s.empowered then skyChase(e, dt, CHASE.speed * CHASE.casting * slow) end
        runMove(e, dt)
    else
        if s.empowered then skyChase(e, dt, CHASE.speed * slow)
        else skyFloat(e, dt, SKY.speed * slow) end
        skyChoose(e)
    end
end

--
-- Simoom, in the sand
--

local function burrow(e)
    local s = e.twin
    for i = #enemies, 1, -1 do
        if enemies[i] == e then table.remove(enemies, i) end
    end
    burrowed = e
    s.mode, s.time, s.steps, e.hitFlash = "under", 0, nil, 0
    s.trail = 0
    Sfx.play("rumble")
end

-- The nearest spot to (x, y) it can come up through: sand, not stone
local function sandNear(x, y)
    x, y = onFloor(x, y)
    if not Sanctum.stone(x, y) then return x, y end
    for ring = 1, 8 do
        for i = 0, 15 do
            local a = i * math.pi / 8
            local tx, ty = onFloor(x + math.cos(a) * ring * 24, y + math.sin(a) * ring * 24)
            if not Sanctum.stone(tx, ty) then return tx, ty end
        end
    end
    return x, y
end

local function surface(e)
    local s = e.twin
    burrowed = nil
    table.insert(enemies, e)
    s.mode, s.time, s.gap = "up", SAND.up, SAND.gap
    s.emerge, s.last = SURFACE, nil
end

local function runUnder(e, dt)
    local s = e.twin
    Heroes.target(e.x, e.y + FEET.sand)
    s.time = s.time + dt
    if s.mode == "under" then
        local gx, gy = groundOf(e)
        local dx, dy = player.x - gx, player.y + 10 - gy
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 1 then
            local go = math.min(d, SAND.dive * dt)
            e.x, e.y = e.x + dx / d * go, e.y + dy / d * go
            s.trail = s.trail + go
            if s.trail >= MIRE.step then
                s.trail = 0
                addMire(e.x, e.y + FEET.sand, MIRE.trail)
            end
        end
        if s.time >= SAND.least and (d < 36 or s.time >= SAND.most) and quiet <= 0 then
            local x, y = sandNear(groundOf(e))
            place(e, x, y)
            s.mode, s.time = "rising", 0
            zone(e, "burst", x, y, 64, SAND.burst, 1.5)
        end
    elseif s.time >= SAND.burst then
        surface(e)
    end
end

-- Turns Simoom to the hero, picks the strike and marks where it will land
local function aimSpear(e, warn)
    local s = e.twin
    local gx, gy = groundOf(e)
    local dx, dy = player.x - gx, player.y + 10 - gy
    s.face = dx > 0 and 1 or -1
    local L, D = SPEAR.level, SPEAR.down
    if math.abs(dy) <= L.flat and math.abs(dx) > D.far then
        s.thrust = "level"
        zone(e, "spear", gx + s.face * (L.from + L.to) / 2, gy - 8, L.half, warn, 1.2)
        zones[#zones].half = (L.to - L.from) / 2
    else
        s.thrust = "down"
        local along = math.max(D.near, math.min(D.far, math.abs(dx)))
        zone(e, "spear", gx + s.face * along, gy + math.max(-D.above, math.min(D.below, dy)), D.r, warn, 1.2)
    end
end

local function sandDone(e)
    local s = e.twin
    s.mode, s.gap, s.time = "up", SAND.gap, s.left
end

-- One of Simoom's moves; its time above the sand runs on through it
local function sandMove(e, steps)
    e.twin.left = e.twin.time
    begin(e, steps, sandDone)
end

local function stab(e)
    sandMove(e, {
        { "draw", 0.1, function(me) aimSpear(me, SPEAR.warn) end },
        { "coiled", SPEAR.warn - 0.15 }, { "thrust", 0.05 }, { "hit", 0.18 }, { "free", 0.12 },
    })
end

-- A long charge, the path marked, then straight through it
local function lunge(e)
    e.twin.lunge = LUNGE.every
    sandMove(e, {
        { "charge", LUNGE.charge, function(me)
            local s = me.twin
            local gx, gy = groundOf(me)
            local dx, dy = player.x - gx, player.y + 10 - gy
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            local far = math.min(LUNGE.long, d + LUNGE.past)
            local tx, ty = onFloor(gx + dx / d * far, gy + dy / d * far)
            s.face, s.thrust, s.to = dx > 0 and 1 or -1, "level", { x = tx, y = ty }
            zone(me, "lunge", gx, gy, LUNGE.half, LUNGE.charge, 1.8)
            zones[#zones].seg = s.to
            if s.empowered then                 -- lightning follows down the path it took
                local long = math.sqrt((tx - gx) ^ 2 + (ty - gy) ^ 2)
                for i = 1, math.floor(long / AFTER.step) do
                    local k = i * AFTER.step / math.max(1, long)
                    zone(me, "after", gx + (tx - gx) * k, gy + (ty - gy) * k, AFTER.r,
                        LUNGE.charge + AFTER.delay + i * 0.05, 1)
                end
            end
            Sfx.play("rumble", 1.8)
        end },
        { "thrust", LUNGE.dash, function(me)
            local gx, gy = groundOf(me)
            me.twin.dash = { x = gx, y = gy, time = 0 }
            Sfx.play("swoosh")
        end },
        { "hit", 0.4, function(me)
            me.twin.dash = nil
            place(me, me.twin.to.x, me.twin.to.y)
        end },
        { "free", 0.25 },
    })
end

-- The spear swung all round, drifting after the hero as it turns
local function whirl(e)
    e.twin.whirl = WHIRL.every
    sandMove(e, {
        { "coiled", WHIRL.wind, function(me)
            me.twin.thrust = "level"
            local gx, gy = groundOf(me)
            zone(me, "whirl", gx, gy, WHIRL.r, WHIRL.wind, 1.2)
        end },
        { "spin", WHIRL.time, function(me) me.twin.spinning, me.twin.tick = true, WHIRL.tick end },
        { "free", 0.5, function(me) me.twin.spinning, me.twin.thrust = false, "down" end },    -- dizzy
    })
end

-- The dash of a lunge and the drift of a whirl, as their steps run
local function sandMoving(e, dt)
    local s = e.twin
    if s.dash then
        s.dash.time = s.dash.time + dt
        local k = math.min(1, s.dash.time / LUNGE.dash)
        place(e, s.dash.x + (s.to.x - s.dash.x) * k, s.dash.y + (s.to.y - s.dash.y) * k)
    elseif s.spinning then
        local gx, gy = groundOf(e)
        local dx, dy = player.x - gx, player.y + 10 - gy
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        if d > 20 then place(e, gx + dx / d * WHIRL.speed * dt, gy + dy / d * WHIRL.speed * dt) end
        s.tick = s.tick - dt
        if s.tick <= 0 then
            s.tick = WHIRL.tick
            gx, gy = groundOf(e)
            strike(hitOf(e), e.level, within(gx, gy, WHIRL.r), { x = gx, y = gy })
            Sfx.play("swoosh", 1.2)
            if s.empowered then                 -- and lightning flung off each turn
                s.flung = (s.flung or 0) + 1
                for i = 0, SPUN.balls - 1 do
                    shootBall(e, gx, gy - 20, (i + s.flung / 3) * 2 * math.pi / SPUN.balls, SPUN.speed)
                end
            end
        end
    end
end

-- Down into the sand where it stands, before it can travel
local function dive(e)
    e.twin.left = 0
    begin(e, { { "dive", DIVE, function() Sfx.play("rumble") end } }, burrow)
end

-- Quicksand wherever it has moved over the floor, with no gaps however fast it went
local function tread(e)
    local s = e.twin
    local gx, gy = groundOf(e)
    if not s.last then
        s.last = { x = gx, y = gy }
        return
    end
    local dx, dy = gx - s.last.x, gy - s.last.y
    local far = math.sqrt(dx * dx + dy * dy)
    if far < MIRE.stride then return end
    for i = 1, math.floor(far / MIRE.stride) do
        local k = i * MIRE.stride / far
        addMire(s.last.x + dx * k, s.last.y + dy * k, MIRE.walk)
    end
    s.last = { x = gx, y = gy }
end

local function runSand(e, dt)
    local s = e.twin
    s.lunge, s.whirl = s.lunge - dt, s.whirl - dt
    if s.emerge then
        s.emerge = s.emerge - dt
        if s.emerge <= 0 then s.emerge = nil end
    end
    tread(e)
    if (e.stunTimer or 0) > 0 then
        s.steps, s.dash, s.spinning = nil, nil, false
        s.mode, s.time, s.gap = "up", math.max(s.time, 0.8), SAND.gap
        return
    end
    if s.mode == "move" then
        s.left = s.left - dt
        sandMoving(e, dt)
        return runMove(e, dt)
    end
    s.time, s.gap = s.time - dt, s.gap - dt
    if s.time <= 0 then return dive(e) end          -- long enough in the open
    local gx, gy = groundOf(e)
    local dx, dy = player.x - gx, player.y + 10 - gy
    local d = math.sqrt(dx * dx + dy * dy)
    local seen = player.smokeTimer <= 0
    if seen and s.gap <= 0 and quiet <= 0 then
        if s.lunge <= 0 and d > LUNGE.from and d < LUNGE.to then return lunge(e) end
        if s.whirl <= 0 and d < WHIRL.within then return whirl(e) end
        if d < SAND.reach then return stab(e) end
    end
    -- near enough, it comes on: to one side of the hero and a little above, where the
    -- spear can reach down to them
    if seen and d < SAND.near then
        local side = dx > 0 and -1 or 1
        local tx, ty = player.x + side * 75 - gx, player.y - gy
        local far = math.sqrt(tx * tx + ty * ty)
        if far > 8 then
            local speed = SAND.walk * (e.slowTimer > 0 and e.slowMult or 1)
            local go = math.min(far, speed * dt)
            place(e, gx + tx / far * go, gy + ty / far * go)
        end
    end
    -- too far off to walk to: under, and come up beneath them
    if d >= SAND.near and s.time < SAND.up - 0.6 then dive(e) end
end

--
-- Falling, and the one left
--

-- Called as one runs out of health. True if it is only the first of the two, which is no
-- kill: it lies where it fell, and its power goes to the other.
function Twins.onFall(e)
    local s = e.twin
    local other = s.who == "sky" and "sand" or "sky"
    if down[other] then
        zones, bolts, mires, rising = {}, {}, {}, nil
        pair, message = nil, nil
        Sanctum.free()
        Heroes.each(function() player.sink = 0 end)
        speech = { age = 0, priest = player.class.id == "priest" }
        return false
    end
    local gx, gy = groundOf(e)
    down[s.who] = { x = gx, y = gy }
    Effects.death(e)
    Sfx.play("bossDeath", 1.3)
    zones, bolts = {}, {}
    rising = { who = other, time = TURNING, strike = 0 }
    if s.who == "sky" then
        say("Sirocco falls", "Simoom drinks the lightning", TURNING)
    else
        say("Simoom falls", "Sirocco takes up the spear", TURNING)
    end
    return true
end

-- The survivor stops, is struck again and again, and comes out of it changed
local function turn(dt)
    if not rising then return end
    local e = pair[rising.who]
    if not e or e.enemy_hp <= 0 then return end         -- it is falling too
    local s = e.twin
    if s.mode ~= "turning" then
        if burrowed == e then
            place(e, sandNear(groundOf(e)))
            burrowed = nil
            table.insert(enemies, e)
        end
        s.mode, s.steps, s.dash, s.spinning, e.stunTimer = "turning", nil, nil, false, 0
    end
    rising.time, rising.strike = rising.time - dt, rising.strike - dt
    if rising.strike <= 0 then
        rising.strike = 0.4
        local gx, gy = groundOf(e)
        table.insert(flashes, { kind = "lightning", x = gx, y = gy, r = 44, time = 0.3, seed = #flashes + 1 })
        Sfx.play("laser")
    end
    if rising.time > 0 then return end
    s.empowered = true
    e.maxHp = e.maxHp * RISEN / HEALTH
    e.enemy_hp = e.maxHp
    s.mode = s.who == "sky" and "float" or "up"
    s.time, s.gap = SAND.up, 1.2
    s.lunge, s.whirl = 2, 4
    rising = nil
    say(s.who == "sky" and "Sirocco, the black storm" or "Simoom, crowned in lightning", nil, 2.8)
    Sfx.play("roar")
end

--
-- The ground: the quicksand Simoom leaves
--

-- How much slower a hero walks for how far they have sunk (the pit itself halves it)
function Twins.sinkSpeed(hero)
    local mired = not hero.dashing and mireAt(hero.x, hero.y + 10)
    return (1 - 0.5 * (hero.sink or 0)) * (mired and 0.5 or 1)
end

local function sink(dt)
    local was = Heroes.current()
    Heroes.standing(function()
        local pool = not player.dashing and mireAt(player.x, player.y + 10)
        if not pool then
            player.sink = math.max(0, (player.sink or 0) - dt / RISE_TIME)
            return
        end
        player.sink = (player.sink or 0) + dt / SINK_TIME
        if player.sink < 1 then return end
        -- gone under: left on the nearest firm sand, where a partner can reach them
        for ring = 1, 15 do
            local found
            for i = 0, 11 do
                local a = i * math.pi / 6
                local x, y = player.x + math.cos(a) * ring * 20, player.y + math.sin(a) * ring * 20
                if not mireAt(x, y + 10) then found = { x, y } break end
            end
            if found then
                player.x, player.y = found[1], found[2]
                break
            end
        end
        player.sink, player.lastHurtBy = 0, nil
        player.hp = -player.maxHp
        Sfx.play("death", 0.6)
    end)
    Heroes.use(was)
end

-- Charged quicksand shocks whoever stays in it
local function shock(dt)
    local e = pair and pair.sand
    if not e or not e.twin.empowered then return end
    local was = Heroes.current()
    Heroes.standing(function()
        local m = not player.dashing and mireAt(player.x, player.y + 10)
        if not (m and m.live) then
            player.shock = 0
            return
        end
        player.shock = (player.shock or 0) + dt
        if player.shock >= SHOCK.every then
            player.shock = 0
            hurt(hitOf(e) * SHOCK.share, e.level, nil, { x = m.x, y = m.y })
        end
    end)
    Heroes.use(was)
end

--
-- Each fight step
--

local function fly(dt)
    for i = #bolts, 1, -1 do
        local b = bolts[i]
        b.life, b.age = b.life - dt, b.age + dt
        if b.curl then
            local c, n = math.cos(b.curl * dt), math.sin(b.curl * dt)
            b.dx, b.dy = b.dx * c - b.dy * n, b.dx * n + b.dy * c
        end
        b.x, b.y = b.x + b.dx * b.speed * dt, b.y + b.dy * b.speed * dt
        local struck = false
        local golem = Golems.touching(b.x, b.y, 8)
        Heroes.standing(function()
            if (player.x - b.x) ^ 2 + (player.y - b.y) ^ 2 < (player.radius + 8) ^ 2 then
                hurt(b.damage, b.level, nil, b)
                struck = true
                return true
            end
        end)
        if golem and not struck then Golems.hurt(golem, b.damage) end
        if struck or golem or b.life <= 0 or World.shotStopped(b) then table.remove(bolts, i) end
    end
    for i = #zones, 1, -1 do
        local z = zones[i]
        z.time = z.time - dt
        if z.time <= 0 then
            table.remove(zones, i)
            resolve(z)
        end
    end
end

function Twins.update(dt)
    if message then
        message.age = message.age + dt
        if message.age >= message.time then message = nil end
    end
    if speech then speech.age = speech.age + dt end
    for i = #flashes, 1, -1 do
        flashes[i].time = flashes[i].time - dt
        if flashes[i].time <= 0 then table.remove(flashes, i) end
    end
    if not Twins.claims() then return end
    quiet = math.max(0, quiet - dt)
    for i = #mires, 1, -1 do
        local m = mires[i]
        m.time, m.age = m.time - dt, m.age + dt
        if m.time <= 0 then table.remove(mires, i) end
    end

    local list = {}             -- collected first, since the moves change `enemies`
    for _, e in ipairs(enemies) do
        if e.twin then list[#list + 1] = e end
    end
    for _, e in ipairs(list) do
        local s = e.twin
        s.age = s.age + dt
        Heroes.target(e.x, e.y)
        if s.mode ~= "move" then s.face = player.x > e.x and 1 or -1 end    -- held through a move
        if s.mode == "asleep" then
            local reached = false
            Heroes.standing(function() reached = reached or player.x >= WAKE_IN end)
            if reached then
                wake()
                break
            end
        elseif s.mode ~= "waking" and s.mode ~= "turning" and e.enemy_hp > 0 then
            if s.who == "sky" then runSky(e, dt) else runSand(e, dt) end
        end
    end
    if burrowed then
        burrowed.twin.age = burrowed.twin.age + dt
        runUnder(burrowed, dt)
    end
    fly(dt)
    turn(dt)
    shock(dt)
    sink(dt)
    Heroes.use(1)
end

--
-- Words at the end
--

local FALL_TIME, READ_TIME = 1.2, 1.0

function Twins.speaking()
    return speech ~= nil
end

function Twins.dismiss()
    if speech and speech.age >= FALL_TIME + READ_TIME then speech = nil end
end

--
-- Drawing (looks only)
--

local sheets, meta, titleFont, barFont

local function pictures()
    if sheets then return end
    meta = love.filesystem.load("sprites/monsters/twins_frames.lua")()
    sheets = {}
    for _, name in ipairs({ "sirocco", "simoom", "ball", "strike" }) do
        local image = love.graphics.newImage("sprites/monsters/twins_" .. name .. ".png")
        image:setFilter("nearest", "nearest")
        local m, quads = meta[name], {}
        for key, at in pairs(m.at) do
            quads[key] = love.graphics.newQuad(at[1], at[2], m.w, m.h, image:getDimensions())
        end
        sheets[name] = { image = image, quads = quads, ox = m.ox, oy = m.oy, scale = m.scale }
    end
end

-- One frame, standing at (x, y). A negative `sx` mirrors it.
local function frame(name, key, x, y, sx, sy)
    local s = sheets[name]
    sx, sy = sx or 1, sy or sx or 1
    love.graphics.draw(s.image, s.quads[key] or s.quads.idle0, math.floor(x + 0.5), math.floor(y + 0.5), 0,
        sx * s.scale, sy * s.scale, s.ox, s.oy)
end

local SHEET = { sky = "sirocco", sand = "simoom" }

local function poseOf(e)
    local s = e.twin
    local idle = "idle" .. math.floor(s.age * 9) % 8
    if s.mode == "move" and s.pose then
        if s.who == "sky" then return s.pose end
        if s.pose == "spin" then return "spin" .. math.floor(s.age * 18) % 8 end
        if s.pose == "charge" then return "charge" .. math.floor(s.age * 12) % 2 end
        if s.pose == "dive" then
            return "dive" .. math.max(0, math.min(5, math.floor((1 - s.time / DIVE) * 6)))
        end
        return s.thrust .. "_" .. s.pose
    end
    if s.emerge then                    -- coming up: the dive, backwards
        return "dive" .. math.max(0, math.min(5, math.floor(s.emerge / SURFACE * 6)))
    end
    return idle
end

-- The survivor's frames are named apart
local function lookOf(e)
    local s = e.twin
    local flicker = s.mode == "turning" and math.floor(s.age * 12) % 2 == 0
    if not s.empowered and not flicker then return "" end
    return s.who == "sky" and "dark_" or "storm_"
end

-- A jagged run of blocks from (x, y), heading (dx, dy), different every time it is drawn
local function jag(x, y, dx, dy, long, rng)
    local points = {}
    for _ = 0, long do
        x, y = x + dx * 4, y + dy * 4
        local off = rng:random(-1, 1) * 4
        x, y = x + (dy ~= 0 and off or 0), y + (dy == 0 and off or 0)
        points[#points + 1] = { math.floor(x / 4) * 4, math.floor(y / 4) * 4 }
    end
    love.graphics.setColor(0.08, 0.19, 0.36, 1)
    for _, p in ipairs(points) do love.graphics.rectangle("fill", p[1] - 2, p[2] - 2, 8, 8) end
    love.graphics.setColor(0.31, 0.83, 0.96, 1)
    for _, p in ipairs(points) do love.graphics.rectangle("fill", p[1], p[2], 4, 4) end
    love.graphics.setColor(0.9, 1, 1, 1)
    love.graphics.rectangle("fill", points[1][1], points[1][2], 4, 4)
end

-- The poses of a throw, in which the staff swings about
local THROWING = { wind = true, cock = true, hurl = true, through = true, recover = true }

-- (x, y) is the bottom of the cloud; `side` 1 or -1 as the sprite faces, or 0 when the
-- staff isn't upright to crackle
local function crackle(x, y, side)
    local r, g, b, a = love.graphics.getColor()
    local rng = love.math.newRandomGenerator(math.floor(love.timer.getTime() * 14))
    for i = -1, 1 do                                        -- leaking out underneath
        if rng:random() < 0.75 then
            jag(x + i * 34 + rng:random(-10, 10), y - 6, 0, 1, rng:random(3, 8), rng)
        end
    end
    for _ = 1, 2 do                                         -- across the face of the cloud
        jag(x + rng:random(-52, 36), y - rng:random(14, 52), 1, 0, rng:random(2, 5), rng)
    end
    local tx, ty = x + side * 52, y - 146                   -- the head of the staff
    for _ = 1, side == 0 and 0 or 3 do
        local way = rng:random() < 0.5 and 1 or -1
        if rng:random() < 0.5 then jag(tx, ty + rng:random(-6, 12), way, 0, rng:random(2, 5), rng)
        else jag(tx + rng:random(-8, 8), ty, 0, way, rng:random(2, 4), rng) end
    end
    love.graphics.setColor(r, g, b, a)
end

function Twins.draw(e)
    pictures()
    local s = e.twin
    local gx, gy = groundOf(e)
    local pose = poseOf(e)
    local lift = 0
    if s.who == "sky" then lift = SKY.lift + math.sin(s.age * 3) * 4 end
    -- they are drawn facing left, so they are mirrored to face right
    local mirrored = s.face == 1 and not pose:match("^spin")
    local look = lookOf(e)
    frame(SHEET[s.who], look .. pose, gx, gy - lift, mirrored and -1 or 1, 1)
    if look == "dark_" then
        crackle(gx, math.floor(gy - lift), THROWING[pose] and 0 or mirrored and -1 or 1)
    end
end

-- All the quicksand painted as one: every block any patch covers, with a rim only round
-- the outside of the whole of it
local function drawMires()
    local B = 4
    local wet = {}
    for _, m in ipairs(mires) do
        for row = math.floor((m.y - m.ry * 1.35) / B), math.floor((m.y + m.ry * 1.35) / B) do
            for col = math.floor((m.x - m.rx * 1.35) / B), math.floor((m.x + m.rx * 1.35) / B) do
                local key = row * 4096 + col
                if not wet[key] and covers(m, (col + 0.5) * B, (row + 0.5) * B) then wet[key] = { col, row } end
            end
        end
    end
    local flow = math.floor(love.timer.getTime() * 5)
    for key, at in pairs(wet) do
        local col, row = at[1], at[2]
        if not (wet[key - 1] and wet[key + 1] and wet[key - 4096] and wet[key + 4096]) then
            love.graphics.setColor(0.62, 0.49, 0.29, 1)
        elseif (col + row * 3 + math.floor(math.sin(col * 0.35 + row * 0.6) * 3) + flow) % 17 < 2 then
            love.graphics.setColor(0.6, 0.47, 0.29, 1)          -- slow ripples through it
        else
            love.graphics.setColor(0.52, 0.4, 0.24, 1)
        end
        love.graphics.rectangle("fill", col * B, row * B, B, B)
    end
end

-- Under everyone: the quicksand, shadows, the mound and the fallen
function Twins.drawGround()
    if not Twins.claims() then return end
    pictures()
    love.graphics.setLineWidth(2)
    drawMires()
    for _, e in ipairs(enemies) do
        if e.twin then
            local gx, gy = groundOf(e)
            Pix.ellipse(gx, gy, 40, 10, { 0, 0, 0, 0.22 })
        end
    end
    for _, m in ipairs(mires) do                    -- the charged ones spit sparks
        if m.live then
            local tick = math.floor(love.timer.getTime() * 12)
            love.graphics.setColor(0.62, 0.93, 1, math.min(1, m.time))
            for i = 1, 4 do
                local rng = love.math.newRandomGenerator(tick * 7 + i + math.floor(m.x))
                local x, y = m.x + (rng:random() - 0.5) * m.rx * 1.6, m.y + (rng:random() - 0.5) * m.ry * 1.4
                x, y = math.floor(x / 4) * 4, math.floor(y / 4) * 4
                love.graphics.rectangle("fill", x, y, 4, 8)
                love.graphics.rectangle("fill", x + 4, y + 4, 4, 4)
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
    if burrowed then
        local gx, gy = groundOf(burrowed)
        local s = burrowed.twin
        frame("simoom", "under" .. math.floor(s.age * 12) % 4, gx, gy)
    end
    if down then
        love.graphics.setColor(0.55, 0.52, 0.58, 0.9)
        if down.sky then frame("sirocco", "fall", down.sky.x, down.sky.y) end
        if down.sand then frame("simoom", "under0", down.sand.x, down.sand.y) end
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

-- Over everyone: balls of lightning, what has just gone off, and the sinking
function Twins.drawAir()
    if not Twins.claims() then return end
    pictures()
    local time = love.timer.getTime()
    local function ball(x, y, age)
        love.graphics.setColor(1, 1, 1, 1)
        frame("ball", "ball" .. math.floor(age * 18) % 6, x, y)
    end
    for _, z in ipairs(zones) do                    -- the lobbed ones, up and over
        if z.lob then
            local k = 1 - math.max(0, z.time) / z.warn
            local x = z.lob.x + (z.x - z.lob.x) * k
            local ground = z.lob.y + 60 + (z.y - z.lob.y - 60) * k
            local high = 60 * (1 - k) + 4 * LOB.peak * k * (1 - k)
            Pix.ellipse(x, ground, 12, 6, { 0, 0, 0, 0.2 })
            ball(x, ground - high, z.warn - z.time)
        end
    end
    for _, b in ipairs(bolts) do
        ball(b.x, b.y, b.age)
    end
    for _, f in ipairs(flashes) do
        local k = f.time / 0.3
        if f.kind == "lightning" or f.kind == "after" then
            love.graphics.setColor(1, 1, 1, math.min(1, k * 1.6))
            frame("strike", "strike" .. (math.floor(time * 18) + f.seed) % 4, f.x, f.y,
                f.seed % 2 == 0 and 1 or -1, 1)
        else
            local pale = f.kind == "claw" or f.kind == "spear" or f.kind == "lunge" or f.kind == "whirl"
            local r, g, b = pale and 0.95 or 0.85, pale and 0.9 or 0.68, pale and 0.72 or 0.4
            love.graphics.setColor(r, g, b, k)
            for i = 1, 8 do                         -- clods thrown up
                local a = i * math.pi / 4 + f.seed
                local far = f.r * (1.3 - k)
                local x, y = f.x + math.cos(a) * far, f.y + math.sin(a) * far * 0.7 - 120 * k * (1 - k)
                love.graphics.rectangle("fill", math.floor(x / 4) * 4, math.floor(y / 4) * 4, 8, 8)
            end
        end
    end
    -- the meter under anyone sinking
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        local deep = hero.sink or 0
        if deep > 0.01 and not hero.down then
            local x, y = math.floor(hero.x - 22), math.floor(hero.y + 26)
            love.graphics.setColor(0.08, 0.06, 0.1, 0.9)
            love.graphics.rectangle("fill", x - 1, y - 1, 46, 8)
            local flash = deep > 0.75 and time % 0.3 < 0.15
            love.graphics.setColor(flash and 1 or deep > 0.6 and 0.95 or 1, flash and 1 or deep > 0.6 and 0.2 or 0.8, 0.15, 1)
            love.graphics.rectangle("fill", x, y, 44 * math.min(1, deep), 6)
            Pix.ellipse(hero.x, hero.y + 16, 20, 5 + 10 * deep, { 0.52, 0.4, 0.24, 0.95 })
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

local function drawSpeech()
    local shown = math.min(1, (speech.age - FALL_TIME) * 3)
    if shown <= 0 then return end
    love.graphics.setColor(0, 0, 0, 0.55 * shown)
    love.graphics.rectangle("fill", 0, 0, 800, 600)
    love.graphics.setColor(0.12, 0.09, 0.05, 0.95 * shown)
    love.graphics.rectangle("fill", 60, 200, 680, 190, 10, 10)
    love.graphics.setColor(WHITE[1], WHITE[2], WHITE[3], shown)
    love.graphics.rectangle("line", 60, 200, 680, 190, 10, 10)
    love.graphics.printf(speech.priest and "The Acolyte" or "The Priest", 80, 220, 640, "center")
    love.graphics.printf("\"Listen: the wind has stopped. They were themselves again, at the end. Thank you.\"",
        90, 262, 620, "center")
    if speech.age >= FALL_TIME + READ_TIME then
        love.graphics.setColor(1, 0.86, 0.55, 0.7 + 0.3 * math.sin(love.timer.getTime() * 4))
        love.graphics.printf("Click or press Space to continue", 80, 350, 640, "center")
    end
end

-- The health bars: one for each twin, then one long one for the survivor
local function drawBars()
    if not pair then return end
    if not pair.sky or asleep(pair.sky.twin) then return end
    local list = {
        { e = pair.sky, name = "SIROCCO", x = 190, w = 200, colour = { 0.3, 0.6, 0.95 }, gone = down.sky },
        { e = pair.sand, name = "SIMOOM", x = 410, w = 200, colour = { 0.9, 0.58, 0.2 }, gone = down.sand },
    }
    local last = down.sky and pair.sand or down.sand and pair.sky
    if last and last.twin.empowered then            -- one long bar for the one that is left
        local sky = last.twin.who == "sky"
        list = { { e = last, name = sky and "SIROCCO, THE BLACK STORM" or "SIMOOM, CROWNED IN LIGHTNING",
                   x = 200, w = 400, colour = sky and { 0.36, 0.38, 0.66 } or { 0.2, 0.55, 0.85 } } }
    end
    barFont = barFont or love.graphics.newFont(11)
    love.graphics.setFont(barFont)
    for _, bar in ipairs(list) do
        local share = bar.gone and 0 or math.max(0, bar.e.enemy_hp / bar.e.maxHp)
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle("fill", bar.x, 78, bar.w, 16, 4, 4)
        love.graphics.setColor(bar.colour[1], bar.colour[2], bar.colour[3], 1)
        if share > 0 then love.graphics.rectangle("fill", bar.x, 78, bar.w * share, 16, 4, 4) end
        love.graphics.setColor(1, 1, 1, 0.8)
        love.graphics.rectangle("line", bar.x, 78, bar.w, 16, 4, 4)
        love.graphics.printf(bar.name, bar.x, 79, bar.w, "center")
    end
end

function Twins.drawTitle()
    local previous = love.graphics.getFont()
    drawBars()
    if message or speech then
        titleFont = titleFont or love.graphics.newFont(22)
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
    end
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

return Twins
