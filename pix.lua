-- Flat shapes made of square blocks, so what is marked on the ground matches the pixel art:
-- ellipses (warnings, shadows, rings) and boxes. Colours are { r, g, b, a }; either the
-- fill or the edge may be left out.

local Pix = {}

local PX = 4                    -- the side of a block, as the sanctum's floor is painted

local function colour(c)
    love.graphics.setColor(c[1], c[2], c[3], c[4] or 1)
end

local function blocks(col, row, wide)
    love.graphics.rectangle("fill", col * PX, row * PX, wide * PX, PX)
end

function Pix.ellipse(x, y, rx, ry, fill, edge)
    local top, bottom = math.floor((y - ry) / PX), math.floor((y + ry) / PX)
    local cx = math.floor(x / PX + 0.5)
    local half = {}
    for row = top, bottom do
        local off = ((row + 0.5) * PX - y) / ry
        half[row] = math.abs(off) < 1 and math.floor(rx * math.sqrt(1 - off * off) / PX + 0.5) or 0
    end
    for row = top, bottom do
        local h = half[row]
        if h > 0 then
            if fill then
                colour(fill)
                blocks(cx - h, row, h * 2)
            end
            if edge then            -- as wide as the step to the narrower row beside it
                local inner = math.min(half[row - 1] or 0, half[row + 1] or 0)
                local wide = math.max(1, h - inner)
                colour(edge)
                if wide >= h then
                    blocks(cx - h, row, h * 2)
                else
                    blocks(cx - h, row, wide)
                    blocks(cx + h - wide, row, wide)
                end
            end
        end
    end
end

-- A box with its corners knocked off
function Pix.box(x, y, w, h, fill, edge)
    local col, row = math.floor(x / PX + 0.5), math.floor(y / PX + 0.5)
    local wide, tall = math.floor(w / PX + 0.5), math.floor(h / PX + 0.5)
    if fill then
        colour(fill)
        for i = 0, tall - 1 do
            local inset = (i == 0 or i == tall - 1) and 1 or 0
            blocks(col + inset, row + i, wide - inset * 2)
        end
    end
    if edge then
        colour(edge)
        blocks(col + 1, row, wide - 2)
        blocks(col + 1, row + tall - 1, wide - 2)
        for i = 1, tall - 2 do
            blocks(col, row + i, 1)
            blocks(col + wide - 1, row + i, 1)
        end
    end
end

return Pix
