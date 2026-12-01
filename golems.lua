-- The Golemancer's golems: summoned by her skills, one of each kind at a time. Each fights
-- the enemies near it, runs back to her when they drift too far apart, and has its own
-- health. While a golem lives it buffs every ally (her and the golems), see the TYPES below.
-- Uses the globals `player`, `enemies` and `blasts` from main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local Skills = require 'skills'
local Stats = require 'stats'
local Buffs = require 'buffs'
local Sfx = require 'sfx'
local Cyber = require 'cyber'     -- its turret is a target like a golem

local World = require 'world'
local Nav = require 'nav'
local Collide = require 'collide'

local Golems = {}

local list = {}         -- living golems, her small ones among them
local bolts = {}        -- the ranged golems' shots
local waiting = {}      -- seconds until each fallen small golem comes back
local damageEnemy, getDistance, getPower, getDamage     -- from main.lua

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
    gold_golem  = { name = "Gold Golem",  melee = true,  stat = "physical",
                    body = { 0.72, 0.58, 0.2 }, glow = { 1, 0.9, 0.45 } },
}

-- Her small golems, her basic attack: C.MINION_COUNT of them always out (each back
-- C.MINION_RESPAWN seconds after it falls). They follow the mouse and punch the enemy
-- nearest it. They aren't summoned by a skill, don't count toward C.GOLEM_MAX, and buff no one.
local MINION = { name = "Golem", melee = true, stat = "magic", armor = C.MINION_ARMOR,
                 body = { 0.5, 0.42, 0.62 }, glow = { 0.8, 0.6, 1 } }

-- The Priest's auras on a golem: Divinity, Transcendence and Sanctity. priest.lua needs this
-- module, so it hands these in when it loads; until then they do nothing.
Golems.aura = {
    reduction = function() return 0 end,    -- damage reduction
    power = function() return 0 end,        -- physical and magic power
    regen = function() return 0 end,        -- health a second
    moreSpeed = function() return 0 end,    -- more move speed
}

function Golems.setup(deps)
    damageEnemy, getDistance, getPower, getDamage = deps.damageEnemy, deps.getDistance, deps.getPower, deps.getDamage
end

function Golems.reset()
    list, bolts, waiting = {}, {}, {}
    player.golemArea = 0
end

function Golems.list()
    return list
end

local function find(id)
    for i, g in ipairs(list) do
        if g.id == id and not g.minion then return g, i end
    end
end

-- The golems her skills summoned, oldest first (not her small ones)
local function summoned()
    local out = {}
    for _, g in ipairs(list) do
        if not g.minion then table.insert(out, g) end
    end
    return out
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
    return 1 + C.ELEMENTALIST_PER_GOLEM * #summoned()
end

local function buff(id, amount)
    return Golems.alive(id) and amount * buffMult() or 0
end

function Golems.armorBonus() return buff("stone_golem", C.STONE_GOLEM_ARMOR) end
function Golems.damageBonus() return buff("fire_golem", C.FIRE_GOLEM_DAMAGE) end
function Golems.regenPct() return buff("water_golem", C.WATER_GOLEM_REGEN_PCT) end
function Golems.attackSpeedBonus() return buff("wind_golem", C.WIND_GOLEM_ATTACK_SPEED) end
function Golems.moveSpeedBonus() return buff("wind_golem", C.WIND_GOLEM_MOVE_SPEED) end
function Golems.areaBonus() return buff("gold_golem", C.GOLD_GOLEM_AREA) end
function Golems.critBonus() return buff("gold_golem", C.GOLD_GOLEM_CRIT) end

-- The lines the pause screen shows for the buffs that are up
function Golems.describeBuffs()
    local lines = {}
    local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end
    if Golems.armorBonus() > 0 then table.insert(lines, "+" .. math.floor(Golems.armorBonus() + 0.5) .. " armor") end
    if Golems.damageBonus() > 0 then table.insert(lines, "+" .. pct(Golems.damageBonus()) .. " increased damage") end
    if Golems.regenPct() > 0 then table.insert(lines, pct(Golems.regenPct()) .. " of max HP regen per second") end
    if Golems.areaBonus() > 0 then
        table.insert(lines, "+" .. pct(Golems.areaBonus()) .. " increased area of effect, +" .. pct(Golems.critBonus()) .. " crit chance")
    end
    if Golems.attackSpeedBonus() > 0 then
        table.insert(lines, "+" .. pct(Golems.attackSpeedBonus()) .. " increased attack speed, +"
            .. pct(Golems.moveSpeedBonus()) .. " increased move speed")
    end
    return lines
