-- The Priest: the scepter's holy beam, its active skills (Smite, Summon Angel, Cleanse,
-- Holy Blessing) and its aura masteries (Divinity, Transcendence, Sanctity, Repentance, Pious).
-- Uses the globals `player`, `enemies` and `blasts` from main.lua.
--
-- Every aura is a circle around the Priest (25% wider with Pious). Its buffs go to every
-- hero inside it, the Priest too, and to their golems (angels can't be hurt).

local C = require 'constants'
local Skills = require 'skills'
local Stats = require 'stats'
local Wave = require 'wave'
local World = require 'world'
local Levels = require 'levels'
local Golems = require 'golems'
local Heroes = require 'heroes'
local Buffs = require 'buffs'
local Anim = require 'anim'
local Sfx = require 'sfx'

local Priest = {}

local BEAM_FLASH_TIME = 0.18        -- the beam brightens for this long on each hit
local SMITE_FADE_TIME = 0.3         -- the column of light lingers after the blast
local REPENTANCE_TICK = 0.5         -- seconds between Sanctity's burns on enemies
local GOLD = { 1, 0.85, 0.35 }
local AURA_COLORS = {
    divinity = { 1, 0.82, 0.3 },
    transcendence = { 0.8, 0.6, 1 },
    sanctity = { 0.5, 1, 0.6 },
}
-- ...and in Demon Form
local DEMON_COLORS = {
    divinity = { 0.9, 0.25, 0.15 },
    transcendence = { 0.6, 0.1, 0.35 },
    sanctity = { 1, 0.45, 0.1 },
}
local AURAS = { "divinity", "transcendence", "sanctity" }

local damageEnemy, getDamage        -- from main.lua
local targets = {}                  -- what the scepter's beams are on right now
local beamTimer, beamFlash = 0, 0
local angels = {}                   -- { angle, timer, flash, target }; they stay for the whole run
local smites = {}                   -- { x, y, radius, damage, timer, fade }
local repentTimer = 0
local flight = 0                    -- seconds of fighting this run: where the angels are

function Priest.setup(deps)
    damageEnemy, getDamage = deps.damageEnemy, deps.getDamage
end

local function isPriest()
    return player.class.id == "priest"
end

-- Smites and Holy Blessing end with the round; the angels stay
function Priest.startRound()
    targets, smites = {}, {}
    beamTimer, beamFlash, repentTimer = 0, 0, 0
    player.blessingTimer = 0
end

-- A new run: the angels go too
function Priest.reset()
    Priest.startRound()
    angels = {}
    flight = 0
end

local function distance(x1, y1, x2, y2)
    return math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
end

-- Up to `count` enemies whose edge is within `range` of (x, y), closest first
local function closest(x, y, range, count)
    local found = {}
    for _, e in ipairs(enemies) do
        local d = distance(x, y, e.x, e.y) - e.radius
        if d <= range and World.sight(x, y, e.x, e.y) then table.insert(found, { e = e, d = d }) end
    end
    table.sort(found, function(a, b) return a.d < b.d end)
    local list = {}
    for i = 1, math.min(count, #found) do list[i] = found[i].e end
    return list
end

-- What the cursor at (mx, my) is on, if the scepter can reach it: the enemy under it (the
-- one nearest the cursor), or else true for a thorn thicket
local CURSOR_SLACK = 6              -- pixels round an enemy that still count as on it
local function underCursor(mx, my)
    if not mx then return nil, false end
    local best, bestD = nil, math.huge
    for _, e in ipairs(enemies) do
        local d = distance(mx, my, e.x, e.y)
        if d <= e.radius + CURSOR_SLACK and d < bestD
            and distance(player.x, player.y, e.x, e.y) - e.radius <= C.SCEPTER_RANGE
            and World.sight(player.x, player.y, e.x, e.y) then
            best, bestD = e, d
        end
    end
    if best then return best, false end
    return nil, World.thornAt(mx, my) and distance(player.x, player.y, mx, my) <= C.SCEPTER_RANGE
end

-- damageEnemy wants an index, which a kill elsewhere in the list can shift
local function hit(e, amount, fromX, fromY)
    for i, current in ipairs(enemies) do
        if current == e then
            damageEnemy(i, amount, "magic", false, fromX, fromY)
            return
        end
    end
end

-- Hits every enemy in a circle, choosing them first since kills shorten the list
local function hitArea(x, y, radius, amount)
    World.cut(x, y, radius)
    local inside = {}
    for _, e in ipairs(enemies) do
        if distance(x, y, e.x, e.y) < radius + e.radius then table.insert(inside, e) end
    end
    for _, e in ipairs(inside) do hit(e, amount, x, y) end
end

-- Seconds between beam hits (scepter and angels), sped up by attack speed
local function beamInterval()
    return C.BEAM_INTERVAL / Stats.attackSpeed(player)
end

--
-- Auras
--

local function has(id)
    return Skills.find(player, id) ~= nil
end

-- Demon Form: a Priest hero whose auras are stronger but bless only themselves
function Priest.demon(p)
    return Skills.find(p or player, "demon_form") ~= nil
end

-- Pious makes every aura's effect stronger, and its circle wider; Demon Form adds to it.
-- `p` is a Priest hero.
local function strengthOf(p)
    return 1 + (Skills.find(p, "pious") and C.PIOUS_STRENGTH or 0)
        + (Skills.find(p, "demon_form") and C.DEMON_FORM_STRENGTH or 0)
end

local function strength()
    return strengthOf(player)
end

function Priest.auraRadius(p)
    return C.AURA_RADIUS * (Skills.find(p or player, "pious") and 1 + C.PIOUS_RADIUS or 1)
end

-- True if something of radius `r` at (x, y) is inside the auras of Priest hero `p`
local function insideOf(p, x, y, r)
    local reach = Priest.auraRadius(p) + (r or 0)
    return (x - p.x)^2 + (y - p.y)^2 < reach * reach
end

local function inAura(e)
    return insideOf(player, e.x, e.y, e.radius)
end

-- The strongest aura `id` that reaches `at` (a hero or golem): its strength (0 if none),
-- and the Priest hero it comes from. Every hero's auras count, for every hero and golem
-- inside them, except that a Priest in Demon Form blesses only themselves; two of the same
-- aura don't add up.
function Priest.auraAt(id, at)
    local best, from = 0, nil
    for n = 1, Heroes.count() do
        local p = Heroes.get(n)
        if p and not p.down and Skills.find(p, id) and insideOf(p, at.x, at.y, at.radius)
            and (at == p or not Priest.demon(p)) then
            local s = strengthOf(p)
            if s > best then best, from = s, p end
        end
    end
    return best, from
end

-- Divinity and Holy Blessing: the share of damage the player ignores right now (registered
-- with Stats at the end of this file). `at` is a golem, or the player when nil.
function Priest.divinityReduction(at)
    at = at or player
    return C.DIVINITY_REDUCTION * Priest.auraAt("divinity", at)
end

local function damageReduction()
    local r = Priest.divinityReduction()
    if (player.blessingTimer or 0) > 0 then
        r = r + C.BLESSING_REDUCTION * player.blessingTimer / C.BLESSING_TIME
    end
    return r
end

-- Transcendence: physical and magic power added to the player, or to golem `at`
function Priest.powerBonus(at)
    at = at or player
    return C.TRANSCENDENCE_POWER * Priest.auraAt("transcendence", at)
end

-- Sanctity: health a second, for the player or golem `at`. It follows the Priest's magic
-- power, worked out on the Priest's own turn (see Priest.update).
function Priest.regen(at)
    at = at or player
    local s, from = Priest.auraAt("sanctity", at)
    return s > 0 and from.sanctityRegen or 0
end

-- Sanctity: more move speed, for the player or golem `at`
function Priest.moreMoveSpeed(at)
    at = at or player
    return C.SANCTITY_SPEED * Priest.auraAt("sanctity", at)
end
local moreMoveSpeed = Priest.moreMoveSpeed

-- Repentance: how strong the strongest Repentance this enemy stands in is (0 if none),
-- counting only Priests who have aura `id`: each aura turns on enemies its own way
local function repenting(e, id)
    if not (e and e.x) then return 0 end
    local best = 0
    for n = 1, Heroes.count() do
        local p = Heroes.get(n)
        if p and not p.down and Skills.find(p, "repentance") and Skills.find(p, id)
            and insideOf(p, e.x, e.y, e.radius) then
            best = math.max(best, strengthOf(p))
        end
    end
    return best
end

-- Repentance in Divinity: the increased damage this enemy takes
function Priest.increasedDamageTaken(e)
    return C.REPENTANCE_TAKEN * repenting(e, "divinity")
end

-- Repentance in Transcendence: the increase to the damage this enemy deals (negative: it
-- is reduced). `e` is the monster behind a hit, or nil when none is known.
function Priest.increasedEnemyDamage(e)
    return -C.REPENTANCE_DEALT * repenting(e, "transcendence")
end

-- The lines the pause screen shows for the auras (and Holy Blessing) up right now
function Priest.describeAuras()
    local lines = {}
    local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end
    local function num(x) return (string.format("%.1f", x):gsub("%.0$", "")) end
    -- whichever auras reach this hero, their own or a partner's
    if Priest.divinityReduction() > 0 then
        table.insert(lines, "Divinity: " .. pct(Priest.divinityReduction()) .. " damage reduction")
    end
    if Priest.powerBonus() > 0 then
        table.insert(lines, "Transcendence: +" .. num(Priest.powerBonus()) .. " physical and magic power")
    end
    if moreMoveSpeed() > 0 then
        table.insert(lines, "Sanctity: +" .. num(Priest.regen()) .. " HP/s, " .. pct(moreMoveSpeed()) .. " more move speed")
    end
    if has("repentance") and has("divinity") then
        table.insert(lines, "Repentance: enemies in Divinity take " .. pct(C.REPENTANCE_TAKEN * strength()) .. " increased damage")
    end
    if has("repentance") and has("transcendence") then
        table.insert(lines, "Repentance: enemies in Transcendence deal " .. pct(C.REPENTANCE_DEALT * strength()) .. " reduced damage")
    end
    if has("repentance") and has("sanctity") then
        table.insert(lines, "Repentance: enemies in Sanctity burn and have " .. pct(C.REPENTANCE_SLOW * strength())
            .. " reduced move speed")
    end
    if (player.blessingTimer or 0) > 0 then
        table.insert(lines, "Holy Blessing: " .. pct(C.BLESSING_REDUCTION * player.blessingTimer / C.BLESSING_TIME)
            .. " damage reduction")
    end
    return lines
end

-- Repentance in Sanctity: enemies inside burn and slow down
local function updateRepentance(dt)
    if not (has("repentance") and has("sanctity")) then return end
    local slowMult = math.max(0, 1 - C.REPENTANCE_SLOW * strength())
    for _, e in ipairs(enemies) do
        if inAura(e) then
            -- the same way as the Ranger's ice: a stronger slow already running is kept
            if e.slowTimer <= 0.1 then e.slowMult = slowMult end
            e.slowTimer = math.max(e.slowTimer, 0.1)
        end
    end
    repentTimer = repentTimer + dt
    if repentTimer >= REPENTANCE_TICK then
        repentTimer = repentTimer - REPENTANCE_TICK
        local damage = getDamage(C.DAMAGE.repentance) * Skills.damageMult(player, "repentance") * strength() * REPENTANCE_TICK
        local inside = {}
        for _, e in ipairs(enemies) do
            if inAura(e) then table.insert(inside, e) end
        end
        for _, e in ipairs(inside) do hit(e, damage) end
    end
end

--
-- Active skills
--

function Priest.castSmite(aimX, aimY)
    local mods = Skills.mods(player, "smite")
    table.insert(smites, {
        x = aimX, y = aimY, radius = C.SMITE_RADIUS * mods.area,
        damage = getDamage(C.DAMAGE.smite) * mods.damage,
        timer = C.SMITE_DELAY, fade = 0,
    })
    Sfx.play("laser", 1.4)
end

function Priest.castAngels()
    local count = C.ANGEL_COUNT + Skills.mods(player, "summon_angel").projectiles
    angels = {}
    for i = 1, count do
        angels[i] = { angle = math.pi + (i - 1) / count * 2 * math.pi, timer = 0, flash = 0 }
    end
    Sfx.play("emp", 1.6)
end

-- Every standing hero within `radius` of the Priest, the Priest included
local function heroesNear(radius)
    local near = {}
    for n = 1, Heroes.count() do
        local p = Heroes.get(n)
        if p and not p.down and p.hp > 0 then
            local reach = radius + (p.radius or 0)
            if (p.x - player.x)^2 + (p.y - player.y)^2 < reach * reach then table.insert(near, p) end
        end
    end
    return near
end

-- Every hero around the Priest loses their status effects and heals, by the Priest's magic power
function Priest.castCleanse()
    local mods = Skills.mods(player, "cleanse")
    local radius = C.CLEANSE_RADIUS * mods.area
    local heal = getDamage(C.DAMAGE.cleanse) * mods.damage
    for _, p in ipairs(heroesNear(radius)) do
        p.status = Levels.newStatus()       -- every status effect gone
        Stats.heal(p, heal)
    end
    table.insert(blasts, { x = player.x, y = player.y, radius = radius, timer = 0.35, color = { 0.7, 1, 0.75 } })
    Sfx.play("emp", 2)
end

-- Every hero around the Priest is blessed
function Priest.castBlessing()
    for _, p in ipairs(heroesNear(C.BLESSING_RADIUS)) do p.blessingTimer = C.BLESSING_TIME end
    table.insert(blasts, { x = player.x, y = player.y, radius = C.BLESSING_RADIUS, timer = 0.3, color = GOLD })
    Sfx.play("emp", 1.8)
end

--
-- Updating
--

-- Where an angel hovers right now. It decides what they can reach, so it follows the
-- fight's own time and replays the same.
local function angelSpot(a)
    local t = flight
    local turn = a.angle + t * 0.35
    local reach = C.ANGEL_ORBIT + C.ANGEL_DRIFT * math.sin(t * 0.6 + a.angle * 2.3)
    return player.x + math.cos(turn) * reach,
           player.y - 14 + math.sin(turn) * reach * 0.7 + math.sin(t * 1.7 + a.angle) * 10
end

local function updateAngels(dt)
    local mods = Skills.mods(player, "summon_angel")
    local interval = beamInterval()
    for _, a in ipairs(angels) do
        local x, y = angelSpot(a)
        a.target = closest(x, y, C.ANGEL_RANGE, 1)[1]
        a.flash = math.max(0, a.flash - dt)
        a.timer = math.min(interval, a.timer + dt)     -- fires at once when something comes near
        if a.target and a.timer >= interval then
            a.timer = 0
            a.flash = BEAM_FLASH_TIME
            hit(a.target, getDamage(C.DAMAGE.summon_angel) * mods.damage)
        end
    end
end

local function updateSmites(dt)
    for i = #smites, 1, -1 do
        local s = smites[i]
        if s.timer > 0 then
            s.timer = s.timer - dt
            if s.timer <= 0 then
                hitArea(s.x, s.y, s.radius, s.damage)
                table.insert(blasts, { x = s.x, y = s.y, radius = s.radius, timer = 0.3, color = GOLD })
                Sfx.play("explosion", 1.3)
            end
        else
            s.fade = s.fade + dt
            if s.fade >= SMITE_FADE_TIME then table.remove(smites, i) end
        end
    end
end

-- Called every frame of a fight, with where the cursor is
function Priest.update(dt, mouseX, mouseY)
    flight = flight + dt
    -- Sanctity's healing follows this Priest's magic power: noted here for everyone in it
    player.sanctityRegen = has("sanctity") and getDamage(C.DAMAGE.sanctity) * strength() or 0
    if (player.blessingTimer or 0) > 0 then player.blessingTimer = math.max(0, player.blessingTimer - dt) end
    updateSmites(dt)
    updateAngels(dt)
    updateRepentance(dt)

    -- the scepter: a beam to the enemy or thorn thicket under the cursor, else the closest
    -- enemy, and one more to the closest others for each extra projectile
    beamFlash = math.max(0, beamFlash - dt)
    if player.weapon ~= "scepter" or Levels.frozen(player.status) or player.hp <= 0 then
        targets = {}
        return
    end
    local mods = Skills.mods(player, "basic")
    local count = 1 + mods.projectiles
    local aimed, thorn = underCursor(mouseX, mouseY)
    if aimed then
        targets = { aimed }
        for _, e in ipairs(closest(player.x, player.y, C.SCEPTER_RANGE, count)) do
            if e ~= aimed and #targets < count then table.insert(targets, e) end
        end
    else
        -- a thorn thicket under the cursor takes the first beam
        targets = closest(player.x, player.y, C.SCEPTER_RANGE, thorn and count - 1 or count)
    end
    local interval = beamInterval()
    beamTimer = math.min(interval, beamTimer + dt)
    local ready = beamTimer >= interval
    if beamFlash <= 0 then player.scorch = nil end
    if ready and (thorn or #targets == 0) then
        local angle = thorn and math.atan2(mouseY - player.y, mouseX - player.x) or player.rotation
        local x, y = World.burn(player.x, player.y, angle, C.SCEPTER_RANGE)
        if x then
            beamTimer, beamFlash = 0, BEAM_FLASH_TIME
            player.scorch = { x = x, y = y }
            Anim.attack(player)
            Sfx.play("laser", 2.2)
        end
    end
    if #targets > 0 and ready then
        beamTimer = 0
        beamFlash = BEAM_FLASH_TIME
        local damage = getDamage(C.DAMAGE.scepter) * mods.damage
        for _, e in ipairs(targets) do hit(e, damage) end
        Anim.attack(player)
        Sfx.play("laser", 2.2)
    end
end

--
-- Drawing
--

-- The auras, drawn under the player
function Priest.drawAuras()
    local t = love.timer.getTime()
    local shown = 0
    for _, id in ipairs(AURAS) do
        if isPriest() and has(id) then
            local c = Priest.demon() and DEMON_COLORS[id] or AURA_COLORS[id]
            local r = Priest.auraRadius() - shown * 6     -- side by side rings when there are several
            love.graphics.setColor(c[1], c[2], c[3], 0.06)
            love.graphics.circle("fill", player.x, player.y, r)
            love.graphics.setColor(c[1], c[2], c[3], 0.45)
            love.graphics.setLineWidth(2)
            -- a slowly turning dashed ring
            local dashes = 24
            for i = 0, dashes - 1 do
                local a = (i / dashes) * 2 * math.pi + t * (0.3 + shown * 0.15) * (shown % 2 == 0 and 1 or -1)
                love.graphics.arc("line", "open", player.x, player.y, r, a, a + math.pi / dashes)
            end
            love.graphics.setLineWidth(1)
            shown = shown + 1
        end
    end
    -- Holy Blessing: a golden glow that fades with it, on whoever was blessed
    if (player.blessingTimer or 0) > 0 then
        local k = player.blessingTimer / C.BLESSING_TIME
        love.graphics.setColor(GOLD[1], GOLD[2], GOLD[3], 0.35 * k)
        love.graphics.circle("fill", player.x, player.y, 26)
        love.graphics.setColor(GOLD[1], GOLD[2], GOLD[3], 0.9 * k)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", player.x, player.y, 26 + 4 * math.sin(t * 10))
        love.graphics.setLineWidth(1)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- A wave of holy light from (x1, y1) to (x2, y2); `flash` brightens it as it hits
local function beam(x1, y1, x2, y2, width, flash)
    Wave.draw(x1, y1, x2, y2, Wave.COLORS.holy, { swell = width * 2.5, size = width, flare = flash })
    love.graphics.setBlendMode("add")
    love.graphics.setColor(1, 0.9, 0.5, 0.5 + 0.5 * flash)
    love.graphics.circle("fill", x2, y2, width * (1.5 + 2 * flash))
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(1, 1, 1, 1)
end

-- The tip of the scepter, on the side the Priest faces (the staff in the sprite's
-- top right: column 25, row 12 of its 32x32 frame, drawn 1.5 times as large)
local function scepterTip()
    local _, face = Anim.pose(player)
    return player.x + face * (25 - 16) * 1.5, player.y + (12 - 16) * 1.5
end

local function drawAngel(x, y, flash)
    local t = love.timer.getTime()
    local flap = math.sin(t * 9) * 0.25
    love.graphics.setBlendMode("add")
    love.graphics.setColor(1, 0.9, 0.55, 0.25 + 0.3 * flash)
    love.graphics.circle("fill", x, y, 16)
    love.graphics.setBlendMode("alpha")
    -- wings
    love.graphics.setColor(1, 1, 1, 0.9)
    love.graphics.ellipse("fill", x - 9, y - 2, 9, 4.5, 24)
    love.graphics.ellipse("fill", x + 9, y - 2, 9, 4.5, 24)
    love.graphics.push()
    love.graphics.translate(x, y - 2)
    love.graphics.rotate(-flap)
    love.graphics.ellipse("fill", -10, -3, 8, 4, 24)
    love.graphics.rotate(2 * flap)
    love.graphics.ellipse("fill", 10, -3, 8, 4, 24)
    love.graphics.pop()
    -- robe and head
    love.graphics.setColor(0.98, 0.96, 0.9, 1)
    love.graphics.polygon("fill", x, y - 4, x + 6, y + 10, x - 6, y + 10)
    love.graphics.setColor(1, 0.88, 0.75, 1)
    love.graphics.circle("fill", x, y - 7, 3.5)
    -- halo
    love.graphics.setColor(GOLD[1], GOLD[2], GOLD[3], 1)
    love.graphics.setLineWidth(1.5)
    love.graphics.ellipse("line", x, y - 13, 5, 1.8)
    love.graphics.setLineWidth(1)
end

-- Beams, angels and Smite, drawn over the player
function Priest.draw()
    if player.weapon == "scepter" and #targets > 0 then
        local x, y = scepterTip()
        for _, e in ipairs(targets) do beam(x, y, e.x, e.y, 3, beamFlash / BEAM_FLASH_TIME) end
    end
    if player.weapon == "scepter" and player.scorch and beamFlash > 0 then
        local x, y = scepterTip()
        beam(x, y, player.scorch.x, player.scorch.y, 3, beamFlash / BEAM_FLASH_TIME)
    end

    for _, a in ipairs(angels) do
        local x, y = angelSpot(a)
        if a.target then beam(x, y - 2, a.target.x, a.target.y, 2, a.flash / BEAM_FLASH_TIME) end
        drawAngel(x, y, a.flash / BEAM_FLASH_TIME)
    end

    for _, s in ipairs(smites) do
        local alpha, width
        if s.timer > 0 then
            -- a marker on the ground and a thin column gathering above it
            local k = 1 - s.timer / C.SMITE_DELAY
            love.graphics.setColor(GOLD[1], GOLD[2], GOLD[3], 0.5 + 0.4 * k)
            love.graphics.setLineWidth(2)
            love.graphics.circle("line", s.x, s.y, s.radius * (1.3 - 0.3 * k))
            love.graphics.setLineWidth(1)
            alpha, width = 0.3 + 0.5 * k, 4 + 10 * k
        else
            local k = 1 - s.fade / SMITE_FADE_TIME
            alpha, width = 0.9 * k, s.radius * 0.6 * k
        end
        love.graphics.setBlendMode("add")
        love.graphics.setColor(1, 0.85, 0.4, alpha * 0.5)
        love.graphics.rectangle("fill", s.x - width, 0, width * 2, s.y)
        love.graphics.setColor(1, 0.97, 0.8, alpha)
        love.graphics.rectangle("fill", s.x - width * 0.35, 0, width * 0.7, s.y)
        love.graphics.setBlendMode("alpha")
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- One hero's beams, angels and Smites (see heroes.lua)
function Priest.export()
    return { targets, beamTimer, beamFlash, angels, smites, repentTimer, flight }
end

function Priest.import(s)
    targets, beamTimer, beamFlash, angels, smites, repentTimer, flight = s[1], s[2], s[3], s[4], s[5], s[6], s[7]
end

function Priest.fresh()
    return { {}, 0, 0, {}, {}, 0, 0 }
end

Stats.add("damageReduction", "increased", function() return damageReduction() end)

-- The auras reaching you, and Holy Blessing, on the status bar
Buffs.add(function(p)
    local list = {}
    local function pct(x) return math.floor(x * 100 + 0.5) .. "%" end
    local function num(x) return (string.format("%.1f", x):gsub("%.0$", "")) end
    if Priest.divinityReduction() > 0 then
        table.insert(list, { name = "Divinity", icon = "shield", color = AURA_COLORS.divinity,
                             text = pct(Priest.divinityReduction()) .. " damage reduction, from a Priest's aura." })
    end
    if Priest.powerBonus() > 0 then
        table.insert(list, { name = "Transcendence", icon = "both", color = AURA_COLORS.transcendence,
                             text = "+" .. num(Priest.powerBonus()) .. " physical and magic power, from a Priest's aura." })
    end
    if moreMoveSpeed() > 0 then
        table.insert(list, { name = "Sanctity", icon = "regen", color = AURA_COLORS.sanctity,
                             text = "+" .. num(Priest.regen()) .. " HP regen a second and " .. pct(moreMoveSpeed())
                                 .. " more move speed, from a Priest's aura." })
    end
    if (p.blessingTimer or 0) > 0 then
        table.insert(list, { name = "Holy Blessing", icon = "aegis", color = GOLD, time = p.blessingTimer,
                             text = pct(C.BLESSING_REDUCTION * p.blessingTimer / C.BLESSING_TIME)
                                 .. " damage reduction, fading away." })
    end
    return list
end)

-- The same auras on golems standing in them
Golems.aura = { reduction = Priest.divinityReduction, power = Priest.powerBonus,
                regen = Priest.regen, moreSpeed = Priest.moreMoveSpeed }
Stats.add("moveSpeed", "more", function() return moreMoveSpeed() end)

return Priest
