---
description: ejecutar tests del juego con GUT
---

# /run-tests — Ejecutar Tests

## Comando Rápido
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | grep -E "(Scripts|Tests |Passing|Failing|Asserts|Time |---- )"
```

## Si falla algún test, detalles:
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | grep -E "(Failed|failed|---- |Summary|Scripts|Tests |Passing|Failing|Asserts)"
```

## Resultado Esperado
```
Scripts              27
Tests               360
Passing Tests       360
Asserts            1291
Time              ~4.2s
---- All tests passed! ----
```

## Notas
- Tests están en `test/unit/` (unitarios) y `test/integration/` (integración)
- Se ejecutan en modo `--headless` (sin ventana gráfica)
- Tests de UI/visual NO se pueden ejecutar headless (cámara, minimap, HUD, etc.)
- Si un test nuevo falla por archivo no encontrado, verificar la ruta con `find_by_name`