end

--
-- Stats
--

-- Their power is the Golemancer's magic power, whichever damage type they deal. It starts
-- at 0, like hers: their hits have their own base damage (C.DAMAGE.golem_melee and golem_ranged).
local function power()
    return getPower("magic")
end

local function maxHpFor(g)
    if g and g.minion then
        return (C.MINION_BASE_HP + C.MINION_HP_PER_POWER * power()) * (g.shard and C.SPLINTER_STATS or 1)
    end
    return C.GOLEM_BASE_HP + C.GOLEM_HP_PER_POWER * power()
end

-- Seconds between attacks: the same attack speed as the Golemancer
local function attackInterval()
    return C.BASE_SHOOT_RATE / Stats.attackSpeed(player)
end

--
-- Summoning, damage and death
--

local splinter         -- below

-- Takes a golem off the field. `died`: it was killed, rather than replaced by a new summon.
local function remove(g, died)
    for i, other in ipairs(list) do
        if other == g then
            table.remove(list, i)
            table.insert(blasts, { x = g.x, y = g.y, radius = g.minion and 28 or 45, timer = C.PORTAL_BLAST_TIME,
                                   color = g.type.body })
            Sfx.play("death", g.minion and 1.1 or 0.7)
            if g.minion and not g.shard then table.insert(waiting, C.MINION_RESPAWN) end     -- back in a moment
            if died and not g.minion and Skills.find(player, "splintering") then splinter(g) end
            return
        end
    end
end

-- Summons the golem for a skill next to the Golemancer at full health, replacing the
-- one of that kind already out, or the oldest golem if C.GOLEM_MAX are out.
-- Returns true, so the skill goes on cooldown.
function Golems.summon(id)
    local _, i = find(id)
    local out = summoned()
    if i then
        table.remove(list, i)
    elseif #out >= C.GOLEM_MAX then
        remove(out[1])          -- the list runs oldest first: a new kind replaces the oldest
    end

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

-- One of her small golems appears at full health: beside her, or round (x, y) for a
-- `shard` (Splintering), which is weaker and never comes back
local function summonMinion(x, y, shard)
    local a = math.random() * 2 * math.pi
    local from = x and C.GOLEM_RADIUS or C.GOLEM_SPAWN_DIST
    local g = {
        id = "basic", type = MINION, minion = true, shard = shard,
        x = (x or player.x) + math.cos(a) * from,
        y = (y or player.y) + math.sin(a) * from,
        radius = shard and C.MINION_RADIUS * 0.8 or C.MINION_RADIUS,
        attackTimer = 0, swing = 0, invuln = 0, flash = 0, face = 1,
        bob = math.random() * 2 * math.pi,
    }
    g.maxHp = maxHpFor(g)
    g.hp = g.maxHp
    table.insert(list, g)
    table.insert(blasts, { x = g.x, y = g.y, radius = 24, timer = C.PORTAL_BLAST_TIME, color = MINION.glow })
end

-- Splintering: a skill's golem that dies breaks into small golems where it fell
splinter = function(g)
    for _ = 1, C.SPLINTER_COUNT do summonMinion(g.x, g.y, true) end
end

-- A Golemancer always has her small golems: any missing (a new run) start coming at once,
-- and each fallen one comes back when its wait is up
local function keepMinions(dt)
    if player.weapon ~= "focus" then return end
    local count = #waiting
    for _, g in ipairs(list) do
        if g.minion and not g.shard then count = count + 1 end     -- Splintering's don't take a place
    end
    for _ = count + 1, C.MINION_COUNT do table.insert(waiting, 0) end
    for i = #waiting, 1, -1 do
        waiting[i] = waiting[i] - dt
        if waiting[i] <= 0 then
            table.remove(waiting, i)
            summonMinion()
        end
    end
end

