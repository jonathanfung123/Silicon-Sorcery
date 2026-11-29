-- The vampire and its bats: summoning, the swarm that circles and dives, the leech
-- their hits leave on the player, and how all of it looks.
-- Uses the globals `player`, `enemies`, `blasts`, `waveSize`, `screenWidth` and
-- `screenHeight` from main.lua.

local C = require 'constants'
local Levels = require 'levels'
local Anim = require 'anim'

local Vampire = {}

local spawnEnemy, showHeal          -- from main.lua

function Vampire.setup(deps)
    spawnEnemy, showHeal = deps.spawnEnemy, deps.showHeal
end

-- Fields a newly spawned vampire needs on top of the usual enemy ones
function Vampire.init(e)
    e.onScreen = false
    e.summonTimer = C.VAMPIRE_FIRST_SUMMON
    e.summonsLeft = C.VAMPIRE_MAX_SUMMONS
    e.diveTimer = C.BAT_CIRCLE_TIME
    e.circleDir = math.random() < 0.5 and -1 or 1
    e.orbit = math.random() * 2 * math.pi     -- where the first bat's place on the circle is
end

local function alive(vampire)
    for _, e in ipairs(enemies) do
        if e == vampire then return true end
    end
    return false
end

local function batsOf(vampire)
    local list = {}
    for _, e in ipairs(enemies) do
        if e.kind == "bat" and e.owner == vampire then table.insert(list, e) end
    end
    return list
end

