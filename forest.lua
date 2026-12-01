-- The first map: a forest built afresh for each run from its seed (see generate.lua):
-- five areas joined by gates, with ruins, vine thickets and trees, a river with bridges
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
local TRUNK_RADIUS = 12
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
local waterShader, windShader

-- A run's forest comes from its seed. Setting a new one throws the old land away.
function Forest.setSeed(value)
    if value ~= seed or not land then
        seed, land, things, art = value, nil, nil, {}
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

local function cell(x, y)
    return Generate.at(ensureLand(), math.floor(x / CELL), math.floor(y / CELL))
end

local function isWater(x, y) return cell(x, y) == "water" end
local function heightAt(x, y)
    local _, high = cell(x, y)
    return high
end

-- Where a hero stands on coming into a round's area: the first starts well inside,
-- later ones are met just past their gate
function Forest.start(round)
    local index = math.max(1, math.min(Generate.AREAS, round or 1))
    local a = ensureLand().areas[index]
    local x = a.left + (index == 1 and a.w * CELL * 0.32 or 150)
    local y = a.gates[1] * CELL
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
            if ok and px > a.left + 80 then return px, py end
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
    local t = { walls = {}, vines = {}, trees = {}, gates = {} }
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
                t.trees[#t.trees + 1] = { x = c * CELL + 16 + rng:random(-8, 8), y = r * CELL + 24, kind = k }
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
    runs(L, "cliff", function(c, r, w, h)
        Collide.add({ class = "cliff", x = c * CELL, y = r * CELL, w = w * CELL, h = h * CELL })
    end)
    for _, w in ipairs(things.walls) do
        standingWalls[#standingWalls + 1] = Collide.add({ class = "wall", x = w.x, y = w.y, w = w.w, h = w.h })
    end
    for _, v in ipairs(things.vines) do
        standingVines[#standingVines + 1] = Collide.add({ class = "vine", x = v.x, y = v.y, w = v.w, h = v.h })
    end
    for _, t in ipairs(things.trees) do
        if t.solid then Collide.add({ class = "trunk", x = t.x, y = t.y - 8, r = TRUNK_RADIUS }) end
    end
    for i, g in ipairs(things.gates) do
        gateSolids[i] = Collide.add({ class = "gate", x = g.x, y = g.y, w = g.w, h = g.h })
    end
    Collide.setGround(isWater, heightAt)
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
        images[name]:setFilter("linear", "linear")
    end
    return images[name]
end

local function rgb(r, g, b, a) love.graphics.setColor(r / 255, g / 255, b / 255, a or 1) end
local function block(x, y, w, h) love.graphics.rectangle("fill", math.floor(x / 4) * 4, math.floor(y / 4) * 4, w, h) end

-- A blocky ellipse, like the other maps' pools
local function blob(cx, cy, rx, ry)
    for y = math.floor((cy - ry) / 4) * 4, cy + ry, 4 do
        local dy = (y + 2 - cy) / ry
        if math.abs(dy) <= 1 then
            local half = rx * math.sqrt(1 - dy * dy)
            local left = math.floor((cx - half + 2) / 4) * 4
            love.graphics.rectangle("fill", left, y, math.floor((cx + half + 2) / 4) * 4 - left, 4)
        end
    end
end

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

local function put(x, y, r, g, b, alpha)
    rgb(r, g, b, alpha)
    love.graphics.rectangle("fill", x, y, 4, 4)
end

-- The grass of raised ground, the same on hills and borders: one light color
local function turf(x, y)
    put(x, y, 116, 166, 78)
end

-- A little clump of three blades
local function tuft(x, y)
    rgb(146, 194, 96)
    love.graphics.rectangle("fill", x, y + 2, 2, 6)
    love.graphics.rectangle("fill", x + 4, y, 2, 8)
    love.graphics.rectangle("fill", x + 8, y + 2, 2, 6)
    rgb(94, 140, 62) love.graphics.rectangle("fill", x, y + 8, 10, 2)
end

-- Rock seen from the front: columns with cracks, grass hanging over the top, a dark foot
local function face(x, y, gx, depth, tall)
    local column = math.floor((gx + chance(0, math.floor(y / 20), 8) * 12) / 12)
    local k = math.floor(chance(column, 0, 9) * 34) - 17 - math.floor(depth * 0.7)
    if depth <= 4 + chance(math.floor(gx / 4), 0, 10) * 10 then put(x, y, 84, 128, 56)
    elseif depth >= tall then put(x, y, 52, 40, 32)
    elseif (gx + math.floor(chance(column, 1, 9) * 8)) % 12 < 4 then put(x, y, 110 + k, 86 + k, 66 + k)
    elseif chance(math.floor(gx / 4), math.floor(y / 8), 11) < 0.12 then put(x, y, 184 + k, 158 + k, 118 + k)
    else put(x, y, 160 + k, 132 + k, 96 + k) end
end

-- The land round the areas is raised: grass on top, a ledge of rock at its edge, and
-- the face showing where the edge looks south. All of it lies inside the cells nobody
-- can enter. It is laid out across the whole land, a little past this area on both
-- sides, so nothing is cut off where two areas meet.
local function paintBorders(a)
    local PAST, TALL, LIP = 2, 36, 16
    local known, mask = {}, {}
    local function void(c, r)
        local k = r * 1000 + c
        if known[k] == nil then known[k] = kindAt(a, c, r) == "void" and 1 or 0 end
        return known[k]
    end
    -- whether the 4 pixel block at (x, y) is raised
    local function raised(x, y)
        local k = y * 100000 + x
        if mask[k] == nil then mask[k] = smooth(x + 2, y + 2, void) + ripple(a.left + x, y) * 0.7 > 0.5 end
        return mask[k]
    end
    for r = 0, ROWS - 1 do
        for c = -PAST, a.w - 1 + PAST do
            local around, inside = 0, true
            for dr = -1, 2 do
                for dc = -1, 1 do
                    around = around + void(c + dc, r + dr)
                    if void(c + dc, r + dr) == 0 then inside = false end
                end
            end
            local x0, y0 = c * CELL, r * CELL
            if inside then                  -- well back from any edge: plain grass
                rgb(116, 166, 78) love.graphics.rectangle("fill", x0, y0, CELL, CELL)
            elseif around > 0 then
                for y = y0, y0 + CELL - 1, 4 do
                    for x = x0, x0 + CELL - 1, 4 do
                        local gx = a.left + x
                        if raised(x, y) then
                            local below
                            for d = 4, TALL, 4 do
                                if not raised(x, y + d) then below = d break end
                            end
                            -- how far in from the other edges
                            local out
                            for d = 4, LIP, 4 do
                                if not raised(x - d, y) or not raised(x + d, y) or not raised(x, y - d)
                                    or not raised(x - d, y - d) or not raised(x + d, y - d) then out = d break end
                            end
                            -- too thin a spur for a face: just its stones, so grass still shows
                            if below then
                                local height = below
                                while height <= TALL + 12 and raised(x, y - (height - below) - 4) do height = height + 4 end
                                if height <= TALL + 12 then below = nil end
                            end
                            -- how near a side edge is: only the sides show bare earth
                            local side
                            for d = 4, 12, 4 do
                                if not raised(x - d, y) or not raised(x + d, y) then side = d break end
                            end
                            if below then face(x, y, gx, TALL - below + 4, TALL)
                            elseif side == 4 then put(x, y, 70, 62, 40)
                            elseif side == 8 then put(x, y, 202, 174, 118)
                            elseif side == 12 then put(x, y, 170, 140, 92)
                            elseif not raised(x, y - 4) then put(x, y, 56, 100, 48)         -- a fringe of grass
                            elseif not raised(x, y - 8) and math.floor(gx / 4) % 2 == 0 then put(x, y, 84, 132, 58)
                            else
                                -- the brink above a face, lit
                                local brink
                                for d = TALL + 4, TALL + 8, 4 do
                                    if not raised(x, y + d) then brink = true end
                                end
                                if brink then put(x, y, 156, 202, 98) else turf(x, y) end
                            end
                        elseif raised(x, y + 4) and raised(x - 4, y + 4) and raised(x + 4, y + 4)
                            and math.floor(gx / 4) % 3 == 0 then
                            put(x, y, 56, 100, 48)          -- blades standing up from the fringe
                        elseif raised(x, y - 4) or raised(x, y - 12) or raised(x - 8, y) then
                            put(x, y, 0, 0, 0, 0.26)        -- the shadow it throws
                        end
                    end
                end
            end
        end
    end
    -- scattered tufts, well in from the edges
    for gy = 0, math.floor(ROWS * CELL / 56) do
        for gx = math.floor(a.left / 56) - 1, math.floor(a.right / 56) + 1 do
            if chance(gx, gy, 30) < 0.4 then
                local x = math.floor((gx + chance(gx, gy, 31)) * 28) * 2 - a.left
                local y = math.floor((gy + chance(gx, gy, 32)) * 28) * 2
                local bx, by = math.floor(x / 4) * 4, math.floor(y / 4) * 4
                if raised(bx - 20, by - 16) and raised(bx + 24, by - 16) and raised(bx - 20, by + 48)
                    and raised(bx + 24, by + 48) and raised(bx, by) then tuft(x, y) end
            end
        end
    end
end

-- The hills. The rounded top comes from the high cells; below its southern edge hangs
-- the rock face, round the sides and back a rocky lip, and a shadow to the south-east.
local function paintHills(a, rng)
    local function up(c, r) return highAt(a, c, r) == 1 and 1 or 0 end
    local mask = {}
    -- whether the 4 pixel block at (x, y) is on top of a hill
    local function top(x, y)
        local k = y * 10000 + x
        if mask[k] == nil then mask[k] = smooth(x + 2, y + 2, up) + ripple(a.left + x, y) > 0.5 end
        return mask[k]
    end
    local FACE = 52
    local rocks = {}
    cells(a, function(c, r)
        local near = false
        for dr = -3, 1 do
            for dc = -2, 1 do near = near or up(c + dc, r + dr) == 1 end
        end
        if not near then return end
        for y = r * CELL, r * CELL + CELL - 1, 4 do
            for x = c * CELL, c * CELL + CELL - 1, 4 do
                local gx = a.left + x
                if top(x, y) then
                    if not top(x, y - 4) then put(x, y, 58, 90, 46)                  -- the far edge
                    elseif not top(x, y + 8) then put(x, y, 156, 202, 98)            -- the near brink, lit
                    elseif not top(x - 8, y) or not top(x, y - 12) then put(x, y, 134, 182, 86)
                    else turf(x, y) end
                else
                    local depth
                    for d = 4, FACE, 4 do
                        if top(x, y - d) then depth = d break end
                    end
                    if depth then
                        face(x, y, gx, depth, FACE)
                        -- boulders along the foot, but never across the steps
                        if depth >= FACE - 4 and kindAt(a, c, r) ~= "stair" and kindAt(a, c, r + 1) ~= "stair"
                            and chance(math.floor(gx / 4), y, 12) < 0.1 then
                            rocks[#rocks + 1] = { x, y + 4 }
                        end
                    else
                        -- the sides and back: a lip of rock falling away
                        local out
                        for d = 4, 20, 4 do
                            if top(x - d, y) or top(x + d, y) or top(x, y + math.min(d, 8))
                                or top(x - d, y - d * 2) or top(x + d, y - d * 2) then out = d break end
                        end
                        if out then
                            local k = math.floor(chance(math.floor(gx / 8), math.floor(y / 8), 13) * 30) - 15
                            if out <= 8 then put(x, y, 142 + k, 118 + k, 88 + k)
                            elseif out <= 16 then put(x, y, 110 + k, 90 + k, 68 + k)
                            else put(x, y, 66, 52, 40) end
                        elseif kindAt(a, c, r) ~= "stair" and (top(x - 28, y - 36) or top(x - 16, y - 64) or top(x - 28, y)) then
                            put(x, y, 0, 0, 0, 0.24)
                        end
                    end
                end
            end
        end
    end)
    -- stone steps cut up the face
    cells(a, function(c, r, kind)
        if kind ~= "stair" then return end
        local x, y = c * CELL, r * CELL
        for i = 0, 3 do
            local k = rng:random(-8, 8)
            rgb(178 + k, 164 + k, 134 + k) love.graphics.rectangle("fill", x, y + i * 8, CELL, 5)
            rgb(204 + k, 192 + k, 162 + k) love.graphics.rectangle("fill", x, y + i * 8, CELL, 2)
            rgb(104, 88, 68) love.graphics.rectangle("fill", x, y + i * 8 + 5, CELL, 3)
            rgb(150 + k, 136 + k, 110 + k) block(x + rng:random(0, 28), y + i * 8, 4, 4)
        end
        for _, side in ipairs({ { -1, x }, { 1, x + CELL } }) do
            if kindAt(a, c + side[1], r) ~= "stair" then
                for i = 0, 1 do
                    rocks[#rocks + 1] = { side[2] + rng:random(-2, 2), y + 8 + i * 16, 9 }
                end
            end
        end
    end)
    for _, rock in ipairs(rocks) do
        local x, y, size = rock[1], rock[2], rock[3] or rng:random(5, 8)
        rgb(48, 40, 34) disc(x, y, size + 2)
        rgb(130, 120, 102) disc(x, y, size)
        rgb(170, 160, 138) disc(x - 2, y - 2, size - 4)
    end
end

local function paintGround(a, rng)
    local W, H = a.w * CELL, ROWS * CELL
    rgb(74, 122, 60) block(0, 0, W, H)
    local SPOT = 96
    for gy = 0, math.floor(H / SPOT) do
        for gx = math.floor(a.left / SPOT) - 1, math.floor(a.right / SPOT) + 1 do
            for n = 0, 3 do
                local k = n * 5 + 20
                if chance(gx, gy, k) < 0.5 then rgb(66, 110, 54) else rgb(84, 134, 64) end
                blob(math.floor((gx + chance(gx, gy, k + 1)) * SPOT) - a.left, math.floor((gy + chance(gx, gy, k + 2)) * SPOT),
                     24 + math.floor(chance(gx, gy, k + 3) * 56), 14 + math.floor(chance(gx, gy, k + 4) * 26))
            end
        end
    end
    -- the worn path
    for i = 1, #a.path - 1 do
        local x1, y1 = a.path[i][1] * CELL + 16, a.path[i][2] * CELL
        local x2, y2 = a.path[i + 1][1] * CELL + 16, a.path[i + 1][2] * CELL
        local steps = math.ceil(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / 14)
        for s = 0, steps do
            local x, y = x1 + (x2 - x1) * s / steps, y1 + (y2 - y1) * s / steps
            if highAt(a, math.floor(x / CELL), math.floor(y / CELL)) == 0 then
                rgb(128, 102, 66) blob(x, y, 32 + rng:random(-6, 6), 24 + rng:random(-4, 4))
                if rng:random() < 0.7 then
                    rgb(146, 120, 80) block(x + rng:random(-24, 24), y + rng:random(-16, 16), 4, 4)
                end
            end
        end
    end
    for _ = 1, 600 do                           -- fallen leaves and pebbles
        local x, y, pick = rng:random(0, W), rng:random(0, H), rng:random()
        if pick < 0.45 then rgb(104, 154, 72) block(x, y, 4, 4)
        elseif pick < 0.75 then rgb(160, 120, 58) block(x, y, 8, 4)
        else rgb(126, 128, 118) block(x, y, 8, 4) end
    end
    -- the muddy bank round the water, which is drawn live over it (see paintWater)
    rgb(92, 84, 56)
    shoreBlocks(a, function(x, y)
        if wetness(a, x + 2, y + 2, 0) + ripple(x, y) > 0.3 then love.graphics.rectangle("fill", x, y, 4, 4) end
    end)
    paintHills(a, rng)
    paintBorders(a)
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

-- Plank bridges, with a rail along each side
local function paintBridges(a, rng)
    cells(a, function(c, r, kind)
        if kind ~= "bridge" then return end
        local x, y = c * CELL, r * CELL
        love.graphics.setColor(0, 0, 0, 0.3)
        love.graphics.rectangle("fill", x, y + 8, CELL, CELL)
        for i = 0, 3 do
            local k = rng:random(-12, 12)
            rgb(166 + k, 120 + k, 70 + k) love.graphics.rectangle("fill", x + i * 8, y, 7, CELL)
            rgb(92, 62, 36) love.graphics.rectangle("fill", x + i * 8 + 7, y, 1, CELL)
        end
    end)
    cells(a, function(c, r, kind)
        if kind ~= "bridge" then return end
        local x, y = c * CELL, r * CELL
        for _, side in ipairs({ { -1, y - 2 }, { 1, y + CELL - 6 } }) do
            if kindAt(a, c, r + side[1]) ~= "bridge" then
                rgb(104, 70, 40) love.graphics.rectangle("fill", x, side[2], CELL, 8)
                rgb(186, 142, 86) love.graphics.rectangle("fill", x, side[2], CELL, 3)
                rgb(70, 46, 28) love.graphics.rectangle("fill", x + 12, side[2] - 4, 8, 14)
            end
        end
    end)
end

-- One wind for everything: a long gust rolling across the map with a flutter on it.
-- The shader below is the same sum, for the small plants.
local function wind(x, y, time)
    return math.sin(time * 1.5 - x * 0.011 - y * 0.005) * 0.75 + math.sin(time * 3.4 - x * 0.031 + y * 0.017) * 0.25
end

-- Bends each plant from its root: the higher the point, the further it moves
local BEND = [[
    extern number time;
    vec4 position(mat4 projection, vec4 vertex) {
        float gust = sin(time * 1.5 - vertex.x * 0.011 - vertex.y * 0.005) * 0.75
                   + sin(time * 3.4 - vertex.x * 0.031 + vertex.y * 0.017) * 0.25;
        float up = 1.0 - VertexTexCoord.y;
        vertex.x += gust * up * up * 7.0;
        return projection * vertex;
    }
]]

local PLANT_W, PLANT_H, KINDS = 8, 12, 6        -- plants.png: 2 grasses, reeds, 3 flowers

-- Strews an area's small plants: grass nearly everywhere, flowers in patches, reeds by
-- the water, none on the path, the stairs or in the water. Looks only.
local function sow(a, image)
    local rng = love.math.newRandomGenerator(seed % 2147483, 100 + a.index)
    local batch = love.graphics.newSpriteBatch(image, 2000, "static")
    local quads = {}
    for i = 0, KINDS - 1 do
        quads[i + 1] = love.graphics.newQuad(i * PLANT_W, 0, PLANT_W, PLANT_H, image:getDimensions())
    end
    local function grows(x, y)
        local c, r = math.floor(x / CELL), math.floor(y / CELL)
        return kindAt(a, c, r) == "ground" and fromPath(a, x, y) > 44
    end
    local list = {}
    local function plant(kind, x, y) list[#list + 1] = { kind = kind, x = x, y = y } end
    for _ = 1, 800 do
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
    for _, p in ipairs(list) do batch:add(quads[p.kind], p.x, p.y, 0, 2, 2, PLANT_W / 2, PLANT_H) end
    return batch
end

-- Lily pads on still water, away from bridges
local function floatPads(a)
    local rng, list = love.math.newRandomGenerator(seed % 2147483, 200 + a.index), {}
    cells(a, function(c, r, kind)
        if kind ~= "water" or rng:random() > 0.05 then return end
        for dr = -2, 2 do
            if kindAt(a, c, r + dr) == "bridge" then return end
        end
        if kindAt(a, c - 1, r) == "water" and kindAt(a, c + 1, r) == "water" then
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
            plants = sow(a, picture("plants")),
            pads = floatPads(a),
        }
    end
    return art[a.index]
end

-- A wall's picture: its mossy top over the face you see from the front
local function paintWall(w, h)
    return paint(w, h + RISE, function(rng)
        rgb(40, 38, 44) block(0, 0, w, h + RISE)
        for y = 0, h - 4, 16 do                 -- the top, in laid stones
            local off = (y / 16) % 2 == 0 and 0 or 16
            for x = -off, w, 32 do
                local k = rng:random(-8, 8)
                rgb(138 + k, 138 + k, 132 + k) love.graphics.rectangle("fill", x + 2, y + 2, 28, 12)
                rgb(166 + k, 166 + k, 156 + k) love.graphics.rectangle("fill", x + 2, y + 2, 28, 4)
            end
        end
        for y = h, h + RISE - 4, 11 do          -- the face, darker
            local off = ((y - h) / 11) % 2 == 0 and 8 or 22
            for x = -off, w, 28 do
                local k = rng:random(-8, 8)
                rgb(90 + k, 88 + k, 88 + k) love.graphics.rectangle("fill", x + 2, y + 1, 24, 9)
            end
        end
        for _ = 1, math.floor(w * h / 260) + 3 do   -- moss
            local x, y = rng:random(0, w), rng:random(0, h - 2)
            rgb(70, 118, 52) block(x, y, rng:random(1, 3) * 4, 4)
            rgb(104, 150, 66) block(x + 4, y, 4, 4)
        end
        rgb(28, 26, 32)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle("line", 1, 1, w - 2, h + RISE - 2)
        love.graphics.line(0, h, w, h)
    end)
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

-- Throws away painted pictures, which a change of window can wipe
function Forest.forget()
    art, wallArt = {}, {}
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
            love.graphics.draw(p.plants)
            love.graphics.setShader()
            love.graphics.pop()
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

local function drawWall(w)
    local key = w.w .. "x" .. w.h
    wallArt[key] = wallArt[key] or paintWall(w.w, w.h)
    love.graphics.setColor(0, 0, 0, 0.28)
    love.graphics.rectangle("fill", w.x + 6, w.y + 8, w.w, w.h)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(wallArt[key], w.x, w.y - RISE)
end

-- Clumps of bramble along the thicket, thinner with every blow it has taken
local function drawVine(v)
    if v.struck and v.shown ~= v.struck then
        v.shakeUntil, v.shown = love.timer.getTime() + 0.2, v.struck
    end
    local jitter = (v.shakeUntil or 0) > love.timer.getTime() and math.sin(love.timer.getTime() * 80) * 2 or 0
    -- the middle of each clump, spread over the footprint in rows
    local across = math.max(1, math.floor(v.w / 22 + 0.5))
    local down = math.max(1, math.floor(v.h / 20 + 0.5))
    love.graphics.setColor(1, 1, 1, 0.55 + 0.45 * v.hp / 3)
    for row = 0, down - 1 do
        for col = 0, across - 1 do
            local pick = math.floor(v.x / 7 + v.y / 5) + col * 2 + row
            local image = picture("vine_" .. (pick % 3 + 1))
            local x = v.x + (col + 0.5) * v.w / across + (pick % 5 - 2)
            local y = v.y + (row + 1) * v.h / down + (pick % 3 - 1)
            local flip = pick % 2 == 0 and 1 or -1
            Anim.crisp(image, function()
                love.graphics.draw(image, x + jitter, y, 0, 2 * flip, 2, 12, 24)
            end)
        end
    end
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

-- Adds to `list` everything standing on screen (left, top, w, h), each with the y of
-- its foot and how to draw it
function Forest.standing(list, left, top, w, h)
    if not things then return end
    local function seen(x1, y1, x2, y2) return x2 > left and x1 < left + w and y2 > top and y1 < top + h end
    for _, wall in ipairs(standingWalls) do
        if seen(wall.x, wall.y - RISE, wall.x + wall.w, wall.y + wall.h) then
            list[#list + 1] = { y = wall.y + wall.h, draw = drawWall, what = wall }
        end
    end
    for _, vine in ipairs(standingVines) do
        if not vine.gone and seen(vine.x - 12, vine.y - 40, vine.x + vine.w + 20, vine.y + vine.h) then
            list[#list + 1] = { y = vine.y + vine.h, draw = drawVine, what = vine }
        end
    end
    -- a shut gate is a thorn hedge across the way
    for _, gate in ipairs(gateSolids) do
        if not gate.gone and seen(gate.x - 12, gate.y - 40, gate.x + gate.w + 20, gate.y + gate.h) then
            gate.hp = 3
            list[#list + 1] = { y = gate.y + gate.h, draw = drawVine, what = gate }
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
