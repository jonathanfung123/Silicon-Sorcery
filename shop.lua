-- The shop, reached by the gold portal after each boss round: a scrap metal collector
-- with two rows of three wares, a healing bar and a Leave button. Like RewardPick it only draws the
-- wares and says which was picked; main.lua builds them and decides what buying does.
--
-- A ware is { title, detail, tag, icon, art, iconColor, border, price, sold, unavailable },
-- `art` naming a pixel picture in sprites/icons to draw instead of the icon.
-- `unavailable` is the reason it can't be bought (shown instead of the price).

local RewardPick = require 'rewardpick'
local Gold = require 'gold'

local Shop = {}

local CARD_W, CARD_H, GAP = 190, 196, 12
local GRID_W = 3 * CARD_W + 2 * GAP
local GRID_X = 800 - GRID_W - 14            -- the collector stands to the left of the wares
local TOP_Y, BOTTOM_Y = 92, 312
local HEAL = { x = GRID_X, y = 528, w = 2 * CARD_W + GAP, h = 40 }         -- ware 7
local LEAVE = { x = GRID_X + 2 * (CARD_W + GAP), y = 528, w = CARD_W, h = 40 }
local HEAL_SLOT, LEAVE_SLOT = 7, 8
local INPUT_DELAY = 0.3

local GREETINGS = {
    "Got scrap? I've got wares.",
    "Every bolt finds a buyer.",
    "Bring me metal, take what you like.",
    "Ooh, that's fine tin you're carrying.",
}

local wares = {}
local selected = 1                  -- 1 to 6 are the cards, 7 healing, 8 Leave
local message, messageTime = nil, 0
local openedAt = 0
local fonts, keeper
local greeting = 0

local function load()
    if fonts then return end
    fonts = {
        title = love.graphics.newFont(30), name = love.graphics.newFont(17),
        text = love.graphics.newFont(13), price = love.graphics.newFont(16),
    }
    keeper = love.graphics.newImage("sprites/metal_collector.png")
    keeper:setFilter("nearest", "nearest")
end

local function cardRect(i)
    local row = i <= 3 and 0 or 1
    local col = (i - 1) % 3
    return GRID_X + col * (CARD_W + GAP), row == 0 and TOP_Y or BOTTOM_Y, CARD_W, CARD_H
end

local function inside(x, y, rx, ry, rw, rh)
    return x >= rx and x <= rx + rw and y >= ry and y <= ry + rh
end

function Shop.open(newWares)
    load()
    wares = newWares
    openedAt = love.timer.getTime()
    greeting = greeting % #GREETINGS + 1
    message = nil
    if selected > LEAVE_SLOT then selected = 1 end
end

-- Replaces the wares without moving the selection (after something is bought)
function Shop.refresh(newWares)
    wares = newWares
end

function Shop.flash(text)
    message, messageTime = text, love.timer.getTime()
end

local function ready()
    return love.timer.getTime() - openedAt >= INPUT_DELAY
end

local function pick(i)
    if i == LEAVE_SLOT then return "leave" end
    return i
end

-- Returns a ware's number, "leave", or nil
function Shop.keypressed(key)
    if key == "escape" or key == "backspace" then return "leave" end
    if key == "a" or key == "left" then
        if selected == LEAVE_SLOT then selected = HEAL_SLOT
        elseif selected <= 6 and (selected - 1) % 3 > 0 then selected = selected - 1 end
    elseif key == "d" or key == "right" then
        if selected == HEAL_SLOT then selected = LEAVE_SLOT
        elseif selected <= 6 and (selected - 1) % 3 < 2 then selected = selected + 1 end
    elseif key == "w" or key == "up" then
        if selected == HEAL_SLOT then selected = 4
        elseif selected == LEAVE_SLOT then selected = 6
        elseif selected > 3 then selected = selected - 3 end
    elseif key == "s" or key == "down" then
        if selected <= 3 then selected = selected + 3
        elseif selected <= 5 then selected = HEAL_SLOT
        elseif selected == 6 then selected = LEAVE_SLOT end
    elseif (key == "return" or key == "kpenter" or key == "space") and ready() then
        return pick(selected)
    end
end

function Shop.mousemoved(x, y)
    for i = 1, 6 do
        if inside(x, y, cardRect(i)) then selected = i end
    end
    if inside(x, y, HEAL.x, HEAL.y, HEAL.w, HEAL.h) then selected = HEAL_SLOT end
    if inside(x, y, LEAVE.x, LEAVE.y, LEAVE.w, LEAVE.h) then selected = LEAVE_SLOT end
