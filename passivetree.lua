-- The passive tree: one big shared web of small nodes, notables and keystones that
-- replaced the "choose 1 of 3 boons" round reward. Each cleared round gives one point
-- (a boss 2; see sim.passivePoints in main.lua), spent on a node
-- joined to one already allocated (the start counts as allocated). Each point offers
-- only a few of those, at random (C.PASSIVE_CHOICES); the rest show as reachable.
--
-- Every node but the keystones has its effect in EFFECTS; keystones are placeholders for now.
--
-- Like MasteryTree it only says which choice was picked; what the choice does stays
-- with the menu script in main.lua. A choice's card is { passive = id }.
--
-- The layout, from the middle out:
--   start  - the hub everyone begins on
--   inner  - a ring of 12 small nodes; the start joins every other one
--   spokes - 6 paths out, each into a wheel of small nodes with a notable on its far
--            side, then on past an outer ring to a keystone at the edge
--   gaps   - between spokes: a bridge ring joining the spokes, a side path with a
--            notable running out to the outer ring

local PassiveTree = {}

local SPOKES = 6
local INNER_R, INNER_COUNT = 150, 12
local PATH_R = { 230, 310 }         -- a spoke's path out of the inner ring; the second is on the bridge ring
local BRIDGE_R, BRIDGE_STEPS = 310, 4
local WHEEL_R, WHEEL_SIZE, WHEEL_COUNT = 450, 65, 6
local OUTER_PATH_R = 600
local OUTER_R, OUTER_STEPS = 690, 6
local KEYSTONE_R = 800
local SIDE_R = { 395, 480, 585 }    -- the gap's side path: small, notable, small

local RADIUS = { start = 26, small = 9, notable = 16, keystone = 24 }
local MIN_ZOOM, MAX_ZOOM = 0.3, 1.8
local INPUT_DELAY = 0.4             -- so a dash with Space can't pick by accident
local PANEL_W = 270

local GOLD = { 1, 0.82, 0.25 }
local OPEN = { 0.5, 0.85, 1 }
local DIM = { 0.38, 0.38, 0.46 }
local REACH = { 0.33, 0.5, 0.62 }      -- reachable, but not one of this point's offers
local WHITE = { 0.92, 0.92, 0.95 }

--
-- Node effects
--

local Stats = require 'stats'

local function roundTo(x, decimals)
    local m = 10 ^ decimals
    return math.floor(x * m + 0.5) / m
end

local function addInc(p, tag, v)                    -- v in percent
    p.increasedDamage[tag] = roundTo(p.increasedDamage[tag] + v / 100, 3)
end

-- Each takes the player and an amount
local GAIN = {
    regen = function(p, v) p.regen = roundTo(p.regen + v, 1) end,
    damageReduction = function(p, v) p.damageReduction = math.min(0.95, roundTo(p.damageReduction + v / 100, 3)) end,
    lifesteal = function(p, v) p.lifesteal = roundTo(p.lifesteal + v / 100, 3) end,
    damage = function(p, v) addInc(p, "all", v) end,
    projectileDamage = function(p, v) addInc(p, "projectile", v) end,
    meleeDamage = function(p, v) addInc(p, "melee", v) end,
    rangedDamage = function(p, v) addInc(p, "ranged", v) end,
    hp = function(p, v) Stats.addMaxHp(p, v) end,
    armor = function(p, v) p.defense = roundTo(p.defense + v, 1) end,
    physicalPower = function(p, v) p.attackPower = roundTo(p.attackPower + v, 1) end,
    magicPower = function(p, v) p.magicPower = roundTo(p.magicPower + v, 1) end,
    attackSpeed = function(p, v) p.attackSpeed = roundTo(p.attackSpeed + v / 100, 3) end,      -- percent
    physicalDamage = function(p, v)                                                             -- percent
        p.increasedDamage.physical = roundTo(p.increasedDamage.physical + v / 100, 3)
    end,
    magicDamage = function(p, v) p.increasedDamage.magic = roundTo(p.increasedDamage.magic + v / 100, 3) end,
    critChance = function(p, v) p.critChance = roundTo(p.critChance + v / 100, 3) end,       -- percent
    critDamage = function(p, v) p.critDamage = roundTo(p.critDamage + v / 100, 3) end,       -- percent
    moveSpeed = function(p, v) p.increasedMoveSpeed = roundTo(p.increasedMoveSpeed + v / 100, 3) end,       -- percent
    -- percent, into the same reduced-cooldowns total the relics add to
    cooldown = function(p, v) p.relicBonus.cooldown = roundTo(p.relicBonus.cooldown + v / 100, 3) end,
    -- percent, into the same increased area of effect total the relics add to
    area = function(p, v) p.relicBonus.area = roundTo(p.relicBonus.area + v / 100, 3) end,
}

