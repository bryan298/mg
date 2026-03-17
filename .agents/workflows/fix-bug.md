---
description: Corregir un bug en el juego Medieval Village 3D
---

# /fix-bug — Corregir un Bug

## Contexto del Proyecto
- **Motor**: Godot 4 (GDScript)
- **Ruta**: `/Users/programador/Documents/React/medieval_village3d`
- **Tests**: GUT (Godot Unit Test) en `test/unit/` y `test/integration/`

## Pasos

### 1. Entender el Bug
- Leer la descripción del bug que da el usuario
- Identificar qué script(s) están involucrados
- Verificar si hay tests existentes que cubren esa área

### 2. Reproducir / Localizar
- Buscar el código fuente relevante en `scripts/`
- Leer los scripts involucrados para entender la lógica
- Identificar la causa raíz del bug

### 3. Correr Tests ANTES del Fix
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | grep -E "(passed|failed|Tests |Passing|Failing|---- )"
```
- Documentar el estado: cuántos tests pasan actualmente
- Si hay tests que ya fallan, anotarlos como pre-existentes

### 4. Implementar el Fix
- Hacer el cambio mínimo necesario para corregir el bug
- NO cambiar lógica no relacionada al bug
- Respetar el estilo del código existente (GDScript, nombres en español para UI)

### 5. Correr Tests DESPUÉS del Fix
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | grep -E "(passed|failed|Tests |Passing|Failing|---- )"
```
- ✅ Si todos pasan: el fix no rompió nada existente
- ❌ Si alguno falla: revisar si el fix causó una regresión y corregir

### 6. Agregar Test de Regresión
- Crear un test que **hubiera detectado el bug** antes del fix
- Ubicar el test en `test/unit/test_<módulo>.gd`
- El test debe fallar con el código viejo y pasar con el fix

### 7. Verificación Final
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | grep -E "(passed|failed|Tests |Passing|Failing|Asserts|---- )"
```
- Todos los tests deben pasar incluyendo el nuevo test de regresión
- Reportar: tests antes vs tests después

### 8. Resumen
- Explicar qué causó el bug
- Qué se cambió para arreglarlo
- Qué test se agregó para evitar que vuelva a ocurrir
