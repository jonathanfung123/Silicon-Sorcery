-- The first map: a forest built afresh for each run from its seed (see generate.lua):
-- six areas joined by gates (the fourth and last are hand-built, see crossing.lua and
-- grove.lua), with ruins, vine thickets and trees, a river with bridges
-- and hills with stairs. This module turns that into solids and draws it. Walls, vines
-- and trees are drawn in order of depth with everyone else (see depth.lua), so you can
-- walk in front of them or behind.
-- Uses the globals `player` and `enemies` from main.lua only to see who is behind a tree.

local Collide = require 'collide'
local Heroes = require 'heroes'
local Anim = require 'anim'
local Generate = require 'generate'

local Forest = {}

local CELL, ROWS = Generate.CELL, Generate.ROWS
local HUT_SCALE = 2.4                   -- sprites/hut.png is 69 x 65: the door fits a hero
local HUT_W = 69 * HUT_SCALE
local TRUNK_RADIUS = 12
local TAP_RADIUS = 26           -- the grove's root taps (see grove.lua)
local PERCH_RADIUS = 13         -- the crossing's crossbow perches (see crossing.lua)
local TREE_SCALE = 2            -- screen pixels to each pixel of the tree art
-- the trees: where the foot is in the art, how high the crown leans from, and half the
-- width and the height of the leaves on screen
local TREES = {
    tree_a = { ox = 24, oy = 63, joint = 25, half = 48, tall = 128 },
    tree_b = { ox = 24, oy = 63, joint = 25, half = 48, tall = 128 },
    tree_c = { ox = 24, oy = 63, joint = 25, half = 48, tall = 128 },    -- in blossom
    tree_d = { ox = 32, oy = 89, joint = 36, half = 64, tall = 180 },    -- tall and old
}
local RISE = 22                 -- how far a wall stands above its footprint
local SCREEN = 800

Forest.name = "Forest"
Forest.width, Forest.height = SCREEN, ROWS * CELL

local seed = 1
local land                      -- the generated grid and areas, for this seed
local things                    -- what stands in it: walls, vines, trees, gates
local images, wallArt = {}, {}
local art = {}                  -- area number -> its painted pictures
local underfoot = {}            -- area number -> what the ground is, pixel by pixel
local nearRails = {}            -- each painted bridge's near rail, drawn in depth order
local waterShader, windShader

-- A run's forest comes from its seed. Setting a new one throws the old land away.
function Forest.setSeed(value)
    if value ~= seed or not land then
        seed, land, things, art, wallArt, nearRails = value, nil, nil, {}, {}, {}
    end
end

local function ensureLand()
    if not land then
        land = Generate.land(seed)
        Forest.width = land.width
        things = nil
    end
    return land
end

-- The edges of the area a round is fought in
function Forest.area(round)
    local a = ensureLand().areas[math.max(1, math.min(Generate.AREAS, round or 1))]
    return a.left, a.right
end

-- Which area a point across the map is in
function Forest.areaAt(x)
    for i, a in ipairs(ensureLand().areas) do
        if x < a.right then return i end
    end
    return Generate.AREAS
end

--
-- Bridges: a deck that bows upward across its cells, a little wider than they are, with a
-- rail along each side that nobody can walk through (shots and sight pass over)
--

local BOW = 15              -- how far the middle of the deck rises from its ends
local WIDER = 11            -- how far the deck reaches past its cells, above and below
local RAIL, RAIL_STEP = 4, 32     -- its thickness each side, and the length of its pieces
local NEAR_RAIL = 12              -- how far inside the near rail walkers are stopped, to keep their feet off it

