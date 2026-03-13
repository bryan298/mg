# Sistema de Aldeanos (Villagers)

## Archivos Principales

| Archivo | Propósito | Tamaño aprox. |
|---------|-----------|---------------|
| `entities/Villager3D.gd` | Script principal del aldeano (CharacterBody3D) | ~28KB |
| `gdextension/src/villager_needs.h/.cpp` | Necesidades en **C++ GDExtension** (10-30x más rápido) | ~5KB |
| `entities/VillagerManager3D.gd` | Spawn, gestión de población, reportes | ~18KB |
| `entities/VillagerNeeds3D.gd` | Datos de necesidades (hambre, sed, energía) | ~1KB |
| `entities/helpers/VillagerDecision.gd` | Lógica de decisiones de alto nivel | ~7KB |
| `entities/helpers/VillagerFood.gd` | Consumo de comida, bolsillos, despensa | ~5KB |
| `entities/helpers/VillagerWork.gd` | Recolección, tala, inventario de carga | ~9KB |
| `entities/helpers/VillagerVisual.gd` | Modelos GLB, animaciones, labels | ~6KB |

## Arquitectura de Helpers

La lógica del `Villager3D` está descompuesta en helpers para mantener cada archivo < 500 líneas:

```
Villager3D (CharacterBody3D)
    ├── VillagerDecision  → ¿Qué hacer ahora? (prioridades)
    ├── VillagerFood      → ¿Tengo comida? ¿Dónde como?
    ├── VillagerWork      → Talar, recolectar, transportar
    └── VillagerVisual    → Modelo 3D, animaciones, labels
```

## Máquina de Estados

Los aldeanos usan un patrón de State Machine con clases (`VillagerState` como clase base). Cada estado hereda y override `enter()`, `update()`, `exit()`.

### Estados Disponibles

| Estado | Clase | Descripción | Trigger |
|--------|-------|-------------|---------|
| IDLE | `IdleState` | Espera / loop de decisiones | Default |
| WANDERING | `WanderingState` | Movimiento aleatorio | Sin tareas |
| WALKING_HOME | `WalkingHomeState` | Regresa a casa/cama | Noche / Cansancio |
| SLEEPING | `SleepingState` | Regenera energía (+8.0/s) | En casa de noche |
| EATING | `EatingState` | Consume comida | Hambre < 30 (emergencia) o < 50 |
| EXHAUSTED | `ExhaustedState` | Regreso forzado al campamento | Energía < 5.0 |
| RESTING_SIT | `RestingSitState` | Recuperación ligera (+5.0/s) | Energía < 25.0 |
| GATHERING | `GatheringState` | Recoge recursos del suelo | Recursos cercanos |
| LUMBERJACK | `LumberjackState` | Buscar/Talar/Retornar | Trabajo asignado |
| CONSTRUCTION | `ConstructionState` | Transportar/Construir | Sitio de construcción activo |
| FLEEING_WOLF | `FleeingWolfState` | Huida de supervivencia | Lobo detectado a < 9.0u |
| FETCHING_FOOD | `FetchingFoodState` | Ir a buscar comida | Hambre baja |
| FETCHING_HOME | `FetchingHomeState` | Llevar recursos a casa | Inventario de casa bajo |
| DEPOSITING | `DepositingState` | Depositar carga en almacén | Inventario lleno |
| SOCIALIZING | `SocializingState` | Interacción social | Tiempo libre |
| WATER | `WaterState` | Ir a beber agua | Sed baja |

### Prioridad de Decisiones (VillagerDecision)

```
1. ⚠️ EMERGENCIA: Lobo cercano → FLEEING_WOLF
2. 🍖 Hambre crítica (< 30) → EATING / FETCHING_FOOD
3. 💧 Sed crítica → WATER
4. 😴 Energía < 5 → EXHAUSTED
5. 😴 Energía < 25 → RESTING_SIT
6. 🌙 Es de noche → WALKING_HOME → SLEEPING
7. 🏗️ Construcción pendiente → CONSTRUCTION
8. 🪓 Trabajo asignado → LUMBERJACK
9. 🫐 Recursos cercanos → GATHERING
10. 🏠 Casa necesita suministros → FETCHING_HOME
11. 🚶 Nada que hacer → WANDERING
```

## Sistema de Necesidades

Las necesidades se actualizan con **Staggered AI** (cada 4 frames). El delta se multiplica × 4 para compensar.

> ⚠️ **IMPORTANTE**: El sistema de necesidades (`VillagerNeedsCpp`) está implementado en **C++ como GDExtension**, NO en GDScript. El archivo `VillagerNeeds3D.gd` solo contiene el enum `Trait` para referencia desde GDScript.

