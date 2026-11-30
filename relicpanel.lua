-- The relics you hold, on the pause screen: each with its picture, and its effect
-- on hover. Names are listed while they fit; a long collection becomes icons only.

local Relics = require 'relics'
local RewardPick = require 'rewardpick'

local RelicPanel = {}

local COMMON = { 0.92, 0.92, 0.95 }

-- name -> { relic, rarity }, since the player keeps the names
local known
local function find(name)
    if not known then
        known = { [Relics.placeholder.name] = { relic = Relics.placeholder, rarity = { name = "Worthless" } } }
        for _, rarity in ipairs(Relics.rarities) do
            for _, relic in ipairs(Relics.pool[rarity.id]) do
                known[relic.name] = { relic = relic, rarity = rarity }
            end
        end
    end
    return known[name]
end

-- One entry per relic, in the order found; Ancient Scrap piles up
local function collect(names)
    local list, at = {}, {}
    for _, name in ipairs(names) do
        if at[name] then
            at[name].count = at[name].count + 1
        else
            local info = find(name)
            if info then
                at[name] = { relic = info.relic, rarity = info.rarity, count = 1 }
                table.insert(list, at[name])
            end
        end
    end
    return list
end

-- The layouts, roomiest first: { cell width, cell height, icon scale, with names }
local function layout(count, width, height)
    local layouts = { { math.floor(width / 3), 30, 1, true }, { 38, 38, 1.5, false }, { 26, 26, 1, false } }
    for _, l in ipairs(layouts) do
        local columns = math.floor(width / l[1])
        if math.ceil(count / columns) * l[2] <= height then return l, columns end
    end
    local last = layouts[#layouts]
    return last, math.floor(width / last[1])
end

local function tooltip(entry, mx, my, font)
    local w = 230
    local name = entry.relic.name .. (entry.count > 1 and "  x" .. entry.count or "")
    local _, effect = font:getWrap(entry.relic.effect, w - 16)
    local line = font:getHeight()
    local h = (2 + #effect) * line + 14
    local x = math.max(4, math.min(mx + 12, love.graphics.getWidth() - w - 4))
    local y = my - h - 8
    if y < 4 then y = my + 18 end

    local color = entry.rarity.color or COMMON
    love.graphics.setColor(0.05, 0.05, 0.09, 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 6, 6)
    love.graphics.setColor(color[1], color[2], color[3], 1)
    love.graphics.rectangle("line", x, y, w, h, 6, 6)
    love.graphics.print(name, x + 8, y + 6)
    love.graphics.setColor(0.65, 0.65, 0.7, 1)
    love.graphics.print(entry.rarity.name .. " relic", x + 8, y + 6 + line)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(entry.relic.effect, x + 8, y + 8 + 2 * line, w - 16)
end

-- Draws in the box given. Returns a function that draws the hovered relic's
-- tooltip, to call after everything else so it sits on top.
function RelicPanel.draw(names, x, y, width, height, mx, my)
    local font = love.graphics.getFont()
    love.graphics.setColor(0.6, 0.85, 1, 1)
    love.graphics.print("Relics (" .. #names .. ")", x, y)
    y, height = y + 18, height - 18

    local list = collect(names)
    if #list == 0 then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.print("(none yet)", x, y)
        return function() end
    end

    local l, columns = layout(#list, width, height)
    local cw, ch, scale, named = l[1], l[2], l[3], l[4]
    local size = 24 * scale
    local hovered
    for i, entry in ipairs(list) do
        local cx = x + (i - 1) % columns * cw
        local cy = y + math.floor((i - 1) / columns) * ch
        local over = mx >= cx and mx < cx + cw - 2 and my >= cy and my < cy + ch - 2
        if over then hovered = entry end

        local color = entry.rarity.color or COMMON
        local boxW = named and cw - 4 or cw - 2
        love.graphics.setColor(color[1], color[2], color[3], over and 0.28 or 0.09)
        love.graphics.rectangle("fill", cx, cy, boxW, ch - 2, 4, 4)
        love.graphics.setColor(color[1], color[2], color[3], over and 1 or 0.45)
        love.graphics.rectangle("line", cx, cy, boxW, ch - 2, 4, 4)

        local art = RewardPick.picture(entry.relic.id)
        if art then
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(art, cx + math.floor((ch - 2 - size) / 2), cy + math.floor((ch - 2 - size) / 2), 0, scale, scale)
        end
        local count = entry.count > 1 and " x" .. entry.count or ""
        if named then
            local tx, tw = cx + ch, boxW - ch - 2
            local text = entry.relic.name .. count
            local _, lines = font:getWrap(text, tw)
            love.graphics.setColor(color[1], color[2], color[3], 1)
            local shrink = #lines > 1 and tw / font:getWidth(text) or 1     -- long names squeeze in
            love.graphics.print(text, tx, cy + (ch - 2 - font:getHeight() * shrink) / 2, 0, shrink, shrink)
        elseif count ~= "" then
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.print(entry.count, cx + boxW - font:getWidth(entry.count) - 2, cy + ch - 2 - font:getHeight())
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
    return function()
        if hovered then tooltip(hovered, mx, my, font) end
        love.graphics.setColor(1, 1, 1, 1)
    end
end

return RelicPanel
