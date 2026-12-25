-- Gear: what a hero wields and wears, in eight slots: a weapon, a trinket, a helmet, a chest
-- piece, leggings, boots and two rings (see LOOT.md). Each hero keeps their own, in
-- `hero.gear` (slot -> item) and `hero.pack` (a list of the items they carry, up to
-- Gear.PACK_SIZE).
--
-- An item is a table:
--   { uid = n, base = "<key of Gear.BASES>", tier = "<key of Gear.TIERS>",
--     affixes = { { id = "<key of Gear.AFFIXES>", value = n, value2 = n for a hybrid }, ... } }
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

-- The slots, in the order the Inventory lists them. kind is the kind of item that goes in
-- it (an item's base `slot`): both ring slots take rings. shape is its empty outline.
Gear.SLOTS = {
    { id = "weapon", name = "Weapon",   kind = "weapon", shape = "sword" },
    { id = "trinket", name = "Trinket", kind = "trinket", shape = "trinket" },
    { id = "helmet", name = "Helmet",   kind = "helmet", shape = "helmet" },
    { id = "chest",  name = "Chest",    kind = "chest",  shape = "chest" },
    { id = "legs",   name = "Leggings", kind = "legs",   shape = "legs" },
    { id = "boots",  name = "Boots",    kind = "boots",  shape = "boots" },
    { id = "ring1",  name = "Ring",     kind = "ring",   shape = "ring" },
    { id = "ring2",  name = "Ring",     kind = "ring",   shape = "ring" },
}
local SLOT_INDEX, SLOT_BY_ID = {}, {}
for i, s in ipairs(Gear.SLOTS) do SLOT_INDEX[s.id], SLOT_BY_ID[s.id] = i, s end

-- What each kind of item is called, "Rare ring"
Gear.KIND_NAMES = { weapon = "weapon", helmet = "helmet", chest = "chest", trinket = "trinket", legs = "leggings",
                    boots = "boots", ring = "ring" }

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
-- field's units (5% attack speed is 0.05). text shows the rolled number. A hybrid has a
-- second stat as well, `second`, rolled on its own (value2).
--
-- Armor ("defense") is local: an item's own armor is its base armor plus its flat armor
-- affixes, raised by its own increased armor (stat "localArmor"), and that total is what it
-- gives the hero (see Gear.armor).
Gear.AFFIXES = {
    max_life     = { min = 10, max = 15, stat = "maxHp", scale = 1, text = "+%d Maximum Life" },
    defense      = { min = 10, max = 15, stat = "defense", scale = 1, text = "+%d Armor" },
    life_defense = { min = 5, max = 8, stat = "maxHp", scale = 1,           -- half of each, together
                     second = { min = 5, max = 8, stat = "defense", scale = 1 },
                     text = "+%d Maximum Life, +%d Armor" },
    local_armor  = { min = 50, max = 55, stat = "localArmor", scale = 0.01, text = "%d%% increased Armor" },
    armor_hybrid = { min = 5, max = 8, stat = "defense", scale = 1,         -- half of each, together
                     second = { min = 25, max = 28, stat = "localArmor", scale = 0.01 },
                     text = "+%d Armor, %d%% increased Armor" },
    regen        = { min = 1, max = 2, stat = "regen", scale = 1, text = "+%d Life Regen per second" },
    move_speed   = { min = 5, max = 10, stat = "increasedMoveSpeed", scale = 0.01, text = "+%d%% Movement Speed" },
    magic_power  = { min = 3, max = 5, stat = "magicPower", scale = 1, text = "+%d Magic Power" },
    attack_speed = { min = 5, max = 10, stat = "attackSpeed", scale = 0.01, text = "+%d%% Attack Speed" },
    cast_speed   = { min = 5, max = 10, stat = "castSpeed", scale = 0.01, text = "+%d%% Cast Speed" },
    spell_damage = { min = 20, max = 25, stat = "spellDamage", scale = 0.01, text = "%d%% increased Spell Damage" },
    physical_power = { min = 3, max = 5, stat = "attackPower", scale = 1, text = "+%d Physical Power" },
    physical_damage = { min = 20, max = 25, stat = "increasedDamage.physical", scale = 0.01,
                        text = "%d%% increased Physical Damage" },
    crit_chance  = { min = 3, max = 5, stat = "critChance", scale = 0.01, text = "+%d%% Critical Strike Chance" },
    crit_damage  = { min = 5, max = 8, stat = "critDamage", scale = 0.01, text = "+%d%% Critical Strike Damage" },
    -- increased amplification: reactions' damage (spells.lua)
    amplification = { min = 3, max = 5, stat = "amplification", scale = 0.01, text = "%d%% increased Amplification" },
}
-- Increased damage of each element's tag (spells.lua: the slash held in that element), as
-- "increasedDamage.fire" and so on. A base lists them together as Gear.ELEMENT_DAMAGE, one
-- choice: an item rolls at most one, and they are no likelier together than any one affix.
Gear.ELEMENT_DAMAGE = { oneOf = {} }
for _, e in ipairs({ { "lightning", "Lightning" }, { "ground", "Ground" }, { "air", "Air" },
                     { "water", "Water" }, { "fire", "Fire" }, { "ice", "Ice" } }) do
    local id = e[1] .. "_damage"
    Gear.AFFIXES[id] = { min = 20, max = 25, stat = "increasedDamage." .. e[1], scale = 0.01,
                         text = "%d%% increased " .. e[2] .. " Damage" }
    table.insert(Gear.ELEMENT_DAMAGE.oneOf, id)
end

-- The same one choice, rolled from min to max instead, with any more affixes given (by id)
-- among its choices
function Gear.elementDamage(min, max, ...)
    local ids = { unpack(Gear.ELEMENT_DAMAGE.oneOf) }
    for _, id in ipairs({ ... }) do ids[#ids + 1] = id end
    return { oneOf = ids, min = min, max = max }
end

-- Every stat gear can give, in the order "From your gear" lists them, and how: a number
-- (percent shows it times 100 with %)
Gear.STAT_TEXT = {
    { "maxHp", "+%d Maximum Life" }, { "defense", "+%d Armor" }, { "regen", "+%d Life Regen per second" },
    { "increasedMoveSpeed", "+%d%% Movement Speed", percent = true },
    { "magicPower", "+%d Magic Power" }, { "attackPower", "+%d Physical Power" },
    { "attackSpeed", "+%d%% Attack Speed", percent = true }, { "castSpeed", "+%d%% Cast Speed", percent = true },
    { "critChance", "+%d%% Critical Strike Chance", percent = true },
    { "critDamage", "+%d%% Critical Strike Damage", percent = true },
    { "spellDamage", "%d%% increased Spell Damage", percent = true },
    { "increasedDamage.physical", "%d%% increased Physical Damage", percent = true },
    { "amplification", "%d%% increased Amplification", percent = true },
}
for _, id in ipairs(Gear.ELEMENT_DAMAGE.oneOf) do
    local def = Gear.AFFIXES[id]
    table.insert(Gear.STAT_TEXT, { def.stat, def.text, percent = true })
end
local STATS = {}
for _, s in ipairs(Gear.STAT_TEXT) do STATS[#STATS + 1] = s[1] end

-- A hero's stat by name; a dotted name is a field of a table ("increasedDamage.fire")
local function getStat(hero, stat)
    local t, k = stat:match("^(%w+)%.(%w+)$")
    if t then return (hero[t] or {})[k] or 0 end
    return hero[stat] or 0
end

local function setStat(hero, stat, value)
    local t, k = stat:match("^(%w+)%.(%w+)$")
    if t then
        hero[t] = hero[t] or {}
        hero[t][k] = value
    else
        hero[stat] = value
    end
end

-- The lines "From your gear" shows for what a hero's gear gives now
function Gear.bonusLines(hero)
    local lines, bonus = {}, hero.gearBonus or {}
    for _, s in ipairs(Gear.STAT_TEXT) do
        local v = bonus[s[1]] or 0
        if v ~= 0 then
            lines[#lines + 1] = string.format(s[2], s.percent and math.floor(v * 100 + 0.5) or v)
        end
    end
    return lines
end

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
    boots   = { ".oooo...", ".o+#o...", ".o##o...", ".o##o...", ".o##ooo.", "o+####+o", "o######o", "oooooooo" },
    trinket = { "o......o", ".o....o.", "..o..o..", "...oo...", "..o++o..", ".o+##+o.", ".o####o.", "..oooo.." },
    ring    = { "...oo...", "..o++o..", "..oooo..", ".o#oo#o.", "o#o..o#o", "o#o..o#o", ".o#oo#o.", "..oooo.." },
}
Gear.SHAPES = SHAPES

-- Every kind of item. slot is where it goes; weapon, for a weapon, is the class weapon
-- (Classes.weapons) that may wield it; armor is its base armor; affixes are those it can roll, each an
-- affix's id, { id, min = n, max = n } to roll it in a range of its own on this base, or { oneOf = ids }
-- for one place in the pool that rolls one of them (Gear.ELEMENT_DAMAGE), with min and max for a range of
-- its own (Gear.elementDamage(min, max)). Bases in DROPS can
-- drop; the starters are only ever given.
Gear.BASES = {
    -- found
    wand    = { slot = "weapon", weapon = "wand", name = "Oak Wand", shape = "wand", color = { 0.62, 0.45, 0.3 },
                affixes = { "magic_power", "cast_speed", "spell_damage", "crit_chance", "crit_damage",
                            "amplification", Gear.ELEMENT_DAMAGE } },
    helmet  = { slot = "helmet", name = "Leather Cap", shape = "helmet", color = { 0.62, 0.48, 0.34 },
                armor = 5, affixes = { "max_life", "defense", "life_defense", "local_armor", "armor_hybrid", "regen" } },
    chest   = { slot = "chest", name = "Padded Vest", shape = "chest", color = { 0.58, 0.5, 0.4 },
                armor = 5, affixes = { "max_life", "defense", "life_defense", "local_armor", "armor_hybrid", "regen" } },
    legs    = { slot = "legs", name = "Cloth Leggings", shape = "legs", color = { 0.5, 0.48, 0.42 },
                armor = 5, affixes = { "max_life", "defense", "life_defense", "local_armor", "armor_hybrid", "regen" } },
    boots   = { slot = "boots", name = "Leather Boots", shape = "boots", color = { 0.55, 0.4, 0.28 },
                armor = 5, affixes = { "max_life", "defense", "life_defense", "local_armor", "armor_hybrid", "regen", "move_speed" } },
    trinket = { slot = "trinket", name = "Bone Charm", shape = "trinket", color = { 0.9, 0.85, 0.7 },
                affixes = { "max_life", "life_defense", "regen", "move_speed" } },
    ring    = { slot = "ring", name = "Iron Ring", shape = "ring", color = { 0.78, 0.8, 0.86 },
                affixes = { { "max_life", min = 5, max = 7 },
                            { oneOf = { "magic_power", "physical_power" }, min = 1, max = 4 },     -- one or the other
                            { "cast_speed", min = 3, max = 5 }, { "attack_speed", min = 3, max = 5 },
                            { "spell_damage", min = 5, max = 10 }, { "crit_chance", min = 1, max = 3 },
                            { "crit_damage", min = 3, max = 5 },
                            Gear.elementDamage(5, 7, "physical_damage") } },        -- one element, or physical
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
local DROPS = { "wand", "trinket", "helmet", "chest", "legs", "boots", "ring" }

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
    for _, entry in ipairs(Gear.BASES[base].affixes or {}) do pool[#pool + 1] = entry end
    for _ = 1, math.min(Gear.TIERS[tier].affixes, #pool) do
        local entry = table.remove(pool, math.random(#pool))
        local id, range
        if type(entry) == "table" and entry.oneOf then
            id = entry.oneOf[math.random(#entry.oneOf)]
            range = entry.min and entry                             -- its own range for all of them, if given
        elseif type(entry) == "table" then
            id, range = entry[1], entry                             -- the base's own range
        else
            id = entry
        end
        local def = Gear.AFFIXES[id]
        range = range or def
        local affix = { id = id, value = math.random(range.min, range.max) }
        if def.second then affix.value2 = math.random(def.second.min, def.second.max) end
        table.insert(item.affixes, affix)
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
    for i, a in ipairs(item.affixes) do c.affixes[i] = { id = a.id, value = a.value, value2 = a.value2 } end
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
    return string.format(Gear.AFFIXES[affix.id].text, affix.value, affix.value2)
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
-- What an item's affixes add up to, stat -> amount (armor still as its parts: flat
-- "defense" and "localArmor")
local function sums(item)
    local total = {}
    for _, a in ipairs(item.affixes) do
        local def = Gear.AFFIXES[a.id]
        total[def.stat] = (total[def.stat] or 0) + a.value * def.scale
        if def.second then
            total[def.second.stat] = (total[def.second.stat] or 0) + a.value2 * def.second.scale
        end
    end
    return total
end

-- An item's own armor: its base and flat armor, times 1 plus its increased armor, rounded
-- down. Nil for an item with none (a weapon).
function Gear.armor(item)
    local base = Gear.BASES[item.base].armor
    local own = sums(item)
    if not base and not own.defense then return nil end
    return math.floor(((base or 0) + (own.defense or 0)) * (1 + (own.localArmor or 0)) + 1e-9)
end

function Gear.refresh(hero)
    local total = {}
    for _, s in ipairs(Gear.SLOTS) do
        local item = hero.gear and hero.gear[s.id]
        if item then
            for stat, amount in pairs(sums(item)) do
                if stat ~= "defense" and stat ~= "localArmor" then total[stat] = (total[stat] or 0) + amount end
            end
            total.defense = (total.defense or 0) + (Gear.armor(item) or 0)
        end
    end
    hero.gearBonus = hero.gearBonus or {}
    for _, stat in ipairs(STATS) do
        local change = (total[stat] or 0) - (hero.gearBonus[stat] or 0)
        if change ~= 0 then
            setStat(hero, stat, getStat(hero, stat) + change)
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

-- Whether a slot takes this item (a ring either ring slot)
function Gear.accepts(slot, item)
    return SLOT_BY_ID[slot] ~= nil and SLOT_BY_ID[slot].kind == Gear.BASES[item.base].slot
end

-- Where an item goes when no slot is chosen: the first empty slot that takes it, or else
-- the first that takes it
local function autoSlot(hero, item)
    local first
    for _, s in ipairs(Gear.SLOTS) do
        if Gear.accepts(s.id, item) then
            if not hero.gear[s.id] then return s.id end
            first = first or s.id
        end
    end
    return first
end

-- Wears or wields the packed item with this uid in `slot` (or where it goes, if nil),
-- putting what was there into the pack in its place. Nothing happens if it isn't in the
-- pack, doesn't fit the class or doesn't go in that slot.
function Gear.equip(hero, uid, slot)
    for i, item in ipairs(hero.pack or {}) do
        if item.uid == uid then
            slot = slot or autoSlot(hero, item)
            if not Gear.fits(hero, item) or not slot or not Gear.accepts(slot, item) then return false end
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

-- Moves the packed item at `from` to place `to` in the pack (the end, if past it)
function Gear.move(hero, from, to)
    local pack = hero.pack or {}
    if not pack[from] or from == to then return false end
    local item = table.remove(pack, from)
    table.insert(pack, math.min(to, #pack + 1), item)
    return true
end

-- What a hero does with their gear, as one number for a replay or a partner: to equip, an
-- item's uid times 16 plus the slot's number (0 for wherever it goes); minus a slot's number
-- to empty that slot; and below -1000 a move in the pack
local MOVES, SLOTS_PER = 1000, 16
function Gear.equipCode(uid, slot) return uid * SLOTS_PER + (slot and SLOT_INDEX[slot] or 0) end
function Gear.unequipCode(slot) return -SLOT_INDEX[slot] end
function Gear.moveCode(from, to) return -(MOVES + (from - 1) * Gear.PACK_SIZE + to) end

function Gear.applyCode(hero, code)
    if code > 0 then
        local s = Gear.SLOTS[code % SLOTS_PER]
        return Gear.equip(hero, math.floor(code / SLOTS_PER), s and s.id)
    end
    if -code > MOVES then
        local n = -code - MOVES - 1
        return Gear.move(hero, math.floor(n / Gear.PACK_SIZE) + 1, n % Gear.PACK_SIZE + 1)
    end
    local s = Gear.SLOTS[-code]
    return s and Gear.unequip(hero, s.id)
end

-- The slot an item goes in
function Gear.slotOf(item)
    return Gear.BASES[item.base].slot
end

-- Everything a hero has, for the state check partners compare
function Gear.signature(hero)
    local parts = {}
    local function add(item)
        parts[#parts + 1] = item and (item.uid .. item.tier) or "-"
        for _, a in ipairs(item and item.affixes or {}) do parts[#parts + 1] = a.value .. ":" .. (a.value2 or "") end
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
    local shape = SLOT_BY_ID[slot].shape
    love.graphics.setColor(0, 0, 0, 0.55)
    love.graphics.draw(picture(shape, { 0.3, 0.3, 0.35 }), x, y, 0, s, s, 4, 4)
end

-- A square frame in the tier's color, as items are shown in the Inventory and on the
-- ground; `height`, if given, makes it a `size` by `height` box
function Gear.drawFrame(item, x, y, size, highlight, height)
    local w, h = size, height or size
    local c = item and Gear.color(item) or { 0.5, 0.5, 0.55 }
    love.graphics.setColor(0.16, 0.18, 0.26, 1)
    love.graphics.rectangle("fill", x, y, w, h, 5, 5)
    if item then        -- a faint wash of the tier's color
        love.graphics.setColor(c[1], c[2], c[3], 0.12)
        love.graphics.rectangle("fill", x, y, w, h, 5, 5)
    end
    love.graphics.setLineWidth(item and 2 or 1)
    love.graphics.setColor(c[1], c[2], c[3], item and (highlight and 1 or 0.85) or 0.3)
    love.graphics.rectangle("line", x, y, w, h, 5, 5)
    if highlight then
        love.graphics.setColor(1, 1, 1, 0.35)
        love.graphics.rectangle("line", x - 2, y - 2, w + 4, h + 4, 6, 6)
    end
    love.graphics.setLineWidth(1)
end

return Gear
