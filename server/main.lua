-- Keeps what is written on which window of which car. A client only sends lines of a finger; who may write, where and how much is decided here,
-- and a line goes only to the players who can see that car.
local NAME = 'zxc_washme'
local CAR, CLEAN, HAND = 'zxc_washme', 'zxc_washme_clean', 'zxc_washme_hand' -- state bags of a car, of its wiped windows, and of a player
local NEAR = 9.0 -- metres between a writer and the middle of the car, long trucks included
local cars, byNet = {}, {}   -- id -> one window with a writing, net id -> window -> id. Two people can write on two windows of the same car
local jobs = {}              -- player -> { id, clip, since, own = lines drawn in this visit }
local garage = {}            -- plate and model -> { list = window -> writing, stop = until when }
local last, buckets = {}, {} -- player -> when they finished, player -> tokens
local counter, looping = 0, false

local blocked = {}
for _, model in ipairs(Config.Blocked) do blocked[model & 0xFFFFFFFF] = true end


local function say(src, key, ...) TriggerClientEvent(NAME .. ':say', src, key, ...) end
local function ended(src, why) TriggerClientEvent(NAME .. ':ended', src, why) end

-- a bucket of tokens for every player and kind of message: a burst is fine, a flood is not
local function pace(src, what, burst, perSecond)
    local mine = buckets[src] or {}
    buckets[src] = mine
    local now, b = GetGameTimer(), mine[what]
    if not b then b = { n = burst, t = now }; mine[what] = b end
    b.n, b.t = math.min(burst, b.n + (now - b.t) / 1000 * perSecond), now
    if b.n < 1 then return false end
    b.n = b.n - 1
    return true
end

local function finite(v, limit) return type(v) == 'number' and v == v and math.abs(v) <= limit end
-- a place for the sheet as it came from a client, cleaned, or nil
local function placed(p)
    if type(p) ~= 'table' or type(p[1]) ~= 'string' or not Shapes[p[1]] then return nil end
    if not (finite(p[2], 1.0) and finite(p[3], 6.0) and finite(p[4], 3.0) and finite(p[5], 180.0) and finite(p[6] or 0, 180.0) and finite(p[7] or 0, 180.0)) then return nil end
    local function r(v) return math.floor(v * 10000 + 0.5) / 10000 end
    return { p[1], r(p[2]), r(p[3]), r(p[4]), r(p[5]), r(p[6] or 0), r(p[7] or 0) }
end

-- places an admin saved with /washmeadmin fit
local fits = {} -- model -> window -> place
local function fit(model, win, place)
    if not place then return end
    fits[model] = fits[model] or {}
    fits[model][tostring(win)] = place
end
for model, place in pairs(json.decode(GetResourceKvpString('fits') or '{}') or {}) do -- saved by version 1.0, which only knew rear windows
    if type(place) == 'table' and type(place[1]) == 'string' and place[1]:match('^[lms]%d$') then fit(model, 7, placed(place)) end
end
for model, places in pairs(json.decode(GetResourceKvpString('fits2') or '{}') or {}) do
    for win, place in pairs(places) do fit(model, win, placed(place)) end
end
GlobalState.zxc_washme_fits = fits

local function key(car) return ('%s|%d'):format(car.plate, car.model) end

local function tell(car, except, event, ...)
    for src in pairs(car.viewers) do
        if src ~= except then
            local ped = GetPlayerPed(src)
            if ped == 0 or #(GetEntityCoords(ped) - GetEntityCoords(car.ent)) > Config.View.distance * 2 + 50.0 then car.viewers[src] = nil -- it asks again when it comes back
            else TriggerClientEvent(NAME .. ':' .. event, src, car.id, car.rev, ...) end
        end
    end
end

local function release(src)
    local job = jobs[src]
    if not job then return end
    jobs[src] = nil
    last[src] = GetGameTimer()
    local car = cars[job.id]
    if car then car.writer = nil end
    if GetPlayerPed(src) ~= 0 then Player(src).state:set(HAND, false, true) end
    return car, job
end

