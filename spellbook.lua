-- The pause screen's Spells tab (Wizard only): the spells known and not yet known, and
-- what slime buys. Click a button to craft a spell or take it up a level. It only draws
-- and says what was clicked; main.lua applies the purchase, as an event so a replay agrees.

local Spells = require 'spells'
local Slimes = require 'slimes'

local Spellbook = {}

local ROW_H, ROW_GAP = 104, 10
local buttons = {}          -- where each buy button was last drawn: { x, y, w, h, code }

local GREEN = { 0.55, 0.9, 0.4 }

-- A small picture of the shape that casts the spell
local function glyph(id, x, y, size)
    love.graphics.setColor(0.8, 0.92, 1, 1)
    love.graphics.setLineWidth(3)
    if id == "slash" then
        love.graphics.line(x - size / 2, y + size / 2, x + size / 2, y - size / 2)
    else
        love.graphics.circle("line", x, y, size / 2)
    end
    love.graphics.setLineWidth(1)
end

local function pips(x, y, level)
    for i = 1, Spells.MAX_LEVEL do
        if i <= level then love.graphics.setColor(GREEN[1], GREEN[2], GREEN[3], 1)
        else love.graphics.setColor(1, 1, 1, 0.2) end
        love.graphics.rectangle("fill", x + (i - 1) * 18, y, 14, 8, 2, 2)
    end
end

function Spellbook.draw(player, x, y, w, font)
    buttons = {}
    love.graphics.setFont(font)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("Hold the left button and draw a shape on the ground. Let go to cast it.", x, y, w, "center")
    local slime = player.slime or 0
    Slimes.drawGlob(x + w / 2 - 36, y + 38, 24)
    love.graphics.setColor(GREEN[1], GREEN[2], GREEN[3], 1)
    love.graphics.print(slime .. " slime", x + w / 2 - 20, y + 30)
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.printf("Slimes drop it. Spend it to craft new spells and to level them up.", x, y + 54, w, "center")

    local top = y + 90
    for i, id in ipairs(Spells.order) do
        local def = Spells.defs[id]
        local level = Spells.level(id)
        local ry = top + (i - 1) * (ROW_H + ROW_GAP)
        love.graphics.setColor(0.16, 0.18, 0.26, 1)
        love.graphics.rectangle("fill", x + 30, ry, w - 60, ROW_H, 8, 8)
        love.graphics.setColor(1, 1, 1, level > 0 and 0.7 or 0.25)
        love.graphics.rectangle("line", x + 30, ry, w - 60, ROW_H, 8, 8)

        glyph(id, x + 82, ry + ROW_H / 2, 46)
        love.graphics.setColor(1, 1, 1, level > 0 and 1 or 0.6)
        local title = def.name .. (level > 0 and "" or "  (not crafted)")
        love.graphics.print(title, x + 130, ry + 10)
        -- its tags; a slash's follow the element now held
        love.graphics.setColor(0.95, 0.8, 0.4, level > 0 and 0.8 or 0.4)
        love.graphics.print(table.concat(Spells.tags(id), ", "), x + 130 + font:getWidth(title) + 14, ry + 10)
        love.graphics.setColor(1, 1, 1, 0.75)
        love.graphics.printf(def.text, x + 130, ry + 32, w - 340, "left")
        pips(x + 130, ry + 62, level)
        if level > 0 and level < Spells.MAX_LEVEL then
            love.graphics.setColor(GREEN[1], GREEN[2], GREEN[3], 0.9)
            love.graphics.printf("Next: " .. def.levels[level + 1], x + 130, ry + 78, w - 340, "left")
        end

        -- the button on the right
        local bx, by, bw, bh = x + w - 190, ry + 28, 130, 46
        if level >= Spells.MAX_LEVEL then
            love.graphics.setColor(1, 1, 1, 0.5)
            love.graphics.printf("Max level", bx, by + 14, bw, "center")
        else
            local price = Spells.cost(id, level, level + 1)
            local can = slime >= price
            love.graphics.setColor(GREEN[1] * 0.4, GREEN[2] * 0.4, GREEN[3] * 0.4, can and 1 or 0.35)
            love.graphics.rectangle("fill", bx, by, bw, bh, 6, 6)
            love.graphics.setColor(GREEN[1], GREEN[2], GREEN[3], can and 1 or 0.4)
            love.graphics.rectangle("line", bx, by, bw, bh, 6, 6)
            love.graphics.setColor(1, 1, 1, can and 1 or 0.5)
            love.graphics.printf(level == 0 and "Craft" or "Level up", bx, by + 5, bw, "center")
            Slimes.drawGlob(bx + bw / 2 - 16, by + 34, 14)
            love.graphics.print(tostring(price), bx + bw / 2 - 4, by + 26)
            table.insert(buttons, { x = bx, y = by, w = bw, h = bh, code = Spells.code(id, level + 1) })
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- A click: the code of the purchase it made, or nil
function Spellbook.click(player, mx, my)
    for _, b in ipairs(buttons) do
        if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
            local id = Spells.order[math.floor(b.code / 10)]
            if Spells.buy(id, b.code % 10) then return b.code end
        end
    end
end

return Spellbook
