# Salmar: Los Faros de la Bruma (Godot 4.7.2)

City-builder medieval de supervivencia al estilo Manor Lords / Farthest Frontier, con historia (los faros, la sal-de-luz, Nerea). Repo `bryan298/mg`.

## REINICIO DESDE CERO (2-dic-2026)
- **Ramas:** el juego se reescribe en la rama `reinicio`. El juego viejo está en `main` (commit `0f9ae7e`) y en la carpeta `legacy_reference/`, que Godot ignora (`.gdignore`). Esa carpeta es solo para consultar.
- **Leer primero:**
  - `docs/ARQUITECTURA.md`: reglas, estructura y orden de los módulos;
  - `.claude/memoria/README.md`: dónde quedamos y las reglas de trabajo (actualizado al pasar a Windows, 3-dic);
  - `SALMAR_DEVLOG.md`: qué se hizo y cómo se verificó; al final, "Lo que sigue": el próximo paso;
  - `docs/ALDEANOS.md`: la hoja de ruta de la gente y la economía (sección 5, la tabla de pasos con ✔ en lo hecho) y el diseño de cada paso (5.1 en adelante): de ahí sale qué hacer y en qué orden;
  - `docs/SALMAR_GDD.txt`: el diseño del juego entero.
- **Qué se conserva:** `assets/` (modelos, texturas, sonidos, shaders viejos), `tools/blender/` (el pipeline del arte) y `docs/referencias/` (el estilo visual pedido por el usuario).
- **Pedido del usuario:**
  - "buenos gráficos desde el inicio";
  - IA de aldeanos, enemigos y lobos bien pulida;
  - cinemáticas en el inicio;
  - cada mecánica probada, sin bugs;
  - estilo Manor Lords y Farthest Frontier;
  - si hace falta, mejores modelos o animaciones.

## Reglas del usuario (no negociables)
- **Commits y push:** solo cuando el usuario lo pide.
  - Push: `git push origin <rama>`. El repo tiene un helper de credenciales propio con `gh auth token --user bryan298`.
  - La cuenta activa de gh es SIEMPRE COHORSIL (su trabajo): no cerrarla ni cambiarla.
- **Bases de datos de Cohorsil:** solo lectura (regla global de la máquina). Este juego no las usa.
- **Sonido:** el juego va silenciado hasta que el usuario lo pida (cuando llegue el audio, nace muteado).
- **El editor de Godot:** no cerrar ni tocar `/Applications/Godot.app` del usuario. Para las pruebas se usa la copia de Herramientas.
- **Forma de trabajo:** un módulo por vez, terminado antes de seguir:
  - pruebas GUT;
  - una sonda con fotos;
  - FPS a ×1;
  - anotado en el devlog.
  - Nada de arte provisorio.
- **Descargas:** descargar archivos de afuera requiere el permiso del usuario, indicando nombre, fuente y tamaño.
- **Idioma:** responder en español.

## Herramientas
En la PC con Windows (desde el 3-dic): Godot 4.7.2 y Blender de la PC; los comandos son los mismos con su ruta
(`Godot_v4.7.2.exe --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/<sonda>.gd -- semilla=1234`;
`blender -b --python tools/blender/<script>.py -- <carpeta_salida> ...`). `tools/sondas/regresion.sh` es de bash
(Git Bash). La lista de sondas y cómo cerrar un paso está en `.claude/memoria/README.md`. En la Mac:
```bash
G=~/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot   # Godot 4.7.2, copia para sondas
cd ~/Documents/React/medieval_village3d
$G --headless --editor --quit                                             # registrar class_name nuevos
$G --headless --path . -s tools/sondas/compilar_todo.gd                  # COMPILADOS=N FALLAS=0 (src, test, sondas)
tools/pruebas.sh                                                          # las pruebas (GUT) en paralelo: las 773 en ~25 s; `tools/pruebas.sh lobos caza` corre solo esas
tools/sondas/anio.sh                                                      # el año emulado, 4 semillas, con paso fijo: 2 min y repetible (docs/ALDEANOS.md 5.26)
tools/sondas/aldea.sh 84 muestra:77 aldea:1234                            # la aldea entera, años (5.25)
tools/sondas/lote.sh                                                      # el lote de cierre: pruebas, todas las sondas (las convertidas con paso fijo; RELOJ=1 todas con reloj), regresión y rendimiento
tools/sondas/sondas_fijo.sh entierro lobos                               # sondas a tiempo de juego (paso fijo, de a 4): 59 convertidas, RELOJ=1 con reloj (docs/ALDEANOS.md 5.29)
SALMAR_TMP=/tmp/salmar_ag1 SALMAR_AGENTE=ag1_ tools/sondas/aldea.sh 56 muestra:314   # en paralelo con otros (agentes): cada uno con su carpeta y su prefijo
$G --audio-driver Dummy --resolution 1600x900 --path . -s tools/sondas/sonda_mundo.gd -- semilla=4242
$G --debug-navigation ... -s tools/sondas/sonda_navegacion.gd             # dibuja el navmesh
```
- **Sondas (`tools/sondas/`):**
  - son scripts `extends SceneTree` que abren `src/main/main.tscn` con `change_scene_to_file` y guardan fotos en `/tmp/salmar_sondas/reinicio/`;
  - **no nombran tipos del juego ni autoloads**: el script se compila antes de que existan `Clock`, `Events` y `Game`, y la clase nombrada queda rota toda la ejecución. Se usan variables sin tipo y `root.get_node("/root/Game")`;
  - en `_shot`, `RenderingServer.force_draw(true, 0.0)`;
  - siempre `--audio-driver Dummy`;
  - la semilla de la isla va como `-- semilla=N`.
- **Juntar fotos:** `Blender -b --python tools/sondas/hoja.py -- salida.png columnas f1 f2…`. Recortar: `tools/sondas/recorte.py`.
- **macOS:** no tiene `timeout`. Un `cat > archivo` sin heredoc cuelga el comando.
- **Blender:** `/Applications/Blender.app/Contents/MacOS/Blender -b --python tools/blender/<script>.py -- <salida>`.

## Arquitectura nueva (resumen; detalle en docs/ARQUITECTURA.md)
- **Autoloads:**
  - `Clock` (clase `GameClock`): hora, día, estación y velocidad con `Engine.time_scale`;
  - `Events`: bus de señales;
  - `Game`: registro de lo vivo (`terrain`, `world`, `camera`, `seed`).
- **Mundo (`src/world/`):** lógica pura con tests y nodos que solo dibujan.
  - `IslandGenerator` → `TerrainData` → `TerrainView` (trozos de 64 m más `HeightMapShape3D`);
  - `Water`;
  - `Atmosphere` (sol, luna, cielo, niebla, SSAO, AgX);
  - `VegetationPlanner` → `VegetationView` (MultiMesh por trozo) y `GrassView`.
- **Cámara:** `RtsCamera` (`src/camera/`), con tilt-shift por zoom.
- **Navegación:** `NavBuilder` (`src/nav/`), con teselas de 128 m horneadas en hilos. Se hornea la tesela más el borde y `border_size` lo saca; si no, quedan franjas sin piso.
- **Orientación:** los modelos miran a +Z. Se giran con `rotation.y = atan2(dir.x, dir.z)`, nunca con `look_at`.
