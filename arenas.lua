-- The arenas: a map for each monster level and a final steel one, with the hazards
-- on them. Hazards only affect the player, and a dash crosses them safely.
-- The first map is a walled forest bigger than the screen (see forest.lua and world.lua);
-- the others are one screen each, painted here, once, into a canvas.

local Levels = require 'levels'
local World = require 'world'
local Forest = require 'forest'
local Sanctum = require 'sanctum'
local Depth = require 'depth'

local Arenas = {}

Arenas.FINAL_ROUND = 27             -- the steel arena from this round on
Arenas.SANCTUM_ROUND = 11           -- the desert's last round: the Storm Twins (see twins.lua)
local STEEL, SANCTUM = 6, 7         -- their places in the themes below
Arenas.GRACE_TIME = 1.5             -- hazards do nothing this long into a round
Arenas.APPLY_EVERY = 1              -- seconds between effects while standing in one
Arenas.QUICKSAND_MULT = 0.5
Arenas.HOLE_TIME = 10              -- seconds a worm hole lasts
Arenas.ICE_GRIP = 2                 -- how fast you change speed on ice; lower slides more
Arenas.PLATE_OFF, Arenas.PLATE_WARN, Arenas.PLATE_LIVE = 4, 1, 1.5

local FEET = 10                     -- hazards are judged this far below the player's center
local PX = 4                        -- size of one art pixel
local WIDTH, HEIGHT = 800, 600

-- The monster level whose effect a hazard leaves behind
local EFFECT_LEVEL = { shock = 2, poison = 3, burn = 4 }

-- Pools are ellipses { x, y, rx, ry }; plates are rectangles { x, y, w, h }.
-- All keep clear of the middle of the screen and the text in the corners.
local function pool(x, y, rx, ry) return { x = x, y = y, rx = rx, ry = ry } end
local function plate(x, y) return { x = x, y = y, w = 96, h = 96 } end

Arenas.themes = {
    { name = "Forest", hazards = {}, dark = true, source = Forest },
    { name = "Desert",
      warning = "Don't step in the quicksand - it halves your speed. Beware sand worms and mummies!",
      hazard = "quicksand",
      hazards = { pool(190, 420, 76, 48), pool(610, 170, 68, 44), pool(640, 440, 56, 40) } },
    { name = "Wasteland",
      warning = "Don't step in the green pools - they'll poison you.",
      hazard = "poison", dark = true,
      hazards = { pool(170, 400, 64, 44), pool(590, 150, 56, 40), pool(660, 410, 72, 48), pool(330, 120, 44, 32) } },
    { name = "Volcano",
      warning = "Don't step in the lava - it'll set you burning.",
      hazard = "burn", dark = true,
      hazards = { pool(150, 430, 72, 48), pool(630, 160, 80, 44), pool(560, 470, 60, 36), pool(300, 130, 48, 32) } },
    { name = "Ice Land",
      warning = "Watch your step on the ice - it'll send you sliding.",
      hazard = "ice",
      hazards = { pool(200, 400, 120, 76), pool(600, 180, 112, 68), pool(620, 450, 88, 52) } },
    { name = "Steel Arena",
      warning = "Don't stand on a flashing plate - it'll shock you and halve your damage.",
      hazard = "shock", dark = true,
      hazards = { plate(132, 236), plate(572, 236), plate(352, 88), plate(352, 412) } },
    { name = "Twin Sanctum", source = Sanctum, dark = true,
      warning = "Quicksand swallows you - don't linger in it. The sand can't come up through stone.",
      hazard = "quicksand", hazards = Sanctum.pools },
}

function Arenas.forRound(round)
    if round >= Arenas.FINAL_ROUND then return STEEL end
    if round == Arenas.SANCTUM_ROUND then return SANCTUM end
    return Levels.newest(round)
end

--
-- Hazards
--

local theme = Arenas.themes[1]
local clock = 0                     -- seconds into the round
local cooldown = 0                  -- until a hazard can apply its effect again
local slideX, slideY = 0, 0         -- walking speed carried over on ice
local holes = {}                    -- left by sand worms; they slow like quicksand

