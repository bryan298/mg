# AUDIT_LOG — scripts/autoload/
**Fecha:** 2026-03-16 | **Archivos:** 7 | **Líneas:** ~1,490

## Fixes Aplicados
- **B-01**: SaveManager._restore_resource_piles → reutiliza Main.create_pile()
- **B-02**: SaveManager autosave timer usa real_delta (no escalado por time_scale)
- **B-04**: Limpieza de ~18 comentarios de fix en GameManager3D, SaveManager, EventLog, ResourceManager

## Sin Issues
- Services.gd, LoadingOverlay.gd, UITheme.gd: código limpio, sin bugs.

## Reglas
- Autoloads no deben duplicar lógica que existe en nodos de Main
- Timers que deben ser "tiempo real" necesitan dividir delta por Engine.time_scale
