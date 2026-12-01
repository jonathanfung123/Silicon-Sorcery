-- The Hall of the Fallen's record screen: a tile for every monster, greyed out until
-- you have met it, and a closer look at the one you pick. Like Records it only draws
-- and takes input; castle.lua shows it.

local C = require 'constants'
local Anim = require 'anim'
local Monsters = require 'monsters'
local Vampire = require 'vampire'
local Desert = require 'desert'
local Foes = require 'foes'
local Bestiary = require 'bestiary'
local Lore = require 'lore'

local Fallen = {}

local TILE_W, TILE_H, GAP = 130, 67, 4      -- seven rows have to fit
local GRID_X, GRID_Y = 108, 62
local PANEL = { x = 30, y = 70, w = 740, h = 462 }
local STATS_W = 440         -- the left of the panel: portrait, counts and medals; the rest is lore

local MEDAL_COLORS = { { 0.8, 0.5, 0.25 }, { 0.78, 0.82, 0.9 }, { 1, 0.8, 0.2 } }
-- how big each kind is drawn: art scale for the sprite designs, size for the rest
local SCALES = { grunt = 1.5, shooter = 1.5, tank = 1.7, vampire = 1.6, boss = 1.75, darkmage = 1.5, mechamage = 1.5 }

local row, col = 1, 1       -- the tile selected
local open                  -- the entry whose details are up, or nil
local fonts, grey
local dummies = {}          -- one pretend monster per entry, for drawing

local GREY = [[
    vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
        vec4 p = Texel(tex, uv) * color;
        float v = dot(p.rgb, vec3(0.3, 0.59, 0.11)) * 0.3 + 0.07;
        return vec4(vec3(v), p.a);
    }
]]

local function load()
    if fonts then return end
    fonts = {
        title = love.graphics.newFont(28), name = love.graphics.newFont(24),
        value = love.graphics.newFont(26), text = love.graphics.newFont(14),
        small = love.graphics.newFont(11),
    }
    grey = love.graphics.newShader(GREY)
end

function Fallen.open()
    load()
    row, col, open = 1, 1, nil
end

-- The entry whose details are up, or nil
function Fallen.showing()
    return open
end

local function tileRect(r, c)
    return GRID_X + (c - 1) * (TILE_W + GAP), GRID_Y + (r - 1) * (TILE_H + GAP), TILE_W, TILE_H
end

local function tileAt(x, y)
    for r, entries in ipairs(Bestiary.rows) do
        for c in ipairs(entries) do
            local tx, ty, w, h = tileRect(r, c)
            if x >= tx and x <= tx + w and y >= ty and y <= ty + h then return r, c end
        end
    end
end

local function selected()
    return Bestiary.rows[row][col]
end

local function pick()
    if Bestiary.met(selected()) then open = selected() end
end

