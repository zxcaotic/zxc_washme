-- Commands, the target script, and the clean end.
-- the car this player stands at, and its windows from there: the best one, and those hardly further away
local function here()
    local me, best = GetEntityCoords(PlayerPedId()), nil
    for _, car in ipairs(GetGamePool('CVehicle')) do
        if #(me - GetEntityCoords(car)) < 9.0 then
            local list = {}
            for _, spot in ipairs(Draw.spots(car)) do
                if spot.d < Config.Drawing.reach and (not list[1] or spot.d < list[1].d + 0.8) then list[#list + 1] = spot end
            end
            if list[1] and (not best or list[1].cost < best[1].cost) then best = list end
        end
    end
    return best
end
local function start(clip)
    local spots = here()
    if not spots then return Kit.toast(L('why_none')) end
    Draw.begin(spots[1].car, clip, spots)
end
-- the target script says which car, and most of them where on it the player looks
local function aim(car, point)
    local spot = Draw.spots(car, point and vector3(point.x, point.y, point.z) or nil)[1]
    return spot and (not point or spot.cost < 1.8) and spot or nil -- not from the wheels or the bumper at the other end
end

if Config.Open.command then
    RegisterCommand(Config.Open.command, function(_, words)
        if words[1] == 'hide' then
            local off = Glass.toggle()
            if off then Dust.refresh() end
            return Kit.toast(L(off and 'say_hidden' or 'say_shown'))
        end
        if words[1] == 'wipe' then if Config.Wipe.on then start('wipe') end return end
        start('write')
    end, false)
end
Kit.bind('write', function() if not IsPauseMenuActive() then start('write') end end)

Bridge.target({
    {
        name = 'zxc_washme_write', icon = 'fas fa-hand-point-up', label = L('do_write'), distance = Config.Drawing.reach,
        can = function(car, point)
            if Draw.busy() or (GetVehicleDirtLevel(car) < Config.Dirt.write and not Glass.any(car)) then return false end
            local spot = aim(car, point)
            return spot ~= nil and (Glass.on(car, spot.win) ~= nil or (GetVehicleDirtLevel(car) >= Config.Dirt.write and not Dust.wiped(car, spot.win)))
        end,
        run = function(car, point) Draw.begin(car, 'write', { aim(car, point) }) end,
    },
    Config.Wipe.on and {
        name = 'zxc_washme_wipe', icon = 'fas fa-hand-sparkles', label = L('do_wipe'), distance = Config.Drawing.reach,
        can = function(car, point)
            if Draw.busy() then return false end
            local spot = aim(car, point)
            return spot ~= nil and (Glass.on(car, spot.win) ~= nil or Dust.on(car, spot.win))
        end,
        run = function(car, point) Draw.begin(car, 'wipe', { aim(car, point) }) end,
    } or nil,
})

RegisterNetEvent('zxc_washme:say', function(key, ...) Kit.toast(L(key, ...)) end)
RegisterNetEvent('zxc_washme:fit', function()
    local spots = here()
    if spots then Fit.start(spots[1].car, spots[1].win) else Kit.toast(L('why_none')) end
end)

exports('isWriting', Draw.busy)
exports('hasWriting', function(car, win) if win then return Glass.on(car, win) ~= nil end return Glass.any(car) end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    Draw.stop(); Hand.quit(); Fit.stop(); Glass.stop(); Dust.stop()
end)
