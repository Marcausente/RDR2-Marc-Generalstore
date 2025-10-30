local RSGCore = exports['rsg-core']:GetCoreObject()

local blips = {}
local targetZones = {}
local openState = {}

local function isCorrectJob(storeIndex)
    local data = RSGCore.Functions.GetPlayerData()
    if not data or not data.job then return false end
    
    local store = Config.GeneralStores[storeIndex]
    if not store or not store.jobName then return false end
    
    return data.job.name == store.jobName
end

local function isOnDuty(storeIndex)
    local data = RSGCore.Functions.GetPlayerData()
    if not data or not data.job then return false end
    
    local store = Config.GeneralStores[storeIndex]
    if not store or not store.jobName then return false end
    
    return data.job.name == store.jobName and data.job.onduty == true
end

local function applyBlipColor(blip, isOpen)
    if not blip then return end
    local color = nil
    local modifier = nil
    if Config.Blip then
        color = (isOpen and Config.Blip.openColor) or Config.Blip.closedColor or Config.Blip.color
        modifier = isOpen and Config.Blip.openModifier or Config.Blip.closedModifier
    end
    if color and type(SetBlipColour) == 'function' then
        pcall(SetBlipColour, blip, color)
    end
    if modifier and type(BlipAddModifier) == 'function' then
        pcall(BlipAddModifier, blip, joaat(modifier))
    end
end

local function createGeneralStoreBlip(coords, label, isOpen)
    local x, y, z = coords.x, coords.y, coords.z
    local blip

    if type(BlipAddForCoords) == 'function' then
        blip = BlipAddForCoords(joaat('BLIP_STYLE_CREATOR_DEFAULT'), x, y, z)
        local sprite = (Config.Blip and Config.Blip.sprite) or 'blip_shop_store'
        if sprite and type(SetBlipSprite) == 'function' then
            pcall(SetBlipSprite, blip, joaat(sprite))
        end
        applyBlipColor(blip, isOpen)
        if Config.Blip and Config.Blip.scale then
            pcall(SetBlipScale, blip, Config.Blip.scale)
        end
        if label then
            pcall(SetBlipName, blip, label)
        end
    else
        -- Fallback para entornos sin natives modernos
        blip = Citizen.InvokeNative(0x554D9D53F696D002, 1664425300, x, y, z)
        Citizen.InvokeNative(0x74F74D3207ED525C, blip, joaat('blip_shop_store'))
        Citizen.InvokeNative(0x662D364ABF16DE2F, blip, 1.0)
    end

    return blip
end

CreateThread(function()
    Wait(500)
    RSGCore.Functions.TriggerCallback('marc_generalstores:getStates', function(states)
        for i, _ in pairs(Config.GeneralStores or {}) do
            openState[i] = states and states[i] or false
        end
        for i, t in pairs(Config.GeneralStores or {}) do
            if t.enabled and t.blip then
                local label = t.name or (Config.Blip and Config.Blip.label) or 'Tienda General'
                blips[i] = createGeneralStoreBlip(t.blip, label, openState[i])
            end
        end
    end)
end)

RegisterCommand('coords', function()
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    local h = GetEntityHeading(ped)
    local s = string.format('vector3(%.2f, %.2f, %.2f), heading = %.2f', c.x, c.y, c.z, h)
    print('[coords] ' .. s)
    if lib and lib.notify then
        lib.notify({ title = 'Coordenadas', description = s, type = 'inform', duration = 6000 })
    end
    if lib and lib.setClipboard then
        lib.setClipboard(s)
    end
end, false)

