-- The Ranger's traps, thrown in a row at the cursor, each landing after a short arc to wait.
--   Snare Trap: enemies that step in one are caught: they can't move and take increased
--     damage for a while (see the enemy step and damageEnemy in main.lua, which read e.trapTimer).
--   Powder Trap: it explodes on whatever steps in, and when it is replaced.
-- Both kinds share one limit, C.TRAP_MAX out at once (Master Trapper: C.TRAP_MAX_MASTERY);
-- another replaces the oldest.
-- Uses the globals `player`, `enemies` and `blasts` from main.lua.

local C = require 'constants'
local Skills = require 'skills'
local World = require 'world'
local Sfx = require 'sfx'

local Traps = {}

local list = {}                 -- this hero's traps, oldest first
local damageEnemy, getDamage    -- from main.lua

function Traps.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
end

function Traps.reset()
    list = {}
end

-- A Powder Trap going off: a blast around it
local function explode(t)
    local mods = Skills.mods(player, "powder_trap")
    local radius = C.TRAP_BLAST_RADIUS * mods.area
    local damage = getDamage(C.DAMAGE.trap_blast) * mods.damage
    World.cut(t.x, t.y, radius)
    for i = #enemies, 1, -1 do         -- backwards, since a kill removes the enemy
        local e = enemies[i]
        if (e.x - t.x) ^ 2 + (e.y - t.y) ^ 2 < (radius + e.radius) ^ 2 then
            damageEnemy(i, damage, "physical", false, t.x, t.y)
        end
    end
    table.insert(blasts, { x = t.x, y = t.y, radius = radius, timer = C.PORTAL_BLAST_TIME, color = { 1, 0.6, 0.2 } })
    Sfx.play("explosion", 1.3)
end

-- How many traps can be out at once
local function limit()
    return Skills.find(player, "master_trapper") and C.TRAP_MAX_MASTERY or C.TRAP_MAX
end

-- One trap of `kind` ("snare" or "powder") flying from the Ranger to (x, y). Past the
-- limit the oldest goes, and a Powder Trap goes off as it does.
local function place(kind, x, y)
    while #list >= limit() do
        local oldest = table.remove(list, 1)
        if oldest.kind == "powder" then explode(oldest) end
    end
    if World.big then x, y = World.open(x, y, C.TRAP_RADIUS) end      -- not inside a wall
    table.insert(list, { kind = kind, x = x, y = y, fromX = player.x, fromY = player.y, age = 0 })
end

-- A cast: C.TRAP_COUNT traps, plus one for each of the skill's extra projectiles, in a row
-- across the way the Ranger aims, centred on the cursor. The row bows a little, its ends
-- curving back toward her, like a net cast round what's coming.
local function throw(kind, skill, aimX, aimY)
    local count = C.TRAP_COUNT + Skills.mods(player, skill).projectiles
    local dx, dy = aimX - player.x, aimY - player.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1 then dx, dy, d = 1, 0, 1 end
    dx, dy = dx / d, dy / d                 -- toward the cursor
    local px, py = -dy, dx                  -- across it
    for i = 1, count do
        local along = (i - (count + 1) / 2) * C.TRAP_SPREAD
        local back = C.TRAP_ARC * (along / C.TRAP_SPREAD) ^ 2      -- the ends come back
        place(kind, aimX + px * along - dx * back, aimY + py * along - dy * back)
    end
    Sfx.play("swoosh", 1.6)
    return true
end

function Traps.castSnare(aimX, aimY) return throw("snare", "snare_trap", aimX, aimY) end
function Traps.castPowder(aimX, aimY) return throw("powder", "powder_trap", aimX, aimY) end

-- What can be caught: not what flies or leaps over it, nor a worm underground
local function catchable(e)
    return e.kind ~= "bat" and e.kind ~= "worm" and not e.leap
end

