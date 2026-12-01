-- The Wizard's basic attack. A click throws one orb toward the cursor. Holding the left
-- button raises the staff instead, and letting go slams it down in a shockwave round the
-- Wizard: a small weak one once partly charged, a large strong one at full charge. Being
-- hit doesn't stop the charge.
-- Uses the globals `player` and `enemies` from main.lua. On the player: staffHold is the
-- seconds the button has been held (nil when it isn't), staffQueued an orb waiting for
-- the reload, staffReload the seconds until the next attack, and staffCast the seconds
-- since the last orb.

local C = require 'constants'
local Controls = require 'controls'
local Levels = require 'levels'
local Skills = require 'skills'
local Sfx = require 'sfx'
local Knock = require 'knock'
local Effects = require 'effects'
local CharSheet = require 'charsheet'
local Skins = require 'skins'
local World = require 'world'
local Stats = require 'stats'

local Staff = {}

local CHARGE_TIME = 0.45            -- held this long, letting go slams; sooner throws an orb
local FULL_TIME = 1.2               -- ...and this long for the full slam
local SLOW_AFTER = 0.2              -- held this long, the Wizard walks slower
local MOVE_MULT = 0.6
local SLAMS = {                     -- weak and full
    { damage = 1.2, radius = 48, push = 40, shake = 6 },
    { damage = 1.5, radius = 88, push = 130, shake = 14 },
}
local DROP_TIME = 0.1               -- from letting go to the staff striking the ground
local SPREAD_TIME = 0.2             -- the shockwave running out to its edge
local SLAM_TIME = 0.55              -- the whole slam, until the wave has faded
local PLANTED_TIME = 0.32           -- the sheet holds the staff planted this long
local SLAM_RELOAD = 1.2             -- the wait after a slam, as a share of the time between orbs
local CAST_TIME = 0.18              -- the sheet holds the orb's throw this long
local ORB_SHAKE = 4.8               -- the screen, when an orb hits

local damageEnemy, getDamage, reloadTime    -- from main.lua
local lightning                     -- draws a crackle (see below)
local slam = nil                    -- the slam coming down or spreading

function Staff.setup(deps)
    damageEnemy, getDamage, reloadTime = deps.damageEnemy, deps.getDamage, deps.reloadTime
    CharSheet.pose("wand", Staff.sheetPose)
end

function Staff.equipped()
    return player.weapon == "wand"
end

-- Drops any charge: at a new round, on pausing, and when frozen
function Staff.cancel()
    player.staffHold, player.staffQueued = nil, nil
end

function Staff.reset()
    Staff.cancel()
    player.staffReload, player.staffCast = 0, CAST_TIME
    slam = nil
end

-- The left button went down during a fight
function Staff.press()
    if not Staff.equipped() or Levels.frozen(player.status) then return end
    player.staffHold = 0
end

-- 0 while a release would only throw an orb, 1 for the weak slam, 2 for the full one
local function tier(hold)
    if hold >= FULL_TIME then return 2 end
    return hold >= CHARGE_TIME and 1 or 0
end

-- An orb has struck a monster
function Staff.orbHit()
    Effects.hitShake(ORB_SHAKE)
end

local function release(which)
    local mods = Skills.mods(player, "basic")
    local spec = SLAMS[which]
    slam = {
        age = 0, tier = which, x = player.x, y = player.y, angle = player.rotation, struck = {},
        radius = spec.radius * mods.area, push = spec.push, shake = spec.shake,
        damage = getDamage(C.DAMAGE.wand) * spec.damage * mods.damage,     -- an orb's hit, times the slam's
    }
    player.staffReload = reloadTime() * SLAM_RELOAD
end

-- `throw()` is main.lua's: it throws the orb. Nothing happens while `blocked` (rooted).
function Staff.update(dt, throw, blocked)
    player.staffReload = math.max(0, (player.staffReload or 0) - dt)
    player.staffCast = (player.staffCast or CAST_TIME) + dt
    if not Staff.equipped() or Levels.frozen(player.status) or blocked then
        Staff.cancel()
        return
    end

    if player.staffHold then
        local before = tier(player.staffHold)
        player.staffHold = player.staffHold + dt
        local now = tier(player.staffHold)
        if now > before then Sfx.play("hit", now == 2 and 2.6 or 2) end    -- a click at each step
        if not Controls.down("fire") then
            player.staffHold = nil
            if now == 0 then
                player.staffQueued = true
            else
                release(now)
            end
        end
    end

    if player.staffQueued and player.staffReload <= 1e-6 and not player.staffHold then
        player.staffQueued = nil
        player.staffReload = reloadTime()
        player.staffCast = 0
        throw()
    end
end

-- Lands the shockwave on whatever it has newly reached, each enemy once
local function strike()
    local reach = slam.radius * math.min(1, (slam.age - DROP_TIME) / SPREAD_TIME)
    -- backwards, since a kill removes the enemy
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e and not slam.struck[e] and (e.x - slam.x)^2 + (e.y - slam.y)^2 < (reach + e.radius)^2
            and World.sameHeight(slam, e) then        -- nothing reaches across a cliff
            slam.struck[e] = true
            if e.kind ~= "tank" and e.kind ~= "boss" and e.kind ~= "worm" then
                Knock.shove(e, slam.x, slam.y, slam.push)
            end
            damageEnemy(i, slam.damage, "magic", false, slam.x, slam.y)
        end
    end
end

-- The shockwave, each step
function Staff.updateSlam(dt)
    if not slam then return end
    local before = slam.age
    slam.age = slam.age + dt
    if before < DROP_TIME then      -- the staff follows the Wizard until it strikes
        slam.x, slam.y = player.x, player.y
        if slam.age >= DROP_TIME then
            Effects.hitShake(slam.shake)
            World.crush(slam.x, slam.y, slam.radius)     -- thorns are shattered
            Sfx.play("explosion", slam.tier == 2 and 0.8 or 1.5)
        end
    end
    -- one step past the end of the spread, so the last of the edge is reached
    if slam.age >= DROP_TIME and before < DROP_TIME + SPREAD_TIME then strike() end
    if slam.age >= SLAM_TIME then slam = nil end
end

-- Holding the left button down: the Wizard can't dash
function Staff.charging()
    return Staff.equipped() and player.staffHold ~= nil
end

-- Less move speed while raising the staff; a quick click doesn't slow (see stats.lua)
Stats.add("moveSpeed", "more", function(p)
    local hold = p.weapon == "wand" and p.staffHold
    return hold and hold >= SLOW_AFTER and MOVE_MULT - 1 or 0
end)

-- The frame and facing for the sheet: the slam, the staff being raised, or an orb thrown
function Staff.sheetPose()
    if slam and slam.age < PLANTED_TIME then
        return slam.age < DROP_TIME and "slam3a" or "slam3b", slam.angle
    end
    local hold = player.staffHold
    if hold then
        if hold < SLOW_AFTER then return "cast1a" end
        if hold < CHARGE_TIME then return "raise2a" end
        return hold < FULL_TIME and "raise2b" or "raise2c"
    end
    if (player.staffCast or CAST_TIME) < CAST_TIME then return "cast1c" end
    return nil
end

--
-- Looks
--

local COLORS = {        -- by skin: the magic from its edge to near its heart
    original = { { 0.2, 0.2, 0.85 }, { 0.3, 0.6, 1 }, { 0.72, 0.92, 1 } },
    druid = { { 0.1, 0.42, 0.1 }, { 0.4, 0.82, 0.2 }, { 0.85, 1, 0.55 } },
    desert_mystic = { { 0.65, 0.08, 0.35 }, { 1, 0.35, 0.6 }, { 1, 0.82, 0.8 } },
    battle_mage = { { 0.04, 0.38, 0.7 }, { 0.2, 0.82, 1 }, { 0.82, 0.98, 1 } },
}

local function colors()
    local skin = Skins.equipped("Wizard")
    return skin and COLORS[skin.id] or COLORS.original
end

-- A ring of magic with ragged, boiling edges, on a quad centred on it
local RING_SHADER = [[
    extern number size;     // of the quad, in pixels
    extern number time;
    extern number radius;   // of the ring's outer edge
    extern number depth;    // how far its flames trail in toward the middle
    extern number glow;     // how much the ground inside is lit
    extern vec3 outer;
    extern vec3 middle;
    extern vec3 inner;

    number hash(vec2 p) {
        p = fract(p * vec2(0.3183099, 0.3678794));
        p += dot(p, p.yx + 19.19);
        return fract((p.x + p.y) * p.x * 43.0);
    }
    number noise(vec2 p) {
        vec2 i = floor(p), f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
                   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
    }
    number rough(vec2 p) {
        return 0.57 * noise(p) + 0.29 * noise(p * 2.1 + 7.3) + 0.14 * noise(p * 4.3 + 2.9);
    }

    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec2 at = (uv - 0.5) * size;
        at = (floor(at / 2.0) + 0.5) * 2.0;     // in blocks, like the rest of the art
        number far = length(at);
        vec2 round = at / max(far, 0.001);      // a place on the ring with no seam
        number big = rough(round * 9.0 + vec2(far * 0.05 - time * 3.0, time * 2.0));
        number fine = rough(round * 23.0 + vec2(time * 4.0, far * 0.09 - time * 6.0));
        number v = radius - far + (big - 0.5) * 12.0 + (fine - 0.5) * 6.0;   // in from the edge
        number reach = depth * (0.35 + 1.4 * smoothstep(0.25, 0.8, big));
        number heat = smoothstep(-4.0, 2.0, v) * (1.0 - clamp(v / reach, 0.0, 1.0))
                    * (0.55 + 0.9 * fine) * 1.3;

        vec3 flame = mix(outer, middle, smoothstep(0.2, 0.48, heat));
        flame = mix(flame, inner, smoothstep(0.55, 0.82, heat));
        flame = mix(flame, vec3(1.0, 1.0, 0.96), smoothstep(0.92, 1.18, heat));
        number lit = glow * smoothstep(0.0, radius, far) * step(far, radius);
        number alpha = smoothstep(0.02, 0.3, heat);
        return vec4(mix(middle, flame, alpha), max(alpha, lit) * color.a);
    }
]]
local ringShader, blank