-- Call as each round starts
function Arenas.reset(round)
    theme = Arenas.themes[Arenas.forRound(round)]
    World.load(theme.source, round)     -- walls, vines and gates are fresh each round
    clock, cooldown = 0, 0
    slideX, slideY = 0, 0
    holes = {}
end

function Arenas.addHole(x, y)
    table.insert(holes, { x = x, y = y + 8, rx = 30, ry = 20, life = Arenas.HOLE_TIME })
end

-- "off", "warn" or "live"
function Arenas.plateState()
    local t = clock % (Arenas.PLATE_OFF + Arenas.PLATE_WARN + Arenas.PLATE_LIVE)
    if t < Arenas.PLATE_OFF then return "off" end
    return t < Arenas.PLATE_OFF + Arenas.PLATE_WARN and "warn" or "live"
end

local function inside(h, x, y)
    if h.rx then return ((x - h.x) / h.rx) ^ 2 + ((y - h.y) / h.ry) ^ 2 <= 1 end
    return x >= h.x and x <= h.x + h.w and y >= h.y and y <= h.y + h.h
end

-- The kind of hazard acting on the player right now, or nil
function Arenas.hazardAt(player)
    if player.dashing then return nil end
    for _, h in ipairs(holes) do
        if inside(h, player.x, player.y + FEET) then return "quicksand" end
    end
    if clock < Arenas.GRACE_TIME then return nil end
    for _, h in ipairs(theme.hazards) do
        if inside(h, player.x, player.y + FEET) then return theme.hazard end
    end
end

-- Once a step: the map's own clock and the holes worms leave
function Arenas.tick(dt)
    clock = clock + dt
    for i = #holes, 1, -1 do
        holes[i].life = holes[i].life - dt
        if holes[i].life <= 0 then table.remove(holes, i) end
    end
end

-- Once a step for each hero: what the ground does to them
function Arenas.update(dt, player)
    cooldown = math.max(0, cooldown - dt)
    local kind = Arenas.hazardAt(player)
    local level = EFFECT_LEVEL[kind]
    if kind == "shock" and Arenas.plateState() ~= "live" then level = nil end
    if level and cooldown <= 0 then
        Levels.apply(player.status, level)
        cooldown = Arenas.APPLY_EVERY
    end
end

-- The velocity to walk at: moveX, moveY is the direction held and speed the player's
-- move speed after monster effects (0 while frozen)
function Arenas.velocity(player, moveX, moveY, speed, dt)
    local kind = Arenas.hazardAt(player)
    if kind == "quicksand" then speed = speed * Arenas.QUICKSAND_MULT end
    local x, y = moveX * speed, moveY * speed
    if kind == "ice" and speed > 0 then
        local blend = math.min(1, Arenas.ICE_GRIP * dt)
        x, y = slideX + (x - slideX) * blend, slideY + (y - slideY) * blend
    end
    slideX, slideY = x, y
    return x, y
end

--
-- Painting. Everything is built from PX-sized blocks, like the first map's tiles.
--

local function rgb(hex, alpha)
    return math.floor(hex / 65536) / 255, math.floor(hex / 256) % 256 / 255, hex % 256 / 255, alpha or 1
end

local function snap(v) return math.floor(v / PX) * PX end

local function block(x, y, w, h, color, alpha)
    love.graphics.setColor(rgb(color, alpha))
    love.graphics.rectangle("fill", snap(x), snap(y), w or PX, h or PX)
end

-- A blocky ellipse
local function blob(cx, cy, rx, ry, color, alpha)
    love.graphics.setColor(rgb(color, alpha))
    for y = snap(cy - ry), cy + ry, PX do
        local dy = (y + PX / 2 - cy) / ry
        if math.abs(dy) <= 1 then
            local half = rx * math.sqrt(1 - dy * dy)
            local left, right = snap(cx - half + PX / 2), snap(cx + half + PX / 2)
            love.graphics.rectangle("fill", left, y, right - left, PX)
        end
    end
