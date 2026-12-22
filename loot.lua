-- Loot: the materials monsters drop (see LOOT.md). A kill leaves them on the ground where
-- the monster fell; walk over one to take it, and it goes to every hero, as scrap does.
-- Counts live on each hero, in `hero.loot` (slime is `hero.slime`, which the spellbook
-- spends). Drops are rolled with math.random in the kill, and ground items move and are
-- taken by where the heroes stand, so a replay or a partner's computer sees the same.
-- Only the bobbing and the toasts are looks.
-- Uses the global `round` from main.lua.

local Gear = require 'gear'
local Heroes = require 'heroes'
local Levels = require 'levels'
local Slimes = require 'slimes'
local StartLevel = require 'startlevel'

local Loot = {}

local RARITY = {
    common   = { name = "Common",   color = { 0.85, 0.88, 0.92 } },
    uncommon = { name = "Uncommon", color = { 0.45, 0.9, 0.5 } },
    rare     = { name = "Rare",     color = { 0.4, 0.65, 1 } },
    epic     = { name = "Epic",     color = { 0.78, 0.5, 1 } },
}
Loot.RARITY = RARITY

-- Every material, in the order the Bag lists them. shape picks a little picture (see
-- SHAPES), tinted with color; from says where it is found.
Loot.order = {
    "slime", "gel_bead", "slime_core",
    "bat_wing",
    "worm_silk", "chitin", "linen_wrap", "ancient_coin", "fang",
    "iron_scrap", "cog", "ooze", "arcane_dust",
    "warden_heart", "overlord_core", "demon_horn", "magma_heart", "frost_shard",
}

Loot.defs = {
    slime       = { name = "Slime", rarity = "common", shape = "drop", color = { 0.5, 0.88, 0.35 },
                    text = "Spent on the Wizard's spells.", from = "Slimes" },
    gel_bead    = { name = "Gel Bead", rarity = "uncommon", shape = "round", color = { 0.45, 0.9, 0.7 },
                    text = "A firm little bead of jelly.", from = "Spitters and kings" },
    slime_core  = { name = "Slime Core", rarity = "rare", shape = "round", color = { 0.3, 0.95, 0.3 },
                    text = "The heart of a king slime.", from = "King slimes" },
    bat_wing    = { name = "Bat Wing", rarity = "common", shape = "wing", color = { 0.55, 0.4, 0.62 },
                    text = "Thin leather, still twitching.", from = "Bats" },
    worm_silk   = { name = "Worm Silk", rarity = "common", shape = "thread", color = { 0.93, 0.88, 0.72 },
                    text = "Spun underground. Stronger than it looks.", from = "Sand worms" },
    chitin      = { name = "Chitin Plate", rarity = "uncommon", shape = "plate", color = { 0.78, 0.6, 0.35 },
                    text = "A curved shell plate.", from = "Sand worms" },
    linen_wrap  = { name = "Linen Wrap", rarity = "common", shape = "thread", color = { 0.88, 0.84, 0.74 },
                    text = "Old bandage, dry as paper.", from = "Mummies" },
    ancient_coin = { name = "Ancient Coin", rarity = "rare", shape = "round", color = { 0.95, 0.78, 0.3 },
                    text = "Minted for a king nobody remembers.", from = "Mummies" },
    fang        = { name = "Fang", rarity = "uncommon", shape = "fang", color = { 0.95, 0.93, 0.88 },
                    text = "Sharp, and cold to hold.", from = "Vampires" },
    iron_scrap  = { name = "Iron Scrap", rarity = "common", shape = "plate", color = { 0.66, 0.7, 0.76 },
                    text = "Bent plating off a machine.", from = "Machines" },
    cog         = { name = "Cog", rarity = "uncommon", shape = "cog", color = { 0.75, 0.78, 0.84 },
                    text = "Still turns.", from = "Machines" },
    ooze        = { name = "Sludge Ooze", rarity = "uncommon", shape = "drop", color = { 0.7, 0.8, 0.3 },
                    text = "Don't touch it.", from = "Sludges" },
    arcane_dust = { name = "Arcane Dust", rarity = "uncommon", shape = "dust", color = { 0.7, 0.55, 1 },
                    text = "What is left of a spell.", from = "Mages" },
    warden_heart  = { name = "Warden's Heart", rarity = "epic", shape = "round", color = { 0.35, 0.8, 0.4 },
                    text = "Still green, still warm.", from = "The Hollow Warden" },
    overlord_core = { name = "Overlord Core", rarity = "epic", shape = "round", color = { 0.95, 0.5, 0.3 },
                    text = "Heavy as a fist of iron.", from = "The Overlord" },
    demon_horn  = { name = "Demon Horn", rarity = "epic", shape = "fang", color = { 0.9, 0.3, 0.3 },
                    text = "Warm to the touch.", from = "Iron Demon" },
    magma_heart = { name = "Magma Heart", rarity = "epic", shape = "round", color = { 1, 0.5, 0.15 },
                    text = "Glows in the dark.", from = "Magma Colossus" },
    frost_shard = { name = "Frost Shard", rarity = "epic", shape = "plate", color = { 0.6, 0.88, 1 },
                    text = "It never melts.", from = "Frost Warden" },
}

