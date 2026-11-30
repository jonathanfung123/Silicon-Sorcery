-- Records a run (its seed, character, every step's controls and every choice made
-- between rounds) and plays it back, to check that the same input gives the same game.
-- Online co-op depends on that. Start the game with --record, play, then start it
-- with --replay. A checksum every second says whether the playback still matches.
--
-- Watching a partner online is the same thing, live: the recorded lines go to
-- Replay.sink as they happen, and the watcher feeds them in with Replay.feed.

local Controls = require 'controls'

local Replay = {}

local FILE = "last_run.replay"
local CHECK_EVERY = 60          -- steps between checksums

Replay.recording = false        -- started with --record
Replay.playing = false          -- the game is following a recording
Replay.live = false             -- ...one that is still arriving
Replay.sink = nil               -- given each recorded line as it happens (see online.lua)
Replay.onCheck = nil            -- told (matched, second) at each checksum played back

local lines                     -- the run being recorded
local entries, at               -- the run being played, and where it has got to
local steps = 0
local problem                   -- why playback no longer matches, once it doesn't
local due                       -- our checksum, waiting for the recorded one
local pending = 0               -- steps fed in and not yet played

local function emit(line)
    if lines then table.insert(lines, line) end
    if Replay.sink then Replay.sink(line) end
end

-- Compares recorded checksums with ours. They can arrive a moment after the step.
local function resolve()
    while entries and entries[at] and entries[at].kind == "h" do
        if due then
            local matched = entries[at].text == due
            local second = math.floor(steps / CHECK_EVERY)
            if not matched then problem = problem or "differs at second " .. second end
            due = nil
            if Replay.onCheck then Replay.onCheck(matched, second) end
        end
        at = at + 1
    end
end

function Replay.setup(args)
    for _, a in ipairs(args or {}) do
        if a == "--record" then Replay.recording = true end
        if a == "--replay" then Replay.playing = true end
    end
end

-- A run is starting: from here on the same input must give the same game. `skins` is
-- Skins.choices(), so that it looks the same too.
function Replay.begin(seed, classId, skins, partnerClass)
    steps = 0
    if Replay.recording then lines = {} end
    if Replay.sink then Replay.sink("begin " .. seed .. " " .. classId .. " " .. skins) end
    if lines then
        lines[1], lines[2], lines[3] = "seed " .. seed, "class " .. classId, "skins " .. skins
        if partnerClass then table.insert(lines, "partner " .. partnerClass) end
    end
end

-- Ends the recording, keeping what there was
function Replay.finish()
    Replay.save()
    lines = nil
    if Replay.sink then Replay.sink("end") end
end

-- A step's controls as text: one frame for each hero
local function encode(frames)
    local parts = {}
    for i, frame in ipairs(frames) do parts[i] = Controls.encode(frame) end
    return table.concat(parts, " | ")
end

-- Call after each step with its frames; `checksum` returns a string for the game's state
function Replay.step(frames, checksum)
    steps = steps + 1
    local check = steps % CHECK_EVERY == 0
    if lines or Replay.sink then
        emit("s " .. encode(frames))
        if check then emit("h " .. checksum()) end
    elseif Replay.playing and entries and check then
        due = checksum()
        resolve()
    end
end

-- A choice made between rounds: written down while recording, and checked off while
-- playing back
function Replay.menu(kind, value)
    if lines or Replay.sink then
        emit("m " .. kind .. " " .. tostring(value))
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

local function start()
    entries, at, steps, problem, due, pending = {}, 1, 0, nil, nil, 0
end

-- One recorded line: a step ("s"), a choice ("m") or a checksum ("h")
function Replay.feed(line)
    local kind, rest = line:match("^([shm]) (.*)$")
    if not (kind and entries) then return end
    table.insert(entries, { kind = kind, text = rest })
    if kind == "s" then pending = pending + 1 end
end

-- Reads the last recorded run: its seed, class and skins, or nil if there is none
function Replay.load()
    local text = love.filesystem.getInfo(FILE) and love.filesystem.read(FILE)
    if not text then return end
    local seed = tonumber(text:match("seed (%d+)"))
    start()
    for line in text:gmatch("[^\n]+") do Replay.feed(line) end
    return seed, text:match("class (%a+)"), text:match("skins ([%d,]+)"), text:match("partner (%a+)")
end

-- Follow a run that is arriving: feed it in as it comes
function Replay.listen()
    Replay.playing, Replay.live = true, true
    start()
end

function Replay.stop()
    Replay.playing, Replay.live = false, false
    entries = nil
end

-- The next step's frames, one for each hero, or nil if there is no step here
function Replay.nextFrame()
    resolve()
    local entry = entries and entries[at]
    if entry and entry.kind == "s" then
        at, pending = at + 1, pending - 1
        local frames = {}
        for text in entry.text:gmatch("[^|]+") do table.insert(frames, Controls.decode(text)) end
        return frames
    end
end

-- The next recorded choice of this kind, left in place, or nil
function Replay.peekMenu(kind)
    resolve()
    local entry = entries and entries[at]
    if not (entry and entry.kind == "m") then return end
    local found, value = entry.text:match("^(%S+) (.*)$")
    if found == kind then return value end
end

-- Nothing more has been fed in yet
function Replay.waiting()
    resolve()
    return entries ~= nil and at > #entries
end

-- Steps fed in and not yet played
function Replay.backlog()
    return pending
end

function Replay.finished()
    return not Replay.live and Replay.waiting()
end

function Replay.problem()
    return problem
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
