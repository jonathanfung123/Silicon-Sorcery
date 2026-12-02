-- Play-testing tools, active only when the game is started with --dev: a menu that
-- starts at any round or against a chosen monster, and hotkeys during a fight.
-- Uses the globals `player`, `round`, `waveSize`, `toSpawn`, `spawnQueue`, `levelQueue`,
-- `enemies`, `enemyShots`, `boulders`, `screenWidth` and `screenHeight` from main.lua.

local C = require 'constants'
local Boss = require 'boss'
local Brawler = require 'brawler'
local Warrior = require 'warrior'
local Classes = require 'classes'
local Enemies = require 'enemies'
local Desert = require 'desert'
local World = require 'world'
local Forest = require 'forest'
local Foes = require 'foes'
local Levels = require 'levels'
local Relics = require 'relics'

local Dev = {
    enabled = false,
    god = false,            -- hits still show, but health doesn't drop
    running = false,        -- the current run was started from the dev menu
}

local CLASSES = { { id = "wizard", name = "Wizard" }, { id = "cyber", name = "Gunslinger" }, { id = "brawler", name = "Brawler" }, { id = "warrior", name = "Warrior" }, { id = "ranger", name = "Ranger" }, { id = "golemancer", name = "Golemancer" }, { id = "priest", name = "Priest" }, { id = "dwarf", name = "Dwarf" }, { id = "guardian", name = "Guardian" } }
-- `count` is what the Count row starts at when the type is chosen
local SPAWNS = {
    { name = "Normal wave" },
    { name = "Grunts",   kind = "grunt",   count = 10 },
    { name = "Shooters", kind = "shooter", count = 5 },
    { name = "Tanks",    kind = "tank",    count = 2 },
    { name = "Boss",     kind = "boss",    count = 1 },
    { name = "Vampires", kind = "vampire", count = 2 },
    { name = "Sand worms", kind = "worm", count = 3 },
    { name = "Mummies",  kind = "mummy",   count = 4 },
    { name = "Dark mages", kind = "darkmage", count = 2 },
    { name = "Mecha mages", kind = "mechamage", count = 2 },
    { name = "Sludges",  kind = "sludge",  count = 4 },
}
local MAX_ROUND, MAX_COUNT = 50, 30

-- what the menu is set to; level 0 means "as the round would"
local set = { class = 1, round = 10, spawn = 1, level = 0, count = 10, upgrades = true }
local selected = 1
local hotKind = 1           -- SPAWNS entry (2 onwards) that V spawns
local hotLevel = 0
local hold = false          -- set by X, so an emptied arena isn't counted as a cleared round
local deps                  -- functions from main.lua

function Dev.setup(args, functions)
    deps = functions
    for _, a in ipairs(args or {}) do
        if a == "--dev" then Dev.enabled = true end
    end
    return Dev.enabled
end

-- Call when any run is reset
function Dev.reset()
    Dev.running, hold = false, false
end

local function wrap(value, low, high)
    return (value - low) % (high - low + 1) + low
end

local function levelName(level)
    return level == 0 and "Auto" or tostring(level)
end

