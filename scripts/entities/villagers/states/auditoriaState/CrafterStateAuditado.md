# Auditoría CrafterState.gd
**Fecha**: 30 de Marzo, 2026
**Archivo auditado**: `scripts/entities/villagers/states/CrafterState.gd`
**Líneas**: 1,102 (post-fix)

---

## Resumen

Se realizó una auditoría exhaustiva del estado CrafterState, que controla el ciclo completo
de producción de los aldeanos (buscar materias primas → transportar → craftear → entregar output).

La auditoría se dividió en dos fases:
1. **Refactorización inicial** — Se aplicaron los FIX NEW-1 a NEW-4 + centralización de helpers
2. **Auditoría profunda** — Se revisó el código ya refactorizado y se encontraron 7 hallazgos adicionales

---

## ✅ Lo que está BIEN hecho

### Arquitectura y Diseño
- **Máquina de estados con fases claras**: El enum `Phase` con 10 estados cubre todo el ciclo
  de producción (SEARCH → fetch → deposit → craft → deliver). Cada fase tiene una función
  dedicada `_phase_X()` que hace exactamente una cosa. Esto hace el código muy mantenible.
- **Sistema de prioridades bien definido** en `_phase_search()`:
  1. Entregar output si ≥ threshold
  2. Reabastecer si stored < supply
  3. Craftear si hay inputs para un ciclo
  4. Vagar y reintentar si no hay nada
  Esta jerarquía evita que el crafter haga trabajo de baja prioridad cuando hay urgencias.
- **Multi-receta inteligente** (`_pick_best_recipe`): Para edificios como la fundición (hierro/oro),
  elige la receta que tenga ingredientes disponibles y respeta el `resource_filter` del edificio.
  Prioriza: 1) receta con TODOS los ingredientes, 2) con al menos alguno, 3) primera permitida.
- **Reanudación inteligente en `enter()`**: Al re-entrar al estado (ej. después de beber agua),
  evalúa qué lleva en inventario y retoma la fase correcta sin perder progreso.

### Seguridad y Robustez
- **`_return_inventory_to_building()` siempre antes de interrumpir**: Cada vez que el crafter
  sale del estado (sed, hambre, idle timeout), devuelve todo su inventario al edificio.
  Esto garantiza que NUNCA se pierden materiales — un patrón crítico para la economía del juego.
- **Bounds check centralizado** con `_current_input()`: Un solo punto de validación de índice
  para acceder al array de inputs. Evita crashes por índice fuera de rango.
- **Null checks exhaustivos**: Cada fase verifica `workplace_ref`, `_target_source`, `_target_dest`
  antes de usarlos. Si algo es null, vuelve a SEARCH en vez de crashear.
- **`recalc_resources()` tras cada movimiento de inventario**: Cada vez que se mueve un recurso
  (tomar, depositar, devolver, producir), se llama `gm.recalc_resources()`. La UI del jugador
  siempre refleja el estado real de la economía.

### Performance
- **Sistema de reservación (`reserved_supply`)**: Cuando un crafter decide ir a buscar recursos,
  "reserva" esa cantidad en la fuente. Otros crafters ven la cantidad reducida via `get_available()`.
  Esto evita que 5 crafters vayan todos al mismo granero por la misma madera.
- **Caché de edificios (`_source_cache`, `_dest_cache`)**: En vez de iterar `placed_buildings`
  cada tick, pre-filtra los edificios válidos por tipo. Solo se reconstruye cada ~5 segundos.
- **Supply status throttled**: `_update_supply_status()` solo se ejecuta cada 30 frames,
  no cada tick. Suficiente para mantener el indicador visual actualizado.
- **Eficiencia de crafteo** via `get_efficiency()`: El tiempo de craft se ajusta según las
  necesidades del aldeano (hambre/sed), creando una penalización orgánica sin interrumpir el trabajo.

### Calidad de Código
- **Separadores visuales** (`════════`) entre secciones de fases — muy legible para un archivo
  de 1100+ líneas.
