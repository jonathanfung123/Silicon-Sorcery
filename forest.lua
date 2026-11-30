-- The first map: a wood with ruined walls, a stream and ponds, vine thickets and trees.
-- Where everything stands comes from maps/forest.lua; this builds the solids from it
-- and draws it. Walls, vines and trees are drawn in order of depth with everyone else
-- (see depth.lua), so you can walk in front of them or behind.
-- Uses the global `player` from main.lua only to see who is behind a tree.

local Collide = require 'collide'
local Heroes = require 'heroes'
local Anim = require 'anim'

local Forest = {}

local data = require 'maps/forest'

Forest.name = "Forest"
Forest.width = data.width * data.tilewidth
Forest.height = math.floor(data.height * data.tileheight + 0.5)

local TRUNK_RADIUS = 12
local TREE_SCALE = 2            -- screen pixels to each pixel of the tree art
local RISE = 22                 -- how far a wall stands above its footprint

local trees, walls, vines = {}, {}, {}
local images, ground, wallArt = {}, nil, {}
local water, waterShader, pads          -- the water's shape, how it moves, and lily pads
local plants, windShader                -- grass, reeds and flowers, and what bends them

local function objects(name)
    for _, layer in ipairs(data.layers) do
        if layer.name == name then return layer.objects end
    end
    return {}
end