-- An enemy's hit on a golem: armor (melee golems' own, plus a Stone Golem's) and Rock Solid scale it down
function Golems.hurt(g, amount)
    local was = Heroes.current()
    Heroes.use(g.owner or was)
    local function done()
        Heroes.use(was)
    end
    if g.isTurret then
        Cyber.hurtTurret(g, amount)
        return done()
    end
    if g.invuln > 0 or g.hp <= 0 then return done() end
    local armor = (g.type.armor or (g.type.melee and C.MELEE_GOLEM_ARMOR or C.RANGED_GOLEM_ARMOR)) + Golems.armorBonus()
    local reduced = Skills.find(player, "rock_solid") and C.ROCK_SOLID_REDUCTION or 0     -- reduced damage taken
    local divinity = math.min(0.95, Golems.aura.reduction(g))                            -- a Priest's aura
    g.hp = g.hp - amount * C.ARMOR_SCALE / (C.ARMOR_SCALE + armor) * (1 - divinity) * Stats.incMult(-reduced)
    g.invuln = C.GOLEM_INVULN_TIME
    g.flash = C.HIT_FLASH_TIME
    if g.hp <= 0 then remove(g, true) end
    done()
end

-- The first golem a circle touches, or the Gunslinger's turret, or nil
-- Any hero's golem or turret there. It remembers whose it is, for Golems.hurt.
function Golems.touching(x, y, radius)
    local was, found = Heroes.current(), nil
    for n = 1, Heroes.count() do
        Heroes.use(n)
        for _, g in ipairs(list) do
            if (g.x - x) ^ 2 + (g.y - y) ^ 2 < (g.radius + radius) ^ 2 then found = g break end
        end
        found = found or Cyber.touching(x, y, radius)
        if found then
            found.owner = n
            break
        end
    end
    Heroes.use(was)
    return found
end

-- A new round: they come along to wherever she starts, healed
function Golems.startRound()
    for i, g in ipairs(list) do
        local a = i * 2 * math.pi / #list
        g.x = player.x + math.cos(a) * C.GOLEM_SPAWN_DIST
        g.y = player.y + math.sin(a) * C.GOLEM_SPAWN_DIST
        g.maxHp = maxHpFor(g)
        g.hp = g.maxHp
    end
    for i = 1, #waiting do waiting[i] = 0 end      -- the fallen small golems come back at once
    bolts = {}
end

--
-- Fighting
--

local function nearestEnemy(g, reach)
    local best, bestD = nil, reach
    for i, e in ipairs(enemies) do
        local d = getDistance(g.x, g.y, e.x, e.y) - e.radius
        -- a slam can't cross a cliff, and a bolt wants a clear line
        local reachable
        if g.type.melee then reachable = World.sameHeight(g, e)
        else reachable = World.sight(g.x, g.y, e.x, e.y) end
        if d < bestD and reachable then best, bestD = i, d end
    end
    return best, bestD
end

-- Volatile Golems: an enemy a golem kills may burst, hurting the enemies around it.
-- The burst's own kills don't burst again.
local function explode(x, y)
    World.cut(x, y, C.VOLATILE_RADIUS)
    local damage = getDamage(C.DAMAGE.volatile_golems) * Skills.damageMult(player, "volatile_golems")
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if getDistance(x, y, e.x, e.y) < C.VOLATILE_RADIUS + e.radius then damageEnemy(i, damage, "magic", false, x, y) end
    end
    table.insert(blasts, { x = x, y = y, radius = C.VOLATILE_RADIUS, timer = C.PORTAL_BLAST_TIME,
                           color = { 0.75, 0.45, 1 } })
    Sfx.play("explosion", 1.2)
end

-- A golem's hit on enemy `index`, with the chance of a burst if it kills
local function golemHit(index, amount, stat, fromX, fromY)
    local e = enemies[index]
    damageEnemy(index, amount, stat, false, fromX, fromY)
    if enemies[index] ~= e and Skills.find(player, "volatile_golems")
        and math.random() < C.VOLATILE_CHANCE then
        explode(e.x, e.y)
    end
end

-- Empowered Cores: golems deal increased damage, added to her other increases
local function damageFor(g, spec)
    local empowered = Skills.find(player, "empowered_cores") and C.EMPOWERED_CORES_DAMAGE or 0
    -- Transcendence counts where the golem stands, not where she does
    local transcendence = Golems.aura.power(g) - Golems.aura.power(player)
    return (getDamage(spec) + (spec.magic or 0) * transcendence) * Skills.damageMult(player, g.id, empowered)