-- What each kind of monster drops: { material, chance, least, most }. Everything listed
-- is rolled once per kill, so one monster can leave several.
local SLIMES = {
    grunt   = { { "slime", 0.55, 1, 1 }, { "gel_bead", 0.05, 1, 1 } },
    shooter = { { "slime", 0.8, 1, 2 }, { "gel_bead", 0.12, 1, 1 } },
    tank    = { { "slime", 1, 4, 7 }, { "gel_bead", 0.5, 1, 3 }, { "slime_core", 0.35, 1, 1 } },
}
local MACHINES = {
    grunt   = { { "iron_scrap", 0.45, 1, 1 }, { "cog", 0.06, 1, 1 } },
    shooter = { { "iron_scrap", 0.5, 1, 2 }, { "cog", 0.1, 1, 1 } },
    tank    = { { "iron_scrap", 1, 2, 4 }, { "cog", 0.5, 1, 2 } },
}
local OTHERS = {
    bat      = { { "bat_wing", 0.35, 1, 1 } },
    worm     = { { "worm_silk", 0.6, 1, 2 }, { "chitin", 0.2, 1, 1 } },
    mummy    = { { "linen_wrap", 0.65, 1, 2 }, { "ancient_coin", 0.12, 1, 1 } },
    vampire  = { { "fang", 0.55, 1, 2 } },
    sludge   = { { "ooze", 0.6, 1, 2 } },
    darkmage = { { "arcane_dust", 0.6, 1, 2 } },
    mechamage = { { "arcane_dust", 0.5, 1, 1 }, { "cog", 0.15, 1, 1 } },
}
local TROPHIES = { "warden_heart", "overlord_core", "demon_horn", "magma_heart", "frost_shard" }

