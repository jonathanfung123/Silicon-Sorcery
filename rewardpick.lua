-- The reward tiles: boons, relics, skills and augments. It only says which tile
-- was picked; what the choice does stays with the menu script in main.lua.
--
-- A choice is { title, detail, tag, art, icon, iconColor, rarity }, where
-- rarity is nil, "blue", "purple" or "gold". `art` names a picture in
-- sprites/icons; without one the tile draws the simple shape named by `icon`.

local RewardPick = {}

local WIDTH, HEIGHT, GAP = 230, 400, 22     -- WIDTH shrinks when four have to fit
local EDGE = 12                 -- space kept at the sides of the screen
local TOP = 135
local LIFT = 12                 -- how far the highlighted tile rises
local INPUT_DELAY = 0.4         -- so a dash with Space can't pick by accident

local RARITY = {
    blue = { 0.55, 0.8, 1 },
    purple = { 0.8, 0.45, 1 },
    gold = { 1, 0.82, 0.2 },
}
local WHITE = { 0.92, 0.92, 0.95 }

local choices, heading = {}, ""
local selected = 1
local openedAt = 0
local headingFont, titleFont, textFont

--
-- What each kind of choice looks like on its tile
--

local ICON_COLOR = {
    heart = { 1, 0.35, 0.4 },    regen = { 0.35, 0.9, 0.45 },  chevrons = { 1, 0.85, 0.3 },
    shield = { 0.7, 0.75, 0.85 }, sword = { 1, 0.55, 0.25 },   orb = { 0.45, 0.6, 1 },
    both = { 0.75, 0.5, 1 },     boot = { 0.85, 0.65, 0.4 },   burst = { 1, 0.4, 0.25 },
    aegis = { 0.4, 0.85, 0.9 },  hourglass = { 0.75, 0.6, 1 }, arrows = { 0.95, 0.9, 0.6 },
    rings = { 0.5, 0.9, 0.8 },   up = { 0.55, 0.9, 0.55 },     book = { 0.9, 0.8, 0.55 },
    crosshair = { 1, 0.85, 0.25 }, mana = { 0.35, 0.55, 1 }, manaregen = { 0.4, 0.75, 1 },
}

local BOON_ICONS = {
    max_hp = "heart", regen = "regen", fire_rate = "chevrons", defense = "shield",
    attack_power = "sword", magic_power = "orb", all_power = "both", speed = "boot",
    damage_mult = "burst", damage_reduction = "aegis", cast_speed = "hourglass",
    crit_chance = "crosshair", max_mana = "mana", mana_regen = "manaregen",
}

-- "Name - what it does"
local function split(label)
    local name, rest = label:match("^(.-) %- (.*)$")
    return name or label, rest or ""
end

function RewardPick.boon(id, label, rare, doubled)
    local title, detail = split(label)
    local tag = doubled and (rare and "Rare, doubled!" or "Doubled!") or rare and "Rare boon" or "Boon"
    return { title = title, detail = detail, art = "boon_" .. id, icon = BOON_ICONS[id], tag = tag,
             rarity = doubled and "gold" or rare and "blue" or nil }
end

local RELIC_RARITY = { rare = "blue", epic = "purple", legendary = "gold" }

-- Every relic has a picture of its own, named after its id
function RewardPick.relic(rarity, relic)
    return { title = relic.name, detail = relic.effect, art = relic.id, icon = "gem",
             tag = rarity.name .. " relic",
             rarity = RELIC_RARITY[rarity.id] }
end

-- Every skill has a picture of its own, named after its id. Without one, the shape is
-- the skill's main trait and its color says magic or physical.
function RewardPick.skill(def)
    local has = def.has
    return {
        title = def.name,
        detail = def.desc,
        art = "skill_" .. def.id,
        icon = def.icon or has.stat and "up" or has.projectile and "arrows" or has.area and "rings"
            or has.cooldown and "hourglass" or "shield",
        iconColor = def.icon and ICON_COLOR[def.icon]
            or has.magic and ICON_COLOR.orb or has.physical and ICON_COLOR.sword or WHITE,
        tag = (def.mastery and "Mastery, " .. def.type or def.type == "active" and "Active skill" or "Passive skill")
            .. "\n" .. table.concat(def.tags, ", "),
    }
end

local AUGMENT_ICONS = { projectile = "arrows", damage = "burst", area = "rings", cooldown = "hourglass", stat = "up" }

