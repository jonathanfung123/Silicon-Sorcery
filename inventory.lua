-- The pause screen's Inventory tab: the hero's four gear slots (weapon, helmet, chest,
-- leggings) laid out as they're worn, the pack of what they carry, and the details of the
-- item under the mouse. Click a packed item to equip it, a worn one to take it off. See
-- gear.lua.

local Gear = require 'gear'

local Inventory = {}

local SLOT = 64             -- a worn item's square
local CELL, CELL_GAP = 52, 8
local COLS = 4
local TIP_W = 196

-- Where everything goes: { slots = { slot -> { x, y } }, cells = { { x, y }, ... }, ... }
local function layout(x, y)
    local cx, top = x + 150, y + 54
    local left = cx - SLOT / 2
    return {
        top = top,
        slots = {
            helmet = { left, top },
            chest = { left, top + SLOT + 26 },
            legs = { left, top + 2 * (SLOT + 26) },
            weapon = { left - SLOT - 26, top + SLOT + 26 },
        },
        packX = x + 290, packY = top,
        tipX = x + 290 + COLS * (CELL + CELL_GAP) + 14,
    }
end

local function cellAt(l, i)
    local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
    return l.packX + col * (CELL + CELL_GAP), l.packY + 22 + row * (CELL + CELL_GAP)
end

local function inside(mx, my, x, y, size)
    return mx >= x and mx <= x + size and my >= y and my <= y + size
end

-- What is under the mouse: "slot", slot id, item; or "pack", index, item; or nil
local function under(player, l, mx, my)
    for _, s in ipairs(Gear.SLOTS) do
        local p = l.slots[s.id]
        if inside(mx, my, p[1], p[2], SLOT) then return "slot", s.id, Gear.equipped(player, s.id) end
    end
    for i = 1, Gear.PACK_SIZE do
        local cx, cy = cellAt(l, i)
        if inside(mx, my, cx, cy, CELL) then return "pack", i, player.pack and player.pack[i] end
    end
end