end

local function moveToward(g, x, y, speed, dt)
    local dx, dy = x - g.x, y - g.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1 then return end
    local step = math.min(d, speed * dt)
    g.x, g.y = g.x + dx / d * step, g.y + dy / d * step
    if math.abs(dx) > 2 then g.face = dx > 0 and 1 or -1 end
end

-- Steps a ranged golem away from every enemy within C.GOLEM_KEEP_AWAY, pulled a little
-- toward the Golemancer so it backs off toward her rather than off into the crowd.
-- Returns true if it had anything to get away from.
local function keepAway(g, speed, dt)
    local ax, ay = 0, 0
    for _, e in ipairs(enemies) do
        local dx, dy = g.x - e.x, g.y - e.y
        local d = math.sqrt(dx * dx + dy * dy)
        local gap = d - e.radius - g.radius
        if gap < C.GOLEM_KEEP_AWAY and d > 0 then
            local weight = 1 - math.max(0, gap) / C.GOLEM_KEEP_AWAY     -- closer pushes harder
            ax, ay = ax + dx / d * weight, ay + dy / d * weight
        end
    end
    if ax == 0 and ay == 0 then return false end

    local px, py = player.x - g.x, player.y - g.y
    local pd = math.sqrt(px * px + py * py)
    if pd > 0 then ax, ay = ax + px / pd * 0.35, ay + py / pd * 0.35 end
    local len = math.sqrt(ax * ax + ay * ay)
    if len < 0.01 then return true end
    g.x, g.y = g.x + ax / len * speed * dt, g.y + ay / len * speed * dt
    if math.abs(ax) > 0.05 then g.face = ax > 0 and -1 or 1 end    -- still facing the threat
    return true
end

-- As many as the Golemancer's basic attack fires: 1, plus extra projectiles
local function projectileCount()
    return 1 + Skills.mods(player, "basic").projectiles
end

-- Melee golems slam an area around their target; ranged golems fire as many bolts as her basic attack
-- does, in a fan. Crits roll on the Golemancer's crit chance (in damageEnemy).
local function attack(g, index)
    local e = enemies[index]
    g.face = e.x > g.x and 1 or -1
    if g.type.melee then
        -- a slam that hits everything around the target, wider with area bonuses
        g.swing = C.GOLEM_SWING_TIME
        local radius = C.GOLEM_MELEE_AREA * Skills.mods(player, g.id).area
        local x, y = e.x, e.y
        local damage = damageFor(g, C.DAMAGE.golem_melee)
        -- pick the targets first: a kill can set off a Volatile Golems burst that
        -- removes other enemies from the list partway through
        local targets = {}
        for _, other in ipairs(enemies) do
            if getDistance(x, y, other.x, other.y) < radius + other.radius then table.insert(targets, other) end
        end
        for _, target in ipairs(targets) do
            for i, current in ipairs(enemies) do
                if current == target then golemHit(i, damage, g.type.stat, g.x, g.y) break end
            end
        end
        table.insert(blasts, { x = x, y = y, radius = radius, timer = C.PORTAL_BLAST_TIME * 0.6,
                               color = g.type.glow })
        Sfx.play("hit", g.id == "stone_golem" and 0.7 or 1.1)
    else
        local count = projectileCount()
        local center = math.atan2(e.y - g.y, e.x - g.x)
        for i = 1, count do
            local a = center + (i - (count + 1) / 2) * math.rad(10)
            table.insert(bolts, {
                x = g.x, y = g.y - 6, dx = math.cos(a), dy = math.sin(a),
                damage = damageFor(g, C.DAMAGE.golem_ranged), stat = g.type.stat,
                color = g.type.glow, travelled = 0,
            })
        end
        g.swing = C.GOLEM_SWING_TIME * 0.6
    end
end

-- The enemy nearest the mouse, within C.MINION_TARGET_RANGE of it, or nil: her small golems' target
local function nearestToMouse(mx, my)
    local best, bestD = nil, C.MINION_TARGET_RANGE
    for _, e in ipairs(enemies) do
        local d = getDistance(mx, my, e.x, e.y) - e.radius
        if d < bestD then best, bestD = e, d end
    end
    return best
