-- Health potions: dropping, drinking and drawing them.
-- Uses the globals `player`, `healthDrops`, `damageNumbers`, `round`,
-- `screenWidth` and `screenHeight` from main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local World = require 'world'

local Pickups = {}

local images = {}       -- sprite name -> image

function Pickups.load()
    for _, kind in ipairs(C.HEALTH_DROPS) do
        local image = love.graphics.newImage("sprites/" .. kind.image .. ".png")
        image:setFilter("nearest", "nearest")      -- crisp pixels, like the rest of the game
        images[kind.image] = image
    end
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
            -- above the bottom bar on a one screen map; on open ground on a walled one
            local dx = math.max(30, math.min(World.width - 30, x))
            local dy = math.max(30, math.min(World.height - (World.big and 30 or 60), y))
            if World.big then dx, dy = World.open(dx, dy, 14) end
            table.insert(healthDrops, { kind = kind, age = 0, x = dx, y = dy })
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
        local drunk = false
        Heroes.standing(function()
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
                drunk = true
                return true
            end
        end)
        if drunk or drop.age >= C.HEALTH_DROP_LIFETIME then table.remove(healthDrops, i) end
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
            local size = kind.scale * C.HEALTH_DROP_ART_SCALE
            local bob = math.floor(math.sin(time * 3 + drop.x) * 1.5 + 0.5)

            love.graphics.setColor(0, 0, 0, 0.25)          -- its shadow on the ground
            love.graphics.ellipse("fill", drop.x, drop.y + 10 * size, 7 * size, 2.5 * size)
            if kind.glow then
                local r, g, b = kind.glow[1], kind.glow[2], kind.glow[3]
                local radius = 12 * size * (1 + 0.12 * math.sin(time * 5))
                love.graphics.setColor(r, g, b, 0.42)
                love.graphics.circle("fill", drop.x, drop.y, radius)
                if kind.rays then       -- square glints turning round it
                    love.graphics.setColor(r, g, b, 1)
                    for i = 0, 5 do
                        local a = time + i * math.pi / 3
                        local px = i % 2 == 0 and 4 or 3
                        love.graphics.rectangle("fill", drop.x + math.cos(a) * radius * 1.25 - px / 2,
                            drop.y + math.sin(a) * radius * 1.25 - px / 2, px, px)
                    end
                end
            end
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(images[kind.image], drop.x, drop.y + bob, 0, size, size, 16, 16)
        end
    end
end

return Pickups