-- How each stat reads, and what a small node is called after its first stat
local LABEL = {
    hp = "+%s max HP",                      regen = "+%s HP regenerated per second",
    armor = "+%s armor",                    damageReduction = "%s%% damage reduction",
    physicalPower = "+%s physical power",   magicPower = "+%s magic power",
    attackSpeed = "%s%% increased attack speed",
    physicalDamage = "%s%% increased physical damage", magicDamage = "%s%% increased magic damage",
    damage = "%s%% increased damage",       projectileDamage = "%s%% increased projectile damage",
    meleeDamage = "%s%% increased melee damage", rangedDamage = "%s%% increased ranged damage",
    moveSpeed = "%s%% increased move speed", cooldown = "%s%% reduced cooldowns",
    critChance = "%s%% critical strike chance", critDamage = "%s%% critical strike damage",
    lifesteal = "%s%% lifesteal",           area = "%s%% increased area of effect",
}
local SMALL_NAME = {
    hp = "Vitality", regen = "Recovery", armor = "Warding", damageReduction = "Aegis",
    physicalPower = "Strength", magicPower = "Arcane Might", attackSpeed = "Swiftness",
    physicalDamage = "Brutality", magicDamage = "Sorcery",
    damage = "Might", projectileDamage = "Marksmanship", meleeDamage = "Close Quarters",
    rangedDamage = "Sharpshooting", moveSpeed = "Fleetness", cooldown = "Clockwork",
    critChance = "Keen Eye", critDamage = "Cruelty", lifesteal = "Leech", area = "Reach",
}

local function describe(gains)
    local parts = {}
    for _, g in ipairs(gains) do
        local n = string.format("%.1f", g[2]):gsub("%.0$", "")
        table.insert(parts, string.format(LABEL[g[1]], n))
    end
    return table.concat(parts, ", ")
end

-- An entry named after its first stat, or given a name
local function small(...)
    local gains = { ... }
    return { SMALL_NAME[gains[1][1]], describe(gains), gains }
end

local function named(name, ...)
    local gains = { ... }
    return { name, describe(gains), gains }
end

