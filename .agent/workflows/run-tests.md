---
description: ejecutar tests del juego con GUT
---

# Ejecutar Tests con GUT

// turbo-all

## 1. Ejecutar TODOS los tests (unit + integration)

```bash
/Applications/Godot.app/Contents/MacOS/Godot \
    --path /Users/programador/Documents/React/medieval_village3d \
    -d -s addons/gut/gut_cmdln.gd \
    -gexit \
    -glog=1 2>&1 | head -200
```

## 2. Analizar resultados

- Si hay tests que fallan, leer los mensajes de error
- Buscar líneas con `[Failed]` o `FAILED`
- Los tests que pasan muestran `[Passed]`

## 3. Si hay failures, abrir el archivo del test y corregir

- Los errores indican la línea exacta del test que falló
- El mensaje de assert explica qué se esperaba vs qué se obtuvo
