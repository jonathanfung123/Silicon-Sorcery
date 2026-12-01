-- Water that lies below the ground. Wading.step is part of the fight: going over the
-- edge is a fall (see CONTRIBUTING.md). The rest is looks: the drop and splash, and
-- someone standing in water, sunk to a waterline and bobbing there, the part below it
-- hidden, with a dark line of surface tension where the water meets them. The slowing
-- is in world.lua.

local Collide = require 'collide'
local World = require 'world'
local C = require 'constants'
local Knock = require 'knock'
local Sfx = require 'sfx'

local Wading = {}

local DROP = 34         -- how far below the ground the water lies, pixels
local BOB = 2           -- pixels up and down
local SPEED = 2.6

-- Water for a swimmer: open water, and what lies under a bridge
local function deep(x, y)
    return Collide.inWater(x, y) or World.underBridge(x, y)
end

-- Whether a walker at (x, y) with this footprint is in the water. One already `swimming`
-- stays in it under a bridge; anyone else there is up on the deck.
function Wading.at(x, y, radius, swimming)
    if not World.big then return false end
    local foot = y + radius * 0.5
    return Collide.inWater(x, foot) or (swimming == true and World.underBridge(x, foot))
end

-- How far off a bank a swimmer can jump for it: farther toward the far shore, whose face
-- stands in the water, than to the sides or the near one
local REACH, REACH_UP = 42, 72
-- The banks are drawn over the water below the ground's edge (see paintBanks in
-- forest.lua), this far down at the far shore. A swimmer's waterline is kept below that
-- and clear of the earth at the sides, all across their width.
local FACE, HALF = 40, 18
local EASE = 3          -- pixels a step that one is eased out of it

-- Which side of a swimmer's waterline, if any, is up against a bank: left, right
local function underBank(x, line)
    local left, right = false, false
    for dx = -HALF, HALF, 6 do
        for up = 0, FACE, 4 do          -- measured against the shore as drawn
            if not (World.surface(x + dx, line - up) or World.underBridge(x + dx, line - up)) then
                if dx <= 0 then left = true end
                if dx >= 0 then right = true end
                break
            end
        end
    end
    return left, right
end

local function keepClear(a, radius)
    local line = a.y + radius * 0.8
    local foot = radius * 0.5
    local x, y = a.x, a.y
    -- sunk behind the near shore, below: back up the other way
    local function seen(px, py) return World.surface(px, py) or World.underBridge(px, py) end
    if not seen(x, line) and seen(x, line - 12) then
        if deep(x, y - EASE + foot) then y = y - EASE end
    else
        local left, right = underBank(x, line)
        if not (left or right) then return end
        -- away from the side that touches, and down out from under a face
        if left ~= right then
            local nx = x + (left and EASE or -EASE)
            if deep(nx, y + foot) then x = nx end
        end
        if deep(x, y + EASE + foot) then y = y + EASE end
    end
    if x ~= a.x or y ~= a.y then
        a.x, a.y = x, y
        a.settledX, a.settledY = x, y
    end
end

-- Where a swimmer heading (dx, dy) would land by jumping out now, if land is in reach
local function bank(a, radius, dx, dy)
    local reach = REACH + (REACH_UP - REACH) * math.max(0, -dy)
    for d = 4, reach, 4 do
        if not deep(a.x + dx * d, a.y + radius * 0.5 + dy * d) then
            local x, y = a.x + dx * (d + 14), a.y + dy * (d + 14)
            -- beside a rail is fine, but never up onto a deck
            if not deep(x, y + radius * 0.5) and not World.onBridge(x, y) and Collide.at(x, y, radius, nil, true) == nil
                and Collide.height(x, y) == Collide.height(a.x, a.y)
                and Collide.ray(a.x, a.y, x, y, 0, nil, true) == nil then
                return x, y
            end
            return
        end
    end
end

