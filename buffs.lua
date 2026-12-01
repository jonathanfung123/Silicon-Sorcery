-- The status bar in the top left corner: an icon for each buff the player has right now,
-- with the debuffs (monster effects and the like) on a second row. Hovering over an icon
-- shows what it does. Relics and boons aren't shown: only what comes from skills, golems,
-- auras and effects.
--
-- Modules register what they can show with Buffs.add(fn). `fn(player)` returns a list of
-- entries (or nil), each:
--   { name, text, icon, color, time = seconds left, count = stacks, debuff = true }
-- `icon` names a RewardPick icon; time, count and debuff are optional.
-- This module requires nothing when it loads, so any module can register with it;
-- rewardpick.lua is fetched when drawing.

local Buffs = {}

local SIZE = 30                 -- each icon's box
local GAP = 4
local ROW_GAP = 6
local ICON_SCALE = 0.3          -- RewardPick icons are about 40 in radius at scale 1
local TIP_WIDTH = 240

local providers = {}
local hotspots = {}             -- where the icons were last drawn, for hovering

function Buffs.add(fn)
    table.insert(providers, fn)
end

-- Every buff and debuff right now, as two lists
function Buffs.list(player)
    local buffs, debuffs = {}, {}
    for _, fn in ipairs(providers) do
        for _, entry in ipairs(fn(player) or {}) do
            table.insert(entry.debuff and debuffs or buffs, entry)
        end
    end
    return buffs, debuffs
end

local function drawIcon(entry, x, y, font)
    local c = entry.color or { 1, 1, 1 }
    love.graphics.setColor(0.06, 0.06, 0.09, 0.85)
    love.graphics.rectangle("fill", x, y, SIZE, SIZE, 4, 4)
    -- a green rim for a buff, a red one for a debuff
    if entry.debuff then love.graphics.setColor(0.9, 0.25, 0.25, 0.9)
    else love.graphics.setColor(0.45, 0.85, 0.45, 0.9) end
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x, y, SIZE, SIZE, 4, 4)
    love.graphics.setLineWidth(1)

    require('rewardpick').drawIcon(entry.icon, c, x + SIZE / 2, y + SIZE / 2, ICON_SCALE)

    love.graphics.setFont(font)
    local function label(text, lx, ly, align)
        love.graphics.setColor(0, 0, 0, 0.9)
        love.graphics.printf(text, lx + 1, ly + 1, SIZE - 2, align)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf(text, lx, ly, SIZE - 2, align)
    end
    if entry.count and entry.count > 1 then label(tostring(entry.count), x, y - 1, "right") end
    if entry.time then label(math.ceil(entry.time - 1e-6) .. "s", x + 1, y + SIZE - font:getHeight(), "center") end
end

local function drawRow(entries, x, y, font)
    for i, entry in ipairs(entries) do
        local ix = x + (i - 1) * (SIZE + GAP)
        drawIcon(entry, ix, y, font)
        table.insert(hotspots, { x = ix, y = y, entry = entry })
    end
end

-- Draws the bar with its top left at (x, y). Returns the height used.
function Buffs.draw(player, x, y, font)
    hotspots = {}
    local buffs, debuffs = Buffs.list(player)
    local top = y
    if #buffs > 0 then
        drawRow(buffs, x, y, font)
        y = y + SIZE + ROW_GAP
    end
    if #debuffs > 0 then
        drawRow(debuffs, x, y, font)
        y = y + SIZE + ROW_GAP
    end
    love.graphics.setColor(1, 1, 1, 1)
    return y - top
end

-- The description of the icon under the mouse, if any. Draw it last, over everything.
function Buffs.drawTooltip(font, screenWidth, screenHeight)
    local mx, my = love.mouse.getPosition()     -- already in game coordinates (see screen.lua)
    for _, spot in ipairs(hotspots) do
        if mx >= spot.x and mx < spot.x + SIZE and my >= spot.y and my < spot.y + SIZE then
            local e = spot.entry
            love.graphics.setFont(font)
            local lineH = font:getHeight()
            local _, lines = font:getWrap(e.text or "", TIP_WIDTH - 16)
            local h = 12 + lineH + 4 + #lines * lineH
            local tx = math.min(spot.x, screenWidth - TIP_WIDTH - 4)
            local ty = spot.y + SIZE + 6
            if ty + h > screenHeight then ty = spot.y - h - 6 end
            love.graphics.setColor(0.05, 0.05, 0.08, 0.92)
            love.graphics.rectangle("fill", tx, ty, TIP_WIDTH, h, 5, 5)
            love.graphics.setColor(1, 1, 1, 0.35)
            love.graphics.rectangle("line", tx, ty, TIP_WIDTH, h, 5, 5)
            local c = e.debuff and { 1, 0.5, 0.45 } or e.color or { 1, 1, 1 }
            love.graphics.setColor(c[1], c[2], c[3], 1)
            love.graphics.print(e.name, tx + 8, ty + 6)
            love.graphics.setColor(0.92, 0.92, 0.95, 1)
            love.graphics.printf(e.text or "", tx + 8, ty + 6 + lineH + 4, TIP_WIDTH - 16, "left")
            love.graphics.setColor(1, 1, 1, 1)
            return
        end
    end
end

return Buffs
