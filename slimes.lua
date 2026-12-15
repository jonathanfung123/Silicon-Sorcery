-- The forest's monsters are slimes: small ones (the grunts), spitters (the shooters) and
-- king slimes (the tanks). They behave exactly as those do; this only changes how they
-- look, and gives them something to drop: slime, which the Wizard spends on its spells
-- (see spellbook.lua).
-- Uses the globals `player` and `round` from main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local Levels = require 'levels'
local Effects = require 'effects'

local Slimes = {}

local DESIGNS = {           -- by the kind of monster they stand in for
    grunt = "slime_small", shooter = "slime_spitter", tank = "slime_king",
}
local DROPS = {             -- chance, then the most it drops (at least 1)
    grunt = { 0.55, 1 }, shooter = { 0.8, 2 }, tank = { 1, 7 },
}
local SIZE = { grunt = 0.575 }    -- how big a kind is next to the robot it replaces (body and hitbox)
local images = {}
local glob
local globs = {}            -- bits flying to the player; only the look, the slime is already counted

function Slimes.load()
    for _, name in pairs(DESIGNS) do
        images[name] = love.graphics.newImage("sprites/monsters/" .. name .. ".png")
        images[name]:setFilter("nearest", "nearest")
    end
    glob = love.graphics.newImage("sprites/slime_glob.png")
    glob:setFilter("nearest", "nearest")
end

function Slimes.reset()
    globs = {}
end

-- Whether this monster is one of the forest's slimes
function Slimes.is(e)
    return DESIGNS[e.kind] ~= nil and Levels.act(round) == 1
end

-- A slime gets about by hopping: it crouches, leaps toward you, and squashes flat when it
-- lands. Each kind's hop is { crouch, air, land } in seconds. It only moves while it is in
-- the air, fast enough that it covers as much ground as it would walking.
local HOPS = {
    grunt = { 0.2, 0.38, 0.32 }, shooter = { 0.22, 0.4, 0.34 }, tank = { 0.45, 0.6, 0.7 },
}
local PACE = 0.5            -- how fast they get about next to the robots, which halves each hop's distance too
local LEAP = 1.4            -- how high a hop goes, in radii

local function cycle(hop)
    return hop[1] + hop[2] + hop[3]
end

-- Run each step for a slime: moves its hop on, and says how fast it may move this step as a
-- multiple of its speed (nothing while crouching or landing, more than its speed in the air)
function Slimes.hopSpeed(e, dt)
    local hop = HOPS[e.kind]
    local live = not e.asleep and (e.stunTimer or 0) <= 0 and not e.knock and (e.trapTimer or 0) <= 0
    e.hopLive = live
    local dx, dy = player.x - e.x, player.y - e.y         -- which way it leans as it leaps
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 1 then e.faceX = dx / d end
    e.hopT = e.hopT or ((e.x * 7 + e.y * 3) % cycle(hop))       -- so they don't all hop together
    if not live then return 1 end
    e.hopT = (e.hopT + dt) % cycle(hop)
    local t = e.hopT - hop[1]
    if t < 0 or t >= hop[2] then return 0 end
    return PACE * math.pi / 2 * cycle(hop) / hop[2] * math.sin(math.pi * t / hop[2])
end

-- How the slime is shaped and how high it is: stretch (height), squash (width), lift, and
-- how far its top leans (a shear). It is jelly, so it winds up, overshoots and wobbles.
local function pose(e)
    local hop = HOPS[e.kind]
    if not e.hopLive or not e.hopT then return 1, 1, 0, 0 end
    local lean = e.faceX or 0
    local t = e.hopT
    if t < hop[1] then                              -- crouching: pressing down to spring, bulging wide
        local p = t / hop[1]
        local sy = 1 - 0.34 * p * p
        return sy, (1 / math.sqrt(sy)) * (1 + 0.1 * p), 0, lean * 0.12 * p
    end
    t = t - hop[1]
    if t < hop[2] then                              -- in the air: stretched by the leap, rippling as it goes
        local u = t / hop[2]
        local sy = 1 + 0.3 * (1 - u) ^ 2 + 0.1 * u ^ 2 + 0.06 * math.sin(u * math.pi * 4) * (1 - u)
        return sy, 1 / math.sqrt(sy), math.sin(math.pi * u) * LEAP * e.radius, lean * 0.3 * (1 - u * 0.6)
    end
    local q = (t - hop[2]) / hop[3]                 -- landing: flattened, then wobbling back
    local fade = (1 - q) ^ 1.3
    local sy = 1 - 0.42 * (1 - q) ^ 2 + 0.13 * math.sin(q * math.pi * 3.5) * fade
    return sy, (1 / math.sqrt(sy)) * (1 + 0.06 * fade), 0, lean * 0.1 * fade * math.sin(q * math.pi * 3)
