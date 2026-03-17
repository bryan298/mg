---
description: reglas
---

# /reglas — Reglas del Proyecto Medieval Village 3D

## Reglas de Desarrollo

1. **GDScript 4 estricto** — Todo el código en GDScript para Godot 4.x
2. **Español en UI** — Nombres de edificios, notificaciones y UI en español
3. **Inglés en código** — Variables, funciones, class_name en inglés
4. **Tests obligatorios** — Toda feature nueva debe incluir tests (ver `/add-feature`)
5. **No romper tests** — Siempre correr `/run-tests` después de cambios

## Arquitectura

- **Helpers separados** — La lógica compleja se divide en helpers (VillagerDecision, VillagerWork, VillagerCombat, etc.)
- **States para IA** — Cada comportamiento del aldeano es un State que hereda de `VillagerState`
- **WorkerState base** — Jobs de recolección heredan de `WorkerState` (lumberjack, miner, forager)
- **Catálogos centrales** — BuildingData3D, FoodDatabase3D, CropDatabase, CombatData, JobRegistry
- **Services autoload** — Inyección de dependencias via `/root/Services`
- **ResourceManager** — Manejo de recursos, storage, building caps (instanciado por GameManager)

## Convenciones de Nombres

| Tipo | Ejemplo |
|:---|:---|
| Script de edificio | `BuildingData3D.gd` |
| Script de estado | `CharcoalBurnerState.gd` |
| Test unitario | `test/unit/test_charcoal_kiln.gd` |
| Test de integración | `test/integration/test_system_consistency.gd` |
| Helper de entidad | `scripts/entities/helpers/VillagerWork.gd` |
| Mock para tests | `test/helpers/mock_building_manager.gd` |

## Flujo de Trabajo

```
/add-feature  → Agregar contenido nuevo (edificios, mecánicas, recursos)
/fix-bug      → Corregir bugs con test de regresión
/run-tests    → Ejecutar suite completa de tests
```
