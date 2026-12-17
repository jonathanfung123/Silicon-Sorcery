-- Characters drawn from a sheet: every direction (eight, or sixteen), standing, walking and their own attacks.
-- The sheets are made by the tools in tools/ (see tools/charsheet.py). A skin has one when
-- sprites/<its picture>_sheet.png is there, with the layout beside it in _sheet.lua; any
-- skin without one is drawn the old way, by Anim.draw.
--
-- Every sheet starts each row with the same frames (idle, walk1, walk2). A class adds its
-- attacks by registering a pose for its weapon with CharSheet.pose; each attack frame
-- also comes mid-step ("<attack>_walk1", "_walk2"), shown while the character moves. Only for looks:
-- nothing here changes what happens in a fight. Uses the global `player` from main.lua.

local Anim = require 'anim'

local CharSheet = {}

local SCALE = 1.5               -- as Anim.draw draws the player's 32 pixel art
local WALK_SHOWN = 0.35         -- how far through a step before the walking frame shows
-- The eight ways to face, clockwise from east: the row drawn, and 1 or -1 to mirror it
local OCTANTS = { { "E", 1 }, { "SE", 1 }, { "S", 1 }, { "SE", -1 },
                  { "E", -1 }, { "NE", -1 }, { "N", 1 }, { "NE", 1 } }
-- ...and the sixteen, for a sheet with the in-between rows
local SIXTEEN = { { "E", 1 }, { "ESE", 1 }, { "SE", 1 }, { "SSE", 1 }, { "S", 1 }, { "SSE", -1 },
                  { "SE", -1 }, { "ESE", -1 }, { "E", -1 }, { "ENE", -1 }, { "NE", -1 }, { "NNE", -1 },
                  { "N", 1 }, { "NNE", 1 }, { "NE", 1 }, { "ENE", 1 } }
local STICK = math.rad(3)       -- how far past a boundary before a sixteen way sheet turns

local sheets = {}               -- a skin's picture path -> its sheet, or false for none
local effects = {}              -- "<picture path>:<effect>" -> its effect sheet, or false
local poses = {}                -- weapon -> the class's pose function (see CharSheet.pose)
local cycleAt = setmetatable({}, { __mode = "k" })     -- hero -> how far through a long walk cycle
local CYCLE_SPEED = 0.4         -- a long cycle runs at this share of the stride's pace
local drawn = nil               -- how the hero being drawn was drawn: { sheet, row, mirror }

