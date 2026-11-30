-- The giant golden statue of the achievements room, painted once from simple shapes:
-- a crowned champion in a long cloak, sword raised.

local Statue = {}

local W, H = 44, 60             -- in statue pixels
Statue.SCALE = 5

local OUTLINE = { 0.22, 0.13, 0.04 }
local GOLD = {
    light = { 1, 0.93, 0.55 }, mid = { 0.93, 0.72, 0.2 },
    dark = { 0.68, 0.47, 0.1 }, deep = { 0.45, 0.29, 0.07 },
}

local image

local function paint()
    local cells = {}            -- [y * W + x] = tone
    local function span(y, a, b, tone)
        for x = a, b do cells[y * W + x] = tone end
    end
    -- lit from the upper left
    local function shaded(y, a, b, light, dark)
        span(y, a, b, "mid")
        span(y, a, math.min(b, a + (light or 2) - 1), "light")
        span(y, math.max(a, b - (dark or 3) + 1), b, "dark")
    end
    local function block(y1, y2, a, b, light, dark)
        for y = y1, y2 do shaded(y, a, b, light, dark) end
    end

    -- cloak, flaring toward the ground
    for y = 20, 55 do
        local spread = math.floor((y - 20) / 5)
        span(y, 12 - spread, 31 + spread, "dark")
        span(y, 12 - spread, 13 - spread, "mid")
        span(y, 30 + spread, 31 + spread, "deep")
    end
    -- legs and boots
    block(41, 52, 15, 20, 2, 2)
    block(41, 52, 23, 28, 2, 2)
    block(53, 56, 13, 20, 2, 2)
    block(53, 56, 23, 30, 2, 2)
    -- breastplate, skirt and belt
    block(20, 33, 14, 29, 3, 5)
    for y = 36, 42 do shaded(y, 13 - math.floor((y - 36) / 3), 30 + math.floor((y - 36) / 3), 3, 5) end
    block(34, 35, 14, 29, 5, 5)
    for y = 34, 35 do span(y, 20, 23, "light") end
    for y = 37, 42 do span(y, 21, 22, "deep") end
    for y = 24, 29 do span(y, 21, 22, "light") end
    span(26, 19, 24, "light")
    -- head, beard and crown
    block(10, 18, 17, 26, 3, 3)
    span(13, 19, 20, "deep")
    span(13, 23, 24, "deep")
    for y = 16, 22 do
        local pinch = math.max(0, y - 18)
        shaded(y, 17 + pinch, 26 - pinch, 3, 3)
    end
    span(16, 20, 23, "deep")
    block(8, 9, 16, 27, 4, 4)
    for _, x in ipairs({ 16, 21, 26 }) do
        block(5, 7, x, x + 1, 1, 1)
    end
    span(4, 21, 22, "light")
    -- shoulders
    block(19, 23, 9, 15, 3, 2)
    block(19, 23, 28, 34, 2, 3)
    -- left arm down, holding a shield
    block(24, 32, 9, 12, 2, 1)
    for y = 28, 45 do
        local pinch = math.max(0, math.floor((y - 37) * 0.8))
        shaded(y, 4 + pinch, 15 - pinch, 3, 4)
    end
    for y = 31, 39 do span(y, 9, 10, "deep") end
    span(34, 7, 12, "deep")
    -- right arm raising the sword
    block(17, 20, 32, 36, 2, 2)
    block(12, 17, 34, 38, 2, 2)
    block(9, 11, 34, 39, 2, 2)              -- fist
    block(12, 14, 36, 37, 1, 1)             -- pommel
    block(7, 8, 32, 41, 4, 4)               -- crossguard
    block(1, 6, 35, 38, 2, 2)               -- blade
    span(0, 36, 37, "light")

    local data = love.image.newImageData(W + 2, H + 2)
    local function filled(x, y)
        return x >= 0 and x < W and y >= 0 and y < H and cells[y * W + x] ~= nil
    end
    for y = -1, H do
        for x = -1, W do
            if filled(x, y) then
                local c = GOLD[cells[y * W + x]]
                data:setPixel(x + 1, y + 1, c[1], c[2], c[3], 1)
            elseif filled(x - 1, y) or filled(x + 1, y) or filled(x, y - 1) or filled(x, y + 1) then
                data:setPixel(x + 1, y + 1, OUTLINE[1], OUTLINE[2], OUTLINE[3], 1)
            end
        end
    end
    image = love.graphics.newImage(data)
    image:setFilter("nearest", "nearest")
end

-- The box the statue fills when its feet are centred on (x, y)
function Statue.bounds(x, y)
    local w, h = (W + 2) * Statue.SCALE, 58 * Statue.SCALE
    return x - w / 2, y - h, w, h
end

-- `lit` brightens it, for when it can be clicked; `clock` drives the glints
function Statue.draw(x, y, lit, clock)
    if not image then paint() end
    local left = x - (W + 2) / 2 * Statue.SCALE
    local top = y - 58 * Statue.SCALE

    love.graphics.setColor(1, 0.8, 0.3, (lit and 0.2 or 0.09) + 0.03 * math.sin(clock * 2))
    love.graphics.ellipse("fill", x, y - 140, 150, 170)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(image, left, top, 0, Statue.SCALE, Statue.SCALE)
    if lit then
        love.graphics.setBlendMode("add")
        love.graphics.setColor(0.25, 0.2, 0.08, 1)
        love.graphics.draw(image, left, top, 0, Statue.SCALE, Statue.SCALE)
        love.graphics.setBlendMode("alpha")
    end

    -- glints, one after another
    local glints = { { 37, 2 }, { 19, 8 }, { 11, 22 }, { 8, 31 }, { 24, 27 }, { 40, 8 } }
    for i, g in ipairs(glints) do
        local t = (clock * 0.7 + i / #glints) % 1
        if t < 0.2 then
            local size = math.sin(t / 0.2 * math.pi) * 9
            local gx, gy = left + g[1] * Statue.SCALE, top + g[2] * Statue.SCALE
            love.graphics.setColor(1, 1, 0.9, 0.95)
            love.graphics.rectangle("fill", gx - size, gy - 1, size * 2, 2)
            love.graphics.rectangle("fill", gx - 1, gy - size, 2, size * 2)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Statue
