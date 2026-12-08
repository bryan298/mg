# Lo que tienen Manor Lords y Farthest Frontier que Salmar no tiene (7-dic)

Pedido del usuario: "revisá lo que tiene Manor Lords y Farthest Frontier que nos hace falta". Es la comparación de sus edificios y sistemas contra lo nuestro. Cada fila lleva uno de estos veredictos:

- **conviene**;
- **más adelante**;
- **ya decidido**: lo resolvió el usuario;
- **no hace falta en Salmar**.

No se implementa nada desde acá.

## De dónde sale

- **Las listas de edificios y bienes:**
  - salen de un solo agregador, Bloxodes: [Farthest Frontier, 84 edificios](https://bloxodes.com/wiki/farthest-frontier/buildings), [sus 68 bienes](https://bloxodes.com/wiki/farthest-frontier/resources-and-goods) y [Manor Lords, 56 edificios](https://bloxodes.com/wiki/manor-lords/buildings);
  - las tres páginas dicen "actualizado el 1-nov-2026" y ninguna dice la versión del juego;
  - por eso acá no se copian sus niveles ni sus proporciones;
  - algunos edificios de Farthest Frontier aparecen solo ahí, y van marcados *sin verificar*: Arborist, Preservist, Guild Hall, los monumentos y la Pastry Shop.
- **Los sistemas** (enfermedades, saqueos, ánimo, mercado, comida) salen de nuestras investigaciones anteriores, que citan guías oficiales y foros:
  - `amenazas_salud.md`;
  - `animo_mercado.md`;
  - `comida_ff_ml.md`;
  - `caza_pieles_ropa.md`;
  - `invierno.md`.
- **Para los campos** se leyeron también la [guía oficial de Farthest Frontier](https://www.farthestfrontier.com/guide/gameplay/farming), [PC Gamer](https://www.pcgamer.com/farthest-frontier-crop-rotation-guide) y [GameSkinny](https://www.gameskinny.com/tips/farthest-frontier-farming-guide/).
- **"Nosotros hoy"** sale del código:
  - los edificios, de `Sites.BUILDINGS`;
  - los bienes, de `PeopleBalance`;
  - para los sistemas se buscaron las palabras en castellano y en inglés; no aparecen comercio, saqueo, incendio, plagas, compost, deseabilidad, moneda, herramientas que se gastan, cercas, torres, contagio, ratas ni sótano.
- **El GDD** (`docs/SALMAR_GDD.txt`) ya tenía una sección "Lo que toma de Manor Lords y Farthest Frontier". Lo que dice el GDD se cita como "estaba en el plan", no como compromiso: el mismo GDD todavía trae la Crónica, que el usuario descartó.

## Lo que ya tenemos de los dos

- **Campos y comida:**
  - campos trazados a mano, con rotación de tres años, barbecho y fertilidad;
  - molino y panadería;
  - caza con carne y pieles, y pesca;
  - recolectora con bayas y hierbas;
  - sal, saladero y ahumadero.
- **Oficios:**
  - curtiduría y zapatería;
  - lino, telar y sastrería;
  - aserradero, cantera, barrero y horno de tejas;
  - leñador y leñera que replantan (el Forester de Manor Lords).
- **Guardar y repartir:**
  - depósito, almacén y granero con techo, donde se pudre más lento;
  - mercado con repartidor y radio;
  - carretillas y bueyes por caminos.
- **La gente:**
  - pozo contra la disentería y curandera con hierbas;
  - casas que suben de nivel por lo que tiene su gente;
  - cementerio, fosa y luto;
  - partos y llegadas por mar;
  - ánimo que, en los extremos, hace irse a una familia.
- **Peligros y clima:**
  - lobos y jabalíes, la pelea y la campana;
  - invierno con leña, abrigo y resfrío.

En eso estamos a la par o por encima de los dos juegos en el arranque.

## Lo que falta, por tema

### Comida

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Gallinas: huevos, y carne cada tanto | ML: gallinero en el patio de la parcela. FF: Chicken Coop | No hay | **Conviene.** Da comida todo el año, también en invierno, que es el cuello de botella medido. Edificio nuevo: pide imagen. |
| Cabras o vacas: leche y queso | ML: cabras en el patio (leche, carne y cuero cada tercer ciclo) y quesero (leche + sal). FF: Goat Barn, Barn y Cheesemaker | El queso existe (ícono, color, pila en el granero) pero solo como carga del naufragio: **nadie lo hace** | **Conviene.** Cierra un bien que ya está dibujado y usa la sal que ya hacemos. Pide imagen. |
| Frutales: manzanas | ML: huerto en el patio (manzanas, peras y membrillos; se cosecha en septiembre y los árboles jóvenes rinden menos). FF: Arborist *(sin verificar)* | Las manzanas también son solo carga del naufragio, **sin productor** | **Conviene, después de los animales.** Tarda en rendir: es plan de años, no alivia el primer invierno. Pide imagen. |
| Huerta: repollo, zanahoria, remolacha | ML: huerta en el patio. FF: verduras, raíces y porotos en el campo | Nabo y habas en el campo | **No hace falta en Salmar.** Ya lo da el campo. |
| Hongos, nueces y verduras de monte | FF: la recolectora | Bayas y hierbas | **Más adelante.** Solo suma variedad. |
| Conservas de fruta y verdura | FF: Preservist *(sin verificar)* | Sal y humo | **No hace falta en Salmar.** Ya conservamos con sal y humo. |
| Miel y cera | ML: apiario (con mejora de desarrollo). FF: Apiary | No | **Más adelante.** |

### Guardar y conservar

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Sótano | FF: Root Cellar. Lo que se pudre baja ×1,5; el granero, ×2 (`comida_ff_ml.md`) | El granero con techo ya pudre más lento (`HOME_ROT`) | **No hace falta en Salmar por ahora.** Lo que más se pudre, el pescado y la carne frescos, se resuelve con sal y humo, no con techo. |
| Toneles | FF: Cooper; los barriles bajan lo que se pudre | No | **Más adelante.** |
| Ratas | FF: comen lo guardado y el Rat Catcher las caza; según la wiki traen enfermedad (`amenazas_salud.md`). GDD: "ratas en los graneros" | No | **Conviene.** Es presión: un granero lleno cuesta algo. Es un sistema con un oficio; el edificio pide imagen. |

### Materiales y oficios

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Hierro, carbón, carbonera, fundición y herrería | ML: minas, carbonera y herrería. FF: Coal Mine, Iron Mine, Foundry y Blacksmith | No | **Ya decidido:** el metal viene más adelante. |
| Herramientas que se gastan | FF: herramientas para trabajar, que se gastan y hace la herrería. ML: herramientas para mejoras y armas | No | **Más adelante, con el metal.** Es presión: cuando llegue, conviene. |
| Ovejas, lana y ropa de lana | ML: ovejas → lana → hilo → ropa | Lino y abrigo de piel | **Ya decidido:** el abrigo mejor, con otras telas, va después. |
| Cal, mortero y piedra labrada | ML: horno de cal y cantero | La casa de piedra usa piedra cruda | **Más adelante.** |
| Jabón, velas, cestas, cerámica, muebles, vidrio, papel y libros | FF: lujos que piden las casas grandes | No | **No hace falta en Salmar por ahora.** Son de pueblo de cientos; con 30 náufragos no pesan. |
| Carreta | FF: Wagon Shop | Carretillas y bueyes | **No hace falta en Salmar.** |

### Ánimo y sociedad

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Templo | ML: la iglesia sube la aprobación (`animo_mercado.md`). FF: Temple y Shrine (espiritualidad). GDD: el templo de las mareas | El ánimo sale solo de las necesidades | **Más adelante; conviene cuando el ánimo pida algo más que comer y abrigarse.** Pide imagen. |
| Taberna y cerveza | ML: maltería → cervecería → taberna; suma aprobación. FF: Brewery → Pub | No | **Más adelante.** Pide cebada (o trigo), malta y dos edificios. |
| Fiestas | FF: Festival Pole. GDD: una fiesta por estación, como edicto | No | **Más adelante.** Poco arte; es una decisión del jugador, no una ayuda. |
| Escuela, teatro, biblioteca y academia | FF | No | **No hace falta en Salmar.** El GDD avanza con los manuales de los faros, no con investigación. |
| Deseabilidad | FF: la casa sube por lo que tiene cerca (pozo y mercado suman, talleres sucios restan) | La casa sube por comida variada, leña, ropa, pan y zapatos | **No hace falta en Salmar por ahora.** Lo nuestro ya pide cosas concretas, y sería otra capa de cálculo. |

### Salud

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Contagio | FF: tisis, tifoidea, cólera, gripe, viruela, peste y resfrío se contagian (`amenazas_salud.md`) | No se contagia ni mata solo. `sickness.gd`: "las dos cosas las decide el usuario" | **Decisión del usuario, pendiente.** Es presión; encaja con no facilitar. |
| Más enfermedades | FF: intoxicación, hongos y otras, cada una con su defensa (jabón, compost, zapatos) | Disentería y resfrío | **Más adelante.** |
| Letrinas y compost | FF: Compost Yard. GDD: letrinas | No | **Más adelante,** junto con el abono de los campos. |

### Campos

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Abono | FF: el compost sube la fertilidad al empezar la rotación ([guía oficial](https://www.farthestfrontier.com/guide/gameplay/farming), [PC Gamer](https://www.pcgamer.com/farthest-frontier-crop-rotation-guide)) | Rotación con barbecho | **Más adelante.** |
| Malezas y plagas | FF: malezas y plagas en los campos. GDD: "plagas en los cultivos" | No | **Más adelante.** Es presión y casi no pide arte. |

### Amenazas y defensa

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Saqueadores | FF: saquean; los desarmados huyen y los armados defienden (`amenazas_salud.md`). ML: bandidos. GDD: los Saqueadores de la Bruma, un pilar del juego | Lobos y jabalíes | **Conviene, pero es lo más grande de la lista:** pide ataque con objetivo, defensa, armas y arte. |
| Empalizada, portones y torres | FF: las cercas frenan a la fauna; la torre lleva 1 o 2 arqueros (`amenazas_salud.md`) | La campana | **Con los saqueadores.** |
| Milicia y cuartel | ML: escuadras. FF: Barracks | El cazador defiende | **Con los saqueadores.** |
| Incendios | FF: las casas se queman. ML: el pozo sirve para apagar | El rayo se dibuja; el incendio está anunciado en el código (`Events`, `weather_planner`) | **Conviene.** Es presión: las casas ya queman leña y el rayo ya cae. No pide edificio nuevo, sí arte de fuego. |
| Osos | FF | Lobos y jabalíes | **Más adelante.** |

### Economía y progreso

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Comercio | ML: Trading Post (regiones y comerciantes). FF: Trading Post con mercaderes de paso. GDD: el mercader que llega por mar | No | **Conviene, más adelante.** Es la salida de lo que sobra y la entrada de lo que no se hace, como el hierro antes de tener mina. Pide barco y muelle. |
| Moneda, impuestos y oro | ML: impuestos y tesoro. FF: oro e impuestos del mercado | No | **No hace falta en Salmar.** En el GDD la moneda es la sal-de-luz. |
| Edificios que se abren por nivel del pueblo | FF: Town Center de 4 niveles, por población y edificios. ML: puntos de desarrollo al subir de nivel | Todo se puede construir desde el principio | **Más adelante, por los faros,** como dice el GDD. |
| Regiones, señor, influencia, ejércitos, caballería y armaduras | ML (y la caballería de FF) | No | **No hace falta en Salmar.** Salmar es una aldea en islas; el GDD lo resuelve con barcos y facciones. |
| Gremios y monumentos | FF *(sin verificar)* | No | **No hace falta en Salmar.** |

### Logística y mundo

| Qué | Manor Lords / Farthest Frontier | Nosotros hoy | Veredicto |
|---|---|---|---|
| Refugio Temporal | FF | No | **Ya decidido: descartado** (7-dic, "vivir cerca del trabajo"). |
| Puentes | FF: de madera y de piedra | No | **Más adelante,** si vuelven los ríos o cuando haya varias islas. Los ríos se borraron el 2-dic. |
| Parcelas con patio que produce | ML: la parcela se dibuja libre y el patio da huerta, gallinas, cabras o taller | Choza → casa → casa de piedra | **Decisión de diseño** si se hacen las gallinas y las cabras: en el patio de la casa (como ML) o en su propio edificio (como FF). |

## Lo que recomiendo, en orden

Con los criterios del usuario: presión y no ayudas, lo que alivia el invierno, y el costo de arte.

1. **Gallinas y cabras (con queso).**
   - Dan comida todo el año, contra el cuello de botella medido: la comida de invierno.
   - Cierran dos bienes que ya existen: el queso, y la sal como insumo.
   - Pide imagen de referencia y la decisión de patio o edificio.
2. **Incendios.**
   - Ponen presión sin edificio nuevo: el rayo ya cae y las casas ya queman leña.
   - Se defienden con el pozo y con la distancia entre casas, que es una decisión del jugador.
3. **Ratas en el granero.**
   - Le ponen un costo a acumular, y suman un oficio.
   - El edificio pide imagen.
4. **Frutales:** el productor de las manzanas, a varios años.
5. **Saqueadores, con la empalizada y la milicia:** es el pilar grande del GDD y el trabajo más largo; conviene encararlo cuando la economía de la aldea esté cerrada.

Quedan a decisión del usuario el contagio y la muerte por enfermedad. Lo demás va más adelante o no hace falta, como dicen las tablas.