-- What each node does, by id: a name, the text shown, and { stat, amount } pairs. Keystones
-- aren't filled in yet. Spokes and gaps run clockwise from the top; in a wheel, 1 is the
-- entry, 4 the notable on the far side, 2 and 3 one side and 5 and 6 the other. A gap's
-- bridge and outer nodes count from the spoke before it.
--
-- Small nodes grow stronger with distance from the start. A node beyond the inner ring
-- gets a full inner ring node's worth of its stat (half of each for two stats), times
-- 1 at the inner ring rising evenly to 1.5 at the outer ring.
local EFFECTS = {
    inner1 = named("Vitality", { "hp", 20 }),
    inner2 = named("Fortitude", { "hp", 10 }, { "armor", 5 }),
    inner3 = named("Warding", { "armor", 10 }),
    inner4 = named("Bulwark", { "armor", 5 }, { "physicalDamage", 2 }),
    inner5 = named("Strength", { "physicalPower", 2 }),
    inner6 = named("Ferocity", { "attackSpeed", 3 }, { "physicalDamage", 2 }),
    inner7 = named("Swiftness", { "attackSpeed", 6 }),
    inner8 = named("Spellblade", { "attackSpeed", 3 }, { "magicDamage", 2 }),
    inner9 = named("Arcane Might", { "magicPower", 2 }),
    inner10 = named("Arcane Stride", { "moveSpeed", 2 }, { "magicDamage", 2 }),
    inner11 = named("Fleetness", { "moveSpeed", 5 }),
    inner12 = named("Endurance", { "moveSpeed", 2 }, { "hp", 10 }),

    -- the first node out along each spoke, clockwise from the top
    s1_path1 = small({ "hp", 20 }),
    s2_path1 = small({ "armor", 11 }),
    s3_path1 = small({ "physicalPower", 2 }),
    s4_path1 = small({ "attackSpeed", 6 }),
    s5_path1 = small({ "magicPower", 2 }),
    s6_path1 = named("Quickening", { "moveSpeed", 3 }, { "cooldown", 2 }),

    -- Notable 9: the side path between the lower right and bottom spokes, and the nodes either side
    g3_side1 = named("Keen Eye", { "critChance", 6 }),
    g3_side2 = named("Lethality", { "critChance", 10 }, { "critDamage", 5 }),
    g3_side3 = named("Keen Eye", { "critChance", 7 }),

    -- Spoke 1 (top): life
    s1_path2 = small({ "hp", 25 }),
    s1_wheel1 = small({ "hp", 10 }, { "regen", 0.5 }),
    s1_wheel2 = small({ "hp", 25 }),
    s1_wheel3 = small({ "regen", 1.5 }),
    s1_wheel4 = named("Heart of the Wastes", { "hp", 50 }, { "regen", 2 }),
    s1_wheel5 = small({ "regen", 1.5 }),
    s1_wheel6 = small({ "hp", 25 }),
    s1_outerpath = small({ "hp", 30 }),
    s1_outer = small({ "hp", 30 }),

    -- Spoke 2 (upper right): armor
    s2_path2 = small({ "armor", 11 }),
    s2_wheel1 = small({ "armor", 12 }),
    s2_wheel2 = small({ "armor", 6 }, { "hp", 15 }),
    s2_wheel3 = small({ "damageReduction", 3 }),
    s2_wheel4 = named("Ironclad", { "armor", 30 }, { "damageReduction", 4 }),
    s2_wheel5 = small({ "damageReduction", 3 }),
    s2_wheel6 = small({ "armor", 6 }, { "hp", 15 }),
    s2_outerpath = small({ "armor", 14 }),
    s2_outer = small({ "armor", 15 }),

    -- Spoke 3 (lower right): physical
    s3_path2 = small({ "physicalPower", 2 }),
    s3_wheel1 = small({ "physicalDamage", 5 }),
    s3_wheel2 = small({ "physicalPower", 3 }),
    s3_wheel3 = small({ "physicalDamage", 5 }),
    s3_wheel4 = named("Brute Force", { "physicalPower", 8 }, { "physicalDamage", 10 }),
    s3_wheel5 = small({ "physicalDamage", 5 }),
    s3_wheel6 = small({ "physicalPower", 3 }),
    s3_outerpath = small({ "physicalPower", 3 }),
    s3_outer = small({ "physicalDamage", 6 }),

    -- Spoke 4 (bottom): attack speed
    s4_path2 = small({ "attackSpeed", 7 }),
    s4_wheel1 = small({ "attackSpeed", 7 }),
    s4_wheel2 = small({ "attackSpeed", 8 }),
    s4_wheel3 = small({ "attackSpeed", 4 }, { "projectileDamage", 3 }),
    s4_wheel4 = named("Relentless", { "attackSpeed", 12 }, { "damage", 5 }),
    s4_wheel5 = small({ "attackSpeed", 4 }, { "meleeDamage", 3 }),
    s4_wheel6 = small({ "attackSpeed", 8 }),
    s4_outerpath = small({ "attackSpeed", 9 }),
    s4_outer = small({ "attackSpeed", 9 }),

    -- Spoke 5 (lower left): magic
    s5_path2 = small({ "magicPower", 2 }),
    s5_wheel1 = small({ "magicDamage", 5 }),
    s5_wheel2 = small({ "magicPower", 3 }),
    s5_wheel3 = small({ "magicDamage", 5 }),
    s5_wheel4 = named("Arcane Mastery", { "magicPower", 8 }, { "magicDamage", 10 }),
    s5_wheel5 = small({ "magicDamage", 5 }),
    s5_wheel6 = small({ "magicPower", 3 }),
    s5_outerpath = small({ "magicPower", 3 }),
    s5_outer = small({ "magicDamage", 6 }),

    -- Spoke 6 (upper left): speed and cooldowns
    s6_path2 = small({ "moveSpeed", 6 }),
    s6_wheel1 = small({ "moveSpeed", 3 }, { "cooldown", 2 }),
    s6_wheel2 = small({ "moveSpeed", 6 }),
    s6_wheel3 = small({ "cooldown", 4 }),
    s6_wheel4 = named("Windrunner", { "moveSpeed", 10 }, { "cooldown", 5 }),
    s6_wheel5 = small({ "cooldown", 4 }),
    s6_wheel6 = small({ "moveSpeed", 6 }),
    s6_outerpath = small({ "moveSpeed", 7 }),
    s6_outer = small({ "cooldown", 5 }),

    -- Gap 1 (life and armor): recovery, with area of effect down its side path
    g1_bridge1 = small({ "hp", 25 }),
    g1_bridge2 = small({ "hp", 10 }, { "armor", 6 }),
    g1_bridge3 = small({ "armor", 11 }),
    g1_side1 = small({ "area", 6 }),
    g1_side2 = named("Shockwave", { "area", 15 }),
    g1_side3 = small({ "area", 7 }),
    g1_outer1 = small({ "hp", 30 }),
    g1_outer2 = small({ "hp", 15 }, { "armor", 8 }),
    g1_outer3 = small({ "regen", 1.5 }),
    g1_outer4 = small({ "armor", 8 }, { "hp", 15 }),
    g1_outer5 = small({ "armor", 15 }),

    -- Gap 2 (armor and physical): melee
    g2_bridge1 = small({ "armor", 11 }),
    g2_bridge2 = small({ "armor", 6 }, { "physicalDamage", 2 }),
    g2_bridge3 = small({ "physicalPower", 2 }),
    g2_side1 = small({ "armor", 6 }, { "meleeDamage", 3 }),
    g2_side2 = named("Iron Fist", { "armor", 25 }, { "meleeDamage", 10 }),
    g2_side3 = small({ "meleeDamage", 7 }),
    g2_outer1 = small({ "armor", 15 }),
    g2_outer2 = small({ "damageReduction", 3 }),
    g2_outer3 = small({ "meleeDamage", 8 }),
    g2_outer4 = small({ "physicalPower", 3 }),
    g2_outer5 = small({ "physicalDamage", 6 }),

    -- Gap 3 (physical and attack speed): critical strikes
    g3_bridge1 = small({ "physicalPower", 2 }),
    g3_bridge2 = small({ "critChance", 6 }),
    g3_bridge3 = small({ "attackSpeed", 7 }),
    g3_outer1 = small({ "physicalDamage", 6 }),
    g3_outer2 = small({ "critChance", 8 }),
    g3_outer3 = small({ "critDamage", 8 }),
    g3_outer4 = small({ "critChance", 8 }),
    g3_outer5 = small({ "attackSpeed", 9 }),

    -- Gap 4 (attack speed and magic): projectiles
    g4_bridge1 = small({ "attackSpeed", 7 }),
    g4_bridge2 = small({ "attackSpeed", 3 }, { "magicDamage", 2 }),
    g4_bridge3 = small({ "magicPower", 2 }),
    g4_side1 = small({ "projectileDamage", 6 }),
    g4_side2 = named("Volley", { "projectileDamage", 12 }, { "attackSpeed", 6 }),
    g4_side3 = small({ "projectileDamage", 7 }),
    g4_outer1 = small({ "attackSpeed", 9 }),
    g4_outer2 = small({ "rangedDamage", 8 }),
    g4_outer3 = small({ "projectileDamage", 8 }),
    g4_outer4 = small({ "magicPower", 3 }),
    g4_outer5 = small({ "magicDamage", 6 }),

    -- Gap 5 (magic and speed): spellcasting
    g5_bridge1 = small({ "magicPower", 2 }),
    g5_bridge2 = small({ "cooldown", 2 }, { "magicDamage", 2 }),
    g5_bridge3 = small({ "moveSpeed", 6 }),
    g5_side1 = small({ "magicDamage", 5 }),
    g5_side2 = named("Flow State", { "cooldown", 6 }, { "magicDamage", 8 }),
    g5_side3 = small({ "magicDamage", 6 }),
    g5_outer1 = small({ "magicDamage", 6 }),
    g5_outer2 = small({ "cooldown", 5 }),
    g5_outer3 = small({ "magicPower", 3 }),
    g5_outer4 = small({ "cooldown", 5 }),
    g5_outer5 = small({ "moveSpeed", 8 }),

    -- Gap 6 (speed and life): lifesteal
    g6_bridge1 = small({ "moveSpeed", 6 }),
    g6_bridge2 = small({ "moveSpeed", 3 }, { "hp", 10 }),
    g6_bridge3 = small({ "hp", 25 }),
    g6_side1 = small({ "lifesteal", 0.6 }),
    g6_side2 = named("Bloodthirst", { "lifesteal", 2 }, { "damage", 5 }),
    g6_side3 = small({ "lifesteal", 0.7 }),
    g6_outer1 = small({ "moveSpeed", 8 }),
    g6_outer2 = small({ "hp", 30 }),
    g6_outer3 = small({ "lifesteal", 0.8 }),
    g6_outer4 = small({ "regen", 1.5 }),
    g6_outer5 = small({ "hp", 30 }),
}