-- An item's details: name, tier and slot, its affixes, and who can wield it
local function drawTip(player, item, x, y, font)
    local c = Gear.color(item)
    local tier = Gear.TIERS[item.tier]
    local base = Gear.BASES[item.base]
    local lines = {}
    for _, a in ipairs(item.affixes) do lines[#lines + 1] = Gear.affixText(a) end
    local flavour = Gear.flavour(item)
    local h = 62 + #lines * 18 + (flavour and 36 or 0) + (Gear.restriction(item) and 20 or 0)
    love.graphics.setColor(0.08, 0.09, 0.14, 0.96)
    love.graphics.rectangle("fill", x, y, TIP_W, h, 6, 6)
    love.graphics.setColor(c[1], c[2], c[3], 0.9)
    love.graphics.rectangle("line", x, y, TIP_W, h, 6, 6)
    love.graphics.setFont(font)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.printf(Gear.name(item), x + 10, y + 8, TIP_W - 20, "left")
    local slotName
    for _, s in ipairs(Gear.SLOTS) do if s.id == base.slot then slotName = s.name end end
    love.graphics.setColor(1, 1, 1, 0.5)
    love.graphics.print(tier.name .. " " .. slotName:lower(), x + 10, y + 26)
    local ly = y + 50
    love.graphics.setColor(0.55, 0.75, 1, 1)
    for _, line in ipairs(lines) do
        love.graphics.print(line, x + 10, ly)
        ly = ly + 18
    end
    if flavour then
        love.graphics.setColor(1, 1, 1, 0.6)
        love.graphics.printf(flavour, x + 10, ly, TIP_W - 20, "left")
        ly = ly + 36
    end
    local only = Gear.restriction(item)
    if only then
        if Gear.fits(player, item) then love.graphics.setColor(1, 1, 1, 0.45)
        else love.graphics.setColor(1, 0.4, 0.4, 1) end
        love.graphics.print(only, x + 10, ly)
    end
end

function Inventory.draw(player, x, y, w, h, font)
    local l = layout(x, y)
    local mx, my = love.mouse.getPosition()
    local kind, key, hovered = under(player, l, mx, my)

    love.graphics.setFont(font)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("What you wield and wear.", x, y, w, "center")
    love.graphics.setColor(1, 1, 1, 0.5)
    love.graphics.printf("Click an item in your pack to equip it, or a worn one to take it off.", x, y + 20, w, "center")

    -- worn
    for _, s in ipairs(Gear.SLOTS) do
        local p = l.slots[s.id]
        local item = Gear.equipped(player, s.id)
        Gear.drawFrame(item, p[1], p[2], SLOT, kind == "slot" and key == s.id and item)
        if item then
            Gear.drawIcon(item, p[1] + SLOT / 2, p[2] + SLOT / 2, 40)
        else
            Gear.drawEmpty(s.id, p[1] + SLOT / 2, p[2] + SLOT / 2, 40)
        end
        love.graphics.setColor(1, 1, 1, 0.55)
        love.graphics.printf(s.name, p[1] - 20, p[2] + SLOT + 4, SLOT + 40, "center")
    end

    -- what the gear gives, under the slots
    local bonus = player.gearBonus or {}
    local given = {}
    if (bonus.maxHp or 0) ~= 0 then given[#given + 1] = "+" .. bonus.maxHp .. " Maximum Life" end
    if (bonus.defense or 0) ~= 0 then given[#given + 1] = "+" .. bonus.defense .. " Defense" end
    if (bonus.magicPower or 0) ~= 0 then given[#given + 1] = "+" .. bonus.magicPower .. " Magic Power" end
    if (bonus.attackSpeed or 0) ~= 0 then given[#given + 1] = string.format("+%d%% Attack Speed", math.floor(bonus.attackSpeed * 100 + 0.5)) end
    if (bonus.increasedMoveSpeed or 0) ~= 0 then given[#given + 1] = string.format("+%d%% Movement Speed", math.floor(bonus.increasedMoveSpeed * 100 + 0.5)) end
    local gy = l.top + 3 * SLOT + 2 * 26 + 34
    love.graphics.setColor(1, 1, 1, 0.45)
    love.graphics.print("From your gear", x + 40, gy)
    love.graphics.setColor(0.55, 0.75, 1, 1)
    if #given == 0 then
        love.graphics.setColor(1, 1, 1, 0.3)
        love.graphics.print("Nothing yet", x + 40, gy + 20)
    end
    for i, line in ipairs(given) do love.graphics.print(line, x + 40, gy + 2 + i * 18) end

    -- carried
    local pack = player.pack or {}
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.print("Pack  " .. #pack .. " / " .. Gear.PACK_SIZE, l.packX, l.packY)
    for i = 1, Gear.PACK_SIZE do
        local cx, cy = cellAt(l, i)
        local item = pack[i]
        Gear.drawFrame(item, cx, cy, CELL, kind == "pack" and key == i and item)
        if item then
            Gear.drawIcon(item, cx + CELL / 2, cy + CELL / 2, 32, Gear.fits(player, item) and 1 or 0.4)
        end
    end

    if hovered then drawTip(player, hovered, l.tipX, l.top, font) end
    love.graphics.setColor(1, 1, 1, 1)
end

-- A click on the tab: equips or takes off what was clicked, and returns its code (see
-- Gear.applyCode) to note for a replay or a partner, or nil. With `noApply` it only
-- returns the code, for a game online, where it happens in the next step.
function Inventory.click(player, x, y, mx, my, noApply)
    local kind, key, item = under(player, layout(x, y), mx, my)
    if not item then return nil end
    local code = kind == "slot" and Gear.unequipCode(key) or Gear.equipCode(item.uid)
    if noApply then return code end
    if Gear.applyCode(player, code) then return code end
end

return Inventory
