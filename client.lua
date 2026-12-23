local schools = Config.Schools
local peds, blips = {}, {}
local busy = false
local drive
local openMenu, finish

local function notify(text, kind)
    lib.notify({ id = 'tbk_drivingschool', title = Txt('title'), description = text, type = kind or 'inform' })
end

local function say(text, kind)
    lib.notify({ title = Txt('instructor'), description = text, type = kind or 'inform', icon = 'user-tie' })
end

local function schoolPos(i)
    local c = schools[i].coords
    return vec3(c.x, c.y, c.z)
end

local function showError(res)
    if not res then return notify(Txt('failed'), 'error') end
    if res.error == 'cooldown' then return notify(Txt('cooldown', res.arg or 0), 'error') end
    if res.error == 'no_money' then return notify(Txt('no_money', res.arg or 0), 'error') end
    notify(Txt(res.error or 'failed'), 'error')
end

local function spawnPed(i)
    if peds[i] then return end

    local c = schools[i].coords
    local model = schools[i].ped or Config.Ped
    if not IsModelInCdimage(model) then model = Config.Ped end
    model = lib.requestModel(model)

    local ped = CreatePed(4, model, c.x, c.y, c.z - 1.0, c.w, false, true)
    SetModelAsNoLongerNeeded(model)
    SetEntityInvincible(ped, true)
    FreezeEntityPosition(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedCanRagdoll(ped, false)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)

    exports.ox_target:addLocalEntity(ped, {{
        name = 'tbk_drivingschool',
        label = Txt('target'),
        icon = 'fa-solid fa-id-card',
        distance = Config.TargetDistance,
        canInteract = function() return not busy end,
        onSelect = function() openMenu(i) end
    }})

    peds[i] = ped
end

local function removePed(i)
    local ped = peds[i]
    if not ped then return end
    exports.ox_target:removeLocalEntity(ped, 'tbk_drivingschool')
    if DoesEntityExist(ped) then DeleteEntity(ped) end
    peds[i] = nil
end

CreateThread(function()
    if Config.Blip.enabled then
        for i, school in ipairs(schools) do
            local c = school.coords
            local blip = AddBlipForCoord(c.x, c.y, c.z)
            SetBlipSprite(blip, Config.Blip.sprite)
            SetBlipColour(blip, Config.Blip.colour)
            SetBlipScale(blip, Config.Blip.scale)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(Txt('title'))
            EndTextCommandSetBlipName(blip)
            blips[i] = blip
        end
    end

    while true do
        local pos = GetEntityCoords(cache.ped)
        for i in ipairs(schools) do
            if #(pos - schoolPos(i)) <= Config.SpawnRadius then
                spawnPed(i)
            else
                removePed(i)
            end
        end
        Wait(1000)
    end
end)

local function submit(answers)
    local res = lib.callback.await('tbk_drivingschool:answer', false, answers)
    busy = false
    if not res or res.error then return showError(res) end
    if res.passed then
        notify(Txt('theory_pass', res.score, res.total), 'success')
    else
        notify(Txt('theory_fail', res.score, res.total, res.need), 'error')
    end
end