-- Gives a node its effect, if it has one yet
local function setEffect(n)
    local e = EFFECTS[n.id]
    if not e then return end
    n.name, n.desc = e[1], e[2]
    n.apply = function(player)
        for _, gain in ipairs(e[3]) do GAIN[gain[1]](player, gain[2]) end
    end
end

--
-- The layout (built once, the same for every class and every run)
--

local nodes, byId = {}, {}
local edges = {}                    -- { a, b } pairs of nodes
local counts = { small = 0, notable = 0, keystone = 0 }

local function polar(r, angle)
    return math.cos(angle) * r, math.sin(angle) * r
end

local function addNode(id, kind, x, y)
    local n = { id = id, kind = kind, x = x, y = y, links = {} }
    if kind ~= "start" then
        counts[kind] = counts[kind] + 1
        local names = { small = "Minor Passive", notable = "Notable " .. counts.notable,
                        keystone = "Keystone " .. counts.keystone }
        n.name = names[kind]
        n.desc = "Placeholder: no effect yet."
    else
        n.name, n.desc = "Start", "Where every path begins."
    end
    setEffect(n)
    table.insert(nodes, n)
    byId[id] = n
    return n
end

local function link(a, b)
    a, b = byId[a] or a, byId[b] or b
    table.insert(a.links, b)
    table.insert(b.links, a)
    table.insert(edges, { a, b })
end

