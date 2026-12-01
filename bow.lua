-- The Ranger's bow: it shoots by itself, and holding the left button instead charges
-- a stronger shot that goes when the button is let go.
-- Uses the global `player` from main.lua. On the player: bowHold is the seconds the
-- button has been held (nil when it isn't), bowQueued the multiplier of a shot
-- waiting for the reload, and bowReload the seconds until the next can go.
-- Rain of Arrows is here too; it also uses the globals `enemies`, `screenWidth` and
-- `screenHeight`.

local C = require 'constants'
local World = require 'world'
local Controls = require 'controls'
local Levels = require 'levels'
local Skills = require 'skills'
local Stats = require 'stats'
local Sfx = require 'sfx'

local Bow = {}

local damageEnemy, getDamage        -- from main.lua
local rains = {}                    -- Rains of Arrows still going

function Bow.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
end

function Bow.equipped()
    return player.weapon == "bow"
end

-- Drops any charge: at a new round, on pausing, and when frozen
function Bow.cancel()
    player.bowHold, player.bowQueued = nil, nil
end

function Bow.reset()
    Bow.cancel()
    player.bowReload = 0
    rains = {}
end

-- The left button went down during a fight
function Bow.press()
    if Levels.frozen(player.status) then return end
    player.bowHold, player.bowQueued = 0, nil
end

-- 1 while not charged enough to count, 2 for a medium shot, 3 at full charge
local function tier(hold)
    if hold >= C.BOW_MAX_TIME then return 3 end
    return hold >= C.BOW_MEDIUM_TIME and 2 or 1
end

-- `fire(multiplier)` is main.lua's: it looses the volley
function Bow.update(dt, fire)
    player.bowReload = math.max(0, (player.bowReload or 0) - dt)
    if not Bow.equipped() or Levels.frozen(player.status) then
        Bow.cancel()
        return
    end

    if player.bowHold then
        local before = tier(player.bowHold)
        player.bowHold = player.bowHold + dt
        local now = tier(player.bowHold)
        if now > before then Sfx.play("hit", now == 3 and 2.6 or 2) end    -- a click at each step
        if not Controls.down("fire") then
            -- let go too soon and there is no charged shot: the automatic ones just resume
            player.bowQueued = now > 1 and C.BOW_MULT[now] or nil
            player.bowHold = nil
        end
    end

    -- automatic shots pause while the string is held. A charged shot waits for the
    -- reload too, so nothing beats the fire rate.
    if not player.bowHold and player.bowReload <= 1e-6 then
        local mult = player.bowQueued or C.BOW_MULT[1]
        player.bowQueued = nil
        player.bowReload = C.BASE_SHOOT_RATE / Stats.attackSpeed(player)
        fire(mult)
    end
end

-- Less move speed while holding; a quick click doesn't slow (see stats.lua)
Stats.add("moveSpeed", "more", function(p)
    local hold = p.weapon == "bow" and p.bowHold
    return hold and hold >= C.BOW_SLOW_AFTER and C.BOW_MOVE_MULT - 1 or 0
end)

--
-- Rain of Arrows
--

function Bow.castRain(aimX, aimY)
    local mods = Skills.mods(player, "rain_of_arrows")
    local ticks = C.RAIN_TICKS + mods.projectiles
    local radius = C.RAIN_RADIUS * mods.area
    local arrows = {}       -- where each falling arrow lands, for the look only
    for i = 1, 22 do
        local a, d = love.math.random() * 2 * math.pi, math.sqrt(love.math.random()) * radius
        arrows[i] = { x = math.cos(a) * d, y = math.sin(a) * d, offset = love.math.random() }
    end
    table.insert(rains, {
        x = aimX, y = aimY, fromX = player.x, fromY = player.y, radius = radius, arrows = arrows,
        age = 0, nextTick = C.RAIN_DELAY, ticksLeft = ticks,
        length = C.RAIN_DELAY + ticks * C.RAIN_TICK,
        damage = getDamage(C.DAMAGE.rain_of_arrows) * mods.damage,
    })
    Sfx.play("swoosh", 2.2)
end

function Bow.updateRain(dt)
    for r = #rains, 1, -1 do
        local rain = rains[r]
        rain.age = rain.age + dt
        if rain.ticksLeft > 0 and rain.age >= rain.nextTick - 1e-6 then
            rain.nextTick = rain.nextTick + C.RAIN_TICK
            World.cut(rain.x, rain.y, rain.radius)
            rain.ticksLeft = rain.ticksLeft - 1
            -- backwards, since a kill removes the enemy
            for i = #enemies, 1, -1 do
                local e = enemies[i]
                local reach = rain.radius + e.radius
                if (e.x - rain.x)^2 + (e.y - rain.y)^2 < reach * reach then
                    damageEnemy(i, rain.damage, "physical")
                end
            end
            Sfx.play("hit", 1.6)
        end
        if rain.age >= rain.length then table.remove(rains, r) end
    end
end

local function arrow(x, y, dx, dy)
    love.graphics.setColor(0.25, 0.15, 0.05, 1)
    love.graphics.setLineWidth(2)
    love.graphics.line(x - dx * 18, y - dy * 18, x, y)
    love.graphics.setColor(0.85, 0.9, 0.95, 1)
    love.graphics.circle("fill", x, y, 2.5)
end

function Bow.drawRain()
    for _, rain in ipairs(rains) do
        love.graphics.setColor(0.35, 0.25, 0.1, 0.22)
        love.graphics.circle("fill", rain.x, rain.y, rain.radius)
        love.graphics.setColor(1, 0.85, 0.4, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", rain.x, rain.y, rain.radius)
        if rain.age < C.RAIN_DELAY then     -- the volley climbing away from the bow
            local up = rain.age / C.RAIN_DELAY
            for i = -3, 3 do
                arrow(rain.fromX + i * 8 * up, rain.fromY - up * 320, i * 0.03, -1)
            end
        else
            for _, a in ipairs(rain.arrows) do      -- falling over and over
                local fall = (rain.age * 2.8 + a.offset) % 1
                local x, y = rain.x + a.x, rain.y + a.y
                arrow(x - (1 - fall) * 25, y - (1 - fall) * 140, 0.18, 0.98)
            end
        end
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

-- How far back the string is drawn, 0 to 1
function Bow.pull()
    if player.bowQueued then return 1 end
    if not player.bowHold then      -- drawing back for the next automatic shot
        return math.max(0, 1 - (player.bowReload or 0) * Stats.attackSpeed(player) / C.BASE_SHOOT_RATE)
    end
    return 0.35 + 0.65 * math.min(1, player.bowHold / C.BOW_MAX_TIME)
end

-- A small bar under the Ranger: white, then yellow at medium and orange at full
function Bow.draw()
    local hold = Bow.equipped() and player.bowHold
    if not hold or hold < C.BOW_SLOW_AFTER then return end
    local w, h = 40, 6
    local x, y = player.x - w / 2, player.y + 28
    love.graphics.setColor(0, 0, 0, 0.75)
    love.graphics.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
    love.graphics.setColor(C.BOW_COLORS[tier(hold)])
    love.graphics.rectangle("fill", x, y, w * math.min(1, hold / C.BOW_MAX_TIME), h)
    love.graphics.setColor(1, 1, 1, 0.9)
    local mark = x + w * C.BOW_MEDIUM_TIME / C.BOW_MAX_TIME
    love.graphics.line(mark, y - 2, mark, y + h + 2)
    love.graphics.setColor(1, 1, 1, 1)
end

-- What is in flight for one hero (see heroes.lua)
function Bow.export()
    return { rains }
end

function Bow.import(s)
    rains = s[1]
end

function Bow.fresh()
    return { {} }
end

return Bow
