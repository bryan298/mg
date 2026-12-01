# Salmar: Los Faros de la Bruma (Godot 4.7.2)

City-builder medieval de supervivencia al estilo Manor Lords / Farthest Frontier, con historia (los faros, la sal-de-luz, Nerea) y guerra por regiones. Repo `bryan298/mg`, rama `main`.

**Leer primero:** `.claude/memoria/README.md`. Tiene el estado y el pedido abierto del usuario: **rehacer TODO el arte en el estilo de `docs/referencias/`; de lo actual solo quedan las casas, con un pulido.**

## Documentos
- **`docs/SALMAR_GDD.txt`:** la biblia de diseño (GDD v1, 30-nov-2026).
- **`docs/referencias/`:** el estilo visual que pidió el usuario (1-dic).
- **`SALMAR_DEVLOG.md`:** qué se hizo, cómo se verificó y por qué. Cada pieza nueva se anota ahí.
- **`SALMAR_GUERRA.md`:** regiones, ejército, señor rival y guerra (fases 1 a 3 hechas, la 4 pendiente).
- **`AUDITORIA-2026-11-30.md`:** la auditoría de errores.

## Reglas del usuario (no negociables)
- **Commits y push:** solo cuando el usuario lo pide.
  - Push: `git push origin main`. El repo tiene un helper de credenciales propio con `gh auth token --user bryan298`.
  - La cuenta activa de gh es SIEMPRE COHORSIL (su trabajo): no cerrarla ni cambiarla.
- **Bases de datos de Cohorsil:** solo lectura (regla global de la máquina). Este juego no las usa.
- **Sonido:** el juego está silenciado (`GraphicsConfig.MUTE_ALL = true`) hasta que el usuario lo pida.
- **El editor de Godot:** no cerrar ni tocar `/Applications/Godot.app` del usuario. Para las pruebas se usa la copia de Herramientas.
- **Partidas guardadas:**
  - las sondas guardan solo en la **ranura 9** y nunca borran las del usuario;
  - el Legado de las sondas va a `user://legado_sonda.json`.
- **Forma de trabajo:** desarrollo continuo ("no pares"), una pieza por vez, terminada y verificada en el juego con sondas, con tests GUT y anotada en el devlog.
  - Antes de agregar algo, buscar si ya existe.
  - Nada de arte provisorio.
- **Descargas:** descargar archivos de afuera requiere el permiso del usuario, indicando nombre, fuente y tamaño.
- **Idioma:** responder en español.

## Herramientas
```bash
G=~/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot   # Godot 4.7.2, copia para sondas
cd ~/Documents/React/medieval_village3d
$G --headless --path . -s tools/sondas/compilar_todo.gd                  # COMPILADOS=N FALLAS=0
$G --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gexit   # suite GUT (488 al 1-dic)
$G --headless --editor --quit                                             # registrar class_name nuevos
mkdir -p /tmp/salmar_sondas && $G --audio-driver Dummy --path . --resolution 1600x900 -s tools/sondas/sonda_aldeanos_cerca.gd > /tmp/salmar_sondas/log.txt 2>&1
```
- **Sondas (`tools/sondas/`):**
  - son scripts `extends SceneTree` que arrancan `Main.tscn` y guardan capturas en `/tmp/salmar_sondas/`;
  - en `_shot`, `RenderingServer.force_draw(true, 0.0)` antes de leer el viewport;
  - siempre `--audio-driver Dummy`.
- **Cámara en las sondas:** los árboles tapan, así que `rig._zoom_target` de 40 o más, o `TreeManager.clear_area` (solo en la sonda).
- **Fundación del rival:** `RivalLord` se funda al final de `Main._ready`. Las sondas esperan a `RivalLord.current.active`.
- **macOS:** no tiene `timeout`. Un `cat > archivo` sin heredoc cuelga el comando.
- **Blender:** `/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/blender/<script>.py -- <salida>`. Pipeline propio en `tools/blender/`.
- **Recortar capturas:** `Blender -b --python tools/sondas/recorte.py -- src out x0 y0 x1 y1 escala`.

## Arquitectura (lo que no se ve leyendo un archivo)
- **Sistemas de partida:** usan `static var current` y helpers estáticos. Main.gd crea cada nodo nuevo. Para guardarlo, se agrega a LAS DOS listas de `SaveManager`. El orden de carga importa: "regiones" antes de "rival".
- **Reglas puras y estáticas:** con tests en `test/unit/test_salmar_*.gd`. La escena solo aplica lo que deciden.
- **Interfaz:** `UIStyle` (madera, bronce y pergamino) y `UITheme` global. Teclas: M regiones, J ejército, G estandarte, B alarma.
- **Personajes:**
  - **Modelos:** `villager_salmar.glb` (rig Mixamo, 7 animaciones) y `aldeana_salmar.glb`, que se van a reemplazar.
  - **Ropa:** `VillagerOutfit` tiñe por nombre de material.
  - **Orientación:** **los modelos miran a +Z**. Se giran con `rotation.y = atan2(dir.x, dir.z)`, nunca con `look_at`. `Army.facing_of(n)` da el frente para el flanco.
- **Guerra:**
  - `IslandRegions`: regiones e influencia;
  - `Army`: compañías y moral;
  - `RivalLord`: la aldea rival y sus reclamos;
  - `RivalUnit`: su gente y sus soldados.
  - En paz, los soldados rivales NO están en `enemy_soldiers` (`RivalLord.set_war`).
- **Colores de bando:** Salmar va de glasto (azul) y el rival de granate.
- **`LordMode.gd`:** el avatar del señor (el "Rey" de las referencias).
