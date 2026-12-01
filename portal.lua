-- Portals, seen only when the map changes or a boss falls: one to walk into after the
-- last round on a map, then a screen with a warning about the new map's hazard. After
-- a boss a gold portal to the shop opens beside it.

local Arenas = require 'arenas'
local World = require 'world'

local Portal = {}

Portal.RADIUS = 28              -- how close the player must get to step in
Portal.MIN_WAIT = 0.4           -- too soon to skip, so a held key can't flash past it

-- Clear of every map's hazards
local SPOTS = { { 400, 300 }, { 260, 300 }, { 540, 300 } }

local spot                      -- the open portal, or nil
local shopSpot                  -- the gold portal to the shop, after a boss round
local travel                    -- { round, elapsed, skipped } while between maps

function Portal.reset()
    spot, travel, shopSpot = nil, nil, nil
end

-- Whether the round after `round` is on another map. The run's first round never counts.
function Portal.leadsToNewMap(round)
    return round > 0 and Arenas.forRound(round + 1) ~= Arenas.forRound(round)
end

-- On a walled map the spots are on open ground round the hero
local function spots(player)
    if not World.big then return SPOTS end
    local list = {}
    for _, off in ipairs({ { 0, -180 }, { -220, 40 }, { 220, 40 } }) do
        -- within the area being fought in, clear of its gates
        local px = math.max(World.left + 90, math.min(World.right - 90, player.x + off[1]))
        local x, y = World.open(px, player.y + off[2], Portal.RADIUS + 12)
        list[#list + 1] = { x, y }
    end
    return list
end

-- Opens the portal on the spot farthest from the player, so they have to walk to it
function Portal.open(player)
    local far = -1
    for _, s in ipairs(spots(player)) do
        local d = (player.x - s[1]) ^ 2 + (player.y - s[2]) ^ 2
        if d > far then spot, far = { x = s[1], y = s[2] }, d end
    end
end

function Portal.isOpen()
    return spot ~= nil
end

-- The gold portal to the shop, on another of the spots: the farther one from the player
function Portal.openShop(player)
    local far = -1
    for _, s in ipairs(spots(player)) do
        if not (spot and spot.x == s[1] and spot.y == s[2]) then
            local d = (player.x - s[1]) ^ 2 + (player.y - s[2]) ^ 2
            if d > far then shopSpot, far = { x = s[1], y = s[2] }, d end
        end
    end
end

function Portal.shopOpen()
    return shopSpot ~= nil
end

function Portal.enteredShop(player)
    return shopSpot ~= nil and (player.x - shopSpot.x) ^ 2 + (player.y - shopSpot.y) ^ 2 <= Portal.RADIUS ^ 2
end

-- Where to put the player on leaving the shop: just below its portal
function Portal.shopExit()
    return World.open(shopSpot.x, shopSpot.y + Portal.RADIUS + 34, 16)
end

function Portal.position()
    if spot then return spot.x, spot.y end
end

function Portal.entered(player)
    return spot ~= nil and (player.x - spot.x) ^ 2 + (player.y - spot.y) ^ 2 <= Portal.RADIUS ^ 2
end

-- Starts the screen leading into `round`, which waits to be dismissed
function Portal.travel(round)
    spot, shopSpot = nil, nil
    travel = { round = round, elapsed = 0 }
end

function Portal.skip()
    if travel and travel.elapsed >= Portal.MIN_WAIT then travel.skipped = true end
end

-- True once the screen is over and the round should start
function Portal.update(dt)
    travel.elapsed = travel.elapsed + dt
    return travel.skipped == true
end

-- Rings turning around a bright middle; `gold` for the shop's portal
local function swirl(x, y, size, gold)
    local now = love.timer.getTime()
    if gold then love.graphics.setColor(0.6, 0.42, 0.05, 0.45) else love.graphics.setColor(0.35, 0.1, 0.6, 0.45) end
    love.graphics.ellipse("fill", x, y, size * 1.35, size * 1.35)
    if gold then love.graphics.setColor(0.25, 0.15, 0.02, 1) else love.graphics.setColor(0.12, 0.02, 0.25, 1) end
    love.graphics.ellipse("fill", x, y, size, size)
    love.graphics.setLineWidth(math.max(2, size / 10))
    for i = 1, 4 do
        local r = size * (1.15 - i * 0.22)
        local turn = now * (1 + i * 0.7)
        if gold then
            love.graphics.setColor(1, 0.65 + i * 0.07, 0.2 + i * 0.1, 0.95)
        else
            love.graphics.setColor(0.45 + i * 0.1, 0.35 + i * 0.12, 1, 0.95)
        end
        for arm = 0, 1 do
            local a = turn + arm * math.pi
            love.graphics.arc("line", "open", x, y, r, a, a + 2)
        end
    end
    love.graphics.setColor(0.9, 0.95, 1, 0.8 + 0.2 * math.sin(now * 6))
    love.graphics.circle("fill", x, y, size * 0.16)
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

local function shadowed(text, y, color)
    local width = love.graphics.getWidth()
    love.graphics.setColor(0, 0, 0, 0.9)
    love.graphics.printf(text, 42, y + 2, width - 80, "center")
    love.graphics.setColor(color or { 1, 1, 1 })
    love.graphics.printf(text, 40, y, width - 80, "center")
end

-- The portal standing in the arena
function Portal.draw()
    if not spot then return end
    swirl(spot.x, spot.y, Portal.RADIUS + 6)
    if shopSpot then swirl(shopSpot.x, shopSpot.y, Portal.RADIUS + 6, true) end
    love.graphics.setColor(1, 1, 1, 1)
end

-- ...and what to do about it, on the screen
function Portal.drawText(font)
    if not spot then return end
    local previous = love.graphics.getFont()
    love.graphics.setFont(font)
    local both = Portal.together
    if shopSpot then
        shadowed(both and "Gold: the shop.  Purple: onward.  Step in together" or
            "Gold portal: the shop.  Purple portal: onward", 110, { 1, 0.85, 0.45 })
    else
        shadowed(both and "The portal is open - step in together" or "The portal is open - step into it",
            110, { 0.8, 0.75, 1 })
    end
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

-- The screen between maps, over a view of the map ahead. 
function Portal.drawTravel(font)
    local width, height = love.graphics.getDimensions()
    local theme = Arenas.themes[Arenas.forRound(travel.round)]
    Arenas.draw(travel.round)
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, width, height)

    local grow = math.min(1, travel.elapsed / 0.5)
    swirl(width / 2, 232, 72 * grow)

    local previous = love.graphics.getFont()
    love.graphics.setFont(font)
    shadowed("Round " .. travel.round, 60)
    shadowed("Entering the " .. theme.name, 96, { 0.8, 0.75, 1 })
    if theme.warning then
        love.graphics.setColor(0, 0, 0, 0.75)
        love.graphics.rectangle("fill", 24, 345, width - 48, 120, 8, 8)
        love.graphics.setColor(1, 0.8, 0.2, 1)
        love.graphics.rectangle("line", 24, 345, width - 48, 120, 8, 8)
        shadowed("WARNING", 358, { 1, 0.8, 0.2 })
        shadowed(theme.warning, 394)
    end
    if travel.elapsed >= Portal.MIN_WAIT then
        shadowed("Enter, Space or click to continue", height - 80, { 0.75, 0.75, 0.75 })
    end
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

return Portal
