# Prompt de referencia: el menú de construir por categorías (8 de diciembre)

Pedido del usuario (8-dic): el menú de construir tiene 40 edificios en una sola grilla y ya se salió de la pantalla dos veces. Manor Lords los agrupa en pestañas. La imagen va en `docs/referencias/menu_construir/menu_construir_1.jpg`.

```
A single concept-art reference sheet for a medieval survival city-builder video game (like Manor Lords and Farthest Frontier), low-poly faceted art style, flat-shaded triangles, soft shadows, tilt-shift diorama look, 3/4 top-down RTS camera. Blocky voxel-like villagers with simple square heads (Minecraft-like proportions, medieval wool clothes). Setting: a small village of shipwreck survivors on a temperate island: log and timber-framed houses with thatched and red clay-tile roofs, green meadows, packed-earth paths.

Arrange the sheet in labeled panels, all in the same style:
1. "Build bar": the bottom-right corner of the game screen: a row of seven round bronze-rimmed category buttons on a dark wooden beam with iron corner brackets, one of them highlighted with a warm golden glow.
2. "Category icons": the seven category medallions large and side by side, flat painted icons on parchment inside bronze rims: a small thatched house (Housing), a wheat sheaf with a fish (Food), a stacked log pile with an axe (Materials), a hammer and anvil with a spool of thread (Workshops), a barrel and sack in front of a barn (Storage and market), a bell with a healing herb (Village), a wooden palisade with a bow (Defense).
3. "Open category": a parchment panel rising above the bar, with a dark wooden header beam and the open category title, showing a grid of building cards: each card with a small 3/4 portrait of the building, its name and its cost as tiny resource icons (log, stone, thatch bundle).
4. "Card states": the same building card shown normal, hovered (golden outline), and unavailable (greyed out, with a small padlock).
5. "Tooltip": a small parchment tooltip next to a card with the building portrait, two lines of description and the cost icons.

No text other than short panel labels. Consistent palette: parchment cream, ink dark brown, wood warm brown, bronze, golden highlight, muted greens and reds for icons.
```

## Qué quiero ver
- **Las siete pestañas** con su ícono, en el mismo estilo de los botones redondos de hoy (`Toolbar.round_button`).
- **La categoría abierta**: tarjetas con retrato del edificio, nombre y costo, sin que el panel se salga de la pantalla.
- **Los estados** de una tarjeta: normal, señalada y no disponible.

## Las categorías (como quedaron, `BuildMenu.CATEGORIES`)
- **Vivienda:** choza.
- **Comida:** recolectora, cazador, pescador, granja, molino, panadería, gallinero, corral de cabras, salina, saladero, ahumadero.
- **Materiales:** leñador, leñera, aserradero, cantera, barrero, horno de tejas, carbonera, mina de hierro, horno de metales.
- **Talleres:** curtiduría, telar, sastrería, zapatería.
- **Almacenes y transporte:** depósito, almacén, granero, mercado, corral de bueyes.
- **Aldea:** pozo, curandera, campana, cementerio, fosa común.
- **Defensa:** arquería, empalizada, portón (y la torre de vigía cuando esté).
