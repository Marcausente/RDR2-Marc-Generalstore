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

------------------------------------------
-- BOSSMENU - Sistema de gestión de tienda general
------------------------------------------

-- Función helper para obtener MySQL de manera segura
local function GetMySQL()
    return MySQL or exports.oxmysql
end

local Accounts = {} -- Cuentas del negocio

-- Verificar si el jugador es encargado (rango 2) de la tienda
local function isStoreBoss(src, jobName)
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return false end
    
    if Player.PlayerData.job and Player.PlayerData.job.name == jobName then
        -- Verificar que sea rango 2 (encargado) y tenga isboss
        return Player.PlayerData.job.grade.level == 2 and Player.PlayerData.job.isboss
    end
    return false
end

-- Funciones de gestión de dinero
local function GetAccount(account)
    return Accounts[account] or 0
end

local function RemoveMoney(account, amount)
    local isRemoved = false
    if amount > 0 then
        if not Accounts[account] then
            Accounts[account] = 0
        end
        
        if Accounts[account] >= amount then
            Accounts[account] = Accounts[account] - amount
            isRemoved = true
        end
        
        -- Asegurar que existe el registro antes de actualizar
        local db = GetMySQL()
        if db then
            pcall(function()
                db.insert('INSERT INTO management_funds (job_name, amount, type) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE amount = ?', { account, Accounts[account], 'boss', Accounts[account] })
            end)
        end
    end
    return isRemoved
end

-- Cargar cuentas del negocio desde la base de datos para todos los jobs configurados
CreateThread(function()
    Wait(500)
    local db = GetMySQL()
    local attempts = 0
    
    -- Esperar a que MySQL o oxmysql esté disponible
    while not db do
        Wait(100)
        db = GetMySQL()
        attempts = attempts + 1
        if attempts > 50 then
            print(('[%s] MySQL no disponible después de varios intentos. Usando valores por defecto.'):format(GetCurrentResourceName()))
            -- Inicializar todas las cuentas a 0
            for _, store in pairs(Config.GeneralStores or {}) do
                if store.enabled and store.jobName then
                    Accounts[store.jobName] = 0
                end
            end
            return
        end
    end
    
    -- Función para cargar datos de un job específico
    local function loadAccount(storeJobName)
        local success, bossmenu = pcall(function()
            return db.query.await('SELECT job_name,amount FROM management_funds WHERE type = ? AND job_name = ?', { 'boss', storeJobName })
        end)
        
        if success and bossmenu and bossmenu[1] then
            Accounts[storeJobName] = bossmenu[1].amount or 0
        else
            Accounts[storeJobName] = 0
            -- Crear entrada inicial si no existe
            pcall(function()
                db.insert('INSERT INTO management_funds (job_name, amount, type) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE amount = amount', { storeJobName, 0, 'boss' })
            end)
        end
    end
    
    -- Función para cargar todas las cuentas
    local function loadAllAccounts()
        for _, store in pairs(Config.GeneralStores or {}) do
            if store.enabled and store.jobName then
                loadAccount(store.jobName)
            end
        end
    end
    
    -- Verificar si MySQL tiene el método ready
    if db and db.ready then
        db.ready(loadAllAccounts)
    else
        -- Si no tiene MySQL.ready, esperar un poco y intentar directamente
        Wait(500)
        loadAllAccounts()
    end
end)

-- Obtener cuenta del negocio
RSGCore.Functions.CreateCallback('marc_generalstores:server:GetAccount', function(source, cb, jobname)
    if not isStoreBoss(source, jobname) then 
        cb(0)
        return 
    end
    
    local account = GetAccount(jobname)
    cb(account)
end)

