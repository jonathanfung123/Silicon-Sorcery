-- Waves on a walled map. Instead of walking in from the sides, a wave is summoned up
-- out of the ground around the hero farthest along, as many as the board holds. They
-- stroll about where they rose until one is on a hero's screen with a clear view between
-- them, is hurt, or has waited long enough. The next wave comes once the board is clear,
-- until the round's monsters are used up.
-- Uses the globals `enemies`, `spawnQueue`, `levelQueue`, `toSpawn` and `player` from
-- main.lua.

local C = require 'constants'
local Heroes = require 'heroes'
local World = require 'world'
local Nav = require 'nav'
local Collide = require 'collide'
local Enemies = require 'enemies'
local Anim = require 'anim'
local Desert = require 'desert'
local Sfx = require 'sfx'

local Horde = {}

local STAGGER = 0.04            -- seconds between one starting to rise and the next
local SPACING = 40              -- how finely the area is searched for places
local EDGE = 48

local rising = {}               -- { e, t }: summoned, but not yet out of the ground
local opening = true            -- the round's first wave is still to come

function Horde.reset()
    rising, opening = {}, true
end

local function slots(kind)
    return C.ENEMY_TYPES[kind].slots or 1
end

Enemies.pending = function()        -- those still rising hold their places on the board
    local used = 0
    for _, r in ipairs(rising) do used = used + slots(r.e.kind) end
    return used
end

--
-- Where they come up
--

local function heroDistance(x, y)
    local best = math.huge
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        if not hero.down then best = math.min(best, math.sqrt((hero.x - x) ^ 2 + (hero.y - y) ^ 2)) end
    end
    return best
end

