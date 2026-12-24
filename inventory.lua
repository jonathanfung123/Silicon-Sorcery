-- The pause screen's Inventory tab: the hero's gear slots (weapon, trinket, helmet, chest,
-- leggings, boots and two rings) laid out as they're worn, the pack of what they carry, and
-- the details of the item under the mouse. Items are dragged: onto their slot to equip them, into the pack to
-- take them off, or to another place in the pack. A click without dragging picks an item up
-- and the next click puts it down. See gear.lua.

local Gear = require 'gear'

local Inventory = {}

local SLOT = 64             -- a worn item's square
local RING = 44             -- a ring's, smaller
local CELL, CELL_GAP = 52, 8
local COLS = 4
local TIP_W = 208
local DRAG = 6              -- how far the mouse moves before a press is a drag, not a click
local DOUBLE = 0.4          -- seconds between a double click's presses

-- The item being moved: { from = "slot" or "pack", key = slot id or pack index, item,
-- x, y = where it was picked up, at = when, carried = true once let go of without dragging }
local held

-- Where everything goes: { slots = { slot -> { x, y, w, h } }, packX, packY, ... }. Down the
-- middle as worn: helmet, chest, leggings, boots; the weapon in one hand beside the chest and
-- the trinket in the other, and under each a ring.
local function layout(x, y)
    local cx, top = x + 150, y + 54
    local left = cx - SLOT / 2
    local step = SLOT + 26
    local side = SLOT + 26                                  -- from the middle column to a hand
    local ringY = top + 2 * step + 10                       -- beside the leggings
    return {
        top = top,
        slots = {
            helmet = { left, top, SLOT, SLOT },
            chest = { left, top + step, SLOT, SLOT },
            legs = { left, top + 2 * step, SLOT, SLOT },
            boots = { left, top + 3 * step, SLOT, SLOT },
            weapon = { left - side, top + step, SLOT, SLOT },
            trinket = { left + side, top + step, SLOT, SLOT },
            ring1 = { left - side + (SLOT - RING) / 2, ringY, RING, RING },
            ring2 = { left + side + (SLOT - RING) / 2, ringY, RING, RING },
        },
        packX = x + 290, packY = top,
        tipX = x + 290 + COLS * (CELL + CELL_GAP) + 14,
    }
end

local function cellAt(l, i)
    local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
    return l.packX + col * (CELL + CELL_GAP), l.packY + 22 + row * (CELL + CELL_GAP)
end

local function inside(mx, my, x, y, w, h)
    return mx >= x and mx <= x + w and my >= y and my <= y + (h or w)
end

