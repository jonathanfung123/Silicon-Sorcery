-- Playing with a partner online: the Host / Join screen, and passing a run from the
-- one who plays to the one who watches. Nothing about monsters or health is sent:
-- the watcher's game plays the same run from the same controls (see replay.lua).

local Net = require 'net'
local Replay = require 'replay'
local Records = require 'records'

local Online = {}

local ADDRESS_FILE = "last_host"
local QUIET_AFTER = 0.7         -- seconds without a step before the host counts as waiting

local deps                      -- from main.lua: startRun, startGame, show, openMenu
local screen = "choose"         -- "choose", "host" or "join"
local address = ""
local message                   -- why something didn't work
local addresses                 -- where the host can be reached
local sending                   -- the host's current run is going to the partner
local watching                  -- the guest is following a run
local lastStep = 0
local synced                    -- the guest's latest checksum: true, false or nil
local savedRecords              -- whether Records was off before watching
local fonts

local buttons = {}              -- the ones on screen now: { x, y, w, h, label, action }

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

local function stopWatching()
    if not watching then return end
    watching = false
    Replay.stop()
    Records.disabled = savedRecords
end

local function disconnect()
    stopWatching()
    Replay.sink, sending = nil, false
    Net.close()
    synced = nil
end

-- Leaving, from the screen or by Escape while watching
function Online.leave()
    disconnect()
    screen, message = "choose", nil
    deps.openMenu()
end

-- The host's recorded lines, as they happen
local function sink(line)
    if line:match("^begin ") then
        sending = Net.connected
        synced = nil
    end
    if sending then Net.send(line) end
    if line == "end" then sending = false end
end

local function startHosting()
    disconnect()
    if not Net.host() then
        message = "Couldn't listen on port " .. Net.PORT .. ". Is another copy already hosting?"
        return
    end
    Replay.sink = sink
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

local function receive(text)
    if Net.role == "host" then
        local verdict = text:match("^sync (%a+)")
        if verdict then synced = verdict == "ok" end
        return
    end
    local seed, classId, skins = text:match("^begin (%d+) (%a+) ([%d,]+)$")
    if seed then
        if not watching then savedRecords = Records.disabled end
        watching, synced, lastStep = true, nil, love.timer.getTime()
        Records.disabled = true     -- the host's run isn't yours
        deps.startRun(tonumber(seed), classId, skins)
        Replay.listen()
    elseif text == "end" then
        if watching then
            stopWatching()
            screen = "join"
            deps.show()             -- back to waiting for the next run
        end
    elseif watching then
        if text:match("^s ") then lastStep = love.timer.getTime() end
        Replay.feed(text)
    end
end

local function state(what)
    if Net.role == "host" then
        if what == "joined" then
            message = nil
        elseif what == "left" then
            sending, synced = false, nil
            message = "Your partner left."
        elseif what == "version" then
            message = "Your partner has a different version of the game. You both need the latest."
        end
        return
    end
    if what == "joined" then
        message = nil
        return
    end
    local why = what == "version" and "The host has a different version of the game. You both need the latest."
        or what == "lost" and "The connection was lost."
        or "Couldn't reach the host. Check the address, and that they are hosting."
    local wasWatching = watching
    disconnect()
    screen, message = "join", why
    if wasWatching then deps.show() end
end

function Online.setup(newDeps)
    deps = newDeps
    Net.onMessage, Net.onState = receive, state
    Replay.onCheck = function(matched)
        if watching then
            synced = matched and synced ~= false
            Net.send("sync " .. (synced and "ok" or "bad"))
        end
    end
    address = love.filesystem.getInfo(ADDRESS_FILE) and love.filesystem.read(ADDRESS_FILE) or ""
    -- the connection is looked after on every screen, so it hangs off the event pump
    local pump = love.event.pump
    love.event.pump = function(...)
        pump(...)
        Net.update()
    end
end

-- On closing the game, so the partner hears at once
function Online.quit()
    Net.close()
end

function Online.watching()
    return watching
end

function Online.open()
    screen = Net.role == "host" and "host" or Net.role == "guest" and "join" or "choose"
    message = nil
end

-- A line for the screen during a run, or nil
function Online.status()
    if not Net.role then return end
    local ping = Net.ping()
    local delay = ping and ("  -  " .. ping .. " ms") or ""
    if Net.role == "host" then
        if not Net.connected then return "Online: waiting for a partner" end
        if not sending then return "Partner connected: they'll see your next new game" .. delay end
        local sync = synced == nil and "" or synced and "  -  in sync" or "  -  OUT OF SYNC"
        return "Partner watching" .. delay .. sync, synced == false
    end
    if not watching then return end
    local sync = Replay.problem() and "OUT OF SYNC: " .. Replay.problem() or "in sync"
    local quiet = love.timer.getTime() - lastStep > QUIET_AFTER and "  -  host is choosing or paused" or ""
    return "Watching" .. delay .. "  -  " .. sync .. quiet .. "  (Esc leaves)", Replay.problem() ~= nil
