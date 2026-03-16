# AUDIT_LOG — scripts/core/ + scripts/autoload/
**Fecha:** 2026-03-16 | **Archivos:** 11 | **Líneas:** ~2,300

## Fixes Aplicados

### B-01 — Pilas duplicadas Main+SaveManager → unificadas
- `Main.gd`: `_create_pile` → `create_pile` (público)
- `SaveManager.gd`: `_restore_resource_piles` ahora llama `Main.create_pile()`
- **Eliminadas ~70 líneas** duplicadas de model_paths, scale_map, fallback_colors

### B-02 — Autosave timer escalado por Engine.time_scale
- `SaveManager.gd`: `_autosave_timer -= delta` → usa `real_delta` (delta / time_scale)
- Antes: en x5, autosave cada 2 min reales. Ahora: siempre cada 10 min reales.

### B-03 — Bandidos no trackeados por EntityTracker
- `EntityTracker.gd`: agregado `bandits` al spatial hash
- Detección O(1) ahora funciona para bandidos además de villagers/wolves/deer

### B-04 — Limpieza de comentarios
- Eliminados ~24 comentarios de fix/audit en 7 archivos

## Patrones Validados (sin cambios)
- ServiceLocator con invalidación automática al cambiar escena
- Spatial hash incremental con cleanup cada 10 ciclos
- Save versionado con migración automática
- ResourceManager desacoplado como RefCounted helper
- UITheme con StyleBoxes pre-creados reutilizables
- LoadingOverlay procedural sin dependencias externas

## Reglas
- `create_pile()` en Main.gd es la ÚNICA fuente de verdad para pilas
- Autosave timer SIEMPRE usa real_delta
- Nuevas entidades deben agregarse al EntityTracker
