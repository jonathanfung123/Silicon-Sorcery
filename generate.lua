-- Builds a run's forest from its seed: six areas side by side, each an irregular shape,
-- joined by gated passages, with rivers and bridges, lakes, cliffs stacked in tiers with
-- stairs up each, thorn walls, and hand-made pieces (pieces.lua) strewn in. The same seed always gives the same land, which replays
-- and online play rely on, so only the generator made here is asked for chance.
--
-- The land is a grid of 32 pixel cells. For each: void (raised land nobody can get up to),
-- ground, water, bridge, wall, vine, cliff or stair, and how high it is: 0 on the low
-- ground, 1 to 3 up the tiers of a cliff, and halfway between on stairs.

local Pieces = require 'pieces'
local Grove = require 'grove'
local Crossing = require 'crossing'

local Generate = {}

local CELL = 32
local ROWS = 38
local AREAS = 6
local CROSSING = 4          -- the area laid out by hand for the Stalker (see crossing.lua)

Generate.CELL, Generate.ROWS, Generate.AREAS = CELL, ROWS, AREAS

local START_ROW = 19        -- the row of the way into the first area, where a run begins
local BIG_ROOM = 40         -- the clearance a boss needs, as in nav.lua
local BARRIER_CHANCE = 0.2  -- of an area having thorns grown right across it: about once a run
local WIDEN = 14            -- cells added to an area's shape, for its cliffs and lake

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

-- How big a cliff can be, largest first: its low tier's width and height in cells. The
-- bigger ones have room for more tiers on top.
local CLIFF_SIZES = { { 22, 22 }, { 19, 17 }, { 17, 14 }, { 11, 8 } }
local TIERS = 3
local SIDE, BACK, FRONT = 3, 3, 5   -- cells each tier stands back from the one below

