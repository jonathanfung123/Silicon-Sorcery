-- The Golemancer's golems: summoned by her skills, one of each kind at a time. Each fights
-- the enemies near it, runs back to her when they drift too far apart, and has its own
-- health. While a golem lives it buffs every ally (her and the golems), see the TYPES below.
-- Uses the globals `player`, `enemies` and `blasts` from main.lua.

local C = require 'constants'
local Skills = require 'skills'
local Sfx = require 'sfx'
local Cyber = require 'cyber'     -- its turret is a target like a golem

local Golems = {}

local list = {}         -- living golems
local bolts = {}        -- the ranged golems' shots
local damageEnemy, getDistance, getPower     -- from main.lua

-- Keyed by the skill that summons each one. `stat` is the damage type it deals.
Golems.TYPES = {
    stone_golem = { name = "Stone Golem", melee = true,  stat = "physical",
                    body = { 0.55, 0.5, 0.45 }, glow = { 1, 0.85, 0.5 } },
    fire_golem  = { name = "Fire Golem",  melee = true,  stat = "magic",
                    body = { 0.45, 0.18, 0.12 }, glow = { 1, 0.55, 0.15 } },
    water_golem = { name = "Water Golem", melee = false, stat = "magic",
                    body = { 0.2, 0.38, 0.65 }, glow = { 0.55, 0.85, 1 } },
    wind_golem  = { name = "Wind Golem",  melee = false, stat = "physical",
                    body = { 0.5, 0.68, 0.6 }, glow = { 0.9, 1, 0.95 } },
}

function Golems.setup(deps)
    damageEnemy, getDistance, getPower = deps.damageEnemy, deps.getDistance, deps.getPower
end

function Golems.reset()
    list, bolts = {}, {}
end

function Golems.list()
    return list
end

local function find(id)
    for i, g in ipairs(list) do
        if g.id == id then return g, i end
    end
end

function Golems.alive(id)
    return find(id) ~= nil
end

--
-- Buffs
--

-- Elementalist: every buff is 10% stronger for each golem out
local function buffMult()
    if not Skills.find(player, "elementalist") then return 1 end
    return 1 + C.ELEMENTALIST_PER_GOLEM * #list
end

local function buff(id, amount)
    return Golems.alive(id) and amount * buffMult() or 0
end

function Golems.armorBonus() return buff("stone_golem", C.STONE_GOLEM_ARMOR) end
function Golems.damageBonus() return buff("fire_golem", C.FIRE_GOLEM_DAMAGE) end
function Golems.regenPct() return buff("water_golem", C.WATER_GOLEM_REGEN_PCT) end
function Golems.attackSpeedBonus() return buff("wind_golem", C.WIND_GOLEM_ATTACK_SPEED) end
function Golems.moveSpeedBonus() return buff("wind_golem", C.WIND_GOLEM_MOVE_SPEED) end

-- The lines the pause screen shows for the buffs that are up
function Golems.describeBuffs()
    local lines = {}
    local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end
    if Golems.armorBonus() > 0 then table.insert(lines, "+" .. math.floor(Golems.armorBonus() + 0.5) .. " armor") end
    if Golems.damageBonus() > 0 then table.insert(lines, "+" .. pct(Golems.damageBonus()) .. " damage") end
    if Golems.regenPct() > 0 then table.insert(lines, pct(Golems.regenPct()) .. " of max HP regen per second") end
    if Golems.attackSpeedBonus() > 0 then
        table.insert(lines, "+" .. pct(Golems.attackSpeedBonus()) .. " attack speed, +"
            .. pct(Golems.moveSpeedBonus()) .. " move speed")
    end
    return lines
end

--
-- Stats
--

-- Their power is the Golemancer's magic power, whichever damage type they deal
local function power()
    return getPower("magic")
end

local function maxHpFor()
    local hp = C.GOLEM_BASE_HP + C.GOLEM_HP_PER_POWER * power()
    if Skills.find(player, "rock_solid") then hp = hp * (1 + C.ROCK_SOLID_HP) end
    return hp
end

-- Seconds between attacks: the same attack speed as the Golemancer
local function attackInterval()
    return C.BASE_SHOOT_RATE / (player.attackSpeed + Golems.attackSpeedBonus())
end

--
-- Summoning, damage and death
--

