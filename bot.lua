-- A computer-played partner, for trying out two heroes on one computer (--partner). It
-- only produces controls, which are recorded like anyone's, so it uses love.math and
-- leaves the game's own random numbers alone.
-- Uses the globals `enemies`, `screenWidth` and `screenHeight` from main.lua.

local Heroes = require 'heroes'
local Controls = require 'controls'
local World = require 'world'
local Nav = require 'nav'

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

-- Hero `n`'s controls for this step: keep a little distance, aim at the nearest
-- monster, and use skills now and then
function Bot.frame(n)
    steps = steps + 1
    local me, partner = Heroes.get(n), Heroes.get(1)
    local frame = Controls.idle()
    local target, distance = closest(me.x, me.y)

    local goX, goY = partner.x - me.x, partner.y - me.y     -- stay with the partner
    if math.sqrt(goX * goX + goY * goY) < 130 then goX, goY = World.width / 2 - me.x, World.height / 2 - me.y end
    if World.big and not Nav.clear(me.x, me.y, partner.x, partner.y, 12) then
        local dx, dy = Nav.direction(me.x, me.y, 12)        -- round the wall between them
        if dx then goX, goY = dx * 100, dy * 100 end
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
    if partner.down then
        goX, goY = partner.x - me.x, partner.y - me.y
        if World.big and not Nav.clear(me.x, me.y, partner.x, partner.y, 12) then
            local dx, dy = Nav.direction(me.x, me.y, 12)
            if dx then goX, goY = dx * 100, dy * 100 end
        end
    end
    if goX > 20 then frame.right = true elseif goX < -20 then frame.left = true end
    if goY > 20 then frame.down = true elseif goY < -20 then frame.up = true end

    frame.aimX = math.floor(target and target.x or World.width / 2)
    frame.aimY = math.floor(target and target.y or World.height / 2)
    -- bows and guns shoot with the left button: hold it, letting go now and then
    frame.fire = target ~= nil and steps % 40 < 30
    -- the Wizard taps for orbs, and now and then holds long enough to slam when crowded
    if me.weapon == "wand" then
        frame.fire = target ~= nil and (distance < 90 and steps % 120 < 80 or steps % 40 < 4)
    end
    if target and steps % 40 == 1 then table.insert(frame.events, { "click", 1 }) end
    if target and random() < 0.03 then table.insert(frame.events, { "cast", random(1, 4) }) end
    if random() < 0.002 then table.insert(frame.events, { "shift" }) end
    frame.dash = target ~= nil and distance < 50 and random() < 0.04
    return frame
end

return Bot