-- One step for a hero or monster: notices them going over the edge, and has one swimming
-- at a bank jump out onto it. `airborne` (dashing, leaping) carries them over untouched.
function Wading.step(a, radius, dt, airborne)
    if (a.plunge or 0) > 0 then a.plunge = a.plunge - dt end
    if (a.climb or 0) > 0 then a.climb = a.climb - dt end
    local lastX, lastY = a.lastX or a.x, a.lastY or a.y
    a.lastX, a.lastY = a.x, a.y

    local hop = a.hop
    if hop then                         -- in the air, on the way out
        hop.t = hop.t + dt
        local p = math.min(1, hop.t / C.HOP_TIME)
        a.x, a.y = hop.x0 + (hop.x1 - hop.x0) * p, hop.y0 + (hop.y1 - hop.y0) * p
        a.settledX, a.settledY, a.lastX, a.lastY, a.knock = a.x, a.y, a.x, a.y, nil
        if p >= 1 then
            a.hop, a.wet, a.climb = nil, false, C.CLIMB_TIME
            a.dryX, a.dryY = a.x, a.y
        end
        return
    end
    if airborne then return end

    local wet = Wading.at(a.x, a.y, radius, a.wet) and true or false
    if a.wet == nil then
        a.wet = wet                     -- where they came into the world
    elseif wet ~= a.wet then
        a.wet = wet
        if wet and (a.plunge or 0) <= 0 then
            a.plunge, a.climb = C.PLUNGE_TIME, 0
            if a.dryX then Knock.shove(a, a.dryX, a.dryY, C.PLUNGE_CARRY) end      -- on the way they were going
            Sfx.play("swoosh", 0.5)
        end
    end
    if not wet then
        a.dryX, a.dryY = a.x, a.y
    elseif (a.plunge or 0) <= 0 and not a.knock then
        local dx, dy = a.x - lastX, a.y - lastY
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 0.2 then
            local x, y = bank(a, radius, dx / d, dy / d)
            if x then
                a.hop = { x0 = a.x, y0 = a.y, x1 = x, y1 = y, t = 0 }
                Sfx.play("swoosh", 1.3)
                return
            end
        end
        keepClear(a, radius)
        a.lastX, a.lastY = a.x, a.y
    end
end

-- Spray and spreading rings where someone has just come down; `q` runs 0 to 1
local function splash(x, y, half, q)
    local g = love.graphics
    local r, gg, b, a = g.getColor()
    g.setLineWidth(2)
    for k = 0, 1 do
        local grow = math.max(0, q - k * 0.25)
        g.setColor(0.8, 0.93, 1, 0.8 * (1 - q))
        g.ellipse("line", x, y, half * (1 + grow * 2.2), half * (0.36 + grow * 0.8))
    end
    for i = 1, 9 do
        local side = (i - 5) / 4
        local up = math.sin(math.min(1, q * 1.2) * math.pi) * (18 + (i % 3) * 9)
        g.setColor(0.85, 0.95, 1, 1 - q * q)
        g.rectangle("fill", x + side * half * (0.8 + q * 1.5) - 2, y - up, 4, 4 + (i % 2) * 2)
    end
    g.setLineWidth(1)
    g.setColor(r, gg, b, a)
end

-- A figure squashed or stretched about its feet
local function squash(x, feet, wide, tall, draw)
    local g = love.graphics
    g.push()
    g.translate(x, feet)
    g.scale(wide, tall)
    g.translate(-x, -feet)
    draw()
    g.pop()
end

