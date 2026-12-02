# Memoria de Salmar: dónde quedamos

Actualizado el 2 de diciembre de 2026. Empezar por acá en cada sesión nueva (y leer `../../CLAUDE.md` y `../../docs/ARQUITECTURA.md`).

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
