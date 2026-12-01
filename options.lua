-- The player's settings: music and sound effect volume, mute, and screen shake. They are
-- kept in LÖVE's save folder, and the options panel (in the start menu and on the pause
-- screen) changes them. music.lua listens for changes to set the volumes.
--
-- This module requires nothing, so any module can read it.

local Options = {}

-- In LÖVE's save folder: music volume, 0/1 for muted, sound effects volume, 0/1 for shake.
-- An older file holds only the first two, and the rest keep their defaults.
local FILE = "music_settings"
local STEP = 10

Options.music = 50          -- whole percent
Options.sfx = 50
Options.muted = false
Options.shake = true

local listeners = {}
local selected = 1
local rows = {}             -- where each row's control was last drawn, for the mouse
local dragging = nil        -- the slider being dragged

local ITEMS = {
    { id = "music", label = "Music volume", kind = "slider" },
    { id = "sfx", label = "Sound effects volume", kind = "slider" },
    { id = "shake", label = "Screen shake", kind = "toggle" },
}

-- `fn()` runs after every change
function Options.onChange(fn)
    table.insert(listeners, fn)
end

function Options.load()
    local text = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE)
    local music, muted, sfx, shake = tostring(text or ""):match("^(%d+) ([01]) ?(%d*) ?([01]?)")
    if music then
        Options.music = math.min(100, tonumber(music))
        Options.muted = muted == "1"
        Options.sfx = sfx ~= "" and math.min(100, tonumber(sfx)) or Options.music
        if shake ~= "" then Options.shake = shake == "1" end
    end
end

-- Writes the settings (if that fails, they just aren't remembered) and tells the listeners
function Options.save()
    love.filesystem.write(FILE, Options.music .. " " .. (Options.muted and 1 or 0) .. " "
        .. Options.sfx .. " " .. (Options.shake and 1 or 0))
    for _, fn in ipairs(listeners) do fn() end
end

function Options.set(id, value)
    if Options[id] == value then return end
    Options[id] = value
    Options.save()
end

--
-- The panel
--

local function adjust(item, step)
    if item.kind == "slider" then
        Options.set(item.id, math.max(0, math.min(100, Options[item.id] + step * STEP)))
        if Options.muted and step > 0 then Options.set("muted", false) end
    else
        Options.set(item.id, not Options[item.id])
    end
end

function Options.reset()
    selected, dragging = 1, nil
end

-- W / S or Up / Down pick a row; A / D or Left / Right change it; Enter or Space flips a
-- switch. True if the key was used.
function Options.keypressed(key)
    if key == "w" or key == "up" then
        selected = (selected - 2) % #ITEMS + 1
    elseif key == "s" or key == "down" then
        selected = selected % #ITEMS + 1
    elseif key == "a" or key == "left" then
        adjust(ITEMS[selected], -1)
    elseif key == "d" or key == "right" then
        adjust(ITEMS[selected], 1)
    elseif (key == "return" or key == "kpenter" or key == "space") and ITEMS[selected].kind == "toggle" then
        adjust(ITEMS[selected], 1)
    else
        return false
    end
    return true
end

local function slideTo(row, x)
    local share = (x - row.barX) / row.barW
    Options.set(row.item.id, math.floor(math.max(0, math.min(1, share)) * 100 / 5 + 0.5) * 5)
    if Options.muted then Options.set("muted", false) end
end

-- A click: sets a slider where it lands, flips a switch. True if it hit the panel.
function Options.mousepressed(x, y)
    for i, row in ipairs(rows) do
        if y >= row.y and y <= row.y + row.h and x >= row.x and x <= row.x + row.w then
            selected = i
            if row.item.kind == "slider" and x >= row.barX - 8 and x <= row.barX + row.barW + 8 then
                dragging = row
                slideTo(row, x)
            elseif row.item.kind == "toggle" and x >= row.barX then
                adjust(row.item, 1)
            end
            return true
        end
    end
    return false
end

-- Follows a slider being dragged, and highlights the row under the mouse
function Options.mousemoved(x, y)
    if dragging then
        if love.mouse.isDown(1) then slideTo(dragging, x) else dragging = nil end
        return
    end
    for i, row in ipairs(rows) do
        if y >= row.y and y <= row.y + row.h and x >= row.x and x <= row.x + row.w then selected = i end
    end
end

-- Draws the panel's rows from (x, y), `w` wide. Returns the height used.
function Options.draw(x, y, w, font)
    love.graphics.setFont(font)
    rows = {}
    local rowH = math.max(34, font:getHeight() + 14)
    local labelW = math.floor(w * 0.45)
    for i, item in ipairs(ITEMS) do
        local ry = y + (i - 1) * (rowH + 8)
        local chosen = i == selected
        love.graphics.setColor(chosen and 0.32 or 0.08, chosen and 0.25 or 0.08, chosen and 0.08 or 0.12, 0.9)
        love.graphics.rectangle("fill", x, ry, w, rowH, 8, 8)
        if chosen then love.graphics.setColor(1, 0.82, 0.25, 1) else love.graphics.setColor(0.55, 0.55, 0.65, 1) end
        love.graphics.setLineWidth(chosen and 2 or 1)
        love.graphics.rectangle("line", x, ry, w, rowH, 8, 8)
        love.graphics.setLineWidth(1)

        love.graphics.setColor(1, 1, 1, 1)
        local textY = ry + (rowH - font:getHeight()) / 2
        love.graphics.print(item.label, x + 14, textY)

        local barX, barW = x + labelW, w - labelW - 70
        if item.kind == "slider" then
            local value = Options[item.id]
            local barY, barH = ry + rowH / 2 - 4, 8
            love.graphics.setColor(0, 0, 0, 0.6)
            love.graphics.rectangle("fill", barX, barY, barW, barH, 4, 4)
            love.graphics.setColor(Options.muted and 0.5 or 1, Options.muted and 0.5 or 0.82, 0.25, 1)
            love.graphics.rectangle("fill", barX, barY, barW * value / 100, barH, 4, 4)
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.circle("fill", barX + barW * value / 100, barY + barH / 2, 8)
            local text = Options.muted and "Muted" or value .. "%"
            love.graphics.printf(text, barX + barW + 6, textY, 64, "center")
        else
            local on = Options[item.id]
            local bw = 80
            love.graphics.setColor(on and 0.25 or 0.35, on and 0.6 or 0.2, on and 0.3 or 0.2, 1)
            love.graphics.rectangle("fill", barX, ry + 5, bw, rowH - 10, 6, 6)
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.printf(on and "On" or "Off", barX, textY, bw, "center")
        end
        rows[i] = { x = x, y = ry, w = w, h = rowH, barX = barX, barW = barW, item = item }
    end
    love.graphics.setColor(1, 1, 1, 1)
    return #ITEMS * (rowH + 8)
end

return Options
