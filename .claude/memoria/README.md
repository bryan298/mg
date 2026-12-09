# Memoria de Salmar: dónde quedamos

Actualizado el 9 de diciembre de 2026 (noche; antes, el 4 de diciembre a la mañana), en la Mac, con la siembra terminada (parte 3: arte e interfaz con las referencias del usuario). Empezar por acá en cada sesión nueva (y leer `../../CLAUDE.md`, `../../docs/ARQUITECTURA.md`, `../../docs/ALDEANOS.md` y el final de `../../SALMAR_DEVLOG.md`, sección "Lo que sigue").

## ESTADO AL 9-DIC (noche): la auditoría número 1, cerrada
- Rama `reinicio`. Lo último: las 15 fases de la auditoría de Gemini, verificadas y arregladas (`docs/AUDITORIA_GEMINI.md`;
  detalle en `SALMAR_DEVLOG.md`, 8 y 9-dic). Las reglas nuevas del invierno, en `docs/ALDEANOS.md` 5.58.
- Medición al cierre (`tools/sondas/aldea.sh 84 muestra:77 muestra:314 muestra:1234 muestra:4242`): 143 personas y
  22 muertes (antes de la auditoría de la fase 13: 118 y 55). Historia en `docs/POR_MEDIR.md`.
- Pendiente: E-02 a E-06 del jugador emulado; R-06, la espera de la curandera y el margen de trabajo de R-08 (decisiones
  del usuario); separar en una corrida cuánto de la baja de gente es R-08 y cuánto las granjas de más del jugador emulado.
- Lo de abajo (4-dic) es historia: sirve para las reglas y las herramientas, no para saber dónde estamos.

## ESTADO AL 4-DIC (mañana): seguir desde acá
- **Rama `reinicio`.** Hecho y verificado: 8.1, 9.1–9.3, 8.2 con su arte, 11a–11d, 10a–10c (el pozo y el granero, con su arte), **11e el saladero** (con su arte) y **la siembra (11f) entera**: el análisis con las 16 decisiones (`docs/SIEMBRA.md`), la lógica pura (`Farming`, `FieldSoil`, `Fields`, `CROPS`), la granja con los campos en la simulación y, con las siete referencias del usuario (`docs/referencias/fase11/siembra_*.jpg`), el arte y la interfaz: la granja (J) con su obra y sus pilas, los campos y cultivos por celda con el clima (`FieldsView`, `crop.gdshader`, `salmar_cultivos.py`), trazar campos (C, `FieldTool`), el panel del campo (`FieldCard`: rotación, línea del año, rinde con su porqué, «Cosechar ya»), la granja con sus semillas, avisos con ícono y los gestos del campo en los 6 modelos. 396 pruebas, 25 sondas bien, partida de 8 días bien, regresión 0/14, 120 FPS. Commits locales sin push hasta `6cbbb41`.
- **Lo próximo, con el usuario:**
  1. **Pasar el primer invierno (paso 11).** Los años emulados muestran que la siembra alimenta (nadie de hambre) pero todos mueren de frío: en todo el año no se parte leña (sin peones para talar lo marcado, la zona del leñador agotada, la leñera que cede ante una obra trabada). Decidirlo con el usuario.
- **Las sondas** (`tools/sondas/*.gd`, se corren con `Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/<sonda>.gd -- semilla=1234`): sonda_granja, sonda_campos, sonda_campo_ui, sonda_trabajo_campo, sonda_saladero, sonda_granero, sonda_mudanza, sonda_interfaz, sonda_despensa, sonda_sal, sonda_pudre, sonda_pesca, sonda_guardado, sonda_lena, sonda_noche_choza, sonda_carga, sonda_frio, sonda_campamento, sonda_gente, sonda_puestos, sonda_choza, sonda_cosecha, sonda_obra, sonda_plaza, sonda_carta; `partida_emulada.gd -- semilla=1234 dias=8 velocidad=30`; `regresion.sh`; `sonda_rendimiento.gd`. Una clase nueva (`class_name`) necesita `Godot --path . --headless --import` antes de correr las pruebas.
- **Las fotos de las sondas** van a `_fotos() + "/salmar_sondas/..."`: `/tmp` en la Mac y `%TEMP%` en Windows. Godot en Windows no puede escribir en `/tmp/...`.
- **En Windows:** Godot 4.7.2 para pruebas en `C:/Users/bryan/Documents/herramientas_salmar/Godot_v4.7.2-stable_win64_console.exe`. El editor de Windows reescribe los `.import` (finales de línea, y "detect 3D" pasa tres texturas `piel Color base` a VRAM) y `project.godot` (borra ajustes iguales a los de fábrica). No se suben.
- **En la Mac** los programas estaban en `~/Documents/React/herramientas_salmar/Godot.app` (Godot 4.7.2) y `/Applications/Blender.app`. En Windows, usar el Godot 4.7.2 y el Blender de la PC (los scripts de `tools/blender/` se corren con `blender -b --python <script> -- <carpeta_salida> ...`; `regresion.sh` es de bash).

