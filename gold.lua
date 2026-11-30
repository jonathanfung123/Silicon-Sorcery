-- Gold: dropped by slain monsters and collected at once, with coins flying to the
-- player for show. Stronger monsters drop it more often and in larger amounts; a boss
-- always drops C.GOLD_BOSS. Summoned extras (bats, called-in grunts) drop none.
-- Uses the global `player` from main.lua.

local C = require 'constants'

local Gold = {}

local coins = {}        -- flying to the player; only the look, the gold is already counted

-- How much a monster is worth compared with a plain grunt
local WEIGHTS = { grunt = 1, shooter = 1.2, mummy = 1.5, worm = 2, vampire = 3, tank = 4 }

function Gold.reset()
    coins = {}
end

-- Rolls the gold a slain monster drops; `waveSize` is the size of the round's wave.
-- Each round's regular monsters are worth about C.GOLD_PER_ROUND together.
function Gold.roll(e, waveSize)
    if e.summoned or e.kind == "bat" then return 0 end
    if e.kind == "boss" then return C.GOLD_BOSS end
    local weight = (WEIGHTS[e.kind] or 1) * (1 + C.GOLD_LEVEL_STEP * ((e.level or 1) - 1))
    local worth = C.GOLD_PER_ROUND / math.max(1, waveSize) * weight / C.GOLD_AVERAGE_WEIGHT
    local chance = math.min(1, C.GOLD_BASE_CHANCE * math.sqrt(weight))
    if math.random() >= chance then return 0 end
    return math.max(1, math.floor(worth / chance * (0.8 + 0.4 * math.random()) + 0.5))
end

-- Adds the gold and sends a few coins from (x, y) to the player
function Gold.drop(x, y, amount)
    if amount <= 0 then return end
    player.gold = player.gold + amount
    for i = 1, math.min(8, 1 + math.floor(amount / 10)) do
        local a = math.random() * 2 * math.pi
        table.insert(coins, {
            x = x, y = y, vx = math.cos(a) * 120, vy = math.sin(a) * 120 - 60,
            t = -i * 0.04,          -- a short stagger
        })
    end
end

function Gold.update(dt)
    for i = #coins, 1, -1 do
        local c = coins[i]
        c.t = c.t + dt
        if c.t > 0 then
            -- a little scatter, then a pull toward the player that grows stronger
            local dx, dy = player.x - c.x, player.y - c.y
            local d = math.sqrt(dx * dx + dy * dy)
            local pull = 900 * math.min(1, c.t * 3)
            c.vx = (c.vx + dx / math.max(1, d) * pull * dt) * (1 - 2 * dt)
            c.vy = (c.vy + dy / math.max(1, d) * pull * dt) * (1 - 2 * dt)
            c.x, c.y = c.x + c.vx * dt, c.y + c.vy * dt
            if d < 14 or c.t > 1.5 then table.remove(coins, i) end
        end
    end
end

-- A small gold coin; also used by the HUD and the shop
function Gold.drawCoin(x, y, r)
    love.graphics.setColor(0.55, 0.38, 0.05, 1)
    love.graphics.circle("fill", x, y + 1, r)
    love.graphics.setColor(1, 0.82, 0.2, 1)
    love.graphics.circle("fill", x, y, r)
    love.graphics.setColor(1, 0.95, 0.6, 1)
    love.graphics.circle("fill", x - r * 0.3, y - r * 0.3, r * 0.35)
end

function Gold.draw()
    for _, c in ipairs(coins) do
        if c.t > 0 then Gold.drawCoin(c.x, c.y, 4) end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Gold