-- Summons the golem for a skill next to the Golemancer at full health, replacing the
-- one already out. Returns true, so the skill goes on cooldown.
function Golems.summon(id)
    local _, i = find(id)
    if i then table.remove(list, i) end

    local a = math.random() * 2 * math.pi
    local g = {
        id = id, type = Golems.TYPES[id],
        x = player.x + math.cos(a) * C.GOLEM_SPAWN_DIST,
        y = player.y + math.sin(a) * C.GOLEM_SPAWN_DIST,
        radius = C.GOLEM_RADIUS,
        attackTimer = 0, swing = 0, invuln = 0, flash = 0, face = 1,
        bob = math.random() * 2 * math.pi,
    }
    g.maxHp = maxHpFor()
    g.hp = g.maxHp
    table.insert(list, g)
    table.insert(blasts, { x = g.x, y = g.y, radius = 40, timer = C.PORTAL_BLAST_TIME, color = g.type.glow })
    Sfx.play("explosion", 1.4)
    return true
end

local function remove(g)
    for i, other in ipairs(list) do
        if other == g then
            table.remove(list, i)
            table.insert(blasts, { x = g.x, y = g.y, radius = 45, timer = C.PORTAL_BLAST_TIME, color = g.type.body })
            Sfx.play("death", 0.7)
            return
        end
    end
end

-- An enemy's hit on a golem: armor (melee golems' own, plus a Stone Golem's) scales it down
function Golems.hurt(g, amount)
    if g.isTurret then return Cyber.hurtTurret(g, amount) end
    if g.invuln > 0 or g.hp <= 0 then return end
    local armor = (g.type.melee and C.MELEE_GOLEM_ARMOR or 0) + Golems.armorBonus()
    g.hp = g.hp - amount * C.ARMOR_SCALE / (C.ARMOR_SCALE + armor)
    g.invuln = C.GOLEM_INVULN_TIME
    g.flash = C.HIT_FLASH_TIME
    if g.hp <= 0 then remove(g) end
end

-- The first golem a circle touches, or the Gunslinger's turret, or nil
function Golems.touching(x, y, radius)
    for _, g in ipairs(list) do
        if (g.x - x) ^ 2 + (g.y - y) ^ 2 < (g.radius + radius) ^ 2 then return g end
    end
    return Cyber.touching(x, y, radius)
end

-- A new round: they come along to wherever she starts, healed
function Golems.startRound()
    for i, g in ipairs(list) do
        local a = i * 2 * math.pi / #list
        g.x = player.x + math.cos(a) * C.GOLEM_SPAWN_DIST
        g.y = player.y + math.sin(a) * C.GOLEM_SPAWN_DIST
        g.maxHp = maxHpFor()
        g.hp = g.maxHp
    end
    bolts = {}
end

--
-- Fighting
--

local function nearestEnemy(g, reach)
    local best, bestD = nil, reach
    for i, e in ipairs(enemies) do
        local d = getDistance(g.x, g.y, e.x, e.y) - e.radius
        if d < bestD then best, bestD = i, d end
    end
    return best, bestD
end

-- Volatile Golems: an enemy a golem kills may burst, hurting the enemies around it.
-- The burst's own kills don't burst again.
local function explode(x, y)
    local damage = power() * C.VOLATILE_DAMAGE_PCT
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if getDistance(x, y, e.x, e.y) < C.VOLATILE_RADIUS + e.radius then damageEnemy(i, damage, "magic") end
    end
    table.insert(blasts, { x = x, y = y, radius = C.VOLATILE_RADIUS, timer = C.PORTAL_BLAST_TIME,
                           color = { 0.75, 0.45, 1 } })
    Sfx.play("explosion", 1.2)
end

-- A golem's hit on enemy `index`, with the chance of a burst if it kills
local function golemHit(index, amount, stat)
    local e = enemies[index]
    damageEnemy(index, amount, stat)
    if enemies[index] ~= e and Skills.find(player, "volatile_golems")
        and math.random() < C.VOLATILE_CHANCE then
        explode(e.x, e.y)
    end
end

local function damageFor(g, pct)
    return power() * pct * Skills.mods(player, g.id).damage
end

local function moveToward(g, x, y, speed, dt)
    local dx, dy = x - g.x, y - g.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1 then return end
    local step = math.min(d, speed * dt)
    g.x, g.y = g.x + dx / d * step, g.y + dy / d * step
    if math.abs(dx) > 2 then g.face = dx > 0 and 1 or -1 end
end

local function attack(g, index)
    local e = enemies[index]
    g.face = e.x > g.x and 1 or -1
    if g.type.melee then
        g.swing = C.GOLEM_SWING_TIME
        golemHit(index, damageFor(g, C.GOLEM_MELEE_PCT), g.type.stat)
        Sfx.play("hit", g.id == "stone_golem" and 0.7 or 1.1)
    else
        local a = math.atan2(e.y - g.y, e.x - g.x)
        table.insert(bolts, {
            x = g.x, y = g.y - 6, dx = math.cos(a), dy = math.sin(a),
            damage = damageFor(g, C.GOLEM_RANGED_PCT), stat = g.type.stat,
            color = g.type.glow, travelled = 0,
        })
        g.swing = C.GOLEM_SWING_TIME * 0.6
    end