local function load(path)
    local base = path:gsub("%.png$", "_sheet")
    if not love.filesystem.getInfo(base .. ".png") or not love.filesystem.getInfo(base .. ".lua") then
        return false
    end
    local layout = love.filesystem.load(base .. ".lua")()
    local image = love.graphics.newImage(base .. ".png")
    image:setFilter("linear", "linear")             -- sharpened by Anim.crisp
    local w, h = image:getDimensions()
    local quads = {}
    for r, row in ipairs(layout.rows) do
        quads[row] = {}
        for i, name in ipairs(layout.frames) do
            quads[row][name] = love.graphics.newQuad((i - 1) * layout.cell, (r - 1) * layout.cell,
                layout.cell, layout.cell, w, h)
        end
    end
    return { image = image, quads = quads, originX = layout.origin[1], originY = layout.origin[2],
             bodyX = layout.body[1], bodyY = layout.body[2], eyes = layout.eyes or {},
             cycle = layout.cycle or {},
             ways = #layout.rows > 5 and 16 or 8 }
end

-- The sheet for one of main.lua's player sprites (from Skins.sprites), or nil
function CharSheet.forSprite(sprite)
    local path = sprite and sprite.path
    if not path then return nil end
    if sheets[path] == nil then sheets[path] = load(path) end
    return sheets[path] or nil
end

-- A class's own frames. `pose()` is called for the hero being drawn and returns:
--   the frame to show (nil for standing or walking), the angle to face (nil for
--   toward the cursor) and true to keep the legs still even while moving; or false
--   to have this hero drawn without the sheet
function CharSheet.pose(weapon, pose)
    poses[weapon] = pose
end

-- The row to draw for facing `angle`, 1 or -1 to mirror it, and the angle that row
-- really faces. `ways` is 8 (the default) or 16.
function CharSheet.facing(angle, ways)
    ways = ways or 8
    local slice = 2 * math.pi / ways
    local i = math.floor((angle % (2 * math.pi)) / slice + 0.5) % ways
    local row = (ways == 16 and SIXTEEN or OCTANTS)[i + 1]
    return row[1], row[2], i * slice
end

-- With sixteen ways the boundaries are close together, so a hero holds the way they
-- face until the aim is clearly past it, and doesn't flicker between two
local function steady(angle, ways)
    local slice = 2 * math.pi / ways
    local held = player.sheetFacing
    if held then
        local off = (angle - held + math.pi) % (2 * math.pi) - math.pi
        if math.abs(off) <= slice / 2 + STICK then return held end
    end
    player.sheetFacing = math.floor(angle / slice + 0.5) * slice
    return player.sheetFacing
end

-- Standing or walking, from the legs' step in Anim
function CharSheet.moveFrame(actor)
    local step = Anim.pose(actor)
    if step > WALK_SHOWN then return "walk1" elseif step < -WALK_SHOWN then return "walk2" end
    return "idle"
end

-- Draws the player from their sheet, in the current color. False if they have none (or
-- their class's pose says not to); they should then be drawn the usual way.
function CharSheet.drawHero(sprite)
    drawn = nil
    local sheet = CharSheet.forSprite(sprite)
    if not sheet then return false end
    local frame, angle, planted
    local pose = poses[player.weapon]
    if pose then
        frame, angle, planted = pose()
        if frame == false then return false end
    end
    local move = CharSheet.moveFrame(player)
    angle = angle or player.rotation or 0
    if sheet.ways > 8 then angle = steady(angle, sheet.ways) end
    local row, mirror, faced = CharSheet.facing(angle, sheet.ways)
    local cycle = sheet.cycle[row]          -- a row may walk through a longer cycle than two steps
    if cycle and not frame then
        local through, amount = Anim.walkPhase(player)
        local walk = cycleAt[player] or { at = 0, last = through }
        cycleAt[player] = walk
        walk.at = (walk.at + (through - walk.last) % 1 * CYCLE_SPEED) % 1
        walk.last = through
        if amount > 0.25 then frame = cycle[math.floor(walk.at * #cycle) + 1] end
    end
    if not frame then
        frame = move
    elseif not planted and move ~= "idle" and sheet.quads[row][frame .. "_" .. move] then
        frame = frame .. "_" .. move        -- attacking on the move: the legs keep stepping
    end
    Anim.crisp(sheet.image, function()
        love.graphics.draw(sheet.image, sheet.quads[row][frame], player.x, player.y, 0,
            SCALE * mirror, SCALE, sheet.originX, sheet.originY)
    end)
    drawn = { sheet = sheet, row = row, mirror = mirror, path = sprite.path, angle = faced }
    return true
end

--
-- Effects: sheets a class draws over its attacks (a sword's swipe), made with the
-- character's sheets: sprites/<picture>_<effect>.png, a row of frames for each kind
--

local function loadEffect(path, name)
    local base = path:gsub("%.png$", "_" .. name)
    if not love.filesystem.getInfo(base .. ".png") or not love.filesystem.getInfo(base .. ".lua") then
        return false
    end
    local layout = love.filesystem.load(base .. ".lua")()
    local image = love.graphics.newImage(base .. ".png")
    image:setFilter("linear", "linear")
    local w, h = image:getDimensions()
    local rows = {}
    for r, row in ipairs(layout.rows) do
        rows[row] = { reach = layout.reach[row] }
        for f = 1, layout.frames do
            rows[row][f] = love.graphics.newQuad((f - 1) * layout.cell, (r - 1) * layout.cell,
                layout.cell, layout.cell, w, h)
        end
    end
    return { image = image, rows = rows, frames = layout.frames,
             originX = layout.origin[1], originY = layout.origin[2] }
end

-- The effect called `name` for the hero just drawn from a sheet, or nil
function CharSheet.effect(name)
    if not drawn then return nil end
    local key = drawn.path .. ":" .. name
    if effects[key] == nil then effects[key] = loadEffect(drawn.path, name) end
    return effects[key] or nil
end

-- Draws a row of an effect round the hero: `through` 0 to 1 picks the frame, turned to
-- `angle`, flipped across it if `flip` is -1, and sized so its edge lands on `reach`
-- (game pixels), however far the attack reaches now
function CharSheet.drawEffect(effect, row, through, angle, flip, reach)
    local kind = effect.rows[row]
    local frame = math.max(1, math.min(effect.frames, math.floor(through * effect.frames) + 1))
    local size = SCALE * reach / kind.reach
    Anim.crisp(effect.image, function()
        love.graphics.draw(effect.image, kind[frame], player.x, player.y, angle,
            size, size * flip, effect.originX, effect.originY)
    end)
end

-- Whether the hero just drawn came from a sheet, and if so the row and mirror used
function CharSheet.drewHero()
    if drawn then return true, drawn.row, drawn.mirror end
    return false
end

-- The way the hero just drawn from a sheet is facing, as an angle, or nil
function CharSheet.drewAngle()
    return drawn and drawn.angle
end

-- Where the eyes are in the body art of the hero just drawn from a sheet, as a list of
-- { x, y }, or nil when they face away or weren't drawn from a sheet
function CharSheet.eyes()
    return drawn and drawn.sheet.eyes[drawn.row]
end

-- Runs `draw(row)` in the pixels of the 32x32 body art the hero was just drawn from, for
-- eyes and the like placed by the art (whatever the size of the sheet's cells). Does
-- nothing if they weren't drawn from a sheet.
function CharSheet.inBody(draw)
    if not drawn then return end
    local sheet = drawn.sheet
    love.graphics.push()
    love.graphics.translate(player.x, player.y)
    love.graphics.scale(drawn.mirror * SCALE, SCALE)
    love.graphics.translate(sheet.bodyX - sheet.originX, sheet.bodyY - sheet.originY)
    draw(drawn.row)
    love.graphics.pop()
end

return CharSheet
