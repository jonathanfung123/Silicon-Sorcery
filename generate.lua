-- Builds a run's forest from its seed: six areas side by side, each an irregular shape,
-- joined by gated passages, with rivers and bridges, lakes, thorn walls, and hand-made pieces (pieces.lua) strewn in. The same seed always gives the same land, which replays
-- and online play rely on, so only the generator made here is asked for chance.
--
-- The land is a grid of 32 pixel cells. For each: void (raised land nobody can get up to),
-- ground, water, bridge, wall or vine. (The rest of the game also knows cliffs, stairs and
-- height, but none are built at present.)

local Pieces = require 'pieces'
local Grove = require 'grove'
local Crossing = require 'crossing'
local StartLevel = require 'startlevel'

local Generate = {}

local CELL = 32
local ROWS = 38
local TOP, TALL = 7, 24     -- the rows an area's shape fills; the rest is forest
local BOTTOM = TOP + TALL - 1
local AREAS = 6
local CROSSING = 4          -- the area laid out by hand for the Stalker (see crossing.lua)

Generate.CELL, Generate.ROWS, Generate.AREAS = CELL, ROWS, AREAS

local START_ROW = 19        -- the row of the way into the first area, where a run begins
local BIG_ROOM = 40         -- the clearance a boss needs, as in nav.lua
local BARRIER_CHANCE = 0.2  -- of an area having thorns grown right across it: about once a run

--
-- Shapes: whether a point of the area's box is inside the outline. u and v run -1 to 1.
--

