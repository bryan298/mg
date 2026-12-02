# legacy_reference: el juego viejo, solo para consultar

Acá está el código de Salmar tal como quedó el 1 de diciembre de 2026, el día del reinicio desde cero (commit `0f9ae7e` en `main`).

- **No se compila ni se carga:** `.gdignore` hace que Godot ignore esta carpeta. Si no lo hiciera, sus `class_name` chocarían con las del código nuevo.
- **Para qué sirve:** para consultar puntualmente cómo se resolvía algo (una regla, un texto, un número balanceado) antes de reescribirlo en el módulo nuevo. Nada se copia a ciegas.
- **Qué hay:**
  - `scripts/`, `scenes/`: el juego;
  - `gdextension/`, `bin/`: el C++ de las necesidades, que no se puede recompilar sin `godot-cpp`;
  - `test/`: las 519 pruebas GUT del juego viejo;
  - `tools/`: las sondas y la simulación de economía;
  - `docs/`: la auditoría del 30-nov y el plan de la guerra.
- **Qué quedó afuera, en uso:** `assets/` (modelos, texturas, sonidos, shaders), `tools/blender/` (el pipeline del arte), `docs/referencias/` y el devlog.