- **Logging dual** (`_log` para rutina, `_log_critical` para eventos importantes) con contexto
  completo (inventario, edificio stored, supply status). Facilita debugging enormemente.
- **`_walk_timer` reset correcto** en todas las transiciones de WALK — sin timers zombie.
- **Supply mínimo automático**: Si `BuildingData` no define supply, se calcula como `amount × 2`
  para que el crafter traiga para al menos 2 ciclos de craft.
- **Helpers de string** (`_inv_str`, `_building_stored_str`, `_supply_str`, `_inputs_str`)
  centralizados — un solo lugar para cambiar el formato de debug.

---

## ⚠️ Lo que se corrigió

### FASE 1: Refactorización Inicial

### FIX NEW-1 — Invalidación periódica de caché de edificios
- **Problema**: La caché de edificios fuente/destino se construía una sola vez y nunca se actualizaba.
  Si se construía un nuevo granero o storehouse, el crafter nunca lo veía.
- **Solución**: Se agregó `_cache_last_frame` y `CACHE_REBUILD_INTERVAL = 300` (~5s a 60fps).
  Cada 300 frames la caché se reconstruye automáticamente.
- **Líneas afectadas**: 52, 62, 171-177, 237

### FIX NEW-2 — Punto único de entrada a CRAFTING
- **Problema**: `_consume_inputs()` se llamaba en múltiples lugares, creando riesgo de doble consumo.
- **Solución**: Se creó `_enter_crafting()` como punto centralizado que hace consume + phase + timer + target.
  Se eliminaron las llamadas manuales dispersas en `_phase_search()`.
- **Líneas afectadas**: 668-678 (definición), 288, 302 (uso)

### FIX NEW-3 — Salida anticipada de IDLE
- **Problema**: Si un crafter entraba en IDLE (porque no había destino para su output), se quedaba
  los 15 segundos completos aunque apareciera un destino válido durante la espera.
- **Solución**: En `_phase_idle()` se verifica periódicamente si apareció un destino.
  Si hay output en el edificio Y existe destino, salta directamente a PICKUP_OUTPUT.
- **Líneas afectadas**: 647-657

### FIX NEW-4 — Guard contra deliver_threshold = 0
- **Problema**: Si `deliver_threshold` era 0 en BuildingData, `_output_threshold_reached()` siempre
  retornaba true, impidiendo que el crafter acumulara output.
- **Solución**: `maxi(int(data.get("deliver_threshold", 4)), 1)` — nunca menor a 1.
  También se creó `_total_output_count()` como helper centralizado.
- **Líneas afectadas**: 733, 831-835, 837-841

### Centralización de _do_wander()
- **Problema**: El código de "vagar cerca del edificio" estaba duplicado en dos lugares de `_phase_search()`.
- **Solución**: Se extrajo a `_do_wander()` — calcula posición aleatoria cerca del edificio con ajuste de altura.
- **Líneas afectadas**: 682-690

### Mejora de logging — _log vs _log_critical
- **Problema**: Solo existía `_log()` para todo. Difícil filtrar eventos importantes en la consola.
- **Solución**: Se creó `_log_critical()` con prefijo `[⚙️🔴]` que muestra la fase actual.
  Usado para transiciones de fase, errores, producciones y timeouts.
  `_log()` se mantuvo para trazas de progreso rutinario.
- **Líneas afectadas**: 1037-1064

### String helpers adicionales
- `_inputs_str()` — Formatea lista de inputs de la receta
- `_inv_str()` — Formatea inventario del aldeano
- `_building_stored_str()` — Formatea stored del edificio (solo inputs/output relevantes)
- `_supply_str()` — Formatea current/target de supply

---

## FASE 2: Auditoría Profunda (6 hallazgos corregidos)

### FIX AUD-1 🔴 — enter() hacía CRAFTING sin consumir inputs
- **Severidad**: MEDIA — Bug real de duplicación de recursos
- **Problema**: En `enter()`, cuando el aldeano reanudaba y el edificio tenía todos los inputs,
  se asignaba `phase = Phase.CRAFTING` directamente sin llamar `_enter_crafting()`.
  Esto significaba que los inputs NO se consumían. El primer ciclo de craft tras reanudación
  producía output **gratis** — sin consumir ninguna materia prima.
