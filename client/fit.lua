-- Cars the list does not know: the window is measured with a few rays. And for whoever wants it exact: moving the sheet by hand and saving the place.
Fit = {}
local BENDS = 5 -- of every general sheet, from flat to round
local GAP = 0.020 -- the body the rays hit is a little off the glass one sees, so the sheet keeps this distance

-- what a ray hits on this car, seen from the car: place, material
local function hit(car, from, way)
    local a = GetOffsetFromEntityInWorldCoords(car, from.x, from.y, from.z)
    local to = from + way * 2.0
    local b = GetOffsetFromEntityInWorldCoords(car, to.x, to.y, to.z)
    local handle = StartExpensiveSynchronousShapeTestLosProbe(a.x, a.y, a.z, b.x, b.y, b.z, 2, PlayerPedId(), 4)
    local _, on, at, _, stuff, what = GetShapeTestResultIncludingMaterial(handle)
    if (on == 1 or on == true) and what == car then return GetOffsetFromEntityGivenWorldCoords(car, at.x, at.y, at.z), stuff end
end

-- least squares for z = a + b * v
local function line(vs, zs)
    local n, sv, sz, svv, svz = #vs, 0.0, 0.0, 0.0, 0.0
    for i = 1, n do sv = sv + vs[i]; sz = sz + zs[i]; svv = svv + vs[i] * vs[i]; svz = svz + vs[i] * zs[i] end
    local det = n * svv - sv * sv
    local b = math.abs(det) > 1e-9 and (n * svz - sv * sz) / det or 0.0
    return (sz - b * sv) / n, b
end

