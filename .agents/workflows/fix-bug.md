---
description: Corregir un bug reportado por el usuario con el error de Godot
---

# Corregir Bug

Cuando el usuario reporta un bug, sigue estos pasos **siempre en español**:

## 1. Analizar el error
- Leer el stack trace completo si lo proporcionó
- Identificar el archivo y línea exacta del error
- Si incluye screenshot, analizar el contexto visual

## 2. Investigar la causa raíz
- Abrir el archivo del error y entender el contexto
- Buscar si el problema viene de un cambio reciente (refactoring de Dictionary→clase tipada, enum desincronizado, deserialización JSON float→int, etc.)
- Rastrear el flujo completo: quién llama a esa función y qué datos le pasa

## 3. Aplicar el fix
- Corregir el problema en el archivo afectado
- **SIEMPRE verificar efectos colaterales**: buscar con grep todos los usos de las funciones/variables modificadas
- Si el fix toca un enum, constante o tipo de dato, buscar TODOS los lugares que lo referencian

## 4. Verificación cruzada
- Buscar patrones similares al bug en otros archivos (ej: si el bug era float vs int en un Dictionary, buscar el mismo patrón en otros managers)
- Confirmar que no se rompió nada listando los archivos afectados

## 5. Responder en español
- Explicar qué causó el bug
- Qué se cambió para resolverlo
- Si hay algo pendiente (ej: recompilar GDExtension)
