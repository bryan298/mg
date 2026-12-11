# Prompts de referencia: el kit de la ficha y los íconos de los productos (10 de diciembre)

Pedido del usuario (10-dic), después de la prueba de las escenas (`ficha_edificio/banners_1.jpg`): "el estilo de
fichas, ¿él puede hacer cosas que te ayuden?". Sí: las piezas sueltas de la ficha y los íconos, en el mismo estilo de
manuscrito que las escenas, para armar la ficha nueva con ellas.

**Cómo tienen que venir para que se puedan usar:**
- **Fondo magenta liso (#FF00FF)** detrás de cada pieza: así se recortan solas (no hay herramientas de imágenes en la
  Mac; el recorte lo hace un script de Godot que saca ese color). Nada de sombras sobre el magenta.
- **De frente y planas**, sin perspectiva, separadas con aire entre una y otra, en una grilla.
- **Grandes**: la hoja entera en 2048 px o más, para que cada pieza salga nítida al achicarla.
- Adjuntar `ficha_edificio/banners_1.jpg` para que siga el mismo estilo. Las respuestas van en
  `docs/referencias/ficha_edificio/kit_1.jpg` e `iconos_1.jpg`.

## 1. El kit de la ficha

```
A UI asset sheet for the building info panel of a medieval survival city-builder video game, in the same hand-painted 14th-century illuminated manuscript style as the attached banner sheet: thin ink outlines, muted earth pigments (ochre, madder red, woad blue, verdigris green), aged cream parchment, dark walnut wood, bronze, a little gold leaf. Every piece is drawn flat and front-facing (no perspective, no drop shadow), isolated on a perfectly flat solid magenta background (#FF00FF), arranged in a clean grid with wide empty space between pieces.

The pieces:
1. A large blank parchment panel (portrait rectangle, softly worn edges, even texture so it can be stretched as a 9-slice).
2. Four matching corner ornaments for that panel: manuscript vine flourishes with small leaves and a tiny dragon head, one per corner.
3. A dark carved wooden header plate, long and narrow, blank, with bronze end caps.
4. A section header ribbon (blank, wide and thin) with a small gold diamond at its left end.
5. A thin ink divider line with a small knot in the middle.
6. A round bronze-rimmed portrait frame, empty, plus a smaller one.
7. Villager slot tokens, round, same size: filled (a blocky villager with a square head and a wool hood), empty but requested (dark silhouette of a blocky villager), unavailable (faded, barely visible).
8. A minus button and a plus button, round, wooden with an ink sign; each in normal, hovered (golden glow) and disabled (greyed) states.
9. A checkbox, empty and ticked; a small toggle switch, off and on.
10. A horizontal gauge: the empty dark track, the ochre fill piece, a small triangular ink marker, and a round marker.
11. Three square tab buttons, blank: normal, selected (lighter parchment, gold underline) and hovered.
12. A small red warning seal, a small green check seal, and a round red wax seal button with a crossed hammer and axe (demolish).

No text anywhere.
```

## 2. Los íconos de lo que se junta y se hace (primera tanda)

```
A sheet of 24 small item icons for a medieval survival city-builder video game, in the same hand-painted 14th-century illuminated manuscript style as the attached banner sheet: thin ink outlines, muted earth pigments, a little gold leaf, each item drawn on its own as a clear readable object at small size, front-facing, no shadow, centered in its own cell, isolated on a perfectly flat solid magenta background (#FF00FF), in a 6 by 4 grid with wide empty space between cells.

Row 1: a handful of dark berries, a fresh silver fish, a salted fish packed in a small barrel, a smoked golden fish hanging on a string, a dried split cod, a coiled eel.
Row 2: a raw cut of meat, strips of smoked meat on a string, a round loaf of bread, a sack of flour, a small heap of wheat grain, a bound wheat sheaf.
Row 3: two turnips with leaves, a heap of broad beans, three red apples, a round wheel of cheese, a clay jug of milk, three eggs in straw.
Row 4: a bundle of green herbs, a small sack of white salt, a bundle of split firewood, a sack of black charcoal, a log, a stack of planks.

No text anywhere.
```

## Qué quiero ver
- **Que las piezas casen con las escenas**: mismo pergamino, misma tinta, mismo bronce.
- **Que se lean chicas**: los íconos se usan a 26–34 px en la ficha y en la barra de arriba.
- **Que se recorten limpias**: si el magenta trae sombras o degradé, se pide de nuevo.
