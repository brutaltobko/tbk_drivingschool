Config = {}

Config.Locale = 'en'
Config.Debug = false

Config.Ped = `a_m_y_business_03`
Config.SpawnRadius = 30.0
Config.TargetDistance = 2.5

Config.Blip = {
    enabled = true,
    sprite = 408,
    colour = 0,
    scale = 0.75
}

Config.Payment = 'both'
Config.MoneyItem = 'money'

Config.Schools = {
    {
        label = 'Strawberry',
        coords = vec4(240.6801, -1378.9984, 33.7417, 143.2685),
        spawn = vec4(227.3723, -1403.2523, 30.2014, 144.4916),
        route = 'city'
    }
}

Config.Theory = {
    license = 'dmv',
    price = 500,
    questions = 10,
    pass = 8
}

Config.Licenses = {
    { id = 'drive', icon = 'car', price = 2500, model = 'blista', type = 'automobile', route = 'city', belt = true },
    { id = 'drive_bike', icon = 'motorcycle', price = 3000, model = 'sanchez', type = 'bike', route = 'city', helmet = true },
    { id = 'drive_truck', icon = 'truck', price = 5000, model = 'mule3', type = 'automobile', route = 'city', belt = true, limit = -10 }
}

Config.Drive = {
    maxErrors = 5,
    tolerance = 5,
    speedingDelay = 5,
    warnTime = 10,
    radius = 6.0,
    marker = 3.0,
    leaveTime = 15,
    timeLimit = 480,
    offRoute = 300.0,
    damage = 15.0,
    lightsFrom = 20,
    lightsTo = 6,
    cooldown = 60,
    plate = 'SKOLA',
    instructor = `a_m_y_business_03`
}

Config.Speed = {
    residence = 50,
    town = 80,
    freeway = 120
}

Config.Routes = {
    city = {
        { coords = vec3(228.7577, -1323.0162, 29.2887), zone = 'residence' },
        { coords = vec3(434.6016, -1425.5884, 29.2894), stop = true },
        { coords = vec3(329.5854, -1458.4890, 29.7964) },
        { coords = vec3(253.2157, -1425.5961, 29.2880) },
        { coords = vec3(233.2204, -1392.6862, 30.5170) }
    }
}

Config.LicenseById = {}

for _, license in ipairs(Config.Licenses) do
    Config.LicenseById[license.id] = license
end