## LAS REGLAS DE TRABAJO (las fijó el usuario)
- **Sin commits ni push** salvo que el usuario lo pida explícitamente (2026-12-01: "deja de hacer commit"). El repo sube a `github.com/bryan298/mg`.
- **El jugador manda** (como Manor Lords y Farthest Frontier): obras, marcas, cupos +/−, prioridades. La gente sola solo cuida lo suyo (comer, tomar, dormir, abrigarse); nunca pasea.
- **Antes de hacer el arte de un paso, darle al usuario un prompt** (en inglés, en un bloque) para generar UNA imagen de referencias en el estilo del juego; él la genera y la manda; el arte se hace con ella (`docs/referencias/prompt_*.md`, las imágenes en `docs/referencias/fase*/`). Nada de arte provisorio. **Usar SIEMPRE la plantilla de esos `prompt_*.md`** (el párrafo de estilo "A single concept-art reference sheet… low-poly faceted… tilt-shift diorama… Blocky voxel-like villagers…", paneles con nombre, la línea de paleta) y **esperar la imagen antes de modelar** (el 3-dic un prompt suelto sin la plantilla "salió súper feo").
- **Pruebas en proporción al cambio:** si solo cambia la interfaz, GUT y la sonda de esa pantalla; el lote completo (todas las sondas, partida, regresión, FPS) una sola vez al final de un paso que toca la simulación. El usuario lo marcó el 3-dic ("¿ya tanto pruebas?").
- **Comentarios siempre en su propia línea:** un `# …` metido a mitad de una línea de GDScript compila igual y se traga lo que sigue (pasó tres veces el 3-dic, una se comió `"sites"` del contexto del Decider).
- **Revisor independiente al cerrar cada paso:** un agente que lee el código del paso (sin mis conclusiones) y reporta solo bugs verificados con archivo:línea y el escenario; cada hallazgo se verifica y se arregla con su prueba.
- **Verificar lo que se dibuja**, no solo los datos (fotos de las sondas, cuadro por cuadro si es movimiento).
- **Las sondas no pisan las partidas del jugador:** con `-s` el guardado va a `user://salmar/sondas/` (SaveStore lo decide solo); usar solo el slot de prueba.
- **Sondas sin sonido** (`--audio-driver Dummy`); el juego está silenciado (`MUTE_ALL`) hasta que lo pida.
- **La PC con Windows (RTX 3060 Ti) se apagó jugando el 3-dic:** el juego arranca con tope de 60 FPS y calidad alta, "Ajustes" en la barra de arriba la baja. Si vuelve a pasar con tope de 60, es el equipo (fuente, temperaturas).
- **Sin ríos ni cascadas** (los hizo borrar); estilo de las referencias de `docs/referencias/` (suelo facetado, luz dorada, aldeanos de bloques).
- **Una cosa por vez, terminada y verificada**, anotada en el devlog; el usuario habla en español: **todo lo que se le escribe va en español** (solo el prompt de imágenes en inglés).

## REINICIO DESDE CERO (2-dic): PRIORIDAD 1
- **El pedido del usuario:** "reiniciar la programación desde cero, con calidad de producción, inspirado en Manor Lords y Farthest Frontier":
  - mover el código a `legacy_reference/` y conservar assets, sonidos y referencias;
  - arquitectura modular, implementada módulo por módulo, compilando, ejecutando y probando cada uno antes del siguiente;
  - "buenos gráficos desde el inicio";
  - IA de aldeanos, enemigos y lobos pulida;
  - cinemáticas.
- **Se trabaja en la rama `reinicio`.** El juego viejo está en `main` (`0f9ae7e`) y en `legacy_reference/` (Godot lo ignora).
- **Módulo 1 (hecho, 2-dic):** base y mundo. Detalle en el devlog, sección "Reinicio".
  - reloj, eventos y registro;
  - isla procedural;
  - terreno con shader;
  - mar;
  - cielo, día y noche;
  - cámara RTS con tilt-shift;
  - vegetación (árboles, matas, rocas, flores, pasto);
  - navegación horneada por teselas.
  - **Números:** 19 pruebas, de 72 a 96 FPS a 1600×900, el mundo se arma en ~1,5 s y la navegación en 0,6 s.
