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

local damageEnemy, getDamage, attackAnim    -- from main.lua
local lightning                     -- draws a crackle (see below)
local shown = {}                    -- what is on screen: slashes, and strokes that fizzled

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
    player.spellReady = {}
    player.spellCast = CAST_TIME
    shown = {}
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

local function slash(line, level)
    local mods = Skills.mods(player, "basic")
    local damage = getDamage(C.DAMAGE.wand) * 1.7 * (1 + 0.3 * (level - 1)) * mods.damage
    local width = 13 * mods.area                 -- from the line, plus the enemy's own size
    local angle = math.atan2(line.y2 - line.y1, line.x2 - line.x1)
    local hit = false
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e then
            local _, d = nearest(line.x1, line.y1, line.x2, line.y2, e.x, e.y)
            if d < width + e.radius and World.sameHeight(player, e) then     -- nothing reaches across a cliff
                hit = true
                damageEnemy(i, damage, "magic", false, line.x1, line.y1)
            end
        end
    end
    -- thorns along the line are cut
    local length = dist(line.x1, line.y1, line.x2, line.y2)
    for at = 0, length, 36 do
        World.cut(line.x1 + (line.x2 - line.x1) * at / length, line.y1 + (line.y2 - line.y1) * at / length, width)
    end
    if hit then Effects.hitShake(4) end
    Sfx.play("swoosh", 1.5)
    table.insert(shown, { kind = "slash", age = 0, line = line, hit = hit })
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
    local mods = Skills.mods(player, "basic")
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
    for i = #shown, 1, -1 do
        local s = shown[i]
        s.age = s.age + dt
        local life = s.kind == "slash" and FADE_TIME or s.kind == "nova" and 0.5 or FIZZLE_TIME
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

-- Under everyone: the stroke being drawn, the slashes and the failed strokes
function Spells.drawGround()
    local palette = colors()
    local stroke = Spells.equipped() and player.draw
    if stroke then
        local ready = Spells.recognize(stroke.points) ~= nil
        local glow = palette[ready and 2 or 1]
        local pulse = 0.75 + 0.25 * math.sin(love.timer.getTime() * 16)
        trace(stroke.points, 9, glow[1], glow[2], glow[3], ready and 0.28 or 0.16)     -- a glow
        trace(stroke.points, 3.5, glow[1], glow[2], glow[3], 0.9 * pulse)
        trace(stroke.points, 1.5, 1, 1, 1, ready and 0.95 or 0.45)
        local tip = stroke.points[#stroke.points]
        love.graphics.setColor(palette[3][1], palette[3][2], palette[3][3], 0.9)
        love.graphics.circle("fill", tip[1], tip[2], 4, 10)
    end
    for _, s in ipairs(shown) do
        if s.kind == "fizzle" then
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

-- Over the Wizard: a bar for each spell still recharging
function Spells.draw()
    if not Spells.equipped() then return end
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