local function build()
    addNode("start", "start", 0, 0)
    local step = 2 * math.pi / SPOKES
    local function spokeAngle(k) return (k - 1) * step - math.pi / 2 end   -- the first points up

    -- inner ring
    for i = 1, INNER_COUNT do
        local id = "inner" .. i
        addNode(id, "small", polar(INNER_R, -math.pi / 2 + (i - 1) * 2 * math.pi / INNER_COUNT))
        if i > 1 then link("inner" .. (i - 1), id) end
        if i % 2 == 1 then link("start", id) end
    end
    link("inner" .. INNER_COUNT, "inner1")

    for k = 1, SPOKES do
        local a = spokeAngle(k)
        local p = "s" .. k .. "_"

        -- the path out of the inner ring
        addNode(p .. "path1", "small", polar(PATH_R[1], a))
        addNode(p .. "path2", "small", polar(PATH_R[2], a))
        link("inner" .. (2 * k - 1), p .. "path1")
        link(p .. "path1", p .. "path2")

        -- the wheel: entered from its near side, with the notable on its far side
        local cx, cy = polar(WHEEL_R, a)
        for w = 1, WHEEL_COUNT do
            local wa = a + math.pi + (w - 1) * 2 * math.pi / WHEEL_COUNT
            local far = w == math.floor(WHEEL_COUNT / 2 + 1)
            addNode(p .. "wheel" .. w, far and "notable" or "small",
                cx + math.cos(wa) * WHEEL_SIZE, cy + math.sin(wa) * WHEEL_SIZE)
            if w > 1 then link(p .. "wheel" .. (w - 1), p .. "wheel" .. w) end
        end
        link(p .. "wheel" .. WHEEL_COUNT, p .. "wheel1")
        link(p .. "path2", p .. "wheel1")

        -- on past the outer ring to the keystone
        local farWheel = p .. "wheel" .. math.floor(WHEEL_COUNT / 2 + 1)
        addNode(p .. "outerpath", "small", polar(OUTER_PATH_R, a))
        addNode(p .. "outer", "small", polar(OUTER_R, a))
        addNode(p .. "keystone", "keystone", polar(KEYSTONE_R, a))
        link(farWheel, p .. "outerpath")
        link(p .. "outerpath", p .. "outer")
        link(p .. "outer", p .. "keystone")
    end

    -- the gaps between spokes, once every spoke exists
    for k = 1, SPOKES do
        local a = spokeAngle(k)
        local nextK = k % SPOKES + 1
        local g = "g" .. k .. "_"
        local mid = a + step / 2

        -- the bridge ring
        local prev = "s" .. k .. "_path2"
        for b = 1, BRIDGE_STEPS - 1 do
            local id = g .. "bridge" .. b
            addNode(id, "small", polar(BRIDGE_R, a + step * b / BRIDGE_STEPS))
            link(prev, id)
            prev = id
        end
        link(prev, "s" .. nextK .. "_path2")

        -- the outer ring
        prev = "s" .. k .. "_outer"
        for o = 1, OUTER_STEPS - 1 do
            local id = g .. "outer" .. o
            addNode(id, "small", polar(OUTER_R, a + step * o / OUTER_STEPS))
            link(prev, id)
            prev = id
        end
        link(prev, "s" .. nextK .. "_outer")

        -- the side path from the middle of the bridge out to the middle of the outer ring
        addNode(g .. "side1", "small", polar(SIDE_R[1], mid))
        addNode(g .. "side2", "notable", polar(SIDE_R[2], mid))
        addNode(g .. "side3", "small", polar(SIDE_R[3], mid))
        link(g .. "bridge" .. math.floor(BRIDGE_STEPS / 2), g .. "side1")
        link(g .. "side1", g .. "side2")
        link(g .. "side2", g .. "side3")
        link(g .. "side3", g .. "outer" .. math.floor(OUTER_STEPS / 2))
    end

    -- a fixed order around the start for A / D, inner nodes first
    for _, n in ipairs(nodes) do
        n.dist = math.sqrt(n.x * n.x + n.y * n.y)
        n.angle = (math.atan2(n.y, n.x) + math.pi / 2) % (2 * math.pi)
    end
end
build()

PassiveTree.byId = byId
PassiveTree.nodes = nodes

--
-- Rules
--

local function isAllocated(allocated, id)
    return id == "start" or (allocated and allocated[id]) == true
end

-- The ids of every node that can be allocated next: not allocated yet, and joined to
-- one that is. In a fixed order, so every computer offers them the same way.
function PassiveTree.openNodes(allocated)
    local list = {}
    for _, n in ipairs(nodes) do
        if not isAllocated(allocated, n.id) then
            for _, other in ipairs(n.links) do
                if isAllocated(allocated, other.id) then
                    table.insert(list, n.id)
                    break
                end
            end
        end
    end
    return list
end

-- How many nodes are allocated, the start not counted
function PassiveTree.count(allocated)
    local total = 0
    for id in pairs(allocated or {}) do
        if byId[id] and id ~= "start" then total = total + 1 end
    end
    return total
end

-- Allocates a node for `player`, applying its effect (none yet)
function PassiveTree.allocate(player, id)
    local n = byId[id]
    if not n or player.passives[id] then return end
    player.passives[id] = true
    if n.apply then n.apply(player) end
end

--
-- The screen
--

