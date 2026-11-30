-- The shop, reached by the gold portal after each boss round: two rows of three wares
-- and a Leave button. Like RewardPick it only draws the wares and says which was
-- picked; main.lua builds them and decides what buying one does.
--
-- A ware is { title, detail, tag, icon, art, iconColor, border, price, sold, unavailable },
-- `art` naming a pixel picture in sprites/icons to draw instead of the icon.
-- `unavailable` is the reason it can't be bought (shown instead of the price).

local RewardPick = require 'rewardpick'
local Gold = require 'gold'

local Shop = {}

local CARD_W, CARD_H, GAP = 220, 196, 20
local TOP_Y, BOTTOM_Y = 92, 312
local LEAVE = { x = 300, y = 528, w = 200, h = 40 }
local INPUT_DELAY = 0.3

local wares = {}
local selected = 1                  -- 1 to 6 are the wares, 7 is Leave
local message, messageTime = nil, 0
local openedAt = 0
local fonts

local function load()
    if fonts then return end
    fonts = {
        title = love.graphics.newFont(30), name = love.graphics.newFont(17),
        text = love.graphics.newFont(13), price = love.graphics.newFont(16),
    }
end

local function cardRect(i)
    local row = i <= 3 and 0 or 1
    local col = (i - 1) % 3
    local left = (800 - 3 * CARD_W - 2 * GAP) / 2
    return left + col * (CARD_W + GAP), row == 0 and TOP_Y or BOTTOM_Y, CARD_W, CARD_H
end

local function inside(x, y, rx, ry, rw, rh)
    return x >= rx and x <= rx + rw and y >= ry and y <= ry + rh
end

function Shop.open(newWares)
    load()
    wares = newWares
    openedAt = love.timer.getTime()
    if selected > 7 then selected = 1 end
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
    if i == 7 then return "leave" end
    return i
end

-- Returns a ware's number, "leave", or nil
function Shop.keypressed(key)
    if key == "escape" or key == "backspace" then return "leave" end
    if key == "a" or key == "left" then
        if selected == 7 then selected = 4 elseif (selected - 1) % 3 > 0 then selected = selected - 1 end
    elseif key == "d" or key == "right" then
        if selected == 7 then selected = 6 elseif (selected - 1) % 3 < 2 then selected = selected + 1 end
    elseif key == "w" or key == "up" then
        if selected == 7 then selected = 5 elseif selected > 3 then selected = selected - 3 end
    elseif key == "s" or key == "down" then
        if selected <= 3 then selected = selected + 3 elseif selected <= 6 then selected = 7 end
    elseif (key == "return" or key == "kpenter" or key == "space") and ready() then
        return pick(selected)
    end
end

function Shop.mousemoved(x, y)
    for i = 1, 6 do
        if inside(x, y, cardRect(i)) then selected = i end
    end
    if inside(x, y, LEAVE.x, LEAVE.y, LEAVE.w, LEAVE.h) then selected = 7 end
end

function Shop.mousepressed(x, y, button)
    if button ~= 1 or not ready() then return end
    for i = 1, 6 do
        if inside(x, y, cardRect(i)) then
            selected = i
            return i
        end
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
        if gold >= ware.price then r, g, b = 1, 0.85, 0.3 else r, g, b = 1, 0.4, 0.35 end
    end
    local lw = fonts.price:getWidth(label)
    local coin = not ware.sold and not ware.unavailable
    local lx = x + w / 2 - (lw + (coin and 16 or 0)) / 2
    if coin then Gold.drawCoin(lx + 6, y + h - 19, 6) end
    love.graphics.setColor(r, g, b, 1)
    love.graphics.print(label, lx + (coin and 16 or 0), y + h - 28)
end

function Shop.draw(gold)
    love.graphics.setColor(0, 0, 0, 0.78)
    love.graphics.rectangle("fill", 0, 0, 800, 600)

    love.graphics.setFont(fonts.title)
    love.graphics.setColor(1, 0.85, 0.35, 1)
    love.graphics.printf("The Shop", 0, 26, 800, "center")
    love.graphics.setFont(fonts.price)
    local text = tostring(gold)
    local tw = fonts.price:getWidth(text)
    Gold.drawCoin(800 - 40 - tw - 14, 44, 8)
    love.graphics.setColor(1, 0.9, 0.5, 1)
    love.graphics.print(text, 800 - 40 - tw, 35)

    love.graphics.setFont(fonts.text)
    love.graphics.setColor(1, 1, 1, 0.55)
    love.graphics.printf("Relics", 0, TOP_Y - 18, 800, "center")
    love.graphics.printf("Training", 0, BOTTOM_Y - 18, 800, "center")

    for i = 1, 6 do
        if wares[i] then drawCard(i, wares[i], gold) end
    end

    local chosen = selected == 7
    love.graphics.setColor(chosen and 0.17 or 0.09, chosen and 0.17 or 0.09, chosen and 0.23 or 0.13, 0.97)
    love.graphics.rectangle("fill", LEAVE.x, LEAVE.y, LEAVE.w, LEAVE.h, 8, 8)
    love.graphics.setColor(0.5, 0.85, 1, chosen and 1 or 0.6)
    love.graphics.setLineWidth(chosen and 3 or 2)
    love.graphics.rectangle("line", LEAVE.x, LEAVE.y, LEAVE.w, LEAVE.h, 8, 8)
    love.graphics.setLineWidth(1)
    love.graphics.setFont(fonts.name)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.printf("Leave  (Esc)", LEAVE.x, LEAVE.y + 10, LEAVE.w, "center")

    if message and love.timer.getTime() - messageTime < 2.5 then
        love.graphics.setFont(fonts.text)
        love.graphics.setColor(1, 0.9, 0.5, 1)
        love.graphics.printf(message, 0, LEAVE.y - 18, 800, "center")
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Shop
