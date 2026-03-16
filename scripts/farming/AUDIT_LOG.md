# AUDIT_LOG — scripts/farming/ + scripts/food/ + scripts/data/
**Fecha:** 2026-03-16 | **Archivos:** 10 | **Líneas:** ~2,130

## Fixes Aplicados
- **B-03**: Eliminados ~10 comentarios de fix/audit (PERF-F1, Bug #23, Bug #71, GAME-4, Bug #60, Bug #106, ESC-3)
- **B-04**: FarmVisuals._create_fence usa farm.size_x directo en vez de farm.get("size_x")

## Issues Documentados (no fixeados)
- **B-01 MEDIO**: FarmVisuals usa randf_range() — plantas "saltan" al actualizar visuals. Fix futuro: seed determinista.
- **B-02 MEDIO**: FoodManager dual storage desync — mitigado por resync con cooldown 5s. Known limitation.
- **B-05 BAJO**: FoodItem3D._spoil_days_left accedido externamente (priv pero sin getter).

## Patrones Validados
- CropDatabase + FoodDatabase3D como catálogos data-driven
- FarmManager batch tick diario + dirty flag visuals + LOD
- Rotación de cultivos Farthest Frontier style
- Sistema de reservas con timeout 30s
- FoodItem3D con sickness chance escalonada
