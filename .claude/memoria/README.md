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

**Sigue:** el señor, los sombreros de oficio, los animales salvajes, la vegetación, el terreno y los objetos, y pulir las casas.

**Primer paso (hecho):** una prueba de UN aldeano en el estilo nuevo. Verlo de cerca en el juego (`tools/sondas/sonda_aldeanos_cerca.gd`), mostrárselo al usuario y recién con su visto bueno seguir con el resto.

## Estado
- **Hecho:**
  - **Interfaz:** madera, bronce y pergamino.
  - **Historia:** Legado, finales, Nerea, Saberes y la sal.
  - **Guerra, fases 1 a 3:** regiones e influencia; compañías; el señor rival con su aldea, sus compañías y sus reclamos.
- **Revisión del 1-dic:**
  - los aldeanos sin el gorro de lana, con tocados de época y contextura propia; quedará obsoleto con los modelos nuevos;
  - el claro del campamento de 14 m y el texto del naufragio.
- **Suite:** 496 pruebas GUT, todas pasando. Compila entero (225 scripts).
- **Último commit subido:** `e60a176` (1-dic), con todo lo de arriba (personajes, animales, armaduras, armas, animaciones, reclamos del rival, esta memoria). Commitear y subir solo cuando el usuario lo pida.

## Lo que sigue, en orden
1. **Arte nuevo:** `arte-nuevo.md`.
2. **Inicio de partida al estilo Manor Lords:** `inicio-de-partida.md`.
3. **Guerra, fase 4:** `guerra-fase-4.md`.
4. **Backlog del devlog:**
   - el desafío semanal por semilla;
   - la canción con los siete faros;
   - el nombre del proyecto (`project.godot` dice "Medieval Village 3D"; cambiarlo mueve `user://`: hace falta migración);
   - recompilar la GDExtension.
