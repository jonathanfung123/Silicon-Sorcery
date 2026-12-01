-- The Wizard's spells: Mana Detonation, Serenity Siphon and Stillwater Counter,
-- and Giant Fireball's masteries, Meteor and Cluster Bomb.
-- Uses the globals `player`, `enemies`, `blasts`, `damageNumbers`, `screenWidth` and `screenHeight`.

local C = require 'constants'
local Skills = require 'skills'
local Stats = require 'stats'
local Buffs = require 'buffs'
local Sfx = require 'sfx'
local Controls = require 'controls'
local Wave = require 'wave'
local World = require 'world'

local Sorcery = {}

local damageEnemy, getDamage                    -- from main.lua
local meteors, bombs, fires = {}, {}, {}
local purge = 0             -- Mana Detonation: seconds of safety left
local siphon                -- Serenity Siphon's channel, or nil
local stance                -- Stillwater Counter while held: { spent }, or nil

function Sorcery.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
end

-- Clears everything in flight: a new round or run
function Sorcery.reset()
    meteors, bombs, fires = {}, {}, {}
    purge, siphon, stance = 0, nil, nil
end

local function has(id)
    return Skills.find(player, id) ~= nil
end

-- What one Giant Fireball hit deals
local function fireballDamage()
    local mods = Skills.mods(player, "giant_fireball")
    return getDamage(C.DAMAGE.giant_fireball) * mods.damage
end

local function hitCircle(x, y, radius, damage)
    World.cut(x, y, radius)
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if (e.x - x)^2 + (e.y - y)^2 < (radius + e.radius)^2 then damageEnemy(i, damage, "magic", false, x, y) end
    end
end

local function flash(x, y, radius, color)
    table.insert(blasts, { x = x, y = y, radius = radius, timer = C.PORTAL_BLAST_TIME, color = color })
end

--
-- Giant Fireball
--

-- Meteor: instead of flying out, it falls on the cursor
function Sorcery.castMeteor(aimX, aimY)
    local mods = Skills.mods(player, "giant_fireball")
    local count = 1 + mods.projectiles
    for i = 1, count do
        local off = (i - (count + 1) / 2) * C.METEOR_SPREAD
        table.insert(meteors, { x = aimX + off, y = aimY, age = 0, radius = C.METEOR_RADIUS * mods.area,
                                burnRadius = C.METEOR_BURN_RADIUS * mods.area,
                                damage = fireballDamage() * C.METEOR_DAMAGE })
    end
    Sfx.play("swoosh", 0.45)
end

-- Cluster Bomb: the burst throws out smaller bombs
function Sorcery.cluster(x, y)
    local mods = Skills.mods(player, "giant_fireball")
    local turn = math.random() * 2 * math.pi     -- it decides what is hit, so it has to replay
    for i = 0, C.CLUSTER_COUNT - 1 do
        local a = turn + i * 2 * math.pi / C.CLUSTER_COUNT
        table.insert(bombs, { fromX = x, fromY = y, x = x + math.cos(a) * C.CLUSTER_REACH,
                              y = y + math.sin(a) * C.CLUSTER_REACH, age = 0,
                              radius = C.CLUSTER_RADIUS * mods.area, damage = fireballDamage() * C.CLUSTER_DAMAGE })
    end
end

--
-- Mana Detonation
--

-- Poison, burn, shock, freeze, slow and a vampire's leech
local function cleanse()
    local s = player.status
    s.poison, s.burn, s.shock, s.freeze, s.slow = 0, 0, 0, 0, 0
    s.poisonTick, s.burnTick = 0, 0
    s.bloodLeech = nil
end

