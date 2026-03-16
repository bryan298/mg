# 🐺 AUDIT LOG — scripts/enemies/

> **Última auditoría:** 2026-03-16
> **Archivos auditados:** 5 (~2,455 líneas)
> **Estado:** ✅ Todos los fixes aplicados

---

## 📁 Archivos Auditados

| Archivo | Líneas | Estado |
|---------|--------|--------|
| Wolf3D.gd | 792 | ✅ Fix B-02 |
| WolfManager3D.gd | 463 | ✅ OK |
| Bandit3D.gd | 607 | ✅ Fix B-01 |
| BanditManager3D.gd | 289 | ✅ Fix B-03 |
| helpers/WolfCombat.gd | 304 | ✅ OK |

---

## 🔧 Fixes Aplicados

### B-01 🔴 CRÍTICO — Empalizada destruida no actualizaba índice del BM
- **Archivo:** `Bandit3D.gd:598-602`
- **Problema:** Al destruir una empalizada, el bandido hacía `_bm.placed_buildings.erase(wall)` pero NO llamaba `_index_remove()`, dejando `_buildings_by_type["palisade"]` inconsistente con `placed_buildings`.
- **Fix:** Agregar `_bm._index_remove(wall)` antes del `erase`.

### B-02 🟡 MEDIO — `_update_village_center` no calculaba centro
- **Archivo:** `Wolf3D.gd:680-699`
- **Problema:** `if not b is Dictionary: continue` rechazaba TODOS los edificios (que son `BuildingInstance`, no `Dictionary`). `_village_center` nunca se calculaba → patrullaje inteligente hacia la aldea deshabilitado silenciosamente.
- **Fix:** Remover el check `b is Dictionary` y simplificar guards de acceso al BM.

### B-03 🟡 MEDIO — Bandidos muertos se perdían de la lista
- **Archivo:** `BanditManager3D.gd:204-218`
- **Problema:** Bandidos muertos con animación de muerte visible no se agregaban a la lista `alive` ni se liberaban → nodos huérfanos en el árbol.
- **Fix:** Mantener bandidos muertos visibles en la lista `keep` hasta que la animación termine (`visible == false`).

---

## ✅ Patrones Validados (NO reportar en futuras auditorías)

| Patrón | Ubicación | Razón |
|--------|-----------|-------|
| `_detect_prey_throttled` con cache 0.5s | Wolf3D | Optimización intencional |
| Staggered AI frames (cada 2 frames) | Bandit3D | Reducción de carga CPU |
| `Villager3D` sin import explícito | Wolf3D, WolfCombat | `class_name` es global en GDScript |
| `_find_palisade_blocking` retorna {} o BuildingInstance | Bandit3D | Funciona por compat legado |
| Wolf pool con cap de 10 | WolfManager3D | Diseño intencional anti-memory-leak |
| Guard doble muerte en lobos y bandidos | WolfCombat, Bandit3D | Protección correcta |
| Stuck detection cada 30s en Wolf3D | Wolf3D | Prevención de lobos trabados |
| Water avoidance con giro 90° | Wolf3D | Prevención de lobos en agua |

---

## 📏 Reglas para Futuras Auditorías

### NO reportar como issue:
1. **Items en "Patrones Validados"** — decisiones confirmadas
2. **Lints de WorkerState.gd** — pertenecen a otro módulo
3. **Materiales no cacheados en mesh procedurales** — solo al spawnear

### SÍ reportar como issue:
1. **Crashes observables** — null access, nodo freed
2. **Memory leaks** — nodos no liberados que crecen indefinidamente
3. **Inconsistencia de índices** — `_buildings_by_type` vs `placed_buildings`
4. **Features silenciosamente deshabilitadas** (como el B-02)
