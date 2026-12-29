-- The person who writes. Seven steps from standing upright to lying on the boot or the bonnet, and in each the clip runs from the left to the right:
-- so step and time of the clip follow the finger, and the arm is pulled to the exact place. The clip keeps the turn of the hand, only the wrist is moved.
-- Everybody does this for the writers around them, so it looks the same for all.
Hand = {}
local STATE = 'zxc_washme_hand'
local DICT = 'zxc_washme@hand'
local TIP, SKIN = 64097, 0.022 -- last joint of the first finger, and how far its end is from there
local WRIST = 57005
local LEFT, RIGHT = 3, 4 -- arms
local ALLOW = 1 | 8 | 16 -- the clip keeps its legs and trunk; arms and head may be pulled
local EASY, FAR = 0.45, 0.505 -- wrist to shoulder: up to here a step is chosen, up to here it is kept
local hands, running = {}, false

function Hand.ready() return Kit.dict(DICT) end

-- step: 1 upright ... #Reach lying on the boot; side: -1 left ... 1 right
local function clip(name, step) return ('%s_%d'):format(name, step - 1) end
function Hand.pose(ped, name, step, side, blend)
    TaskPlayAnim(ped, DICT, clip(name, step), 1.0 / blend, -1.0 / blend, -1, 1 | 1048576, Kit.clamp(side * 0.5 + 0.5, 0.0, 0.999) + 0.0, true, ALLOW, false)
end

-- back to standing around
function Hand.drop(ped, name)
    for step = 1, #Reach do if IsEntityPlayingAnim(ped, DICT, clip(name, step), 3) then StopAnimTask(ped, DICT, clip(name, step), 2.5) end end
end

-- a row of five places from the left to the right
local function between(row, side)
    local at = (Kit.clamp(side, -1.0, 1.0) + 1.0) * 2.0
    local i = math.min(3, math.floor(at))
    local a, b, t = row[i + 1], row[i + 2], at - i
    return function(k) return a[k] + (b[k] - a[k]) * t end
end
-- how far the wrist has to be from the shoulder so that the finger is at p (seen from the ped)
local function gap(p, step, side)
    local r = between(Reach[step], side)
    return #(p - vector3(r(1) + r(4), r(2) + r(5), r(3) + r(6)))
end
local function sideOf(p) return Kit.clamp((p.x - 0.02) / 0.42, -1.0, 1.0) end

-- the least one has to lean over for this point, and to which side
function Hand.fit(p)
    local side, best, near = sideOf(p), 1, 1e9
    for step = 1, #Reach do
        local d = gap(p, step, side)
        if d < EASY then return step, side, 0.0 end
        if d < near then best, near = step, d end
    end
    return best, side, math.max(0.0, near - Arm)
end
-- metres that are missing even when leaning over as far as it goes
function Hand.miss(p) local _, _, miss = Hand.fit(p); return miss end

-- wiping: straight across the window from side to side, and a row lower at each end
local ROOM = 0.10 -- metres the sleeve takes off to each side
local function wipe(h, dt)
    local w = h.w
    local x0, y0, x1, y1 = Glass.box(w)
    local wide, high = w.size.w, w.size.h
    local rows = math.max(1, math.ceil((y1 - y0) * high / (ROOM * 1.7)))
    h.time = (h.time or 0.0) + dt
    local at = Kit.clamp(h.time / math.max(0.5, Config.Wipe.seconds - 0.5), 0.0, 0.9999) * rows
    local row = math.floor(at)
    local t = at - row
    local down = rows == 1 and 0.0 or math.min(rows - 1.0, row + Kit.smooth((t - 0.80) / 0.20)) / (rows - 1.0)
    if row % 2 == 1 then t = 1.0 - t end
    local mx, my = 0.05 / wide, math.min((y1 - y0) * 0.5, ROOM * 0.8 / high)
    local u = x0 + mx + (x1 - x0 - 2.0 * mx) * (0.5 - 0.5 * math.cos(math.pi * t))
    local v = rows == 1 and (y0 + y1) * 0.5 or y0 + my + (y1 - y0 - 2.0 * my) * down
    if h.u and w.canvas and not w.canvas.closed and h.time > 0.15 then Film.wipe(w.canvas, h.u, h.v, u, v, ROOM) end
    h.u, h.v = u, v
    return u, v
