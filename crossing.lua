-- The Poacher's Crossing: the Stalker's arena, the forest's fourth area (round 4).
-- A thorn-ringed lake with an island, laid out by hand, the same every run, so it can be
-- learned. See ACT1.md for the design. One letter to a 32 pixel cell:
--   F  thick forest      .  ground      V  thorns      T  tree
--   ~  water             =  bridge
--   S  snare                            P  crossbow perch            G  the Ranger's cage

local Crossing = {}

local TOP = 8               -- rows of forest above the layout
Crossing.GATE = TOP + 10    -- the row of the ways in and out, as generate.lua counts gates

local LAYOUT = {
    "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
    "FFFFFVVVVVVVVVVVVVVVVVVVVFFFFF",
    "FFFVVV..................VVVFFF",
    "FFVV......................VVFF",
    "FVV.P.T...~~~~~~~~~~...T.P.VVF",
    "FV.......~~~~~~~~~~~~.......VF",
    "FV.S...~~~~~~GGGG~~~~~~...S.VF",
    ".......~~~~~.GGGG.~~~~~.......",
    "......~~~~~........~~~~~......",
    "......====..........====......",
    "......====..........====......",
    "......~~~~~........~~~~~......",
    ".......~~~~~......~~~~~.......",
    "FV.....~~~~~~~~~~~~~~~~.....VF",
    "FV.......~~~~~~~~~~~~.......VF",
    "FV........~~~~~~~~~~........VF",
    "FV..P....................P..VF",
    "FVV........S......S........VVF",
    "FFVV......................VVFF",
    "FFFVVV..................VVVFFF",
    "FFFFFVVVVVVVVVVVVVVVVVVVVFFFFF",
    "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
}

local KIND = { ["."] = "ground", W = "wall", V = "vine", T = "tree", ["~"] = "water", ["="] = "bridge",
               S = "ground", P = "ground", G = "ground" }

-- The crossing as an area of the land, in the shape generate.lua builds its own
function Crossing.area()
    local a = { w = #LAYOUT[1], shape = "crossing", kind = {}, high = {}, trees = {}, snares = {}, perches = {} }
    local cage = {}
    for row = 1, #LAYOUT do
        local r = TOP + row - 1
        for c = 0, a.w - 1 do
            local letter = LAYOUT[row]:sub(c + 1, c + 1)
            local kind = KIND[letter]
            if kind then a.kind[r * a.w + c] = kind end
            if letter == "T" then a.trees[#a.trees + 1] = { c, r } end
            -- the middles of these, in cells
            if letter == "S" then a.snares[#a.snares + 1] = { c + 0.5, r + 0.5 } end
            if letter == "P" then a.perches[#a.perches + 1] = { c + 0.5, r + 0.5 } end
            if letter == "G" then
                cage.c1, cage.r1 = math.min(cage.c1 or c, c), math.min(cage.r1 or r, r)
                cage.c2, cage.r2 = math.max(cage.c2 or c, c), math.max(cage.r2 or r, r)
            end
        end
    end
    -- the cage's left, top, width and height, in cells
    a.cage = { cage.c1, cage.r1, cage.c2 - cage.c1 + 1, cage.r2 - cage.r1 + 1 }
    a.den = { a.w / 2, TOP + 10 }       -- the island's middle, where the Stalker waits
    a.gates = { Crossing.GATE, Crossing.GATE }
    a.path = { { 0, Crossing.GATE }, { a.w - 1, Crossing.GATE } }
    return a
end

return Crossing