local SHAPES = {
    clearing = { w = 34, inside = function(u, v) return u * u * 0.86 + v * v < 0.98 end },
    crescent = { w = 38, inside = function(u, v, flip)
        v = v * flip
        return u * u * 0.84 + v * v < 1 and u * u * 2.0 + (v + 1.15) * (v + 1.15) > 0.62
    end },
    gorge = { w = 40, inside = function(u, v, flip)
        return math.abs(v - 0.34 * math.sin(u * 2.6) * flip) < 0.60 and math.abs(u) < 0.98
    end },
    bend = { w = 36, inside = function(u, v, flip)
        v = v * flip
        return (v > -0.18 and v < 0.9 and u < 0.55 and u > -0.96) or (u > -0.06 and u < 0.96 and v > -0.92 and v < 0.7)
    end },
    twins = { w = 40, inside = function(u, v, flip)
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
    for r = TOP, BOTTOM do
        for c = 1, a.w - 2 do
            local u = (c + 0.5) / a.w * 2 - 1
            local v = (r - TOP + 0.5) / TALL * 2 - 1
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
    local wide, phase, mid = rng:random(4, 5), rng:random() * 6.3, a.w / 2 + rng:random(-3, 3)
    local banks = {}
    for r = 0, ROWS - 1 do
        local left = math.floor(mid + math.sin(r * 0.21 + phase) * 2.2 + math.sin(r * 0.53 + phase * 2) * 0.8 - wide / 2)
        banks[r] = { left, left + wide - 1 }
        for c = left, left + wide - 1 do
            if get(a, c, r) == "ground" then set(a, c, r, "water") end
        end
    end
    -- where a bridge could go: three rows with dry ground at both ends
    local spots = {}
    for r = TOP + 2, BOTTOM - 4 do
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
            if math.abs(r - first) >= 8 then far[#far + 1] = r end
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
            if kind ~= "ground" and not (allow and allow[kind]) then return false end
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

--
-- Lakes
--

-- A pool with a wandering shore, along the top or the bottom of the area, so there is a
-- way past it
local function lake(a, rng, gates)
    for _ = 1, 40 do
        local w, h = rng:random(10, 14), rng:random(7, 9)
        local c0 = rng:random(5, a.w - w - 5)
        local top = rng:random(2) == 1
        local r0 = top and TOP + rng:random(0, 1) or BOTTOM + 1 - h - rng:random(0, 1)
        local clear = true
        for c = c0 - 2, c0 + w + 1 do
            for r = r0 - 2, r0 + h + 1 do
                if (c < 7 and math.abs(r - gates[1]) < 4) or (c > a.w - 8 and math.abs(r - gates[2]) < 4) then clear = false end
            end
        end
        if clear then
            local phase = { rng:random() * 6.3, rng:random() * 6.3 }
            local function wet(c, r, grow)
                local u, v = (c + 0.5 - c0) / w * 2 - 1, (r + 0.5 - r0) / h * 2 - 1
                local angle = math.atan2(v, u)
                local edge = 0.9 + 0.14 * math.sin(angle * 3 + phase[1]) + 0.08 * math.sin(angle * 5 + phase[2])
                return u * u + v * v < edge + grow
            end
            for c = math.max(1, c0 - 4), math.min(a.w - 2, c0 + w + 3) do
                for r = math.max(TOP, r0 - 4), math.min(BOTTOM, r0 + h + 3) do
                    if wet(c, r, 0) then set(a, c, r, "water")
                    elseif wet(c, r, 0.8) then set(a, c, r, "ground") end
                end
            end
            a.lake = true
            return true
        end
    end
    return false
end

-- A worn path from gate to gate that goes round whatever water there is. By a
-- river it still crosses at the bridge, and may run along the bank.
local function route(a, rng, gates)
    local over = a.river and { a.path[2], a.path[3] }          -- the bridge's two ends
    local function dry(x, y)
        for dr = -1, 1 do
            for dc = -1, 1 do
                local c, r = math.floor(x + 0.5) + dc, math.floor(y + 0.5) + dr
                local kind = get(a, c, r)
                if kind == "water" and not over then return false end
            end
        end
        return true
    end
    local function clear(from, to)
        local x1, y1, x2, y2 = from[1], from[2], to[1], to[2]
        local n = math.max(1, math.ceil(math.max(math.abs(x2 - x1), math.abs(y2 - y1)) * 2))
        for k = 0, n do
            local x, y = x1 + (x2 - x1) * k / n, y1 + (y2 - y1) * k / n
            if x > 1 and x < a.w - 2 and not dry(x, y) then return false end
        end
        return true
    end
    local first, last = { 0, gates[1] }, { a.w - 1, gates[2] }
    local middle = math.floor(a.w / 2)
    for _ = 1, 150 do
        local west = over and over[1][1] or middle - 2
        local east = over and over[2][1] or middle + 2
        local function row(gate) return math.max(TOP + 2, math.min(BOTTOM - 2, gate + rng:random(-7, 7))) end
        local one = { rng:random(6, math.max(6, west - 2)), row(gates[1]) }
        local two = { rng:random(math.min(a.w - 7, east + 2), a.w - 7), row(gates[2]) }
        local path = over and { first, one, over[1], over[2], two, last } or { first, one, two, last }
        local good = true
        for i = 1, #path - 1 do
            if not (over and path[i] == over[1]) then good = good and clear(path[i], path[i + 1]) end
        end
        if good then
            a.path = path
            -- open ground all along it
            for c = 1, a.w - 2 do
                for r = TOP, BOTTOM do
                    if get(a, c, r) == "void" and byPath(a, c, r, 2.5) then set(a, c, r, "ground") end
                end
            end
            return true
        end
    end
    return false
end

--
-- Thorns
--

-- A wall of thorns: a straight run, as often as not with a turn at its end
local function thicket(a, rng, gates, boss)
    for _ = 1, 150 do
        local c, r = rng:random(2, a.w - 3), rng:random(TOP + 1, BOTTOM - 1)
        local across = rng:random() < 0.55
        local run = {}
        local dc, dr = across and 1 or 0, across and 0 or 1
        for _ = 1, rng:random(2, 8) do
            run[#run + 1] = { c, r }
            c, r = c + dc, r + dr
        end
        if rng:random() < 0.5 then
            c, r = c - dc, r - dr
            local turn = rng:random() < 0.5 and 1 or -1
            for _ = 1, rng:random(2, 4) do
                c, r = c + (across and 0 or turn), r + (across and turn or 0)
                run[#run + 1] = { c, r }
            end
        end
        local clear = true
        for _, at in ipairs(run) do
            -- the boss can't leap, so on its ground there is room all round for it; elsewhere
            -- monsters go over, and a cell between is enough for a hero
            local clearance = boss and 3 or 1
            clear = clear and room(a, at[1] - clearance, at[2] - clearance, clearance * 2 + 1, clearance * 2 + 1, gates)
                and not byPath(a, at[1], at[2], 2.5)
        end
        if clear then
            for _, at in ipairs(run) do set(a, at[1], at[2], "vine") end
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
        local c0, r0 = rng:random(1, a.w - w - 2), rng:random(TOP, BOTTOM - h)
        if room(a, c0 - 3, r0 - 3, w + 6, h + 6, gates) then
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

-- (a barrier's hedge counts as open: it is there to be cut through)
local OPEN = { ground = true, water = true, bridge = true, hedge = true }

-- Every open cell must be reachable from the way in: for a hero on foot, and for a
-- boss, which needs three cells by three. On the boss's ground vines count as shut;
-- elsewhere they can be cut by heroes and leapt by monsters, so they don't.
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
    local function open(c, r)
        local kind = get(a, c, r)
        return OPEN[kind] == true or (a.leapable == true and kind == "vine")
    end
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
    return true
end

-- Scraps of raised land left standing alone in a clearing are levelled
local function tidy(a)
    local seen = {}
    for r = 0, ROWS - 1 do
        for c = 0, a.w - 1 do
            if not seen[key(a, c, r)] and get(a, c, r) == "void" then
                local queue, head, edge = { { c, r } }, 1, false
                seen[key(a, c, r)] = true
                while queue[head] do
                    local x, y = queue[head][1], queue[head][2]
                    head = head + 1
                    edge = edge or x == 0 or y == 0 or x == a.w - 1 or y == ROWS - 1
                    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                        local nx, ny = x + d[1], y + d[2]
                        if nx >= 0 and ny >= 0 and nx < a.w and ny < ROWS and not seen[key(a, nx, ny)]
                            and get(a, nx, ny) == "void" then
                            seen[key(a, nx, ny)] = true
                            queue[#queue + 1] = { nx, ny }
                        end
                    end
                end
                if not edge and #queue <= 12 then
                    for _, at in ipairs(queue) do set(a, at[1], at[2], "ground") end
                end
            end
        end
    end
end

-- Thorns grown right across an area, two cells thick, so the only way on is to cut
-- through. A column qualifies if nothing in it could be walked or waded round: no water,
-- or bridge. Their cells are "hedge".
local function barriers(a, rng, gates, wanted)
    local function column(c)
        local open = 0
        for r = 0, ROWS - 1 do
            local kind = get(a, c, r)
            if kind == "water" or kind == "bridge" then return nil end
            if kind ~= "void" then open = open + 1 end
        end
        return open
    end
    local spots = {}
    for c = 9, a.w - 11 do
        if column(c) and column(c + 1) then spots[#spots + 1] = c end
    end
    local grown = {}
    while #spots > 0 and #grown < wanted do
        local c = spots[rng:random(#spots)]
        for r = 0, ROWS - 1 do
            for x = c, c + 1 do
                local kind = get(a, x, r)
                if kind ~= "void" and kind ~= "wall" then set(a, x, r, "hedge") end
            end
        end
        -- a tree caught in it gives way
        for i = #a.trees, 1, -1 do
            if a.trees[i][1] == c or a.trees[i][1] == c + 1 then table.remove(a.trees, i) end
        end
        grown[#grown + 1] = c
        local far = {}
        for _, other in ipairs(spots) do
            if math.abs(other - c) >= 14 then far[#far + 1] = other end
        end
        spots = far
    end
    a.barriers = grown
end

local function build(seed, index, shape, gates, features, plain)
    local rng = love.math.newRandomGenerator(seed % 2147483, index * 977 + plain.attempt)
    local flip = rng:random() < 0.5 and 1 or -1
    local boss = index == AREAS
    local a = newArea(SHAPES[shape].w)
    a.shape, a.gates = shape, gates
    outline(a, rng, shape, flip)
    local middle = math.floor(a.w / 2)
    local centre = TOP + math.floor(TALL / 2)
    corridor(a, 0, gates[1], middle)
    corridor(a, a.w - 1, gates[2], middle)
    a.path = { { 0, gates[1] }, { middle + rng:random(-4, 4), centre + rng:random(-3, 3) },
               { a.w - 1, gates[2] } }
    if features.river then
        if not river(a, rng, gates[1], gates[2]) then return end
        a.river = true
    end
    local fewer = plain.fewer
    -- the lake first, then the path round it; the boss's ground is left more open
    if not boss then
        if features.lake and not lake(a, rng, gates) then return end
        if not route(a, rng, gates) then return end
    end
    for _ = 1, 1 - fewer do stamp(a, rng, Pieces.ruins, gates) end
    if not features.river and not features.lake and fewer == 0 then stamp(a, rng, Pieces.ponds, gates) end
    a.leapable = not boss
    for _ = 1, (boss and 4 or rng:random(3, 5)) - fewer * 2 do thicket(a, rng, gates, boss) end
    for _ = 1, rng:random(1, 2) - fewer do stamp(a, rng, Pieces.groves, gates) end
    -- single trees
    for _ = 1, 5 - fewer * 3 do
        local c, r = rng:random(2, a.w - 3), rng:random(TOP + 1, BOTTOM - 1)
        if room(a, c - 3, r - 3, 7, 7, gates) then
            set(a, c, r, "tree")
            a.trees[#a.trees + 1] = { c, r }
        end
    end
    tidy(a)
    if not boss and rng:random() < BARRIER_CHANCE then barriers(a, rng, gates, 1) end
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
    gates[0] = START_ROW                -- every run begins at the same spot on the left
    gates[1] = StartLevel.GATE          -- the first level is laid out by hand (see startlevel.lua)
    gates[AREAS - 1] = Grove.GATE      -- the last passage leads into the grove's way in
    gates[CROSSING - 1], gates[CROSSING] = Crossing.GATE, Crossing.GATE
    -- the second and fifth areas have the river, and one of the first and third gets a
    -- lake. The hand-built ground takes neither.
    local rivers = { [2] = true, [5] = true }
    local lakes = {}
    local watery = rng:random() < 0.5 and 3 or 1
    lakes[watery] = true
    local land = { areas = {}, cols = 0, height = ROWS * CELL }
    for index = 1, AREAS do
        local shape = index == AREAS and "clearing" or order[index]
        local pair = { gates[index - 1], gates[index] }
        -- the boss's area and the mini boss's are laid out by hand (see grove.lua, crossing.lua)
        local area = index == AREAS and Grove.area() or index == CROSSING and Crossing.area()
                    or index == 1 and StartLevel.area() or nil
        for attempt = 1, area and 0 or 60 do
            local plain = { attempt = attempt, fewer = attempt > 40 and 1 or 0 }
            local features = { river = rivers[index], lake = lakes[index] }
            local try = build(seed, index, attempt > 50 and "clearing" or shape, pair, features, plain)
            if try and walkable(try, pair) then
                area = try
                break
            end
        end
        if not area then        -- the last resort: an open clearing, which always walks
            area = newArea(SHAPES.clearing.w)
            area.shape, area.gates = "clearing", pair
            outline(area, rng, "clearing", 1)
            corridor(area, 0, pair[1], 17)
            corridor(area, area.w - 1, pair[2], 17)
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
