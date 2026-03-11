# Convenciones y Reglas de Código

## Idioma

> **SIEMPRE responde en español.** Es el idioma del desarrollador.

## Motor

- **Godot 4.6** con **GDScript** exclusivamente
- NUNCA C#, NUNCA GDNative/GDExtension para lógica de juego
- Los `.gd.uid` son generados por Godot, NO modificar manualmente

## Estructura de Archivos

### Organización por Dominio
```
scripts/
├── autoload/       → Singletons globales (GameManager, EventLog, etc.)
├── core/           → Sistemas centrales (Main, Cámara, EntityTracker)
├── entities/       → Aldeanos y ciervos
│   ├── helpers/    → Componentes helper (Decision, Food, Work, Visual)
│   └── states/     → Máquina de estados (VillagerState, IdleState, etc.)
├── buildings/      → Todo lo de construcción
├── enemies/        → Lobos
│   └── helpers/    → Componentes del lobo (WolfCombat)
├── food/           → Sistema de comida
├── world/          → Generación del mundo
│   └── helpers/    → Helpers del mundo (Terrain, Water, Vegetation, Fog)
└── ui/             → HUD, Minimap
    └── helpers/    → Helpers de UI (HUDPanelHelper)
```

### Límite de Tamaño
- **Máximo ~500 líneas por archivo** (preferido)
- Si un script crece mucho, descomponerlo en helpers
- Ejemplo: `Villager3D.gd` se descompuso en 4 helpers

## Patrones de Código

### 1. Managers como Coordinadores
Cada sistema tiene un Manager central:
- `VillagerManager3D` → gestión de aldeanos
- `WolfManager3D` → gestión de lobos
- `BuildingManager3D` → gestión de edificios
- `TreeManager`, `RockManager`, `BerryPatchManager` → recursos

### 2. Máquina de Estados (State Machine)
Usado por villagers. Cada estado es una clase que hereda de `VillagerState`:

```gdscript
# states/VillagerState.gd (Clase base)
class_name VillagerState
extends RefCounted

var villager: CharacterBody3D

func enter() -> void:
    pass

func update(delta: float) -> void:
    pass

func exit() -> void:
    pass
```

### 3. Staggered AI
Para lógica pesada, ejecutar solo cada N frames:

```gdscript
func _physics_process(delta: float) -> void:
    # Lógica ligera: SIEMPRE (movimiento, animación)
    _move(delta)
    _animate(delta)
    
    # Lógica pesada: CADA 3 FRAMES
    if Engine.get_physics_frames() % 3 != _stagger_offset:
        return
    var real_delta = delta * 3.0  # Compensar
    _update_needs(real_delta)
    _check_threats()
    _make_decisions()
```

### 4. Height Snapping con LERP
Para mantener entidades sobre el terreno:

```gdscript
var target_y = _world.get_height(global_position.x, global_position.z)
var diff = abs(global_position.y - target_y)

if diff > 3.0:
    global_position.y = target_y  # Snap duro (teleport/spawn)
else:
    global_position.y = lerp(global_position.y, target_y, 12.0 * delta)
```

### 5. Object Pooling
Desactivar en vez de destruir, reactivar en vez de instanciar:

```gdscript
# Desactivar
func _deactivate(entity):
    entity.visible = false
    entity.set_physics_process(false)
    entity.collision_layer = 0
    _pool.append(entity)

# Reactivar
func _activate():
    var entity = _pool.pop_back()
    entity.visible = true
    entity.set_physics_process(true)
    entity.collision_layer = _original_layer
    return entity
```

### 6. Señales para Comunicación
Usar señales de Godot para desacoplar sistemas:

```gdscript
# En GameManager3D
signal day_changed(day: int)
signal season_changed(season: String)
signal villager_died(villager_name: String)

# En otros scripts
GameManager3D.day_changed.connect(_on_day_changed)
```

## Naming Conventions

### Variables y Funciones
- **snake_case**: `get_nearby_trees()`, `_update_needs()`, `_stagger_offset`
- **Privadas con `_`**: `_pool`, `_cached_prey`, `_world`
- **Constantes UPPER_CASE**: `ARRIVAL_DIST`, `WANDER_RADIUS`, `MAX_SPEED`

### Nodos y Clases
- **PascalCase**: `VillagerManager3D`, `WorldGenerator3D`, `RTSCamera`
- **Sufijo 3D** si es versión 3D de un concepto 2D: `Villager3D`, `GameManager3D`

### Archivos
- **PascalCase**: `VillagerDecision.gd`, `WorldWater.gd`, `BuildingVisuals.gd`
- **Estados**: `IdleState.gd`, `SleepingState.gd`, `LumberjackState.gd`

## Errores Comunes a Evitar

### ❌ No hacer
1. Crear nodos individuales para objetos masivos (usar MultiMesh)
2. Usar `queue_free()` en entidades reciclables (usar pooling)
3. Hardcodear posiciones Y (usar `get_height()`)
4. Checks O(N²) de proximidad (usar EntityTracker)
5. Modificar transforms de MultiMesh sin verificar si el índice es válido
6. Olvidar multiplicar delta cuando se usa staggered AI
7. Poner lógica de movimiento en la parte staggered (debe ser cada frame)

### ✅ Siempre hacer
1. Leer el script COMPLETO antes de modificarlo
2. Verificar que las señales existan antes de conectarlas
3. Usar `is_instance_valid()` antes de acceder a nodos referenciados
4. Proteger divisiones por cero con `maxf(value, 0.001)`
5. Usar `clampf()` para valores que deben estar en rango
6. Agregar logs con prefijo emoji para debugging: `print("[🐺] Wolf attacking...")`

## Debugging

### Prints con Prefijo
```gdscript
print("[🏠] Villager %s entering house" % villager_name)
print("[🌳] Tree felled at position %s" % str(position))
print("[🐺] Wolf pack howl from Alpha at %s" % str(global_position))
print("[⚡] Performance: %d entities tracked" % EntityTracker.get_count())
```

### Herramientas de Debug
- `OS.is_debug_build()` para habilitar debug visuals
- Label3D flotantes solo en debug builds
- `Engine.get_frames_per_second()` para monitor de FPS
