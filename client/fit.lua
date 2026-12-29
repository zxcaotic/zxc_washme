-- Cars the list does not know: a window is measured with a few rays. And for whoever wants it exact: moving the sheet by hand and saving the place.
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

local function cross(a, b) return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end
local function dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
-- right, up and out of a window that looks to this side of the car and leans back from it by so many degrees less than upright
local function lean(way, tilt)
    local r = math.rad(tilt)
    local up, out = way * -math.cos(r) + vector3(0.0, 0.0, math.sin(r)), way * math.sin(r) + vector3(0.0, 0.0, math.cos(r))
    return cross(up, out), up, out
end
-- which way a window looks, and how upright it usually stands
local function facing(c, win)
    if win == 7 then return vector3(0.0, -1.0, 0.0), 40.0 elseif win == 6 then return vector3(0.0, 1.0, 0.0), 35.0 end
    return vector3(c.x < 0.0 and -1.0 or 1.0, 0.0, 0.0), 65.0
end

-- the letters shared/cars.lua writes an edge with
local REACH, RAYS = {}, 24
do
    local n = 0
    for i = 35, 126 do if i ~= 39 and i ~= 92 then REACH[i] = n * 0.0125; n = n + 1 end end -- all but quote and backslash
end
local WAYS = {}
for i = 1, RAYS do local a = 2.0 * math.pi * (i - 1) / RAYS; WAYS[i] = { math.cos(a), math.sin(a) } end

-- the edge of the glass, felt out with rays from its middle: points across and up, or nil when the middle is not glass
local function outline(car, c, right, up, out, stuff)
    local on = function(u, v)
        local at, m = hit(car, c + right * u + up * v + out, -out)
        return at and m == stuff and math.abs(dot(at - c, out)) < 0.30
    end
    if not on(0.0, 0.0) then return nil end
    local pts = {}
    for i, w in ipairs(WAYS) do
        local a, b = 0.0, 0.08
        while b < 1.2 and on(w[1] * b, w[2] * b) do a, b = b, b + 0.08 end
        for _ = 1, 4 do local m = (a + b) * 0.5; if on(w[1] * m, w[2] * m) then a = m else b = m end end
        pts[i] = { w[1] * a, w[2] * a }
    end
    return pts
end

