# Prompt de referencia: tres diseños de la ficha de un edificio (10 de diciembre)

Pedido del usuario (10-dic): las capturas de las 33 fichas mostraron que son largas, con mucho texto y con partes
distintas en cada edificio; algunas no entraban en la pantalla. Que Gemini proponga **tres diseños distintos** y se elige
el mejor. Va junto con la imagen de las fichas de hoy (`docs/referencias/ficha_edificio/fichas_de_hoy_1.png`: la recolectora,
el pescador, el saladero, el ahumadero y otras ocho). La respuesta va en `docs/referencias/ficha_edificio/`.

**Actualizado el 10-dic** con lo que se vio en Manor Lords (su orden, no su arte) y con la prueba de las escenas
(`ficha_edificio/banners_1.jpg`): adjuntar las dos imágenes, las fichas de hoy y la de las escenas.

```
A UI design reference sheet for a medieval survival city-builder video game, in the hand-painted 14th-century illuminated manuscript style of the attached banner sheet: aged cream parchment, thin ink outlines, muted earth pigments, dark walnut wood, bronze and a little gold leaf. The villagers are the game's blocky villagers (square heads, cube-like bodies, medieval wool clothes).

The first attached image shows the game's current building info panel (the card that opens when you click a building). It is too tall, too text-heavy, and every building looks different. Redesign it so every building uses the same skeleton:
- a dark wooden header with the building name and small buttons (previous, next, close);
- a wide painted banner (3:1) of the work done there, like the attached banner sheet;
- tabs: "General", "Workers", "Advanced";
- sections with a small gold diamond and a title ribbon;
- numbers instead of sentences: worker tokens with minus and plus, the building's own storage as a bar "12/24", what it takes and what it makes as icons with counts;
- explanations only in a small parchment tooltip when hovering.

Show THREE different takes on that skeleton side by side, labeled A, B and C, all for the same building (a fishing hut with 2 of 2 fishers working, 12 of 24 fresh fish in its storage, a production limit "stop at 40, resume below 20" switched on, and a warning that its workers sleep far away), each panel anchored to the bottom-left corner of a 16:9 game screen and at most two thirds of its height:
A. "Classic": banner on top, the three tabs below it, the General tab open with the worker tokens, the storage bar and the warning as one red line.
B. "Compact": a smaller banner as a header background behind the building name, the worker tokens and the storage bar always visible, tabs only for the rest.
C. "Icons first": almost no words: big worker tokens, the storage bar with the fish icon, input and output icons with arrows, the limit as a gauge with two markers, warnings as small red seals.

Below the three panels: the "Advanced" tab of take A open, showing the production limit (stop at 40, resume below 20, a gauge with two markers and the current amount) and a work area toggle; and one hover tooltip next to the storage bar explaining in two short lines what happens when it is full.

Short labels only (building name, tab names, "A", "B", "C", "12/24", "40", "20"). Consistent palette.
```

## Qué quiero ver
- **Tres caminos distintos** para que la ficha deje de ser una pared de texto: pestañas, dos columnas, o íconos primero.
- **Lo que no se puede perder**: los aldeanos con − y + (lo más usado), lo que tiene en su pila con su tope (12/24), el
  límite "parar en / volver bajo" con su barra, los avisos en rojo, las recetas de los talleres y el botón de demoler.
- **Que entre en la pantalla**: hoy el ahumadero, el almacén y el granero subían hasta debajo de la barra de arriba
  (arreglado el 10-dic con un scroll, pero el diseño tiene que pedirlo menos).

## Lo que tiene hoy cada ficha (para revisar el diseño elegido contra esto)
- **Siempre:** nombre, retrato, estado (terminado o levantándose), los que trabajan (caras, −, +), automático, lo que
  dice su oficio, su pila, lo producido esta estación y la anterior, demoler.
- **Según el edificio:** la zona y "mover la zona" (recolectora, cazador, pescador, leñador, leñera); "parar y volver
  solo" con su barra (pescador, recolectora, salina, saladero, leñador); la meta de leña (leñera); las semillas y
  "trazar un campo" (granja); las recetas (corral de cabras, ahumadero, arquería); los animales y el comedero (gallinero,
  corral de cabras); las carretillas (depósito, almacén, granero); los bueyes (corral); lo guardado (almacén, granero).
