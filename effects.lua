-- What an enemy looks like when it is hit, the sparks knocked out of it, the shaking of
-- the screen, the burst it leaves when it dies, and the whoosh of a hero's dash. Looks only.

local C = require 'constants'
local World = require 'world'
local Options = require 'options'

local Effects = {}

local bursts = {}       -- one per enemy that has just died
local random = love.math.newRandomGenerator(3)     -- leaves math.random alone

local PARTICLES = 14

local sparks = {}               -- knocked out of whatever was just hit
local shake, clock = 0, 0
local armed, quiet, firedAt = true, 0, nil     -- see Effects.hitShake
local smoke = {}                -- clouds rolling out from a heavy blow
local corpses = {}              -- the dead, still flying back, falling and lying
local FLY_TIME, LIE_TIME = 0.34, 0.2
local FLY_FAR = 170             -- pixels a grunt is thrown; bigger monsters less
local FLY_HIGH = 36             -- how high it leaves the ground
local SPARKS = 10               -- from a grunt; more from bigger monsters and criticals
local SPARK_TIME = 0.4
local SPARK_GAP = 0.08          -- the least time between two bursts from one monster
local SPARK_CONE = math.rad(35) -- either side of the way the blow was going
-- Screen shake: a smooth sway (two noise curves) rather than a buzz, easing out as it
-- fades. Off altogether when the player turns it off (see options.lua).
local SHAKE_FADE = 7            -- share of the shake lost a second, so it eases out
local SHAKE_SWAY = 11           -- how fast it sways, in noise steps a second
local SHAKE_REACH = 1.6         -- noise sits near its middle, so this brings it out to full strength
-- kept low, so that spamming hits doesn't disorient: every shake is turned down to this
-- share of what is asked for, and never past the most
local SHAKE_SCALE, SHAKE_MOST = 0.25, 2.5
local SHAKE_REST = 5            -- seconds without a left click before a hit can shake again
-- A dash's whoosh: tapered streaks of air from where it set off to the hero, which then
-- chase after them and are gone. Wisps of air peel off both sides along the way.
local dashes = setmetatable({}, { __mode = "k" })   -- hero -> the whoosh of its last dash
local WHOOSH_TIME = 0.16        -- seconds it takes to catch up and fade once the dash ends
local WHOOSH_SEGMENTS = 12
local WISP_SIDE = 10            -- pixels from the hero's middle that wisps peel off
local WISP_EVERY = 3            -- a pair of wisps every this many steps of a dash
local WISP_ALPHA = 0.34         -- how solid they are at most
-- Each streak: how far to the side, half its width at the front, how far back it starts
-- (a share of the way) and how solid it is
local STREAKS = { { 0, 11, 0, 0.85 }, { -15, 4, 0.2, 0.7 }, { 14, 4, 0.35, 0.7 } }

function Effects.reset()
    bursts, sparks, shake = {}, {}, 0
    armed, quiet, firedAt = true, 0, nil
    smoke, corpses = {}, {}
    dashes = setmetatable({}, { __mode = "k" })
end

local function between(a, b) return a + (b - a) * random:random() end

local function puff(x, y, vx, vy, from, to, life, wait)
    local shade = between(0.55, 0.85)
    table.insert(smoke, { x = x, y = y, vx = vx, vy = vy, from = from, to = to, life = life,
                          age = -(wait or 0), shade = shade })
end

-- A heavy blow bursting out of the far side of a monster at (x, y), going `way`
function Effects.blast(x, y, radius, way)
    local size = math.min(2, radius / C.ENEMY_TYPES.grunt.radius)
    local fx, fy = x + math.cos(way) * radius, y + math.sin(way) * radius
    for i = 1, math.floor(11 * size) do         -- a fan of hot shards
        local angle = way + between(-0.75, 0.75)
        local speed = between(300, 800)
        table.insert(sparks, {
            x = fx, y = fy, vx = math.cos(angle) * speed, vy = math.sin(angle) * speed,
            size = random:random() < 0.3 and 8 or random:random() < 0.5 and 6 or 4, age = -between(0, 0.04),
            color = i % 3 == 0 and { 1, 1, 1 } or i % 3 == 1 and { 1, 0.75, 0.15 } or { 0.95, 0.2, 0.1 },
        })
    end
    for i = 1, math.floor(4 * size) do          -- smoke rolling out along the blow
        local angle = way + between(-0.6, 0.6)
        local speed = between(40, 260)
        puff(fx + between(-8, 8), fy + between(-8, 8), math.cos(angle) * speed, math.sin(angle) * speed,
             between(4, 7), between(12, 23) * size, between(0.5, 0.9), i * 0.012)
    end
