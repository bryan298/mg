---
description: Leer el contexto completo del proyecto Medieval Village 3D antes de hacer cualquier cambio
---

# /contexto — Cargar contexto del proyecto Medieval Village 3D

## Objetivo
Cargar el mínimo necesario para entender el proyecto sin desperdiciar tokens. NO leas archivos completos a menos que sea necesario para la tarea.

## Pasos

### 1. Leer el documento de contexto (OBLIGATORIO)
// turbo
Lee el archivo `CONTEXTO.md` en la raíz del proyecto. Este archivo tiene la arquitectura, estructura, convenciones y estado actual del proyecto.

```
view_file /Users/programador/Documents/React/medieval_village3d/CONTEXTO.md
```

### 2. Verificar estado actual del proyecto (OBLIGATORIO)
// turbo
Ejecuta este comando para obtener un snapshot rápido del estado:

```bash
cd /Users/programador/Documents/React/medieval_village3d && echo "=== GDScript files ===" && find scripts/ -name "*.gd" | wc -l && echo "=== Tests ===" && find tests/ -name "*.gd" | wc -l && echo "=== Last 5 commits ===" && git log --oneline -5 2>/dev/null || echo "No git"
```

### 3. NO hagas nada más automáticamente
- NO leas archivos de código a menos que el usuario lo pida
- NO ejecutes tests ni el juego a menos que el usuario lo pida
- Responde: "✅ Contexto cargado. ¿Qué necesitas?"

---

## Reglas para ahorrar tokens

### ❌ NUNCA hagas esto:
- Leer archivos completos de 500+ líneas sin necesidad
- Usar `view_file` sin `StartLine`/`EndLine` en archivos grandes
- Hacer `grep` en todo el proyecto sin filtrar por extensión/directorio
- Ejecutar el juego con MCP solo para "verificar" — los logs son enormes
- Repetir información que ya está en CONTEXTO.md

### ✅ SIEMPRE haz esto:
- Usa `grep -n` primero para encontrar la línea exacta, luego `view_file` con rango
- Limita outputs: `| head -20`, `| tail -10`
- Para tests: `| tail -12` (solo el resumen)
- Para el juego (MCP): revisa `errors` primero, no el `output` completo
- Cuando modifiques código: verifica el flujo leyendo SOLO las líneas relevantes (±5 líneas del cambio)
- Cuando corras el juego: usa `res://scenes/Main.tscn` como escena (NO el menú)

### Tamaños de archivos grandes (evita leerlos completos):
- `HUD3D.gd` — ~1750 líneas (UI)
- `WorldGenerator3D.gd` — ~890 líneas (terreno)
- `Villager3D.gd` — ~660 líneas (aldeano principal)
- `BuildingVisuals.gd` — ~700 líneas (visuales edificios)
- `BuildingManager3D.gd` — ~340 líneas (gestión edificios)

### Comandos útiles rápidos:
```bash
# Tests (solo resumen)
godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | tail -12

# Buscar función específica
grep -n "func mi_funcion" scripts/ -r --include="*.gd"

# Ver warnings de compilación
godot --path /Users/programador/Documents/React/medieval_village3d --headless --script res://scripts/ARCHIVO.gd 2>&1 | grep "Error\|Warning"

# Ejecutar juego (escena de juego, NO menú)
# Usar MCP: mcp_godot_run_project con scene="res://scenes/Main.tscn"
```
