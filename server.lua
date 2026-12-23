local ESX
local sessions, cooldowns = {}, {}
local mistakeKinds = { speed = true, crash = true, ped = true, belt = true, helmet = true, lights = true }

CreateThread(function()
    if GetResourceState('es_extended') == 'missing' then return end
    while GetResourceState('es_extended') ~= 'started' do Wait(500) end
    ESX = exports.es_extended:getSharedObject()
end)

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `licenses` (
        `type` VARCHAR(60) NOT NULL,
        `label` VARCHAR(60) NOT NULL,
        PRIMARY KEY (`type`)
    )]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `user_licenses` (
        `id` INT NOT NULL AUTO_INCREMENT,
        `type` VARCHAR(60) NOT NULL,
        `owner` VARCHAR(60) NOT NULL,
        PRIMARY KEY (`id`)
    )]])

    local labels = { { Config.Theory.license, Locales.en.lic_dmv } }
    for _, license in ipairs(Config.Licenses) do
        labels[#labels + 1] = { license.id, Locales.en['lic_' .. license.id] or license.id }
    end
    for _, row in ipairs(labels) do
        MySQL.insert.await('INSERT IGNORE INTO `licenses` (`type`, `label`) VALUES (?, ?)', row)
    end
end)

local function schoolPos(i)
    local c = Config.Schools[i].coords
    return vec3(c.x, c.y, c.z)
end

local function near(src, i, range)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - schoolPos(i)) <= range
end

local function owner(src)
    local xPlayer = ESX and ESX.GetPlayerFromId(src)
    if xPlayer then return xPlayer.identifier end
    return GetPlayerIdentifierByType(src, 'license')
end

local function hasLicense(id, kind)
    if not id then return false end
    return MySQL.scalar.await('SELECT 1 FROM `user_licenses` WHERE `owner` = ? AND `type` = ? LIMIT 1', { id, kind }) ~= nil
end

local function grant(src, kind)
    local id = owner(src)
    if not id or hasLicense(id, kind) then return end
    MySQL.insert.await('INSERT INTO `user_licenses` (`type`, `owner`) VALUES (?, ?)', { kind, id })
end

local function getMoney(src)
    if not ESX then
        return exports.ox_inventory:GetItemCount(src, Config.MoneyItem) or 0, 0
    end
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return 0, 0 end
    local bank = xPlayer.getAccount('bank')
    return xPlayer.getMoney() or 0, bank and bank.money or 0
end

local function canPay(src, amount)
    local cash, bank = getMoney(src)
    if Config.Payment ~= 'bank' and cash >= amount then return true end
    return Config.Payment ~= 'cash' and ESX ~= nil and bank >= amount
end

local function pay(src, amount)
    local cash, bank = getMoney(src)

    if Config.Payment ~= 'bank' and cash >= amount then
        if ESX then
            ESX.GetPlayerFromId(src).removeMoney(amount, 'Driving school')
        elseif not exports.ox_inventory:RemoveItem(src, Config.MoneyItem, amount) then
            return
        end
        return 'cash'
    end

    if Config.Payment ~= 'cash' and ESX and bank >= amount then
        ESX.GetPlayerFromId(src).removeAccountMoney('bank', amount, 'Driving school')
        return 'bank'
    end
end