-- how far that edge is from this point in the 24 directions
local function reach(pts, x, y)
    local r = {}
    for i, w in ipairs(WAYS) do
        local best = 0.0
        for k = 1, #pts do
            local a, b = pts[k], pts[k % #pts + 1]
            local ax, ay, dx, dy = a[1] - x, a[2] - y, b[1] - a[1], b[2] - a[2]
            local det = dx * w[2] - dy * w[1]
            if math.abs(det) > 1e-9 then
                local t, s = (dx * ay - dy * ax) / det, (w[1] * ay - w[2] * ax) / det
                if s >= -0.001 and s <= 1.001 and t > best then best = t end
            end
        end
        r[i] = best
    end
    return r
end

-- one of the sheets made for a whole window, the largest that stays on this glass and is curved like it
local function whole(car, win, c, way, tilt, stuff)
    local right, up, out = lean(way, tilt)
    local pts = outline(car, c, right, up, out, stuff)
    if not pts then return nil end
    local x0, x1, y0, y1 = 1e9, -1e9, 1e9, -1e9
    for _, p in ipairs(pts) do x0, x1, y0, y1 = math.min(x0, p[1]), math.max(x1, p[1]), math.min(y0, p[2]), math.max(y1, p[2]) end
    local x, y = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    local r, all = reach(pts, x, y), 0.0
    for i = 1, RAYS do all = all + r[i] * r[i] end
    local kind, fits, top = win == 7 and 'g' or win == 6 and 'f' or 'd', {}, 0.0
    for name, s in pairs(Shapes) do
        if s[5] and name:sub(1, 1) == kind and s[2] < x1 - x0 + 0.03 and s[3] < y1 - y0 + 0.03 then
            local area = 0.0
            for i = 1, RAYS do
                local e = REACH[s[5]:byte(i)]
                if e > r[i] + 0.02 then area = nil; break end
                area = area + e * e
            end
            if area then fits[#fits + 1] = { name, area }; top = math.max(top, area) end
        end
    end
    if top < all * 0.6 then return nil end
    -- the surface at a few places well inside the edge
    local us, vs, zs = {}, {}, {}
    for i = 1, RAYS, 2 do
        for _, part in ipairs({ 0.45, 0.85 }) do
            local u, v = WAYS[i][1] * r[i] * part, WAYS[i][2] * r[i] * part
            local at, m = hit(car, c + right * (x + u) + up * (y + v) + out, -out)
            if at and m == stuff then us[#us + 1], vs[#vs + 1], zs[#zs + 1] = u, v, dot(at - c, out) end
        end
    end
    if #us < RAYS / 2 then return nil end
    local best
    for _, f in ipairs(fits) do
        if f[2] > top * 0.9 then
            local rest = {}
            for i = 1, #us do rest[i] = zs[i] - Rise(f[1], us[i], vs[i]) end
            local a, b = line(vs, rest)
            local lo, hi = 1e9, -1e9
            for i = 1, #us do local e = rest[i] - a - b * vs[i]; lo, hi = math.min(lo, e), math.max(hi, e) end
            local cost = hi - lo + (1.0 - f[2] / top) * 0.05
            if not best or cost < best.cost or cost == best.cost and f[1] < best.name then best = { cost = cost, name = f[1], gap = hi - lo, z = a + hi + GAP, b = b } end
        end
    end
    if best.gap > 0.035 then return nil end
    local off = right * x + up * y + out * best.z
    return { best.name, off.x, off.y, off.z, Glass.angles(lean(way, tilt + math.deg(math.atan(best.b)))) }
end

-- the sheet for this window as { sheet, right, forward, up, and three angles }, or nil when nothing fits on it
function Fit.measure(car, win)
    if Glass.bone(car, win) == -1 then return nil end
    local c = Glass.middle(car, win)
    -- how steep it is: from outside and above, then again and again straight onto it. Side windows also turn a little to the front
    local way, tilt = facing(c, win)
    local stuff
    for _ = 1, 4 do
        local right, up, out = lean(way, tilt)
        local us, vs, zs = {}, {}, {}
        for _, v in ipairs({ -0.07, 0.0, 0.07 }) do
            for _, u in ipairs({ -0.12, 0.12 }) do
                local at, m = hit(car, c + right * u + up * v + out, -out)
                if at then us[#us + 1], vs[#vs + 1], zs[#zs + 1], stuff = u, v, dot(at - c, out), stuff or m end
            end
        end
        if #vs < 4 then return nil end
        local _, b = line(vs, zs)
        tilt = Kit.clamp(tilt + math.deg(math.atan(b)), 0.0, 92.0)
        if win < 6 then
            local _, k = line(us, zs)
            way = way - right * k
            way = way / #way
        end
    end
    local place = whole(car, win, c, way, tilt, stuff)
    if place then return place end
    local right, up, out = lean(way, tilt)
    for _, size in ipairs({ 'l', 'm', 's' }) do
        local s = Sizes[size]
        for _, step in ipairs({ 0.0, 0.03, -0.03, 0.06, -0.06, 0.09, -0.09, 0.12, -0.12 }) do
            local us, vs, zs, ok = {}, {}, {}, true
            for _, v in ipairs({ -0.5, 0.0, 0.5 }) do
                for i = -3, 3 do
                    local u, w = i / 6 * (s.w + 0.04), v * (s.h + 0.02)
                    local at, m = hit(car, c + right * u + up * (w + step) + out, -out)
                    if not at or m ~= stuff then ok = false; break end -- past the edge of the glass
                    us[#us + 1], vs[#vs + 1], zs[#zs + 1] = u, w, dot(at - c, out)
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
                    return { size .. best.bend, off.x, off.y, off.z, Glass.angles(lean(way, tilt + math.deg(math.atan(best.b)))) }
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

function Fit.start(car, win)
    if fitting or Draw.busy() then return end
    fitting = true
    CreateThread(function()
        local model = GetEntityModel(car)
        local now = Glass.place(model, win) or Fit.measure(car, win)
        if not now then
            local right, up, out = lean(facing(Glass.middle(car, win), win))
            now = { 's3', out.x * 0.03, out.y * 0.03, out.z * 0.03, Glass.angles(right, up, out) }
        end
        local p = { now[1], now[2], now[3], now[4], now[5], now[6] or 0.0, now[7] or 0.0 }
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
            obj, copy = Glass.sheet(car, win, p, canvas.slot.txd)
            Dust.drop(car, win)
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
                local right, up, off = Glass.axes(p)
                local go, r = up * slide + off * out, math.rad(tilt)
                p[2], p[3], p[4] = p[2] + go.x, p[3] + go.y, p[4] + go.z
                p[5], p[6], p[7] = Glass.angles(right, up * math.cos(r) + off * math.sin(r), off * math.cos(r) - up * math.sin(r))
                Glass.attach(obj, car, win, p)
            end
            local size, bend = p[1]:match('^([sml])(%d)$')
            if once('size') then
                local at = 0 -- from a whole window to the general sheets
                for i, name in ipairs(ORDER) do if name == size then at = i end end
                p[1] = ORDER[at % #ORDER + 1] .. (bend or 3); build()
            end
            if once('bend') and size then p[1] = size .. (tonumber(bend) % BENDS + 1); build() end
            if once('save') then
                TriggerServerEvent('zxc_washme:fitted', model, win, p)
                print(("    [`%s`] = { [%d] = { '%s', %.4f, %.4f, %.4f, %.2f, %.2f, %.2f } },"):format(GetDisplayNameFromVehicleModel(model):lower(), win, table.unpack(p))) -- for Config.Vehicles, if you want it there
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
