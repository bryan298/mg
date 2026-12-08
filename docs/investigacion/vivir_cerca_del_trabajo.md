# Vivir cerca del trabajo: lo medido y la propuesta (7-dic)

> **Decisión del usuario (7-dic): no se hace.** "Ya mucha facilidad estamos dando; eso ya es problema de cómo gestionen la aldea; tampoco vamos a hacer el juego fácil." Dónde vive cada uno respecto de su trabajo queda en manos del jugador: lo resuelve construyendo casas cerca. Queda lo que ya hay (el puesto al que vive más cerca, la mudanza a la casa más cerca). La medición queda como referencia.

Pedido del usuario después del ahumadero (`docs/ALDEANOS.md` 5.45). La traza del ahumador mostró que caminaba más de lo que ahumaba: el pescado a 61 m, y su choza y su agua también lejos. El ahumadero no era el problema; lo es que el que trabaja lejos vive lejos.

## Cómo lo hacen los otros

- **Farthest Frontier no acerca a la gente a su trabajo.** Según los jugadores, las casas nuevas las ocupa quien llegó último. Uno levantó una casa junto a la mina y se mudaron cuatro que no eran mineros. Ante esa queja, el desarrollador dijo que hay "razones técnicas" y recomendó el **Refugio Temporal** para los que trabajan lejos ([foro de Crate](https://forums.crateentertainment.com/t/why-do-people-move-into-homes-i-build-way-out-by-the-mines-if-no-one-needed-a-home/117806), [otro hilo](https://forums.crateentertainment.com/t/building-homes-near-remote-work-areas/118543)).
- **En Manor Lords lo hace el jugador a mano.** Las guías dicen que hay que levantar las casas al lado de los lugares de trabajo y pasar cada familia al trabajo más cerca ([Gamers Heroes](https://www.gamersheroes.com/game-guides/manor-lords-building-tricks-and-tips/), [PC Gamer](https://www.pcgamer.com/games/city-builder/manor-lords-burgage-plot)). Los jugadores piden que el trabajo elija solo a la familia más cerca ([Reddit](https://lr.us.psf.lt/r/ManorLords/comments/1etspcf/work_places_should_prioritize_the_closest)).
- **Nosotros ya hacemos más que los dos:**
  - el puesto lo toma el adulto libre que vive más cerca (`Jobs.assign`);
  - cada uno se muda a la casa libre más cerca de su trabajo (`Homes.plan`).

## Lo que pasa hoy (medido)

Medido con la traza nueva `lejos=1` de la emulación (84 días, cada 14 días: dónde duerme cada trabajador y a qué distancia le queda su puesto). Se camina a unos 30 m por hora de juego.

| | Mediana | A más de 45 m | A más de 90 m | Los más lejos (día 84) |
|---|---|---|---|---|
| Semilla 77 | 38 a 45 m | 5 a 9 de 13–24 trabajadores | 1 a 5 | pescador 205 m, horno de tejas 170, ahumadero 145, granja 99 |
| Semilla 314 | 30 a 34 m | 3 a 9 de 14–31 | 0 a 3 | pescador 302 m, leñera 106, granja 66, cazador 61 |

- **La mayoría vive cerca:** la mediana es una hora de camino.
- **El problema son unos pocos, muy lejos:** el segundo pescador, en una costa lejana (300 m: 10 horas de camino), el horno de tejas, la leñera junto al bosque, el ahumadero. Son los trabajos que van donde está el recurso, no en la calle.
- **Cerca de esos trabajos no hay casas:** de los que viven a más de 45 m, solo 0 a 5 tienen una casa a 45 m de su puesto, y casi nunca con cama libre. El jugador emulado levanta la casa del pescador junto al PRIMER pescador, pero no junto al segundo ni junto a los demás trabajos lejanos.
- **Cambiar puestos entre dos ayudaría poco:** en la mayoría de las mediciones, de 0 a 2 cambios que ahorran de 0 a 160 m por día de ida. Hubo una excepción, el día 28 de la 77: 2 cambios y 759 m. Los lejos no son lejos porque les tocó el puesto equivocado, sino porque nadie vive ahí.
- **Además están las familias:**
  - una familia se muda solo si entra entera en otra casa;
  - su "lugar" es el promedio de los trabajos de todos;
  - dos familias nunca se intercambian la casa.
  - Si uno es pescador lejos y la pareja trabaja en la aldea, la familia se queda en la aldea.
- **Con la noche nueva** (5.39), el que vive lejos ya no camina a su cama: duerme en el suelo (al 80 %). Pero va y viene por agua, comida y calor (la traza del ahumador: 52 horas yendo a tomar agua a su choza, 36 con frío yendo a su choza).

## La propuesta

Ordenada por lo que recomiendo. Los puntos 1 y 2 van juntos.

1. **Que el juego lo diga** (barato; ninguno de los dos juegos lo hace):
   - en la ficha del edificio, "Su gente vive a 300 m: unas 10 horas de camino por día. Una choza al lado los acercaría";
   - un aviso, una vez, cuando un trabajador queda a más de 90 m (`Families.waiting_text` es el molde).
   - El jugador decide si levanta la casa.
2. **Que la casa cerca del trabajo la ocupe el que trabaja ahí** (`Homes.plan`):
   - hoy se muda el más cerca de su lugar, y una familia solo si entra entera;
   - propuesta: un trabajador que vive a más de 90 m de su puesto tiene prioridad para una cama libre a menos de 45 m de su puesto, aunque eso separe a un soltero de su carpa;
   - para las familias: si todos los que trabajan trabajan cerca de esa casa;
   - y el jugador emulado levanta una choza junto a cada trabajo cuya gente viva a más de 90 m (como ya hace con el primer pescador), para medirlo.
3. **Que el puesto lejano lo tome el que se puede mudar** (`Jobs.assign`): si nadie vive a 45 m de un puesto, ofrecérselo primero a un soltero (se muda solo) o a una familia cuyos trabajadores trabajen todos ahí, antes que al más cerca que no se puede mudar.
4. **Cambiar puestos entre dos** cuando les ahorra 40 m o más (`MOVE_GAIN`), como ya se hace con las casas. Medido, ayuda poco; es barato y queda para después.
5. **El Refugio Temporal** (la respuesta de Farthest Frontier):
   - una construcción chica al lado de un trabajo lejano, donde su gente duerme, se calienta y tiene agua y comida a mano, sin mudarse de su casa;
   - para cuando no conviene una choza (la mina, la costa lejana);
   - pide imagen de referencia, un modelo nuevo y quién lo abastece;
   - lo dejaría para cuando 1 a 3 no alcancen.

Lo que no conviene: mudar gente cada día ni separar familias a la fuerza. Las dos cosas las criticaron en los otros juegos ("no vale el trastorno", y Against the Storm sacó el ir y volver a casa).

## Cómo se mediría

Con la misma traza `lejos=1`: cuántos quedan a más de 90 m, su distancia y las horas que pasan caminando. Y con `oficio=` en el pescador lejano y en el ahumadero: cuánto trabajan contra cuánto caminan. Como antes, 84 días, semillas 77 y 314.
