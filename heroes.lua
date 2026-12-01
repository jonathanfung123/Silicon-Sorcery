-- The heroes in a run: one when playing alone, two online. Nearly all of the game is
-- written about "the player", the global `player`, so instead of passing heroes around,
-- whoever's turn it is becomes `player`, along with whatever each module keeps to itself
-- about them (a sword swing in flight, golems, a turret and so on).
--
-- A part with such state has:
--   export()     the state, as a list
--   import(s)    puts a list back
--   fresh()      the state of a hero who has done nothing yet, without side effects

local Heroes = {}

local parts = {}
local list = {}             -- { player, states }
local current = 1

function Heroes.register(part)
    table.insert(parts, part)
end

-- A new run, with one hero
function Heroes.setup(first)
    list = { { player = first, states = {} } }
    current = 1
    player = first
end

-- Another hero joins; the one whose turn it is stays
function Heroes.add(newcomer)
    local entry = { player = newcomer, states = {} }
    for i, part in ipairs(parts) do entry.states[i] = part.fresh() end
    table.insert(list, entry)
    return #list
end

-- Takes a hero out again (one who isn't having their turn)
function Heroes.remove(n)
    if n == current or not list[n] then return end
    table.remove(list, n)
    if current > n then current = current - 1 end
end

function Heroes.count()
    return #list
end

-- Whose turn it is
function Heroes.current()
    return current
end

function Heroes.get(n)
    return list[n] and list[n].player
end

-- Makes hero `n` the player
function Heroes.use(n)
    if n == current or not list[n] then return end
    local from, to = list[current], list[n]
    for i, part in ipairs(parts) do
        from.states[i] = part.export()
        part.import(to.states[i])
    end
    current = n
    player = to.player
end

-- Runs `fn` once as each hero, in the same order on both computers, then goes back
function Heroes.each(fn)
    local was = current
    for n = 1, #list do
        Heroes.use(n)
        fn(n)
    end
    Heroes.use(was)
end

--
-- Two heroes in one fight. With one hero all of these come to the same thing as before.
--

-- The standing hero closest to (x, y), passing over one hidden by Smoke Bomb unless
-- there is no one else
function Heroes.nearest(x, y)
    local best, bestD = nil, math.huge
    for n, entry in ipairs(list) do
        local p = entry.player
        if not p.down then
            local d = (p.x - x) ^ 2 + (p.y - y) ^ 2
            if (p.smokeTimer or 0) > 0 then d = d + 1e12 end
            if d < bestD then best, bestD = n, d end
        end
    end
    return best or 1
end

-- A monster at (x, y) turns to the nearest hero: they become `player` until the next
-- call, so call Heroes.use(1) when all the monsters have had their turn
function Heroes.target(x, y)
    if #list > 1 then Heroes.use(Heroes.nearest(x, y)) end
end

-- Runs `fn` as each standing hero. Stops early if it returns true.
function Heroes.standing(fn)
    local was = current
    for n = 1, #list do
        if not list[n].player.down then
            Heroes.use(n)
            if fn(n) then break end
        end
    end
    Heroes.use(was)
end

-- The first hero still standing: whose turn does what must happen only once a step
function Heroes.first()
    for n, entry in ipairs(list) do
        if not entry.player.down then return n end
    end
    return 1
end

-- Whether there are two to fight with: not alone, and nobody has left
function Heroes.partnered()
    for _, entry in ipairs(list) do
        if entry.player.gone then return false end
    end
    return #list > 1
end

function Heroes.anyStanding()
    for _, entry in ipairs(list) do
        if not entry.player.down and entry.player.hp > 0 then return true end
    end
    return false
end

return Heroes
