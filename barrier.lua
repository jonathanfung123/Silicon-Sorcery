-- Barrier: a pool of temporary protection that takes damage before health does. Each
-- grant is its own layer, { amount, time }, that lasts a while and then fades; damage
-- eats the layer closest to running out first. On the player: barriers, the list of
-- layers. Damage reaches it already reduced (armor, block, damage reduction), from
-- loseHealth in main.lua, before Tranquility draws any from mana. So hits, damage over
-- time and Shrug It Off's held-back damage all hit the barrier first.
--
-- Also the skills that grant it: Aegis Ward (Priest and Guardian) and Fortify (Guardian and Dwarf).

local C = require 'constants'
local Heroes = require 'heroes'
local Buffs = require 'buffs'
local Sfx = require 'sfx'

local Barrier = {}

local COLOR = { 0.55, 0.85, 1 }

-- Gives hero `p` a layer of `amount` barrier for `time` seconds
function Barrier.add(p, amount, time)
    p.barriers = p.barriers or {}
    table.insert(p.barriers, { amount = amount, time = time, full = amount })
end

-- Adds `amount` to hero `p`'s lasting layer `key`, which never fades by itself (it goes at
-- the end of the round), keeping that layer at most `cap`. Timed layers take damage first.
function Barrier.gain(p, key, amount, cap)
    p.barriers = p.barriers or {}
    for _, b in ipairs(p.barriers) do
        if b.key == key then
            b.amount = math.min(cap, b.amount + amount)
            b.full = math.max(b.full, b.amount)
            return
        end
    end
    amount = math.min(cap, amount)
    table.insert(p.barriers, { key = key, amount = amount, time = math.huge, full = amount })
end

-- All of hero `p`'s barrier right now
function Barrier.total(p)
    local total = 0
    for _, b in ipairs(p.barriers or {}) do total = total + b.amount end
    return total
end

-- Takes `damage` off hero `p`'s barrier, soonest to fade first. Returns what is left over
-- for their health.
function Barrier.absorb(p, damage)
    local list = p.barriers
    if not list or #list == 0 or damage <= 0 then return damage end
    table.sort(list, function(a, b) return a.time < b.time end)
    while damage > 0 and #list > 0 do
        local b = list[1]
        local taken = math.min(b.amount, damage)
        b.amount, damage = b.amount - taken, damage - taken
        if b.amount <= 1e-6 and not b.key then table.remove(list, 1) end   -- a lasting layer stays, to fill again
        if b.key and b.amount <= 1e-6 then break end
    end
    return damage
end

-- Each step, for the player: layers run down and fade
function Barrier.update(dt)
    local list = player.barriers
    if not list then return end
    for i = #list, 1, -1 do
        list[i].time = list[i].time - dt
        if list[i].time <= 0 then table.remove(list, i) end
    end
end

-- A new round starts clear
function Barrier.reset()
    player.barriers = {}
end

-- Aegis Ward: you and every ally within its radius gain barrier for a moment
function Barrier.castWard()
    local r = C.AEGIS_WARD_RADIUS
    for n = 1, Heroes.count() do
        local p = Heroes.get(n)
        local reach = r + (p and p.radius or 0)
        if p and not p.down and p.hp > 0 and (p.x - player.x) ^ 2 + (p.y - player.y) ^ 2 < reach * reach then
            Barrier.add(p, C.AEGIS_WARD_BARRIER, C.AEGIS_WARD_TIME)
        end
    end
    table.insert(blasts, { x = player.x, y = player.y, radius = r, timer = 0.35, color = COLOR })
    Sfx.play("emp", 1.6)
    return true
end

-- Fortify (Guardian and Dwarf): barrier for yourself, from max health and `armor` (the
-- player's armor right now, from main.lua)
function Barrier.castFortify(armor)
    local amount = C.FORTIFY_BASE + C.FORTIFY_MAX_HP * player.maxHp + C.FORTIFY_ARMOR * (armor or 0)
    Barrier.add(player, amount, C.FORTIFY_TIME)
    table.insert(blasts, { x = player.x, y = player.y, radius = 36, timer = 0.3, color = { 0.75, 0.85, 1 } })
    Sfx.play("hit", 1.6)
    return true
end

-- A pale shimmering bubble round the player while they have any, fainter as it wears thin
function Barrier.draw()
    local total = Barrier.total(player)
    if total <= 0 or player.down then return end
    local full = 0
    for _, b in ipairs(player.barriers) do full = full + b.full end
    local k = math.max(0.3, total / math.max(1, full))
    local t = love.timer.getTime()
    love.graphics.setColor(COLOR[1], COLOR[2], COLOR[3], 0.12 * k)
    love.graphics.circle("fill", player.x, player.y, 24)
    love.graphics.setColor(COLOR[1], COLOR[2], COLOR[3], (0.55 + 0.2 * math.sin(t * 8)) * k)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", player.x, player.y, 24)
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

-- On the health globe (centre cx, cy, radius r), while the player has any: a pale blue
-- ring round the rim, going clockwise from the top as far as the barrier's share of max
-- health (a full ring at max health or more), and the amount beside it
function Barrier.drawHud(cx, cy, r)
    local total = Barrier.total(player)
    if total < 0.5 or player.down then return end
    local share = math.min(1, total / math.max(1, player.maxHp))
    local ring = r + 8
    local t = love.timer.getTime()
    love.graphics.setLineWidth(6)
    love.graphics.setColor(0, 0, 0, 0.5)
    love.graphics.circle("line", cx, cy, ring)
    love.graphics.setColor(COLOR[1], COLOR[2], COLOR[3], 0.85 + 0.15 * math.sin(t * 5))
    local a1 = -math.pi / 2
    if share >= 1 then
        love.graphics.circle("line", cx, cy, ring)
    else
        love.graphics.arc("line", "open", cx, cy, ring, a1, a1 + share * 2 * math.pi, 48)
    end
    love.graphics.setLineWidth(1)
    local text = tostring(math.ceil(total))
    local font = love.graphics.getFont()
    local tx, ty = cx + ring * 0.7 + 4, cy - ring * 0.7 - font:getHeight()
    love.graphics.setColor(0, 0, 0, 1)
    love.graphics.print(text, tx + 1, ty + 1)
    love.graphics.setColor(COLOR[1], COLOR[2], COLOR[3], 1)
    love.graphics.print(text, tx, ty)
    love.graphics.setColor(1, 1, 1, 1)
end

Buffs.add(function(p)
    local total = Barrier.total(p)
    if total <= 0 then return nil end
    local longest = 0
    for _, b in ipairs(p.barriers) do longest = math.max(longest, b.time) end
    if longest == math.huge then longest = nil end      -- a lasting layer: no countdown
    return { { name = "Barrier", icon = "aegis", color = COLOR, time = longest,
               text = math.ceil(total) .. " barrier: it takes damage before your health does." } }
end)

return Barrier