end

local function speckle(rng, count, color, w, h)
    for _ = 1, count do
        block(rng:random(0, WIDTH), rng:random(0, HEIGHT), w or PX, h or PX, color)
    end
end

-- A jagged line that wanders from a random point
local function cracks(rng, count, length, color, glow)
    for _ = 1, count do
        local x, y = rng:random(0, WIDTH), rng:random(0, HEIGHT)
        local angle = rng:random() * 2 * math.pi
        for _ = 1, rng:random(length / 2, length) do
            angle = angle + (rng:random() - 0.5) * 1.2
            x, y = x + math.cos(angle) * PX, y + math.sin(angle) * PX
            if glow then block(x - PX, y - PX, PX * 3, PX * 3, glow, 0.18) end
            block(x, y, PX, PX, color)
        end
    end
end

local function shadow(x, y, rx) blob(x, y, rx, rx * 0.35, 0x000000, 0.25) end

local props = {}

function props.cactus(x, y)
    shadow(x, y, 20)
    block(x - 8, y - 52, 16, 52, 0x3f6b3a)
    block(x - 4, y - 56, 8, 4, 0x3f6b3a)
    block(x - 4, y - 48, 4, 44, 0x5c8f4e)
    block(x - 24, y - 40, 8, 20, 0x3f6b3a)
    block(x - 16, y - 28, 8, 8, 0x3f6b3a)
    block(x + 16, y - 48, 8, 24, 0x3f6b3a)
    block(x + 8, y - 32, 8, 8, 0x3f6b3a)
end

function props.rock(x, y, dark, light)
    shadow(x, y, 22)
    blob(x, y - 10, 20, 14, dark)
    blob(x - 4, y - 14, 12, 7, light)
end

function props.bones(x, y)
    for i = 0, 3 do block(x - 20 + i * 12, y - 8, 4, 16, 0xe8dfc8) end
    block(x - 24, y, 52, 4, 0xe8dfc8)
    blob(x + 36, y, 10, 8, 0xe8dfc8)
    block(x + 32, y - 4, 4, 4, 0x4a3b2a)
end

function props.deadTree(x, y, color)
    shadow(x, y, 22)
    block(x - 6, y - 48, 12, 48, color)
    for i = 1, 5 do
        block(x - 6 - i * 4, y - 36 - i * 4, 8, 4, color)
        block(x + 2 + i * 4, y - 28 - i * 4, 8, 4, color)
    end
    block(x - 2, y - 68, 4, 20, color)
end

function props.barrel(x, y)
    shadow(x, y, 18)
    block(x - 14, y - 32, 28, 32, 0x7a5a2e)
    block(x - 14, y - 26, 28, 4, 0x3d3226)
    block(x - 14, y - 10, 28, 4, 0x3d3226)
    block(x - 6, y - 36, 12, 4, 0x8fc23a)
    block(x + 2, y - 22, 8, 12, 0x8fc23a)
end

function props.stump(x, y)
    shadow(x, y, 20)
    block(x - 12, y - 24, 24, 24, 0x17110f)
    block(x - 12, y - 32, 8, 8, 0x17110f)
    block(x + 4, y - 28, 8, 4, 0x17110f)
    block(x - 4, y - 16, 4, 12, 0xd8602a)
end

function props.spike(x, y)
    shadow(x, y, 22)
    for _, part in ipairs({ { 0, 56 }, { -16, 32 }, { 16, 40 } }) do
        local dx, tall = part[1], part[2]
        for h = 0, tall - PX, PX do
            local half = snap(10 * (1 - h / tall)) + PX
            block(x + dx - half, y - h - PX, half, PX, 0xbfe6f5)
            block(x + dx, y - h - PX, half, PX, 0x6fb3d6)
        end
    end
end

