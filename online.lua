-- Playing together online: the Host / Join screen, the lobby where each picks a
-- character, and the messages during a run. Both computers run the whole game and send
-- each other only their controls (see lockstep.lua).

local Net = require 'net'
local Lockstep = require 'lockstep'
local Classes = require 'classes'
local Skins = require 'skins'

local Online = {}

local ADDRESS_FILE = "last_host"
local WAIT_NOTICE = 0.7         -- seconds stalled before saying we're waiting
local PING_EVERY = 0.4          -- seconds between timing the connection
local PING_KEPT = 9             -- how many timings the ping is the middle of
local CLASS_IDS = { "wizard", "cyber", "brawler", "warrior", "ranger", "golemancer", "priest", "dwarf" }

local deps                      -- from main.lua: startCoop, coop, openMenu, show and so on
local screen = "choose"         -- "choose", "host", "join" or "lobby"
local address = ""
local message                   -- why something didn't work
local addresses                 -- where the host can be reached
local playing = false           -- a run with the partner is going
local mine = 1                  -- the character picked, as its place in CLASS_IDS
local ready = false             -- we have said we're ready
local theirs                    -- the partner's { class, skins }, once picked
local fonts
local timings, timedAt = {}, 0  -- recent round trips in ms, and when one was last sent

--
-- Connection
--

-- This computer's addresses. Pointing a UDP socket somewhere sends nothing; it only
-- shows which of our addresses would be used.
local function findAddresses()
    local ok, socket = pcall(require, "socket")
    if not ok then return {} end
    local function via(target)
        local udp = socket.udp()
        if not udp then return end
        local ip = udp:setpeername(target, 9) and udp:getsockname()
        udp:close()
        return ip
    end
    local found = {}
    local tailscale = via("100.100.100.100")
    if tailscale and tailscale:match("^100%.") then found.tailscale = tailscale end
    local lan = via("192.0.2.1")
    if lan and lan ~= "0.0.0.0" and lan ~= tailscale then found.lan = lan end
    return found
end

local function forget()
    playing, ready, theirs = false, false, nil
end

local function disconnect()
    forget()
    Net.close()
end

-- Leaving altogether, from the screen or mid-run
function Online.leave()
    disconnect()
    screen, message = "choose", nil
    deps.openMenu()
end

local function startHosting()
    disconnect()
    if not Net.host() then
        message = "Couldn't listen on port " .. Net.PORT .. ". Is another copy already hosting?"
        return
    end
    screen, message, addresses = "host", nil, findAddresses()
end

local function startJoining()
    local target = address:match("^%s*(.-)%s*$")
    if target == "" then
        message = "Type the host's address first."
        return
    end
    disconnect()
    if not Net.join(target) then
        message = "That doesn't look like an address."
        return
    end
    love.filesystem.write(ADDRESS_FILE, target)
    message = nil
end

--
-- Timing the connection. enet's own figure starts at half a second and takes a long
-- time to come down, so we send our own and see how long they take to come back.
--

local function keepTiming()
    local now = love.timer.getTime()
    if Net.connected and now - timedAt >= PING_EVERY then
        timedAt = now
        Net.send(string.format("ping %.4f", now))
    end
end

