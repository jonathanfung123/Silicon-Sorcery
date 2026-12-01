-- The Gunslinger's two weapons: a gun and a grenade launcher, swapped with Shift
-- or the scroll wheel.
-- A click fires one shot and holding the left button keeps firing. Each weapon has
-- its own magazine: it reloads when empty, and refills after a short rest.
-- The two work together: bullets mark monsters (e.marks, e.markTime) and a grenade
-- detonates the marks for extra damage.
-- Uses the globals `player`, `enemies` and `blasts` from main.lua. On the player:
-- gunSlot is the weapon in hand, gunAmmo, gunReload and gunRest are kept per slot,
-- gunHold is the seconds the button has been held (nil when it isn't), gunQueued a
-- click still waiting to fire and gunWait the seconds until the next shot can.
-- player.weapon stays "gun" whichever is in hand, so gun skills work with both.

local C = require 'constants'
local World = require 'world'
local Heroes = require 'heroes'
local Controls = require 'controls'
local Anim = require 'anim'
local Levels = require 'levels'
local Skills = require 'skills'
local Stats = require 'stats'
local Golems = require 'golems'
local Sfx = require 'sfx'

local Gun = {}

local damageEnemy, getDamage, shoot     -- from main.lua
local grenades = {}                     -- lobbed and not yet landed
local pops = {}                         -- marks being detonated, for the look
local POP_TIME = 0.45
local SCROLL_QUIET = 0.2                -- one swipe sends many scroll events
local lastScroll = -1

local OTHER = { gun = "launcher", launcher = "gun" }

function Gun.setup(deps)
    damageEnemy, getDamage, shoot = deps.damageEnemy, deps.getDamage, deps.shoot
end

function Gun.equipped()
    return player.weapon == "gun"
end

function Gun.slot()
    return player.gunSlot or "gun"
end

-- Which of the skin's other sheets shows the weapon in hand; nil for the plain gun
function Gun.look()
    if Gun.slot() == "launcher" then
        return Skills.find(player, "siege_launcher") and "siege" or "launcher"
    end
    return Skills.find(player, "machine_gun") and "machine" or nil
end

-- Where each weapon's muzzle is in its 32x32 sheet (see the sprites)
local MUZZLE = { gun = { 31, 18.5 }, machine = { 31, 19.5 }, launcher = { 31, 18.5 }, siege = { 31, 17.5 } }
local SPRITE_SCALE = 1.5        -- as main.lua draws the player

-- The tip of the weapon in hand on screen, on the side the character faces
function Gun.muzzle()
    local at = MUZZLE[Gun.look() or "gun"]
    local _, face = Anim.pose(player)
    return player.x + face * (at[1] - 16) * SPRITE_SCALE, player.y + (at[2] - 16) * SPRITE_SCALE
end

-- The direction from the muzzle to the cursor. With the cursor on top of the
-- character that would point backwards, so then it is taken from the middle.
local function aimFrom(x, y, aimX, aimY)
    if (aimX - player.x)^2 + (aimY - player.y)^2 < C.GUN_CLOSE_AIM^2 then x, y = player.x, player.y end
    return math.atan2(aimY - y, aimX - x)
end

-- The numbers for what is in a slot: the masteries swap in the upgraded weapon
function Gun.spec(slot)
    if slot == "launcher" then
        return Skills.find(player, "siege_launcher") and C.GUNS.siege or C.GUNS.launcher
    end
    return Skills.find(player, "machine_gun") and C.GUNS.machine or C.GUNS.pistol
end

local function speed()
    return Stats.attackSpeed(player)
end

local function reloadTime(slot)
    local smith = Skills.find(player, "gunsmith") and C.GUNSMITH_RELOAD or 1
    return Gun.spec(slot).reload * smith / speed()
end

function Gun.ammo(slot)
    return player.gunAmmo and player.gunAmmo[slot] or Gun.spec(slot).magazine
end

-- Stops firing: on pausing, and when frozen
function Gun.cancel()
    player.gunHold, player.gunQueued = nil, nil
end

-- A new round: both magazines full. The weapon in hand stays.
function Gun.reset()
    Gun.cancel()
    player.gunAmmo, player.gunReload, player.gunRest = nil, {}, {}
    player.gunWait = 0
    grenades, pops = {}, {}
end

-- The left button went down during a fight
function Gun.press()
    if Levels.frozen(player.status) then return end
    player.gunHold, player.gunQueued = 0, true
end

function Gun.swap()
    if not Gun.equipped() or Levels.frozen(player.status) then return end
    player.gunSlot = OTHER[Gun.slot()]
    player.gunQueued = nil
    player.gunWait = C.GUN_SWAP_TIME
    Sfx.play("hit", 2.4)
end

-- The scroll wheel moved, either way: true if that should swap. A swipe on a trackpad
-- swaps only once: another needs a short pause first.
function Gun.scrolled()
    local now = love.timer.getTime()
    local quiet = now - lastScroll >= SCROLL_QUIET
    lastScroll = now
    return quiet
end

--
-- Marks
--

-- A bullet hit this monster
function Gun.mark(e)
    if not Gun.equipped() then return end
    e.marks = math.min(C.MARK_MAX, (e.marks or 0) + 1)
    e.markTime = C.MARK_TIME
end

local function updateMarks(dt)
    for _, e in ipairs(enemies) do
        if e.markTime then
            e.markTime = e.markTime - dt
            if e.markTime <= 0 then e.marks, e.markTime = nil, nil end
        end
    end
    for i = #pops, 1, -1 do
        pops[i].age = pops[i].age + dt
        if pops[i].age >= POP_TIME then table.remove(pops, i) end
    end
end

--
-- Grenades
--

-- Marksman: increased damage from detonated marks, added to the grenade's other increases
local function marksmanBonus()
    return Skills.find(player, "marksman") and C.MARKSMAN_MARK_DAMAGE or 0
end

local function lob(aimX, aimY, spec)
    local mods = Skills.mods(player, "basic")
    local dx, dy = aimX - player.x, aimY - player.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d > C.GRENADE_RANGE then
        aimX, aimY = player.x + dx / d * C.GRENADE_RANGE, player.y + dy / d * C.GRENADE_RANGE
        d = C.GRENADE_RANGE
    end
    local fromX, fromY = Gun.muzzle()
    local nx, ny = 0, 1
    if d > 1 then nx, ny = -dy / math.sqrt(dx * dx + dy * dy), dx / math.sqrt(dx * dx + dy * dy) end

    -- extra projectiles land side by side
    local count = 1 + mods.projectiles
    for i = 1, count do
        local off = (i - (count + 1) / 2) * C.GRENADE_SPREAD
        table.insert(grenades, {
            fromX = fromX, fromY = fromY, x = aimX + nx * off, y = aimY + ny * off, age = 0,
            radius = spec.blast * mods.area, big = spec == C.GUNS.siege,
            damage = getDamage(C.DAMAGE.gun) * spec.damage * mods.damage,
            perMark = getDamage(C.DAMAGE.gun) * spec.perMark * Skills.damageMult(player, "basic", marksmanBonus()),
        })
    end
    Sfx.play("launch", spec == C.GUNS.siege and 0.8 or 1)
end

-- The grenade turret's shell, which follows the monster it was lobbed at. `mods`
-- are the Auto Turret's.
function Gun.lobTurret(fromX, fromY, target, mods)
    local spec = C.GUNS.launcher
    local unit = getDamage(C.DAMAGE.gun)
    table.insert(grenades, {
        fromX = fromX, fromY = fromY, x = target.x, y = target.y, follow = target, age = 0,
        radius = spec.blast * mods.area, damage = unit * spec.damage * mods.damage,
        perMark = unit * spec.perMark * Skills.damageMult(player, "auto_turret", marksmanBonus()),
    })
    Sfx.play("launch", 1.35)
end

local function explode(g)
    World.cut(g.x, g.y, g.radius)
    local detonated = false
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        local reach = g.radius + e.radius
        if (e.x - g.x)^2 + (e.y - g.y)^2 < reach * reach then
            local marks = e.marks or 0
            local perMark = g.perMark
            if marks > 0 then
                -- Marksman: a chance the marks stay (its increased damage is in perMark)
                local marksman = Skills.find(player, "marksman")
                if not (marksman and math.random() < C.MARKSMAN_KEEP_CHANCE) then
                    e.marks, e.markTime = nil, nil
                end
                table.insert(pops, { x = e.x, y = e.y, radius = e.radius, marks = marks, age = 0 })
                detonated = true
            end
            damageEnemy(i, g.damage + marks * perMark, "physical", false, g.x, g.y)
        end
    end
    if detonated then Sfx.play("emp", 1.8) end
    table.insert(blasts, { x = g.x, y = g.y, radius = g.radius, timer = 0.25, color = { 1, 0.6, 0.15 } })
    Sfx.play("explosion", g.big and 0.8 or 1.15)
end

local function updateGrenades(dt)
    for i = #grenades, 1, -1 do
        local g = grenades[i]
        g.age = g.age + dt
        if g.follow and g.follow.enemy_hp > 0 then g.x, g.y = g.follow.x, g.follow.y end
        if g.age >= C.GRENADE_FLIGHT then
            table.remove(grenades, i)
            explode(g)
        end
    end
end

--
-- Firing
--

local function fire(aimX, aimY)
    local slot = Gun.slot()
    local spec = Gun.spec(slot)
    if slot == "launcher" then
        lob(aimX, aimY, spec)
    else
        local spread = spec.spread and (math.random() - 0.5) * 2 * spec.spread or 0
        local x, y = Gun.muzzle()
        shoot(aimFrom(x, y, aimX, aimY) + spread, spec.damage, x, y)
        Sfx.play("shot", spec == C.GUNS.machine and 1.25 or 1)
    end
    player.gunAmmo[slot] = player.gunAmmo[slot] - 1
    player.gunRest[slot] = 0
    if player.gunAmmo[slot] <= 0 then
        player.gunReload[slot] = reloadTime(slot)
        player.gunQueued = nil
    end
end

local function updateMagazines(dt)
    player.gunAmmo = player.gunAmmo or { gun = Gun.spec("gun").magazine, launcher = Gun.spec("launcher").magazine }
    player.gunReload, player.gunRest = player.gunReload or {}, player.gunRest or {}
    for slot in pairs(OTHER) do
        local magazine = Gun.spec(slot).magazine
        if player.gunReload[slot] then
            player.gunReload[slot] = player.gunReload[slot] - dt
            if player.gunReload[slot] <= 0 then
                player.gunReload[slot], player.gunAmmo[slot] = nil, magazine
            end
        elseif player.gunAmmo[slot] < magazine then
            player.gunRest[slot] = (player.gunRest[slot] or 0) + dt
            if player.gunRest[slot] >= C.GUN_REST_REFILL then player.gunAmmo[slot] = magazine end
        end
        player.gunAmmo[slot] = math.min(player.gunAmmo[slot], magazine)    -- an upgrade can be taken back
    end
end

-- Called every frame of a fight, with the cursor's position
function Gun.update(dt, aimX, aimY)
    if Heroes.current() == Heroes.first() then updateMarks(dt) end     -- once a step
    updateGrenades(dt)
    if not Gun.equipped() then return end
    updateMagazines(dt)
    if Levels.frozen(player.status) then
        Gun.cancel()
        return
    end
    if player.gunHold then
        if Controls.down("fire") then player.gunHold = player.gunHold + dt
        else player.gunHold = nil end
    end

    -- time not used stays negative for one frame, so a held trigger keeps its rate
    player.gunWait = math.max((player.gunWait or 0) - dt, -dt)
    local slot = Gun.slot()
    if player.gunReload[slot] then
        player.gunQueued = nil
        return
    end
    local held = player.gunHold and player.gunHold >= C.GUN_REPEAT_AFTER
    if (player.gunQueued or held) and player.gunWait <= 1e-6 then
        player.gunQueued = nil
        player.gunWait = player.gunWait + Gun.spec(slot).interval / speed()
        fire(aimX, aimY)
    end
end

--
-- Drawing
--

-- A bullet heading along `angle`: a small brass slug with a fading trail. A
-- `piercing` one is longer and glows blue.
function Gun.drawBullet(x, y, angle, size, piercing)
    local g = love.graphics
    g.push()
    g.translate(x, y)
    g.rotate(angle)
    g.scale(size or 1)
    local long = piercing and 3 or 0
    local trail = piercing and { 0.35, 0.8, 1 } or { 1, 0.72, 0.2 }
    for i = 1, 3 do         -- the trail, thinner and fainter further back
        g.setColor(trail[1], trail[2], trail[3], 0.55 - i * 0.14)
        g.rectangle("fill", -4 - long - i * (4 + long), -(2 - i * 0.5), 4 + long, 4 - i)
    end
    g.setColor(0.16, 0.09, 0.05, 1)                                     -- outline
    g.rectangle("fill", -5 - long, -3, 9 + long, 6)
    g.rectangle("fill", 4, -2, 2, 4)
    g.setColor(piercing and { 0.5, 0.85, 1 } or { 0.95, 0.68, 0.2 })    -- casing
    g.rectangle("fill", -4 - long, -2, 7 + long, 4)
    g.setColor(piercing and { 0.9, 1, 1 } or { 1, 0.94, 0.6 })          -- shine and tip
    g.rectangle("fill", -4 - long, -2, 7 + long, 1)
    g.rectangle("fill", 3, -1, 2, 2)
    g.pop()
    g.setColor(1, 1, 1, 1)
end

-- A row of pips over each marked monster, flashing once full, and the detonations
function Gun.drawMarks()
    local flash = math.floor(love.timer.getTime() * 8) % 2 == 0
    for _, e in ipairs(enemies) do
        if e.marks then
            local w = C.MARK_MAX * 4 - 1
            local x, y = math.floor(e.x - w / 2), math.floor(e.y - e.radius - 14)
            love.graphics.setColor(0.08, 0.05, 0.05, 0.85)
            love.graphics.rectangle("fill", x - 2, y - 2, w + 4, 8)
            if e.marks >= C.MARK_MAX and flash then love.graphics.setColor(1, 1, 0.85, 1)
            else love.graphics.setColor(1, 0.35, 0.15, 1) end
            for i = 0, e.marks - 1 do love.graphics.rectangle("fill", x + i * 4, y, 3, 4) end
        end
    end
    for _, pop in ipairs(pops) do
        local t = pop.age / POP_TIME
        local reach = pop.radius + (10 + pop.marks * 3) * t
        love.graphics.setColor(1, 0.3, 0.1, 1 - t)
        love.graphics.setLineWidth(2 + pop.marks * 0.5 * (1 - t))
        love.graphics.circle("line", pop.x, pop.y, reach)
        love.graphics.setColor(1, 0.95, 0.6, 1 - t)
        for i = 0, pop.marks - 1 do      -- one spark for each mark
            local a = i * 2 * math.pi / pop.marks
            love.graphics.line(pop.x + math.cos(a) * reach * 0.5, pop.y + math.sin(a) * reach * 0.5,
                pop.x + math.cos(a) * (reach + 8), pop.y + math.sin(a) * (reach + 8))
        end
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

-- Where each grenade will land, and the grenades in the air
function Gun.draw()
    for _, g in ipairs(grenades) do
        local p = math.min(1, g.age / C.GRENADE_FLIGHT)
        love.graphics.setColor(1, 0.55, 0.1, 0.14)
        love.graphics.circle("fill", g.x, g.y, g.radius)
        love.graphics.circle("fill", g.x, g.y, g.radius * p)
        love.graphics.setColor(1, 0.65, 0.2, 0.85)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", g.x, g.y, g.radius)

        local x = g.fromX + (g.x - g.fromX) * p
        local ground = g.fromY + (g.y - g.fromY) * p
        local height = math.sin(p * math.pi) * C.GRENADE_ARC
        local size = g.big and 9 or 6
        love.graphics.setColor(0, 0, 0, 0.3)
        love.graphics.ellipse("fill", x, ground, size, size * 0.45)
        love.graphics.setColor(0.08, 0.1, 0.08, 1)
        love.graphics.circle("fill", x, ground - height, size + 2)
        love.graphics.setColor(0.35, 0.55, 0.25, 1)
        love.graphics.circle("fill", x, ground - height, size)
        love.graphics.setColor(1, 0.8, 0.2, 1)       -- the fuse spinning
        love.graphics.circle("fill", x + math.cos(g.age * 18) * size, ground - height + math.sin(g.age * 18) * size, 2.5)
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(1, 1, 1, 1)
end

local function name(slot)
    local spec = Gun.spec(slot)
    return spec.name
end

-- The weapon in hand and its rounds, `y` pixels from the top, with the other beside it
function Gun.drawHud(y, screenWidth)
    if not Gun.equipped() then return end
    local w, h = 240, 14
    local x = (screenWidth - w) / 2
    local slot, other = Gun.slot(), OTHER[Gun.slot()]
    local spec = Gun.spec(slot)
    local ammo = Gun.ammo(slot)
    local reload = player.gunReload and player.gunReload[slot]
    local tint = slot == "gun" and { 0.9, 0.68, 0.15 } or { 0.35, 0.65, 0.25 }

    love.graphics.setColor(0, 0, 0, 0.65)
    love.graphics.rectangle("fill", x, y, w, h, 4, 4)
    local text
    if reload then
        love.graphics.setColor(0.55, 0.55, 0.6, 0.9)
        love.graphics.rectangle("fill", x, y, w * math.max(0, 1 - reload / reloadTime(slot)), h, 4, 4)
        text = "Reloading " .. name(slot) .. "..."
    else
        love.graphics.setColor(tint[1], tint[2], tint[3], 1)
        local each = w / spec.magazine
        local gap = spec.magazine <= 12 and 2 or 1
        for i = 0, ammo - 1 do
            love.graphics.rectangle("fill", x + i * each, y, math.max(1, each - gap), h)
        end
        text = name(slot) .. "  " .. ammo .. " / " .. spec.magazine
    end
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.rectangle("line", x, y, w, h, 4, 4)

    local function shadowed(str, tx, tw, align)
        love.graphics.setColor(0, 0, 0, 1)
        love.graphics.printf(str, tx + 1, y + 1, tw, align)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf(str, tx, y, tw, align)
    end
    shadowed(text, x, w, "center")
    local waiting = player.gunReload and player.gunReload[other] and "reloading" or Gun.ammo(other)
    shadowed("Shift: " .. name(other) .. " (" .. waiting .. ")", x + w + 8, 200, "left")
end

-- What is in flight for one hero (see heroes.lua)
function Gun.export()
    return { grenades, pops }
end

function Gun.import(s)
    grenades, pops = s[1], s[2]
end

function Gun.fresh()
    return { {}, {} }
end

return Gun
