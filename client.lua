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
        local sprite = (Config.Blip and Config.Blip.sprite) or 'blip_store'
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
        Citizen.InvokeNative(0x74F74D3207ED525C, blip, joaat('blip_store'))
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
                            openStorage(storage.stashName, storage.name, storageIndex)
                        end,
                        canInteract = function()
                            return isCorrectJob(storageIndex)
                        end,
                    },
                },
            })
            targetZones[#targetZones + 1] = id
        end
    end
    
    -- Crear zonas de crafteo
    if Config.CraftingPoints then
        for craftingIndex, crafting in pairs(Config.CraftingPoints) do
            if crafting.enabled then
                local id = exports.ox_target:addSphereZone({
                    coords = vec3(crafting.coords.x, crafting.coords.y, crafting.coords.z),
                    radius = crafting.radius or 2.0,
                    debug = false,
                    options = {
                        {
                            name = ('marc_generalstores:crafting:%s'):format(craftingIndex),
                            icon = 'fa-solid fa-hammer',
                            label = 'Usar ' .. crafting.name,
                            distance = (crafting.radius or 2.0) + 0.5,
                            onSelect = function()
                                openCraftingMenu(craftingIndex)
                            end,
                            canInteract = function()
                                return isCorrectJob(craftingIndex)
                            end,
                        },
                    },
                })
                targetZones[#targetZones + 1] = id
            end
        end
    end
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

-- Función para abrir el menú de crafteo
local function openCraftingMenu(craftingIndex)
    local crafting = Config.CraftingPoints[craftingIndex]
    if not crafting then return false end
    
    -- Verificar que el jugador tiene el trabajo correcto
    if not isCorrectJob(craftingIndex) then
        if lib and lib.notify then
            lib.notify({
                title = 'Acceso Denegado',
                description = 'Solo los empleados de esta tienda pueden usar el crafteo',
                type = 'error',
                duration = 3000,
            })
        end
        return false
    end
    
    -- Verificar que está de servicio
    if not isOnDuty(craftingIndex) then
        if lib and lib.notify then
            lib.notify({
                title = 'Acceso Denegado',
                description = 'Debes estar de servicio para usar el crafteo',
                type = 'error',
                duration = 3000,
            })
        end
        return false
    end
    
    -- Abrir el menú de crafteo usando el sistema de crafting
    TriggerEvent('marc_crafting:client:openCraftingMenu', crafting.craftingType)
    
    return true
end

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
