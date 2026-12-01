-- The Priest: the scepter's holy beam, its active skills (Smite, Summon Angel, Cleanse,
-- Holy Blessing) and its aura masteries (Divinity, Transcendence, Sanctity, Repentance, Pious).
-- Uses the globals `player`, `enemies` and `blasts` from main.lua.
--
-- Every aura is a circle around the Priest. The Priest is the only ally that stands in
-- one (angels can't be hurt), so an aura's buffs simply apply to the player.

local C = require 'constants'
local Skills = require 'skills'
local Wave = require 'wave'
local World = require 'world'
local Levels = require 'levels'
local Golems = require 'golems'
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
local AURAS = { "divinity", "transcendence", "sanctity" }

local damageEnemy, getPower         -- from main.lua
local targets = {}                  -- what the scepter's beams are on right now
local beamTimer, beamFlash = 0, 0
local angels = {}                   -- { angle, timer, flash, target }; they stay for the whole run
local smites = {}                   -- { x, y, radius, damage, timer, fade }
local repentTimer = 0
local flight = 0                    -- seconds of fighting this run: where the angels are

function Priest.setup(deps)
    damageEnemy, getPower = deps.damageEnemy, deps.getPower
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

-- Seconds between beam hits: one second, sped up by attack speed
local function beamInterval()
    return C.BEAM_INTERVAL / (player.attackSpeed + Golems.attackSpeedBonus())
end

--
-- Auras
--

local function has(id)
    return Skills.find(player, id) ~= nil
end

-- Pious makes every aura's effect stronger
local function strength()
    return has("pious") and 1 + C.PIOUS_STRENGTH or 1
end

local function inAura(e)
    local reach = C.AURA_RADIUS + (e.radius or 0)
    return (e.x - player.x)^2 + (e.y - player.y)^2 < reach * reach
end

-- Divinity and Holy Blessing: the share of damage the Priest ignores right now
function Priest.damageReduction()
    local r = 0
    if (player.blessingTimer or 0) > 0 then
        r = r + C.BLESSING_REDUCTION * player.blessingTimer / C.BLESSING_TIME
    end
    if has("divinity") then r = r + C.DIVINITY_REDUCTION * strength() end
    return r
end

-- Transcendence: physical and magic power added
function Priest.powerBonus()
    return has("transcendence") and C.TRANSCENDENCE_POWER * strength() or 0
end

-- Sanctity: health a second
function Priest.regen()
    return has("sanctity") and getPower("magic") * C.SANCTITY_REGEN_PCT * strength() or 0
end

-- Sanctity: share of move speed added
function Priest.moveSpeedBonus()
    return has("sanctity") and C.SANCTITY_SPEED * strength() or 0
end

-- Repentance in Divinity: how much harder this enemy is hit
function Priest.damageTakenMult(e)
    if not (has("repentance") and has("divinity") and inAura(e)) then return 1 end
    return 1 + C.REPENTANCE_TAKEN * strength()
end

-- Repentance in Transcendence: how much of its damage this enemy deals. `e` is the
-- monster behind a hit, or nil when none is known.
function Priest.enemyDamageMult(e)
    if not (e and e.x and has("repentance") and has("transcendence") and inAura(e)) then return 1 end
    return math.max(0, 1 - C.REPENTANCE_DEALT * strength())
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
        local damage = getPower("magic") * C.REPENTANCE_BURN_PCT * strength() * REPENTANCE_TICK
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
        damage = getPower("magic") * C.SMITE_PCT * mods.damage,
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

function Priest.castCleanse()
    local mods = Skills.mods(player, "cleanse")
    player.status = Levels.newStatus()      -- every status effect gone
    local heal = getPower("magic") * C.CLEANSE_HEAL_PCT * mods.damage
    player.hp = math.min(player.maxHp, player.hp + heal)
    table.insert(blasts, { x = player.x, y = player.y, radius = C.CLEANSE_RADIUS * mods.area,
                           timer = 0.35, color = { 0.7, 1, 0.75 } })
    Sfx.play("emp", 2)
end

function Priest.castBlessing()
    player.blessingTimer = C.BLESSING_TIME
    table.insert(blasts, { x = player.x, y = player.y, radius = 60, timer = 0.3, color = GOLD })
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
            hit(a.target, getPower("magic") * C.ANGEL_PCT * mods.damage)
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

-- Called every frame of a fight
function Priest.update(dt)
    flight = flight + dt
    if (player.blessingTimer or 0) > 0 then player.blessingTimer = math.max(0, player.blessingTimer - dt) end
    updateSmites(dt)
    updateAngels(dt)
    updateRepentance(dt)

    -- the scepter: a beam to the closest enemy, and one more for each extra projectile
    beamFlash = math.max(0, beamFlash - dt)
    if player.weapon ~= "scepter" or Levels.frozen(player.status) or player.hp <= 0 then
        targets = {}
        return
    end
    local mods = Skills.mods(player, "basic")
    targets = closest(player.x, player.y, C.SCEPTER_RANGE, 1 + mods.projectiles)
    local interval = beamInterval()
    beamTimer = math.min(interval, beamTimer + dt)
    if beamFlash <= 0 then player.scorch = nil end
    if #targets == 0 and beamTimer >= interval then
        local x, y = World.burn(player.x, player.y, player.rotation, C.SCEPTER_RANGE)
        if x then
            beamTimer, beamFlash = 0, BEAM_FLASH_TIME
            player.scorch = { x = x, y = y }
            Anim.attack(player)
            Sfx.play("laser", 2.2)
        end
    end
    if #targets > 0 and beamTimer >= interval then
        beamTimer = 0
        beamFlash = BEAM_FLASH_TIME
        local damage = getPower("magic") * C.SCEPTER_PCT * mods.damage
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
    if not isPriest() then return end
    local t = love.timer.getTime()
    local shown = 0
    for _, id in ipairs(AURAS) do
        if has(id) then
            local c = AURA_COLORS[id]
            local r = C.AURA_RADIUS - shown * 6     -- side by side rings when there are several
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
    -- Holy Blessing: a golden glow that fades with it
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

return Priest
