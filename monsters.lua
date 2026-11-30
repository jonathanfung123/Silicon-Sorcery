-- How grunts, shooters, tanks, vampires, bosses, Dark Mages and Sludges look: one design for each monster
-- level, drawn as a body and a separate arm that swings (see anim.lua). Shooters and
-- tanks wear the grunt's design under their own tint.

local Anim = require 'anim'

local Monsters = {}

-- px, py: the shoulder; length: from it to the hand; rest: the way the arm points
-- as drawn, in radians. Arms that hang need their own raised and struck angles.
local function level(px, py, length)
    return { px = px, py = py, length = length, rest = 0 }
end
local function hanging(name, px, py)
    return { name = name, px = px, py = py, length = 18, rest = math.pi / 2, up = -2.5, down = -0.9,
             grow = 1.1, shrink = 0.85 }
end

local MINIONS = {       -- by monster level
    { name = "drone",   arm = level(22, 19, 8) },
    { name = "trooper", arm = level(23, 20, 7) },
    { name = "ghoul",   arm = level(22, 18, 7) },
    { name = "imp",     arm = level(22, 19, 8) },
    { name = "cryo",    arm = level(22, 19, 8) },
}

local VAMPIRES = {      -- by monster level
    { name = "count",          arm = level(21, 19, 9) },
    { name = "storm_baron",    arm = level(21, 19, 9) },
    { name = "nosferatu",      arm = level(21, 19, 9) },
    { name = "blood_lord",     arm = level(21, 19, 9) },
    { name = "frost_countess", arm = level(21, 19, 9) },
}

-- bosses are drawn a little smaller than their art, to sit nearer their hitbox
local staff = { px = 40, py = 25, length = 12, rest = -math.pi / 2, up = -0.5, down = 1.2,
                grow = 1.05, shrink = 0.85 }
local BOSSES = {
    { name = "siege",    arm = hanging("siege", 41, 17) },
    { name = "overlord", arm = staff },
    { name = "demon",    arm = hanging("demon", 41, 20) },
    { name = "colossus", arm = hanging("colossus", 41, 20) },
    { name = "warden",   arm = hanging("warden", 41, 21) },
}

local function load(design)
    local path = "sprites/monsters/" .. design.name .. ".png"
    local body = love.graphics.newImage(path)
    local arm = love.graphics.newImage("sprites/monsters/" .. design.name .. "_arm.png")
    Anim.registerMonster(body, arm, path, design.arm)
    design.image = body
end

-- Dark Mages and Mecha Mages each come in one design. Sludges have one for each element (monster levels 3
-- to 5), with no legs or arm, so foes.lua draws those itself.
local DARKMAGE = { name = "darkmage", arm = level(22, 19, 8) }
local MECHAMAGE = { name = "mechamage", arm = level(22, 19, 8) }
local SLUDGES = { [3] = "sludge_acid", [4] = "sludge_fire", [5] = "sludge_ice" }
local sludges = {}

function Monsters.sludge(monsterLevel)
    return sludges[monsterLevel] or sludges[3]
end

function Monsters.load()
    for _, design in ipairs(MINIONS) do load(design) end
    for _, design in ipairs(VAMPIRES) do load(design) end
    for _, design in ipairs(BOSSES) do load(design) end
    load(DARKMAGE)
    load(MECHAMAGE)
    for monsterLevel, name in pairs(SLUDGES) do
        sludges[monsterLevel] = love.graphics.newImage("sprites/monsters/" .. name .. ".png")
        sludges[monsterLevel]:setFilter("linear", "linear")
    end
end

-- The body image of this enemy, which Anim.draw takes
function Monsters.image(e)
    if e.kind == "darkmage" then return DARKMAGE.image end
    if e.kind == "mechamage" then return MECHAMAGE.image end
    local list = e.kind == "boss" and BOSSES or e.kind == "vampire" and VAMPIRES or MINIONS
    return list[e.level or 1].image
end

return Monsters