### Hambre
- **Idle**: -0.13/s (100→0 en ~1.6 días de juego)
- **Labor**: -0.18/s (talando/construyendo)
- **Inanición**: Al llegar a 0, la salud baja a -0.14/s (~1.5 días de gracia)

### Sed
- **Descenso**: -0.18/s (100→0 en ~16 horas de juego)
- **Deshidratación**: Salud baja a -0.10/s

### Energía
- **Caminar**: -0.5/s
- **Talar/Construir**: -1.0/s
- **Dormir**: +8.0/s (recuperación rápida)
- **Descansar sentado**: +5.0/s

### Felicidad (Mood)
Cálculo multimodal basado en:
- Densidad de población (9+ = +5, 6+ = +3, ≤1 = -5, ≤3 = -2)
- Variedad de dieta (+5 por tipo de comida única)
- Calidad de vivienda
- Confort estacional

## Movimiento y Física

- **CharacterBody3D** con `move_and_slide()`
- **Velocidad base**: 1.8 u/s (`BASE_SPEED = 1.8`)
- **floor_max_angle**: 75° (para subir cerros empinados)
- **LERP en Y**: `lerp(y, target_y, 12.0 * delta)` para terreno suave
- **Snap duro**: Si diferencia > 3.0u, teleport directo
- **ARRIVAL_DIST**: 0.8u
- **WANDER_RADIUS**: 30.0u
- **Stuck Prevention**: Timeout de 60s; si un estado lleva > 60s, forzar Idle (excepto SLEEPING, RESTING_SIT, HIDING)
- **Detección de lobos**: Rango de 2.0u (`WOLF_DETECT_RANGE = 2.0`), scan cada 0.5s

## Inventario

Los aldeanos manejan 2 inventarios:
1. **Cargo** (comunal): Recursos en tránsito, max 10 unidades (`max_carry = 10`)
2. **Bolsillos** (personal): Hasta 2 raciones de FoodItem para supervivencia

## LOD System (Level of Detail)

Para escalar a 500+ aldeanos, hay 3 niveles de LOD por aldeano:

| LOD | Modo | Físicas | Visual | IA |
|-----|------|---------|--------|----|
| 0 | Full | `move_and_slide()` + LERP Y | Modelo + animaciones | Cada 4 frames |
| 1 | Simplified | Posición directa, sin `move_and_slide()` | Modelo visible | Cada 4 frames |
| 2 | Logic-only | Posición directa mínima | **Invisible** | Cada **8 frames** (delta × 8) |

## C++ GDExtension: VillagerNeedsCpp

El sistema de necesidades está en **C++ para máximo rendimiento** (`gdextension/src/villager_needs.h/.cpp`).

### Features en C++ (no en GDScript)
- **Embarazo**: `is_pregnant`, `pregnancy_timer`, `gave_birth`, `try_pregnancy()`, `advance_pregnancy()`
- **Enfermedad**: `is_sick`, `sickness_timer`, `sickness_type`, `is_contagious`, `try_contagion(pos, tracker)`
- **Envejecimiento**: `age`, `age_category` (child/adult/elderly), `days_lived`, `age_one_day()`
- **Mood Buffs**: `Array mood_buffs`, `add_mood_buff(name, amount, duration)`, `add_mood_debuff(...)`
- **Variedad de comida**: `Array recent_meals`, `register_meal(food_type)`, `food_variety_bonus`

### Método principal `tick()`
```
tick(state, delta, is_night, season, has_home, has_job, home_has_firewood, home_quality, population)
```
Recibe el estado actual del aldeano y las condiciones del mundo para actualizar todas las necesidades en un solo call C++ optimizado.

## VillagerManager3D

- Spawna familia inicial (5 miembros) alrededor de la fogata
- Nombres únicos aleatorios (Aldric, Brunhild, etc.)
- Reporta inventario agregado para UI
- Limpieza periódica de muertos (cada 1s)

## Prioridad REAL de Decisiones (VillagerDecision.gd)

> **Nota**: La detección de lobos NO está en `decide_action()`. Es un sistema separado con timer propio en `_detect_wolves()` y `_check_schedule()` del Villager3D.

