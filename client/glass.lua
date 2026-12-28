-- The writings on the cars around. A car that carries one says so in its state bag; the lines are fetched when the car is close enough to see them.
-- The dust is a thin bent sheet that hangs on the bone of the rear window, so the game itself carries it along: nothing runs per frame.
Glass = {}
local STATE = 'zxc_washme'
local TEXTURE = 'zxc_washme_film'
local seen, lent, dressed = {}, {}, {} -- seen: net id -> writing, lent: how often a sheet is in use, dressed: sheets that carry a picture now
local looking, off = false, GetResourceKvpString('glass') == 'off'

-- where the sheet sits on this car: sheet, right, forward, up, tilt. A hash can come signed or unsigned, so both lists are read by one form
local known = {}
for _, list in ipairs({ Cars, Config.Vehicles }) do for model, place in pairs(list) do known[model & 0xFFFFFFFF] = place end end
function Glass.place(model, own)
    local saved = GlobalState.zxc_washme_fits
    model = model & 0xFFFFFFFF
    return (saved and saved[tostring(model)]) or known[model] or own
end

function Glass.bone(car) return GetEntityBoneIndexByName(car, 'windscreen_r') end

function Glass.attach(obj, car, place)
    AttachEntityToEntity(obj, car, Glass.bone(car), place[2] + 0.0, place[3] + 0.0, place[4] + 0.0, place[5] + 0.0, 0.0, 0.0, false, false, false, false, 2, true)
end

