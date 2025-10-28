local RSGCore = exports['rsg-core']:GetCoreObject()

local storeState = {}

local function initStoreState()
    storeState = {}
    for i, t in pairs(Config.GeneralStores or {}) do
        if t.enabled then storeState[i] = false end
    end
end

local function getNearestIndex(coords)
    local bestIndex, bestDist
    if not coords then return 1 end
    for i, t in pairs(Config.GeneralStores or {}) do
        if t.enabled and t.servicePoint then
            local p = t.servicePoint
            local dx, dy, dz = (coords.x - p.x), (coords.y - p.y), (coords.z - p.z)
            local dist = (dx * dx) + (dy * dy) + (dz * dz)
            if not bestDist or dist < bestDist then
                bestDist = dist
                bestIndex = i
            end
        end
    end
    return bestIndex or 1
end

local function getJobName(storeIndex)
    local store = Config.GeneralStores[storeIndex]
    return store and store.jobName or nil
end

AddEventHandler('onResourceStart', function(res)
    if res ~= GetCurrentResourceName() then return end

    -- Crear jobs para cada tienda
    for i, store in pairs(Config.GeneralStores or {}) do
        if store.enabled and store.jobName then
            if not RSGCore.Shared.Jobs[store.jobName] then
                local added, msg = exports['rsg-core']:AddJob(store.jobName, {
                    name = store.jobName,
                    label = store.name,
                    type = 'generalstore',
                    defaultDuty = false,
                    offDutyPay = false,
                    grades = {
                        ['0'] = { name = 'Empleado', payment = 5 },
                        ['1'] = { name = 'Vendedor', payment = 10 },
                        ['2'] = { name = 'Encargado', isboss = true, payment = 20 },
                    },
                })

                if added then
                    print(('[%s] Job "%s" añadido al core'):format(GetCurrentResourceName(), store.jobName))
                else
                    print(('[%s] No se pudo añadir job "%s": %s'):format(GetCurrentResourceName(), store.jobName, msg or 'error'))
                end
            end
        end
    end

    initStoreState()
end)

initStoreState()

RegisterNetEvent('marc_generalstores:server:toggleDuty', function(storeIndex)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local jobName = getJobName(storeIndex)
    if not jobName or not Player.PlayerData.job or Player.PlayerData.job.name ~= jobName then
        TriggerClientEvent('ox_lib:notify', src, {
            title = (Config.Texts and Config.Texts.wrongJob) or 'Trabajo incorrecto',
            type = 'error',
            duration = 3000,
        })
        return
    end

    if Player.PlayerData.job.onduty then
        Player.Functions.SetJobDuty(false)
        TriggerClientEvent('ox_lib:notify', src, {
            title = (Config.Texts and Config.Texts.offDuty) or 'Fuera de servicio',
            type = 'info',
            duration = 3000,
        })
    else
        Player.Functions.SetJobDuty(true)
        TriggerClientEvent('ox_lib:notify', src, {
            title = (Config.Texts and Config.Texts.onDuty) or 'En servicio',
            type = 'success',
            duration = 3000,
        })
    end

    TriggerEvent('RSGCore:Server:SetDuty', src, Player.PlayerData.job.onduty)
    TriggerClientEvent('RSGCore:Client:SetDuty', src, Player.PlayerData.job.onduty)
end)

RegisterNetEvent('marc_generalstores:server:announceStatus', function(isOpen, storeIndex)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local jobName = getJobName(storeIndex)
    if not jobName or not Player.PlayerData.job or Player.PlayerData.job.name ~= jobName then return end
    if not Player.PlayerData.job.onduty then
        TriggerClientEvent('ox_lib:notify', src, {
            title = (Config.Texts and Config.Texts.needDuty) or 'Debes estar de servicio',
            type = 'error',
            duration = 2500,
        })
        return
    end

    storeState[storeIndex] = not not isOpen

    local store = Config.GeneralStores[storeIndex]
    local storeName = (store and store.name) or 'Tienda General'
    local pattern = isOpen and ((Config.Texts and Config.Texts.openedPattern) or '%s ha abierto')
        or ((Config.Texts and Config.Texts.closedPattern) or '%s ha cerrado')
    local msg = string.format(pattern, storeName)
    local typ = isOpen and ((Config.Texts and Config.Texts.openedType) or 'success')
        or ((Config.Texts and Config.Texts.closedType) or 'inform')
    local dur = (Config.Texts and Config.Texts.broadcastDuration) or 3000

    TriggerClientEvent('ox_lib:notify', -1, {
        title = msg,
        type = typ,
        duration = dur,
    })

    TriggerClientEvent('marc_generalstores:client:updateState', -1, storeIndex, storeState[storeIndex])
end)

RSGCore.Functions.CreateCallback('marc_generalstores:getStates', function(_, cb)
    cb(storeState)
end)

-- Evento para abrir almacenes
RegisterNetEvent('marc_generalstores:server:openStorage', function(stashName, storeIndex)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local jobName = getJobName(storeIndex)
    if not jobName or not Player.PlayerData.job or Player.PlayerData.job.name ~= jobName then return end

    -- Buscar la configuración del almacén
    local storageData = nil
    for _, storage in pairs(Config.Storage or {}) do
        if storage.stashName == stashName and storage.jobName == jobName then
            storageData = storage
            break
        end
    end

    if not storageData then
        print(('[marc_generalstores] Almacén no encontrado: %s para job: %s'):format(stashName, jobName))
        return
    end

    -- Abrir el almacén usando rsg-inventory
    exports['rsg-inventory']:OpenInventory(src, stashName, {
        maxweight = storageData.maxWeight,
        slots = storageData.slots,
        label = storageData.name,
        coords = storageData.coords
    })
end)