- **Solución**: Reemplazar las 5 líneas manuales con una llamada a `_enter_crafting()`,
  que ya hace exactamente lo mismo pero SÍ llama `_consume_inputs()`.
- **Líneas afectadas**: 139-141
- **Antes**:
```gdscript
elif _building_has_all_inputs():
    phase = Phase.CRAFTING
    _craft_timer = 0.0
    if villager.workplace_ref:
        villager._target_pos = villager.workplace_ref.position
    _log("Materia prima lista → crafteando")
```
- **Después**:
```gdscript
elif _building_has_all_inputs():
    # FIX AUD-1: usar _enter_crafting() para consumir inputs (antes era gratis)
    _enter_crafting()
```

### FIX AUD-2 🔴 — _phase_pickup_input usaba stored en vez de get_available
- **Severidad**: MEDIA — Condición de carrera con múltiples crafters
- **Problema**: En `_phase_pickup_input()`, para calcular cuántos recursos tomar, se leía
  `_target_source.stored.get(inp_type, 0)` directamente. Pero todo el resto del sistema
  (`_find_source_for`, `_phase_walk_to_source`) usa `get_available()` que descuenta
  `reserved_supply`. Esto era inconsistente — si dos crafters llegaban al mismo tiempo,
  uno podía tomar recursos que el otro tenía reservados.
- **Solución**: Liberar la propia reserva ANTES de calcular disponibilidad, y luego usar
  `get_available()`. Como `get_available() = stored - reserved_supply`, tras liberar la nuestra,
  el valor refleja solo las reservas de otros crafters. Se cambió también la resta
  a `maxi(stored - taken, 0)` usando stored real.
- **Líneas afectadas**: 374-380
- **Antes**:
```gdscript
var available: int = _target_source.stored.get(inp_type, 0)
var taken: int = mini(mini(deficit, available), villager.max_carry)
_unreserve_supply()
if taken > 0:
    _target_source.stored[inp_type] = available - taken
```
- **Después**:
```gdscript
# FIX AUD-2: liberar reserva ANTES, luego usar get_available para respetar reservas ajenas
_unreserve_supply()
var available: int = _target_source.get_available(inp_type)
var taken: int = mini(mini(deficit, available), villager.max_carry)
if taken > 0:
    _target_source.stored[inp_type] = maxi(_target_source.stored.get(inp_type, 0) - taken, 0)
```

### FIX AUD-3 🔴 — _find_destination fallback costoso cuando caché vacía
- **Severidad**: MEDIA — Performance degradado
- **Problema**: `_find_destination()` usaba `if not _dest_cache.is_empty()` para decidir si
  usar la caché. Si `_rebuild_source_cache()` se ejecutó pero no encontró destinos válidos,
  `_dest_cache` quedaba como `[]` (vacío). La condición `not is_empty()` era `false`,
  así que CADA llamada a `_find_destination()` hacía el fallback costoso de iterar
  TODOS los `placed_buildings`. Esto anulaba el propósito del caché.
- **Solución**: Usar `_cache_built` (flag booleano) en vez del tamaño del array.
  Si el caché se construyó (aunque vacío), usar `_dest_cache` directamente.
- **Líneas afectadas**: 1004-1005
- **Antes**: `if not _dest_cache.is_empty():`
- **Después**: `if _cache_built:`

### FIX AUD-4 🟡 — _phase_idle llamaba _find_destination cada tick
- **Severidad**: BAJA — Performance innecesariamente alto
- **Problema**: La verificación de "¿apareció un destino?" en `_phase_idle()` se ejecutaba
  en CADA physics tick (~60/s). Combinado con AUD-3 (caché vacía = fallback), esto podía
  iterar `placed_buildings` 60 veces por segundo por cada crafter en IDLE.
