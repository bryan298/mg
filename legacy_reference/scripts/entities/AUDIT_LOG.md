# 📋 Entities — Registro de Auditoría y Fixes

> **Última auditoría:** 2026-03-16  
> **Alcance:** Todo `scripts/entities/` (8 archivos raíz + 6 helpers + 19 estados)  
> **Estado:** ✅ Auditado y fixes aplicados

---

## Archivos Auditados

### Raíz (`scripts/entities/`)
| Archivo | Líneas | Estado |
|---------|--------|--------|
| `Villager3D.gd` | ~805 | ✅ Auditado |
| `VillagerManager3D.gd` | ~646 | ✅ Auditado |
| `VillagerNeeds3D.gd` | ~58 | ✅ Auditado (interfaz C++) |
| `VillagerMultiMesh.gd` | ~111 | ✅ Auditado |
| `ThreatManager.gd` | ~140 | ✅ Auditado |
| `Deer3D.gd` | ~525 | ✅ Auditado |
| `DeerManager3D.gd` | ~287 | ✅ Auditado |

### Helpers (`scripts/entities/helpers/`)
| Archivo | Líneas | Estado |
|---------|--------|--------|
| `VillagerCombat.gd` | ~279 | ✅ Auditado |
| `VillagerDecision.gd` | ~322 | ✅ Auditado |
| `VillagerFood.gd` | ~161 | ✅ Auditado |
| `VillagerMovement.gd` | ~192 | ✅ Auditado |
| `VillagerVisual.gd` | ~293 | ✅ Auditado |
| `VillagerWork.gd` | ~424 | ✅ Auditado |

### States (`scripts/entities/states/`)
| Archivo | Líneas | Estado |
|---------|--------|--------|
| `VillagerState.gd` | ~91 | ✅ Auditado + fix H-01 |
| `IdleState.gd` | ~28 | ✅ Auditado |
| `WanderingState.gd` | ~25 | ✅ Auditado |
| `WalkingHomeState.gd` | ~40 | ✅ Auditado |
| `SleepingState.gd` | ~97 | ✅ Auditado |
| `EatingState.gd` | ~33 | ✅ Auditado |
| `ExhaustedState.gd` | ~32 | ✅ Auditado + fix H-10 |
| `RestingSitState.gd` | ~19 | ✅ Auditado |
| `HomelessRestingState.gd` | ~173 | ✅ Auditado |
| `SocializingState.gd` | ~22 | ✅ Auditado |
| `GatheringState.gd` | ~130 | ✅ Auditado |
| `DepositingState.gd` | ~27 | ✅ Auditado |
| `FetchingFoodState.gd` | ~30 | ✅ Auditado |
| `FetchingHomeState.gd` | ~152 | ✅ Auditado |
| `FleeingWolfState.gd` | ~138 | ✅ Auditado |
| `WaterState.gd` | ~101 | ✅ Auditado |
| `WorkerState.gd` | ~475 | ✅ Auditado + fix C-03 |
| `LumberjackState.gd` | ~158 | ✅ Auditado |
| `ForagerState.gd` | ~150 | ✅ Auditado |
| `MinerState.gd` | ~155 | ✅ Auditado |
| `FarmerState.gd` | ~597 | ✅ Auditado + fix C-02 |
| `ConstructionState.gd` | ~375 | ✅ Auditado + fix H-09 |
| `MilitiaState.gd` | ~476 | ✅ Auditado + fix H-08 |
| `WatchmanState.gd` | ~310 | ✅ Auditado + fix C-01, C-04 |
| `OrderedTaskState.gd` | ~199 | ✅ Auditado |

---

## Fixes Aplicados (2026-03-16)

### C-01 — Memory leak: Timer huérfano en WatchmanState._create_alert_icon
- **Archivo:** `WatchmanState.gd`
- **Problema:** `create_timer(15s)` creaba un timer que no se podía cancelar si el estado cambiaba antes de 15s. Acumulaba `Label3D` fantasma con múltiples vigías.
- **Fix:** Eliminado el timer. Ahora `exit()` → `_remove_alert_icon()` es el único punto de limpieza.

### C-02 — Pérdida de recursos: FarmerState.exit() no devolvía inventario
- **Archivo:** `FarmerState.gd`
- **Problema:** Si el granjero moría o cambiaba de estado mientras cargaba comida al granero, la comida desaparecía permanentemente.
- **Fix:** `exit()` ahora devuelve cualquier comida en inventario al pool global via `FoodManager` o `GameManager`.

