-- The Guardian: a melee hero with a shield. The framework of the class: its basic attack,
-- its blocking, two active skills (Shield Slam, Bulwark) and two masteries (Unbreakable,
-- Stalwart). Uses the globals `player`, `enemies` and `blasts` from main.lua.
--
-- Left click bashes with the shield: a short cone in front that knocks enemies back.
-- Holding it raises the shield after a moment: hits from in front of it are cut down
-- (see Guardian.blockMult, called from hurtPlayer in main.lua) and the Guardian moves
-- slower. On the player: shieldUp while raised, shieldAngle the way it faces, shieldHold
-- the seconds left click has been held, bulwarkTimer while Bulwark lasts.

local C = require 'constants'
local Knock = require 'knock'
local Effects = require 'effects'
local World = require 'world'
local Skills = require 'skills'
local Stats = require 'stats'
local Levels = require 'levels'
local Sfx = require 'sfx'
local CharSheet = require 'charsheet'

local Guardian = {}

local MARK_TIME = 0.2           -- how long a bash's cone is shown
-- The bash on the sheet (tools/guardian_sheet.py): seconds from the start until each of
-- its frames ends: pulled back, driven out, recovering
local BASH_TIMES = { 0.06, 0.16, 0.28 }
local BASH_FRAMES = { "bash_a", "bash_b", "bash_c" }
local SHAKE = 4                 -- the screen, when a bash connects

local damageEnemy, getDamage    -- from main.lua
local queued = false            -- a click still waiting to bash
local wait = 0                  -- seconds until the next bash
local marks = {}                -- bash cones being shown: { x, y, angle, reach, arc, timer, color }
local bash = false              -- the bash being shown on the sheet: { t, angle }, or false

-- Which frame of the sheet to show, and the way to face: the bash while it plays, the
-- block while the shield is up, or nothing to stand or walk
local function sheetPose()
    if player.hp <= 0 then return end
    if bash then
        for i, ends in ipairs(BASH_TIMES) do
            if bash.t < ends then return BASH_FRAMES[i], bash.angle end
        end
    end
    if player.shieldUp then return "block", player.shieldAngle end
end

function Guardian.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
    CharSheet.pose("shield", sheetPose)
end

-- Clears anything still going when a round starts
function Guardian.reset()
    queued, wait, marks, bash = false, 0, {}, false
    player.shieldUp, player.shieldHold, player.bulwarkTimer = false, nil, 0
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
-- The basic attack and the block
--

-- The left button went down during a fight
function Guardian.press()
    if Guardian.equipped() then queued = true end
end

-- Each step of the fight: `held` is whether left click is down, `angle` the aim, and
-- nothing bashes or blocks while `blocked` (rooted). Returns true when it bashes.
function Guardian.attack(held, angle, blocked)
    player.shieldAngle = angle
    local frozen = Levels.frozen(player.status)
    player.shieldHold = held and (player.shieldHold or 0) or nil
    player.shieldUp = held and not blocked and not frozen and player.shieldHold >= C.SHIELD_RAISE_AFTER
    if not queued or blocked or frozen or wait > 0 or player.shieldUp then return false end
    queued = false
    wait = C.BASE_SHOOT_RATE / Stats.attackSpeed(player)
    strike(angle)
    return true
end

-- The share of a hit that gets through, from whatever struck (a monster or a shot, with
-- an x and y, and a shot's dx and dy): less if it came from in front of a raised shield
function Guardian.blockMult(source)
    if not (Guardian.equipped() and player.shieldUp and source and source.x) then return 1 end
    -- which way the threat lies: back along a shot's flight, else toward whoever struck
    local tx, ty = source.x - player.x, source.y - player.y
    if source.dx then tx, ty = -source.dx, -source.dy end
    local diff = math.atan2(ty, tx) - (player.shieldAngle or 0)
    diff = math.abs((diff + math.pi) % (2 * math.pi) - math.pi)
    if diff > C.SHIELD_ARC / 2 then return 1 end
    Sfx.play("hit", 1.8)                -- a clang
    if Skills.find(player, "unbreakable") then return 0 end
    return 1 - C.SHIELD_BLOCK
end

-- Stalwart: more armor while the shield is up
function Guardian.armorBonus()
    if Guardian.equipped() and player.shieldUp and Skills.find(player, "stalwart") then return C.STALWART_ARMOR end
    return 0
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
    if player.shieldHold then player.shieldHold = player.shieldHold + dt end
    if (player.bulwarkTimer or 0) > 0 then player.bulwarkTimer = math.max(0, player.bulwarkTimer - dt) end
    for i = #marks, 1, -1 do
        marks[i].timer = marks[i].timer - dt
        if marks[i].timer <= 0 then table.remove(marks, i) end
    end
end

-- Slower with the shield raised (see stats.lua)
Stats.add("moveSpeed", "more", function(p)
    return p.weapon == "shield" and p.shieldUp and C.SHIELD_MOVE_MULT - 1 or 0
end)

-- Bulwark: less damage taken
Stats.add("damageTaken", "more", function(p)
    return (p.bulwarkTimer or 0) > 0 and -C.BULWARK_REDUCTION or 0
end)

--
-- Drawing
--

-- The shield, held out in front, for a Guardian drawn without the sheet: a kite shield,
-- bigger and further out while raised
local function drawShield()
    local angle = player.shieldAngle or player.rotation or 0
    local up = player.shieldUp
    local out = up and 20 or 14
    local s = up and 1.25 or 1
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
        love.graphics.setColor(up and { 0.85, 0.92, 1 } or { 0, 0, 0, 0.85 })
        love.graphics.setLineWidth(up and 2.5 or 1.5)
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

function Guardian.draw()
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