-- Which cells of the area's grid can be got to from a hero once the thorns in the way
-- are cut through
local function reach()
    local STEP = 32
    local cols = math.floor((World.right - World.left) / STEP)
    local rows = math.floor(World.height / STEP)
    local seen, queue = {}, {}
    local function visit(c, r)
        local k = r * cols + c
        if c < 0 or r < 0 or c >= cols or r >= rows or seen[k] then return end
        if Collide.freeBeyondThorns(World.left + c * STEP + 16, r * STEP + 16, 14) then
            seen[k] = true
            queue[#queue + 1] = { c, r }
        end
    end
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        local c, r = math.floor((hero.x - World.left) / STEP), math.floor(hero.y / STEP)
        for dc = -1, 1 do
            for dr = -1, 1 do visit(c + dc, r + dr) end
        end
    end
    local head = 1
    while queue[head] do
        local c, r = queue[head][1], queue[head][2]
        head = head + 1
        visit(c + 1, r) visit(c - 1, r) visit(c, r + 1) visit(c, r - 1)
    end
    return function(x, y)
        local c, r = math.floor((x - World.left) / STEP), math.floor(y / STEP)
        return seen[r * cols + c] == true
    end
end

-- Open, dry places all over the area that can be got to
local function places()
    local reached = reach()
    local list = {}
    for x = World.left + EDGE, World.right - EDGE, SPACING do
        for y = EDGE, World.height - EDGE, SPACING do
            local px, py = x + math.random(-14, 14), y + math.random(-14, 14)
            if Collide.free(px, py, 18) and not Collide.inWater(px, py) and reached(px, py) then
                list[#list + 1] = { x = px, y = py, far = heroDistance(px, py) }
            end
        end
    end
    return list
end

-- The standing hero farthest along the way, whom waves come up around
local function leader()
    local best
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        if not hero.down and (not best or hero.x > best.x) then best = hero end
    end
    return best or player
end

-- Gives each monster of a wave a place of its own at random. The round's first (`search`)
-- is strewn over the area from its middle to the way out; later ones come up close to the
-- leading hero and mostly ahead. Either way there is no doubling back for them.
local function arrange(wave, search)
    local all = places()
    local lead = leader()
    -- wider and wider looks, should there not be room close by
    local looks = {
        { behind = C.SPAWN_BEHIND, wide = 1, near = C.SPAWN_NEAR },
        { behind = math.huge, wide = 1, near = C.SPAWN_NEAR },
        { behind = math.huge, wide = 1.6, near = C.SPAWN_NEAR },
        { behind = math.huge, wide = math.huge, near = 0 },
    }
    local spacing = C.SPAWN_APART
    if search then
        local middle = (World.left + World.right) / 2
        looks = {
            { behind = math.huge, wide = math.huge, near = C.SEARCH_NEAR, from = middle },
            { behind = math.huge, wide = math.huge, near = C.SPAWN_NEAR, from = middle },
            { behind = math.huge, wide = math.huge, near = C.SPAWN_NEAR },
            { behind = math.huge, wide = math.huge, near = 0 },
        }
        spacing = C.SEARCH_APART
    end
    local chosen = {}
    local function apart(p)
        for _, q in ipairs(chosen) do
            if (p.x - q.x) ^ 2 + (p.y - q.y) ^ 2 < spacing ^ 2 then return false end
        end
        return true
    end
    for _, e in ipairs(wave) do
        local room, found = math.min(e.radius, 40), nil
        for _, look in ipairs(looks) do
            local fit = {}
            for _, p in ipairs(all) do
                if p.far >= look.near and p.x >= lead.x - look.behind and p.x >= (look.from or 0)
                    and math.abs(p.x - lead.x) <= C.SPAWN_FAR_X * look.wide
                    and math.abs(p.y - lead.y) <= C.SPAWN_FAR_Y * look.wide
                    and apart(p) and Collide.free(p.x, p.y, room) then
                    fit[#fit + 1] = p
                end
            end
            if #fit > 0 then
                found = fit[math.random(#fit)]
                break
            end
        end
        if not found and search then spacing = C.SPAWN_APART end    -- a crowded area
        if found then
            chosen[#chosen + 1] = found
            e.x, e.y = found.x, found.y
            e.settledX, e.settledY = e.x, e.y   -- stays there, even beyond a barrier
        else
            e.x, e.y = World.spawnPoint(e.radius)
        end
    end
end

-- Takes as much of the round's queue as the board has room for, and starts it rising
local function summonWave()
    local free = C.MAX_ON_BOARD - Enemies.slotsUsed()
    local wave, left = {}, toSpawn
    while left > 0 do
        local kind = spawnQueue[#spawnQueue] or "grunt"
        if kind == "boss" or slots(kind) > free then break end
        free, left = free - slots(kind), left - 1
        table.remove(spawnQueue)
        local before = #enemies
        Enemies.spawn(kind, 0, 0, table.remove(levelQueue))
        if #enemies > before then
            wave[#wave + 1] = table.remove(enemies)
        else
            toSpawn = toSpawn - 1       -- it keeps itself underground (a sand worm)
        end
    end
    if #wave == 0 then return end
    arrange(wave, opening)
    for i, e in ipairs(wave) do
        e.asleep = true
        e.huntAfter = opening and C.SEARCH_HUNT_AFTER or C.HUNT_AFTER
        e.homeX, e.homeY = e.x, e.y
        e.rest = math.random() * 1.5            -- so they don't all set off together
        Anim.update(e, 0, player.x)
        rising[i] = { e = e, t = -(i - 1) * STAGGER }
    end
    opening = false
    Sfx.play("rumble")
end

--
-- A level made once
--

-- Monsters put where a level wants them, standing about asleep until one is seen or hurt,
-- with nothing summoned later. `plan` is a list of { from, to, kind, n }: n monsters of a
-- kind placed between those shares of the area's width, left to right, none near where the
-- heroes start. Returns how many were placed.
function Horde.populate(plan)
    -- a hand-laid level says exactly where each one stands
    local map = World.map()
    local fixed = map and map.spawns and map.spawns(round)
    if fixed and #fixed > 0 then
        local lead, placed = leader(), 0
        for _, spot in ipairs(fixed) do
            local before = #enemies
            Enemies.spawn(spot.kind, 0, 0, 1)
            if #enemies > before then
                local e = table.remove(enemies)
                e.x, e.y = spot.x, spot.y
                e.settledX, e.settledY = e.x, e.y
                e.asleep, e.huntAfter = true, math.huge
                e.homeX, e.homeY = e.x, e.y
                e.rest = math.random() * 1.5
                Anim.update(e, 0, lead.x)
                table.insert(enemies, e)
                placed = placed + 1
            end
        end
        return placed
    end
    local all = places()
    local lead = leader()
    local chosen, placed = {}, 0
    local function apart(p)
        for _, q in ipairs(chosen) do
            if (p.x - q.x) ^ 2 + (p.y - q.y) ^ 2 < 110 ^ 2 then return false end
        end
        return true
    end
    for _, group in ipairs(plan) do
        for _ = 1, group.n do
            local before = #enemies
            Enemies.spawn(group.kind, 0, 0, group.level or 1)
            if #enemies > before then
                local e = table.remove(enemies)
                local room = math.min(e.radius, 40)
                local found
                -- wider and wider looks, should the stretch be crowded
                for _, slack in ipairs({ 0, 0.08, 0.2, 1 }) do
                    local lo = World.left + (World.right - World.left) * (group.from - slack)
                    local hi = World.left + (World.right - World.left) * (group.to + slack)
                    local fit = {}
                    for _, p in ipairs(all) do
                        if p.x >= lo and p.x <= hi and p.far >= 260 and apart(p) and Collide.free(p.x, p.y, room) then
                            fit[#fit + 1] = p
                        end
                    end
                    if #fit > 0 then found = fit[math.random(#fit)] break end
                end
                if found then
                    chosen[#chosen + 1] = found
                    e.x, e.y = found.x, found.y
                    e.settledX, e.settledY = e.x, e.y
                    e.asleep, e.huntAfter = true, math.huge
                    e.homeX, e.homeY = e.x, e.y
                    e.rest = math.random() * 1.5
                    Anim.update(e, 0, lead.x)
                    table.insert(enemies, e)
                    placed = placed + 1
                end
            end
        end
    end
    return placed
end

--
-- Each step of a fight
--

-- Whether some hero has it on their screen with nothing in between but perhaps thorns,
-- which are no cover. Whichever of the two stands higher can see over the cliff.
local function spotted(e)
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        if not hero.down and World.onScreen(hero, e.x, e.y)
            and (World.spies(e.x, e.y, hero.x, hero.y) or World.spies(hero.x, hero.y, e.x, e.y)) then
            return true
        end
    end
    return false
end

local function wake(dt)
    for _, e in ipairs(enemies) do
        if e.asleep then
            e.waited = (e.waited or 0) + dt     -- one that has been passed by comes after them
            if e.waited >= (e.huntAfter or C.HUNT_AFTER) or e.enemy_hp < e.maxHp or e.slowTimer > 0 or (e.stunTimer or 0) > 0
                or e.burnTime or spotted(e) then
                e.asleep, e.goalX = false, nil
            end
        end
    end
end

-- Somewhere near home that can be walked to in a straight line
local function stroll(e)
    local a, d = math.random() * 2 * math.pi, math.random(40, C.WANDER_RANGE)
    local x, y = e.homeX + math.cos(a) * d, e.homeY + math.sin(a) * d
    local room = World.footprint(e)
    if x < World.left + room or x > World.right - room or y < room or y > World.height - room then return end
    if not Collide.free(x, y, room) or Collide.inWater(x, y) then return end
    if not (Nav.clear(e.x, e.y, x, y, e.radius * 0.7) and Nav.dry(e.x, e.y, x, y)) then return end
    return x, y
end

-- One step of a monster that hasn't seen anyone: walk a little, stand a little
function Horde.wander(e, dt)
    if e.rest > 0 then
        e.rest = e.rest - dt
        return
    end
    local speed = math.max(C.WANDER_MIN_SPEED, e.speed * C.WANDER_SPEED)
    if not e.goalX then
        e.goalX, e.goalY = stroll(e)
        if not e.goalX then
            e.rest = 0.3
            return
        end
        -- given up on if something (the others, say) keeps it from getting there
        e.patience = math.sqrt((e.goalX - e.x) ^ 2 + (e.goalY - e.y) ^ 2) / speed + 1
    end
    local dx, dy = e.goalX - e.x, e.goalY - e.y
    local d = math.sqrt(dx * dx + dy * dy)
    e.patience = e.patience - dt
    if d < 4 or e.patience <= 0 then
        e.goalX = nil
        e.rest = 0.5 + math.random() * 2
        return
    end
    e.x = e.x + dx / d * speed * dt
    e.y = e.y + dy / d * speed * dt
end

-- True with nothing left on the board but perhaps the boss
local function cleared()
    for _, e in ipairs(enemies) do
        if e.kind ~= "boss" and not e.fixed and not e.fromBoss then return false end
    end
    return Desert.burrowed() == 0
end

-- Whether nothing is still rising from the ground
function Horde.settled()
    return #rising == 0
end

function Horde.update(dt)
    if toSpawn <= 0 then rising = {} end        -- the round was called off
    local i = 1
    while i <= #rising do
        local r = rising[i]
        r.t = r.t + dt
        if r.t >= C.RISE_TIME then
            table.remove(rising, i)
            table.insert(enemies, r.e)
            toSpawn = toSpawn - 1               -- counted as still to come until now
        else
            i = i + 1
        end
    end
    wake(dt)
    if #rising == 0 and toSpawn > 0 and cleared() then summonWave() end
end

--
-- Leaping thorns
--

-- Where a monster at its present spot would come down, leaping toward (dx, dy), if it is
-- up against a thicket with clear ground beyond it; otherwise nil
local function landing(e, dx, dy)
    local room = World.footprint(e)
    if not Collide.vineAt(e.x + dx * 12, e.y + dy * 12, room) then return end
    for d = 20, C.LEAP_REACH, 8 do
        local x, y = e.x + dx * d, e.y + dy * d
        -- nothing but thorns may be jumped: not walls, trees, cliffs or a shut gate
        if not Collide.freeBeyondThorns(x, y, room * 0.7) then return end
        if Collide.free(x, y, room) then
            if x < World.left + room or x > World.right - room or y < room or y > World.height - room
                or Collide.height(x, y) ~= Collide.height(e.x, e.y) then
                return
            end
            return x, y, d
        end
    end
end

-- Carries a leap on by one step, if `e` is in one
function Horde.fly(e, dt)
    local leap = e.leap
    if not leap then return false end
    leap.t = leap.t + dt
    local p = math.min(1, leap.t / leap.time)
    e.x, e.y = leap.x0 + (leap.x1 - leap.x0) * p, leap.y0 + (leap.y1 - leap.y0) * p
    e.settledX, e.settledY = e.x, e.y           -- over the thorns, not stopped by them
    e.knock = nil
    if p >= 1 then
        e.leap, e.leapRest = nil, C.LEAP_REST
    end
    return true
end

-- Starts a monster after `target` over the thorns in its way. True if it took off.
function Horde.leap(e, dt, target)
    if not World.big or e.kind == "bat" or e.kind == "boss" or e.kind == "worm" then return false end
    if (e.leapRest or 0) > 0 then
        e.leapRest = e.leapRest - dt
        return false
    end
    -- the way it means to walk: straight at its target, or round what can't be leapt
    local dx, dy = target.x - e.x, target.y - e.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d == 0 then return false end
    dx, dy = dx / d, dy / d
    local x, y, far = landing(e, dx, dy)
    if not x then
        local nx, ny = Nav.direction(e.x, e.y, e.radius)
        if nx then x, y, far = landing(e, nx, ny) end
    end
    if not x then return false end
    e.leap = { x0 = e.x, y0 = e.y, x1 = x, y1 = y, t = 0, time = C.LEAP_TIME + far / 600 }
    return true
end

--
-- Drawing (looks only)
--

local TINT = { 0.72, 0.38, 1 }

local function progress(t, from, to)
    return math.max(0, math.min(1, (t - from) / (to - from)))
end

local function fade(r)
    return progress(r.t, 0, 0.2) * (1 - 0.6 * progress(r.t, C.RISE_TIME - 0.25, C.RISE_TIME))
end

-- The magic circles on the ground, as in the summoning of a hero
function Horde.drawGround()
    local clock = love.timer.getTime()
    for _, r in ipairs(rising) do
        local e, alpha = r.e, fade(r)
        local size = (e.radius + 14) * progress(r.t, 0, 0.35)
        if size > 0 then
            love.graphics.push()
            love.graphics.translate(e.x, e.y + e.radius * 0.8)
            love.graphics.scale(1, 0.42)
            love.graphics.setColor(0.12, 0.05, 0.18, 0.5 * alpha)
            love.graphics.circle("fill", 0, 0, size)
            love.graphics.setColor(TINT[1], TINT[2], TINT[3], alpha)
            love.graphics.setLineWidth(3)
            love.graphics.circle("line", 0, 0, size)
            love.graphics.setLineWidth(1.5)
            love.graphics.circle("line", 0, 0, size * 0.82)
            for turn = 0, 1 do                      -- two triangles make the star
                local points = {}
                for k = 0, 2 do
                    local a = clock * 0.8 + turn * math.pi / 3 + k * 2 * math.pi / 3
                    points[#points + 1] = math.cos(a) * size * 0.82
                    points[#points + 1] = math.sin(a) * size * 0.82
                end
                love.graphics.polygon("line", points)
            end
            for k = 0, 7 do                         -- runes going round the other way
                local a = -clock * 1.4 + k * math.pi / 4
                love.graphics.rectangle("fill", math.cos(a) * size * 0.92 - 2, math.sin(a) * size * 0.92 - 2, 4, 4)
            end
            love.graphics.setLineWidth(1)
            love.graphics.pop()
        end
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- One monster coming up: a shaft of light, rising sparks, and as much of it as is out
local function drawRising(r, drawBody)
    local e, alpha, clock = r.e, fade(r), love.timer.getTime()
    local foot = e.y + e.radius * 0.8
    local width, height = e.radius * 1.8, e.radius * 4
    love.graphics.setColor(TINT[1], TINT[2], TINT[3], 0.16 * alpha)
    love.graphics.rectangle("fill", e.x - width / 2, foot - height, width, height)
    love.graphics.rectangle("fill", e.x - width / 4, foot - height, width / 2, height)

    local up = progress(r.t, 0.3, C.RISE_TIME)
    if up > 0 then
        -- cut off at the ground, so it seems to climb out of it
        local x1, y1 = love.graphics.transformPoint(e.x - e.radius * 4, foot - e.radius * 6)
        local x2, y2 = love.graphics.transformPoint(e.x + e.radius * 4, foot + e.radius * 0.3)
        local sx, sy, sw, sh = love.graphics.getScissor()
        love.graphics.intersectScissor(x1, y1, math.max(0, x2 - x1), math.max(0, y2 - y1))
        love.graphics.push()
        love.graphics.translate(math.sin(clock * 40 + e.x) * (1 - up) * 2, (1 - up) * e.radius * 2.6)
        love.graphics.setColor(1, 1, 1, 1)
        drawBody(e)
        love.graphics.pop()
        love.graphics.setScissor(sx, sy, sw, sh)
    end

    for i = 1, 6 do
        local run = (clock * (0.9 + (i % 3) * 0.2) + i * 0.618) % 1
        love.graphics.setColor(TINT[1], TINT[2], TINT[3], alpha * (1 - run))
        love.graphics.rectangle("fill", e.x + math.sin(i * 12.9 + e.x) * width * 0.6, foot - run * height, 3, 3)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

-- Adds those rising to the list of things drawn in order of depth
function Horde.standing(list, drawBody)
    for _, r in ipairs(rising) do
        if r.t > 0 then
            list[#list + 1] = { y = r.e.y + r.e.radius, what = r, draw = function(which) drawRising(which, drawBody) end }
        end
    end
end

return Horde
