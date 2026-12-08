# Prompt de referencia: el ahumadero, la carne y el pescado ahumados (7 de diciembre)

Sale de la auditoría del cazador (`docs/ALDEANOS.md` 5.38) y de la emulación de 84 días (7-dic, a la tarde): en tres años se pudrían unos 330 pescados frescos (más de los que se comían, en la semilla 77) y entre 58 y 116 trozos de carne, justo cuando el cuello de botella de la aldea es la comida del invierno. Farthest Frontier lo resuelve con el ahumadero, que ahuma carne y pescado. Este prompt va completo porque la imagen se genera aparte, y en inglés porque la otra IA lo entiende mejor. El estilo es el de las anteriores (el almacén, la fase 12, la logística).

La imagen va en `docs/referencias/ahumadero/ahumadero_1.jpg`. Mientras no llegue, el ahumadero no se modela ni se pone en el juego (nada de arte provisorio).

```
A single concept-art reference sheet for a medieval survival city-builder video game (like Farthest Frontier and Manor Lords), low-poly faceted art style, flat-shaded triangles, soft shadows, tilt-shift diorama look, 3/4 top-down RTS camera. Blocky voxel-like villagers with simple square heads (Minecraft-like proportions, medieval wool clothes). Setting: a small village of shipwreck survivors on a temperate island: log huts with golden thatched roofs, green meadows, an oak and pine forest edge, a lake.

Arrange the sheet in labeled panels, all in the same style:
1. "Smoking shed": an open-sided smoking shed, clearly a workplace and not a home: four rough log posts holding a low sloped roof of bark slabs blackened by smoke, no walls (only a short woven-branch windbreak on one side), a long shallow fire trench of stones under three rows of horizontal wooden poles, strips of dark red meat and whole silver fish hanging from the poles, thin grey smoke rising through the racks and out the open sides; a small stack of split firewood and a wooden tray on a stump next to it.
2. "Construction stages": the same shed in three steps: the stone fire trench and the four posts, the poles and racks without roof, and finished with smoke.
3. "The smoker at work": a villager in a leather apron hanging strips of fresh red meat on a pole, another hanging whole silver fish by the tail on strings, and a third feeding the fire with a bundle of firewood.
4. "Smoked goods": close-up of the goods on a wooden tray: a small pile of dark brown smoked meat strips tied in bundles, and a row of whole smoked fish, golden brown with a glossy skin, tied in pairs by the tail; next to a basket of fresh red meat and a basket of fresh silver fish, to compare.
5. "Icons": round bronze-rimmed medallion icons on parchment for: smoking shed (the open shed with smoke and hanging fish), smoked meat (dark brown strips tied with string), smoked fish (two golden brown fish tied by the tail).

No text other than short panel labels. Consistent palette: meadow green and olive, wood warm brown, smoke-blackened bark dark grey brown, smoke light grey, fresh meat deep red, smoked meat dark brown with amber highlights, fresh fish silver blue, smoked fish golden brown, firewood light pale wood.
```

## Qué quiero ver
- **No es una casa** (decisión del usuario, 7-dic): un cobertizo abierto, sin paredes ni puerta, con el fuego en una zanja y la carne y el pescado colgados de varas. Tiene que leerse como lugar de trabajo, distinto de las chozas donde se vive, del saladero (sal, junto a la costa) y del horno de tejas.
- Lo ahumado se tiene que distinguir de lo fresco a simple vista: la carne marrón oscura y en tiras atadas; el pescado dorado y atado de a dos por la cola (distinto también del pescado salado del saladero).

## La lógica pensada (hecha el 7-dic, `docs/ALDEANOS.md` 5.45: la tanda quedó de a 4)
- **Ahumadero** (`ahumadero`), 1 o 2 puestos: un taller con dos recetas que alternan según lo que haya y lo que antes se pudra:
  - carne fresca y leña → carne ahumada: `{de: carne, n_de: 2, a: carne_ahumada, n_a: 2, con: leña, n_con: 1}`;
  - pescado fresco y leña → pescado ahumado: `{de: pescado_fresco, n_de: 2, a: pescado_ahumado, n_a: 2, con: leña, n_con: 1}`.
  - No se achica: solo dura más.
- **Carne ahumada** (`carne_ahumada`) y **pescado ahumado** (`pescado_ahumado`): comida que sacia como la fresca y dura unos 60 días, como el queso. Van al granero (`almacena`). Son dos comidas distintas: suman variedad.
- **Dónde:** junto a la cabaña del cazador o la choza del pescador. La regla del almacén "el insumo al lado de su taller se queda" (`Storage.INPUT_NEAR_M`) hace que lo fresco quede para el ahumadero y no se lo lleven los despenseros.
- **Con el saladero:** los dos sacan pescado fresco; el saladero necesita sal y el ahumadero leña. Lo que se pudre primero va primero (`Storage.urgency`).
