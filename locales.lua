Locales = {
    en = {
        title = 'Driving School',
        instructor = 'Instructor',
        target = 'Talk to instructor',
        theory = 'Theory test',
        theory_desc = '%s questions, %s correct to pass',
        lic_dmv = 'Driving permit',
        lic_drive = 'Car',
        lic_drive_bike = 'Motorcycle',
        lic_drive_truck = 'Truck',
        lic_desc = 'Practical driving test',
        owned = 'You already have this',
        need_theory = 'Pass the theory test first',
        price = '$%s',
        question = 'Question %s of %s',
        theory_pass = 'Theory passed, %s of %s correct',
        theory_fail = 'Theory failed, %s of %s correct, you needed %s',
        drive_start = 'Follow the checkpoints and keep to the rules',
        hud = '%s/%s  ·  Errors %s/%s  ·  %s km/h',
        zone_residence = 'Residential area, limit %s km/h',
        zone_town = 'Town, limit %s km/h',
        zone_freeway = 'Freeway, limit %s km/h',
        next_stop = 'Stop completely at the next point',
        stopped = 'Good, carry on',
        warn_belt = 'Fasten your seatbelt',
        warn_helmet = 'Put on a helmet',
        warn_lights = 'Turn your lights on',
        back_in = 'Get back in the vehicle',
        err_speed = 'Too fast, the limit is %s km/h',
        err_crash = 'You crashed',
        err_ped = 'You hit a pedestrian',
        err_belt = 'You drove without a seatbelt',
        err_helmet = 'You rode without a helmet',
        err_lights = 'You drove without lights',
        err_stop = 'You did not stop',
        errors = 'Errors %s of %s',
        fail_errors = 'Too many errors, test failed',
        fail_left = 'You left the vehicle, test failed',
        fail_vehicle = 'The vehicle is gone, test failed',
        fail_route = 'You left the route, test failed',
        fail_time = 'Time is up, test failed',
        fail_dead = 'Test failed',
        passed = 'Test passed, you got: %s',
        no_money = 'You need $%s',
        too_far = 'Stay near the driving school',
        busy = 'You are already taking a test',
        cooldown = 'Try again in %s s',
        spawn_blocked = 'The parking spot is blocked',
        failed = 'Something went wrong, try again'
    },

    cz = {
        title = 'Autoškola',
        instructor = 'Instruktor',
        target = 'Mluvit s instruktorem',
        theory = 'Teoretický test',
        theory_desc = '%s otázek, na úspěch %s správně',
        lic_dmv = 'Teorie',
        lic_drive = 'Osobní auto',
        lic_drive_bike = 'Motorka',
        lic_drive_truck = 'Nákladní auto',
        lic_desc = 'Praktická jízda',
        owned = 'Už máš',
        need_theory = 'Nejdřív udělej teorii',
        price = '$%s',
        question = 'Otázka %s z %s',
        theory_pass = 'Teorie splněna, %s z %s správně',
        theory_fail = 'Teorie nesplněna, %s z %s správně, potřebuješ %s',
        drive_start = 'Jeď přes body a dodržuj pravidla',
        hud = '%s/%s  ·  Chyby %s/%s  ·  %s km/h',
        zone_residence = 'Obytná zóna, limit %s km/h',
        zone_town = 'Město, limit %s km/h',
        zone_freeway = 'Dálnice, limit %s km/h',
        next_stop = 'Na dalším bodě úplně zastav',
        stopped = 'Dobře, pokračuj',
        warn_belt = 'Zapni si pás',
        warn_helmet = 'Nasaď si helmu',
        warn_lights = 'Zapni světla',
        back_in = 'Vrať se do vozidla',
        err_speed = 'Moc rychle, limit je %s km/h',
        err_crash = 'Nabourals',
        err_ped = 'Srazils chodce',
        err_belt = 'Jel jsi bez pásu',
        err_helmet = 'Jel jsi bez helmy',
        err_lights = 'Jel jsi bez světel',
        err_stop = 'Nezastavils',
        errors = 'Chyby %s z %s',
        fail_errors = 'Moc chyb, zkouška nesplněna',
        fail_left = 'Opustils vozidlo, zkouška nesplněna',
        fail_vehicle = 'Vozidlo zmizelo, zkouška nesplněna',
        fail_route = 'Sjel jsi z trasy, zkouška nesplněna',
        fail_time = 'Vypršel čas, zkouška nesplněna',
        fail_dead = 'Zkouška nesplněna',
        passed = 'Zkouška splněna, máš: %s',
        no_money = 'Potřebuješ $%s',
        too_far = 'Zůstaň u autoškoly',
        busy = 'Už děláš zkoušku',
        cooldown = 'Zkus to znovu za %s s',
        spawn_blocked = 'Parkovací místo je obsazené',
        failed = 'Něco se pokazilo, zkus to znovu'
    }
}

local lang = ({ cs = 'cz', sk = 'cz' })[Config.Locale] or Config.Locale
local en = Locales.en
local t = Locales[lang] or en

Lang = Locales[lang] and lang or 'en'

function Txt(key, ...)
    local str = t[key] or en[key] or key
    if select('#', ...) > 0 then return str:format(...) end
    return str
end

function Money(n)
    local s = tostring(math.floor(tonumber(n) or 0)):reverse():gsub('(%d%d%d)', '%1,'):reverse()
    return (s:gsub('^,', ''))
end
