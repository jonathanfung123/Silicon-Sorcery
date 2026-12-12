-- The Twin Sanctum: the Storm Twins' arena deep in the temple, walled in by rough rock,
-- one area laid out by hand. A floor of cracked flagstones with dust and rubble drifted in
-- from the walls, and the Priest chained at the inner door. The only quicksand is what
-- Simoom leaves (see twins.lua), and there are no traps. See ACT2.md.
-- One letter to a 32 pixel cell:
--   #  cliff         .  floor
--   D  the inner door                 K  the Priest's chains
--
-- The picture follows the forest's (forest.lua): raised land with a face seen from the
-- front, a ragged fringe along its edge, shade under it and patches in the ground.

local Collide = require 'collide'
local Pix = require 'pix'

local Sanctum = {}

Sanctum.name = "Sanctum"
Sanctum.sanctum = true          -- what twins.lua looks for

local CELL = 32

local LAYOUT = {
    "##############################",
    "##########..DDDDDD..##########",
    "#######.....DDDDDD.....#######",
    "#####.......DDDDDD.......#####",
    "####..........KK..........####",
    "###........................###",
    "##..........................##",
    "##..........................##",
    "#............................#",
    "..............................",
    "..............................",
    "..............................",
    "..............................",
    "#............................#",
    "##..........................##",
    "##..........................##",
    "###........................###",
    "####......................####",
    "#####....................#####",
    "#######................#######",
    "##########..........##########",
    "##############################",
}

local COLS, ROWS = #LAYOUT[1], #LAYOUT
Sanctum.width, Sanctum.height = COLS * CELL, ROWS * CELL

local function cell(c, r)
    c, r = math.max(0, math.min(COLS - 1, c)), math.max(0, math.min(ROWS - 1, r))
    return LAYOUT[r + 1]:sub(c + 1, c + 1)
end

-- The map's fixed hazards (see arenas.lua): it has none
Sanctum.pools = {}

-- The middle of the floor, where things that fly or burrow are kept round
Sanctum.middle = { x = Sanctum.width / 2, y = Sanctum.height / 2 }

function Sanctum.stone(x, y)
    return cell(math.floor(x / CELL), math.floor(y / CELL)) == ","
end

local freed = false             -- the Priest, once both twins are gone

function Sanctum.free()
    freed = true
end

--
-- What world.lua asks of a walled map
--

function Sanctum.build()
    freed = false
    for r = 0, ROWS - 1 do          -- each run of rock or door in a row is one solid
        local c = 0
        while c < COLS do
            local kind = cell(c, r)
            if kind == "#" or kind == "D" then
                local from = c
                while c < COLS and cell(c, r) == kind do c = c + 1 end
                Collide.add({ class = "wall", x = from * CELL, y = r * CELL, w = (c - from) * CELL, h = CELL })
            else
                c = c + 1
            end
        end
    end
    -- the ways at either side are shut behind you
    for _, x in ipairs({ -CELL, COLS * CELL }) do
        Collide.add({ class = "wall", x = x, y = 9 * CELL, w = CELL, h = 4 * CELL })
    end
end

function Sanctum.area()
    return 0, Sanctum.width
end

function Sanctum.start()
    return 2 * CELL, 11 * CELL
end

function Sanctum.openGate() end

function Sanctum.exit() end

--
-- Painting, once, at one pixel of art to every 2 on the map
--

local ART = 2
local W, H = Sanctum.width / ART, Sanctum.height / ART
local SPAN = CELL / ART             -- art pixels to a cell
local FACE = 24                     -- height of a cliff's face, as seen from the front
local RIM = 5                       -- width of the rock showing down a cliff's side