local function ring(x, y, radius, depth, glow, palette, alpha)
    if not ringShader then
        ringShader = love.graphics.newShader(RING_SHADER)
        local pixel = love.image.newImageData(1, 1)
        pixel:setPixel(0, 0, 1, 1, 1, 1)
        blank = love.graphics.newImage(pixel)
    end
    local size = 2 * radius + 24
    ringShader:send("size", size)
    ringShader:send("time", love.timer.getTime() % 100)
    ringShader:send("radius", radius)
    ringShader:send("depth", depth)
    ringShader:send("glow", glow)
    ringShader:send("outer", palette[1])
    ringShader:send("middle", palette[2])
    ringShader:send("inner", palette[3])
    love.graphics.setShader(ringShader)
    love.graphics.setColor(1, 1, 1, alpha)
    love.graphics.draw(blank, x - size / 2, y - size / 2, 0, size, size)
    love.graphics.setShader()
end

-- Where the raised staff's head is on screen, following the sheet's art
local function staffHead()
    local row, mirror = CharSheet.facing(player.rotation)
    local side = (row == "S" or row == "SE") and -mirror or mirror     -- as wizard_sheet.py holds it
    local hold = player.staffHold or 0
    local up = hold >= FULL_TIME and 43 or hold >= CHARGE_TIME and 36 or 24
    return player.x + side * 15, player.y - up