function props.pillar(x, y)
    shadow(x, y, 26)
    block(x - 16, y - 56, 32, 56, 0x586270)
    block(x - 12, y - 52, 8, 48, 0x8b97a8)
    block(x - 24, y - 64, 48, 12, 0x9aa5b4)
    block(x - 24, y - 8, 48, 12, 0x3d4550)
    block(x - 4, y - 36, 8, 8, 0x62d8ff)
end

-- Where each theme's scenery stands, as { prop, x, y }
local SCENERY = {
    Desert = { { "cactus", 60, 270 }, { "cactus", 470, 90 }, { "cactus", 740, 300 }, { "cactus", 360, 520 },
               { "rock", 260, 160, 0x8a6a48, 0xab8a60 }, { "rock", 480, 400, 0x8a6a48, 0xab8a60 },
               { "bones", 90, 520 }, { "bones", 540, 300 } },
    Wasteland = { { "deadTree", 60, 280, 0x2b2420 }, { "deadTree", 460, 100, 0x2b2420 }, { "deadTree", 750, 270, 0x2b2420 },
                  { "deadTree", 330, 530, 0x2b2420 }, { "barrel", 260, 200 }, { "barrel", 290, 214 },
                  { "barrel", 500, 420 }, { "rock", 90, 520, 0x4a443c, 0x625a4e }, { "bones", 520, 270 } },
    Volcano = { { "stump", 60, 270 }, { "stump", 470, 100 }, { "stump", 730, 330 }, { "stump", 350, 520 },
                { "rock", 250, 190, 0x1b1517, 0x3a2c2e }, { "rock", 480, 400, 0x1b1517, 0x3a2c2e },
                { "rock", 90, 530, 0x1b1517, 0x3a2c2e }, { "rock", 740, 520, 0x1b1517, 0x3a2c2e } },
    ["Ice Land"] = { { "spike", 60, 270 }, { "spike", 400, 100 }, { "spike", 750, 320 }, { "spike", 380, 530 },
                     { "spike", 90, 540 }, { "rock", 280, 210, 0x7890a8, 0xf2f8ff },
                     { "rock", 500, 380, 0x7890a8, 0xf2f8ff } },
    ["Steel Arena"] = { { "pillar", 70, 280 }, { "pillar", 730, 280 }, { "pillar", 240, 170 }, { "pillar", 560, 170 },
                        { "pillar", 240, 470 }, { "pillar", 560, 470 } },
}

local grounds = {}

function grounds.Desert(rng)
    block(0, 0, WIDTH, HEIGHT, 0xc2a26b)
    for _ = 1, 40 do blob(rng:random(0, WIDTH), rng:random(0, HEIGHT), rng:random(40, 90), rng:random(10, 22), 0xcbad76) end
    speckle(rng, 700, 0xad8d59)
    speckle(rng, 300, 0xd8bd88)
    speckle(rng, 90, 0xa9895a, 16, PX)      -- wind ripples
end

function grounds.Wasteland(rng)
    block(0, 0, WIDTH, HEIGHT, 0x5b5346)
    for _ = 1, 45 do blob(rng:random(0, WIDTH), rng:random(0, HEIGHT), rng:random(24, 70), rng:random(16, 44), 0x544c40) end
    speckle(rng, 800, 0x4a4338)
    speckle(rng, 250, 0x6c6452)
    speckle(rng, 90, 0x6d7038)              -- sickly scrub
    cracks(rng, 40, 30, 0x37312a)
end

function grounds.Volcano(rng)
    block(0, 0, WIDTH, HEIGHT, 0x2e2527)
    for _ = 1, 45 do blob(rng:random(0, WIDTH), rng:random(0, HEIGHT), rng:random(24, 70), rng:random(16, 44), 0x272022) end
    speckle(rng, 900, 0x221b1d)
    speckle(rng, 350, 0x433638)
    cracks(rng, 22, 28, 0xa8421f, 0xff5a14)
    speckle(rng, 70, 0xc9652b)              -- embers
end

