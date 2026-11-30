-- The skill tree shown on the pause screen: the class's active skills on the left and
-- its mastery tree on the right, gold where taken. Hovering over either describes it
-- in the panel along the bottom.

local Skills = require 'skills'
local MasteryTree = require 'masterytree'
local RewardPick = require 'rewardpick'

local Progression = {}

local LIST_W = 236                  -- the active skill column
local ROW_H, ROW_GAP = 40, 6
local PANEL_H = 104                 -- the description along the bottom

local GOLD = { 1, 0.82, 0.25 }
local DIM = { 0.4, 0.4, 0.48 }
local TEXT = { 1, 1, 1 }
local FADED = { 0.6, 0.6, 0.68 }
local LOCKED = { 1, 0.5, 0.45 }
local TAKEN_FILL = { 0.32, 0.25, 0.08 }
local OPEN_FILL = { 0.15, 0.15, 0.21 }
local HOVER_FILL = { 0.22, 0.22, 0.3 }

local STARTS = { wand = "Wand", gun = "Gun", bow = "Bow", sword = "Sword", fists = "Fists", focus = "Focus", scepter = "Scepter", hammer = "Hammer" }

local titleFont, textFont, smallFont

local function fonts()
    if titleFont then return end
    titleFont = love.graphics.newFont(18)
    textFont = love.graphics.newFont(14)
    smallFont = love.graphics.newFont(13)
end

local function color(c, alpha)
    love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
end

-- Every active skill the class can learn, in list order (masteries left out)
local function classActives(player)
    local defs, seen = {}, {}
    for _, group in ipairs(player.class.skillGroups) do
        for _, def in ipairs(Skills.list) do
            if def.type == "active" and not def.mastery and not seen[def.id] and Skills.inGroup(def, group) then
                seen[def.id] = true
                table.insert(defs, def)
            end
        end
    end
    return defs
end

local function inside(mx, my, x, y, w, h)
    return mx >= x and mx <= x + w and my >= y and my <= y + h
end

