-- Small helpers shared by the client files: loading, keys, easing and messages to the page.
Kit = {}
local resource = GetCurrentResourceName()

function Kit.clamp(v, lo, hi) return math.min(hi, math.max(lo, v)) end
function Kit.damp(rate, dt) return 1.0 - math.exp(-rate * dt) end -- share of the way to go this frame, the same at any fps
function Kit.smooth(t) t = Kit.clamp(t, 0.0, 1.0); return t * t * (3.0 - 2.0 * t) end
function Kit.wrap(a) return (a + 180.0) % 360.0 - 180.0 end
function Kit.dir(h) local r = math.rad(h); return vector3(-math.sin(r), math.cos(r), 0.0) end
function Kit.heading(v) return math.deg(math.atan(-v.x, v.y)) end

local function wait(ready)
    local stop = GetGameTimer() + 8000
    while not ready() do
        if GetGameTimer() > stop then return false end
        Wait(0)
    end
    return true
end
function Kit.model(name)
    local model = joaat(name)
    if not IsModelInCdimage(model) then print(('^1[%s] the model "%s" does not exist^0'):format(resource, name)); return nil end
    RequestModel(model)
    return wait(function() return HasModelLoaded(model) end) and model or nil
end
function Kit.dict(name)
    if not DoesAnimDictExist(name) then print(('^1[%s] the animations "%s" do not exist^0'):format(resource, name)); return false end
    RequestAnimDict(name)
    return wait(function() return HasAnimDictLoaded(name) end)
end

-- first thing between two points: hit point, normal, what it is
function Kit.ray(a, b, flags, ignore)
    local handle = StartExpensiveSynchronousShapeTestLosProbe(a.x, a.y, a.z, b.x, b.y, b.z, flags or 1 + 16, ignore or 0, 4)
    local _, hit, at, normal, what = GetShapeTestResult(handle)
    if hit == 1 or hit == true then return at, normal, what end
end

-- a player who is busy with something else cannot start
function Kit.free(ped)
    return not (IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) or IsPedRagdoll(ped) or IsPedSwimming(ped) or IsPedFalling(ped) or IsPauseMenuActive()) and Bridge.canUse()
end

-- poses: a clip whose time is set by hand. 1 = loop, 1048576 = the weapon in the hand is hidden; no IK, so hands stay where they were put
local IK = 1 + 2 + 4 + 8 + 16
function Kit.pose(ped, dict, clip, phase, blend, flags)
    local speed = 1.0 / math.max(0.02, blend or 0.2)
    TaskPlayAnim(ped, dict, clip, speed + 0.0, -speed + 0.0, -1, flags or 1 + 1048576, Kit.clamp(phase, 0.0, 0.999) + 0.0, true, IK, false)
end
function Kit.phase(ped, dict, clip, phase) SetEntityAnimCurrentTime(ped, dict, clip, Kit.clamp(phase, 0.0, 0.999) + 0.0) end

-- keys ---------------------------------------------------------------------------------------------------------------
-- Every key is a normal FiveM binding: a player changes it in the game's settings, and nothing has to look for it each frame.
local NAMED = {
    b_100 = 'LMB', b_101 = 'RMB', b_102 = 'MMB', b_194 = '↑', b_195 = '↓', b_196 = '←', b_197 = '→', b_198 = 'Del', b_199 = 'Esc', b_200 = 'Ins',
    b_1000 = 'Shift', b_1001 = 'R Shift', b_1002 = 'Tab', b_1003 = 'Enter', b_1004 = 'Back', b_1009 = 'PgUp', b_1010 = 'PgDn', b_1012 = 'Caps',
    b_1013 = 'Ctrl', b_1014 = 'R Ctrl', b_1015 = 'Alt', b_1016 = 'R Alt', b_2000 = 'Space',
}
local WORDS = { SPACE = 'Space', LSHIFT = 'Shift', RSHIFT = 'R Shift', LCONTROL = 'Ctrl', LMENU = 'Alt', LEFT = '←', RIGHT = '→', UP = '↑', DOWN = '↓', RETURN = 'Enter', BACK = 'Back', TAB = 'Tab', MOUSE_LEFT = 'LMB', MOUSE_RIGHT = 'RMB' }
Kit.held = {}
function Kit.bind(name, down, up)
    local key = Config.Keys[name]; if not key then return end
    local cmd = resource .. '_' .. name
    RegisterCommand('+' .. cmd, function() Kit.held[name] = true; if down then down() end end, false)
    RegisterCommand('-' .. cmd, function() Kit.held[name] = nil; if up then up() end end, false)
    RegisterKeyMapping('+' .. cmd, L('key_' .. name), key:find('^MOUSE_') and 'mouse_button' or 'keyboard', key)
end
-- the key this player really has on it, for the hints
function Kit.key(name)
    local default = Config.Keys[name]; if not default then return nil end
    local text = GetControlInstructionalButton(0, joaat('+' .. resource .. '_' .. name) | 0x80000000, true)
    if type(text) == 'string' then
        if text:sub(1, 2) == 't_' and #text > 2 then return text:sub(3) end
        if NAMED[text] then return NAMED[text] end
    end
    return WORDS[default] or default
end

-- the page -----------------------------------------------------------------------------------------------------------
local last, shown = '', GetResourceKvpString('hud') ~= 'off'
-- rows: { { 'use', 'hint_text' }, ... }; the page only hears about it when something changed
function Kit.hints(rows)
    local list, sign = {}, ''
    for _, row in ipairs(rows or {}) do
        local key = row.key or Kit.key(row[1])
        if key or row.plain then list[#list + 1] = { key = key, text = row.text or L(row[2]), warn = row.warn }; sign = sign .. (key or '') .. list[#list].text .. ';' end
    end
    if sign == last then return end
    last = sign
    SendNUIMessage({ a = 'hints', rows = list })
end
function Kit.toast(text, kind, seconds)
    if not Bridge.notify(text, kind) then SendNUIMessage({ a = 'toast', text = text, kind = kind, time = (seconds or 4.0) * 1000 }) end
end
function Kit.hidden() return not shown end
function Kit.toggleHud()
    shown = not shown
    SetResourceKvp('hud', shown and 'on' or 'off')
    SendNUIMessage({ a = 'show', on = shown })
end
CreateThread(function() Wait(1500); if not shown then SendNUIMessage({ a = 'show', on = false }) end end)

-- sounds are played by the page from web/sounds; loops are changed only when they really change
local loops = {}
function Kit.hit(name, volume, rate)
    if Config.Sound.enabled and volume > 0.01 then SendNUIMessage({ a = 'hit', name = name, v = volume * Config.Sound.volume, rate = rate or 1.0 }) end
end
function Kit.loop(name, volume, rate)
    if not Config.Sound.enabled then return end
    volume = volume < 0.012 and 0.0 or volume
    local was = loops[name]
    if volume == 0.0 and not was then return end
    if was and volume > 0.0 and math.abs(was[1] - volume) < 0.02 and math.abs(was[2] - (rate or 1.0)) < 0.02 then return end
    loops[name] = volume > 0.0 and { volume, rate or 1.0 } or nil
    SendNUIMessage({ a = 'loop', name = name, v = volume * Config.Sound.volume, rate = rate or 1.0 })
end
function Kit.quiet() for name in pairs(loops) do Kit.loop(name, 0.0) end end
-- how loud something is from here, 0 to 1
function Kit.ear(distance) return math.max(0.0, 1.0 - distance / Config.Sound.range) ^ 2 end