-- Returns "close" when the screen should go away
function Fallen.keypressed(key)
    local confirm = key == "return" or key == "kpenter" or key == "space"
    local back = key == "escape" or key == "backspace"
    if open then
        if confirm or back then open = nil end
        return
    end
    if back then return "close" end
    if key == "a" or key == "left" then col = math.max(1, col - 1)
    elseif key == "d" or key == "right" then col = math.min(#Bestiary.rows[row], col + 1)
    elseif key == "w" or key == "up" then row = math.max(1, row - 1)
    elseif key == "s" or key == "down" then row = math.min(#Bestiary.rows, row + 1)
    elseif confirm then pick() end
    col = math.min(col, #Bestiary.rows[row])
end

function Fallen.mousemoved(x, y)
    if open then return end
    local r, c = tileAt(x, y)
    if r then row, col = r, c end
end

function Fallen.mousepressed(x, y)
    if open then
        open = nil
        return
    end
    local r, c = tileAt(x, y)
    if not r then return "close" end
    row, col = r, c
    pick()
end

--
-- Drawing
--

-- The monster itself, centred on (x, y); `size` is 1 on a tile
local function portrait(entry, x, y, size, met)
    local kind = entry.kind
    local e = dummies[entry.id]
    if not e then
        e = { kind = kind, level = entry.level, radius = C.ENEMY_TYPES[kind].radius,
              maxHp = 0, wingPhase = 0, time = 0.5, stunTimer = 1 }
        dummies[entry.id] = e
    end
    e.x, e.y = x, y

    if not met then love.graphics.setShader(grey) end
    if kind == "boss" and e.level == 1 then         -- the Hollow Warden has his own art
        love.graphics.setColor(1, 1, 1, 1)
        require('warden').picture("idle1", x, y, 0.9 * size)
    elseif SCALES[kind] then
        local tint = (kind == "shooter" or kind == "tank") and C.ENEMY_TYPES[kind].tint or { 1, 1, 1 }
        love.graphics.setColor(tint[1], tint[2], tint[3], 1)
        Anim.draw(e, Monsters.image(e), SCALES[kind] * size)
    else
        -- these are drawn from shapes, so the whole drawing is scaled about its middle
        local s = (kind == "bat" and 1.8 or kind == "worm" and 0.8 or 1.4) * size
        love.graphics.push()
        love.graphics.translate(x, y)
        love.graphics.scale(s)
        e.x, e.y = 0, kind == "worm" and 2 or 0
        if kind == "sludge" then
            love.graphics.scale(0.9 / 1.4)      -- its art is already near this size
            Foes.drawEnemy(e, 1, 1, 1, 0)
        elseif kind == "bat" then Vampire.drawEnemy(e, 1, 1, 1, 0)
        else Desert.drawEnemy(e, 1, 1, 1, 0) end
        love.graphics.pop()
    end
    love.graphics.setShader()
    love.graphics.setColor(1, 1, 1, 1)
end

local function medal(tier, x, y, r)
    local c = MEDAL_COLORS[tier]
    love.graphics.setColor(0.6, 0.12, 0.18, 1)          -- the ribbon
    love.graphics.polygon("fill", x - r * 0.8, y - r * 1.7, x - r * 0.1, y - r * 1.7, x + r * 0.2, y, x - r * 0.4, y)
    love.graphics.polygon("fill", x + r * 0.8, y - r * 1.7, x + r * 0.1, y - r * 1.7, x - r * 0.2, y, x + r * 0.4, y)
    love.graphics.setColor(c[1] * 0.55, c[2] * 0.55, c[3] * 0.55, 1)
    love.graphics.circle("fill", x, y, r)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.circle("fill", x, y, r * 0.78)
    love.graphics.setColor(1, 1, 1, 0.7)
    love.graphics.circle("fill", x - r * 0.28, y - r * 0.28, r * 0.2)
    love.graphics.setColor(1, 1, 1, 1)
end

local function text(font, str, x, y, w, r, g, b, a)
    love.graphics.setFont(font)
    love.graphics.setColor(r, g, b, a or 1)
    love.graphics.printf(str, x, y, w, "center")
end

local function box(x, y, w, h, bright)
    love.graphics.setColor(0.07, 0.07, 0.1, 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 7, 7)
    if bright then love.graphics.setColor(0.65, 0.95, 0.85, 1)
    else love.graphics.setColor(0.35, 0.42, 0.45, 1) end
    love.graphics.setLineWidth(bright and 3 or 1)
    love.graphics.rectangle("line", x, y, w, h, 7, 7)
    love.graphics.setLineWidth(1)
end

local function drawTile(r, c, entry)
    local x, y, w, h = tileRect(r, c)
    local met = Bestiary.met(entry)
    box(x, y, w, h, r == row and c == col)
    love.graphics.setScissor()
    portrait(entry, x + w / 2, y + 28, 0.92, met)
    text(fonts.small, met and entry.name or "???", x, y + h - 14, w,
        met and 0.92 or 0.5, met and 0.94 or 0.5, met and 0.96 or 0.55)
    local tier = Bestiary.medal(entry)
    if tier > 0 then medal(tier, x + w - 14, y + 20, 8) end
end

-- The right of the panel: what the monster does, then its story
local function drawLore(entry, x, y, w, h)
    local lore = Lore[entry.id]
    love.graphics.setColor(0.35, 0.42, 0.45, 1)
    love.graphics.line(x, y + 54, x, y + h - 32)

    local tx, tw, ty = x + 20, w - 40, y + 60
    love.graphics.setFont(fonts.text)
    local function section(title, body, r, g, b)
        love.graphics.setColor(1, 0.88, 0.5, 1)
        love.graphics.print(title, tx, ty)
        ty = ty + 24
        love.graphics.setColor(r, g, b, 1)
        love.graphics.printf(body, tx, ty, tw, "left")
        local _, lines = fonts.text:getWrap(body, tw)
        ty = ty + #lines * fonts.text:getHeight() + 22
    end
    section("What it does", lore.does, 0.88, 0.9, 0.95)
    section("Lore", lore.story, 0.65, 0.9, 0.82)
end

local function drawDetails(entry)
    local x, y, w, h = PANEL.x, PANEL.y, STATS_W, PANEL.h
    love.graphics.setColor(0, 0, 0, 0.75)
    love.graphics.rectangle("fill", 0, 0, 800, 600)
    box(x, y, PANEL.w, h, true)
    text(fonts.name, entry.full, x, y + 14, w, 0.9, 1, 0.96)
    portrait(entry, x + w / 2, y + 138, 2.4, true)

    local counts = Bestiary.get(entry)
    for i, stat in ipairs({ { "Seen", counts.seen }, { "Killed", counts.killed },
                            { "Killed you", counts.deaths } }) do
        local bx = x + 20 + (i - 1) * 136
        box(bx, y + 238, 128, 76)
        text(fonts.value, tostring(stat[2]), bx, y + 248, 128, 1, 0.88, 0.5)
        text(fonts.text, stat[1], bx, y + 286, 128, 0.82, 0.84, 0.9)
    end

    local tier, needed = Bestiary.medal(entry)
    for i = 1, 3 do
        local mx = x + w / 2 + (i - 2) * 90
        if i > tier then love.graphics.setShader(grey) end
        medal(i, mx, y + 355, 15)
        love.graphics.setShader()
        text(fonts.small, Bestiary.MEDALS[i], mx - 40, y + 374, 80, 0.8, 0.82, 0.88, i > tier and 0.5 or 1)
    end

    if needed then
        local barW = w - 80
        love.graphics.setColor(0.18, 0.2, 0.24, 1)
        love.graphics.rectangle("fill", x + 40, y + 400, barW, 10, 4, 4)
        love.graphics.setColor(MEDAL_COLORS[tier + 1])
        love.graphics.rectangle("fill", x + 40, y + 400, barW * math.min(1, counts.killed / needed), 10, 4, 4)
        text(fonts.text, string.format("%d / %d kills for %s", counts.killed, needed,
            Bestiary.MEDALS[tier + 1]:lower()), x, y + 416, w, 0.85, 0.87, 0.92)
    else
        text(fonts.text, "Every medal earned", x, y + 406, w, 1, 0.85, 0.4)
    end
    drawLore(entry, x + w, y, PANEL.w - w, h)
    text(fonts.small, "Press Escape or click to return", x, y + h - 20, PANEL.w, 1, 1, 1, 0.55)
end

-- Draws the whole screen, background included
function Fallen.draw()
    load()
    for r = 0, 28 do                                    -- a crypt wall
        for c = 0, 17 do
            local x, y = c * 48 - (r % 2) * 24, r * 21
            local shade = ((c * 5 + r * 11) % 4) * 3
            love.graphics.setColor((24 + shade) / 255, (30 + shade) / 255, (38 + shade) / 255, 1)
            love.graphics.rectangle("fill", x + 1, y + 1, 47, 20)
            love.graphics.setColor(0.05, 0.07, 0.09, 1)
            love.graphics.rectangle("fill", x, y, 48, 1)
            love.graphics.rectangle("fill", x, y, 1, 21)
        end
    end

    local met, total = 0, 0
    for _, entries in ipairs(Bestiary.rows) do
        for _, entry in ipairs(entries) do
            total = total + 1
            if Bestiary.met(entry) then met = met + 1 end
        end
    end
    text(fonts.title, "THE FALLEN", 0, 12, 800, 0.75, 0.98, 0.88)
    text(fonts.text, met .. " of " .. total .. " encountered", 580, 26, 200, 0.8, 0.85, 0.9, 0.75)

    for r, entries in ipairs(Bestiary.rows) do
        local _, ty = tileRect(r, 1)
        love.graphics.setFont(fonts.text)
        love.graphics.setColor(0.7, 0.85, 0.82, 1)
        love.graphics.printf(entries.label, 8, ty + TILE_H / 2 - 8, GRID_X - 18, "right")
        for c, entry in ipairs(entries) do drawTile(r, c, entry) end
    end
    text(fonts.text, "Click a monster, or WASD and Enter  -  Escape returns", 0, 573, 800, 1, 1, 1, 0.8)

    if open then drawDetails(open) end
    love.graphics.setColor(1, 1, 1, 1)
end

return Fallen
