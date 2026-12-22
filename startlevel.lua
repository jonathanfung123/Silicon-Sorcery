-- The Mossy Trail: the forest's first level, laid out by hand, the same every run, so it
-- can be learned (see STARTLEVEL.md). A trail from a ruined camp, through the woods, over a
-- brook, past old ruins and into the hollow where a king slime waits. One letter to a 32
-- pixel cell:
--   F  thick forest      .  ground      V  thorns (cut them for the nooks)   T  tree
--   W  wall              ~  water       =  bridge
--   a  small slime       s  spitter     K  king slime
--   C  treasure chest    f  campfire    H  the hut (its door cell; the home field)
--   (the slimes, the fire and the hut stand on ground)

local StartLevel = {}

-- The layout lives in maps/trail.txt, which the map editor (mapeditor.lua) edits. A line
-- "gate N" and "exit N" give the layout rows of the way in and out, "start c,r" where the hero
-- stands, and "path c,r c,r ..." the worn trail; the rows follow the line "layout". The layout
-- is at most 38 rows (the world's height) and sits in the middle of them.

local MAP_FILE = "trail"

-- Reads a map file into { gate, exit, start, path, rows = { "..." }, notes = { comment lines } }
function StartLevel.read(name)
    local path = "maps/" .. name .. ".txt"
    local text
    local source = love and love.filesystem and love.filesystem.getSource and love.filesystem.getSource()
    local file = io.open((source and source .. "/" or "") .. path, "r")
    if file then text = file:read("*a"); file:close()
    elseif love and love.filesystem then text = love.filesystem.read(path) end
    assert(text, "no map file " .. path)
    local doc = { gate = 13, exit = nil, start = nil, path = "", rows = {}, notes = {} }
    local inRows = false
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        if inRows then
            if line ~= "" then doc.rows[#doc.rows + 1] = line end
        elseif line == "layout" then inRows = true
        elseif line:sub(1, 1) == "#" then doc.notes[#doc.notes + 1] = line
        elseif line:match("^gate ") then doc.gate = tonumber(line:match("%d+"))
        elseif line:match("^exit ") then doc.exit = tonumber(line:match("%d+"))
        elseif line:match("^start ") then doc.start = line:sub(7)
        elseif line:match("^path ") then doc.path = line:sub(6) end
    end
    return doc
end

-- Writes it back (the editor's Save)
function StartLevel.write(name, doc)
    local out = {}
    for _, note in ipairs(doc.notes) do out[#out + 1] = note end
    out[#out + 1] = "gate " .. doc.gate
    out[#out + 1] = "exit " .. (doc.exit or doc.gate)
    if doc.start then out[#out + 1] = "start " .. doc.start end
    out[#out + 1] = "path " .. doc.path
    out[#out + 1] = "layout"
    for _, row in ipairs(doc.rows) do out[#out + 1] = row end
    local source = love and love.filesystem and love.filesystem.getSource and love.filesystem.getSource()
    local file = assert(io.open((source and source .. "/" or "") .. "maps/" .. name .. ".txt", "w"))
    file:write(table.concat(out, "\n"), "\n")
    file:close()
end

-- The letters, for the editor's palette: { letter, name }
StartLevel.LETTERS = {
    { "F", "Forest" }, { ".", "Ground" }, { "T", "Tree" }, { "W", "Wall" }, { "V", "Thorns" },
    { "~", "Water" }, { "=", "Bridge" }, { "a", "Slime" }, { "s", "Spitter" }, { "K", "King slime" },
    { "C", "Chest" }, { "f", "Campfire" }, { "H", "Hut" },
    -- not letters in the file: these set where the hero starts and which row the way out is on
    { "@", "Start" }, { "X", "Exit" },
}

local MAP, TOP, LAYOUT

-- Reads the map file again, so the editor's Save shows in the next run without a restart
function StartLevel.reload()
    MAP = StartLevel.read(MAP_FILE)
    LAYOUT = MAP.rows
    TOP = math.floor((38 - #LAYOUT) / 2)    -- the world is 38 rows tall; the layout sits in the middle
    -- the row of the way out, as generate.lua counts gates
    StartLevel.GATE = TOP + (MAP.exit or MAP.gate)
end
StartLevel.reload()

local KIND = { ["."] = "ground", W = "wall", V = "vine", T = "tree", ["~"] = "water", ["="] = "bridge",
               a = "ground", s = "ground", K = "ground", C = "ground", f = "ground", H = "ground" }
local SLIMES = { a = "grunt", s = "shooter", K = "tank" }

-- What each chest holds, in reading order down the layout (the mossy nook, the ruins' nook,
-- the hollow's, then the island's): { material, least, most, chance }
StartLevel.CHESTS = {
    { { "slime", 3, 5, 1 }, { "gel_bead", 1, 2, 1 }, { "bat_wing", 1, 2, 0.5 } },
    { { "slime", 4, 6, 1 }, { "gel_bead", 2, 3, 1 }, { "slime_core", 1, 1, 0.4 } },
    { { "slime", 6, 9, 1 }, { "gel_bead", 3, 4, 1 }, { "slime_core", 1, 2, 1 } },
    { { "slime", 4, 6, 1 }, { "gel_bead", 2, 3, 1 }, { "slime_core", 1, 1, 0.6 } },
}

-- A chest the editor added past the four above holds this
StartLevel.CHEST_DEFAULT = { { "slime", 3, 5, 1 }, { "gel_bead", 1, 3, 1 } }

-- The level as an area of the land, in the shape generate.lua builds its own
function StartLevel.area()
    local a = { w = #LAYOUT[1], shape = "trail", kind = {}, high = {}, trees = {}, spawns = {}, chests = {}, fires = {}, huts = {} }
    for row = 1, #LAYOUT do
        local r = TOP + row - 1
        for c = 0, a.w - 1 do
            local letter = LAYOUT[row]:sub(c + 1, c + 1)
            local kind = KIND[letter]
            if kind then a.kind[r * a.w + c] = kind end
            if letter == "T" then a.trees[#a.trees + 1] = { c, r } end
            -- the middles of these, in cells
            if SLIMES[letter] then a.spawns[#a.spawns + 1] = { c + 0.5, r + 0.5, SLIMES[letter] } end
            if letter == "C" then a.chests[#a.chests + 1] = { c + 0.5, r + 0.5, #a.chests + 1 } end
            -- a hut stands with the middle of its foot at the bottom of this cell
            if letter == "H" then a.huts[#a.huts + 1] = { c + 0.5, r + 1 } end
            if letter == "f" then a.fires[#a.fires + 1] = { c + 0.5, r + 0.5 } end
        end
    end
    a.gates = { TOP + MAP.gate, StartLevel.GATE }
    local sc, sr = (MAP.start or ""):match("(%d+),(%d+)")
    if sc then a.start = { tonumber(sc), TOP + tonumber(sr) } end
    -- the worn path the ground is painted with, along the trail
    a.path = {}
    for c, r in MAP.path:gmatch("(%d+),(%d+)") do
        a.path[#a.path + 1] = { tonumber(c), TOP + tonumber(r) }
    end
    return a
end

return StartLevel
