-- Collisions on the walled maps: static rectangles and circles, and movers that are
-- circles sliding along them. The ideas are those of challacade/legend-of-lua (colliders
-- taken from a map's object layers, each with a class), without a physics engine, so
-- the same input always gives the same fight (see CONTRIBUTING.md).
--
-- A solid is { class, x, y, w, h } for a rectangle or { class, x, y, r } for a circle.
-- Classes: "wall", "trunk" and "wood" (the thick forest round a map) never change;
-- "vine" has hp and can be cut away; "tap", "perch" and "cage" belong
-- to the hand-built areas; "gate" is taken down when its way opens; "cliff"
-- stops walkers, and shots or sight coming from below it.
-- Water and height are not solid: the map is asked about them.

local Collide = {}

local CELL = 64
local VINE_HP = 2                   -- blows to cut a piece of thicket away
Collide.VINE_HP = VINE_HP

local solids, grid = {}, {}
local waterAt, heightAt            -- the map's answers, by point
local stamp = 0
local version = 0               -- goes up whenever what blocks the way changes

function Collide.clear()
    solids, grid = {}, {}
    waterAt, heightAt = nil, nil
    version = version + 1
end

function Collide.empty()
    return #solids == 0
end

function Collide.version()
    return version
end

-- The point of a rail (a thick line from ax,ay to bx,by) nearest to (x, y)
local function nearest(s, x, y)
    local dx, dy = s.bx - s.ax, s.by - s.ay
    local t = math.max(0, math.min(1, ((x - s.ax) * dx + (y - s.ay) * dy) / (dx * dx + dy * dy)))
    return s.ax + dx * t, s.ay + dy * t
end

-- How far along a path (0 to 1) a body `wide` either side of it meets a rail: where it
-- crosses, or where it passes too close to an end. Nil if it doesn't.
local function railMeets(s, x1, y1, x2, y2, wide)
    local dx, dy, ex, ey = x2 - x1, y2 - y1, s.bx - s.ax, s.by - s.ay
    local best
    local cross = dx * ey - dy * ex
    if cross ~= 0 then
        local u = ((s.ax - x1) * ey - (s.ay - y1) * ex) / cross
        local v = ((s.ax - x1) * dy - (s.ay - y1) * dx) / cross
        if u >= 0 and u <= 1 and v >= 0 and v <= 1 then best = u end
    end
    local length = dx * dx + dy * dy
    for k = 1, 2 do
        local px, py = k == 1 and s.ax or s.bx, k == 1 and s.ay or s.by
        local t = length > 0 and math.max(0, math.min(1, ((px - x1) * dx + (py - y1) * dy) / length)) or 0
        if (px - x1 - dx * t) ^ 2 + (py - y1 - dy * t) ^ 2 < (s.r + wide) ^ 2 and (not best or t < best) then best = t end
    end
    return best
end

local function bounds(s)
    if s.ax then
        return math.min(s.ax, s.bx) - s.r, math.min(s.ay, s.by) - s.r,
            math.max(s.ax, s.bx) + s.r, math.max(s.ay, s.by) + s.r
    end
    if s.r then return s.x - s.r, s.y - s.r, s.x + s.r, s.y + s.r end
    return s.x, s.y, s.x + s.w, s.y + s.h
end

function Collide.add(s)
    if s.class == "vine" then s.hp = s.hp or VINE_HP end
    s.seen = 0
    table.insert(solids, s)
    local x1, y1, x2, y2 = bounds(s)
    for cy = math.floor(y1 / CELL), math.floor(y2 / CELL) do
        for cx = math.floor(x1 / CELL), math.floor(x2 / CELL) do
            local key = cy * 1000 + cx
            grid[key] = grid[key] or {}
            table.insert(grid[key], s)
        end
    end
    version = version + 1
    return s
end

-- How the map answers whether a point is water, and how high it is (0, 0.5 on
-- stairs, 1 on a hilltop)
function Collide.setGround(water, height)
    waterAt, heightAt = water, height
end

function Collide.inWater(x, y)
    return waterAt ~= nil and waterAt(x, y)
end

function Collide.height(x, y)
    return heightAt and heightAt(x, y) or 0
end

-- Which tier a shot or a look from here is on, 0 on the low ground: stairs count as up
function Collide.level(x, y)
    return math.ceil(Collide.height(x, y))
end

-- Whether something up on tier `above` sees and shoots over this: the edges of its own
-- tier and those below
local function under(s, above)
    return above ~= nil and s.tier ~= nil and s.tier <= above
end

-- Takes a solid away for good
function Collide.remove(s)
    s.gone = true
    version = version + 1
end

-- Calls fn(solid) for each standing solid near the box, once, in a fixed order.
-- Stops and returns what fn returns if that is not nil.
local function near(x1, y1, x2, y2, fn)
    stamp = stamp + 1
    local mine = stamp
    for cy = math.floor(y1 / CELL), math.floor(y2 / CELL) do
        for cx = math.floor(x1 / CELL), math.floor(x2 / CELL) do
            local bucket = grid[cy * 1000 + cx]
            if bucket then
                for _, s in ipairs(bucket) do
                    if s.seen ~= mine and not s.gone then
                        s.seen = mine
                        local found = fn(s)
                        if found ~= nil then return found end
                    end
                end
            end
        end
    end
end

-- How far and which way a circle must move to clear a solid, or nil if clear
local function overlap(s, x, y, r)
    if s.r then
        local cx, cy = s.x, s.y
        if s.ax then cx, cy = nearest(s, x, y) end
        local dx, dy = x - cx, y - cy
        local d = math.sqrt(dx * dx + dy * dy)
        if d >= r + s.r then return end
        if d == 0 then return 0, r + s.r end
        local out = r + s.r - d
        return dx / d * out, dy / d * out
    end
    local px, py = math.max(s.x, math.min(x, s.x + s.w)), math.max(s.y, math.min(y, s.y + s.h))
    local dx, dy = x - px, y - py
    local d2 = dx * dx + dy * dy
    if d2 >= r * r then return end
    if d2 > 0 then
        local d = math.sqrt(d2)
        return dx / d * (r - d), dy / d * (r - d)
    end
    -- the centre is inside: out through the nearest side
    local left, right = x - s.x + r, s.x + s.w - x + r
    local up, down = y - s.y + r, s.y + s.h - y + r
    local best = math.min(left, right, up, down)
    if best == left then return -left, 0 elseif best == right then return right, 0
    elseif best == up then return 0, -up end
    return 0, down
end

-- The first solid a circle overlaps, or nil; `above` passes over cliff edges up to that
-- tier, and `overLow` over low things (bridge rails), which stop walkers only
function Collide.at(x, y, r, above, overLow)
    return near(x - r, y - r, x + r, y + r, function(s)
        if not under(s, above) and not (overLow and s.low) and overlap(s, x, y, r) then return s end
    end)
end

-- Which way is away from the thorns (a vine thicket or a shut gate's hedge) a circle
-- reaches, as a unit vector, or nil if it reaches none
function Collide.thorns(x, y, r)
    local awayX, awayY = 0, 0
    near(x - r, y - r, x + r, y + r, function(s)
        if s.class == "vine" or s.class == "gate" then
            local dx, dy = overlap(s, x, y, r)
            if dx then awayX, awayY = awayX + dx, awayY + dy end
        end
    end)
    local d = math.sqrt(awayX * awayX + awayY * awayY)
    if d > 0 then return awayX / d, awayY / d end
end

-- Whether a circle reaches a thorn thicket (not a gate's hedge)
function Collide.vineAt(x, y, r)
    return near(x - r, y - r, x + r, y + r, function(s)
        if s.class == "vine" and overlap(s, x, y, r) then return true end
    end) == true
end

-- Whether a circle would be clear if every thorn thicket were cut away
function Collide.freeBeyondThorns(x, y, r)
    return near(x - r, y - r, x + r, y + r, function(s)
        if s.class ~= "vine" and overlap(s, x, y, r) then return true end
    end) == nil
end

-- True if the way from one point to another passes through a rail, or within `slack`
-- of its end. Rails are thin, so being clear at both points says nothing about between.
function Collide.railed(x1, y1, x2, y2, slack)
    return near(math.min(x1, x2) - slack, math.min(y1, y2) - slack, math.max(x1, x2) + slack, math.max(y1, y2) + slack,
        function(s)
            if s.ax and railMeets(s, x1, y1, x2, y2, slack) then return true end
        end) == true
end

-- The rails standing, for charting the way round them
function Collide.rails()
    local list = {}
    for _, s in ipairs(solids) do
        if s.ax and not s.gone then list[#list + 1] = s end
    end
    return list
end

function Collide.free(x, y, r)
    return Collide.at(x, y, r) == nil
end

-- Where a circle overlapping solids ends up once pushed clear of them
-- `pastThorns`: thorns don't count, for what tramples over them; `pastLow`: nor do bridge
-- rails, for what swims under them
function Collide.push(x, y, r, pastThorns, pastLow)
    for _ = 1, 6 do
        local moved = false
        near(x - r, y - r, x + r, y + r, function(s)
            if (pastThorns and s.class == "vine") or (pastLow and s.low) then return end
            local dx, dy = overlap(s, x, y, r)
            if dx then x, y, moved = x + dx, y + dy, true end
        end)
        if not moved then break end
    end
    return x, y
end

-- Moves a circle from (x, y) toward (tx, ty), sliding along whatever is in the way.
-- Fast moves are taken in short steps, so nothing is jumped through.
function Collide.move(x, y, tx, ty, r, pastThorns, pastLow)
    local dx, dy = tx - x, ty - y
    local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy) / math.max(4, math.min(r, 12))))
    for _ = 1, steps do
        x, y = Collide.push(x + dx / steps, y + dy / steps, r, pastThorns, pastLow)
    end
    return x, y
end

-- How far along the line (0 to 1) it first meets a solid grown by `pad`, and the solid.
-- `above` and `overLow` as for Collide.at; `pastThorns` looks straight through thickets.
function Collide.ray(x1, y1, x2, y2, pad, above, overLow, pastThorns)
    pad = pad or 0
    local dx, dy = x2 - x1, y2 - y1
    local best, hit
    near(math.min(x1, x2) - pad, math.min(y1, y2) - pad, math.max(x1, x2) + pad, math.max(y1, y2) + pad,
        function(s)
            if under(s, above) or (overLow and s.low) or (pastThorns and s.class == "vine") then return end
            local t
            if s.ax then
                t = railMeets(s, x1, y1, x2, y2, pad)
            elseif s.r then
                local fx, fy = x1 - s.x, y1 - s.y
                local a, b, c = dx * dx + dy * dy, 2 * (fx * dx + fy * dy), fx * fx + fy * fy - (s.r + pad) ^ 2
                local disc = b * b - 4 * a * c
                if c <= 0 then t = 0
                elseif a > 0 and disc >= 0 then
                    local root = (-b - math.sqrt(disc)) / (2 * a)
                    if root >= 0 and root <= 1 then t = root end
                end
            else
                local enter, leave = 0, 1
                local function slab(from, delta, low, high)
                    if delta == 0 then return from >= low and from <= high end
                    local a, b = (low - from) / delta, (high - from) / delta
                    if a > b then a, b = b, a end
                    enter, leave = math.max(enter, a), math.min(leave, b)
                    return enter <= leave
                end
                if slab(x1, dx, s.x - pad, s.x + s.w + pad) and slab(y1, dy, s.y - pad, s.y + s.h + pad) then t = enter end
            end
            if t and (not best or t < best) then best, hit = t, s end
        end)
    return best, hit
end

-- One blow against a vine, of `weight` blows' worth (a share of one for a Golemancer's small
-- golems); true if that cut it away
function Collide.strike(s, weight)
    if s.class ~= "vine" or s.gone then return false end
    s.hp = s.hp - (weight or 1)
    s.struck = (s.struck or 0) + 1
    if s.hp <= 1e-6 then            -- thirds that add up to a whole blow cut as one would
        s.gone = true
        version = version + 1
    end
    return s.gone == true
end

-- One blow to every vine a circle reaches
function Collide.strikeArea(x, y, radius, weight)
    near(x - radius, y - radius, x + radius, y + radius, function(s)
        if s.class == "vine" and overlap(s, x, y, radius) then Collide.strike(s, weight) end
    end)
end

return Collide
