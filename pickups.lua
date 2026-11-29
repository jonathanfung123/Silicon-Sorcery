-- Health potions: dropping, drinking and drawing them.
-- Uses the globals `player`, `healthDrops`, `damageNumbers`, `round`,
-- `screenWidth` and `screenHeight` from main.lua.

local C = require 'constants'

local Pickups = {}

local image

function Pickups.load()
    image = love.graphics.newImage("sprites/potion.png")
end

-- Maybe leaves a potion where an enemy died, kept on screen and above the bottom bar
function Pickups.roll(x, y)
    -- spread over the wave, so every round averages the same number of potions
    local plannedSize = C.WAVE_BASE_SIZE + C.WAVE_SIZE_STEP * (round - 1)
    local scale = C.HEALTH_DROP_WAVE / plannedSize

    local roll = math.random()
    for _, kind in ipairs(C.HEALTH_DROPS) do
        local chance = kind.chance * scale
        if roll < chance then
            table.insert(healthDrops, {
                kind = kind,
                age = 0,
                x = math.max(30, math.min(screenWidth - 30, x)),
                y = math.max(30, math.min(screenHeight - 60, y)),
            })
            return
        end
        roll = roll - chance
    end
end

-- Drinks any potion the player is touching (at full health it is left there),
-- and removes potions that have been lying around too long
function Pickups.update(dt)
    for i = #healthDrops, 1, -1 do
        local drop = healthDrops[i]
        drop.age = drop.age + dt
        local reach = player.radius + C.HEALTH_DROP_RADIUS * drop.kind.scale
        local dx, dy = drop.x - player.x, drop.y - player.y
        if player.hp < player.maxHp and dx * dx + dy * dy < reach * reach then
            local healed = math.min(player.maxHp - player.hp, player.maxHp * drop.kind.heal)
            player.hp = player.hp + healed
            table.insert(damageNumbers, {
                x = player.x,
                y = player.y - 50,
                text = "+" .. math.ceil(healed),
                stat = "heal",
                timer = 0,
            })
            table.remove(healthDrops, i)
        elseif drop.age >= C.HEALTH_DROP_LIFETIME then
            table.remove(healthDrops, i)
        end
    end
end

function Pickups.draw()
    local time = love.timer.getTime()
    for _, drop in ipairs(healthDrops) do
        local kind = drop.kind
        -- blink when nearly gone, by hiding it every other eighth of a second
        local left = C.HEALTH_DROP_LIFETIME - (drop.age or 0)
        local visible = left > C.HEALTH_DROP_WARNING or math.floor(left * 8) % 2 == 0
        if visible then
            if kind.glow then
                local r, g, b = kind.glow[1], kind.glow[2], kind.glow[3]
                local radius = 13 * kind.scale * (1 + 0.15 * math.sin(time * 5))
                if kind.rays then
                    love.graphics.setColor(r, g, b, 0.9)
                    love.graphics.setLineWidth(3)
                    for i = 0, 7 do
                        local a = time + i * math.pi / 4
                        love.graphics.line(drop.x + math.cos(a) * radius, drop.y + math.sin(a) * radius,
                            drop.x + math.cos(a) * radius * 1.6, drop.y + math.sin(a) * radius * 1.6)
                    end
                end
                love.graphics.setColor(r, g, b, 0.45)
                love.graphics.circle("fill", drop.x, drop.y, radius)
                love.graphics.setColor(r, g, b, 1)
                love.graphics.setLineWidth(2)
                love.graphics.circle("line", drop.x, drop.y, radius)
                love.graphics.setLineWidth(1)
            end
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(healthDropImage, drop.x, drop.y, 0, kind.scale, kind.scale, 16, 16)
        end
    end
end

return Pickups
