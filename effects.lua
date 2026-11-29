-- What an enemy looks like when it is hit, and the burst it leaves when it dies.

local C = require 'constants'

local Effects = {}

local bursts = {}       -- one per enemy that has just died
local random = love.math.newRandomGenerator(3)     -- leaves math.random alone

local PARTICLES = 14

function Effects.reset()
    bursts = {}
end

-- Whether a death is still playing out
function Effects.busy()
    return #bursts > 0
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
    for i = #bursts, 1, -1 do
        bursts[i].age = bursts[i].age + dt
        if bursts[i].age >= C.DEATH_EFFECT_TIME then table.remove(bursts, i) end
    end
end

-- Red glow behind an enemy that was just hit; `strength` runs from 1 down to 0
function Effects.drawHitGlow(e, strength)
    if strength <= 0 then return end
    love.graphics.setColor(1, 0.05, 0.05, 0.28 * strength)
    for _, spread in ipairs({ 2.0, 1.65, 1.3 }) do      -- stacked, so it is densest in the middle
        love.graphics.circle("fill", e.x, e.y, e.radius * spread)
    end
end

function Effects.draw()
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