```
1. 🍖 Hambre crítica (< 30) → FETCHING_FOOD / comer del bolsillo
2. 💧 Sed crítica (< 30) → WATER (primero revisa despensa de casa)
3. 🌙 Hora de dormir (según trait) → SLEEPING
4. 📦 Pilas del suelo cercanas → GATHERING
5. 🍖 Hambre moderada (< 50, 50% chance) → FETCHING_FOOD
6. 💧 Sed moderada (< 40) → WATER
7. 🏠 Casa necesita suministros (agua/comida/leña < 50%) → FETCHING_HOME
8. 🏗️ Construcción pendiente (si energía > 30 y adulto) → CONSTRUCTION
9. 🪓 Trabajo de leñador asignado → LUMBERJACK
10. 🪓 Tala pasiva (idle > 10s, adulto) → LUMBERJACK sin trabajo
11. 💬 Socializar (5-30% chance según trait) → SOCIALIZING
12. 🚶 Nada que hacer → WANDERING
```

### Schedule (_check_schedule) — interrupciones automáticas
Esto corre separado cada 4 frames y puede interrumpir el estado actual:
```
1. ⚡ Energía ≤ 5 → EXHAUSTED (forzar regreso al campamento)
2. 💧 Sed < 25 → FETCHING_WATER
3. 😴 Energía < 25 → RESTING_SIT
4. 🌙 Es de noche (según trait) → WALKING_HOME → SLEEPING
5. ☀️ Es de día y durmiendo → despertar → IDLE
```

## Nuevos Estados de Profesión (3 extras)

### 🫐 ForagerState (`states/ForagerState.gd`, ~14KB)

Recolector vinculado a una choza de recolección (`forager` building).
Ciclo: `SEARCH → WALK → GATHER → CARRY_TO_HUT → (CARRY_TO_GRANARY)`

| Fase | Descripción |
|------|-------------|
| SEARCH | Buscar bayas/pilas dentro del `WORK_RADIUS` (20u) |
| WALK | Caminar al parche de bayas encontrado |
| GATHER | Recolectar (4 segundos) — usa `BerryPatchManager.harvest_nearest()` |
| CARRY_TO_HUT | Llevar comida a la choza de recolección |
| CARRY_TO_GRANARY | Si la choza tiene ≥10 comida, transportar al granero |
| IDLE_AT_HUT | Sin bayas — esperar 15s y reintentar |

- **Alertas**: Avisa si no hay bayas en zona, si la choza está llena, o si falta granero
- **Overflow**: Si la choza está llena y no hay granero, agrega a recursos globales

### 🌾 FarmerState (`states/FarmerState.gd`, ~18KB)

Granjero vinculado a un edificio `farm`. El más complejo de los 3.
Prioridad: `HARVEST > CLEAR > WATER > TILL > PLANT > IDLE`

| Fase | Duración | Descripción |
|------|----------|-------------|
| SEARCH | — | Buscar tarea en la granja (6 prioridades) |
| WALK_TO_PLOT | máx 35s | Caminar a la parcela destino |
| TILLING | 3s | Arar parcela (FALLOW → TILLED) |
| PLANTING | 2s | Sembrar cultivo (TILLED → PLANTED), consume semillas |
| WALK_TO_WATER | máx 35s | Ir a fuente de agua (pozo/río) |
| WALK_TO_PLOT_WATER | máx 35s | Volver a la parcela con agua |
| WATERING | 2s | Regar parcela (+30 humedad) |
| HARVESTING | 3s | Cosechar (READY → FALLOW), genera comida |
| CARRY_TO_HUT | — | Llevar cosecha al edificio de granja |
| CARRY_TO_GRANARY | — | Transportar excedente al granero |
| CLEARING | 2s | Limpiar parcela podrida |
| IDLE_AT_HUT | 15s | Sin tareas — esperar y reintentar |

- **Reservas**: Usa `FarmManager.reserve_plot()` para evitar que 2 granjeros trabajen la misma parcela
- **Rotación**: El rendimiento varía por rotación de categoría de cultivo (grain/root/leafy/fruit)

### ⛏️ MinerState (`states/MinerState.gd`, ~13KB)

Minero vinculado a una `miner_hut`. Extrae piedra de depósitos minerales.
Ciclo: `SEARCH → WALK → MINE → CARRY_TO_HUT → (CARRY_TO_STOREHOUSE)`

| Fase | Duración | Descripción |
|------|----------|-------------|
| SEARCH | — | Buscar depósito mineral dentro de `WORK_RADIUS` (30u) |
| WALK | máx 40s | Caminar al depósito |
| MINE | 5s | Minar — usa `RockManager.mine_deposit()` |
| CARRY_TO_HUT | — | Llevar piedra a la choza de minero |
| CARRY_TO_STOREHOUSE | — | Si la choza tiene ≥15 piedra, transportar al almacén |
| IDLE_AT_HUT | 15s | Sin depósitos — esperar y reintentar |

- **Validación**: Verifica que el depósito no se agotó durante el camino
- **Alertas**: Avisa si no hay depósitos en zona o si la choza/almacén están llenos

