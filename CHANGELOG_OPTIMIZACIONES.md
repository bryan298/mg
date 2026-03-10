# 🔧 Changelog de Optimizaciones — 10 Marzo 2026

> **Si algo falla, este documento te dice exactamente qué se tocó y cómo revertirlo.**
> Commit base (antes de cambios): `e780d11`
> **Total: 36 archivos, 4 rondas de auditoría**

---

## 📁 Archivos Modificados (32 total)

### Autoloads

| Archivo                             | Qué se cambió                                                    | Cómo revertir si falla                                                                                 |
| ----------------------------------- | ---------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `scripts/autoload/GameManager3D.gd` | Eliminado `if OS.is_debug_build()` duplicado anidado (~línea 59) | Agregar de vuelta el segundo `if OS.is_debug_build():` dentro del primero                              |
| `scripts/autoload/EventLog.gd`      | Cacheado `_gm` en `_ready()`, eliminados 3× `get_node_or_null`   | Reemplazar `_gm` por `get_node_or_null("/root/GameManager3D")` en `log_event`, `_get_day`, `_get_hour` |

### World

| Archivo                             | Qué se cambió                                                                                                                                    | Cómo revertir si falla                                                                                                                                |
| ----------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `scripts/world/WorldGenerator3D.gd` | 1) Añadido `_height_grid` + `get_height_cached()` con interpolación bilineal. 2) Extraída función `_get_nearest_trib_info()` de código duplicado | 1) Si `get_height_cached()` da valores raros, cambiar llamadas de vuelta a `get_height()`. 2) El refactor de tributarios es seguro, solo mueve código |

### Core

| Archivo                         | Qué se cambió                                             | Cómo revertir si falla                         |
| ------------------------------- | --------------------------------------------------------- | ---------------------------------------------- |
| `scripts/core/EntityTracker.gd` | Eliminada doble llamada a `instance_from_id()` en cleanup | No debería fallar — era una llamada redundante |

### Entities — Villager

| Archivo                               | Qué se cambió                                                                                                                    | Cómo revertir si falla                                                                                                                                                |
| ------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `scripts/entities/Villager3D.gd`      | 1) Cambiado `get_height()` → `get_height_cached()` en terrain snap. 2) Eliminados `@warning_ignore`, vars hechas públicas        | 1) Revertir a `_world.get_height()`. 2) Agregar `@warning_ignore` de vuelta si el linter se queja                                                                     |
| `scripts/entities/VillagerNeeds3D.gd` | **GUTTED: 450→10 líneas**. Solo queda `enum Trait`. Toda la lógica la hace `VillagerNeedsCpp` (C++)                              | Si algo referencia funciones de este archivo (ej: `VillagerNeeds3D.new().tick()`), restaurar desde git: `git checkout e780d11 -- scripts/entities/VillagerNeeds3D.gd` |
| `scripts/entities/DeerManager3D.gd`   | 1) Cleanup de muertos cada 2s en vez de cada frame (`_cleanup_timer`). 2) Spawn usa EntityTracker para check de lobos            | 1) Quitar el `_cleanup_timer` y volver a limpiar directamente en `_process`. 2) Revetir a `get_nodes_in_group("wolves")`                                              |
| `scripts/entities/Deer3D.gd`          | 1) `get_height_cached()` en terrain snap. 2) Eliminado fallback muerto en `_detect_threat()` (17 líneas que nunca se ejecutaban) | 1) Revertir a `get_height()`. 2) No debería afectar — el código eliminado era inalcanzable                                                                            |

### Entities — Helpers

| Archivo                                        | Qué se cambió                                                                                      | Cómo revertir si falla                                                                                                                           |
| ---------------------------------------------- | -------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `scripts/entities/helpers/VillagerDecision.gd` | Cacheado `_bm` (BuildingManager) en `_init()`                                                      | Revertir: `var bm = v.get_node_or_null("/root/Main/BuildingManager")` en `decide_action()`                                                       |
| `scripts/entities/helpers/VillagerVisual.gd`   | `icons` Dictionary movido a `const _RESOURCE_ICONS`                                                | Si falla: mover el dict de vuelta dentro del loop en `update_animation()`                                                                        |
| `scripts/entities/helpers/VillagerWork.gd`     | 1) `food_types` → `const FOOD_TYPES`. 2) Cache de `resource_piles` con TTL 1.5s via `_get_piles()` | 1) Mover array de vuelta como var local. 2) Reemplazar `_get_piles()` por `v.get_tree().get_nodes_in_group("resource_piles")` en las 3 funciones |

