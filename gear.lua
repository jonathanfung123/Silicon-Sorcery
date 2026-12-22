-- Gear: what a hero wields and wears, in four slots: a weapon, a helmet, a chest piece and
-- leggings (see LOOT.md). Each hero keeps their own, in `hero.gear` (slot -> item) and
-- `hero.pack` (a list of the items they carry, up to Gear.PACK_SIZE).
--
-- An item is a table:
--   { uid = n, base = "<key of Gear.BASES>", tier = "<key of Gear.TIERS>",
--     affixes = { { id = "<key of Gear.AFFIXES>", value = n }, ... } }
-- uid tells items apart, so a replay or a partner can say which one was equipped. Items are
-- made with math.random in the kill or the chest, so a replay makes the same ones.
--
-- An item's tier says how many affixes it has: normal 1, uncommon 2, rare 3, epic 4.
-- Legendary items will have their own powers; none drop yet. A hero starts with their
-- class's basic weapon, which has none.
--
-- Equipped gear adds its affixes to the hero's stats (Gear.refresh): what it added before
-- is kept in `hero.gearBonus`, so a change only ever adds the difference.

local Gear = {}

Gear.PACK_SIZE = 16
local STARTER_UID = 1           -- every starting weapon; dropped items count up from 2
local nextUid = 2

-- The slots, in the order the Inventory lists them
Gear.SLOTS = {
    { id = "weapon", name = "Weapon" },
    { id = "helmet", name = "Helmet" },
    { id = "chest",  name = "Chest" },
    { id = "legs",   name = "Leggings" },
}
local SLOT_INDEX = { weapon = 1, helmet = 2, chest = 3, legs = 4 }

-- Tiers, lowest first. affixes is how many an item of the tier rolls; color is its frame's.
Gear.TIER_ORDER = { "normal", "uncommon", "rare", "epic", "legendary" }
Gear.TIERS = {
    normal    = { name = "Normal",    affixes = 1, color = { 0.62, 0.63, 0.67 } },
    uncommon  = { name = "Uncommon",  affixes = 2, color = { 0.4, 0.88, 0.45 } },
    rare      = { name = "Rare",      affixes = 3, color = { 0.38, 0.62, 1 } },
    epic      = { name = "Epic",      affixes = 4, color = { 0.75, 0.45, 1 } },
    legendary = { name = "Legendary", affixes = 4, color = { 1, 0.7, 0.15 } },     -- never dropped yet
}

-- Affixes. stat is the hero's field it adds to; scale turns the rolled number into that
-- field's units (5% attack speed is 0.05). text shows the rolled number.
Gear.AFFIXES = {
    max_life     = { min = 10, max = 15, stat = "maxHp", scale = 1, text = "+%d Maximum Life" },
    defense      = { min = 10, max = 15, stat = "defense", scale = 1, text = "+%d Defense" },
    move_speed   = { min = 5, max = 10, stat = "increasedMoveSpeed", scale = 0.01, text = "+%d%% Movement Speed" },
    magic_power  = { min = 3, max = 5, stat = "magicPower", scale = 1, text = "+%d Magic Power" },
    attack_speed = { min = 5, max = 10, stat = "attackSpeed", scale = 0.01, text = "+%d%% Attack Speed" },
}
local STATS = { "maxHp", "defense", "increasedMoveSpeed", "magicPower", "attackSpeed" }