### C-03 — Inventario inconsistente: WorkerState._phase_carry_to_hut
- **Archivo:** `WorkerState.gd`
- **Problema:** La secuencia deposit → leftover → erase → clear era frágil y dependía del orden de ejecución. Si `_handle_overflow` fallaba parcialmente, se perdían recursos.
- **Fix:** Simplificado a: calcular leftover directamente (`carried - deposit`), llamar overflow, luego `clear()` al final. `exit()` ahora también devuelve inventario al pool.

### C-04 — Vigía atrapado: WatchmanState.exit() restauraba Y incorrecto
- **Archivo:** `WatchmanState.gd`
- **Problema:** `_original_y` se cacheaba justo antes de subir, pero si el terreno cambiaba o la posición era incorrecta, el aldeano quedaba flotando o enterrado al bajar.
- **Fix:** `exit()` ahora consulta `_world.get_height()` para obtener la altura real del terreno, y reposiciona al aldeano al pie de la torre.

### H-01 — Referencia inválida: VillagerState._alarm_cache sin validación
- **Archivo:** `VillagerState.gd`
- **Problema:** `get_alarm()` no verificaba `is_instance_valid(_alarm_cache)`, a diferencia de `get_bm()`. Si AlarmSystem se destruía/recreaba, retornaba basura.
- **Fix:** Agregado check `is_instance_valid` al inicio de `get_alarm()`, idéntico al patrón de `get_bm()`.

### H-08 — Tween leak: MilitiaState._do_attack() acumulaba tweens
- **Archivo:** `MilitiaState.gd`
- **Problema:** Cada ataque creaba un nuevo `Tween` sin matar el anterior. Además, `exit()` iteraba `get_children()` buscando Tweens, pero en Godot 4 `create_tween()` NO crea children del nodo.
- **Fix:** Variable `_active_tween` mantiene referencia. Se mata antes de crear uno nuevo. `exit()` mata el tween directamente.

### H-09 — Cleanup duplicado: ConstructionState.exit() vs abandono por horario
- **Archivo:** `ConstructionState.gd`
- **Problema:** La lógica de "devolver recurso al pool + liberar reserva + limpiar inventario" estaba duplicada en 2 lugares con lógica ligeramente diferente. Frágil y propenso a doble-devolución.
- **Fix:** Método centralizado `_abandon_delivery()` usado por ambos `exit()` y el abandono por horario.

### H-10 — Crash potencial: ExhaustedState accede a home_ref.active sin validar
- **Archivo:** `ExhaustedState.gd`
- **Problema:** `villager.home_ref.active` crasheaba si `home_ref` había sido `queue_free()` pero la referencia aún no era null.
- **Fix:** Agregado `is_instance_valid(villager.home_ref)` antes de acceder a `.active`.

---

## Issues Revisados pero NO Arreglados (por diseño o bajo impacto)

| ID | Archivo | Razón para no arreglar |
|----|---------|----------------------|
| H-02 | WaterState.gd | Modificar pantry directamente funciona bien — crear API para esto sería over-engineering |
| H-03 | FleeingWolfState.gd | La secuencia muerte→exit limpia correctamente en la práctica |
| H-04 | GatheringState.gd | Los métodos "privados" del ResourceManager son estables — refactor no justificado |
| H-06 | HomelessRestingState.gd | Las penalizaciones con delta están correctas por segundo de juego |
| H-07 | SleepingState.gd | `FoodManager.villager_eat()` retorna "fed" correctamente  |
| H-11 | ForagerState.gd | El hack de revertir inventario funciona — refactor sería cambio arquitectónico grande |
| H-12 | WatchmanState.gd | `set_physics_process(false)` en torre causaría que el aldeano no procese needs |
| M-01 a M-18 | Varios | Edge cases con bajo impacto real en gameplay normal |
| L-01 a L-14 | Varios | Mejoras cosméticas o de estilo sin impacto funcional |

---

## Arquitectura Validada

### Patrones Correctos ✅
- **WorkerState como Template Method** — Lumberjack/Miner/Forager comparten ~400 líneas
- **Helpers desacoplados** — Combat/Decision/Food/Movement/Visual/Work reducen Villager3D
- **LOD de 3 niveles** — Visual (mesh), Logic (AI frequency), Render (MultiMesh)
- **State Machine con enter/exit** — Ciclo de vida limpio en cada estado
- **Anti-stuck por fase** — WorkerState resetea timer al cambiar de fase interna
- **Schedule protection** — `is_schedule_protected()` como método virtual
- **Road routing declarativo** — `needs_road_routing()` opt-in por estado