-- which writings a car carries, for everybody who sees it
local function publish(ent, net)
    local list = {}
    for win, id in pairs(byNet[net] or {}) do list[#list + 1] = { id = id, win = win, place = cars[id].place } end
    Entity(ent).state:set(CAR, list[1] and list or false, true)
end

-- the writing is gone for good. ghost = the car itself is gone too
local function forget(car, why, ghost)
    if not cars[car.id] then return end
    cars[car.id] = nil
    local mine = byNet[car.net]
    if mine and mine[car.win] == car.id then mine[car.win] = nil; if not next(mine) then byNet[car.net] = nil end end
    if car.writer then local src = car.writer; release(src); ended(src, why) end
    if not ghost and DoesEntityExist(car.ent) then publish(car.ent, car.net) end
end

local function parked(car) -- the car left the world: keep the writing for when it comes out of the garage
    if Config.Garage.keep and car.lines[1] and car.plate ~= '' then
        local name = key(car)
        garage[name] = garage[name] or { list = {} }
        garage[name].list[car.win], garage[name].stop = car, os.time() + Config.Garage.hours * 3600
    end
    forget(car, 'why_washed', true)
end

local function watch() -- runs only while something is written somewhere
    if looping then return end
    looping = true
    CreateThread(function()
        while next(cars) do
            Wait(3000)
            for _, car in pairs(cars) do
                if not DoesEntityExist(car.ent) or NetworkGetNetworkIdFromEntity(car.ent) ~= car.net then parked(car) else
                    local dirt = GetVehicleDirtLevel(car.ent)
                    if dirt > car.top then car.top = dirt end
                    if dirt <= Config.Dirt.washed and car.top > Config.Dirt.washed then forget(car, 'why_washed')
                    else car.plate = GetVehicleNumberPlateText(car.ent) or car.plate end
                end
            end
        end
        looping = false
    end)
end

local function put(car, ent, net)
    counter = counter + 1
    car.id, car.ent, car.net, car.viewers, car.writer, car.rev = counter, ent, net, {}, nil, 0
    car.top = GetVehicleDirtLevel(ent)
    byNet[net] = byNet[net] or {}
    cars[car.id], byNet[net][car.win] = car, car.id
    publish(ent, net)
    watch()
    return car
end

local function at(net, win) return cars[(byNet[net] or {})[win] or 0] end
local function clean(ent) return tonumber(Entity(ent).state[CLEAN]) or 0 end

local function points(car)
    local n = 0
    for _, line in ipairs(car.lines) do n = n + Strokes.count(line.bytes) end
    return n
end

-- why this player may not do it now, or nil and the car
local function check(src, net, clip, win)
    if math.type(net) ~= 'integer' or math.type(win) ~= 'integer' or win < 0 or win > 7 or (clip ~= 'write' and clip ~= 'wipe') then return 'why_failed' end
    local ent, ped = NetworkGetEntityFromNetworkId(net), GetPlayerPed(src)
    if ent == 0 or ped == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then return 'why_failed' end
    if jobs[src] or not Bridge.canUse(src) then return 'why_failed' end
    if #(GetEntityCoords(ped) - GetEntityCoords(ent)) > NEAR or GetPlayerRoutingBucket(src) ~= GetEntityRoutingBucket(ent) then return 'why_none' end
    if GetVehiclePedIsIn(ped, false) ~= 0 then return 'why_failed' end
    if #GetEntityVelocity(ent) > 0.8 then return 'why_moving' end
    local car = at(net, win)
    if car and car.writer then return 'why_busy' end
    if clip == 'wipe' then
        if not Config.Wipe.on then return 'why_bare' end
        if not car and (not Config.Dirt.dust or GetVehicleDirtLevel(ent) < Config.Dirt.dust - 1.0 or clean(ent) & (1 << win) ~= 0) then return 'why_bare' end
        return nil, ent
    end
    if blocked[GetEntityModel(ent) & 0xFFFFFFFF] then return 'why_blocked' end
    if last[src] and GetGameTimer() - last[src] < Config.Drawing.pause * 1000 then return 'why_pause' end
    if not car and (GetVehicleDirtLevel(ent) < Config.Dirt.write - 1.0 or clean(ent) & (1 << win) ~= 0) then return 'why_clean' end -- the server only knows whole numbers
    return nil, ent
end

RegisterNetEvent(NAME .. ':begin', function(net, clip, win, own)
    local src = source
    if not pace(src, 'begin', 4, 1.0) then return end
    local why, ent = check(src, net, clip, win)
    if why then return TriggerClientEvent(NAME .. ':begun', src, net, nil, why) end
    local car = at(net, win) or put({ win = win, model = GetEntityModel(ent), plate = GetVehicleNumberPlateText(ent) or '', place = placed(own), lines = {} }, ent, net)
    car.writer = src
    jobs[src] = { id = car.id, clip = clip, since = GetGameTimer(), own = {} }
    Player(src).state:set(HAND, { id = car.id, clip = clip }, true)
    TriggerClientEvent(NAME .. ':begun', src, net, car.id)
end)

local function all(car)
    local list = {}
    for i, line in ipairs(car.lines) do list[i] = line.bytes end
    return list
end
RegisterNetEvent(NAME .. ':get', function(id)
    local src = source
    local car = math.type(id) == 'integer' and cars[id]
    if not car or not pace(src, 'get', 24, 4.0) then return end
    car.viewers[src] = true
    TriggerClientEvent(NAME .. ':lines', src, id, car.rev, all(car))
end)

-- the car this player is writing on right now
local function mine(src, clip)
    local job = jobs[src]
    local car = job and job.clip == clip and cars[job.id]
    if not car or not DoesEntityExist(car.ent) then return end
    if #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(car.ent)) > NEAR then return end
    return car, job
end

RegisterNetEvent(NAME .. ':line', function(bytes, ms)
    local src = source
    local car, job = mine(src, 'write')
    if not car then return end
    if not Strokes.valid(bytes) or not finite(ms, 60000) or #car.lines >= Config.Drawing.lines + 20 or points(car) + Strokes.count(bytes) > Config.Drawing.points + Strokes.most
        or not pace(src, 'line', 60, 12.0) then
        return TriggerClientEvent(NAME .. ':lines', src, car.id, car.rev, all(car)) -- it was not taken: this is what the window looks like
    end
    if Strokes.more(bytes) and job.own[1] then job.own[#job.own] = job.own[#job.own] + 1 else job.own[#job.own + 1] = 1 end
    car.lines[#car.lines + 1] = { bytes = bytes, by = src, name = job.name or Bridge.nameOf(src):sub(1, 60) }
    job.name = car.lines[#car.lines].name
    car.rev = car.rev + 1
    tell(car, src, 'line', bytes, math.floor(math.max(0, ms)))
end)

RegisterNetEvent(NAME .. ':undo', function()
    local src = source
    local car, job = mine(src, 'write')
    local n = car and table.remove(job.own)
    if not n then return end
    for _ = 1, n do car.lines[#car.lines] = nil end
    car.rev = car.rev + 1
    tell(car, src, 'cut', n)
end)

RegisterNetEvent(NAME .. ':finish', function()
    local car = release(source)
    if car and not car.lines[1] then forget(car) end
end)

RegisterNetEvent(NAME .. ':wiped', function()
    local src = source
    local car, job = mine(src, 'wipe')
    if not car or GetGameTimer() - job.since < Config.Wipe.seconds * 1000 - 200 then return end
    release(src)
    -- the window stays clean for a while, then the dust of the car settles on it again
    local ent, net, bit = car.ent, car.net, 1 << car.win
    if Config.Dirt.dust and Config.Wipe.clean > 0 then
        Entity(ent).state:set(CLEAN, clean(ent) | bit, true)
        SetTimeout(math.floor(Config.Wipe.clean * 60000), function()
            if DoesEntityExist(ent) and NetworkGetNetworkIdFromEntity(ent) == net then Entity(ent).state:set(CLEAN, clean(ent) & ~bit, true) end
        end)
    end
    forget(car)
end)

AddEventHandler('playerDropped', function()
    local src = source
    local car = release(src)
    if car and not car.lines[1] then forget(car) end
    for _, other in pairs(cars) do other.viewers[src] = nil end
    last[src], buckets[src] = nil, nil
end)

-- the garage ----------------------------------------------------------------------------------------------------------
AddEventHandler('entityRemoved', function(ent)
    for _, car in pairs(cars) do if car.ent == ent then parked(car) end end
end)
AddEventHandler('entityCreated', function(ent)
    if not next(garage) or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then return end
    CreateThread(function()
        for _, pause in ipairs({ 1500, 3000, 6000 }) do -- a garage script sets plate and dirt a moment after the car is there
            Wait(pause)
            if not DoesEntityExist(ent) then return end
            local net = NetworkGetNetworkIdFromEntity(ent)
            local name = key({ plate = GetVehicleNumberPlateText(ent) or '', model = GetEntityModel(ent) })
            local kept = garage[name]
            if byNet[net] then return end
            if kept then
                if os.time() > kept.stop then garage[name] = nil; return end
                if GetVehicleDirtLevel(ent) > Config.Dirt.washed or Config.Dirt.write <= 0 then garage[name] = nil; for _, car in pairs(kept.list) do put(car, ent, net) end return end
            end
        end
    end)
end)
CreateThread(function() -- once an hour, what nobody came back for
    while Config.Garage.keep do
        Wait(3600000)
        for name, kept in pairs(garage) do if os.time() > kept.stop then garage[name] = nil end end
    end
end)

-- admins ----------------------------------------------------------------------------------------------------------------
local function nearest(src)
    local here, best, near = GetEntityCoords(GetPlayerPed(src)), nil, 15.0
    for _, car in pairs(cars) do
        local d = DoesEntityExist(car.ent) and #(here - GetEntityCoords(car.ent)) or 1e9
        if d < near then best, near = car, d end
    end
    return best
end
-- takes the writings off a car, or off one window of it; how many there were
local function wash(net, win)
    local n = 0
    for i = win or 0, win or 7 do
        local car = at(net, i)
        if car then n = n + 1; forget(car, 'why_washed') end
    end
    return n
end
local function answer(src, name, ...) if src == 0 then print(L(name, ...)) else say(src, name, ...) end end

RegisterCommand(Config.Admin.command, function(src, words)
    if not Bridge.isAdmin(src) then return answer(src, 'admin_denied') end
    local what = words[1]
    if what == 'clearall' then
        local n = 0
        for _, car in pairs(cars) do n = n + 1; forget(car, 'why_washed') end
        garage = {}
        return answer(src, 'say_cleared', n)
    elseif src == 0 or (what ~= 'clear' and what ~= 'who' and what ~= 'fit') then
        return src == 0 and print(Config.Admin.command .. ' clearall') or say(src, '/%s clear | clearall | who | fit', Config.Admin.command)
    elseif what == 'fit' then return TriggerClientEvent(NAME .. ':fit', src) end
    local car = nearest(src)
    if not car then return say(src, 'say_nothing') end
    if what == 'clear' then return say(src, 'say_cleared', wash(car.net)) end
    local names, seen = {}, {}
    for win = 0, 7 do
        local pane = at(car.net, win)
        for _, line in ipairs(pane and pane.lines or {}) do
            local text = ('%s (%d)'):format(line.name, line.by)
            if not seen[text] then seen[text] = true; names[#names + 1] = text end
        end
    end
    say(src, 'say_who', names[1] and table.concat(names, ', ') or '-')
end, false)

RegisterNetEvent(NAME .. ':fitted', function(model, win, place)
    local src = source
    place = placed(place)
    if not Bridge.isAdmin(src) or math.type(model) ~= 'integer' or math.type(win) ~= 'integer' or win < 0 or win > 7 or not place then return end
    fit(tostring(model & 0xFFFFFFFF), win, place)
    SetResourceKvp('fits2', json.encode(fits))
    GlobalState.zxc_washme_fits = fits
    say(src, 'say_saved')
end)

-- for other scripts: exports.zxc_washme:clear(netId) after your own car wash, exports.zxc_washme:has(netId). Both take a window as a second value (0 to 7)
exports('clear', function(net, win) return wash(net, win) > 0 end)
exports('has', function(net, win) if win then return at(net, win) ~= nil end return byNet[net] ~= nil end)

-- what an earlier run of this script left on the cars and players
for _, ent in ipairs(GetAllVehicles()) do
    for _, bag in ipairs({ CAR, CLEAN }) do if Entity(ent).state[bag] then Entity(ent).state:set(bag, false, true) end end
end
for _, src in ipairs(GetPlayers()) do if Player(src).state[HAND] then Player(src).state:set(HAND, false, true) end end
AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for _, car in pairs(cars) do if DoesEntityExist(car.ent) then Entity(car.ent).state:set(CAR, false, true) end end
    for src in pairs(jobs) do if GetPlayerPed(src) ~= 0 then Player(src).state:set(HAND, false, true) end end
end)
