-- The pause screen's Controls tab: which active skill is on which button. Click a skill,
-- then click the button it should go to (or press that button's key). Whatever was there
-- swaps over. Each skill entry keeps its button in `slot`, so a new run starts afresh.

local Skills = require 'skills'

local Loadout = {}

local ROW_W, ROW_H, ROW_GAP = 420, 54, 10
local GOLD = { 1, 0.82, 0.25 }

local rows = {}         -- slot -> where its row was last drawn
local selected          -- the slot being moved, or nil
local icons = {}

function Loadout.reset()
    rows, selected = {}, nil
end

local function inSlot(actives, slot)
    for _, s in ipairs(actives) do
        if s.slot == slot then return s end
    end
end

local function move(actives, from, to)
    local moving, there = inSlot(actives, from), inSlot(actives, to)
    if moving then moving.slot = to end
    if there then there.slot = from end
    selected = nil
end

-- A left click. `actives` are the player's active skill entries.
function Loadout.click(actives, x, y)
    for slot, r in pairs(rows) do
        if x >= r.x and x <= r.x + ROW_W and y >= r.y and y <= r.y + ROW_H then
            if selected == slot then selected = nil
            elseif selected then move(actives, selected, slot)
            elseif inSlot(actives, slot) then selected = slot end
            return
        end
    end
    selected = nil
end

-- `slot` is the button whose key was pressed
function Loadout.key(actives, slot)
    if selected then move(actives, selected, slot) end
end

local function icon(id)
    if icons[id] == nil then
        local path = "sprites/icons/skill_" .. id .. ".png"
        icons[id] = love.filesystem.getInfo(path) and love.graphics.newImage(path) or false
        if icons[id] then icons[id]:setFilter("nearest", "nearest") end
    end
    return icons[id]
end

-- `labels` names each button, one for every slot
function Loadout.draw(actives, labels, x, y, w)
    local left = x + (w - ROW_W) / 2
    local mx, my = love.mouse.getPosition()
    local font = love.graphics.getFont()

    love.graphics.setColor(1, 1, 1, 0.85)
    local help = selected and "Now click a button below, or press its key. Click again to cancel."
        or "Click a skill, then the button you want it on."
    love.graphics.printf(help, x, y, w, "center")

    for slot, label in ipairs(labels) do
        local ry = y + 28 + (slot - 1) * (ROW_H + ROW_GAP)
        rows[slot] = { x = left, y = ry }
        local over = mx >= left and mx <= left + ROW_W and my >= ry and my <= ry + ROW_H
        local s = inSlot(actives, slot)

        love.graphics.setColor(0.25, 0.55, 0.9, selected == slot and 0.55 or over and 0.3 or 0.12)
        love.graphics.rectangle("fill", left, ry, ROW_W, ROW_H, 6, 6)
        if selected == slot then love.graphics.setColor(GOLD)
        else love.graphics.setColor(1, 1, 1, over and 0.9 or 0.4) end
        love.graphics.rectangle("line", left, ry, ROW_W, ROW_H, 6, 6)

        local textY = ry + (ROW_H - font:getHeight()) / 2
        love.graphics.setColor(GOLD)
        love.graphics.print(label, left + 16, textY)
        if s then
            local def, image = Skills.byId[s.id], icon(s.id)
            love.graphics.setColor(1, 1, 1, 1)
            if image then
                love.graphics.draw(image, left + 110, ry + (ROW_H - 36) / 2, 0, 36 / image:getWidth(), 36 / image:getHeight())
            end
            love.graphics.print(def.name, left + 160, textY)
        else
            love.graphics.setColor(1, 1, 1, 0.35)
            love.graphics.print("(empty)", left + 160, textY)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Loadout
