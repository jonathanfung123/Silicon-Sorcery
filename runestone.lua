-- The reward tiles' stone: a chipped, inscribed relic tablet. Each one is painted into
-- an image the first time it is needed, with its runes also kept apart so they can
-- glow. Rarer stone is tinted, catches the light and glints.

local Anim = require 'anim'

local Runestone = {}

local ART = 2           -- screen pixels to each pixel of the stone

-- stone: its color; glow: the light in its runes; vein: threads through the rock.
-- sheen and glints grow with the tier.
local TIERS = {
    plain  = { stone = { 92, 86, 82 },  glow = { 0.55, 0.95, 0.8 }, rest = 0,    sheen = 0,    glints = 0 },
    blue   = { stone = { 62, 78, 102 }, glow = { 0.45, 0.8, 1 },    rest = 0.5,  sheen = 0.22, glints = 3,
               vein = { 110, 170, 220 } },
    purple = { stone = { 78, 58, 100 }, glow = { 0.82, 0.5, 1 },    rest = 0.65, sheen = 0.3,  glints = 6,
               vein = { 180, 120, 230 } },
    gold   = { stone = { 104, 82, 46 }, glow = { 1, 0.82, 0.3 },    rest = 0.8,  sheen = 0.45, glints = 11,
               vein = { 245, 200, 90 } },
}

-- Rune strokes on a grid 4 wide and 6 tall: { x1, y1, x2, y2, ... } per line
local RUNES = {
    { {0,0, 0,6}, {0,0, 3,2}, {0,3, 3,5} },
    { {1,0, 1,6}, {1,1, 4,3, 1,5} },
    { {0,6, 0,0, 4,3, 4,6} },
    { {2,0, 2,6}, {0,2, 2,0, 4,2} },
    { {0,0, 4,6}, {4,0, 0,6} },
    { {0,0, 0,6}, {4,0, 4,6}, {0,2, 4,4} },
    { {2,0, 0,3, 2,6, 4,3, 2,0} },
    { {1,0, 1,6}, {1,0, 4,2, 1,3, 4,6} },
    { {0,0, 3,0, 0,3, 3,6, 0,6} },
    { {2,0, 2,6}, {0,4, 2,6, 4,4}, {0,1, 4,1} },
}

local cache = {}
local sheenShader

-- A band of light crossing the stone, only where there is stone
local SHEEN = [[
    extern number at;
    extern number strength;
    extern vec3 light;
    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        float stone = Texel(tex, uv).a;
        float d = uv.x + uv.y * 0.45 - at;
        float band = exp(-d * d * 90.0) + 0.55 * exp(-(d - 0.2) * (d - 0.2) * 900.0);
        vec3 c = mix(light, vec3(1.0), 0.45);
        return vec4(c, band * strength * stone * color.a);
    }
]]

