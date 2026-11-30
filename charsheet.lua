-- Characters drawn from a sheet: every direction, standing, walking and their own attacks.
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

local sheets = {}               -- a skin's picture path -> its sheet, or false for none
local poses = {}                -- weapon -> the class's pose function (see CharSheet.pose)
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
    return { image = image, quads = quads, originX = layout.origin[1], originY = layout.origin[2] }
end

-- The sheet for one of main.lua's player sprites (from Skins.sprites), or nil
function CharSheet.forSprite(sprite)
    local path = sprite and sprite.path
    if not path then return nil end
    if sheets[path] == nil then sheets[path] = load(path) end
    return sheets[path] or nil
end

-- A class's own frames. `pose()` is called for the hero being drawn and returns:
--   the frame to show (nil for standing or walking) and the angle to face (nil for
--   toward the cursor), or false to have this hero drawn without the sheet
function CharSheet.pose(weapon, pose)
    poses[weapon] = pose
end

-- The row to draw for facing `angle`, and 1 or -1 to mirror it
function CharSheet.facing(angle)
    local i = math.floor((angle % (2 * math.pi)) / (math.pi / 4) + 0.5) % 8 + 1
    return OCTANTS[i][1], OCTANTS[i][2]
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
    local frame, angle
    local pose = poses[player.weapon]
    if pose then
        frame, angle = pose()
        if frame == false then return false end
    end
    local move = CharSheet.moveFrame(player)
    local row, mirror = CharSheet.facing(angle or player.rotation or 0)
    if not frame then
        frame = move
    elseif move ~= "idle" and sheet.quads[row][frame .. "_" .. move] then
        frame = frame .. "_" .. move        -- attacking on the move: the legs keep stepping
    end
    Anim.crisp(sheet.image, function()
        love.graphics.draw(sheet.image, sheet.quads[row][frame], player.x, player.y, 0,
            SCALE * mirror, SCALE, sheet.originX, sheet.originY)
    end)
    drawn = { sheet = sheet, row = row, mirror = mirror }
    return true
end

-- Whether the hero just drawn came from a sheet, and if so the row and mirror used
function CharSheet.drewHero()
    if drawn then return true, drawn.row, drawn.mirror end
    return false
end

-- Runs `draw` in the pixels of the cell the hero was just drawn from (for eyes and the
-- like, placed by the art). Does nothing if they weren't drawn from a sheet.
function CharSheet.inCell(draw)
    if not drawn then return end
    love.graphics.push()
    love.graphics.translate(player.x, player.y)
    love.graphics.scale(drawn.mirror * SCALE, SCALE)
    love.graphics.translate(-drawn.sheet.originX, -drawn.sheet.originY)
    draw(drawn.row)
    love.graphics.pop()
end

return CharSheet
