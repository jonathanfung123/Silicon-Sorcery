-- Playing together online: the Host / Join screen, the castle where each picks a
-- character, and the messages during a run. Both computers run the whole game and send
-- each other only their controls (see lockstep.lua).

local Net = require 'net'
local Lockstep = require 'lockstep'
local Classes = require 'classes'
local Skins = require 'skins'
local Castle = require 'castle'

local Online = {}

local ADDRESS_FILE = "last_host"
local WAIT_NOTICE = 0.7         -- seconds stalled before saying we're waiting
local PING_EVERY = 0.4          -- seconds between timing the connection
local PING_KEPT = 9             -- how many timings the ping is the middle of
local SHARE_EVERY = 0.05        -- the least time between telling where we are in the castle
local REPEAT_EVERY = 1          -- ...and the most, so nothing is missed for long

local deps                      -- from main.lua: startCoop, coop, openMenu, show and so on
local screen = "choose"         -- "choose", "host", "join" or "lobby"
local address = ""
local message                   -- why something didn't work
local addresses                 -- where the host can be reached
local playing = false           -- a run with the partner is going
local told = {}                 -- what the partner was last told in the castle, and when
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
    playing, theirs = false, nil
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
-- The castle and the run
--

local function enterCastle()
    screen, message, told = "lobby", nil, {}
    Castle.open(true)
    if theirs then Castle.setPartnerChoice(theirs.class) end
end

-- Back to choosing characters, still connected
function Online.lobby()
    if not Net.connected then return Online.leave() end
    forget()
    enterCastle()
    deps.show()
end

local function begin(seed, delay, c1, s1, c2, s2)
    playing = true
    local localIndex = Net.role == "host" and 1 or 2
    Lockstep.start(localIndex, delay, Net.send)
    deps.startCoop(seed, c1, s1, c2, s2, localIndex)
end

-- Once both have chosen, the host starts: enough delay for controls to cross the
-- network in time
local function startRun()
    local mine = Castle.chosen()
    if not (mine and theirs and Net.connected) then return end
    local delay = math.max(3, math.min(15, math.ceil((ping() or 100) / 2 / 1000 * 60) + 2))
    local seed = os.time() % 1000000 * 1000 + math.floor(love.timer.getTime() * 1000) % 1000
    local skins, c2, s2 = Skins.choices(), theirs.class, theirs.skins
    Net.send(table.concat({ "start", seed, delay, mine, skins, c2, s2 }, " "))
    begin(seed, delay, mine, skins, c2, s2)
end


local function receive(text)
    if timing(text) then return end
    if playing and Lockstep.receive(text) then return end
    local classId, skins = text:match("^pick (%a+) ([%d,]+)$")
    if classId and Classes.get(classId) then
        theirs = { class = classId, skins = skins }
        if not playing then Castle.setPartnerChoice(classId) end
        return
    end
    local room, x, y = text:match("^at (%a+) (%d+) (%d+)$")
    if room then
        if not playing then Castle.setPartner(room, tonumber(x), tonumber(y)) end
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
        timings, timedAt, theirs = {}, 0, nil
        enterCastle()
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
    theirs = nil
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
-- The castle: walk about, choose, and tell each other
--

local function share()
    local now = love.timer.getTime()
    local function tell(kind, text)
        local last = told[kind]
        local since = last and now - last.at or math.huge
        if since >= REPEAT_EVERY or since >= SHARE_EVERY and last.text ~= text then
            Net.send(text)
            told[kind] = { text = text, at = now }
        end
    end
    local walker = Castle.walker()
    tell("at", string.format("at %s %d %d", Castle.room(), walker.x, walker.y))
    local mine = Castle.chosen()
    if mine then tell("pick", "pick " .. mine .. " " .. Skins.choices()) end
end

local function castleStatus()
    local mine = Castle.chosen()
    if mine and theirs then return "Starting..." end
    if mine then return "You: " .. Castle.className(mine) .. "  -  waiting for your partner" end
    if theirs then return "Your partner chose " .. Castle.className(theirs.class) .. "  -  your turn" end
    return "Walk up to a character and confirm"
end

function Online.update(dt)
    if screen ~= "lobby" or playing or not Net.connected then return end
    Castle.update(dt)
    share()
    Castle.setStatus(castleStatus())
    -- not while the host is still reading about another
    if Net.role == "host" and not Castle.popup() then startRun() end
end

function Online.mousemoved(x, y)
    if screen == "lobby" then Castle.mousemoved(x, y) end
end

--
-- The screen
--

local function act(action)
    if action == "host" then startHosting()
    elseif action == "join" then screen, message = "join", nil
    elseif action == "connect" then startJoining()
    elseif action == "stop" then
        disconnect()
        screen, message = "choose", nil
    elseif action == "back" then Online.leave()
    end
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
    else
        if Net.role ~= "guest" then add("Connect", "connect", 328) end
        add(Net.role == "guest" and "Leave" or "Back", Net.role == "guest" and "stop" or "back", 404)
    end
    return list
end

function Online.keypressed(key)
    if screen == "lobby" then
        if Castle.keypressed(key) == "back" then Online.leave() end
        return
    end
    if key == "escape" then
        if screen == "choose" then act("back") else act("stop") end
        return
    end
    local enter = key == "return" or key == "kpenter"
    if screen == "join" and Net.role ~= "guest" then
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
    if screen == "lobby" then
        if Castle.mousepressed(x, y, button) == "back" then Online.leave() end
        return
    end
    if button ~= 1 then return end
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

function Online.draw()
    if screen == "lobby" then
        Castle.draw()
        return
    end
    fonts = fonts or { title = love.graphics.newFont(30), big = love.graphics.newFont(22),
                       text = love.graphics.newFont(15) }
    love.graphics.setColor(0.05, 0.04, 0.09, 0.94)
    love.graphics.rectangle("fill", 90, 90, 620, 420, 12, 12)
    love.graphics.setColor(0.55, 0.45, 0.85, 1)
    love.graphics.rectangle("line", 90, 90, 620, 420, 12, 12)
    line(fonts.title, "PLAY ONLINE", 100)

    if screen == "choose" then
        line(fonts.text, "Fight side by side with a partner on another computer.", 180, 0.85, 0.85, 0.9)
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
