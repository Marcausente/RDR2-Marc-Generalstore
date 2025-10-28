Config = Config or {}

-- Lista de tiendas generales configurables con sus trabajos específicos
Config.GeneralStores = {
    {
        name = 'General Store Valentine',
        jobName = 'vlstore',
        enabled = true,
        blip = vector3(-322.11, 803.78, 117.88),
        servicePoint = vector3(-322.11, 803.78, 117.88),
        radius = 2.0,
    },
    {
        name = 'General Store Rhodes',
        jobName = 'rhstore',
        enabled = true,
        blip = vector3(1326.60, -1322.06, 77.89),
        servicePoint = vector3(1326.60, -1322.06, 77.89),
        radius = 2.0,
    },
}

-- Datos del blip
Config.Blip = {
    label = 'Tienda General',
    sprite = 'blip_store',
    scale = 1.0,
    openColor = 6,   -- verde
    closedColor = 31,  -- rojo
    openModifier = 'BLIP_MODIFIER_MP_COLOR_8',
    closedModifier = 'BLIP_MODIFIER_MP_COLOR_27',
}

-- Textos utilizados en la UI/notificaciones
Config.Texts = {
    prompt = 'E - Entrar/Salir de servicio',
    onDuty = 'Has entrado de servicio',
    offDuty = 'Has salido de servicio',
    wrongJob = 'No perteneces a esta tienda',
    needDuty = 'Debes estar de servicio para usar esto',
    openOption = 'Anunciar apertura',
    closeOption = 'Anunciar cierre',
    openedPattern = '%s ha abierto',
    closedPattern = '%s ha cerrado',
    broadcastDuration = 3000,
    openedType = 'success',
    closedType = 'inform',
}

-- Configuración de almacenes de las tiendas generales
Config.Storage = {
    {
        name = 'Valentine Almacen Productos',
        coords = vector3(-320.50, 806.49, 117.88),
        radius = 1.5,
        stashName = 'vl_generalstore_products_storage',
        maxWeight = 100000,
        slots = 50,
        jobName = 'vlstore',
    },
    {
        name = 'Valentine Almacen Ingredientes',
        coords = vector3(-326.00, 803.57, 117.88),
        radius = 1.5,
        stashName = 'vl_generalstore_ingredients_storage',
        maxWeight = 100000,
        slots = 50,
        jobName = 'vlstore',
    },
    {
        name = 'Rhodes Almacen General',
        coords = vector3(1326.60, -1322.06, 77.89),
        radius = 1.5,
        stashName = 'rh_generalstore_storage',
        maxWeight = 100000,
        slots = 50,
        jobName = 'rhstore',
    },
}

-- Configuración de puntos de crafteo
Config.CraftingPoints = {
    {
        name = 'Valentine Punto de Crafteo',
        coords = vector3(-325.90, 797.73, 117.88),
        radius = 2.0,
        jobName = 'vlstore',
        enabled = true,
        craftingType = 'generalstore',
    },
}
