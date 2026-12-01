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
        seed, land, things, art, wallArt = value, nil, nil, {}, {}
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

-- How far a fringe reaches in at each step along an edge
local TEETH = { 2, 3, 4, 3, 2, 4, 5, 3 }

-- The ground's colors: few and flat, so it reads calm under the fighting
local INK = {
    grass     = { 114, 178, 142 },
    patch     = { 105, 170, 139 },
    shade     = { 92, 154, 126 },       -- under a ledge
    high      = { 123, 187, 147 },      -- grass on raised land
    highPatch = { 115, 180, 144 },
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

-- Little marks in the grass, one letter to each 2 pixel square: d dark, l light
local TUFTS = {
    { "d...d",
      "dd.dd",
      ".ddd." },
    { "..l....",
      "l.ld.l.",
      "ld.d.ld",
      ".ddddd." },
    { ".ll...",
      "lldd..",
      ".d..ll",
      "...lld",
      "....d." },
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
    bool hill(vec2 p) { return cellAt(p).r + ripple(p) > 0.5; }
    bool border(vec2 p) { return cellAt(p).g + ripple(p) * 0.7 > 0.5; }

    const number RIM = 6.0;             // width of the earth at a ledge's sides
    const number HILL_FACE = 26.0;      // height of the earth seen from the front
    const number BORDER_FACE = 18.0;

    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 p = floor(screen) - vec2(]] .. PAD .. [[.0) + 0.5;
        number kind = 0.0;
        if (hill(p)) {
            kind = 3.0;
        } else if (border(p)) {
            bool inner = border(p - vec2(RIM, 0.0)) && border(p + vec2(RIM, 0.0)) && border(p - vec2(0.0, RIM))
                && border(p + vec2(0.0, BORDER_FACE)) && border(p + vec2(0.0, BORDER_FACE / 2.0));
            kind = inner ? 3.0 : 2.0;
        } else {
            if (hill(p - vec2(RIM, 0.0)) || hill(p + vec2(RIM, 0.0)) || hill(p + vec2(0.0, 4.0))
                || hill(p - vec2(4.0, 4.0)) || hill(p + vec2(4.0, -4.0))) kind = 2.0;
            for (int i = 1; i <= 13; i++) {
                if (hill(p - vec2(0.0, float(i) * 2.0))) kind = 2.0;
            }
            if (kind == 0.0) {
                // wider here and narrower there
                vec2 g = vec2(p.x + left, p.y);
                number reach = 18.0 + noise(g / 45.0) * 28.0 + noise(g / 11.0) * 12.0;
                if (cellAt(p).b * 255.0 < reach) kind = 1.0;
            }
        }
        return vec4(kind / 3.0, 0.0, 0.0, 1.0);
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

    bool open(vec2 p) { return kindAt(p) < 2.0; }

    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 p = floor(screen) + 0.5;
        vec2 g = vec2(floor(screen.x) + left, floor(screen.y));
        number kind = kindAt(p);
        // scallops along an edge, whichever way it runs
        number tooth = teeth(floor((g.x + g.y) / 2.0));
        bool patched = noise(g / vec2(23.0, 17.0)) > 0.74;
        vec3 c;
        if (kind == 3.0) {
            number d = depth(p, 3.0);
            if (d <= 1.0) c = edge;
            else if (d <= tooth) c = blade;
            else if (d <= tooth + 1.5) c = rim;
            else c = patched ? highPatch : high;
        } else if (kind == 2.0) {
            number d = 8.0;             // to the grass on top
            for (int y = -4; y <= 4; y++) {
                for (int x = -4; x <= 4; x++) {
                    vec2 o = vec2(float(x), float(y));
                    if (kindAt(p + o) == 3.0) d = min(d, length(o));
                }
            }
            // how far below the grass, if it is the face seen from the front
            number below = 0.0;
            for (int k = 1; k <= 28; k++) {
                if (kindAt(p - vec2(0.0, float(k))) == 3.0) { below = float(k); break; }
            }
            if (d <= tooth - 2.0) c = blade;            // grass hanging over
            else if (d <= tooth - 1.0) c = edge;
            else if (open(p - vec2(1.0, 0.0)) || open(p + vec2(1.0, 0.0)) || open(p - vec2(0.0, 1.0))
                || open(p + vec2(0.0, 1.0)) || open(p - vec2(2.0, 0.0)) || open(p + vec2(2.0, 0.0))
                || open(p + vec2(0.0, 2.0))) c = outline;
            else if (below > 0.0 && below <= tooth + 2.0) c = earthDim;
            else if (below > 13.0) c = mod(g.x + floor(below / 8.0) * 5.0, 11.0) < 1.0 ? outline : earthDim;
            else if (below > 11.0) c = earthLit;
            else c = earth;
        } else if (kind == 1.0) {
            number d = depth(p, 1.0);
            number jag = teeth(floor((g.x + g.y) / 3.0)) + floor(noise(g / 3.5) * 5.0) - 3.0;
            if (d >= 8.0) c = noise(g / vec2(15.0, 11.0) + 40.0) > 0.7 ? pathPatch : path;   // well inside
            else if (d <= jag) c = grass;
            else if (d <= jag + 1.0) c = blade;
            else if (d <= jag + 2.5) c = pathShade;
            else c = noise(g / vec2(15.0, 11.0) + 40.0) > 0.7 ? pathPatch : path;
        } else {
            // the shadow a ledge throws to the south and east
            if (kindAt(p - vec2(0.0, 4.0)) >= 2.0 || kindAt(p - vec2(3.0, 2.0)) >= 2.0) c = shade;
            else c = patched ? patchInk : grass;
        }
        return vec4(c, 1.0);
    }
]]