### Entities — States (12 archivos)

| Archivos               | Qué se cambió                                                             | Cómo revertir si falla                                           |
| ---------------------- | ------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| `VillagerState.gd`     | Añadido método base `get_state_enum() → -1`                               | Si falla: eliminar el método, no debería romper nada             |
| `IdleState.gd`         | Añadido `get_state_enum() → Villager3D.State.IDLE`                        | Igual para todos los demás↓                                      |
| `WanderingState.gd`    | `get_state_enum() → WANDERING`                                            |                                                                  |
| `WalkingHomeState.gd`  | `get_state_enum() → WALKING_HOME`                                         |                                                                  |
| `SleepingState.gd`     | `get_state_enum() → SLEEPING`                                             |                                                                  |
| `EatingState.gd`       | `get_state_enum() → EATING`                                               |                                                                  |
| `SocializingState.gd`  | `get_state_enum() → SOCIALIZING`                                          |                                                                  |
| `ExhaustedState.gd`    | `get_state_enum() → EXHAUSTED`                                            |                                                                  |
| `RestingSitState.gd`   | `get_state_enum() → RESTING_SIT`                                          |                                                                  |
| `GatheringState.gd`    | `get_state_enum()` según fase interna                                     |                                                                  |
| `LumberjackState.gd`   | `get_state_enum()` según fase interna                                     |                                                                  |
| `WaterState.gd`        | `get_state_enum()` según fase interna                                     |                                                                  |
| `FetchingFoodState.gd` | `get_state_enum() → FETCHING_FOOD`                                        |                                                                  |
| `FleeingWolfState.gd`  | `get_state_enum() → FLEEING_WOLF`. Además: `_is_safe()` usa EntityTracker | Para revertir EntityTracker: usar `get_nodes_in_group("wolves")` |
| `ConstructionState.gd` | `get_state_enum()` según fase                                             |                                                                  |
| `DepositingState.gd`   | `get_state_enum() → DEPOSITING`                                           |                                                                  |

### Enemies

| Archivo                            | Qué se cambió                                                                                                | Cómo revertir si falla                                    |
| ---------------------------------- | ------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------- |
| `scripts/enemies/Wolf3D.gd`        | `get_height_cached()` en terrain snap                                                                        | Revertir a `_world.get_height()`                          |
| `scripts/enemies/WolfManager3D.gd` | Cleanup de muertos extraído a `_recycle_dead_wolves()`, se ejecuta junto al spawn timer en vez de cada frame | Mover el loop de cleanup de vuelta dentro de `_process()` |

### Buildings

| Archivo                              | Qué se cambió                                                                                                               | Cómo revertir si falla                                                                           |
| ------------------------------------ | --------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| `scripts/buildings/PlotPlacement.gd` | Materials (`_dot_mat_solid`, `_dot_mat_faint`) y mesh (`_dot_mesh`) pre-creados en `_ready()`. `_draw_dots()` los reutiliza | Revertir: crear `StandardMaterial3D.new()` y `BoxMesh.new()` dentro de `_draw_dots()` como antes |

### Food

| Archivo                         | Qué se cambió                                                                                                          | Cómo revertir si falla                                 |
| ------------------------------- | ---------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------ |
| `scripts/food/FoodStorage3D.gd` | `take_best_food()`: eliminado array temporal `scored[]` + lambda sort. Ahora usa loop simple con `best_score` tracking | Restaurar el array `scored` + `sort_custom(func(a,b))` |

### UI

| Archivo               | Qué se cambió                                                                                  | Cómo revertir si falla                                                                             |
| --------------------- | ---------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `scripts/ui/HUD3D.gd` | 1) Moral/comida/población movidos a timer 0.5s. 2) StyleBoxFlat pre-creados para hover/unhover | 1) Mover cálculos de vuelta a `_process()`. 2) Crear `StyleBoxFlat.new()` en los handlers de hover |

---

## 🐛 BUG FIX CRÍTICO — Race Condition de Inicialización

