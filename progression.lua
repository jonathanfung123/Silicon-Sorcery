-- The skill tree shown on the pause screen: starting weapon, then the class's two
-- skill groups, their skills, and each skill's augments. The path taken is in gold.
 
local Skills = require 'skills'
 
local Progression = {}
 
local MAX_ROW_HEIGHT = 54
local COLUMN_ROOM = 388                         -- vertical room for a column's rows
local NODE_HEIGHT = 34
local SKILL_X, SKILL_WIDTH = 24, 160            -- relative to the column
local AUGMENT_X, AUGMENT_WIDTH, AUGMENT_GAP = 192, 39, 3
 
local GOLD = { 1, 0.82, 0.25 }
local DIM = { 0.4, 0.4, 0.48 }
local TEXT = { 1, 1, 1 }
local FADED = { 0.6, 0.6, 0.68 }
local TAKEN_FILL = { 0.32, 0.25, 0.08 }
local OPEN_FILL = { 0.15, 0.15, 0.21 }
 
local AUGMENT_KINDS = { "projectile", "damage", "area", "cooldown", "stat" }
local AUGMENT_NAMES = { projectile = "Proj", damage = "Dmg", area = "Size", cooldown = "CD", stat = "Boost" }
local STARTS = { wand = "Wand", gun = "Gun", bow = "Bow", sword = "Sword", fists = "Fists", focus = "Focus" }
-- skill groups are shown under the class they belong to
local GROUP_NAMES = { Cybernetic = "Gunslinger" }
 
local function color(c)
    love.graphics.setColor(c[1], c[2], c[3], 1)
end
 
local function line(taken, ...)
    color(taken and GOLD or DIM)
    love.graphics.setLineWidth(taken and 3 or 1)
    love.graphics.line(...)
    love.graphics.setLineWidth(1)
end
 
local function node(x, y, w, h, taken)
    color(taken and TAKEN_FILL or OPEN_FILL)
    love.graphics.rectangle("fill", x, y, w, h, 5, 5)
    color(taken and GOLD or DIM)
    love.graphics.setLineWidth(taken and 2 or 1)
    love.graphics.rectangle("line", x, y, w, h, 5, 5)
    love.graphics.setLineWidth(1)
end
 
local function label(text, x, y, w, taken, align)
    color(taken and TEXT or FADED)
    love.graphics.printf(text, x, y, w, align or "center")
end
 
-- A group's skills, in the order they are listed
local function groupSkills(group, kind)
    local defs = {}
    for _, def in ipairs(Skills.list) do
        if Skills.inGroup(def, group) and (not kind or def.type == kind) then table.insert(defs, def) end
    end
    return defs
end
 
-- One group's skills as a trunk with a branch per skill. `learned` maps id to { entry, order }.
local function drawColumn(column, x, y, learned, rowHeight)
    local defs = groupSkills(column.group, column.kind)
 
    local trunkX = x + 8
    local function rowMiddle(i) return y + 40 + (i - 1) * rowHeight + NODE_HEIGHT / 2 end
 
    -- the trunk is gold down to the lowest skill learned
    local deepest = 0
    for i, def in ipairs(defs) do
        if learned[def.id] then deepest = i end
    end
    line(false, trunkX, y + 26, trunkX, rowMiddle(#defs))
    if deepest > 0 then line(true, trunkX, y + 26, trunkX, rowMiddle(deepest)) end
 
    node(x, y, SKILL_X + SKILL_WIDTH, 26, deepest > 0)
    label(column.title or GROUP_NAMES[column.group] or column.group, x, y + 6, SKILL_X + SKILL_WIDTH, deepest > 0)
 
    for i, def in ipairs(defs) do
        local have = learned[def.id]
        local middle = rowMiddle(i)
        local top = middle - NODE_HEIGHT / 2
 
        line(have, trunkX, middle, x + SKILL_X, middle)
        node(x + SKILL_X, top, SKILL_WIDTH, NODE_HEIGHT, have)
        label(def.name, x + SKILL_X, top + 3, SKILL_WIDTH, have)
        local kind = def.type == "active" and "Active" or "Passive"
        if have then kind = kind .. "  -  #" .. have.order end
        color(have and GOLD or DIM)
        love.graphics.printf(kind, x + SKILL_X, top + 18, SKILL_WIDTH, "center")
 
        -- augments this skill can take
        local slot = 0
        local previousEnd = x + SKILL_X + SKILL_WIDTH
        for _, augment in ipairs(AUGMENT_KINDS) do
            local fits = augment == "damage" and (def.has.magic or def.has.physical) or def.has[augment]
            if fits then
                local count = have and have.entry.augments[augment] or 0
                local ax = x + AUGMENT_X + slot * (AUGMENT_WIDTH + AUGMENT_GAP)
                line(count > 0, previousEnd, middle, ax, middle)
                node(ax, top, AUGMENT_WIDTH, NODE_HEIGHT, count > 0)
                label(AUGMENT_NAMES[augment], ax, top + 3, AUGMENT_WIDTH, count > 0)
                if count > 0 then
                    color(GOLD)
                    love.graphics.printf("x" .. count, ax, top + 18, AUGMENT_WIDTH, "center")
                end
                previousEnd = ax + AUGMENT_WIDTH
                slot = slot + 1
            end
        end
    end
end
 
-- Draws inside a box `width` wide whose usable area starts at (x, y)
function Progression.draw(player, x, y, width)
    local learned = {}
    for order, entry in ipairs(player.skills) do
        learned[entry.id] = { entry = entry, order = order }
    end
 
    local groups = player.class.skillGroups
    local columns
    if groups[2] then
        columns = { { group = groups[1] }, { group = groups[2] } }
    else
        columns = { { group = groups[1], kind = "active", title = "Active skills" },
                    { group = groups[1], kind = "passive", title = "Passive skills" } }
    end
    columns[1].x, columns[2].x = x + 12, x + width / 2 + 6
    local center = x + width / 2
 
    -- starting weapon, branching into the two pools
    local rootBottom = y + 30
    for _, column in ipairs(columns) do
        local cx = column.x
        local taken = false
        for _, def in ipairs(groupSkills(column.group, column.kind)) do
            if learned[def.id] then taken = true end
        end
        local headerCenter = cx + (SKILL_X + SKILL_WIDTH) / 2
        line(taken, center, rootBottom, center, rootBottom + 8, headerCenter, rootBottom + 8, headerCenter, y + 50)
    end
    node(center - 80, y, 160, 30, true)
    label(STARTS[player.startWeapon], center - 80, y + 8, 160, true)
 
    -- rows get closer together when a group has many skills
    local rows = 1
    for _, column in ipairs(columns) do rows = math.max(rows, #groupSkills(column.group, column.kind)) end
    local rowHeight = math.min(MAX_ROW_HEIGHT, math.floor(COLUMN_ROOM / rows))
 
    for _, column in ipairs(columns) do
        drawColumn(column, column.x, y + 50, learned, rowHeight)
    end
 
    color(FADED)
    love.graphics.printf("Gold is your path. #1, #2... is the order learned. xN is how often an augment was taken.",
        x, y + 478, width, "center")
    love.graphics.setColor(1, 1, 1, 1)
end
 
return Progression
 