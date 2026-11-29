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

-- Paints every visible pixel of a sprite in the current color
local SILHOUETTE = [[
    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        return vec4(color.rgb, color.a * step(0.5, Texel(tex, uv).a));
    }
]]
local PULSE_ALPHA = 0.45        -- how red the body gets at the peak
local silhouette

-- Washes the whole body of an enemy that was just hit in red, fading in and out once
-- as `strength` runs from 1 down to 0. Call after drawing the enemy.
function Effects.drawHitPulse(e, strength, image, scale)
    if strength <= 0 then return end
    silhouette = silhouette or love.graphics.newShader(SILHOUETTE)
    -- starts part way up, so the hit shows at once
    local alpha = PULSE_ALPHA * math.sin(math.pi * (0.2 + 0.8 * (1 - strength)))

    love.graphics.setShader(silhouette)
    love.graphics.setColor(1, 0.08, 0.08, alpha)
    e.animation:draw(image, e.x, e.y, 0, scale, scale, 16, 16)
    love.graphics.setShader()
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
