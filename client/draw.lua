-- Writing and wiping: walking up to the car, the camera, and turning the mouse into a finger on the glass.
Draw = {}
local s -- what this player is doing right now
local HEAD = 31086

local function cross(a, b) return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function unit(v) return v / math.max(1e-6, #v) end
-- pitch, roll, yaw for a camera that looks along forward with up at the top of the picture
local function turn(forward, up)
    local yaw = math.atan(-forward.x, forward.y)
    local right = vector3(math.cos(yaw), math.sin(yaw), 0.0)
    return vector3(math.deg(math.asin(Kit.clamp(forward.z, -1.0, 1.0))), math.deg(math.atan(dot(up, right), dot(up, cross(right, forward)))), math.deg(yaw))
end

function Draw.busy() return s ~= nil end

-- why nobody can write on this car right now, or nil
function Draw.why(car)
    local model = GetEntityModel(car)
    for _, blocked in ipairs(Config.Blocked) do if blocked & 0xFFFFFFFF == model & 0xFFFFFFFF then return 'why_blocked' end end
    if Glass.bone(car) == -1 then return 'why_window' end
    if not IsVehicleWindowIntact(car, 7) then return 'why_broken' end
    if GetEntitySpeed(car) > 0.4 then return 'why_moving' end
    if not Glass.on(car) and (GetVehicleDirtLevel(car) < Config.Dirt.write or Dust.wiped(car)) then return 'why_clean' end
end

-- where to stand: against the bumper, a hand to the left of the middle
local function stand(car, place)
    local lo = GetModelDimensions(GetEntityModel(car))
    local bone = GetWorldPositionOfEntityBone(car, Glass.bone(car))
    local b = GetOffsetFromEntityGivenWorldCoords(car, bone.x, bone.y, bone.z)
    local y = b.y + place[3]
    local gap = 0.15 - Kit.clamp((y - lo.y - 0.95) * 0.5, 0.0, 0.11)
    local at = GetOffsetFromEntityInWorldCoords(car, b.x + place[2] - 0.05, math.min(lo.y - gap, y - 0.50), 0.0)
    local found, ground = GetGroundZFor_3dCoord(at.x, at.y, at.z + 0.6, false)
    return vector3(at.x, at.y, (found and ground or at.z - 0.5) + 1.0), GetEntityHeading(car), GetOffsetFromEntityInWorldCoords(car, b.x + place[2], y, b.z + place[4])
end
-- a point as somebody sees it who stands at that place
local function from(at, heading, point)
    local r, d = math.rad(-heading), point - at
    return vector3(d.x * math.cos(r) - d.y * math.sin(r), d.x * math.sin(r) + d.y * math.cos(r), d.z)
end

function Draw.begin(car, clip)
    if s or not NetworkGetEntityIsNetworked(car) or not Kit.free(PlayerPedId()) then return end
    local why = clip == 'write' and Draw.why(car) or nil
    if why then return Kit.toast(L(why)) end
    local own
    if not Glass.place(GetEntityModel(car)) then
        own = Fit.measure(car)
        if not own then return Kit.toast(L('why_window')) end
    end
    if Hand.miss(from(stand(car, Glass.place(GetEntityModel(car), own)))) > Config.Drawing.stretch then return Kit.toast(L('why_reach')) end
    local mine = { car = car, net = NetworkGetNetworkIdFromEntity(car), clip = clip, own = own, sent = {} }
    s = mine
    TriggerServerEvent('zxc_washme:begin', mine.net, clip, own)
    SetTimeout(5000, function() if s == mine and not mine.id then s = nil end end)
end

-- the camera ---------------------------------------------------------------------------------------------------------
local function eye(side)
    local w = s.w
    local c = Glass.point(w, 0.5, 0.5)
    local u0, v0, u1, v1 = Glass.box(w)
    local right, up = unit(Glass.point(w, u1, 0.5) - Glass.point(w, u0, 0.5)), unit(Glass.point(w, 0.5, v0) - Glass.point(w, 0.5, v1))
    if not side then
        local out, half = cross(right, up), math.tan(math.rad(20.0)) * 2.0
        local far = math.max(0.55, w.shape[2] / (Config.Camera.fill * half * GetAspectRatio(false)), w.shape[3] / (0.70 * half))
        return c + out * far, turn(-out, up), 40.0
    end
    local back = -GetEntityForwardVector(s.car)
    local aim = c + back * 0.22 + vector3(0.0, 0.0, -0.04)
    local at = c + right * 1.25 + back * 0.95 + vector3(0.0, 0.0, 0.72)
    if Kit.ray(aim + vector3(0.0, 0.0, 0.5), at, 1 + 16, PlayerPedId()) then at = at - right * 2.5 end -- a wall on that side
    return at, turn(unit(aim - at), vector3(0.0, 0.0, 1.0)), 46.0
end
local function show(side)
    local at, rot, fov = eye(side)
    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', at.x, at.y, at.z, rot.x, rot.y, rot.z, fov, false, 2)
    if s.cam then
        local old = s.cam
        SetCamActiveWithInterp(cam, old, 550, 1, 1)
        SetTimeout(700, function() if DoesCamExist(old) then DestroyCam(old, false) end end)
    else
        SetCamActive(cam, true)
        RenderScriptCams(true, true, 650, true, true)
    end
    s.cam, s.side, s.eye, s.way, s.shown = cam, side, at, unit(Glass.point(s.w, 0.5, 0.5) - at), GetGameTimer()
end
-- from close up the own head can be in the way: then the own body is not drawn for this player
local function clear(ped)
    if s.side then s.blind = nil; return end
    if s.blind == nil or GetGameTimer() - s.shown < 1200 then
        local d = GetPedBoneCoords(ped, HEAD, 0.0, 0.0, 0.0) - s.eye
        local deep = dot(d, s.way)
        s.blind = not Config.Camera.hand or (deep > -0.35 and #(d - s.way * deep) < math.max(0.45, deep * 0.75 + 0.25))
    end
    if s.blind then SetEntityLocallyInvisible(ped) end
end

-- from the screen to the glass: four points of the sheet on the screen say how it lies there --------------------------
local NEAR, WIDE = 0.1, 0.8 -- as shares of the window
local function map()
    local w, q = s.w, {}
    local u0, v0, u1, v1 = Glass.box(w)
    s.box = { u0 + NEAR * (u1 - u0), v0 + NEAR * (v1 - v0), WIDE * (u1 - u0), WIDE * (v1 - v0) }
    for i, c in ipairs({ { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }) do
        local p = Glass.point(w, s.box[1] + s.box[3] * c[1], s.box[2] + s.box[4] * c[2])
        local on, x, y = GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
        if not on then return end
        q[i] = { x, y }
    end
    local x0, y0, x1, y1, x2, y2, x3, y3 = q[1][1], q[1][2], q[2][1], q[2][2], q[3][1], q[3][2], q[4][1], q[4][2]
    local ax, ay, bx, by, sx, sy = x1 - x2, y1 - y2, x3 - x2, y3 - y2, x0 - x1 + x2 - x3, y0 - y1 + y2 - y3
    local det = ax * by - bx * ay
    if math.abs(det) < 1e-9 then return end
    local g, h = (sx * by - bx * sy) / det, (ax * sy - sx * ay) / det
    s.map = { x1 - x0 + g * x1, x3 - x0 + h * x3, x0, y1 - y0 + g * y1, y3 - y0 + h * y3, y0, g, h }
end
local function flat(x, y)
    local m = s.map
    local a, b, c, d, e, f = m[1] - m[7] * x, m[2] - m[8] * x, x - m[3], m[4] - m[7] * y, m[5] - m[8] * y, y - m[6]
    local det = a * e - b * d
    if math.abs(det) < 1e-12 then return nil end
    return s.box[1] + s.box[3] * (c * e - b * f) / det, s.box[2] + s.box[4] * (a * f - c * d) / det
end
local function pick(x, y)
    if not s.map then return nil end
    local u, v = flat(x, y)
    if not u then return nil end
    -- the sheet is bent, the four points are not: look where that place really is on the screen and correct once
    local p = Glass.point(s.w, Kit.clamp(u, 0.0, 1.0), Kit.clamp(v, 0.0, 1.0))
    local on, px, py = GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
    if on then
        local eu, ev = flat(px, py)
        if eu then u, v = u + Kit.clamp(u, 0.0, 1.0) - eu, v + Kit.clamp(v, 0.0, 1.0) - ev end
    end
    return u, v
end

-- the finger ---------------------------------------------------------------------------------------------------------
local function point(u, v)
    local w, n = s.w, #s.path
    Film.line(w.canvas, s.u, s.v, u, v)
    s.u, s.v = u, v
    s.path[n + 1], s.path[n + 2] = u, v
    w.tip.u, w.tip.v = u, v
end
local function send()
    local w, size = s.w, s.w.size
    local path = Strokes.thin(s.path, 0.35 / size.tw, size.th / size.tw)
    local bytes = Strokes.pack(path, s.more)
    TriggerServerEvent('zxc_washme:line', bytes, GetGameTimer() - s.since)
    w.lines[#w.lines + 1], w.rev = bytes, w.rev + 1
    if s.more then s.sent[#s.sent] = s.sent[#s.sent] + 1 else s.sent[#s.sent + 1] = 1 end
    s.points = s.points + Strokes.count(bytes)
    s.path, s.more, s.since = { s.u, s.v }, true, GetGameTimer()
end
local function up()
    if not s or not s.down then return end
    point(s.lu, s.lv)
    send()
    s.down, s.w.tip.down = false, false
end
local function down(x, y)
    if not s or not s.ready or s.down then return end
    local w = s.w
    if #w.lines >= Config.Drawing.lines or s.points >= Config.Drawing.points then return Kit.toast(L('why_full')) end
    local u, v = pick(x, y)
    local u0, v0, u1, v1 = Glass.box(w)
    if not u or u < u0 or u > u1 or v < v0 or v > v1 then return end
    s.down, s.more, s.since = true, false, GetGameTimer()
    s.u, s.v, s.lu, s.lv, s.path = u, v, u, v, { u, v }
    w.tip = { u = u, v = v, down = true }
    Film.line(w.canvas, u, v, u, v)
end
local function move(list)
    if not s or not s.down then return end
    local size = s.w.size
    local u0, v0, u1, v1 = Glass.box(s.w)
    local mu0, mv0 = 0.006 / size.w, 0.006 / size.h -- the finger stays on the window
    for i = 1, #list - 1, 2 do
        local u, v = pick(list[i], list[i + 1])
        if u then
            u, v = Kit.clamp(u, u0 + mu0, u1 - mu0), Kit.clamp(v, v0 + mv0, v1 - mv0)
            if ((u - s.lu) * size.tw) ^ 2 + ((v - s.lv) * size.th) ^ 2 > 1.4 then
                -- a curve through the middles, so a quick hand does not leave corners
                local mu, mv, au, av = (s.lu + u) * 0.5, (s.lv + v) * 0.5, s.u, s.v
                local n = math.max(1, math.min(24, math.ceil(math.sqrt(((mu - au) * size.tw) ^ 2 + ((mv - av) * size.th) ^ 2) / 3.0)))
                for k = 1, n do
                    local t = k / n
                    local a, b, c = (1.0 - t) ^ 2, 2.0 * t * (1.0 - t), t * t
                    point(a * au + b * s.lu + c * mu, a * av + b * s.lv + c * mv)
                end
                s.lu, s.lv = u, v
                if #s.path > 2 * (Strokes.most - 30) then send() end
            end
        end
    end
    if s.points >= Config.Drawing.points then up(); Kit.toast(L('why_full')) end
end
local function undo()
    if not s or not s.ready or s.down or #s.sent == 0 then return end
    local n = table.remove(s.sent)
    s.w.rev = s.w.rev + 1
    Glass.cut(s.w, n)
    s.points = 0
    for _, bytes in ipairs(s.w.lines) do s.points = s.points + Strokes.count(bytes) end
    TriggerServerEvent('zxc_washme:undo')
end

-- the server sent the whole window again, because it did not take a line
function Draw.synced()
    if not s or not s.points then return end
    s.sent, s.points = {}, 0
    if s.down then s.down, s.w.tip.down = false, false end
    for _, bytes in ipairs(s.w.lines) do s.points = s.points + Strokes.count(bytes) end
end

RegisterNUICallback('down', function(m, cb) cb(1); down(m.x + 0.0, m.y + 0.0) end)
RegisterNUICallback('move', function(m, cb) cb(1); move(m.p) end)
RegisterNUICallback('up', function(_, cb) cb(1); up() end)
RegisterNUICallback('undo', function(_, cb) cb(1); undo() end)
RegisterNUICallback('view', function(_, cb) cb(1); if s and s.ready and not s.down then show(not s.side) end end)
RegisterNUICallback('done', function(_, cb) cb(1); if s then up(); s.over = true end end)

-- the whole visit to the car ------------------------------------------------------------------------------------------
local function broken(ped) -- something that ends it at once
    if s.over then return true end
    if not DoesEntityExist(s.car) or IsEntityDead(ped) or IsPedRagdoll(ped) or IsPedInAnyVehicle(ped, false) or not Bridge.canUse() then return true end
    if GetEntitySpeed(s.car) > 0.6 then s.why = 'why_moving'; return true end
    if s.w and s.w.gone then return true end
end
local function wait(ped, most, ready)
    local stop = GetGameTimer() + most
    while not ready() do
        if broken(ped) or GetGameTimer() > stop then return false end
        Wait(0)
    end
    return not broken(ped)
end

local function visit()
    local ped = PlayerPedId()
    if not wait(ped, 4000, function() s.w = Glass.byId(s.id); return s.w ~= nil end) then s.why = s.why or 'why_failed'; return end
    s.w.mine = true
    local at, heading, middle = stand(s.car, Glass.place(GetEntityModel(s.car), s.own))
    if Kit.ray(GetEntityCoords(ped), at, 1 + 16, ped) then s.why = 'why_room'; return end
    TaskGoStraightToCoord(ped, at.x, at.y, at.z, 1.0, 3000, heading, 0.05)
    wait(ped, 2600, function() local p = GetEntityCoords(ped); return (p.x - at.x) ^ 2 + (p.y - at.y) ^ 2 < 0.05 end)
    if broken(ped) then return end
    if not Hand.ready() or not wait(ped, 6000, function() return s.w.obj ~= nil and s.w.rev ~= nil end) then s.why = s.why or 'why_failed'; return end
    -- the last bit is slid, and the arm comes up meanwhile
    s.held = true
    FreezeEntityPosition(ped, true)
    local p0, h0 = GetEntityCoords(ped), GetEntityHeading(ped)
    local step, side = Hand.fit(from(at, heading, middle))
    Hand.pose(ped, s.clip, step, side, 0.45)
    local t0 = GetGameTimer()
    repeat
        local k = Kit.smooth((GetGameTimer() - t0) / 350.0)
        local p = p0 + (at - p0) * k
        SetEntityCoordsNoOffset(ped, p.x, p.y, p.z, true, true, false) -- the first true keeps the pose; without it the game drops every task
        SetEntityHeading(ped, h0 + Kit.wrap(heading - h0) * k)
        Wait(0)
    until k >= 1.0 or broken(ped)
    if broken(ped) then return end
    Hand.start('me', ped, s.w, s.clip)

    if s.clip == 'wipe' then
        if wait(ped, math.floor(Config.Wipe.seconds * 1000) + 500, function() return GetGameTimer() - t0 > Config.Wipe.seconds * 1000 end) then
            s.wiped = true
            TriggerServerEvent('zxc_washme:wiped')
        end
        return
    end

    s.points = 0
    for _, bytes in ipairs(s.w.lines) do s.points = s.points + Strokes.count(bytes) end
    show(Config.Camera.start == 'side')
    SetNuiFocus(true, true)
    s.page = true
    SendNUIMessage({ a = 'draw', on = true, keys = Config.DrawKeys, text = { write = L('ui_write'), undo = L('ui_undo'), view = L('ui_view'), done = L('ui_done') } })
    wait(ped, 500, function() return false end)
    while not broken(ped) and s.w.obj do
        HideHudAndRadarThisFrame()
        map()
        s.ready = s.map ~= nil
        if s.down and GetGameTimer() - s.since > 1000 and #s.path > 2 then send() end -- the others follow a long line while it is drawn
        Film.flush(s.w.canvas)
        clear(ped)
        Wait(0)
    end
end

local function leave()
    local mine, ped = s, PlayerPedId()
    if mine.page then SendNUIMessage({ a = 'draw', on = false }); SetNuiFocus(false, false) end
    if mine.cam then RenderScriptCams(false, true, 550, true, true); SetTimeout(700, function() if DoesCamExist(mine.cam) then DestroyCam(mine.cam, false) end end) end
    Hand.stop('me')
    if mine.w then mine.w.mine, mine.w.tip = nil, nil end
    if mine.held then
        FreezeEntityPosition(ped, false)
        Hand.drop(ped, mine.clip)
    end
    s = nil
    if not mine.wiped and not mine.ended then TriggerServerEvent('zxc_washme:finish') end
    if mine.why then Kit.toast(L(mine.why)) end
end

RegisterNetEvent('zxc_washme:begun', function(net, id, why)
    if not s or s.net ~= net or s.id then
        if id then TriggerServerEvent('zxc_washme:finish') end -- too late, nobody is waiting for it any more
        return
    end
    if not id then s = nil; return Kit.toast(L(why)) end
    s.id = id
    CreateThread(function()
        local ok, err = pcall(visit)
        if not ok then print(('^1[%s] %s^0'):format(GetCurrentResourceName(), err)) end
        leave()
    end)
end)
-- the server has ended it: the car was washed, is gone, or an admin cleared it
RegisterNetEvent('zxc_washme:ended', function(why) if s then s.over, s.ended, s.why = true, true, why end end)

function Draw.stop()
    if not s then return end
    local ped = PlayerPedId()
    SetNuiFocus(false, false)
    if s.cam then RenderScriptCams(false, false, 0, true, true); DestroyCam(s.cam, false) end
    if s.held then FreezeEntityPosition(ped, false); ClearPedTasks(ped) end
end
