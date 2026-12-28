fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'zxc_washme'
author 'zxcaotic'
description 'Dust settles on the rear windows of dirty cars, and everybody can write in it with a finger until the car is washed'
version '1.0.0'

shared_scripts {
    'config.lua',
    'shared/locale.lua',
    'shared/cars.lua',
    'shared/strokes.lua',
}

client_scripts {
    'shared/reach.lua',
    'bridge/client.lua',
    'client/kit.lua',
    'client/film.lua',
    'client/glass.lua',
    'client/dust.lua',
    'client/hand.lua',
    'client/fit.lua',
    'client/draw.lua',
    'client/main.lua',
}

server_scripts {
    'bridge/server.lua',
    'server/main.lua',
    'server/version.lua',
}

ui_page 'web/index.html'
data_file 'DLC_ITYP_REQUEST' 'stream/zxc_washme.ytyp'

files {
    'data/film_*.txt',
    'locales/*.json',
    'web/index.html',
    'web/style.css',
    'web/js/*.js',
    'web/fonts/*',
    'web/sounds/*.ogg',
    'stream/zxc_washme.ytyp',
}

dependencies {
    '/onesync',
    '/server:7290',
}
