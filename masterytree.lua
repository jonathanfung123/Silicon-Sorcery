-- The mastery tree shown after a boss round: the class's masteries as nodes on a round
-- board, branching out from a start node. A node can only be taken once the node before
-- it on its branch is, or for a node where branches meet, any one of them
-- (classes.lua lists each class's masteries and their parents).
--
-- Like RewardPick it only says which choice was picked; what the choice does stays with
-- the menu script in main.lua. A choice's card is { mastery = id } for a node to take,
-- { giveUp = id } for a taken node that can be given up (the shop's Reallocate), or
-- { alternative = label, text = description } for the button beside the tree.

local Skills = require 'skills'
local RewardPick = require 'rewardpick'
local C = require 'constants'

local MasteryTree = {}

local DISC_RADIUS = 240
local RING_STEP = 92            -- distance between a node and the next one along its branch
local NODE_RADIUS, ROOT_RADIUS = 27, 19
local CROWDED_LEAVES = 6        -- with this many branch ends, the rings go further out
local CROWDED_RINGS = { 104, 196 }
local CROWDED_SIZE = 0.74       -- ...and the nodes are drawn smaller
local CROWDED_LONE = 156        -- one with nothing beyond it sits between the rings, clear of its neighbours
local PANEL_W, PANEL_GAP = 264, 20
local TOP = 82                  -- top of the board
local BUTTON_H = 50
local INPUT_DELAY = 0.4         -- so a dash with Space can't pick by accident
local MINI_NODE = 0.72          -- node size on the pause screen, as a share of the full one
local MINI_SPREAD = 1.4         -- the furthest apart nodes go there, against the full tree
local MINI_LABEL = 150          -- room kept at the sides for the outer nodes' names

local GOLD = { 1, 0.82, 0.25 }
local OPEN = { 0.5, 0.85, 1 }
local DIM = { 0.38, 0.38, 0.46 }
local WHITE = { 0.92, 0.92, 0.95 }
local LOCKED_TEXT = { 1, 0.5, 0.45 }
local RIVAL = { 1, 0.42, 0.38 }             -- the "pick one" link between masteries that close each other

local class
local nodes, byId = {}, {}      -- every mastery of the class, in its list order
local root = { ox = 0, oy = 0 }
local choices, heading = {}, ""
local selectable = {}           -- open nodes, then the button: what A / D cycle through
local crowded                   -- a tree with many branches (see placeAll)
local selected = 1
local hover                     -- the node under the mouse, open or not
local altChoice, altLabel, altText    -- the button beside the tree, if offered
local openedAt = 0
local headingFont, titleFont, textFont, smallFont, tinyFont

--
-- Layout
--

-- How many branch ends lie under a node, so forks get room to spread
local function countLeaves(n)
    if #n.children == 0 then
        n.leaves = 1
    else
        n.leaves = 0
        for _, c in ipairs(n.children) do n.leaves = n.leaves + countLeaves(c) end
    end
    return n.leaves
end

-- A class's own layout (masteryLayout in classes.lua): each node, and the start, where
-- the class puts it, `scale` pixels to each unit, the whole turned `rotate` degrees
-- counterclockwise on screen
local function placeFixed(layout)
    crowded = false
    local s = layout.scale or RING_STEP
    local a = math.rad(layout.rotate or 0)
    local cos, sin = math.cos(a), math.sin(a)
    local function at(p)                -- screen y runs down, so counterclockwise is this way
        local x, y = p[1] * s, p[2] * s
        return x * cos + y * sin, -x * sin + y * cos
    end
    for _, n in ipairs(nodes) do n.ox, n.oy = at(layout[n.id] or { 0, 0 }) end
    return at(layout.start or { 0, 0 })
end

-- Branches fan out from the start node; each node sits RING_STEP further out than its parent
local function placeAll(rootChildren, converging)
    local rootX, rootY = 0, 0
    if class.masteryLayout then rootX, rootY = placeFixed(class.masteryLayout) end
    local total = 0
    for _, n in ipairs(rootChildren) do total = total + countLeaves(n) end
    -- two branches make a V, three or more go all the way round. When branches meet again
    -- at a shared node they stay in a narrower fan, so the joining edges don't cross the board.
    local span = math.min(2 * math.pi, total * (converging and math.pi / 3 or 2 * math.pi / 3))

    crowded = total >= CROWDED_LEAVES and not class.masteryLayout

    local function place(n, depth, first)
        local angle = -math.pi / 2 + span * (first + n.leaves / 2 - total / 2) / total
        local out = crowded and CROWDED_RINGS[depth] or RING_STEP * depth
        if crowded and depth == 1 and #n.children == 0 then out = CROWDED_LONE end
        n.ox, n.oy = math.cos(angle) * out, math.sin(angle) * out
        local at = first
        for _, c in ipairs(n.children) do
            place(c, depth + 1, at)
            at = at + c.leaves
        end
    end
    if not class.masteryLayout then
        local at = 0
        for _, n in ipairs(rootChildren) do
            place(n, 1, at)
            at = at + n.leaves
        end
    end

    -- center the whole shape, start node included, on the board
    local minX, maxX, minY, maxY = rootX, rootX, rootY, rootY
    for _, n in ipairs(nodes) do
        minX, maxX = math.min(minX, n.ox), math.max(maxX, n.ox)
        minY, maxY = math.min(minY, n.oy), math.max(maxY, n.oy)
    end
    local dx, dy = -(minX + maxX) / 2, -(minY + maxY) / 2
    for _, n in ipairs(nodes) do n.ox, n.oy = n.ox + dx, n.oy + dy end
    root.ox, root.oy = rootX + dx, rootY + dy
end

-- Builds the tree for a class. `isTaken(id)` says whether the player has a mastery already.
-- Called before main.lua opens the screen.
function MasteryTree.prepare(newClass, isTaken)
    class = newClass
    nodes, byId = {}, {}
    local parents = class.masteryParents or {}
    local anchored = {}
    for _, id in ipairs(class.masteries or {}) do
        local def = Skills.byId[id]
        local p = parents[id]
        -- a skill's upgrades hang from a node for the skill, and wait for it to be learned
        local skill = class.skillBranches and (class.masteryRequires or {})[id]
        if skill then
            p = skill
            if isTaken(skill) and not anchored[skill] then
                anchored[skill] = true
                local anchor = { id = skill, def = Skills.byId[skill], card = RewardPick.skill(Skills.byId[skill]),
                                 parentIds = {}, children = {}, taken = true, anchor = true }
                table.insert(nodes, anchor)
                byId[skill] = anchor
            end
        end
        if not skill or isTaken(skill) then
        local n = { id = id, def = def, card = RewardPick.skill(def),
                    parentIds = type(p) == "table" and p or (p and { p } or {}),
                    children = {}, taken = isTaken(id) }
        local rival = (class.masteryExclusive or {})[id]
        if rival then n.rival, n.rivalName = rival, Skills.byId[rival].name end
        if rival and not n.taken and isTaken(rival) then n.closedBy = Skills.byId[rival].name end
        local needed = (class.masteryRequires or {})[id]
        if needed and not n.taken and not isTaken(needed) then n.needsSkill = Skills.byId[needed].name end
        table.insert(nodes, n)
        byId[id] = n
        end
    end

    -- the first parent is the branch a node is drawn on; any others just get an edge too
    local rootChildren = {}
    local converging = false
    for _, n in ipairs(nodes) do
        n.parents = {}
        for _, pid in ipairs(n.parentIds) do
            if byId[pid] then table.insert(n.parents, byId[pid]) end
        end
        n.parent = n.parents[1]
        if #n.parents > 1 then converging = true end
        table.insert(n.parent and n.parent.children or rootChildren, n)
    end
    placeAll(rootChildren, converging)
end

-- Where everything goes on this screen size: the board on the left, the panel on its right
local function frame()
    local screenWidth = love.graphics.getWidth()
    local left = math.max(8, (screenWidth - (2 * DISC_RADIUS + PANEL_GAP + PANEL_W)) / 2)
    local cx, cy = left + DISC_RADIUS, TOP + DISC_RADIUS
    local panelX = left + 2 * DISC_RADIUS + PANEL_GAP
    return cx, cy, panelX
end

-- while set, the tree is being drawn elsewhere (see drawMini): { cx, cy, midX, midY,
-- spreadX, spreadY, size }, spacing and node size being scaled separately
local view

-- Labels are smaller on the small copy of the tree
local function labelFont()
    return view and tinyFont or smallFont
end

local function nodePosition(n)
    if view then
        return view.cx + (n.ox - view.midX) * view.spreadX, view.cy + (n.oy - view.midY) * view.spreadY
    end
    local cx, cy = frame()
    return cx + n.ox, cy + n.oy
end

local function buttonRect()
    local _, cy, panelX = frame()
    return panelX, cy + DISC_RADIUS - BUTTON_H - 20, PANEL_W, BUTTON_H
end

local function panelRect()
    local panelX = select(3, frame())
    local _, by = buttonRect()
    local y = TOP + 8
    return panelX, y, PANEL_W, (altChoice and by - 16 or TOP + 2 * DISC_RADIUS - 20) - y
end

--
-- Opening and input
--

local function fonts()
    if headingFont then return end
    headingFont = love.graphics.newFont(24)
    titleFont = love.graphics.newFont(20)
    textFont = love.graphics.newFont(15)
    smallFont = love.graphics.newFont(13)
    tinyFont = love.graphics.newFont(10)       -- labels on the small copy of the tree
end

function MasteryTree.open(cards, title)
    fonts()
    choices, heading = cards, title
    altChoice, altLabel, altText = nil, nil, nil
    for _, n in ipairs(nodes) do n.choice, n.giveUp = nil, nil end
    for i, card in ipairs(cards) do
        if card.mastery and byId[card.mastery] then
            byId[card.mastery].choice = i
        elseif card.giveUp and byId[card.giveUp] then
            byId[card.giveUp].giveUp = i
        elseif card.alternative then
            altChoice, altLabel, altText = i, card.alternative, card.text
        end
    end

    selectable = {}
    for _, n in ipairs(nodes) do
        if n.choice or n.giveUp then table.insert(selectable, n) end
    end
    if altChoice then table.insert(selectable, "button") end
    selected = 1
    hover = nil
    openedAt = love.timer.getTime()
end

local function state(n)
    if n.giveUp then return "drop" end         -- taken, and can be given up right now
    if n.taken then return "taken" end
    return n.choice and "open" or "locked"
end

local function ready()
    return love.timer.getTime() - openedAt >= INPUT_DELAY
end

-- The choice number of a selectable entry
local function choiceOf(entry)
    if entry == "button" then return altChoice end
    return entry and (entry.choice or entry.giveUp)
end

local function nodeAt(x, y)
    for _, n in ipairs(nodes) do
        local nx, ny = nodePosition(n)
        if (x - nx) ^ 2 + (y - ny) ^ 2 <= (NODE_RADIUS + 6) ^ 2 then return n end
    end
end

local function onButton(x, y)
    if not altChoice then return false end
    local bx, by, bw, bh = buttonRect()
    return x >= bx and x <= bx + bw and y >= by and y <= by + bh
end

local function indexOf(entry)
    for i, e in ipairs(selectable) do
        if e == entry then return i end
    end
end

-- Returns the picked choice's number, or nil
function MasteryTree.keypressed(key)
    if #selectable == 0 then return end
    if key == "a" or key == "w" or key == "left" or key == "up" then
        selected = (selected - 2) % #selectable + 1
        hover = nil
    elseif key == "d" or key == "s" or key == "right" or key == "down" then
        selected = selected % #selectable + 1
        hover = nil
    elseif (key == "return" or key == "kpenter" or key == "space") and ready() then
        return choiceOf(selectable[selected])
    end
end

function MasteryTree.mousemoved(x, y)
    hover = nodeAt(x, y)
    selected = indexOf(hover) or (onButton(x, y) and indexOf("button")) or selected
end

-- Returns the clicked choice's number, or nil (locked and taken nodes can't be clicked)
function MasteryTree.mousepressed(x, y, button)
    if button ~= 1 or not ready() then return end
    local n = nodeAt(x, y)
    if n and (n.choice or n.giveUp) then
        selected = indexOf(n)
        return n.choice or n.giveUp
    end
    if onButton(x, y) then return altChoice end
end

--
-- Drawing
--

local function setColor(c, alpha)
    love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
end

-- The round board: a dark face, a gilded rim with notches, and faint rings
local function drawBoard(cx, cy, time)
    for k = 1, 4 do                                     -- soft shadow
        love.graphics.setColor(0, 0, 0, 0.12)
        love.graphics.circle("fill", cx, cy + 4, DISC_RADIUS + k * 4)
    end
    love.graphics.setColor(0.07, 0.07, 0.1, 0.98)
    love.graphics.circle("fill", cx, cy, DISC_RADIUS)
    love.graphics.setColor(0.1, 0.1, 0.15, 1)
    love.graphics.circle("fill", cx, cy, DISC_RADIUS * 0.72)

    love.graphics.setLineWidth(1)
    for k = 1, 3 do                                     -- faint guide rings
        setColor(GOLD, 0.06)
        love.graphics.circle("line", cx, cy, DISC_RADIUS * k / 4)
    end
    for k = 0, 11 do                                    -- faint spokes, slowly turning
        local a = k * math.pi / 6 + time * 0.02
        setColor(GOLD, 0.04)
        love.graphics.line(cx + math.cos(a) * 30, cy + math.sin(a) * 30,
            cx + math.cos(a) * (DISC_RADIUS - 16), cy + math.sin(a) * (DISC_RADIUS - 16))
    end

    setColor(GOLD, 0.55)                                -- rim
    love.graphics.setLineWidth(5)
    love.graphics.circle("line", cx, cy, DISC_RADIUS)
    setColor(GOLD, 0.25)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", cx, cy, DISC_RADIUS - 10)
    for k = 0, 47 do                                    -- notches between the rims
        local a = k * math.pi / 24
        local inner = DISC_RADIUS - (k % 4 == 0 and 10 or 6)
        setColor(GOLD, k % 4 == 0 and 0.6 or 0.3)
        love.graphics.line(cx + math.cos(a) * inner, cy + math.sin(a) * inner,
            cx + math.cos(a) * (DISC_RADIUS - 2), cy + math.sin(a) * (DISC_RADIUS - 2))
    end
    love.graphics.setLineWidth(1)
end

-- The line from one of a node's parents (or the start) out to the node. An edge from a
-- parent that isn't taken stays dim, even when another parent has opened the node.
local function drawEdge(n, from, time)
    local x1, y1 = nodePosition(from)
    local x2, y2 = nodePosition(n)
    local s = state(n)
    if s == "drop" then s = "taken" end
    if from ~= root and not from.taken then s = "locked" end

    love.graphics.setColor(0, 0, 0, 0.6)                -- a groove under every path
    love.graphics.setLineWidth(11)
    love.graphics.line(x1, y1, x2, y2)

    if s == "taken" then
        setColor(GOLD, 0.25)
        love.graphics.setLineWidth(10)
        love.graphics.line(x1, y1, x2, y2)
        setColor(GOLD, 1)
        love.graphics.setLineWidth(5)
    elseif s == "open" then
        setColor(OPEN, 0.45 + 0.3 * math.sin(time * 4))
        love.graphics.setLineWidth(4)
    else
        setColor(DIM, 0.8)
        love.graphics.setLineWidth(3)
    end
    love.graphics.line(x1, y1, x2, y2)
    love.graphics.setLineWidth(1)

    if s == "open" then                                 -- a spark running out to the open node
        local p = (time * 0.8) % 1
        setColor(WHITE, 0.9 * math.sin(p * math.pi))
        love.graphics.circle("fill", x1 + (x2 - x1) * p, y1 + (y2 - y1) * p, 3.5)
    end
end

local function nodeSize()
    return view and view.size or crowded and CROWDED_SIZE or 1
end

-- Masteries that close each other: a dashed red link between the pair with an "OR" badge
-- in the middle, drawn over the paths and under the nodes. Once one is taken it turns solid.
local function drawRivals()
    local size = nodeSize()
    for _, n in ipairs(nodes) do
        local other = n.rival and byId[n.rival]
        if other and n.id < other.id then
            local x1, y1 = nodePosition(n)
            local x2, y2 = nodePosition(other)
            local decided = n.taken or other.taken
            local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
            if len > 1 then
                local ux, uy = (x2 - x1) / len, (y2 - y1) / len
                local from, to = NODE_RADIUS * size + 6, len - NODE_RADIUS * size - 6
                setColor(RIVAL, decided and 0.35 or 0.75)
                love.graphics.setLineWidth(2)
                local dash, gap = 7 * size + 2, 5 * size + 2
                local d = from
                while d < to do
                    local e = math.min(to, d + dash)
                    love.graphics.line(x1 + ux * d, y1 + uy * d, x1 + ux * e, y1 + uy * e)
                    d = e + gap
                end
                love.graphics.setLineWidth(1)
            end
            -- the badge
            local mx, my = (x1 + x2) / 2, (y1 + y2) / 2
            local r = 11 * size + 2
            love.graphics.setColor(0.1, 0.05, 0.06, 0.95)
            love.graphics.circle("fill", mx, my, r)
            setColor(RIVAL, decided and 0.5 or 1)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", mx, my, r)
            love.graphics.setLineWidth(1)
            local font = view and tinyFont or smallFont
            love.graphics.setFont(font)
            love.graphics.printf("OR", mx - 20, my - font:getHeight() / 2, 40, "center")
        end
    end
end

-- On the pause screen, where lines run close, names get a dark patch to sit on
local function labelBacking(text, x, y)
    if not (view or crowded) then return end
    local font = love.graphics.getFont()
    local w, lines = font:getWrap(text, 150)
    local r, g, b, a = love.graphics.getColor()
    love.graphics.setColor(0.07, 0.07, 0.1, 0.88)
    love.graphics.rectangle("fill", x - w / 2 - 3, y, w + 6, #lines * font:getHeight(), 4, 4)
    love.graphics.setColor(r, g, b, a)
end

local function drawRoot(time)
    local x, y = nodePosition(root)
    local size = nodeSize()
    local radius = ROOT_RADIUS * size
    local color = GOLD
    for k = 1, 3 do
        setColor(color, (0.12 + 0.05 * math.sin(time * 2)) / k)
        love.graphics.circle("fill", x, y, radius + k * 5 * size)
    end
    love.graphics.setColor(0.12, 0.1, 0.06, 1)
    love.graphics.circle("fill", x, y, radius)
    setColor(color)
    love.graphics.setLineWidth(3)
    love.graphics.circle("line", x, y, radius)
    love.graphics.setLineWidth(1)
    local d = radius * 0.55                             -- a diamond in the middle
    love.graphics.polygon("fill", x, y - d, x + d, y, x, y + d, x - d, y)

    love.graphics.setFont(labelFont())
    setColor(GOLD, 0.85)
    local name = class and class.name or ""
    labelBacking(name, x, y + radius + 6)
    setColor(GOLD, 0.85)
    love.graphics.printf(name, x - 75, y + radius + 6, 150, "center")
end

local function drawNode(n, time)
    local x, y = nodePosition(n)
    local s = state(n)
    local focused = n == hover or (hover == nil and selectable[selected] == n)
    local ring = s == "drop" and RIVAL or s == "taken" and GOLD or s == "open" and OPEN or DIM
    local size = nodeSize()
    local r = NODE_RADIUS * size + (focused and s == "open" and 2 or 0)

    if s ~= "locked" then                               -- glow: steady when taken, pulsing when it can be picked
        local strength = s == "taken" and 0.16 or (0.1 + 0.12 * (0.5 + 0.5 * math.sin(time * 4)))
        for k = 1, 3 do
            setColor(ring, strength / k)
            love.graphics.circle("fill", x, y, r + k * 6 * size)
        end
    end

    love.graphics.setColor(0.08, 0.08, 0.12, 1)
    love.graphics.circle("fill", x, y, r)
    if s == "taken" or s == "drop" then
        love.graphics.setColor(0.25, 0.2, 0.07, 1)
        love.graphics.circle("fill", x, y, r - 4 * size)
    end

    RewardPick.drawCardIcon(n.card, x, y, 1.75 * size, 0.42 * size,
        s == "locked" and { 0.4, 0.4, 0.45 })

    setColor(ring)                                      -- double frame
    love.graphics.setLineWidth(s == "locked" and 2 or 4)
    love.graphics.circle("line", x, y, r)
    setColor(ring, 0.5)
    love.graphics.setLineWidth(1)
    love.graphics.circle("line", x, y, r + 5 * size)

    if n.closedBy then                                  -- shut out by its rival: crossed through
        setColor(RIVAL, 0.85)
        love.graphics.setLineWidth(3)
        local d = r * 0.62
        love.graphics.line(x - d, y - d, x + d, y + d)
        love.graphics.line(x + d, y - d, x - d, y + d)
        love.graphics.setLineWidth(1)
    end

    if focused then
        setColor(WHITE, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", x, y, r + 10 * size)
        love.graphics.setLineWidth(1)
    end

    love.graphics.setFont(labelFont())
    setColor(s == "locked" and DIM or (s == "drop" and RIVAL or s == "taken" and GOLD or WHITE), s == "locked" and 0.9 or 1)
    local width = view and 150 or 130
    labelBacking(n.def.name, x, y + r + 9 * size)
    love.graphics.printf(n.def.name, x - width / 2, y + r + 9 * size, width, "center")
end

-- What the panel describes: the hovered node, else the selected entry
local function describedEntry()
    return hover or selectable[selected]
end

local function drawPanel()
    local px, py, pw, ph = panelRect()
    love.graphics.setColor(0.08, 0.08, 0.12, 0.97)
    love.graphics.rectangle("fill", px, py, pw, ph, 10, 10)
    setColor(GOLD, 0.5)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", px, py, pw, ph, 10, 10)
    love.graphics.setLineWidth(1)

    local entry = describedEntry()
    local tx, tw, y = px + 14, pw - 28, py + 14
    local function text(font, color, str, alpha)
        love.graphics.setFont(font)
        setColor(color, alpha)
        love.graphics.printf(str, tx, y, tw, "left")
        local _, lines = font:getWrap(str, tw)
        y = y + math.max(1, #lines) * font:getHeight() + 8
    end

    if entry == "button" then
        text(titleFont, OPEN, altLabel)
        if altText then text(textFont, WHITE, altText) end
        return
    end
    if not entry then return end

    local def, s = entry.def, state(entry)
    text(titleFont, s == "taken" and GOLD or s == "open" and OPEN or WHITE, def.name)
    local status = entry.anchor and "Your active skill" or s == "drop" and "Mastery - taken: click to give it up"
        or s == "taken" and "Mastery - taken" or s == "open" and "Mastery - available" or "Mastery - locked"
    text(smallFont, s == "locked" and LOCKED_TEXT or WHITE, status, 0.85)
    if entry.closedBy then
        text(smallFont, LOCKED_TEXT, "Closed: you took " .. entry.closedBy .. ".")
    elseif entry.rivalName and not entry.taken then
        text(smallFont, RIVAL, "Pick one: taking this closes " .. entry.rivalName .. " for the rest of the run.")
    elseif entry.needsSkill then
        text(smallFont, LOCKED_TEXT, "Learn the " .. entry.needsSkill .. " skill first.")
    elseif s == "locked" and #entry.parents > 0 then
        local names, anyTaken = {}, false
        for _, p in ipairs(entry.parents) do
            table.insert(names, p.def.name)
            anyTaken = anyTaken or p.taken
        end
        if not anyTaken then
            local list = #names == 1 and names[1]
                or table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
            text(smallFont, LOCKED_TEXT, "Take " .. list .. " first.")
        end
    end
    if def.weapon then
        text(smallFont, WHITE, def.weapon:sub(1, 1):upper() .. def.weapon:sub(2) .. " only.", 0.7)
    end
    text(textFont, WHITE, def.desc)
    if #def.tags > 0 then text(smallFont, GOLD, table.concat(def.tags, ", "), 0.8) end
    text(smallFont, WHITE, def.text, 0.55)
end

local function drawButton()
    if not altChoice then return end
    local bx, by, bw, bh = buttonRect()
    local chosen = selectable[selected] == "button" and hover == nil
    love.graphics.setColor(chosen and 0.17 or 0.08, chosen and 0.17 or 0.08, chosen and 0.23 or 0.12, 0.97)
    love.graphics.rectangle("fill", bx, by, bw, bh, 10, 10)
    setColor(OPEN, chosen and 1 or 0.5)
    love.graphics.setLineWidth(chosen and 4 or 2)
    love.graphics.rectangle("line", bx, by, bw, bh, 10, 10)
    love.graphics.setLineWidth(1)
    love.graphics.setFont(textFont)
    setColor(WHITE)
    love.graphics.printf(altLabel, bx, by + (bh - textFont:getHeight()) / 2, bw, "center")
end

-- Fits the tree into a width by height box centred on (cx, cy)
local function miniView(cx, cy, width, height)
    local minX, maxX, minY, maxY = root.ox, root.ox, root.oy, root.oy
    for _, n in ipairs(nodes) do
        minX, maxX = math.min(minX, n.ox), math.max(maxX, n.ox)
        minY, maxY = math.min(minY, n.oy), math.max(maxY, n.oy)
    end
    local node = 2 * NODE_RADIUS * MINI_NODE
    local spreadY = math.min(MINI_SPREAD, (height - node - 44) / math.max(1, maxY - minY))
    local spreadX = math.min(MINI_SPREAD, spreadY * 1.35, (width - MINI_LABEL) / math.max(1, maxX - minX))
    -- a class's own shape keeps its proportions: stretched wider, a turned one goes lopsided
    if class.masteryLayout then spreadX = math.min(spreadX, spreadY); spreadY = spreadX end
    -- a little above the middle, leaving room for the names under the lowest nodes
    return { cx = cx, cy = cy - 8, midX = (minX + maxX) / 2, midY = (minY + maxY) / 2,
             spreadX = spreadX, spreadY = spreadY, size = MINI_NODE }
end

-- The tree drawn inside a box centred on (cx, cy), for the pause screen: call
-- prepare first. `isOpen(id)` says whether a node could be taken next. Returns the
-- node under (mouseX, mouseY), if any, as { id, def, taken, parents }.
function MasteryTree.drawMini(isOpen, cx, cy, width, height, mouseX, mouseY)
    fonts()
    view = miniView(cx, cy, width, height)
    selectable, hover = {}, nil
    for _, n in ipairs(nodes) do
        n.choice = (not n.taken and isOpen(n.id)) and 0 or nil
        n.giveUp = nil
        local x, y = nodePosition(n)
        if (mouseX - x) ^ 2 + (mouseY - y) ^ 2 <= (NODE_RADIUS * view.size + 6) ^ 2 then hover = n end
    end

    local time = love.timer.getTime()
    love.graphics.setColor(0.07, 0.07, 0.1, 0.9)
    love.graphics.rectangle("fill", cx - width / 2, cy - height / 2, width, height, 14, 14)
    setColor(GOLD, 0.45)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", cx - width / 2, cy - height / 2, width, height, 14, 14)
    love.graphics.setLineWidth(1)
    for _, n in ipairs(nodes) do
        if #n.parents == 0 then drawEdge(n, root, time) end
        for _, p in ipairs(n.parents) do drawEdge(n, p, time) end
    end
    drawRivals()
    drawRoot(time)
    for _, n in ipairs(nodes) do drawNode(n, time) end

    local found = hover
    view, hover = nil, nil
    for _, n in ipairs(nodes) do n.choice = nil end
    love.graphics.setColor(1, 1, 1, 1)
    return found
end

-- A class's whole mastery tree, before a run: the tree on the left of the box and,
-- on the right, what the node under the mouse does and what it needs first
function MasteryTree.drawPreview(previewClass, x, y, w, h, mouseX, mouseY)
    fonts()
    MasteryTree.prepare(previewClass, function() return false end)
    local textW = 200
    local treeW = w - textW - 20
    local parents = previewClass.masteryParents or {}
    local requires = previewClass.masteryRequires or {}
    local found = MasteryTree.drawMini(function(id) return parents[id] == nil and requires[id] == nil end,
        x + treeW / 2, y + h / 2, treeW, h, mouseX, mouseY)

    local tx, ty = x + treeW + 20, y + 10
    local function text(font, c, str, alpha)
        love.graphics.setFont(font)
        setColor(c, alpha)
        love.graphics.printf(str, tx, ty, textW, "left")
        local _, lines = font:getWrap(str, textW)
        ty = ty + math.max(1, #lines) * font:getHeight() + 8
    end
    if not found then
        text(textFont, WHITE, "Hover over a mastery to see what it does.", 0.6)
        text(smallFont, WHITE, "Glowing masteries can be taken first; the rest open once the one before them on the branch is taken. Two joined by a red OR close each other: you can only have one. One is taken after each of the first four boss rounds."
            .. (previewClass.skillBranches and " Each active skill you learn adds a branch of its own." or ""), 0.45)
        love.graphics.setColor(1, 1, 1, 1)
        return
    end
    text(titleFont, OPEN, found.def.name)
    if found.needsSkill then
        text(smallFont, LOCKED_TEXT, "Needs the " .. found.needsSkill .. " skill")
    elseif #found.parents == 0 then
        text(smallFont, WHITE, "No prerequisite", 0.75)
    else
        local names = {}
        for _, p in ipairs(found.parents) do table.insert(names, p.def.name) end
        local list = #names == 1 and names[1] or table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
        text(smallFont, LOCKED_TEXT, "Needs " .. list)
    end
    if found.rivalName then
        text(smallFont, RIVAL, "Pick one: taking this closes " .. found.rivalName .. ".")
    end
    text(textFont, WHITE, found.def.desc)
    text(smallFont, WHITE, found.def.text, 0.55)
    love.graphics.setColor(1, 1, 1, 1)
end

function MasteryTree.draw()
    local screenWidth, screenHeight = love.graphics.getDimensions()
    local time = love.timer.getTime()
    local cx, cy = frame()

    love.graphics.setColor(0, 0, 0, 0.78)
    love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)

    love.graphics.setFont(headingFont)
    setColor(WHITE)
    love.graphics.printf(heading, 40, 30, screenWidth - 80, "center")

    drawBoard(cx, cy, time)
    for _, n in ipairs(nodes) do
        if #n.parents == 0 then drawEdge(n, root, time) end
        for _, p in ipairs(n.parents) do drawEdge(n, p, time) end
    end
    drawRivals()
    drawRoot(time)
    for _, n in ipairs(nodes) do drawNode(n, time) end
    drawPanel()
    drawButton()

    love.graphics.setFont(textFont)
    setColor(WHITE, 0.65)
    love.graphics.printf("Click a glowing node, or use A / D then Enter.", 0,
        math.min(screenHeight - 24, cy + DISC_RADIUS + 8), screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return MasteryTree