end

local function updateGolem(g, dt, speedMult)
    -- health follows her magic power; growing max HP grows current HP with it
    local maxHp = maxHpFor()
    if maxHp > g.maxHp then g.hp = g.hp + (maxHp - g.maxHp) end
    g.maxHp = maxHp
    g.hp = math.min(g.maxHp, g.hp + g.maxHp * Golems.regenPct() * dt)    -- Water Golem

    g.invuln = math.max(0, g.invuln - dt)
    g.flash = math.max(0, g.flash - dt)
    g.swing = math.max(0, g.swing - dt)
    g.attackTimer = g.attackTimer + dt
    g.bob = g.bob + dt * 6

    local speed = C.GOLEM_SPEED * speedMult
    local toPlayer = getDistance(g.x, g.y, player.x, player.y)

    -- far behind (a teleport, a new map): it appears beside her
    if toPlayer > C.GOLEM_TELEPORT_DIST then
        local a = math.random() * 2 * math.pi
        g.x, g.y = player.x + math.cos(a) * C.GOLEM_SPAWN_DIST, player.y + math.sin(a) * C.GOLEM_SPAWN_DIST
        g.following = false
        return
    end

    -- too far apart: it walks back to her before fighting again
    if toPlayer > C.GOLEM_LEASH then g.following = true end
    if g.following then
        moveToward(g, player.x, player.y, speed * C.GOLEM_FOLLOW_SPEED_MULT, dt)
        if getDistance(g.x, g.y, player.x, player.y) < C.GOLEM_FOLLOW_STOP then g.following = false end
        return
    end

    local index, gap = nearestEnemy(g, C.GOLEM_AGGRO)
    if index then
        local e = enemies[index]
        if g.type.melee then
            if gap > g.radius + C.GOLEM_MELEE_REACH then
                moveToward(g, e.x, e.y, speed, dt)
            elseif g.attackTimer >= attackInterval() then
                g.attackTimer = 0
                attack(g, index)
            end
        else
            if gap > C.GOLEM_RANGED_RANGE then
                moveToward(g, e.x, e.y, speed, dt)
            elseif g.attackTimer >= attackInterval() then
                g.attackTimer = 0
                attack(g, index)
            end
        end
    elseif toPlayer > C.GOLEM_FOLLOW_STOP * 1.5 then
        moveToward(g, player.x, player.y, speed * 0.6, dt)      -- nothing to fight: stay close
    end
end

-- Golems don't stand inside monsters or each other
local function separate()
    for _, g in ipairs(list) do
        for _, e in ipairs(enemies) do
            if e.kind ~= "bat" and e.kind ~= "worm" then
                local dx, dy = g.x - e.x, g.y - e.y
                local d = math.sqrt(dx * dx + dy * dy)
                local spacing = g.radius + e.radius
                if d < spacing and d > 0 then
                    g.x, g.y = e.x + dx / d * spacing, e.y + dy / d * spacing
                end
            end
        end
    end
    for i = 1, #list - 1 do
        for j = i + 1, #list do
            local a, b = list[i], list[j]
            local dx, dy = b.x - a.x, b.y - a.y
            local d = math.sqrt(dx * dx + dy * dy)
            local spacing = a.radius + b.radius
            if d < spacing and d > 0 then
                local push = (spacing - d) / 2
                a.x, a.y = a.x - dx / d * push, a.y - dy / d * push
                b.x, b.y = b.x + dx / d * push, b.y + dy / d * push
            end
        end
    end
    local w, h = love.graphics.getDimensions()
    for _, g in ipairs(list) do
        g.x = math.max(g.radius, math.min(w - g.radius, g.x))
        g.y = math.max(g.radius, math.min(h - g.radius, g.y))
    end
end

local function updateBolts(dt)
    for i = #bolts, 1, -1 do
        local b = bolts[i]
        local step = C.GOLEM_BOLT_SPEED * dt
        b.x, b.y = b.x + b.dx * step, b.y + b.dy * step
        b.travelled = b.travelled + step
        local hit = false
        for e_idx = #enemies, 1, -1 do
            local e = enemies[e_idx]
            if getDistance(b.x, b.y, e.x, e.y) < C.GOLEM_BOLT_RADIUS + e.radius then
                golemHit(e_idx, b.damage, b.stat)
                hit = true
                break
            end
        end
        if hit or b.travelled > C.GOLEM_RANGED_RANGE * 1.5 then table.remove(bolts, i) end
    end