local function addTargetZone(index, t)
    local label = (Config.Texts and Config.Texts.prompt) or 'Entrar/Salir de servicio'
    local id = exports.ox_target:addSphereZone({
        coords = vec3(t.servicePoint.x, t.servicePoint.y, t.servicePoint.z),
        radius = t.radius or 2.0,
        debug = false,
        options = {
            {
                name = ('marc_generalstores:toggle:%s'):format(index),
                icon = 'fa-solid fa-briefcase',
                label = label,
                distance = (t.radius or 2.0) + 0.5,
                onSelect = function()
                    TriggerServerEvent('marc_generalstores:server:toggleDuty', index)
                end,
                canInteract = function()
                    return isCorrectJob(index)
                end,
            },
        },
    })
    targetZones[#targetZones + 1] = id
end

-- Función para abrir almacenes (definida ANTES de cualquier CreateThread)
local function openStorage(stashName, storageName, storeIndex)
    -- Verificar que el jugador tiene el trabajo correcto
    if not isCorrectJob(storeIndex) then
        if lib and lib.notify then
            lib.notify({
                title = 'Acceso Denegado',
                description = 'Solo los empleados de esta tienda pueden acceder a este almacén',
                type = 'error',
                duration = 3000,
            })
        end
        return false
    end
    
    -- Enviar evento al servidor para abrir el almacén
    TriggerServerEvent('marc_generalstores:server:openStorage', stashName, storeIndex)
    
    return true
end

CreateThread(function()
    Wait(500)
    for i, t in pairs(Config.GeneralStores or {}) do
        if t.enabled and t.servicePoint then
            addTargetZone(i, t)
        end
    end
    
    -- Crear zonas de almacenes
    if Config.Storage then
        for storageIndex, storage in pairs(Config.Storage) do
            -- Buscar el índice de la tienda correspondiente
            local storeIndex = nil
            for i, store in pairs(Config.GeneralStores) do
                if store.jobName == storage.jobName then
                    storeIndex = i
                    break
                end
            end
            
            local id = exports.ox_target:addSphereZone({
                coords = vec3(storage.coords.x, storage.coords.y, storage.coords.z),
                radius = storage.radius or 1.5,
                debug = false,
                options = {
                    {
                        name = ('marc_generalstores:storage:%s'):format(storage.stashName),
                        icon = 'fa-solid fa-boxes-stacked',
                        label = 'Acceder a ' .. storage.name,
                        distance = (storage.radius or 1.5) + 0.5,
                        onSelect = function()
                            openStorage(storage.stashName, storage.name, storeIndex)
                        end,
                        canInteract = function()
                            return storeIndex and isCorrectJob(storeIndex)
                        end,
                    },
                },
            })
            targetZones[#targetZones + 1] = id
        end
    end
    
    -- Las zonas de crafteo se manejan desde marc_crafting
    -- No necesitamos crear zonas adicionales aquí
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, id in ipairs(targetZones) do
        pcall(function()
            exports.ox_target:removeZone(id)
        end)
    end
    targetZones = {}
end)

local function nearestIndex()
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    local bestIndex, bestDist
    for i, t in pairs(Config.GeneralStores or {}) do
        if t.enabled and t.servicePoint then
            local d = #(c - t.servicePoint)
            if not bestDist or d < bestDist then
                bestDist = d
                bestIndex = i
            end
        end
    end
    return bestIndex or 1
end

local function openMenu()
    local idx = nearestIndex()
    local store = Config.GeneralStores[idx]
    
    -- Verificación silenciosa del job (sin notificaciones de error)
    if not isCorrectJob(idx) then
        return false
    end
    if not isOnDuty(idx) then
        if lib and lib.notify then
            lib.notify({ title = (Config.Texts and Config.Texts.needDuty) or 'Debes estar de servicio', type = 'error', duration = 2500 })
        end
        return false
    end

    local title = (store and store.name) and ( store.name) or 'Tienda General'
    local contextData = {
        id = 'marc_generalstores_menu',
        title = title,
        options = {
            {
                title = (Config.Texts and Config.Texts.openOption) or 'Anunciar apertura',
                icon = 'fa-solid fa-door-open',
                onSelect = function()
                    TriggerServerEvent('marc_generalstores:server:announceStatus', true, idx)
                end,
            },
            {
                title = (Config.Texts and Config.Texts.closeOption) or 'Anunciar cierre',
                icon = 'fa-solid fa-door-closed',
                onSelect = function()
                    TriggerServerEvent('marc_generalstores:server:announceStatus', false, idx)
                end,
            },
        },
    }

    if lib and lib.registerContext then
        lib.registerContext(contextData)
        lib.showContext('marc_generalstores_menu')
    elseif exports and exports['ox_lib'] and exports['ox_lib'].registerContext then
        exports['ox_lib']:registerContext(contextData)
        exports['ox_lib']:showContext('marc_generalstores_menu')
    else
        print('[marc_generalstores] ox_lib no disponible para mostrar el menu')
    end
    return true
end

-- Las funciones de crafteo se manejan desde marc_crafting
-- No necesitamos funciones adicionales aquí

-- Comando para abrir el menú de tienda general (llamado desde el sistema unificado de F5 en marc_armory)
RegisterCommand('generalstore_menu', function()
    openMenu()
end, false)

RegisterNetEvent('marc_generalstores:client:updateState', function(index, isOpen)
    openState[index] = not not isOpen
    local t = Config.GeneralStores[index]
    if not t or not t.blip then return end

    local label = t.name or (Config.Blip and Config.Blip.label) or 'Tienda General'
    local current = blips[index]
    if current and type(RemoveBlip) == 'function' then
        RemoveBlip(current)
        blips[index] = nil
    end

    blips[index] = createGeneralStoreBlip(t.blip, label, openState[index])
end)

------------------------------------------
-- BOSSMENU - Sistema de gestión de tienda general
------------------------------------------

-- Verificar si es encargado (rango 2) de un job específico
local function isStoreBoss(jobName)
    local data = RSGCore.Functions.GetPlayerData()
    if not data or not data.job then return false end
    
    if not jobName then return false end
    
    return data.job.name == jobName and data.job.grade.level == 2 and data.job.isboss
end

-- Formatear números con comas
local function comma_value(amount)
    local formatted = tostring(amount)
    while true do
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", '%1,%2')
        if (k == 0) then
            break
        end
    end
    return formatted
end

-- Coordenadas de bossmenu para cada tienda
local bossMenuZones = {
    ['vlstore'] = vector3(-323.13, 804.53, 118.14),
    ['rhstore'] = vector3(1329.11, -1293.13, 77.36),
}

-- Crear zonas de interacción para el bossmenu de cada tienda
CreateThread(function()
    Wait(500)
    
    for i, store in pairs(Config.GeneralStores or {}) do
        if store.enabled and store.jobName and bossMenuZones[store.jobName] then
            local bossCoords = bossMenuZones[store.jobName]
            local jobName = store.jobName
            
            exports.ox_target:addSphereZone({
                coords = vec3(bossCoords.x, bossCoords.y, bossCoords.z),
                radius = 2.0,
                debug = false,
                options = {
                    {
                        name = 'marc_generalstores:bossmenu:' .. jobName,
                        icon = 'fa-solid fa-briefcase',
                        label = 'Abrir Menú de Encargado',
                        distance = 2.5,
                        onSelect = function()
                            if isStoreBoss(jobName) then
                                TriggerEvent('marc_generalstores:client:OpenBossMenu', jobName)
                            else
                                if lib and lib.notify then
                                    lib.notify({
                                        title = 'Acceso Denegado',
                                        description = 'Solo los encargados pueden acceder a este menú',
                                        type = 'error',
                                        duration = 3000,
                                    })
                                end
                            end
                        end,
                        canInteract = function()
                            return isStoreBoss(jobName)
                        end,
                    },
                },
            })
        end
    end
end)

-- Menú principal del bossmenu
RegisterNetEvent('marc_generalstores:client:OpenBossMenu', function(jobName)
    -- Si no se pasa jobName, intentar obtenerlo del job actual del jugador
    if not jobName then
        local data = RSGCore.Functions.GetPlayerData()
        if data and data.job then
            jobName = data.job.name
        else
            return
        end
    end
    
    if not isStoreBoss(jobName) then
        if lib and lib.notify then
            lib.notify({
                title = 'Acceso Denegado',
                description = 'Solo los encargados pueden acceder a este menú',
                type = 'error',
                duration = 3000,
            })
        end
        return
    end
    
    RSGCore.Functions.TriggerCallback('marc_generalstores:server:GetAccount', function(businessMoney)
        lib.registerContext({
            id = 'generalstore_boss_mainmenu_' .. jobName,
            title = 'Menú de Encargado',
            options = {
                {
                    title = 'Dinero del Negocio',
                    description = 'Dinero disponible: $' .. comma_value(businessMoney),
                    icon = 'fa-solid fa-sack-dollar',
                    disabled = true,
                },
                {
                    title = 'Sacar Dinero',
                    description = 'Retirar dinero de la caja del negocio',
                    icon = 'fa-solid fa-money-bill-transfer',
                    event = 'marc_generalstores:client:WithdrawMoney',
                    args = { money = businessMoney, jobName = jobName },
                    arrow = true,
                },
                {
                    title = 'Lista de Empleados',
                    description = 'Ver y gestionar empleados',
                    icon = 'fa-solid fa-list',
                    event = 'marc_generalstores:client:EmployeeList',
                    args = jobName,
                    arrow = true,
                },
                {
                    title = 'Contratar Empleado',
                    description = 'Contratar un jugador cercano',
                    icon = 'fa-solid fa-user-plus',
                    event = 'marc_generalstores:client:HireMenu',
                    args = jobName,
                    arrow = true,
                },
            }
        })
        lib.showContext('generalstore_boss_mainmenu_' .. jobName)
    end, jobName)
end)

-- Sacar dinero
RegisterNetEvent('marc_generalstores:client:WithdrawMoney', function(data)
    local money = type(data) == 'table' and data.money or data
    local jobName = type(data) == 'table' and data.jobName or nil
    
    if not jobName then
        local playerData = RSGCore.Functions.GetPlayerData()
        if playerData and playerData.job then
            jobName = playerData.job.name
        else
            return
        end
    end
    
    local input = lib.inputDialog('Sacar Dinero - Disponible: $' .. comma_value(money), {
        {
            label = 'Cantidad',
            type = 'number',
            required = true,
            icon = 'fa-solid fa-dollar-sign',
            min = 1,
            max = money
        },
    })
    
    if not input then return end
    
    local amount = tonumber(input[1])
    if amount and amount > 0 and amount <= money then
        TriggerServerEvent('marc_generalstores:server:withdrawMoney', amount, jobName)
    else
        if lib and lib.notify then
            lib.notify({
                title = 'Error',
                description = 'Cantidad inválida',
                type = 'error',
                duration = 3000,
            })
        end
    end
end)

-- Lista de empleados
RegisterNetEvent('marc_generalstores:client:EmployeeList', function(jobName)
    if not jobName then
        local playerData = RSGCore.Functions.GetPlayerData()
        if playerData and playerData.job then
            jobName = playerData.job.name
        else
            return
        end
    end
    
    -- Crear menú inmediatamente con el propio jugador para evitar cierre
    local baseOptions = {}
    local playerData = RSGCore.Functions.GetPlayerData()
    if playerData and playerData.job and playerData.job.name == jobName then
        local gradeName = (playerData.job.grade and playerData.job.grade.name) or 'Sin rango'
        local gradeLevel = (playerData.job.grade and playerData.job.grade.level) or 0
        local selfEntry = {
            empSource = playerData.citizenid,
            grade = { name = gradeName, level = gradeLevel },
            isboss = playerData.job.isboss,
            name = (playerData.job.onduty and '🟢 ' or '❌ ') .. playerData.charinfo.firstname .. ' ' .. playerData.charinfo.lastname
        }
        baseOptions[#baseOptions + 1] = {
            title = selfEntry.name,
            description = selfEntry.grade.name .. ' (Rango: ' .. selfEntry.grade.level .. ')',
            icon = 'fa-solid fa-circle-user',
            onSelect = function()
                TriggerEvent('marc_generalstores:client:ManageEmployee', { player = selfEntry, work = { name = jobName } })
            end,
            arrow = true,
        }
    end
    if #baseOptions == 0 then
        baseOptions[#baseOptions + 1] = { title = 'Cargando empleados...', disabled = true }
    end

    lib.registerContext({
        id = 'generalstore_employeelist_menu_' .. jobName,
        title = 'Lista de Empleados',
        menu = 'generalstore_boss_mainmenu_' .. jobName,
        position = 'top-right',
        options = baseOptions
    })
    lib.showContext('generalstore_employeelist_menu_' .. jobName)

    -- Cargar desde servidor y refrescar menú al llegar los datos
    RSGCore.Functions.TriggerCallback('marc_generalstores:server:GetEmployees', function(result)
        local options = {}
        if type(result) ~= 'table' then result = {} end
        local already = {}
        -- evitar duplicar self
        if playerData then already[playerData.citizenid] = true end
        for _, v in pairs(result) do
            local gradeName = (v.grade and v.grade.name) or 'Sin rango'
            local gradeLevel = (v.grade and v.grade.level) or 0
            already[v.empSource] = true
            options[#options + 1] = {
                title = v.name,
                description = gradeName .. ' (Rango: ' .. gradeLevel .. ')',
                icon = 'fa-solid fa-circle-user',
                onSelect = function()
                    TriggerEvent('marc_generalstores:client:ManageEmployee', { player = v, work = { name = jobName } })
                end,
                arrow = true,
            }
        end

        -- reañadir self si por alguna razón no está
        if playerData and not already[playerData.citizenid] and playerData.job and playerData.job.name == jobName then
            local gradeName = (playerData.job.grade and playerData.job.grade.name) or 'Sin rango'
            local gradeLevel = (playerData.job.grade and playerData.job.grade.level) or 0
            local selfEntry = {
                empSource = playerData.citizenid,
                grade = { name = gradeName, level = gradeLevel },
                isboss = playerData.job.isboss,
                name = (playerData.job.onduty and '🟢 ' or '❌ ') .. playerData.charinfo.firstname .. ' ' .. playerData.charinfo.lastname
            }
            options[#options + 1] = {
                title = selfEntry.name,
                description = selfEntry.grade.name .. ' (Rango: ' .. selfEntry.grade.level .. ')',
                icon = 'fa-solid fa-circle-user',
                onSelect = function()
                    TriggerEvent('marc_generalstores:client:ManageEmployee', { player = selfEntry, work = { name = jobName } })
                end,
                arrow = true,
            }
        end

        if #options == 0 then
            options[#options + 1] = { title = 'Sin empleados', description = 'No hay empleados registrados', disabled = true }
        end

        lib.registerContext({
            id = 'generalstore_employeelist_menu_' .. jobName,
            title = 'Lista de Empleados',
            menu = 'generalstore_boss_mainmenu_' .. jobName,
            position = 'top-right',
            options = options
        })
        lib.showContext('generalstore_employeelist_menu_' .. jobName)
    end, jobName)
end)

-- Gestionar empleado
RegisterNetEvent('marc_generalstores:client:ManageEmployee', function(data)
    local jobName = (data and data.work and data.work.name) or nil
    if not jobName then return end
    
    -- Verificar si el job existe en RSGCore.Shared.Jobs
    local jobGrades = nil
    if RSGCore.Shared.Jobs[jobName] and RSGCore.Shared.Jobs[jobName].grades then
        jobGrades = RSGCore.Shared.Jobs[jobName].grades
    else
        -- Fallback: usar grades por defecto para tiendas generales
        jobGrades = {
            ['0'] = { name = 'Empleado', payment = 5 },
            ['1'] = { name = 'Vendedor', payment = 10 },
            ['2'] = { name = 'Encargado', isboss = true, payment = 20 },
        }
    end
    
    if not jobGrades then return end
    
    local options = {}
    
    -- Crear una tabla temporal para ordenar los grades
    local sortedGrades = {}
    for k, v in pairs(jobGrades) do
        table.insert(sortedGrades, { key = k, value = v, level = tonumber(k) })
    end
    
    -- Ordenar por nivel de rango (mayor a menor)
    table.sort(sortedGrades, function(a, b)
        return a.level > b.level
    end)
    
    -- Crear las opciones en orden
    for _, grade in ipairs(sortedGrades) do
        options[#options + 1] = {
            title = 'Cambiar a ' .. grade.value.name,
            description = 'Rango: ' .. grade.key,
            icon = 'fa-solid fa-file-pen',
            serverEvent = 'marc_generalstores:server:GradeUpdate',
            args = { cid = data.player.empSource, grade = grade.level, gradename = grade.value.name, jobName = jobName }
        }
    end
    
    options[#options + 1] = {
        title = 'Despedir Empleado',
        icon = 'fa-solid fa-user-large-slash',
        serverEvent = 'marc_generalstores:server:FireEmployee',
        args = { cid = data.player.empSource, jobName = jobName },
        iconColor = 'red'
    }
    
    lib.registerContext({
        id = 'generalstore_manageemployee_menu_' .. jobName,
        title = 'Gestionar Empleado',
        menu = 'generalstore_employeelist_menu_' .. jobName,
        onBack = function() end,
        position = 'top-right',
        options = options
    })
    lib.showContext('generalstore_manageemployee_menu_' .. jobName)
end)

-- Menú de contratación
RegisterNetEvent('marc_generalstores:client:HireMenu', function(jobName)
    if not jobName then
        local playerData = RSGCore.Functions.GetPlayerData()
        if playerData and playerData.job then
            jobName = playerData.job.name
        else
            return
        end
    end
    
    RSGCore.Functions.TriggerCallback('marc_generalstores:getplayers', function(players)
        local options = {}
        for _, v in pairs(players) do
            if v and v.sourceplayer ~= GetPlayerServerId(PlayerId()) then
                options[#options + 1] = {
                    title = v.name,
                    description = 'ID: ' .. v.sourceplayer .. ' - CitizenID: ' .. v.citizenid,
                    icon = 'fa-solid fa-user-check',
                    serverEvent = 'marc_generalstores:server:HireEmployee',
                    args = { player = v.sourceplayer, jobName = jobName },
                    arrow = true
                }
            end
        end
        
        if #options == 0 then
            options[#options + 1] = {
                title = 'Sin jugadores cercanos',
                description = 'No hay jugadores cerca para contratar (máx. 10 metros)',
                disabled = true,
            }
        end
        
        lib.registerContext({
            id = 'generalstore_hireemployees_menu_' .. jobName,
            title = 'Contratar Empleado',
            menu = 'generalstore_boss_mainmenu_' .. jobName,
            onBack = function() end,
            position = 'top-right',
            options = options
        })
        lib.showContext('generalstore_hireemployees_menu_' .. jobName)
    end)
end)