end

-- A small golem walks toward (x, y): straight if nothing is in the way, else round walls,
-- cliffs and water by the map's paths. Thorns in its way it punches through, at its
-- attack speed.
local function stepTo(g, x, y, speed, dt)
    local dx, dy = x - g.x, y - g.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1 then return end
    dx, dy = dx / d, dy / d
    if World.big and not Nav.clear(g.x, g.y, x, y, g.radius * 0.7) then
        local px, py = Nav.toward(g.x, g.y, x, y, g.radius * 0.7)
        if px then dx, dy = px, py end
    end
    local step = math.min(d, speed * dt)
    g.x, g.y = g.x + dx * step, g.y + dy * step
    if math.abs(dx) > 0.1 then g.face = dx > 0 and 1 or -1 end

    -- a thicket just ahead: punch it
    local reach = g.radius * 0.7 + C.GOLEM_MELEE_REACH
    if World.big and g.attackTimer >= attackInterval()
        and Collide.vineAt(g.x + dx * reach, g.y + dy * reach, g.radius * 0.5) then
        g.attackTimer = 0
        g.swing = C.GOLEM_SWING_TIME
        World.cut(g.x + dx * reach, g.y + dy * reach, g.radius * 0.5, C.MINION_THORN_SHARE)
        Sfx.play("hit", 1.6)
    end
end

-- A small golem's punch: one enemy, no area
local function punch(g, index)
    local e = enemies[index]
    g.face = e.x > g.x and 1 or -1
    g.swing = C.GOLEM_SWING_TIME
    golemHit(index, damageFor(g, C.DAMAGE.minion) * (g.shard and C.SPLINTER_STATS or 1), g.type.stat, g.x, g.y)
    Sfx.play("hit", 1.4)
end

-- One of her small golems: after the enemy nearest the mouse, or else gathered round the
-- mouse, the `slot`th of `of` places round it
local function updateMinion(g, dt, speed, target, mx, my, slot, of)
    if target then
        local index
        for i, e in ipairs(enemies) do
            if e == target then index = i break end
        end
        if not index then return end        -- another golem's punch just killed it
        local gap = getDistance(g.x, g.y, target.x, target.y) - target.radius - g.radius
        if gap > C.GOLEM_MELEE_REACH or not World.sameHeight(g, target) then
            stepTo(g, target.x, target.y, speed, dt)       -- up the stairs, if it is on a cliff
        elseif g.attackTimer >= attackInterval() then
            g.attackTimer = 0
            punch(g, index)
        end
        return
    end
    local a = slot * 2 * math.pi / of
    local x, y = mx + math.cos(a) * C.MINION_GATHER, my + math.sin(a) * C.MINION_GATHER
    if getDistance(g.x, g.y, x, y) > 6 then stepTo(g, x, y, speed, dt) end
end

local function updateGolem(g, dt, speedMult, minion)
    -- health follows her magic power; growing max HP grows current HP with it
    local maxHp = maxHpFor(g)
    if maxHp > g.maxHp then g.hp = g.hp + (maxHp - g.maxHp) end
    g.maxHp = maxHp
    g.hp = math.min(g.maxHp, g.hp + (g.maxHp * Golems.regenPct() + Golems.aura.regen(g)) * dt)    -- Water Golem, Sanctity

    g.invuln = math.max(0, g.invuln - dt)
    g.flash = math.max(0, g.flash - dt)
    g.swing = math.max(0, g.swing - dt)
    g.attackTimer = g.attackTimer + dt
    g.bob = g.bob + dt * 6

    local speed = C.GOLEM_SPEED * speedMult * (1 + Golems.aura.moreSpeed(g))     -- Sanctity
    local toPlayer = getDistance(g.x, g.y, player.x, player.y)

    -- far behind (a teleport, a new map): it appears beside her
    if toPlayer > C.GOLEM_TELEPORT_DIST then
        local a = math.random() * 2 * math.pi
        g.x, g.y = player.x + math.cos(a) * C.GOLEM_SPAWN_DIST, player.y + math.sin(a) * C.GOLEM_SPAWN_DIST
        g.following = false
        return
    end

    if g.minion then        -- her small golems go where the mouse is, however far from her
        updateMinion(g, dt, C.MINION_SPEED * speedMult * (1 + Golems.aura.moreSpeed(g)),
            minion.target, minion.x, minion.y, minion.slot, minion.of)
        minion.slot = minion.slot + 1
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
            -- ranged golems back away from enemies that get close, shooting as they go
            local fleeing = keepAway(g, speed, dt)
            if not fleeing and gap > C.GOLEM_RANGED_RANGE then
                moveToward(g, e.x, e.y, speed, dt)
            end
            if gap <= C.GOLEM_RANGED_RANGE and g.attackTimer >= attackInterval() then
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
    for _, g in ipairs(list) do
        g.x, g.y = World.clamp(g.x, g.y, g.radius)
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
                golemHit(e_idx, b.damage, b.stat, e.x - b.dx, e.y - b.dy)
                hit = true
                break
            end
        end
        if hit or b.travelled > C.GOLEM_RANGED_RANGE * 1.5 then table.remove(bolts, i) end
    end