-- muted, as the inside of the temple
local INK = {
    tile   = { 127, 113, 113 }, tileDim = { 118, 105, 107 }, tileLit = { 135, 121, 120 },
    seam   = { 92, 78, 82 },    seamLit = { 148, 134, 130 },
    dust   = { 140, 112, 105 }, dustDim = { 129, 102, 97 },  dustLit = { 150, 123, 113 },
    top    = { 122, 98, 90 },   topDim  = { 108, 86, 81 },   brink   = { 168, 140, 122 },
    rock   = { 92, 72, 66 },    rockDim = { 74, 56, 54 },    rockLit = { 118, 96, 86 },
    deep   = { 54, 40, 42 },    line    = { 36, 25, 30 },
    stone  = { 122, 103, 96 },  stoneDim = { 106, 88, 85 },  stoneLit = { 144, 124, 113 },
    mortar = { 80, 63, 63 },
    gold   = { 217, 166, 46 },  brass   = { 154, 118, 70 },  dark    = { 52, 36, 32 },
    spark  = { 53, 214, 255 },
}
local TILE = 32                     -- art pixels to a floor tile, 64 on the map

-- A number from 0 to 1 settled by a place: the same canyon every time
local function chance(x, y, k)
    return (math.sin(x * 127.1 + y * 311.7 + (k or 0) * 74.7) * 43758.5453) % 1
end

local function noise(x, y)
    return love.math.noise(x, y)
end

-- A yes-or-no of the cells, smoothed between their centres into 0 to 1, so edges curve
-- though the cells are square
local function smooth(x, y, is)
    local fx, fy = x / SPAN - 0.5, y / SPAN - 0.5
    local c, r = math.floor(fx), math.floor(fy)
    local tx, ty = fx - c, fy - r
    local top = is(c, r) * (1 - tx) + is(c + 1, r) * tx
    local bottom = is(c, r + 1) * (1 - tx) + is(c + 1, r + 1) * tx
    return top * (1 - ty) + bottom * ty
end

local function isRock(c, r)
    local kind = cell(c, r)
    return (kind == "#" or kind == "D") and 1 or 0
end

-- the higher tier: rock with rock all round it
local function isHigh(c, r)
    for dr = -1, 1 do
        for dc = -1, 1 do
            if cell(c + dc, r + dr) ~= "#" then return 0 end
        end
    end
    return 1
end

-- For every pixel marked in `mask`, how far down it is to one that isn't (0 outside it)
local function downTo(mask)
    local far = {}
    for x = 0, W - 1 do
        local run = 999
        for y = H - 1, 0, -1 do
            local i = y * W + x
            run = mask[i] and run + 1 or 0
            far[i] = run
        end
    end
    return far
end

-- How far each pixel is from the nearest cliff, in two sweeps
local function fromRock(rock)
    local far = {}
    for i = 0, W * H - 1 do far[i] = rock[i] and 0 or 999 end
    local function look(i, j, step)
        if far[j] and far[j] + step < far[i] then far[i] = far[j] + step end
    end
    for y = 0, H - 1 do
        for x = 0, W - 1 do
            local i = y * W + x
            if x > 0 then look(i, i - 1, 1) end
            look(i, i - W, 1)
            if x > 0 then look(i, i - W - 1, 1.4) end
            if x < W - 1 then look(i, i - W + 1, 1.4) end
        end
    end
    for y = H - 1, 0, -1 do
        for x = W - 1, 0, -1 do
            local i = y * W + x
            if x < W - 1 then look(i, i + 1, 1) end
            look(i, i + W, 1)
            if x < W - 1 then look(i, i + W + 1, 1.4) end
            if x > 0 then look(i, i + W - 1, 1.4) end
        end
    end
    return far
end

-- Rounded stones packed together, `size` apart: which colour a pixel of them is
local function cobble(x, y, size, mortar, base, dim, lit)
    local gx, gy = math.floor(x / size), math.floor(y / size)
    local best, second, bx, by, bc, br = 1e9, 1e9, 0, 0, 0, 0
    for r = gy - 1, gy + 1 do
        for c = gx - 1, gx + 1 do
            local px = (c + 0.15 + chance(c, r, 1) * 0.7) * size
            local py = (r + 0.15 + chance(c, r, 2) * 0.7) * size
            local d = math.sqrt((x - px) ^ 2 + ((y - py) * 1.25) ^ 2)
            if d < best then
                second, best, bx, by, bc, br = best, d, px, py, c, r
            elseif d < second then
                second = d
            end
        end
    end
    if second - best < 1.1 then return mortar end
    if (x - bx) + (y - by) < -size * 0.35 then return lit end
    if (x - bx) + (y - by) > size * 0.35 then return dim end
    return chance(bc, br, 3) < 0.35 and dim or base