-- The tiers of a w by h cliff, lowest first, each a set of cells keyed r * 100 + c
local function tiers(rng, w, h)
    local base, phase = {}, rng:random() * 6.3
    for c = 1, w do
        for r = 1, h do
            -- an ellipse squared off a little, its edge wandering
            local u, v = (c - 0.5) / w * 2 - 1, (r - 0.5) / h * 2 - 1
            local edge = 1.12 + 0.16 * math.sin(math.atan2(v, u) * 3 + phase)
            if math.abs(u) ^ 2.6 + math.abs(v) ^ 2.6 <= edge then base[r * 100 + c] = true end
        end
    end
    -- stairs want four columns whose tier ends on the same, lowest row
    local function steps(mask)
        local lowest, spots = 0, {}
        for r = 1, h do
            for c = 1, w do
                if mask[r * 100 + c] then lowest = math.max(lowest, r) end
            end
        end
        for c = 1, w - 3 do
            local k = lowest * 100 + c
            if mask[k] and mask[k + 1] and mask[k + 2] and mask[k + 3] then spots[#spots + 1] = c end
        end
        return lowest, spots
    end
    local stack = {}
    local mask = base
    for level = 1, TIERS do
        local lowest, spots = steps(mask)
        if #spots == 0 then break end
        stack[level] = { mask = mask, lowest = lowest, spots = spots }
        -- the next one up: what is left standing well back from this one's edges
        local up, count = {}, 0
        for r = 1, h do
            for c = 1, w do
                local inside = true
                for dr = -BACK, FRONT do
                    for dc = -SIDE, SIDE do
                        inside = inside and c + dc >= 1 and c + dc <= w and mask[(r + dr) * 100 + c + dc] == true
                    end
                end
                if inside then up[r * 100 + c], count = true, count + 1 end
            end
        end
        if count < 12 then break end
        mask = up
    end
    return stack
end

-- Flat-topped high ground ringed by cliff (two cells deep on the south, where the rock
-- face shows), tier on tier, each climbed by stairs on its south side. `keepPath` is for
-- a path already laid, which it must stand clear of.
local function cliff(a, rng, gates, w, h, keepPath)
    local stack = tiers(rng, w, h)
    if #stack == 0 then return false end
    for _ = 1, 120 do
        -- three cells all round, which is what a boss needs to get by; the way round it,
        -- and the foot of its stairs, must be on the map
        local c0, r0 = rng:random(4, math.max(4, a.w - w - 6)), rng:random(5, math.max(5, ROWS - h - 9))
        local clear = c0 + w + 4 <= a.w - 2 and r0 + h + 5 <= ROWS - 3
        -- room for it and a way round it
        for c = c0 - 3, c0 + w + 4 do
            if not clear then break end
            for r = r0 - 3, r0 + h + 5 do
                local kind = get(a, c, r)
                if (kind ~= "ground" and kind ~= "void") or a.high[key(a, c, r)]
                    or (c < 7 and math.abs(r - gates[1]) < 5) or (c > a.w - 8 and math.abs(r - gates[2]) < 5)
                    or (keepPath and byPath(a, c, r, 1.5)) then
                    clear = false
                end
            end
        end
        if clear then
            -- the clearing opens out to hold it
            for c = c0 - 3, c0 + w + 4 do
                for r = r0 - 3, r0 + h + 5 do set(a, c, r, "ground") end
            end
            local function level(c, r)
                for l = #stack, 1, -1 do
                    if stack[l].mask[r * 100 + c] and c >= 1 and c <= w then return l end
                end
                return 0
            end
            for c = 0, w + 1 do
                for r = 0, h + 2 do
                    local own = level(c, r)
                    if own > 0 then a.high[key(a, c0 + c, r0 + r)] = own end
                    local rim = level(c, r - 2) > own
                    for dr = -1, 1 do
                        for dc = -1, 1 do rim = rim or level(c + dc, r + dr) > own end
                    end
                    if rim then set(a, c0 + c, r0 + r, "cliff") end
                end
            end
            -- stairs, to one side and then the other, so the climb winds
            local side = rng:random(2)
            for l, tier in ipairs(stack) do
                local spots = tier.spots
                local pick = l == 1 and math.floor((#spots + 1) / 2) or ((l + side) % 2 == 0 and 1 or #spots)
                local first = spots[pick]
                for c = c0 + first, c0 + first + 3 do
                    for r = r0 + tier.lowest + 1, r0 + tier.lowest + 2 do
                        set(a, c, r, "stair")
                        a.high[key(a, c, r)] = l - 0.5
                    end
                end
            end
            -- a few trees about its foot, clear of the way up
            local planted, wanted = 0, rng:random(2, 4)
            for _ = 1, 60 do
                if planted >= wanted then break end
                local c, r = c0 + rng:random(-4, w + 5), r0 + rng:random(-4, h + 6)
                local beside = c < c0 - 1 or c > c0 + w + 2 or r < r0 - 1 or r > r0 + h + 3
                local before = c >= c0 - 1 and c <= c0 + w and r > r0 + h
                if beside and not before and room(a, c - 1, r - 1, 3, 3, gates) and not byPath(a, c, r, 2) then
                    set(a, c, r, "tree")
                    a.trees[#a.trees + 1] = { c, r }
                    planted = planted + 1
                end
            end
            a.tiers = math.max(a.tiers or 0, #stack)
            return true
        end
    end
    return false
end

--
-- Lakes
--

-- A great pool with a wandering shore, along the top or the bottom of the area, so there
-- is a way past it. The widest have an island, reached by wading.
local function lake(a, rng, gates)
    for _ = 1, 40 do
        local w, h = rng:random(16, 24), rng:random(12, 17)
        local c0 = rng:random(5, a.w - w - 5)
        local top = rng:random(2) == 1
        local r0 = top and rng:random(2, 4) or ROWS - h - rng:random(2, 4)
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
            local island = w >= 19 and h >= 13 and rng:random() < 0.6
            for c = math.max(1, c0 - 4), math.min(a.w - 2, c0 + w + 3) do
                for r = math.max(2, r0 - 4), math.min(ROWS - 3, r0 + h + 3) do
                    local u, v = (c + 0.5 - c0) / w * 2 - 1, (r + 0.5 - r0) / h * 2 - 1
                    if wet(c, r, 0) and not (island and u * u * 1.3 + v * v < 0.12) then set(a, c, r, "water")
                    elseif wet(c, r, 0.8) then set(a, c, r, "ground") end
                end
            end
            a.lake = true
            return true
        end
    end
    return false
end

-- A worn path from gate to gate that goes round whatever water and cliff there is. By a
-- river it still crosses at the bridge, and may run along the bank.
local function route(a, rng, gates)
    local over = a.river and { a.path[2], a.path[3] }          -- the bridge's two ends
    local function dry(x, y)
        for dr = -1, 1 do
            for dc = -1, 1 do
                local c, r = math.floor(x + 0.5) + dc, math.floor(y + 0.5) + dr
                local kind = get(a, c, r)
                if (kind == "water" and not over) or kind == "cliff" or kind == "stair" or a.high[key(a, c, r)] then
                    return false
                end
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
        local one = { rng:random(6, math.max(6, west - 2)), rng:random(4, ROWS - 5) }
        local two = { rng:random(math.min(a.w - 7, east + 2), a.w - 7), rng:random(4, ROWS - 5) }
        local path = over and { first, one, over[1], over[2], two, last } or { first, one, two, last }
        local good = true
        for i = 1, #path - 1 do
            if not (over and path[i] == over[1]) then good = good and clear(path[i], path[i + 1]) end
        end
        if good then
            a.path = path
            -- open ground all along it
            for c = 1, a.w - 2 do
                for r = 2, ROWS - 3 do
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
        local c, r = rng:random(2, a.w - 3), rng:random(3, ROWS - 4)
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
        local c0, r0 = rng:random(1, a.w - w - 2), rng:random(2, ROWS - h - 3)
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
local OPEN = { ground = true, water = true, bridge = true, stair = true, hedge = true }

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
    -- every hilltop must have been reached, since only stairs lead up
    for k in pairs(a.high) do
        if a.kind[k] == "ground" and not big[k] and wide(k % a.w, math.floor(k / a.w)) then return false end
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
-- bridge, cliff or high ground. Their cells are "hedge".
local function barriers(a, rng, gates, wanted)
    local function column(c)
        local open = 0
        for r = 0, ROWS - 1 do
            local kind = get(a, c, r)
            if kind == "water" or kind == "bridge" or kind == "cliff" or kind == "stair" or a.high[key(a, c, r)] then
                return nil
            end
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
    -- all but the boss's are widened, to make room for great cliffs and lakes
    local a = newArea(SHAPES[shape].w + (boss and 0 or WIDEN))
    a.shape, a.gates = shape, gates
    outline(a, rng, shape, flip)
    local middle = math.floor(a.w / 2)
    corridor(a, 0, gates[1], middle)
    corridor(a, a.w - 1, gates[2], middle)
    a.path = { { 0, gates[1] }, { middle + rng:random(-4, 4), math.floor(ROWS / 2) + rng:random(-3, 3) },
               { a.w - 1, gates[2] } }
    if features.river then
        if not river(a, rng, gates[1], gates[2]) then return end
        a.river = true
    end
    local fewer = plain.fewer
    -- the lake and the great cliff first, then the path round them; the boss's ground is
    -- left more open
    if not boss then
        if features.lake and not lake(a, rng, gates) then return end
        -- as big as there is room for, settling for less after failed tries
        local from = (features.lake and 3 or features.river and 2 or 1) + math.floor((plain.attempt - 1) / 15)
        if features.great then from = 1 end
        if from == 1 and rng:random() < 0.35 then from = 2 end
        for size = math.min(from, #CLIFF_SIZES), #CLIFF_SIZES do
            if cliff(a, rng, gates, CLIFF_SIZES[size][1], CLIFF_SIZES[size][2]) then break end
        end
        if features.great and plain.attempt <= 40 and (a.tiers or 0) < 2 then return end
        if not route(a, rng, gates) then return end
        local small = CLIFF_SIZES[#CLIFF_SIZES]
        if rng:random() < 0.6 then cliff(a, rng, gates, small[1], small[2], true) end
    end
    for _ = 1, (boss and 2 or rng:random(2, 3)) - fewer do stamp(a, rng, Pieces.ruins, gates) end
    if not features.river and not features.lake and fewer == 0 then stamp(a, rng, Pieces.ponds, gates) end
    a.leapable = not boss
    for _ = 1, (boss and 4 or rng:random(8, 11)) - fewer * 4 do thicket(a, rng, gates, boss) end
    for _ = 1, rng:random(2, 4) - fewer do stamp(a, rng, Pieces.groves, gates) end
    -- single trees
    for _ = 1, 10 - fewer * 5 do
        local c, r = rng:random(2, a.w - 3), rng:random(3, ROWS - 4)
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
    gates[AREAS - 1] = Grove.GATE      -- the last passage leads into the grove's way in
    gates[CROSSING - 1], gates[CROSSING] = Crossing.GATE, Crossing.GATE
    -- the second and fifth areas have the river; of the first and third, one gets a lake
    -- and the other a great cliff in tiers. The hand-built ground takes neither.
    local rivers = { [2] = true, [5] = true }
    local lakes = {}
    local watery = rng:random() < 0.5 and 3 or 1
    lakes[watery] = true
    local great = 4 - watery
    local land = { areas = {}, cols = 0, height = ROWS * CELL }
    for index = 1, AREAS do
        local shape = index == AREAS and "clearing" or order[index]
        local pair = { gates[index - 1], gates[index] }
        -- the boss's area and the mini boss's are laid out by hand (see grove.lua, crossing.lua)
        local area = index == AREAS and Grove.area() or index == CROSSING and Crossing.area() or nil
        for attempt = 1, area and 0 or 60 do
            local plain = { attempt = attempt, fewer = attempt > 40 and 1 or 0 }
            local features = { river = rivers[index], lake = lakes[index], great = index == great }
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