- **Solución**: Throttle con `Engine.get_physics_frames() % 60 == 0` — verifica solo ~1 vez/segundo.
- **Líneas afectadas**: 647-657
- **Antes**: `if out_type != "" and villager.workplace_ref != null:`
- **Después**: `if out_type != "" and villager.workplace_ref != null and Engine.get_physics_frames() % 60 == 0:`

### FIX AUD-5 🟡 — _do_wander sin null guard
- **Severidad**: BAJA — Posible crash en edge case
- **Problema**: `_do_wander()` accedía directamente a `villager.workplace_ref.position` sin
  verificar null. Aunque los callers verifican antes, un helper debe ser defensivo por sí mismo.
- **Solución**: `if villager.workplace_ref == null: return` al inicio.
- **Líneas afectadas**: 683

### FIX AUD-6 🟡 — _unreserve_supply no verificaba active
- **Severidad**: BAJA — Contadores stale en edificios destruidos
- **Problema**: Si un edificio fuente se destruía/desactivaba mientras un crafter tenía una reserva,
  `_unreserve_supply()` seguía modificando `reserved_supply` en un edificio inactivo.
  Estos contadores nunca se limpiaban, quedando stale para siempre.
- **Solución**: Solo modificar `reserved_supply` si `_reserved_source.active` es true.
  Los campos internos (`_reserved_source`, `_reserved_type`, `_reserved_amount`) siempre se limpian.
- **Líneas afectadas**: 875-879
- **Antes**:
```gdscript
if _reserved_source != null and _reserved_type != "" and _reserved_amount > 0:
    var current: int = _reserved_source.reserved_supply.get(_reserved_type, 0)
    _reserved_source.reserved_supply[_reserved_type] = maxi(current - _reserved_amount, 0)
```
- **Después**:
```gdscript
if _reserved_source != null and _reserved_type != "" and _reserved_amount > 0:
    # FIX AUD-6: solo modificar reserved_supply si el edificio sigue activo
    if _reserved_source.active:
        var current: int = _reserved_source.reserved_supply.get(_reserved_type, 0)
        _reserved_source.reserved_supply[_reserved_type] = maxi(current - _reserved_amount, 0)
```

### Hallazgo #7 (No accionable) — Exceso de logging
- **Severidad**: INFO
- **Observación**: ~50 llamadas a `_log_critical()` construyen strings complejos con helpers
  como `_inv_str()`, `_building_stored_str()`. Las strings se construyen en el sitio de llamada
  (antes de entrar a la función). Sin embargo, como estas llamadas son por TRANSICIÓN de fase
  (no por tick), el impacto real es mínimo y no requiere cambios.

---

## Estructura de Fases del CrafterState

```
SEARCH ──→ WALK_TO_SOURCE ──→ PICKUP_INPUT ──→ WALK_TO_BUILDING ──→ DEPOSIT_INPUT
  ↑                                                                       │
  ├───────────────────────────────────────────────────────────────────────←─┘
  │
  ├──→ CRAFTING ──→ PICKUP_OUTPUT ──→ WALK_TO_DEST ──→ DELIVER_OUTPUT ──→ SEARCH
  │                       ↑
  └──→ IDLE ──────────────┘ (si aparece destino)
```

---

## Tags de Referencia

| Tag | Tipo | Resumen |
|---|---|---|
| FIX NEW-1 | Refactor | Caché de edificios invalidada cada ~5s |
| FIX NEW-2 | Refactor | `_enter_crafting()` centralizado |
| FIX NEW-3 | Refactor | Salida anticipada de IDLE |
| FIX NEW-4 | Refactor | Guard deliver_threshold ≥ 1 |
| FIX AUD-1 | Bug fix | enter() consumía inputs al craftear |
| FIX AUD-2 | Bug fix | Pickup respeta reservas ajenas |
| FIX AUD-3 | Performance | Caché destino usa _cache_built |
| FIX AUD-4 | Performance | IDLE throttlea _find_destination |
| FIX AUD-5 | Defensivo | _do_wander null guard |
| FIX AUD-6 | Defensivo | _unreserve_supply verifica active |
