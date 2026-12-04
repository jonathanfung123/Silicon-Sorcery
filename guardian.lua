-- The Guardian: a melee hero with a shield. The framework of the class: its basic attack,
-- its blocking, two active skills (Shield Slam, Bulwark) and its masteries (Unbreakable,
-- Stalwart). Uses the globals `player`, `enemies` and `blasts` from main.lua.
--
-- Left click bashes with the shield: a short cone in front that knocks enemies back, again
-- and again while held. The Guardian starts with 25% block chance (classes.lua; blocked hits
-- see Guardian.blocked, called from hurtPlayer in main.lua). On the player: shieldAngle the
-- way it faces, bulwarkTimer while Bulwark lasts.

local C = require 'constants'
local Knock = require 'knock'
local Effects = require 'effects'
local World = require 'world'
local Skills = require 'skills'
local Stats = require 'stats'
local Levels = require 'levels'
local Sfx = require 'sfx'
local Heroes = require 'heroes'
local Buffs = require 'buffs'
local CharSheet = require 'charsheet'

local Guardian = {}

local MARK_TIME = 0.2           -- how long a bash's cone is shown
-- The bash on the sheet (tools/guardian_sheet.py): seconds from the start until each of
-- its frames ends: pulled back, driven out, recovering
local BASH_TIMES = { 0.06, 0.16, 0.28 }
local BASH_FRAMES = { "bash_a", "bash_b", "bash_c" }
local SHAKE = 4                 -- the screen, when a bash connects

local damageEnemy, getDamage, armorOf    -- from main.lua
local queued = false            -- a click still waiting to bash
local wait = 0                  -- seconds until the next bash
local marks = {}                -- bash cones being shown: { x, y, angle, reach, arc, timer, color }
local bash = false              -- the bash being shown on the sheet: { t, angle }, or false

-- Which frame of the sheet to show, and the way to face: the bash while it plays, or
-- nothing to stand or walk
local function sheetPose()
    if player.hp <= 0 then return end
    if bash then
        for i, ends in ipairs(BASH_TIMES) do
            if bash.t < ends then return BASH_FRAMES[i], bash.angle end
        end
    end
end

function Guardian.setup(deps)
    damageEnemy, getDamage, armorOf = deps.damageEnemy, deps.getDamage, deps.armor
    CharSheet.pose("shield", sheetPose)
end

-- Clears anything still going when a round starts
function Guardian.reset()
    queued, wait, marks, bash = false, 0, {}, false
    player.bulwarkTimer, player.recovering, player.deferred = 0, {}, {}
    player.blockReady, player.blockSpent = false, false
end

-- Whether the hero carries the shield, which attacks with left click
function Guardian.equipped()
    return player.weapon == "shield"
end

--
-- Hitting
--

-- damageEnemy wants an index, which a kill elsewhere in the list can shift
local function hit(e, amount)
    for i, current in ipairs(enemies) do
        if current == e then
            damageEnemy(i, amount, "physical")
            return
        end
    end
end

-- Touching a cone from (x, y)
local function inCone(e, x, y, angle, arc, reach)
    local d = math.sqrt((e.x - x) ^ 2 + (e.y - y) ^ 2)
    if d >= reach + e.radius then return false end
    if d <= e.radius then return true end
    local diff = math.atan2(e.y - y, e.x - x) - angle
    diff = math.abs((diff + math.pi) % (2 * math.pi) - math.pi)
    return diff <= arc / 2 + math.asin(e.radius / d)
end

local function shoves(e)
    return e.kind ~= "tank" and e.kind ~= "boss" and e.kind ~= "worm"
end

-- Hits every enemy in a cone in front, chosen first since kills shorten the list.
-- `each` runs on each before it is hit. Returns how many were struck.
local function cone(angle, arc, reach, damage, each, color)
    local x, y = player.x, player.y
    World.cut(x + math.cos(angle) * reach * 0.5, y + math.sin(angle) * reach * 0.5, reach * 0.5)
    local struck = {}
    for _, e in ipairs(enemies) do
        if inCone(e, x, y, angle, arc, reach) and World.sameHeight(player, e) then table.insert(struck, e) end
    end
    for _, e in ipairs(struck) do
        if each then each(e) end
        hit(e, damage)
    end
    table.insert(marks, { x = x, y = y, angle = angle, reach = reach, arc = arc, timer = MARK_TIME,
                          color = color or { 0.75, 0.85, 1 } })
    return #struck
