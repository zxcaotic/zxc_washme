-- The dust as a picture that is painted here, pixel by pixel. Every touched pixel remembers how far away the nearest finger line runs:
-- close to it the glass is bare, right beside it lies the dust that was pushed away. So lines can come in any order and overlap as they like.
Film = {}
local RES, START = GetCurrentResourceName(), GetGameTimer()
local LOW, STEPS = 35, 91 -- data/film_*.txt: one letter for every pixel, from # (no dust) to ~ (most)
local WIDE, HIGH = 1088, 640 -- film_w.txt: one big picture, the ones for whole windows are cut out of its middle
local BUDGET = 6000 -- pixels looked at in one frame, about half a millisecond
local SIDE = 4.0 -- pixels beside a finger that change too
local floor, sqrt, byte = math.floor, math.sqrt, string.byte
local colour, base, pool, plain = {}, {}, {}, {}

do
    local dust, strength = Config.Look.dust, Kit.clamp(Config.Look.strength, 0.1, 1.0)
    for i = 0, STEPS do
        local v = i / STEPS
        local light = 0.90 + 0.16 * v
        local function c(k) return floor(Kit.clamp(dust[k] * light, 0, 255) + 0.5) end
        colour[i] = { c(1), c(2), c(3), v * strength * 255.0 }
    end
end

local spent = 0
local function spend(n)
    spent = spent + n
    if spent > BUDGET then spent = 0; Wait(0) end
end

-- the untouched dust of one size, made once
local function ground(size, pitch)
    local b = base[size]
    if b then return b end
    local s = Sizes[size]
    local whole = size:sub(1, 1) == 'w'
    local file = ('data/film_%s.txt'):format(whole and 'w' or size)
    local text = LoadResourceFile(RES, file)
    if not text or #text ~= (whole and WIDE * HIGH or s.tw * s.th) then print(('^1[%s] %s is missing or broken^0'):format(RES, file)); return nil end
    local map = {}
    for i = 0, STEPS do local c = colour[i]; map[string.char(LOW + i)] = string.char(c[3], c[2], c[1], floor(c[4])) end
    local rows, letters, gap = {}, {}, ('\0'):rep(math.max(0, pitch - s.tw * 4))
    local wide = whole and WIDE or s.tw
    local skip = whole and (HIGH - s.th) // 2 * WIDE + (WIDE - s.tw) // 2 or 0
    for y = 0, s.th - 1 do
        local row = text:sub(skip + y * wide + 1, skip + y * wide + s.tw)
        letters[y + 1], rows[y + 1] = row, row:gsub('.', map) .. gap
        spend(s.tw)
    end
    base[size] = base[size] or { text = whole and table.concat(letters) or text, pixels = table.concat(rows) }
    return base[size]
end

local count = 0
local function texture(size)
    count = count + 1
    local s, name = Sizes[size], ('%s_%s_%d_%d'):format(RES, size, count, START) -- a new name after every restart
    local tex = CreateRuntimeTexture(CreateRuntimeTxd(name), 'film', s.tw, s.th)
    if not tex or tex == 0 then return nil end
    return { txd = name, tex = tex, pitch = GetRuntimeTexturePitch(tex) }
end