-- Plots a rune's strokes; `plot` is called for every pixel of them
local function rune(n, x, y, scale, plot)
    for _, line in ipairs(RUNES[(n - 1) % #RUNES + 1]) do
        for i = 1, #line - 3, 2 do
            local x1, y1, x2, y2 = line[i] * scale, line[i + 1] * scale, line[i + 2] * scale, line[i + 3] * scale
            local steps = math.max(1, math.floor(math.max(math.abs(x2 - x1), math.abs(y2 - y1)) + 0.5))
            for s = 0, steps do
                plot(math.floor(x + x1 + (x2 - x1) * s / steps + 0.5), math.floor(y + y1 + (y2 - y1) * s / steps + 0.5))
            end
        end
    end
end

-- Paints a tablet w by h art pixels; `seed` decides its cracks, chips and runes
local function carve(w, h, seed, tier)
    local rnd = love.math.newRandomGenerator(seed * 7919 + w)
    local data, marks = love.image.newImageData(w, h), love.image.newImageData(w, h)
    local base = tier.stone

    -- how far the broken edge bites in at each point round the sides
    local function bite(along, side)
        local n = love.math.noise(along * 0.13, side * 17.3 + seed * 3.1)
        local chip = love.math.noise(along * 0.05, side * 5.7 + seed * 9.2)
        return math.floor(n * 3 + (chip > 0.72 and (chip - 0.72) * 22 or 0))
    end
    local function inside(x, y)
        if x < 0 or y < 0 or x >= w or y >= h then return false end
        local left, right, top, bottom = bite(y, 1), bite(y, 2), bite(x, 3), bite(x, 4)
        local corner = math.min(x - left, w - 1 - right - x) + math.min(y - top, h - 1 - bottom - y)
        return x >= left and x <= w - 1 - right and y >= top and y <= h - 1 - bottom and corner >= 7
    end
    local function put(x, y, c, k)
        k = k or 1
        data:setPixel(x, y, math.min(1, c[1] * k / 255), math.min(1, c[2] * k / 255), math.min(1, c[3] * k / 255), 1)
    end
    local function shade(x, y, k)
        if not inside(x, y) then return end
        local r, g, b, a = data:getPixel(x, y)
        if a > 0 then data:setPixel(x, y, math.min(1, r * k), math.min(1, g * k), math.min(1, b * k), 1) end
    end

    -- the rock: mottled, speckled, bevelled at its edges and darker toward the foot
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            if inside(x, y) then
                local k = 0.82 + 0.3 * love.math.noise(x * 0.06 + seed, y * 0.06)
                    + 0.14 * love.math.noise(x * 0.23, y * 0.23 + seed) - 0.12 * y / h
                local speck = rnd:random()
                if speck < 0.04 then k = k * 0.74 elseif speck > 0.975 then k = k * 1.24 end
                if not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1)) then
                    put(x, y, { 22, 18, 20 })
                else
                    if not (inside(x - 3, y) and inside(x, y - 3)) then k = k * 1.38
                    elseif not (inside(x + 3, y) and inside(x, y + 3)) then k = k * 0.55 end
                    put(x, y, base, k * 0.8)
                end
            end
        end
    end

    -- veins of something brighter in the rarer stone
    local function wander(x, y, angle, length, fn)
        for _ = 1, length do
            angle = angle + (rnd:random() - 0.5) * 0.9
            x, y = x + math.cos(angle), y + math.sin(angle)
            fn(math.floor(x), math.floor(y))
        end
    end
    if tier.vein then
        for _ = 1, 4 do
            wander(rnd:random(0, w), rnd:random(0, h), rnd:random() * 6.3, 38, function(x, y)
                if inside(x, y) and rnd:random() < 0.8 then put(x, y, tier.vein, 0.55 + rnd:random() * 0.3) end
            end)
        end
    end
    -- cracks running in from the edges: a dark line with a lit lip
    for _ = 1, 4 do
        local fromLeft = rnd:random() < 0.5
        wander(fromLeft and 1 or w - 2, rnd:random(8, h - 8), fromLeft and 0 or math.pi, rnd:random(9, 24),
            function(x, y) shade(x, y, 0.5) shade(x, y + 1, 1.2) end)
    end

    -- an inscription cut into the rock: dark stroke, light lower lip; kept in `marks` too
    local function cut(x, y)
        if not inside(x, y) then return end
        shade(x, y, 0.42)
        shade(x + 1, y + 1, 1.35)
        marks:setPixel(x, y, 1, 1, 1, 1)
    end
    -- the carved border, broken at the corners
    local m = 7
    for x = m + 5, w - m - 6 do cut(x, m) cut(x, h - m - 1) end
    for y = m + 5, h - m - 6 do cut(m, y) cut(w - m - 1, y) end
    for _, c in ipairs({ { m, m }, { w - m - 1, m }, { m, h - m - 1 }, { w - m - 1, h - m - 1 } }) do
        for d = -2, 2 do cut(c[1] + d, c[2] + math.abs(d) - 2) cut(c[1] + d, c[2] - math.abs(d) + 2) end
    end

    local n = rnd:random(1, #RUNES)
    local function inscribe(x, y) n = n + rnd:random(1, 4) rune(n, x, y, 1, cut) end
    -- a line of runes along the top, another between the picture and the words,
    -- and a column down each side of the picture
    local count = math.max(3, math.floor((w - 40) / 9))
    local left = math.floor((w - (count * 9 - 5)) / 2)
    for i = 0, count - 1 do inscribe(left + i * 9, 11) inscribe(left + i * 9, 65) end
    for i = 0, 3 do inscribe(11, 22 + i * 10) inscribe(w - 16, 22 + i * 10) end

    -- the seal round the picture: two rings with notches between
    local cx, cy = math.floor(w / 2), 39
    local radius = math.min(21, math.floor(w / 2) - 19)
    for i = 0, 400 do
        local a = i / 400 * 2 * math.pi
        cut(math.floor(cx + math.cos(a) * radius + 0.5), math.floor(cy + math.sin(a) * radius + 0.5))
        cut(math.floor(cx + math.cos(a) * (radius - 3) + 0.5), math.floor(cy + math.sin(a) * (radius - 3) + 0.5))
    end
    for i = 0, 11 do
        local a = i * math.pi / 6
        for r = radius - 3, radius do
            cut(math.floor(cx + math.cos(a) * r + 0.5), math.floor(cy + math.sin(a) * r + 0.5))
        end
    end

    local image, glow = love.graphics.newImage(data), love.graphics.newImage(marks)
    image:setFilter("linear", "linear")
    glow:setFilter("linear", "linear")
    return { image = image, glow = glow }
end

-- A four-pointed glint
local function glint(x, y, size, color, alpha)
    love.graphics.setColor(color[1], color[2], color[3], alpha * 0.7)
    love.graphics.polygon("fill", x, y - size, x + size * 0.22, y, x, y + size, x - size * 0.22, y)
    love.graphics.polygon("fill", x - size, y, x, y - size * 0.22, x + size, y, x, y + size * 0.22)
    love.graphics.setColor(1, 1, 1, alpha)
    love.graphics.circle("fill", x, y, size * 0.2)
end

-- The tier's light, for the words on it
function Runestone.color(rarity)
    return TIERS[rarity or "plain"].glow
end

-- Draws a tablet filling (x, y, w, h). `rarity` is nil, "blue", "purple" or "gold",
-- and a chosen tablet's runes light up.
function Runestone.draw(x, y, w, h, seed, rarity, chosen)
    local tier = TIERS[rarity or "plain"]
    local aw, ah = math.floor(w / ART), math.floor(h / ART)
    local key = table.concat({ aw, ah, seed, rarity or "plain" }, ":")
    cache[key] = cache[key] or carve(aw, ah, seed, tier)
    local stone = cache[key]
    local time = love.timer.getTime()
    local pulse = 0.5 + 0.5 * math.sin(time * 3 + seed * 1.7)
    local g = love.graphics
    local c = tier.glow

    -- light spilling out from behind
    local spill = math.max(tier.rest, chosen and 0.7 or 0)
    if spill > 0 then
        g.setBlendMode("add")
        for k = 1, 5 do
            g.setColor(c[1], c[2], c[3], spill * (0.055 + 0.03 * pulse) * (6 - k) / 5)
            g.setLineWidth(4)
            g.rectangle("line", x - k * 3 + 3, y - k * 3 + 3, w + k * 6 - 6, h + k * 6 - 6, 18, 18)
        end
        g.setLineWidth(1)
        g.setBlendMode("alpha")
    end

    g.setColor(0, 0, 0, 0.5)                    -- its shadow
    g.draw(stone.image, x + 5, y + 7, 0, w / aw, h / ah)
    local lit = chosen and 1.18 or 1
    g.setColor(lit, lit, lit, 1)
    Anim.crisp(stone.image, function() g.draw(stone.image, x, y, 0, w / aw, h / ah) end)

    -- the runes: dark until chosen on plain stone, always smouldering on rare
    local power = chosen and 0.75 + 0.25 * pulse or tier.rest * (0.55 + 0.3 * pulse)
    if power > 0 then
        g.setBlendMode("add")
        g.setColor(c[1], c[2], c[3], power)
        Anim.crisp(stone.glow, function() g.draw(stone.glow, x, y, 0, w / aw, h / ah) end)
        g.setColor(c[1], c[2], c[3], power * 0.22)          -- a haze round the strokes
        for _, o in ipairs({ { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } }) do
            g.draw(stone.glow, x + o[1], y + o[2], 0, w / aw, h / ah)
        end
        g.setBlendMode("alpha")
    end

    if tier.sheen > 0 then
        sheenShader = sheenShader or g.newShader(SHEEN)
        sheenShader:send("at", (time * 0.5 + seed * 0.37) % 2.4 - 0.4)
        sheenShader:send("strength", tier.sheen)
        sheenShader:send("light", { c[1], c[2], c[3] })
        g.setColor(1, 1, 1, 1)
        g.setBlendMode("add")
        g.setShader(sheenShader)
        g.draw(stone.image, x, y, 0, w / aw, h / ah)
        g.setShader()
        g.setBlendMode("alpha")
    end

    -- glints, each flaring in its own time and then moving on
    for k = 1, tier.glints do
        local beat = time * 0.8 + k * 0.618
        local flare = math.max(0, math.sin((beat % 1) * math.pi)) ^ 3
        local gx = love.math.noise(k * 7.31, math.floor(beat) * 3.7 + seed)
        local gy = love.math.noise(math.floor(beat) * 5.1 + seed, k * 2.77)
        glint(x + 8 + gx * (w - 16), y + 8 + gy * (h - 16), 3 + 8 * flare, c, flare)
    end
    g.setColor(1, 1, 1, 1)
end

return Runestone
