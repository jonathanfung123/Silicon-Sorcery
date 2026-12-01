-- The Hollow Warden, the forest's boss (round 6): the old guardian with a machine heart.
-- He sleeps in the grove's hollow looking like one more tree, and nothing else comes
-- until a hero is halfway across the grove. Then he wakes (a scene, see bossentrance.lua),
-- calls his minions and fights with seeds, spores, drones from the trees, a sweep of his
-- arm and erupting roots, which leave thorns standing until a hero cuts them. Four root
-- taps mend him until they are broken. Below half health he quickens and the sweep is
-- his saw. See ACT1.md.
--
-- He is an enemy of kind "boss" (so health bar, rewards and the rest work as for any
-- boss) with `e.warden` holding his state; boss.lua leaves him alone. A root tap is an
-- enemy of kind "tap" with `fixed` set: it never moves or attacks.
-- Uses the globals `player`, `enemies`, `enemyShots`, `blasts`, `waveSize`, `round` and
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

local Warden = {}

Warden.ROUND = 6

local SPEED = 35
local WAKE_AT = 0.5             -- how far across the grove a hero gets before he wakes
local STRIDE = 24               -- pixels walked between footfalls
local STEP_SHAKE = 2.5          -- pixels the screen shakes with each
local RAGE_SPEED = 1.35         -- below half health
local RAGE_RATE = 1.3           -- ...and his waits run down this much faster
local GAP = 1.3                 -- at least this long between two attacks

-- seconds of wind-up (the tell), then the wait until it can be used again
local ATTACKS = {
    volley = { windup = 0.7, every = 3.5 },
    spore  = { windup = 0.9, every = 7 },
    roots  = { windup = 0.5, every = 6 },
    call   = { windup = 0.8, every = 11 },
    sweep  = { windup = 0.55, every = 2.6 },
}
local ORDER = { "call", "roots", "spore", "volley" }     -- the first one ready goes

local SEEDS, RAGE_SEEDS = 5, 7
local SEED_STEP = math.rad(12)
local SPORES, RAGE_SPORES = 16, 22

local FALL_TIME = 0.9           -- after he falls, before his last words come up
local READ_TIME = 1.0           -- ...and then before a press can close them, so a stray one can't
local ROOT_TIME = 1.0           -- from the cracks showing to the roots bursting up
local ROOT_RADIUS = 55
local ROOT_DAMAGE = 0.6         -- shares of his own damage

local CALL_COUNT, CALL_MAX = 3, 6

local ARM = { reach = 60, arc = math.rad(120), damage = 0.7 }
local SAW = { reach = 115, arc = math.rad(220), damage = 1.0, windup = 0.75 }
local STRIKE_TIME = 0.35        -- holding the pose after a blow

local TAP_HEAL = 0.0015         -- of his full health a second, for each tap working
local TAP_STUN = 2
local EXPOSED = 1.5             -- damage taken with every tap broken

local spawnEnemy, room, hurt, hush      -- from main.lua
local eruptions = {}            -- roots on their way up, or up
local message                   -- { text, under, time, age }
local speech                    -- his last words, up until closed: { age }
local sheet, quads, titleFont

function Warden.setup(deps)
    spawnEnemy, room, hurt, hush = deps.spawnEnemy, deps.room, deps.hurt, deps.hush
end

-- Clears what is left over as a round starts
function Warden.reset()
    eruptions = {}
    message, speech = nil, nil
end

-- Whether a boss spawned now is the Warden
function Warden.claims()
    local map = World.map()
    return round == Warden.ROUND and map ~= nil and map.lair ~= nil and map.lair(round) ~= nil
end

-- Where he sleeps
function Warden.lair()
    return World.map().lair(round)
end

function Warden.init(e)
    e.speed = SPEED
    e.warden = { mode = "asleep", time = 0, wait = {}, gap = 1, taps = {}, walked = 0 }
    for name, attack in pairs(ATTACKS) do e.warden.wait[name] = attack.every / 2 end
    e.warden.wait.sweep = 0
end

-- True while he stands still: asleep, waking, winding up or striking
function Warden.planted(e)
    return e.warden ~= nil and e.warden.mode ~= "fight"
end

-- Nothing hurts him before he is awake
function Warden.damageTakenMult(e)
    local w = e.warden
    if not w then return 1 end
    if w.mode == "asleep" or w.mode == "waking" then return 0 end
    return w.exposed and EXPOSED or 1
end

-- True while the grove is quiet: no minions come until he has woken and called
function Warden.holding()
    for _, e in ipairs(enemies) do
        local w = e.warden
        if w and (w.mode == "asleep" or w.mode == "waking" or w.opening) then return true end
    end
    return false
