-- The size of the map being fought on, the camera over it and what follows from the two.
-- Most maps are one screen. A walled map (the forest) is bigger: the camera follows the
-- first hero, walkers are stopped by its solids and monsters find their way round them.
--
-- Nothing in the fight may depend on the camera. "Seen" means near enough to some
-- hero to be on their screen, worked out from where the heroes are.
-- Uses the globals `player`, `enemies`, `screenWidth` and `screenHeight` from main.lua.

local Collide = require 'collide'
local Nav = require 'nav'
local Heroes = require 'heroes'

-- Every blow cuts thorns this much further out than it hits (kept here: constants.lua needs
-- this module, through boss.lua)
local THORN_CUT_REACH = 14

local World = {}

local VIEW_W, VIEW_H = 800, 600
local WATER_MULT = 0.5          -- how fast you wade
local JUMP = 60                 -- a move longer than this in one step is a teleport

World.width, World.height = VIEW_W, VIEW_H
World.big = false
-- the part of the map being fought on: monsters come and go within it
World.left, World.right = 0, VIEW_W

local map                       -- the walled map loaded, or nil
local golems                    -- from main.lua: the list of the current hero's golems

function World.setup(deps)
    golems = deps.golems
end

-- `source` is a walled map's module (see forest.lua), or nil for a one screen map.
-- A walled map is a chain of areas, and `round` says which one the fight is in.
function World.load(source, round)
    Collide.clear()
    map = source
    World.big = source ~= nil
    World.width, World.height = VIEW_W, VIEW_H
    World.left, World.right = 0, VIEW_W
    if source then
        source.build()
        World.width, World.height = source.width, source.height
        World.left, World.right = source.area(round)
        Nav.load(World.left, World.right - World.left, World.height)
    end
end

function World.map()
    return map
end

-- Where a hero stands on arriving in this round's area
function World.start(round)
    if map then return map.start(round) end
    return VIEW_W / 2, VIEW_H / 2
end

-- The camera glides after its hero rather than being bolted to them, so a knockback or a
-- dash doesn't jerk the whole screen: each second it closes all but e^-CAMERA_CATCHUP of
-- the gap. A jump bigger than SNAP (a new round, a partner taking over) cuts straight there.
local CAMERA_CATCHUP = 12
local SNAP = 300
local cam                           -- { x, y, t }: where it is, and when it got there

-- The top left corner of what is on this computer's screen: centred on its own hero, or
-- the partner while that one is down. For drawing and aiming only, since it differs from
-- one computer to the other; anything in the fight uses World.view.
function World.camera()
    if not World.big then
        cam = nil
        return 0, 0
    end
    local mine = World.localHero and World.localHero() or 1
    local hero = Heroes.get(mine) or player
    local other = Heroes.get(3 - mine)
    if hero.down and other and not other.down then hero = other end
    local x = math.max(0, math.min(World.width - VIEW_W, hero.x - VIEW_W / 2))
    local y = math.max(0, math.min(World.height - VIEW_H, hero.y - VIEW_H / 2))
    local now = love.timer.getTime()
    if not cam or math.abs(x - cam.x) > SNAP or math.abs(y - cam.y) > SNAP then
        cam = { x = x, y = y, t = now }
    elseif now > cam.t then
        local k = 1 - math.exp(-CAMERA_CATCHUP * math.min(0.1, now - cam.t))
        cam.x, cam.y, cam.t = cam.x + (x - cam.x) * k, cam.y + (y - cam.y) * k, now
    end
    local cx, cy = cam.x, cam.y
    -- a scene may take the camera elsewhere for a moment (see bossentrance.lua)
    if World.focus then
        local fx, fy, k = World.focus()
        if fx then
            cx = cx + (math.max(0, math.min(World.width - VIEW_W, fx - VIEW_W / 2)) - cx) * k
            cy = cy + (math.max(0, math.min(World.height - VIEW_H, fy - VIEW_H / 2)) - cy) * k
        end
    end
    return math.floor(cx + 0.5), math.floor(cy + 0.5)
end

