-- The window: the game is laid out for 800x600, and this stretches that to whatever
-- size the window is, with black bars where the shapes differ. The rest of the game
-- goes on thinking the screen is 800x600, mouse included.

local Arenas = require 'arenas'

local Screen = {}

local WIDTH, HEIGHT = 800, 600
local START_SCALE = 1.5             -- the window opens at 1200x900 if the display has room
-- Text is rasterised this many times finer than the 800x600 layout. 3 keeps it sharp
-- when enlarged, and gives the same line widths as before, so nothing re-wraps.
local FONT_DENSITY = 3

local real                          -- the LÖVE functions replaced below

-- How the game sits in the window: its scale and top left corner
local function fit()
    local w, h = real.getDimensions()
    local scale = math.min(w / WIDTH, h / HEIGHT)
    return scale, (w - WIDTH * scale) / 2, (h - HEIGHT * scale) / 2
end

-- A point in the window, as the game sees it
function Screen.toGame(x, y)
    local scale, left, top = fit()
    return (x - left) / scale, (y - top) / scale
end

local function toggleFullscreen()
    love.window.setFullscreen(not love.window.getFullscreen(), "desktop")
    Arenas.forget()
end

-- Call first thing in love.load, so fonts are made for the display's sharpness
function Screen.setup()
    local desktopW, desktopH = love.window.getDesktopDimensions()
    -- leaves room for the title bar and dock
    local start = math.max(1, math.min(START_SCALE, desktopW * 0.95 / WIDTH, desktopH * 0.85 / HEIGHT))
    love.window.setMode(math.floor(WIDTH * start), math.floor(HEIGHT * start),
        { resizable = true, highdpi = true, minwidth = WIDTH / 2, minheight = HEIGHT / 2, vsync = 1 })

    local g, mouse = love.graphics, love.mouse
    real = {
        getDimensions = g.getDimensions, setScissor = g.setScissor, getScissor = g.getScissor,
        getPosition = mouse.getPosition,
    }

    -- fonts asked for by size alone are made fine enough to be enlarged; the built-in
    -- one is replaced for the same reason
    local newFont = g.newFont
    g.newFont = function(a, b, ...)
        if (type(a) == "number" or a == nil) and b == nil then
            return newFont(a or 12, "normal", FONT_DENSITY)
        end
        return newFont(a, b, ...)
    end
    g.setFont(g.newFont(12))

    g.getWidth = function() return WIDTH end
    g.getHeight = function() return HEIGHT end
    g.getDimensions = function() return WIDTH, HEIGHT end
    mouse.getPosition = function() return Screen.toGame(real.getPosition()) end

    -- scissors ignore the drawing transform, so they are converted here. Canvases are
    -- drawn into at their own size, so theirs are left alone.
    g.setScissor = function(x, y, w, h)
        if not x or g.getCanvas() then return real.setScissor(x, y, w, h) end
        local scale, left, top = fit()
        real.setScissor(left + x * scale, top + y * scale, w * scale, h * scale)
    end
    g.getScissor = function()
        local x, y, w, h = real.getScissor()
        if not x or g.getCanvas() then return x, y, w, h end
        local scale, left, top = fit()
        return (x - left) / scale, (y - top) / scale, w / scale, h / scale
    end

    love.resize = function() Arenas.forget() end

    -- the game's own callbacks, now given its coordinates
    local draw, pressed, moved, key = love.draw, love.mousepressed, love.mousemoved, love.keypressed
    local released = love.mousereleased

    love.draw = function()
        local scale, left, top = fit()
        g.push()
        g.translate(left, top)
        g.scale(scale)
        draw()
        g.pop()

        -- anything drawn past the edges is covered
        local w, h = real.getDimensions()
        g.setColor(0, 0, 0, 1)
        if left > 0 then
            g.rectangle("fill", 0, 0, left, h)
            g.rectangle("fill", w - left, 0, left, h)
        end
        if top > 0 then
            g.rectangle("fill", 0, 0, w, top)
            g.rectangle("fill", 0, h - top, w, top)
        end
        g.setColor(1, 1, 1, 1)
    end

    love.mousepressed = function(x, y, ...)
        x, y = Screen.toGame(x, y)
        return pressed(x, y, ...)
    end
    love.mousemoved = function(x, y, ...)
        x, y = Screen.toGame(x, y)
        return moved(x, y, ...)
    end
    love.mousereleased = function(x, y, ...)
        x, y = Screen.toGame(x, y)
        if released then return released(x, y, ...) end
    end
    love.keypressed = function(k, ...)
        -- F11 (taken by macOS unless Fn is held), or Cmd / Alt with Enter
        if k == "f11" or (k == "return" and love.keyboard.isDown("lgui", "rgui", "lalt", "ralt")) then
            return toggleFullscreen()
        end
        return key(k, ...)
    end
end

return Screen
