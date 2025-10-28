# Marc General Stores Script

Este script está basado en `raid_tabernscript` pero adaptado para tiendas generales con soporte para múltiples trabajos específicos. Proporciona funcionalidad completa para gestionar tiendas generales con sistema de trabajo, blips dinámicos y almacenes.

## Características

- **Múltiples Trabajos**: Soporte para diferentes trabajos específicos por tienda (`vlstore`, `rhstore`)
- **Blips Dinámicos**: Los blips cambian de color según el estado de la tienda (abierta/cerrada)
- **Sistema de Servicio**: Los empleados pueden entrar/salir de servicio
- **Anuncios**: Los empleados pueden anunciar apertura/cierre de la tienda
- **Almacenes**: Acceso a almacenes específicos de cada tienda
- **Integración**: Compatible con rsg-core, ox_lib y ox_target
- **Integración con Crafting**: Compatible con el sistema de crafting para diferentes tipos de negocio

## Configuración

### Tiendas Configuradas

El script viene preconfigurado con 2 tiendas generales:

1. **General Store Valentine** - Job: `vlstore` - Blip: `-322.11, 803.78, 117.88` - Servicio: `-324.15, 802.80, 117.88`
2. **General Store Rhodes** - Job: `rhstore` - Coordenadas: `1326.60, -1322.06, 77.89`

### Almacenes

Cada tienda tiene sus propios almacenes:

**Valentine (vlstore):**
- `vl_generalstore_products_storage` - Almacén de productos (`-320.50, 806.49, 117.88`)
- `vl_generalstore_ingredients_storage` - Almacén de ingredientes (`-326.00, 803.57, 117.88`)

**Rhodes (rhstore):**
- `rh_generalstore_storage` - Almacén general (`1326.60, -1322.06, 77.89`)

### Puntos de Crafteo

**Valentine (vlstore):**
- Punto de crafteo: `-325.90, 797.73, 117.88` (solo empleados de vlstore)

### Trabajos

Cada tienda crea automáticamente su propio trabajo con los siguientes rangos:
- **Empleado** (grado 0) - Pago: $5
- **Vendedor** (grado 1) - Pago: $10  
- **Encargado** (grado 2) - Pago: $20 (boss)

## Uso

### Para Empleados

1. **Entrar/Salir de Servicio**: En `-324.15, 802.80, 117.88` (Valentine)
2. **Anunciar Estado**: Usa el comando `generalstore_menu` para abrir/cerrar la tienda
3. **Acceder a Almacenes**: Interactúa con los puntos de almacén en cada tienda
4. **Usar Crafteo**: Interactúa con el punto de crafteo (solo Valentine por ahora)

### Comandos

- `generalstore_menu` - Abre el menú de gestión de la tienda (solo empleados en servicio)

## Instalación

1. Coloca el script en `resources/[cfx-default]/[local]/marc_generalstores/`
2. Añade `ensure marc_generalstores` a tu `server.cfg`
3. Reinicia el servidor

## Dependencias

- `rsg-core`
- `ox_lib`
- `ox_target`
- `rsg-inventory`

## Personalización

Puedes modificar `config.lua` para:
- Añadir más tiendas con sus trabajos específicos
- Cambiar coordenadas
- Modificar textos
- Ajustar configuración de almacenes
- Cambiar colores de blips

## Integración con Crafting

El script está diseñado para integrarse con el sistema de crafting (`marc_crafting`). Cada tienda puede tener estaciones de crafting específicas configuradas en el sistema de crafting con los trabajos correspondientes:

- `vlstore` - Para estaciones de Valentine
- `rhstore` - Para estaciones de Rhodes

## Diferencias con raid_tabernscript

- **Múltiples trabajos**: Soporte para diferentes trabajos por tienda en lugar de un solo trabajo global
- Cambio de `Config.Taverns` a `Config.GeneralStores`
- Blip sprite cambiado de `blip_saloon` a `blip_store`
- Trabajos específicos: `vlstore` y `rhstore`
- Textos adaptados para tiendas generales
- Comando cambiado de `tavern_menu` a `generalstore_menu`
- Almacenes específicos por trabajo
