-- How monsters find their way round walls: a grid over the map holding, for every
-- cell, how far it is from the nearest hero. A monster that can't see its target walks
-- to whichever neighbouring cell is nearer. Rebuilt every few steps of the fight.
-- Two grids, since a boss or tank needs more room than a grunt.

local Collide = require 'collide'

local Nav = {}

local CELL = 32
local ROOM = { small = 18, big = 40 }   -- the clearance each grid keeps from solids
local BIG_FROM = 28                     -- monsters of this radius use the big grid
local EVERY = 12                        -- fight steps between rebuilds

local WATER_COST = 2        -- wading takes twice as long, so bridges are worth a detour

local cols, rows = 0, 0
local left = 0              -- where the grid starts, across the map
local wet = {}              -- cell -> true if it is water
local open = {}             -- size -> cell -> true if a monster can stand there
local cut = {}              -- cell * 8 + neighbour -> true if a rail stands between them
local field = {}            -- size -> cell -> steps to the nearest hero
local goals = {}
local steps, built = 0, -1

local NEIGHBORS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }

local function index(x, y)
    local cx = math.max(0, math.min(cols - 1, math.floor((x - left) / CELL)))
    local cy = math.max(0, math.min(rows - 1, math.floor(y / CELL)))
    return cy * cols + cx, cx, cy
end

local function chart()
    for size, room in pairs(ROOM) do
        local cells = {}
        for cy = 0, rows - 1 do
            for cx = 0, cols - 1 do
                -- thorns don't count: monsters leap them (see horde.lua)
                cells[cy * cols + cx] = Collide.freeBeyondThorns(left + (cx + 0.5) * CELL, (cy + 0.5) * CELL, room)
                wet[cy * cols + cx] = Collide.inWater(left + (cx + 0.5) * CELL, (cy + 0.5) * CELL)
            end
        end
        open[size] = cells
    end
    -- only the cells about a rail need looking at
    cut = {}
    for _, rail in ipairs(Collide.rails()) do
        local x1 = math.floor((math.min(rail.ax, rail.bx) - left) / CELL) - 2
        local x2 = math.floor((math.max(rail.ax, rail.bx) - left) / CELL) + 2
        local y1 = math.floor(math.min(rail.ay, rail.by) / CELL) - 2
        local y2 = math.floor(math.max(rail.ay, rail.by) / CELL) + 2
        for cy = math.max(0, y1), math.min(rows - 1, y2) do
            for cx = math.max(0, x1), math.min(cols - 1, x2) do
                local x, y = left + (cx + 0.5) * CELL, (cy + 0.5) * CELL
                for k, n in ipairs(NEIGHBORS) do
                    if Collide.railed(x, y, x + n[1] * CELL, y + n[2] * CELL, 12) then
                        cut[(cy * cols + cx) * 8 + k] = true
                    end
                end
            end
        end
    end
    built = Collide.version()
end

-- The grid covers the part of the map starting `from` pixels across
function Nav.load(from, width, height)
    left, wet = from, {}
    cols, rows = math.ceil(width / CELL), math.ceil(height / CELL)
    goals, field, steps = {}, {}, 0
    chart()
end

-- Cheapest way from each cell to the nearest of `from` (the heroes, unless given). Costs
-- are 1 or 2 a step, so the cells wait in a bucket for each total and are taken in order.
local function flood(size, from)
    local cells, dist, buckets = open[size], {}, { [0] = {} }
    for _, goal in ipairs(from or goals) do
        local i = index(goal[1], goal[2])
        if not dist[i] then
            dist[i] = 0
            table.insert(buckets[0], i)
        end
    end
    local d, last = 0, 0
    while d <= last do
        for _, i in ipairs(buckets[d] or {}) do
            if dist[i] == d then
                local cx, cy = i % cols, math.floor(i / cols)
                for k, n in ipairs(NEIGHBORS) do
                    local x, y = cx + n[1], cy + n[2]
                    if x >= 0 and y >= 0 and x < cols and y < rows then
                        local j = y * cols + x
                        local cost = d + (wet[j] and WATER_COST or 1)
                        -- no cutting a corner between two solid cells
                        if cells[j] and not cut[i * 8 + k] and (not dist[j] or cost < dist[j])
                            and (n[1] == 0 or n[2] == 0 or (cells[cy * cols + x] and cells[y * cols + cx])) then
                            dist[j] = cost
                            buckets[cost] = buckets[cost] or {}
                            table.insert(buckets[cost], j)
                            if cost > last then last = cost end
                        end
                    end
                end
            end
        end
        d = d + 1
    end
    return dist
end

