---
description: fix bug
---

# Corregir Bug

Cuando el usuario reporta un bug, sigue estos pasos **siempre en español**:

## 1. Analizar el error
- Leer el stack trace completo si lo proporcionó
- Identificar el archivo y línea exacta del error
- Si incluye screenshot, analizar el contexto visual
- **NO asumir la causa** — primero leer el código real

## 2. Investigar la causa raíz (ANTES de tocar código)
- Abrir el archivo del error y entender el contexto
- **Rastrear el flujo COMPLETO**: desde quién llama la función hasta qué datos recibe
- Buscar si el problema viene de un cambio reciente
- **Verificar que los métodos que vas a usar existan** (grep el nombre del método)
- **Verificar que las condiciones van a funcionar** (ej: si usas distancia < 6.0, confirmar que el pathfinding llega a esa distancia)
- Si el fix depende de un método nuevo, **crearlo PRIMERO**

## 3. Aplicar el fix (UN solo cambio preciso)
- Corregir el problema en el archivo afectado
- **NO hacer cambios complejos innecesarios** — el fix más simple que resuelva el problema
- **SIEMPRE verificar efectos colaterales**: buscar con grep todos los usos de las funciones/variables modificadas
- Si el fix toca un enum, constante o tipo de dato, buscar TODOS los lugares que lo referencian
- **NO usar `load()` en runtime cuando puedes usar `preload()`**
- **NO usar checks de proximidad estrictos** para cosas que el pathfinding ya resolvió

## 4. Ejecutar tests (OBLIGATORIO después de cada fix)
// turbo
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1 2>&1 | tail -30
```
- Si algún test falla → el fix rompió algo, CORREGIR antes de continuar
- Si todos pasan → el fix es seguro

## 5. Agregar test para el bug corregido (cuando aplique)
- Si el bug es de lógica (recursos, estados, serialización), **crear un test que reproduzca el bug**
- El test debe FALLAR sin el fix y PASAR con el fix
- Agregar el test en `test/unit/` con el nombre: `test_[sistema]_[descripcion_del_bug].gd`
- Esto evita que el mismo bug regrese en el futuro (regresión)

## 6. Verificación cruzada (OBLIGATORIO)
- Buscar patrones similares al bug en otros archivos
- **Verificar que el fix no rompe otros flujos** — rastrear TODOS los callers
- Si tocas la orientación/rotación de un modelo, **confirmar la dirección nativa del modelo ANTES**
- Si creas un método helper, verificar que existe en la clase target
- **Listar los archivos afectados y confirmar que cada uno está correcto**

## 7. Probar mentalmente el flujo completo
- Trazar el flujo paso a paso: "El aldeano está en estado X → hace Y → llega a Z → ¿qué condición evalúa? → ¿es true o false? → ¿qué estado siguiente?"
- **Si una condición puede fallar por tolerancias** (distancias, timing), usar márgenes amplios
- Preguntarse: "¿Hay otro camino que el código puede tomar que saltaría mi fix?"

## 8. Responder en español
- Explicar qué causó el bug (causa raíz real, no síntoma)
- Qué se cambió para resolverlo (ser específico)
- Si hay algo pendiente, decirlo claramente
- **NO decir "debería funcionar"** — ser directo sobre lo que se hizo y por qué
- **Reportar resultado de los tests** (X/X passed)

## ERRORES A EVITAR (lecciones aprendidas)
- ❌ No crear métodos que dependen de otros métodos sin verificar que existan
- ❌ No usar radios de proximidad estrictos (6m) cuando el pathfinding tiene tolerancia mayor
- ❌ No cambiar rotaciones de modelos 3D sin saber la orientación nativa del modelo
- ❌ No iterar múltiples intentos (PI, PI/2, -PI/2) — investigar primero
- ❌ No agregar complejidad innecesaria (checks de proximidad redundantes cuando find_water_pos() ya envió al pozo)
- ❌ No hacer múltiples fixes en una sola sesión sin verificar cada uno
- ❌ No hacer un fix sin ejecutar los tests después