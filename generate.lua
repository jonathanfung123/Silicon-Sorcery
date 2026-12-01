-- Builds a run's forest from its seed: five areas side by side, each an irregular shape,
-- joined by gated passages, with rivers and bridges, hills with stairs, and hand-made
-- pieces (pieces.lua) strewn in. The same seed always gives the same land, which replays
-- and online play rely on, so only the generator made here is asked for chance.
--
-- The land is a grid of 32 pixel cells. For each: void (raised land nobody can get up to),
-- ground, water, bridge, wall, vine, cliff or stair, and whether it is high ground.

local Pieces = require 'pieces'

local Generate = {}

local CELL = 32
local ROWS = 38
local AREAS = 5

Generate.CELL, Generate.ROWS, Generate.AREAS = CELL, ROWS, AREAS

local BIG_ROOM = 40         -- the clearance a boss needs, as in nav.lua

--
-- Shapes: whether a point of the area's box is inside the outline. u and v run -1 to 1.
--

local SHAPES = {
    clearing = { w = 44, inside = function(u, v) return u * u * 0.86 + v * v < 0.98 end },
    crescent = { w = 48, inside = function(u, v, flip)
        v = v * flip
        return u * u * 0.84 + v * v < 1 and u * u * 2.0 + (v + 1.15) * (v + 1.15) > 0.62
    end },
    gorge = { w = 52, inside = function(u, v, flip)
        return math.abs(v - 0.34 * math.sin(u * 2.6) * flip) < 0.60 and math.abs(u) < 0.98
    end },
    bend = { w = 46, inside = function(u, v, flip)
        v = v * flip
        return (v > -0.18 and v < 0.9 and u < 0.55 and u > -0.96) or (u > -0.06 and u < 0.96 and v > -0.92 and v < 0.7)
    end },
    twins = { w = 52, inside = function(u, v, flip)
        local a = (u + 0.48) ^ 2 * 3.4 + (v - 0.18 * flip) ^ 2 * 1.35
        local b = (u - 0.48) ^ 2 * 3.4 + (v + 0.18 * flip) ^ 2 * 1.35
        return a < 1 or b < 1 or (math.abs(v) < 0.34 and math.abs(u) < 0.5)
    end },
}
local ORDINARY = { "clearing", "crescent", "gorge", "bend", "twins" }

--
-- One area, in its own box of cells
--

local function newArea(w)
    local a = { w = w, ground = {}, kind = {}, high = {}, trees = {}, path = {} }
    return a
end

local function key(a, c, r) return r * a.w + c end

-- "void" outside the box
local function get(a, c, r)
    if c < 0 or r < 0 or c >= a.w or r >= ROWS then return "void" end
    return a.kind[key(a, c, r)] or "void"
end

local function set(a, c, r, kind)
    if c >= 0 and r >= 0 and c < a.w and r < ROWS then a.kind[key(a, c, r)] = kind end
end

local function outline(a, rng, shape, flip)
    local phase = { rng:random() * 6.3, rng:random() * 6.3, rng:random() * 6.3 }
    for r = 2, ROWS - 3 do
        for c = 1, a.w - 2 do
            local u = (c + 0.5) / a.w * 2 - 1
            local v = (r + 0.5) / ROWS * 2 - 1
            -- ragged: the edge wanders in and out
            local wobble = 1 + 0.07 * math.sin(u * 9 + phase[1]) + 0.06 * math.sin(v * 11 + phase[2])
                + 0.04 * math.sin((u + v) * 17 + phase[3])
            if SHAPES[shape].inside(u * wobble, v * wobble, flip) then set(a, c, r, "ground") end
        end
    end
end

-- A way six cells tall from a gate to the middle of the shape
local function corridor(a, fromC, row, toC)
    local step = fromC < toC and 1 or -1
    for c = fromC, toC, step do
        for r = row - 3, row + 2 do
            if get(a, c, r) == "void" then set(a, c, r, "ground") end
        end
    end
end