end

-- The basic attack's blow
local function strike(angle)
    local mods = Skills.mods(player, "basic")
    local x, y = player.x, player.y
    local struck = cone(angle, C.BASH_ARC, C.BASH_REACH * mods.area, getDamage(C.DAMAGE.shield_bash) * mods.damage,
        function(e) if shoves(e) then Knock.shove(e, x, y, C.BASH_KNOCKBACK) end end)
    if struck > 0 then Effects.hitShake(SHAKE) end
    Sfx.play("hit", 0.6)
    bash = { t = 0, angle = angle }
end

--
-- The basic attack and blocking
--

-- The left button went down during a fight
function Guardian.press()
    if Guardian.equipped() then queued = true end
end

-- Each step of the fight: `held` is whether left click is down, `angle` the aim, and
-- nothing bashes while `blocked` (rooted). Returns true when it bashes.
function Guardian.attack(held, angle, blocked)
    player.shieldAngle = angle
    local frozen = Levels.frozen(player.status)
    if not (queued or held) or blocked or frozen or wait > 0 then return false end
    queued = false
    wait = C.BASE_SHOOT_RATE / Stats.attackSpeed(player)
    strike(angle)
    return true
end

-- A hit was blocked (block chance, see hurtPlayer in main.lua): the multiplier on armor
-- it is taken with, 150%, or 200% with Bulwark of Steel
function Guardian.blocked()
    Sfx.play("hit", 1.8)                -- a clang
    player.blockReady = true            -- the next attack hits harder (see damageEnemy in main.lua)
    return Skills.find(player, "bulwark_of_steel") and C.BULWARK_OF_STEEL_ARMOR or C.BLOCK_ARMOR
end

-- Second Wind and Shrug It Off. `damage` is what a hit or damage over time comes to after
-- every reduction (armor, block, damage reduction), so nothing put off here is reduced
-- again. Second Wind heals 20% of it back over 5 seconds; Shrug It Off holds 20% of it
-- back, to be lost over 2 seconds (see Guardian.owed). Returns what is taken now.
function Guardian.absorb(damage)
    player.recovering, player.deferred = player.recovering or {}, player.deferred or {}
    if Skills.find(player, "second_wind") then
        local back = damage * C.SECOND_WIND_SHARE
        table.insert(player.recovering, { left = back, rate = back / C.SECOND_WIND_TIME })
    end
    if Skills.find(player, "shrug_it_off") then
        local later = damage * C.SHRUG_SHARE
        table.insert(player.deferred, { left = later, rate = later / C.SHRUG_TIME })
        damage = damage - later
    end
    return damage
end

-- Runs down a list of { left, rate }, returning how much came due this step
local function drain(list, dt)
    local due = 0
    for i = #list, 1, -1 do
        local d = math.min(list[i].left, list[i].rate * dt)
        list[i].left = list[i].left - d
        due = due + d
        if list[i].left <= 1e-6 then table.remove(list, i) end
    end
    return due
end

-- Each step of the fight: heals what Second Wind owes, and returns the damage Shrug It Off
-- held back that comes due now, already reduced, for main.lua to take straight off
function Guardian.owed(dt)
    if player.down or not player.recovering then return 0 end
    local heal = drain(player.recovering, dt)
    if heal > 0 and player.hp > 0 then Stats.heal(player, heal) end
    return drain(player.deferred or {}, dt)
end

-- A block readies the next attack
Buffs.add(function(p)
    if not p.blockReady then return nil end
    return { { name = "Riposte", icon = "shield", color = { 1, 0.85, 0.4 },
               text = "You blocked a hit: your next attack deals " .. C.BLOCK_EMPOWER .. "x damage." } }
end)

