-- Menu and combat music and sound effects, with mute and volume keys. The volumes and
-- mute are kept in options.lua.
-- A missing or unreadable track leaves that part of the game without music.

local Sfx = require 'sfx'
local Options = require 'options'

local Music = {}

local TRACK = "music/battle_theme.ogg"     -- swap the file or this path to change the music
local FOREST_TRACK = "music/forest_theme.wav"   -- the forest's own: made by tools/forest_music.py
local MENU_TRACK = "music/menu_theme.mp3"
local VOLUME_STEP = 10
local NOTICE_TIME = 1.5                    -- seconds the on-screen volume message stays up

local source = nil                  -- what plays during a fight: the forest's track or the battle theme
local battleSource, forestSource = nil, nil
local menuSource = nil
local chime = nil
local grunt = nil
local noticeUntil = 0

-- Music at the music volume; the reward chime, the hurt grunt and the sound effects at the
-- sound effects volume
local function applyVolume()
    local music = Options.muted and 0 or Options.music / 100
    local sfx = Options.muted and 0 or Options.sfx / 100
    if battleSource then battleSource:setVolume(music) end
    if forestSource then forestSource:setVolume(music) end
    if menuSource then menuSource:setVolume(music) end
    if chime then chime:setVolume(sfx) end
    if grunt then grunt:setVolume(sfx) end
    Sfx.setVolume(sfx)
end
Options.onChange(applyVolume)

-- The reward chime is generated here, so there is no sound file: a quick rising
-- run of bell-like notes that lands on a held chord.
-- Each note is { start time, frequency in Hz, how long it rings, loudness }.
local CHIME_NOTES = {
    { 0.00, 523.25, 0.25, 0.30 },    -- C5
    { 0.09, 659.25, 0.25, 0.30 },    -- E5
    { 0.18, 783.99, 0.25, 0.30 },    -- G5
    { 0.27, 1174.66, 0.30, 0.30 },   -- D6
    { 0.40, 1046.50, 0.80, 0.24 },   -- C6, E6 and G6 together
    { 0.40, 1318.51, 0.80, 0.18 },
    { 0.40, 1567.98, 0.80, 0.14 },
}

local function buildChime()
    local rate, length = 44100, 1.25
    local data = love.sound.newSoundData(math.floor(rate * length), rate, 16, 1)
    for i = 0, data:getSampleCount() - 1 do
        local t = i / rate
        local sample = 0
        for _, note in ipairs(CHIME_NOTES) do
            local age = t - note[1]
            if age >= 0 and age < note[3] then
                local attack = math.min(1, age / 0.008)               -- no click at the start
                local fade = (1 - age / note[3]) ^ 2                  -- bell-like decay, silent at the end
                local phase = 2 * math.pi * note[2] * age
                sample = sample + note[4] * attack * fade * (math.sin(phase) + 0.25 * math.sin(2 * phase))
            end
        end
        data:setSample(i, math.max(-1, math.min(1, sample)))
    end
    return love.audio.newSource(data, "static")
end


-- The "ugh" when the player is hit, also generated: a buzzy voice-like tone that
-- drops in pitch, shaped by the resonances of an "uh" vowel.
local function buildGrunt()
    local rate, length = 44100, 0.24
    local count = math.floor(rate * length)

    -- { resonance frequency in Hz, bandwidth, loudness }
    local formants = { { 600, 90, 1.0 }, { 1050, 110, 0.55 }, { 2400, 170, 0.18 } }
    local filters = {}
    for i, f in ipairs(formants) do
        local r = math.exp(-math.pi * f[2] / rate)
        filters[i] = { a1 = 2 * r * math.cos(2 * math.pi * f[1] / rate), a2 = -r * r,
                       gain = (1 - r) * f[3], y1 = 0, y2 = 0 }
    end

    local samples, peak, phase = {}, 0, 0
    local noise = love.math.newRandomGenerator(7)      -- fixed seed, and leaves math.random alone
    for i = 0, count - 1 do
        local t = i / rate
        local progress = t / length
        local pitch = 165 - 85 * progress              -- falling pitch makes it sound pained
        phase = (phase + pitch / rate) % 1
        local voice = (1 - 2 * phase) + (noise:random() - 0.5) * 0.35   -- buzz plus breath

        local out = 0
        for _, f in ipairs(filters) do
            local y = voice * f.gain + f.a1 * f.y1 + f.a2 * f.y2
            f.y2, f.y1 = f.y1, y
            out = out + y
        end

        local envelope = math.min(1, t / 0.012) * math.min(1, (1 - progress) / 0.45)
        samples[i] = out * envelope
        peak = math.max(peak, math.abs(samples[i]))
    end

    local data = love.sound.newSoundData(count, rate, 16, 1)
    for i = 0, count - 1 do data:setSample(i, samples[i] / peak * 0.9) end
    return love.audio.newSource(data, "static"), data