-- A winding river down the middle, with one or two bridges across it
local function river(a, rng, gateIn, gateOut)
    local wide, phase, mid = rng:random(6, 7), rng:random() * 6.3, a.w / 2 + rng:random(-3, 3)
    local banks = {}
    for r = 0, ROWS - 1 do
        local left = math.floor(mid + math.sin(r * 0.21 + phase) * 3.2 + math.sin(r * 0.53 + phase * 2) * 1.1 - wide / 2)
        banks[r] = { left, left + wide - 1 }
        for c = left, left + wide - 1 do
            if get(a, c, r) == "ground" then set(a, c, r, "water") end
        end
    end
    -- where a bridge could go: three rows with dry ground at both ends
    local spots = {}
    for r = 5, ROWS - 8 do
        local ok = true
        for dr = 0, 2 do
            local b = banks[r + dr]
            if get(a, b[1], r + dr) ~= "water" or get(a, b[2], r + dr) ~= "water"
                or get(a, b[1] - 2, r + dr) ~= "ground" or get(a, b[2] + 2, r + dr) ~= "ground" then ok = false end
        end
        if ok then spots[#spots + 1] = r end
    end
    if #spots == 0 then return false end
    local first = spots[rng:random(#spots)]
    local chosen = { first }
    if rng:random() < 0.6 then
        local far = {}
        for _, r in ipairs(spots) do
            if math.abs(r - first) >= 11 then far[#far + 1] = r end
        end
        if #far > 0 then chosen[2] = far[rng:random(#far)] end
    end
    -- a straight deck, from one bank clear across to the other
    for _, r in ipairs(chosen) do
        local from = math.min(banks[r][1], banks[r + 1][1], banks[r + 2][1])
        local to = math.max(banks[r][2], banks[r + 1][2], banks[r + 2][2])
        for dr = 0, 2 do
            for c = from, to do
                if get(a, c, r + dr) == "water" or get(a, c, r + dr) == "ground" then set(a, c, r + dr, "bridge") end
            end
        end
    end
    -- the worn path crosses at the first bridge
    local b = banks[first + 1]
    a.path = { { 0, gateIn }, { b[1] - 2, first + 1 }, { b[2] + 2, first + 1 }, { a.w - 1, gateOut } }
    return true
end

-- Whether every cell of a box is plain ground, and no gate is near
local function room(a, c0, r0, w, h, gates, allow)
    for r = r0, r0 + h - 1 do
        for c = c0, c0 + w - 1 do
            local kind = get(a, c, r)
            -- nothing is built up on a hilltop
            if kind ~= "ground" and not (allow and allow[kind]) then return false end
            if a.high[key(a, c, r)] then return false end
            if (c < 6 and math.abs(r - gates[1]) < 6) or (c > a.w - 7 and math.abs(r - gates[2]) < 6) then
                return false
            end
        end
    end
    return true
end

-- Whether a cell is within `near` cells of the worn path
local function byPath(a, c, r, near)
    for i = 1, #a.path - 1 do
        local x1, y1, x2, y2 = a.path[i][1], a.path[i][2], a.path[i + 1][1], a.path[i + 1][2]
        local dx, dy = x2 - x1, y2 - y1
        local t = math.max(0, math.min(1, ((c - x1) * dx + (r - y1) * dy) / math.max(1, dx * dx + dy * dy)))
        if (c - x1 - dx * t) ^ 2 + (r - y1 - dy * t) ^ 2 < near * near then return true end
    end
    return false
end

-- A rounded, flat-topped hill: high ground ringed by cliff (two cells deep on the south,
-- where the rock face shows), climbed by stairs on that side
local function hill(a, rng, gates)
    for _ = 1, 90 do
        local w, h = rng:random(8, 11), rng:random(6, 7)
        local c0, r0 = rng:random(2, a.w - w - 6), rng:random(3, ROWS - h - 10)
        -- the top: an ellipse squared off a little, its edge wandering
        local top, phase = {}, rng:random() * 6.3
        for c = 1, w do
            for r = 1, h do
                local u, v = (c - 0.5) / w * 2 - 1, (r - 0.5) / h * 2 - 1
                local edge = 1.12 + 0.16 * math.sin(math.atan2(v, u) * 3 + phase)
                if math.abs(u) ^ 2.6 + math.abs(v) ^ 2.6 <= edge then top[r * 100 + c] = true end
            end
        end
        local function high(c, r) return top[r * 100 + c] == true end
        -- stairs want four columns whose tops end on the same, lowest row
        local lowest, spots = 0, {}
        for c = 1, w do
            for r = 1, h do
                if high(c, r) then lowest = math.max(lowest, r) end
            end
        end
        for c = 1, w - 3 do
            if high(c, lowest) and high(c + 1, lowest) and high(c + 2, lowest) and high(c + 3, lowest) then
                spots[#spots + 1] = c
            end
        end
        local clear = #spots > 0 and room(a, c0 - 1, r0 - 1, w + 4, h + 7, gates)
        if clear then
            for c = c0, c0 + w + 1 do
                for r = r0, r0 + h + 2 do
                    if byPath(a, c, r, 1.5) then clear = false end
                end
            end
        end
        if clear then
            for c = 0, w + 1 do
                for r = 0, h + 2 do
                    if high(c, r) then
                        a.high[key(a, c0 + c, r0 + r)] = 1
                    else
                        local rim = high(c, r - 2)
                        for dr = -1, 1 do
                            for dc = -1, 1 do rim = rim or high(c + dc, r + dr) end
                        end
                        if rim then set(a, c0 + c, r0 + r, "cliff") end
                    end
                end
            end
            local first = spots[math.floor((#spots + 1) / 2)]
            for c = c0 + first, c0 + first + 3 do
                for r = r0 + lowest + 1, r0 + lowest + 2 do
                    set(a, c, r, "stair")
                    a.high[key(a, c, r)] = 0.5
                end
            end
            -- a few trees about its foot, clear of the way up
            local planted, wanted = 0, rng:random(2, 4)
            for _ = 1, 60 do
                if planted >= wanted then break end
                local c, r = c0 + rng:random(-4, w + 5), r0 + rng:random(-4, h + 6)
                local beside = c < c0 - 1 or c > c0 + w + 2 or r < r0 - 1 or r > r0 + h + 3
                local before = c >= c0 + first - 2 and c <= c0 + first + 5 and r > r0 + lowest
                if beside and not before and room(a, c - 1, r - 1, 3, 3, gates) and not byPath(a, c, r, 2) then
                    set(a, c, r, "tree")
                    a.trees[#a.trees + 1] = { c, r }
                    planted = planted + 1
                end
            end
            return true
        end
    end
    return false
end

local STAMP = { W = "wall", V = "vine", T = "tree", ["~"] = "water" }

-- Places one of a group of pieces somewhere it fits, with room to walk round it
local function stamp(a, rng, group, gates)
    local rows = group[rng:random(#group)]
    local w, h, mirror = #rows[1], #rows, rng:random() < 0.5
    for _ = 1, 40 do
        local c0, r0 = rng:random(1, a.w - w - 2), rng:random(2, ROWS - h - 3)
        if room(a, c0 - 2, r0 - 2, w + 4, h + 4, gates) then
            for r = 1, h do
                for c = 1, w do
                    local at = mirror and w - c + 1 or c
                    local kind = STAMP[rows[r]:sub(at, at)]
                    if kind == "tree" then a.trees[#a.trees + 1] = { c0 + c - 1, r0 + r - 1 } end
                    if kind then set(a, c0 + c - 1, r0 + r - 1, kind) end
                end
            end
            return true
        end
    end
    return false
end

--
-- Checking that it can be walked
--

local OPEN = { ground = true, water = true, bridge = true, stair = true }

-- Every open cell must be reachable from the way in: for a hero on foot, and for a
-- boss, which needs three cells by three. Vines count as shut, so nothing depends on
-- cutting one.
local function walkable(a, gates)
    local function flood(passable, startC, startR)
        local seen, queue, n = { [key(a, startC, startR)] = true }, { { startC, startR } }, 1
        local head = 1
        while queue[head] do
            local c, r = queue[head][1], queue[head][2]
            head = head + 1
            for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                local x, y = c + d[1], r + d[2]
                if x >= 0 and y >= 0 and x < a.w and y < ROWS and not seen[key(a, x, y)] and passable(x, y) then
                    seen[key(a, x, y)] = true
                    n = n + 1
                    queue[#queue + 1] = { x, y }
                end
            end
        end
        return seen, n
    end
    local function open(c, r) return OPEN[get(a, c, r)] == true end
    if not open(1, gates[1]) or not open(a.w - 2, gates[2]) then return false end
    local _, reached = flood(open, 1, gates[1])
    local total = 0
    for r = 0, ROWS - 1 do
        for c = 0, a.w - 1 do
            if open(c, r) then total = total + 1 end
        end
    end
    -- a few pockets behind scattered trees are harmless
    if reached < total - 6 then return false end

    local function wide(c, r)
        for dr = -1, 1 do
            for dc = -1, 1 do
                if not open(c + dc, r + dr) then return false end
            end
        end
        return true
    end
    if not wide(2, gates[1]) or not wide(a.w - 3, gates[2]) then return false end
    local big = flood(wide, 2, gates[1])
    if not big[key(a, a.w - 3, gates[2])] then return false end
    for r = 1, ROWS - 2 do
        for c = 1, a.w - 2 do
            if wide(c, r) and not big[key(a, c, r)] then return false end
        end
    end
    -- every hilltop must have been reached, since only stairs lead up
    for k in pairs(a.high) do
        if a.kind[k] == "ground" and not big[k] and wide(k % a.w, math.floor(k / a.w)) then return false end
    end
    return true
end

local function build(seed, index, shape, gates, hasRiver, plain)
    local rng = love.math.newRandomGenerator(seed % 2147483, index * 977 + plain.attempt)
    local flip = rng:random() < 0.5 and 1 or -1
    local a = newArea(SHAPES[shape].w)
    a.shape, a.gates = shape, gates
    outline(a, rng, shape, flip)
    local middle = math.floor(a.w / 2)
    corridor(a, 0, gates[1], middle)
    corridor(a, a.w - 1, gates[2], middle)
    a.path = { { 0, gates[1] }, { middle + rng:random(-4, 4), math.floor(ROWS / 2) + rng:random(-3, 3) },
               { a.w - 1, gates[2] } }
    if hasRiver then
        if not river(a, rng, gates[1], gates[2]) then return end
        a.river = true
    end
    local boss = index == AREAS
    -- hills, then the pieces; the boss's ground is left more open
    if not boss then
        for _ = 1, hasRiver and rng:random(1, 2) or 2 do
            if hill(a, rng, gates) then a.hills = (a.hills or 0) + 1 end
        end
    end
    local fewer = plain.fewer
    for _ = 1, (boss and 2 or rng:random(2, 3)) - fewer do stamp(a, rng, Pieces.ruins, gates) end
    if not hasRiver and fewer == 0 then stamp(a, rng, Pieces.ponds, gates) end
    for _ = 1, rng:random(2, 4) - fewer do stamp(a, rng, Pieces.groves, gates) end
    -- single trees
    for _ = 1, 10 - fewer * 5 do
        local c, r = rng:random(2, a.w - 3), rng:random(3, ROWS - 4)
        if room(a, c - 2, r - 2, 5, 5, gates) then
            set(a, c, r, "tree")
            a.trees[#a.trees + 1] = { c, r }
        end
    end
    return a
end

--
-- The whole land
--

-- Returns { areas = {...}, cols, width, height }. Each area also has c0, the column it
-- starts at, and left and right, its edges in pixels.
function Generate.land(seed)
    local rng = love.math.newRandomGenerator(seed % 2147483, 5)
    -- which shapes, in what order, and where the gates between them sit
    local order = {}
    for i, name in ipairs(ORDINARY) do order[i] = name end
    for i = #order, 2, -1 do
        local j = rng:random(i)
        order[i], order[j] = order[j], order[i]
    end
    local gates = {}
    for i = 0, AREAS do gates[i] = rng:random(15, ROWS - 16) end
    -- two or three areas have the river, never the first or the boss's
    local rivers = { [2] = true, [4] = true }
    if rng:random() < 0.4 then rivers[3] = true end

    local land = { areas = {}, cols = 0, height = ROWS * CELL }
    for index = 1, AREAS do
        local shape = index == AREAS and "clearing" or order[index]
        local pair = { gates[index - 1], gates[index] }
        local area
        for attempt = 1, 60 do
            local plain = { attempt = attempt, fewer = attempt > 40 and 1 or 0 }
            local try = build(seed, index, attempt > 50 and "clearing" or shape, pair, rivers[index], plain)
            if try and walkable(try, pair) then
                area = try
                break
            end
        end
        if not area then        -- the last resort: an open clearing, which always walks
            area = newArea(SHAPES.clearing.w)
            area.shape, area.gates = "clearing", pair
            outline(area, rng, "clearing", 1)
            corridor(area, 0, pair[1], 22)
            corridor(area, area.w - 1, pair[2], 22)
            area.path = { { 0, pair[1] }, { area.w - 1, pair[2] } }
            area.plain = true
        end
        area.index, area.c0 = index, land.cols
        area.left, area.right = area.c0 * CELL, (area.c0 + area.w) * CELL
        land.cols = land.cols + area.w
        land.areas[index] = area
    end
    land.width = land.cols * CELL
    return land
end

-- What is at a cell of the whole land, and how high
function Generate.at(land, col, row)
    if row < 0 or row >= ROWS or col < 0 or col >= land.cols then return "void", 0 end
    for _, a in ipairs(land.areas) do
        if col < a.c0 + a.w then
            local k = row * a.w + (col - a.c0)
            return a.kind[k] or "void", a.high[k] or 0
        end
    end
    return "void", 0
end

return Generate
