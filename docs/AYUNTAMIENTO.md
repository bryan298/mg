# El ayuntamiento y el arranque sin carpas (propuesta del 8 de diciembre)

Pedido del usuario (8-dic): "sigamos con el ayuntamiento, como Farthest Frontier: que hasta cierto nivel de ayuntamiento
podamos construir x cosas, vamos desbloqueando construcciones. Las tres carpas del inicio prefiero quitarlas: en Manor
Lords o Farthest Frontier lo primero es hacer una choza para que esa gente se vaya a vivir ahí". Esto es la propuesta,
para decidir con él antes de tocar el código. Los números son PROPUESTOS.

## Lo investigado

**Farthest Frontier** (wikis de la comunidad y guías, sin confirmar en el juego):
- El Town Center es el primer edificio de un asentamiento nuevo y tiene cuatro niveles (1 → 2 → 3 → 4).
- Para subir al 2: un pozo, 30 de atractivo, 2 tipos de comida y una hierba, y 5 tablones + 2 troncos.
- Para el 3: 25 viviendas de nivel 2. Para el 4: 25 casas grandes.
- Lo que desbloquea cada nivel:
  - nivel 2: el puesto de comercio, la escuela, la biblioteca, la bóveda;
  - nivel 3: la casa grande y el depósito grande;
  - nivel 4: la mansión, el gran templo y la cripta.
- Algunos edificios piden además una tecnología; otros, un edificio anterior en pie (el puesto de comercio pide un almacén y un aserradero).
- Con combate, el Town Center es también el refugio y la primera defensa.

**Manor Lords:**
- Las familias del arranque llegan sin casa y viven en carpas de "sin techo". Esas carpas se van cuando se hacen las parcelas, y mientras haya gente sin casa baja la aprobación.
- Lo primero en casi todas las partidas es madera y parcelas.
- No tiene ayuntamiento: lo que se desbloquea sale de los puntos de desarrollo de la región.

