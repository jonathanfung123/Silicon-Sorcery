-- The connection between two players, over LÖVE's built-in enet: one hosts, one
-- joins by address. Messages are short strings, delivered in order. Both must be
-- running the same version of the game, which is checked as they connect.

local enet = require 'enet'

local Net = {}

Net.PORT = 22122
Net.role = nil              -- "host", "guest" or nil
Net.connected = false       -- the partner is there and runs the same version
Net.onMessage = nil         -- (text)
Net.onState = nil           -- (what): "joined", "left", "lost", "unreachable" or "version"

local host, peer
local version

-- A fingerprint of everything that decides how the game plays
function Net.version()
    if version then return version end
    local files = {}
    local function look(folder)
        for _, name in ipairs(love.filesystem.getDirectoryItems(folder)) do
            local path = folder == "" and name or folder .. "/" .. name
            local info = love.filesystem.getInfo(path)
            if info.type == "directory" then
                look(path)
            elseif name:match("%.lua$") or name:match("%.ink$") then
                table.insert(files, path)
            end
        end
    end
    look("")
    table.sort(files)
    local all = {}
    for _, path in ipairs(files) do
        table.insert(all, path)
        table.insert(all, (love.filesystem.read(path):gsub("\r", "")))
    end
    version = love.data.encode("string", "hex", love.data.hash("md5", table.concat(all, "\n")))
    return version
end

local function tell(what)
    if Net.onState then Net.onState(what) end
end

-- Gives up on a silent partner after a few seconds rather than half a minute
local function impatient(p)
    p:timeout(8, 3000, 8000)
end

function Net.close()
    if peer then peer:disconnect_now() end
    if host then
        host:flush()
        host:destroy()
    end
    host, peer = nil, nil
    Net.role, Net.connected = nil, false
end

-- Starts listening. False if the port is already in use.
function Net.host()
    Net.close()
    host = enet.host_create("*:" .. Net.PORT, 1)
    if not host then return false end
    Net.role = "host"
    return true
end

-- Starts connecting. False if the address makes no sense.
function Net.join(address)
    Net.close()
    host = enet.host_create()
    local ok, result = pcall(host.connect, host, address .. ":" .. Net.PORT)
    if not ok or not result then
        Net.close()
        return false
    end
    peer = result
    impatient(peer)
    Net.role = "guest"
    return true
end

function Net.send(text)
    if peer and Net.connected then peer:send(text) end
end

-- Round trip to the partner, in milliseconds
function Net.ping()
    return peer and Net.connected and peer:round_trip_time() or nil
end

local function receive(text, from)
    if Net.role == "host" and not Net.connected then
        if from ~= peer then return end
        if text == "hello " .. Net.version() then
            Net.connected = true
            peer:send("welcome")
            tell("joined")
        else
            peer:send("version")
            peer:disconnect_later()
            tell("version")
        end
    elseif Net.role == "guest" and not Net.connected then
        if text == "welcome" then
            Net.connected = true
            tell("joined")
        elseif text == "version" then
            Net.close()
            tell("version")
        end
    elseif Net.onMessage then
        Net.onMessage(text)
    end
end

-- Call every frame
function Net.update()
    -- a message can close the connection, so `host` is looked at again each time
    while host do
        local ok, event = pcall(host.service, host, 0)
        if not ok or not event then break end
        if event.type == "connect" then
            if Net.role == "host" then
                peer = event.peer
                impatient(peer)
            else
                event.peer:send("hello " .. Net.version())
            end
        elseif event.type == "receive" then
            receive(event.data, event.peer)
        elseif event.type == "disconnect" then
            if Net.role == "host" then
                local was = Net.connected
                if event.peer == peer then peer, Net.connected = nil, false end
                if was then tell("left") end
            else
                local was = Net.connected
                Net.close()
                tell(was and "lost" or "unreachable")
            end
        end
    end
    if host then host:flush() end
end

return Net
