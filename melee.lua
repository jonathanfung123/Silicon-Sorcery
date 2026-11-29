-- Monsters' close attacks: in reach, one stops, winds up, then swings, and only
-- lands if the player is still there. Bats just hit whatever they touch.
-- Uses the globals `player` and `enemies` from main.lua.

local C = require 'constants'
local Anim = require 'anim'

local Melee = {}

-- True while the monster is planted for a punch
function Melee.holds(e)
    return e.melee ~= nil and e.melee.phase == "windup"
end

local function within(e, extra)
    local reach = player.radius + e.radius + extra
    return (player.x - e.x)^2 + (player.y - e.y)^2 < reach * reach
end

-- `hurt` is main.lua's hurtPlayer
function Melee.update(dt, hurt)
    for _, e in ipairs(enemies) do
        local m = e.melee
        if e.kind == "bat" then
            if within(e, 0) then hurt(e.damage, e.level, e) end
        elseif (e.stunTimer or 0) > 0 then
            e.melee = nil               -- a stun breaks the wind-up
        elseif not m then
            if within(e, C.ENEMY_PUNCH_START) then
                e.melee = { phase = "windup", time = C.ENEMY_WINDUP }
                Anim.attack(e, math.atan2(player.y - e.y, player.x - e.x), -0.6)
            end
        else
            m.time = m.time - dt
            if m.time <= 0 then
                if m.phase == "windup" then
                    m.phase, m.time = "recover", C.ENEMY_RECOVER
                    Anim.attack(e, math.atan2(player.y - e.y, player.x - e.x), 1)
                    if within(e, C.ENEMY_PUNCH_REACH) then hurt(e.damage, e.level, e) end
                else
                    e.melee = nil
                end
            end
        end
    end
end

return Melee
