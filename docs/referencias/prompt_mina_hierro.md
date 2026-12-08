# Prompt de referencia: la veta de hierro y la mina (7 de diciembre)

Pedido del usuario después de la carbonera: "el mineral de metal, las minas que tienen poquito metal; después las canteras de metal". En Manor Lords una veta normal de hierro trae unas 200 unidades y se agota (la rica, unas 3000, y solo con la mina profunda no se agota: [Game8](https://game8.co/games/Manor-Lords/archives/452199), [VideoGamer](https://videogamer.com/wiki/Manor-Lords/Mining-pit)). En Farthest Frontier la mina va sobre un yacimiento ([la guía oficial](https://www.farthestfrontier.com/?p=1200)). Acá: vetas chicas, repartidas por la isla, que se agotan. La mina profunda, después.

La imagen va en `docs/referencias/hierro/mina_1.jpg`. Mientras no llegue, la mina y las vetas no se modelan (nada de arte provisorio).

```
A single concept-art reference sheet for a medieval survival city-builder video game (like Farthest Frontier and Manor Lords), low-poly faceted art style, flat-shaded triangles, soft shadows, tilt-shift diorama look, 3/4 top-down RTS camera. Blocky voxel-like villagers with simple square heads (Minecraft-like proportions, medieval wool clothes). Setting: a small village of shipwreck survivors on a temperate island: log huts with golden thatched roofs, green meadows, an oak and pine forest edge, grey rocky outcrops on a hillside.

Arrange the sheet in labeled panels, all in the same style:
1. "Iron vein": a natural rock outcrop on a grassy hillside, the size of a large boulder, grey stone with clearly visible streaks and patches of rusty red-orange and dark brown iron ore, a few loose reddish stones around it; it must read at a glance as "metal here", different from the plain grey rocks next to it.
2. "Small iron mine": a small surface mine dug into the iron vein, clearly a workplace and not a house: a shallow open pit with stepped earth sides and the rusty ore face exposed, a short timber-framed adit (a low square tunnel mouth braced with logs) going into the rock, a wooden windlass with a rope and a bucket over a small shaft, a plank ramp, a wooden wheelbarrow, and a small open lean-to of poles and bark for the tools (picks, a hammer, a shovel); no walls, no door.
3. "Construction stages": the same mine in three steps: the marked ground with the first stakes and a few dug holes, the pit dug with the log frame of the adit and the windlass posts, and finished.
4. "The miner at work": a villager swinging a pick at the rusty ore face, another cranking the windlass to lift a bucket of ore, and a third carrying a basket of reddish ore on the back.
5. "Exhausted vein": the same mine when the vein is used up: the pit grey and empty, no rust left, the windlass without rope, weeds starting to grow.
6. "Goods": close-up of a small heap of iron ore lumps (rough, heavy, rusty red-brown and dark grey with a metallic glint) on a plank, next to a few plain grey stones, to compare.
7. "Icons": round bronze-rimmed medallion icons on parchment for: iron vein (the rusty outcrop), iron mine (the pit with the windlass), iron ore (three rusty lumps).

No text other than short panel labels. Consistent palette: meadow green and olive, outcrop grey stone, iron ore rusty red-orange and dark brown with a faint metallic glint, earth dark brown, timber warm brown, rope pale straw.
```

## Qué quiero ver
- **Que la veta se distinga de una roca común** desde la cámara del juego: la herrumbre a la vista. Es lo que el jugador busca en el mapa para poner la mina.
- **Que la mina no sea una casa:** un pozo a cielo abierto con la boca de un socavón, el torno con el balde y un alero abierto para las herramientas.
- **Que se vea agotada** cuando se termina la veta (panel 5): gris, sin herrumbre, el torno sin soga.

## La lógica pensada (PROPUESTA)
- **Vetas** (`Deposits`): unas pocas por isla, salen de la semilla, junto a las rocas y lejos del campamento. Cada una con poco mineral (40 a 60) que se agota.
- **Mina de hierro** (1 o 2 puestos): va junto a una veta (a menos de 14 m). El minero pica la veta y deja el mineral en su pila; cuando se termina, se avisa una vez y el minero queda sin qué hacer. La mina profunda, que no se agota, después.
- **Mineral de hierro**: no se come ni se quema; lo usa el horno de metales (`prompt_horno_metales.md`).