local taken = {}                -- the allocated set this screen shows
local choices, heading = {}, ""
local selectable = {}           -- open nodes, in order round the start
local selected = 1
local hover
local openedAt = 0
local cam = { x = 0, y = 0, zoom = 0.85 }
local target = { x = 0, y = 0, zoom = 0.85 }
local drag                      -- { x, y } where the mouse was last, while dragging
local follow = true             -- the camera glides to the selected node until the player pans
local browsing = false          -- shown on the pause screen to look at, with nothing to pick
local view                      -- { x, y, w, h } the box it is drawn in, or nil for the whole screen
local headingFont, titleFont, textFont, smallFont

local function fonts()
    if headingFont then return end
    headingFont = love.graphics.newFont(24)
    titleFont = love.graphics.newFont(20)
    textFont = love.graphics.newFont(15)
    smallFont = love.graphics.newFont(13)
end

-- Called before main.lua opens the screen, with the player's allocated set
function PassiveTree.prepare(allocated)
    taken = allocated or {}
end

-- The box the tree is drawn in
local function rect()
    if view then return view.x, view.y, view.w, view.h end
    local w, h = love.graphics.getDimensions()
    return 0, 0, w, h
end

local function inside(sx, sy)
    local x, y, w, h = rect()
    return sx >= x and sx <= x + w and sy >= y and sy <= y + h
end

local function toScreen(x, y)
    local rx, ry, w, h = rect()
    return rx + w / 2 + (x - cam.x) * cam.zoom, ry + h / 2 + (y - cam.y) * cam.zoom
end

local function toWorld(sx, sy)
    local rx, ry, w, h = rect()
    return cam.x + (sx - rx - w / 2) / cam.zoom, cam.y + (sy - ry - h / 2) / cam.zoom
end

local function state(n)
    if isAllocated(taken, n.id) then return "taken" end
    if n.choice or (browsing and n.reachable) then return "open" end
    return n.reachable and "reach" or "locked"
end

local function ready()
    return love.timer.getTime() - openedAt >= INPUT_DELAY
end

local function nodeAt(sx, sy)
    if not inside(sx, sy) then return end
    local best, bestD
    for _, n in ipairs(nodes) do
        local x, y = toScreen(n.x, n.y)
        local r = math.max(10, RADIUS[n.kind] * cam.zoom) + 4
        local d = (sx - x) ^ 2 + (sy - y) ^ 2
        if d <= r * r and (not bestD or d < bestD) then best, bestD = n, d end
    end
    return best
end

local function indexOf(n)
    for i, e in ipairs(selectable) do
        if e == n then return i end
    end
end

local function focusSelected()
    local n = selectable[selected]
    if n then target.x, target.y = n.x, n.y end
    follow = true
end

-- Starts the camera on the middle of what's allocated
local function centerCamera(zoom)
    local sx, sy, k = 0, 0, 1
    for id in pairs(taken) do
        local n = byId[id]
        if n then sx, sy, k = sx + n.x, sy + n.y, k + 1 end
    end
    cam.x, cam.y = sx / k, sy / k
    target.x, target.y = cam.x, cam.y
    cam.zoom, target.zoom = zoom, zoom
    follow = false
end

-- Shows the player's tree to look at, with nothing to pick (the pause screen's tab).
-- Call once when the tab opens; drawIn draws it.
function PassiveTree.browse(allocated)
    fonts()
    taken = allocated or {}
    browsing, view = true, nil
    selectable, selected, hover, drag = {}, 1, nil, nil
    for _, n in ipairs(nodes) do n.choice, n.reachable = nil, nil end
    for _, id in ipairs(PassiveTree.openNodes(taken)) do byId[id].reachable = true end
    centerCamera(0.6)
end

function PassiveTree.open(cards, title)
    fonts()
    choices, heading = cards, title
    browsing, view = false, nil
    for _, n in ipairs(nodes) do n.choice, n.reachable = nil, nil end
    -- only a few open nodes are offered; the rest show as reachable but can't be picked
    for _, id in ipairs(PassiveTree.openNodes(taken)) do byId[id].reachable = true end
    selectable = {}
    for i, card in ipairs(cards) do
        local n = card.passive and byId[card.passive]
        if n then
            n.choice = i
            table.insert(selectable, n)
        end
    end
    table.sort(selectable, function(a, b)
        if math.abs(a.angle - b.angle) > 1e-6 then return a.angle < b.angle end
        return a.dist < b.dist
    end)
    selected, hover, drag = 1, nil, nil
    openedAt = love.timer.getTime()
    centerCamera(target.zoom)
end

-- Returns the picked choice's number, or nil
function PassiveTree.keypressed(key)
    if #selectable == 0 then return end
    if key == "a" or key == "w" or key == "left" or key == "up" then
        selected = (selected - 2) % #selectable + 1
        hover = nil
        focusSelected()
    elseif key == "d" or key == "s" or key == "right" or key == "down" then
        selected = selected % #selectable + 1
        hover = nil
        focusSelected()
    elseif (key == "return" or key == "kpenter" or key == "space") and ready() then
        local n = selectable[selected]
        return n and n.choice
    end
