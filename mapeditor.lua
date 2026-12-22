-- The map editor: a dev tool (open it from the Dev tools menu with E) for the hand-laid maps
-- in maps/*.txt. Paint the letters, save, and play the map to see it with the real art.
-- It only edits the text files; startlevel.lua is what reads them for the game.
--
-- Press H in the editor for the controls.

local StartLevel = require 'startlevel'

local Editor = {}

local BAR_TOP, BAR_BOTTOM = 34, 52
local MIN_CELL, MAX_CELL = 5, 32

local COLORS = {
    F = { 0.10, 0.25, 0.12 }, ["."] = { 0.55, 0.47, 0.30 }, T = { 0.06, 0.40, 0.14 },
    W = { 0.45, 0.45, 0.50 }, V = { 0.50, 0.15, 0.35 }, ["~"] = { 0.12, 0.35, 0.65 },
    ["="] = { 0.55, 0.38, 0.18 }, a = { 0.55, 0.55, 0.30 }, s = { 0.55, 0.55, 0.30 },
    K = { 0.55, 0.55, 0.30 }, C = { 0.55, 0.47, 0.30 }, f = { 0.55, 0.47, 0.30 }, H = { 0.55, 0.47, 0.30 },
}
-- what stands on the ground: drawn over it as a coloured mark
local MARKS = {
    a = { 0.35, 0.95, 0.40 }, s = { 0.95, 0.55, 0.85 }, K = { 0.95, 0.35, 0.30 },
    C = { 1.00, 0.85, 0.25 }, f = { 1.00, 0.55, 0.15 }, H = { 0.75, 0.42, 0.22 },
    ["@"] = { 0.3, 1, 1 }, X = { 1, 0.6, 0.2 },
}

local doc, name, grid, width, height
local files, fileIndex = {}, 1
local cell, camX, camY = 14, 0, 0
local letter = "."
local undo = {}
local dirty, leaving = false, false
local message, messageTime = "", 0
local painting, panning, boxStart, lastCell, hoverCell
local showHelp = true
local sel, selStart, clip      -- a selected box { c0, r0, c1, r1 }, where it began, what was copied
local EDGES = { "left", "right", "top", "bottom" }
local PANEL = { x = 10, y = BAR_TOP + 8, w = 150, h = 118 }     -- the edge buttons

local function say(text) message, messageTime = text, love.timer.getTime() end

local function listFiles()
    files = {}
    for _, item in ipairs(love.filesystem.getDirectoryItems("maps")) do
        local base = item:match("^(.+)%.txt$")
        if base then files[#files + 1] = base end
    end
    table.sort(files)
end

local function loadMap(which)
    name = which
    doc = StartLevel.read(name)
    grid, height = {}, #doc.rows
    width = 0
    for r, row in ipairs(doc.rows) do
        grid[r] = {}
        for c = 1, #row do grid[r][c] = row:sub(c, c) end
        width = math.max(width, #row)
    end
    for r = 1, height do
        for c = #grid[r] + 1, width do grid[r][c] = "F" end
    end
    undo, dirty, leaving = {}, false, false
    camX, camY = 0, 0
end

local function save()
    doc.rows = {}
    for r = 1, height do doc.rows[r] = table.concat(grid[r]) end
    StartLevel.write(name, doc)
    dirty, leaving = false, false
    say("Saved maps/" .. name .. ".txt")
end

local function snapshot()
    local copy = {}
    for r = 1, height do copy[r] = { unpack(grid[r]) } end
    undo[#undo + 1] = { grid = copy, width = width, height = height, path = doc.path,
                        gate = doc.gate, exit = doc.exit, start = doc.start }
    if #undo > 60 then table.remove(undo, 1) end
end

local function restore()
    local step = table.remove(undo)
    if not step then say("Nothing to undo"); return end
    grid, width, height = step.grid, step.width, step.height
    doc.path, doc.gate, doc.exit, doc.start = step.path, step.gate, step.exit, step.start
    dirty = true
end

local function mapArea()
    return 0, BAR_TOP, love.graphics.getWidth(), love.graphics.getHeight() - BAR_TOP - BAR_BOTTOM
end

local function cellAt(x, y)
    local c = math.floor((x - camX) / cell) + 1
    local r = math.floor((y - BAR_TOP - camY) / cell) + 1
    if c >= 1 and c <= width and r >= 1 and r <= height then return c, r end
end

local function put(c, r)
    if letter == "@" then doc.start = (c - 1) .. "," .. (r - 1); dirty, leaving = true, false; return end
    if letter == "X" then doc.exit = r - 1; dirty, leaving = true, false; return end
    if grid[r][c] ~= letter then grid[r][c] = letter; dirty, leaving = true, false end
end

-- every cell on the way from one to the next, so a fast drag leaves no gaps
local function line(c0, r0, c1, r1)
    local steps = math.max(math.abs(c1 - c0), math.abs(r1 - r0), 1)
    for i = 0, steps do
        local c = math.floor(c0 + (c1 - c0) * i / steps + 0.5)
        local r = math.floor(r0 + (r1 - r0) * i / steps + 0.5)
        if grid[r] and grid[r][c] then put(c, r) end
    end
end

-- Show the whole map
local function fit()
    local _, _, aw, ah = mapArea()
    cell = math.max(MIN_CELL, math.min(MAX_CELL, math.floor(math.min((aw - 20) / width, (ah - 20) / height))))
    camX, camY = (aw - width * cell) / 2, (ah - height * cell) / 2
end

-- Keeps some of the map in view, so it can't be scrolled away
local function clampCamera()
    local _, _, aw, ah = mapArea()
    camX = math.max(60 - width * cell, math.min(aw - 60, camX))
    camY = math.max(60 - height * cell, math.min(ah - 60, camY))
end

-- move the path, the start and the gate rows with the cells when a column or row is added at
-- the left or top (by +1) or taken from there (by -1)
local function shiftMarks(dc, dr)
    doc.path = doc.path:gsub("(%d+),(%d+)", function(c, r)
        return math.max(0, tonumber(c) + dc) .. "," .. math.max(0, tonumber(r) + dr)
    end)
    if doc.start then
        local c, r = doc.start:match("(%d+),(%d+)")
        doc.start = math.max(0, tonumber(c) + dc) .. "," .. math.max(0, tonumber(r) + dr)
    end
    doc.gate = math.max(0, doc.gate + dr)
    doc.exit = doc.exit and math.max(0, doc.exit + dr)
end

local MAX_ROWS, MIN_SIZE = 38, 8

-- Adds (more = true) or takes away one column or row at an edge: "left", "right", "top", "bottom"
local function resize(side, more)
    if side == "left" or side == "right" then
        if not more and width <= MIN_SIZE then say("That is as narrow as it goes"); return end
        snapshot()
        for r = 1, height do
            if side == "left" then
                if more then table.insert(grid[r], 1, "F") else table.remove(grid[r], 1) end
            else
                if more then grid[r][width + 1] = "F" else grid[r][width] = nil end
            end
        end
        width = width + (more and 1 or -1)
        if side == "left" then shiftMarks(more and 1 or -1, 0) end
    else
        if more and height >= MAX_ROWS then say("The world is " .. MAX_ROWS .. " rows tall, so no more"); return end
        if not more and height <= MIN_SIZE then say("That is as short as it goes"); return end
        snapshot()
        if more then
            local row = {}
            for c = 1, width do row[c] = "F" end
            table.insert(grid, side == "top" and 1 or height + 1, row)
        else
            table.remove(grid, side == "top" and 1 or height)
        end
        height = height + (more and 1 or -1)
        if side == "top" then shiftMarks(0, more and 1 or -1) end
    end
    dirty, leaving = true, false
end

function Editor.open()
    listFiles()
    if #files == 0 then files = { "trail" } end
    if not doc then loadMap(files[fileIndex]) end
    showHelp = true
    fit()
end

local function newMap()
    local n = 1
    while love.filesystem.getInfo("maps/new" .. n .. ".txt") do n = n + 1 end
    local rows = {}
    for r = 1, 26 do
        local row = {}
        for c = 1, 64 do row[c] = "F" end
        if r >= 10 and r <= 16 then for c = 1, 64 do row[c] = "." end end
        rows[r] = table.concat(row)
    end
    local fresh = { top = 6, gate = 13, path = "0,13 63,13", rows = rows,
                    notes = { "# A new map. Edit it in the map editor (Dev tools, press E)." } }
    StartLevel.write("new" .. n, fresh)
    listFiles()
    for i, f in ipairs(files) do if f == "new" .. n then fileIndex = i end end
    loadMap("new" .. n)
    fit()
    say("Made maps/new" .. n .. ".txt")
end

-- Returns "back" or "play" when main.lua should act
function Editor.keypressed(key)
    local ctrl = love.keyboard.isDown("lctrl", "rctrl", "lgui", "rgui")
    local shift = love.keyboard.isDown("lshift", "rshift")
    if ctrl then
        if key == "s" then save()
        elseif key == "z" then restore()
        elseif key == "p" then save(); return "play"
        elseif key == "n" then newMap()
        elseif key == "=" or key == "+" then Editor.zoom(1.25)
        elseif key == "-" then Editor.zoom(0.8)
        elseif key == "right" or key == "left" or key == "up" or key == "down" then
            -- Ctrl+arrow adds a column or row at that edge; with Shift it takes one away
            resize(key == "right" and "right" or key == "left" and "left" or key == "up" and "top" or "bottom", not shift)
        end
        return
    end
    if key == "escape" then
        if sel then sel = nil; return end
        if dirty and not leaving then
            leaving = true
            say("Unsaved changes. Escape again to leave, Ctrl+S to save")
            return
        end
        return "back"
    elseif key == "tab" then
        if dirty then say("Save first (Ctrl+S)"); return end
        fileIndex = fileIndex % #files + 1
        loadMap(files[fileIndex])
        fit()
    elseif key == "h" or key == "f1" then showHelp = not showHelp
    elseif key == "home" then fit()
    elseif key == "=" or key == "+" then Editor.zoom(1.25)
    elseif key == "-" then Editor.zoom(0.8)
    elseif key == "[" or key == "]" then
        local at = 1
        for i, pair in ipairs(StartLevel.LETTERS) do if pair[1] == letter then at = i end end
        letter = StartLevel.LETTERS[(at - 1 + (key == "]" and 1 or -1)) % #StartLevel.LETTERS + 1][1]
    elseif key:match("^%d$") then
        local pair = StartLevel.LETTERS[key == "0" and 10 or tonumber(key)]
        if pair then letter = pair[1] end
    elseif key == "c" or key == "x" then
        if not sel then say("Alt + drag first to select a box"); return end
        clip = { w = sel[3] - sel[1] + 1, h = sel[4] - sel[2] + 1, cells = {} }
        if key == "x" then snapshot() end
        for r = sel[2], sel[4] do
            clip.cells[r - sel[2] + 1] = {}
            for c = sel[1], sel[3] do
                clip.cells[r - sel[2] + 1][c - sel[1] + 1] = grid[r][c]
                if key == "x" then grid[r][c] = "F" end
            end
        end
        if key == "x" then dirty, leaving = true, false end
        say((key == "x" and "Cut " or "Copied ") .. clip.w .. " x " .. clip.h)
    elseif key == "v" then
        if not clip then say("Nothing copied yet"); return end
        if not hoverCell then say("Point at where the top left goes"); return end
        snapshot()
        for r = 1, clip.h do
            for c = 1, clip.w do
                local gr, gc = hoverCell[2] + r - 1, hoverCell[1] + c - 1
                if grid[gr] and grid[gr][gc] then grid[gr][gc] = clip.cells[r][c] end
            end
        end
        dirty, leaving = true, false
    elseif key == "delete" or key == "backspace" then
        if sel then
            snapshot()
            for r = sel[2], sel[4] do for c = sel[1], sel[3] do grid[r][c] = "F" end end
            dirty, leaving = true, false
        end
    else
        -- W A S D and the arrows move the view; with Shift they add a row or column at that
        -- edge, with Alt they take one away
        local side = (key == "left" or key == "a") and "left" or (key == "right" or key == "d") and "right"
            or (key == "up" or key == "w") and "top" or (key == "down" or key == "s") and "bottom"
        if side then
            if shift then resize(side, true)
            elseif love.keyboard.isDown("lalt", "ralt") then resize(side, false)
            else
                local step = 80
                if side == "left" then camX = camX + step elseif side == "right" then camX = camX - step
                elseif side == "top" then camY = camY + step else camY = camY - step end
                clampCamera()
            end
        end
    end
end

local function paletteAt(x, y)
    local h = love.graphics.getHeight()
    if y < h - BAR_BOTTOM + 6 or y > h - 6 then return end
    local i = math.floor((x - 10) / 74) + 1
    local pair = StartLevel.LETTERS[i]
    return pair and pair[1]
end

-- the edge buttons: one + and one - for each side
local function panelButton(x, y)
    if x < PANEL.x or x > PANEL.x + PANEL.w or y < PANEL.y or y > PANEL.y + PANEL.h then return end
    local row = math.floor((y - PANEL.y - 24) / 22) + 1
    if row < 1 or row > 4 then return true end
    local col = math.floor((x - PANEL.x - 78) / 32)
    if col == 0 or col == 1 then return EDGES[row], col == 0 end
    return true
end

function Editor.mousepressed(x, y, button)
    local chosen = paletteAt(x, y)
    if chosen then letter = chosen; return end
    local edge, more = panelButton(x, y)
    if edge then
        if edge ~= true then resize(edge, more) end
        return
    end
    local c, r = cellAt(x, y)
    if button == 1 and c then
        if love.keyboard.isDown("lalt", "ralt") then
            selStart, sel = { c, r }, { c, r, c, r }
            return
        end
        snapshot()
        if love.keyboard.isDown("lshift", "rshift") then
            boxStart = { c, r }
        else
            painting, lastCell = true, { c, r }
            put(c, r)
        end
    elseif button == 2 and c then
        letter = grid[r][c]
    elseif button == 3 then
        panning = true
    end
end

function Editor.mousemoved(x, y, dx, dy)
    hoverCell = nil
    local c, r = cellAt(x, y)
    if c then hoverCell = { c, r } end
    if panning then camX, camY = camX + dx, camY + dy; clampCamera() end
    if selStart and c then
        sel = { math.min(selStart[1], c), math.min(selStart[2], r), math.max(selStart[1], c), math.max(selStart[2], r) }
    end
    if painting and c then
        line(lastCell[1], lastCell[2], c, r)
        lastCell = { c, r }
    end
end

function Editor.mousereleased(x, y, button)
    if button == 3 then panning = false end
    if button == 1 then
        selStart = nil
        if boxStart then
            local c, r = cellAt(x, y)
            if c then
                for rr = math.min(r, boxStart[2]), math.max(r, boxStart[2]) do
                    for cc = math.min(c, boxStart[1]), math.max(c, boxStart[1]) do put(cc, rr) end
                end
            end
            boxStart = nil
        end
        painting = false
    end
end

-- zoom about the middle of the view (or the cursor, for the wheel)
function Editor.zoom(factor, x, y)
    local _, _, aw, ah = mapArea()
    x, y = x or aw / 2, y or ah / 2
    local before = cell
    cell = math.max(MIN_CELL, math.min(MAX_CELL, math.floor(cell * factor + (factor > 1 and 0.99 or -0.01))))
    local scale = cell / before
    camX = x - (x - camX) * scale
    camY = y - (y - camY) * scale
    clampCamera()
end

-- the wheel or a two-finger swipe scrolls; with Ctrl (or a pinch) it zooms
function Editor.wheelmoved(dx, dy)
    if love.keyboard.isDown("lctrl", "rctrl", "lgui", "rgui") then
        if dy ~= 0 then
            local x, y = love.mouse.getPosition()
            Editor.zoom(dy > 0 and 1.15 or 0.87, x, y - BAR_TOP)
        end
    else
        camX, camY = camX + dx * 24, camY + dy * 24
        clampCamera()
    end
end

function Editor.draw(font)
    local w, h = love.graphics.getDimensions()
    love.graphics.setFont(font)
    love.graphics.setColor(0.07, 0.08, 0.10, 1)
    love.graphics.rectangle("fill", 0, 0, w, h)

    local ax, ay, aw, ah = mapArea()
    love.graphics.setScissor(ax, ay, aw, ah)
    local first = math.max(1, math.floor(-camX / cell) + 1)
    local last = math.min(width, math.ceil((aw - camX) / cell))
    for r = 1, height do
        local y = ay + camY + (r - 1) * cell
        if y + cell >= ay and y <= ay + ah then
            for c = first, last do
                local ch = grid[r][c]
                local x = camX + (c - 1) * cell
                local col = COLORS[ch] or COLORS.F
                love.graphics.setColor(col[1], col[2], col[3], 1)
                love.graphics.rectangle("fill", x, y, cell, cell)
                local mark = MARKS[ch]
                if mark then
                    love.graphics.setColor(mark[1], mark[2], mark[3], 1)
                    love.graphics.circle("fill", x + cell / 2, y + cell / 2, cell * 0.38)
                elseif ch == "T" then
                    love.graphics.setColor(0.03, 0.22, 0.08, 1)
                    love.graphics.circle("fill", x + cell / 2, y + cell / 2, cell * 0.4)
                elseif ch == "V" then
                    love.graphics.setColor(0.85, 0.35, 0.65, 1)
                    love.graphics.line(x + 2, y + 2, x + cell - 2, y + cell - 2)
                    love.graphics.line(x + cell - 2, y + 2, x + 2, y + cell - 2)
                end
            end
        end
    end
    if cell >= 10 then
        love.graphics.setColor(0, 0, 0, 0.18)
        for c = first, last + 1 do love.graphics.line(camX + (c - 1) * cell, ay, camX + (c - 1) * cell, ay + ah) end
        for r = 1, height + 1 do love.graphics.line(0, ay + camY + (r - 1) * cell, w, ay + camY + (r - 1) * cell) end
    end
    -- the worn path, and where the hero starts: the left edge on the gate row
    love.graphics.setColor(1, 0.9, 0.5, 0.7)
    local pts = {}
    for pc, pr in doc.path:gmatch("(%d+),(%d+)") do
        pts[#pts + 1] = camX + (tonumber(pc) + 0.5) * cell
        pts[#pts + 1] = ay + camY + (tonumber(pr) + 0.5) * cell
    end
    if #pts >= 4 then love.graphics.line(pts) end
    -- where the hero starts (cyan) and the row of the way out (orange)
    local sc, sr = 0, doc.gate
    if doc.start then sc, sr = doc.start:match("(%d+),(%d+)"); sc, sr = tonumber(sc), tonumber(sr) end
    love.graphics.setColor(0.3, 1, 1, 1)
    love.graphics.rectangle("line", camX + sc * cell - 1, ay + camY + sr * cell - 1, cell + 2, cell + 2)
    love.graphics.print("start", camX + (sc + 1) * cell + 4, ay + camY + sr * cell)
    local er = doc.exit or doc.gate
    love.graphics.setColor(1, 0.6, 0.2, 1)
    love.graphics.rectangle("line", camX + (width - 1) * cell - 1, ay + camY + er * cell - 1, cell + 2, cell + 2)
    love.graphics.print("exit", camX + (width - 1) * cell - 30, ay + camY + er * cell)
    love.graphics.setColor(1, 1, 1, 0.6)
    love.graphics.rectangle("line", camX, ay + camY, width * cell, height * cell)
    if sel then
        love.graphics.setColor(0.4, 0.8, 1, 0.25)
        love.graphics.rectangle("fill", camX + (sel[1] - 1) * cell, ay + camY + (sel[2] - 1) * cell,
            (sel[3] - sel[1] + 1) * cell, (sel[4] - sel[2] + 1) * cell)
        love.graphics.setColor(0.4, 0.8, 1, 1)
        love.graphics.rectangle("line", camX + (sel[1] - 1) * cell, ay + camY + (sel[2] - 1) * cell,
            (sel[3] - sel[1] + 1) * cell, (sel[4] - sel[2] + 1) * cell)
    end
    if boxStart and hoverCell then
        love.graphics.setColor(1, 1, 1, 0.9)
        local c0, c1 = math.min(boxStart[1], hoverCell[1]), math.max(boxStart[1], hoverCell[1])
        local r0, r1 = math.min(boxStart[2], hoverCell[2]), math.max(boxStart[2], hoverCell[2])
        love.graphics.rectangle("line", camX + (c0 - 1) * cell, ay + camY + (r0 - 1) * cell,
            (c1 - c0 + 1) * cell, (r1 - r0 + 1) * cell)
    elseif hoverCell then
        love.graphics.setColor(1, 1, 1, 0.9)
        love.graphics.rectangle("line", camX + (hoverCell[1] - 1) * cell, ay + camY + (hoverCell[2] - 1) * cell, cell, cell)
    end
    love.graphics.setScissor()

    -- the top bar
    love.graphics.setColor(0.13, 0.15, 0.2, 1)
    love.graphics.rectangle("fill", 0, 0, w, BAR_TOP)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print("MAP EDITOR  maps/" .. name .. ".txt" .. (dirty and "  *unsaved*" or "") ..
        "   " .. width .. " x " .. height .. (hoverCell and ("   cell " .. (hoverCell[1] - 1) .. "," .. (hoverCell[2] - 1)) or ""), 10, 6)
    love.graphics.setColor(1, 1, 1, 0.6)
    love.graphics.printf("H: " .. (showHelp and "hide" or "show") .. " controls", 0, 6, w - 10, "right")

    -- the edge buttons
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.rectangle("fill", PANEL.x, PANEL.y, PANEL.w, PANEL.h, 6, 6)
    love.graphics.setColor(1, 0.85, 0.3, 1)
    love.graphics.print("Map size", PANEL.x + 8, PANEL.y + 4)
    love.graphics.setColor(1, 1, 1, 0.5)
    love.graphics.print(width .. " x " .. height, PANEL.x + 80, PANEL.y + 4)
    for i, side in ipairs(EDGES) do
        local y = PANEL.y + 24 + (i - 1) * 22
        love.graphics.setColor(1, 1, 1, 0.9)
        love.graphics.print(side, PANEL.x + 8, y + 2)
        for j, sign in ipairs({ "+", "-" }) do
            local bx = PANEL.x + 78 + (j - 1) * 32
            love.graphics.setColor(0.25, 0.3, 0.45, 1)
            love.graphics.rectangle("fill", bx, y, 28, 20, 4, 4)
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.printf(sign, bx, y + 2, 28, "center")
        end
    end

    if showHelp then
        local lines = {
            "CONTROLS",
            "Drag: paint the chosen letter",
            "Shift + drag: fill a box",
            "Right click: pick what is there",
            "Click Start or Exit, then a cell,",
            "  to place the hero or the way out",
            "W A S D / arrows / scroll: move the view",
            "Shift + W A S D (or arrow): add a row or",
            "  column at that edge; Alt: take one away",
            "  (or use the Map size buttons)",
            "Alt + drag: select a box. C copy, X cut,",
            "  V paste at the cursor, Delete clear",
            "Ctrl + scroll, + and -: zoom   Home: fit",
            "1-9, 0, [ and ]: pick a letter",
            "Ctrl + Z: undo     Ctrl + S: save",
            "Ctrl + P: save and play the map",
            "Tab: next map      Ctrl + N: new map",
            "Escape: leave      H: hide this",
            "",
            "F is blocked forest, so any shape you",
            "leave open is the map: wind it up, down,",
            "or around. At most 38 rows tall.",
        }
        local pw, ph = 330, #lines * 18 + 16
        love.graphics.setColor(0, 0, 0, 0.82)
        love.graphics.rectangle("fill", w - pw - 10, BAR_TOP + 8, pw, ph, 6, 6)
        for i, text in ipairs(lines) do
            love.graphics.setColor(1, i == 1 and 0.85 or 1, i == 1 and 0.3 or 1, i == 1 and 1 or 0.9)
            love.graphics.print(text, w - pw, BAR_TOP + 14 + (i - 1) * 18)
        end
    end

    -- the palette
    love.graphics.setColor(0.13, 0.15, 0.2, 1)
    love.graphics.rectangle("fill", 0, h - BAR_BOTTOM, w, BAR_BOTTOM)
    for i, pair in ipairs(StartLevel.LETTERS) do
        local x = 10 + (i - 1) * 74
        local col = COLORS[pair[1]] or COLORS.F
        love.graphics.setColor(col[1], col[2], col[3], 1)
        love.graphics.rectangle("fill", x, h - BAR_BOTTOM + 8, 26, 26)
        local mark = MARKS[pair[1]]
        if mark then
            love.graphics.setColor(mark[1], mark[2], mark[3], 1)
            love.graphics.circle("fill", x + 13, h - BAR_BOTTOM + 21, 9)
        end
        love.graphics.setColor(1, 1, 1, pair[1] == letter and 1 or 0.5)
        love.graphics.rectangle("line", x - 2, h - BAR_BOTTOM + 6, 30, 30)
        love.graphics.print((i < 10 and i or i == 10 and 0 or "") .. " " .. pair[2], x + 32, h - BAR_BOTTOM + 10, 0, 0.7, 0.7)
    end
    if love.timer.getTime() - messageTime < 4 then
        love.graphics.setColor(1, 0.85, 0.3, 1)
        love.graphics.print(message, 10, h - BAR_BOTTOM - 22)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Editor