-- The mana itself is taken by castSlot, which charges all of it
function Sorcery.castDetonation()
    Sorcery.releaseStillwater()     -- a held Stillwater Counter goes off first, with what it spent
    -- with Blood Magic there is no mana: the health it costs counts as what was burned
    local burned = Skills.bloodMagic(player) and Skills.healthCost(player, "mana_detonation") or player.mana
    if burned < 1 then return false end
    local mods = Skills.mods(player, "mana_detonation")
    local radius = C.DETONATION_RADIUS * mods.area
    local damage = getDamage(C.DAMAGE.mana_detonation) * burned * mods.damage
    cleanse()
    purge = C.DETONATION_SAFE_TIME
    player.invulnTimer = math.max(player.invulnTimer, purge)
    hitCircle(player.x, player.y, radius, damage)
    for ring = 1, 3 do flash(player.x, player.y, radius * ring / 3, { 0.55, 0.75, 1 }) end
    Sfx.play("emp", 0.6)
end

--
-- Serenity Siphon
--

local function indexOf(enemy)
    for i, e in ipairs(enemies) do
        if e == enemy then return i end
    end
end

local function distance(a, b)
    return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2)
end

local function release(e)
    e.attackRate = nil
end

-- The enemy nearest the cursor that is in reach, and those closest around it
local function targetsAt(aimX, aimY)
    local aim = { x = aimX, y = aimY }
    local first
    for _, e in ipairs(enemies) do
        if distance(player, e) <= C.SIPHON_RANGE and World.sight(player.x, player.y, e.x, e.y)
            and (not first or distance(aim, e) < distance(aim, first)) then first = e end
    end
    if not first or distance(aim, first) > C.SIPHON_AIM + first.radius then return {} end

    local reach = C.SIPHON_CLUSTER_RADIUS * Skills.mods(player, "serenity_siphon").area
    local near = {}
    for _, e in ipairs(enemies) do
        if e ~= first and distance(first, e) <= reach and distance(player, e) <= C.SIPHON_RANGE
            and World.sight(player.x, player.y, e.x, e.y) then
            table.insert(near, e)
        end
    end
    table.sort(near, function(a, b) return distance(first, a) < distance(first, b) end)

    local targets = { first }
    for i = 1, math.min(#near, C.SIPHON_TARGETS - 1) do table.insert(targets, near[i]) end
    for _, e in ipairs(targets) do e.attackRate = C.SIPHON_ATTACK_RATE end
    return targets
end

function Sorcery.stopSiphon()
    if not siphon then return end
    for _, e in ipairs(siphon.targets) do release(e) end
    siphon = nil
end

-- Starts the channel; main.lua stops it when the button is let go
function Sorcery.castSiphon(aimX, aimY)
    if siphon then return false end
    local targets = targetsAt(aimX, aimY)
    if #targets == 0 then return false end
    siphon = { targets = targets, tick = 0, held = 0 }
    Sfx.play("swoosh", 0.7)
end

function Sorcery.siphoning()
    return siphon ~= nil
end

-- Mana a second the siphon drains right now
function Sorcery.siphonDrain()
    return C.SIPHON_DRAIN_START + C.SIPHON_DRAIN_GROWTH * (siphon and siphon.held or 0)
end

-- One round of damage to everyone tethered. It heals you, unless Tranquil Draw,
-- which also halves it
local function siphonHit()
    local damage = getDamage(C.DAMAGE.serenity_siphon) * Skills.mods(player, "serenity_siphon").damage
    local draw = has("tranquil_draw")
    if draw then damage = damage * C.TRANQUIL_DRAW_DAMAGE end
    local dealt = 0
    for _, e in ipairs(siphon.targets) do
        local i = indexOf(e)
        if i then
            local before = e.enemy_hp
            damageEnemy(i, damage, "magic")
            dealt = dealt + math.max(0, before - math.max(0, e.enemy_hp))
        end
    end
    local heal = math.min(dealt * C.SIPHON_HEAL_PCT, player.maxHp - player.hp)
    if not draw and heal > 0 and player.hp > 0 then
        player.hp = player.hp + heal
        if heal >= 1 then
            table.insert(damageNumbers, { x = player.x, y = player.y - 50, text = "+" .. math.floor(heal),
                                          stat = "heal", timer = 0 })
        end
    end
end

local function updateSiphon(dt)
    if not siphon then return end
    local targets = siphon.targets
    -- a tether breaks when its enemy dies or gets too far away
    for i = #targets, 1, -1 do
        local e = targets[i]
        if not indexOf(e) or distance(player, e) > C.SIPHON_BREAK_RANGE
            or not World.sight(player.x, player.y, e.x, e.y) then
            release(e)
            table.remove(targets, i)
        end
    end
    -- all gone: while the button is held, take hold of whatever is at the cursor
    if #targets == 0 then
        targets = targetsAt(Controls.aim())
        siphon.targets = targets
        if #targets == 0 then return end        -- nothing tethered, nothing spent
    end

    if has("tranquil_draw") then
        local rate = C.SIPHON_MANA + C.SIPHON_MANA_EXTRA * (#targets - 1)
        player.mana = math.min(player.maxMana, player.mana + rate * dt)
    else
        -- the drain starts gently and grows the longer it is held
        siphon.held = siphon.held + dt
        if not Sorcery.pay(Skills.convertManaCost(player, Sorcery.siphonDrain()) * dt) then
            return Sorcery.stopSiphon()
        end
    end

    siphon.tick = siphon.tick + dt
    if siphon.tick >= C.SIPHON_TICK - 1e-6 then
        siphon.tick = siphon.tick - C.SIPHON_TICK
        siphonHit()
    end
end

--
-- Stillwater Counter: held like Serenity Siphon. While the button is held the Wizard stands
-- still, takes less damage and drains mana; letting go, or running dry, releases a wave
-- whose base damage grows with the mana spent.
--

-- A held spell's drain: mana, or with Blood Magic the same amount of health (never the last of it).
-- False if it can't be paid.
function Sorcery.pay(cost)
    if Skills.bloodMagic(player) then
        if player.hp <= cost + 1 then return false end
        player.hp = player.hp - cost
        return true
    end
    if player.mana < cost then return false end
    player.mana = player.mana - cost
    return true
end

-- What a held spell drains from: max mana, or max health with Blood Magic
local function pool()
    return Skills.bloodMagic(player) and player.maxHp or player.maxMana
end

function Sorcery.castStillwater()
    if stance or (Skills.bloodMagic(player) and player.hp <= 2) or (not Skills.bloodMagic(player) and player.mana < 1) then
        return false
    end
    stance = { spent = 0 }
    player.dashing = false
    Sorcery.stopSiphon()
    Sfx.play("swoosh", 1.8)
end

-- True while the player may not move, dash, attack or cast
function Sorcery.rooted()
    return stance ~= nil
end

function Sorcery.holdingStill()
    return stance ~= nil
end

-- Lets go: the wave hits everything around the Wizard
function Sorcery.releaseStillwater()
    if not stance then return end
    local spent = stance.spent
    stance = nil
    local mods = Skills.mods(player, "stillwater_counter")
    local radius = C.STILLWATER_RADIUS * mods.area
    local spec = C.DAMAGE.stillwater_counter
    local damage = getDamage(spec, spec.base + C.STILLWATER_PER_MANA * spent) * mods.damage
    hitCircle(player.x, player.y, radius, damage)
    for ring = 1, 2 do flash(player.x, player.y, radius * ring / 2, { 0.4, 0.95, 0.9 }) end
    Sfx.play("emp", 1.3)
end

local function updateStance(dt)
    if not stance then return end
    local cost = pool() * C.STILLWATER_DRAIN_PCT * dt
    if not Sorcery.pay(cost) then return Sorcery.releaseStillwater() end
    stance.spent = stance.spent + cost
end

-- Less damage taken while holding (see stats.lua)
Stats.add("damageTaken", "more", function() return stance and -C.STILLWATER_LESS_TAKEN or 0 end)

-- Less mana regeneration while holding Stillwater Counter, or Serenity Siphon without Tranquil Draw
Stats.add("manaRegen", "more", function() return stance and -C.HOLD_LESS_MANA_REGEN or 0 end)
Stats.add("manaRegen", "more", function(p)
    return siphon and not has("tranquil_draw") and -C.HOLD_LESS_MANA_REGEN or 0
end)

-- A skill still in use doesn't recharge yet
function Sorcery.running(id)
    return (id == "serenity_siphon" and siphon ~= nil) or (id == "stillwater_counter" and stance ~= nil)
end

--
-- Update and drawing
--

local function updateMeteors(dt)
    for i = #meteors, 1, -1 do
        local m = meteors[i]
        m.age = m.age + dt
        if m.age >= C.METEOR_FALL then
            table.remove(meteors, i)
            hitCircle(m.x, m.y, m.radius, m.damage)
            flash(m.x, m.y, m.radius, { 1, 0.55, 0.15 })
            table.insert(fires, { x = m.x, y = m.y, radius = m.burnRadius, left = C.METEOR_BURN_TIME,
                                  tick = 0, damage = getDamage(C.DAMAGE.meteor_burn) * Skills.damageMult(player, "giant_fireball") })
            Sfx.play("explosion", 0.6)
        end
    end
    for i = #fires, 1, -1 do
        local f = fires[i]
        f.left, f.tick = f.left - dt, f.tick + dt
        if f.tick >= C.METEOR_BURN_TICK then
            f.tick = f.tick - C.METEOR_BURN_TICK
            hitCircle(f.x, f.y, f.radius, f.damage)
        end
        if f.left <= 0 then table.remove(fires, i) end
    end
end

function Sorcery.update(dt)
    updateMeteors(dt)
    for i = #bombs, 1, -1 do
        local b = bombs[i]
        b.age = b.age + dt
        if b.age >= C.CLUSTER_FUSE then
            table.remove(bombs, i)
            hitCircle(b.x, b.y, b.radius, b.damage)
            flash(b.x, b.y, b.radius, { 1, 0.45, 0.1 })
            Sfx.play("explosion", 1.4)
        end
    end
    updateSiphon(dt)
    updateStance(dt)
    if purge > 0 then
        purge = purge - dt
        cleanse()           -- the ground can't leave anything on you either
    end
end

-- Under everyone: burning ground and where meteors will land
function Sorcery.drawGround()
    local time = love.timer.getTime()
    for _, f in ipairs(fires) do
        local fade = math.min(1, f.left)
        love.graphics.setColor(0.35, 0.08, 0.02, 0.45 * fade)
        love.graphics.circle("fill", f.x, f.y, f.radius)
        for i = 1, 22 do        -- little flames all over it
            local a, d = i * 2.4, f.radius * math.sqrt((i - 0.5) / 22)
            local x, y = f.x + math.cos(a) * d, f.y + math.sin(a) * d
            local flick = math.sin(time * 11 + i * 1.7) * 3
            love.graphics.setColor(1, 0.4, 0.05, 0.9 * fade)
            love.graphics.polygon("fill", x - 5, y, x + 5, y, x + flick * 0.5, y - 13 - flick)
            love.graphics.setColor(1, 0.85, 0.2, 0.9 * fade)
            love.graphics.polygon("fill", x - 2, y, x + 2, y, x + flick * 0.3, y - 6)
        end
    end
    for _, m in ipairs(meteors) do
        local p = m.age / C.METEOR_FALL
        love.graphics.setColor(1, 0.45, 0.1, 0.15 + 0.2 * p)
        love.graphics.circle("fill", m.x, m.y, m.radius * p)
        love.graphics.setColor(1, 0.55, 0.15, 0.9)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", m.x, m.y, m.radius)
        love.graphics.setLineWidth(1)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Over everyone: meteors, bombs, tethers, the stance and the safety bubble
function Sorcery.draw()
    for _, m in ipairs(meteors) do
        local left = 1 - m.age / C.METEOR_FALL
        local x, y = m.x + 140 * left, m.y - 420 * left
        for i = 4, 1, -1 do         -- its tail
            love.graphics.setColor(1, 0.35 + 0.1 * (4 - i), 0.05, 0.25 + 0.1 * (4 - i))
            love.graphics.circle("fill", x + i * 12, y - i * 34, 24 - i * 4)
        end
        love.graphics.setColor(0.25, 0.12, 0.08, 1)
        love.graphics.circle("fill", x, y, 24, 9)
        love.graphics.setColor(1, 0.55, 0.1, 1)
        love.graphics.circle("line", x, y, 24, 9)
        love.graphics.circle("fill", x - 6, y + 6, 8, 7)
    end
    for _, b in ipairs(bombs) do
        local p = math.min(1, b.age / C.CLUSTER_FUSE)
        local x = b.fromX + (b.x - b.fromX) * p
        local y = b.fromY + (b.y - b.fromY) * p - math.sin(p * math.pi) * 30
        love.graphics.setColor(1, 0.45, 0.05, 0.5)
        love.graphics.circle("fill", x, y, 12)
        love.graphics.setColor(1, 0.85, 0.3, 1)
        love.graphics.circle("fill", x, y, 6)
    end
    local time = love.timer.getTime()
    if siphon then
        for _, e in ipairs(siphon.targets) do
            -- what is drawn out flows from them to you
            Wave.draw(e.x, e.y, player.x, player.y, Wave.COLORS.siphon)
            love.graphics.setColor(0.4, 0.95, 0.9, 0.85)
            love.graphics.circle("line", e.x, e.y, e.radius + 5)
        end
    end
    if stance then
        love.graphics.setColor(0.4, 0.95, 0.9, 0.2)
        love.graphics.circle("fill", player.x, player.y, 34)
        love.graphics.setColor(0.7, 1, 0.97, 0.95)
        love.graphics.circle("line", player.x, player.y, 34)
        -- the inner ring is the mana left to pour in
        local left = Skills.bloodMagic(player) and player.hp / player.maxHp or player.mana / math.max(1, player.maxMana)
        love.graphics.circle("line", player.x, player.y, 34 * math.max(0, left))
    end
    if purge > 0 then
        love.graphics.setColor(0.55, 0.75, 1, 0.3)
        love.graphics.circle("fill", player.x, player.y, 38)
        love.graphics.setColor(1, 1, 1, 0.95)
        love.graphics.setLineWidth(3)
        love.graphics.circle("line", player.x, player.y, 38)
        love.graphics.setLineWidth(1)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- What is under way for one hero (see heroes.lua)
function Sorcery.export()
    return { meteors, bombs, fires, purge, siphon, stance }
end

function Sorcery.import(s)
    meteors, bombs, fires, purge, siphon, stance = s[1], s[2], s[3], s[4], s[5], s[6]
end

function Sorcery.fresh()
    return { {}, {}, {}, 0 }
end

Buffs.add(function()
    local list = {}
    local unit = Skills.bloodMagic(player) and "health" or "mana"
    if stance then
        table.insert(list, { name = "Stillwater Counter", icon = "shield", color = { 0.4, 0.95, 0.9 },
            text = "50% less damage taken and 75% less mana regeneration while you hold it. Spent "
                .. math.floor(stance.spent) .. " " .. unit .. " so far." })
    end
    if siphon and not has("tranquil_draw") then
        table.insert(list, { name = "Serenity Siphon", icon = "regen", color = { 0.4, 0.95, 0.9 },
            text = "Draining " .. math.floor(Skills.convertManaCost(player, Sorcery.siphonDrain()) + 0.5)
                .. " " .. unit .. " a second, more the longer you hold it, with 75% less mana regeneration." })
    end
    if purge > 0 then
        table.insert(list, { name = "Mana Detonation", icon = "aegis", color = { 0.55, 0.75, 1 }, time = purge,
                             text = "Nothing can hurt you." })
    end
    return list
end)

return Sorcery
