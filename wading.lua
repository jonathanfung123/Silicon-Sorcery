-- How someone standing in water looks: sunk to a waterline and bobbing there, the part
-- below it hidden, with a dark line of surface tension where the water meets them.
-- Looks only; the slowing is in world.lua.

local Collide = require 'collide'
local World = require 'world'

local Wading = {}

local BOB = 2           -- pixels up and down
local SPEED = 2.6

-- Whether a walker at (x, y) with this footprint is in the water
function Wading.at(x, y, radius)
    return World.big and Collide.inWater(x, y + radius * 0.5)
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
