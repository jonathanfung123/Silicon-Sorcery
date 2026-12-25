-- The Wizard's spells, which are drawn. Holding the left button draws a stroke on the
-- ground at the cursor, and letting go casts whichever spell it was drawn as. The Wizard
-- starts knowing one: a straight line, which becomes a slash cutting through every enemy
-- along it. A circle is a nova, which has to be crafted first. Crafting and upgrading cost
-- slime (see spellbook.lua), and a spell has four levels.
-- Uses the globals `player` and `enemies` from main.lua. On the player: draw is the stroke
-- being drawn (nil when none), spellLevel each spell's level (0 or nothing if not known),
-- spellReady each spell's recharge in seconds, and spellCast the seconds since the last
-- spell was cast.
--
-- Everything that matters is decided on the step the button is let go, from the stroke
-- as recorded by Controls, so online play stays in step. Only the looks keep time.
--
-- Holding the right button opens the element wheel: point at lightning, ground, air, water,
-- fire or ice and let go (player.element, an index into Spells.ELEMENTS). The slash takes the
-- element's tag ("spell" and "fire", say), so bonuses to that tag raise it; otherwise it looks
-- different and does the same.

local C = require 'constants'
local Controls = require 'controls'
local Levels = require 'levels'
local Skills = require 'skills'
local Sfx = require 'sfx'
local Effects = require 'effects'
local CharSheet = require 'charsheet'
local Skins = require 'skins'
local World = require 'world'
local Stats = require 'stats'

local Spells = {}

local MIN_STEP = 5                  -- the cursor must move this far for the stroke to gain a point
local MAX_POINTS = 240              -- a stroke this long stops growing
local MOVE_MULT = 0.75              -- the Wizard walks slower while drawing
local CAST_TIME = 0.22              -- the sheet holds the cast pose this long
local FADE_TIME = 0.35              -- the slash, from its flash to nothing
local SWEEP_TIME = 0.07             -- the slash's bright head running its length
local FIZZLE_TIME = 0.3             -- a stroke that was no spell, fading
-- How long each element's slash shows (lightning's is FADE_TIME): rock and flame linger
local SLASH_LIFE = { ground = 0.75, air = 0.45, water = 0.55, fire = 0.7, ice = 0.7 }

local damageEnemy, getDamage, attackAnim    -- from main.lua
local lightning                     -- draws a crackle (see below)
local shown = {}                    -- what is on screen: slashes, and strokes that fizzled
local icicles = {}                  -- shards flying from frozen monsters (see Freeze)
local drawElementName                -- the element just turned to, over the Wizard (see Elements)

function Spells.setup(deps)
    damageEnemy, getDamage, attackAnim = deps.damageEnemy, deps.getDamage, deps.attackAnim
    CharSheet.pose("wand", Spells.sheetPose)
end

function Spells.equipped()
    return player.weapon == "wand"
end

-- Drops the stroke being drawn: at a new round, on pausing, and when frozen
function Spells.cancel()
    player.draw = nil
end

-- A new round: recharged, with nothing in the air. What was learned stays.
function Spells.reset()
    Spells.cancel()
    player.spellLevel = player.spellLevel or { slash = 1 }      -- kept from round to round, new each run
    player.element = player.element or 1                        -- lightning, to start
    player.spellReady = {}
    player.spellCast = CAST_TIME
    shown = {}
    icicles = {}
end

function Spells.level(id)
    return (player.spellLevel or {})[id] or 0
end

-- Whether the Wizard knows a spell
function Spells.knows(id)
    return Spells.level(id) > 0
end

Spells.MAX_LEVEL = 4
local UPGRADE_COST = { 5, 10, 16 }          -- slime to reach level 2, 3 and 4

-- The slime to take a spell from `from` to `to`: crafting it is the step to level 1
function Spells.cost(id, from, to)
    local total = 0
    for level = from + 1, to do
        total = total + (level == 1 and Spells.defs[id].craft or UPGRADE_COST[level - 1])
    end
    return total
end

-- Takes a spell to `to` (an upgrade, or crafting it for 1), paying in slime. Doing it again
-- once it is done costs nothing, so a replay or a partner can repeat what was paid for.
-- Returns whether the spell is now at that level.
function Spells.buy(id, to)
    local def = Spells.defs[id]
    local from = Spells.level(id)
    if not def or to > Spells.MAX_LEVEL or to < 1 then return false end
    if from >= to then return true end
    local price = Spells.cost(id, from, to)
    if (player.slime or 0) < price then return false end
    player.slime = player.slime - price
    player.spellLevel[id] = to
    return true
end

-- The same as one number, for events: the spell's place in Spells.order, then the level
function Spells.code(id, level)
    for i, known in ipairs(Spells.order) do
        if known == id then return i * 10 + level end
    end
end

function Spells.applyCode(code)
    local id = Spells.order[math.floor(code / 10)]
    if id then Spells.buy(id, code % 10) end
end

--
-- Reading a stroke
--

local function dist(ax, ay, bx, by)
    return math.sqrt((bx - ax)^2 + (by - ay)^2)
end

-- Where on the segment (ax, ay)-(bx, by) is nearest (px, py), and how far from it
local function nearest(ax, ay, bx, by, px, py)
    local dx, dy = bx - ax, by - ay
    local lengthSq = dx * dx + dy * dy
    local t = lengthSq > 0 and math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / lengthSq)) or 0
    local x, y = ax + dx * t, ay + dy * t
    return t, dist(px, py, x, y)
end

local LINE_MIN = 70                 -- shorter than this isn't a line
local LINE_MAX = 440                -- the slash is no longer than this, however long the stroke (more at higher levels)
local LINE_WOBBLE = 0.16            -- how far a stroke may stray from straight, as a share of its length (plus 7)