end

function Shop.mousepressed(x, y, button)
    if button ~= 1 or not ready() then return end
    for i = 1, 6 do
        if inside(x, y, cardRect(i)) then
            selected = i
            return i
        end
    end
    if inside(x, y, HEAL.x, HEAL.y, HEAL.w, HEAL.h) then
        selected = HEAL_SLOT
        return HEAL_SLOT
    end
    if inside(x, y, LEAVE.x, LEAVE.y, LEAVE.w, LEAVE.h) then return "leave" end
end

local function drawCard(i, ware, gold)
    local x, y, w, h = cardRect(i)
    local chosen = i == selected
    local dim = ware.sold or ware.unavailable
    local border = ware.border or { 0.55, 0.55, 0.65 }

    love.graphics.setColor(chosen and 0.17 or 0.09, chosen and 0.15 or 0.09, chosen and 0.1 or 0.13, 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 10, 10)
    love.graphics.setColor(border[1], border[2], border[3], dim and 0.4 or 1)
    love.graphics.setLineWidth(chosen and 4 or 2)
    love.graphics.rectangle("line", x, y, w, h, 10, 10)
    love.graphics.setLineWidth(1)

    local art = ware.art and RewardPick.picture(ware.art)
    if art then                             -- a relic's own pixel picture
        local iw, ih = art:getDimensions()
        local s = math.floor(56 / math.max(iw, ih))
        love.graphics.setColor(1, 1, 1, dim and 0.4 or 1)
        love.graphics.draw(art, x + w / 2, y + 42, 0, s, s, iw / 2, ih / 2)
    else
        local iconColor = ware.iconColor or { 1, 1, 1 }
        if dim then iconColor = { iconColor[1] * 0.45, iconColor[2] * 0.45, iconColor[3] * 0.5 } end
        RewardPick.drawIcon(ware.icon, iconColor, x + w / 2, y + 42, 0.55)
    end

    love.graphics.setFont(fonts.name)
    love.graphics.setColor(1, 1, 1, dim and 0.5 or 1)
    love.graphics.printf(ware.title, x + 8, y + 76, w - 16, "center")
    if ware.tag then
        love.graphics.setFont(fonts.text)
        love.graphics.setColor(border[1], border[2], border[3], dim and 0.5 or 0.95)
        love.graphics.printf(ware.tag, x + 8, y + 98, w - 16, "center")
    end
    love.graphics.setFont(fonts.text)
    love.graphics.setColor(1, 1, 1, dim and 0.4 or 0.85)
    love.graphics.printf(ware.detail or "", x + 10, y + 116, w - 20, "center")

    -- the price, or why it can't be had
    love.graphics.setFont(fonts.price)
    local label, r, g, b
    if ware.sold then
        label, r, g, b = "Sold", 0.6, 0.6, 0.65
    elseif ware.unavailable then
        label, r, g, b = ware.unavailable, 0.6, 0.6, 0.65
    else
        label = tostring(ware.price)
        if gold >= ware.price then r, g, b = 0.82, 0.88, 0.98 else r, g, b = 1, 0.4, 0.35 end
    end
    local lw = fonts.price:getWidth(label)
    local coin = not ware.sold and not ware.unavailable
    local lx = x + w / 2 - (lw + (coin and 16 or 0)) / 2
    if coin then Gold.drawScrap(lx + 6, y + h - 19, 6) end
    love.graphics.setColor(r, g, b, 1)
    love.graphics.print(label, lx + (coin and 16 or 0), y + h - 28)
end

-- The collector, saying hello or remarking on what just happened
local function drawKeeper()
    local time = love.timer.getTime()
    local said = message and time - messageTime < 2.5 and message or GREETINGS[greeting]
    local x, w = 12, GRID_X - 26

    -- a plank stall to stand on
    love.graphics.setColor(0.27, 0.18, 0.11, 1)
    love.graphics.rectangle("fill", x, 490, w, 18, 3, 3)
    love.graphics.setColor(0.45, 0.31, 0.18, 1)
    love.graphics.rectangle("fill", x, 490, w, 5, 3, 3)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(keeper, x + w / 2, 492, 0, 3, 3, keeper:getWidth() / 2, keeper:getHeight() - 1)

    love.graphics.setFont(fonts.name)
    love.graphics.setColor(0.95, 0.7, 0.45, 1)
    love.graphics.printf("Metal Collector", x, 514, w, "center")

    love.graphics.setFont(fonts.text)
    local _, lines = fonts.text:getWrap(said, w - 20)
    local bh = #lines * fonts.text:getHeight() + 18
    local by = 292 - bh
    love.graphics.setColor(0.92, 0.9, 0.84, 1)
    love.graphics.rectangle("fill", x, by, w, bh, 9, 9)
    love.graphics.polygon("fill", x + w / 2 - 8, by + bh, x + w / 2 + 8, by + bh, x + w / 2, by + bh + 12)
    love.graphics.setColor(0.15, 0.11, 0.08, 1)
    love.graphics.printf(said, x + 10, by + 9, w - 20, "center")