-- Obtener lista de empleados
RSGCore.Functions.CreateCallback('marc_generalstores:server:GetEmployees', function(source, cb, jobname)
    local src = source
    if not isStoreBoss(src, jobname) then 
        -- Permitir al menos verse a sí mismo si no es boss
        local selfPlayer = RSGCore.Functions.GetPlayer(src)
        if selfPlayer and selfPlayer.PlayerData.job and selfPlayer.PlayerData.job.name == jobname then
            local grade = selfPlayer.PlayerData.job.grade or { name = 'Sin rango', level = 0 }
            cb({
                {
                    empSource = selfPlayer.PlayerData.citizenid,
                    grade = grade,
                    isboss = selfPlayer.PlayerData.job.isboss,
                    name = (selfPlayer.PlayerData.job.onduty and '🟢 ' or '❌ ') .. selfPlayer.PlayerData.charinfo.firstname .. ' ' .. selfPlayer.PlayerData.charinfo.lastname
                }
            })
        else
            cb({})
        end
        return 
    end
    
    local employees = {}
    local added = {}
    
    -- Primero: jugadores online con ese job
    for _, id in pairs(RSGCore.Functions.GetPlayers()) do
        local ply = RSGCore.Functions.GetPlayer(id)
        if ply and ply.PlayerData.job and ply.PlayerData.job.name == jobname then
            employees[#employees+1] = {
                empSource = ply.PlayerData.citizenid,
                grade = ply.PlayerData.job.grade,
                isboss = ply.PlayerData.job.isboss,
                name = '🟢 ' .. ply.PlayerData.charinfo.firstname .. ' ' .. ply.PlayerData.charinfo.lastname
            }
            added[ply.PlayerData.citizenid] = true
        end
    end
    
    -- Luego: completar con jugadores offline desde la BD
    local db = GetMySQL()
    if db then
        local rows = db.query.await("SELECT citizenid, job, charinfo FROM `players` WHERE job LIKE ?", { '%"name":"' .. jobname .. '"%' })
        if rows and #rows > 0 then
            for _, value in pairs(rows) do
                if not added[value.citizenid] then
                    local jobData = json.decode(value.job)
                    if jobData and jobData.name == jobname then
                        local charInfo = json.decode(value.charinfo)
                        employees[#employees+1] = {
                            empSource = value.citizenid,
                            grade = jobData.grade,
                            isboss = jobData.isboss,
                            name = '❌ ' .. (charInfo and (charInfo.firstname .. ' ' .. charInfo.lastname) or 'Desconocido')
                        }
                        added[value.citizenid] = true
                    end
                end
            end
        end
    end
    
    table.sort(employees, function(a, b)
        local ag = (a.grade and a.grade.level) or 0
        local bg = (b.grade and b.grade.level) or 0
        return ag > bg
    end)
    
    cb(employees)
end)

-- Sacar dinero del negocio
RegisterNetEvent('marc_generalstores:server:withdrawMoney', function(amount, jobName)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    if not jobName then
        if Player.PlayerData.job then
            jobName = Player.PlayerData.job.name
        else
            return
        end
    end
    
    if not isStoreBoss(src, jobName) then 
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Acceso Denegado',
            description = 'No tienes permiso para realizar esta acción',
            type = 'error',
            duration = 5000,
        })
        return 
    end
    
    -- Usar la función local
    if RemoveMoney(jobName, amount) then
        Player.Functions.AddMoney('cash', amount, 'generalstore-withdraw')
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Retiro Exitoso',
            description = 'Has retirado $' .. amount .. ' de la caja',
            type = 'success',
            duration = 5000,
        })
        TriggerClientEvent('marc_generalstores:client:OpenBossMenu', src, jobName)
    else
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Error',
            description = 'No hay suficiente dinero en la caja',
            type = 'error',
            duration = 5000,
        })
    end
end)

