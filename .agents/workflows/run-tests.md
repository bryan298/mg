---
description: ejecutar tests del juego con GUT
---

# /run-tests — Ejecutar Tests

## Comando Rápido
// turbo
```bash
godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | tee /Users/programador/Documents/React/medieval_village3d/gut_result.txt
```

## Si falla algún test, ver resultados:
// turbo
```bash
cat /Users/programador/Documents/React/medieval_village3d/gut_result.txt
```

## Notas
- Tests están en `test/unit/` (unitarios) y `test/integration/` (integración)
- Se ejecutan en modo `--headless` (sin ventana gráfica)
- Tests de UI/visual NO se pueden ejecutar headless (cámara, minimap, HUD, etc.)
- Si un test nuevo falla por archivo no encontrado, verificar la ruta con `find_by_name`
- Godot está en `/opt/homebrew/bin/godot`