end

-- Called as a slime spawns: the small ones are half the size of the grunts they replace
function Slimes.shape(e)
    if Slimes.is(e) and SIZE[e.kind] then e.radius = e.radius * SIZE[e.kind] end
end

-- Draws the monster hopping along. `flash` draws it again for a flash after a blow (see
-- Effects.drawHitPulse).
function Slimes.draw(e, r, g, b, flash)
    local image = images[DESIGNS[e.kind]]
    local w, h = image:getDimensions()
    local scale = e.radius * 2 * 1.45 / w
    local stretch, squash, lift, lean = pose(e)
    local feet = e.y + e.radius * 0.85
    local air = math.min(1, lift / (LEAP * e.radius))

    -- the shadow stays on the ground as the slime leaves it, and shrinks and fades as it rises
    love.graphics.setColor(0.1, 0.1, 0.12, 0.7 - 0.35 * air)
    love.graphics.ellipse("fill", e.x, feet - scale * 0.6, w / 2 * scale * (0.95 - 0.3 * air) * math.min(1.2, squash),
        scale * 2.6)
    local function body()
        love.graphics.draw(image, e.x, feet - lift, 0, scale * squash, scale * stretch, w / 2, h - 1, -lean)
    end
    love.graphics.setColor(r, g, b, 1)
    body()
    Effects.drawHitPulse(flash, body)
end

-- Slime from a slain slime; none from the extras a king calls up
function Slimes.roll(e)
    local drop = DROPS[e.kind]
    if not drop or e.summoned or not Slimes.is(e) then return 0 end
    if math.random() >= drop[1] then return 0 end
    return e.kind == "tank" and math.random(4, drop[2]) or math.random(1, drop[2])
end

-- Adds the slime for everyone and sends a few globs from (x, y) to the player
function Slimes.drop(x, y, amount)
    if amount <= 0 then return end
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        hero.slime = (hero.slime or 0) + amount
    end
    for i = 1, math.min(8, amount) do
        local a = math.random() * 2 * math.pi
        table.insert(globs, { x = x, y = y, vx = math.cos(a) * 110, vy = math.sin(a) * 110 - 70, t = -i * 0.05 })
    end
end

function Slimes.update(dt)
    for i = #globs, 1, -1 do
        local c = globs[i]
        c.t = c.t + dt
        if c.t > 0 then
            local dx, dy = player.x - c.x, player.y - c.y
            local d = math.sqrt(dx * dx + dy * dy)
            local pull = 900 * math.min(1, c.t * 3)
            c.vx = (c.vx + dx / math.max(1, d) * pull * dt) * (1 - 2 * dt)
            c.vy = (c.vy + dy / math.max(1, d) * pull * dt) * (1 - 2 * dt)
            c.x, c.y = c.x + c.vx * dt, c.y + c.vy * dt
            if d < 14 or c.t > 1.5 then table.remove(globs, i) end
        end
    end
end

-- A glob of slime about `size` pixels across; also the HUD's and spellbook's icon
function Slimes.drawGlob(x, y, size, angle)
    local w, h = glob:getDimensions()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(glob, x, y, angle or 0, size / w, size / w, w / 2, h / 2)
end

function Slimes.drawGlobs()
    for _, c in ipairs(globs) do
        if c.t > 0 then Slimes.drawGlob(c.x, c.y, 14, c.t * 4) end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Slimes