end

-- The face of a cliff: upright columns of rock, `drop` pixels above its foot
local function face(x, y, drop)
    local sway = math.floor(noise(x * 0.11, y * 0.09) * 5)
    local column = math.floor((x + sway) / 7)
    local across = (x + sway) % 7
    local stone = math.floor((y + math.floor(chance(column, 0, 5) * 17)) / 9)
    local down = (y + math.floor(chance(column, 0, 5) * 17)) % 9
    local tone = chance(column, stone, 6)
    if across == 0 then return INK.line end
    if down == 0 and tone < 0.7 then return INK.deep end
    if drop <= 3 then return INK.deep end
    if across <= 2 and down <= 4 then return tone < 0.5 and INK.rockLit or INK.rock end
    if across >= 5 then return INK.rockDim end
    return tone < 0.3 and INK.rockDim or INK.rock
end

-- Square flagstones, each its own shade, with a dark seam and a lit edge below it
local function tileInk(x, y)
    local tx, ty = x % TILE, y % TILE
    local tone = chance(math.floor(x / TILE), math.floor(y / TILE), 4)
    -- the corners are broken a little wider than the seams
    local corner = math.min(tx, TILE - 1 - tx) + math.min(ty, TILE - 1 - ty) <= 2
    if tx == 0 or ty == 0 or corner then return INK.seam end
    if tx == 1 or ty == 1 then return INK.seamLit end
    if chance(math.floor(x / 2), y, 7) < 0.02 then return INK.tileDim end
    return tone < 0.3 and INK.tileDim or tone > 0.75 and INK.tileLit or INK.tile
end

-- What has drifted over the floor
local function dustInk(x, y)
    local fleck = chance(math.floor(x / 2), y, 8)
    if fleck < 0.04 then return INK.dustDim end
    if fleck > 0.96 then return INK.dustLit end
    return noise(x * 0.025 + 9, y * 0.035) > 0.66 and INK.dustLit or INK.dust
end

