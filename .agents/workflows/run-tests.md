---
description: ejecutar tests del juego con GUT
---

# /run-tests — Ejecutar Tests

## Comando Rápido
// turbo
```bash
cmd /c ""C:\Users\bryan\Downloads\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe" --path "c:\Users\bryan\Documents\My Games\mg" --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1" > "c:\Users\bryan\Documents\My Games\mg\gut_result.txt" 2>&1 && Get-Content "c:\Users\bryan\Documents\My Games\mg\gut_result.txt" -Raw
```

## Si falla algún test, detalles:
// turbo
```bash
Get-Content "c:\Users\bryan\Documents\My Games\mg\gut_result.txt" -Raw
```

## Resultado Esperado
```
Scripts              33
Tests               438
Passing Tests       438
Asserts            1461
Time              ~4.3s
---- All tests passed! ----
```

## Notas
- Tests están en `test/unit/` (unitarios) y `test/integration/` (integración)
- Se ejecutan en modo `--headless` (sin ventana gráfica)
- Tests de UI/visual NO se pueden ejecutar headless (cámara, minimap, HUD, etc.)
- Si un test nuevo falla por archivo no encontrado, verificar la ruta con `find_by_name`