-- True if there is a rail within `reach` of (x, y)
function Nav.byRail(x, y, reach)
    return Collide.railed(x - reach, y, x + reach, y, 0) or Collide.railed(x, y - reach, x, y + reach, 0)
        or Collide.railed(x - reach, y - reach, x + reach, y + reach, 0)
        or Collide.railed(x - reach, y + reach, x + reach, y - reach, 0)
end

-- Once a fight step. `targets` is a list of { x, y } for the heroes standing.
function Nav.update(targets)
    steps = steps + 1
    if steps % EVERY ~= 1 and built == Collide.version() and field.small then return end
    if built ~= Collide.version() then chart() end
    goals = targets
    field.small, field.big = flood("small"), flood("big")
end

local function sizeFor(radius)
    return radius >= BIG_FROM and "big" or "small"
end

-- True if something of this radius can walk straight there
function Nav.clear(x1, y1, x2, y2, radius)
    return Collide.ray(x1, y1, x2, y2, radius * 0.9) == nil
end

-- True if the straight way there is dry, or nearly
function Nav.dry(x1, y1, x2, y2)
    local steps = math.floor(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / CELL)
    local waded = 0
    for i = 1, steps do
        if Collide.inWater(x1 + (x2 - x1) * i / (steps + 1), y1 + (y2 - y1) * i / (steps + 1)) then waded = waded + 1 end
    end
    return waded <= 2
end

-- Whether a hero can be reached on foot from here, or from the next cell over
function Nav.reachable(x, y, radius)
    local dist = field[sizeFor(radius)]
    if dist == nil then return true end
    local _, cx, cy = index(x, y)
    for dy = -1, 1 do
        for dx = -1, 1 do
            local nx, ny = cx + dx, cy + dy
            if nx >= 0 and ny >= 0 and nx < cols and ny < rows and dist[ny * cols + nx] then return true end
        end
    end
    return false
end

-- The way to walk from (x, y) down a flood's `dist`, as a unit vector, or nil
local function descend(dist, x, y, radius)
    if not dist then return end
    local i, cx, cy = index(x, y)
    -- its own cell counts for nothing if a rail lies between it and that cell's middle
    local own = not Collide.railed(x, y, left + (cx + 0.5) * CELL, (cy + 0.5) * CELL, radius * 0.85) and dist[i]
    local best, bestD, bx, by = nil, own or math.huge, 0, 0
    for reach = 1, 3 do             -- standing where no cell is open: look a little wider
        for _, n in ipairs(NEIGHBORS) do
            local nx, ny = cx + n[1] * reach, cy + n[2] * reach
            if nx >= 0 and ny >= 0 and nx < cols and ny < rows then
                local d = dist[ny * cols + nx]
                if d and d < bestD and not Collide.railed(x, y, left + (nx + 0.5) * CELL, (ny + 0.5) * CELL, radius * 0.85) then
                    best, bestD, bx, by = true, d, nx, ny
                end
            end
        end
        if best then break end
    end
    if not best then return end
    local dx, dy = left + (bx + 0.5) * CELL - x, (by + 0.5) * CELL - y
    local length = math.sqrt(dx * dx + dy * dy)
    if length == 0 then return end
    return dx / length, dy / length
end

-- The way to walk from (x, y) toward the nearest hero, as a unit vector, or nil
function Nav.direction(x, y, radius, size)
    local dx, dy = descend(field[size or sizeFor(radius)], x, y, radius)
    -- a big monster somewhere only a small one fits: follow the small way out
    if not dx and not size and sizeFor(radius) == "big" then return Nav.direction(x, y, radius, "small") end
    return dx, dy
end

-- Floods toward points other than the heroes (a Golemancer's cursor), kept by the goal's
-- cell until the map's solids change. Thorns count as open, as for monsters: whoever
-- follows these must cut through them.
local aimed, aimedFor, aimedCount = {}, nil, 0
local AIMED_MAX = 8

-- The way to walk from (x, y) toward (goalX, goalY) round walls, cliffs and water, as a
-- unit vector, or nil if no way is known
function Nav.toward(x, y, goalX, goalY, radius)
    if cols == 0 or not open.small then return end
    if aimedFor ~= built then aimed, aimedFor, aimedCount = {}, built, 0 end
    local size = sizeFor(radius)
    local key = size .. index(goalX, goalY)
    if not aimed[key] then
        if aimedCount >= AIMED_MAX then aimed, aimedCount = {}, 0 end
        aimed[key] = flood(size, { { goalX, goalY } })
        aimedCount = aimedCount + 1
    end
    return descend(aimed[key], x, y, radius)
end

return Nav
