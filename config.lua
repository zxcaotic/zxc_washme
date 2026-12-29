-- zxc Wash Me: every setting lives here. Texts are in locales/, framework and target code is in bridge/.
Config = {}

-- 'auto' picks the running one in this order: qbx_core, qb-core, es_extended, standalone. Only used for the names of the writers.
Config.Framework = 'auto' -- 'auto' | 'qbox' | 'qb' | 'esx' | 'standalone'

-- File name in locales/ without .json. 'auto' follows setr zxc:locale / setr ox:locale, else English.
Config.Locale = 'auto'

-- Looks once after the start whether a newer version is out and says so in the server console. Nothing about your server is sent.
Config.VersionCheck = true

-- How somebody starts. Stand at a window of a dirty car: beside a door, behind the car, or beside the bonnet for the windscreen.
Config.Open = {
    command = 'washme',     -- /washme writes, /washme wipe wipes, /washme hide hides all writings for this player; false = no command
    target = 'auto',        -- eye on the car: 'auto' = the running one, 'ox_target' | 'qb-target', 'none' = off
}

-- A normal FiveM key binding. '' = no key until a player picks one in the game's settings, false = no binding at all.
Config.Keys = {
    write = '',             -- write on the window in front of you
}

-- Keys while writing. Enter and Esc always finish.
Config.DrawKeys = {
    undo = 'Z',             -- takes back the last line; the right mouse button does the same
    view = 'V',             -- the window from close up, or yourself beside the car
}

-- The game counts dirt from 0 (just washed) to 15 (off-road).
Config.Dirt = {
    dust = 4.0,             -- from here on dust covers all windows by itself; false = only where somebody writes
    thick = 11.0,           -- and at this much dirt it is as thick as it gets
    bare = {},              -- windows that never get dusty by themselves: 0 left front, 1 right front, 2 left rear, 3 right rear, 4 and 5 between them,
                            -- 6 windscreen, 7 rear. { 0, 1, 2, 3, 4, 5, 6 } = only the rear window, as in version 1.0
    write = 4.0,            -- so dirty a car has to be before somebody can write on it; 0 = every car
    washed = 1.0,           -- at this much dirt or less the car counts as washed and the writing is gone. Works with every car wash
}

Config.Drawing = {
    reach = 2.6,            -- metres somebody may be away from the place where one stands to write
    stretch = 0.25,         -- metres the arm may be too short for a window; more lets people write on trucks and pickups too, with the finger in the air
    lines = 150,            -- lines one window can hold
    points = 2500,          -- and points in all of them together. Together that is about 7 KB at most
    pause = 3,              -- seconds before the same player can start again
}

-- Wiping a window clean with the sleeve.
Config.Wipe = {
    on = true,              -- false = only a car wash takes a writing away
    seconds = 3.4,          -- how long it takes
    clean = 15,             -- minutes until dust settles on a wiped window again, if the car is still dirty; 0 = at once
}

-- A car that is parked in a garage and taken out again still carries its writing, if it is still dirty.
Config.Garage = {
    keep = true,
    hours = 24,             -- after so many hours it is forgotten. A restart of the script forgets it too
}

-- What a player sees.
Config.View = {
    distance = 40.0,        -- metres from which writings are shown
    most = 10,              -- so many written windows at the same time, the nearest ones
    dust = 35.0,            -- metres from which plain dust is shown
    dusty = 14,             -- on so many cars at the same time, the nearest ones
    inside = false,         -- true = in first person you also look through the dust on the car you sit in
}

Config.Look = {
    dust = { 171, 154, 128 }, -- colour of the dust: red, green, blue
    strength = 0.74,        -- 0.1 = a breath of dust, 1.0 = desert
}

Config.Camera = {
    start = 'close',        -- 'close' = the window from close up, 'side' = the player beside the car
    fill = 0.72,            -- share of the screen the window takes up from close up
    hand = true,            -- show your own arm from close up where it does not block the view
}

Config.Sound = {
    enabled = true,
    volume = 0.5,
    range = 9.0,            -- metres from which a finger on glass can be heard
}

-- Cars nobody can write on, for example { `police`, `ambulance` }.
Config.Blocked = {}

-- Your own cars. On the game's own cars the dust fits every window exactly. A car that is not in the list gets a smaller sheet, and only on the window
-- somebody writes on; the script measures the window for that, which is right most of the time. If the writing floats or sinks into the glass:
-- stand at that window and use /washmeadmin fit. It saves the place and prints the line for here; from then on dust settles on that window by itself too.
Config.Vehicles = {
    -- [`mycar`] = { [7] = { 'm3', 0.0, -0.012, 0.030, 21.5 }, [6] = false }, -- numbers of the windows as in Config.Dirt.bare; false = no dust on it
    -- [`mycar`] = { 'm3', 0.0, -0.012, 0.030, 21.5 },                         -- lines from version 1.0 still work: they mean the rear window
}

-- /washmeadmin clear | clearall | who | fit
Config.Admin = {
    command = 'washmeadmin',
    ace = 'command.washmeadmin', -- who may do that; group.admin has it in a normal server.cfg
}
