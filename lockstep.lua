-- Keeping two computers' games identical: each step runs only once both players'
-- controls for it are in. Controls are sampled a few steps ahead (the delay), which
-- gives them time to cross the network. Every second the two compare a checksum.

local C = require 'constants'
local Controls = require 'controls'

local Lockstep = {}

local CHECK_EVERY = 60          -- steps between checksums

local me, delay, send           -- which hero is ours (1 or 2), steps of delay, how to send
local step                      -- the next step to run
local mine, theirs              -- frames by step
local ours, others              -- checksums by step, waiting for the other's
local accumulator, stalled
local alone                     -- the partner has gone: their frames are idle
local mismatch                  -- the second the two games first differed

function Lockstep.start(localIndex, steps, sender)
    me, delay, send = localIndex, steps, sender
    step, accumulator, stalled, alone, mismatch = 1, 0, 0, false, nil
    mine, theirs, ours, others = {}, {}, {}, {}
    for s = 1, delay do mine[s], theirs[s] = Controls.idle(), Controls.idle() end
end

local function compare(s)
    if ours[s] and others[s] then
        if ours[s] ~= others[s] then mismatch = mismatch or s / CHECK_EVERY end
        ours[s], others[s] = nil, nil
    end
end

-- Messages from the partner: "f <step> <frame>" and "h <step> <checksum>". True if it
-- was one of ours.
function Lockstep.receive(text)
    local s, rest = text:match("^f (%d+) (.*)$")
    if s then
        if theirs then theirs[tonumber(s)] = Controls.decode(rest) end
        return true
    end
    s, rest = text:match("^h (%d+) (%x+)$")
    if s then
        if others then
            others[tonumber(s)] = rest
            compare(tonumber(s))
        end
        return true
    end
    return false
end

function Lockstep.partnerLeft()
    alone = true
end

-- Runs whatever steps are due. `run(frames)` plays one, with each hero's frame in
-- order; `sample()` reads our controls; `checksum()` fingerprints the game;
-- `halted()` says whether the game is paused.
function Lockstep.update(dt, run, sample, checksum, halted)
    if halted() then
        accumulator, stalled = 0, 0
        return
    end
    if math.abs(dt - C.SIM_STEP) < 0.002 then dt = C.SIM_STEP end
    accumulator = math.min(accumulator + dt, C.SIM_STEP * C.SIM_MAX_STEPS)
    -- a game that has fallen behind its partner's catches up a step at a time
    if theirs[step + delay + 4] then accumulator = accumulator + C.SIM_STEP end

    while accumulator >= C.SIM_STEP - 1e-9 do
        local partner = theirs[step] or (alone and Controls.idle())
        if not (mine[step] and partner) then
            stalled = stalled + dt
            accumulator = math.min(accumulator, C.SIM_STEP)
            return
        end
        stalled = 0
        run(me == 1 and { mine[step], partner } or { partner, mine[step] })
        mine[step], theirs[step] = nil, nil
        if step % CHECK_EVERY == 0 and not alone then
            ours[step] = checksum()
            send("h " .. step .. " " .. ours[step])
            compare(step)
        end
        accumulator = accumulator - C.SIM_STEP

        local later = step + delay          -- our controls now, for a step to come
        mine[later] = sample()
        send("f " .. later .. " " .. Controls.encode(mine[later]))
        step = step + 1
        if halted() then
            accumulator = 0
            return
        end
    end
end

-- The step just run, or being run
function Lockstep.step()
    return step
end

-- Seconds spent waiting for the partner's controls
function Lockstep.stalled()
    return stalled or 0
end

-- The second at which the two games first differed, or nil
function Lockstep.mismatch()
    return mismatch
end

return Lockstep