local function paint()
    local rock, high = {}, {}
    for y = 0, H - 1 do
        for x = 0, W - 1 do
            local i = y * W + x
            local ragged = (noise(x * 0.09, y * 0.09) - 0.5) * 0.5 + (noise(x * 0.23, y * 0.23) - 0.5) * 0.2
            rock[i] = smooth(x, y, isRock) + ragged > 0.5
            high[i] = rock[i] and smooth(x, y, isHigh) + ragged > 0.62
        end
    end
    local below, belowHigh, away = downTo(rock), downTo(high), fromRock(rock)
    local function is(mask, x, y)
        if x < 0 or y < 0 or x >= W or y >= H then return true end
        return mask[y * W + x]
    end

    local data = love.image.newImageData(W, H)
    local function set(x, y, ink)
        if x >= 0 and y >= 0 and x < W and y < H then data:setPixel(x, y, ink[1] / 255, ink[2] / 255, ink[3] / 255, 1) end
    end

    -- a tier of cliff at a pixel inside `mask`: its face, its brink, its sandy top
    local function cliff(x, y, mask, drop)
        local teeth = ({ 2, 3, 4, 3, 2, 4, 5, 3 })[math.floor((x + y) / 2) % 8 + 1]
        if drop <= FACE then
            if FACE - drop < teeth then return INK.brink end           -- sand hanging over
            if FACE - drop < teeth + 1 then return INK.line end
            return face(x, y, drop)
        end
        if not is(mask, x - RIM, y) or not is(mask, x + RIM, y) then
            if not is(mask, x - 1, y) or not is(mask, x + 1, y) then return INK.line end
            return face(x, y, 99)
        end
        if not is(mask, x, y - 1) then return INK.line end
        if drop <= FACE + 3 or not is(mask, x - RIM - 3, y) or not is(mask, x + RIM + 3, y)
            or not is(mask, x, y - 4) then return INK.brink end
        return chance(math.floor(x / 2), y, 8) < 0.08 and INK.topDim or INK.top
    end

    local open = {}             -- bare tiles, where a crack can show
    for y = 0, H - 1 do
        for x = 0, W - 1 do
            local i = y * W + x
            local ink
            if high[i] then
                ink = cliff(x, y, high, belowHigh[i])
            elseif rock[i] then
                ink = cliff(x, y, rock, below[i])
            else
                local reach = 8 + noise(x * 0.035, y * 0.035) * 30 + noise(x * 0.13, y * 0.13) * 8
                if away[i] < reach - 14 then
                    ink = cobble(x, y, 7, INK.mortar, INK.stone, INK.stoneDim, INK.stoneLit)    -- rubble
                elseif away[i] < reach or noise(x * 0.024 + 31, y * 0.032) + noise(x * 0.09, y * 0.09) * 0.12 > 0.84 then
                    ink = dustInk(x, y)
                else
                    ink = tileInk(x, y)
                    open[i] = true
                end
                -- shade under a cliff's foot, and beside it
                local shaded = false
                for k = 1, 5 do
                    if is(rock, x, y - k) then shaded = true break end
                end
                if shaded or is(rock, x - 3, y - 2) then ink = { ink[1] * 0.74, ink[2] * 0.72, ink[3] * 0.72 } end
            end
            set(x, y, ink)
        end
    end

    -- cracks wandering across the tiles
    for gy = 0, math.floor(H / TILE) do
        for gx = 0, math.floor(W / TILE) do
            if chance(gx, gy, 31) < 0.42 then
                local x = gx * TILE + 4 + math.floor(chance(gx, gy, 32) * 24)
                local y = gy * TILE + 4 + math.floor(chance(gx, gy, 33) * 24)
                local way = chance(gx, gy, 34) < 0.5 and -1 or 1
                for step = 0, 10 + math.floor(chance(gx, gy, 35) * 14) do
                    if x >= 0 and y >= 0 and x < W and y < H and open[y * W + x] then
                        set(x, y, INK.seam)
                        if step % 9 == 4 then           -- a side branch
                            set(x - way, y + 1, INK.seam)
                            set(x - way * 2, y + 2, INK.seam)
                        end
                    end
                    local turn = chance(x, y, 36)
                    x = x + (turn < 0.75 and way or 0)
                    y = y + (turn > 0.4 and 1 or 0)
                end
            end
        end
    end

    -- little clusters of pebbles on the floor
    local PEBBLES = { { ".oo.....", "oLro....", "orro..o.", ".oo..oro", ".....oo." },
                      { "...oo...", "..oLro..", "..orro..", "o..oo...", ".....o.." } }
    local PEBBLE = { o = INK.rockDim, r = INK.stoneDim, L = INK.stoneLit }
    for gy = 0, math.floor(H / 34) do
        for gx = 0, math.floor(W / 34) do
            local x = gx * 34 + math.floor(chance(gx, gy, 11) * 24)
            local y = gy * 34 + math.floor(chance(gx, gy, 12) * 24)
            if chance(gx, gy, 10) < 0.42 and x < W - 10 and y < H - 8 and away[y * W + x] > 20 then
                for j, row in ipairs(PEBBLES[chance(gx, gy, 13) < 0.5 and 1 or 2]) do
                    for k = 1, #row do
                        local ink = PEBBLE[row:sub(k, k)]
                        if ink then set(x + k, y + j, ink) end
                    end
                end
            end
        end
    end

    -- boulders up on the rock, where nobody can walk
    local function blob(cx, cy, rx, ry, base, lit, dim)
        for y = -ry - 1, ry + 1 do
            for x = -rx - 1, rx + 1 do
                local d = (x / rx) ^ 2 + (y / ry) ^ 2
                if d <= 1 then
                    set(cx + x, cy + y, (x + y < -rx * 0.4) and lit or (x + y > rx * 0.5) and dim or base)
                elseif d <= 1.45 then
                    set(cx + x, cy + y, INK.line)
                end
            end
        end
    end
    for gy = 0, math.floor(H / 30) do
        for gx = 0, math.floor(W / 30) do
            local x = gx * 30 + math.floor(chance(gx, gy, 21) * 18)
            local y = gy * 30 + math.floor(chance(gx, gy, 22) * 18)
            local i = y * W + x
            local clear = x > 8 and y > 14 and x < W - 14 and y < H - 8 and rock[i] and below[i] > FACE + 10
                and is(rock, x - 8, y) and is(rock, x + 12, y)
            if clear and chance(gx, gy, 20) < 0.28 then
                blob(x, y, 5, 4, INK.rock, INK.rockLit, INK.rockDim)
                blob(x + 6, y + 3, 3, 2, INK.rock, INK.rockLit, INK.rockDim)
            end
        end
    end

    -- the inner door, cut into the cliff
    local function box(x, y, w, h, ink)
        for j = y, y + h - 1 do
            for i = x, x + w - 1 do set(i, j, ink) end
        end
    end
    local dx, dy, dw, dh = 12 * SPAN, SPAN, 6 * SPAN, 3 * SPAN
    box(dx - 7, dy - 9, dw + 14, dh + 9, INK.line)
    box(dx - 6, dy - 8, dw + 12, dh + 8, INK.brass)
    box(dx - 6, dy - 8, dw + 12, 3, INK.brink)
    box(dx + 8, dy + 2, dw - 16, dh - 2, INK.gold)
    box(dx + 10, dy + 4, dw - 20, dh - 4, INK.dark)
    box(dx + dw / 2 - 1, dy + 4, 2, dh - 4, INK.gold)
    for k = 0, 47 do
        local a = k * math.pi / 24
        box(math.floor(dx + dw / 2 + math.cos(a) * 7), math.floor(dy + dh / 2 + 3 + math.sin(a) * 7), 2, 2, INK.spark)
    end

    local image = love.graphics.newImage(data)
    image:setFilter("nearest", "nearest")
    return image