-- Each bridge as one rectangle of map pixels: joined bridge cells
local function spans(L)
    if L.bridges then return L.bridges end
    L.bridges = {}
    local seen = {}
    for row = 0, ROWS - 1 do
        for col = 0, L.cols - 1 do
            if Generate.at(L, col, row) == "bridge" and not seen[row * 1000 + col] then
                local queue, head = { { col, row } }, 1
                local c1, c2, r1, r2 = col, col, row, row
                seen[row * 1000 + col] = true
                while queue[head] do
                    local c, r = queue[head][1], queue[head][2]
                    head = head + 1
                    c1, c2, r1, r2 = math.min(c1, c), math.max(c2, c), math.min(r1, r), math.max(r2, r)
                    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                        local x, y = c + d[1], r + d[2]
                        if Generate.at(L, x, y) == "bridge" and not seen[y * 1000 + x] then
                            seen[y * 1000 + x] = true
                            queue[#queue + 1] = { x, y }
                        end
                    end
                end
                table.insert(L.bridges, { x1 = c1 * CELL, x2 = (c2 + 1) * CELL, top = r1 * CELL, bottom = (r2 + 1) * CELL })
            end
        end
    end
    return L.bridges
end

-- The deck's two edges at a point across a bridge
local function edges(b, x)
    local rise = BOW * math.sin(math.pi * math.max(0, math.min(1, (x - b.x1) / (b.x2 - b.x1))))
    return b.top - WIDER - rise, b.bottom + WIDER - rise
end

local function onDeck(x, y)
    for _, b in ipairs(spans(ensureLand())) do
        if x >= b.x1 and x < b.x2 then
            local top, bottom = edges(b, x)
            if y >= top and y <= bottom then return true end
        end
    end
    return false
end

local function cell(x, y)
    return Generate.at(ensureLand(), math.floor(x / CELL), math.floor(y / CELL))
end

-- Water to wade in: not on a bridge's deck, but under one where its curve leaves a gap
local function isWater(x, y)
    local kind = cell(x, y)
    return (kind == "water" or kind == "bridge") and not onDeck(x, y)
end
-- Whether (x, y) is within a bridge's deck, over water or not
function Forest.onBridge(x, y)
    return onDeck(x, y)
end

-- Where there is water beneath a bridge's deck, for swimming under it
function Forest.underBridge(x, y)
    local kind = cell(x, y)
    return (kind == "water" or kind == "bridge") and onDeck(x, y)
end

-- Whether someone standing at (x, y) is under a bridge or beyond it, so that it hides
-- them: on its span, with their waterline no nearer than its near edge
function Forest.behindBridge(x, y)
    for _, b in ipairs(spans(ensureLand())) do
        if x > b.x1 - 14 and x < b.x2 + 14 then
            local top, bottom = edges(b, x)
            if y + 11 < bottom + 8 and y > top - 60 then return true end
        end
    end
    return false
end

local function heightAt(x, y)
    local _, high = cell(x, y)
    return high
end

-- Where a hero stands on coming into a round's area: at its left side. In the first
-- area that is the same spot every run (see START_ROW in generate.lua).
function Forest.start(round)
    local index = math.max(1, math.min(Generate.AREAS, round or 1))
    local a = ensureLand().areas[index]
    local x = a.left + 150
    local y = a.gates[1] * CELL
    if a.start then                 -- a hand-laid map says exactly where
        x, y = a.left + (a.start[1] + 0.5) * CELL, (a.start[2] + 0.5) * CELL
    end
    -- open ground near there
    for ring = 0, 14 do
        for i = 0, 15 do
            local px = x + math.cos(i * math.pi / 8) * ring * 24
            local py = y + math.sin(i * math.pi / 8) * ring * 24
            local ok = true
            for dx = -32, 32, 32 do
                for dy = -32, 32, 32 do
                    local kind, high = cell(px + dx, py + dy)
                    if kind ~= "ground" or high > 0 then ok = false end
                end
            end
            if ok and px > a.left + (a.start and 0 or 80) then return px, py end
        end
    end
    return x, y
end

--
-- What stands in the land
--

-- Runs of cells of one kind, as rectangles: along each row, then rows alike joined
local function runs(L, kind, fn)
    local open = {}
    for row = 0, ROWS - 1 do
        local seen, col = {}, 0
        while col < L.cols do
            if Generate.at(L, col, row) == kind then
                local from = col
                while col < L.cols and Generate.at(L, col, row) == kind do col = col + 1 end
                local key = from .. ":" .. col
                seen[key] = true
                open[key] = open[key] or { from = from, to = col, top = row }
                open[key].bottom = row
            else
                col = col + 1
            end
        end
        local done = {}
        for key, r in pairs(open) do
            if not seen[key] then done[#done + 1] = key end
        end
        table.sort(done)
        for _, key in ipairs(done) do
            local r = open[key]
            fn(r.from, r.top, r.to - r.from, r.bottom - r.top + 1)
            open[key] = nil
        end
    end
    local left = {}
    for key in pairs(open) do left[#left + 1] = key end
    table.sort(left)
    for _, key in ipairs(left) do
        local r = open[key]
        fn(r.from, r.top, r.to - r.from, r.bottom - r.top + 1)
    end
end

-- Walls and vines as straight pieces: runs along a row first, what is left downward
local function lines(L, kind, fn)
    local used = {}
    local function is(c, r) return Generate.at(L, c, r) == kind and not used[r * 1000 + c] end
    for r = 0, ROWS - 1 do
        for c = 0, L.cols - 1 do
            if is(c, r) and is(c + 1, r) then
                local n = 0
                while is(c + n, r) do used[r * 1000 + c + n] = true n = n + 1 end
                fn(c * CELL, r * CELL, n * CELL, CELL)
            end
        end
    end
    for c = 0, L.cols - 1 do
        for r = 0, ROWS - 1 do
            if is(c, r) then
                local n = 0
                while is(c, r + n) do used[(r + n) * 1000 + c] = true n = n + 1 end
                fn(c * CELL, r * CELL, CELL, n * CELL)
            end
        end
    end
end

local function arrange(L)
    local t = { walls = {}, vines = {}, trees = {}, gates = {}, taps = {}, perches = {}, cages = {},
                snares = {}, spawns = {}, chests = {}, fires = {}, huts = {} }
    for _, a in ipairs(L.areas) do
        -- the first level's slimes, chests and campfire (see startlevel.lua)
        for _, s in ipairs(a.spawns or {}) do
            t.spawns[#t.spawns + 1] = { x = a.left + s[1] * CELL, y = s[2] * CELL, kind = s[3] }
        end
        for _, chest in ipairs(a.chests or {}) do
            t.chests[#t.chests + 1] = { x = a.left + chest[1] * CELL, y = chest[2] * CELL, id = chest[3] }
        end
        for _, hut in ipairs(a.huts or {}) do
            t.huts[#t.huts + 1] = { x = a.left + hut[1] * CELL, y = hut[2] * CELL }
        end
        for _, fire in ipairs(a.fires or {}) do
            t.fires[#t.fires + 1] = { x = a.left + fire[1] * CELL, y = fire[2] * CELL }
        end
        for _, perch in ipairs(a.perches or {}) do
            t.perches[#t.perches + 1] = { x = a.left + perch[1] * CELL, y = perch[2] * CELL }
        end
        for _, snare in ipairs(a.snares or {}) do
            t.snares[#t.snares + 1] = { x = a.left + snare[1] * CELL, y = snare[2] * CELL }
        end
        if a.cage then
            local c, r, w, h = unpack(a.cage)
            t.cages[#t.cages + 1] = { x = a.left + c * CELL, y = r * CELL, w = w * CELL, h = h * CELL }
        end
        for _, tap in ipairs(a.taps or {}) do
            t.taps[#t.taps + 1] = { x = a.left + tap[1] * CELL, y = tap[2] * CELL }
        end
    end
    lines(L, "wall", function(x, y, w, h) t.walls[#t.walls + 1] = { x = x, y = y, w = w, h = h } end)
    lines(L, "vine", function(x, y, w, h)
        local along = w >= h
        local length = along and w or h
        local pieces = math.max(1, math.floor(length / 56 + 0.5))
        for i = 0, pieces - 1 do
            local size = length / pieces
            t.vines[#t.vines + 1] = { x = x + (along and i * size or 0), y = y + (along and 0 or i * size),
                                      w = along and size or w, h = along and h or size }
        end
    end)
    -- a barrier is two upright walls of thorn side by side
    for _, a in ipairs(L.areas) do
        for _, column in ipairs(a.barriers or {}) do
            for c = a.c0 + column, a.c0 + column + 1 do
                local r = 0
                while r < ROWS do
                    local n = 0
                    while Generate.at(L, c, r + n) == "hedge" do n = n + 1 end
                    if n > 0 then
                        local pieces = math.max(1, math.floor(n * CELL / 56 + 0.5))
                        for i = 0, pieces - 1 do
                            local size = n * CELL / pieces
                            t.vines[#t.vines + 1] = { x = c * CELL, y = r * CELL + i * size, w = CELL, h = size }
                        end
                    end
                    r = r + n + 1
                end
            end
        end
    end
    local rng = love.math.newRandomGenerator(seed % 2147483, 17)
    local function kind()
        local pick = rng:random()
        return pick < 0.36 and "tree_a" or pick < 0.72 and "tree_b" or pick < 0.86 and "tree_c" or "tree_d"
    end
    for _, a in ipairs(L.areas) do
        for _, tree in ipairs(a.trees) do
            t.trees[#t.trees + 1] = { x = (a.c0 + tree[1]) * CELL + 16, y = tree[2] * CELL + 30, kind = kind(), solid = true }
        end
    end
    -- trees scattered over the raised land round the areas, set back from its edges so
    -- their leaves don't cover the open ground
    local function raised(c, r) return Generate.at(L, c, r) == "void" end
    for gr = 0, math.floor((ROWS - 1) / 4) do
        for gc = 0, math.floor((L.cols - 1) / 4) do
            local c, r = gc * 4 + rng:random(0, 2), gr * 4 + rng:random(0, 3)
            if rng:random() < 0.55 and raised(c, r) and raised(c, r - 1) and raised(c, r - 2) and raised(c, r + 1) then
                local k = kind()
                -- a tall one needs more land behind it, or it would hang over the open ground
                if k == "tree_d" and not (raised(c, r - 3) and raised(c, r - 4)) then k = "tree_a" end
                local x, y = c * CELL + 16 + rng:random(-8, 8), r * CELL + 24
                -- none that would be cut off by the edge of the map
                local size = TREES[k]
                if x - size.half >= 4 and x + size.half <= L.width - 4 and y - size.tall >= 0 then
                    t.trees[#t.trees + 1] = { x = x, y = y, kind = k }
                end
            end
        end
    end
    -- a gate across each passage between areas
    for i = 1, #L.areas - 1 do
        local a = L.areas[i]
        t.gates[i] = { x = a.right - 16, y = (a.gates[2] - 3) * CELL, w = CELL, h = 6 * CELL }
    end
    return t
end

-- How far a hill's drawn edge of earth reaches out from its high ground: its sides and
-- back, and the face seen from the front (see the terrain shaders below)
local LEDGE, FACE = 12, 52

-- Rectangles run together where they line up: `a`, `b` the side they must share, and
-- `from`, `to` the way they join
local function join(list, a, b, from, to)
    table.sort(list, function(p, q)
        if p[a] ~= q[a] then return p[a] < q[a] end
        if p[b] ~= q[b] then return p[b] < q[b] end
        return p[from] < q[from]
    end)
    local out = {}
    for _, r in ipairs(list) do
        local last = out[#out]
        if last and last[a] == r[a] and last[b] == r[b] and r[from] <= last[to] then
            last[to] = math.max(last[to], r[to])
        else
            out[#out + 1] = r
        end
    end
    return out
end

-- What a hill's edge blocks: only as much of each cliff cell as the drawing covers, so
-- heroes can walk right up to it
local function cliffs(L)
    local list = {}
    for row = 0, ROWS - 1 do
        for col = 0, L.cols - 1 do
            local kind, ground = Generate.at(L, col, row)
            if kind == "cliff" then
                local own = {}
                for dr = -2, 1 do
                    for dc = -1, 1 do
                        -- the tier next above this cliff's own foot, where it is near
                        local _, high = Generate.at(L, col + dc, row + dr)
                        if high == ground + 1 then
                            local x, y = (col + dc) * CELL, (row + dr) * CELL
                            local r = { x1 = math.max(col * CELL, x - LEDGE), x2 = math.min((col + 1) * CELL, x + CELL + LEDGE),
                                        y1 = math.max(row * CELL, y - LEDGE), y2 = math.min((row + 1) * CELL, y + CELL + FACE) }
                            if r.x1 < r.x2 and r.y1 < r.y2 then own[#own + 1] = r end
                        end
                    end
                end
                -- leave out any that another covers already
                for i, r in ipairs(own) do
                    local covered = false
                    for j, o in ipairs(own) do
                        if i ~= j and not o.dropped and o.x1 <= r.x1 and o.x2 >= r.x2 and o.y1 <= r.y1 and o.y2 >= r.y2 then
                            covered = true
                        end
                    end
                    r.dropped = covered
                    if not covered then
                        r.tier = ground + 1
                        list[#list + 1] = r
                    end
                end
            end
        end
    end
    -- joined up within each tier
    local all = {}
    for tier = 1, 3 do
        local mine = {}
        for _, r in ipairs(list) do
            if r.tier == tier then mine[#mine + 1] = r end
        end
        for _, r in ipairs(join(join(mine, "x1", "x2", "y1", "y2"), "y1", "y2", "x1", "x2")) do
            r.tier = tier
            all[#all + 1] = r
        end
    end
    return all
end

local standingWalls, standingVines, gateSolids = {}, {}, {}

-- Fresh solids: at the start of every round, so cut vines have grown back and every
-- gate is shut
function Forest.build()
    local L = ensureLand()
    things = things or arrange(L)
    standingWalls, standingVines, gateSolids = {}, {}, {}
    runs(L, "void", function(c, r, w, h)
        Collide.add({ class = "wood", x = c * CELL, y = r * CELL, w = w * CELL, h = h * CELL })
    end)
    for _, c in ipairs(cliffs(L)) do
        Collide.add({ class = "cliff", tier = c.tier, x = c.x1, y = c.y1, w = c.x2 - c.x1, h = c.y2 - c.y1 })
    end
    for _, w in ipairs(things.walls) do
        standingWalls[#standingWalls + 1] = Collide.add({ class = "wall", x = w.x, y = w.y, w = w.w, h = w.h })
    end
    for _, v in ipairs(things.vines) do
        standingVines[#standingVines + 1] = Collide.add({ class = "vine", x = v.x, y = v.y, w = v.w, h = v.h })
    end
    for _, t in ipairs(things.trees) do
        if t.solid then Collide.add({ class = "trunk", x = t.x, y = t.y - 8, r = TRUNK_RADIUS }) end
    end
    for _, hut in ipairs(things.huts) do        -- only the foot of a hut is solid; the roof is walked behind
        Collide.add({ class = "wall", x = hut.x - HUT_W / 2 + 8, y = hut.y - 56, w = HUT_W - 16, h = 56 })
    end
    for _, tap in ipairs(things.taps) do
        tap.broken = nil
        Collide.add({ class = "tap", low = true, x = tap.x, y = tap.y, r = TAP_RADIUS })
    end
    for i = #things.snares, 1, -1 do
        local snare = things.snares[i]
        if snare.dropped then table.remove(things.snares, i) else snare.broken = nil end
    end
    for _, cage in ipairs(things.cages) do cage.open = nil end
    for _, chest in ipairs(things.chests) do chest.opened = nil end
    for _, perch in ipairs(things.perches) do
        perch.broken, perch.armed = nil, nil
        Collide.add({ class = "perch", low = true, x = perch.x, y = perch.y, r = PERCH_RADIUS })
    end
    for _, cage in ipairs(things.cages) do
        Collide.add({ class = "cage", x = cage.x, y = cage.y, w = cage.w, h = cage.h })
    end
    for i, g in ipairs(things.gates) do
        gateSolids[i] = Collide.add({ class = "gate", x = g.x, y = g.y, w = g.w, h = g.h })
    end
    for _, b in ipairs(spans(L)) do
        local steps = math.ceil((b.x2 - b.x1) / RAIL_STEP)
        for i = 1, steps do
            local from, to = b.x1 + (b.x2 - b.x1) * (i - 1) / steps, b.x1 + (b.x2 - b.x1) * i / steps
            local top1, bottom1 = edges(b, from)
            local top2, bottom2 = edges(b, to)
            Collide.add({ class = "rail", low = true, r = RAIL, ax = from, ay = top1, bx = to, by = top2 })
            Collide.add({ class = "rail", low = true, r = RAIL, ax = from, ay = bottom1 - NEAR_RAIL, bx = to, by = bottom2 - NEAR_RAIL })
        end
    end
    Collide.setGround(isWater, heightAt)
end

-- Where the boss of a round's area sleeps, if it has a place of its own (see grove.lua)
function Forest.lair(round)
    local a = ensureLand().areas[round]
    if a and a.hollow then return a.left + a.hollow[1] * CELL, a.hollow[2] * CELL end
end

-- The root taps of a round's area, each { x, y, broken }
function Forest.taps(round)
    local a, list = ensureLand().areas[round], {}
    for _, tap in ipairs(things and things.taps or {}) do
        if a and tap.x >= a.left and tap.x < a.right then list[#list + 1] = tap end
    end
    return list
end

-- Those of `list` standing in a round's area
local function within(round, list)
    local a, mine = ensureLand().areas[round], {}
    for _, thing in ipairs(list or {}) do
        if a and thing.x >= a.left and thing.x < a.right then mine[#mine + 1] = thing end
    end
    return mine
end

-- Where the mini boss of a round's area waits, if it is the crossing
function Forest.den(round)
    local a = ensureLand().areas[round]
    if a and a.den then return a.left + a.den[1] * CELL, a.den[2] * CELL end
end

-- The crossbow perches and snares of a round's area; allSnares is every one on the map
function Forest.perches(round) return within(round, things and things.perches) end
-- The first level's monsters to stand about, its chests (each { x, y, id, opened }) and fires
function Forest.spawns(round) return within(round, things and things.spawns) end
function Forest.chests(round) return within(round, things and things.chests) end
function Forest.snares(round) return within(round, things and things.snares) end
function Forest.allSnares() return things and things.snares or {} end

-- Drops a snare in a round's area, keeping no more than `most` dropped ones
function Forest.addSnare(round, x, y, most)
    if not things then return end
    things.snares[#things.snares + 1] = { x = x, y = y, dropped = true }
    local count = 0
    for i = #things.snares, 1, -1 do
        if things.snares[i].dropped then
            count = count + 1
            if count > most then table.remove(things.snares, i) end
        end
    end
end

function Forest.openCage(round)
    for _, cage in ipairs(within(round, things and things.cages)) do cage.open = true end
end

-- Raises a thicket of the map's own thorns centred on (x, y) in the middle of a fight, on
-- whatever of that ground is open. It is cut like any other, and gone next round.
function Forest.growThorns(x, y)
    for side = -1, 0 do
        local left, top = math.floor(x + side * 56), math.floor(y - CELL / 2)
        local cx, cy = left + 28, top + CELL / 2
        if Collide.freeBeyondThorns(cx, cy, 16) and not Collide.vineAt(cx, cy, 12) and not Collide.inWater(cx, cy) then
            local vine = Collide.add({ class = "vine", grown = true, x = left, y = top, w = 56, h = CELL })
            standingVines[#standingVines + 1] = vine
        end
    end
end

-- Takes down the gate out of a round's area
function Forest.openGate(round)
    local gate = gateSolids[round]
    if gate and not gate.gone then Collide.remove(gate) end
end

-- The middle of the way out of a round's area, or nil if there is none
function Forest.exit(round)
    local g = things and things.gates[round]
    if g then return g.x + g.w / 2, g.y + g.h / 2 end
end

--
-- Painting
--

local function picture(name)
    if not images[name] then
        images[name] = love.graphics.newImage("sprites/forest/" .. name .. ".png")
        images[name]:setFilter(name == "plants" and "nearest" or "linear", name == "plants" and "nearest" or "linear")
    end
    return images[name]
end

local function rgb(r, g, b, a) love.graphics.setColor(r / 255, g / 255, b / 255, a or 1) end

-- Paints into a new canvas, whatever is being drawn at the time
local function paint(w, h, fn)
    local canvas = love.graphics.newCanvas(w, h, { dpiscale = 1 })
    canvas:setFilter("nearest", "nearest")
    local previous = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setCanvas(canvas)
    fn(love.math.newRandomGenerator(21))
    love.graphics.setCanvas(previous)
    love.graphics.pop()
    return canvas
end


-- Runs fn(col, row, kind, high) for every cell of an area, in the area's own cells
local function cells(a, fn)
    for r = 0, ROWS - 1 do
        for c = 0, a.w - 1 do
            local kind, high = Generate.at(land, a.c0 + c, r)
            fn(c, r, kind, high)
        end
    end
end

local function kindAt(a, c, r)
    return (Generate.at(land, a.c0 + c, r))
end

local function highAt(a, c, r)
    local _, high = Generate.at(land, a.c0 + c, r)
    return high
end

-- How far, in pixels, a point of an area is from its worn path
local function fromPath(a, x, y)
    local best = math.huge
    for i = 1, #a.path - 1 do
        local x1, y1 = a.path[i][1] * CELL + 16, a.path[i][2] * CELL
        local x2, y2 = a.path[i + 1][1] * CELL + 16, a.path[i + 1][2] * CELL
        local dx, dy = x2 - x1, y2 - y1
        local t = math.max(0, math.min(1, ((x - x1) * dx + (y - y1) * dy) / math.max(1, dx * dx + dy * dy)))
        best = math.min(best, math.sqrt((x - x1 - dx * t) ^ 2 + (y - y1 - dy * t) ^ 2))
    end
    return best
end

-- A number from 0 to 1 settled by a place, so neighbouring areas' pictures agree
local function chance(x, y, k)
    return (math.sin(x * 127.1 + y * 311.7 + k * 74.7 + (seed % 1000) * 3.3) * 43758.5453) % 1
end

-- A yes-or-no of the cells, smoothed between their centres into 0 to 1, so edges curve
-- though the cells are square
local function smooth(x, y, is)
    local fx, fy = x / CELL - 0.5, y / CELL - 0.5
    local c0, r0 = math.floor(fx), math.floor(fy)
    local tx, ty = fx - c0, fy - r0
    local top = is(c0, r0) * (1 - tx) + is(c0 + 1, r0) * tx
    local bottom = is(c0, r0 + 1) * (1 - tx) + is(c0 + 1, r0 + 1) * tx
    return top * (1 - ty) + bottom * ty
end

-- How much water is about a point of an area, 0 to 1. `spread` widens the look around.
local function wetness(a, x, y, spread)
    local fx, fy = x / CELL - 0.5, y / CELL - 0.5
    local c0, r0 = math.floor(fx), math.floor(fy)
    local tx, ty = fx - c0, fy - r0
    local function wet(c, r)
        local sum, n = 0, 0
        for dr = -spread, spread do
            for dc = -spread, spread do
                local kind = kindAt(a, c + dc, r + dr)
                -- a river runs on under the trees at the top and bottom
                if kind == "water" or kind == "bridge" then sum = sum + 1 end
                n = n + 1
            end
        end
        return sum / n
    end
    local top = wet(c0, r0) * (1 - tx) + wet(c0 + 1, r0) * tx
    local bottom = wet(c0, r0 + 1) * (1 - tx) + wet(c0 + 1, r0 + 1) * tx
    return top * (1 - ty) + bottom * ty
end

-- Whether a cell is water or beside some, so only those need looking at closely
local function nearWater(a, c, r)
    for dr = -1, 1 do
        for dc = -1, 1 do
            local kind = kindAt(a, c + dc, r + dr)
            if kind == "water" or kind == "bridge" then return true end
        end
    end
    return false
end

-- Calls fn(x, y) for each 4 pixel block of the area that is by water
local function shoreBlocks(a, fn)
    cells(a, function(c, r)
        if not nearWater(a, c, r) then return end
        for y = r * CELL, r * CELL + CELL - 1, 4 do
            for x = c * CELL, c * CELL + CELL - 1, 4 do fn(x, y) end
        end
    end)
end

local function ripple(x, y) return math.sin(x * 0.09 + y * 0.05) * 0.04 + math.sin(y * 0.13 - x * 0.04) * 0.04 end

-- Whether water is what is drawn at a point of the map: the shore as painted, its
-- corners rounded off, which the cells only roughly follow
function Forest.surface(x, y)
    local a = ensureLand().areas[Forest.areaAt(x)]
    local px, py = math.floor((x - a.left) / 4) * 4 + 2, math.floor(y / 4) * 4 + 2
    if kindAt(a, math.floor(px / CELL), math.floor(py / CELL)) == "void" then return false end
    return wetness(a, px, py, 0) + ripple(px - 2, py - 2) > 0.42 and not onDeck(x, y)
end


-- A circle in the art's own 2 pixel squares
local function disc(cx, cy, r)
    for y = math.floor((cy - r) / 2) * 2, cy + r, 2 do
        local dy = y + 1 - cy
        if math.abs(dy) <= r then
            local half = math.sqrt(r * r - dy * dy)
            local left = math.floor((cx - half + 1) / 2) * 2
            love.graphics.rectangle("fill", left, y, math.floor((cx + half + 1) / 2) * 2 - left, 2)
        end
    end
end

-- How far a fringe reaches in at each step along an edge
local TEETH = { 2, 3, 4, 3, 2, 4, 5, 3 }

-- The ground's colors: few and flat, so it reads calm under the fighting
local INK = {
    grass     = { 114, 178, 142 },
    patch     = { 99, 163, 135 },
    shade     = { 92, 154, 126 },       -- under a ledge
    high      = { 123, 187, 147 },      -- grass on raised land
    highPatch = { 110, 174, 140 },
    blade     = { 88, 152, 122 },
    bladeLit  = { 146, 205, 160 },
    rim       = { 136, 198, 154 },       -- the lit brink of raised grass
    edge      = { 58, 104, 88 },        -- the outline of overhanging grass
    path      = { 191, 170, 121 },
    pathPatch = { 184, 163, 115 },
    pathShade = { 164, 144, 104 },
    earth     = { 190, 164, 112 },
    earthLit  = { 212, 188, 134 },
    earthDim  = { 158, 130, 90 },
    outline   = { 78, 66, 54 },
    bank      = { 150, 134, 98 },
}

-- Faint clumps of leaves painted into the ground: l pale, d the shadow at the root
local TUFTS = {
    { "....ll.....",
      "....ll.....",
      "ll..lld..ll",
      "lld.lld.lld",
      ".lld.ld.ld.",
      ".llddldlld.",
      "..ddddddd..",
      "...ddddd..." },
    { "ll.....ll",
      "lld...lld",
      ".lld.lld.",
      ".llddldd.",
      "..ddddd..",
      "...ddd..." },
    { "..ll...",
      "..ll.ll",
      "ll.lldd",
      "llddld.",
      ".dddd.." },
}

-- The ground is painted by the graphics card, at one pixel to each 2 on the map: the
-- computer's own loops are far too slow for it. Everything is reckoned from places across
-- the whole land, so neighbouring areas' pictures agree.
local PAD = 32                      -- art pixels looked at past the picture's edges

local NOISE = [[
    extern number seed;
    number hash(vec2 p) {
        p = fract((p + seed) * vec2(0.1031, 0.1137));
        p += dot(p, p.yx + 19.19);
        return fract((p.x + p.y) * p.x);
    }
    number noise(vec2 p) {
        vec2 i = floor(p), f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
                   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
    }
    // -1, 0 or 1: darker and lighter flecks, in short sideways dashes
    number grain(vec2 g) {
        vec2 i = floor(vec2((g.x + floor(g.y / 2.0) * 3.0) / 3.0, g.y / 2.0));
        number h = hash(i * 1.31 + 5.0);
        return h < 0.13 ? -1.0 : h > 0.89 ? 1.0 : 0.0;
    }
]]

-- First, what each pixel is: 0 grass, 1 the worn path, 2 the earth of a ledge, 3 grass
-- on raised land (kept in red as thirds). `cellmap` holds for each cell whether it is a
-- hill, whether it is raised border, and how far it is from the path.
local SORT = NOISE .. [[
    extern Image cellmap;
    extern vec2 mapSize;            // of the cell map, in cells
    extern vec2 origin;             // the area's left and top in the cell map, in cells
    extern number left;             // the area's left across the land, in art pixels

    vec3 cellAt(vec2 p) { return Texel(cellmap, (p / 16.0 + origin) / mapSize).rgb; }
    number ripple(vec2 p) {
        vec2 m = vec2((p.x + left) * 2.0, p.y * 2.0);
        return sin(m.x * 0.09 + m.y * 0.05) * 0.04 + sin(m.y * 0.13 - m.x * 0.04) * 0.04;
    }
    // the tier of high ground at a point: 0 low, up to 3
    number tier(vec2 p) { return floor(clamp(cellAt(p).r * 3.0 + ripple(p) + 0.5, 0.0, 3.0)); }
    bool border(vec2 p) { return cellAt(p).g + ripple(p) * 0.7 > 0.5; }

    const number RIM = 6.0;             // width of the earth at a ledge's sides
    const number HILL_FACE = 26.0;      // height of the earth seen from the front
    const number BORDER_FACE = 18.0;

    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 p = floor(screen) - vec2(]] .. PAD .. [[.0) + 0.5;
        number kind = 0.0;
        number own = tier(p);
        // whether the earth of a higher tier's edge shows here: beside it, or below it
        // where its face is seen from the front
        bool ledge = tier(p - vec2(RIM, 0.0)) > own || tier(p + vec2(RIM, 0.0)) > own || tier(p + vec2(0.0, 4.0)) > own
            || tier(p - vec2(4.0, 4.0)) > own || tier(p + vec2(4.0, -4.0)) > own;
        for (int i = 1; i <= 13; i++) {
            if (tier(p - vec2(0.0, float(i) * 2.0)) > own) ledge = true;
        }
        // blue is how high the pixel stands, so edges know which side is the upper one
        number stands = own;
        if (ledge) {
            kind = 2.0;
        } else if (own > 0.0) {
            kind = 3.0;
        } else if (border(p)) {
            bool inner = border(p - vec2(RIM, 0.0)) && border(p + vec2(RIM, 0.0)) && border(p - vec2(0.0, RIM))
                && border(p + vec2(0.0, BORDER_FACE)) && border(p + vec2(0.0, BORDER_FACE / 2.0));
            kind = inner ? 3.0 : 2.0;
            stands = inner ? 1.0 : 0.0;
        } else {
            // wider here and narrower there
            vec2 g = vec2(p.x + left, p.y);
            number reach = 18.0 + noise(g / 45.0) * 28.0 + noise(g / 11.0) * 12.0;
            if (cellAt(p).b * 255.0 < reach) kind = 1.0;
            if (noise(g / vec2(46.0, 34.0) + 17.0) + noise(g / 16.0) * 0.16 > 0.83) kind = 1.0;
        }
        // green marks the darker grass
        vec2 q = vec2(p.x + left, p.y);
        number dark = noise(q / vec2(36.0, 27.0)) + noise(q / 13.0) * 0.18 > 0.76 ? 1.0 : 0.0;
        return vec4(kind / 3.0, dark, stands / 3.0, 1.0);
    }
]]

-- Then the colors, with the grassy fringes along the edges
local SHADE = NOISE .. [[
    extern Image sorted;
    extern vec2 size;               // of the sorted picture
    extern number left;
    extern vec3 grass, patchInk, shade, high, highPatch, blade, rim, edge,
                path, pathPatch, pathShade, earth, earthLit, earthDim, outline;

    number kindAt(vec2 p) { return floor(Texel(sorted, (p + vec2(]] .. PAD .. [[.0)) / size).r * 3.0 + 0.5); }
    number tierAt(vec2 p) { return floor(Texel(sorted, (p + vec2(]] .. PAD .. [[.0)) / size).b * 3.0 + 0.5); }

    // how many pixels to the nearest one of another kind, up to 8
    number depth(vec2 p, number kind) {
        number best = 8.0;
        for (int y = -7; y <= 7; y++) {
            for (int x = -7; x <= 7; x++) {
                vec2 o = vec2(float(x), float(y));
                if (kindAt(p + o) != kind) best = min(best, length(o));
            }
        }
        return best;
    }

    // how far in the fringe reaches at each step along an edge
    number teeth(number i) {
        i = mod(i, 8.0);
        if (i < 1.0) return 2.0;
        if (i < 2.0) return 3.0;
        if (i < 3.0) return 4.0;
        if (i < 4.0) return 3.0;
        if (i < 5.0) return 2.0;
        if (i < 6.0) return 4.0;
        if (i < 7.0) return 5.0;
        return 3.0;
    }

    // ground beyond a ledge's own edge, lower than the ground it holds up
    bool open(vec2 p, number own) { number k = kindAt(p); return k < 2.0 || (k == 3.0 && tierAt(p) <= own); }
    // the grass a ledge holds up
    bool above(vec2 p, number own) { return kindAt(p) == 3.0 && tierAt(p) > own; }
    bool darker(vec2 p) { return Texel(sorted, (p + vec2(]] .. PAD .. [[.0)) / size).g > 0.5; }

    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 p = floor(screen) + 0.5;
        vec2 g = vec2(floor(screen.x) + left, floor(screen.y));
        number kind = kindAt(p);
        // scallops along an edge, whichever way it runs
        number tooth = teeth(floor((g.x + g.y) / 2.0));
        bool patched = darker(p);
        // how far inside the darker grass, up to 8
        number inside = 8.0;
        if (patched) {
            for (int y = -7; y <= 7; y++) {
                for (int x = -7; x <= 7; x++) {
                    vec2 o = vec2(float(x), float(y));
                    if (!darker(p + o)) inside = min(inside, length(o));
                }
            }
        }
        // the path's ragged fringe
        number ragged = teeth(floor((g.x + g.y) / 3.0)) + floor(noise(g / 3.5) * 5.0) - 3.0;
        bool brim = patched && inside <= ragged - 1.0;                   // grass reaching in
        bool line = patched && !brim && inside <= ragged + 1.0;      // its shadow
        number fleck = grain(g);
        vec3 c;
        number stands = tierAt(p);
        if (kind == 3.0) {
            number d = depth(p, 3.0);
            if (d <= 1.0) c = edge;
            else if (d <= tooth) c = blade;
            else if (d <= tooth + 1.5) c = rim;
            else c = (line ? blade : patched && !brim ? highPatch : high) + fleck * 0.022;
            // each tier up catches more light; the edge above throws its shadow here
            c *= 1.0 + 0.065 * max(0.0, stands - 1.0);
            vec2 north = p - vec2(0.0, 4.0), west = p - vec2(3.0, 2.0);
            if ((kindAt(north) == 2.0 && tierAt(north) >= stands) || (kindAt(west) == 2.0 && tierAt(west) >= stands)) c = shade;
        } else if (kind == 2.0) {
            number d = 8.0;             // to the grass on top
            for (int y = -4; y <= 4; y++) {
                for (int x = -4; x <= 4; x++) {
                    vec2 o = vec2(float(x), float(y));
                    if (above(p + o, stands)) d = min(d, length(o));
                }
            }
            // how far below the grass, if it is the face seen from the front
            number below = 0.0;
            for (int k = 1; k <= 28; k++) {
                if (above(p - vec2(0.0, float(k)), stands)) { below = float(k); break; }
            }
            if (d <= tooth - 2.0) c = blade;            // grass hanging over
            else if (d <= tooth - 1.0) c = edge;
            else if (open(p - vec2(1.0, 0.0), stands) || open(p + vec2(1.0, 0.0), stands)
                || open(p - vec2(0.0, 1.0), stands) || open(p + vec2(0.0, 1.0), stands)
                || open(p - vec2(2.0, 0.0), stands) || open(p + vec2(2.0, 0.0), stands)
                || open(p + vec2(0.0, 2.0), stands)) c = outline;
            else if (below > 0.0 && below <= tooth + 2.0) c = earthDim;
            else if (below > 13.0) c = mod(g.x + floor(below / 8.0) * 5.0, 11.0) < 1.0 ? outline : earthDim;
            else if (below > 11.0) c = earthLit;
            else c = earth;
        } else if (kind == 1.0) {
            number d = depth(p, 1.0);
            number jag = teeth(floor((g.x + g.y) / 3.0)) + floor(noise(g / 3.5) * 5.0) - 3.0;
            if (d >= 8.0) c = (noise(g / vec2(15.0, 11.0) + 40.0) > 0.7 ? pathPatch : path) + fleck * 0.028;   // well inside
            else if (d <= jag) c = grass;
            else if (d <= jag + 1.0) c = blade;
            else if (d <= jag + 2.5) c = pathShade;
            else c = noise(g / vec2(15.0, 11.0) + 40.0) > 0.7 ? pathPatch : path;
            if (c == path || c == pathPatch) c += fleck * 0.028;
        } else {
            // the shadow a ledge throws to the south and east
            if (kindAt(p - vec2(0.0, 4.0)) >= 2.0 || kindAt(p - vec2(3.0, 2.0)) >= 2.0) c = shade;
            else c = (line ? blade * 0.85 + patchInk * 0.15 : patched && !brim ? patchInk : grass) + fleck * 0.022;
        }
        return vec4(c, 1.0);
    }
]]

local sortShader, shadeShader

-- The color of the ground at a point of an area (map pixels), or nil where no grass
-- grows. `kinds` is the sorted picture: red the kind of ground, green the darker grass.
local function groundInk(kinds, x, y)
    local w, h = kinds:getDimensions()
    local r, g, b = kinds:getPixel(math.max(0, math.min(w - 1, math.floor(x / 2) + PAD)),
                                math.max(0, math.min(h - 1, math.floor(y / 2) + PAD)))
    local kind, dark = math.floor(r * 3 + 0.5), g > 0.5
    if kind == 0 then return dark and INK.patch or INK.grass end
    if kind == 3 then
        local ink = dark and INK.highPatch or INK.high
        local by = 1 + 0.065 * math.max(0, math.floor(b * 3 + 0.5) - 1)
        return { ink[1] * by, ink[2] * by, ink[3] * by }
    end
end

-- Sets the color to a lighter or darker shade of an ink
local function shadeOf(ink, by) rgb(ink[1] * by, ink[2] * by, ink[3] * by) end

local function paintTerrain(a)
    sortShader = sortShader or love.graphics.newShader(SORT)
    shadeShader = shadeShader or love.graphics.newShader(SHADE)
    local W, H = a.w * CELL / 2, ROWS * CELL / 2

    local AROUND = 4                -- cells kept past the area on every side
    local data = love.image.newImageData(a.w + AROUND * 2, ROWS + AROUND * 2)
    data:mapPixel(function(x, y)
        local c, r = x - AROUND, y - AROUND
        local far = math.min(255, fromPath(a, c * CELL + 16, r * CELL + 16))
        -- stairs count with the tier they start from
        return math.floor(highAt(a, c, r)) / 3, kindAt(a, c, r) == "void" and 1 or 0, far / 255, 1
    end)
    local cellmap = love.graphics.newImage(data)
    cellmap:setFilter("linear", "linear")       -- which rounds off the cells' corners

    local function pass(w, h, shader, uniforms)
        return paint(w, h, function()
            love.graphics.setBlendMode("replace", "premultiplied")
            for name, value in pairs(uniforms) do
                if shader:hasUniform(name) then shader:send(name, value) end
            end
            love.graphics.setShader(shader)
            love.graphics.rectangle("fill", 0, 0, w, h)
        end)
    end

    local left, salt = a.left / 2, seed % 997
    local sorted = pass(W + PAD * 2, H + PAD * 2, sortShader, {
        cellmap = cellmap, mapSize = { data:getDimensions() }, origin = { AROUND, AROUND },
        left = left, seed = salt,
    })
    local inks = { sorted = sorted, size = { sorted:getDimensions() }, left = left, seed = salt }
    for name, ink in pairs(INK) do
        inks[name == "patch" and "patchInk" or name] = { ink[1] / 255, ink[2] / 255, ink[3] / 255 }
    end
    local terrain = pass(W, H, shadeShader, inks)

    -- tufts (the banks round the water are painted apart, see paintBanks)
    local kinds = sorted:newImageData()
    underfoot[a.index] = kinds
    local function kindOf(x, y) return math.floor(kinds:getPixel(x + PAD, y + PAD) * 3 + 0.5) end
    local previous = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setCanvas(terrain)
    local function dot(x, y, ink, size, by)
        shadeOf(ink, by or 1)
        love.graphics.rectangle("fill", x, y, size or 1, size or 1)
    end
    -- tufts, each only where it fits on one kind of ground
    local SPOT = 40                             -- art pixels
    for sy = 0, math.floor(H / SPOT) do
        for sx = math.floor(left / SPOT) - 1, math.floor((left + W) / SPOT) + 1 do
            if chance(sx, sy, 30) < 0.5 then
                local tuft = TUFTS[math.floor(chance(sx, sy, 33) * #TUFTS) + 1]
                local x = sx * SPOT + math.floor(chance(sx, sy, 31) * 30) - left
                local y = sy * SPOT + math.floor(chance(sx, sy, 32) * 30)
                if x > -PAD + 12 and x < W + PAD - 16 and y > 8 and y < H - 12 then
                    local on, fits = kindOf(x, y), wetness(a, x * 2, y * 2, 0) <= 0.2
                    for _, o in ipairs({ { -7, -7 }, { 12, -7 }, { -7, 11 }, { 12, 11 } }) do
                        fits = fits and kindOf(x + o[1], y + o[2]) == on
                    end
                    local ground = groundInk(kinds, x * 2, y * 2)
                    if fits and ground then
                        for row, line in ipairs(tuft) do
                            for col = 1, #line do
                                local mark = line:sub(col, col)
                                if mark == "d" then dot(x + col - 1, y + row - 1, ground, 1, 0.9)
                                elseif mark == "l" then dot(x + col - 1, y + row - 1, ground, 1, 1.12) end
                            end
                        end
                    end
                end
            end
        end
    end
    love.graphics.setCanvas(previous)
    love.graphics.pop()
    cellmap:release()
    sorted:release()
    return terrain
end

-- Stone steps cut up the hills' faces, with a boulder at each side
local function paintStairs(a, rng)
    local rocks = {}
    cells(a, function(c, r, kind)
        if kind ~= "stair" then return end
        local x, y = c * CELL, r * CELL
        for i = 0, 3 do
            rgb(200, 188, 154) love.graphics.rectangle("fill", x, y + i * 8, CELL, 6)
            rgb(220, 210, 178) love.graphics.rectangle("fill", x, y + i * 8, CELL, 2)
            rgb(128, 110, 84) love.graphics.rectangle("fill", x, y + i * 8 + 6, CELL, 2)
        end
        for _, side in ipairs({ { -1, x }, { 1, x + CELL } }) do
            if kindAt(a, c + side[1], r) ~= "stair" then
                for i = 0, 1 do
                    rocks[#rocks + 1] = { side[2] + rng:random(-2, 2), y + 8 + i * 16 }
                end
            end
        end
    end)
    for _, rock in ipairs(rocks) do
        local x, y = rock[1], rock[2]
        rgb(78, 66, 54) disc(x, y, 11)
        rgb(160, 150, 126) disc(x, y, 9)
        rgb(196, 186, 160) disc(x - 2, y - 2, 5)
    end
end

-- The grove's floor: the hollow where the Warden sleeps, and a cable running into it
-- from each root tap. Drawn in blocks of 2, like the rest of the art.
local function paintGrove(a)
    local hx, hy = a.hollow[1] * CELL, a.hollow[2] * CELL
    local function oval(x, y, rx, ry)
        for dy = -ry, ry, 2 do
            local half = math.floor(rx * math.sqrt(math.max(0, 1 - (dy / ry) ^ 2)) / 2) * 2
            love.graphics.rectangle("fill", x - half, y + dy, half * 2, 2)
        end
    end
    -- bare, trampled earth with a rim, and roots coiled round it
    rgb(78, 66, 54) oval(hx, hy, 70, 84)
    rgb(158, 130, 90) oval(hx, hy, 66, 80)
    rgb(124, 100, 70) oval(hx + 2, hy + 4, 48, 62)
    for i = 0, 8 do
        local turn = i * math.pi * 2 / 9 + 0.3
        for step = 0, 26 do
            local far, bend = 52 + step * 1.8, turn + math.sin(step * 0.22 + i) * 0.16
            local x, y = hx + math.cos(bend) * far, hy + math.sin(bend) * far * 1.15
            local size = math.max(2, 12 - math.floor(step / 3))
            rgb(78, 66, 54) love.graphics.rectangle("fill", x - size / 2 - 1, y - size / 2 - 1, size + 2, size + 2)
            rgb(step % 5 < 2 and 118 or 150, step % 5 < 2 and 94 or 122, 70)
            love.graphics.rectangle("fill", x - size / 2, y - size / 2, size, size - 2)
        end
    end
    for _, tap in ipairs(a.taps) do
        local x, y = tap[1] * CELL, tap[2] * CELL
        -- each sags away to one side of the straight line
        local bow = (y < hy and -1 or 1) * 46
        local mx, my = (x + hx) / 2, (y + hy) / 2 + bow
        local long = math.sqrt((hx - x) ^ 2 + (hy - y) ^ 2)
        local points = {}
        for i = 0, math.floor(long / 3) do
            local t = i / math.floor(long / 3)
            points[#points + 1] = { math.floor(((1 - t) ^ 2 * x + 2 * (1 - t) * t * mx + t ^ 2 * hx) / 2) * 2,
                                    math.floor(((1 - t) ^ 2 * y + 2 * (1 - t) * t * my + t ^ 2 * hy) / 2) * 2, i }
        end
        rgb(0, 30, 20, 0.2)
        for _, p in ipairs(points) do love.graphics.rectangle("fill", p[1] - 4, p[2], 10, 10) end
        rgb(58, 60, 74)
        for _, p in ipairs(points) do love.graphics.rectangle("fill", p[1] - 5, p[2] - 5, 10, 10) end
        for _, p in ipairs(points) do
            local band = p[3] % 9 == 0
            if band then rgb(174, 102, 64) else rgb(122, 128, 140) end
            love.graphics.rectangle("fill", p[1] - 3, p[2] - 3, 6, 6)
            if not band then rgb(178, 186, 196) love.graphics.rectangle("fill", p[1] - 2, p[2] - 3, 4, 2) end
        end
    end
end

local function paintGround(a, rng)
    local terrain = paintTerrain(a)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.draw(terrain, 0, 0, 0, 2, 2)
    love.graphics.setBlendMode("alpha")
    terrain:release()
    paintStairs(a, rng)
    if a.shape == "grove" then paintGrove(a) end
end

-- Where the water lies, as colors the shader reads: red is how deep (the rim, the
-- shallows, the middle) and green marks a river, which runs. One pixel here is four
-- on the map.
local function paintWater(a)
    local data = love.image.newImageData(a.w * CELL / 4, ROWS * CELL / 4)
    local stream = a.river and 1 or 0
    shoreBlocks(a, function(x, y)
        local near = wetness(a, x + 2, y + 2, 0) + ripple(x, y)
        if near <= 0.42 or kindAt(a, math.floor(x / CELL), math.floor(y / CELL)) == "void" then return end
        local deep = 0                              -- the rim
        if near > 0.62 then
            deep = 0.5 + 0.5 * math.max(0, math.min(1, (wetness(a, x + 2, y + 2, 1) - 0.55) / 0.4))
        end
        data:setPixel(x / 4, y / 4, deep, stream, 0, 1)
    end)
    local image = love.graphics.newImage(data)
    image:setFilter("nearest", "nearest")
    return image
end

-- The drop from the ground to the water, which lies well below it: a face of earth
-- seen from the front along the far shore, narrow walls of it down the sides, grass
-- hanging over every edge and the shadow the bank throws on the water. Painted from
-- the water's own shape, and drawn over it.
local BANK = [[
    extern Image wet;               // the water's picture: solid where there is water
    extern vec2 size;               // of the picture being painted, in art pixels
    extern vec3 blade, rim, edge, earth, earthLit, earthDim, outline;

    const number FACE = 20.0;       // the height of the bank seen from the front
    const number SIDE = 5.0;

    bool land(vec2 p) { return Texel(wet, p / size).a < 0.5; }

    number tooth(number i) {
        i = mod(i, 8.0);
        if (i < 1.0) return 2.0;
        if (i < 2.0) return 3.0;
        if (i < 3.0) return 4.0;
        if (i < 4.0) return 3.0;
        if (i < 5.0) return 2.0;
        if (i < 6.0) return 3.0;
        if (i < 7.0) return 4.0;
        return 2.0;
    }

    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 p = floor(screen) + 0.5;
        if (land(p)) return vec4(0.0);
        number below = 99.0;        // how far below the ground's edge to the north
        for (int k = 1; k <= 26; k++) {
            if (land(p - vec2(0.0, float(k)))) { below = float(k); break; }
        }
        number beside = 99.0;       // how far from ground to the left or right
        for (int k = 7; k >= 1; k--) {
            if (land(p - vec2(float(k), 0.0)) || land(p + vec2(float(k), 0.0))) beside = float(k);
        }
        number front = 99.0;        // how far from ground to the south
        for (int k = 4; k >= 1; k--) {
            if (land(p + vec2(0.0, float(k)))) front = float(k);
        }
        number teeth = tooth(floor((p.x + p.y) / 2.0));
        vec3 c;
        if (below <= FACE) {
            // the same layers as a cliff's face, going darker as it goes down
            if (below <= teeth + 1.0) c = blade;                // grass hanging over
            else if (below <= teeth + 2.0) c = edge;
            else if (below <= 8.0) c = earthLit;
            else if (below >= FACE - 1.0) c = outline;          // where it meets the water
            else if (mod(p.x + floor(below / 6.0) * 5.0, 11.0) < 1.0) c = outline;
            else if (below <= 11.0) c = earth;
            else c = below > FACE - 5.0 ? earthDim * 0.76 : earthDim;
            return vec4(c, 1.0);
        }
        if (beside <= SIDE) {
            if (beside <= teeth - 1.0) c = blade;
            else if (beside >= SIDE) c = outline;
            else c = beside >= SIDE - 1.0 ? earthDim : earth;
            return vec4(c, 1.0);
        }
        if (front <= 3.0) {                                     // the near lip, seen from above
            c = front <= teeth - 2.0 ? blade : front >= 3.0 ? outline : front <= 1.0 ? edge : earthDim;
            return vec4(c, 1.0);
        }
        // the bank's shadow lying on the water
        if (below <= FACE + 6.0 || beside <= SIDE + 2.0) return vec4(0.03, 0.09, 0.2, below <= FACE + 3.0 ? 0.5 : 0.3);
        return vec4(0.0);
    }
]]

local bankShader

local function paintBanks(a, water)
    bankShader = bankShader or love.graphics.newShader(BANK)
    local W, H = a.w * CELL / 2, ROWS * CELL / 2
    return paint(W, H, function()
        love.graphics.setBlendMode("replace", "premultiplied")
        bankShader:send("wet", water)
        bankShader:send("size", { W, H })
        for _, name in ipairs({ "blade", "rim", "edge", "earth", "earthLit", "earthDim", "outline" }) do
            local ink = INK[name]
            if bankShader:hasUniform(name) then bankShader:send(name, { ink[1] / 255, ink[2] / 255, ink[3] / 255 }) end
        end
        love.graphics.setShader(bankShader)
        love.graphics.rectangle("fill", 0, 0, W, H)
    end)
end

-- A rugged footbridge: uneven weathered planks laid round the curve, on two rough
-- beams, with crooked posts and sagging rope along each side. Painted at one pixel to
-- each 2 on the map, following the same curve the rails stand on.
local PAD = 20                          -- map pixels of room round the deck
local WOODS = { { 150, 108, 66 }, { 134, 96, 58 }, { 164, 122, 76 }, { 142, 108, 74 }, { 122, 88, 56 } }
local BARK = { 66, 44, 28 }

local function paintBridge(b, rng)
    local left, top = b.x1 - PAD, b.top - WIDER - BOW - PAD
    local W = math.floor((b.x2 - b.x1 + PAD * 2) / 2)
    local H = math.floor((b.bottom - b.top + WIDER * 2 + BOW + PAD * 2) / 2)
    local data, front = love.image.newImageData(W, H), love.image.newImageData(W, H)
    local into = data
    local function set(x, y, ink, alpha)
        if x >= 0 and y >= 0 and x < W and y < H then
            into:setPixel(x, y, ink[1] / 255, ink[2] / 255, ink[3] / 255, alpha or 1)
        end
    end
    local function tint(ink, k) return { math.min(255, ink[1] + k), math.min(255, ink[2] + k), math.min(255, ink[3] + k * 0.6) } end
    local first, last = PAD / 2, W - PAD / 2 - 1       -- the deck's ends, in art pixels
    -- the deck's edges down an art column
    local function span(x)
        local up, down = edges(b, left + x * 2 + 1)
        return math.floor((up - top) / 2 + 0.5), math.floor((down - top) / 2 + 0.5)
    end

    for x = first, last do                              -- the shadow on the water
        local up, down = span(x)
        for y = up + 5, down + 6 do set(x, y, { 8, 24, 40 }, 0.3) end
    end

    -- planks: each its own width, wood, length and lean
    local at = first
    while at <= last do
        local wide = math.min(rng:random(5, 8), last - at + 1)
        if last - at - wide < 3 then wide = last - at + 1 end
        -- the crest catches the light and the ends fall away into shade
        local height = math.sin(math.pi * (at - first + wide / 2) / (last - first + 1))
        local wood = tint(WOODS[rng:random(#WOODS)], rng:random(-8, 8) + height * 30 - 18)
        local lean = (rng:random() - 0.5) * 0.09
        local upper, lower = rng:random(-2, 2), rng:random(-2, 2)
        local up, down = span(math.min(last, at + math.floor(wide / 2)))
        up, down = up + upper, down + lower
        local middle = (up + down) / 2
        local grain = { rng:random(1, math.max(1, wide - 2)), rng:random(1, math.max(1, wide - 2)) }
        local from, long = rng:random(up, down), rng:random(8, 22)
        local knotX, knotY = rng:random(1, math.max(1, wide - 3)), rng:random(up + 8, down - 8)
        local knot = rng:random() < 0.35
        for y = up, down do
            local slide = math.floor((y - middle) * lean + 0.5)
            local ragged = (y == up or y == down) and 1 or 0
            for i = ragged, wide - 1 - ragged do
                local ink = wood
                if i == 0 then ink = tint(wood, 20)
                elseif i == wide - 1 then ink = BARK                          -- the gap to the next
                elseif y <= up + 1 or y >= down - 1 then ink = tint(wood, -34)    -- the cut ends
                elseif i == grain[1] and y >= from and y < from + long then ink = tint(wood, -22)
                elseif i == grain[2] and (y * 3 + at) % 17 < 5 then ink = tint(wood, -16)
                elseif rng:random() < 0.06 then ink = tint(wood, rng:random() < 0.5 and -14 or 12)
                end
                set(at + i + slide, y, ink)
            end
        end
        if knot then
            local slide = math.floor((knotY - middle) * lean + 0.5)
            for _, d in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
                set(at + knotX + d[1] + slide, knotY + d[2], tint(wood, -46))
            end
        end
        if wide > 3 then                                  -- iron nails over the beams
            for _, y in ipairs({ up + 4, down - 4 }) do
                local x = at + math.floor(wide / 2) + math.floor((y - middle) * lean + 0.5) - 1
                set(x, y, { 52, 46, 44 })
                set(x, y - 1, { 196, 184, 164 })
            end
        end
        if rng:random() < 0.18 then                       -- a split from one end
            local x, y, step = at + rng:random(1, math.max(1, wide - 2)), up, 1
            if rng:random() < 0.5 then y, step = down, -1 end
            for k = 0, rng:random(4, 9) do set(x + math.floor(k / 4), y + k * step, BARK) end
        end
        if rng:random() < 0.14 then                       -- moss
            local x, y = at + rng:random(0, wide - 1), rng:random() < 0.5 and up + 2 or down - 3
            for _ = 1, 9 do
                set(x + rng:random(-2, 2), y + rng:random(-1, 2), rng:random() < 0.5 and INK.blade or INK.rim)
            end
        end
        at = at + wide
    end

    -- the rails: posts of uneven height with rope hanging slack between them
    for side = 1, 2 do
        into = side == 2 and front or data          -- the near rail stands in front of walkers
        local posts, x = {}, first
        while x < last - 8 do
            posts[#posts + 1] = x
            x = x + rng:random(15, 21)
        end
        if last - posts[#posts] < 10 then posts[#posts] = last - 1 else posts[#posts + 1] = last - 1 end
        local tops = {}
        for i, px in ipairs(posts) do
            local ends = i == 1 or i == #posts
            local foot = select(side, span(px)) + 2
            tops[i] = foot - (ends and 12 or rng:random(8, 10))
        end
        for x = first, last do                            -- the rough beam along the edge
            local y = select(side, span(x))
            local rough = (x * 7 + side * 3) % 11 < 2 and 1 or 0
            set(x, y - 2 + rough, BARK)
            set(x, y - 1 + rough, { 150, 106, 62 })
            set(x, y, { 112, 76, 46 })
            set(x, y + 1, { 94, 62, 38 })
            set(x, y + 2, BARK)
        end
        for i = 1, #posts - 1 do
            local x1, x2 = posts[i], posts[i + 1]
            local sag = rng:random(2, 4)
            for x = x1, x2 do
                local t = (x - x1) / (x2 - x1)
                local y = math.floor(tops[i] + (tops[i + 1] - tops[i]) * t + math.sin(math.pi * t) * sag + 2.5)
                set(x, y, (x % 3 == 0) and { 150, 122, 78 } or { 198, 170, 116 })
                set(x, y + 1, { 104, 80, 50 })
            end
        end
        for i, px in ipairs(posts) do
            local foot = select(side, span(px)) + 2
            local half = (i == 1 or i == #posts) and 2 or 1
            local lean = rng:random(-1, 1)
            for y = tops[i], foot do
                local slide = math.floor(lean * (foot - y) / 8 + 0.5)
                for d = -half - 1, half + 1 do
                    local edge = d == -half - 1 or d == half + 1 or y == foot
                    set(px + d + slide, y, edge and BARK or d < 0 and { 170, 124, 74 } or { 120, 82, 48 })
                end
            end
            local slide = math.floor(lean * (foot - tops[i]) / 8 + 0.5)
            for d = -half, half do
                set(px + d + slide, tops[i] - 1, BARK)
                set(px + d + slide, tops[i], { 196, 154, 100 })
            end
        end
    end

    local image, rail = love.graphics.newImage(data), love.graphics.newImage(front)
    image:setFilter("nearest", "nearest")
    rail:setFilter("nearest", "nearest")
    return image, left, top, rail
end

local function paintBridges(a, rng)
    for _, b in ipairs(spans(ensureLand())) do
        if b.x1 >= a.left and b.x1 < a.right then
            local own = { x1 = b.x1, x2 = b.x2, top = b.top, bottom = b.bottom }
            local image, left, top, rail = paintBridge(own, rng)
            nearRails[b.x1 .. "," .. b.top] = { image = rail, deck = image, x = left, y = top,
                                                foot = b.bottom + WIDER + 2, x1 = b.x1, x2 = b.x2 }
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(image, left - a.left, top, 0, 2, 2)
        end
    end
end

-- One wind for everything: a long gust rolling across the map with a flutter on it.
-- The shader below is the same sum, for the small plants.
local function wind(x, y, time)
    return math.sin(time * 1.5 - x * 0.011 - y * 0.005) * 0.75 + math.sin(time * 3.4 - x * 0.031 + y * 0.017) * 0.25
end

-- Bends each blade from its root: the higher the point, the further it moves. Root is
-- the blade's own foot, its own place in the swing and how much it gives (0 or 1).
-- A stir is where someone has just walked: its place and how strong it still is.
local STIRS = 16
local BEND = [[
    attribute vec4 Root;
    extern number time;
    extern number reach;
    extern number rustle;
    extern vec4 stirs[16];
    vec4 position(mat4 projection, vec4 vertex) {
        float own = Root.z * 6.2832;
        float gust = sin(time * 1.5 - Root.x * 0.011 - Root.y * 0.005 + Root.z * 2.0) * 0.6
                   + sin(time * (2.2 + Root.z * 1.6) + own) * 0.4;
        float shove = 0.0, away = 0.0;
        for (int i = 0; i < 16; i++) {
            vec2 off = Root.xy - stirs[i].xy;
            float near = stirs[i].z * (1.0 - smoothstep(10.0, 30.0, length(off * vec2(1.0, 1.4))));
            if (near > shove) {
                shove = near;
                away = clamp(off.x / 10.0, -1.0, 1.0);
            }
        }
        float up = (1.0 - VertexTexCoord.y) * Root.w;
        float shake = sin(time * (15.0 + Root.z * 6.0) + own);
        vertex.x += up * up * (gust * reach + shove * rustle * (away * 4.0 + shake * 4.0));
        return projection * vertex;
    }
]]

local PLANT_W, PLANT_H = 16, 20
-- plants.png: each blade of the 2 grasses and the reeds is a frame of its own, followed
-- by the foot they share; then 3 blossoms. For each kind of plant, its first frame and
-- where each blade is rooted across it (false: the foot, which stays still).
local PLANTS = {
    { first = 0, 5, 7, 8, false },
    { first = 4, 5, 8, false },
    { first = 7, 4, 6, 8, 9, false },
    { first = 12, 8 }, { first = 13, 8 }, { first = 14, 8 },
}
local FRAMES = 15

-- Strews an area's small plants: grass nearly everywhere, flowers in patches, reeds by
-- the water, none on the path, the stairs or in the water. Looks only.
local function sow(a, image)
    local rng = love.math.newRandomGenerator(seed % 2147483, 100 + a.index)
    local batch = love.graphics.newSpriteBatch(image, 4000, "static")
    local flowers = love.graphics.newSpriteBatch(image, 500, "static")
    local roots = { [batch] = {}, [flowers] = {} }     -- Root, for each corner of each sprite
    local quads = {}
    for i = 0, FRAMES - 1 do
        quads[i + 1] = love.graphics.newQuad(i * PLANT_W, 0, PLANT_W, PLANT_H, image:getDimensions())
    end
    local function grows(x, y)
        local c, r = math.floor(x / CELL), math.floor(y / CELL)
        return kindAt(a, c, r) == "ground" and fromPath(a, x, y) > 44
    end
    local list = {}
    local function plant(kind, x, y) list[#list + 1] = { kind = kind, x = x, y = y } end
    for _ = 1, 160 do
        local x, y = rng:random(8, a.w * CELL - 8), rng:random(24, ROWS * CELL - 4)
        if grows(x, y) then plant(rng:random(1, 2), x, y) end
    end
    for _ = 1, 45 do                            -- patches of one kind of flower
        local x, y, kind = rng:random(40, a.w * CELL - 40), rng:random(40, ROWS * CELL - 30), rng:random(4, 6)
        for _ = 1, rng:random(2, 5) do
            local fx, fy = x + rng:random(-26, 26), y + rng:random(-16, 16)
            if grows(fx, fy) then plant(kind, fx, fy) end
        end
    end
    cells(a, function(c, r, kind)               -- reeds along the banks
        if kind ~= "ground" or highAt(a, c, r) > 0 then return end
        local bank = kindAt(a, c - 1, r) == "water" or kindAt(a, c + 1, r) == "water"
            or kindAt(a, c, r - 1) == "water" or kindAt(a, c, r + 1) == "water"
        if bank and rng:random() < 0.4 then plant(3, c * CELL + rng:random(6, 26), r * CELL + rng:random(16, 30)) end
    end)
    table.sort(list, function(a, b) return a.y < b.y end)       -- nearer ones over farther
    for _, p in ipairs(list) do
        local into = p.kind >= 4 and flowers or batch
        local ink = groundInk(underfoot[a.index], p.x, p.y - 2)
        if p.kind >= 4 then
            into:setColor(1, 1, 1, 1)
        else
            -- none hanging over onto the dirt
            for _, dx in ipairs({ -12, 0, 12 }) do
                for _, dy in ipairs({ -2, -16, -28 }) do
                    if not groundInk(underfoot[a.index], p.x + dx, p.y + dy) then ink = nil end
                end
            end
            ink = ink or (p.kind == 3 and INK.grass)        -- reeds stand on the banks
            if ink then
                into:setColor(ink[1] * 1.18 / 255, ink[2] * 1.18 / 255, ink[3] * 1.18 / 255, 1)
            end
        end
        -- none poking up through a bridge
        local covered = onDeck(a.left + p.x, p.y) or onDeck(a.left + p.x, p.y - 16) or onDeck(a.left + p.x, p.y - 32)
            or onDeck(a.left + p.x - 12, p.y - 8) or onDeck(a.left + p.x + 12, p.y - 8)
        if not covered and (p.kind >= 4 or ink) then
            local plant = PLANTS[p.kind]
            for k, root in ipairs(plant) do
                into:add(quads[plant.first + k], p.x, p.y, 0, 2, 2, PLANT_W / 2, PLANT_H)
                local x = p.x + ((root or PLANT_W / 2) - PLANT_W / 2) * 2
                -- each blade's own place in the swing, settled by where it stands
                local phase = (p.x * 0.37 + p.y * 0.61 + k * 0.29) % 1
                for _ = 1, 4 do table.insert(roots[into], { x, p.y, phase, root and 1 or 0 }) end
            end
        end
    end
    for into, list in pairs(roots) do
        if #list > 0 then
            local mesh = love.graphics.newMesh({ { "Root", "float", 4 } }, list, "triangles", "static")
            into:attachAttribute("Root", mesh)
        end
    end
    return batch, flowers
end

-- Lily pads on still water, away from bridges
local function floatPads(a)
    local rng, list = love.math.newRandomGenerator(seed % 2147483, 200 + a.index), {}
    cells(a, function(c, r, kind)
        if kind ~= "water" or rng:random() > 0.05 then return end
        for dr = -2, 2 do
            if kindAt(a, c, r + dr) == "bridge" then return end
        end
        -- clear of the far bank's face
        if kindAt(a, c - 1, r) == "water" and kindAt(a, c + 1, r) == "water" and kindAt(a, c, r - 1) == "water"
            and kindAt(a, c, r - 2) == "water" then
            list[#list + 1] = { x = c * CELL + 16, y = r * CELL + 16, phase = rng:random() * 6.3 }
        end
    end)
    return list
end

local function pictures(a)
    if not art[a.index] then
        local W, H = a.w * CELL, ROWS * CELL
        local rng = function(n) return love.math.newRandomGenerator(seed % 2147483, n + a.index) end
        art[a.index] = {
            ground = paint(W, H, function() paintGround(a, rng(300)) end),
            water = paintWater(a),
            bridges = paint(W, H, function() paintBridges(a, rng(400)) end),
            pads = floatPads(a),
        }
        art[a.index].plants, art[a.index].flowers = sow(a, picture("plants"))
        art[a.index].banks = paintBanks(a, art[a.index].water)
    end
    return art[a.index]
end

-- A wall's picture: a tumbledown row of rounded stones, no two alike, with moss
-- trailing over them. Painted at one pixel to each 2 on the map, with room to spill a
-- little past the footprint. `rng` is settled by where the wall stands.
local SPILL = 8                 -- map pixels of that room on every side

local function paintWall(w, h, rng)
    local W, H = (w + SPILL * 2) / 2, (h + RISE + SPILL * 2) / 2
    W, H = math.floor(W), math.floor(H)
    local data = love.image.newImageData(W, H)
    local function set(x, y, ink)
        if x >= 0 and y >= 0 and x < W and y < H then
            data:setPixel(x, y, ink[1] / 255, ink[2] / 255, ink[3] / 255, 1)
        end
    end
    local TONES = {
        { top = { 168, 172, 150 }, lit = { 190, 193, 170 }, side = { 126, 130, 116 }, dim = { 104, 108, 98 } },
        { top = { 156, 162, 146 }, lit = { 178, 183, 165 }, side = { 116, 122, 112 }, dim = { 96, 101, 94 } },
        { top = { 176, 170, 142 }, lit = { 198, 191, 162 }, side = { 134, 128, 108 }, dim = { 110, 104, 90 } },
    }
    local LINE = { 62, 70, 60 }

    -- where each stone stands: its middle and foot, half its width, its depth and height
    local stones = {}
    local along = w >= h
    local length = (along and w or h) / 2
    local at = 0
    while at < length - 4 do
        local size = math.min(rng:random(9, 17), length - at)
        local tall = rng:random(5, 13)
        if rng:random() < 0.16 then tall = rng:random(3, 5) end        -- a broken place
        local jog = rng:random(-2, 2)
        if along then
            stones[#stones + 1] = { x = at + size / 2, foot = (h + RISE) / 2 + jog, half = size / 2 + 1,
                                    deep = h / 2 - rng:random(1, 5), tall = tall }
        else
            stones[#stones + 1] = { x = w / 4 + jog, foot = at + size + RISE / 2, half = w / 4 - rng:random(0, 4),
                                    deep = size + 3, tall = tall }
        end
        at = at + size - 1
    end
    -- small ones fallen at the foot
    for _ = 1, math.floor(length / 22) do
        local x = along and rng:random(2, math.floor(w / 2) - 2) or rng:random(0, 1) * (w / 2 - 4) + 2
        local foot = along and (h + RISE) / 2 + 2 or rng:random(RISE, math.floor(h / 2)) + RISE / 2
        stones[#stones + 1] = { x = x, foot = foot, half = rng:random(3, 4), deep = rng:random(4, 5), tall = rng:random(2, 3) }
    end
    table.sort(stones, function(p, q) return p.foot < q.foot end)

    local off = SPILL / 2
    for _, st in ipairs(stones) do
        local tone = TONES[rng:random(#TONES)]
        local cx, foot = st.x + off, math.floor(st.foot + off)
        local top = foot - st.tall - st.deep            -- the far edge of its top
        local lean = rng:random() * 6.3
        local mossy = rng:random() < 0.55
        -- whether a pixel is on the stone's top face: a lumpy rounded slab
        local function slab(x, y)
            local u = (x + 0.5 - cx) / st.half
            local v = (y + 0.5 - top - st.deep / 2) / (st.deep / 2)
            local angle = math.atan2(v, u)
            local lump = 1 + 0.2 * math.sin(angle * 3 + lean) + 0.12 * math.sin(angle * 5 + lean * 2)
            return math.abs(u) ^ 2.4 + math.abs(v) ^ 2.4 < lump
        end
        local function body(x, y)
            for d = 0, st.tall do
                if slab(x, y - d) then return true end
            end
            return false
        end
        for y = top - 2, foot + 2 do
            for x = math.floor(cx - st.half) - 2, math.floor(cx + st.half) + 2 do
                if body(x, y) then
                    local ink
                    if not (body(x - 1, y) and body(x + 1, y) and body(x, y - 1) and body(x, y + 1)) then
                        ink = LINE
                    elseif slab(x, y) then
                        ink = (not slab(x - 2, y - 2)) and tone.lit or tone.top
                        -- moss lies on the far part, hanging in teeth like the grass
                        if mossy and y - top < st.deep * 0.35 + TEETH[math.floor(x / 2) % #TEETH + 1] - 2 then
                            ink = (not slab(x, y - 2)) and INK.rim or INK.blade
                        end
                    elseif body(x, y + 3) and not slab(x, y - 1) then
                        ink = tone.side
                    else
                        ink = tone.dim
                    end
                    set(x, y, ink)
                end
            end
        end
        if rng:random() < 0.4 then                      -- a crack
            local x, y = math.floor(cx) + rng:random(-2, 2), foot - st.tall + 1
            for k = 0, math.min(4, st.tall - 3) do set(x + math.floor(k / 2), y + k, LINE) end
        end
        if rng:random() < 0.5 then                      -- grass at its foot
            local x = math.floor(cx) + rng:random(-4, 2)
            for k, tall in ipairs({ 2, 4, 3 }) do
                for d = 0, tall do set(x + k * 2, foot + 1 - d, d == tall and INK.bladeLit or INK.blade) end
            end
        end
    end
    local image = love.graphics.newImage(data)
    image:setFilter("nearest", "nearest")
    return image
end

-- Calm water: soft depth, a faint net of light drifting over it and a thin bright
-- shore. Everything changes smoothly.
local WATER = [[
    extern number time;
    extern vec2 size;
    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec4 here = Texel(tex, uv);
        if (here.a < 0.5) return vec4(0.0);
        vec2 p = floor(uv * size / 2.0) * 2.0;          // in step with the art's pixels
        float t = time;
        float stream = step(0.5, here.g);
        float depth = here.r;

        vec2 q = p;
        q.y -= t * 16.0 * stream;                       // the stream drifts downward
        q += vec2(sin(q.y * 0.035 + t * 0.7), cos(q.x * 0.030 + t * 0.6)) * 7.0;

        vec3 shallow = vec3(0.30, 0.55, 0.75), deep = vec3(0.23, 0.45, 0.68);
        vec3 c = mix(shallow, deep, smoothstep(0.35, 0.95, depth));

        // the net of light: thin lines where slow waves cancel
        float net = sin(q.x * 0.085 + t * 0.5) + sin(q.y * 0.095 - t * 0.4)
                  + sin((q.x + q.y) * 0.055 + t * 0.3);
        float line = 1.0 - smoothstep(0.0, 0.55, abs(net));
        c += vec3(0.07, 0.09, 0.10) * line;

        // the shore, swelling very gently
        if (depth < 0.25) {
            float lap = 0.5 + 0.5 * sin(p.x * 0.045 + p.y * 0.055 + t * 1.1);
            c = mix(vec3(0.45, 0.69, 0.80), vec3(0.62, 0.81, 0.87), lap);
        }
        return vec4(c, 1.0) * color;
    }
]]

-- Where heroes have lately walked, for the grass to rustle there. Looks only.
local trail, lastStep = {}, {}
local STIR_TIME, STIR_STEP = 0.9, 14

local function tread(time)
    for i = #trail, 1, -1 do
        if time - trail[i].born > STIR_TIME then table.remove(trail, i) end
    end
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        local x, y = hero.x, hero.y + 12               -- the feet
        local was = lastStep[n]
        if not was then
            lastStep[n] = { x = x, y = y }
        elseif (x - was.x) ^ 2 + (y - was.y) ^ 2 >= STIR_STEP ^ 2 then
            was.x, was.y = x, y
            table.insert(trail, { x = x, y = y, born = time })
            if #trail > STIRS then table.remove(trail, 1) end
        end
    end
end

-- The trail as the shader wants it, measured from an area's left edge
local function stirs(time, left)
    local list = {}
    for i = 1, STIRS do
        local s = trail[i]
        list[i] = s and { s.x - left, s.y, math.max(0, 1 - (time - s.born) / STIR_TIME), 0 } or { 0, 0, 0, 0 }
    end
    return list
end

-- Throws away painted pictures, which a change of window can wipe
function Forest.forget()
    art, wallArt, nearRails = {}, {}, {}
end

-- The still ground, the moving water, what floats and what crosses it, then the plants,
-- for every area on a screen whose left edge is `left`
function Forest.drawGround(left)
    local L = ensureLand()
    left = left or 0
    waterShader = waterShader or love.graphics.newShader(WATER)
    windShader = windShader or love.graphics.newShader(BEND)
    local time = love.timer.getTime()
    for _, a in ipairs(L.areas) do pictures(a) end
    tread(time)
    for _, a in ipairs(L.areas) do
        if a.right > left - 48 and a.left < left + SCREEN + 48 then
            local p = pictures(a)
            love.graphics.push()
            love.graphics.translate(a.left, 0)
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(p.ground, 0, 0)

            waterShader:send("time", time % 3600)
            waterShader:send("size", { a.w * CELL, ROWS * CELL })
            love.graphics.setShader(waterShader)
            love.graphics.draw(p.water, 0, 0, 0, 4, 4)
            love.graphics.setShader()
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(p.banks, 0, 0, 0, 2, 2)

            for _, pad in ipairs(p.pads) do
                local x = pad.x + math.sin(time * 0.5 + pad.phase) * 3
                local y = pad.y + math.sin(time * 0.8 + pad.phase * 2) * 1.5
                love.graphics.setColor(0.1, 0.24, 0.36, 0.45)
                love.graphics.ellipse("fill", x, y + 4, 11, 6)
                rgb(60, 140, 66) love.graphics.ellipse("fill", x, y, 11, 6)
                rgb(110, 190, 90) love.graphics.rectangle("fill", x - 5, y - 3, 8, 3)
            end
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(p.bridges, 0, 0)

            -- the wind is reckoned across the whole land, so it carries over the joins
            windShader:send("time", (time - a.left * 0.011 / 1.5) % 3600)
            love.graphics.setShader(windShader)
            windShader:send("stirs", unpack(stirs(time, a.left)))
            windShader:send("reach", 2.5)
            windShader:send("rustle", 1)
            love.graphics.draw(p.plants)
            windShader:send("reach", 1.5)
            windShader:send("rustle", 0)               -- fallen blossom lies still underfoot
            love.graphics.draw(p.flowers)
            love.graphics.setShader()
            love.graphics.pop()
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

local function drawWall(w)
    local key = w.x .. "," .. w.y
    wallArt[key] = wallArt[key] or paintWall(w.w, w.h,
        love.math.newRandomGenerator(seed % 2147483, w.x * 7 + w.y * 131))
    love.graphics.setColor(0, 0.12, 0.08, 0.18)
    love.graphics.ellipse("fill", w.x + w.w / 2 + 4, w.y + w.h / 2 + 5, w.w / 2 + 4, w.h / 2 + 2)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(wallArt[key], w.x - SPILL, w.y - RISE - SPILL, 0, 2, 2)
end

-- A number 0 to 1 settled by where something is, so damage looks the same every frame
local function settled(x, salt)
    local n = math.sin(x * 12.9898 + salt * 78.233) * 43758.5453
    return n - math.floor(n)
end

-- Bark colors from living green to dead brown, by blows taken
local DRIED = { [0] = { 1, 1, 1 }, { 0.92, 0.8, 0.62 }, { 0.78, 0.6, 0.46 } }
local CRUMBLE_TIME = 0.7

-- The woody stem a thicket's arches grow from, twisting along its length. It is
-- reckoned from places on the map, so neighbouring pieces join up. Every blow leaves
-- more of it missing.
local function drawStem(v, upright, jitter, lost)
    local from, length = upright and v.y or v.x, upright and v.h or v.w
    local dry = DRIED[lost]
    for _, layer in ipairs({ { 34, 44, 40, 14, 14 }, { 82, 98, 76, 10, 10 }, { 116, 134, 100, 6, 4 } }) do
        rgb(layer[1] * (2 - dry[1]) * dry[1], layer[2] * dry[2], layer[3] * dry[3])
        for at = from, from + length - 1, 2 do
            if settled(math.floor(at / 8), 3) >= lost * 0.22 then          -- gaps broken in it
                local bend = math.floor(math.sin(at * 0.11) * 3) * 2
                local x, y
                if upright then x, y = v.x + v.w / 2 + bend, at
                else x, y = at, v.y + v.h - 14 + bend end
                love.graphics.rectangle("fill", math.floor(x - layer[4] / 2 + jitter), math.floor(y - layer[5] / 2),
                                        upright and layer[4] or 2, upright and 2 or layer[5])
            end
        end
    end
end

local slices = {}       -- vine picture -> its three upright strips

-- Where each arch of a piece stands
local function eachArch(v, fn)
    local upright = v.h > v.w
    local length = upright and v.h or v.w
    local arches = math.max(1, math.floor(length / 24 + 0.5))
    for i = 0, arches - 1 do
        local at = (upright and v.y or v.x) + (i + 0.5) * length / arches
        local step = math.floor(at / 24)
        local image = picture("vine_" .. (step % 3 + 1))
        if not slices[image] then
            local w, h = image:getDimensions()
            slices[image] = {}
            for k = 0, 2 do slices[image][k + 1] = love.graphics.newQuad(k * w / 3, 0, w / 3, h, w, h) end
        end
        local zig = step % 2 == 0 and -1 or 1
        local x = upright and v.x + v.w / 2 + zig * 4 or at
        local y = upright and at + 18 or v.y + v.h - 2 + zig * 3
        fn(image, x, y, step % 4 < 2 and 1 or -1, at + (upright and v.x or v.y))
    end
end

-- Broken sticks and fallen thorns lying where a piece has been hacked at
local function litter(v, count)
    for i = 1, count do
        local x = v.x + settled(v.x + v.y, i) * v.w
        local y = v.y + v.h - 6 - settled(v.x - v.y, i + 40) * (v.h - 8)
        local a = settled(i, v.x + v.y) * math.pi
        local long = 4 + settled(i + 7, v.y) * 6
        local dx, dy = math.cos(a) * long, math.sin(a) * long * 0.5
        love.graphics.setLineWidth(4)
        rgb(42, 38, 28) love.graphics.line(x - dx, y - dy, x + dx, y + dy)
        love.graphics.setLineWidth(2)
        rgb(112, 92, 62) love.graphics.line(x - dx, y - dy, x + dx, y + dy)
        if i % 3 == 0 then rgb(214, 210, 180) love.graphics.polygon("fill", x, y - 6, x - 3, y, x + 3, y) end
    end
    love.graphics.setLineWidth(1)
end

-- A thicket: arches of thorn crowded into one long wall. Each blow breaks pieces off,
-- slumps and browns it; the last brings it crumbling down into a litter of sticks.
local function drawVine(v)
    local time = love.timer.getTime()
    if v.struck and v.shown ~= v.struck then
        v.shakeUntil, v.shown = time + 0.2, v.struck
    end
    if v.gone and not v.fallen then v.fallen = time end
    local fall = v.fallen and math.min(1, (time - v.fallen) / CRUMBLE_TIME)
    local jitter = not v.gone and (v.shakeUntil or 0) > time and math.sin(time * 80) * 2 or 0
    local upright = v.h > v.w
    local lost = v.gone and 2 or math.max(0, math.min(2, math.ceil(Collide.VINE_HP - v.hp)))   -- blows taken

    if not v.gone then
        love.graphics.setColor(0, 0.12, 0.08, 0.2 * (1 - lost * 0.3))
        love.graphics.rectangle("fill", v.x + 2, v.y + 8, v.w + 4, v.h - 4, 10, 10)
    end
    if lost > 0 then litter(v, v.gone and 9 or lost * 3) end
    if not v.gone then drawStem(v, upright, jitter, lost) end

    local dry = DRIED[lost]
    eachArch(v, function(image, x, y, flip, id)
        for k = 1, 3 do
            local chance = settled(id, k)
            local broken = chance < lost * 0.2             -- this strip has been knocked off
            if not broken and (not fall or fall < 1) then
                -- weakened strips sag and lean out
                local sag = lost > 0 and settled(id, k + 5) * lost * 0.22 or 0
                local lean = lost > 0 and (settled(id, k + 9) - 0.5) * lost * 0.4 or 0
                local ox = (k - 2) * 16 * flip
                local oy = 0
                if fall then            -- tumbling apart
                    local q = fall * fall
                    ox = ox + (k - 2 + settled(id, k + 13) - 0.5) * 34 * fall
                    oy = -math.sin(fall * math.pi) * 14 * settled(id, k + 17) + q * 4
                    sag, lean = sag + (0.85 - sag) * q, lean + (settled(id, k + 21) - 0.5) * 4 * fall
                end
                love.graphics.setColor(dry[1], dry[2], dry[3], 1)
                Anim.crisp(image, function()
                    love.graphics.draw(image, slices[image][k], x + ox + jitter, y + oy, lean, 2 * flip, 2 * (1 - sag), 4, 24)
                end)
            end
        end
    end)
    love.graphics.setColor(1, 1, 1, 1)
end

-- Whether someone is standing behind a tree's leaves
local function hides(tree)
    local size = TREES[tree.kind]
    for n = 1, Heroes.count() do
        local h = Heroes.get(n)
        if h.y < tree.y - 4 and h.y > tree.y - size.tall - 2 and math.abs(h.x - tree.x) < size.half + 4 then return true end
    end
    for _, e in ipairs(enemies) do
        if e.y < tree.y - 4 and e.y > tree.y - size.tall + 18 and math.abs(e.x - tree.x) < size.half - 8 then return true end
    end
    return false
end

-- The trunk stands still; the crown leans with the wind from where it joins, and
-- bobs a little as the gust passes
local function drawTree(t)
    local trunk, crown = picture(t.kind .. "_trunk"), picture(t.kind .. "_crown")
    local time = love.timer.getTime()
    local gust = wind(t.x, t.y, time)
    local size = TREES[t.kind]
    local JOINT = size.joint            -- art pixels from the foot up to where the crown leans from
    love.graphics.setColor(1, 1, 1, hides(t) and 0.5 or 1)      -- see-through while it covers anyone
    Anim.crisp(trunk, function() love.graphics.draw(trunk, t.x, t.y, 0, TREE_SCALE, TREE_SCALE, size.ox, size.oy) end)
    love.graphics.push()
    love.graphics.translate(t.x + gust * 1.5, t.y - JOINT * TREE_SCALE + math.sin(time * 2.3 + t.x * 0.05) * 0.8)
    love.graphics.shear(-gust * 0.045, 0)
    Anim.crisp(crown, function() love.graphics.draw(crown, 0, 0, 0, TREE_SCALE, TREE_SCALE, size.ox, size.oy - JOINT) end)
    love.graphics.pop()
    love.graphics.setColor(1, 1, 1, 1)
end

-- A root tap: a rusty pump driven into the ground among roots, its red lamp pulsing
local function drawTap(t)
    local x, y = math.floor(t.x), math.floor(t.y)
    local beat = t.broken and 0 or 0.5 + 0.5 * math.sin(love.timer.getTime() * 3 + x * 0.01 + y * 0.02)
    love.graphics.setColor(0, 0.12, 0.08, 0.25)
    love.graphics.ellipse("fill", x + 4, y + 14, 36, 16)
    local function box(dx, dy, w, h, r, g, b)
        rgb(58, 60, 74) love.graphics.rectangle("fill", x + dx - 2, y + dy - 2, w + 4, h + 4)
        rgb(r, g, b) love.graphics.rectangle("fill", x + dx, y + dy, w, h)
    end
    for _, root in ipairs({ { -34, 12, 20 }, { 14, 14, 20 }, { -22, 20, 14 }, { 8, 22, 14 } }) do
        rgb(78, 66, 54) love.graphics.rectangle("fill", x + root[1] - 2, y + root[2] - 2, root[3] + 4, 10)
        rgb(170, 138, 96) love.graphics.rectangle("fill", x + root[1], y + root[2], root[3], 6)
    end
    box(-20, -22, 40, 38, 174, 102, 64)             -- the drum
    box(-20, -22, 8, 38, 196, 124, 76)
    box(-24, -14, 48, 6, 122, 128, 140)             -- its bands
    box(-24, 6, 48, 6, 122, 128, 140)
    box(-14, -34, 28, 10, 122, 128, 140)            -- the cap
    if t.broken then                                -- dead: the lamp gone, the drum split
        rgb(38, 30, 34)
        love.graphics.polygon("fill", x - 6, y - 22, x + 4, y - 6, x - 2, y + 2, x + 6, y + 16, x + 10, y - 22)
        love.graphics.setColor(1, 1, 1, 1)
        return
    end
    box(-6, -46, 12, 10, 140 + beat * 92, 40 + beat * 24, 44)
    rgb(255, 178, 150) love.graphics.rectangle("fill", x - 4, y - 44, 4, 4)
    love.graphics.setColor(1, 0.25, 0.2, 0.12 + beat * 0.14)
    love.graphics.circle("fill", x, y - 41, 16 + beat * 4)
    love.graphics.setColor(1, 1, 1, 1)
end

-- A treasure chest: shut, or with its lid thrown back
local chestImage, chestBase, chestLid
local function drawChest(c)
    if not chestImage then
        chestImage = love.graphics.newImage("sprites/chest.png")
        chestImage:setFilter("nearest", "nearest")
        chestBase = love.graphics.newQuad(0, 14, 32, 18, chestImage:getDimensions())
        chestLid = love.graphics.newQuad(0, 0, 32, 14, chestImage:getDimensions())
    end
    local x, y = math.floor(c.x), math.floor(c.y)
    local s = 1.6
    love.graphics.setColor(0, 0.12, 0.08, 0.3)
    love.graphics.ellipse("fill", x, y + 10, 20, 7)
    love.graphics.setColor(1, 1, 1, 1)
    if not c.opened then
        local glow = 0.14 + 0.08 * math.sin(love.timer.getTime() * 3 + c.x)
        love.graphics.setColor(1, 0.85, 0.3, glow)
        love.graphics.circle("fill", x, y - 6, 26)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(chestImage, x, y, 0, s, s, 16, 28)
        return
    end
    rgb(30, 18, 12) love.graphics.rectangle("fill", x - 18, y - 12, 36, 9)           -- the dark inside
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(chestImage, chestBase, x, y, 0, s, s, 16, 28 - 14)
    love.graphics.draw(chestImage, chestLid, x, y - 16, 0, s, s * 0.7, 16, 14, 0)
end

-- A hut: a picture from sprites/hut.png (see hut_credit.txt), its foot on the ground
local hutImage
local function drawHut(h)
    if not hutImage then
        hutImage = love.graphics.newImage("sprites/hut.png")
        hutImage:setFilter("nearest", "nearest")
    end
    love.graphics.setColor(0, 0.12, 0.08, 0.3)
    love.graphics.ellipse("fill", h.x, h.y - 2, HUT_W / 2, 14)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(hutImage, math.floor(h.x), math.floor(h.y), 0, HUT_SCALE, HUT_SCALE, hutImage:getWidth() / 2, hutImage:getHeight())
end

-- A campfire: logs and a flame that never keeps still (only how it looks)
local function drawFire(f)
    local x, y, t = math.floor(f.x), math.floor(f.y), love.timer.getTime()
    love.graphics.setColor(1, 0.55, 0.15, 0.1 + 0.04 * math.sin(t * 7))
    love.graphics.circle("fill", x, y, 78)
    love.graphics.setColor(1, 0.6, 0.2, 0.12)
    love.graphics.circle("fill", x, y, 46)
    love.graphics.setColor(0, 0.12, 0.08, 0.3)
    love.graphics.ellipse("fill", x, y + 8, 24, 8)
    rgb(86, 56, 34) love.graphics.rectangle("fill", x - 18, y + 2, 36, 7)
    rgb(60, 38, 24) love.graphics.rectangle("fill", x - 14, y - 2, 28, 6)
    rgb(40, 40, 46) for i = 0, 6 do love.graphics.circle("fill", x + math.cos(i * 0.9) * 22, y + 8 + math.sin(i * 0.9) * 6, 4) end
    for i = 1, 3 do
        local flick = math.sin(t * (9 + i * 2) + i * 2) * 3
        local h = 22 - i * 4 + math.sin(t * (6 + i)) * 4
        rgb(i == 1 and 230 or i == 2 and 255 or 255, i == 1 and 70 or i == 2 and 160 or 230, i == 3 and 140 or 30)
        love.graphics.polygon("fill", x - 9 + i * 3, y + 2, x + 9 - i * 3, y + 2, x + flick, y + 2 - h - 12)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- A crossbow on a post, steel like the machine that works it
local function drawPerch(p)
    local x, y = math.floor(p.x), math.floor(p.y)
    love.graphics.setColor(0, 0.12, 0.08, 0.25)
    love.graphics.ellipse("fill", x + 4, y + 10, 20, 8)
    local function box(dx, dy, w, h, r, g, b)
        rgb(20, 16, 26) love.graphics.rectangle("fill", x + dx - 2, y + dy - 2, w + 4, h + 4)
        rgb(r, g, b) love.graphics.rectangle("fill", x + dx, y + dy, w, h)
    end
    box(-6, -14, 12, 26, 44, 49, 65)                 -- the post
    if p.broken then
        box(-14, -18, 22, 10, 72, 80, 100)
        box(8, -10, 8, 8, 38, 30, 34)
        love.graphics.setColor(1, 1, 1, 1)
        return
    end
    if p.armed then
        love.graphics.setColor(1, 0.2, 0.15, 0.35)
        love.graphics.circle("fill", x, y - 20, 28)
    end
    for i = 0, 5 do                                  -- the bow's two limbs
        box(-8 - i * 4, -32 + i * i / 2, 4, 4, 115, 125, 152)
        box(4 + i * 4, -32 + i * i / 2, 4, 4, 115, 125, 152)
    end
    rgb(255, 42, 36) love.graphics.rectangle("fill", x - 28, y - 20, 56, 2)      -- its string
    box(-12, -30, 24, 18, 72, 80, 100)               -- the head
    rgb(115, 125, 152) love.graphics.rectangle("fill", x - 12, y - 30, 24, 4)
    box(-4, -24, 8, 8, 255, 42, 36)                  -- the lens
    rgb(255, 176, 160) love.graphics.rectangle("fill", x - 2, y - 22, 2, 2)
    love.graphics.setColor(1, 1, 1, 1)
end

-- The Ranger's cage, grown of the Warden's roots, with her inside unless she is the one
-- who came to open it
local function drawCage(c)
    local mid, foot = c.x + c.w / 2, c.y + c.h
    rgb(78, 66, 54) love.graphics.ellipse("fill", mid, foot - 10, c.w / 2, 12)
    rgb(124, 100, 70) love.graphics.ellipse("fill", mid, foot - 12, c.w / 2 - 5, 8)
    if not (player and player.class and player.class.id == "ranger") then
        images.captive = images.captive or love.graphics.newImage("sprites/ranger.png")
        images.captive:setFilter("nearest", "nearest")
        images.captiveFrame = images.captiveFrame or love.graphics.newQuad(0, 0, 32, 32, images.captive:getDimensions())
        love.graphics.setColor(1, 1, 1, 1)
        -- freed, she steps out in front
        love.graphics.draw(images.captive, images.captiveFrame, mid - 24, foot - (c.open and 36 or 58), 0, 1.5, 1.5)
    end
    local width = love.graphics.getLineWidth()
    for i = 0, c.open and -1 or math.floor((c.w - 16) / 16) do
        local x = c.x + 8 + i * 16
        local bars = { x, foot - 8, x + (x - mid) * 0.12, c.y + 14, mid + (x - mid) * 0.35, c.y - 14 }
        love.graphics.setLineWidth(8) rgb(78, 66, 54) love.graphics.line(bars)
        love.graphics.setLineWidth(4) rgb(170, 138, 96) love.graphics.line(bars)
    end
    love.graphics.setLineWidth(width)
    if not c.open then
        rgb(78, 66, 54) love.graphics.ellipse("fill", mid, c.y - 14, 18, 9)
        rgb(150, 122, 70) love.graphics.ellipse("fill", mid, c.y - 16, 12, 6)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Adds to `list` everything standing on screen (left, top, w, h), each with the y of
-- its foot and how to draw it
function Forest.standing(list, left, top, w, h)
    if not things then return end
    local function seen(x1, y1, x2, y2) return x2 > left and x1 < left + w and y2 > top and y1 < top + h end
    for _, wall in ipairs(standingWalls) do
        if seen(wall.x - 8, wall.y - RISE - 8, wall.x + wall.w + 8, wall.y + wall.h + 8) then
            list[#list + 1] = { y = wall.y + wall.h, draw = drawWall, what = wall }
        end
    end
    for _, vine in ipairs(standingVines) do
        if seen(vine.x - 28, vine.y - 40, vine.x + vine.w + 36, vine.y + vine.h) then
            -- once fallen it lies flat, under everyone
            local flat = vine.gone and vine.fallen and love.timer.getTime() - vine.fallen > CRUMBLE_TIME
            list[#list + 1] = { y = flat and vine.y - 40 or vine.y + vine.h, draw = drawVine, what = vine }
        end
    end
    -- a shut gate is a thorn hedge across the way
    for _, gate in ipairs(gateSolids) do
        if not gate.gone and seen(gate.x - 12, gate.y - 40, gate.x + gate.w + 20, gate.y + gate.h) then
            gate.hp = 3
            list[#list + 1] = { y = gate.y + gate.h, draw = drawVine, what = gate }
        end
    end
    for _, b in ipairs(spans(ensureLand())) do
        local rail = nearRails[b.x1 .. "," .. b.top]
        if rail and seen(b.x1 - 24, b.top - 40, b.x2 + 24, b.bottom + 40) then
            -- the bridge again, over whoever is swimming under or beyond it: see-through
            -- where a hero is, so as not to lose them
            list[#list + 1] = { y = -1, what = rail, draw = function(r)
                local covering = false
                for n = 1, Heroes.count() do
                    local h = Heroes.get(n)
                    covering = covering or (h.wet and not h.hop and h.x > b.x1 - 14 and h.x < b.x2 + 14
                        and Forest.behindBridge(h.x, h.y))
                end
                love.graphics.setColor(1, 1, 1, covering and 0.72 or 1)
                love.graphics.draw(r.deck, r.x, r.y, 0, 2, 2)
                love.graphics.draw(r.image, r.x, r.y, 0, 2, 2)
                love.graphics.setColor(1, 1, 1, 1)
            end }
            list[#list + 1] = { y = rail.foot, what = rail, draw = function(r)
                love.graphics.setColor(1, 1, 1, 1)
                love.graphics.draw(r.image, r.x, r.y, 0, 2, 2)
            end }
        end
    end
    for _, tap in ipairs(things.taps) do
        if seen(tap.x - 40, tap.y - 64, tap.x + 40, tap.y + 34) then
            list[#list + 1] = { y = tap.y + 18, draw = drawTap, what = tap }
        end
    end
    for _, perch in ipairs(things.perches) do
        if seen(perch.x - 32, perch.y - 40, perch.x + 32, perch.y + 18) then
            list[#list + 1] = { y = perch.y + 12, draw = drawPerch, what = perch }
        end
    end
    for _, chest in ipairs(things.chests) do
        if seen(chest.x - 32, chest.y - 40, chest.x + 32, chest.y + 18) then
            list[#list + 1] = { y = chest.y + 10, draw = drawChest, what = chest }
        end
    end
    for _, hut in ipairs(things.huts) do
        if seen(hut.x - HUT_W / 2 - 10, hut.y - 170, hut.x + HUT_W / 2 + 10, hut.y + 20) then
            list[#list + 1] = { y = hut.y, draw = drawHut, what = hut }
        end
    end
    for _, fire in ipairs(things.fires) do
        if seen(fire.x - 90, fire.y - 90, fire.x + 90, fire.y + 90) then
            list[#list + 1] = { y = fire.y + 8, draw = drawFire, what = fire }
        end
    end
    for _, cage in ipairs(things.cages) do
        if seen(cage.x - 8, cage.y - 28, cage.x + cage.w + 8, cage.y + cage.h) then
            list[#list + 1] = { y = cage.y + cage.h, draw = drawCage, what = cage }
        end
    end
    -- shadows go down first, under everyone
    for _, t in ipairs(things.trees) do
        local size = TREES[t.kind]
        if seen(t.x - size.half, t.y - size.tall, t.x + size.half, t.y + 12) then
            love.graphics.setColor(0, 0, 0, 0.25)
            love.graphics.ellipse("fill", t.x, t.y - 2, size.half - 10, size.half / 3 - 3)
            love.graphics.setColor(1, 1, 1, 1)
            list[#list + 1] = { y = t.y, draw = drawTree, what = t }
        end
    end
end

function Forest.counts()
    local cut = 0
    for _, v in ipairs(standingVines) do
        if v.gone then cut = cut + 1 end
    end
    return { walls = #standingWalls, vines = #standingVines, cut = cut, trees = things and #things.trees or 0 }
end

-- The generated land itself, for tests and tools
function Forest.land()
    return ensureLand()
end

return Forest
