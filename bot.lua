-- A computer-played partner, for trying out two heroes on one computer (--partner). It
-- only produces controls, which are recorded like anyone's, so it uses love.math and
-- leaves the game's own random numbers alone.
-- Uses the globals `enemies`, `screenWidth` and `screenHeight` from main.lua.

local Heroes = require 'heroes'
local Controls = require 'controls'
local World = require 'world'
local Nav = require 'nav'
local Collide = require 'collide'

local Bot = {}

local steps = 0
local random = love.math.random

local function closest(x, y)
    local best, bestD = nil, math.huge
    for _, e in ipairs(enemies) do
        local d = (e.x - x) ^ 2 + (e.y - y) ^ 2
        if d < bestD then best, bestD = e, d end
    end
    return best, math.sqrt(bestD)
end

local CELL = 24
local route                     -- the way last found: { x, y } to head for, and when to look again

-- The next spot to walk to on the way round walls and water from (x, y) to (tx, ty).
-- Nav only leads to heroes still standing, so it can't take the bot to a fallen one.
local function search(x, y, tx, ty)
    local left = math.floor((math.min(x, tx) - 500) / CELL)
    local cols = math.floor((math.max(x, tx) + 500) / CELL) - left + 1
    local rows = math.floor(World.height / CELL)
    local function cell(px, py)
        return math.max(0, math.min(rows - 1, math.floor(py / CELL))) * cols
            + math.max(0, math.min(cols - 1, math.floor(px / CELL) - left))
    end
    local function middle(i) return (i % cols + left + 0.5) * CELL, (math.floor(i / cols) + 0.5) * CELL end
    local start, goal = cell(x, y), cell(tx, ty)
    local from, queue, head = { [goal] = goal }, { goal }, 1         -- searched from the far end
    while head <= #queue do
        local i = queue[head]
        head = head + 1
        if i == start then return middle(from[from[i]]) end
        local cx, cy = i % cols, math.floor(i / cols)
        local px, py = middle(i)
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local nx, ny = cx + d[1], cy + d[2]
            local j = ny * cols + nx
            if nx >= 0 and ny >= 0 and nx < cols and ny < rows and not from[j] then
                local qx, qy = middle(j)
                if (j == start or Collide.free(qx, qy, 13)) and not Collide.railed(px, py, qx, qy, 10) then
                    from[j] = i
                    table.insert(queue, j)
                end
            end
        end
    end
end

-- Which way to head to reach (tx, ty)
local function toward(me, tx, ty)
    if not World.big or Nav.clear(me.x, me.y, tx, ty, 14) then return tx - me.x, ty - me.y end
    if not route or steps >= route.again or (route.x - me.x) ^ 2 + (route.y - me.y) ^ 2 < 100 then
        local x, y = search(me.x, me.y, tx, ty)
        route = { x = x or tx, y = y or ty, again = steps + 10 }
    end
    local dx, dy = route.x - me.x, route.y - me.y
    local length = math.max(1, math.sqrt(dx * dx + dy * dy))
    return dx / length * 100, dy / length * 100         -- past the keys' dead zone
end

-- Hero `n`'s controls for this step: keep a little distance, aim at the nearest
-- monster, and use skills now and then
function Bot.frame(n)
    steps = steps + 1
    local me, partner = Heroes.get(n), Heroes.get(1)
    local frame = Controls.idle()
    local target, distance = closest(me.x, me.y)

    local goX, goY = partner.x - me.x, partner.y - me.y     -- stay with the partner
    if math.sqrt(goX * goX + goY * goY) < 130 then goX, goY = World.width / 2 - me.x, World.height / 2 - me.y end
    if World.big and not Nav.clear(me.x, me.y, partner.x, partner.y, 14) then
        goX, goY = toward(me, partner.x, partner.y)         -- round the wall between them
    end
    local melee = me.weapon == "sword" or me.weapon == "fists" or me.weapon == "hammer"
    if target then
        local keep = melee and 40 or 190
        if distance < keep then goX, goY = me.x - target.x, me.y - target.y
        elseif melee then goX, goY = target.x - me.x, target.y - me.y end
    end
    -- between rounds on a walled map, head for the way on
    if #enemies == 0 and World.big and World.map().exit then
        local round = World.map().areaAt(me.x)
        local ex, ey = World.map().exit(round)
        if ex and math.abs(partner.x - me.x) < 130 then goX, goY = ex + 120 - me.x, ey - me.y end
    end
    -- a fallen partner comes first: go and stand by them (round any wall between)
    if partner.down then goX, goY = toward(me, partner.x, partner.y) end
    if goX > 20 then frame.right = true elseif goX < -20 then frame.left = true end
    if goY > 20 then frame.down = true elseif goY < -20 then frame.up = true end

    frame.aimX = math.floor(target and target.x or World.width / 2)
    frame.aimY = math.floor(target and target.y or World.height / 2)
    -- bows and guns shoot with the left button: hold it, letting go now and then
    frame.fire = target ~= nil and steps % 40 < 30
    -- the Wizard draws a line across its target, a quick stroke every second
    if me.weapon == "wand" then
        local phase = steps % 60
        frame.fire = target ~= nil and phase < 14
        if frame.fire then
            local sweep = (phase - 7) * 12
            frame.aimX = math.floor(frame.aimX + sweep)
            frame.aimY = math.floor(frame.aimY + sweep * 0.3)
        end
        if target and phase == 0 then table.insert(frame.events, { "click", 1 }) end
    end
    if target and me.weapon ~= "wand" and steps % 40 == 1 then table.insert(frame.events, { "click", 1 }) end
    if target and random() < 0.03 then table.insert(frame.events, { "cast", random(1, 4) }) end
    if random() < 0.002 then table.insert(frame.events, { "shift" }) end
    frame.dash = target ~= nil and distance < 50 and random() < 0.04
    return frame
end

return Bot
