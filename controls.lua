-- What the player is doing, one record for each step of a fight. The fight reads only
-- this, never the keyboard or mouse, so a run can be recorded and played back (and
-- later sent to another computer).
--
-- A frame is { up, down, left, right, dash, fire, slot1 .. slot5, shift, aimX, aimY, events }:
-- the keys and left button held, which skill slots are held down, where the cursor is,
-- and what was pressed since the last step.
-- An event is { name, number }, the number being a skill slot or mouse button.

local World = require 'world'

local Controls = {}

-- new names go at the end, so older recordings still read
local HELD = { "up", "down", "left", "right", "dash", "fire", "slot1", "slot2", "slot3", "slot4", "slot5", "shift", "fire2" }

local function idle()
    return { aimX = 400, aimY = 300, events = {} }
end

local frame = idle()
local queue = {}        -- pressed since the last step

-- Something pressed, to be acted on in the next step
function Controls.press(name, number)
    table.insert(queue, { name, number })
end

-- The next step's frame, from the keyboard and mouse. `slotHeld(n)` says whether
-- whatever casts skill slot n is down.
function Controls.sample(slotHeld)
    local down = love.keyboard.isDown
    local x, y = love.mouse.getPosition()
    local left, top = World.camera()        -- the aim is a point on the map, not the screen
    x, y = x + left, y + top
    local sampled = {
        up = down("w", "up"), down = down("s", "down"),
        left = down("a", "left"), right = down("d", "right"),
        dash = down("space"), fire = love.mouse.isDown(1), fire2 = love.mouse.isDown(2),
        shift = down("lshift", "rshift"),
        aimX = math.floor(x + 0.5), aimY = math.floor(y + 0.5),
        events = queue,
    }
    for slot = 1, 5 do sampled["slot" .. slot] = slotHeld and slotHeld(slot) or false end
    queue = {}
    return sampled
end

-- Makes a frame the one the fight reads
function Controls.use(newFrame)
    frame = newFrame
end

-- Each hero has their own controls (see heroes.lua)
function Controls.export()
    return { frame }
end

function Controls.import(s)
    frame = s[1]
end

function Controls.fresh()
    return { idle() }
end

Controls.idle = idle

function Controls.down(name)
    return frame[name] and true or false
end

function Controls.aim()
    return frame.aimX, frame.aimY
end

function Controls.events()
    return frame.events
end

-- Forgets anything held or pressed, for a new run
function Controls.clear()
    frame, queue = idle(), {}
end

-- A frame as one short line of text: "held aimX aimY event:number ..."
function Controls.encode(f)
    local held = 0
    for i, name in ipairs(HELD) do
        if f[name] then held = held + 2 ^ (i - 1) end
    end
    local parts = { held, f.aimX, f.aimY }
    for _, e in ipairs(f.events) do
        table.insert(parts, e[2] and e[1] .. ":" .. e[2] or e[1])
    end
    return table.concat(parts, " ")
end

function Controls.decode(line)
    local words = {}
    for word in line:gmatch("%S+") do table.insert(words, word) end
    local held = tonumber(words[1])
    local f = { aimX = tonumber(words[2]), aimY = tonumber(words[3]), events = {} }
    for i, name in ipairs(HELD) do
        f[name] = math.floor(held / 2 ^ (i - 1)) % 2 == 1
    end
    for i = 4, #words do
        local name, number = words[i]:match("^([^:]+):?(.*)$")
        table.insert(f.events, { name, tonumber(number) })
    end
    return f
end

return Controls
