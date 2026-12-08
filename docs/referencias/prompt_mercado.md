# Prompt de referencia: el mercado como Manor Lords (7 de diciembre)

Pedido del usuario: "el mercado no quiero casitas regadas, quiero que sea como Manor Lords: se coloca como las parcelas, con cuatro puntos, se elige el tamaño y adentro caben las tienditas según el tamaño… varias tienditas, todas diferentes: unos 4 modelos distintos, con los diferentes materiales". Y que tenga "un área hasta donde llega".

La imagen va en `docs/referencias/mercado/mercado_1.jpg`. Mientras no llegue, los modelos nuevos no se hacen: la maqueta (`tools/sondas/sonda_mercado_maqueta.gd`) usa el puesto de hoy.

```
A single concept-art reference sheet for a medieval survival city-builder video game (like Manor Lords and Farthest Frontier), low-poly faceted art style, flat-shaded triangles, soft shadows, tilt-shift diorama look, 3/4 top-down RTS camera. Blocky voxel-like villagers with simple square heads (Minecraft-like proportions, medieval wool clothes). Setting: a small village of shipwreck survivors on a temperate island: log and timber-framed houses with thatched and red clay-tile roofs, green meadows, packed-earth paths.

Arrange the sheet in labeled panels, all in the same style:
1. "Marketplace": a rectangular market square of packed earth marked by four wooden corner stakes, with two rows of small market stalls facing each other across a central aisle; villagers walking the aisle with baskets.
2. "Produce stall": a small stall with a striped ochre-and-cream canvas awning on four thin poles, a plank counter with baskets of turnips, apples, cabbages, bread loaves and cheese wheels.
3. "Fish and meat stall": a stall with a wooden shingle roof, dried fish and smoked hams hanging from a rail, salt barrels and a wooden cutting block.
4. "Fuel stall": an open lean-to with a golden thatched roof, stacks of split firewood bundles and sacks of charcoal, a small hand cart.
5. "Cloth and leather stall": a stall with a dyed blue-green cloth canopy, folded linen and wool bolts on the counter, hides and leather shoes hanging from the frame.
6. "Stock levels": the four stalls shown empty, half-stocked and fully stocked.
7. "Construction stages": a stall as bare poles and a counter, then with its roof, then finished.
8. "Icon": a round bronze-rimmed medallion icon on parchment: the striped awning of a market stall.

No text other than short panel labels. Consistent palette: meadow green, packed earth light brown, wood warm brown, thatch gold, canvas ochre and cream, cloth blue-green, clay tile red.
```

## Qué quiero ver
- **Los cuatro puestos distintos**, cada uno de otro material: lona a rayas, tejuelas de madera, paja y tela teñida. Así una fila de puestos no se ve repetida.
- **Lo que venden a la vista**, con tres niveles (vacío, a medias, lleno), como el puesto de hoy (`Nivel_<cosa>_<1..3>`).
- **El área con sus cuatro estacas** y las dos filas que se miran.

## Cómo funciona en Manor Lords (investigado el 7-dic)
- El mercado es un área de cuatro lados que traza el jugador, del tamaño que quiera: más grande, más tienditas. Las guías recomiendan lugar para 15 a 20.
- Las tienditas aparecen solas cuando hay qué vender. Cada una la atiende una familia de un edificio que produce (comida, leña o carbón, ropa), y el jugador no elige cuál sale. Cada una guarda 50.
- **Hasta dónde llega:**
  - abastece a las casas de la región conectadas por camino, y las más cerca primero;
  - en los archivos del juego hay un valor de 80 m desde el medio del mercado que, según las pruebas de los jugadores, ordena quién recibe primero y no corta;
  - nada de esto está confirmado por el estudio.
- Fuentes: [PC Gamer](https://www.pcgamer.com/games/city-builder/manor-lords-marketplace), [la wiki de Hooded Horse](https://wiki.hoodedhorse.com/Manor_Lords/Marketplace/en), [Steam](https://steamcommunity.com/app/1363080/discussions/0/4336483930454337768), [City Builder Tools](https://citybuilder.tools/tools/manor-lords/layout-planner).

## La lógica pensada (PROPUESTA, para decidir con el usuario)
- **Trazar:** como un campo (los cuatro puntos de `FieldTool`). Los puestos se acomodan solos en dos filas que se miran, de a 4 m, con un pasillo de 3,5 m: 26 × 12 m dan 12 y 14 × 10 m dan 3 (`sonda_mercado_maqueta.slots`).
- **Quién los atiende:** un vendedor por puesto (los "puestos" de trabajo del mercado). El tipo de cada uno sale de lo que hay en la aldea: comida, leña, agua, y más adelante ropa. El jugador no lo elige, como en Manor Lords.
- **Hasta dónde llega:** ~~se dibuja el anillo al trazarlo, desde el borde del área, y abastece primero a las casas más cerca; 30 m (`Market.RADIUS`)~~. Lo que quedó (el usuario, 8-dic): **sin rango**, como Manor Lords. Abastece a toda la aldea, las más cerca primero (`docs/ALDEANOS.md` 5.51). La propuesta de los 30 m convertía un valor que ordena en uno que corta.
- **El reparto de hoy sigue:** los repartidores llevan a las casas, como en Farthest Frontier. Lo que cambia es la forma: un área con puestos en vez de casitas sueltas.