-- the picture of plain dust: one for each size, the same for all cars. Yields the first time
function Film.plain(size)
    local slot = plain[size]
    if slot then return slot.done and slot.txd or nil end
    slot = texture(size)
    if not slot then return nil end
    plain[size] = slot
    local b = ground(size, slot.pitch)
    if not b then return nil end
    SetRuntimeTextureArgbData(slot.tex, b.pixels, #b.pixels)
    slot.done = true
    return slot.txd
end

-- a picture of that size, lent until Film.close. nil = all of them are in use
function Film.open(size)
    local s, list, slot = Sizes[size], pool[size] or {}, nil
    pool[size] = list
    for _, other in ipairs(list) do if not other.busy then slot = other; break end end
    if not slot then
        if #list > Config.View.most then return nil end
        slot = texture(size)
        if not slot then return nil end
        list[#list + 1] = slot
    end
    slot.busy = true
    return { slot = slot, size = size, w = s.tw, h = s.th, r = s.finger / s.w * s.tw * 0.5, near = {}, fresh = {} }
end
function Film.close(c) if c and not c.closed then c.closed = true; c.slot.busy = false end end

-- bare dust on the whole window. Yields the first time
function Film.blank(c)
    local b = ground(c.size, c.slot.pitch)
    if not b or c.closed then return false end
    c.text, c.near, c.fresh, c.next, c.gone = b.text, {}, {}, nil, nil -- near[y][x]: squared distance to the nearest line, in pixels
    SetRuntimeTextureArgbData(c.slot.tex, b.pixels, #b.pixels)
    return true
end

local function stamp(c, near, fresh, ax, ay, bx, by)
    local reach = c.r + SIDE
    local x0, x1 = math.max(0, floor(math.min(ax, bx) - reach)), math.min(c.w - 1, floor(math.max(ax, bx) + reach))
    local y0, y1 = math.max(0, floor(math.min(ay, by) - reach)), math.min(c.h - 1, floor(math.max(ay, by) + reach))
    local dx, dy, most = bx - ax, by - ay, reach * reach
    local ll = dx * dx + dy * dy
    local k = ll > 1e-9 and 1.0 / ll or 0.0
    for y = y0, y1 do
        local row = near[y]
        if not row then row = {}; near[y] = row end
        local py = y + 0.5 - ay
        for x = x0, x1 do
            local px = x + 0.5 - ax
            local t = (px * dx + py * dy) * k
            if t < 0.0 then t = 0.0 elseif t > 1.0 then t = 1.0 end
            local ex, ey = px - t * dx, py - t * dy
            local d = ex * ex + ey * ey
            if d < most then
                local old = row[x]
                if not old or d < old then row[x] = d; if fresh then fresh[y * c.w + x] = true end end
            end
        end
    end
    return (x1 - x0 + 1) * (y1 - y0 + 1)
end

-- one pixel as it has to look now
local function paint(c, x, y, d)
    local dust = colour[byte(c.text, y * c.w + x + 1) - LOW]
    local a = dust[4]
    if d then
        d = sqrt(d) - c.r
        local open = d < -0.9 and 0.0 or d > 0.9 and 1.0 or (d + 0.9) / 1.8
        local heap = 1.0 - ((d - 1.9) / 1.9) ^ 2
        a = a * (0.05 + 0.95 * open + (heap > 0.0 and 0.30 * heap * open or 0.0))
        if a > 255.0 then a = 255.0 end
    end
    SetRuntimeTexturePixel(c.slot.tex, x, y, dust[1], dust[2], dust[3], floor(a))
end

-- a piece of a line, from 0 to 1 across and down the window. It shows after Film.flush
function Film.line(c, ax, ay, bx, by)
    ax, ay, bx, by = ax * c.w, ay * c.h, bx * c.w, by * c.h
    if c.next then stamp(c, c.next, nil, ax, ay, bx, by) end
    stamp(c, c.near, c.fresh, ax, ay, bx, by)
end
-- the sleeve: everything within room (metres) of this piece of a line is wiped off, at once and for good
function Film.wipe(c, ax, ay, bx, by, room)
    if c.closed then return end
    ax, ay, bx, by = ax * c.w, ay * c.h, bx * c.w, by * c.h
    local r = room * c.w / Sizes[c.size].w
    local y0, y1 = math.max(0, floor(math.min(ay, by) - r)), math.min(c.h - 1, floor(math.max(ay, by) + r))
    local x0, x1 = math.max(0, floor(math.min(ax, bx) - r)), math.min(c.w - 1, floor(math.max(ax, bx) + r))
    local dx, dy = bx - ax, by - ay
    local k = dx * dx + dy * dy
    k = k > 1e-9 and 1.0 / k or 0.0
    local gone, inner, outer = c.gone or {}, (r - 5.0) ^ 2, r * r
    c.gone = gone
    for y = y0, y1 do
        local row, py = gone[y], y + 0.5 - ay
        if not row then row = {}; gone[y] = row end
        for x = x0, x1 do
            if row[x] ~= 2 then
                local px = x + 0.5 - ax
                local t = (px * dx + py * dy) * k
                if t < 0.0 then t = 0.0 elseif t > 1.0 then t = 1.0 end
                local d = (px - t * dx) ^ 2 + (py - t * dy) ^ 2
                if d < inner then row[x] = 2; SetRuntimeTexturePixel(c.slot.tex, x, y, 0, 0, 0, 0)
                elseif d < outer and not row[x] then
                    row[x] = 1
                    local dust = colour[byte(c.text, y * c.w + x + 1) - LOW]
                    SetRuntimeTexturePixel(c.slot.tex, x, y, dust[1], dust[2], dust[3], floor(dust[4] * 0.4))
                end
            end
        end
    end
    CommitRuntimeTexture(c.slot.tex)
end
function Film.flush(c)
    local set = c.fresh
    if c.closed or not next(set) then return end
    c.fresh = {}
    for i in pairs(set) do local y = i // c.w; local x = i - y * c.w; paint(c, x, y, c.near[y][x]) end
    CommitRuntimeTexture(c.slot.tex)
end

-- whole stored lines, over a few frames, into a table of distances
local function trace(c, bytes, near)
    local p = Strokes.read(bytes)
    for i = 1, math.max(1, #p - 3), 2 do
        if c.closed then return end
        local ax, ay, bx, by = p[i], p[i + 1], p[i + 2] or p[i], p[i + 3] or p[i + 1]
        spend(stamp(c, near, nil, ax * c.w, ay * c.h, bx * c.w, by * c.h))
    end
end

-- shows exactly these lines, without a moment of bare dust. Lines drawn meanwhile stay
function Film.redo(c, list)
    if c.redoing then c.again = list; return end
    c.redoing = true
    repeat
        c.again = nil
        local map, old = {}, c.near
        c.next = map
        local i = 1
        while list[i] do trace(c, list[i], map); i = i + 1 end -- lines that arrive meanwhile are in here too
        if c.closed then return end
        c.near, c.next = map, nil
        for y = 0, c.h - 1 do
            local was, now, n = old[y], map[y], 0
            if was then for x, d in pairs(was) do local new = now and now[x]; if new ~= d then n = n + 4; paint(c, x, y, new) end end end
            if now then
                for x, d in pairs(now) do if not was or not was[x] then n = n + 4; paint(c, x, y, d) end end
            end
            spend(n + 40)
            if c.closed then return end
        end
        CommitRuntimeTexture(c.slot.tex)
        list = c.again
    until not list
    c.redoing = nil
end