local function ping()
    if #timings == 0 then return end
    local sorted = { unpack(timings) }
    table.sort(sorted)
    return math.floor(sorted[math.ceil(#sorted / 2)] + 0.5)
end

local function timing(text)
    local sentAt = text:match("^ping ([%d%.]+)$")
    if sentAt then
        Net.send("pong " .. sentAt)
        return true
    end
    sentAt = text:match("^pong ([%d%.]+)$")
    if sentAt then
        table.insert(timings, (love.timer.getTime() - tonumber(sentAt)) * 1000)
        if #timings > PING_KEPT then table.remove(timings, 1) end
        return true
    end
    return false
end

--
-- The lobby and the run
--

local function pickNote()
    return CLASS_IDS[mine] .. " " .. Skins.choices()
end

-- Back to choosing characters, still connected
function Online.lobby()
    if not Net.connected then return Online.leave() end
    forget()
    screen, message = "lobby", nil
    deps.show()
end

local function begin(seed, delay, c1, s1, c2, s2)
    playing = true
    local localIndex = Net.role == "host" and 1 or 2
    Lockstep.start(localIndex, delay, Net.send)
    deps.startCoop(seed, c1, s1, c2, s2, localIndex)
end

-- The host's Start: enough delay for controls to cross the network in time
local function startRun()
    if not (theirs and Net.connected) then return end
    local delay = math.max(3, math.min(15, math.ceil((ping() or 100) / 2 / 1000 * 60) + 2))
    local seed = os.time() % 1000000 * 1000 + math.floor(love.timer.getTime() * 1000) % 1000
    local c1, s1, c2, s2 = CLASS_IDS[mine], Skins.choices(), theirs.class, theirs.skins
    Net.send(table.concat({ "start", seed, delay, c1, s1, c2, s2 }, " "))
    begin(seed, delay, c1, s1, c2, s2)
end

local function receive(text)
    if timing(text) then return end
    if playing and Lockstep.receive(text) then return end
    local classId, skins = text:match("^pick (%a+) ([%d,]+)$")
    if classId and Classes.get(classId) then
        theirs = { class = classId, skins = skins }
        return
    end
    if text == "unpick" then
        theirs = nil
        return
    end
    local seed, delay, c1, s1, c2, s2 = text:match("^start (%d+) (%d+) (%a+) ([%d,]+) (%a+) ([%d,]+)$")
    if seed and Net.role == "guest" then
        begin(tonumber(seed), tonumber(delay), c1, s1, c2, s2)
        return
    end
    if text == "lobby" then
        if playing then Online.lobby() end
        return
    end
    if playing then deps.message(text) end
end

local function state(what)
    if what == "joined" then
        timings, timedAt = {}, 0
        screen, message, ready, theirs = "lobby", nil, false, nil
        return
    end
    if playing then
        -- whoever is left carries on alone
        if what == "left" or what == "lost" then
            playing = false
            Lockstep.partnerLeft()
            deps.partnerLeft()
        end
        return
    end
    ready, theirs = false, nil
    if Net.role == "host" then
        screen = "host"
        message = what == "version" and "Your partner has a different version of the game. You both need the latest."
            or "Your partner left."
        return
    end
    local why = what == "version" and "The host has a different version of the game. You both need the latest."
        or what == "lost" and "The connection was lost."
        or "Couldn't reach the host. Check the address, and that they are hosting."
    local wasLobby = screen == "lobby"
    disconnect()
    screen, message = "join", why
    if wasLobby then deps.show() end
end

function Online.setup(newDeps)
    deps = newDeps
    Net.onMessage, Net.onState = receive, state
    address = love.filesystem.getInfo(ADDRESS_FILE) and love.filesystem.read(ADDRESS_FILE) or ""
    -- the connection is looked after on every screen, so it hangs off the event pump
    local pump = love.event.pump
    love.event.pump = function(...)
        pump(...)
        Net.update()
        keepTiming()
    end
end

-- On closing the game, so the partner hears at once
function Online.quit()
    Net.close()
end

function Online.send(text)
    Net.send(text)
end

function Online.open()
    if screen ~= "lobby" or not Net.connected then
        screen = Net.role == "host" and "host" or Net.role == "guest" and "join" or "choose"
    end
    message = nil
end

-- A line for the screen during a run, and whether it is bad news
function Online.status()
    if not deps or not deps.coop() then return end
    if not Net.connected then return "Your partner has gone: playing on alone", true end
    local second = Lockstep.mismatch()
    local ms = ping()
    local line = "Online" .. (ms and "  -  " .. ms .. " ms" or "")
        .. (second and "  -  OUT OF SYNC at second " .. second or "  -  in sync")
    if Lockstep.stalled() > WAIT_NOTICE then line = line .. "  -  waiting for your partner" end
    return line, second ~= nil
end

--
-- The screen
--

local function act(action)
    if action == "host" then startHosting()
    elseif action == "join" then screen, message = "join", nil
    elseif action == "connect" then startJoining()
    elseif action == "ready" then
        ready = not ready
        Net.send(ready and "pick " .. pickNote() or "unpick")
    elseif action == "play" then startRun()
    elseif action == "stop" then
        disconnect()
        screen, message = "choose", nil
    elseif action == "back" then Online.leave()
    end
end

local function choose(n)
    mine = (n - 1) % #CLASS_IDS + 1
    if ready then Net.send("pick " .. pickNote()) end
end

local function classRect(i)
    return 120, 168 + (i - 1) * 34, 190, 30
end

local function layout()
    local list = {}
    local function add(label, action, y, x, w)
        table.insert(list, { x = x or 270, y = y, w = w or 260, h = 38, label = label, action = action })
    end
    if screen == "choose" then
        add("Host a game", "host", 250)
        add("Join a game", "join", 298)
        add("Back", "back", 370)
    elseif screen == "host" then
        add("Stop hosting", "stop", 430)
    elseif screen == "lobby" then
        if Net.role == "host" then
            if theirs then add("Start", "play", 430, 400, 140) end
        else
            add(ready and "Change" or "Ready", "ready", 430, 400, 140)
        end
        add("Leave", "stop", 430, 550, 130)
    else
        if Net.role ~= "guest" then add("Connect", "connect", 328) end
        add(Net.role == "guest" and "Leave" or "Back", Net.role == "guest" and "stop" or "back", 404)
    end
    return list
end

function Online.keypressed(key)
    if key == "escape" then
        if screen == "choose" then act("back") else act("stop") end
        return
    end
    local enter = key == "return" or key == "kpenter"
    if screen == "lobby" then
        if key == "w" or key == "up" then choose(mine - 1)
        elseif key == "s" or key == "down" then choose(mine + 1)
        elseif enter or key == "space" then act(Net.role == "host" and "play" or "ready")
        end
    elseif screen == "join" and Net.role ~= "guest" then
        if key == "backspace" then
            address = address:sub(1, -2)
        elseif key == "v" and love.keyboard.isDown("lgui", "rgui", "lctrl", "rctrl") then
            address = (address .. love.system.getClipboardText()):gsub("[^%w%.%-]", ""):sub(1, 60)
        elseif enter then
            act("connect")
        end
    elseif enter and screen == "choose" then
        act("host")
    end
end

function Online.textinput(typed)
    if screen == "join" and Net.role ~= "guest" and typed:match("^[%w%.%-]+$") then
        if love.keyboard.isDown("lgui", "rgui", "lctrl", "rctrl") then return end
        address = (address .. typed):sub(1, 60)
    end
end

function Online.mousepressed(x, y, button)
    if button ~= 1 then return end
    if screen == "lobby" then
        for i = 1, #CLASS_IDS do
            local rx, ry, w, h = classRect(i)
            if x >= rx and x <= rx + w and y >= ry and y <= ry + h then
                choose(i)
                return
            end
        end
    end
    for _, b in ipairs(layout()) do
        if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
            act(b.action)
            return
        end
    end
end

local function line(font, text, y, r, g, b, x, w)
    love.graphics.setFont(font)
    love.graphics.setColor(r or 1, g or 1, b or 1, 1)
    love.graphics.printf(text, x or 110, y, w or 580, "center")
end

-- A character's picture, in the skin they were picked with
local function portrait(classId, skins, x, y)
    local class = Classes.get(classId)
    local sprite = Skins.sprites(skins)[class.sprite]
    if not sprite then return end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(sprite.image, love.graphics.newQuad(0, 0, 32, 32, sprite.image:getDimensions()), x, y, 0, 3, 3, 16, 16)
end

local function drawLobby()
    line(fonts.text, "W / S or click", 144, 0.85, 0.85, 0.9, 120, 190)
    for i, id in ipairs(CLASS_IDS) do
        local x, y, w, h = classRect(i)
        love.graphics.setColor(0.45, 0.36, 0.75, i == mine and 0.85 or 0.2)
        love.graphics.rectangle("fill", x, y, w, h, 6, 6)
        line(fonts.text, Classes.get(id).name, y + 6, 1, 1, 1, x, w)
    end
    line(fonts.big, "You", 160, 1, 0.9, 0.5, 340, 150)
    portrait(CLASS_IDS[mine], Skins.choices(), 415, 250)
    line(fonts.text, Classes.get(CLASS_IDS[mine]).name, 310, 1, 1, 1, 340, 150)
    line(fonts.big, "Partner", 160, 0.6, 0.85, 1, 510, 150)
    if theirs then
        portrait(theirs.class, theirs.skins, 585, 250)
        line(fonts.text, Classes.get(theirs.class).name, 310, 1, 1, 1, 510, 150)
    else
        line(fonts.big, "?", 232, 0.5, 0.5, 0.6, 510, 150)
        line(fonts.text, Net.role == "host" and "choosing..." or "the host", 310, 0.7, 0.7, 0.78, 510, 150)
    end
    local hint = Net.role == "host" and (theirs and "Press Start when you're ready." or "Waiting for your partner to be ready.")
        or ready and "Ready. Waiting for the host to start." or "Press Ready when you've chosen."
    line(fonts.text, hint, 380, 0.85, 0.85, 0.9, 340, 340)
end

function Online.draw()
    fonts = fonts or { title = love.graphics.newFont(30), big = love.graphics.newFont(22),
                       text = love.graphics.newFont(15) }
    love.graphics.setColor(0.05, 0.04, 0.09, 0.94)
    love.graphics.rectangle("fill", 90, 90, 620, 420, 12, 12)
    love.graphics.setColor(0.55, 0.45, 0.85, 1)
    love.graphics.rectangle("line", 90, 90, 620, 420, 12, 12)
    line(fonts.title, "PLAY ONLINE", 100)

    if screen == "choose" then
        line(fonts.text, "Fight side by side with a partner on another computer.", 180, 0.85, 0.85, 0.9)
    elseif screen == "lobby" then
        drawLobby()
    elseif screen == "host" then
        local a = addresses or {}
        line(fonts.text, "Give your partner this address:", 160, 0.85, 0.85, 0.9)
        line(fonts.big, a.tailscale or "Tailscale not found", 186, 1, 0.88, 0.5)
        if a.lan then line(fonts.text, "On the same Wi-Fi: " .. a.lan, 222, 0.7, 0.7, 0.78) end
        line(fonts.big, "Waiting for your partner...", 292)
    elseif Net.role == "guest" then
        line(fonts.big, "Connecting to " .. address .. "...", 240)
    else
        line(fonts.text, "The host's address (type it, or Cmd+V to paste):", 220, 0.85, 0.85, 0.9)
        love.graphics.setColor(0, 0, 0, 0.8)
        love.graphics.rectangle("fill", 220, 252, 360, 44, 6, 6)
        love.graphics.setColor(1, 0.88, 0.5, 1)
        love.graphics.rectangle("line", 220, 252, 360, 44, 6, 6)
        local caret = math.floor(love.timer.getTime() * 2) % 2 == 0 and "_" or " "
        line(fonts.big, address .. caret, 260)
    end
    if message then line(fonts.text, message, 480, 1, 0.55, 0.45) end

    local mx, my = love.mouse.getPosition()
    for _, b in ipairs(layout()) do
        local over = mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h
        love.graphics.setColor(0.2, 0.16, 0.34, over and 1 or 0.7)
        love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 7, 7)
        love.graphics.setColor(0.7, 0.62, 1, over and 1 or 0.6)
        love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 7, 7)
        line(fonts.text, b.label, b.y + 10, 1, 1, 1, b.x, b.w)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Online