end

local function say(text, under, time)
    message = { text = text, under = under, time = time or 3, age = 0 }
end

--
-- The root taps
--

local function plantTaps(e)
    for _, tap in ipairs(World.map().taps(round)) do
        spawnEnemy("tap", tap.x, tap.y, 1)
        local it = enemies[#enemies]
        it.fixed, it.summoned = true, true          -- it drops nothing
        it.homeX, it.homeY = tap.x, tap.y
        waveSize = waveSize + 1                     -- keeps the round progress bar honest
        table.insert(e.warden.taps, { enemy = it, tap = tap })
    end
end

local function tendTaps(e, dt)
    local w, working = e.warden, 0
    for _, t in ipairs(w.taps) do
        if t.enemy.enemy_hp > 0 then
            working = working + 1
        elseif not t.tap.broken then
            t.tap.broken = true
            e.stunTimer = TAP_STUN
            say("A root tap breaks", "The Warden reels", 2)
        end
    end
    if working > 0 then
        e.enemy_hp = math.min(e.maxHp, e.enemy_hp + e.maxHp * TAP_HEAL * working * dt)
    elseif #w.taps > 0 and not w.exposed then
        w.exposed = true
        say("His heart is exposed", "He takes more damage", 2.5)
    end
end

--
-- Attacks
--

local function shoot(e, angle)
    table.insert(enemyShots, {
        x = e.x, y = e.y,
        dx = math.cos(angle), dy = math.sin(angle),
        damage = e.damage / C.ENEMY_TYPES.boss.damage,      -- one grunt hit
        level = e.level, kind = e.kind, from = e,
        seed = true,
    })
end

-- Hurts every hero, golem and turret for which `inside` is true
local function strike(e, damage, inside, source)
    local was = Heroes.current()
    Heroes.standing(function()
        if inside(player.x, player.y, player.radius) then hurt(damage, e.level, nil, source) end
        for _, g in ipairs(Golems.list()) do
            if inside(g.x, g.y, g.radius) then Golems.hurt(g, damage) end
        end
        local turret = Cyber.turret()
        if turret and inside(turret.x, turret.y, turret.radius) then Cyber.hurtTurret(turret, damage) end
    end)
    Heroes.use(was)
end

local function sweepStats(e)
    return e.warden.enraged and SAW or ARM
end

local BLOWS = {}

function BLOWS.volley(e)
    local count = e.warden.enraged and RAGE_SEEDS or SEEDS
    local aim = math.atan2(player.y - e.y, player.x - e.x)
    for i = 1, count do shoot(e, aim + (i - (count + 1) / 2) * SEED_STEP) end
end

function BLOWS.spore(e)
    local count = e.warden.enraged and RAGE_SPORES or SPORES
    e.warden.turn = ((e.warden.turn or 0) + 1) % 2      -- every other ring is turned half a step
    for i = 0, count - 1 do shoot(e, (i + e.warden.turn / 2) * 2 * math.pi / count) end
end

function BLOWS.roots(e)
    local function crack(x, y)
        x, y = World.clamp(x, y)
        table.insert(eruptions, { x = x, y = y, time = 0, from = e })
    end
    crack(player.x, player.y)
    local start = math.random() * 2 * math.pi
    for i = 1, (e.warden.enraged and 4 or 2) do
        local a, far = start + i * 2.4, 90 + math.random() * 80
        crack(player.x + math.cos(a) * far, player.y + math.sin(a) * far)
    end
    Sfx.play("rumble")
end

function BLOWS.call(e)
    local alive = 0
    for _, other in ipairs(enemies) do
        if other.fromBoss then alive = alive + 1 end
    end
    local count = math.min(CALL_COUNT, CALL_MAX - alive, room())
    local start = math.random() * 2 * math.pi
    for i = 1, count do
        local a, reach = start + i * (2 * math.pi / count), e.radius + 60
        spawnEnemy("grunt", e.x + math.cos(a) * reach, e.y + math.sin(a) * reach, e.level)
        local grunt = enemies[#enemies]
        grunt.summoned, grunt.fromBoss = true, true
        if Collide.free(grunt.x, grunt.y, grunt.radius * 0.85) then grunt.settledX, grunt.settledY = grunt.x, grunt.y end
        waveSize = waveSize + 1
        table.insert(blasts, { x = grunt.x, y = grunt.y, radius = 30, timer = 0.25, color = { 0.5, 0.75, 0.5 } })
    end
end

function BLOWS.sweep(e)
    local w, stats = e.warden, sweepStats(e)
    local reach = e.radius + stats.reach
    strike(e, e.damage * stats.damage, function(x, y, radius)
        local dx, dy = x - e.x, y - e.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d >= reach + radius then return false end
        if d <= e.radius then return true end
        local off = (math.atan2(dy, dx) - w.angle + math.pi) % (2 * math.pi) - math.pi
        return math.abs(off) <= stats.arc / 2
    end, { kind = e.kind, level = e.level, from = e, x = e.x, y = e.y })
    Effects.shake(w.enraged and 8 or 5)
    Sfx.play("smash", w.enraged and 1.5 or 1.8)
end

local function begin(e, name)
    local w = e.warden
    w.mode, w.attack = "windup", name
    w.time = name == "sweep" and w.enraged and SAW.windup or ATTACKS[name].windup
    w.span = w.time
    w.angle = math.atan2(player.y - e.y, player.x - e.x)     -- where a sweep will go
    w.wait[name] = ATTACKS[name].every
end

-- The next attack, if one is due
local function choose(e)
    local w = e.warden
    if player.smokeTimer > 0 then return end        -- Smoke Bomb: nobody to attack
    local close = (player.x - e.x) ^ 2 + (player.y - e.y) ^ 2 < (e.radius + sweepStats(e).reach * 0.8) ^ 2
    if close and w.wait.sweep <= 0 then return begin(e, "sweep") end
    if w.gap > 0 then return end
    for _, name in ipairs(ORDER) do
        if w.wait[name] <= 0 then return begin(e, name) end
    end
end

--
-- Each fight step
--

local function wake(e)
    e.warden.mode = "waking"
    hush()
    BossEntrance.wake(e.x, e.y)
end

-- The waking is over: the taps start up and the first thing he does is call for help
function Warden.arise()
    for _, e in ipairs(enemies) do
        if e.warden and e.warden.mode == "waking" then
            plantTaps(e)
            Heroes.target(e.x, e.y)
            begin(e, "call")
            e.warden.opening = true     -- the wave waits, so that his own call comes first
        end
    end
    Heroes.use(1)
end

-- The ground shakes with every other step of his walk
local function footfalls(e)
    local w = e.warden
    local moved = w.lastX and math.sqrt((e.x - w.lastX) ^ 2 + (e.y - w.lastY) ^ 2) or 0
    w.lastX, w.lastY = e.x, e.y
    w.moving = moved > 0.05 and moved < 20
    if not w.moving then return end
    local before = math.floor(w.walked / STRIDE)
    w.walked = w.walked + moved
    if math.floor(w.walked / STRIDE) ~= before and World.seen(e.x, e.y) then Effects.shake(STEP_SHAKE) end
end

local function run(e, dt)
    local w = e.warden
    Heroes.target(e.x, e.y)
    if w.mode == "asleep" then
        local line = World.left + (World.right - World.left) * WAKE_AT
        local reached = false
        Heroes.standing(function() reached = reached or player.x >= line end)
        Heroes.target(e.x, e.y)
        if reached then wake(e) end
        return
    end
    if w.mode == "waking" then return end       -- the scene is playing
    footfalls(e)
    tendTaps(e, dt)
    if not w.enraged and e.enemy_hp <= e.maxHp / 2 then
        w.enraged = true
        e.speed = e.speed * RAGE_SPEED
        say("The saw wakes", nil, 2)
        Sfx.play("roar", 1.2)
    end
    if (e.stunTimer or 0) > 0 then          -- a stun breaks the wind-up
        if w.mode ~= "fight" then w.mode = "fight" end
        w.opening = nil
        return
    end

    local step = dt * (e.attackRate or 1) * (w.enraged and RAGE_RATE or 1)
    for name in pairs(w.wait) do w.wait[name] = w.wait[name] - step end
    w.gap = w.gap - step

    if w.mode == "fight" then
        choose(e)
    else
        w.time = w.time - dt * (e.attackRate or 1)
        if w.time > 0 then return end
        if w.mode == "windup" then
            BLOWS[w.attack](e)
            w.opening = nil
            w.mode, w.time = "strike", STRIKE_TIME
        else
            w.mode, w.gap = "fight", GAP
        end
    end
end

-- The roots burst up where the cracks showed, and stay there as thorns
local function erupt(dt)
    for i = #eruptions, 1, -1 do
        local r = eruptions[i]
        r.time = r.time + dt
        if r.time >= ROOT_TIME then
            strike(r.from, r.from.damage * ROOT_DAMAGE, function(x, y, radius)
                return (x - r.x) ^ 2 + (y - r.y) ^ 2 < (ROOT_RADIUS + radius * 0.5) ^ 2
            end, { kind = r.from.kind, level = r.from.level, from = r.from, x = r.x, y = r.y })
            World.map().growThorns(r.x, r.y)
            table.insert(blasts, { x = r.x, y = r.y, radius = ROOT_RADIUS, timer = 0.25, color = { 0.55, 0.42, 0.28 } })
            Effects.shake(3)
            table.remove(eruptions, i)
        end
    end
end

function Warden.update(dt)
    local wardens = {}          -- collected first, since he adds to `enemies`
    for _, e in ipairs(enemies) do
        if e.warden then wardens[#wardens + 1] = e end
        if e.fixed then e.x, e.y, e.knock = e.homeX, e.homeY, nil end     -- nothing moves a tap
    end
    for _, e in ipairs(wardens) do run(e, dt) end
    erupt(dt)
    Heroes.use(1)
    if speech then speech.age = speech.age + dt end
    if message then
        message.age = message.age + dt
        if message.age >= message.time then message = nil end
    end
end

-- Called as he falls: the roots stop, the taps go dark and he has his last words, which
-- hold the end of the round until closed (see Warden.speaking)
function Warden.onDeath(e)
    eruptions = {}
    for _, t in ipairs(e.warden.taps) do t.tap.broken = true end
    message, speech = nil, { age = 0 }
end

-- True from his fall until his last words are closed
function Warden.speaking()
    return speech ~= nil
end

-- A press to go on
function Warden.dismiss()
    if speech and speech.age >= FALL_TIME + READ_TIME then speech = nil end
end

--
-- Drawing (looks only)
--

local CELL_W, CELL_H = 160, 140         -- as tools/warden_sheet.py lays them out
local ORIGIN_X, ORIGIN_Y = 80, 100
local FRAMES = { "asleep", "wake", "idle1", "idle2", "walk1", "walk2", "aim", "throw", "flare", "raise", "wind", "swing" }
-- the frame for each attack's wind-up, then for its blow
local POSES = {
    volley = { "aim", "throw" }, spore = { "flare", "flare" }, roots = { "raise", "throw" },
    call = { "raise", "raise" }, sweep = { "wind", "swing" },
}

local function pictures()
    if sheet then return end
    sheet = love.graphics.newImage("sprites/monsters/hollow_warden.png")
    sheet:setFilter("nearest", "nearest")
    quads = {}
    for i, name in ipairs(FRAMES) do
        quads[name] = love.graphics.newQuad((i - 1) * CELL_W, 0, CELL_W, CELL_H, sheet:getDimensions())
    end
end

local function frameOf(e)
    local w, time = e.warden, love.timer.getTime()
    if w.mode == "asleep" then return "asleep" end
    if w.mode == "waking" then
        local t, stir, speaks, roars = BossEntrance.wakeTime()
        if not t or t < stir then return "asleep" end
        if t < speaks then return "wake" end
        if t < roars then return math.floor(t * 1.6) % 2 == 0 and "idle1" or "idle2" end
        return t < roars + 0.35 and "raise" or "flare"
    end
    if w.mode == "windup" then return POSES[w.attack][1] end
    if w.mode == "strike" then return POSES[w.attack][2] end
    if (e.stunTimer or 0) > 0 then return "wake" end
    if w.moving then
        local step = math.floor(w.walked / (STRIDE / 2)) % 4
        return step == 0 and "walk1" or step == 2 and "walk2" or "idle1"
    end
    return math.floor(time * 1.5) % 2 == 0 and "idle1" or "idle2"
end

-- One frame at (x, y), in the color already set
function Warden.picture(name, x, y, scale)
    pictures()
    love.graphics.draw(sheet, quads[name], math.floor(x + 0.5), math.floor(y + 0.5), 0, scale, scale, ORIGIN_X, ORIGIN_Y)
end

function Warden.draw(e)
    local t, stir, speaks = BossEntrance.wakeTime()
    local shudder = 0
    if e.warden and e.warden.mode == "waking" and t and t > stir and t < speaks then
        shudder = math.sin(t * 60) * 3
    end
    Warden.picture(frameOf(e), e.x + shudder, e.y, 2)
end

local function crackLines(x, y, grown)
    love.graphics.setLineWidth(3)
    for i = 0, 6 do
        local a = i * 2 * math.pi / 7 + x * 0.1
        local mid, far = ROOT_RADIUS * 0.55 * grown, ROOT_RADIUS * grown
        love.graphics.line(x, y, x + math.cos(a + 0.25) * mid, y + math.sin(a + 0.25) * mid,
                           x + math.cos(a) * far, y + math.sin(a) * far)
    end
    love.graphics.setLineWidth(1)
end

-- Warnings painted on the ground
function Warden.drawGround()
    for _, r in ipairs(eruptions) do
        local p = r.time / ROOT_TIME
        love.graphics.setColor(0.75, 0.15, 0.1, 0.12 + 0.2 * p)
        love.graphics.circle("fill", r.x, r.y, ROOT_RADIUS)
        love.graphics.setColor(0.8, 0.15, 0.1, 0.8)
        love.graphics.circle("line", r.x, r.y, ROOT_RADIUS)
        love.graphics.setColor(0.28, 0.2, 0.14, 1)
        crackLines(r.x, r.y, math.min(1, p * 1.6))
    end
    for _, e in ipairs(enemies) do
        local w = e.warden
        if w and w.mode == "windup" and w.attack == "sweep" then
            local stats = sweepStats(e)
            local p = 1 - math.max(0, w.time) / w.span
            local from, to = w.angle - stats.arc / 2, w.angle + stats.arc / 2
            love.graphics.setColor(0.85, 0.15, 0.1, 0.14)
            love.graphics.arc("fill", e.x, e.y, e.radius + stats.reach, from, to)
            love.graphics.setColor(0.85, 0.15, 0.1, 0.3)
            love.graphics.arc("fill", e.x, e.y, (e.radius + stats.reach) * p, from, to)
            love.graphics.setColor(0.85, 0.15, 0.1, 0.9)
            love.graphics.arc("line", e.x, e.y, e.radius + stats.reach, from, to)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- A seed or spore in flight
function Warden.drawShot(shot)
    local r = C.ENEMY_SHOT_RADIUS
    love.graphics.setColor(0.31, 0.26, 0.21, 1)
    love.graphics.circle("fill", shot.x, shot.y, r + 2)
    love.graphics.setColor(0.71, 0.4, 0.25, 1)
    love.graphics.circle("fill", shot.x, shot.y, r)
    love.graphics.setColor(1, 0.7, 0.55, 1)
    love.graphics.circle("fill", shot.x - r * 0.25, shot.y - r * 0.25, r * 0.4)
end

local LAST_WORDS = {
    "\"It is in the crown. It was always in the crown.\"",
    "\"The Oracle under the sands knows how it can be broken.\"",
}

-- His last words, on a panel of their own over the darkened grove
local function drawSpeech()
    local shown = math.min(1, (speech.age - FALL_TIME) * 3)
    if shown <= 0 then return end
    local width, height = 800, 600
    love.graphics.setColor(0, 0, 0, 0.65 * shown)
    love.graphics.rectangle("fill", 0, 0, width, height)
    love.graphics.setColor(0.05, 0.1, 0.08, 0.95 * shown)
    love.graphics.rectangle("fill", 60, 180, width - 120, 230, 10, 10)
    love.graphics.setColor(0.55, 0.85, 0.45, shown)
    love.graphics.rectangle("line", 60, 180, width - 120, 230, 10, 10)
    love.graphics.printf("The Hollow Warden", 80, 200, width - 160, "center")
    love.graphics.setColor(0.92, 0.96, 0.9, shown)
    love.graphics.printf(LAST_WORDS[1], 90, 250, width - 180, "center")
    love.graphics.printf(LAST_WORDS[2], 90, 308, width - 180, "center")
    if speech.age >= FALL_TIME + READ_TIME then
        love.graphics.setColor(1, 0.86, 0.55, 0.7 + 0.3 * math.sin(love.timer.getTime() * 4))
        love.graphics.printf("Click or press Space to continue", 80, 374, width - 160, "center")
    end
end

-- His name as he wakes, the lines said during the fight, and his last words
function Warden.drawTitle()
    if not (message or speech) then return end
    titleFont = titleFont or love.graphics.newFont(22)
    local previous = love.graphics.getFont()
    love.graphics.setFont(titleFont)
    if speech then
        drawSpeech()
        love.graphics.setFont(previous)
        love.graphics.setColor(1, 1, 1, 1)
        return
    end
    local fade = math.min(1, message.age * 4, (message.time - message.age) * 2)
    local function line(text, y, r, g, b)
        love.graphics.setColor(0, 0, 0, 0.85 * fade)
        love.graphics.printf(text, 2, y + 2, screenWidth, "center")
        love.graphics.setColor(r, g, b, fade)
        love.graphics.printf(text, 0, y, screenWidth, "center")
    end
    line(message.text, 112, 1, 0.86, 0.55)
    if message.under then line(message.under, 142, 0.9, 0.95, 0.92) end
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

return Warden
