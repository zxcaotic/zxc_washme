-- A line drawn with the finger, as bytes: one byte (1 = goes on where the last one ended), then three bytes for every point,
-- twelve bits across and twelve down the window. Any bytes of the right length are a valid line, so there is nothing to fake in them.
Strokes = { most = 400 } -- points in one piece
local char, floor = string.char, math.floor

-- points: x1, y1, x2, y2, ... from 0 to 1
function Strokes.pack(points, more)
    local out = { char(more and 1 or 0) }
    for i = 1, #points, 2 do
        local x, y = floor(math.min(1.0, math.max(0.0, points[i])) * 4095 + 0.5), floor(math.min(1.0, math.max(0.0, points[i + 1])) * 4095 + 0.5)
        out[#out + 1] = char(x >> 4, (x & 15) << 4 | y >> 8, y & 255)
    end
    return table.concat(out)
end

function Strokes.read(bytes)
    local points, n = {}, 0
    for i = 2, #bytes - 2, 3 do
        local a, b, c = bytes:byte(i, i + 2)
        points[n + 1], points[n + 2] = (a << 4 | b >> 4) / 4095, ((b & 15) << 8 | c) / 4095
        n = n + 2
    end
    return points
end

function Strokes.more(bytes) return bytes:byte(1) == 1 end
function Strokes.count(bytes) return (#bytes - 1) // 3 end
function Strokes.valid(bytes)
    return type(bytes) == 'string' and #bytes >= 4 and #bytes <= 1 + 3 * Strokes.most and (#bytes - 1) % 3 == 0 and bytes:byte(1) <= 1
end

-- leaves out points a straight line runs past anyway. room is in the same unit as the points, tall = how much a step down counts
function Strokes.thin(p, room, tall)
    local n = #p // 2
    if n < 3 then return p end
    local keep, todo = { [1] = true, [n] = true }, { { 1, n } }
    while #todo > 0 do
        local job = table.remove(todo)
        local a, b = job[1], job[2]
        local ax, ay = p[a * 2 - 1], p[a * 2] * tall
        local dx, dy = p[b * 2 - 1] - ax, p[b * 2] * tall - ay
        local ll, far, at = dx * dx + dy * dy, 0.0, nil
        for i = a + 1, b - 1 do
            local x, y = p[i * 2 - 1] - ax, p[i * 2] * tall - ay
            local t = ll > 0.0 and math.min(1.0, math.max(0.0, (x * dx + y * dy) / ll)) or 0.0
            local ex, ey = x - t * dx, y - t * dy
            local d = ex * ex + ey * ey
            if d > far then far, at = d, i end
        end
        if at and far > room * room then
            keep[at] = true
            todo[#todo + 1] = { a, at }; todo[#todo + 1] = { at, b }
        end
    end
    local out = {}
    for i = 1, n do if keep[i] then out[#out + 1] = p[i * 2 - 1]; out[#out + 1] = p[i * 2] end end
    return out
end
