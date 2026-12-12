-- Monsters' close attacks: in reach, one stops, winds up, then swings, and only
-- lands if the player (or the golem it went for) is still there. Bats just hit whatever they touch.
-- Uses the globals `player` and `enemies` from main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local Golems = require 'golems'
local World = require 'world'

local Melee = {}

-- True while the monster is planted for a punch
function Melee.holds(e)
    return e.melee ~= nil and e.melee.phase == "windup"
end

local function within(e, extra)
    if not World.sameHeight(e, player) then return false end     -- nothing reaches across a cliff
    local reach = player.radius + e.radius + extra
    return (player.x - e.x)^2 + (player.y - e.y)^2 < reach * reach
end

-- A golem within reach of the monster, if any (the player comes first)
local function golemNear(e, extra)
    return Golems.touching(e.x, e.y, e.radius + extra)
end

-- `hurt` is main.lua's hurtPlayer
function Melee.update(dt, hurt)
    for _, e in ipairs(enemies) do
        local m = e.melee
        Heroes.target(e.x, e.y)         -- it goes for whoever is nearest
        if e.warden or e.stalker or e.twin or e.fixed then
            e.melee = nil           -- the Warden's blows are his own (warden.lua); a tap has none
        elseif e.leap then
            e.melee = nil               -- nothing is swung in mid-air
        elseif e.kind == "worm" or e.kind == "mummy" or e.kind == "darkmage" or e.kind == "mechamage" or e.kind == "sludge" then
            -- they attack in their own way (see desert.lua and foes.lua)
        elseif e.kind == "bat" then
            if within(e, 0) then hurt(e.damage, e.level, e) end
            local g = golemNear(e, 0)
            if g then Golems.hurt(g, e.damage) end
        elseif (e.stunTimer or 0) > 0 then
            e.melee = nil               -- a stun breaks the wind-up
        elseif not m then
            -- Smoke Bomb: no wind-up at a player it can't see
            if within(e, C.ENEMY_PUNCH_START) and player.smokeTimer <= 0 then
                e.melee = { phase = "windup", time = C.ENEMY_WINDUP }
            else
                local g = golemNear(e, C.ENEMY_PUNCH_START)
                if g then e.melee = { phase = "windup", time = C.ENEMY_WINDUP, golem = g } end
            end
        else
            m.time = m.time - dt * (e.attackRate or 1)
            if m.time <= 0 then
                if m.phase == "windup" then
                    m.phase, m.time = "recover", C.ENEMY_RECOVER
                    if within(e, C.ENEMY_PUNCH_REACH) then
                        hurt(e.damage, e.level, e)
                    elseif m.golem then
                        local g, reach = m.golem, m.golem.radius + e.radius + C.ENEMY_PUNCH_REACH
                        if (g.x - e.x)^2 + (g.y - e.y)^2 < reach * reach then Golems.hurt(g, e.damage) end
                    end
                else
                    e.melee = nil
                end
            end
        end
    end
    Heroes.use(1)
end

return Melee