end

-- Moves and fights every golem, and flies their bolts. (mouseX, mouseY) is where her
-- small golems are sent.
function Golems.update(dt, mouseX, mouseY)
    player.golemArea = Golems.areaBonus()      -- Gold Golem, read by Skills.mods
    keepMinions(dt)
    local speedMult = 1 + Golems.moveSpeedBonus()
    local minion = { target = nearestToMouse(mouseX, mouseY), x = mouseX, y = mouseY, slot = 0,
                     of = math.max(1, #list - #summoned()) }
    for _, g in ipairs(list) do updateGolem(g, dt, speedMult, minion) end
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

-- One of her small golems: a round pebble with glowing eyes and a stubby fist that pops
-- out when it punches. It hops a little as it goes.
local function drawPebble(g)
    local t = g.type
    local r = g.radius
    local hop = math.abs(math.sin(g.bob)) * 2
    local x, y = g.x, g.y - hop
    local flash = g.flash / C.HIT_FLASH_TIME

    love.graphics.setColor(0, 0, 0, 0.3)                    -- shadow, smaller as it hops up
    love.graphics.ellipse("fill", g.x, g.y + r * 0.85, r * (0.95 - hop * 0.04), r * 0.32)

    -- the fist, toward its target while punching
    if g.swing > 0 then
        local out = (g.swing / C.GOLEM_SWING_TIME) * r * 0.8
        setColor(t.body, 1, 0.85)
        love.graphics.circle("fill", x + g.face * (r * 0.9 + out), y + r * 0.15, r * 0.4)
        love.graphics.setColor(0, 0, 0, 0.85)
        love.graphics.circle("line", x + g.face * (r * 0.9 + out), y + r * 0.15, r * 0.4)
    end

    -- the pebble: a little wider than tall, lit from the top left
    setColor(t.body, 1, 0.8)
    love.graphics.ellipse("fill", x, y, r * 1.08, r)
    setColor(t.body, 1, 1.05)
    love.graphics.ellipse("fill", x - r * 0.12, y - r * 0.12, r * 0.85, r * 0.78)
    setColor(t.body, 1, 1.35)
    love.graphics.ellipse("fill", x - r * 0.4, y - r * 0.45, r * 0.28, r * 0.18)
    -- a few specks of grit
    setColor(t.body, 1, 0.6)
    love.graphics.circle("fill", x + r * 0.45, y + r * 0.4, r * 0.1)
    love.graphics.circle("fill", x - r * 0.5, y + r * 0.35, r * 0.08)
    love.graphics.circle("fill", x + r * 0.15, y + r * 0.62, r * 0.07)
    love.graphics.setColor(0, 0, 0, 0.85)
    love.graphics.setLineWidth(1.5)
    love.graphics.ellipse("line", x, y, r * 1.08, r)
    love.graphics.setLineWidth(1)

    -- glowing eyes, looking the way it faces
    local pulse = 0.75 + 0.25 * math.sin(g.bob * 0.7)
    local ex = x + g.face * r * 0.28
    setColor(t.glow, 0.35 * pulse)
    love.graphics.circle("fill", ex, y - r * 0.15, r * 0.55)
    setColor(t.glow, pulse)
    love.graphics.rectangle("fill", ex - r * 0.4, y - r * 0.3, r * 0.26, r * 0.3)
    love.graphics.rectangle("fill", ex + r * 0.14, y - r * 0.3, r * 0.26, r * 0.3)

    if flash > 0 then                                       -- red flash when hit
        love.graphics.setColor(1, 0.2, 0.2, 0.5 * flash)
        love.graphics.ellipse("fill", x, y, r * 1.08, r)
    end

    local barW = C.GOLEM_BAR_W * 0.55
    Golems.drawBar(g.x - barW / 2, g.y + r + 5, barW, 3, g.hp / g.maxHp, t.glow)
end

local function drawGolem(g)
    if g.minion then return drawPebble(g) end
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

    Golems.drawBar(g.x - C.GOLEM_BAR_W / 2, g.y + 24 * s, C.GOLEM_BAR_W, C.GOLEM_BAR_H, g.hp / g.maxHp, t.glow)
end

-- A golem's health bar with its top left at (bx, y)
function Golems.drawBar(bx, y, bw, bh, share, color)
    share = math.max(0, math.min(1, share))
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.rectangle("fill", bx - 2, y - 2, bw + 4, bh + 4, 2, 2)
    love.graphics.setColor(0.3, 0.1, 0.1, 1)
    love.graphics.rectangle("fill", bx, y, bw, bh)
    setColor(color)
    love.graphics.rectangle("fill", bx, y, bw * share, bh)
    love.graphics.setColor(1, 1, 1, 0.5)
    love.graphics.rectangle("line", bx - 0.5, y - 0.5, bw + 1, bh + 1)
end

-- The golems' health on the HUD: a row each, name then bar, from (x, y) down.
-- Returns the height used.
function Golems.drawHud(font, x, y)
    love.graphics.setFont(font)
    local rowH = font:getHeight() + 6
    local list = summoned()             -- her small golems get no row
    for i, g in ipairs(list) do
        local top = y + (i - 1) * rowH
        local labelW = font:getWidth("Water Golem") + 8
        love.graphics.setColor(0, 0, 0, 0.75)
        love.graphics.rectangle("fill", x - 4, top - 2, labelW + C.GOLEM_HUD_BAR_W + 12, rowH - 2, 4, 4)
        setColor(g.type.glow)
        love.graphics.print(g.type.name, x, top)
        Golems.drawBar(x + labelW, top + (font:getHeight() - C.GOLEM_HUD_BAR_H) / 2,
            C.GOLEM_HUD_BAR_W, C.GOLEM_HUD_BAR_H, g.hp / g.maxHp, g.type.glow)
    end
    love.graphics.setColor(1, 1, 1, 1)
    return #list * rowH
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

-- One hero's golems (see heroes.lua)
function Golems.export()
    return { list, bolts, waiting }
end

function Golems.import(s)
    list, bolts, waiting = s[1], s[2], s[3] or {}
end

function Golems.fresh()
    return { {}, {}, {} }
end

-- The Fire and Wind Golems' buffs are increases (see stats.lua)
Stats.add("damage", "increased", function() return Golems.damageBonus() end)
Stats.add("attackSpeed", "increased", function() return Golems.attackSpeedBonus() end)
Stats.add("moveSpeed", "increased", function() return Golems.moveSpeedBonus() end)

-- Each living golem's buff on the status bar
Buffs.add(function()
    local list = {}
    local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end
    local function add(id, icon, text)
        if Golems.alive(id) then
            table.insert(list, { name = Golems.TYPES[id].name, icon = icon, color = Golems.TYPES[id].glow, text = text })
        end
    end
    add("stone_golem", "shield", "+" .. math.floor(Golems.armorBonus() + 0.5) .. " armor for you and your golems.")
    add("fire_golem", "burst", pct(Golems.damageBonus()) .. " increased damage for you and your golems.")
    add("water_golem", "regen", "You and your golems regenerate " .. pct(Golems.regenPct()) .. " of max HP a second.")
    add("wind_golem", "boot", pct(Golems.attackSpeedBonus()) .. " increased attack speed and "
        .. pct(Golems.moveSpeedBonus()) .. " increased move speed for you and your golems.")
    add("gold_golem", "crosshair", pct(Golems.areaBonus()) .. " increased area of effect and +"
        .. pct(Golems.critBonus()) .. " crit chance for you and your golems.")
    return list
end)

return Golems