-- The screen's corner when it is centred on this hero
local function viewOf(hero)
    return math.max(0, math.min(World.width - VIEW_W, hero.x - VIEW_W / 2)),
           math.max(0, math.min(World.height - VIEW_H, hero.y - VIEW_H / 2))
end

-- The same corner for a screen centred on this hero, the same on both computers
function World.view(hero) return viewOf(hero) end

-- Moves the drawing so that map coordinates land where the camera has them
function World.attach()
    local x, y = World.camera()
    love.graphics.translate(-x, -y)
end

-- Whether (x, y) is on some hero's screen, at least `inset` pixels in from its edges
-- (a negative inset reaches beyond them)
function World.seen(x, y, inset)
    inset = inset or 0
    if not World.big then
        return x >= inset and x <= VIEW_W - inset and y >= inset and y <= VIEW_H - inset
    end
    for n = 1, Heroes.count() do
        local left, top = viewOf(Heroes.get(n))
        if x >= left + inset and x <= left + VIEW_W - inset and y >= top + inset and y <= top + VIEW_H - inset then
            return true
        end
    end
    return false
end

-- One blow to the first thorn thicket met looking from (x, y) along `angle`. Returns
-- where it landed, or nil if something else, or nothing, is met first.
function World.burn(x, y, angle, range)
    if not World.big then return end
    local dx, dy = math.cos(angle) * range, math.sin(angle) * range
    local t, solid = Collide.ray(x, y, x + dx, y + dy, 0, Collide.level(x, y), true)
    if not (solid and solid.class == "vine") then return end
    Collide.strike(solid, World.weight())
    return x + dx * t, y + dy * t
end

-- Whether a thorn thicket is at (x, y)
function World.thornAt(x, y)
    return World.big and Collide.vineAt(x, y, 0) or false
end

-- A heavy or charged blow: every thorn thicket it reaches is shattered at once
function World.crush(x, y, radius)
    if World.big then Collide.strikeArea(x, y, radius, math.huge) end
    if World.onCut then World.onCut(x, y, radius) end
end

-- Whether water is what is seen at (x, y), where that differs from where one can wade
function World.surface(x, y)
    if map and map.surface then return map.surface(x, y) end
    return Collide.inWater(x, y)
end

-- Whether (x, y) is within a bridge's deck
function World.onBridge(x, y)
    return map ~= nil and map.onBridge ~= nil and map.onBridge(x, y)
end

-- Where there is water under a bridge
function World.underBridge(x, y)
    return map ~= nil and map.underBridge ~= nil and map.underBridge(x, y)
end

-- Whether a swimmer is under a bridge, rather than on it or in the open
function World.beneath(a)
    return a.wet == true and World.underBridge(a.x, a.y + 7)
end

-- Whether (x, y) is on this hero's screen
function World.onScreen(hero, x, y)
    if not World.big then return World.seen(x, y) end
    local left, top = viewOf(hero)
    return x >= left and x <= left + VIEW_W and y >= top and y <= top + VIEW_H
end

-- For a hero up against thorns, which way is away from them; otherwise nil
function World.pricked(hero, reach)
    if World.big then return Collide.thorns(hero.x, hero.y, World.heroRadius(hero) + reach) end
end

-- Kept on the map
function World.clamp(x, y, radius)
    radius = radius or 0
    return math.max(radius, math.min(World.width - radius, x)),
           math.max(radius, math.min(World.height - radius, y))
end

-- A spot on open ground as near (x, y) as can be, and one that can be walked to. A
-- point of this area stays in it: nothing may be left beyond a shut gate.
function World.open(x, y, radius)
    x, y = World.clamp(x, y, radius)
    if not World.big then return x, y end
    local here = x >= World.left and x <= World.right
    local function good(tx, ty)
        if not Collide.free(tx, ty, radius - 0.5) then return false end
        if here and (tx < World.left + radius or tx > World.right - radius) then return false end
        return not here or Nav.reachable(tx, ty, radius)
    end
    local px, py = Collide.push(x, y, radius)
    if good(px, py) then return World.clamp(px, py, radius) end
    for ring = 1, 30 do
        for i = 0, 15 do
            local a = i * math.pi / 8
            local tx, ty = World.clamp(x + math.cos(a) * ring * 24, y + math.sin(a) * ring * 24, radius)
            if good(tx, ty) then return tx, ty end
        end
    end
    return px, py
