# Memoria de Salmar: dónde quedamos

Actualizado el 1 de diciembre de 2026. Empezar por acá en cada sesión nueva (y leer `../../CLAUDE.md`).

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
