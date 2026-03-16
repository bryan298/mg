# 🏗️ AUDIT LOG — scripts/buildings/

> **Última auditoría:** 2026-03-16
> **Archivos auditados:** 13 (~5,100 líneas)
> **Estado:** ✅ Todos los fixes aplicados

---

## 📁 Archivos Auditados

| Archivo | Líneas | Estado |
|---------|--------|--------|
| BuildingManager3D.gd | 564 | ✅ OK |
| BuildingData3D.gd | 101 | ✅ OK |
| BuildingInstance.gd | 100 | ✅ OK |
| BuildingQueries.gd | 128 | ✅ OK |
| BuildingVisuals.gd | 610 | ✅ OK |
| ConstructionManager.gd | 602 | ✅ Fix L-05 |
| ConstructionSite.gd | 105 | ✅ OK |
| BuildingSerializer.gd | 206 | ✅ Revisado (B-02 descartado) |
| BuildingProgressUI.gd | 189 | ✅ OK |
| BuildPlacement.gd | 400 | ✅ Fix B-01 |
| RoadPlacement.gd | 1128 | ✅ Fix B-03 |
| PlotPlacement.gd | 523 | ✅ Fix O-03 |
| PlotVisuals.gd | 264 | ✅ OK |

---

## 🔧 Fixes Aplicados

### B-01 🔴 CRÍTICO — Null check en `BuildPlacement._confirm_placement`
- **Archivo:** `BuildPlacement.gd:362`
- **Problema:** `place_blueprint()` retorna `null` cuando se alcanza `max_count`. El código hacía `.is_empty()` sobre `null` → crash.
- **Fix:** Agregar `if not site or site.is_empty():`

### B-03 🟡 MEDIO — `delete_road` no limpiaba BuildingInstance del BM
- **Archivo:** `RoadPlacement.gd:841-860`
- **Problema:** Al eliminar un camino, solo se quitaba de `placed_roads` y se destruía el nodo visual, pero el `BuildingInstance` tipo "road" quedaba huérfano en `placed_buildings`.
- **Fix:** Buscar y eliminar el `BuildingInstance` correspondiente del BM. También llamar `_rebuild_road_grid()`.

### L-05 🟡 MEDIO — Timer de retry capturaba building demolido
- **Archivo:** `ConstructionManager.gd:557-571`
- **Problema:** Timer de 30s capturaba un `BuildingInstance` (RefCounted) en closure. Si ese edificio era demolido antes del timeout, `retry_building.active` seguía accesible pero el edificio ya no existía en `placed_buildings`.
- **Fix:** Agregar `retry_building in bm.placed_buildings` al check.

### O-03 🟡 MEDIO — PlotPlacement regeneraba preview cada frame
- **Archivo:** `PlotPlacement.gd:106-115`
- **Problema:** `_process()` destruía y recreaba TODOS los hijos de `_preview` cada frame, causando GC pressure innecesario.
- **Fix:** Agregar `_last_mouse_pos` cache. Solo regenera si el mouse se movió > 0.5 unidades. Reset en `cancel()`.

---

## ❌ Descartados (No eran bugs)

### B-02 — `BuildingSerializer.deserialize` indentación elif
- **Evaluación inicial:** Parecía que el `elif site.construction_state == "building"` estaba mal indentado.
- **Conclusión:** La indentación ya era correcta. `if A: ... elif B:` evalúa B cuando A es false. No hay dead code.

---

## ✅ Patrones Validados (NO reportar en futuras auditorías)

| Patrón | Ubicación | Razón |
|--------|-----------|-------|
| `_process` con early return | BuildPlacement, RoadPlacement, PlotPlacement | O(1) check, no amerita `set_process()` |
| `StandardMaterial3D.new()` en funciones de mesh | BuildingVisuals `make_farmhouse/barracks` | Solo se crean al colocar edificio (infrecuente) |
| `"road"` como string magic | Múltiples archivos | Consistente, sin typos, funcional |
| `get_all_buildings()` crea array cada vez | BuildingQueries | Solo en click del jugador |
| Catálogo como const Dictionary | BuildingData3D | Adecuado para el alcance actual |
| `get_building_at` O(n) | BuildingQueries | Solo en click del jugador |

---

## 📏 Reglas para Futuras Auditorías de buildings/

### NO reportar como issue:
1. **Items listados en la tabla "Patrones Validados"** — son decisiones de diseño confirmadas
2. **Lint warnings de WorkerState.gd** — son de otro módulo, ya documentados en entities/AUDIT_LOG.md
3. **Sugerencias de features** — van en un backlog separado, no como bugs
4. **Materiales no cacheados en funciones estáticas** — a menos que se llamen cada frame

### SÍ reportar como issue:
1. **Crashes observables** — null access, array out of bounds
2. **Memory leaks** — nodos no liberados, timers huérfanos
3. **Inconsistencia de datos** — recursos perdidos, buildings fantasma
4. **Código nuevo** no cubierto por esta auditoría