-- Fresh solids: at the start of every round, so cut vines have grown back
function Forest.build()
    trees, walls, vines = {}, {}, {}
    for _, o in ipairs(objects("Walls")) do
        walls[#walls + 1] = Collide.add({ class = "wall", x = o.x, y = o.y, w = o.width, h = o.height })
    end
    for _, o in ipairs(objects("Vines")) do
        -- cut in pieces, so a path can be opened part of the way along
        local along = o.width >= o.height
        local length = along and o.width or o.height
        local pieces = math.max(1, math.floor(length / 56 + 0.5))
        for i = 0, pieces - 1 do
            local size = length / pieces
            vines[#vines + 1] = Collide.add({ class = "vine",
                x = o.x + (along and i * size or 0), y = o.y + (along and 0 or i * size),
                w = along and size or o.width, h = along and o.height or size })
        end
    end
    for _, o in ipairs(objects("Water")) do
        if o.shape == "ellipse" then
            Collide.addWater({ x = o.x + o.width / 2, y = o.y + o.height / 2, rx = o.width / 2, ry = o.height / 2 })
        else
            Collide.addWater({ x = o.x, y = o.y, w = o.width, h = o.height })
        end
    end
    for _, o in ipairs(objects("Trees")) do
        Collide.add({ class = "trunk", x = o.x, y = o.y - 6, r = TRUNK_RADIUS })
        trees[#trees + 1] = { x = o.x, y = o.y, kind = o.type == "b" and "tree_b" or "tree_a" }
    end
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

local function paintGround(rng)
    local W, H = Forest.width, Forest.height
    rgb(74, 122, 60) block(0, 0, W, H)
    for _ = 1, 260 do
        if rng:random() < 0.5 then rgb(66, 110, 54) else rgb(84, 134, 64) end
        blob(rng:random(0, W), rng:random(0, H), rng:random(24, 80), rng:random(14, 40))
    end
    -- worn dirt paths crossing in the clearing
    local function path(x1, y1, x2, y2, bend)
        for i = 0, 90 do
            local t = i / 90
            local x = x1 + (x2 - x1) * t + math.sin(t * math.pi * 2) * bend
            local y = y1 + (y2 - y1) * t + math.sin(t * math.pi * 3) * bend * 0.5
            rgb(128, 102, 66) blob(x, y, 34 + rng:random(-6, 6), 24 + rng:random(-4, 4))
        end
        for _ = 1, 220 do
            local t = rng:random()
            if rng:random() < 0.5 then rgb(146, 120, 80) else rgb(108, 84, 54) end
            block(x1 + (x2 - x1) * t + math.sin(t * math.pi * 2) * bend + rng:random(-24, 24),
                  y1 + (y2 - y1) * t + math.sin(t * math.pi * 3) * bend * 0.5 + rng:random(-16, 16), 4, 4)
        end
    end
    path(0, 640, W, 700, 50)
    path(790, 0, 810, H, 40)
    rgb(128, 102, 66) blob(800, 610, 150, 100)
    for _ = 1, 700 do                           -- fallen leaves and pebbles
        local x, y, pick = rng:random(0, W), rng:random(0, H), rng:random()
        if pick < 0.45 then rgb(104, 154, 72) block(x, y, 4, 4)
        elseif pick < 0.75 then rgb(160, 120, 58) block(x, y, 8, 4)
        else rgb(126, 128, 118) block(x, y, 8, 4) end
    end
    -- the muddy bank round the water, which is drawn live over it (see paintWater)
    rgb(92, 84, 56)
    for _, o in ipairs(objects("Water")) do
        blob(o.x + o.width / 2, o.y + o.height / 2, o.width / 2 + 10, o.height / 2 + 10)
    end
end

-- Where the water lies, as colors the shader reads: red is how deep (the rim, the
-- shallows, the middle) and green marks the stream, which runs. Drawn in passes, so
-- pools touching one another run together.
local function paintWater()
    for _, ring in ipairs({ { 4, 0 }, { -2, 0.5 }, { -20, 1 } }) do
        for _, o in ipairs(objects("Water")) do
            local rx, ry = o.width / 2 + ring[1], o.height / 2 + ring[1]
            local stream = o.x > data.width * data.tilewidth * 0.75
            love.graphics.setColor(ring[2], stream and 1 or 0, 0, 1)
            if rx > 4 and ry > 4 then blob(o.x + o.width / 2, o.y + o.height / 2, rx, ry) end
        end
    end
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

-- Lily pads on the wider pools, which ride the water
local function floatPads()
    local rng, list = love.math.newRandomGenerator(8), {}
    for _, o in ipairs(objects("Water")) do
        if o.width > 150 then
            for _ = 1, 4 do
                list[#list + 1] = { x = o.x + o.width * (0.25 + rng:random() * 0.5),
                                    y = o.y + o.height * (0.25 + rng:random() * 0.5), phase = rng:random() * 6.3 }
            end
        end
    end
    return list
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

-- Strews the small plants: grass nearly everywhere, flowers in patches, reeds by the
-- water, none on the paths, in the water or under the walls. Looks only.
local function sow(image)
    local rng = love.math.newRandomGenerator(33)
    local batch = love.graphics.newSpriteBatch(image, 2000, "static")
    local quads = {}
    for i = 0, KINDS - 1 do
        quads[i + 1] = love.graphics.newQuad(i * PLANT_W, 0, PLANT_W, PLANT_H, image:getDimensions())
    end
    local function bare(x, y, margin)
        for _, name in ipairs({ "Walls", "Vines" }) do
            for _, o in ipairs(objects(name)) do
                if x > o.x - 6 and x < o.x + o.width + 6 and y > o.y - 6 and y < o.y + o.height + 10 then return false end
            end
        end
        for _, o in ipairs(objects("Water")) do
            local rx, ry = o.width / 2 + margin, o.height / 2 + margin
            if ((x - o.x - o.width / 2) / rx) ^ 2 + ((y - o.y - o.height / 2) / ry) ^ 2 <= 1 then return false end
        end
        return true
    end
    local function path(x, y)       -- about where paintGround wears them
        local across = 640 + 60 * x / Forest.width
        return math.abs(y - across) < 62 or math.abs(x - 800) < 62 or ((x - 800) / 165) ^ 2 + ((y - 610) / 115) ^ 2 < 1
    end
    local list = {}
    local function plant(kind, x, y) list[#list + 1] = { kind = kind, x = x, y = y } end
    for _ = 1, 1100 do
        local x, y = rng:random(8, Forest.width - 8), rng:random(24, Forest.height - 4)
        if bare(x, y, 18) and not path(x, y) then plant(rng:random(1, 2), x, y) end
    end
    for _ = 1, 70 do                            -- patches of one kind of flower
        local x, y, kind = rng:random(40, Forest.width - 40), rng:random(40, Forest.height - 30), rng:random(4, 6)
        for _ = 1, rng:random(2, 5) do
            local fx, fy = x + rng:random(-26, 26), y + rng:random(-16, 16)
            if bare(fx, fy, 18) and not path(fx, fy) then plant(kind, fx, fy) end
        end
    end
    for _, o in ipairs(objects("Water")) do     -- reeds round the rims
        for _ = 1, 9 do
            local a = rng:random() * 2 * math.pi
            local x = o.x + o.width / 2 + math.cos(a) * (o.width / 2 + 9)
            local y = o.y + o.height / 2 + math.sin(a) * (o.height / 2 + 9)
            if bare(x, y, 2) and x > 8 and x < Forest.width - 8 and y > 24 then plant(3, x, y) end
        end
    end
    table.sort(list, function(a, b) return a.y < b.y end)       -- nearer ones over farther
    for _, p in ipairs(list) do batch:add(quads[p.kind], p.x, p.y, 0, 2, 2, PLANT_W / 2, PLANT_H) end
    return batch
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

-- Throws away painted pictures, which a change of window can wipe
function Forest.forget()
    ground, water, plants, wallArt = nil, nil, nil, {}
end

-- The still ground, then the moving water and what floats on it
function Forest.drawGround()
    ground = ground or paint(Forest.width, Forest.height, paintGround)
    water = water or paint(Forest.width, Forest.height, paintWater)
    waterShader = waterShader or love.graphics.newShader(WATER)
    pads = pads or floatPads()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(ground, 0, 0)

    local time = love.timer.getTime()
    waterShader:send("time", time % 3600)
    waterShader:send("size", { Forest.width, Forest.height })
    love.graphics.setShader(waterShader)
    love.graphics.draw(water, 0, 0)
    love.graphics.setShader()

    for _, pad in ipairs(pads) do
        local x = pad.x + math.sin(time * 0.5 + pad.phase) * 3
        local y = pad.y + math.sin(time * 0.8 + pad.phase * 2) * 1.5
        love.graphics.setColor(0.1, 0.24, 0.36, 0.45)
        love.graphics.ellipse("fill", x, y + 4, 11, 6)
        rgb(60, 140, 66) love.graphics.ellipse("fill", x, y, 11, 6)
        rgb(110, 190, 90) love.graphics.rectangle("fill", x - 5, y - 3, 8, 3)
    end

    plants = plants or sow(picture("plants"))
    windShader = windShader or love.graphics.newShader(BEND)
    windShader:send("time", time % 3600)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setShader(windShader)
    love.graphics.draw(plants)
    love.graphics.setShader()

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
    for n = 1, Heroes.count() do
        local h = Heroes.get(n)
        if h.y < tree.y - 4 and h.y > tree.y - 130 and math.abs(h.x - tree.x) < 52 then return true end
    end
    for _, e in ipairs(enemies) do
        if e.y < tree.y - 4 and e.y > tree.y - 110 and math.abs(e.x - tree.x) < 40 then return true end
    end
    return false
end

-- The trunk stands still; the crown leans with the wind from where it joins, and
-- bobs a little as the gust passes
local function drawTree(t)
    local trunk, crown = picture(t.kind .. "_trunk"), picture(t.kind .. "_crown")
    local time = love.timer.getTime()
    local gust = wind(t.x, t.y, time)
    local JOINT = 25                    -- art pixels from the foot up to where the crown leans from
    love.graphics.setColor(1, 1, 1, hides(t) and 0.5 or 1)      -- see-through while it covers anyone
    Anim.crisp(trunk, function() love.graphics.draw(trunk, t.x, t.y, 0, TREE_SCALE, TREE_SCALE, 24, 63) end)
    love.graphics.push()
    love.graphics.translate(t.x + gust * 1.5, t.y - JOINT * TREE_SCALE + math.sin(time * 2.3 + t.x * 0.05) * 0.8)
    love.graphics.shear(-gust * 0.045, 0)
    Anim.crisp(crown, function() love.graphics.draw(crown, 0, 0, 0, TREE_SCALE, TREE_SCALE, 24, 63 - JOINT) end)
    love.graphics.pop()
    love.graphics.setColor(1, 1, 1, 1)
end

-- Adds to `list` everything standing on screen (left, top, w, h), each with the y of
-- its foot and how to draw it
function Forest.standing(list, left, top, w, h)
    local function seen(x1, y1, x2, y2) return x2 > left and x1 < left + w and y2 > top and y1 < top + h end
    for _, wall in ipairs(walls) do
        if seen(wall.x, wall.y - RISE, wall.x + wall.w, wall.y + wall.h) then
            list[#list + 1] = { y = wall.y + wall.h, draw = drawWall, what = wall }
        end
    end
    for _, vine in ipairs(vines) do
        if not vine.gone and seen(vine.x - 12, vine.y - 40, vine.x + vine.w + 20, vine.y + vine.h) then
            list[#list + 1] = { y = vine.y + vine.h, draw = drawVine, what = vine }
        end
    end
    -- shadows go down first, under everyone
    for _, t in ipairs(trees) do
        if seen(t.x - 48, t.y - 128, t.x + 48, t.y + 12) then
            love.graphics.setColor(0, 0, 0, 0.25)
            love.graphics.ellipse("fill", t.x, t.y - 2, 38, 13)
            love.graphics.setColor(1, 1, 1, 1)
            list[#list + 1] = { y = t.y, draw = drawTree, what = t }
        end
    end
end

function Forest.counts()
    local cut = 0
    for _, v in ipairs(vines) do
        if v.gone then cut = cut + 1 end
    end
    return { walls = #walls, vines = #vines, cut = cut, trees = #trees }
end

return Forest