end

function PassiveTree.mousemoved(x, y)
    if drag then
        if love.mouse.isDown(1, 2, 3) then
            local dx, dy = (x - drag.x) / cam.zoom, (y - drag.y) / cam.zoom
            cam.x, cam.y = cam.x - dx, cam.y - dy
            target.x, target.y = cam.x, cam.y
            drag.x, drag.y = x, y
            drag.moved = true
            follow = false
            return
        end
        drag = nil
    end
    hover = nodeAt(x, y)
    selected = indexOf(hover) or selected
end

-- Returns the clicked choice's number, or nil. Pressing anywhere else starts a pan.
function PassiveTree.mousepressed(x, y, button)
    local n = button == 1 and nodeAt(x, y)
    if n and n.choice and ready() then
        selected = indexOf(n)
        return n.choice
    end
    if not n and inside(x, y) then drag = { x = x, y = y } end
end

-- Zooms in and out around the mouse
function PassiveTree.wheelmoved(_, dy)
    local mx, my = love.mouse.getPosition()
    if dy == 0 or not inside(mx, my) then return end
    local wx, wy = toWorld(mx, my)
    local zoom = math.max(MIN_ZOOM, math.min(MAX_ZOOM, cam.zoom * (dy > 0 and 1.15 or 1 / 1.15)))
    cam.zoom, target.zoom = zoom, zoom
    -- keep the point under the mouse where it was
    local rx, ry, w, h = rect()
    cam.x, cam.y = wx - (mx - rx - w / 2) / zoom, wy - (my - ry - h / 2) / zoom
    target.x, target.y = cam.x, cam.y
    follow = false
end

--
-- Drawing
--

local function setColor(c, alpha)
    love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
end

local function glide(dt)
    local t = math.min(1, dt * 8)
    if follow then
        cam.x = cam.x + (target.x - cam.x) * t
        cam.y = cam.y + (target.y - cam.y) * t
    end
    cam.zoom = cam.zoom + (target.zoom - cam.zoom) * t
end

local function drawBackdrop(time)
    local x, y, w, h = rect()
    love.graphics.setColor(0.03, 0.03, 0.05, 0.95)
    love.graphics.rectangle("fill", x, y, w, h)
    local cx, cy = toScreen(0, 0)
    love.graphics.setLineWidth(1)
    for _, r in ipairs({ INNER_R, BRIDGE_R, WHEEL_R, OUTER_R, KEYSTONE_R + 60 }) do
        setColor(GOLD, 0.05)
        love.graphics.circle("line", cx, cy, r * cam.zoom)
    end
    for k = 0, 23 do                                     -- faint spokes, slowly turning
        local a = k * math.pi / 12 + time * 0.01
        setColor(GOLD, 0.03)
        love.graphics.line(cx, cy, cx + math.cos(a) * (KEYSTONE_R + 60) * cam.zoom,
            cy + math.sin(a) * (KEYSTONE_R + 60) * cam.zoom)
    end
end

local function drawEdge(a, b, time)
    local x1, y1 = toScreen(a.x, a.y)
    local x2, y2 = toScreen(b.x, b.y)
    local ta, tb = isAllocated(taken, a.id), isAllocated(taken, b.id)
    local z = math.max(0.5, cam.zoom)

    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.setLineWidth(7 * z)
    love.graphics.line(x1, y1, x2, y2)

    if ta and tb then
        setColor(GOLD, 0.9)
        love.graphics.setLineWidth(4 * z)
    elseif (ta and state(b) == "open") or (tb and state(a) == "open") then
        setColor(OPEN, 0.4 + 0.3 * math.sin(time * 4))
        love.graphics.setLineWidth(3 * z)
    else
        setColor(DIM, 0.55)
        love.graphics.setLineWidth(2 * z)
    end
    love.graphics.line(x1, y1, x2, y2)
    love.graphics.setLineWidth(1)
end