local function summon(vampire)
    local count = math.min(C.VAMPIRE_SUMMON_COUNT, C.VAMPIRE_MAX_BATS - #batsOf(vampire))
    if count <= 0 then return end       -- a full swarm doesn't use up a summon
    vampire.summonsLeft = vampire.summonsLeft - 1

    local start = math.random() * 2 * math.pi
    for i = 1, count do
        local a = start + i * (2 * math.pi / count)
        local reach = vampire.radius + 12
        spawnEnemy("bat", vampire.x + math.cos(a) * reach, vampire.y + math.sin(a) * reach, vampire.level)
        local bat = enemies[#enemies]
        bat.owner = vampire
        bat.summoned = true             -- extras, so they leave no potions
        waveSize = waveSize + 1         -- keeps the round progress bar honest
    end
    table.insert(blasts, { x = vampire.x, y = vampire.y, radius = vampire.radius + 30,
                           timer = C.PORTAL_BLAST_TIME, color = { 0.55, 0.05, 0.2 } })
end

-- Circles the player, or flies straight through where the player was when the dive began
function Vampire.moveBat(bat, dt, speed)
    if bat.diveDelay then
        bat.diveDelay = bat.diveDelay - dt
        if bat.diveDelay <= 0 then
            bat.diveDelay = nil
            local dx, dy = player.x - bat.x, player.y - bat.y
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            bat.diveX, bat.diveY = dx / d, dy / d
            bat.diveLeft = d + C.BAT_OVERSHOOT
        end
    end

    if bat.diveLeft then
        local step = math.min(speed * C.BAT_DIVE_MULT * dt, bat.diveLeft)
        bat.x, bat.y = bat.x + bat.diveX * step, bat.y + bat.diveY * step
        bat.diveLeft = bat.diveLeft - step
        if bat.diveLeft <= 0 then bat.diveLeft = nil end
    else
        -- aim a little further round the circle, which also pulls the bat onto it
        local dir = bat.owner.circleDir
        local now = math.atan2(bat.y - player.y, bat.x - player.x)
        local a = now + dir * C.BAT_CIRCLE_LEAD
        -- how far it trails its place in the ring; it speeds up or slows down to take it
        local behind = ((bat.owner.orbit + (bat.slot or 0) - now) * dir + math.pi) % (2 * math.pi) - math.pi
        local pace = speed * (1 + C.BAT_SPREAD * math.max(-1, math.min(1, behind)))
        local dx = player.x + math.cos(a) * C.BAT_CIRCLE_RADIUS - bat.x
        local dy = player.y + math.sin(a) * C.BAT_CIRCLE_RADIUS - bat.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 0 then
            local step = math.min(pace * dt, d)
            bat.x, bat.y = bat.x + dx / d * step, bat.y + dy / d * step
        end
    end

    -- always on screen, so they can be seen and hit
    bat.x = math.max(bat.radius, math.min(screenWidth - bat.radius, bat.x))
    bat.y = math.max(bat.radius, math.min(screenHeight - bat.radius, bat.y))
end

-- Sends the whole swarm in once it has had its time circling
local function updateSwarm(vampire, dt)
    local bats = batsOf(vampire)
    -- their places on the circle turn steadily, evenly spaced, so they surround the player
    vampire.orbit = vampire.orbit
        + vampire.circleDir * dt * C.ENEMY_TYPES.bat.speed / C.BAT_CIRCLE_RADIUS
    for i, bat in ipairs(bats) do
        bat.slot = (i - 1) * 2 * math.pi / #bats
    end
    for _, bat in ipairs(bats) do
        if bat.diveDelay or bat.diveLeft then return end    -- still diving
    end
    if #bats == 0 then
        vampire.diveTimer = C.BAT_CIRCLE_TIME
        return
    end

    vampire.diveTimer = vampire.diveTimer - dt
    if vampire.diveTimer > 0 then return end
    vampire.diveTimer = C.BAT_CIRCLE_TIME
    vampire.circleDir = -vampire.circleDir
    for i, bat in ipairs(bats) do
        bat.diveDelay = (i - 1) * C.BAT_DIVE_STAGGER
    end
end

function Vampire.update(dt)
    local vampires = {}     -- collected first, since summoning grows `enemies`
    for _, e in ipairs(enemies) do
        if e.kind == "vampire" then vampires[#vampires + 1] = e end
    end

    -- bats die with their vampire; not counted as kills
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e.kind == "bat" and not alive(e.owner) then
            table.insert(blasts, { x = e.x, y = e.y, radius = e.radius * 2,
                                   timer = C.PORTAL_BLAST_TIME, color = { 0.4, 0.1, 0.3 } })
            table.remove(enemies, i)
        end
    end

    for _, v in ipairs(vampires) do
        v.onScreen = v.onScreen or (v.x >= 0 and v.x <= screenWidth and v.y >= 0 and v.y <= screenHeight)
        if v.onScreen and (v.stunTimer or 0) <= 0 then
            v.summonTimer = v.summonTimer - dt
            if v.summonTimer <= 0 and v.summonsLeft > 0 then
                v.summonTimer = C.VAMPIRE_SUMMON_INTERVAL
                summon(v)
            end
            updateSwarm(v, dt)
        end
    end

    local leech = player.status.bloodLeech
    if leech then
        leech.time = leech.time - dt
        if leech.time <= 0 or not alive(leech.vampire) then player.status.bloodLeech = nil end
    end
end

--
-- The leech
--

-- A hit from this enemy landed. The latest vampire to bite is the one that feeds.
function Vampire.onHit(attacker)
    local vampire = attacker.kind == "bat" and attacker.owner
        or attacker.kind == "vampire" and attacker
    if vampire and alive(vampire) then
        player.status.bloodLeech = { time = C.BLOOD_LEECH_TIME, vampire = vampire }
    end
end

-- Health the player just lost, from anything, goes to the vampire. There is no cap.
function Vampire.onPlayerDamaged(amount)
    local leech = player.status.bloodLeech
    if not leech or amount <= 0 or not alive(leech.vampire) then return end
    local v = leech.vampire
    v.enemy_hp = v.enemy_hp + amount
    showHeal(v.x, v.y - v.radius - 14, amount)
end

--
-- Drawing
--

local function drawBat(e, r, g, b)
    -- red just before the swarm dives
    local owner = e.owner
    local diving = e.diveDelay or (owner and not e.diveLeft and owner.diveTimer < C.BAT_WARNING)
    -- wings beat out of step with each other
    local flap = math.sin(love.timer.getTime() * 22 + e.wingPhase) * e.radius * 0.8
    local x, y, s = e.x, e.y, e.radius
    love.graphics.setColor(0.3 * r, 0.12 * g, 0.35 * b, 1)
    if diving and love.timer.getTime() * 14 % 2 < 1 then love.graphics.setColor(1, 0.15, 0.1, 1) end
    for side = -1, 1, 2 do
        love.graphics.polygon("fill", x, y - s * 0.3, x + side * s * 2.1, y - flap, x + side * s * 0.9, y + s * 0.5)
    end
    love.graphics.circle("fill", x, y, s * 0.6)
    love.graphics.polygon("fill", x - s * 0.55, y - s * 0.2, x - s * 0.4, y - s, x - s * 0.1, y - s * 0.5)
    love.graphics.polygon("fill", x + s * 0.55, y - s * 0.2, x + s * 0.4, y - s, x + s * 0.1, y - s * 0.5)
    love.graphics.setColor(1, 0.2, 0.2, 1)
    love.graphics.circle("fill", x - s * 0.22, y - s * 0.1, 1.5)
    love.graphics.circle("fill", x + s * 0.22, y - s * 0.1, 1.5)
end

local function drawVampire(e, r, g, b)
    local x, y, s = e.x, e.y, e.radius
    local function color(cr, cg, cb) love.graphics.setColor(cr * r, cg * g, cb * b, 1) end

    -- cape, in two halves so the shape stays convex
    color(0.12, 0.05, 0.12)
    love.graphics.polygon("fill", x, y - s * 0.4, x - s * 1.2, y + s * 1.2, x, y + s * 0.8)
    love.graphics.polygon("fill", x, y - s * 0.4, x + s * 1.2, y + s * 1.2, x, y + s * 0.8)
    -- high collar
    color(0.65, 0.05, 0.12)
    love.graphics.polygon("fill", x, y + s * 0.2, x - s * 0.9, y - s * 0.9, x - s * 0.2, y - s * 0.3)
    love.graphics.polygon("fill", x, y + s * 0.2, x + s * 0.9, y - s * 0.9, x + s * 0.2, y - s * 0.3)
    -- the arm on the side it faces: hangs by the cape, and swings down to strike
    local _, _, _, _, face = Anim.offset(e)
    local swing = Anim.armAngle(e) or 1.25
    local sx, sy = x + face * s * 0.45, y + s * 0.15
    local hx, hy = sx + face * math.cos(swing) * s, sy + math.sin(swing) * s
    color(0.3, 0.08, 0.22)
    love.graphics.setLineWidth(s * 0.3)
    love.graphics.line(sx, sy, hx, hy)
    love.graphics.setLineWidth(1)
    color(0.88, 0.86, 0.9)
    love.graphics.circle("fill", hx, hy, s * 0.22)
    -- face and hair
    color(0.88, 0.86, 0.9)
    love.graphics.circle("fill", x, y - s * 0.35, s * 0.5)
    color(0.08, 0.04, 0.08)
    love.graphics.arc("fill", x, y - s * 0.45, s * 0.52, math.pi, 2 * math.pi)
    -- eyes and fangs
    love.graphics.setColor(1, 0.1, 0.1, 1)
    love.graphics.circle("fill", x - s * 0.18, y - s * 0.35, 2.5)
    love.graphics.circle("fill", x + s * 0.18, y - s * 0.35, 2.5)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.polygon("fill", x - s * 0.18, y - s * 0.1, x - s * 0.06, y - s * 0.1, x - s * 0.12, y + s * 0.08)
    love.graphics.polygon("fill", x + s * 0.18, y - s * 0.1, x + s * 0.06, y - s * 0.1, x + s * 0.12, y + s * 0.08)
end

-- (r, g, b) carries the poison, slow and stun tints; `flash` runs 1 to 0 after a hit
function Vampire.drawEnemy(e, r, g, b, flash)
    g, b = g * (1 - 0.8 * flash), b * (1 - 0.8 * flash)
    local sheen = Levels.list[e.level].color
    if sheen then       -- glow around it, in the level's color
        local pulse = 0.5 + 0.5 * math.sin(love.timer.getTime() * 5)
        love.graphics.setColor(sheen[1], sheen[2], sheen[3], 0.3 + 0.15 * pulse)
        love.graphics.circle("fill", e.x, e.y, e.radius * C.HALO_SCALE)
        love.graphics.setColor(sheen[1], sheen[2], sheen[3], 0.9)
        love.graphics.circle("line", e.x, e.y, e.radius * C.HALO_SCALE)
    end
    if e.kind == "bat" then
        drawBat(e, r, g, b)
    else        -- sways as it walks, and lunges with its punch
        local ox, oy, lean = Anim.offset(e)
        love.graphics.push()
        love.graphics.translate(e.x + ox, e.y + oy)
        love.graphics.rotate(lean)
        love.graphics.translate(-e.x, -e.y)
        drawVampire(e, r, g, b)
        love.graphics.pop()
    end
end

-- Health bars over the vampires, and the blood running to the one feeding on the player.
-- The bar keeps the starting health as its full width; anything beyond that fills
-- a second, pink bar over it, once per extra starting health.
function Vampire.drawOverlay(font)
    local previous = love.graphics.getFont()
    love.graphics.setFont(font)

    local leech = player.status.bloodLeech
    if leech and alive(leech.vampire) then
        -- drops of blood, drifting from the player to the vampire
        local dx, dy = leech.vampire.x - player.x, leech.vampire.y - player.y
        local length = math.sqrt(dx * dx + dy * dy)
        love.graphics.setColor(0.85, 0.02, 0.1, 0.85)
        for d = (love.timer.getTime() * C.BLOOD_DOT_SPEED) % C.BLOOD_DOT_GAP, length, C.BLOOD_DOT_GAP do
            if d > player.radius and d < length - leech.vampire.radius then
                love.graphics.circle("fill", player.x + dx / length * d, player.y + dy / length * d, 2.5)
            end
        end
    end

    for _, e in ipairs(enemies) do
        if e.kind == "vampire" then
            local w, h = 54, 6
            local x, y = e.x - w / 2, e.y - e.radius - 16
            local textY = y - 16
            if textY < 0 then       -- near the top edge, so it goes underneath
                y = e.y + e.radius + 10
                textY = y + 8
            end
            love.graphics.setColor(0, 0, 0, 0.7)
            love.graphics.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
            love.graphics.setColor(0.8, 0.1, 0.15, 1)
            love.graphics.rectangle("fill", x, y, w * math.max(0, math.min(1, e.enemy_hp / e.maxHp)), h)

            local over = e.enemy_hp / e.maxHp - 1
            if over > 0 then
                local part = over % 1 == 0 and 1 or over % 1
                love.graphics.setColor(1, 0.45, 0.85, 1)
                love.graphics.rectangle("fill", x, y, w * part, h)
                local text = math.floor(e.enemy_hp) .. " / " .. math.floor(e.maxHp)
                love.graphics.setColor(0, 0, 0, 1)
                love.graphics.printf(text, e.x - 59, textY + 1, 120, "center")
                love.graphics.setColor(1, 0.6, 0.9, 1)
                love.graphics.printf(text, e.x - 60, textY, 120, "center")
            end
        end
    end

    love.graphics.setFont(previous)
    love.graphics.setColor(1, 1, 1, 1)
end

return Vampire
