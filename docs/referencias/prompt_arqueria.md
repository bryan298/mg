# Prompt de referencia: la arquería, los arcos y las flechas (7 de diciembre)

Pedido del usuario: "¿torre de arqueros? hace falta crear los arcos… ¿arcos que también usen los cazadores?". Hoy el cazador caza con un arco que nadie fabricó: el arco y el carcaj se dibujan solos (`PeopleView`, `_bow_mesh`). En Farthest Frontier el arco y las flechas los hace el flechero (Fletcher) con madera; el cazador rinde mejor con armas a distancia y la torre de vigía lleva guardias con arco (`docs/investigacion/amenazas_salud.md`, `caza_pieles_ropa.md`). Va primero porque la torre los necesita.

La imagen va en `docs/referencias/defensa/arqueria_1.jpg`. Mientras no llegue, la arquería no se modela.

```
A single concept-art reference sheet for a medieval survival city-builder video game (like Farthest Frontier and Manor Lords), low-poly faceted art style, flat-shaded triangles, soft shadows, tilt-shift diorama look, 3/4 top-down RTS camera. Blocky voxel-like villagers with simple square heads (Minecraft-like proportions, medieval wool clothes). Setting: a small village of shipwreck survivors on a temperate island: log huts with golden thatched roofs, green meadows, an oak and pine forest edge.

Arrange the sheet in labeled panels, all in the same style:
1. "Bowyer's workshop": a small open workshop, clearly a workplace and not a house: a lean-to roof of planks on four posts with no walls; under it a sturdy workbench with a wooden vise holding a bow stave, wood shavings on the ground; a tall rack with long pale bow staves drying; a barrel full of finished arrows with feathered ends up; a small table with bundles of arrow shafts, a bowl of grey goose feathers and coils of flax string; two finished bows and a quiver hanging from a post; a stack of split logs waiting.
2. "Construction stages": the same workshop in three steps: the four posts and the workbench frame, the roof beams and the empty rack without roof, and finished.
3. "The bowyer at work": a villager shaving a bow stave in the vise with a drawknife, another binding feathers to arrow shafts at the small table, and a third testing a strung bow by drawing it.
4. "The hunter": a hunter in a green-brown hood with a bow in the left hand and a leather quiver of arrows on the back, crouching at the forest edge; next to him the same hunter empty-handed, to compare.
5. "Goods": close-up of a finished longbow (pale wood, dark grip wrap, taut flax string), a bundle of twelve arrows tied with string (grey feather fletching, dark tips), and a leather quiver.
6. "Icons": round bronze-rimmed medallion icons on parchment for: bowyer's workshop (the lean-to with the bow rack), bow (a strung longbow), arrows (a bundle of arrows).

No text other than short panel labels. Consistent palette: meadow green and olive, timber and planks warm brown, bow staves pale yellow wood, flax string off-white, feathers grey and white, arrow tips dark grey, leather quiver dark brown, hunter's hood green-brown.
```

## Qué quiero ver
- **Que no sea una casa:** un alero abierto con el banco, la prensa y el estante de duelas a la vista.
- **El arco y el haz de flechas** se tienen que leer como cosas distintas a la leña y a los tablones.
- **El cazador con arco y carcaj y sin ellos**, para que se note cuando le falta.

## La lógica pensada (PROPUESTA, para decidir con el usuario)
- **Arquería** (1 puesto): un taller con dos recetas: 1 tablón y 1 de lino (la cuerda) dan 1 arco; 1 tronco da un haz de 12 flechas.
- **El cazador necesita arco y flechas:** gasta una flecha por tiro y el arco se gasta (como la ropa) después de varias presas. Del naufragio vienen 2 arcos y unas flechas, para que el primer cazador no espere. Sin arco, no caza y dice por qué.
- **La torre de vigía** (después, con la empalizada) usa los mismos arcos y flechas.