local function drawNode(n, time)
    local x, y = toScreen(n.x, n.y)
    local s = state(n)
    local focused = n == hover or (hover == nil and selectable[selected] == n)
    local ring = s == "taken" and GOLD or s == "open" and OPEN or s == "reach" and REACH or DIM
    local r = RADIUS[n.kind] * cam.zoom

    if s == "taken" or s == "open" then
        local strength = s == "taken" and 0.14 or (0.08 + 0.1 * (0.5 + 0.5 * math.sin(time * 4)))
        for k = 1, 3 do
            setColor(ring, strength / k)
            love.graphics.circle("fill", x, y, r + k * 4 * cam.zoom)
        end
    end

    love.graphics.setColor(0.08, 0.08, 0.12, 1)
    if n.kind == "keystone" then
        love.graphics.circle("fill", x, y, r, 8)
    else
        love.graphics.circle("fill", x, y, r)
    end
    if s == "taken" then
        love.graphics.setColor(0.3, 0.24, 0.08, 1)
        if n.kind == "keystone" then
            love.graphics.circle("fill", x, y, r * 0.7, 8)
        else
            love.graphics.circle("fill", x, y, r * 0.7)
        end
    end

    setColor(ring)
    love.graphics.setLineWidth(math.max(1, (n.kind == "small" and 2 or 3) * cam.zoom))
    if n.kind == "keystone" then
        love.graphics.circle("line", x, y, r, 8)
        love.graphics.circle("line", x, y, r + 5 * cam.zoom, 8)
    elseif n.kind == "notable" then
        love.graphics.circle("line", x, y, r)
        setColor(ring, 0.5)
        love.graphics.circle("line", x, y, r + 4 * cam.zoom)
    elseif n.kind == "start" then
        love.graphics.circle("line", x, y, r)
        local d = r * 0.55
        love.graphics.polygon("fill", x, y - d, x + d, y, x, y + d, x - d, y)
    else
        love.graphics.circle("line", x, y, r)
    end

    if focused then
        setColor(WHITE, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", x, y, r + 8 * cam.zoom + 2)
    end
    love.graphics.setLineWidth(1)

    -- names on the bigger nodes, once close enough to read
    if n.kind ~= "small" and cam.zoom >= 0.55 then
        love.graphics.setFont(smallFont)
        setColor(s == "locked" and DIM or s == "reach" and REACH or s == "taken" and GOLD or WHITE)
        love.graphics.printf(n.name, x - 70, y + r + 6 * cam.zoom, 140, "center")
    end
end

local function drawPanel(allocated)
    local rx, ry, w = rect()
    local px, py = rx + w - PANEL_W - 12, ry + (view and 12 or 80)
    local entry = hover or selectable[selected]

    local lines = {}
    if entry then
        local s = state(entry)
        local kind = entry.kind:sub(1, 1):upper() .. entry.kind:sub(2)
        table.insert(lines, { titleFont, s == "taken" and GOLD or s == "open" and OPEN or WHITE, entry.name })
        table.insert(lines, { smallFont, WHITE, kind .. " - " .. (s == "taken" and "allocated"
            or s == "open" and "can be allocated" or s == "reach" and "reachable, but not offered this time"
            or "not yet reachable"), 0.8 })
        table.insert(lines, { textFont, WHITE, entry.desc })
    end
    table.insert(lines, { smallFont, WHITE, "Allocated: " .. allocated .. " / " .. (#nodes - 1), 0.6 })

    local h = 28
    for _, l in ipairs(lines) do
        local _, wrapped = l[1]:getWrap(l[3], PANEL_W - 28)
        h = h + #wrapped * l[1]:getHeight() + 8
    end
    love.graphics.setColor(0.08, 0.08, 0.12, 0.95)
    love.graphics.rectangle("fill", px, py, PANEL_W, h, 10, 10)
    setColor(GOLD, 0.5)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", px, py, PANEL_W, h, 10, 10)
    love.graphics.setLineWidth(1)

    local y = py + 14
    for _, l in ipairs(lines) do
        love.graphics.setFont(l[1])
        setColor(l[2], l[4])
        love.graphics.printf(l[3], px + 14, y, PANEL_W - 28, "left")
        local _, wrapped = l[1]:getWrap(l[3], PANEL_W - 28)
        y = y + #wrapped * l[1]:getHeight() + 8
    end
end

function PassiveTree.draw()
    fonts()
    local w, h = love.graphics.getDimensions()
    local time = love.timer.getTime()
    glide(love.timer.getDelta())

    drawBackdrop(time)
    for _, e in ipairs(edges) do drawEdge(e[1], e[2], time) end
    for _, n in ipairs(nodes) do drawNode(n, time) end

    love.graphics.setFont(headingFont)
    setColor(WHITE)
    love.graphics.printf(heading, 40, 26, w - 80, "center")
    drawPanel(PassiveTree.count(taken))

    love.graphics.setFont(textFont)
    setColor(WHITE, 0.65)
    love.graphics.printf("Click a glowing node, or A / D then Enter: " .. #selectable .. " offered this time.  Drag to pan, scroll to zoom.",
        0, h - 30, w, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

-- The tree to look at (see browse), inside a box on the pause screen
function PassiveTree.drawIn(x, y, w, h)
    fonts()
    view = { x = x, y = y, w = w, h = h }
    local time = love.timer.getTime()
    glide(love.timer.getDelta())

    love.graphics.setScissor(x, y, w, h)
    drawBackdrop(time)
    for _, e in ipairs(edges) do drawEdge(e[1], e[2], time) end
    for _, n in ipairs(nodes) do drawNode(n, time) end
    drawPanel(PassiveTree.count(taken))
    love.graphics.setScissor()

    love.graphics.setFont(smallFont)
    setColor(WHITE, 0.55)
    love.graphics.printf("Drag to pan, scroll to zoom.  Glowing nodes can be allocated next.",
        x, y + h - 20, w, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return PassiveTree
