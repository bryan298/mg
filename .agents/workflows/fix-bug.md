---
description: Corregir un bug en el juego Medieval Village 3D
---

## Paso 1 — Entender el Bug

- Leer la descripción del bug que da el usuario
- Clasificar el tipo: `crash`, `logic`, `visual`, `performance` o `signal`
- Clasificar la severidad: 🔴 Crítico, 🟡 Medio o 🟢 Menor

## Paso 2 — Localizar

- Buscar el script involucrado en `scripts/`
- Leer el script completo, no solo la línea del error
- Buscar referencias antes de tocar cualquier señal o autoload

## Paso 3 — Implementar el Fix

- Hacer el cambio mínimo necesario
- No tocar lógica no relacionada al bug
- Respetar el estilo del código existente

## Paso 4 — Verificar

- Correr la escena afectada y confirmar que el bug ya no ocurre
- Probar si el nodo es nulo, si la escena se recarga y si hay escenas relacionadas que se rompieron

## Paso 5 — Resumen

Entregar siempre al final:

- Qué causó el bug
- Qué se cambió y por qué
- Qué se verificó para confirmarlo
