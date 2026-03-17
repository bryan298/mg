---
description: Agregar contenido nuevo al juego Medieval Village 3D (edificios, mecánicas, recursos, etc.)
---

# /add-feature — Agregar Contenido Nuevo

## Contexto del Proyecto
- **Motor**: Godot 4 (GDScript)
- **Ruta**: `/Users/programador/Documents/React/medieval_village3d`
- **Tests**: GUT (Godot Unit Test) en `test/unit/` y `test/integration/`
- **Scripts**: ~40+ scripts en `scripts/`
- **Arquitectura**: Helpers separados (VillagerDecision, VillagerWork, etc.), States para IA, BuildingData3D como catálogo central

## Archivos Clave Para Modificar

| Tipo de Feature | Archivos a tocar |
|:---|:---|
| **Nuevo edificio** | `scripts/buildings/BuildingData3D.gd` (CATALOG), `scripts/data/JobRegistry.gd` (si tiene worker) |
| **Nuevo recurso** | `scripts/autoload/ResourceManager.gd` (FOOD_TYPES si es comida, _building_accepts) |
| **Nuevo job/profesión** | `scripts/data/JobRegistry.gd`, crear `scripts/entities/states/<NombreState>.gd` |
| **Nuevo enemigo** | `scripts/enemies/`, datos en el script correspondiente |
| **Nuevo cultivo** | `scripts/farming/CropDatabase.gd` (CROPS dict) |
| **Nueva comida** | `scripts/data/FoodDatabase3D.gd` (FOODS dict) |
| **Nuevo arma/armadura** | `scripts/combat/CombatData.gd` (WEAPONS/ARMORS) |
| **Nuevo estado aldeano** | `scripts/entities/Villager3D.gd` (State enum), crear State class |

## Pasos

### 1. Entender el Feature
- Leer la descripción del feature que pide el usuario
- Identificar todos los sistemas que se deben tocar
- Planificar: qué archivos existentes se modifican y qué archivos nuevos se crean

### 2. Correr Tests ANTES del Cambio (baseline)
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | grep -E "(Scripts|Tests |Passing|Failing|Asserts|---- )"
```
- Guardar resultado como baseline: "X tests, Y passing antes del cambio"

### 3. Implementar el Feature
Seguir este orden:

#### 3a. Datos Primero (catálogos, constantes)
- Agregar entradas a los catálogos centrales: `BuildingData3D.CATALOG`, `CropDatabase.CROPS`, `FoodDatabase3D.FOODS`, `CombatData.WEAPONS`, etc.
- Cada nuevo dato debe seguir la estructura exacta de las entradas existentes

#### 3b. Lógica del Juego (states, managers)
- Si el feature necesita un State nuevo: crear en `scripts/entities/states/`
  - Seguir patrón de `WorkerState` (para jobs de recolección) o `CharcoalBurnerState` (para craft)
  - Los states DEBEN registrarse en `JobRegistry.create_work_state()` usando `preload()`
- Si necesita un Manager nuevo: crear en `scripts/` con el patrón existente
- Respetar la inyección de dependencias via `Services` autoload

#### 3c. Integración con Sistemas Existentes
- `ResourceManager._building_accepts()`: si el edificio almacena recursos que los aldeanos depositan
- `test_system_consistency.gd`: actualizar listas de exclusión si el edificio tiene storage interno
- `BuildingData3D.get_buildable()`: verificar que el edificio aparece (camp se excluye)

### 4. Correr Tests DESPUÉS de Implementar
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | grep -E "(Failed|failed|Scripts|Tests |Passing|Failing|Asserts|---- )"
```
- ✅ Si todos pasan: la implementación es compatible con el código existente
- ❌ Si fallan: los tests están detectando inconsistencias — arreglar antes de continuar
  - Errores típicos:
    - `test_building_storage_matches_building_accepts` → agregar a `work_buildings` exclusion list
    - `test_all_jobs_create_valid_state_class` → agregar nuevo job al mapping
    - `test_limited_buildings_have_max_count` → agregar edificio a lista `limited`
    - Compile errors → usar `preload()` en vez de class_name directo

### 5. Agregar Tests para el Feature Nuevo
- Crear archivo de test: `test/unit/test_<feature>.gd`
- Tests mínimos para un nuevo edificio:
  - Existe en catálogo
  - Nombre, icono, costo correctos
  - Storage/workers/max_count correctos
  - Job registrado (si tiene workers)
  - State script existe (si tiene job)
  - Receta de crafting (si transforma recursos)
  - Aparece en get_buildable()
  - Color definido
- Tests mínimos para un nuevo recurso:
  - Existe en los catálogos relevantes
  - Puede almacenarse en algún edificio
  - Serialización/deserialización funciona
- Tests mínimos para una nueva mecánica:
  - Constantes tienen valores válidos
  - Lógica central produce resultados correctos
  - Edge cases (valores 0, negativos, null)
  - Script existe y compila

### 6. Actualizar Tests de Integración
- Revisar `test/integration/test_system_consistency.gd`
- Agregar el nuevo contenido a las listas de verificación:
  - `work_buildings` (si es edificio de trabajo con storage interno)
  - `limited` (si tiene max_count)
  - `job_to_state` (si tiene un job nuevo)
  - `non_housing` (si no provee housing)

### 7. Verificación Final
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | grep -E "(Scripts|Tests |Passing|Failing|Asserts|Time |---- )"
```
- TODOS los tests deben pasar (viejos + nuevos)
- Reportar: "Antes: X tests → Ahora: Y tests, Z asserts, todo verde ✅"

### 8. Resumen
- Qué se agregó al juego
- Qué archivos se crearon/modificaron
- Cuántos tests nuevos se agregaron
- Estado final de la suite de tests