-- Each fight step: traps land, and spring on whatever steps in
function Traps.update(dt)
    for i = #list, 1, -1 do
        local t = list[i]
        t.age = t.age + dt
        if t.age >= C.TRAP_FLIGHT then
            local caught = false
            for _, e in ipairs(enemies) do
                if catchable(e) and (e.x - t.x) ^ 2 + (e.y - t.y) ^ 2 < (C.TRAP_RADIUS + e.radius * 0.6) ^ 2 then
                    if t.kind == "snare" then e.trapTimer = math.max(e.trapTimer or 0, C.TRAP_TIME) end
                    caught = true
                end
            end
            if caught then
                table.remove(list, i)
                if t.kind == "powder" then explode(t) else Sfx.play("hit", 0.8) end
            end
        end
    end
end

-- A Powder Trap: a little keg of black powder with a short lit fuse
local function drawKeg(x, y)
    x, y = math.floor(x), math.floor(y)
    love.graphics.setColor(0, 0, 0, 0.3)
    love.graphics.ellipse("fill", x, y + 7, 10, 4)
    love.graphics.setColor(0.42, 0.27, 0.14, 1)
    love.graphics.rectangle("fill", x - 8, y - 7, 16, 14, 4, 4)
    love.graphics.setColor(0.25, 0.25, 0.28, 1)             -- iron hoops
    love.graphics.rectangle("fill", x - 8, y - 4, 16, 2)
    love.graphics.rectangle("fill", x - 8, y + 3, 16, 2)
    love.graphics.setColor(0, 0, 0, 0.85)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", x - 8, y - 7, 16, 14, 4, 4)
    love.graphics.setColor(0.85, 0.8, 0.65, 1)              -- the fuse
    love.graphics.line(x, y - 7, x + 3, y - 12)
    local flicker = 0.6 + 0.4 * math.sin(love.timer.getTime() * 20)
    love.graphics.setColor(1, 0.65, 0.15, flicker)
    love.graphics.circle("fill", x + 3, y - 13, 2.5)
    love.graphics.setLineWidth(1)
end

-- A sprung snare: a loop of rope round a stake, in the Ranger's colors
local function drawSnare(x, y)
    x, y = math.floor(x), math.floor(y)
    love.graphics.setLineWidth(2)
    love.graphics.setColor(0.2, 0.25, 0.15, 1)
    love.graphics.ellipse("line", x, y + 2, 14, 9)
    love.graphics.setColor(0.75, 0.85, 0.55, 1)
    love.graphics.ellipse("line", x, y, 14, 9)
    love.graphics.line(x + 12, y - 5, x + 20, y - 15)
    love.graphics.setColor(0.45, 0.32, 0.18, 1)
    love.graphics.rectangle("fill", x - 3, y - 3, 6, 6)
    love.graphics.rectangle("fill", x + 18, y - 20, 6, 8)
    love.graphics.setLineWidth(1)
end

-- On the ground, under the enemies: traps waiting, and those still in the air
function Traps.draw()
    for _, t in ipairs(list) do
        local p = t.age / C.TRAP_FLIGHT
        if p >= 1 then
            if t.kind == "powder" then drawKeg(t.x, t.y) else drawSnare(t.x, t.y) end
        else
            local x = t.fromX + (t.x - t.fromX) * p
            local y = t.fromY + (t.y - t.fromY) * p - math.sin(p * math.pi) * 60     -- an arc
            love.graphics.setColor(0, 0, 0, 0.25)
            love.graphics.ellipse("fill", t.fromX + (t.x - t.fromX) * p, t.fromY + (t.y - t.fromY) * p, 7, 3)
            if t.kind == "powder" then
                love.graphics.setColor(0.42, 0.27, 0.14, 1)
                love.graphics.circle("fill", x, y, 6)
            else
                love.graphics.setColor(0.75, 0.85, 0.55, 1)
                love.graphics.setLineWidth(2)
                love.graphics.circle("line", x, y, 6)
                love.graphics.setLineWidth(1)
            end
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- One hero's traps (see heroes.lua)
function Traps.export()
    return { list }
end

function Traps.import(s)
    list = s[1]
end

function Traps.fresh()
    return { {} }
end

return Traps