-- The drops a slain monster could leave, or nil
local function table_for(e)
    if e.kind == "boss" then
        return { { TROPHIES[math.min(#TROPHIES, e.level or 1)], 1, 1, 1 } }
    end
    if Slimes.is(e) then return SLIMES[e.kind] end
    return OTHERS[e.kind] or MACHINES[e.kind]
end

-- What a slain monster leaves, as { { id, n }, ... }, with any gear as { gear = item }.
-- The extras a tank calls up and the like leave nothing.
function Loot.roll(e)
    if e.summoned then return {} end
    local drops = {}
    for _, row in ipairs(table_for(e) or {}) do
        if row[2] >= 1 or math.random() < row[2] then
            local n = row[3] == row[4] and row[3] or math.random(row[3], row[4])
            table.insert(drops, { row[1], n })
        end
    end
    for _, item in ipairs(Gear.dropsFor(e, Levels.act(round))) do
        table.insert(drops, { gear = item })
    end
    return drops
end

--
-- Counts
--

function Loot.count(hero, id)
    if id == "slime" then return hero.slime or 0 end
    return hero.loot and hero.loot[id] or 0
end

-- Puts n of a material in a hero's bag
function Loot.give(hero, id, n)
    if id == "slime" then
        hero.slime = (hero.slime or 0) + n
    else
        hero.loot = hero.loot or {}
        hero.loot[id] = (hero.loot[id] or 0) + n
    end
end

-- Takes n away if the hero has them; true if it did
function Loot.take(hero, id, n)
    if Loot.count(hero, id) < n then return false end
    Loot.give(hero, id, -n)
    return true
end

--
-- On the ground
--

local PICK_UP = 26          -- how close, in pixels, a hero takes one
local MAGNET = 80           -- how close before it is drawn in
local LIFETIME = 120        -- seconds before it is gone
local items = {}            -- { x, y, vx, vy, id, n, age }, or for gear { ..., gear = item }
local toasts = {}           -- the newest first: { id, n, age } or { gear = item, age }; only looks

local opened = 0          -- chests opened this run

-- Every count in order, and the hero's gear, for the state check partners compare
function Loot.signature(hero)
    local parts = {}
    for _, id in ipairs(Loot.order) do parts[#parts + 1] = Loot.count(hero, id) end
    parts[#parts + 1] = opened
    parts[#parts + 1] = Gear.signature(hero)
    return table.concat(parts, ",")
end

function Loot.reset()
    items = {}
    toasts = {}
    opened = 0
    Gear.reset()
end

-- Leaves drops where a monster fell, scattered a little
function Loot.drop(x, y, drops)
    for i, drop in ipairs(drops) do
        local a = math.random() * 2 * math.pi
        local speed = 60 + math.random() * 50
        table.insert(items, { x = x, y = y, vx = math.cos(a) * speed, vy = math.sin(a) * speed,
                              id = drop[1], n = drop[2], gear = drop.gear, age = 0, bob = math.random() * 6.3 })
    end
end

-- Opens any shut chest a standing hero has walked up to, leaving what it holds on the
-- ground. `chests` is the map's list, each { x, y, id, opened }; what each holds is in
-- startlevel.lua.
local CHEST_REACH = 36

function Loot.openChests(chests)
    for _, chest in ipairs(chests) do
        if not chest.opened then
            for n = 1, Heroes.count() do
                local hero = Heroes.get(n)
                if not hero.down and (hero.x - chest.x) ^ 2 + (hero.y - chest.y) ^ 2 < CHEST_REACH ^ 2 then
                    chest.opened = true
                    opened = opened + 1
                    local drops = {}
                    for _, row in ipairs(StartLevel.CHESTS[chest.id] or StartLevel.CHEST_DEFAULT) do
                        if row[4] >= 1 or math.random() < row[4] then
                            table.insert(drops, { row[1], math.random(row[2], row[3]) })
                        end
                    end
                    for _, item in ipairs(Gear.chestDrops()) do table.insert(drops, { gear = item }) end
                    Loot.drop(chest.x, chest.y + 12, drops)
                    break
                end
            end
        end
    end
end

-- Takes what lies there, for every hero. Gear goes into each hero's pack (a copy each);
-- a hero whose pack is full goes without. False if nobody could take it.
local function take(item)
    if item.gear then
        local any = false
        for n = 1, Heroes.count() do
            if Gear.give(Heroes.get(n), n == 1 and item.gear or Gear.copy(item.gear)) then any = true end
        end
        if not any then return false end
        table.insert(toasts, 1, { gear = item.gear, age = 0 })
    else
        for n = 1, Heroes.count() do Loot.give(Heroes.get(n), item.id, item.n) end
        table.insert(toasts, 1, { id = item.id, n = item.n, age = 0 })
    end
    if #toasts > 6 then table.remove(toasts) end
    return true
end

-- At the start of a round what is still lying about is taken, as the map changes under it
function Loot.sweep()
    for _, item in ipairs(items) do take(item) end      -- gear that doesn't fit is lost
    items = {}
end

function Loot.update(dt)
    for i = #items, 1, -1 do
        local it = items[i]
        it.age = it.age + dt
        local best, bestD
        for n = 1, Heroes.count() do
            local hero = Heroes.get(n)
            if not hero.down then
                local dx, dy = hero.x - it.x, hero.y - it.y
                local d = math.sqrt(dx * dx + dy * dy)
                if not bestD or d < bestD then best, bestD = hero, d end
            end
        end
        -- the burst slows to a stop; near a hero it is drawn in
        local drag = 1 - 5 * dt
        it.vx, it.vy = it.vx * drag, it.vy * drag
        if best and bestD < MAGNET and it.age > 0.4 then
            local pull = 520 * (1 - bestD / MAGNET) + 120
            it.vx = it.vx + (best.x - it.x) / math.max(1, bestD) * pull * dt * 6
            it.vy = it.vy + (best.y - it.y) / math.max(1, bestD) * pull * dt * 6
        end
        it.x, it.y = it.x + it.vx * dt, it.y + it.vy * dt
        if best and bestD < PICK_UP and it.age > 0.25 and take(it) then
            table.remove(items, i)
        elseif it.age > LIFETIME then
            table.remove(items, i)
        end
    end
    for i = #toasts, 1, -1 do
        toasts[i].age = toasts[i].age + dt
        if toasts[i].age > 3 then table.remove(toasts, i) end
    end
end

--
-- Pictures: 8 by 8, one letter a pixel. # is the color, o its dark edge, + its light.
--

local SHAPES = {
    drop = { "...oo...", "..o++o..", "..o+#o..", ".o+###o.", "o+#####o", "o######o", ".o####o.", "..oooo.." },
    round = { "..oooo..", ".o+###o.", "o+#####o", "o+#####o", "o######o", "o######o", ".o####o.", "..oooo.." },
    wing = { "o......o", "oo....oo", "o#o..o#o", "o##oo##o", ".o####o.", ".o#oo#o.", "..o..o..", "........" },
    thread = { "..oooo..", ".o+##+o.", "o#oooo#o", "o#o..o#o", "o#oooo#o", "o+#++#+o", ".o+##+o.", "..oooo.." },
    plate = { "..oooo..", ".o++##o.", "o+####oo", "o#####+o", "o######o", "o#o##o#o", ".o####o.", "..oooo.." },
    fang = { ".oooooo.", ".o+###o.", "..o###o.", "..o###o.", "...o#o..", "...o#o..", "....o...", "........" },
    cog = { "o.oooo.o", "ooo++ooo", ".o+##+o.", "oo#oo#oo", "oo#oo#oo", ".o+##+o.", "ooo++ooo", "o.oooo.o" },
    dust = { "........", "...o....", "..o+o.o.", ".o+#+o..", "..o#o...", ".o....o.", "...o....", "........" },
}
local pictures

-- Paints a picture from rows of letters (see above) in `color`. Gear uses it too.
local function paint(rows, color)
    local data = love.image.newImageData(#rows[1], #rows)
    for y = 1, #rows do
        for x = 1, #rows[1] do
            local ch = rows[y]:sub(x, x)
            if ch == "#" then data:setPixel(x - 1, y - 1, color[1], color[2], color[3], 1)
            elseif ch == "+" then data:setPixel(x - 1, y - 1, math.min(1, color[1] * 1.3 + 0.15), math.min(1, color[2] * 1.3 + 0.15), math.min(1, color[3] * 1.3 + 0.15), 1)
            elseif ch == "o" then data:setPixel(x - 1, y - 1, color[1] * 0.3, color[2] * 0.3, color[3] * 0.3, 1) end
        end
    end
    local image = love.graphics.newImage(data)
    image:setFilter("nearest", "nearest")
    return image
end

Loot.paint = paint

function Loot.picture(id)
    if not pictures then pictures = {} end
    if not pictures[id] then
        local def = Loot.defs[id]
        pictures[id] = paint(SHAPES[def.shape], def.color)
    end
    return pictures[id]
end

-- A material's picture, `size` pixels across, centred on (x, y)
function Loot.drawIcon(id, x, y, size)
    love.graphics.setColor(1, 1, 1, 1)
    local s = size / 8
    love.graphics.draw(Loot.picture(id), x, y, 0, s, s, 4, 4)
end

-- An item of gear lying on the ground: its picture in a small square framed in its
-- tier's color, with a glow of the same color beneath it
local function drawGearItem(it, lift, fade, time)
    local c = Gear.color(it.gear)
    local size = 22
    love.graphics.setColor(c[1], c[2], c[3], (0.22 + 0.1 * math.sin(time * 4 + it.bob)) * fade)
    love.graphics.circle("fill", it.x, it.y + lift, 19)
    love.graphics.setColor(0.12, 0.13, 0.2, 0.85 * fade)
    love.graphics.rectangle("fill", it.x - size / 2, it.y + lift - size / 2, size, size, 3, 3)
    love.graphics.setLineWidth(2)
    love.graphics.setColor(c[1], c[2], c[3], fade)
    love.graphics.rectangle("line", it.x - size / 2, it.y + lift - size / 2, size, size, 3, 3)
    love.graphics.setLineWidth(1)
    Gear.drawIcon(it.gear, it.x, it.y + lift, 16, fade)
end

-- What lies there's name and color, for the label over it
local function label(it)
    if it.gear then return Gear.name(it.gear), Gear.color(it.gear) end
    local def = Loot.defs[it.id]
    return def.name, RARITY[def.rarity].color
end

function Loot.draw(font)
    local time = love.timer.getTime()
    for _, it in ipairs(items) do
        local fade = it.age > LIFETIME - 10 and (math.floor(time * 6) % 2 == 0 and 0.35 or 1) or 1
        local lift = math.sin(time * 3 + it.bob) * 2
        love.graphics.setColor(0, 0, 0, 0.3 * fade)
        love.graphics.ellipse("fill", it.x, it.y + (it.gear and 14 or 9), it.gear and 11 or 8, 3)
        if it.gear then
            drawGearItem(it, lift, fade, time)
        else
            local def = Loot.defs[it.id]
            local rarity = RARITY[def.rarity]
            if def.rarity ~= "common" then       -- a glow in its rarity's color
                love.graphics.setColor(rarity.color[1], rarity.color[2], rarity.color[3], (0.18 + 0.08 * math.sin(time * 4 + it.bob)) * fade)
                love.graphics.circle("fill", it.x, it.y + lift, 15)
            end
            love.graphics.setColor(1, 1, 1, fade)
            local s = 2.5
            love.graphics.draw(Loot.picture(it.id), it.x, it.y + lift, 0, s, s, 4, 4)
            if it.n > 1 then
                love.graphics.setColor(1, 1, 1, fade)
                love.graphics.print("x" .. it.n, it.x + 9, it.y + lift + 2)
            end
        end
    end
    -- the names of those near a hero
    if font then
        love.graphics.setFont(font)
        for _, it in ipairs(items) do
            for n = 1, Heroes.count() do
                local hero = Heroes.get(n)
                if math.abs(hero.x - it.x) < 110 and math.abs(hero.y - it.y) < 110 then
                    local text, c = label(it)
                    local w = font:getWidth(text)
                    local ty = it.y - (it.gear and 34 or 29)
                    love.graphics.setColor(0, 0, 0, 0.7)
                    love.graphics.print(text, it.x - w / 2 + 1, ty + 1)
                    love.graphics.setColor(c[1], c[2], c[3], 1)
                    love.graphics.print(text, it.x - w / 2, ty)
                    break
                end
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- The latest pickups down the right of the screen, under the scrap and slime counters
function Loot.drawToasts(font, right, top)
    love.graphics.setFont(font)
    for i, t in ipairs(toasts) do
        local alpha = math.min(1, (3 - t.age) * 2) * math.min(1, t.age * 8)
        local text, c
        if t.gear then
            text, c = Gear.name(t.gear), Gear.color(t.gear)
        else
            local def = Loot.defs[t.id]
            text, c = "+" .. t.n .. " " .. def.name, RARITY[def.rarity].color
        end
        local w = font:getWidth(text)
        local y = top + (i - 1) * 24
        if t.gear then
            Gear.drawIcon(t.gear, right - w - 22, y + font:getHeight() / 2, 16, alpha)
        else
            Loot.drawIcon(t.id, right - w - 22, y + font:getHeight() / 2, 16)
        end
        love.graphics.setColor(0, 0, 0, alpha)
        love.graphics.print(text, right - w + 1, y + 1)
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        love.graphics.print(text, right - w, y)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Loot