-- The left column. Returns the hovered skill's def, if any.
local function drawActives(player, x, y, height, learned, mx, my)
    love.graphics.setFont(titleFont)
    color(TEXT)
    love.graphics.print("Active skills", x, y)
    love.graphics.setFont(smallFont)
    color(FADED)
    love.graphics.print("Starting weapon: " .. (STARTS[player.startWeapon] or player.startWeapon), x, y + 24)

    local defs = classActives(player)
    local top = y + 46
    local rowH = math.min(ROW_H, math.floor((height - 46) / math.max(1, #defs)) - ROW_GAP)
    local hovered
    for i, def in ipairs(defs) do
        local ry = top + (i - 1) * (rowH + ROW_GAP)
        local have = learned[def.id]
        local over = inside(mx, my, x, ry, LIST_W, rowH)
        if over then hovered = def end

        color(have and TAKEN_FILL or (over and HOVER_FILL or OPEN_FILL))
        love.graphics.rectangle("fill", x, ry, LIST_W, rowH, 6, 6)
        color(over and TEXT or (have and GOLD or DIM))
        love.graphics.setLineWidth(have and 2 or 1)
        love.graphics.rectangle("line", x, ry, LIST_W, rowH, 6, 6)
        love.graphics.setLineWidth(1)

        local card = RewardPick.skill(def)
        RewardPick.drawCardIcon(card, x + rowH / 2 + 2, ry + rowH / 2, rowH >= 36 and 1.5 or 1, rowH / 110,
            not have and { 0.5, 0.5, 0.55 }, TEXT)

        love.graphics.setFont(textFont)
        color(have and TEXT or FADED)
        love.graphics.print(def.name, x + rowH + 8, ry + rowH / 2 - textFont:getHeight() + 2)
        love.graphics.setFont(smallFont)
        color(have and GOLD or DIM)
        love.graphics.print(have and ("Learned  -  #" .. have.order) or "Not learned",
            x + rowH + 8, ry + rowH / 2 + 2)
    end
    return hovered
end

-- The panel along the bottom: what the hovered skill or mastery does
local function drawDescription(player, x, y, w, h, def, status, statusColor, note)
    color({ 0.08, 0.08, 0.12 }, 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 8, 8)
    color(GOLD, 0.5)
    love.graphics.rectangle("line", x, y, w, h, 8, 8)

    local tx, tw = x + 12, w - 24
    if not def then
        love.graphics.setFont(textFont)
        color(FADED)
        love.graphics.printf("Hover over a skill or mastery to see what it does. Gold is what you have taken.",
            tx, y + h / 2 - 8, tw, "center")
        return
    end

    -- name and status, then cooldown, weapon and tags, then what it does
    love.graphics.setFont(titleFont)
    color(statusColor)
    love.graphics.print(def.name, tx, y + 6)
    love.graphics.setFont(smallFont)
    color(statusColor, 0.85)
    love.graphics.print(status, tx + titleFont:getWidth(def.name) + 12, y + 11)

    local facts = {}
    if def.cooldown then table.insert(facts, "Cooldown " .. def.cooldown .. " s") end
    if def.weapon then table.insert(facts, def.weapon:sub(1, 1):upper() .. def.weapon:sub(2) .. " only") end
    if #def.tags > 0 then table.insert(facts, table.concat(def.tags, ", ")) end
    local top = y + 30
    if #facts > 0 then
        color(GOLD, 0.8)
        love.graphics.print(table.concat(facts, "  -  "), tx, top)
        top = top + smallFont:getHeight() + 4
    end

    color(TEXT)
    love.graphics.printf(def.desc, tx, top, tw, "left")
    local _, lines = smallFont:getWrap(def.desc, tw)
    if note then
        color(LOCKED)
        love.graphics.print(note, tx, top + #lines * smallFont:getHeight() + 2)
    end
end

-- Draws inside a box `width` wide and `height` tall whose usable area starts at (x, y)
function Progression.draw(player, x, y, width, height)
    fonts()
    local mx, my = love.mouse.getPosition()

    local learned = {}
    for order, entry in ipairs(player.skills) do
        learned[entry.id] = { entry = entry, order = order }
    end

    local contentH = height - PANEL_H - 12
    local listX = x + 14
    local hoveredSkill = drawActives(player, listX, y, contentH, learned, mx, my)

    -- the mastery tree, as large as fits beside the list
    local treeLeft = listX + LIST_W + 16
    local treeW = x + width - 14 - treeLeft
    local hoveredNode
    if player.class.masteries and #player.class.masteries > 0 then
        love.graphics.setFont(titleFont)
        color(TEXT)
        love.graphics.printf("Mastery tree", treeLeft, y, treeW, "center")
        local treeH = contentH - 28
        MasteryTree.prepare(player.class, function(id) return learned[id] ~= nil end)
        hoveredNode = MasteryTree.drawMini(function(id) return Skills.parentsMet(player, id) end,
            treeLeft + treeW / 2, y + 28 + treeH / 2, treeW, treeH, mx, my)
    end

    -- what is under the mouse
    local def, status, statusColor, note
    if hoveredSkill then
        def = hoveredSkill
        local have = learned[def.id]
        status = have and "Active - learned" or "Active - not learned"
        statusColor = have and GOLD or TEXT
    elseif hoveredNode then
        def = hoveredNode.def
        if hoveredNode.anchor then
            status, statusColor = "Your active skill", GOLD
        elseif hoveredNode.taken then
            status, statusColor = "Mastery - taken", GOLD
        elseif Skills.parentsMet(player, hoveredNode.id) then
            status, statusColor = "Mastery - available at a mastery round", { 0.5, 0.85, 1 }
        else
            status, statusColor = "Mastery - locked", TEXT
            local names = {}
            for _, p in ipairs(hoveredNode.parents) do table.insert(names, p.def.name) end
            if hoveredNode.closedBy then
                note = "Closed: you took " .. hoveredNode.closedBy .. "."
            elseif hoveredNode.needsSkill then
                note = "Learn the " .. hoveredNode.needsSkill .. " skill first."
            elseif #names > 0 then
                note = "Take " .. (#names == 1 and names[1]
                    or table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]) .. " first."
            end
        end
    end
    drawDescription(player, x + 14, y + height - PANEL_H, width - 28, PANEL_H, def, status, statusColor, note)
    love.graphics.setColor(1, 1, 1, 1)
end

return Progression
