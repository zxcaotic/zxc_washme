-- Dust that settles on the rear window of every dirty car by itself, over the whole glass. The dirt is the game's own: driving makes a car dirty,
-- every car wash takes it off again. Cars are looked through once a second; the sheets hang on the cars, so nothing runs per frame.
Dust = {}
local CLEAN = 'zxc_washme_clean' -- state bag of a car whose window was wiped
local on, count, fading = {}, 0, false -- car -> { obj, name, alpha, goal }
local blocked = {}
for _, model in ipairs(Config.Blocked) do blocked[model & 0xFFFFFFFF] = true end

local function wiped(car) return NetworkGetEntityIsNetworked(car) and Entity(car).state[CLEAN] and true or false end

-- how much of the dust shows at this much dirt, as alpha: thin at first, all of it at Config.Dirt.thick
local function strength(dirt)
    local k = (dirt - Config.Dirt.dust) / math.max(0.1, Config.Dirt.thick - Config.Dirt.dust)
    return math.floor(255 * (0.38 + 0.62 * Kit.clamp(k, 0.0, 1.0)))
end
-- true if there is dust on this window
function Dust.on(car) return Config.Dirt.dust and GetVehicleDirtLevel(car) >= Config.Dirt.dust and not wiped(car) or false end
function Dust.goal(car) return Config.Dirt.dust and Dust.on(car) and strength(GetVehicleDirtLevel(car)) or 0 end
function Dust.alpha(car) return on[car] and on[car].alpha or 0 end
function Dust.wiped(car) return wiped(car) end

function Dust.drop(car)
    local e = on[car]
    if not e then return end
    on[car], count = nil, count - 1
    Glass.free(e.obj, e.name)
end

local function fade()
    if fading then return end
    fading = true
    CreateThread(function()
        local busy = true
        while busy do
            busy = false
            for car, e in pairs(on) do
                if e.obj and e.alpha ~= e.goal then
                    busy = true
                    e.alpha = e.alpha < e.goal and math.min(e.goal, e.alpha + 9) or math.max(e.goal, e.alpha - 14)
                    if DoesEntityExist(e.obj) then SetEntityAlpha(e.obj, e.alpha, false) end
                    if e.alpha == 0 then Dust.drop(car) end
                end
            end
            Wait(40)
        end
        fading = false
    end)
end

local function raise(car, place, goal)
    local e = { alpha = 0, goal = goal }
    on[car], count = e, count + 1
    CreateThread(function()
        local txd = Film.plain(Shapes[place[1]][1])
        while not txd and on[car] == e do Wait(100); txd = Film.plain(Shapes[place[1]][1]) end -- another car of this kind is just making it
        if on[car] ~= e then return end
        local obj, name = Glass.sheet(car, place, txd, true)
        if on[car] ~= e then return Glass.free(obj, name) end
        if not obj then on[car], count = nil, count - 1; return end
        e.obj, e.name = obj, name
        SetEntityAlpha(obj, 0, false)
        fade()
    end)
end

local function scan()
    local me, list = GetEntityCoords(PlayerPedId()), {}
    if not Glass.hidden() then
        for _, car in ipairs(GetGamePool('CVehicle')) do
            local e = on[car]
            local d = #(me - GetEntityCoords(car))
            if d < Config.View.dust + (e and 4.0 or 0.0) then
                local dirt = GetVehicleDirtLevel(car)
                if dirt >= Config.Dirt.dust - (e and 0.4 or 0.0) then
                    local model = GetEntityModel(car)
                    local place = Glass.place(model)
                    local w = place and Glass.on(car)
                    if place and Shapes[place[1]] and not (w and w.obj) and not blocked[model & 0xFFFFFFFF] and IsEntityVisible(car) and IsVehicleWindowIntact(car, 7) and not wiped(car) then
                        list[#list + 1] = { car = car, place = place, d = e and d - 2.0 or d, goal = strength(dirt) }
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    local keep = {}
    for i = 1, math.min(#list, Config.View.dusty) do keep[list[i].car] = list[i] end
    for car, e in pairs(on) do if not keep[car] and e.goal ~= 0 then e.goal = 0; if e.obj then fade() else Dust.drop(car) end end end
    for car, it in pairs(keep) do
        local e = on[car]
        if not e then raise(car, it.place, it.goal) elseif math.abs(e.goal - it.goal) > 3 then e.goal = it.goal; if e.obj then fade() end end
    end
end

if Config.Dirt.dust then
    CreateThread(function()
        while true do
            for _ = 1, count > 0 and 4 or 1 do
                Wait(count > 0 and 250 or 1000)
                for car in pairs(on) do if not DoesEntityExist(car) then Dust.drop(car) end end -- the car is gone, its dust must not stay in the air
            end
            scan()
        end
    end)
end

function Dust.refresh() for car in pairs(on) do Dust.drop(car) end end -- the place on some model was changed
function Dust.stop() Dust.refresh() end