-- Whether hero `at` stands in any standing Guardian's Stalwart aura (their own included)
local function inStalwart(at)
    for n = 1, Heroes.count() do
        local g = Heroes.get(n)
        if g and not g.down and Skills.find(g, "stalwart")
            and (at.x - g.x) ^ 2 + (at.y - g.y) ^ 2 < C.STALWART_RADIUS ^ 2 then return true end
    end
    return false
end

-- Shared Burden: the number of a standing Guardian, other than `at`, whose Stalwart aura
-- covers hero `at` and takes part of their hits (see hurtPlayer in main.lua), or nil
function Guardian.burdenFor(at)
    for n = 1, Heroes.count() do
        local g = Heroes.get(n)
        if g and g ~= at and not g.down and Skills.find(g, "shared_burden")
            and (at.x - g.x) ^ 2 + (at.y - g.y) ^ 2 < C.STALWART_RADIUS ^ 2 then return n end
    end
end

-- Iron Will: 50% reduced effect of monster effects, and freezes half as long (see levels.lua)
function Levels.resist(p)
    return Skills.find(p, "iron_will") and 1 - C.IRON_WILL or 1
end

-- Retribution: an enemy's hit sends a blast out from the Guardian, 100 + 80% of armor to
-- every enemy near (called from hurtPlayer in main.lua)
function Guardian.onHurt()
    if player.down or not Skills.find(player, "retribution") or not armorOf then return end
    local d = C.DAMAGE.retribution
    local amount = d.base + d.armor * armorOf()
    local near = {}
    for _, e in ipairs(enemies) do
        local reach = C.RETRIBUTION_RADIUS + e.radius
        if (e.x - player.x) ^ 2 + (e.y - player.y) ^ 2 < reach * reach and World.sameHeight(player, e) then
            table.insert(near, e)
        end
    end
    for _, e in ipairs(near) do hit(e, amount) end
    table.insert(blasts, { x = player.x, y = player.y, radius = C.RETRIBUTION_RADIUS, timer = 0.3,
                           color = { 1, 0.75, 0.35 } })
end

-- Stalwart: more armor in the aura
function Guardian.armorBonus(p)
    return inStalwart(p or player) and C.STALWART_ARMOR or 0
end

-- Unbreakable: the multiplier on armor (25% less)
function Guardian.armorMore(p)
    return Skills.find(p or player, "unbreakable") and C.UNBREAKABLE_ARMOR or 1
end

--
-- Skills
--

-- Shield Slam: a wide blow toward the cursor that stuns
function Guardian.castSlam(aimX, aimY)
    local mods = Skills.mods(player, "shield_slam")
    local angle = math.atan2(aimY - player.y, aimX - player.x)
    local struck = cone(angle, C.SLAM_ARC, C.SLAM_REACH * mods.area, getDamage(C.DAMAGE.shield_slam) * mods.damage,
        function(e) e.stunTimer = math.max(e.stunTimer or 0, C.SLAM_STUN) end, { 1, 0.85, 0.4 })
    if struck > 0 then Effects.hitShake(SHAKE * 2) end
    Sfx.play("explosion", 1.5)
    return true
end

-- Bulwark: a while of taking less damage
function Guardian.castBulwark()
    player.bulwarkTimer = C.BULWARK_TIME
    table.insert(blasts, { x = player.x, y = player.y, radius = 50, timer = 0.4, color = { 0.75, 0.85, 1 } })
    Sfx.play("emp", 1.4)
    return true
end

--
-- Each step
--