Fuentes:
- [Farthest Frontier, el Town Center](https://www.farthestfrontier.com/?p=1756)
- [Lista de edificios de la comunidad](https://bloxodes.com/wiki/farthest-frontier/buildings)
- [Guía de atractivo de TechRaptor](https://techraptor.net/gaming/guides/farthest-frontier-desirability-guide)
- [Guía de Manor Lords en la tienda de Epic](https://store.epicgames.com/news/manor-lords-guide-how-to-survive-your-first-two-years)
- [Las parcelas en PC Gamer](https://www.pcgamer.com/games/city-builder/manor-lords-burgage-plot)

## Mi opinión

- **El ayuntamiento con niveles es buena idea** y encaja con lo que ya tenemos.
- **Ya hay casas que suben de nivel** (choza → casa → casa de piedra, con requisitos de comida variada, leña, ropa, pan y zapatos). El ayuntamiento puede pedir casas de cierto nivel, como Farthest Frontier.
- **Ordena el arranque:** hoy el menú ofrece 38 edificios desde el día 1.
- **Le da al jugador metas claras**, sin hacer nada por él (no es una ayuda automática: es una regla de qué se puede construir).
- **Sacar las carpas también me parece bien:** obliga a que lo primero sea la choza.
- **Pero las carpas no son solo un dibujo:** en el código (unas 150 referencias) son el lugar al que vuelve todo el que no tiene casa, para dormir, calentarse, refugiarse de los lobos, y donde espera la familia que llega.
- **Propongo** que ese lugar quede, pero como dormir al raso: unas mantas en el suelo junto a lo salvado del naufragio, sin techo, que se van cuando todos tienen casa. Así funciona en Manor Lords: hay un lugar de "sin techo", y es malo estar ahí.

## La propuesta

### 1. El arranque, sin carpas
- **Mantas al raso:** las tres carpas se van. Los náufragos duermen al raso sobre mantas en el suelo, junto a las pilas del naufragio. Cada manta aparece donde duerme alguien sin casa y se va cuando nadie la usa.
- **Peor que la carpa:**
  - la lluvia los moja;
  - de noche con frío se resfrían más;
  - el ánimo baja ("duerme al raso"), como la aprobación de Manor Lords.
- **Hay que hacer la choza antes del otoño:** se arranca en primavera, con 8 náufragos, y dos chozas alcanzan para todos.
- **Los avisos cambian:** el de "duermen en la carpa sin casa" pasa a "duermen al raso: hacé una choza".

### 2. El ayuntamiento, un edificio con cinco niveles (decidido por el usuario el 8-dic)
- Se construye como cualquier obra y sube de nivel como la casa: una mejora con material, trabajo y requisitos que la ficha muestra como lista con tildes.
- El modelo cambia en cada nivel.
- Uno solo por aldea.
- **Las torres de arquero.** El usuario pidió que la casa comunal habilite una y cada nivel una más: el tope es el nivel (1 a 5, PROPUESTO). La torre es la de vigía (el modelo ya está, con el puesto del arquero): un arquero arriba tira con arco y flechas (`Archery`) a lo que se acerca.

| Nivel | Cómo se llega | Torres | Lo que desbloquea |
|---|---|---|---|
| **Antes del ayuntamiento** (sobrevivir) | — | 0 | choza, depósito, recolectora, leñador, leñera, pescador, pozo, fosa común, y el ayuntamiento |
| **1 · Casa comunal** | se construye: 10 troncos y 4 piedras; pide 2 chozas con gente | 1 | cazador, granja, granero, almacén, aserradero, cantera, barrero, curandera, cementerio, campana, **torre de vigía, arquería** |
| **2 · Salón del pueblo** | mejora: 6 tablones, 4 piedras y 4 troncos; pide 5 casas con gente, un pozo y 2 tipos de comida en 3 días | 2 | carbonera, salina, saladero, molino, panadería, gallinero, corral de cabras, corral de bueyes, mercado, empalizada, portón |
| **3 · Ayuntamiento** | mejora: 8 tablones, 8 piedras; pide 8 casas con gente, 3 tipos de comida y hierbas en las pilas (como el nivel 2 de Farthest Frontier) | 3 | horno de tejas, telar, sastrería, zapatería, curtiduría, ahumadero; las casas pueden subir a **casa** |
| **4 · Gran ayuntamiento** | mejora: 12 piedras, 8 tejas, 6 tablones; pide 6 casas de nivel 2, y ropa y leña en todas las casas | 4 | mina de hierro, horno de metales; las casas pueden subir a **casa de piedra** |
| **5 · Salón del concejo** | mejora: 16 piedras, 10 tejas, 8 tablones y 4 lingotes; pide 6 casas de piedra y pan | 5 | lo que viene (el comercio y lo que el usuario quiera sumar) |

- **Desde dónde se hace cada material.** Lo que pide un material se desbloquea en un nivel donde ese material ya se hace:
  - las tejas salen del horno de tejas (nivel 3) y las pide el nivel 4;
  - los tablones salen del aserradero (nivel 1);
  - los lingotes salen del horno de metales (nivel 4) y los pide el nivel 5.
- **Los números son PROPUESTOS.** Los va a decir el año emulado: el nivel 2 en el primer año, el 3 en el segundo.
- **Lo que viene:** el usuario quiere sumar algo al principio de todo ("después te cuento").

### 3. El menú, con el nivel
- Lo que todavía no se puede sale en su tarjeta con el candado que ya existe ("Pide el ayuntamiento de nivel 2"), no escondido. Así el jugador ve qué viene.
- El ayuntamiento va en la pestaña Aldea.
- Las teclas de un edificio bloqueado no lo prenden.

### 4. La ficha del ayuntamiento
- El nivel de ahora, lo que pide el que sigue (con tildes, como la de la casa), el botón de mejorar y lo que desbloquea cada nivel con sus retratos.

### 5. Lo que hay que cuidar
- **Partidas guardadas de antes:** se cargan con todo desbloqueado (nadie pierde lo construido). Un edificio de un nivel que todavía no se alcanzó y que ya estaba hecho sigue andando.
- **El jugador emulado** (`partida_emulada.gd`, la aldea que se arma sola en las corridas de 84 días) tiene que aprender a hacer el ayuntamiento y mejorarlo. Si no, las corridas no pasan del arranque. Es la parte más grande del trabajo.
- **Las sondas** que ponen edificios de nivel alto tienen que poder desbloquear (un "todo desbloqueado" para pruebas).
- **La campana de refugio y la defensa:** más adelante el ayuntamiento puede ser también el refugio, como en Farthest Frontier. No va ahora.

## Lo que decidió el usuario (8-dic)
1. Mantas al raso en lugar de las carpas.
2. La tabla como se recomendó, con cinco niveles, y torres de arquero: una con la casa comunal y una más por nivel.
3. Lo bloqueado se ve en el menú con el candado y su motivo.
4. Las partidas guardadas de antes se cargan con las reglas nuevas: lo construido sigue andando, y lo nuevo pide el nivel del ayuntamiento.

## Lo que decidí al hacerlo (8-dic, con el revisor)
- **La arquería pasa al nivel 1**, con la torre. El vigía gasta arcos y flechas como el cazador, y del naufragio vienen 2 arcos
  y 24 flechas: si la arquería esperaba el nivel 2, el primer vigía se llevaba el segundo arco y el aviso de "los hace la
  arquería" mandaba a un edificio que no se podía poner.
- **El ayuntamiento no se demuele**, como el centro del pueblo de Farthest Frontier. Una obra de ayuntamiento sí se cancela.
- **El tope de torres cuenta las terminadas y las obras**; una torre demolida libera su lugar.
- **El vigía (Watchtower):** arriba de la torre, en el puesto del modelo (a 4 m), le tira a todo lobo o jabalí a 30 m o menos
  (no a los ciervos: esos son del cazador y su límite). Vigila de a turnos cortos (25–45 s), como el mercader en su puesto,
  para que el hambre, la sed, el frío y el sueño lo bajen. Arriba no lo alcanzan. Lo que mata queda para la cabaña del
  cazador más cerca (Farthest Frontier: la torre junto a la guarida da carne y pieles). Los números son PROPUESTOS.
- **Las mantas:** cada uno tiene su lugar (hasta 18 alrededor de cada carpa vieja, a unos 2 m), lejos de las pilas, el pozo
  y el centro del campamento; se acuestan en ronda alrededor del centro. Al raso se los ve, y los lobos también: dormir sin casa es peligroso.
  Para el descanso cuentan como antes los de la carpa (`Person.resting`); la alarma, la campana y el gruñido del jabalí sí
  los despiertan, porque los ven (`out_of_reach`; la revisión de Gemini encontró que el gruñido no lo hacía).