end

-- Sparks flying out of the far side of `e` from a blow that came from (x, y)
function Effects.spray(e, x, y, crit)
    if clock - (e.sprayed or -1) < SPARK_GAP then return end
    e.sprayed = clock
    local dx, dy = e.x - x, e.y - y
    local way = (dx == 0 and dy == 0) and random:random() * 2 * math.pi or math.atan2(dy, dx)
    local size = math.min(2, e.radius / C.ENEMY_TYPES.grunt.radius)
    for i = 1, math.floor(SPARKS * size * (crit and 1.6 or 1)) do
        local angle = way + (random:random() * 2 - 1) * SPARK_CONE
        local speed = 450 + 450 * random:random()     -- outrunning a monster sliding back
        table.insert(sparks, {
            x = e.x + math.cos(way) * e.radius, y = e.y + math.sin(way) * e.radius,
            vx = math.cos(angle) * speed, vy = math.sin(angle) * speed,
            size = random:random() < 0.35 and 6 or 4, age = 0,
            color = i % 3 == 0 and { 1, 1, 1 } or i % 3 == 1 and { 1, 0.8, 0.2 } or { 0.95, 0.2, 0.15 },
        })
    end
end

-- Shakes the screen by up to `strength` pixels; the strongest going wins
function Effects.shake(strength)
    shake = math.max(shake, strength)
end

-- A hero's blow landing: only the first of a run of them shakes. The next may once the
-- left button has been left alone for SHAKE_REST seconds. Looks only.
function Effects.hitShake(strength)
    if armed then armed, quiet, firedAt = false, 0, clock end
    if firedAt == clock then Effects.shake(strength) end    -- the same blow's other shakes
end

function Effects.shaking()
    return shake > 0
end

function Effects.offset()
    if shake <= 0 or not Options.shake then return 0, 0 end
    return Effects.sway(clock, shake)
end