-- Contratar empleado
RegisterNetEvent('marc_generalstores:server:HireEmployee', function(data)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local recruit = type(data) == 'table' and data.player or data
    local jobName = type(data) == 'table' and data.jobName or nil
    
    if not jobName then
        if Player.PlayerData.job then
            jobName = Player.PlayerData.job.name
        else
            return
        end
    end
    
    if not isStoreBoss(src, jobName) then 
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Acceso Denegado',
            description = 'No tienes permiso para realizar esta acción',
            type = 'error',
            duration = 5000,
        })
        return 
    end
    
    local Target = RSGCore.Functions.GetPlayer(recruit)
    if not Target then
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Error',
            description = 'Jugador no encontrado',
            type = 'error',
            duration = 5000,
        })
        return
    end
    
    if Target.Functions.SetJob(jobName, 0) then
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Contratación Exitosa',
            description = 'Has contratado a ' .. Target.PlayerData.charinfo.firstname .. ' ' .. Target.PlayerData.charinfo.lastname,
            type = 'success',
            duration = 5000,
        })
        TriggerClientEvent('ox_lib:notify', recruit, {
            title = 'Has sido contratado',
            description = 'Has sido contratado en ' .. jobName,
            type = 'success',
            duration = 5000,
        })
    end
end)

-- Despedir empleado
RegisterNetEvent('marc_generalstores:server:FireEmployee', function(data)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local target = type(data) == 'table' and data.cid or data
    local jobName = type(data) == 'table' and data.jobName or nil
    
    if not jobName then
        if Player.PlayerData.job then
            jobName = Player.PlayerData.job.name
        else
            return
        end
    end
    
    if not isStoreBoss(src, jobName) then 
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Acceso Denegado',
            description = 'No tienes permiso para realizar esta acción',
            type = 'error',
            duration = 5000,
        })
        return 
    end
    
    local Employee = RSGCore.Functions.GetPlayerByCitizenId(target)
    
    if Employee then
        if target == Player.PlayerData.citizenid then
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Error',
                description = 'No puedes despedirte a ti mismo',
                type = 'error',
                duration = 5000,
            })
            return
        end
        
        if Employee.PlayerData.job.grade.level >= Player.PlayerData.job.grade.level then
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Error',
                description = 'No puedes despedir a alguien de tu mismo rango o superior',
                type = 'error',
                duration = 5000,
            })
            return
        end
        
        if Employee.Functions.SetJob('unemployed', 0) then
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Despido Exitoso',
                description = 'Has despedido a ' .. Employee.PlayerData.charinfo.firstname .. ' ' .. Employee.PlayerData.charinfo.lastname,
                type = 'success',
                duration = 5000,
            })
            TriggerClientEvent('ox_lib:notify', Employee.PlayerData.source, {
                title = 'Has sido despedido',
                description = 'Has sido despedido de ' .. jobName,
                type = 'error',
                duration = 5000,
            })
        end
    else
        -- Jugador offline, actualizar en base de datos
        local db = GetMySQL()
        if not db then
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Error',
                description = 'Sistema de base de datos no disponible',
                type = 'error',
                duration = 5000,
            })
            return
        end
        local player = db.query.await('SELECT * FROM players WHERE citizenid = ? LIMIT 1', { target })
        if player and player[1] ~= nil then
            local job = {}
            job.name = 'unemployed'
            job.label = 'Unemployed'
            job.payment = RSGCore.Shared.Jobs['unemployed'].grades['0'].payment or 0
            job.onduty = true
            job.isboss = false
            job.grade = {}
            job.grade.name = nil
            job.grade.level = 0
            db.update('UPDATE players SET job = ? WHERE citizenid = ?', { json.encode(job), target })
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Despido Exitoso',
                description = 'Empleado despedido (offline)',
                type = 'success',
                duration = 5000,
            })
        else
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Error',
                description = 'Jugador no encontrado',
                type = 'error',
                duration = 5000,
            })
        end
    end
end)