-- a sheet with this picture (name of its dictionary) on it: object, name of the sheet. Every car that is written on needs a copy of its own,
-- plain dust looks the same everywhere, so any number of cars share copy 0
function Glass.sheet(car, place, txd, plain)
    local name = plain and ('zxc_washme_%s_0'):format(place[1]) or nil
    for i = 1, plain and 0 or Copies do
        local try = ('zxc_washme_%s_%d'):format(place[1], i)
        if not lent[try] then name = try; break end
    end
    if not name then return nil end
    lent[name] = (lent[name] or 0) + 1
    local model = Kit.model(name)
    if not model or not DoesEntityExist(car) then Glass.free(nil, name); return nil end
    if not dressed[name] then dressed[name] = true; AddReplaceTexture(name, TEXTURE, txd, 'film') end
    local at = GetEntityCoords(car)
    local obj = CreateObjectNoOffset(model, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    SetEntityCollision(obj, false, false)
    Glass.attach(obj, car, place)
    return obj, name
end
function Glass.free(obj, name)
    if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
    if not name or not lent[name] then return end
    lent[name] = lent[name] > 1 and lent[name] - 1 or nil
    if not lent[name] and dressed[name] then dressed[name] = nil; RemoveReplaceTexture(name, TEXTURE) end
end

-- soft = it fades away instead of being gone at once
local function lower(w, soft)
    w.turn = (w.turn or 0) + 1 -- whatever is still being prepared for it stops
    if soft and w.obj then
        local obj, copy, canvas, from = w.obj, w.copy, w.canvas, w.alpha or 255
        CreateThread(function()
            for i = 9, 0, -1 do
                if not DoesEntityExist(obj) or not DoesEntityExist(w.car) then break end
                SetEntityAlpha(obj, from * i // 10, false)
                Wait(40)
            end
            Glass.free(obj, copy); Film.close(canvas)
        end)
    else Film.close(w.canvas); Glass.free(w.obj, w.copy) end
    w.obj, w.copy, w.canvas, w.lines, w.queue, w.asked = nil, nil, nil, nil, {}, nil
    w.tip = nil
end

-- the dust one has seen on this car so far goes over into the sheet with the lines
local function fade(w, obj)
    local from = Dust.alpha(w.car)
    local to = math.max(204, Dust.goal(w.car))
    w.alpha = from
    SetEntityAlpha(obj, from, false)
    CreateThread(function()
        Wait(60)
        Dust.drop(w.car)
        for i = 1, 12 do
            if w.obj ~= obj then return end
            w.alpha = from + (to - from) * i // 12
            SetEntityAlpha(obj, w.alpha, false)
            Wait(40)
        end
    end)
end

local function raise(w)
    if w.busy or w.obj or (w.pause and GetGameTimer() < w.pause) then return end
    if not w.lines then
        local now = GetGameTimer()
        if not w.asked or now - w.asked > 5000 then w.asked = now; TriggerServerEvent('zxc_washme:get', w.id) end
        return
    end
    w.busy = true
    local turn = w.turn
    CreateThread(function()
        local model = GetEntityModel(w.car)
        local place = Glass.place(model, w.own)
        local shape = place and Shapes[place[1]]
        local canvas = w.turn == turn and shape and Film.open(shape[1])
        local done = false
        if canvas then
            w.canvas = canvas
            if Film.blank(canvas) then
                if w.turn == turn then Film.redo(canvas, w.lines) end
                if w.turn == turn then
                    local obj, copy = Glass.sheet(w.car, place, canvas.slot.txd)
                    if w.turn == turn and obj then
                        w.obj, w.copy, w.place, w.shape, w.size = obj, copy, place, shape, Sizes[shape[1]]
                        fade(w, obj)
                        done = true
                    else Glass.free(obj, copy) end
                end
            end
        end
        w.busy = false
        if w.turn ~= turn then Film.close(canvas or nil) end
        if not done and w.turn == turn then -- no picture or sheet left: again in a moment
            local lines = w.lines
            lower(w)
            w.lines, w.pause = lines, GetGameTimer() + 1000
        elseif done and w.stale then w.stale = nil; Film.redo(canvas, w.lines) end
    end)
end

local function look()
    if looking then return end
    looking = true
    CreateThread(function()
        while next(seen) do
            local me, list = GetEntityCoords(PlayerPedId()), {}
            local now = GetGameTimer()
            for net, w in pairs(seen) do
                local car = NetworkDoesNetworkIdExist(net) and NetworkGetEntityFromNetworkId(net) or 0
                if car == 0 or not DoesEntityExist(car) then
                    lower(w)
                    if w.car or now - w.since > 15000 then seen[net] = nil end -- it drove out of sight; its state comes again when it returns
                else
                    w.car = car
                    local d = #(me - GetEntityCoords(car))
                    local want = w.mine or (not off and d < Config.View.distance + (w.obj and 4.0 or 0.0) and IsEntityVisible(car) and IsVehicleWindowIntact(car, 7))
                    if want then list[#list + 1] = { w = w, d = w.mine and -1.0 or d } else lower(w) end
                end
            end
            table.sort(list, function(a, b) return a.d < b.d end)
            local used, shown = {}, 0 -- there are only a few copies of every shape, so of the same model the nearest ones win
            for _, e in ipairs(list) do
                local place = Glass.place(GetEntityModel(e.w.car), e.w.own)
                local shape = place and place[1]
                e.show = shape and shown < Config.View.most and (used[shape] or 0) < Copies
                if e.show then used[shape], shown = (used[shape] or 0) + 1, shown + 1 else lower(e.w) end
            end
            for _, e in ipairs(list) do if e.show then raise(e.w) end end
            for _ = 1, 2 do -- a car that is gone must not leave its dust hanging in the air
                Wait(250)
                for _, w in pairs(seen) do if w.obj and not DoesEntityExist(w.car) then lower(w) end end
            end
        end
        looking = false
    end)
end

AddStateBagChangeHandler(STATE, nil, function(bag, _, value)
    local net = tonumber(bag:match('^entity:(%d+)$'))
    if not net then return end
    local was = seen[net]
    if was and type(value) == 'table' and value.id == was.id then return end
    if was then lower(was, true); seen[net] = nil end
    if type(value) == 'table' then seen[net] = { id = value.id, own = value.place, net = net, since = GetGameTimer(), queue = {}, turn = 0 }; look() end
end)

function Glass.byId(id) for _, w in pairs(seen) do if w.id == id then return w end end end
function Glass.on(car) return NetworkGetEntityIsNetworked(car) and seen[NetworkGetNetworkIdFromEntity(car)] or nil end

-- a point of the sheet in the world: u across from the left, v down from the top, lift metres away from the glass
function Glass.point(w, u, v, lift)
    local s = w.size
    local x, y = (u - 0.5) * s.w, (0.5 - v) * s.h
    return GetOffsetFromEntityInWorldCoords(w.obj, x, y, Rise(w.place[1], x, y) + (lift or 0.0))
end
-- the part of the picture that is really on the window: left, top, right, bottom
function Glass.box(w)
    local a, b = w.shape[2] / w.size.w * 0.5, w.shape[3] / w.size.h * 0.5
    return 0.5 - a, 0.5 - b, 0.5 + a, 0.5 + b
end

-- lines somebody else draws right now run along the glass as fast as they were drawn; w.tip is where the finger is
local function play(w)
    if w.playing then return end
    w.playing = true
    CreateThread(function()
        while w.queue[1] and w.obj do
            local line = table.remove(w.queue, 1)
            local p, turn = Strokes.read(line.bytes), w.turn
            local s, long, sum = w.size, { 0.0 }, 0.0
            for i = 3, #p, 2 do
                sum = sum + math.sqrt(((p[i] - p[i - 2]) * s.w) ^ 2 + ((p[i + 1] - p[i - 1]) * s.h) ^ 2)
                long[#long + 1] = sum
            end
            local t0, time = GetGameTimer(), math.max(60, line.ms / (1 + #w.queue))
            local i, x, y = 1, p[1], p[2]
            Film.line(w.canvas, x, y, x, y)
            repeat
                local k = math.min(1.0, (GetGameTimer() - t0) / time)
                local at = k * sum
                while long[i + 1] and long[i + 1] <= at do
                    local nx, ny = p[i * 2 + 1], p[i * 2 + 2]
                    Film.line(w.canvas, x, y, nx, ny); x, y, i = nx, ny, i + 1
                end
                if long[i + 1] then
                    local t = (at - long[i]) / (long[i + 1] - long[i])
                    local nx, ny = p[i * 2 - 1] + (p[i * 2 + 1] - p[i * 2 - 1]) * t, p[i * 2] + (p[i * 2 + 2] - p[i * 2]) * t
                    Film.line(w.canvas, x, y, nx, ny); x, y = nx, ny
                end
                w.tip = { u = x, v = y, down = true }
                Film.flush(w.canvas)
                Wait(0)
            until k >= 1.0 or w.turn ~= turn
        end
        if w.tip then w.tip.down = false end
        w.playing = false
    end)
end

RegisterNetEvent('zxc_washme:lines', function(id, rev, lines)
    local w = Glass.byId(id)
    if not w then return end
    w.lines, w.rev, w.queue = lines, rev, {}
    if w.mine then Draw.synced() end
    if w.obj then CreateThread(function() Film.redo(w.canvas, w.lines) end) elseif w.busy then w.stale = true elseif w.car then raise(w) end
end)

-- true if this news follows the last one; otherwise everything is fetched again
local function follows(w, rev)
    if not w or not w.lines then return false end
    if rev == w.rev + 1 then w.rev = rev; return true end
    if rev > w.rev then TriggerServerEvent('zxc_washme:get', w.id) end
    return false
end
RegisterNetEvent('zxc_washme:line', function(id, rev, bytes, ms)
    local w = Glass.byId(id)
    if not follows(w, rev) then return end
    w.lines[#w.lines + 1] = bytes
    if w.obj then w.queue[#w.queue + 1] = { bytes = bytes, ms = ms }; play(w) end
end)
RegisterNetEvent('zxc_washme:cut', function(id, rev, count) -- the last lines are taken back
    local w = Glass.byId(id)
    if follows(w, rev) then Glass.cut(w, count) end
end)
function Glass.cut(w, count)
    for _ = 1, count do w.lines[#w.lines] = nil end
    w.queue = {}
    if w.obj then CreateThread(function() Film.redo(w.canvas, w.lines) end) else w.stale = true end
end

-- an admin moved the sheet of some model: everything is hung up again
AddStateBagChangeHandler('zxc_washme_fits', 'global', function()
    SetTimeout(0, function()
        for _, w in pairs(seen) do if not w.mine and w.obj then lower(w) end end
        Dust.refresh()
    end)
end)

function Glass.hidden() return off end
function Glass.toggle()
    off = not off
    SetResourceKvp('glass', off and 'off' or 'on')
    return off
end

function Glass.stop()
    for _, w in pairs(seen) do lower(w) end
    for name in pairs(dressed) do RemoveReplaceTexture(name, TEXTURE) end
end

-- cars that were written on before this client started
CreateThread(function()
    Wait(1000)
    for _, car in ipairs(GetGamePool('CVehicle')) do
        local value = NetworkGetEntityIsNetworked(car) and Entity(car).state[STATE]
        local net = value and NetworkGetNetworkIdFromEntity(car)
        if type(value) == 'table' and not seen[net] then seen[net] = { id = value.id, own = value.place, net = net, since = GetGameTimer(), queue = {}, turn = 0 } end
    end
    if next(seen) then look() end
end)