-- What is under the mouse: "slot", slot id, item; or "pack", index, item; or nil
local function under(player, l, mx, my)
    for _, s in ipairs(Gear.SLOTS) do
        local p = l.slots[s.id]
        if inside(mx, my, p[1], p[2], p[3], p[4]) then return "slot", s.id, Gear.equipped(player, s.id) end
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
    local armor = Gear.armor(item)
    local h = 62 + (armor and 20 or 0) + #lines * 18 + (flavour and 36 or 0) + (Gear.restriction(item) and 20 or 0)
    love.graphics.setColor(0.08, 0.09, 0.14, 0.96)
    love.graphics.rectangle("fill", x, y, TIP_W, h, 6, 6)
    love.graphics.setColor(c[1], c[2], c[3], 0.9)
    love.graphics.rectangle("line", x, y, TIP_W, h, 6, 6)
    love.graphics.setFont(font)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.printf(Gear.name(item), x + 10, y + 8, TIP_W - 20, "left")
    love.graphics.setColor(1, 1, 1, 0.5)
    love.graphics.print(tier.name .. " " .. Gear.KIND_NAMES[base.slot], x + 10, y + 26)
    local ly = y + 50
    if armor then       -- the item's own armor, with its affixes counted in
        love.graphics.setColor(1, 1, 1, 0.85)
        love.graphics.print("Armor: " .. armor, x + 10, ly - 4)
        ly = ly + 20
    end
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
    love.graphics.printf("Drag an item onto its slot or double-click it to equip it. Drag it into your pack to take it off.", x, y + 20, w, "center")
    -- the slots the held item could go in
    local function target(slot)
        return held and Gear.accepts(slot, held.item) and Gear.fits(player, held.item)
            and not (held.from == "slot" and held.key == slot)
    end

    -- worn
    for _, s in ipairs(Gear.SLOTS) do
        local p = l.slots[s.id]
        local pw, ph = p[3], p[4]
        local item = Gear.equipped(player, s.id)
        local lifted = held and held.from == "slot" and held.key == s.id
        Gear.drawFrame(item, p[1], p[2], pw, (kind == "slot" and key == s.id and item and not held) or target(s.id), ph)
        if target(s.id) then        -- where the held item would go
            local c = Gear.color(held.item)
            love.graphics.setColor(c[1], c[2], c[3], 0.25 + 0.1 * math.sin(love.timer.getTime() * 6))
            love.graphics.rectangle("fill", p[1], p[2], pw, ph, 5, 5)
        end
        local icon = math.min(pw, ph) * (ph < pw and 0.95 or 0.62)
        if item then
            Gear.drawIcon(item, p[1] + pw / 2, p[2] + ph / 2, icon, lifted and 0.25 or 1)
        else
            Gear.drawEmpty(s.id, p[1] + pw / 2, p[2] + ph / 2, icon)
        end
        love.graphics.setColor(1, 1, 1, 0.55)
        love.graphics.printf(s.name, p[1] - 20, p[2] + ph + 3, pw + 40, "center")
    end

    -- what the gear gives, under the pack
    local bonus = player.gearBonus or {}
    local given = {}
    if (bonus.maxHp or 0) ~= 0 then given[#given + 1] = "+" .. bonus.maxHp .. " Maximum Life" end
    if (bonus.defense or 0) ~= 0 then given[#given + 1] = "+" .. bonus.defense .. " Armor" end
    if (bonus.regen or 0) ~= 0 then given[#given + 1] = "+" .. bonus.regen .. " Life Regen per second" end
    if (bonus.magicPower or 0) ~= 0 then given[#given + 1] = "+" .. bonus.magicPower .. " Magic Power" end
    if (bonus.attackSpeed or 0) ~= 0 then given[#given + 1] = string.format("+%d%% Attack Speed", math.floor(bonus.attackSpeed * 100 + 0.5)) end
    if (bonus.increasedMoveSpeed or 0) ~= 0 then given[#given + 1] = string.format("+%d%% Movement Speed", math.floor(bonus.increasedMoveSpeed * 100 + 0.5)) end
    local gy = l.packY + 22 + 4 * (CELL + CELL_GAP) + 14
    love.graphics.setColor(1, 1, 1, 0.45)
    love.graphics.print("From your gear", l.packX, gy)
    love.graphics.setColor(0.55, 0.75, 1, 1)
    if #given == 0 then
        love.graphics.setColor(1, 1, 1, 0.3)
        love.graphics.print("Nothing yet", l.packX, gy + 20)
    end
    for i, line in ipairs(given) do love.graphics.print(line, l.packX, gy + 2 + i * 18) end

    -- carried
    local pack = player.pack or {}
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.print("Pack  " .. #pack .. " / " .. Gear.PACK_SIZE, l.packX, l.packY)
    for i = 1, Gear.PACK_SIZE do
        local cx, cy = cellAt(l, i)
        local item = pack[i]
        local lifted = held and held.from == "pack" and held.key == i
        Gear.drawFrame(item, cx, cy, CELL, kind == "pack" and key == i and (item or held))
        if item then
            Gear.drawIcon(item, cx + CELL / 2, cy + CELL / 2, 32,
                lifted and 0.25 or Gear.fits(player, item) and 1 or 0.4)
        end
    end

    if held then        -- the item in hand, on the mouse
        local size = 46
        Gear.drawFrame(held.item, mx - size / 2, my - size / 2, size)
        Gear.drawIcon(held.item, mx, my, 32)
    elseif hovered then
        drawTip(player, hovered, l.tipX, l.top, font)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- What dropping the held item at (mx, my) does, as codes (see Gear.applyCode), in order
local function dropCodes(player, l, mx, my)
    local kind, key, target = under(player, l, mx, my)
    local item = held.item
    local pack = player.pack or {}
    if held.from == "pack" then
        if kind == "slot" and Gear.accepts(key, item) and Gear.fits(player, item) then
            return { Gear.equipCode(item.uid, key) }    -- what was worn takes its place in the pack
        elseif kind == "pack" and key ~= held.key then
            return { Gear.moveCode(held.key, key) }
        end
    elseif kind == "slot" then          -- a worn ring onto the other ring's slot
        if key ~= held.key and Gear.accepts(key, item) and #pack < Gear.PACK_SIZE then
            -- off into the pack, on in the other slot (what was there goes into the pack in
            -- its place), and that one back on where the first was
            local codes = { Gear.unequipCode(held.key), Gear.equipCode(item.uid, key) }
            if target then codes[3] = Gear.equipCode(target.uid, held.key) end
            return codes
        end
    elseif kind == "pack" then          -- a worn item into the pack
        if target and Gear.accepts(held.key, target) and Gear.fits(player, target) then
            return { Gear.equipCode(target.uid, held.key) }     -- swapped with the one dropped on
        elseif #pack < Gear.PACK_SIZE then
            local codes = { Gear.unequipCode(held.key) }    -- onto the end of the pack...
            if key <= #pack then codes[2] = Gear.moveCode(#pack + 1, key) end   -- ...then where it was dropped
            return codes
        end
    end
    return {}
end

-- Drops the held item at (mx, my). Does what that means unless `noApply` (online, where it
-- happens in the next step) and returns the codes to note for a replay or a partner.
local function drop(player, x, y, mx, my, noApply)
    local codes = dropCodes(player, layout(x, y), mx, my)
    held = nil
    if noApply then return codes end
    local done = {}
    for _, code in ipairs(codes) do
        if Gear.applyCode(player, code) then done[#done + 1] = code end
    end
    return done
end

-- The mouse pressed on the tab, the box's content at (x, y): picks an item up, or puts
-- down the one carried. Returns codes as `drop` does, or nil.
function Inventory.press(player, x, y, mx, my, noApply)
    if held then
        if not held.carried then return nil end
        -- a double click: a packed item is equipped, a worn one taken off
        local kind, key = under(player, layout(x, y), mx, my)
        if kind == held.from and key == held.key and love.timer.getTime() - held.at < DOUBLE then
            local code = held.from == "pack" and Gear.equipCode(held.item.uid) or Gear.unequipCode(held.key)
            held = nil
            if noApply then return { code } end
            return Gear.applyCode(player, code) and { code } or {}
        end
        return drop(player, x, y, mx, my, noApply)
    end
    local kind, key, item = under(player, layout(x, y), mx, my)
    if item then held = { from = kind, key = key, item = item, x = mx, y = my, at = love.timer.getTime() } end
end

-- The mouse let go: drops what was dragged, or after a click without dragging keeps it in
-- hand until the next click
function Inventory.release(player, x, y, mx, my, noApply)
    if not held or held.carried then return nil end
    if (mx - held.x) ^ 2 + (my - held.y) ^ 2 < DRAG * DRAG then
        held.carried = true
        return nil
    end
    return drop(player, x, y, mx, my, noApply)
end

-- Lets go of whatever is held, putting it back where it was
function Inventory.cancel()
    held = nil
end

return Inventory