-- A straight line: the stroke runs from end to end without straying far from the chord
-- between them. Returns the line's ends (start first), or nil.
local function readLine(points, level)
    local first, last = points[1], points[#points]
    local length = dist(first[1], first[2], last[1], last[2])
    if length < LINE_MIN then return nil end
    local stray = 0
    for _, p in ipairs(points) do
        local _, d = nearest(first[1], first[2], last[1], last[2], p[1], p[2])
        stray = math.max(stray, d)
    end
    if stray > LINE_WOBBLE * length + 7 then return nil end
    -- a long line is cut to its first part, from where it was begun
    local reach = math.min(length, LINE_MAX * (1 + 0.15 * (level - 1)))
    local dx, dy = (last[1] - first[1]) / length, (last[2] - first[2]) / length
    return { x1 = first[1], y1 = first[2], x2 = first[1] + dx * reach, y2 = first[2] + dy * reach }
end

--
-- The spells. `read` returns what a stroke means to the spell (nil if it isn't that shape),
-- and `cast` does it, returning false if nothing happened (so no recharge is spent).
--

-- A drawn spell's tags, for tag bonuses: the wand's, and "spell", and for a slash its element
-- ("lightning", "ground", "air", "water", "fire" or "ice"), or a reaction's two elements
local tagged = {}
local function spellTags(element, also)
    local key = (element or "none") .. "+" .. (also or "")
    if not tagged[key] then
        local tags = { "spell" }
        if element then tags[#tags + 1] = element end
        if also then tags[#tags + 1] = also end
        for _, tag in ipairs(Skills.basic.wand.tags) do tags[#tags + 1] = tag end
        tagged[key] = Skills.tagged(tags)
    end
    return tagged[key]
end

function Spells.tags(id, element)
    return spellTags(id == "slash" and (element or Spells.element().id) or nil).tags
end

-- Elements on monsters. A slash leaves its element on each monster it hits, for
-- AFFLICT_TIME seconds (a fresh hit starts it again): e.elements maps an element's id to the
-- seconds left. A monster can have several at once, and two of them can react (see below).
-- Ground reacts with nothing: each ground hit adds a stack (e.groundStacks), up to
-- GROUND_MAX_STACKS, each taking GROUND_SHRED of the monster's armor off; they all go when its
-- ground wears off.
local AFFLICT_TIME = 10
local REACTION_TIME = 0.8           -- how long a reaction's steam and name show
local GROUND_SHRED = 0.05
local GROUND_MAX_STACKS = 6         -- 30% of its armor

function Spells.afflict(e, element)
    e.elements = e.elements or {}
    e.elements[element] = AFFLICT_TIME
    if element == "ground" then e.groundStacks = math.min(GROUND_MAX_STACKS, (e.groundStacks or 0) + 1) end
end

-- What monster e's armor is multiplied by: less for its ground stacks, and none at all
-- during a hit that ignores armor (a shatter, which sets e.ignoringArmor while it lands)
function Spells.armorMult(e)
    if e.ignoringArmor then return 0 end
    return 1 - GROUND_SHRED * (e.groundStacks or 0)
end

-- Each step, for monster `index`: its elements wear off, and a freezeburn burns. Go through
-- the monsters backwards: a burn can kill.
function Spells.updateAfflictions(index, dt)
    local e = enemies[index]
    if e.elements then
        local any = false
        for id, left in pairs(e.elements) do
            left = left - dt
            if left <= 0 then e.elements[id] = nil else e.elements[id] = left; any = true end
        end
        if not any then e.elements = nil end
    end
    if not Spells.afflicted(e, "ground") then e.groundStacks = nil end
    if e.frozen then
        e.frozen.left = e.frozen.left - dt
        if e.frozen.left <= 0 then e.frozen = nil end
    end
    local burn = e.burning
    if burn then
        burn.clock = burn.clock + dt
        if burn.clock >= 1 then             -- a second gone: one burn, unboosted (no crit, no armor)
            burn.clock = burn.clock - 1
            burn.ticks = burn.ticks - 1
            if burn.ticks <= 0 then e.burning = nil end
            damageEnemy(index, burn.damage, "magic", true, e.x, e.y)
        end
    end
end

-- Whether element `id` is on monster e
function Spells.afflicted(e, id)
    return e.elements ~= nil and e.elements[id] ~= nil
end

-- Reactions. A hit of one of a reaction's elements on a monster that has the other takes
-- both off it instead of leaving its own, and counts as both elements (bonuses to either
-- tag raise it). Then each does its own:
--   more:  the hit deals this much more damage
--   burst: { share, radius }: the hit's damage times share to every other monster within radius
--   burn:  { share, time }: the monster takes the hit's damage times share every second, for time seconds
--   freeze: { time, slow, share }: the monster is slowed to `slow` of its speed for time seconds,
--          and every hit on it meanwhile throws 3 icicles out behind it, each dealing the hit's
--          damage times share (see Spells.onHit)
--   chain: { jumps, share, range }: the hit arcs on to the nearest other monster within range,
--          and from that one to the next, `jumps` times, each dealing the hit's damage times
--          share, and leaving on each the element the reaction met there (water, if lightning
--          struck a wet one; lightning, if water struck a charged one). An arc that reaches a
--          monster holding the reaction's other element takes that off it instead of leaving
--          both, and costs no jump: the chain goes on as far again from there.
--   pierce: the hit ignores the monster's armor. With more = 0.2 that makes it weaker than a
--          boil (50% more, through armor) on monsters under 25 armor, and stronger above: on a
--          boss with 150 armor it does 2.5 times what a boil would.
-- text is the color of its name as it goes off.
-- A reaction's damage (its hit, and so its burst, burn and icicles) is multiplied by its
-- amplification: 1 plus its increases, added together: the hero's (stat amplification, from
-- gear), and AIR_AMPLIFICATION if the monster has air, which the reaction uses up. Air
-- reacts with nothing itself.
local AIR_AMPLIFICATION = 0.5
Spells.REACTIONS = {
    { id = "boil", name = "Boil", elements = { "fire", "water" }, more = 0.5, text = { 1, 0.75, 0.45 } },
    { id = "combustion", name = "Combustion", elements = { "fire", "lightning" },
      burst = { share = 0.5, radius = 80 }, text = { 1, 0.85, 0.35 } },
    { id = "freezeburn", name = "Freezeburn", elements = { "fire", "ice" },
      burn = { share = 0.2, time = 5 }, text = { 0.75, 0.9, 1 } },
    { id = "freeze", name = "Freeze", elements = { "water", "ice" },
      freeze = { time = 4, slow = 0.5, share = 0.5 }, text = { 0.6, 0.9, 1 } },
    { id = "electrocute", name = "Electrocute", elements = { "water", "lightning" },
      chain = { jumps = 4, share = 0.4, range = 150 }, text = { 0.55, 0.8, 1 } },
    { id = "shatter", name = "Shatter", elements = { "ice", "lightning" },
      more = 0.2, pierce = true, text = { 0.85, 0.95, 1 } },
}

-- Icicles
local ICICLES = 3                   -- thrown from a frozen monster at each hit
local ICICLE_CONE = 0.35            -- radians between them
local ICICLE_SPEED = 520
local ICICLE_RANGE = 230
local throwing = false              -- an icicle's own hit throws no more

-- Any hit on monster e (from damageEnemy, before its armor), coming from (fromX, fromY): one
-- that is frozen throws icicles out of its far side
function Spells.onHit(e, amount, fromX, fromY)
    if throwing or not e.frozen or e.frozen.left <= 0 then return end
    local way = math.atan2(e.y - fromY, e.x - fromX)
    if fromX == e.x and fromY == e.y then way = math.atan2(e.y - player.y, e.x - player.x) end
    for k = 1, ICICLES do
        local a = way + (k - (ICICLES + 1) / 2) * ICICLE_CONE
        icicles[#icicles + 1] = {
            x = e.x + math.cos(a) * e.radius, y = e.y + math.sin(a) * e.radius,
            vx = math.cos(a) * ICICLE_SPEED, vy = math.sin(a) * ICICLE_SPEED,
            left = ICICLE_RANGE, damage = amount * e.frozen.share, from = e, height = e,
        }
    end
end

-- Each step: icicles fly, each striking the first monster it meets (not the one it came from)
function Spells.updateIcicles(dt)
    for k = #icicles, 1, -1 do
        local c = icicles[k]
        c.x, c.y = c.x + c.vx * dt, c.y + c.vy * dt
        c.left = c.left - ICICLE_SPEED * dt
        local struck = false
        for j = #enemies, 1, -1 do
            local o = enemies[j]
            if o and o ~= c.from and dist(c.x, c.y, o.x, o.y) < o.radius + 4 and World.sameHeight(c.height, o) then
                throwing = true
                damageEnemy(j, c.damage, "magic", false, c.x - c.vx * 0.05, c.y - c.vy * 0.05)
                throwing = false
                struck = true
                break
            end
        end
        if struck or c.left <= 0 then table.remove(icicles, k) end
    end
end

-- Draws the icicles in flight
function Spells.drawIcicles()
    for _, c in ipairs(icicles) do
        local a = math.atan2(c.vy, c.vx)
        local ca, sa = math.cos(a), math.sin(a)
        local len, half = 14, 3.5
        local fade = math.min(1, c.left / 40)
        love.graphics.setColor(0.75, 0.95, 1, 0.95 * fade)
        love.graphics.polygon("fill", c.x + ca * len * 0.5, c.y + sa * len * 0.5,
            c.x - ca * len * 0.5 - sa * half, c.y - sa * len * 0.5 + ca * half,
            c.x - ca * len * 0.5 + sa * half, c.y - sa * len * 0.5 - ca * half)
        love.graphics.setColor(1, 1, 1, 0.9 * fade)
        love.graphics.line(c.x + ca * len * 0.5, c.y + sa * len * 0.5, c.x - ca * len * 0.3, c.y - sa * len * 0.3)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- The reaction a hit of `element` sets off on monster e, and the element it meets there; or nil
local function reactionOn(e, element)
    if not e.elements then return nil end
    for _, r in ipairs(Spells.REACTIONS) do
        local a, b = r.elements[1], r.elements[2]
        if element == a and e.elements[b] then return r, b end
        if element == b and e.elements[a] then return r, a end
    end
end

local SLASH_BASE = 10               -- the slash's own base damage, in place of the wand's (the fireball's)

local function slash(line, level)
    local element = Spells.element().id
    local mods = Skills.mods(player, spellTags(element))
    local base = getDamage(C.DAMAGE.wand, SLASH_BASE) * 1.7 * (1 + 0.3 * (level - 1))
    local damage = base * mods.damage
    local width = 13 * mods.area                 -- from the line, plus the enemy's own size
    local angle = math.atan2(line.y2 - line.y1, line.x2 - line.x1)
    local hit = false
    local bursts = {}                   -- dealt once the slash is through, as kills move the list
    local chains = {}                   -- likewise
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e then
            local _, d = nearest(line.x1, line.y1, line.x2, line.y2, e.x, e.y)
            if d < width + e.radius and World.sameHeight(player, e) then     -- nothing reaches across a cliff
                hit = true
                local reaction, met = reactionOn(e, element)
                if reaction then        -- both elements come off, and the hit counts as both
                    e.elements[met] = nil
                    if not next(e.elements) then e.elements = nil end
                    local both = Skills.mods(player, spellTags(element, met)).damage
                    local amplified = player.amplification or 0     -- increases, added together
                    if e.elements and e.elements.air then      -- air feeds the reaction, and is used up
                        amplified = amplified + AIR_AMPLIFICATION
                        e.elements.air = nil
                    end
                    if e.elements and not next(e.elements) then e.elements = nil end
                    local dealt = base * both * (1 + (reaction.more or 0)) * (1 + amplified)
                    if reaction.burn then
                        e.burning = { damage = dealt * reaction.burn.share, ticks = reaction.burn.time, clock = 0 }
                    end
                    if reaction.burst then
                        bursts[#bursts + 1] = { x = e.x, y = e.y, target = e, damage = dealt * reaction.burst.share,
                                                radius = reaction.burst.radius }
                    end
                    local went = { kind = "reaction", age = 0, x = e.x, y = e.y - e.radius, reaction = reaction }
                    table.insert(shown, went)
                    if reaction.chain then
                        chains[#chains + 1] = { x = e.x, y = e.y, target = e, damage = dealt * reaction.chain.share,
                                                chain = reaction.chain, element = met, other = element,
                                                shown = went }
                    end
                    if reaction.pierce then e.ignoringArmor = true end
                    damageEnemy(i, dealt, "magic", false, line.x1, line.y1)
                    e.ignoringArmor = nil
                    if reaction.freeze then     -- after its own hit, which throws nothing
                        local f = reaction.freeze
                        e.frozen = { left = f.time, share = f.share }
                        e.slowTimer = math.max(e.slowTimer or 0, f.time)
                        e.slowMult = f.slow
                    end
                else
                    Spells.afflict(e, element)
                    damageEnemy(i, damage, "magic", false, line.x1, line.y1)
                end
            end
        end
    end
    -- the explosions: every other monster near the one that went off (which had the hit)
    for _, b in ipairs(bursts) do
        for j = #enemies, 1, -1 do
            local o = enemies[j]
            if o and o ~= b.target and dist(b.x, b.y, o.x, o.y) < b.radius + o.radius and World.sameHeight(player, o) then
                damageEnemy(j, b.damage, "magic", false, b.x, b.y)
            end
        end
        Effects.hitShake(6)
    end
    -- the arcs: from the monster that went off to the nearest one it hasn't struck, and on
    for _, c in ipairs(chains) do
        local struck = { [c.target] = true }
        local x, y = c.x, c.y
        c.shown.chain = { { x, y } }
        local left = c.chain.jumps
        while left > 0 do
            local best, bestD
            for j = #enemies, 1, -1 do
                local o = enemies[j]
                if o and not struck[o] and World.sameHeight(player, o) then
                    local d = dist(x, y, o.x, o.y)
                    if d < c.chain.range + o.radius and (not bestD or d < bestD) then best, bestD = j, d end
                end
            end
            if not best then break end
            local o = enemies[best]
            struck[o] = true
            table.insert(c.shown.chain, { o.x, o.y })
            if Spells.afflicted(o, c.other) then    -- its own charge (or wet) is used up: a free jump
                o.elements[c.other] = nil
            else
                left = left - 1
            end
            Spells.afflict(o, c.element)            -- before the hit, which may kill it
            damageEnemy(best, c.damage, "magic", false, x, y)
            x, y = o.x, o.y
        end
    end
    -- thorns along the line are cut
    local length = dist(line.x1, line.y1, line.x2, line.y2)
    for at = 0, length, 36 do
        World.cut(line.x1 + (line.x2 - line.x1) * at / length, line.y1 + (line.y2 - line.y1) * at / length, width)
    end
    if hit then Effects.hitShake(4) end
    Sfx.play("swoosh", 1.5)
    table.insert(shown, { kind = "slash", age = 0, line = line, hit = hit, element = element,
                          life = SLASH_LIFE[element] or FADE_TIME })
    player.spellAngle = angle
    return true
end

local NOVA_MIN, NOVA_MAX = 30, 140      -- the circle's radius, to be a nova, and the most it reaches

-- A circle: a stroke that comes back round to where it began, all about the same distance
-- from its middle. Returns where it is and how big, or nil.
local function readCircle(points)
    local n = #points
    if n < 8 then return nil end
    local cx, cy, perimeter = 0, 0, 0
    for i, p in ipairs(points) do
        cx, cy = cx + p[1], cy + p[2]
        if i > 1 then perimeter = perimeter + dist(points[i - 1][1], points[i - 1][2], p[1], p[2]) end
    end
    cx, cy = cx / n, cy / n
    local mean = 0
    for _, p in ipairs(points) do mean = mean + dist(cx, cy, p[1], p[2]) end
    mean = mean / n
    if mean < NOVA_MIN then return nil end
    for _, p in ipairs(points) do
        local d = dist(cx, cy, p[1], p[2])
        if d < mean * 0.6 or d > mean * 1.4 then return nil end
    end
    local closed = dist(points[1][1], points[1][2], points[n][1], points[n][2]) < mean * 0.7
    local round = perimeter / (2 * math.pi * mean)      -- 1 for one lap
    if not closed or round < 0.8 or round > 1.6 then return nil end
    return { x = cx, y = cy, radius = math.min(mean, NOVA_MAX) }
end

local function nova(circle, level)
    local mods = Skills.mods(player, spellTags(nil))
    local damage = getDamage(C.DAMAGE.wand) * 2.4 * (1 + 0.3 * (level - 1)) * mods.damage
    local radius = circle.radius * (1 + 0.1 * (level - 1)) * mods.area
    local hit = false
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e and dist(circle.x, circle.y, e.x, e.y) < radius + e.radius
            and World.sameHeight(player, e) then
            hit = true
            damageEnemy(i, damage, "magic", false, circle.x, circle.y)
        end
    end
    World.cut(circle.x, circle.y, radius)
    if hit then Effects.hitShake(6) end
    Sfx.play("explosion", 1.6)
    table.insert(shown, { kind = "nova", age = 0, x = circle.x, y = circle.y, radius = radius, hit = hit })
    player.spellAngle = math.atan2(circle.y - player.y, circle.x - player.x)
    return true
end

Spells.defs = {
    slash = { name = "Slash", cooldown = 0.45, read = readLine, cast = slash, craft = 0,
              text = "Draw a straight line to cut everything along it.",
              levels = { "", "+30% damage, +15% length, recharges faster", "+60% damage, +30% length, recharges faster",
                         "+90% damage, +45% length, recharges faster" } },
    nova = { name = "Nova", cooldown = 2.2, read = readCircle, cast = nova, craft = 12,
             text = "Draw a circle to burst everything inside it.",
             levels = { "", "+30% damage, +10% wider", "+60% damage, +20% wider", "+90% damage, +30% wider" } },
}
Spells.order = { "slash", "nova" }          -- the order strokes are tried in, and the spellbook lists them

-- What the stroke is: the spell and what it read, or nil
function Spells.recognize(points)
    if #points < 2 then return nil end
    for _, id in ipairs(Spells.order) do
        if Spells.knows(id) then
            local read = Spells.defs[id].read(points, Spells.level(id))
            if read then return id, read end
        end
    end
    return nil
end

local function cooldown(id)
    return Spells.defs[id].cooldown * (1 - 0.08 * (Spells.level(id) - 1)) / player.castSpeed
end

--
-- Each step
--

-- The left button went down during a fight: the stroke begins at the cursor
function Spells.press()
    if not Spells.equipped() or Levels.frozen(player.status) then return end
    local x, y = Controls.aim()
    player.draw = { points = { { x, y } }, age = 0 }
end

local function finish(blocked)
    local stroke = player.draw
    player.draw = nil
    if blocked then return end
    local id, read = Spells.recognize(stroke.points)
    if not id then
        if #stroke.points > 2 then table.insert(shown, { kind = "fizzle", age = 0, points = stroke.points }) end
        return
    end
    if (player.spellReady[id] or 0) > 0 then        -- still recharging
        table.insert(shown, { kind = "fizzle", age = 0, points = stroke.points })
        return
    end
    if Spells.defs[id].cast(read, Spells.level(id)) ~= false then
        player.spellReady[id] = cooldown(id)
        player.spellCast = 0
        attackAnim()
    end
end

-- Nothing happens while `blocked` (rooted)
function Spells.update(dt, blocked)
    player.spellCast = (player.spellCast or CAST_TIME) + dt
    for id, left in pairs(player.spellReady or {}) do
        player.spellReady[id] = math.max(0, left - dt)
    end
    if not Spells.equipped() or Levels.frozen(player.status) then
        Spells.cancel()
        return
    end
    local stroke = player.draw
    if not stroke then return end
    stroke.age = stroke.age + dt
    local x, y = Controls.aim()
    local last = stroke.points[#stroke.points]
    if #stroke.points < MAX_POINTS and dist(last[1], last[2], x, y) >= MIN_STEP then
        table.insert(stroke.points, { x, y })
    end
    if not Controls.down("fire") then
        -- the cursor's last place counts, however short the final move
        if #stroke.points < MAX_POINTS and dist(last[1], last[2], x, y) > 0.5 then
            table.insert(stroke.points, { x, y })
        end
        finish(blocked)
    elseif blocked then
        Spells.cancel()
    end
end

-- The slashes and fizzles fade out
function Spells.updateShown(dt)
    if (player.elementShown or 0) > 0 then player.elementShown = player.elementShown - dt end
    for i = #shown, 1, -1 do
        local s = shown[i]
        s.age = s.age + dt
        local life = s.kind == "slash" and (s.life or FADE_TIME) or s.kind == "nova" and 0.5
            or s.kind == "reaction" and REACTION_TIME or FIZZLE_TIME
        if s.age >= life then table.remove(shown, i) end
    end
end

-- Holding the left button down: the Wizard can't dash
function Spells.charging()
    return Spells.equipped() and player.draw ~= nil
end

-- Less move speed while drawing
Stats.add("moveSpeed", "more", function(p)
    return p.weapon == "wand" and p.draw and MOVE_MULT - 1 or 0
end)

-- The frame and facing for the sheet: drawing, or a spell just cast
function Spells.sheetPose()
    if (player.spellCast or CAST_TIME) < CAST_TIME then return "cast1c", player.spellAngle end
    if player.draw then return "cast1a" end
    return nil
end

--
-- Looks
--

local COLORS = {        -- by skin: the magic from its edge to near its heart
    original = { { 0.2, 0.2, 0.85 }, { 0.3, 0.6, 1 }, { 0.72, 0.92, 1 } },
    druid = { { 0.1, 0.42, 0.1 }, { 0.4, 0.82, 0.2 }, { 0.85, 1, 0.55 } },
    desert_mystic = { { 0.65, 0.08, 0.35 }, { 1, 0.35, 0.6 }, { 1, 0.82, 0.8 } },
    battle_mage = { { 0.04, 0.38, 0.7 }, { 0.2, 0.82, 1 }, { 0.82, 0.98, 1 } },
}

local function colors()
    local skin = Skins.equipped("Wizard")
    return skin and COLORS[skin.id] or COLORS.original
end

-- The points of a bolt from (x1, y1) to (x2, y2): halved again and again, each middle
-- knocked sideways, so it is crooked at every size
local function crooked(random, x1, y1, x2, y2)
    local points = { { x1, y1 }, { x2, y2 } }
    local sway = math.sqrt((x2 - x1)^2 + (y2 - y1)^2) * 0.24
    for _ = 1, 4 do
        local finer = { points[1] }
        for i = 2, #points do
            local from, to = points[i - 1], points[i]
            local dx, dy = to[1] - from[1], to[2] - from[2]
            local length = math.max(0.001, math.sqrt(dx * dx + dy * dy))
            local off = (random:random() * 2 - 1) * sway
            table.insert(finer, { (from[1] + to[1]) / 2 - dy / length * off,
                                  (from[2] + to[2]) / 2 + dx / length * off })
            table.insert(finer, to)
        end
        points, sway = finer, sway * 0.55
    end
    return points
end

-- A crackle of electricity: a glow, a colored body and a white heart, thinning toward its
-- end, with `forks` smaller ones splitting off it
function lightning(random, x1, y1, x2, y2, width, alpha, palette, forks)
    local points = crooked(random, x1, y1, x2, y2)
    local layers = {
        { 7, palette[1], 0.28 }, { 3.2, palette[2], 0.85 }, { 1.2, { 1, 1, 0.97 }, 1 },
    }
    for _, layer in ipairs(layers) do
        local color = layer[2]
        love.graphics.setColor(color[1], color[2], color[3], layer[3] * alpha)
        for i = 2, #points do
            local thick = math.max(0.6, layer[1] * width * (1 - 0.75 * (i - 1) / #points))
            love.graphics.setLineWidth(thick)
            love.graphics.line(points[i - 1][1], points[i - 1][2], points[i][1], points[i][2])
            love.graphics.circle("fill", points[i][1], points[i][2], thick / 2, 8)   -- round the joints
        end
    end
    local length = math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
    for fork = 1, forks do
        local at = points[math.floor(#points * (0.25 + 0.22 * fork))]
        local a = math.atan2(y2 - y1, x2 - x1) + (fork % 2 == 0 and 1 or -1) * (0.5 + random:random() * 0.6)
        local reach = length * (0.22 + 0.18 * random:random())
        lightning(random, at[1], at[2], at[1] + math.cos(a) * reach, at[2] + math.sin(a) * reach,
            width * 0.55, alpha * 0.85, palette, 0)
    end
    love.graphics.setLineWidth(1)
end

-- A stroke as a line through its points, in the given color and width
local function trace(points, width, r, g, b, a, count)
    if #points < 2 then return end
    love.graphics.setColor(r, g, b, a)
    love.graphics.setLineWidth(width)
    local flat = {}
    for i = 1, count or #points do
        flat[#flat + 1], flat[#flat + 2] = points[i][1], points[i][2]
    end
    if #flat >= 4 then love.graphics.line(flat) end
    love.graphics.setLineWidth(1)
end

-- A blade of light from one end of a line to the other, thickest in the middle. `from` and
-- `to` are how far along it (0 to 1) the blade runs.
local function blade(line, from, to, width, r, g, b, a)
    local dx, dy = line.x2 - line.x1, line.y2 - line.y1
    local length = math.max(0.001, math.sqrt(dx * dx + dy * dy))
    local nx, ny = -dy / length * width, dx / length * width
    local ax, ay = line.x1 + dx * from, line.y1 + dy * from
    local bx, by = line.x1 + dx * to, line.y1 + dy * to
    local mx, my = (ax + bx) / 2, (ay + by) / 2
    love.graphics.setColor(r, g, b, a)
    love.graphics.polygon("fill", ax, ay, mx + nx, my + ny, bx, by, mx - nx, my - ny)
end

--
-- The slash in each element. Lightning is the blade and crackles below; the others are
-- drawn by SLASH_LOOKS. Each gets the slash, the line, how far its head has run (0 to 1),
-- where its tail is, and how far through its life it is (0 to 1). Only looks.
--

-- Each element's colors, from its edge to near its heart (lightning's come from the skin)
local ELEMENT_COLORS = {
    ground = { { 0.32, 0.22, 0.12 }, { 0.66, 0.5, 0.3 }, { 0.9, 0.8, 0.58 } },
    air    = { { 0.5, 0.72, 0.78 }, { 0.8, 0.95, 0.95 }, { 1, 1, 1 } },
    water  = { { 0.06, 0.24, 0.66 }, { 0.24, 0.56, 1 }, { 0.78, 0.93, 1 } },
    fire   = { { 0.68, 0.1, 0.03 }, { 1, 0.48, 0.1 }, { 1, 0.9, 0.45 } },
    ice    = { { 0.3, 0.55, 0.8 }, { 0.62, 0.88, 1 }, { 0.92, 0.98, 1 } },
}

local function elementColors(id)
    return ELEMENT_COLORS[id] or colors()
end

-- A point `t` (0 to 1) along a line, pushed `side` pixels to its left
local function along(line, t, side)
    local dx, dy = line.x2 - line.x1, line.y2 - line.y1
    local length = math.max(0.001, math.sqrt(dx * dx + dy * dy))
    return line.x1 + dx * t - dy / length * side, line.y1 + dy * t + dx / length * side, length
end

-- A number from 0 to 1 that is always the same for the same slash and `i`
local function steady(s, i)
    local seed = math.floor(s.line.x1 * 7 + s.line.y1 * 13 + i * 101)
    return (math.sin(seed * 12.9898) * 43758.5453) % 1
end

local SLASH_LOOKS = {}

-- Ground: the earth splits along the line and rock spikes burst up from it one after
-- another, then sink back, throwing dust
function SLASH_LOOKS.ground(s, line, head, from, life, c)
    local _, _, length = along(line, 0, 0)
    local fade = 1 - life
    -- the crack: a tight zigzag along the line, as far as the head has gone
    local flat = {}
    local steps = math.max(2, math.floor(length * head / 9))
    for i = 0, steps do
        local x, y = along(line, head * i / steps, (i == 0 or i == steps) and 0 or (steady(s, i + 200) - 0.5) * 9)
        flat[#flat + 1], flat[#flat + 2] = x, y
    end
    if #flat >= 4 then
        love.graphics.setColor(0.12, 0.08, 0.05, 0.75 * fade)
        love.graphics.setLineWidth(4)
        love.graphics.line(flat)
        love.graphics.setColor(c[1][1], c[1][2], c[1][3], 0.6 * fade)
        love.graphics.setLineWidth(1.5)
        love.graphics.line(flat)
        love.graphics.setLineWidth(1)
    end
    -- the spikes, rising as the head passes them and sinking at the end
    local count = math.max(3, math.floor(length / 20))
    for k = 1, count do
        local t = (k - 0.5) / count
        if t <= head then
            local since = s.age - t * SWEEP_TIME
            local rise = math.min(1, since / 0.07)
            local sink = math.max(0, (life - 0.6) / 0.4)
            local tall = (16 + 12 * steady(s, k)) * rise * (1 - sink)
            local wide = 6 + 4 * steady(s, k + 50)
            local x, y = along(line, t, (steady(s, k + 20) - 0.5) * 12)
            if tall > 0.5 then
                love.graphics.setColor(0, 0, 0, 0.25 * fade)
                love.graphics.ellipse("fill", x, y + 2, wide + 2, 3)
                love.graphics.setColor(c[2][1], c[2][2], c[2][3], 1)
                love.graphics.polygon("fill", x - wide, y, x + wide, y, x + wide * 0.2, y - tall)
                love.graphics.setColor(c[3][1], c[3][2], c[3][3], 1)         -- its lit side
                love.graphics.polygon("fill", x - wide, y, x - wide * 0.1, y, x + wide * 0.2, y - tall)
                love.graphics.setColor(c[1][1], c[1][2], c[1][3], 1)
                love.graphics.polygon("line", x - wide, y, x + wide, y, x + wide * 0.2, y - tall)
            end
            -- a puff of dust where it broke through
            if since > 0 and since < 0.3 then
                local puff = since / 0.3
                love.graphics.setColor(c[3][1], c[3][2], c[3][3], 0.35 * (1 - puff))
                love.graphics.circle("fill", x - 8 * puff, y - 2, 4 + 8 * puff)
                love.graphics.circle("fill", x + 8 * puff, y - 1, 3 + 7 * puff)
            end
        end
    end
end

-- Air: gusts sweeping along the line, each streak swaying as it goes, with curls of wind
-- spinning off it
function SLASH_LOOKS.air(s, line, head, from, life, c)
    local fade = 1 - life
    local _, _, length = along(line, 0, 0)
    for j = 1, 4 do
        local offset = (j - 2.5) * 7
        local phase = s.age * 14 + j * 1.7
        local flat = {}
        local steps = 24
        for i = 0, steps do
            local t = from + (head - from) * i / steps
            local x, y = along(line, t, offset + math.sin(t * length / 22 + phase) * 5)
            flat[#flat + 1], flat[#flat + 2] = x, y
        end
        if #flat >= 4 then
            local col = c[1 + j % 3]
            love.graphics.setColor(col[1], col[2], col[3], (j % 2 == 0 and 0.9 or 0.6) * fade)
            love.graphics.setLineWidth(j % 2 == 0 and 3 or 2)
            love.graphics.line(flat)
        end
    end
    -- curls
    local curls = math.max(2, math.floor(length / 60))
    for k = 1, curls do
        local t = (k - 0.4) / curls
        if t <= head and t >= from then
            local x, y = along(line, t, (k % 2 == 0 and 1 or -1) * 10)
            local spin = s.age * 18 * (k % 2 == 0 and 1 or -1)
            local r = 5 + 5 * math.min(1, (s.age - t * SWEEP_TIME) * 6)
            love.graphics.setColor(c[3][1], c[3][2], c[3][3], 0.8 * fade)
            love.graphics.setLineWidth(2)
            love.graphics.arc("line", "open", x, y, r, spin, spin + math.pi * 1.4)
            love.graphics.arc("line", "open", x, y, r * 0.5, spin + math.pi, spin + math.pi * 2.2)
        end
    end
    love.graphics.setLineWidth(1)
end

-- Water: a wave rolls along the line, a foamy crest riding its body, spraying droplets
-- that arc and fall
function SLASH_LOOKS.water(s, line, head, from, life, c)
    local fade = 1 - life
    local _, _, length = along(line, 0, 0)
    blade(line, from, head, 14 * fade + 3, c[1][1], c[1][2], c[1][3], 0.45 * fade)
    blade(line, from, head, 8 * fade + 2, c[2][1], c[2][2], c[2][3], 0.85 * fade)
    -- the crest: a rippling white line on the body
    local flat = {}
    for i = 0, 30 do
        local t = from + (head - from) * i / 30
        local x, y = along(line, t, math.sin(t * length / 14 - s.age * 20) * 3)
        flat[#flat + 1], flat[#flat + 2] = x, y
    end
    if #flat >= 4 then
        love.graphics.setColor(c[3][1], c[3][2], c[3][3], 0.95 * fade)
        love.graphics.setLineWidth(2)
        love.graphics.line(flat)
        love.graphics.setLineWidth(1)
    end
    -- droplets thrown up and falling, and bubbles of foam
    for i = 1, 18 do
        local t = steady(s, i) * head
        local since = s.age - t * SWEEP_TIME
        if since > 0 then
            local side = (steady(s, i + 40) - 0.5) * 2
            local x, y = along(line, t, side * (6 + since * 70))
            y = y - since * 90 + since * since * 260       -- up, then down
            love.graphics.setColor(c[3 - i % 2][1], c[3 - i % 2][2], c[3 - i % 2][3], 0.9 * fade)
            love.graphics.circle("fill", x, y, 1.5 + steady(s, i + 80) * 1.5)
        end
    end
end

-- Fire: the line burns, a trail of flames licking up from it and flickering, with embers
-- drifting up and away
function SLASH_LOOKS.fire(s, line, head, from, life, c)
    local fade = 1 - life
    local _, _, length = along(line, 0, 0)
    blade(line, from, head, 12 * fade + 3, c[1][1], c[1][2], c[1][3], 0.4 * fade)
    blade(line, from, head, 5 * fade + 1, c[2][1], c[2][2], c[2][3], 0.8 * fade)
    local count = math.max(4, math.floor(length / 12))
    local flicker = math.floor(s.age * 30)
    for k = 1, count do
        local t = (k - 0.5) / count
        if t <= head then
            local since = s.age - t * SWEEP_TIME
            local grow = math.min(1, since / 0.06)
            local jitter = love.math.newRandomGenerator(flicker * 31 + k):random()
            local tall = (16 + 12 * steady(s, k) + 5 * jitter) * grow * fade
            local wide = 5 + 2 * steady(s, k + 30)
            local x, y = along(line, t, (steady(s, k + 60) - 0.5) * 8)
            if tall > 0.5 then
                local lean = (jitter - 0.5) * 4
                for layer = 1, 3 do         -- red outside, orange, a yellow heart
                    local scale = 1 - (layer - 1) * 0.3
                    local col = c[layer]
                    love.graphics.setColor(col[1], col[2], col[3], (layer == 1 and 0.75 or 0.95) * math.min(1, fade * 1.6))
                    love.graphics.ellipse("fill", x, y - 2, wide * scale, wide * 0.8 * scale)
                    love.graphics.polygon("fill", x - wide * scale, y - 2, x + wide * scale, y - 2,
                        x + lean, y - 2 - tall * scale)
                end
            end
        end
    end
    -- embers
    for i = 1, 16 do
        local t = steady(s, i + 120) * head
        local since = s.age - t * SWEEP_TIME
        if since > 0 then
            local x, y = along(line, t, (steady(s, i + 140) - 0.5) * 16)
            x = x + math.sin(since * 9 + i) * 4
            y = y - since * (40 + 40 * steady(s, i + 160))
            local col = c[2 + i % 2]
            love.graphics.setColor(col[1], col[2], col[3], fade)
            love.graphics.rectangle("fill", x - 1.5, y - 1.5, 3, 3)
        end
    end
end

-- Ice: frost spreads along the line and shards of ice grow out of it at angles, glinting,
-- then shatter into pieces that scatter and melt away
function SLASH_LOOKS.ice(s, line, head, from, life, c)
    local fade = 1 - life
    local _, _, length = along(line, 0, 0)
    -- the frost under it
    blade(line, 0, head, 9 * math.min(1, fade * 1.5) + 2, c[1][1], c[1][2], c[1][3], 0.35 * fade)
    blade(line, 0, head, 3 * fade + 1, c[3][1], c[3][2], c[3][3], 0.7 * fade)
    local angle = math.atan2(line.y2 - line.y1, line.x2 - line.x1)
    local count = math.max(4, math.floor(length / 16))
    local shatter = math.max(0, (life - 0.62) / 0.38)       -- the last part of its life
    for k = 1, count do
        local t = (k - 0.5) / count
        if t <= head then
            local since = s.age - t * SWEEP_TIME
            local grow = math.min(1, since / 0.09)
            local x, y = along(line, t, (steady(s, k + 300) - 0.5) * 8)
            local a = angle + (k % 2 == 0 and 1 or -1) * (0.6 + 0.5 * steady(s, k + 320)) - math.pi / 2 * 0.3
            local long = (16 + 14 * steady(s, k + 340)) * grow
            local wide = 4 + 2 * steady(s, k + 360)
            if shatter == 0 then
                -- a shard: a long thin diamond from the line outward, lit on one side
                local tx, ty = x + math.cos(a) * long, y + math.sin(a) * long
                local mx, my = x + math.cos(a) * long * 0.35, y + math.sin(a) * long * 0.35
                local nx, ny = -math.sin(a) * wide, math.cos(a) * wide
                love.graphics.setColor(c[2][1], c[2][2], c[2][3], 0.9)
                love.graphics.polygon("fill", x, y, mx + nx, my + ny, tx, ty, mx - nx, my - ny)
                love.graphics.setColor(c[3][1], c[3][2], c[3][3], 0.95)
                love.graphics.polygon("fill", x, y, mx + nx, my + ny, tx, ty)
                love.graphics.setColor(c[1][1], c[1][2], c[1][3], 1)
                love.graphics.polygon("line", x, y, mx + nx, my + ny, tx, ty, mx - nx, my - ny)
                -- a glint running up it
                local glint = (s.age * 3 + steady(s, k + 380)) % 1
                love.graphics.setColor(1, 1, 1, 0.9 * (1 - glint))
                love.graphics.circle("fill", x + (tx - x) * glint, y + (ty - y) * glint, 1.5)
            else
                -- shattered: pieces flying out from where it stood, falling and fading
                for piece = 1, 3 do
                    local pa = a + (piece - 2) * 0.9 + steady(s, k * 3 + piece) * 0.6
                    local out = long * 0.4 + shatter * (30 + 25 * steady(s, k * 5 + piece))
                    local px = x + math.cos(pa) * out
                    local py = y + math.sin(pa) * out + shatter * shatter * 20
                    local size = (2 + 2 * steady(s, k * 7 + piece)) * (1 - shatter * 0.5)
                    local col = c[1 + piece % 3]
                    love.graphics.setColor(col[1], col[2], col[3], 1 - shatter)
                    love.graphics.polygon("fill", px, py - size, px + size * 0.7, py, px, py + size, px - size * 0.7, py)
                end
            end
        end
    end
    -- a cold mist hanging over it
    for i = 1, 6 do
        local t = steady(s, i + 400) * head
        local x, y = along(line, t, (steady(s, i + 420) - 0.5) * 20)
        love.graphics.setColor(c[3][1], c[3][2], c[3][3], 0.06 * fade)
        love.graphics.circle("fill", x, y - s.age * 10, 8 + s.age * 20)
    end
end

-- Under everyone: the stroke being drawn, the slashes and the failed strokes
function Spells.drawGround()
    local palette = colors()
    local stroke = Spells.equipped() and player.draw
    if stroke then
        local tint = elementColors(Spells.element().id)       -- the stroke takes the element's colors
        local ready = Spells.recognize(stroke.points) ~= nil
        local glow = tint[ready and 2 or 1]
        local pulse = 0.75 + 0.25 * math.sin(love.timer.getTime() * 16)
        trace(stroke.points, 9, glow[1], glow[2], glow[3], ready and 0.28 or 0.16)     -- a glow
        trace(stroke.points, 3.5, glow[1], glow[2], glow[3], 0.9 * pulse)
        trace(stroke.points, 1.5, 1, 1, 1, ready and 0.95 or 0.45)
        local tip = stroke.points[#stroke.points]
        love.graphics.setColor(tint[3][1], tint[3][2], tint[3][3], 0.9)
        love.graphics.circle("fill", tip[1], tip[2], 4, 10)
    end
    for _, s in ipairs(shown) do
        if s.kind == "reaction" then
            -- drawn over the monsters, in Spells.drawReactions
        elseif s.kind == "fizzle" then
            local fade = 1 - s.age / FIZZLE_TIME
            trace(s.points, 2, 0.7, 0.7, 0.75, 0.5 * fade)
        elseif s.kind == "nova" then
            local t = s.age / 0.5
            local grown = 1 - (1 - math.min(1, t * 3)) ^ 2        -- out to the edge fast, then fading
            local fade = 1 - t
            local r = s.radius * grown
            love.graphics.setColor(palette[1][1], palette[1][2], palette[1][3], 0.3 * fade)
            love.graphics.circle("fill", s.x, s.y, r)
            love.graphics.setLineWidth(9 * fade + 1)
            love.graphics.setColor(palette[2][1], palette[2][2], palette[2][3], 0.85 * fade)
            love.graphics.circle("line", s.x, s.y, r)
            love.graphics.setLineWidth(3 * fade + 0.5)
            love.graphics.setColor(1, 1, 0.97, fade)
            love.graphics.circle("line", s.x, s.y, r)
            love.graphics.setLineWidth(1)
            local flicker = math.floor(s.age * 40)
            for i = 1, 7 do         -- crackles running out to the edge
                local random = love.math.newRandomGenerator(flicker * 13 + i)
                local a = i * 2 * math.pi / 7 + random:random() * 0.5
                lightning(random, s.x, s.y, s.x + math.cos(a) * r, s.y + math.sin(a) * r, 0.5, fade * 0.8, palette, 0)
            end
        elseif SLASH_LOOKS[s.element] then
            local life = math.min(1, s.age / s.life)
            local head = math.min(1, s.age / SWEEP_TIME)
            local from = math.max(0, (life - 0.45) / 0.55) * head   -- the tail follows late
            SLASH_LOOKS[s.element](s, s.line, head, from, life, elementColors(s.element))
        else
            local line = s.line
            local head = math.min(1, s.age / SWEEP_TIME)          -- the bright head runs out first
            local fade = 1 - math.max(0, (s.age - SWEEP_TIME) / (FADE_TIME - SWEEP_TIME))
            local tail = math.max(0, 1 - (s.age / FADE_TIME) * 1.6) -- ...and the tail catches up
            local from = 1 - tail < head and (1 - tail) * head or 0
            blade(line, from, head, 16 * fade + 2, palette[1][1], palette[1][2], palette[1][3], 0.35 * fade)
            blade(line, from, head, 9 * fade + 1, palette[2][1], palette[2][2], palette[2][3], 0.85 * fade)
            blade(line, from, head, 3.5 * fade + 0.5, 1, 1, 0.97, fade)
            local flicker = math.floor(s.age * 40)      -- a new shape each flicker
            for i = 1, 2 do
                local random = love.math.newRandomGenerator(flicker * 17 + i)
                local a = (i - 0.5) / 2 * head
                local b = math.min(1, a + 0.35)
                lightning(random, line.x1 + (line.x2 - line.x1) * a, line.y1 + (line.y2 - line.y1) * a,
                    line.x1 + (line.x2 - line.x1) * b, line.y1 + (line.y2 - line.y1) * b,
                    0.5, fade * 0.8, palette, 1)
            end
            if s.hit then       -- sparks thrown off the cut
                for i = 1, 14 do
                    local t = (i * 0.618) % 1 * head
                    local spread = (s.age * 90 + i * 7) * (i % 2 == 0 and 1 or -1) * 0.5
                    local dx, dy = line.x2 - line.x1, line.y2 - line.y1
                    local length = math.max(0.001, math.sqrt(dx * dx + dy * dy))
                    local c = palette[2 + i % 2]
                    love.graphics.setColor(c[1], c[2], c[3], fade)
                    love.graphics.rectangle("fill", line.x1 + dx * t - dy / length * spread - 2,
                        line.y1 + dy * t + dx / length * spread - 2, 4, 4)
                end
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Over the Wizard: a bar for each spell still recharging, and the element just turned to
function Spells.draw(font)
    if not Spells.equipped() then return end
    drawElementName(font)
    local row = 0
    for _, id in ipairs(Spells.order) do
        local left = (player.spellReady or {})[id] or 0
        if left > 0 and Spells.knows(id) then
            local w, h = 40, 5
            local x, y = player.x - w / 2, player.y + 28 + row * 8
            love.graphics.setColor(0, 0, 0, 0.7)
            love.graphics.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
            local c = colors()[id == "slash" and 2 or 3]
            love.graphics.setColor(c[1], c[2], c[3], 0.9)
            love.graphics.rectangle("fill", x, y, w * (1 - left / cooldown(id)), h)
            row = row + 1
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

--
-- Elements
--

-- Clockwise round the wheel from the top. Lightning first: the slash is a bolt.
Spells.ELEMENTS = {
    { id = "lightning", name = "Lightning", color = { 0.55, 0.82, 1 } },
    { id = "ground",    name = "Ground",    color = { 0.78, 0.6, 0.36 } },
    { id = "air",       name = "Air",       color = { 0.82, 0.95, 0.9 } },
    { id = "water",     name = "Water",     color = { 0.3, 0.55, 1 } },
    { id = "fire",      name = "Fire",      color = { 1, 0.5, 0.2 } },
    { id = "ice",       name = "Ice",       color = { 0.65, 0.92, 1 } },
}
-- Not an element, but drawn over a monster as one while a freezeburn burns it
local FREEZEBURN = { id = "freezeburn", name = "Freezeburn", color = { 0.85, 0.7, 0.9 } }
local FROZEN = { id = "frozen", name = "Frozen", color = { 0.6, 0.9, 1 } }       -- likewise, while frozen
local NAME_TIME = 1.2               -- the new element's name shows over the Wizard this long

-- The Wizard's element right now, an entry of Spells.ELEMENTS
function Spells.element()
    return Spells.ELEMENTS[player.element or 1]
end

-- Turning to element `index` (the step after the wheel let it go)
function Spells.setElement(index)
    if not Spells.ELEMENTS[index] or index == player.element then return end
    player.element = index
    player.elementShown = NAME_TIME     -- only looks
end

-- The element wheel. Hold the right button and it opens at the mouse, the elements in a
-- ring; move the mouse toward one and let go to take it. Nothing is chosen until the mouse
-- has moved WHEEL_DEAD from where it opened, so a stray click changes nothing. The fight
-- goes on meanwhile.
-- It is this computer's alone: only the element chosen is noted with the controls.
local WHEEL_RADIUS = 78             -- out to the middle of each element's place
local WHEEL_DEAD = 40               -- the mouse must move this far from the middle to choose
local WHEEL_OPENING = 0.12          -- seconds to grow to its size
local wheel                         -- { x, y, opened } while it is held

function Spells.wheelOpen()
    return wheel ~= nil
end

-- Opens the wheel centred near (x, y), kept on the screen
function Spells.openWheel(x, y)
    local room, w, h = WHEEL_RADIUS + 36, love.graphics.getDimensions()
    wheel = {
        x = math.max(room, math.min(w - room, x)),
        y = math.max(room, math.min(h - room - 30, y)),        -- the name goes beneath
        opened = love.timer.getTime(),
    }
end

-- The element the mouse at (mx, my) points to, or nil inside the middle. The first is at
-- the top, the rest clockwise.
local function wheelChoice(mx, my)
    local dx, dy = mx - wheel.x, my - wheel.y
    if dx * dx + dy * dy < WHEEL_DEAD * WHEEL_DEAD then return nil end
    local n, step = #Spells.ELEMENTS, 2 * math.pi / #Spells.ELEMENTS
    local turn = (math.atan2(dy, dx) + math.pi / 2 + step / 2) % (2 * math.pi)
    return math.floor(turn / step) % n + 1
end

-- Lets go of the wheel. Returns the element chosen, if it is not the one held already.
function Spells.closeWheel(mx, my)
    if not wheel then return nil end
    local index = mx and wheelChoice(mx, my)
    wheel = nil
    if index and index ~= (player.element or 1) then return index end
end

local function wheelPlace(index, grow)
    local a = -math.pi / 2 + (index - 1) * 2 * math.pi / #Spells.ELEMENTS
    return wheel.x + math.cos(a) * WHEEL_RADIUS * grow, wheel.y + math.sin(a) * WHEEL_RADIUS * grow
end

-- Draws the wheel, if it is open, over the fight
function Spells.drawWheel(font)
    if not wheel then return end
    local g = love.graphics
    local grow = math.min(1, (love.timer.getTime() - wheel.opened) / WHEEL_OPENING)
    grow = 1 - (1 - grow) * (1 - grow)                  -- eases out
    local mx, my = love.mouse.getPosition()
    local hover, current = wheelChoice(mx, my), player.element or 1

    g.setColor(0, 0, 0, 0.45 * grow)                    -- a dark disc, the fight showing through
    g.circle("fill", wheel.x, wheel.y, (WHEEL_RADIUS + 34) * grow)
    g.setColor(1, 1, 1, 0.18 * grow)
    g.setLineWidth(2)
    g.circle("line", wheel.x, wheel.y, WHEEL_RADIUS * grow)
    g.setColor(1, 1, 1, (hover and 0.12 or 0.3) * grow)    -- how far to move before choosing
    g.setLineWidth(1)
    g.circle("line", wheel.x, wheel.y, WHEEL_DEAD * grow)
    if hover then                                       -- a pointer from the middle
        local hx, hy = wheelPlace(hover, grow)
        local c = Spells.ELEMENTS[hover].color
        g.setColor(c[1], c[2], c[3], 0.5 * grow)
        g.setLineWidth(3)
        local dx, dy = hx - wheel.x, hy - wheel.y
        local len = math.sqrt(dx * dx + dy * dy)
        if len > 0 then
            g.line(wheel.x + dx / len * 14, wheel.y + dy / len * 14, hx - dx / len * 30, hy - dy / len * 30)
        end
    end
    g.setLineWidth(1)

    for i, e in ipairs(Spells.ELEMENTS) do
        local x, y = wheelPlace(i, grow)
        local on = i == hover
        local r = (on and 28 or 22) * grow
        g.setColor(0.08, 0.08, 0.12, 0.9 * grow)
        g.circle("fill", x, y, r)
        local c = e.color
        g.setColor(c[1], c[2], c[3], (on and 1 or 0.45) * grow)
        g.setLineWidth(on and 3 or 2)
        g.circle("line", x, y, r)
        g.setLineWidth(1)
        Spells.drawElementIcon(e, x, y, (on and 30 or 22) * grow, (on or i == current) and grow or 0.6 * grow)
        if i == current then                            -- the one held now: a little mark beneath
            g.setColor(1, 1, 1, 0.9 * grow)
            g.circle("fill", x, y + r + 6, 3)
        end
    end

    if font and grow >= 1 then                          -- the name beneath, the Wizard left clear
        local e = Spells.ELEMENTS[hover or current]
        local w = font:getWidth(e.name)
        g.setFont(font)
        local tx, ty = wheel.x - w / 2, wheel.y + WHEEL_RADIUS + 36
        g.setColor(0, 0, 0, 1)
        g.print(e.name, tx + 1, ty + 1)
        local c = e.color
        g.setColor(c[1], c[2], c[3], hover and 1 or 0.6)
        g.print(e.name, tx, ty)
    end
    g.setColor(1, 1, 1, 1)
end

-- A little picture of an element, about `size` across, centred on (x, y)
function Spells.drawElementIcon(element, x, y, size, alpha)
    local c, s = element.color, size / 2
    local g = love.graphics
    g.setColor(0, 0, 0, 0.55 * (alpha or 1))
    g.circle("fill", x, y, s + 2)
    g.setColor(c[1], c[2], c[3], alpha or 1)
    g.setLineWidth(math.max(1, size / 10))
    if element.id == "lightning" then           -- a bolt
        g.polygon("fill", x + 0.15 * s, y - 0.85 * s, x - 0.5 * s, y + 0.1 * s, x - 0.02 * s, y + 0.1 * s,
            x - 0.2 * s, y + 0.85 * s, x + 0.5 * s, y - 0.15 * s, x + 0.02 * s, y - 0.15 * s)
    elseif element.id == "ground" then          -- a rock on the ground
        g.polygon("fill", x - 0.7 * s, y + 0.55 * s, x - 0.35 * s, y - 0.35 * s, x + 0.1 * s, y - 0.6 * s,
            x + 0.6 * s, y - 0.1 * s, x + 0.7 * s, y + 0.55 * s)
    elseif element.id == "air" then             -- gusts: one curling up, one down, a short one between
        local r = 0.22 * s
        g.line(x - 0.7 * s, y - 0.3 * s, x + 0.25 * s, y - 0.3 * s)
        g.arc("line", "open", x + 0.25 * s, y - 0.3 * s - r, r, math.pi / 2, -math.pi)
        g.line(x - 0.45 * s, y + 0.35 * s, x + 0.35 * s, y + 0.35 * s)
        g.arc("line", "open", x + 0.35 * s, y + 0.35 * s + r, r, -math.pi / 2, math.pi)
        g.line(x - 0.8 * s, y + 0.03 * s, x - 0.05 * s, y + 0.03 * s)
    elseif element.id == "water" then           -- a drop
        g.circle("fill", x, y + 0.25 * s, 0.5 * s)
        g.polygon("fill", x, y - 0.85 * s, x - 0.46 * s, y + 0.1 * s, x + 0.46 * s, y + 0.1 * s)
    elseif element.id == "fire" then            -- a flame, hotter at its heart
        g.ellipse("fill", x, y + 0.3 * s, 0.5 * s, 0.45 * s)
        g.polygon("fill", x, y - 0.85 * s, x - 0.48 * s, y + 0.2 * s, x + 0.48 * s, y + 0.2 * s)
        g.setColor(1, 0.9, 0.4, alpha or 1)
        g.ellipse("fill", x, y + 0.4 * s, 0.22 * s, 0.25 * s)
    elseif element.id == "frozen" then          -- a block of ice, with a glint
        g.rectangle("fill", x - 0.7 * s, y - 0.7 * s, 1.4 * s, 1.4 * s, 0.2 * s)
        g.setColor(1, 1, 1, alpha or 1)
        g.line(x - 0.4 * s, y - 0.1 * s, x - 0.1 * s, y - 0.4 * s)
        g.line(x - 0.35 * s, y + 0.3 * s, x + 0.3 * s, y - 0.35 * s)
    elseif element.id == "freezeburn" then      -- a flame on one side, frost on the other
        g.setColor(1, 0.5, 0.2, alpha or 1)
        g.arc("fill", x, y, 0.8 * s, math.pi / 2, 3 * math.pi / 2)
        g.setColor(0.65, 0.92, 1, alpha or 1)
        g.arc("fill", x, y, 0.8 * s, -math.pi / 2, math.pi / 2)
        g.setColor(1, 1, 1, alpha or 1)
        g.line(x, y - 0.8 * s, x, y + 0.8 * s)
    elseif element.id == "ice" then             -- a snowflake: six arms, each with a fork
        for arm = 0, 5 do
            local a = arm * math.pi / 3 - math.pi / 2
            local ex, ey = x + math.cos(a) * 0.8 * s, y + math.sin(a) * 0.8 * s
            g.line(x, y, ex, ey)
            local mx, my = x + math.cos(a) * 0.5 * s, y + math.sin(a) * 0.5 * s
            for side = -1, 1, 2 do
                local b = a + side * 0.7
                g.line(mx, my, mx + math.cos(b) * 0.25 * s, my + math.sin(b) * 0.25 * s)
            end
        end
    end
    g.setLineWidth(1)
end

-- The element on the HUD, its picture and name, right-aligned to `right` at `y`
function Spells.drawElementHud(font, right, y)
    if not Spells.equipped() then return end
    local e = Spells.element()
    local w = font:getWidth(e.name)
    Spells.drawElementIcon(e, right - w - 14, y + font:getHeight() / 2, 16)
    love.graphics.setFont(font)
    love.graphics.setColor(0, 0, 0, 1)
    love.graphics.print(e.name, right - w + 1, y + 1)
    love.graphics.setColor(e.color[1], e.color[2], e.color[3], 1)
    love.graphics.print(e.name, right - w, y)
    love.graphics.setColor(1, 1, 1, 1)
end

-- The elements on monster e, as small pictures in a row centred over its health bar at
-- (x, bottom). One about to wear off blinks.
function Spells.drawAfflictions(e, x, bottom)
    if not e.elements and not e.burning and not e.frozen then return end
    local list = {}
    for _, element in ipairs(Spells.ELEMENTS) do       -- always in the wheel's order
        if e.elements and e.elements[element.id] then list[#list + 1] = element end
    end
    if e.burning then list[#list + 1] = FREEZEBURN end
    if e.frozen then list[#list + 1] = FROZEN end
    local size, gap = 10, 3
    local left = x - (#list * (size + 4) + (#list - 1) * gap) / 2 + (size + 4) / 2
    for i, element in ipairs(list) do
        local remaining = element == FREEZEBURN and (e.burning.ticks - e.burning.clock)
            or element == FROZEN and e.frozen.left or e.elements[element.id]
        local alpha = 1
        if remaining < 0.6 then alpha = 0.35 + 0.65 * math.abs(math.sin(remaining * 14)) end
        local ix, iy = left + (i - 1) * (size + 4 + gap), bottom - size / 2 - 3
        Spells.drawElementIcon(element, ix, iy, size, alpha)
        if element.id == "ground" and (e.groundStacks or 0) > 1 then     -- its stacks, small, at its corner
            local font = love.graphics.getFont()
            local text = tostring(e.groundStacks)
            local scale = 0.6
            local tx = ix + size / 2 + 1 - font:getWidth(text) * scale / 2
            local ty = iy + size / 2 - font:getHeight() * scale + 2
            love.graphics.setColor(0, 0, 0, alpha)
            love.graphics.print(text, tx + 1, ty + 1, 0, scale)
            love.graphics.setColor(1, 1, 1, alpha)
            love.graphics.print(text, tx, ty, 0, scale)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- A reaction going off: a puff of steam, for a boil, and its name rising over the monster
function Spells.drawReactions(font)
    for _, s in ipairs(shown) do
        if s.kind == "reaction" then
            local t = s.age / REACTION_TIME
            local fade = 1 - t
            local id = s.reaction.id
            if id == "boil" then            -- steam: puffs swelling as they rise and drift apart
                for i = 1, 7 do
                    local random = love.math.newRandomGenerator(i * 31 + math.floor(s.x))
                    local a = (i / 7) * 2 * math.pi + random:random()
                    local spread = 6 + 22 * t
                    local px = s.x + math.cos(a) * spread
                    local py = s.y + 6 + math.sin(a) * spread * 0.5 - 26 * t * (0.6 + random:random() * 0.6)
                    love.graphics.setColor(0.92, 0.95, 1, 0.55 * fade)
                    love.graphics.circle("fill", px, py, (5 + 7 * t) * (0.7 + random:random() * 0.5))
                end
            elseif id == "combustion" then  -- a flash, and a ring out to the edge of the blast
                local r = s.reaction.burst.radius
                local grown = 1 - (1 - math.min(1, t * 4)) ^ 2
                local cy = s.y + 10
                love.graphics.setColor(1, 0.85, 0.4, 0.45 * math.max(0, 1 - t * 3))
                love.graphics.circle("fill", s.x, cy, r * grown)
                love.graphics.setLineWidth(6 * fade + 1)
                love.graphics.setColor(1, 0.55, 0.15, 0.9 * fade)
                love.graphics.circle("line", s.x, cy, r * grown)
                love.graphics.setLineWidth(2)
                love.graphics.setColor(0.7, 0.88, 1, fade)
                for i = 1, 6 do             -- sparks of lightning thrown out
                    local random = love.math.newRandomGenerator(i * 17 + math.floor(s.x))
                    local a = i * math.pi / 3 + random:random()
                    local r1, r2 = r * grown * 0.4, r * grown * (0.8 + random:random() * 0.3)
                    love.graphics.line(s.x + math.cos(a) * r1, cy + math.sin(a) * r1,
                        s.x + math.cos(a + 0.2) * (r1 + r2) / 2, cy + math.sin(a + 0.2) * (r1 + r2) / 2,
                        s.x + math.cos(a) * r2, cy + math.sin(a) * r2)
                end
                love.graphics.setLineWidth(1)
            elseif id == "freeze" then      -- shards of frost bursting out
                love.graphics.setColor(0.75, 0.95, 1, fade)
                for i = 1, 8 do
                    local a = i * math.pi / 4
                    local r1, r2 = 6 + 20 * t, 14 + 26 * t
                    love.graphics.polygon("fill", s.x + math.cos(a) * r2, s.y + 10 + math.sin(a) * r2 * 0.7,
                        s.x + math.cos(a + 0.15) * r1, s.y + 10 + math.sin(a + 0.15) * r1 * 0.7,
                        s.x + math.cos(a - 0.15) * r1, s.y + 10 + math.sin(a - 0.15) * r1 * 0.7)
                end
            elseif id == "electrocute" then     -- a jagged bolt along the chain, flickering
                local points = s.chain or {}
                for k = 2, #points do
                    local ax, ay, bx, by = points[k - 1][1], points[k - 1][2], points[k][1], points[k][2]
                    local random = love.math.newRandomGenerator(k * 13 + math.floor(s.age * 30))
                    local zig = { ax, ay }
                    local nx, ny = -(by - ay), bx - ax
                    local len = math.max(1, math.sqrt(nx * nx + ny * ny))
                    for step = 1, 4 do
                        local f = step / 5
                        local off = (random:random() - 0.5) * 18
                        zig[#zig + 1] = ax + (bx - ax) * f + nx / len * off
                        zig[#zig + 1] = ay + (by - ay) * f + ny / len * off
                    end
                    zig[#zig + 1], zig[#zig + 2] = bx, by
                    love.graphics.setLineWidth(5)
                    love.graphics.setColor(0.35, 0.6, 1, 0.45 * fade)
                    love.graphics.line(zig)
                    love.graphics.setLineWidth(2)
                    love.graphics.setColor(0.85, 0.95, 1, fade)
                    love.graphics.line(zig)
                end
                love.graphics.setLineWidth(1)
                love.graphics.setColor(0.6, 0.85, 1, 0.5 * fade)       -- a crackle round the one that went off
                love.graphics.circle("line", s.x, s.y + 10, 10 + 12 * t)
            elseif id == "shatter" then     -- jagged shards flying apart, with a flash
                love.graphics.setColor(1, 1, 1, 0.6 * math.max(0, 1 - t * 4))
                love.graphics.circle("fill", s.x, s.y + 10, 16)
                for i = 1, 10 do
                    local random = love.math.newRandomGenerator(i * 23 + math.floor(s.x))
                    local a = i * math.pi / 5 + random:random() * 0.4
                    local r = 4 + (30 + random:random() * 16) * (1 - (1 - t) ^ 2)
                    local px, py = s.x + math.cos(a) * r, s.y + 10 + math.sin(a) * r * 0.7 + 18 * t * t
                    local sz = 3 + random:random() * 3
                    love.graphics.setColor(0.8, 0.95, 1, fade)
                    love.graphics.polygon("fill", px + math.cos(a) * sz * 1.6, py + math.sin(a) * sz * 1.6,
                        px + math.cos(a + 2.2) * sz, py + math.sin(a + 2.2) * sz,
                        px + math.cos(a - 2.2) * sz, py + math.sin(a - 2.2) * sz)
                end
            elseif id == "freezeburn" then  -- frost and embers swirling round it
                for i = 1, 10 do
                    local a = i * math.pi / 5 + t * 5
                    local r = 10 + 14 * t
                    if i % 2 == 0 then love.graphics.setColor(1, 0.55, 0.2, fade)
                    else love.graphics.setColor(0.7, 0.93, 1, fade) end
                    love.graphics.circle("fill", s.x + math.cos(a) * r, s.y + 10 + math.sin(a) * r * 0.6, 2.5)
                end
            end
            if font then
                love.graphics.setFont(font)
                local name = s.reaction.name
                local w = font:getWidth(name)
                local y = s.y - 24 - 18 * t
                local c = s.reaction.text
                love.graphics.setColor(0, 0, 0, fade)
                love.graphics.print(name, s.x - w / 2 + 1, y + 1)
                love.graphics.setColor(c[1], c[2], c[3], fade)
                love.graphics.print(name, s.x - w / 2, y)
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Over the Wizard, just after turning: the new element's name, rising and fading
function drawElementName(font)        -- declared at the top, as Spells.draw is above
    local left = player.elementShown or 0
    if left <= 0 or not font or wheel then return end
    local e = Spells.element()
    local alpha = math.min(1, left / 0.4)
    local y = player.y - 52 - (NAME_TIME - left) * 12
    local w = font:getWidth(e.name)
    love.graphics.setFont(font)
    Spells.drawElementIcon(e, player.x - w / 2 - 12, y + font:getHeight() / 2, 14, alpha)
    love.graphics.setColor(0, 0, 0, alpha)
    love.graphics.print(e.name, player.x - w / 2 + 1, y + 1)
    love.graphics.setColor(e.color[1], e.color[2], e.color[3], alpha)
    love.graphics.print(e.name, player.x - w / 2, y)
    love.graphics.setColor(1, 1, 1, 1)
end

-- What is under way for one hero (see heroes.lua)
function Spells.export()
    return { shown }
end

function Spells.import(s)
    shown = s[1]
end

function Spells.fresh()
    return {}
end

return Spells
