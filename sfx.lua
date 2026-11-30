-- Combat sound effects, generated in code so there are no sound files.
-- Volume and mute come from music.lua.

local Sfx = {}

local RATE = 44100
local VOICES = 4        -- copies of each sound that can overlap

-- A short burst of filtered noise whose pitch sweeps, for things cutting the air.
-- `sweep` gives the filter frequency and `shape` the loudness, over progress 0 to 1.
local function whoosh(t, progress, state, noise, sweep, shape, damping)
    local f = 2 * math.sin(math.pi * sweep(progress) / RATE)
    local high = (noise:random() * 2 - 1) - state.low - damping * state.band
    state.band = state.band + f * high
    state.low = state.low + f * state.band
    return state.band * shape(progress)
end

-- A tone gliding from one pitch to another
local function glide(progress, state, from, to)
    state.phase = ((state.phase or 0) + (from + (to - from) * progress) / RATE) % 1
    return math.sin(2 * math.pi * state.phase)
end

-- gap: shortest time between two plays, so a crowd being hit doesn't turn into noise
local SOUNDS = {
    -- sword: quick, thin and rising then falling
    swing = { length = 0.18, volume = 0.5, gap = 0.08, make = function(t, p, state, noise)
        return whoosh(t, p, state, noise,
            function(x) return 900 + 3200 * math.sin(math.pi * x) end,
            function(x) return math.sin(math.pi * x) ^ 2 end, 0.35)
    end },
    -- fireball: longer, lower and breathy, with a crackle of flame
    swoosh = { length = 0.34, volume = 0.45, gap = 0.1, make = function(t, p, state, noise)
        local shape = function(x) return math.min(1, x / 0.2) * (1 - x) ^ 1.5 end
        local air = whoosh(t, p, state, noise, function(x) return 1500 - 1200 * x end, shape, 0.6)
        local crackle = noise:random() < 0.004 and (noise:random() * 2 - 1) or 0
        return air + crackle * 2 * shape(p)
    end },
    -- an enemy is hit: a dull thud with a click on the front
    hit = { length = 0.09, volume = 0.5, gap = 0.05, make = function(t, p, state, noise)
        local click = (noise:random() * 2 - 1) * math.max(0, 1 - t / 0.015)
        return (glide(p, state, 240, 90) + 0.7 * click) * (1 - p) ^ 2
    end },
    -- an enemy dies: a crunch, then a falling electronic whine as the cyborg powers down
    death = { length = 0.38, volume = 0.6, gap = 0.06, make = function(t, p, state, noise)
        if t * 9000 >= (state.step or 0) then       -- stepped noise sounds crunchier
            state.step = (state.step or 0) + 1
            state.held = noise:random() * 2 - 1
        end
        local crunch = state.held * math.max(0, 1 - t / 0.14)
        local whine = glide(p, state, 520, 60) > 0 and 0.45 or -0.45
        return (crunch + whine) * (1 - p) ^ 1.5
    end },
    -- a boss dies: the same idea, deeper and much longer
    bossDeath = { length = 1.1, volume = 0.9, gap = 0.2, make = function(t, p, state, noise)
        state.rumble = (state.rumble or 0) * 0.93 + (noise:random() * 2 - 1) * 0.25
        local boom = glide(p, state, 150, 30)
        return (boom + 2 * state.rumble) * math.min(1, t / 0.005) * (1 - p) ^ 1.3
    end },
    -- a rocket bursts
    explosion = { length = 0.4, volume = 0.55, gap = 0.08, make = function(t, p, state, noise)
        state.rumble = (state.rumble or 0) * 0.85 + (noise:random() * 2 - 1) * 0.4
        return (state.rumble + 0.6 * glide(p, state, 110, 40)) * (1 - p) ^ 2
    end },
    -- Rail Laser: a bright zap falling in pitch
    laser = { length = 0.28, volume = 0.45, gap = 0.1, make = function(t, p, state, noise)
        local tone = glide(p, state, 1800, 240)
        return (tone > 0 and 0.5 or -0.5) * (0.7 + 0.3 * math.sin(2 * math.pi * 55 * t)) * (1 - p)
    end },
    -- EMP Blast: a rising charge that crackles out
    emp = { length = 0.5, volume = 0.55, gap = 0.2, make = function(t, p, state, noise)
        local hum = glide(p, state, 80, 700)
        local crackle = noise:random() < 0.03 and (noise:random() * 2 - 1) * 2 or 0
        return (hum + crackle) * math.min(1, p / 0.1) * (1 - p) ^ 1.5
    end },
    -- Final Smash winding up: a swelling whine with a growl under it
    charge = { length = 0.5, volume = 0.7, gap = 0.5, make = function(t, p, state, noise)
        local whine = glide(p, state, 110, 950)
        local throb = 0.65 + 0.35 * math.sin(2 * math.pi * (8 + 26 * p) * t)
        local hiss = (noise:random() * 2 - 1) * 0.35 * p
        return (whine + hiss) * throb * (0.2 + 0.8 * p)
    end },
    -- ...and landing: a crack, then a long deep boom
    smash = { length = 1.2, volume = 1, gap = 0.5, make = function(t, p, state, noise)
        state.rumble = (state.rumble or 0) * 0.9 + (noise:random() * 2 - 1) * 0.35
        local crack = (noise:random() * 2 - 1) * 2 * math.max(0, 1 - t / 0.05)
        return (crack + 2.2 * state.rumble + glide(p, state, 120, 28)) * math.min(1, t / 0.003) * (1 - p) ^ 1.6
    end },
    -- a gunshot: a sharp snap with a short thump under it
    shot = { length = 0.09, volume = 0.35, gap = 0.04, make = function(t, p, state, noise)
        local snap = (noise:random() * 2 - 1) * math.max(0, 1 - t / 0.03)
        return (1.4 * snap + glide(p, state, 220, 70)) * (1 - p) ^ 2
    end },
    -- the grenade launcher: a hollow thunk
    launch = { length = 0.2, volume = 0.55, gap = 0.1, make = function(t, p, state, noise)
        local puff = (noise:random() * 2 - 1) * 0.5 * math.max(0, 1 - t / 0.05)
        return (glide(p, state, 190, 60) + puff) * math.min(1, t / 0.004) * (1 - p) ^ 1.7
    end },
    -- a boss on its way down: the ground grumbling, louder and louder
    rumble = { length = 1.4, volume = 0.8, gap = 0.5, make = function(t, p, state, noise)
        state.low = state.low * 0.96 + (noise:random() * 2 - 1) * 0.2
        return (3 * state.low + 0.7 * glide(p, state, 38, 66)) * p ^ 1.2 * math.min(1, (1 - p) / 0.08)
    end },
    -- ...and its roar: a rough, falling growl
    roar = { length = 1.3, volume = 1, gap = 0.5, make = function(t, p, state, noise)
        local tone = glide(p, state, 150, 70)
        local growl = (tone > 0 and 0.8 or -0.8) + 0.5 * tone
        state.low = state.low * 0.7 + (noise:random() * 2 - 1) * 0.5
        local rattle = 0.65 + 0.35 * math.sin(2 * math.pi * 27 * t)
        return (growl + 1.6 * state.low) * rattle * math.min(1, t / 0.08) * (1 - p) ^ 0.9
    end },
}