-- A smooth shake of up to `strength` pixels at time `t`, for any shake in the game (Final
-- Smash and the boss's entrance use it too). Nothing when the player has turned shake off.
function Effects.sway(t, strength)
    if strength <= 0 or not Options.shake then return 0, 0 end
    strength = math.min(strength * SHAKE_SCALE, SHAKE_MOST)
    local x = (love.math.noise(t * SHAKE_SWAY, 0.5) - 0.5) * 2 * SHAKE_REACH
    local y = (love.math.noise(t * SHAKE_SWAY, 7.5) - 0.5) * 2 * SHAKE_REACH
    return x * strength, y * strength
end

-- `hero` is setting off the way (dx, dy), a unit vector
function Effects.dashStart(hero, dx, dy)
    local wisps = dashes[hero] and dashes[hero].wisps or {}   -- the last one's may still be going
    dashes[hero] = { x = hero.x, y = hero.y, toX = hero.x, toY = hero.y, dx = dx, dy = dy, age = 0,
                     wisps = wisps }
end

-- Call after each step of a dash
function Effects.dashTrail(hero)
    local dash = dashes[hero]
    if not dash then return end
    dash.toX, dash.toY, dash.age = hero.x, hero.y, 0
    dash.steps = (dash.steps or 0) + 1
    if dash.steps % WISP_EVERY ~= 2 then return end
    local sx, sy = -dash.dy, dash.dx
    for side = -1, 1, 2 do          -- one off each side, thrown out and a little back
        local along = between(0, 20)
        local out, back = between(90, 230), between(40, 120)
        table.insert(dash.wisps, {
            x = hero.x - dash.dx * along + sx * side * WISP_SIDE,
            y = hero.y - dash.dy * along + sy * side * WISP_SIDE,
            vx = sx * side * out - dash.dx * back, vy = sy * side * out - dash.dy * back,
            dx = dash.dx, dy = dash.dy,
            length = between(14, 24), size = between(2, 3.5), age = 0, life = between(0.18, 0.32),
        })
    end
end

-- Whether a death is still playing out
function Effects.busy()
    return #bursts > 0 or #corpses > 0
end

-- A death in full: knocked far back from a blow that came from (x, y), falling flat,
-- and then bursting. `draw(e, flash)` draws the monster where it died; the monster
-- itself is left as it was.
function Effects.corpse(e, x, y, draw)
    local dx, dy = e.x - x, e.y - y
    local way = (dx == 0 and dy == 0) and random:random() * 2 * math.pi or math.atan2(dy, dx)
    local far = FLY_FAR / math.max(1, e.radius / C.ENEMY_TYPES.grunt.radius)
    local tx, ty = e.x + math.cos(way) * far, e.y + math.sin(way) * far
    -- one that died on screen bursts on screen
    local w, h = World.width, World.height
    if e.x > 0 and e.x < w and e.y > 0 and e.y < h then
        tx = math.max(e.radius, math.min(w - e.radius, tx))
        ty = math.max(e.radius, math.min(h - e.radius, ty))
    end
    table.insert(corpses, { e = e, draw = draw, dx = tx - e.x, dy = ty - e.y, age = 0,
                            turn = math.cos(way) >= 0 and 1 or -1 })
end

-- How far a corpse has got from where it died, how high it is and how far over
local function pose(c)
    local p = math.min(1, c.age / FLY_TIME)
    local along = 1 - (1 - p) ^ 2
    return c.dx * along, c.dy * along, math.sin(p * math.pi) * FLY_HIGH, c.turn * math.pi / 2 * p ^ 1.5
end

local function drawCorpse(c)
    local e = c.e
    local ox, oy, high, angle = pose(c)
    local feet = e.y + e.radius * 0.7
    love.graphics.setColor(0, 0, 0, 0.25)
    love.graphics.ellipse("fill", e.x + ox, feet + oy, e.radius, e.radius * 0.35)
    love.graphics.push()
    love.graphics.translate(e.x + ox, feet + oy - high)
    love.graphics.rotate(angle)
    love.graphics.translate(-e.x, -feet)
    -- white from the blow, then blinking as it lies about to go
    local flash = math.max(0, 1 - c.age / FLY_TIME)
    if c.age > FLY_TIME and (c.age - FLY_TIME) % 0.09 < 0.045 then flash = 1 end
    c.draw(e, flash)
    love.graphics.pop()
    love.graphics.setColor(1, 1, 1, 1)
end

function Effects.death(e)
    local size = e.radius / C.ENEMY_TYPES.grunt.radius
    local burst = {
        x = e.x, y = e.y, radius = e.radius, size = size, age = 0,
        color = C.ENEMY_TYPES[e.kind].tint,
        particles = {},
    }
    for i = 1, math.floor(PARTICLES * math.min(3, size)) do
        burst.particles[i] = {
            angle = random:random() * 2 * math.pi,
            reach = e.radius * (1.2 + 2 * random:random()),
            size = 3 + 4 * random:random() * math.min(2, size),
            hot = i % 2 == 0,       -- every other one is a red spark
        }
    end
    table.insert(bursts, burst)
end

function Effects.update(dt)
    clock = clock + dt
    if love.mouse and love.mouse.isDown(1) then quiet = 0 else quiet = quiet + dt end
    if quiet >= SHAKE_REST then armed = true end
    shake = shake * math.exp(-SHAKE_FADE * dt)
    if shake < 0.1 then shake = 0 end
    for hero, dash in pairs(dashes) do      -- looks only, so the order doesn't matter
        dash.age = dash.age + dt
        for i = #dash.wisps, 1, -1 do
            local w = dash.wisps[i]
            w.age = w.age + dt
            w.x, w.y = w.x + w.vx * dt, w.y + w.vy * dt
            w.vx, w.vy = w.vx * math.max(0, 1 - 7 * dt), w.vy * math.max(0, 1 - 7 * dt)
            if w.age >= w.life then table.remove(dash.wisps, i) end
        end
        if dash.age >= WHOOSH_TIME and #dash.wisps == 0 then dashes[hero] = nil end
    end
    for i = #smoke, 1, -1 do
        local p = smoke[i]
        p.age = p.age + dt
        if p.age > 0 then
            p.x, p.y = p.x + p.vx * dt, p.y + (p.vy - 18) * dt      -- drifting up as it slows
            p.vx, p.vy = p.vx * math.max(0, 1 - 4 * dt), p.vy * math.max(0, 1 - 4 * dt)
            if p.age >= p.life then table.remove(smoke, i) end
        end
    end
    for i = #sparks, 1, -1 do
        local s = sparks[i]
        s.age = s.age + dt
        s.x, s.y = s.x + s.vx * dt, s.y + s.vy * dt
        s.vx, s.vy = s.vx * math.max(0, 1 - 7 * dt), s.vy * math.max(0, 1 - 7 * dt)
        if s.age >= SPARK_TIME then table.remove(sparks, i) end
    end
    -- oldest first, so they burst in the order they died
    local i = 1
    while corpses[i] do
        local c = corpses[i]
        c.age = c.age + dt
        if c.age >= FLY_TIME + LIE_TIME then
            table.remove(corpses, i)
            local ox, oy = pose(c)
            Effects.death({ x = c.e.x + ox, y = c.e.y + oy, radius = c.e.radius, kind = c.e.kind })
        else
            i = i + 1
        end
    end
    for i = #bursts, 1, -1 do
        bursts[i].age = bursts[i].age + dt
        if bursts[i].age >= C.DEATH_EFFECT_TIME then table.remove(bursts, i) end
    end
end

-- Paints every visible pixel in one color, whatever colors the drawing itself asks for
local SILHOUETTE = [[
    extern vec4 wash;
    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        return vec4(wash.rgb, wash.a * color.a * step(0.5, Texel(tex, uv).a));
    }
]]
local WHITE_UNTIL = 0.6         -- of the flash left: white above this, red below
local silhouette