- **Sigue:** el módulo 7 de `docs/ARQUITECTURA.md`, un aldeano que camina bien (con el navmesh, 100 a la vez). Después necesidades, tareas, economía, invierno, amenazas, interfaz y cinemáticas.
- **Lecciones de las 6 partidas emuladas del juego viejo:** las tiene que resolver el diseño nuevo desde el principio (devlog, "Partida emulada 1…6"):
  - el área de trabajo vacía;
  - el cultivo por defecto;
  - los cupos de trabajadores;
  - primero levantar lo que ya tiene materiales;
  - las llegadas según la comida;
  - las obras sin camino;
  - volver a casa a calentarse;
  - el granero antes de las reservas.

---
(Lo que sigue es del juego viejo, para consultar.)

## PEDIDO ABIERTO DEL USUARIO (1-dic): PRIORIDAD 1
> "crea unos buenos modelos 3d, bien detallados y sus animaciones… y los niños? y ancianos, caballos, vacas, gallinas… bien hechos los quiero" · "mira así" (las 3 imágenes de `docs/referencias/`) · "quiero todo hecho de nuevo, todo, porque el low poly que tenemos es muy feo; solo las casitas me gustan y les falta pulirlas".

**Rehacer TODO el arte en el estilo de las referencias.** De lo actual quedan solo las casas, y hay que pulirlas. El plan está en `arte-nuevo.md`.

**Avance (1-dic), todo en el juego** (ver `arte-nuevo.md`, sección Avance):
- gente de bloques: hombre, mujer, niños y ancianos;
- 9 animales y el carro, paseando por la aldea;
- armaduras de cuero, cota y placas;
- armas de bloques con escudo;
- 13 animaciones en cada modelo de persona.

**Sigue (ya están el señor, los sombreros, los salvajes, los árboles, el suelo, los caminos empedrados, el pasto oliva y las casas pulidas con sus objetos, 2-dic):**
- los barcos y el faro, para que hagan juego;
- encorvar a los ancianos y más animaciones;
- los puestos de mercado (no hay mercado en el juego: diseñarlo antes).
(El campamento del naufragio y la capucha ya están, 2-dic.)

**Primer paso (hecho):** una prueba de UN aldeano en el estilo nuevo. Verlo de cerca en el juego (`tools/sondas/sonda_aldeanos_cerca.gd`), mostrárselo al usuario y recién con su visto bueno seguir con el resto.

## Avance del 2-dic (segunda parte)
- **La gente lejana camina:** LOD 2 con cuadros horneados (`aldeano_lod.py`, `VillagerMultiMesh`).
- **El ganado se compra:** en el muelle, con oro; llega en barco, se cría y produce (`Livestock.gd`). Ver el devlog.
- **El usuario pidió (2-dic):** emular una partida entera de punta a punta y "seguir avanzando hasta tener una beta jugable para jugar yo".

## Estado
- **Hecho:**
  - **Interfaz:** madera, bronce y pergamino.
  - **Historia:** Legado, finales, Nerea, Saberes y la sal.
  - **Guerra, fases 1 a 3:** regiones e influencia; compañías; el señor rival con su aldea, sus compañías y sus reclamos.
- **Revisión del 1-dic:**
  - los aldeanos sin el gorro de lana, con tocados de época y contextura propia; quedará obsoleto con los modelos nuevos;
  - el claro del campamento de 14 m y el texto del naufragio.
- **Suite:** 499 pruebas GUT, todas pasando. Compila entero (225 scripts).
- **Último commit subido:** `2f7bcf2` (1-dic). Lo del 2-dic (el señor, los sombreros de oficio, ciervos y lobos, árboles) está **sin commitear**: commitear y subir solo cuando el usuario lo pida.

## Lo que sigue, en orden
1. **Arte nuevo:** `arte-nuevo.md`.
2. **Inicio de partida al estilo Manor Lords:** `inicio-de-partida.md`.
3. **Guerra, fase 4:** `guerra-fase-4.md`.
4. **Backlog del devlog:**
   - el desafío semanal por semilla;
   - la canción con los siete faros;
   - el nombre del proyecto (`project.godot` dice "Medieval Village 3D"; cambiarlo mueve `user://`: hace falta migración);
   - recompilar la GDExtension.