end

--
-- The screen
--

local function act(action)
    if action == "host" then startHosting()
    elseif action == "join" then screen, message = "join", nil
    elseif action == "connect" then startJoining()
    elseif action == "play" then deps.startGame()
    elseif action == "menu" then deps.openMenu()        -- the connection stays up
    elseif action == "stop" then
        disconnect()
        screen, message = "choose", nil
    elseif action == "back" then Online.leave()
    end
end

local function layout()
    local list = {}
    local function add(label, action, y)
        table.insert(list, { x = 270, y = y, w = 260, h = 38, label = label, action = action })
    end
    if screen == "choose" then
        add("Host a game", "host", 250)
        add("Join a game", "join", 298)
        add("Back", "back", 370)
    elseif screen == "host" then
        if Net.connected then add("Start a game", "play", 352) end
        add("Main menu (stay connected)", "menu", 404)
        add("Stop hosting", "stop", 452)
    else
        if Net.role ~= "guest" then add("Connect", "connect", 328) end
        add(Net.role == "guest" and "Leave" or "Back", Net.role == "guest" and "stop" or "back", 404)
    end
    return list
end

function Online.keypressed(key)
    if key == "escape" then
        if screen == "choose" then act("back")
        elseif screen == "host" then act("menu")
        else act("stop") end
        return
    end
    if screen == "join" and Net.role ~= "guest" then
        if key == "backspace" then
            address = address:sub(1, -2)
        elseif key == "v" and love.keyboard.isDown("lgui", "rgui", "lctrl", "rctrl") then
            address = (address .. love.system.getClipboardText()):gsub("[^%w%.%-]", ""):sub(1, 60)
        elseif key == "return" or key == "kpenter" then
            act("connect")
        end
    elseif key == "return" or key == "kpenter" then
        if screen == "choose" then act("host")
        elseif screen == "host" and Net.connected then act("play") end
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
    for _, b in ipairs(layout()) do
        if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
            act(b.action)
            return
        end
    end
end

local function line(font, text, y, r, g, b)
    love.graphics.setFont(font)
    love.graphics.setColor(r or 1, g or 1, b or 1, 1)
    love.graphics.printf(text, 110, y, 580, "center")
end

function Online.draw()
    fonts = fonts or { title = love.graphics.newFont(30), big = love.graphics.newFont(22),
                       text = love.graphics.newFont(15) }
    love.graphics.setColor(0.05, 0.04, 0.09, 0.94)
    love.graphics.rectangle("fill", 90, 90, 620, 420, 12, 12)
    love.graphics.setColor(0.55, 0.45, 0.85, 1)
    love.graphics.rectangle("line", 90, 90, 620, 420, 12, 12)
    line(fonts.title, "PLAY ONLINE", 112)

    if screen == "choose" then
        line(fonts.text, "One of you plays and the other watches the same game.\n"
            .. "Playing side by side comes later.", 170, 0.85, 0.85, 0.9)
    elseif screen == "host" then
        local a = addresses or {}
        line(fonts.text, "Give your partner this address:", 160, 0.85, 0.85, 0.9)
        line(fonts.big, a.tailscale or "Tailscale not found", 186, 1, 0.88, 0.5)
        if a.lan then line(fonts.text, "On the same Wi-Fi: " .. a.lan, 222, 0.7, 0.7, 0.78) end
        if Net.connected then
            line(fonts.big, "Your partner is connected", 292, 0.5, 1, 0.6)
        else
            line(fonts.big, "Waiting for your partner...", 292)
        end
    elseif Net.role == "guest" then
        if Net.connected then
            line(fonts.big, "Connected", 220, 0.5, 1, 0.6)
            line(fonts.text, "Waiting for the host to start a new game.", 262)
        else
            line(fonts.big, "Connecting to " .. address .. "...", 240)
        end
    else
        line(fonts.text, "The host's address (type it, or Cmd+V to paste):", 220, 0.85, 0.85, 0.9)
        love.graphics.setColor(0, 0, 0, 0.8)
        love.graphics.rectangle("fill", 220, 252, 360, 44, 6, 6)
        love.graphics.setColor(1, 0.88, 0.5, 1)
        love.graphics.rectangle("line", 220, 252, 360, 44, 6, 6)
        local caret = math.floor(love.timer.getTime() * 2) % 2 == 0 and "_" or " "
        line(fonts.big, address .. caret, 260)
    end
    if message then line(fonts.text, message, 476, 1, 0.55, 0.45) end

    local mx, my = love.mouse.getPosition()
    for _, b in ipairs(layout()) do
        local over = mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h
        love.graphics.setColor(0.2, 0.16, 0.34, over and 1 or 0.7)
        love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 7, 7)
        love.graphics.setColor(0.7, 0.62, 1, over and 1 or 0.6)
        love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 7, 7)
        line(fonts.text, b.label, b.y + 10)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return Online