end

-- The points of a bolt from (x1, y1) to (x2, y2): halved again and again, each middle
-- knocked sideways, so it is crooked at every size
local function crooked(random, x1, y1, x2, y2)
    local points = { { x1, y1 }, { x2, y2 } }
    local sway = math.sqrt((x2 - x1)^2 + (y2 - y1)^2) * 0.24
    for _ = 1, 4 do
        local finer = { points[1] }
        for i = 2, #points do
            local from, to = points[i - 1], points[i]
            local dx, dy = to[1] - from[1], to[2] - from[2]
            local length = math.max(0.001, math.sqrt(dx * dx + dy * dy))
            local off = (random:random() * 2 - 1) * sway
            table.insert(finer, { (from[1] + to[1]) / 2 - dy / length * off,
                                  (from[2] + to[2]) / 2 + dx / length * off })
            table.insert(finer, to)
        end
        points, sway = finer, sway * 0.55
    end
    return points
end

-- A crackle of electricity: a glow, a colored body and a white heart, thinning toward its
-- end, with `forks` smaller ones splitting off it
function lightning(random, x1, y1, x2, y2, width, alpha, palette, forks)
    local points = crooked(random, x1, y1, x2, y2)
    local layers = {
        { 7, palette[1], 0.28 }, { 3.2, palette[2], 0.85 }, { 1.2, { 1, 1, 0.97 }, 1 },
    }
    for _, layer in ipairs(layers) do
        local color = layer[2]
        love.graphics.setColor(color[1], color[2], color[3], layer[3] * alpha)
        for i = 2, #points do
            local thick = math.max(0.6, layer[1] * width * (1 - 0.75 * (i - 1) / #points))
            love.graphics.setLineWidth(thick)
            love.graphics.line(points[i - 1][1], points[i - 1][2], points[i][1], points[i][2])
            love.graphics.circle("fill", points[i][1], points[i][2], thick / 2, 8)   -- round the joints
        end
    end
    local length = math.sqrt((x2 - x1)^2 + (y2 - y1)^2)
    for fork = 1, forks do
        local at = points[math.floor(#points * (0.25 + 0.22 * fork))]
        local a = math.atan2(y2 - y1, x2 - x1) + (fork % 2 == 0 and 1 or -1) * (0.5 + random:random() * 0.6)
        local reach = length * (0.22 + 0.18 * random:random())
        lightning(random, at[1], at[2], at[1] + math.cos(a) * reach, at[2] + math.sin(a) * reach,
            width * 0.55, alpha * 0.85, palette, 0)
    end
    love.graphics.setLineWidth(1)
end

-- Under everyone: how far the slam will reach, and the lightning it throws out
function Staff.drawGround()
    local hold = Staff.equipped() and player.staffHold
    local palette = colors()
    if hold and hold >= SLOW_AFTER then
        local mods = Skills.mods(player, "basic")
        local which = tier(hold)
        -- a circle growing from the Wizard's feet to the weak reach, then to the full one
        local radius
        if which == 0 then
            radius = SLAMS[1].radius * hold / CHARGE_TIME
        else
            radius = SLAMS[1].radius
                + (SLAMS[2].radius - SLAMS[1].radius) * math.min(1, (hold - CHARGE_TIME) / (FULL_TIME - CHARGE_TIME))
        end
        radius = radius * mods.area
        local pulse = which == 2 and 0.8 + 0.2 * math.sin(love.timer.getTime() * 14) or 0.55
        ring(player.x, player.y, radius, which == 2 and 9 or 6, which == 2 and 0.22 or 0.12, palette, pulse)
    end
    if slam and slam.age >= DROP_TIME then
        local t = (slam.age - DROP_TIME) / (SLAM_TIME - DROP_TIME)
        local grown = math.min(1, (slam.age - DROP_TIME) / SPREAD_TIME)
        local arcs = slam.tier == 2 and 9 or 6
        local flicker = math.floor(love.timer.getTime() * 22)     -- a new shape each flicker
        for i = 1, arcs do      -- lightning crawling out over the ground from the staff
            local random = love.math.newRandomGenerator(flicker * 31 + i)
            local a = i * 2 * math.pi / arcs + i * i * 0.37 + (random:random() - 0.5) * 0.3
            local d = slam.radius * grown * (0.7 + 0.3 * random:random())
            lightning(random, slam.x, slam.y + 10, slam.x + math.cos(a) * d, slam.y + math.sin(a) * d,
                slam.tier == 2 and 1 or 0.75, 1 - t * t, palette, 2)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

local function drawBar(hold)
    local w, h = 40, 6
    local x, y = player.x - w / 2, player.y + 28
    love.graphics.setColor(0, 0, 0, 0.75)
    love.graphics.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
    love.graphics.setColor(C.BOW_COLORS[tier(hold) + 1])
    love.graphics.rectangle("fill", x, y, w * math.min(1, hold / FULL_TIME), h)
    love.graphics.setColor(1, 1, 1, 0.9)
    local mark = x + w * CHARGE_TIME / FULL_TIME
    love.graphics.line(mark, y - 2, mark, y + h + 2)
end

-- Over the Wizard: magic gathering at the staff's head, and the shockwave
function Staff.draw()
    local palette = colors()
    local hold = Staff.equipped() and player.staffHold
    if hold and hold >= SLOW_AFTER then
        local x, y = staffHead()
        local p = math.min(1, hold / FULL_TIME)
        local t = love.timer.getTime()
        for i = 1, 14 do        -- motes streaming into it
            local run = (t * (1.4 + i % 3 * 0.4) + i * 0.618) % 1
            local a = i * 2.4
            local d = (20 + 26 * p) * (1 - run)
            love.graphics.setColor(palette[3][1], palette[3][2], palette[3][3], run)
            love.graphics.circle("fill", x + math.cos(a) * d, y + math.sin(a) * d, 1 + 1.6 * run, 8)
        end
        ring(x, y, 5 + 9 * p, 5 + 7 * p, 0.5, palette, 0.9)
        drawBar(hold)
    end
    if slam and slam.age >= DROP_TIME then
        local since = slam.age - DROP_TIME
        local grown = 1 - (1 - math.min(1, since / SPREAD_TIME)) ^ 2
        local fade = math.max(0, math.min(1, (SLAM_TIME - slam.age) / 0.25))
        local full = slam.tier == 2
        ring(slam.x, slam.y, math.max(10, slam.radius * grown), full and 20 or 13, full and 0.28 or 0.15,
            palette, fade)
        if full then        -- a second wave close behind
            local behind = 1 - (1 - math.max(0, math.min(1, (since - 0.07) / SPREAD_TIME))) ^ 2
            if behind > 0 then ring(slam.x, slam.y, slam.radius * 0.66 * behind + 4, 11, 0, palette, fade * 0.85) end
        end
        for i = 1, full and 30 or 16 do     -- sparks thrown up off the edge
            local a = i * 2.39996
            local d = slam.radius * grown * (0.85 + 0.2 * (i % 3) / 2)
            local rise = math.max(0, math.sin(math.min(1, since / 0.35) * math.pi)) * (10 + i % 5 * 6)
            local color = palette[2 + i % 2]
            love.graphics.setColor(color[1], color[2], color[3], fade)
            love.graphics.rectangle("fill", slam.x + math.cos(a) * d - 2, slam.y + math.sin(a) * d - rise - 2, 4, 4)
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- The Wizard's orb in flight (main.lua moves it)
function Staff.drawOrb(b)
    local palette = colors()
    local t = love.timer.getTime()
    local c, s = math.cos(b.angle), math.sin(b.angle)
    for i = 4, 1, -1 do         -- the tail
        local wave = math.sin(t * 22 - i * 1.4) * i * 0.9
        local color = palette[i > 2 and 1 or 2]
        love.graphics.setColor(color[1], color[2], color[3], 0.8 - i * 0.14)
        love.graphics.circle("fill", b.x - c * i * 6 - s * wave, b.y - s * i * 6 + c * wave, 6.5 - i, 10)
    end
    ring(b.x, b.y, 10, 7, 0.9, palette, 1)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.circle("fill", b.x, b.y, 3.5, 10)
end

-- What is under way for one hero (see heroes.lua)
function Staff.export()
    return { slam }
end

function Staff.import(s)
    slam = s[1]
end

function Staff.fresh()
    return {}
end

return Staff