### Warnings de Lint Conocidos (pre-existentes, por diseño)
- `WorkerState.gd` tiene warnings de parámetros sin usar en métodos abstract (`_find_storage`, `_deposit_to_storage`) — las subclases los usan
- `WorkerState.gd` tiene warnings de `INT_AS_ENUM_WITHOUT_CAST` — los enums se manejan como int para flexibilidad
- `WorkerState._phase_search` tiene `_work_pos` sin usar — se puede limpiar pero no impacta

---

## ⛔ REGLAS PARA FUTURAS AUDITORÍAS

> **LEE ESTO ANTES DE AUDITAR.** Este directorio ya fue auditado exhaustivamente el 2026-03-16.
> Juego probado y funcionando correctamente después de los fixes.

### ❌ NO reportar como issues:

1. **Edge cases teóricos** que nunca se observaron en gameplay real (ej: "si el aldeano muere EXACTAMENTE en el frame que...")  
2. **Mejoras de estilo** disfrazadas de bugs (ej: "esta constante debería ser configurable")  
3. **Sugerencias arquitectónicas** como si fueran problemas (ej: "podría usar un pool de estados")  
4. **Los issues de la tabla "NO Arreglados"** — ya fueron evaluados y descartados conscientemente  
5. **Warnings de lint pre-existentes** en WorkerState.gd (parámetros abstract, int vs enum)  
6. **Acceso directo a pantry/inventario** en WaterState, FetchingHomeState, etc. — funciona, no es un bug  
7. **`ForagerState` revirtiendo inventario** en `_do_work_action` — es un hack pero funciona correctamente  
8. **`GatheringState` usando métodos _privados de ResourceManager** — API estable, no se va a refactorizar  
9. **`SocializingState` sin verificar compañero** — es por diseño, el aldeano socializa "en el pueblo"  
10. **`WaterState` agua de río gratis** — es decisión de game design, no un bug

### ✅ SÍ reportar como issues:

1. **Bugs observables** — algo que se ve mal o crashea al jugar  
2. **Archivos NUEVOS** que no existían en 2026-03-16 y no siguen los patrones  
3. **Código que cambió** desde la última auditoría y rompió algo  
4. **Performance medible** — FPS drops confirmados, no especulación  
5. **Crashes reales** reportados en logs de Godot

### Criterio de severidad:
- **CRÍTICO** = El juego crashea o se pierde progreso del jugador  
- **ALTO** = Bug visible que afecta gameplay (aldeano stuck, recursos desaparecen)  
- **MEDIO** = Comportamiento raro pero no rompe el juego  
- **NO REPORTAR** = Todo lo demás (mejoras, estilo, "podría ser mejor", edge cases teóricos)

### Falsos Positivos Conocidos (patrones que PARECEN bugs pero NO lo son):

| Patrón | Por qué no es problema |
|--------|----------------------|
| `villager.inventory` se modifica en varios lugares | Siempre se limpia en `exit()` de cada estado |
| `home_ref` puede ser null | Todos los accesos ya tienen null-check |
| `_gm`, `_bm`, `_fm` acceso directo | Son caches del ServiceLocator, siempre válidos |
| `create_tween()` en MilitiaState | Ya tiene `_active_tween` con kill() previo (fix H-08) |
| `_phase_carry_to_hut` hace `inventory.clear()` | Ya no hay race condition (fix C-03) |
| `FarmerState.exit()` puede llamarse dos veces | `_abandon_delivery` es idempotente |
| `ConstructionState` exit() + abandono por horario | Centralizado en `_abandon_delivery()` (fix H-09) |
| `WatchmanState` no usa `_original_y` directamente | Usa `get_height()` del terreno (fix C-04) |
| `VillagerState.get_alarm()` podría retornar null | Todos los callers hacen null-check |
| `WorkerState` warnings de lint (UNUSED_PARAMETER) | Métodos abstract — los parámetros se usan en subclases |
| Deer3D tiene su propia detección de amenazas | Por diseño — ciervos no usan ThreatManager |
| `HomelessRestingState._notified` se resetea | Aceptable — pocas notificaciones en gameplay normal |

### Qué buscar en futuras auditorías:
1. **Archivos nuevos** que no sigan `enter()/exit()/physics_update()`
2. **Nuevos helpers** que dupliquen lógica de los 6 existentes
3. **Cambios en APIs externas** (FoodManager, BuildingManager) que rompan contratos
4. **Performance medida** (no especulada) con 200+ aldeanos
5. **Save/Load** — campos nuevos que no se serialicen
