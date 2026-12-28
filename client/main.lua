-- Commands, the target script, and the clean end.
-- the car whose rear this player stands at
local function behind()
    local me, best, near = GetEntityCoords(PlayerPedId()), nil, Config.Drawing.reach
    for _, car in ipairs(GetGamePool('CVehicle')) do
        if #(me - GetEntityCoords(car)) < 9.0 and Glass.bone(car) ~= -1 then
            local lo = GetModelDimensions(GetEntityModel(car))
            local d = #(me - GetOffsetFromEntityInWorldCoords(car, 0.0, lo.y, 0.0))
            if d < near then best, near = car, d end
        end
    end
    return best
end
local function start(clip)
    local car = behind()
    if not car then return Kit.toast(L('why_none')) end
    if clip == 'wipe' and not Glass.on(car) and not Dust.on(car) then return Kit.toast(L('why_bare')) end
    Draw.begin(car, clip)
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
        can = function(car) return not Draw.busy() and Glass.bone(car) ~= -1 and (Glass.on(car) ~= nil or (GetVehicleDirtLevel(car) >= Config.Dirt.write and not Dust.wiped(car))) end,
        run = function(car) Draw.begin(car, 'write') end,
    },
    Config.Wipe.on and {
        name = 'zxc_washme_wipe', icon = 'fas fa-hand-sparkles', label = L('do_wipe'), distance = Config.Drawing.reach,
        can = function(car) return not Draw.busy() and (Glass.on(car) ~= nil or (Glass.bone(car) ~= -1 and Dust.on(car))) end,
        run = function(car) Draw.begin(car, 'wipe') end,
    } or nil,
})

RegisterNetEvent('zxc_washme:say', function(key, ...) Kit.toast(L(key, ...)) end)
RegisterNetEvent('zxc_washme:fit', function()
    local car = behind()
    if car then Fit.start(car) else Kit.toast(L('why_none')) end
end)

exports('isWriting', Draw.busy)
exports('hasWriting', function(car) return Glass.on(car) ~= nil end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    Draw.stop(); Hand.quit(); Fit.stop(); Glass.stop(); Dust.stop()
end)