function Guardian.update(dt)
    wait = math.max(0, wait - dt)
    if bash then
        bash.t = bash.t + dt
        if bash.t >= BASH_TIMES[#BASH_TIMES] then bash = false end
    end
    if (player.bulwarkTimer or 0) > 0 then player.bulwarkTimer = math.max(0, player.bulwarkTimer - dt) end
    for i = #marks, 1, -1 do
        marks[i].timer = marks[i].timer - dt
        if marks[i].timer <= 0 then table.remove(marks, i) end
    end
end

-- Unbreakable: block chance from armor (after its 25% less); Stalwart: more in the aura.
-- Block chance is only asked of the player (see stats.lua).
Stats.add("blockChance", "increased", function(p)
    return Skills.find(p, "unbreakable") and armorOf and C.UNBREAKABLE_BLOCK * armorOf() or 0
end)
Stats.add("blockChance", "increased", function(p)
    return inStalwart(p) and C.STALWART_BLOCK or 0
end)

-- Bulwark: less damage taken
Stats.add("damageTaken", "more", function(p)
    return (p.bulwarkTimer or 0) > 0 and -C.BULWARK_REDUCTION or 0
end)

--
-- Drawing
--

-- The shield, held out in front, for a Guardian drawn without the sheet: a kite shield
local function drawShield()
    local angle = player.shieldAngle or player.rotation or 0
    local out, s = 14, 1
    local x, y = player.x + math.cos(angle) * out, player.y + 4 + math.sin(angle) * out
    -- seen from above, it lies across the aim: its face turned the way the Guardian looks
    local px, py = -math.sin(angle), math.cos(angle)
    local fx, fy = math.cos(angle), math.sin(angle)
    local w, h = 11 * s, 4 * s
    if CharSheet.drewHero() then w = nil end       -- the sheet has the shield in the art
    if w then
        local points = {
            x + px * w, y + py * w,
            x + fx * h + px * w * 0.6, y + fy * h + py * w * 0.6,
            x + fx * h * 1.6, y + fy * h * 1.6,
            x + fx * h - px * w * 0.6, y + fy * h - py * w * 0.6,
            x - px * w, y - py * w,
            x - fx * h, y - fy * h,
        }
        love.graphics.setColor(0.35, 0.42, 0.6, 1)
        love.graphics.polygon("fill", points)
        love.graphics.setColor(0.9, 0.78, 0.35, 1)          -- a gold boss in the middle
        love.graphics.circle("fill", x + fx * h * 0.3, y + fy * h * 0.3, 2.5 * s)
        love.graphics.setColor(0, 0, 0, 0.85)
        love.graphics.setLineWidth(1.5)
        love.graphics.polygon("line", points)
        love.graphics.setLineWidth(1)
    end
    if (player.bulwarkTimer or 0) > 0 then             -- Bulwark: a pale ring round the Guardian
        love.graphics.setColor(0.75, 0.85, 1, 0.35 + 0.15 * math.sin(love.timer.getTime() * 6))
        love.graphics.setLineWidth(3)
        love.graphics.circle("line", player.x, player.y, 26)
        love.graphics.setLineWidth(1)
    end
end

local function drawMarks()
    for _, m in ipairs(marks) do
        local fade = m.timer / MARK_TIME
        love.graphics.setColor(m.color[1], m.color[2], m.color[3], 0.3 * fade)
        love.graphics.arc("fill", m.x, m.y, m.reach, m.angle - m.arc / 2, m.angle + m.arc / 2)
    end
end

-- Stalwart: a steel-blue ring round the Guardian
local function drawStalwart()
    if player.down or not Skills.find(player, "stalwart") then return end
    love.graphics.setColor(0.55, 0.7, 0.95, 0.06)
    love.graphics.circle("fill", player.x, player.y, C.STALWART_RADIUS)
    love.graphics.setColor(0.55, 0.7, 0.95, 0.4)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", player.x, player.y, C.STALWART_RADIUS)
    love.graphics.setLineWidth(1)
end

function Guardian.draw()
    drawStalwart()
    drawMarks()
    if Guardian.equipped() and not player.down then drawShield() end
    love.graphics.setColor(1, 1, 1, 1)
end

-- One hero's bash, waiting click and cones being shown (see heroes.lua)
function Guardian.export()
    return { queued, wait, marks, bash }
end

function Guardian.import(s)
    queued, wait, marks, bash = s[1], s[2], s[3], s[4] or false
end

function Guardian.fresh()
    return { false, 0, {}, false }
end

return Guardian
