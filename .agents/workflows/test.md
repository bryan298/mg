---
description: Ejecutar tests unitarios del juego Medieval Village 3D con GUT
---

# Ejecutar Tests con GUT

// turbo-all

## 1. Ejecutar TODOS los tests

```bash
/Applications/Godot.app/Contents/MacOS/Godot \
    --path /Users/programador/Documents/React/medieval_village3d \
    -d -s addons/gut/gut_cmdln.gd \
    -gexit \
    -glog=1 2>&1 | head -300
```

## 2. Analizar resultados

- Buscar la línea `= Run Summary =` al final del output
- **Passing Tests** muestra cuántos pasaron
- **Errors** muestra cuántos fallaron
- Si dice `---- All tests passed! ----` → todo bien
- Si hay failures, buscar líneas con `[Failed]` o `FAILED`

## 3. Si hay failures, corregir

- Los errores indican el archivo y línea exacta del test que falló
- El mensaje de assert explica qué se esperaba vs qué se obtuvo
- Corregir el test o el código fuente según corresponda
- Volver al paso 1 para verificar la corrección

## Archivos de test actuales

Los tests están en `test/unit/`:

| Archivo | Qué prueba |
|---------|------------|
| `test_villager_logic.gd` | Skills, inventario, schedule, necesidades, velocidad, serialización |
| `test_job_registry.gd` | Validación de jobs, herramientas, rutas de estados |
| `test_building_data.gd` | Catálogo de edificios, BuildingInstance, ConstructionSite |
| `test_crafter_logic.gd` | Recetas, supply, inputs/outputs, threshold, reserve |
| `test_construction_worker_decision.gd` | Construcción, WorkerState, VillagerFood, Decision, Movement, VillageData |
