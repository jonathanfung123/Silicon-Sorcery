-- Records a run (its seed, character, every step's controls and every choice made
-- between rounds) and plays it back, to check that the same input gives the same game.
-- Online co-op depends on that. Start the game with --record, play, then start it
-- with --replay. A checksum every second says whether the playback still matches.

local Controls = require 'controls'

local Replay = {}

local FILE = "last_run.replay"
local CHECK_EVERY = 60          -- steps between checksums

Replay.recording = false        -- started with --record
Replay.playing = false          -- started with --replay

local lines                     -- the run being recorded
local entries, at               -- the run being played, and where it has got to
local steps = 0
local problem                   -- why playback no longer matches, once it doesn't

function Replay.setup(args)
    for _, a in ipairs(args or {}) do
        if a == "--record" then Replay.recording = true end
        if a == "--replay" then Replay.playing = true end
    end
end

-- A run is starting: from here on the same input must give the same game
function Replay.begin(seed, classId)
    steps = 0
    if not Replay.recording then return end
    lines = { "seed " .. seed, "class " .. classId }
end

-- Ends the recording, keeping what there was
function Replay.finish()
    Replay.save()
    lines = nil
end

-- Call after each step with its frame; `checksum` returns a string for the game's state
function Replay.step(frame, checksum)
    steps = steps + 1
    local check = steps % CHECK_EVERY == 0
    if lines then
        table.insert(lines, "s " .. Controls.encode(frame))
        if check then table.insert(lines, "h " .. checksum()) end
    elseif Replay.playing and entries and check then
        local expected = entries[at]
        if expected and expected.kind == "h" then
            at = at + 1
            if expected.text ~= checksum() then
                problem = problem or "differs at second " .. steps / CHECK_EVERY
            end
        end
    end
end

-- A choice made between rounds: written down while recording, and checked off while
-- playing back
function Replay.menu(kind, value)
    if lines then
        table.insert(lines, "m " .. kind .. " " .. tostring(value))
    elseif Replay.playing and entries then
        if Replay.peekMenu(kind) == tostring(value) then
            at = at + 1
        else
            Replay.mismatch("a different choice was made")
        end
    end
end

function Replay.save()
    if lines then love.filesystem.write(FILE, table.concat(lines, "\n") .. "\n") end
end

-- Reads the last recorded run: its seed and class, or nil if there is none
function Replay.load()
    local text = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE)
    if not text then return end
    local seed = tonumber(text:match("seed (%d+)"))
    local classId = text:match("class (%a+)")
    entries, at, steps, problem = {}, 1, 0, nil
    for kind, rest in text:gmatch("\n([shm]) ([^\n]*)") do
        table.insert(entries, { kind = kind, text = rest })
    end
    return seed, classId
end

local function take(kind)
    local entry = entries and entries[at]
    if entry and entry.kind == kind then
        at = at + 1
        return entry.text
    end
end

-- The next step's frame, or nil if the recording has no step here
function Replay.nextFrame()
    local text = take("s")
    return text and Controls.decode(text)
end

-- The next recorded choice of this kind, left in place, or nil
function Replay.peekMenu(kind)
    local entry = entries and entries[at]
    if not (entry and entry.kind == "m") then return end
    local found, value = entry.text:match("^(%S+) (.*)$")
    if found == kind then return value end
end

function Replay.finished()
    return entries ~= nil and at > #entries
end

-- The recording expected something else here, so the two games have parted
function Replay.mismatch(what)
    problem = problem or what
end

-- A line for the screen while playing back
function Replay.status()
    local verdict = problem and "OUT OF SYNC: " .. problem or "in sync"
    local state = Replay.finished() and "finished" or "second " .. math.floor(steps / CHECK_EVERY)
    return "Replay " .. state .. "  -  " .. verdict, problem ~= nil
end

return Replay
