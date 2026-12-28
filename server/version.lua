-- Asks once after the start whether a newer version is out and prints the answer in the server console.
-- It only reads a public file; nothing about your server is sent. Config.VersionCheck = false switches it off.
if Config.VersionCheck == false then return end -- missing in an older config.lua = on

local LIST = 'https://shop.zxcaotic.com/versions.json'
local STORE, DISCORD = 'https://shop.zxcaotic.com', 'https://discord.gg/ZMy7gmz38y'
local resource = GetCurrentResourceName()
local product = GetResourceMetadata(resource, 'name', 0) or resource -- the folder may have another name
local mine = GetResourceMetadata(resource, 'version', 0) or '0.0.0'
local LINE = '^5' .. ('='):rep(74) .. '^7'

-- 1.10.0 is newer than 1.9.2: compared number by number. Returns -1, 0 or 1.
local function compare(a, b)
    local left, right = {}, {}
    for part in a:gmatch('%d+') do left[#left + 1] = tonumber(part) end
    for part in b:gmatch('%d+') do right[#right + 1] = tonumber(part) end
    for i = 1, math.max(#left, #right) do
        local x, y = left[i] or 0, right[i] or 0
        if x ~= y then return x < y and -1 or 1 end
    end
    return 0
end

local function clean(text) return (tostring(text):gsub('[%c^]', ' '):sub(1, 110)) end -- one line, no colours of its own

local function show(entry)
    local latest = clean(entry.version)
    local order = compare(mine, latest)
    print(LINE)
    print(('  ^5%s^7  ·  version check'):format(product))
    print(('  Your version:    %s%s^7'):format(order < 0 and '^1' or '^2', mine))
    print(('  Latest version:  ^2%s^7'):format(latest))
    if order < 0 then
        local page = type(entry.url) == 'string' and entry.url:match('^https://[%w%._/-]+$') -- the free ones are on GitHub
        print('  ^3An update is available. ' .. (page and 'Download: ' .. page or 'Download it from your Cfx.re Portal.') .. '^7')
        if type(entry.notes) == 'table' then
            for i = 1, math.min(#entry.notes, 6) do print('    - ' .. clean(entry.notes[i])) end
        end
    elseif order > 0 then
        print('  ^3You are using a newer version than the released one.^7')
    else
        print('  ^2You are up to date.^7')
    end
    print(' ')
    print(('  Discord:         ^4%s^7'):format(DISCORD))
    print(('  Store:           ^4%s^7'):format(STORE))
    print(LINE)
end

local WAIT = { 4000, 20000, 60000 } -- after the other start messages; asked again later when the line is still busy
local function ask(try)
    SetTimeout(WAIT[try], function()
        PerformHttpRequest(LIST, function(status, body)
            local ok, list = pcall(json.decode, body or '')
            local entry = status == 200 and ok and type(list) == 'table' and type(list.scripts) == 'table' and list.scripts[product]
            if type(entry) == 'table' and entry.version then return show(entry) end
            if (status == 0 or status >= 500) and WAIT[try + 1] then return ask(try + 1) end
            print(('^3[%s] version %s, could not ask for the latest one (%s)^7'):format(resource, mine, status == 200 and 'not listed' or status))
        end, 'GET')
    end)
end
ask(1)
