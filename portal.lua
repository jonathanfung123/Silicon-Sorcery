-- Portals: the screen between rounds, with a warning about the coming map's hazard,
-- and the portal that has to be walked into after a boss fight.

local Arenas = require 'arenas'

local Portal = {}

Portal.RADIUS = 28              -- how close the player must get to step in
Portal.WAIT = 3                 -- seconds the screen stays up on a map already seen
Portal.MIN_WAIT = 0.4           -- too soon to skip, so a held key can't flash past it

-- Clear of every map's hazards
local SPOTS = { { 400, 300 }, { 260, 300 }, { 540, 300 } }

local spot                      -- the open portal, or nil
local travel                    -- { round, elapsed, newMap, skipped } while between rounds

function Portal.reset()
    spot, travel = nil, nil
end

-- Opens the portal on the spot farthest from the player, so they have to walk to it
function Portal.open(player)
    local far = -1
    for _, s in ipairs(SPOTS) do
        local d = (player.x - s[1]) ^ 2 + (player.y - s[2]) ^ 2
        if d > far then spot, far = { x = s[1], y = s[2] }, d end
    end
end

function Portal.isOpen()
    return spot ~= nil
end

function Portal.position()
    if spot then return spot.x, spot.y end
end

function Portal.entered(player)
    return spot ~= nil and (player.x - spot.x) ^ 2 + (player.y - spot.y) ^ 2 <= Portal.RADIUS ^ 2
end

-- Starts the screen leading into `round`. A new map waits to be dismissed.
function Portal.travel(round)
    spot = nil
    travel = { round = round, elapsed = 0, newMap = Arenas.forRound(round) ~= Arenas.forRound(round - 1) }
end

function Portal.skip()
    if travel and travel.elapsed >= Portal.MIN_WAIT then travel.skipped = true end
end

-- True once the screen is over and the round should start
function Portal.update(dt)
    travel.elapsed = travel.elapsed + dt
    return travel.skipped == true or (not travel.newMap and travel.elapsed >= Portal.WAIT)
end

-- Rings turning around a bright middle
local function swirl(x, y, size)
    local now = love.timer.getTime()
    love.graphics.setColor(0.35, 0.1, 0.6, 0.45)
    love.graphics.ellipse("fill", x, y, size * 1.35, size * 1.35)
    love.graphics.setColor(0.12, 0.02, 0.25, 1)
    love.graphics.ellipse("fill", x, y, size, size)
    love.graphics.setLineWidth(math.max(2, size / 10))
    for i = 1, 4 do
        local r = size * (1.15 - i * 0.22)
        local turn = now * (1 + i * 0.7)
        love.graphics.setColor(0.45 + i * 0.1, 0.35 + i * 0.12, 1, 0.95)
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

-- The portal standing in the arena, and what to do about it
function Portal.draw(font)
    if not spot then return end
    swirl(spot.x, spot.y, Portal.RADIUS + 6)
    local previous = love.graphics.getFont()
    love.graphics.setFont(font)
    shadowed("The portal is open - step into it", 110, { 0.8, 0.75, 1 })
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

-- The screen between rounds, over a view of the map ahead. meadow draws the first map.
function Portal.drawTravel(font, meadow)
    local width, height = love.graphics.getDimensions()
    local theme = Arenas.themes[Arenas.forRound(travel.round)]
    Arenas.draw(travel.round, meadow)
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, width, height)

    local grow = math.min(1, travel.elapsed / 0.5)
    swirl(width / 2, 232, 72 * grow)

    local previous = love.graphics.getFont()
    love.graphics.setFont(font)
    shadowed("Round " .. travel.round, 60)
    if travel.newMap then shadowed("Entering the " .. theme.name, 96, { 0.8, 0.75, 1 }) end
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