local loaded = {}
local level = 0.5

local function build(def)
    local count = math.floor(RATE * def.length)
    local noise = love.math.newRandomGenerator(11)     -- fixed seed, and leaves math.random alone
    local state = { low = 0, band = 0 }
    local samples, peak = {}, 0
    for i = 0, count - 1 do
        samples[i] = def.make(i / RATE, i / count, state, noise)
        peak = math.max(peak, math.abs(samples[i]))
    end

    local data = love.sound.newSoundData(count, RATE, 16, 1)
    for i = 0, count - 1 do
        local edge = math.min(1, i / 88, (count - 1 - i) / 220)     -- no clicks at either end
        data:setSample(i, samples[i] / peak * 0.9 * edge)
    end
    return data
end

function Sfx.setVolume(newLevel)
    level = newLevel
    for _, sound in pairs(loaded) do
        for _, voice in ipairs(sound.voices) do voice:setVolume(level * sound.def.volume) end
    end
end

-- A sound that can't be made is simply left silent
function Sfx.load()
    for name, def in pairs(SOUNDS) do
        local ok, data = pcall(build, def)
        if ok then
            local sound = { def = def, data = data, voices = {}, next = 1, lastPlayed = -math.huge, plays = 0 }
            for i = 1, VOICES do sound.voices[i] = love.audio.newSource(data, "static") end
            loaded[name] = sound
        end
    end
    Sfx.setVolume(level)
end

-- `pitch` below 1 makes it deeper; every play also varies a little
function Sfx.play(name, pitch)
    local sound = loaded[name]
    if not sound then return end
    local now = love.timer.getTime()
    if now - sound.lastPlayed < sound.def.gap then return end
    sound.lastPlayed = now
    sound.plays = sound.plays + 1

    local voice = sound.voices[sound.next]
    sound.next = sound.next % VOICES + 1
    voice:stop()
    voice:setPitch((pitch or 1) * (0.92 + love.math.random() * 0.16))
    voice:play()
end

function Sfx.state()
    return loaded
end

return Sfx