local function log(src, title, fields)
    local hook = SvConfig and SvConfig.Webhook
    if not hook or hook == '' then return end

    local name = GetPlayerName(src) or '?'
    local xPlayer = ESX and ESX.GetPlayerFromId(src)

    local list = {
        { name = 'Player', value = ('%s (%s)'):format(name, src), inline = true },
        { name = 'Character', value = xPlayer and xPlayer.getName() or name, inline = true }
    }
    for _, f in ipairs(fields) do list[#list + 1] = f end
    list[#list + 1] = { name = 'License', value = GetPlayerIdentifierByType(src, 'license') or '-' }

    local discord = GetPlayerIdentifierByType(src, 'discord')
    if discord then
        list[#list + 1] = { name = 'Discord', value = '<@' .. discord:gsub('discord:', '') .. '>' }
    end

    PerformHttpRequest(hook, function() end, 'POST', json.encode({
        username = 'tbk_drivingschool',
        embeds = {{ title = title, color = 0x8C2A45, fields = list, timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ') }}
    }), { ['Content-Type'] = 'application/json' })
end

local function check(src, i)
    if type(i) ~= 'number' or not Config.Schools[i] then return 'failed' end
    if not near(src, i, Config.TargetDistance + 4.0) then return 'too_far' end
    if sessions[src] then return 'busy' end

    local last = cooldowns[src]
    if last and os.time() - last < Config.Drive.cooldown then
        return 'cooldown', Config.Drive.cooldown - (os.time() - last)
    end
end

local function shuffle(list)
    for i = #list, 2, -1 do
        local j = math.random(i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

local function removeVehicle(s)
    if s and s.veh and DoesEntityExist(s.veh) then DeleteEntity(s.veh) end
end

local function fail(src, reason, notify)
    local s = sessions[src]
    if not s then return end
    sessions[src] = nil
    removeVehicle(s)
    cooldowns[src] = os.time()
    if notify then TriggerClientEvent('tbk_drivingschool:finish', src, reason) end
end

lib.callback.register('tbk_drivingschool:info', function(src, i)
    if type(i) ~= 'number' or not Config.Schools[i] then return { error = 'failed' } end
    if not near(src, i, Config.TargetDistance + 4.0) then return { error = 'too_far' } end

    local id = owner(src)
    local owned = { [Config.Theory.license] = hasLicense(id, Config.Theory.license) }
    for _, license in ipairs(Config.Licenses) do
        owned[license.id] = hasLicense(id, license.id)
    end

    return { owned = owned }
end)

lib.callback.register('tbk_drivingschool:theory', function(src, i)
    local err, arg = check(src, i)
    if err then return { error = err, arg = arg } end

    local id = owner(src)
    if hasLicense(id, Config.Theory.license) then return { error = 'failed' } end
    if not canPay(src, Config.Theory.price) then return { error = 'no_money', arg = Money(Config.Theory.price) } end

    local pool = Questions[Lang] or Questions.en
    local order = {}
    for n = 1, #pool do order[n] = n end
    shuffle(order)

    local list, correct = {}, {}
    for n = 1, math.min(Config.Theory.questions, #pool) do
        local q = pool[order[n]]
        local answers = {}
        for k = 1, #q.a do answers[k] = k end
        shuffle(answers)

        local texts = {}
        for pos, k in ipairs(answers) do
            texts[pos] = q.a[k]
            if k == 1 then correct[n] = pos end
        end
        list[n] = { q = q.q, a = texts }
    end

    if not pay(src, Config.Theory.price) then return { error = 'no_money', arg = Money(Config.Theory.price) } end

    sessions[src] = { kind = 'theory', school = i, correct = correct, started = os.time() }
    return { questions = list }
end)

lib.callback.register('tbk_drivingschool:answer', function(src, answers)
    local s = sessions[src]
    if not s or s.kind ~= 'theory' or type(answers) ~= 'table' then return { error = 'failed' } end
    sessions[src] = nil

    local score = 0
    for n, pos in ipairs(s.correct) do
        if answers[n] == pos then score = score + 1 end
    end

    local total = #s.correct
    local need = math.min(Config.Theory.pass, total)

    if score >= need then
        grant(src, Config.Theory.license)
        log(src, 'Theory passed', {
            { name = 'Score', value = ('%s / %s'):format(score, total), inline = true },
            { name = 'School', value = Config.Schools[s.school].label, inline = true }
        })
        return { passed = true, score = score, total = total }
    end

    cooldowns[src] = os.time()
    return { passed = false, score = score, total = total, need = need }
end)

lib.callback.register('tbk_drivingschool:drive', function(src, i, licenseId)
    local err, arg = check(src, i)
    if err then return { error = err, arg = arg } end

    local license = Config.LicenseById[licenseId]
    local route = license and Config.Routes[license.route]
    if not license or not route or #route == 0 then return { error = 'failed' } end

    local id = owner(src)
    if not hasLicense(id, Config.Theory.license) then return { error = 'need_theory' } end
    if hasLicense(id, license.id) then return { error = 'owned' } end
    if not canPay(src, license.price) then return { error = 'no_money', arg = Money(license.price) } end

    local sp = Config.Schools[i].spawn
    local spot = vec3(sp.x, sp.y, sp.z)
    for _, v in ipairs(GetAllVehicles()) do
        if #(GetEntityCoords(v) - spot) < 3.0 then return { error = 'spawn_blocked' } end
    end

    local veh = CreateVehicleServerSetter(GetHashKey(license.model), license.type, sp.x, sp.y, sp.z, sp.w)
    local timeout = GetGameTimer() + 3000
    while (not veh or veh == 0 or not DoesEntityExist(veh)) and GetGameTimer() < timeout do Wait(50) end
    if not veh or veh == 0 or not DoesEntityExist(veh) then return { error = 'failed' } end

    if not pay(src, license.price) then
        DeleteEntity(veh)
        return { error = 'no_money', arg = Money(license.price) }
    end

    SetVehicleNumberPlateText(veh, Config.Drive.plate)
    Entity(veh).state:set('fuel', 100.0, true)

    sessions[src] = {
        kind = 'drive', school = i, license = license, route = route, veh = veh,
        index = 1, errors = 0, zone = route[1].zone or 'town',
        started = os.time(), last = os.time(), pos = spot, marks = {}
    }

    return { netId = NetworkGetNetworkIdFromEntity(veh), zone = sessions[src].zone }
end)

local function addError(src, s)
    s.errors = s.errors + 1
    if s.errors >= Config.Drive.maxErrors then
        fail(src, 'fail_errors')
        return true
    end
end

lib.callback.register('tbk_drivingschool:point', function(src, index, stopped)
    local s = sessions[src]
    if not s or s.kind ~= 'drive' then return { error = 'failed' } end
    if index ~= s.index then return { index = s.index, errors = s.errors, zone = s.zone } end
    if not DoesEntityExist(s.veh) then
        fail(src, 'fail_vehicle')
        return { failed = 'fail_vehicle' }
    end

    local ped = GetPlayerPed(src)
    if GetVehiclePedIsIn(ped, false) ~= s.veh then return { index = s.index, errors = s.errors, zone = s.zone } end

    local point = s.route[index]
    local pos = GetEntityCoords(s.veh)
    if #(pos - point.coords) > Config.Drive.radius + (s.route.snap and 60.0 or 8.0) then return { index = s.index, errors = s.errors, zone = s.zone } end

    local now = os.time()
    local elapsed = math.max(now - s.last, 1)
    if #(point.coords - s.pos) / elapsed > 95.0 then return { error = 'failed' } end

    local limit = Config.Speed[s.zone] + (s.license.limit or 0)
    local speed = #GetEntityVelocity(s.veh) * 3.6
    local mistakes = {}

    if speed > limit + Config.Drive.tolerance + 15 then mistakes[#mistakes + 1] = 'speed' end
    if point.stop and stopped ~= true then mistakes[#mistakes + 1] = 'stop' end

    for _ = 1, #mistakes do
        if addError(src, s) then return { failed = 'fail_errors', mistakes = mistakes } end
    end

    if point.zone then s.zone = point.zone end
    s.index = index + 1
    s.last = now
    s.pos = point.coords

    if s.index > #s.route then
        sessions[src] = nil
        removeVehicle(s)
        grant(src, s.license.id)
        log(src, 'Driving test passed', {
            { name = 'Licence', value = s.license.id, inline = true },
            { name = 'Errors', value = tostring(s.errors), inline = true },
            { name = 'Time', value = ('%s s'):format(now - s.started), inline = true }
        })
        return { passed = Txt('lic_' .. s.license.id), mistakes = mistakes }
    end

    return { index = s.index, errors = s.errors, zone = s.zone, mistakes = mistakes }
end)

lib.callback.register('tbk_drivingschool:mistake', function(src, kind)
    local s = sessions[src]
    if not s or s.kind ~= 'drive' or not mistakeKinds[kind] then return { error = 'failed' } end

    local now = GetGameTimer()
    local last = s.marks[kind]
    if last and now - last < 3000 then return { errors = s.errors } end
    s.marks[kind] = now

    if addError(src, s) then return { failed = 'fail_errors', errors = Config.Drive.maxErrors } end
    return { errors = s.errors }
end)

lib.callback.register('tbk_drivingschool:abort', function(src, reason)
    local s = sessions[src]
    if not s then return true end
    fail(src, reason)
    return true
end)

CreateThread(function()
    while true do
        Wait(2000)
        local now = os.time()
        for src, s in pairs(sessions) do
            if s.kind == 'drive' then
                local ped = GetPlayerPed(src)
                if not DoesEntityExist(s.veh) then
                    fail(src, 'fail_vehicle', true)
                elseif now - s.started > Config.Drive.timeLimit then
                    fail(src, 'fail_time', true)
                elseif ped == 0 or #(GetEntityCoords(ped) - GetEntityCoords(s.veh)) > 150.0 then
                    fail(src, 'fail_left', true)
                end
            elseif now - s.started > 600 then
                sessions[src] = nil
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    removeVehicle(sessions[src])
    sessions[src] = nil
    cooldowns[src] = nil
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, s in pairs(sessions) do removeVehicle(s) end
end)