-- Cambiar rango de empleado
RegisterNetEvent('marc_generalstores:server:GradeUpdate', function(data)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local jobName = (data and data.jobName) or nil
    if not jobName then
        if Player.PlayerData.job then
            jobName = Player.PlayerData.job.name
        else
            return
        end
    end
    
    if not isStoreBoss(src, jobName) then 
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Acceso Denegado',
            description = 'No tienes permiso para realizar esta acción',
            type = 'error',
            duration = 5000,
        })
        return 
    end
    
    if data.grade > Player.PlayerData.job.grade.level then
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Error',
            description = 'No puedes ascender a alguien a un rango superior al tuyo',
            type = 'error',
            duration = 5000,
        })
        return
    end
    
    local Employee = RSGCore.Functions.GetPlayerByCitizenId(data.cid)
    
    if Employee then
        if Employee.Functions.SetJob(jobName, data.grade) then
            local sharedJob = RSGCore.Shared.Jobs and RSGCore.Shared.Jobs[jobName]
            local gradeInfo = sharedJob and sharedJob.grades and sharedJob.grades[tostring(data.grade)] or { name = ('Rango ' .. tostring(data.grade)) }
            local gradeName = gradeInfo.name or ('Rango ' .. tostring(data.grade))
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Cambio de Rango',
                description = 'Has cambiado el rango a ' .. gradeName,
                type = 'success',
                duration = 5000,
            })
            TriggerClientEvent('ox_lib:notify', Employee.PlayerData.source, {
                title = 'Rango Actualizado',
                description = 'Tu rango ha sido cambiado a ' .. gradeName,
                type = 'success',
                duration = 5000,
            })
        else
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Error',
                description = 'No se pudo actualizar el rango',
                type = 'error',
                duration = 5000,
            })
        end
    else
        -- Jugador offline
        local db = GetMySQL()
        if not db then
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Error',
                description = 'Sistema de base de datos no disponible',
                type = 'error',
                duration = 5000,
            })
            return
        end
        local player = db.query.await('SELECT * FROM players WHERE citizenid = ? LIMIT 1', { data.cid })
        if player and player[1] ~= nil then
            local jobData = json.decode(player[1].job) or {}
            local sharedJob = RSGCore.Shared.Jobs and RSGCore.Shared.Jobs[jobName]
            local gradeInfo = sharedJob and sharedJob.grades and sharedJob.grades[tostring(data.grade)] or { name = ('Rango ' .. tostring(data.grade)) }
            jobData.grade = gradeInfo
            jobData.grade.level = data.grade
            db.update('UPDATE players SET job = ? WHERE citizenid = ?', { json.encode(jobData), data.cid })
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Cambio de Rango',
                description = 'Rango actualizado (jugador offline)',
                type = 'success',
                duration = 5000,
            })
        else
            TriggerClientEvent('ox_lib:notify', src, {
                title = 'Error',
                description = 'Jugador no encontrado',
                type = 'error',
                duration = 5000,
            })
        end
    end
end)

-- Obtener jugadores cercanos para contratar
RSGCore.Functions.CreateCallback('marc_generalstores:getplayers', function(source, cb)
    local src = source
    local players = {}
    local PlayerPed = GetPlayerPed(src)
    local pCoords = GetEntityCoords(PlayerPed)
    
    for _, v in pairs(RSGCore.Functions.GetPlayers()) do
        local targetped = GetPlayerPed(v)
        local tCoords = GetEntityCoords(targetped)
        local dist = #(pCoords - tCoords)
        
        if PlayerPed ~= targetped and dist < 10 then
            local ped = RSGCore.Functions.GetPlayer(v)
            players[#players+1] = {
                id = v,
                coords = GetEntityCoords(targetped),
                name = ped.PlayerData.charinfo.firstname .. ' ' .. ped.PlayerData.charinfo.lastname,
                citizenid = ped.PlayerData.citizenid,
                sources = GetPlayerPed(ped.PlayerData.source),
                sourceplayer = ped.PlayerData.source
            }
        end
    end
    
    table.sort(players, function(a, b)
        return a.name < b.name
    end)
    cb(players)
end)