end

local function step(h, dt)
    local w, ped = h.w, h.ped
    local tip, now = w.tip, GetGameTimer()
    local u, v, up = tip and tip.u or 0.5, tip and tip.v or 0.6, 0.035
    if h.clip == 'wipe' then u, v = wipe(h, dt); up = 0.03 elseif tip and tip.down then up = 0.003 end
    local goal = Glass.point(w, u, v, up)
    local touch = h.clip == 'wipe' or up < 0.02
    h.at = h.at and h.at + (goal - h.at) * Kit.damp(touch and 26.0 or 9.0, dt) or goal
    -- how far over, and to which side
    local p = GetOffsetFromEntityGivenWorldCoords(ped, h.at.x, h.at.y, h.at.z)
    local best, side = Hand.fit(p)
    h.side = h.side and h.side + (side - h.side) * Kit.damp(5.0, dt) or side
    if not h.step then h.step, h.since = best, now
    elseif best ~= h.step and now - h.since > 450 then
        -- a step is only left when the arm gets too long in it, or when much less would do
        if gap(p, h.step, h.side) > FAR or best < h.step - 1 or (best < h.step and gap(p, h.step - 1, h.side) < EASY - 0.05) then
            h.step, h.since, h.lid = best > h.step and best or h.step - 1, now, nil
            if h.mine then Hand.pose(ped, h.clip, h.step, h.side, 0.38) end
        end
    end
    -- everybody sees the clip the writer plays; the time in it is set here, with a little breath
    local name = h.name
    if not name or not IsEntityPlayingAnim(ped, DICT, name, 3) then
        name = nil
        for i = 0, #Reach - 1 do
            local try = clip(h.clip, (h.step + i - 1) % #Reach + 1)
            if IsEntityPlayingAnim(ped, DICT, try, 3) then name = try; break end
        end
    elseif h.mine and name ~= clip(h.clip, h.step) and IsEntityPlayingAnim(ped, DICT, clip(h.clip, h.step), 3) then name = clip(h.clip, h.step) end
    h.name = name
    if name then
        h.lost = nil
        Kit.phase(ped, DICT, name, h.side * 0.5 + 0.5 + 0.010 * math.sin(now * 0.0019))
    elseif h.mine then -- something took the pose away: strike it again
        h.lost = h.lost or now
        if now - h.lost > 250 then h.lost = nil; Hand.pose(ped, h.clip, h.step, h.side, 0.25) end
    end
    -- the wrist goes where the finger tip ends up on the glass: the way from one to the other is measured on the hand itself
    local r = between(Reach[h.step], h.side)
    local a, b = GetPedBoneCoords(ped, WRIST, 0.0, 0.0, 0.0), GetPedBoneCoords(ped, TIP, SKIN, 0.0, 0.0)
    local way = b - a
    if not name or #way < 0.10 or #way > 0.26 then way = GetOffsetFromEntityInWorldCoords(ped, r(4), r(5), r(6)) - GetEntityCoords(ped) end
    h.way = h.way and h.way + (way - h.way) * Kit.damp(14.0, dt) or way
    local none = vector3(0.0, 0.0, 0.0)
    local wrist = h.at - h.way + (h.fix or none)
    SetIkTarget(ped, RIGHT, 0, 0, wrist.x, wrist.y, wrist.z, 0, 120, 300)
    local fix = (h.fix or none) + (h.at - b) * Kit.damp(3.0, dt) -- what is still missing goes into the next target
    local long = #fix
    h.fix = long > 0.06 and fix * (0.06 / long) or fix
    -- the left hand lies on the lid of the boot or on the bonnet, wherever that is on this car, and beside a side window on the roof
    if Rest[h.step] then
        local q = between(Rest[h.step], h.side)
        local deep, high, low = q(2), 0.32, 0.25
        if w.win < 6 then
            local _, v0 = Glass.box(w)
            local top = Glass.point(w, 0.5, v0)
            local edge = GetOffsetFromEntityGivenWorldCoords(ped, top.x, top.y, top.z)
            deep, high, low = edge.y + 0.10, edge.z - q(3) + 0.25, q(3) - edge.z + 0.05
        elseif w.win == 6 then high, low = 0.20, 0.25 end
        local lid = GetOffsetFromEntityInWorldCoords(ped, q(1), deep, q(3))
        if h.lid == nil or now - h.looked > 300 then
            h.looked = now
            local hit = Kit.ray(lid + vector3(0.0, 0.0, high), lid - vector3(0.0, 0.0, low), 2, ped)
            h.lid = hit and hit.z - lid.z < 0.55 and hit.z + 0.045 or false
        end
        if h.lid then
            h.rest = h.rest and h.rest + (h.lid - h.rest) * Kit.damp(8.0, dt) or h.lid
            SetIkTarget(ped, LEFT, 0, 0, lid.x, lid.y, h.rest, 0, 220, 300)
        end
    else h.rest = nil end
    -- how fast it rubs
    h.speed = touch and h.was and #(h.at - h.was) / math.max(dt, 0.001) or 0.0
    h.was = h.at
end

local function run()
    if running then return end
    running = true
    CreateThread(function()
        while next(hands) do
            local dt, loud, rate = GetFrameTime(), 0.0, 1.0
            local me = GetEntityCoords(PlayerPedId())
            for key, h in pairs(hands) do
                if not DoesEntityExist(h.ped) or not h.w.obj then hands[key] = nil else
                    step(h, dt)
                    local v = Kit.clamp(h.speed * 1.6, 0.0, 1.0) * (h.mine and 1.0 or Kit.ear(#(me - h.at)))
                    if v > loud then loud, rate = v, (h.clip == 'wipe' and 0.62 or 0.9) + math.min(0.35, h.speed * 0.25) end
                end
            end
            Kit.loop('rub', loud, rate)
            Wait(0)
        end
        Kit.loop('rub', 0.0)
        running = false
    end)
end

function Hand.start(key, ped, w, name)
    local h = hands[key]
    if h and h.ped == ped and h.w == w and h.clip == name then return end
    hands[key] = { ped = ped, w = w, clip = name, mine = key == 'me' }
    run()
end
function Hand.stop(key) hands[key] = nil end

-- the writers around -------------------------------------------------------------------------------------------------
local writers, watching = {}, false
local function watch()
    if watching then return end
    watching = true
    CreateThread(function()
        while next(writers) do
            local me = GetEntityCoords(PlayerPedId())
            for src, job in pairs(writers) do
                local player = GetPlayerFromServerId(src)
                local ped = player ~= -1 and GetPlayerPed(player) or 0
                local w = ped ~= 0 and #(me - GetEntityCoords(ped)) < Config.View.distance and Glass.byId(job.id)
                if w and w.obj then Hand.start(src, ped, w, job.clip) else Hand.stop(src) end
            end
            Wait(300)
        end
        watching = false
    end)
end
AddStateBagChangeHandler(STATE, nil, function(bag, _, value)
    local src = tonumber(bag:match('^player:(%d+)$'))
    if not src or src == GetPlayerServerId(PlayerId()) then return end
    if type(value) == 'table' then writers[src] = value; watch() else writers[src] = nil; Hand.stop(src) end
end)

function Hand.quit() hands, writers = {}, {}; Kit.quiet() end