end

-- Where a monster of this radius comes into a walled map: open ground of this area
-- just off a hero's screen, from which that hero can be reached
function World.spawnPoint(radius)
    local standing = {}
    for n = 1, Heroes.count() do
        if not Heroes.get(n).down then standing[#standing + 1] = Heroes.get(n) end
    end
    local hero = standing[math.random(#standing)] or player
    local room = math.min(radius, 40)
    local function fits(x, y)
        return x >= World.left + radius and x <= World.right - radius and y >= radius and y <= World.height - radius
            and Collide.free(x, y, room) and Nav.reachable(x, y, radius)
    end
    for attempt = 1, 50 do
        local left, top = viewOf(hero)
        local margin = radius + 14 + (attempt > 25 and math.random(0, 400) or 0)
        local side, x, y = math.random(1, 4), nil, nil
        if side == 1 then x, y = left + math.random(0, VIEW_W), top - margin
        elseif side == 2 then x, y = left + math.random(0, VIEW_W), top + VIEW_H + margin
        elseif side == 3 then x, y = left - margin, top + math.random(0, VIEW_H)
        else x, y = left + VIEW_W + margin, top + math.random(0, VIEW_H) end
        if fits(x, y) and not World.seen(x, y, -radius) then return x, y end
    end
    -- a small area may be all in view: out of the trees, as far from the hero as can be
    local best, bx, by = -1, nil, nil
    for _ = 1, 80 do
        local x, y = math.random(World.left, World.right), math.random(0, World.height)
        if fits(x, y) then
            local d = (x - hero.x) ^ 2 + (y - hero.y) ^ 2
            if d > best then best, bx, by = d, x, y end
        end
    end
    if bx then return bx, by end
    return World.open(hero.x, hero.y - 200, radius)
end

-- Moves a walker from where it last settled to where it now wants to be, stopped by
-- walls and slowed by water
local function settle(a, radius, wade)
    local fromX, fromY = a.settledX, a.settledY
    if not fromX or (a.x - fromX) ^ 2 + (a.y - fromY) ^ 2 > JUMP * JUMP then
        a.x, a.y = World.open(a.x, a.y, radius)             -- new, or it jumped there
    else
        local tx, ty = a.x, a.y
        local swimming = a.wet == true          -- a swimmer goes under bridges, rails and all
        if wade and (Collide.inWater(fromX, fromY + radius * 0.5)
            or (swimming and World.underBridge(fromX, fromY + radius * 0.5))) then
            tx, ty = fromX + (tx - fromX) * WATER_MULT, fromY + (ty - fromY) * WATER_MULT
        end
        a.x, a.y = World.clamp(Collide.move(fromX, fromY, tx, ty, radius, a.warden ~= nil, swimming))  -- he tramples thorns
    end
    a.settledX, a.settledY = a.x, a.y
end

-- A hero's footprint is smaller than their picture
function World.heroRadius(hero)
    return math.min(14, hero.radius or 14)
end

-- The ground a monster takes up: a little less than its picture, and no wider than
-- the gaps in a map allow
function World.footprint(e)
    return math.min(e.radius * 0.85, 38)
end

-- After anything has moved heroes, monsters or golems: put them where the map allows
function World.settle()
    if not World.big then return end
    Heroes.each(function()
        settle(player, World.heroRadius(player), not player.dashing)
        for _, g in ipairs(golems()) do settle(g, g.radius * 0.7, true) end
    end)
    for _, e in ipairs(enemies) do
        if e.kind ~= "bat" and not e.leap and not e.fixed and not e.flies then settle(e, World.footprint(e), true) end
    end
end

-- Forgets where things were, as a new map begins
function World.unsettle()
    Heroes.each(function()
        player.settledX, player.settledY = nil, nil
        for _, g in ipairs(golems()) do g.settledX, g.settledY = nil, nil end
    end)
end

-- Once a fight step, before monsters move
function World.step()
    if not World.big then return end
    local targets = {}
    for n = 1, Heroes.count() do
        local hero = Heroes.get(n)
        if not hero.down then targets[#targets + 1] = { hero.x, hero.y } end
    end
    Nav.update(targets)
end

-- A monster that can't walk straight at its target, or would have to wade far, takes
-- the way round. True if it did the moving.
function World.chase(e, target, speed, dt)
    if not World.big or e.kind == "bat" then return false end
    if e.wet and target.wet and Collide.ray(e.x, e.y, target.x, target.y, e.radius * 0.6, nil, true) == nil then
        return false            -- both swimming: nothing stops at rails
    end
    if Nav.clear(e.x, e.y, target.x, target.y, e.radius * 0.7) and Nav.dry(e.x, e.y, target.x, target.y) then
        -- by a rail, straight at them: curving in to flank would grind along it. Ranged
        -- monsters keep their own ways.
        if e.kind ~= "grunt" and e.kind ~= "tank" or not Nav.byRail(e.x, e.y, 56) then return false end
        local dx, dy = target.x - e.x, target.y - e.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= e.radius then return false end
        e.x, e.y = e.x + dx / d * speed * dt, e.y + dy / d * speed * dt
        return true
    end
    local dx, dy = Nav.direction(e.x, e.y, e.radius)
    if not dx then return false end
    e.x, e.y = e.x + dx * speed * dt, e.y + dy * speed * dt
    return true
end

-- How many blows' worth the hero whose turn it is deals to thorns (set by main.lua)
function World.weight()
    return World.heroWeight and World.heroWeight() or 1
end

-- Whether a shot has struck something. A vine it hits is damaged. A shot keeps the
-- height it was loosed from: from a hill it goes down over the cliff, from below it
-- breaks against the cliff face.
function World.shotStopped(shot)
    if not World.big then return false end
    if not shot.high then shot.high = Collide.level(shot.x, shot.y) end
    local solid = Collide.at(shot.x, shot.y, 3, shot.high, true)
    if not solid then return false end
    if shot.seed and solid.class == "vine" then return false end   -- the Warden's own go over them
    if shot.crush and solid.class == "vine" then        -- on through, taking all about it
        Collide.strikeArea(shot.x, shot.y, 14, math.huge)
        return false
    end
    -- thorns the Warden raised stand until a hero breaks them
    if not (solid.grown and not shot.owner) then
        Collide.strike(solid, shot.owner and World.weight() or 1)     -- a monster's shot is just a blow
    end
    return true
end

-- True if nothing stands between a look or a beam from (x1, y1) and (x2, y2)
function World.sight(x1, y1, x2, y2)
    return not World.big or Collide.ray(x1, y1, x2, y2, 0, Collide.level(x1, y1), true) == nil
end

-- The same, but looking through thorn thickets: what a monster can see to go after
function World.spies(x1, y1, x2, y2)
    return not World.big or Collide.ray(x1, y1, x2, y2, 0, Collide.level(x1, y1), true, true) == nil
end

-- Where a beam from (x1, y1) toward (x2, y2) ends: at the first thing that stops it
function World.beamEnd(x1, y1, x2, y2)
    if not World.big then return x2, y2 end
    local t = Collide.ray(x1, y1, x2, y2, 0, Collide.level(x1, y1), true)
    if not t then return x2, y2 end
    return x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
end

-- Whether a blow can pass between two: same height, or either on the stairs
function World.sameHeight(a, b)
    if not World.big then return true end
    if World.beneath(a) ~= World.beneath(b) then return false end     -- the deck is between them
    local one, two = Collide.height(a.x, a.y), Collide.height(b.x, b.y)
    return one == two or one == 0.5 or two == 0.5
end

-- A swing or blast reaching this far also strikes the vines there. `share` is the part of
-- the hero's blow it counts as (all of it if not given).
function World.cut(x, y, radius, share)
    if World.big then Collide.strikeArea(x, y, radius + THORN_CUT_REACH, World.weight() * (share or 1)) end
    if World.onCut then World.onCut(x, y, radius) end
end

return World