end

-- Moves and fights every golem, and flies their bolts
function Golems.update(dt)
    local speedMult = 1 + Golems.moveSpeedBonus()
    for _, g in ipairs(list) do updateGolem(g, dt, speedMult) end
    separate()
    updateBolts(dt)
end

--
-- Drawing
--

local function setColor(c, alpha, k)
    k = k or 1
    love.graphics.setColor(c[1] * k, c[2] * k, c[3] * k, alpha or 1)
end

local function drawGolem(g)
    local t = g.type
    local x, y = g.x, g.y + math.sin(g.bob) * 1.5
    local s = g.radius / 16
    local flash = g.flash / C.HIT_FLASH_TIME

    love.graphics.setColor(0, 0, 0, 0.3)                    -- shadow
    love.graphics.ellipse("fill", g.x, g.y + 18 * s, 15 * s, 5 * s)

    -- the arms: the one toward the target swings out while attacking
    local reach = g.swing > 0 and (g.swing / C.GOLEM_SWING_TIME) * 12 * s or 0
    setColor(t.body, 1, 0.8)
    love.graphics.circle("fill", x - g.face * 15 * s, y + 2 * s, 6 * s)
    love.graphics.circle("fill", x + g.face * (15 * s + reach), y + 2 * s - reach * 0.3, 6.5 * s)

    -- body and head, rough blocks of their element
    setColor(t.body)
    love.graphics.polygon("fill", x - 12 * s, y - 6 * s, x - 8 * s, y - 14 * s, x + 8 * s, y - 14 * s,
        x + 12 * s, y - 6 * s, x + 11 * s, y + 12 * s, x - 11 * s, y + 12 * s)
    setColor(t.body, 1, 1.2)
    love.graphics.rectangle("fill", x - 7 * s, y - 24 * s, 14 * s, 11 * s, 3 * s, 3 * s)
    love.graphics.setColor(0, 0, 0, 0.85)
    love.graphics.setLineWidth(2)
    love.graphics.polygon("line", x - 12 * s, y - 6 * s, x - 8 * s, y - 14 * s, x + 8 * s, y - 14 * s,
        x + 12 * s, y - 6 * s, x + 11 * s, y + 12 * s, x - 11 * s, y + 12 * s)
    love.graphics.rectangle("line", x - 7 * s, y - 24 * s, 14 * s, 11 * s, 3 * s, 3 * s)
    love.graphics.setLineWidth(1)

    -- legs
    setColor(t.body, 1, 0.75)
    love.graphics.rectangle("fill", x - 9 * s, y + 12 * s, 6 * s, 6 * s)
    love.graphics.rectangle("fill", x + 3 * s, y + 12 * s, 6 * s, 6 * s)

    -- glowing eyes and core
    local pulse = 0.75 + 0.25 * math.sin(g.bob * 0.7)
    setColor(t.glow, 0.35 * pulse)
    love.graphics.circle("fill", x, y + 1 * s, 8 * s)
    setColor(t.glow, pulse)
    love.graphics.circle("fill", x, y + 1 * s, 4 * s)
    love.graphics.rectangle("fill", x + g.face * 1 * s - 4 * s, y - 20 * s, 3 * s, 3 * s)
    love.graphics.rectangle("fill", x + g.face * 1 * s + 1 * s, y - 20 * s, 3 * s, 3 * s)

    if flash > 0 then                                       -- red flash when hit
        love.graphics.setColor(1, 0.2, 0.2, 0.5 * flash)
        love.graphics.circle("fill", x, y - 4 * s, 18 * s)
    end

    -- health bar below
    local bw, bh = 34, 5
    local bx, by = g.x - bw / 2, g.y + 24 * s
    love.graphics.setColor(0, 0, 0, 0.7)
    love.graphics.rectangle("fill", bx - 1, by - 1, bw + 2, bh + 2)
    love.graphics.setColor(0.3, 0.1, 0.1, 1)
    love.graphics.rectangle("fill", bx, by, bw, bh)
    setColor(t.glow)
    love.graphics.rectangle("fill", bx, by, bw * math.max(0, g.hp) / g.maxHp, bh)
end

function Golems.draw()
    for _, g in ipairs(list) do drawGolem(g) end
    for _, b in ipairs(bolts) do
        setColor(b.color, 0.35)
        love.graphics.circle("fill", b.x, b.y, C.GOLEM_BOLT_RADIUS + 3)
        setColor(b.color)
        love.graphics.circle("fill", b.x, b.y, C.GOLEM_BOLT_RADIUS)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Golems
