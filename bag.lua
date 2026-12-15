-- The pause screen's Bag tab: every material the hero has, how many, how rare, and where
-- it drops. Materials not found yet show as a dark shape.

local Loot = require 'loot'

local Bag = {}

local COLS, CELL_W, CELL_H, GAP = 3, 232, 66, 6

function Bag.draw(player, x, y, w, h, font)
    love.graphics.setFont(font)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("Monsters drop materials where they fall. Walk over them to pick them up.", x, y, w, "center")

    local total, kinds = 0, 0
    for _, id in ipairs(Loot.order) do
        local n = Loot.count(player, id)
        total, kinds = total + n, kinds + (n > 0 and 1 or 0)
    end
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.printf(kinds .. " of " .. #Loot.order .. " kinds found, " .. total .. " in all", x, y + 22, w, "center")

    local left = x + (w - (COLS * CELL_W + (COLS - 1) * GAP)) / 2
    local top = y + 54
    for i, id in ipairs(Loot.order) do
        local def = Loot.defs[id]
        local n = Loot.count(player, id)
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        local cx, cy = left + col * (CELL_W + GAP), top + row * (CELL_H + GAP)
        local c = Loot.RARITY[def.rarity].color
        local known = n > 0
        love.graphics.setColor(0.16, 0.18, 0.26, 1)
        love.graphics.rectangle("fill", cx, cy, CELL_W, CELL_H, 6, 6)
        love.graphics.setColor(c[1], c[2], c[3], known and 0.8 or 0.2)
        love.graphics.rectangle("line", cx, cy, CELL_W, CELL_H, 6, 6)
        -- its picture, or a dark one for what has not been found
        if known then
            Loot.drawIcon(id, cx + 32, cy + CELL_H / 2, 40)
        else
            love.graphics.setColor(0, 0, 0, 1)
            love.graphics.draw(Loot.picture(id), cx + 32, cy + CELL_H / 2, 0, 5, 5, 4, 4)
        end
        love.graphics.setColor(known and c[1] or 0.5, known and c[2] or 0.5, known and c[3] or 0.55, 1)
        love.graphics.print(known and def.name or "???", cx + 66, cy + 8)
        love.graphics.setColor(1, 1, 1, known and 0.7 or 0.35)
        love.graphics.printf(known and def.text or "Not found yet.", cx + 66, cy + 26, CELL_W - 74, "left")
        love.graphics.setColor(1, 1, 1, 0.4)
        love.graphics.printf(def.from, cx + 66, cy + 46, CELL_W - 74, "left")
        love.graphics.setColor(1, 1, 1, known and 1 or 0.3)
        love.graphics.printf("x" .. n, cx + CELL_W - 60, cy + 8, 52, "right")
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Bag