| Archivo                              | Qué se cambió                                                                                                               | Síntoma que arregla                                   |
| ------------------------------------ | --------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------- |
| `scripts/core/Main.gd`               | Ahora llama explícitamente `initialize()` en TreeManager, BerryPatchManager y RockManager **después** de `generate_world()` | `[Árboles] ⚠️ No se encontró el nodo Forest`          |
| `scripts/world/TreeManager.gd`       | `_ready()` ya NO busca mundo. Nueva función `initialize()` que se llama desde Main                                          | Aldeanos stuck en `LUMBERJACK_SEARCH` indefinidamente |
| `scripts/world/BerryPatchManager.gd` | Igual: `initialize()` en vez de auto-init en `_ready()`                                                                     | `Parches: ⭐×0 ⭐⭐×0 ⭐⭐⭐×0` (0 bayas)             |
| `scripts/world/RockManager.gd`       | Igual: `initialize()` en vez de auto-init en `_ready()`                                                                     | Minerales no detectados                               |

**Cómo revertir**: Restaurar el `await get_tree().process_frame` + búsqueda de mundo en `_ready()` de cada manager, y quitar las llamadas desde Main.

---

## RONDA 4 — Managers y Combate

### World Managers

| Archivo                              | Qué se cambió                                                                                                                                                                                                            | Cómo revertir si falla                                                                                             |
| ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------ |
| `scripts/world/TreeManager.gd`       | 1) Regeneración: ya no itera TODOS los árboles cada frame, usa `_regrowing_stumps` list. 2) Eliminado debug check doble. 3) `filter+lambda` → loops simples en `get_total_alive()`, `get_total_stumps()` y debug summary | 1) Volver a iterar `trees` en `_process`. 2/3) Restaurar `trees.filter(func...)`                                   |
| `scripts/world/BerryPatchManager.gd` | 1) `harvest_berries()` actualiza UN solo parche en vez de TODOS. 2) Debug summary sin `filter+lambda`                                                                                                                    | 1) Cambiar `_update_patch_visuals(idx)` por `_update_all_berry_visuals()`. 2) Restaurar `_patches.filter(func...)` |
| `scripts/world/RockManager.gd`       | `filter+lambda` → loops simples en `_print_summary()` y `get_active_deposits()`                                                                                                                                          | Restaurar `deposits.filter(func...)`                                                                               |

### Wolf AI

| Archivo                                 | Qué se cambió                                                                                                                                       | Cómo revertir si falla                                                                                                               |
| --------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `scripts/enemies/helpers/WolfCombat.gd` | 1) Cacheado `_tracker` en `_init()`. 2) `howl_pack_attack()` y `notify_alpha_fleeing()` usan EntityTracker en vez de `get_nodes_in_group("wolves")` | 1) Quitar `_tracker` y volver a `w.get_node_or_null("/root/EntityTracker")`. 2) Volver a `w.get_tree().get_nodes_in_group("wolves")` |

---

## ⚡ Comando de Emergencia

Si todo se rompe y necesitás volver al estado anterior:

```bash
cd /Users/programador/Documents/React/medieval_village3d
git checkout e780d11 -- scripts/
```

Esto restaura TODOS los scripts al estado antes de las optimizaciones.

---

## 🔍 Cómo Diagnosticar Problemas

### Si los aldeanos no se mueven / se quedan pegados:

→ Revisar `VillagerNeeds3D.gd` — asegurarse que el `enum Trait` sigue ahí.
→ Revisar `Villager3D.gd` línea del `get_height_cached()`.

### Si los lobos/ciervos flotan o caen al vacío:

→ Revisar `get_height_cached()` en `WorldGenerator3D.gd`.
→ El height cache grid podría no haberse inicializado. Verificar que `_build_height_cache()` se llama.

### Si la construcción de parcelas se ve rara:

→ Revisar `PlotPlacement.gd` — los materials pre-creados podrían no tener los colores correctos.

### Si los aldeanos no comen:

→ Revisar `FoodStorage3D.gd` `take_best_food()` — el cambio de sort a loop simple.
→ Revisar `VillagerWork.gd` `FOOD_TYPES` const — que tenga todos los tipos de comida.

### Si los eventos no se muestran:

→ Revisar `EventLog.gd` — el cache de `_gm` podría no inicializarse. Verificar `_ready()`.

---

## 📅 Fecha: 10 Marzo 2026

## 👤 Autor: Antigravity AI + Bryan