grounds["Ice Land"] = function(rng)
    block(0, 0, WIDTH, HEIGHT, 0xc9d6e4)
    for _ = 1, 45 do blob(rng:random(0, WIDTH), rng:random(0, HEIGHT), rng:random(30, 80), rng:random(14, 36), 0xd6e1ed) end
    speckle(rng, 600, 0xb4c4d6)
    speckle(rng, 400, 0xeef5fc)
end

grounds["Steel Arena"] = function(rng)
    block(0, 0, WIDTH, HEIGHT, 0x4b535f)
    local size = 80
    for y = 0, HEIGHT - 1, size do
        for x = 0, WIDTH - 1, size do
            block(x, y, size, size, rng:random() < 0.5 and 0x4b535f or 0x515a67)
            block(x, y, size, PX, 0x687282)
            block(x, y, PX, size, 0x687282)
            block(x, y + size - PX, size, PX, 0x343a44)
            block(x + size - PX, y, PX, size, 0x343a44)
            for _, rivet in ipairs({ { 8, 8 }, { size - 12, 8 }, { 8, size - 12 }, { size - 12, size - 12 } }) do
                block(x + rivet[1], y + rivet[2], PX, PX, 0x8892a2)
            end
        end
    end
    speckle(rng, 160, 0x3f4651, 12, PX)     -- scratches
    -- the arena wall
    block(0, 0, WIDTH, 12, 0x2a2f37)
    block(0, HEIGHT - 12, WIDTH, 12, 0x2a2f37)
    block(0, 0, 12, HEIGHT, 0x2a2f37)
    block(WIDTH - 12, 0, 12, HEIGHT, 0x2a2f37)
    for x = 12, WIDTH - 28, 32 do
        block(x, 12, 16, PX, 0xc9a227)
        block(x, HEIGHT - 16, 16, PX, 0xc9a227)
    end
end

-- The still parts of each hazard: { rim, fill, highlight }
local HAZARD_COLORS = {
    quicksand = { 0x9a7a4a, 0x84663c, 0xa88a58 },
    poison    = { 0x35421f, 0x4f8a2a, 0x7cc23a },
    burn      = { 0x5a1c10, 0xd8481a, 0xff9a2a },
    ice       = { 0xa5c4dc, 0x8fc4e6, 0xdcf2ff },
}

local function paintHazard(rng, kind, h)
    if kind == "shock" then
        block(h.x - PX, h.y - PX, h.w + PX * 2, h.h + PX * 2, 0xc9a227)
        block(h.x, h.y, h.w, h.h, 0x333945)
        for i = 12, h.h - 16, 16 do block(h.x + 12, h.y + i, h.w - 24, PX, 0x23272f) end
        return
    end
    local colors = HAZARD_COLORS[kind]
    -- the rim is drawn outward, so the filled part matches where the hazard acts
    blob(h.x, h.y, h.rx + PX * 2, h.ry + PX * 2, colors[1])
    blob(h.x, h.y, h.rx, h.ry, colors[2])
    if kind == "quicksand" then
        for _, scale in ipairs({ 0.7, 0.4 }) do
            blob(h.x, h.y, h.rx * scale, h.ry * scale, colors[3])
            blob(h.x, h.y, h.rx * (scale - 0.1), h.ry * (scale - 0.1), colors[2])
        end
    else
        for _ = 1, 9 do
            local a, d = rng:random() * 2 * math.pi, rng:random() * 0.7
            local x, y = h.x + math.cos(a) * d * h.rx, h.y + math.sin(a) * d * h.ry
            if kind == "ice" then
                for i = 0, 3 do block(x + i * PX, y - i * PX, PX, PX, colors[3]) end
            else
                blob(x, y, rng:random(8, 16), rng:random(4, 8), colors[3])
            end
        end
    end
end

local canvases = {}

local function paint(index)
    local t = Arenas.themes[index]
    local canvas = love.graphics.newCanvas(WIDTH, HEIGHT)
    local previous = love.graphics.getCanvas()
    local rng = love.math.newRandomGenerator(index * 1000)     -- the same map every time

    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setCanvas(canvas)
    love.graphics.setBlendMode("alpha")
    grounds[t.name](rng)
    for _, h in ipairs(t.hazards) do paintHazard(rng, t.hazard, h) end
    for _, item in ipairs(SCENERY[t.name]) do props[item[1]](item[2], item[3], item[4], item[5]) end
    love.graphics.setCanvas(previous)
    love.graphics.pop()
    return canvas