local function ask(questions, answers, n)
    local q = questions[n]
    local options = {{ title = q.q, icon = 'circle-question', readOnly = true }}

    for pos, text in ipairs(q.a) do
        options[#options + 1] = {
            title = text,
            icon = ('%s'):format(({ 'a', 'b', 'c', 'd' })[pos] or 'circle'),
            onSelect = function()
                answers[n] = pos
                if n < #questions then
                    ask(questions, answers, n + 1)
                else
                    submit(answers)
                end
            end
        }
    end

    lib.registerContext({ id = 'tbk_drivingschool_q', title = Txt('question', n, #questions), canClose = false, options = options })
    lib.showContext('tbk_drivingschool_q')
end

local function startTheory(i)
    if busy then return end
    busy = true
    local res = lib.callback.await('tbk_drivingschool:theory', false, i)
    if not res or res.error or not res.questions or #res.questions == 0 then
        busy = false
        return showError(res)
    end
    ask(res.questions, {}, 1)
end

local function removeMarker()
    if not drive then return end
    if drive.checkpoint then DeleteCheckpoint(drive.checkpoint) end
    if drive.blip and DoesBlipExist(drive.blip) then RemoveBlip(drive.blip) end
    drive.checkpoint, drive.blip = nil, nil
end

local function placeMarker()
    removeMarker()
    local route = drive.route
    local point = route[drive.index]
    if not point then return end

    local c = point.coords
    local nextPoint = route[drive.index + 1]
    local n = nextPoint and nextPoint.coords or c
    local last = drive.index == #route
    local r, g, b = 255, 196, 40
    if point.stop then r, g, b = 230, 60, 60 end

    local found, gz = GetGroundZFor_3dCoord(c.x, c.y, c.z + 3.0, false)
    local z = (found and gz or c.z) - 0.1
    local size = Config.Drive.marker or 3.0
    drive.checkpoint = CreateCheckpoint(last and 4 or 1, c.x, c.y, z, n.x, n.y, n.z, size, r, g, b, 110, 0)
    SetCheckpointCylinderHeight(drive.checkpoint, 1.2, 1.2, size)
    SetCheckpointIconRgba(drive.checkpoint, r, g, b, 160)

    drive.blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(drive.blip, 1)
    SetBlipScale(drive.blip, 0.9)
    SetBlipColour(drive.blip, point.stop and 1 or 5)
    SetBlipRoute(drive.blip, true)
    SetBlipRouteColour(drive.blip, point.stop and 1 or 5)

    drive.leg = #(GetEntityCoords(drive.veh) - c)
    drive.inside = false
    drive.stopAt = nil

    if point.stop then say(Txt('next_stop')) end
end

local function snapPoint(c)
    local x0, y0, x1, y1 = c.x - 80.0, c.y - 80.0, c.x + 80.0, c.y + 80.0
    local timeout = GetGameTimer() + 500
    while not AreNodesLoadedForArea(x0, y0, x1, y1) and GetGameTimer() < timeout do
        RequestPathNodesInAreaThisFrame(x0, y0, x1, y1)
        Wait(0)
    end
    local ok, node = GetClosestVehicleNode(c.x, c.y, c.z, 0, 3.0, 0)
    if ok and node and #(vec2(node.x, node.y) - vec2(c.x, c.y)) < 60.0 then
        return vec3(node.x, node.y, node.z)
    end
    return c
end

local function buildRoute(name)
    local src = Config.Routes[name]
    local route = {}
    for n, point in ipairs(src) do
        route[n] = { coords = src.snap and snapPoint(point.coords) or point.coords, zone = point.zone, stop = point.stop }
    end
    return route
end

local function limit()
    return Config.Speed[drive.zone] + (drive.license.limit or 0)
end

local function hud()
    local text = Txt('hud', drive.index, #drive.route, drive.errors, Config.Drive.maxErrors, limit())
    if text ~= drive.hud then
        drive.hud = text
        lib.showTextUI(text, { position = 'right-center', icon = drive.license.icon })
    end
end

local function removeInstructor()
    if drive and drive.instructor and DoesEntityExist(drive.instructor) then DeleteEntity(drive.instructor) end
end

local function sendBack(i)
    local school = schools[i]
    if not school then return end
    local ped = cache.ped
    if IsEntityDead(ped) then return end

    local c = school.coords
    local h = math.rad(c.w)
    local x, y = c.x - math.sin(h) * 1.6, c.y + math.cos(h) * 1.6

    DoScreenFadeOut(400)
    Wait(450)
    ClearPedTasksImmediately(ped)
    SetEntityCoords(ped, x, y, c.z - 1.0, false, false, false, false)
    SetEntityHeading(ped, (c.w + 180.0) % 360.0)
    Wait(300)
    DoScreenFadeIn(400)
end

function finish(reason, passed)
    if not drive then return end
    local school = drive.school
    removeMarker()
    removeInstructor()
    lib.hideTextUI()
    drive = nil
    busy = false
    if passed then
        notify(Txt('passed', passed), 'success')
    else
        if reason ~= 'fail_dead' then sendBack(school) end
        notify(Txt(reason or 'failed'), 'error')
    end
end

local function mistake(kind, text)
    if not drive or drive.pending then return end
    drive.pending = true
    local res = lib.callback.await('tbk_drivingschool:mistake', false, kind)
    if not drive then return end
    drive.pending = false
    if not res or res.error then return end
    if res.failed then return finish(res.failed) end
    drive.errors = res.errors
    say(('%s  ·  %s'):format(text, Txt('errors', drive.errors, Config.Drive.maxErrors)), 'error')
end

local function abort(reason)
    if not drive then return end
    lib.callback.await('tbk_drivingschool:abort', false, reason)
    finish(reason)
end

local function report(stopped)
    if drive.pending then return end
    drive.pending = true
    local zone = drive.zone
    local res = lib.callback.await('tbk_drivingschool:point', false, drive.index, stopped)
    if not drive then return end
    drive.pending = false

    if not res or res.error then
        drive.retry = GetGameTimer() + 1000
        return
    end

    for _, kind in ipairs(res.mistakes or {}) do
        if kind == 'stop' then say(Txt('err_stop'), 'error') end
        if kind == 'speed' then say(Txt('err_speed', limit()), 'error') end
    end

    if res.passed then return finish(nil, res.passed) end
    if res.failed then return finish(res.failed) end

    if stopped then say(Txt('stopped'), 'success') end

    local moved = res.index ~= drive.index
    drive.index = res.index
    drive.errors = res.errors or drive.errors
    drive.zone = res.zone or drive.zone

    if drive.zone ~= zone then say(Txt('zone_' .. drive.zone, limit())) end
    if moved then placeMarker() end
end

local function warn(key, active, text, errText)
    local now = GetGameTimer()
    if not active then
        drive.warns[key] = nil
        return
    end
    local w = drive.warns[key]
    if not w then
        drive.warns[key] = now
        say(text)
    elseif now - w > Config.Drive.warnTime * 1000 then
        drive.warns[key] = now
        mistake(key, errText)
    end
end

local function belted(ped)
    return not GetPedConfigFlag(ped, 32, true)
end

local function isNight()
    local h = GetClockHours()
    return h >= Config.Drive.lightsFrom or h < Config.Drive.lightsTo
end

local function hitPedestrian(veh, pos)
    for _, p in ipairs(GetGamePool('CPed')) do
        if p ~= cache.ped and not IsPedAPlayer(p) and #(GetEntityCoords(p) - pos) < 12.0 and HasEntityBeenDamagedByEntity(p, veh, true) then
            ClearEntityLastDamageEntity(p)
            if not IsPedInAnyVehicle(p, false) then return true end
        end
    end
    return false
end

local function run()
    local d = drive
    local lastSpeed, lastPedCheck = 0, 0

    while drive == d do
        local now = GetGameTimer()
        local ped = cache.ped
        local veh = d.veh

        if IsEntityDead(ped) then return abort('fail_dead') end

        if not DoesEntityExist(veh) then
            Wait(500)
        elseif GetVehiclePedIsIn(ped, false) ~= veh then
            if not d.leftAt then
                d.leftAt = now
                say(Txt('back_in'), 'warning')
            elseif now - d.leftAt > Config.Drive.leaveTime * 1000 then
                return abort('fail_left')
            end
            Wait(250)
        else
            d.leftAt = nil
            hud()

            local pos = GetEntityCoords(veh)
            local speed = GetEntitySpeed(veh) * 3.6

            if speed > limit() + Config.Drive.tolerance and now - lastSpeed > Config.Drive.speedingDelay * 1000 then
                lastSpeed = now
                mistake('speed', Txt('err_speed', limit()))
            end

            local body = GetVehicleBodyHealth(veh)
            if d.body - body >= Config.Drive.damage then mistake('crash', Txt('err_crash')) end
            d.body = body

            if now - lastPedCheck > 300 then
                lastPedCheck = now
                if hitPedestrian(veh, pos) then mistake('ped', Txt('err_ped')) end
            end

            local moving = speed > 15.0
            if d.license.belt then warn('belt', moving and not belted(ped), Txt('warn_belt'), Txt('err_belt')) end
            if d.license.helmet then warn('helmet', moving and GetPedPropIndex(ped, 0) == -1, Txt('warn_helmet'), Txt('err_helmet')) end

            local _, lights, high = GetVehicleLightsState(veh)
            warn('lights', moving and isNight() and lights == 0 and high == 0, Txt('warn_lights'), Txt('err_lights'))

            local point = d.route[d.index]
            if point and not d.pending and (not d.retry or now > d.retry) then
                local dist = #(pos - point.coords)

                if dist > d.leg + Config.Drive.offRoute then return abort('fail_route') end

                if point.stop then
                    if dist < Config.Drive.radius then
                        d.inside = true
                        if speed < 1.0 then
                            d.stopAt = d.stopAt or now
                            if now - d.stopAt > 1000 then report(true) end
                        else
                            d.stopAt = nil
                        end
                    elseif d.inside and dist > Config.Drive.radius + 2.0 then
                        report(false)
                    end
                elseif dist < Config.Drive.radius then
                    report()
                end
            end

            Wait(100)
        end
    end
end

local function startDrive(i, licenseId)
    if busy then return end
    busy = true

    local res = lib.callback.await('tbk_drivingschool:drive', false, i, licenseId)
    if not res or res.error then
        busy = false
        return showError(res)
    end

    DoScreenFadeOut(400)
    Wait(450)

    local timeout = GetGameTimer() + 5000
    while not NetworkDoesEntityExistWithNetworkId(res.netId) and GetGameTimer() < timeout do Wait(50) end
    local veh = NetworkDoesEntityExistWithNetworkId(res.netId) and NetToVeh(res.netId) or 0

    if veh == 0 or not DoesEntityExist(veh) then
        lib.callback.await('tbk_drivingschool:abort', false, 'failed')
        DoScreenFadeIn(400)
        busy = false
        return notify(Txt('failed'), 'error')
    end

    local license = Config.LicenseById[licenseId]
    TaskWarpPedIntoVehicle(cache.ped, veh, -1)
    SetVehicleEngineOn(veh, true, true, false)
    SetVehRadioStation(veh, 'OFF')

    drive = {
        school = i, veh = veh, license = license, route = buildRoute(license.route),
        index = 1, errors = 0, zone = res.zone or 'town',
        body = GetVehicleBodyHealth(veh), warns = {}
    }

    if Config.Drive.instructor and license.type ~= 'bike' and IsModelInCdimage(Config.Drive.instructor) then
        local model = lib.requestModel(Config.Drive.instructor)
        local c = GetEntityCoords(veh)
        local ped = CreatePed(4, model, c.x, c.y, c.z + 2.0, 0.0, false, true)
        SetModelAsNoLongerNeeded(model)
        SetEntityInvincible(ped, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetPedIntoVehicle(ped, veh, 0)
        drive.instructor = ped
    end

    Wait(300)
    DoScreenFadeIn(400)

    say(Txt('drive_start'))
    say(Txt('zone_' .. drive.zone, limit()))
    placeMarker()
    CreateThread(run)
end

function openMenu(i)
    if busy then return end

    local res = lib.callback.await('tbk_drivingschool:info', false, i)
    if not res or res.error then return showError(res) end

    local owned = res.owned or {}
    local theory = owned[Config.Theory.license]
    local options = {{
        title = Txt('theory'),
        description = theory and Txt('owned') or ('%s  ·  %s'):format(Txt('theory_desc', Config.Theory.questions, Config.Theory.pass), Txt('price', Money(Config.Theory.price))),
        icon = theory and 'circle-check' or 'book',
        disabled = theory,
        onSelect = function() startTheory(i) end
    }}

    for _, license in ipairs(Config.Licenses) do
        local has = owned[license.id]
        local desc
        if has then
            desc = Txt('owned')
        elseif not theory then
            desc = Txt('need_theory')
        else
            desc = ('%s  ·  %s'):format(Txt('lic_desc'), Txt('price', Money(license.price)))
        end

        options[#options + 1] = {
            title = Txt('lic_' .. license.id),
            description = desc,
            icon = has and 'circle-check' or license.icon,
            disabled = has or not theory,
            onSelect = function() startDrive(i, license.id) end
        }
    end

    lib.registerContext({ id = 'tbk_drivingschool', title = Txt('title'), options = options })
    lib.showContext('tbk_drivingschool')
end

RegisterNetEvent('tbk_drivingschool:finish', function(reason)
    finish(reason)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for i in pairs(peds) do removePed(i) end
    for _, blip in pairs(blips) do RemoveBlip(blip) end
    if drive then
        removeMarker()
        removeInstructor()
        lib.hideTextUI()
    end
end)