-- Draws a walker with `draw`, as the water has them: falling in, wading, jumping out
-- or simply dry. `radius`, `line`, `half` and `phase` as for Wading.at and Wading.draw.
function Wading.body(a, radius, line, half, phase, airborne, draw)
    local g = love.graphics
    local wet = not airborne and Wading.at(a.x, a.y, radius, a.wet)
    local hop = a.hop
    if hop then
        local p = math.min(1, hop.t / C.HOP_TIME)
        if p < 0.18 then                -- gathering to spring, still in the water
            local q = p / 0.18
            Wading.draw(a.x, a.y, line, half, phase, function()
                squash(a.x, a.y + line, 1 + 0.12 * q, 1 - 0.14 * q, draw)
            end)
        else                            -- up and over in an arc, drawn out long at first
            local q = (p - 0.18) / 0.82
            local high = math.sin(q * math.pi) * 30 + (1 - q) * 6
            local r, gg, b, al = g.getColor()
            g.setColor(0, 0.05, 0.1, 0.25 * q)
            g.ellipse("fill", a.x, a.y + line + 4, half * (0.6 + 0.3 * q), half * 0.25)
            g.setColor(r, gg, b, al)
            g.push()
            g.translate(0, -high)
            local long = math.max(0, 1 - q * 1.8)
            squash(a.x, a.y + line, 1 - 0.1 * long, 1 + 0.16 * long, draw)
            g.pop()
            splash(hop.x0, hop.y0 + line, half, q)          -- where they left it
            for i = 1, 5 do                                 -- water running off
                local fall = (q * 2 + i * 0.37) % 1
                g.setColor(0.75, 0.9, 1, 0.85 * (1 - q))
                g.rectangle("fill", a.x + (i - 3) * half * 0.4, a.y + line - high + fall * 16, 3, 5)
            end
            g.setColor(r, gg, b, al)
        end
    elseif wet and (a.plunge or 0) > 0 then
        local q = 1 - a.plunge / C.PLUNGE_TIME
        if q < 0.4 then                 -- still falling, faster and faster
            local fall = q / 0.4
            g.push()
            g.translate(0, -DROP * (1 - fall * fall))
            draw()
            g.pop()
        else
            Wading.draw(a.x, a.y, line, half, phase, draw)
            splash(a.x, a.y + line, half, (q - 0.4) / 0.6)
        end
    elseif wet then
        Wading.draw(a.x, a.y, line, half, phase, draw)
    elseif not airborne and (a.climb or 0) > 0 then       -- the knees taking the landing
        local q = a.climb / C.CLIMB_TIME
        squash(a.x, a.y + line + 6, 1 + 0.18 * q, 1 - 0.2 * q, draw)
    else
        draw()
    end
end

-- Calls `draw` for a figure at (x, y). `line` is how far below y the water comes,
-- `half` half the figure's width, and `phase` keeps everyone from bobbing together.
function Wading.draw(x, y, line, half, phase, draw)
    local g = love.graphics
    local t = love.timer.getTime() * SPEED + phase
    local surface = math.floor(y + line + 0.5)
    local drop = line * 0.45 + math.sin(t) * BOB            -- how deep they sit just now
    local r, gg, b, a = g.getColor()

    -- the water darkened round them
    g.setColor(0.07, 0.14, 0.38, 0.28)
    g.ellipse("fill", x, surface, half * 1.35, half * 0.36)
    g.setColor(r, gg, b, a)

    -- only what is above the surface shows
    g.stencil(function() g.rectangle("fill", x - 90, surface, 180, 120) end, "replace", 1)
    g.setStencilTest("equal", 0)
    g.push()
    g.translate(0, drop)
    draw()
    g.pop()
    g.setStencilTest()

    -- the surface tension line, breathing a little as they rise and fall
    local reach = half * (0.92 - math.sin(t) * 0.07)
    g.setColor(0.06, 0.1, 0.3, 0.62)
    g.rectangle("fill", x - reach, surface - 2, reach * 2, 4, 2, 2)
    g.setColor(0.06, 0.1, 0.3, 0.3)
    g.rectangle("fill", x - reach - 4, surface, reach * 2 + 8, 3, 2, 2)
    -- ...and light catching just beneath it
    g.setColor(0.75, 0.9, 1, 0.35)
    g.rectangle("fill", x - reach * 0.7, surface + 4, reach * 1.4, 2)
    g.setColor(r, gg, b, a)
end

return Wading
