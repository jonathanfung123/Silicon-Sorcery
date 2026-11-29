-- The Ranger's bow, fired by hand: a left click shoots, and holding charges a
-- stronger shot that goes when the button is let go.
-- Uses the global `player` from main.lua. On the player: bowHold is the seconds the
-- button has been held (nil when it isn't), bowQueued the multiplier of a shot
-- waiting for the reload, and bowReload the seconds until the next can go.

local C = require 'constants'
local Levels = require 'levels'
local Sfx = require 'sfx'

local Bow = {}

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
end

-- The left button went down during a fight
function Bow.press()
    if Levels.frozen(player.status) then return end
    player.bowHold, player.bowQueued = 0, nil
end

-- 1 for a quick shot, 2 for a medium one, 3 at full charge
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
        if not love.mouse.isDown(1) then
            player.bowQueued = C.BOW_MULT[now]
            player.bowHold = nil
        end
    end

    -- clicking fast can't beat the fire rate: the shot waits for the reload
    if player.bowQueued and player.bowReload <= 1e-6 then
        local mult = player.bowQueued
        player.bowQueued = nil
        player.bowReload = C.BASE_SHOOT_RATE / player.attackSpeed
        fire(mult)
    end
end

-- Move speed while holding; a quick click doesn't slow
function Bow.speedMult()
    local hold = Bow.equipped() and player.bowHold
    return hold and hold >= C.BOW_SLOW_AFTER and C.BOW_MOVE_MULT or 1
end

-- How far back the string is drawn, 0 to 1
function Bow.pull()
    if player.bowQueued then return 1 end
    if not player.bowHold then return 0 end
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

return Bow