local ROWS = {
    { label = "Class", show = function() return CLASSES[set.class].name end,
      change = function(d) set.class = wrap(set.class + d, 1, #CLASSES) end },
    { label = "Round", show = function() return tostring(set.round) end,
      change = function(d) set.round = wrap(set.round + d, 1, MAX_ROUND) end },
    { label = "Spawn", show = function() return SPAWNS[set.spawn].name end,
      change = function(d)
          set.spawn = wrap(set.spawn + d, 1, #SPAWNS)
          set.count = SPAWNS[set.spawn].count or set.count
      end },
    { label = "Monster level", show = function() return levelName(set.level) end,
      change = function(d) set.level = wrap(set.level + d, 0, #Levels.list) end },
    { label = "Count", show = function() return SPAWNS[set.spawn].kind and tostring(set.count) or "-" end,
      change = function(d) set.count = wrap(set.count + d, 1, MAX_COUNT) end },
    { label = "God mode", show = function() return Dev.god and "on" or "off" end,
      change = function() Dev.god = not Dev.god end },
    { label = "Auto upgrades", show = function() return set.upgrades and "on" or "off" end,
      change = function() set.upgrades = not set.upgrades end },
    { label = "Start" },
}

--
-- Starting a run
--

local function applyRandom(choices)
    if #choices > 0 then choices[math.random(#choices)].apply() end
end

local function randomSkillOrAugment()
    local augments = deps.pickAugments(3)
    local skills = deps.pickNewSkills()
    if #skills == 0 or (#augments > 0 and math.random() < 0.4) then applyRandom(augments) else applyRandom(skills) end
end

-- Roughly what a player would have picked up on the way to `target`,
-- following the rewards main.lua hands out after each round
local function giveUpgrades(target)
    applyRandom(deps.pickStartingSkills())
    for cleared = 1, target - 1 do
        for _ = 1, deps.passivePoints(cleared) do applyRandom(deps.pickPassives()) end
        if math.random() < Relics.CHANCE then
            Relics.grant(player, Relics.rollRandom(player))
        end
        if Boss.isBossRound(cleared) and Levels.act(cleared) <= C.MASTERY_MAX then
            applyRandom(deps.pickMasteries())
        end
    end
end

-- Starts (or restarts) a run with the menu's settings
function Dev.start()
    deps.resetGame()
    Forest.setSeed(love.math.random(1, 1000000))     -- a fresh forest each time
    Dev.running = true
    Classes.apply(player, CLASSES[set.class].id)
    if set.upgrades then giveUpgrades(set.round) end
    player.hp = player.maxHp
    hotKind = math.max(2, set.spawn)
    hotLevel = set.level
    round = set.round - 1
    deps.startRound()
    love.update = love.gameplay
end

-- Called at the end of startRound: swaps in the chosen monsters and level
function Dev.afterStartRound()
    hold = false
    if not Dev.running then return end

    local kind = SPAWNS[set.spawn].kind
    if kind then
        spawnQueue = {}
        for i = 1, set.count do spawnQueue[i] = kind end
        waveSize, toSpawn = set.count, set.count
        if kind == "boss" then
            levelQueue = {}
            for i = 1, set.count do levelQueue[i] = Levels.newest(round) end
        else
            levelQueue = Levels.queue(round, set.count)
        end
    end
    if set.level > 0 then
        for i = 1, #levelQueue do levelQueue[i] = set.level end
    end
end

-- Called when a wave is cleared. True means main.lua should not hand out rewards.
function Dev.interceptClear()
    if hold then return true end
    if Dev.running and SPAWNS[set.spawn].kind then
        round = round - 1       -- the same round again
        deps.startRound()
        return true
    end
    return false
end

--
-- Hotkeys during a fight
--

local function jumpTo(target)
    round = math.max(1, math.min(MAX_ROUND, target)) - 1
    enemies, healthDrops = {}, {}
    deps.startRound()
end

local function spawnOne()
    local kind = SPAWNS[hotKind].kind
    local level = hotLevel > 0 and hotLevel or Levels.newest(round)
    -- on whichever side of the screen is away from the player
    local x = player.x < screenWidth / 2 and screenWidth - 60 or 60
    local y = kind == "boss" and 120 or 80 + math.random() * (screenHeight - 160)
    if World.big then x, y = World.spawnPoint(C.ENEMY_TYPES[kind].radius) end
    Enemies.spawn(kind, x, y, level)
    waveSize = waveSize + 1
    hold = false
end

local function clearAll()
    enemies, enemyShots, boulders = {}, {}, {}
    Desert.reset()
    Foes.reset()
    spawnQueue, levelQueue = {}, {}
    toSpawn, waveSize = 0, 0
    hold = true
end

local HOTKEYS = {
    ["["] = function() jumpTo(round - 1) end,
    ["]"] = function() jumpTo(round + 1) end,
    t = function() hotKind = wrap(hotKind + 1, 2, #SPAWNS) end,
    y = function() hotLevel = wrap(hotLevel + 1, 0, #Levels.list) end,
    v = spawnOne,
    x = clearAll,
    b = function()
        Brawler.fillSmash()
        Warrior.fillRage()
    end,
    g = function() Dev.god = not Dev.god end,
    u = function()
        applyRandom(deps.pickPassives())
        randomSkillOrAugment()
    end,
}

-- True if the key was a dev hotkey
function Dev.hotkey(key)
    if not Dev.enabled or not HOTKEYS[key] then return false end
    HOTKEYS[key]()
    return true
end

function Dev.drawHud(font)
    if not Dev.enabled then return end
    local previous = love.graphics.getFont()
    love.graphics.setFont(font)
    local state = "DEV   spawn: " .. SPAWNS[hotKind < 2 and 2 or hotKind].name .. "  level: " .. levelName(hotLevel)
        .. "   god: " .. (Dev.god and "on" or "off")
    local keys = "[ ] round  T type  Y level  V spawn  X clear  G god  U upgrade  B charge"
    local w = 440
    local x = (screenWidth - w) / 2
    love.graphics.setColor(0, 0, 0, 0.65)
    love.graphics.rectangle("fill", x, 6, w, 36, 4, 4)
    love.graphics.setColor(1, 0.85, 0.4, 1)
    love.graphics.printf(state, x, 9, w, "center")
    love.graphics.setColor(1, 1, 1, 0.85)
    love.graphics.printf(keys, x, 25, w, "center")
    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

--
-- The dev menu
--

local ROW_X, ROW_W, ROW_Y, ROW_H, ROW_STEP = 190, 420, 130, 38, 46

function Dev.openMenu()
    selected = #ROWS        -- on Start, so Enter repeats the last test
end

local function rowAt(x, y)
    for i in ipairs(ROWS) do
        local top = ROW_Y + (i - 1) * ROW_STEP
        if x >= ROW_X and x <= ROW_X + ROW_W and y >= top and y <= top + ROW_H then return i end
    end
end

-- Returns "start" or "back" when main.lua should act
function Dev.keypressed(key)
    local row = ROWS[selected]
    if key == "w" then
        selected = wrap(selected - 1, 1, #ROWS)
    elseif key == "s" then
        selected = wrap(selected + 1, 1, #ROWS)
    elseif (key == "a" or key == "d") and row.change then
        -- holding shift moves ten at a time through rounds and counts
        local step = love.keyboard.isDown("lshift", "rshift") and 10 or 1
        row.change(key == "a" and -step or step)
    elseif key == "return" or key == "kpenter" or key == "space" then
        if not row.change then return "start" end
        row.change(1)
    elseif key == "escape" then
        return "back"
    end
end

function Dev.mousemoved(x, y)
    selected = rowAt(x, y) or selected
end

-- Left click moves a value forward (back on the left half of the row), right click back
function Dev.mousepressed(x, y, button)
    local i = rowAt(x, y)
    if not i or (button ~= 1 and button ~= 2) then return end
    selected = i
    if not ROWS[i].change then return button == 1 and "start" or nil end
    local back = button == 2 or x < ROW_X + ROW_W / 2
    ROWS[i].change(back and -1 or 1)
end

function Dev.drawMenu(titleFont, textFont)
    love.graphics.setColor(0, 0, 0, 0.85)
    love.graphics.rectangle("fill", 150, 50, screenWidth - 300, screenHeight - 70, 8, 8)
    love.graphics.setFont(titleFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("DEV TOOLS", 0, 70, screenWidth, "center")

    for i, row in ipairs(ROWS) do
        local top = ROW_Y + (i - 1) * ROW_STEP
        local chosen = i == selected
        love.graphics.setColor(0.32, 0.25, 0.08, chosen and 1 or 0.25)
        love.graphics.rectangle("fill", ROW_X, top, ROW_W, ROW_H, 6, 6)
        if chosen then
            love.graphics.setColor(1, 0.82, 0.25, 1)
        else
            love.graphics.setColor(0.55, 0.55, 0.65, 1)
        end
        love.graphics.rectangle("line", ROW_X, top, ROW_W, ROW_H, 6, 6)
        love.graphics.setColor(1, 1, 1, 1)
        local textY = top + (ROW_H - titleFont:getHeight()) / 2
        if row.change then
            love.graphics.print(row.label, ROW_X + 16, textY)
            love.graphics.printf("<  " .. row.show() .. "  >", ROW_X, textY, ROW_W - 16, "right")
        else
            love.graphics.printf(row.label, ROW_X, textY, ROW_W, "center")
        end
    end

    love.graphics.setFont(textFont)
    love.graphics.setColor(1, 1, 1, 0.75)
    love.graphics.printf("W / S row, A / D change (Shift: by 10), Enter start, Escape back", 0, screenHeight - 90, screenWidth, "center")
    love.graphics.printf("Nothing is recorded while the game runs with --dev", 0, screenHeight - 68, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return Dev