-- Flashes the whole body of an enemy that was just hit: white at once, then fading
-- through red as `strength` runs from 1 down to 0. `drawBody` draws the enemy again;
-- call after the first time.
function Effects.drawHitPulse(strength, drawBody)
    if strength <= 0 then return end
    silhouette = silhouette or love.graphics.newShader(SILHOUETTE)
    if strength > WHITE_UNTIL then
        silhouette:send("wash", { 1, 1, 1, 0.95 })
    else
        silhouette:send("wash", { 1, 0.08, 0.08, 0.55 * strength / WHITE_UNTIL })
    end
    love.graphics.setShader(silhouette)
    love.graphics.setColor(1, 1, 1, 1)
    drawBody()
    love.graphics.setShader()
end

-- A round cloud in blocks of 4 pixels, like the rest of the art
local function cloud(x, y, r)
    for row = math.floor((y - r) / 4) * 4, y + r, 4 do
        local dy = row + 2 - y
        if math.abs(dy) <= r then
            local half = math.sqrt(r * r - dy * dy)
            local left = math.floor((x - half + 2) / 4) * 4
            love.graphics.rectangle("fill", left, row, math.floor((x + half + 2) / 4) * 4 - left, 4)
        end
    end
end

-- One streak from (x1, y1) to (x2, y2): a point at the back, swelling to `half` wide
-- near the front, and clear at the back
local function streak(x1, y1, x2, y2, half, r, g, b, alpha)
    local length = math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
    if length < 2 then return end
    local sx, sy = -(y2 - y1) / length, (x2 - x1) / length       -- across it
    local points = {}
    for i = 0, WHOOSH_SEGMENTS do
        local t = i / WHOOSH_SEGMENTS
        local w = half * math.sin(t * math.pi * 0.62) ^ 1.3      -- widest toward the front
        local x, y = x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
        points[#points + 1] = { x + sx * w, y + sy * w, 0, 0, r, g, b, alpha * t }
        points[#points + 1] = { x - sx * w, y - sy * w, 0, 0, r, g, b, alpha * t }
    end
    local mesh = love.graphics.newMesh(points, "strip", "stream")
    love.graphics.draw(mesh)
    mesh:release()
end

-- A soft curl of air: clear and thin where it came from, sweeping out the way it drifts
local function drawWisp(w, alpha)
    local speed = math.max(0.001, math.sqrt(w.vx^2 + w.vy^2))
    local x1, y1 = w.x - w.vx / speed * w.length, w.y - w.vy / speed * w.length
    -- the middle bows toward the way of the dash, so the end trails back
    local cx = (x1 + w.x) / 2 + w.dx * w.length * 0.4
    local cy = (y1 + w.y) / 2 + w.dy * w.length * 0.4
    local fade = (1 - w.age / w.life) * alpha
    local points = {}
    for i = 0, 8 do
        local t = i / 8
        local a, b, c = (1 - t)^2, 2 * t * (1 - t), t^2
        local x, y = a * x1 + b * cx + c * w.x, a * y1 + b * cy + c * w.y
        local tx = (1 - t) * (cx - x1) + t * (w.x - cx)
        local ty = (1 - t) * (cy - y1) + t * (w.y - cy)
        local length = math.max(0.001, math.sqrt(tx^2 + ty^2))
        local half = w.size * math.sin(math.pi * (0.1 + 0.85 * t))
        local nx, ny = -ty / length * half, tx / length * half
        local solid = WISP_ALPHA * fade * math.sin(math.pi * (0.1 + 0.75 * t))
        points[#points + 1] = { x + nx, y + ny, 0, 0, 0.86, 0.93, 1, solid }
        points[#points + 1] = { x - nx, y - ny, 0, 0, 1, 1, 1, solid }
    end
    local mesh = love.graphics.newMesh(points, "strip", "stream")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(mesh)
    mesh:release()
end

-- Under `hero`: the whoosh and wisps of its dash. `alpha` fades them for a hidden hero.
function Effects.drawDash(hero, alpha)
    local dash = dashes[hero]
    if not dash then return end
    local caught = math.min(1, dash.age / WHOOSH_TIME)
    local fade = (1 - caught) * (alpha or 1)
    -- the back end chases the front once the dash is over
    local x, y = dash.x + (dash.toX - dash.x) * caught, dash.y + (dash.toY - dash.y) * caught
    local sx, sy = -dash.dy, dash.dx
    love.graphics.setColor(1, 1, 1, 1)
    for _, s in ipairs(STREAKS) do
        local side, half, back, solid = s[1], s[2], s[3], s[4]
        local x1, y1 = x + (dash.toX - x) * back + sx * side, y + (dash.toY - y) * back + sy * side
        local x2, y2 = dash.toX + sx * side, dash.toY + sy * side
        streak(x1, y1, x2, y2, half + 2.5, 0.35, 0.55, 0.75, solid * 0.6 * fade)  -- an edge, to show on pale ground
        streak(x1, y1, x2, y2, half, 1, 1, 1, solid * fade)
    end
    for _, w in ipairs(dash.wisps) do drawWisp(w, alpha or 1) end
    love.graphics.setColor(1, 1, 1, 1)
end

function Effects.draw()
    for _, c in ipairs(corpses) do drawCorpse(c) end
    for _, p in ipairs(smoke) do
        if p.age > 0 then
            local t = p.age / p.life
            local r = p.from + (p.to - p.from) * (1 - (1 - t) ^ 2)
            local fade = (1 - t) ^ 1.3
            love.graphics.setColor(p.shade * 0.55, p.shade * 0.5, p.shade * 0.47, 0.55 * fade)
            cloud(p.x, p.y + 3, r)
            love.graphics.setColor(p.shade, p.shade * 0.96, p.shade * 0.9, 0.6 * fade)
            cloud(p.x - 2, p.y - 2, r * 0.8)
        end
    end
    for _, spark in ipairs(sparks) do
        local c, fade = spark.color, 1 - (spark.age / SPARK_TIME) ^ 2
        if spark.age < 0 then fade = 0 end
        love.graphics.setColor(0.1, 0.05, 0.08, fade)         -- a rim, to show on pale ground
        love.graphics.rectangle("fill", spark.x - spark.size / 2 - 1, spark.y - spark.size / 2 - 1, spark.size + 2, spark.size + 2)
        love.graphics.setColor(c[1], c[2], c[3], fade)
        love.graphics.rectangle("fill", spark.x - spark.size / 2, spark.y - spark.size / 2, spark.size, spark.size)
    end
    for _, burst in ipairs(bursts) do
        local p = burst.age / C.DEATH_EFFECT_TIME
        local out = 1 - (1 - p) ^ 2         -- fast at first, then slowing
        local fade = 1 - p

        -- bright flash that is gone in the first third
        if p < 0.33 then
            love.graphics.setColor(1, 0.9, 0.8, 0.9 * (1 - p / 0.33))
            love.graphics.circle("fill", burst.x, burst.y, burst.radius * (1 + p))
        end

        love.graphics.setColor(1, 0.15, 0.1, fade)
        love.graphics.setLineWidth(1 + 4 * fade)
        love.graphics.circle("line", burst.x, burst.y, burst.radius * (0.8 + 2 * out))
        love.graphics.setLineWidth(1)

        for _, bit in ipairs(burst.particles) do
            if bit.hot then
                love.graphics.setColor(1, 0.25, 0.1, fade)
            else
                love.graphics.setColor(burst.color[1], burst.color[2], burst.color[3], fade)
            end
            local x = burst.x + math.cos(bit.angle) * bit.reach * out
            local y = burst.y + math.sin(bit.angle) * bit.reach * out
            love.graphics.rectangle("fill", x - bit.size / 2, y - bit.size / 2, bit.size, bit.size)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Effects
