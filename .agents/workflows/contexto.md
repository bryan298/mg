---
description: Leer el contexto completo del proyecto Medieval Village 3D antes de hacer cualquier cambio
---

# /contexto — Contexto del Proyecto

## Instrucción

Leer el archivo `CONTEXTO.md` en la **raíz del proyecto** para obtener el contexto completo:

// turbo
```bash
cat /Users/programador/Documents/React/medieval_village3d/CONTEXTO.md
```

> **⚠️ IMPORTANTE**: El documento completo está en `CONTEXTO.md` en la raíz del proyecto porque excede el límite de 12,000 caracteres de los workflows. Este workflow solo es un puntero.

## Contenido del CONTEXTO.md

El archivo cubre:
1. Resumen ejecutivo y escala del proyecto (~120 scripts, ~35K LOC)
2. Estructura completa de carpetas y archivos
3. Autoloads y patrón Services (inyección de dependencias)
4. Arquitectura de IA de aldeanos (helpers + 27 estados)
5. Sistema de construcción (catálogo, fases, visuales procedurales, ConstructionManager)
6. Generación procedural del mundo — Archipiélago de 5 islas (IslandGenerator)
7. Perfil costero: Beach → Reef shelf → Drop-off
8. Sistema de estaciones visuales (SeasonVisuals + stylized_foliage shader)
9. Sistema de arrecife costero (SeabedDecoration: corales, rocas, algas)
10. Sistema de océano (OceanManager + OceanWaves + IslandWaveManager con 120 olas)
11. Sistema de recursos y cadenas de producción
12. Fauna silvestre (ciervos, lobos, bandidos)
13. Sistema de combate (AlarmSystem, ThreatManager, CombatData)
14. Controles, cámara RTS y LordMode
15. Sistema de agricultura
16. Interfaz de usuario (HUD descompuesto en 8 helpers)
17. Patrones de optimización y rendimiento
18. Save/Load y serialización
19. Testing con GUT
20. Convenciones de código y patrones
21. Orden de inicialización de Main.gd (21 pasos)
22. Roadmap futuro
23. Quick reference de archivos importantes (~30 archivos)
