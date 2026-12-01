-- The Heartwood Grove: the Hollow Warden's arena, the last area of the forest (round 5).
-- Unlike the other areas it is laid out by hand, the same every run, so it can be learned.
-- See ACT1.md for the design. One letter to a 32 pixel cell:
--   F  thick forest      .  ground         W  standing stone    V  thorns
--   T  old tree          ~  shallows       R  root tap (2 by 2)
--   H  the hollow where the Warden sleeps (open ground for now)

local Grove = {}

Grove.GATE = 19     -- the row of the middle of the way in, as generate.lua counts gates

local LAYOUT = {
    "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
    "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
    "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
    "FFFFFFFFFFF..........FFFFFFFFF",
    "FFFFFFFFFF.....~~.....FFFFFFFF",
    "FFFFFFFFF...T.~~~~.....FFFFFFF",
    "FFFFFFFF......~~~~...T..FFFFFF",
    "FFFFFFF..................FFFFF",
    "FFFFFF....................FFFF",
    "FFFFFF.T..................FFFF",
    "FFFFF.....RR........RR...T.FFF",
    "FFFFF.....RR........RR.....FFF",
    "FFFF........................FF",
    "FFFF........W.............V.FF",
    "FFFF........W...WWW.......V.FF",
    "FFFF........W...............FF",
    "............................FF",
    ".......................HHH...F",
    ".......................HHH...F",
    ".......................HHH...F",
    ".......................HHH...F",
    "............................FF",
    "FFFF........W...............FF",
    "FFFF........W...WWW.......V.FF",
    "FFFF........W.............V.FF",
    "FFFF........................FF",
    "FFFFF.....RR........RR.....FFF",
    "FFFFF.....RR........RR...T.FFF",
    "FFFFFF.T..................FFFF",
    "FFFFFF....................FFFF",
    "FFFFFFF..................FFFFF",
    "FFFFFFFF......~~~~...T..FFFFFF",
    "FFFFFFFFF...T.~~~~.....FFFFFFF",
    "FFFFFFFFFF.....~~.....FFFFFFFF",
    "FFFFFFFFFFF..........FFFFFFFFF",
    "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
    "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
    "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
}

local KIND = { ["."] = "ground", W = "wall", V = "vine", T = "tree", ["~"] = "water", R = "tap", H = "ground" }

-- The grove as an area of the land, in the shape generate.lua builds its own
function Grove.area()
    local a = { w = #LAYOUT[1], shape = "grove", kind = {}, high = {}, trees = {}, taps = {} }
    local hollow = {}
    for r = 0, #LAYOUT - 1 do
        local line = LAYOUT[r + 1]
        for c = 0, a.w - 1 do
            local letter = line:sub(c + 1, c + 1)
            local kind = KIND[letter]
            if kind then a.kind[r * a.w + c] = kind end
            if letter == "T" then a.trees[#a.trees + 1] = { c, r } end
            if letter == "H" then
                hollow.c1, hollow.r1 = math.min(hollow.c1 or c, c), math.min(hollow.r1 or r, r)
                hollow.c2, hollow.r2 = math.max(hollow.c2 or c, c), math.max(hollow.r2 or r, r)
            end
            -- a tap is known by its top left cell
            if letter == "R" and line:sub(c, c) ~= "R" and (r == 0 or LAYOUT[r]:sub(c + 1, c + 1) ~= "R") then
                a.taps[#a.taps + 1] = { c + 1, r + 1 }      -- its middle, in cells
            end
        end
    end
    -- the middle of the hollow, in cells, where the cables run to
    a.hollow = { (hollow.c1 + hollow.c2 + 1) / 2, (hollow.r1 + hollow.r2 + 1) / 2 }
    a.gates = { Grove.GATE, Grove.GATE }
    -- the worn path runs from the way in toward the hollow, stopping short of it
    a.path = { { 0, Grove.GATE }, { math.floor(a.hollow[1]) - 5, Grove.GATE } }
    return a
end

return Grove