end

-- Bubbles and the plates' warning and live states, drawn over the baked map
local function animate(t)
    local now = love.timer.getTime()
    for n, h in ipairs(t.hazards) do
        if t.hazard == "poison" or t.hazard == "burn" then
            for i = 1, 4 do
                local p = (now * 0.6 + i * 0.27 + n * 0.13) % 1
                local x = h.x + math.cos(i * 2.4 + n) * h.rx * 0.6
                local y = h.y + math.sin(i * 2.4 + n) * h.ry * 0.5 - p * 10
                block(x, y, PX * 2, PX * 2, HAZARD_COLORS[t.hazard][3], 1 - p)
            end
        elseif t.hazard == "shock" then
            local state = Arenas.plateState()
            if state == "warn" and now % 0.25 < 0.125 then
                block(h.x, h.y, h.w, h.h, 0xffd83a, 0.45)
            elseif state == "live" then
                block(h.x, h.y, h.w, h.h, 0xffe94a, 0.5)
                local rng = love.math.newRandomGenerator(math.floor(now * 12) + n)
                for _ = 1, 3 do
                    local y = h.y + rng:random(12, h.h - 12)
                    for x = h.x, h.x + h.w - PX, PX do
                        y = math.max(h.y, math.min(h.y + h.h - PX, y + rng:random(-1, 1) * PX))
                        block(x, y, PX, PX, 0xffffff)
                    end
                end
            end
        end
    end
end

-- Throws away the painted maps, which a change of window can wipe; they repaint when next drawn
function Arenas.forget()
    canvases = {}
    Forest.forget()
    Sanctum.forget()
end

-- Draws the map for a round. In a fight (`inWorld`) it is drawn in map coordinates,
-- under the camera; elsewhere, as a backdrop, a walled map shows its middle.
function Arenas.draw(round, inWorld)
    local index = Arenas.forRound(round)
    local source = Arenas.themes[index].source
    love.graphics.setColor(1, 1, 1, 1)
    if source then
        if inWorld then
            source.drawGround((World.camera()))
            return
        end
        local from, to = source.area(1)             -- the middle of the first area
        local left, top = math.floor((from + to - WIDTH) / 2), (source.height - HEIGHT) / 2
        love.graphics.push()
        love.graphics.translate(-left, -top)
        source.drawGround(left)
        local list = {}
        source.standing(list, left, top, WIDTH, HEIGHT)
        Depth.draw(list)
        love.graphics.pop()
        return
    end
    canvases[index] = canvases[index] or paint(index)
    love.graphics.draw(canvases[index], 0, 0)
    animate(Arenas.themes[index])
    love.graphics.setColor(1, 1, 1, 1)
end

-- Worm holes, on top of the map; they fade out over their last 2 seconds
function Arenas.drawHoles()
    for _, h in ipairs(holes) do
        local alpha = math.min(1, h.life / 2)
        blob(h.x, h.y, h.rx + PX * 2, h.ry + PX * 2, 0x9a7a4a, alpha)
        blob(h.x, h.y, h.rx, h.ry, 0x6e5230, alpha)
        blob(h.x, h.y, h.rx * 0.55, h.ry * 0.55, 0x3a2a18, alpha)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Whether HUD text needs to be light on this round's map
function Arenas.isDark(round)
    return Arenas.themes[Arenas.forRound(round)].dark == true
end

-- How the map is treating one hero (see heroes.lua)
function Arenas.export()
    return { slideX, slideY, cooldown }
end

function Arenas.import(s)
    slideX, slideY, cooldown = s[1], s[2], s[3]
end

function Arenas.fresh()
    return { 0, 0, 0 }
end

return Arenas
