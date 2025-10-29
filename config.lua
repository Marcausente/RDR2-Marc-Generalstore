Config = Config or {}

-- Lista de tiendas generales configurables con sus trabajos específicos
Config.GeneralStores = {
    {
        name = 'Tienda de Mile',
        jobName = 'vlstore',
        enabled = true,
        blip = vector3(-322.35, 803.78, 117.88),
        servicePoint = vector3(-324.15, 802.80, 117.88),
        radius = 2.0,
    },
    {
        name = 'Tienda de Pelos',
        jobName = 'rhstore',
        enabled = true,
        blip = vector3(1329.14, -1293.34, 77.49),
        servicePoint = vector3(1331.38, -1293.73, 77.21),
        radius = 2.0,
    },
}

-- Datos del blip
Config.Blip = {
    label = 'Tienda General',
    sprite = 'blip_shop_store',
    scale = 1.0,
    openColor = 6,   -- verde
    closedColor = 31,  -- rojo
    openModifier = 'BLIP_MODIFIER_MP_COLOR_8',
    closedModifier = 'BLIP_MODIFIER_MP_COLOR_27',
}

-- Textos utilizados en la UI/notificaciones
Config.Texts = {
    prompt = 'Entrar/Salir de servicio',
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
        name = 'Rhodes Almacen Productos',
        coords = vector3(1326.97, -1288.29, 77.21),
        radius = 1.5,
        stashName = 'rh_generalstore_products_storage',
        maxWeight = 100000,
        slots = 50,
        jobName = 'rhstore',
    },
    {
        name = 'Rhodes Almacen Ingredientes',
        coords = vector3(1330.60, -1295.07, 77.21),
        radius = 1.5,
        stashName = 'rh_generalstore_ingredients_storage',
        maxWeight = 100000,
        slots = 50,
        jobName = 'rhstore',
    },
}
