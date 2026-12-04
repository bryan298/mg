# Memoria de Salmar: dónde quedamos

Actualizado el 3 de diciembre de 2026 (noche), al volver de la PC con Windows a la Mac. Empezar por acá en cada sesión nueva (y leer `../../CLAUDE.md`, `../../docs/ARQUITECTURA.md`, `../../docs/ALDEANOS.md` y el final de `../../SALMAR_DEVLOG.md`, sección "Lo que sigue").

## ESTADO AL 3-DIC (noche): seguir desde acá
- **Rama `reinicio`.** Hecho y verificado (cada paso con pruebas GUT, sonda con fotos, partida emulada de 8 días, regresión de fotos y el revisor independiente): 8.1, 9.1–9.3, 8.2 (frío, barra de arriba, avisos, ajustes gráficos, la plaza), 11a la leña, 11b la pesca, 11c la comida que se pudre, 11d las salinas, 10a la despensa de la casa y 10b el agua de la casa (más: la interfaz se refresca con tiempo real en pausa, `RealTime`). 301 pruebas.
- **EN CURSO, el 10c (vivir cerca del trabajo), hecho en la PC y SIN CERRAR:**
  - Hecho: la mudanza (`src/work/homes.gd`, `PeopleSim.rehouse`), el puesto para el que vive más cerca, el que vive aparte espera en su casa y no va a la plaza, los mandados que no se empiezan si no llegan antes de dormir, el aviso y la carta. 311 pruebas pasan (`test_mudanza.gd`).
  - `sonda_mudanza.gd` da 2 fallas a propósito: con el agua a 163 m y la comida a 276 m de la choza al lado de la salina, se les va el día abasteciendo la casa y la sal no sube (3 por día antes y 0, 8, 1 y 0 después).
  - **Lo próximo:** preguntarle al usuario cómo se abastece la casa lejos. Mi recomendación: el pozo que pone el jugador y un granero que llenan los peones, que ya estaba en la fila 10. Después la sonda con el pozo y el granero al lado, el resto de las sondas, la partida emulada, la regresión, los FPS y el revisor. Detalle en ALDEANOS 5.10 y el devlog.
- **Sigue después (devlog, "Lo que sigue"):** Después el 11e (el saladero: pescado fresco + sal = pescado salado; su referencia ya llegó, panel 5 de la de la sal, descrita en `docs/referencias/fase11/sal_11d_descripcion.md`), la siembra y la cosecha; el arte del 8.2 cuando llegue su imagen (`docs/referencias/prompt_8.2_clima.md`).
- **Las sondas** (`tools/sondas/*.gd`, se corren con `Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/<sonda>.gd -- semilla=1234`): sonda_despensa, sonda_sal, sonda_pudre, sonda_pesca, sonda_guardado, sonda_lena, sonda_noche_choza, sonda_carga, sonda_frio, sonda_campamento, sonda_gente, sonda_puestos, sonda_choza, sonda_cosecha, sonda_obra, sonda_plaza, sonda_carta; `partida_emulada.gd -- semilla=1234 dias=8 velocidad=30`; `regresion.sh`; `sonda_rendimiento.gd`. Una clase nueva (`class_name`) necesita `Godot --path . --headless --import` antes de correr las pruebas.
- **Las fotos de las sondas** van a `_fotos() + "/salmar_sondas/..."`: `/tmp` en la Mac y `%TEMP%` en Windows. Godot en Windows no puede escribir en `/tmp/...`.
- **En Windows:** Godot 4.7.2 para pruebas en `C:/Users/bryan/Documents/herramientas_salmar/Godot_v4.7.2-stable_win64_console.exe`. El editor de Windows reescribe los `.import` (finales de línea, y "detect 3D" pasa tres texturas `piel Color base` a VRAM) y `project.godot` (borra ajustes iguales a los de fábrica). No se suben.
- **En la Mac** los programas estaban en `~/Documents/React/herramientas_salmar/Godot.app` (Godot 4.7.2) y `/Applications/Blender.app`. En Windows, usar el Godot 4.7.2 y el Blender de la PC (los scripts de `tools/blender/` se corren con `blender -b --python <script> -- <carpeta_salida> ...`; `regresion.sh` es de bash).

## LAS REGLAS DE TRABAJO (las fijó el usuario)
- **Sin commits ni push** salvo que el usuario lo pida explícitamente (2026-12-01: "deja de hacer commit"). El repo sube a `github.com/bryan298/mg`.
- **El jugador manda** (como Manor Lords y Farthest Frontier): obras, marcas, cupos +/−, prioridades. La gente sola solo cuida lo suyo (comer, tomar, dormir, abrigarse); nunca pasea.
- **Antes de hacer el arte de un paso, darle al usuario un prompt** (en inglés, en un bloque) para generar UNA imagen de referencias en el estilo del juego; él la genera y la manda; el arte se hace con ella (`docs/referencias/prompt_*.md`, las imágenes en `docs/referencias/fase*/`). Nada de arte provisorio.
- **Revisor independiente al cerrar cada paso:** un agente que lee el código del paso (sin mis conclusiones) y reporta solo bugs verificados con archivo:línea y el escenario; cada hallazgo se verifica y se arregla con su prueba.
- **Verificar lo que se dibuja**, no solo los datos (fotos de las sondas, cuadro por cuadro si es movimiento).
- **Las sondas no pisan las partidas del jugador:** con `-s` el guardado va a `user://salmar/sondas/` (SaveStore lo decide solo); usar solo el slot de prueba.
- **Sondas sin sonido** (`--audio-driver Dummy`); el juego está silenciado (`MUTE_ALL`) hasta que lo pida.
- **La PC con Windows (RTX 3060 Ti) se apagó jugando el 3-dic:** el juego arranca con tope de 60 FPS y calidad alta, "Ajustes" en la barra de arriba la baja. Si vuelve a pasar con tope de 60, es el equipo (fuente, temperaturas).
- **Sin ríos ni cascadas** (los hizo borrar); estilo de las referencias de `docs/referencias/` (suelo facetado, luz dorada, aldeanos de bloques).
- **Una cosa por vez, terminada y verificada**, anotada en el devlog; el usuario habla en español.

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