end

-- A looping track, or nil if it can't be read
local function loadTrack(path)
    local ok, loaded = pcall(love.audio.newSource, path, "stream")
    if not ok then return nil end
    loaded:setLooping(true)
    return loaded
end

-- Call after the save folder has been named
function Music.load()
    Options.load()
    battleSource = loadTrack(TRACK)
    forestSource = loadTrack(FOREST_TRACK)
    source = forestSource or battleSource
    menuSource = loadTrack(MENU_TRACK)
    local made, sound = pcall(buildChime)
    chime = made and sound or nil
    made, sound = pcall(buildGrunt)
    grunt = made and sound or nil
    Sfx.load()
    applyVolume()
end

local function start(track)
    if track and not track:isPlaying() then track:play() end
end

-- Call every frame. "play" plays the combat track, "hold" pauses it where it is and
-- "stop" rewinds it. "menu" plays the menu track, which every other mode rewinds;
-- with "menu", `keepPlace` holds the combat track for a run that can be resumed.
function Music.set(mode, keepPlace)
    if mode == "menu" then
        start(menuSource)
    elseif menuSource then
        menuSource:stop()
    end

    if not source then return end
    if mode == "play" then
        start(source)
    elseif mode == "hold" or (mode == "menu" and keepPlace) then
        source:pause()
    else
        source:stop()
    end
end

-- A new run starts the combat track from the beginning
function Music.rewind()
    if battleSource then battleSource:stop() end
    if forestSource then forestSource:stop() end
end

-- Call every frame: the forest has its own peaceful music; every other place keeps the battle
-- theme. Changing over starts the new one from the beginning.
function Music.area(inForest)
    local wanted = (inForest and forestSource) or battleSource or forestSource
    if wanted == source then return end
    if source then source:stop() end
    source = wanted
end

-- Played when a reward menu opens; restarts if it is already sounding
function Music.chime()
    if not chime then return end
    chime:stop()
    chime:play()
end

-- Played when the player takes damage, varying a little in pitch each time
function Music.hurt()
    if not grunt then return end
    grunt:stop()
    grunt:setPitch(0.9 + love.math.random() * 0.2)
    grunt:play()
end

-- Handles M (mute everything), - and = (music volume). Returns true if the key was one of them.
function Music.keypressed(key)
    if key == "m" then
        Options.muted = not Options.muted
    elseif key == "-" or key == "kp-" then
        Options.music = math.max(0, Options.music - VOLUME_STEP)
        Options.muted = false
    elseif key == "=" or key == "kp+" then
        Options.music = math.min(100, Options.music + VOLUME_STEP)
        Options.muted = false
    else
        return false
    end

    Options.save()      -- which sets the volumes
    noticeUntil = love.timer.getTime() + NOTICE_TIME
    return true
end

-- Brief message after a change, drawn on the right below the round counter
function Music.drawNotice()
    if love.timer.getTime() >= noticeUntil then return end
    local text = Options.muted and "Sound muted" or ("Music " .. Options.music .. "%")
    local w = 120
    local x, y = love.graphics.getWidth() - w - 10, 76
    love.graphics.setColor(0, 0, 0, 0.75)
    love.graphics.rectangle("fill", x, y, w, 24, 5, 5)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(text, x, y + 5, w, "center")
end

function Music.state()
    return { volume = Options.music, muted = Options.muted, source = source, menuSource = menuSource, chime = chime, grunt = grunt }
end

return Music