local sortShader, shadeShader

local function paintTerrain(a)
    sortShader = sortShader or love.graphics.newShader(SORT)
    shadeShader = shadeShader or love.graphics.newShader(SHADE)
    local W, H = a.w * CELL / 2, ROWS * CELL / 2

    local AROUND = 4                -- cells kept past the area on every side
    local data = love.image.newImageData(a.w + AROUND * 2, ROWS + AROUND * 2)
    data:mapPixel(function(x, y)
        local c, r = x - AROUND, y - AROUND
        local far = math.min(255, fromPath(a, c * CELL + 16, r * CELL + 16))
        return highAt(a, c, r) == 1 and 1 or 0, kindAt(a, c, r) == "void" and 1 or 0, far / 255, 1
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

    -- the earthen bank round the water (drawn live over it, see paintWater), and tufts
    local kinds = sorted:newImageData()
    local function kindOf(x, y) return math.floor(kinds:getPixel(x + PAD, y + PAD) * 3 + 0.5) end
    local previous = love.graphics.getCanvas()
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setCanvas(terrain)
    local function dot(x, y, ink, size)
        rgb(ink[1], ink[2], ink[3])
        love.graphics.rectangle("fill", x, y, size or 1, size or 1)
    end
    shoreBlocks(a, function(x, y)
        if wetness(a, x + 2, y + 2, 0) + ripple(x, y) > 0.3 then dot(x / 2, y / 2, INK.bank, 2) end
    end)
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
                    if fits and (on == 0 or on == 3) then
                        for row, line in ipairs(tuft) do
                            for col = 1, #line do
                                local mark = line:sub(col, col)
                                if mark == "d" then dot(x + col - 1, y + row - 1, INK.blade)
                                elseif mark == "l" then dot(x + col - 1, y + row - 1, INK.bladeLit) end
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

local function paintGround(a, rng)
    local terrain = paintTerrain(a)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.draw(terrain, 0, 0, 0, 2, 2)
    love.graphics.setBlendMode("alpha")
    terrain:release()
    paintStairs(a, rng)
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

-- The small plants' picture, with the leaves and stems of grass and flowers recolored
-- to sit quietly on the ground
local function plantPicture()
    if not images.plantsSoft then
        local data = love.image.newImageData("sprites/forest/plants.png")
        data:mapPixel(function(_, _, r, g, b, alpha)
            if g > r and g > b then
                local ink = g > 0.55 and INK.bladeLit or g > 0.35 and INK.blade or INK.edge
                return ink[1] / 255, ink[2] / 255, ink[3] / 255, alpha
            end
            return r, g, b, alpha
        end)
        images.plantsSoft = love.graphics.newImage(data)
        images.plantsSoft:setFilter("linear", "linear")
    end
    return images.plantsSoft
end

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
            plants = sow(a, plantPicture()),
            pads = floatPads(a),
        }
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
    local key = w.x .. "," .. w.y
    wallArt[key] = wallArt[key] or paintWall(w.w, w.h,
        love.math.newRandomGenerator(seed % 2147483, w.x * 7 + w.y * 131))
    love.graphics.setColor(0, 0.12, 0.08, 0.18)
    love.graphics.ellipse("fill", w.x + w.w / 2 + 4, w.y + w.h / 2 + 5, w.w / 2 + 4, w.h / 2 + 2)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(wallArt[key], w.x - SPILL, w.y - RISE - SPILL, 0, 2, 2)
end

-- Arches of thorn along the thicket, set in a zigzag so each keeps its shape, fainter
-- with every blow they have taken
local function drawVine(v)
    if v.struck and v.shown ~= v.struck then
        v.shakeUntil, v.shown = love.timer.getTime() + 0.2, v.struck
    end
    local jitter = (v.shakeUntil or 0) > love.timer.getTime() and math.sin(love.timer.getTime() * 80) * 2 or 0
    local upright = v.h > v.w
    local across = upright and 1 or math.max(1, math.floor(v.w / 46 + 0.5))
    local down = upright and math.max(1, math.floor(v.h / 46 + 0.5)) or 1
    local alpha = 0.55 + 0.45 * v.hp / 3
    for row = 0, down - 1 do
        for col = 0, across - 1 do
            local pick = math.floor(v.x / 7 + v.y / 5) + col + row
            local image = picture("vine_" .. (pick % 3 + 1))
            local zig = (math.floor((v.x + v.y) / 56) + col + row) % 2 == 0 and -1 or 1
            local x = v.x + (col + 0.5) * v.w / across + (upright and zig * 8 or 0)
            local y = v.y + (row + 1) * v.h / down + (upright and 2 or zig * 7)
            local flip = pick % 2 == 0 and 1 or -1
            love.graphics.setColor(0, 0.12, 0.08, 0.2 * alpha)
            love.graphics.ellipse("fill", x, y - 3, 22, 7)
            love.graphics.setColor(1, 1, 1, alpha)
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
        if seen(wall.x - 8, wall.y - RISE - 8, wall.x + wall.w + 8, wall.y + wall.h + 8) then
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
