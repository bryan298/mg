# El invierno: cómo lo resuelven Farthest Frontier y Manor Lords (7-dic)

Pedido del usuario: "¿Qué pasa en el invierno en Manor Lords y Farthest Frontier? ¿Siguen produciendo o se van a su casa, dentro de su aldea? Mejor investiguemos así salimos de la duda".

Vino de la emulación de 84 días con la noche nueva (`docs/ALDEANOS.md` 5.39): los resfríos del invierno se triplicaron en la semilla 77 (de 41 a 122) y subieron de 60 a 90 en la 314.

## Lo encontrado

**En los dos juegos la gente sigue trabajando en invierno.** Nadie se va a su casa a esperar la primavera. Lo que se para son los trabajos de la estación:
- **Manor Lords:** los campos y las bayas no dan nada, y las familias asignadas a eso "no hacen nada" hasta la primavera. Las guías aconsejan que el jugador las pase a la caza o a la leña ([Xbox Wire](https://news.xbox.com/en-us/?p=201360), [Prima Games](https://primagames.com/gaming/how-to-survive-winter-in-manor-lords)). La leña que gasta cada casa se duplica en invierno ([Xbox Wire](https://news.xbox.com/en-us/?p=201360)); según guías de jugadores, también la comida (sin fuente oficial).
- **Farthest Frontier:** según jugadores, los granjeros quedan ociosos en invierno y vuelven en primavera ([foro de Crate](https://forums.crateentertainment.com/t/idle-farmers/115935?page=2)). Los demás oficios siguen.

**El frío que mata es el de la CASA sin leña, no el de trabajar afuera.**
- **Manor Lords:** la única necesidad de frío que describe la guía oficial es la leña de la casa; nada sobre trabajar afuera, la nieve o la ropa ([Xbox Wire](https://news.xbox.com/en-us/?p=201360)). Los que mueren de frío son los que se quedan sin casa ([Steam](https://steamcommunity.com/app/1363080/discussions/0/4355619963547451287/), jugadores).
- **Farthest Frontier:** ante un jugador que veía morir aldeanos de exposición, el desarrollador (Zantai, 2025) respondió que todos los que morían estaban en casas sin leña y que eso era lo esperado ([foro de Crate](https://forums.crateentertainment.com/t/0-9-7-ai-bug-villagers-suiciding-from-exposure/145325)). La guía oficial pone la leña constante como lo primero ([guía de salud](https://www.farthestfrontier.com/?p=1755)).

**Afuera, en Farthest Frontier, protege la ropa y hay un refugio cuando hace mucho frío.**
- Los abrigos de piel "reduce the risk of developing hypothermia when out in the cold" ([guía oficial](https://www.farthestfrontier.com/?p=1755)).
- Los aldeanos "buscan refugio" cuando hace mucho frío. Desde la v0.7.5 consideran también los Refugios Temporales "even outside of extremely cold temperatures" ([notas v0.7.5](https://forums.crateentertainment.com/t/farthest-frontier-v0-7-5/118098)). Esos refugios son para el que trabaja en una mina o un campamento lejano y no llegaría a volver ([guía oficial](https://www.farthestfrontier.com/?p=1755)).
- **Lo que no está documentado:** el umbral de frío que dispara buscar refugio, si va a su casa o al refugio más cercano, y si después vuelve a trabajar. Nadie lo publica.

## Comparado con lo nuestro

- **Igual:** se trabaja en invierno; los campos esperan ("la tierra está helada"); la casa necesita leña.
- **Distinto:** nosotros tenemos un calor por persona que baja afuera (0,9 por hora por cada grado bajo 12°) y el resfrío sale de juntar más de 3 horas de frío (`Sickness.COLD_CATCH_H`).
  - En la semilla 77, con la noche nueva, de los 116 resfríos 61 son "pasó frío": se enferman ADENTRO de su casa CON leña, mientras se calientan, porque llegan con el frío juntado afuera.
  - En Farthest Frontier eso no pasaría: la casa con leña es el lugar seguro.

## Lo que recomiendo (para decidir con el usuario)

1. **(Hecho el 7-dic, `docs/ALDEANOS.md` 5.40.) Adentro de una casa con fuego no se resfría nadie:** el frío juntado se va al calentarse, como en Farthest Frontier, donde se muere solo en la casa sin leña. Va directo al 53 % de los resfríos de la 77.
2. **El abrigo protege de verdad afuera:** hoy suma 6°. Como en Farthest Frontier ("reduce el riesgo"), que con abrigo el resfrío sea bastante menos probable. Antes, medir cuántos tienen abrigo en invierno: 27 de los resfríos de la 77 fueron "afuera, sin abrigo".
3. **Los oficios parados en invierno ayudan** (lo que en Manor Lords hace el jugador a mano): el de los campos, con la tierra helada, como peón (leña y agua a las casas). Al final del invierno de la 77 las casas estaban sin agua ni comida.
4. **(Hecho el 7-dic, `docs/ALDEANOS.md` 5.41.) En otoño, los nacimientos miran la comida del invierno** (en la 314 la comida se acaba hacia el día 86).
5. **Más adelante, el Refugio Temporal**, para el que trabaja lejos.

Lo que NO conviene, por lo investigado: mandar a la gente a su casa por estación o por hora, ni volver a la regla de "que vaya a calentarse cada tanto". Ninguno de los dos juegos lo hace.
