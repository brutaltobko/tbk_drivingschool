fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'Tobko'
description 'NPC driving school'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'locales.lua'
}

client_script 'client.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'sv_config.lua',
    'questions.lua',
    'server.lua'
}

dependencies {
    'ox_lib',
    'ox_target',
    'oxmysql'
}