-- the sheet for this car as { sheet, right, forward, up, tilt }, or nil when nothing fits on its window
function Fit.measure(car)
    local bone = Glass.bone(car)
    if bone == -1 then return nil end
    local world = GetWorldPositionOfEntityBone(car, bone)
    local c = GetOffsetFromEntityGivenWorldCoords(car, world.x, world.y, world.z)
    -- how steep it is: from behind and above, then again and again straight onto it
    local tilt, stuff, mid = 40.0, nil, nil
    for _ = 1, 4 do
        local r = math.rad(tilt)
        local up, out = vector3(0.0, math.cos(r), math.sin(r)), vector3(0.0, -math.sin(r), math.cos(r))
        local vs, zs = {}, {}
        for _, v in ipairs({ -0.07, 0.0, 0.07 }) do
            for _, u in ipairs({ -0.12, 0.12 }) do
                local at, m = hit(car, c + vector3(u, 0.0, 0.0) + up * v + out, -out)
                if at then vs[#vs + 1], zs[#zs + 1], stuff = v, (at.y - c.y) * out.y + (at.z - c.z) * out.z, stuff or m end
            end
        end
        if #vs < 4 then return nil end
        local _, b = line(vs, zs)
        tilt = Kit.clamp(tilt + math.deg(math.atan(b)), 0.0, 92.0)
    end
    local r = math.rad(tilt)
    local up, out = vector3(0.0, math.cos(r), math.sin(r)), vector3(0.0, -math.sin(r), math.cos(r))
    for _, size in ipairs({ 'l', 'm', 's' }) do
        local s = Sizes[size]
        for _, step in ipairs({ 0.0, 0.03, -0.03, 0.06, -0.06, 0.09, -0.09, 0.12, -0.12 }) do
            local us, vs, zs, ok = {}, {}, {}, true
            for _, v in ipairs({ -0.5, 0.0, 0.5 }) do
                for i = -3, 3 do
                    local u, w = i / 6 * (s.w + 0.04), v * (s.h + 0.02)
                    local at, m = hit(car, c + vector3(u, 0.0, 0.0) + up * (w + step) + out, -out)
                    if not at or m ~= stuff then ok = false; break end -- past the edge of the glass
                    us[#us + 1], vs[#vs + 1], zs[#zs + 1] = u, w, (at.y - c.y) * out.y + (at.z - c.z) * out.z
                end
                if not ok then break end
            end
            if ok then
                local best
                for bend = 1, BENDS do
                    local k = Shapes[size .. bend][4][5] or 0.0
                    local rest = {}
                    for i = 1, #us do rest[i] = zs[i] - k * us[i] * us[i] end
                    local a, b = line(vs, rest)
                    local lo, hi = 1e9, -1e9
                    for i = 1, #us do local e = rest[i] - a - b * vs[i]; lo, hi = math.min(lo, e), math.max(hi, e) end
                    if not best or hi - lo < best.gap then best = { gap = hi - lo, bend = bend, z = a + hi + GAP, b = b } end
                end
                if best.gap < 0.035 then
                    local off = up * step + out * best.z
                    return { size .. best.bend, 0.0, off.y, off.z, tilt + math.deg(math.atan(best.b)) }
                end
            end
        end
    end
end

-- /washmeadmin fit ----------------------------------------------------------------------------------------------------
local fitting
local KEYS = { up = 172, down = 173, left = 174, right = 175, more = 10, less = 11, size = 44, bend = 45, save = 191, stop = 177 }
local ORDER = { 's', 'm', 'l' }
-- WASH ME, so one can see where the writing would be
local SAMPLE = { { .16, .3, .21, .7, .26, .4, .31, .7, .36, .3 }, { .42, .7, .49, .3, .56, .7 }, { .45, .56, .53, .56 }, { .66, .7, .67, .3, .73, .55, .79, .3, .80, .7 } }

function Fit.start(car)
    if fitting or Draw.busy() then return end
    fitting = true
    CreateThread(function()
        local model = GetEntityModel(car)
        local now = Glass.place(model) or Fit.measure(car) or { 's3', 0.0, 0.0, 0.03, 40.0 }
        local p = { now[1], now[2], now[3], now[4], now[5] }
        local canvas, obj, copy
        local function build()
            Glass.free(obj, copy); Film.close(canvas)
            canvas, obj, copy = Film.open(Shapes[p[1]][1]), nil, nil
            if not canvas then return end
            Film.blank(canvas)
            local lines = {}
            local size, shape = Sizes[Shapes[p[1]][1]], Shapes[p[1]]
            for i, line in ipairs(SAMPLE) do
                local on = {}
                for k = 1, #line, 2 do on[k], on[k + 1] = 0.5 + (line[k] - 0.5) * shape[2] / size.w, 0.5 + (line[k + 1] - 0.5) * shape[3] / size.h end
                lines[i] = Strokes.pack(on)
            end
            Film.redo(canvas, lines)
            obj, copy = Glass.sheet(car, p, canvas.slot.txd)
            Dust.drop(car)
        end
        build()
        Kit.hints({ { key = '↑ ↓', text = L('fit_slide') }, { key = '← →', text = L('fit_out') }, { key = 'PgUp PgDn', text = L('fit_tilt') }, { key = 'Q', text = L('fit_size') }, { key = 'R', text = L('fit_bend') }, { key = 'Enter', text = L('fit_save') }, { key = 'Back', text = L('fit_stop') } })
        while obj and DoesEntityExist(car) and fitting do
            for _, control in pairs(KEYS) do DisableControlAction(0, control, true) end
            local held = function(name) return IsDisabledControlPressed(0, KEYS[name]) and 1.0 or 0.0 end
            local once = function(name) return IsDisabledControlJustPressed(0, KEYS[name]) end
            local dt = GetFrameTime()
            local slide, out, tilt = (held('up') - held('down')) * dt * 0.06, (held('left') - held('right')) * dt * 0.02, (held('more') - held('less')) * dt * 5.0
            if slide ~= 0.0 or out ~= 0.0 or tilt ~= 0.0 then
                local r = math.rad(p[5])
                p[3] = p[3] + math.cos(r) * slide - math.sin(r) * out
                p[4] = p[4] + math.sin(r) * slide + math.cos(r) * out
                p[5] = p[5] + tilt
                Glass.attach(obj, car, p)
            end
            local size, bend = p[1]:match('^([sml])(%d)$')
            if once('size') then
                local at = 0 -- from a whole window to the general sheets
                for i, name in ipairs(ORDER) do if name == size then at = i end end
                p[1] = ORDER[at % #ORDER + 1] .. (bend or 3); build()
            end
            if once('bend') and size then p[1] = size .. (tonumber(bend) % BENDS + 1); build() end
            if once('save') then
                TriggerServerEvent('zxc_washme:fitted', model, p)
                print(("    [`%s`] = { '%s', %.4f, %.4f, %.4f, %.2f },"):format(GetDisplayNameFromVehicleModel(model):lower(), p[1], p[2], p[3], p[4], p[5])) -- for Config.Vehicles, if you want it there
                break
            end
            if once('stop') then break end
            Wait(0)
        end
        Kit.hints(nil)
        Glass.free(obj, copy); Film.close(canvas)
        fitting = nil
    end)
end
function Fit.stop() fitting = nil end
