-- The twisting pixel wave shared by everything that links two points: the Dark Mage's
-- healing, Serenity Siphon, the Priest's beams and a vampire's leech.

local Wave = {}

-- fill: its color; bright: where it flares; dark: the edge round each pixel
Wave.COLORS = {
    heal   = { fill = { 0.3, 1, 0.45 },   bright = { 0.9, 1, 0.9 },   dark = { 0.04, 0.22, 0.1 } },
    siphon = { fill = { 0.3, 0.85, 0.95 }, bright = { 0.9, 1, 1 },    dark = { 0.03, 0.17, 0.25 } },
    holy   = { fill = { 1, 0.8, 0.25 },   bright = { 1, 0.98, 0.8 },  dark = { 0.32, 0.18, 0.02 } },
    blood  = { fill = { 0.85, 0.05, 0.12 }, bright = { 1, 0.5, 0.5 }, dark = { 0.18, 0, 0.02 } },
}

local GAP = 7           -- pixels between the squares of a strand
local PULSE = 55        -- pixels between the bright pulses that run along a steady wave

-- A square with a dark edge, so it reads like the pixel art on any floor
local function pixel(x, y, size, color, edge)
    love.graphics.setColor(edge)
    love.graphics.rectangle("fill", x - size / 2 - 1.5, y - size / 2 - 1.5, size + 3, size + 3)
    love.graphics.setColor(color)
    love.graphics.rectangle("fill", x - size / 2, y - size / 2, size, size)
end

local function mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, 1 }
end

-- Two strands twisting from (x1, y1) to (x2, y2), flowing that way. Options:
--   swell: how far apart they bow        size: of each square
--   flare: 0 to 1, brightens and thickens the whole wave
--   head, tail: the part showing, as shares of the way, for a wave that travels once
function Wave.draw(x1, y1, x2, y2, palette, options)
    options = options or {}
    local swell, size, flare = options.swell or 11, options.size or 3, options.flare or 0
    local head, tail = options.head or 1, options.tail or 0
    if head <= tail then return end

    local dx, dy = x2 - x1, y2 - y1
    local length = math.max(1, math.sqrt(dx * dx + dy * dy))
    local nx, ny = -dy / length, dx / length
    local time = love.timer.getTime()
    for i = 0, math.floor(length / GAP) do
        local t = i * GAP / length
        if t >= tail and t <= head then
            local wave = math.sin(t * length / 16 - time * 14) * math.sin(t * math.pi) * swell
            local lit
            if options.head then        -- brightest at the travelling front
                lit = math.max(0, 1 - (head - t) * 4)
            else
                lit = math.max(0, 1 - ((t * length - time * 150) % PULSE) / 16)
            end
            lit = math.min(1, lit + flare)
            local color = mix(palette.fill, palette.bright, lit)
            for strand = -1, 1, 2 do
                pixel(x1 + dx * t + nx * wave * strand, y1 + dy * t + ny * wave * strand,
                      size + (size * 0.8) * lit, color, palette.dark)
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Wave