-- Pictures, 8 by 8, one letter a pixel: # is the item's color, o its dark edge, + its
-- light (as loot.lua's)
local SHAPES = {
    wand    = { "......+.", ".....+++", "......+.", ".....#..", "....#...", "...#....", "..#.....", ".o......" },
    gun     = { "........", "oooooooo", "o++++++o", "o###oooo", "o##o....", "o##o....", "oooo....", "........" },
    bow     = { "..oo....", "..o#o..o", "...o#.o.", "...o#o..", "...o#o..", "...o#.o.", "..o#o..o", "..oo...." },
    sword   = { "......o+", ".....o+o", "....o+o.", ".o.o+o..", "..o+o...", "..oo....", ".o#oo...", "o#......" },
    fists   = { "..oooo..", ".o+#+#o.", ".o####o.", "o+####o.", "o#####o.", ".o####o.", "..o##o..", "..oooo.." },
    focus   = { "..oooo..", ".o++##o.", ".o+###o.", ".o####o.", "..oooo..", "...oo...", "..o##o..", ".oooooo." },
    scepter = { "..o+o...", ".o+#+o..", "..o+o...", "...#....", "...#....", "...#....", "...#....", "..ooo..." },
    hammer  = { "oooooo..", "o+##+o..", "o####o..", "oooooo..", "..#.....", "..#.....", "..#.....", "..o....." },
    shield  = { "oooooooo", "o++##++o", "o+####+o", "o######o", ".o####o.", ".o####o.", "..o##o..", "...oo..." },
    helmet  = { "..oooo..", ".o+##+o.", "o+####+o", "o######o", "o#oooo#o", "o#o..o#o", "oo....oo", "........" },
    chest   = { "oo....oo", "o+oooo+o", "o######o", ".o####o.", ".o####o.", ".o####o.", ".o####o.", ".oooooo." },
    legs    = { ".oooooo.", ".o####o.", ".o####o.", ".o#oo#o.", "o#o..o#o", "o#o..o#o", "o#o..o#o", "ooo..ooo" },
}
Gear.SHAPES = SHAPES

-- Every kind of item. slot is where it goes; weapon, for a weapon, is the class weapon
-- (Classes.weapons) that may wield it; affixes are those it can roll. Bases in DROPS can
-- drop; the starters are only ever given.
Gear.BASES = {
    -- found
    wand    = { slot = "weapon", weapon = "wand", name = "Oak Wand", shape = "wand", color = { 0.62, 0.45, 0.3 },
                affixes = { "magic_power", "attack_speed" } },
    helmet  = { slot = "helmet", name = "Leather Cap", shape = "helmet", color = { 0.62, 0.48, 0.34 },
                affixes = { "max_life", "defense" } },
    chest   = { slot = "chest", name = "Padded Vest", shape = "chest", color = { 0.58, 0.5, 0.4 },
                affixes = { "max_life", "defense" } },
    legs    = { slot = "legs", name = "Cloth Leggings", shape = "legs", color = { 0.5, 0.48, 0.42 },
                affixes = { "max_life", "defense", "move_speed" } },
    -- the classes' starting weapons
    starter_wand    = { slot = "weapon", weapon = "wand", name = "Apprentice's Wand", shape = "wand",
                        color = { 0.62, 0.45, 0.3 }, text = "Every wizard's first." },
    starter_gun     = { slot = "weapon", weapon = "gun", name = "Worn Revolver", shape = "gun",
                        color = { 0.6, 0.62, 0.68 }, text = "Scratched, but it still fires straight." },
    starter_bow     = { slot = "weapon", weapon = "bow", name = "Hunting Bow", shape = "bow",
                        color = { 0.65, 0.48, 0.3 }, text = "Plain yew and a good string." },
    starter_sword   = { slot = "weapon", weapon = "sword", name = "Iron Sword", shape = "sword",
                        color = { 0.75, 0.78, 0.84 }, text = "Heavy, honest steel." },
    starter_fists   = { slot = "weapon", weapon = "fists", name = "Wrapped Knuckles", shape = "fists",
                        color = { 0.85, 0.75, 0.6 }, text = "Cloth over bone. It's enough." },
    starter_focus   = { slot = "weapon", weapon = "focus", name = "Cracked Focus", shape = "focus",
                        color = { 0.55, 0.75, 0.9 }, text = "The stone hums when golems are near." },
    starter_scepter = { slot = "weapon", weapon = "scepter", name = "Plain Scepter", shape = "scepter",
                        color = { 0.95, 0.85, 0.45 }, text = "A little light, held in brass." },
    starter_hammer  = { slot = "weapon", weapon = "hammer", name = "Stone Hammer", shape = "hammer",
                        color = { 0.6, 0.58, 0.55 }, text = "Quarried, not forged." },
    starter_shield  = { slot = "weapon", weapon = "shield", name = "Oak Shield", shape = "shield",
                        color = { 0.6, 0.45, 0.28 }, text = "Banded with iron. Dented already." },
}

-- What can drop, each as likely as the others. Only wands among the weapons, for now.
local DROPS = { "wand", "helmet", "chest", "legs" }

-- Who classes wield, for "Wizard only" and the like
local WIELDERS = { wand = "Wizard", gun = "Gunslinger", bow = "Ranger", sword = "Warrior", fists = "Brawler",
                   focus = "Golemancer", scepter = "Priest", hammer = "Dwarf", shield = "Guardian" }

--
-- Making items
--

-- A new run: dropped items count up from the start again
function Gear.reset()
    nextUid = 2
end

-- An item of `base` and `tier` with fresh affixes: as many as the tier has, none twice
-- (fewer if the base can't roll that many). Uses math.random.
function Gear.make(base, tier)
    local item = { uid = nextUid, base = base, tier = tier, affixes = {} }
    nextUid = nextUid + 1
    local pool = {}
    for _, id in ipairs(Gear.BASES[base].affixes or {}) do pool[#pool + 1] = id end
    for _ = 1, math.min(Gear.TIERS[tier].affixes, #pool) do
        local id = table.remove(pool, math.random(#pool))
        local def = Gear.AFFIXES[id]
        table.insert(item.affixes, { id = id, value = math.random(def.min, def.max) })
    end
    return item
end

-- A random item that can drop, of `tier`
function Gear.roll(tier)
    return Gear.make(DROPS[math.random(#DROPS)], tier)
end

-- Gear drops in the forest (act 1): a monster sometimes leaves a normal item, now and then an
-- uncommon one; the king slime and every chest leave at least one normal item, with the same
-- small chance of an uncommon one besides.
local FOREST = { normal = 0.08, uncommon = 0.015 }
local SURE = { uncommon = 0.12 }

-- The items a slain monster leaves in act `act`, as a list (often empty)
function Gear.dropsFor(e, act)
    if e.summoned or act ~= 1 then return {} end
    local items = {}
    if e.kind == "tank" then        -- the king slime, the forest's miniboss
        table.insert(items, Gear.roll("normal"))
        if math.random() < SURE.uncommon then table.insert(items, Gear.roll("uncommon")) end
        return items
    end
    local roll = math.random()
    if roll < FOREST.uncommon then table.insert(items, Gear.roll("uncommon"))
    elseif roll < FOREST.uncommon + FOREST.normal then table.insert(items, Gear.roll("normal")) end
    return items
end

-- The items a chest holds: always a normal one, sometimes an uncommon one too
function Gear.chestDrops()
    local items = { Gear.roll("normal") }
    if math.random() < SURE.uncommon then table.insert(items, Gear.roll("uncommon")) end
    return items
end

-- A copy of an item, for a second hero to pick up as well
function Gear.copy(item)
    local c = { uid = item.uid, base = item.base, tier = item.tier, affixes = {} }
    for i, a in ipairs(item.affixes) do c.affixes[i] = { id = a.id, value = a.value } end
    return c
end

--
-- Words
--

function Gear.name(item)
    return Gear.BASES[item.base].name
end

function Gear.color(item)
    return Gear.TIERS[item.tier].color
end

-- An affix's line, "+12 Maximum Life"
function Gear.affixText(affix)
    return string.format(Gear.AFFIXES[affix.id].text, affix.value)
end

-- The flavour text of a starting weapon, or nil
function Gear.flavour(item)
    return Gear.BASES[item.base].text
end

-- Whether this hero's class can wield it (armor fits anyone)
function Gear.fits(hero, item)
    local weapon = Gear.BASES[item.base].weapon
    return not weapon or weapon == hero.startWeapon
end

-- "Wizard only" for a weapon, or nil
function Gear.restriction(item)
    local weapon = Gear.BASES[item.base].weapon
    return weapon and WIELDERS[weapon] and (WIELDERS[weapon] .. " only")
end

--
-- A hero's gear
--

local STARTING = {
    wand = "starter_wand", gun = "starter_gun", bow = "starter_bow", sword = "starter_sword",
    fists = "starter_fists", focus = "starter_focus", scepter = "starter_scepter",
    hammer = "starter_hammer", shield = "starter_shield",
}

-- Sets a fresh hero up with their class's basic weapon and nothing else
function Gear.start(hero, weapon)
    hero.gear, hero.pack, hero.gearBonus = {}, {}, {}
    local base = STARTING[weapon]
    if base then hero.gear.weapon = { uid = STARTER_UID, base = base, tier = "normal", affixes = {} } end
end

-- The item in a hero's slot, or nil
function Gear.equipped(hero, slot)
    return hero.gear and hero.gear[slot]
end

-- Adds to (or takes from) the hero's stats whatever their gear now gives that it didn't
-- before. Called after every change to what is equipped.
function Gear.refresh(hero)
    local total = {}
    for _, s in ipairs(Gear.SLOTS) do
        local item = hero.gear and hero.gear[s.id]
        for _, a in ipairs(item and item.affixes or {}) do
            local def = Gear.AFFIXES[a.id]
            total[def.stat] = (total[def.stat] or 0) + a.value * def.scale
        end
    end
    hero.gearBonus = hero.gearBonus or {}
    for _, stat in ipairs(STATS) do
        local change = (total[stat] or 0) - (hero.gearBonus[stat] or 0)
        if change ~= 0 then
            hero[stat] = hero[stat] + change
            -- more max life doesn't heal (or taking it off and on again would); less can't
            -- leave you above it
            if stat == "maxHp" then hero.hp = math.min(hero.hp, hero.maxHp) end
        end
        hero.gearBonus[stat] = total[stat] or 0
    end
end

-- Puts a picked-up item in the pack; false if it is full
function Gear.give(hero, item)
    hero.pack = hero.pack or {}
    if #hero.pack >= Gear.PACK_SIZE then return false end
    table.insert(hero.pack, item)
    return true
end

-- Wears or wields the packed item with this uid, putting what was in its slot into the
-- pack in its place. Nothing happens if it isn't in the pack or doesn't fit the class.
function Gear.equip(hero, uid)
    for i, item in ipairs(hero.pack or {}) do
        if item.uid == uid then
            if not Gear.fits(hero, item) then return false end
            local slot = Gear.BASES[item.base].slot
            local old = hero.gear[slot]
            hero.gear[slot] = item
            if old then hero.pack[i] = old else table.remove(hero.pack, i) end
            Gear.refresh(hero)
            return true
        end
    end
    return false
end

-- Takes off what is in a slot, into the pack; nothing happens if the slot is empty or the
-- pack is full
function Gear.unequip(hero, slot)
    local item = hero.gear and hero.gear[slot]
    if not item or not Gear.give(hero, item) then return false end
    hero.gear[slot] = nil
    Gear.refresh(hero)
    return true
end

-- Equipping and taking off as one number, for a replay or a partner: an item's uid to
-- equip it, minus a slot's number to empty that slot. Doing it twice changes nothing.
function Gear.equipCode(uid) return uid end
function Gear.unequipCode(slot) return -SLOT_INDEX[slot] end

function Gear.applyCode(hero, code)
    if code > 0 then return Gear.equip(hero, code) end
    local s = Gear.SLOTS[-code]
    return s and Gear.unequip(hero, s.id)
end

-- Everything a hero has, for the state check partners compare
function Gear.signature(hero)
    local parts = {}
    local function add(item)
        parts[#parts + 1] = item and (item.uid .. item.tier) or "-"
        for _, a in ipairs(item and item.affixes or {}) do parts[#parts + 1] = a.value end
    end
    for _, s in ipairs(Gear.SLOTS) do add(hero.gear and hero.gear[s.id]) end
    for _, item in ipairs(hero.pack or {}) do add(item) end
    return table.concat(parts, ",")
end

--
-- Pictures
--

local pictures = {}

local function picture(shape, color)
    local key = shape .. ":" .. table.concat(color, ",")
    if not pictures[key] then pictures[key] = require('loot').paint(SHAPES[shape], color) end
    return pictures[key]
end

-- An item's picture, `size` pixels across, centred on (x, y)
function Gear.drawIcon(item, x, y, size, alpha)
    local base = Gear.BASES[item.base]
    local s = size / 8
    love.graphics.setColor(1, 1, 1, alpha or 1)
    love.graphics.draw(picture(base.shape, base.color), x, y, 0, s, s, 4, 4)
end

-- The outline an empty slot shows: the shape of what goes there, in shadow
function Gear.drawEmpty(slot, x, y, size)
    local s = size / 8
    local shape = slot == "weapon" and "sword" or slot
    love.graphics.setColor(0, 0, 0, 0.55)
    love.graphics.draw(picture(shape, { 0.3, 0.3, 0.35 }), x, y, 0, s, s, 4, 4)
end

-- A square frame in the tier's color, as items are shown in the Inventory and on the ground
function Gear.drawFrame(item, x, y, size, highlight)
    local c = item and Gear.color(item) or { 0.5, 0.5, 0.55 }
    love.graphics.setColor(0.16, 0.18, 0.26, 1)
    love.graphics.rectangle("fill", x, y, size, size, 5, 5)
    if item then        -- a faint wash of the tier's color
        love.graphics.setColor(c[1], c[2], c[3], 0.12)
        love.graphics.rectangle("fill", x, y, size, size, 5, 5)
    end
    love.graphics.setLineWidth(item and 2 or 1)
    love.graphics.setColor(c[1], c[2], c[3], item and (highlight and 1 or 0.85) or 0.3)
    love.graphics.rectangle("line", x, y, size, size, 5, 5)
    if highlight then
        love.graphics.setColor(1, 1, 1, 0.35)
        love.graphics.rectangle("line", x - 2, y - 2, size + 4, size + 4, 6, 6)
    end
    love.graphics.setLineWidth(1)
end

return Gear
