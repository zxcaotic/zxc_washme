-- Client bridge. Open on purpose.
Bridge = {}

-- Return false to refuse the player (cuffed, in a minigame...). Vehicles, water and death are looked at by the script itself.
function Bridge.canUse()
    local state = LocalPlayer.state
    return not (state.isCuffed or state.isDead or state.dead or state.isLaststand)
end

-- Messages. The default is the script's own small line; return true here if you show it yourself.
function Bridge.notify(message, kind)
    return false
end

-- Eye on the car (Config.Open.target). Every option has: name, icon, label, distance, can(car, point) and run(car, point).
-- point is the place on the car the player looks at; it picks the window. nil if your target script does not tell: then it is the nearest one.
-- Another target script: hand them over to it here in the same way.
function Bridge.target(options)
    local want = Config.Open.target or 'none'
    if want == 'none' then return end
    local function use(name) return want == name or (want == 'auto' and GetResourceState(name) == 'started') end
    local list = {}
    if use('ox_target') then
        for _, o in ipairs(options) do
            list[#list + 1] = { name = o.name, icon = o.icon, label = o.label, distance = o.distance, canInteract = function(car, _, point) return o.can(car, point) end, onSelect = function(data) o.run(data.entity, data.coords) end }
        end
        exports.ox_target:addGlobalVehicle(list)
    elseif use('qb-target') then
        for _, o in ipairs(options) do
            list[#list + 1] = { icon = o.icon, label = o.label, canInteract = function(car) return o.can(car) end, action = function(car) o.run(car) end }
        end
        exports['qb-target']:AddGlobalVehicle({ options = list, distance = Config.Drawing.reach })
    end
end