end

local function drawHeal(ware, gold)
    local x, y, w, h = HEAL.x, HEAL.y, HEAL.w, HEAL.h
    local chosen = selected == HEAL_SLOT
    local dim = ware.sold or ware.unavailable
    love.graphics.setColor(chosen and 0.2 or 0.13, 0.08, 0.1, 0.97)
    love.graphics.rectangle("fill", x, y, w, h, 8, 8)
    love.graphics.setColor(1, 0.45, 0.45, dim and 0.35 or (chosen and 1 or 0.7))
    love.graphics.setLineWidth(chosen and 3 or 2)
    love.graphics.rectangle("line", x, y, w, h, 8, 8)
    love.graphics.setLineWidth(1)

    -- a red cross
    love.graphics.setColor(1, 0.35, 0.38, dim and 0.4 or 1)
    love.graphics.rectangle("fill", x + 17, y + 10, 8, 20)
    love.graphics.rectangle("fill", x + 11, y + 16, 20, 8)

    love.graphics.setFont(fonts.name)
    love.graphics.setColor(1, 1, 1, dim and 0.5 or 1)
    love.graphics.print(ware.title, x + 42, y + 10)
    love.graphics.setFont(fonts.text)
    love.graphics.setColor(1, 0.8, 0.8, dim and 0.5 or 0.95)
    love.graphics.print(ware.detail, x + 132, y + 12)

    love.graphics.setFont(fonts.price)
    local label = ware.sold and "Sold" or ware.unavailable or tostring(ware.price)
    local lx = x + w - 12 - fonts.price:getWidth(label)
    if not dim then
        Gold.drawScrap(lx - 12, y + h / 2, 6)
        if gold >= ware.price then love.graphics.setColor(0.82, 0.88, 0.98, 1)
        else love.graphics.setColor(1, 0.4, 0.35, 1) end
    else
        love.graphics.setColor(0.6, 0.6, 0.65, 1)
    end
    love.graphics.print(label, lx, y + 11)
end

function Shop.draw(gold)
    love.graphics.setColor(0, 0, 0, 0.78)
    love.graphics.rectangle("fill", 0, 0, 800, 600)

    love.graphics.setFont(fonts.title)
    love.graphics.setColor(1, 0.85, 0.35, 1)
    love.graphics.printf("The Scrapyard", 0, 26, 800, "center")
    love.graphics.setFont(fonts.price)
    local text = tostring(gold)
    local tw = fonts.price:getWidth(text)
    Gold.drawScrap(800 - 40 - tw - 16, 44, 9)
    love.graphics.setFont(fonts.price)
    love.graphics.setColor(0.85, 0.9, 1, 1)
    love.graphics.print(text, 800 - 40 - tw, 35)

    love.graphics.setFont(fonts.text)
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.printf("Relics", GRID_X, TOP_Y - 18, GRID_W, "center")
    love.graphics.printf("Training", GRID_X, BOTTOM_Y - 18, GRID_W, "center")
    drawKeeper()

    for i = 1, 6 do
        if wares[i] then drawCard(i, wares[i], gold) end
    end

    if wares[HEAL_SLOT] then drawHeal(wares[HEAL_SLOT], gold) end

    local chosen = selected == LEAVE_SLOT
    love.graphics.setColor(chosen and 0.17 or 0.09, chosen and 0.17 or 0.09, chosen and 0.23 or 0.13, 0.97)
    love.graphics.rectangle("fill", LEAVE.x, LEAVE.y, LEAVE.w, LEAVE.h, 8, 8)
    love.graphics.setColor(0.5, 0.85, 1, chosen and 1 or 0.6)
    love.graphics.setLineWidth(chosen and 3 or 2)
    love.graphics.rectangle("line", LEAVE.x, LEAVE.y, LEAVE.w, LEAVE.h, 8, 8)
    love.graphics.setLineWidth(1)
    love.graphics.setFont(fonts.name)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("Leave  (Esc)", LEAVE.x, LEAVE.y + 10, LEAVE.w, "center")

    love.graphics.setColor(1, 1, 1, 1)
end

return Shop