end

local picture

function Sanctum.drawGround()
    picture = picture or paint()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(picture, 0, 0, 0, ART, ART)
end

local priest, priestQuad

-- The Priest, standing among the chains until they drop
function Sanctum.standing(list)
    local x, y = 15 * CELL, 5 * CELL
    list[#list + 1] = { y = y + 8, draw = function()
        if not priest then
            priest = love.graphics.newImage("sprites/priest.png")
            priest:setFilter("nearest", "nearest")
            priestQuad = love.graphics.newQuad(0, 0, 32, 32, priest:getDimensions())
        end
        Pix.ellipse(x, y + 8, 18, 6, { 0, 0, 0, 0.2 })
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(priest, priestQuad, x, y - 14, 0, 1.5, 1.5, 16, 16)
        love.graphics.setColor(0.21, 0.22, 0.29, 1)
        love.graphics.setLineWidth(4)
        if freed then               -- the chains lie where they fell
            love.graphics.line(x - 36, y + 12, x - 14, y + 16, x - 4, y + 12)
            love.graphics.line(x + 36, y + 12, x + 16, y + 16, x + 6, y + 13)
        else
            love.graphics.line(x - 32, y - 52, x - 10, y - 8)
            love.graphics.line(x + 32, y - 52, x + 10, y - 8)
        end
        love.graphics.setLineWidth(1)
        love.graphics.setColor(1, 1, 1, 1)
    end }
end

function Sanctum.forget()
    picture = nil
end

return Sanctum
