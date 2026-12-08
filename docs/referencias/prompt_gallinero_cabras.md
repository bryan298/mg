# Prompts de referencia: el gallinero, y el corral de cabras con su quesería (7 de diciembre)

Sale de la comparación con Manor Lords y Farthest Frontier (`docs/investigacion/lo_que_falta_ml_ff.md`).

- **Hoy:** el queso y las manzanas tienen ícono, color y pila en el granero, pero solo llegan con la carga del naufragio; nadie los hace.
- **El pedido del usuario (7-dic):** gallinas y cabras ya, "por tener". Más adelante se van a comprar con dinero, como en Manor Lords, donde el gallinero y el corral de cabras cuestan 25 de riqueza de la región cada uno.

Son dos prompts, uno por edificio, en inglés y con el estilo de siempre. Las imágenes van en:

- `docs/referencias/animales/gallinero_1.jpg`;
- `docs/referencias/animales/cabras_1.jpg`.

Mientras no lleguen, no se modela nada.

## El gallinero

```
A single concept-art reference sheet for a medieval survival city-builder video game (like Farthest Frontier and Manor Lords), low-poly faceted art style, flat-shaded triangles, soft shadows, tilt-shift diorama look, 3/4 top-down RTS camera. Blocky voxel-like villagers with simple square heads (Minecraft-like proportions, medieval wool clothes). Setting: a small village of shipwreck survivors on a temperate island: log huts with golden thatched roofs, green meadows, an oak and pine forest edge, a lake.

Arrange the sheet in labeled panels, all in the same style:
1. "Chicken coop": a small animal enclosure, clearly for animals and not a home: a low wattle coop on short wooden stilts (waist high, much smaller than a hut) with a bark-slab roof, a narrow ramp with crossbars, an open front with straw nest boxes inside, all inside a small yard fenced with woven branches; six hens (brown, white and black speckled) pecking the ground, one rooster on the fence, a wooden feed trough and a shallow water dish.
2. "Construction stages": the same coop in three steps: four stilts and the fence posts, the woven walls and nest boxes without roof, and finished with hens.
3. "The keeper at work": a villager scattering grain from a small sack for the hens, and another collecting brown eggs from the nest boxes into a straw-lined basket.
4. "Winter": the coop with snow on the roof and fence, the hens huddled inside on straw, a villager carrying a sack of grain through the snow to the trough.
5. "Goods": close-up of a straw-lined basket full of brown and cream eggs, next to a small sack of grain, to compare.
6. "Icons": round bronze-rimmed medallion icons on parchment for: chicken coop (the little stilted coop with a hen in front), eggs (three brown eggs in a little nest of straw), hen (a brown hen in profile).

No text other than short panel labels. Consistent palette: meadow green and olive, wood warm brown, bark roof dark grey brown, straw pale gold, hens warm brown, white and black speckled, rooster with red comb and dark green tail, eggs brown and cream, grain golden.
```

## El corral de cabras, con la quesería

```
A single concept-art reference sheet for a medieval survival city-builder video game (like Farthest Frontier and Manor Lords), low-poly faceted art style, flat-shaded triangles, soft shadows, tilt-shift diorama look, 3/4 top-down RTS camera. Blocky voxel-like villagers with simple square heads (Minecraft-like proportions, medieval wool clothes). Setting: a small village of shipwreck survivors on a temperate island: log huts with golden thatched roofs, green meadows, an oak and pine forest edge, a lake.

Arrange the sheet in labeled panels, all in the same style:
1. "Goat pen": an open animal enclosure, clearly for animals and not a home: a rough post-and-rail fence enclosing a patch of trampled grass, a low open lean-to shelter of bark slabs on poles (no walls) against one side, a wooden hay rack and a hollowed-log water trough; four goats (white, brown, black and white, one with small horns) grazing and one standing on a rock. At one corner, under a small open awning on two posts, a cheese table: a wooden bucket of milk, round wicker cheese molds, a simple cheese press with a stone weight, and a short shelf with pale yellow cheese wheels.
2. "Construction stages": the same pen in three steps: the fence posts and the lean-to poles, the rails and the bark roof without goats, and finished with goats and the cheese table.
3. "The goatherd at work": a villager sitting on a short stool milking a goat into a wooden pail, and another pressing curds into a wicker mold at the cheese table.
4. "Winter": the pen with snow, the goats under the lean-to eating golden wheat sheaves from the hay rack, a villager carrying an armful of sheaves.
5. "Goods": close-up of a wooden pail of white milk, a wicker mold with fresh white curd, and a few round pale yellow cheese wheels with a darker rind, one cut open.
6. "Icons": round bronze-rimmed medallion icons on parchment for: goat pen (the fence and lean-to with a goat in front), milk (a wooden pail of milk), goat (a white goat in profile).

No text other than short panel labels. Consistent palette: meadow green and olive, wood warm brown, bark roof dark grey brown, goats white, warm brown and black, milk white, fresh curd white, cheese pale yellow with an ochre rind, wheat sheaves golden.
```

## Qué quiero ver
- **Que no sean casas** ([[salmar-trabajo-no-parece-casa]]):
  - el gallinero es chico, en patas y con el frente abierto;
  - el corral es una cerca con un alero abierto.
  - Tienen que distinguirse del corral de los bueyes (grande, para dos animales de tiro) y de las chozas.
- **Que se lea lo que dan:** los huevos en canasta; la leche en balde; el queso en ruedas, del mismo amarillo pálido que el ícono que ya existe (`cheese`).
- **El invierno a la vista:** las gallinas adentro con grano, y las cabras comiendo gavillas bajo el alero.

## La lógica pensada (PROPUESTA, a medir con el año emulado)
- **Los animales vienen con el edificio:**
  - el gallinero, con 6 gallinas;
  - el corral, con 4 cabras.
  - De dónde salen se decide en UN solo lugar del código. Cuando haya dinero, ese lugar pasa a ser "se compran", como en Manor Lords. Por ahora no se reproducen ni se venden.
- **Gallinero** (1 puesto):
  - las gallinas ponen de primavera a otoño y casi nada en invierno, como las de verdad;
  - los huevos son comida nueva, de poca vida, que suma variedad;
  - en invierno comen grano. Sin grano, se van muriendo de a una. Es una presión: el grano compite con el pan.
- **Corral de cabras** (1 puesto, con la quesería al lado):
  - las cabras dan leche de primavera a otoño, y en invierno se secan, también como las de verdad;
  - la leche se pudre en un par de días;
  - la cabrera la convierte en queso con sal (receta: leche + sal → queso), y el queso dura meses. **Es la leche del verano guardada para el invierno**: así resolvían el invierno de verdad.
  - En invierno las cabras comen gavillas, que compiten con la trilla.
