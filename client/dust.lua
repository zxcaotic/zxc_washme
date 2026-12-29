-- Dust that settles on every window of every dirty car by itself, over the whole glass. The dirt is the game's own: driving makes a car dirty,
-- every car wash takes it off again. Cars are looked through once a second; the sheets hang on the cars, so nothing runs per frame.
Dust = {}
local CLEAN = 'zxc_washme_clean' -- state bag of a car: one bit for every window that was wiped
local on, count, fading = {}, 0, false -- car and window -> { car, win, obj, name, alpha, goal }
local blocked, skip = {}, {}
for _, model in ipairs(Config.Blocked) do blocked[model & 0xFFFFFFFF] = true end
for _, win in ipairs(Config.Dirt.bare or {}) do skip[win] = true end

local function slot(car, win) return car * 8 + win end
local function wiped(car) return NetworkGetEntityIsNetworked(car) and tonumber(Entity(car).state[CLEAN]) or 0 end

-- how much of the dust shows at this much dirt, as alpha: thin at first, all of it at Config.Dirt.thick
local function strength(dirt)
    local k = (dirt - Config.Dirt.dust) / math.max(0.1, Config.Dirt.thick - Config.Dirt.dust)
    return math.floor(255 * (0.38 + 0.62 * Kit.clamp(k, 0.0, 1.0)))
end
function Dust.wiped(car, win) return wiped(car) & (1 << win) ~= 0 end
-- true if there is dust on this window
function Dust.on(car, win) return Config.Dirt.dust and not skip[win] and GetVehicleDirtLevel(car) >= Config.Dirt.dust and not Dust.wiped(car, win) or false end
function Dust.goal(car, win) return Dust.on(car, win) and strength(GetVehicleDirtLevel(car)) or 0 end
function Dust.alpha(car, win) local e = on[slot(car, win)]; return e and e.alpha or 0 end

local function drop(id)
    local e = on[id]
    if not e then return end
    on[id], count = nil, count - 1
    Glass.free(e.obj, e.name)
end
function Dust.drop(car, win) drop(slot(car, win)) end

local function fade()
    if fading then return end
    fading = true
    CreateThread(function()
        local busy = true
        while busy do
            busy = false
            for id, e in pairs(on) do
                if e.obj and e.alpha ~= e.goal then
                    busy = true
                    e.alpha = e.alpha < e.goal and math.min(e.goal, e.alpha + 9) or math.max(e.goal, e.alpha - 14)
                    if DoesEntityExist(e.obj) then SetEntityAlpha(e.obj, e.alpha, false) end
                    if e.alpha == 0 then drop(id) end
                end
            end
            Wait(40)
        end
        fading = false
    end)
end

-- the sheets that have to be hung up, one after the other: a street full of dirty cars must not cost one long frame
local queue, hanging = {}, false
local AHEAD = 8 -- so many of the next sheets are loaded meanwhile
local function hang()
    if hanging then return end
    hanging = true
    CreateThread(function()
        while queue[1] do
            local id, e = queue[1].id, queue[1].e
            table.remove(queue, 1)
            for i = 1, math.min(AHEAD, #queue) do
                local next = queue[i].e
                if not next.asked and on[queue[i].id] == next then next.asked = Glass.plain(next.place); RequestModel(next.asked) end
            end
            if on[id] ~= e then
                if e.asked then SetModelAsNoLongerNeeded(e.asked) end
            else
                local size = Shapes[e.place[1]][1]
                local txd = Film.plain(size)
                while not txd and on[id] == e do Wait(100); txd = Film.plain(size) end
                local obj, name
                if on[id] == e then obj, name = Glass.sheet(e.car, e.win, e.place, txd, true) end
                if on[id] ~= e then Glass.free(obj, name)
                elseif not obj then on[id], count = nil, count - 1
                else
                    e.obj, e.name = obj, name
                    SetEntityAlpha(obj, 0, false)
                    fade()
                end
                Wait(0)
            end
        end
        hanging = false
    end)
end

local function scan()
    local me, list = GetEntityCoords(PlayerPedId()), {}
    if not Glass.hidden() then
        local mine = Glass.inside()
        for _, car in ipairs(GetGamePool('CVehicle')) do
            local d = #(me - GetEntityCoords(car))
            if d < Config.View.dust + 4.0 and car ~= mine then
                local dirt, model = GetVehicleDirtLevel(car), GetEntityModel(car)
                if dirt >= Config.Dirt.dust - 0.4 and not blocked[model & 0xFFFFFFFF] and Glass.places(model) and IsEntityVisible(car) then
                    list[#list + 1] = { car = car, d = d, dirt = dirt, places = Glass.places(model) }
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    local keep = {}
    for i = 1, math.min(#list, Config.View.dusty) do
        local it = list[i]
        local clean = wiped(it.car)
        for win, place in pairs(it.places) do
            local id = slot(it.car, win)
            -- what is there already may stay a little longer, so nothing flickers at the edge
            local near = on[id] or (it.d < Config.View.dust and it.dirt >= Config.Dirt.dust)
            if near and not skip[win] and clean & (1 << win) == 0 and IsVehicleWindowIntact(it.car, win) then
                local w = Glass.on(it.car, win)
                if not (w and w.obj) then keep[id] = { car = it.car, win = win, place = place, goal = strength(it.dirt) } end
            end
        end
    end
    for id, e in pairs(on) do if not keep[id] and e.goal ~= 0 then e.goal = 0; if e.obj then fade() else drop(id) end end end
    for i = 1, math.min(#list, Config.View.dusty) do -- the nearest car first
        for win = 7, 0, -1 do
            local id = slot(list[i].car, win)
            local it, e = keep[id], on[id]
            if it and not e then
                e = { car = it.car, win = win, place = it.place, alpha = 0, goal = it.goal }
                on[id], count = e, count + 1
                queue[#queue + 1] = { id = id, e = e }
            elseif it and math.abs(e.goal - it.goal) > 3 then e.goal = it.goal; if e.obj then fade() end end
        end
    end
    if queue[1] then hang() end
end

if Config.Dirt.dust then
    CreateThread(function()
        while true do
            for _ = 1, count > 0 and 4 or 1 do
                Wait(count > 0 and 250 or 1000)
                local gone = {} -- a car that is gone must not leave its dust in the air
                for id, e in pairs(on) do
                    if gone[e.car] == nil then gone[e.car] = not DoesEntityExist(e.car) end
                    if gone[e.car] then drop(id) end
                end
            end
            scan()
        end
    end)
end

function Dust.refresh() for id in pairs(on) do drop(id) end end -- the place on some model was changed
function Dust.stop() Dust.refresh() end
