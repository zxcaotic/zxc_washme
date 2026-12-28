local resource = GetCurrentResourceName()

local function load(name)
    local raw = LoadResourceFile(resource, ('locales/%s.json'):format(name))
    return raw and json.decode(raw)
end

-- English fills any key a translation leaves out.
Locale = load('en') or {}
local wanted = Config.Locale
if wanted == 'auto' then wanted = GetConvar('zxc:locale', GetConvar('ox:locale', 'en')) end
if wanted ~= 'en' then
    local chosen = load(wanted) or load(wanted:sub(1, 2))
    if chosen then
        for key, text in pairs(chosen) do Locale[key] = text end
    else
        print(('^3[%s] locales/%s.json is missing or broken, using English^0'):format(resource, wanted))
    end
end

function L(key, ...)
    local text = Locale[key] or key
    return select('#', ...) > 0 and text:format(...) or text
end