function RewardPick.augment(kind, label)
    local title, detail = split(label)
    return { title = title, detail = detail, icon = AUGMENT_ICONS[kind], tag = "Augment" }
end

-- The first step of a skill reward: "learn" or "augment"
function RewardPick.route(id, label)
    return {
        title = label,
        detail = id == "learn" and "Add a new skill to your build." or "Make one of your skills stronger.",
        icon = id == "learn" and "book" or "up",
        tag = "",
    }
end

function RewardPick.open(list, title)
    if not headingFont then
        headingFont = love.graphics.newFont(24)
        titleFont = love.graphics.newFont(20)
        textFont = love.graphics.newFont(15)
    end
    choices, heading = list, title
    selected = 1
    openedAt = love.timer.getTime()
end

local function rect(i)
    local screen = love.graphics.getWidth()
    local gap = #choices > 3 and 12 or GAP
    local width = math.min(WIDTH, (screen - 2 * EDGE - (#choices - 1) * gap) / #choices)
    local total = #choices * width + (#choices - 1) * gap
    return (screen - total) / 2 + (i - 1) * (width + gap), TOP, width, HEIGHT
end

local function tileAt(x, y)
    for i in ipairs(choices) do
        local tx, ty, w, h = rect(i)
        if x >= tx and x <= tx + w and y >= ty - LIFT and y <= ty + h then return i end
    end
end

local function ready()
    return love.timer.getTime() - openedAt >= INPUT_DELAY
end

-- Returns the picked tile's number, or nil
function RewardPick.keypressed(key)
    if #choices == 0 then return end
    if key == "a" or key == "w" then
        selected = (selected - 2) % #choices + 1
    elseif key == "d" or key == "s" then
        selected = selected % #choices + 1
    elseif (key == "return" or key == "kpenter" or key == "space") and ready() then
        return selected
    end
end

function RewardPick.mousemoved(x, y)
    selected = tileAt(x, y) or selected
end

-- Returns the clicked tile's number, or nil
function RewardPick.mousepressed(x, y, button)
    if button ~= 1 or not ready() then return end
    local i = tileAt(x, y)
    if i then selected = i end
    return i
end

--
-- Icons: simple shapes, each drawn inside a circle of radius about 40
--

local function polygon(...)
    love.graphics.polygon("fill", ...)
end

local function heart(x, y, s)
    love.graphics.circle("fill", x - 14 * s, y - 10 * s, 17 * s)
    love.graphics.circle("fill", x + 14 * s, y - 10 * s, 17 * s)
    polygon(x - 30 * s, y - 3 * s, x + 30 * s, y - 3 * s, x, y + 32 * s)
end

local function shield(x, y, s)
    polygon(x - 28 * s, y - 32 * s, x + 28 * s, y - 32 * s, x + 28 * s, y,
        x, y + 36 * s, x - 28 * s, y)
end

local function sword(x, y, s)
    love.graphics.push()
    love.graphics.translate(x, y)
    love.graphics.rotate(math.pi / 4)
    polygon(-6 * s, -28 * s, 0, -42 * s, 6 * s, -28 * s, 6 * s, 14 * s, -6 * s, 14 * s)   -- blade
    love.graphics.rectangle("fill", -18 * s, 14 * s, 36 * s, 7 * s)                       -- guard
    love.graphics.rectangle("fill", -4 * s, 21 * s, 8 * s, 16 * s)                        -- grip
    love.graphics.circle("fill", 0, 39 * s, 6 * s)
    love.graphics.pop()
end

local function orb(x, y, s)
    local r, g, b = love.graphics.getColor()
    love.graphics.setColor(r, g, b, 0.35)
    love.graphics.circle("fill", x, y, 34 * s)
    love.graphics.setColor(r, g, b, 1)
    love.graphics.circle("fill", x, y, 22 * s)
    love.graphics.setColor(1, 1, 1, 0.9)
    love.graphics.circle("fill", x - 7 * s, y - 8 * s, 6 * s)
    love.graphics.setColor(r, g, b, 1)
end

local function burst(x, y, s)
    for i = 0, 7 do
        local a = i * math.pi / 4
        local reach = (i % 2 == 0) and 40 or 28
        polygon(x + math.cos(a) * reach * s, y + math.sin(a) * reach * s,
            x + math.cos(a + 0.5) * 12 * s, y + math.sin(a + 0.5) * 12 * s,
            x + math.cos(a - 0.5) * 12 * s, y + math.sin(a - 0.5) * 12 * s)
    end
    love.graphics.circle("fill", x, y, 13 * s)
end

local function chevrons(x, y, s)
    love.graphics.setLineWidth(8 * s)
    for _, dx in ipairs({ -18, 6 }) do
        love.graphics.line(x + dx * s, y - 26 * s, x + (dx + 22) * s, y, x + dx * s, y + 26 * s)
    end
    love.graphics.setLineWidth(1)
end

local function upArrow(x, y, s)
    polygon(x, y - 38 * s, x - 28 * s, y - 6 * s, x + 28 * s, y - 6 * s)
    love.graphics.rectangle("fill", x - 11 * s, y - 8 * s, 22 * s, 44 * s)
end

local function boot(x, y, s)
    polygon(x - 20 * s, y - 34 * s, x + 4 * s, y - 34 * s, x + 4 * s, y + 6 * s, x - 20 * s, y + 6 * s)
    polygon(x - 20 * s, y + 4 * s, x + 4 * s, y + 4 * s, x + 32 * s, y + 18 * s,
        x + 32 * s, y + 30 * s, x - 20 * s, y + 30 * s)
    love.graphics.setLineWidth(4 * s)
    for _, dy in ipairs({ -18, -4, 10 }) do       -- speed lines
        love.graphics.line(x - 42 * s, y + dy * s, x - 28 * s, y + dy * s)
    end
    love.graphics.setLineWidth(1)
end

local function hourglass(x, y, s)
    polygon(x - 24 * s, y - 30 * s, x + 24 * s, y - 30 * s, x, y)
    polygon(x - 24 * s, y + 30 * s, x + 24 * s, y + 30 * s, x, y)
    love.graphics.rectangle("fill", x - 28 * s, y - 38 * s, 56 * s, 7 * s)
    love.graphics.rectangle("fill", x - 28 * s, y + 31 * s, 56 * s, 7 * s)
end

local function arrows(x, y, s)          -- three shots fanning out
    love.graphics.setLineWidth(5 * s)
    for _, a in ipairs({ -math.pi / 2 - 0.65, -math.pi / 2, -math.pi / 2 + 0.65 }) do
        local fx, fy = x, y + 30 * s
        local tx, ty = fx + math.cos(a) * 54 * s, fy + math.sin(a) * 54 * s
        love.graphics.line(fx, fy, tx, ty)
        polygon(tx + math.cos(a) * 12 * s, ty + math.sin(a) * 12 * s,
            tx + math.cos(a + 2.3) * 11 * s, ty + math.sin(a + 2.3) * 11 * s,
            tx + math.cos(a - 2.3) * 11 * s, ty + math.sin(a - 2.3) * 11 * s)
    end
    love.graphics.setLineWidth(1)
end

local function rings(x, y, s)
    love.graphics.setLineWidth(5 * s)
    love.graphics.circle("line", x, y, 22 * s)
    love.graphics.circle("line", x, y, 38 * s)
    love.graphics.setLineWidth(1)
    love.graphics.circle("fill", x, y, 9 * s)
end

local function gem(x, y, s)
    local r, g, b = love.graphics.getColor()
    polygon(x - 20 * s, y - 28 * s, x + 20 * s, y - 28 * s, x + 36 * s, y - 8 * s,
        x, y + 36 * s, x - 36 * s, y - 8 * s)
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.setLineWidth(2)
    love.graphics.line(x - 36 * s, y - 8 * s, x + 36 * s, y - 8 * s)
    love.graphics.line(x - 20 * s, y - 28 * s, x - 12 * s, y - 8 * s, x, y + 36 * s,
        x + 12 * s, y - 8 * s, x + 20 * s, y - 28 * s)
    love.graphics.setLineWidth(1)
    love.graphics.setColor(r, g, b, 1)
end

local DARK = { 0.08, 0.08, 0.12 }

local ICONS = {
    heart = heart,
    regen = function(x, y, s)
        heart(x, y, s)
        local r, g, b = love.graphics.getColor()
        love.graphics.setColor(DARK)
        love.graphics.rectangle("fill", x - 4 * s, y - 18 * s, 8 * s, 28 * s)
        love.graphics.rectangle("fill", x - 14 * s, y - 8 * s, 28 * s, 8 * s)
        love.graphics.setColor(r, g, b, 1)
    end,
    shield = shield,
    aegis = function(x, y, s)
        shield(x - 10 * s, y - 4 * s, s * 0.9)
        local r, g, b = love.graphics.getColor()
        love.graphics.setColor(DARK)
        shield(x + 11 * s, y + 6 * s, s * 0.92)
        love.graphics.setColor(r, g, b, 1)
        shield(x + 11 * s, y + 6 * s, s * 0.76)
    end,
    sword = sword,
    orb = orb,
    both = function(x, y, s)
        sword(x - 12 * s, y, s * 0.85)
        orb(x + 20 * s, y + 8 * s, s * 0.65)
    end,
    burst = burst,
    chevrons = chevrons,
    up = upArrow,
    boot = boot,
    hourglass = hourglass,
    arrows = arrows,
    rings = rings,
    gem = gem,
    mana = function(x, y, s)        -- a drop of mana
        polygon(x, y - 38 * s, x + 22 * s, y + 2 * s, x - 22 * s, y + 2 * s)
        love.graphics.circle("fill", x, y + 10 * s, 24 * s)
    end,
    manaregen = function(x, y, s)   -- the drop, with a plus cut out
        polygon(x, y - 38 * s, x + 22 * s, y + 2 * s, x - 22 * s, y + 2 * s)
        love.graphics.circle("fill", x, y + 10 * s, 24 * s)
        local r, g, b = love.graphics.getColor()
        love.graphics.setColor(DARK)
        love.graphics.rectangle("fill", x - 3.5 * s, y - 2 * s, 7 * s, 26 * s)
        love.graphics.rectangle("fill", x - 13 * s, y + 7.5 * s, 26 * s, 7 * s)
        love.graphics.setColor(r, g, b, 1)
    end,
    crosshair = function(x, y, s)   -- critical strikes
        love.graphics.setLineWidth(5 * s)
        love.graphics.circle("line", x, y, 26 * s)
        love.graphics.line(x, y - 38 * s, x, y - 14 * s)
        love.graphics.line(x, y + 14 * s, x, y + 38 * s)
        love.graphics.line(x - 38 * s, y, x - 14 * s, y)
        love.graphics.line(x + 14 * s, y, x + 38 * s, y)
        love.graphics.setLineWidth(1)
        love.graphics.circle("fill", x, y, 6 * s)
    end,
    book = function(x, y, s)        -- learn something new
        polygon(x - 36 * s, y - 24 * s, x - 3 * s, y - 16 * s, x - 3 * s, y + 30 * s, x - 36 * s, y + 22 * s)
        polygon(x + 36 * s, y - 24 * s, x + 3 * s, y - 16 * s, x + 3 * s, y + 30 * s, x + 36 * s, y + 22 * s)
    end,
}

local function icon(name, color, x, y, s)
    love.graphics.setColor(color[1], color[2], color[3], 1)
    ;(ICONS[name] or orb)(x, y, s)
end

-- For other screens (the mastery tree): an icon by name, about 40 * s in radius
RewardPick.drawIcon = icon

local ART_SCALE = 4         -- whole numbers keep the pixels square
local pictures = {}

-- The pixel picture of that name, or nil if there is none
local function picture(name)
    if pictures[name] == nil then
        local path = "sprites/icons/" .. name .. ".png"
        pictures[name] = love.filesystem.getInfo(path) and love.graphics.newImage(path) or false
        if pictures[name] then pictures[name]:setFilter("nearest", "nearest") end
    end
    return pictures[name] or nil
end
RewardPick.picture = picture

-- For other screens: a card's picture at artScale, or failing that its shape at
-- shapeScale, centred on (x, y). `tint` darkens either one, as for a locked node.
function RewardPick.drawCardIcon(card, x, y, artScale, shapeScale, tint, shapeColor)
    local r, g, b = 1, 1, 1
    if tint then r, g, b = tint[1], tint[2], tint[3] end
    local art = card.art and picture(card.art)
    if art then
        love.graphics.setColor(r, g, b, 1)
        love.graphics.draw(art, x, y, 0, artScale, artScale, art:getWidth() / 2, art:getHeight() / 2)
    else
        local c = card.iconColor or shapeColor or { 1, 1, 1 }
        icon(card.icon, { c[1] * r, c[2] * g, c[3] * b }, x, y, shapeScale)
    end
end

--
-- Drawing
--

-- A four-pointed twinkle
local function sparkle(x, y, size, alpha)
    love.graphics.setColor(1, 0.97, 0.8, alpha)
    polygon(x, y - size, x + size * 0.25, y, x, y + size, x - size * 0.25, y)
    polygon(x - size, y, x, y - size * 0.25, x + size, y, x, y + size * 0.25)
end

-- A band of light sweeping across a rare tile, plus twinkles on gold ones
local function shimmer(c, i, x, y, w, h, time)
    local color = RARITY[c.rarity]
    local gold = c.rarity == "gold"
    local sweep = ((time * 0.55 + i * 0.23) % 1.5) * (w + 160) - 120

    love.graphics.setScissor(x + 3, y + 3, w - 6, h - 6)
    love.graphics.setBlendMode("add")
    for k, width in ipairs({ 54, 30, 10 }) do        -- soft edges, bright middle
        local alpha = (gold and 0.11 or 0.075) * (k == 3 and 1.4 or 1)
        local left = x + sweep - width / 2
        love.graphics.setColor(color[1], color[2], color[3], alpha)
        polygon(left + 60, y, left + 60 + width, y, left + width - 20, y + h, left - 20, y + h)
    end
    love.graphics.setBlendMode("alpha")
    if gold then
        local spots = { { 0.13, 0.09 }, { 0.87, 0.17 }, { 0.09, 0.31 }, { 0.9, 0.34 }, { 0.12, 0.82 }, { 0.88, 0.88 } }
        for k, p in ipairs(spots) do
            local glow = math.max(0, math.sin(time * 3 + k * 1.7 + i))
            sparkle(x + p[1] * w, y + p[2] * h, 4 + 5 * glow, glow)
        end
    end
    love.graphics.setScissor()
end

local function drawTile(i, c, time)
    local x, y, w, h = rect(i)
    local chosen = i == selected
    if chosen then y = y - LIFT end
    local rarity = RARITY[c.rarity]
    local border = rarity or WHITE
    local pulse = 0.5 + 0.5 * math.sin(time * 4 + i)

    if rarity then                      -- glow around rare tiles
        for k = 1, 3 do
            love.graphics.setColor(rarity[1], rarity[2], rarity[3], (0.1 + 0.12 * pulse) / k)
            love.graphics.setLineWidth(4)
            love.graphics.rectangle("line", x - k * 3, y - k * 3, w + k * 6, h + k * 6, 14, 14)
        end
    end

    love.graphics.setColor(chosen and 0.17 or 0.08, chosen and 0.17 or 0.08, chosen and 0.23 or 0.12, 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 12, 12)
    love.graphics.setColor(border[1], border[2], border[3], (rarity or chosen) and 1 or 0.45)
    love.graphics.setLineWidth(chosen and 5 or 2)
    love.graphics.rectangle("line", x, y, w, h, 12, 12)
    love.graphics.setLineWidth(1)

    local art = c.art and picture(c.art)
    if art then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(art, math.floor(x + w / 2), y + 78, 0, ART_SCALE, ART_SCALE,
            art:getWidth() / 2, art:getHeight() / 2)
    else
        icon(c.icon, c.iconColor or ICON_COLOR[c.icon] or border, x + w / 2, y + 78, 1)
    end

    local tx, tw = x + 14, w - 28
    love.graphics.setFont(titleFont)
    love.graphics.setColor(border[1], border[2], border[3], 1)
    local _, titleLines = titleFont:getWrap(c.title, tw)
    love.graphics.printf(c.title, tx, y + 142, tw, "center")

    love.graphics.setFont(textFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(c.detail or "", tx, y + 152 + #titleLines * titleFont:getHeight(), tw, "center")

    love.graphics.setColor(border[1], border[2], border[3], rarity and 1 or 0.65)
    local _, tagLines = textFont:getWrap(c.tag or "", tw)
    love.graphics.printf(c.tag or "", tx, y + h - 14 - math.max(1, #tagLines) * textFont:getHeight(), tw, "center")

    if rarity then shimmer(c, i, x, y, w, h, time) end
end

function RewardPick.draw()
    local screenWidth, screenHeight = love.graphics.getDimensions()
    local time = love.timer.getTime()

    love.graphics.setColor(0, 0, 0, 0.72)
    love.graphics.rectangle("fill", 0, 0, screenWidth, screenHeight)

    love.graphics.setFont(headingFont)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf(heading, 40, 82, screenWidth - 80, "center")

    for i, c in ipairs(choices) do drawTile(i, c, time) end

    love.graphics.setFont(textFont)
    love.graphics.setColor(1, 1, 1, 0.65)
    love.graphics.printf("Click a tile, or use A / D then Enter.", 0, TOP + HEIGHT + 13, screenWidth, "center")
    love.graphics.setColor(1, 1, 1, 1)
end

return RewardPick
