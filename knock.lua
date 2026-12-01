-- Knockback: whoever is hit slides away from the blow over a few steps, so it can be
-- seen. Part of the fight, so it runs on the step's own time (see CONTRIBUTING.md).

local Knock = {}

local TIME = 0.16       -- seconds a slide takes, fastest at the start

-- Sends `thing` sliding `distance` pixels away from (x, y)
function Knock.shove(thing, x, y, distance)
    local dx, dy = thing.x - x, thing.y - y
    local d = math.sqrt(dx * dx + dy * dy)
    if d == 0 then return end
    thing.knock = { x = dx / d * distance, y = dy / d * distance, age = 0 }
end

-- Carries a slide on by one step. True while `thing` is still being pushed.
function Knock.slide(thing, dt)
    local k = thing.knock
    if not k then return false end
    local function gone(age) return 1 - (1 - age / TIME) ^ 2 end
    local before = gone(k.age)
    k.age = math.min(TIME, k.age + dt)
    local share = gone(k.age) - before
    thing.x, thing.y = thing.x + k.x * share, thing.y + k.y * share
    if k.age >= TIME then thing.knock = nil end
    return true
end

return Knock
