# Arquitectura del Proyecto

## Motor y Versión

- **Godot 4.6** con **GDScript**
- Viewport: 1280x720, stretch mode: `canvas_items`
- MSAA 3D: nivel 2
- Clear color: `Color(0.15, 0.2, 0.25, 1)`

## Autoloads (Singletons Globales)

Los singletons se cargan automáticamente al iniciar el juego:

| Singleton        | Script                               | Propósito                                                                                            |
| ---------------- | ------------------------------------ | ---------------------------------------------------------------------------------------------------- |
| `GameManager3D`  | `scripts/autoload/GameManager3D.gd`  | Estado global: días, estaciones, hora, velocidad del juego. Emite señales de cambio de estación/día. |
| `EntityTracker`  | `scripts/core/EntityTracker.gd`      | Spatial hash grid para detección de proximidad O(1). Registra villagers, lobos, ciervos.             |
| `EventLog`       | `scripts/autoload/EventLog.gd`       | Sistema de log de eventos del juego para el HUD.                                                     |
| `SaveManager`    | `scripts/autoload/SaveManager.gd`    | Sistema de guardado/carga del juego.                                                                 |
| `LoadingOverlay` | `scripts/autoload/LoadingOverlay.gd` | Pantalla de carga entre escenas.                                                                     |

## Flujo de Escenas

```
MainMenu.tscn (MainMenu.gd)
    └─→ Main.tscn (Main.gd)
         ├── WorldGenerator3D       ← Genera terreno, agua, vegetación
         ├── DayNightCycle3D        ← Ciclo día/noche, estaciones
         ├── WeatherSystem          ← Lluvia visual (GPUParticles3D) + clima
         ├── BuildingManager3D      ← Gestión de edificios + RoadPlacement
         ├── ConstructionManager    ← Fases de construcción
         ├── VillagerManager3D      ← Spawn y gestión de aldeanos
         ├── WolfManager3D          ← Spawn y pool de lobos
         ├── DeerManager3D          ← Spawn y pool de ciervos
         ├── TreeManager            ← Gestión de bosques
         ├── RockManager            ← Gestión de rocas/minerales
         ├── BerryPatchManager      ← Gestión de arbustos de bayas
         ├── FarmManager            ← Sistema agrícola (cultivos, parcelas)
         ├── FoodManager3D          ← Sistema de comida global
         ├── RTSCamera              ← Cámara estilo RTS
         └── HUD3D                  ← Toda la interfaz de usuario
```

## Main.gd — Escena Principal

`Main.gd` es el orquestador principal. Su `_ready()`:

1. Conecta todos los managers entre sí
2. Inicia la generación del mundo (`WorldGenerator3D`)
3. Espera a que el mundo termine de generar
4. Spawna aldeanos iniciales (familia de 3)
5. Spawna fauna (lobos y ciervos)
6. Posiciona la cámara sobre el campamento

## GameManager3D — Estado Global

Responsabilidades:

- **Tiempo**: Controla el ciclo de días (2 min reales = 1 día de juego)
- **Estaciones**: Spring → Summer → Autumn → Winter (cada 7 días)
- **Velocidad**: Soporta x1, x2, x3, x5, pausa
- **Recursos globales**: Madera, piedra, comida (totales de la aldea)
- **Población**: Conteo de vivos/muertos
- **Señales**: `day_changed`, `season_changed`, `villager_died`, etc.

## EntityTracker — Spatial Hash

Sistema O(1) para detectar entidades cercanas:

- Grid dividido en celdas de tamaño configurable
- `register_entity(entity, type)` / `unregister_entity(entity, type)`
- `get_nearby(position, radius, type)` → Array de entidades cercanas
- Tipos: `"villager"`, `"wolf"`, `"deer"`, `"building"`
