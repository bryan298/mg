# Los aldeanos: estructura, lógica, IA y hoja de ruta

**Estado:** aprobada por el usuario el 2 de diciembre de 2026, con las tres recomendaciones de la sección 6 (A, B y C). Es la base de los módulos 7 a 12: no se cambia sin reescribirlos.

---

## 1. Lo que tomamos de cada juego

**Manor Lords** (guías y wiki de Hooded Horse):
- La unidad de trabajo es la **familia**: cada clic en el "+" de un edificio pone a una familia.
- Las familias sin puesto **construyen y manejan los bueyes** que llevan troncos y piedra. Los jugadores aprenden a dejar siempre una o dos libres.
- La **aprobación** sale de la variedad de comida, la leña, la ropa, la cerveza y la iglesia. Con aprobación baja, las familias se van.

**Farthest Frontier** (guías, foros de Crate y el sitio oficial):
- **Todos empiezan como peones:** acarrean, talan y pican lo que el jugador marca, preparan el terreno y construyen. Cada edificio tiene **cupos** que se suben a mano.
- El que tiene hambre va al **depósito de comida más cercano**. Si su casa no tiene leña en invierno, **deja el trabajo para ir a buscarla**.
- El **mercado** reparte a las casas que tiene cerca.
- **Lo que más se critica en sus foros:**
  - peones que quedan "deambulando sin poder trabajar" sin que el juego diga por qué;
  - en aldeas de 500 personas, el reparto no da abasto y la gente se congela con el almacén lleno.

**Lo que manda el jugador y lo que hace la gente sola** (investigado de nuevo el 3 de diciembre, a pedido del usuario: "uno le indica a los aldeanos qué hacer"):
- **En ninguno de los dos se le da una orden directa a un aldeano** (salvo los soldados). Se manda con cuatro herramientas:
  1. **Marcar recursos** (Farthest Frontier, herramienta Cosechar, tecla H): se arrastra un recuadro sobre árboles, piedras y matas; los peones libres los talan, pican o juntan. Cosechar saca las bayas sin destruir la mata; Despejar saca todo. En Manor Lords, cada campamento de trabajo tiene su **zona de trabajo** que el jugador ajusta.
  2. **Poner obras:** los peones (Farthest Frontier) o las familias sin puesto (Manor Lords) llevan el material y construyen. En Farthest Frontier se fija cuántos constructores como máximo y se marcan prioridades.
  3. **Cupos de trabajo:** "+" y "−" en cada edificio (por familia en Manor Lords, por persona en Farthest Frontier, que además tiene la ventana de Oficios con P). **Ninguno de los dos llena los cupos solo** (en Farthest Frontier los jugadores lo piden en los foros); la decisión C de acá lo hace como ayuda y lo que fija el jugador no se toca.
  4. **Prioridades** de obras y recursos.
- **Lo que la gente hace sola:** cuidar lo suyo. En Farthest Frontier el que tiene hambre va a la fuente de comida más cercana (sótano, mercado, refugio, campo cosechado), toma agua de los pozos y en invierno vuelve a su casa por leña. En Manor Lords el mercado reparte comida y leña a las casas.
- **El que no tiene puesto no pasea:** es el peón disponible (acarrea, construye, junta lo marcado). Sin nada que hacer, espera. Los guías de Manor Lords aconsejan dejar siempre una o dos familias libres para que las obras sigan.
- **El arranque:** Manor Lords da familias sin casa, un buey y pilas chicas de recursos; Farthest Frontier, una carreta con provisiones (de 4 a 16 meses según la dificultad) que sirve de depósito móvil.
- *Fuentes: sitio oficial de Farthest Frontier (farthestfrontier.com, "Basics" y "Professions"), su wiki de fans, los foros de Crate y de Steam; wiki de Hooded Horse para Manor Lords, Game8, Dot Esports, Gamepressure, PC Gamer, Siliconera y la guía de la tienda Epic.*

**RimWorld** (el estándar del género para la IA de colonos), dos ideas probadas:
- **prioridades de trabajo** por persona y tipo de trabajo;
- **reservas**: quien va a buscar algo lo reserva, así dos no hacen lo mismo.

**Nuestro GDD ya decide:**
- **IA por utilidad:** cada acción recibe un puntaje según las necesidades, la hora, el rasgo, el clima y los recuerdos. Gana la de mayor puntaje, y **el puntaje se puede ver en pantalla**.
- **Memoria** de los últimos 10 hechos de cada aldeano, que cambian los puntajes por un tiempo.
- **El día típico:**
  - alba: agua y desayuno en casa;
  - mañana: trabajo;
  - mediodía: comida en el fogón comunal;
  - tarde: trabajo y acopio para la casa;
  - atardecer: plaza;
  - noche: sueño.
- **Necesidades:** hambre, sed, calor, descanso, salud y ánimo. También rasgos, vínculos, vejez, parejas, hijos, funerales y la Crónica.
- **Control indirecto:** zonas, prioridades, puestos y edictos.
- **Tres niveles de simulación:**
  - completo, cerca de la cámara;
  - reducido, lejos, cada 8 cuadros;
  - estadístico, para las otras islas.
- **300 aldeanos** a 60 FPS. Los lejanos van con la animación en textura (VAT) y MultiMesh.

---

## 2. Lo que nos enseñó el juego viejo, y qué responde el diseño

| Lo que falló (auditoría y partidas emuladas) | Lo que lo evita acá |
|---|---|
| Nadie terminaba la jornada: un indicador que nunca volvía a falso | La rutina no es un indicador: el puntaje la decide de nuevo en cada decisión (3.3) |
| Quien tenía casa no podía comer del granero | Comer es "ir a la comida accesible más cercana": casa, fogón, almacén o mercado (3.6) |
| Recursos que desaparecían al depositar o al interrumpir | **Ley de conservación:** ningún objeto desaparece sin consumo o producción, y una prueba lo controla siempre (3.5) |
| Reservas que no se liberaban | Toda reserva tiene dueño y vencimiento; interrumpir libera todo (3.4) |
| Lo cargado se pisaba al arrancar | Regla 10 (ya hecha) |
| Lo lejano caminaba a 1/8 de la velocidad | Regla 11 (ya hecha y medida) |
| Necesidades en C++ con un número fijo de estados | Todo en GDScript; las necesidades miran el **tipo de actividad**, no el estado |
| Partida 1: áreas de trabajo vacías y decisiones que nadie tomó | Valores por defecto sensatos; el puesto se muda solo al recurso más cercano y avisa dónde |
| Partidas 2 y 4: una obra se llevaba a todos los acarreadores | Reparto justo con tope por obra; primero se termina lo que ya tiene materiales |
| Partidas 4 y 5: obras a las que nadie llegaba | Con la malla se sabe ANTES de ir: un camino que no llega marca la obra inalcanzable y avisa con el lugar |
| Partidas 3 y 5: el invierno sin reservas | Un **intendente** de la aldea fija reservas objetivo por estación y sube solo la prioridad de comida y leña |
| Partida 6: morían de frío con leña y casa | El frío puntúa alto: volver a calentarse gana antes de llegar a peligro |
| Los FPS caían a ×8 | Regla 11: un bucle, presupuesto por cuadro, medido a ×1 y ×5 |

---

## 3. Las bases (lo que no tiene vuelta atrás)

### 3.1 Datos, no nodos

La persona es **datos** (`Person`, RefCounted), no un nodo de la escena.

```
People      el registro: personas por id (estable, nunca se reusa), familias y hogares
PeopleSim   UN bucle (regla 11): necesidades, decisiones y planes, con LOD de simulación
PeopleView  el dibujo: lee la posición y lo que hace cada uno; su propio LOD de dibujo
TaskBoard   los trabajos de la aldea, con prioridades y reservas
Stocks      dónde está cada objeto: depósitos, pilas en el suelo, en manos de alguien
```

**Por qué no tiene vuelta atrás:** con los datos separados del dibujo se puede:
- simular **sin dibujar**: el jugador emulado corre un año de juego en minutos, sin ventana;
- guardar todo entero (regla 10);
- llegar a 300 sin 300 nodos con `_process`;
- dibujar cerca con esqueleto y lejos con MultiMesh sin que cambie la lógica.

El juego viejo hacía al revés: la lógica vivía en el nodo del aldeano. Eso es lo que lo ataba.

### 3.2 Qué datos tiene una persona

- **Identidad:** id, nombre, sexo, día de nacimiento, familia, hogar, dos rasgos y aspecto (sale de la semilla).
- **Cuerpo:** posición, camino (`PathWalk`), lo que lleva (tipo y cantidad, con dueño), la vida (`health`, 0 a 100: en 0 muere; se ve con una barrita sobre la cabeza al recibir daño, como en Farthest Frontier, y F3 pasa a todas o ninguna), enfermedades y heridas.
- **Necesidades:** hambre, sed, calor y descanso (0 a 100), y la salud. El ánimo se calcula (3.8).
- **Trabajo:** puesto (un edificio) u oficio de peón, la experiencia en cada oficio y sus preferencias.
- **Mente:** lo que hace ahora (un plan y en qué paso va), los últimos 10 recuerdos, los vínculos (pareja, padres, hijos, amistades y rencillas, con un valor) y el porqué de su última decisión.
- **Historia:** lo que va a la Crónica.

Todo es datos simples, así que todo se guarda.

### 3.3 Cómo decide: tres capas

```
 La aldea (el capataz)          arma los trabajos: producir, construir, acarrear, recolectar
        │ TaskBoard             con prioridad del jugador + urgencias (intendente de reservas)
        ▼
 La persona (el puntaje)        en cada momento de decidir, puntúa sus opciones:
        │                       comer · beber · abrigarse · dormir · curarse · huir ·
        │                       trabajar en su puesto · tomar un trabajo del tablero ·
        │                       abastecer su casa · fogón y plaza · descansar
        ▼
 El plan (los pasos)            Ir(a) · Tomar(qué, de) · Dejar(qué, en) · Trabajar(dónde, cuánto)
                                · Comer · Dormir · Esperar. Datos puros: se guardan y se retoman.
```

**El puntaje** (lo que pide el GDD):
- **Cuándo se calcula:** solo al terminar lo que estaba haciendo, o cuando algo lo interrumpe (una necesidad crítica, un ataque, la campana). Nunca en cada cuadro.
- **Cómo se calcula:** curva de la necesidad × la hora × el rasgo × el clima (`Game.weather`) × los recuerdos × la distancia × los edictos.
- **Histéresis:** lo que ya está haciendo tiene un plus, así no cambia de idea a cada rato.
- **Empates:** se desempatan con la semilla, así la partida se puede repetir.
- **El porqué se guarda:** las tres mejores opciones con su puntaje. La carta del aldeano lo muestra: "trabaja en el aserradero (0,72) · tiene hambre (0,64) · frío (0,30)". Lo que más se critica de Farthest Frontier, la gente que "no puede trabajar" sin saber por qué, acá siempre tiene respuesta.

**El plan:**
- La opción elegida se arma como una lista de pasos simples.
- Cada paso sabe **limpiar** si lo interrumpen: suelta sus reservas y, si llevaba algo, lo deja en una pila en el suelo. Nunca lo borra.
- Si un camino no llega, el paso falla: el trabajo queda marcado como inalcanzable por un rato y la aldea avisa con el lugar.

**Por qué no lo del juego viejo ni árboles de comportamiento:**
- **30 estados:** crecieron a parches y se pisaban.
- **Árboles de comportamiento:** son difíciles de guardar a mitad de camino y de explicar en pantalla.
- **Puntaje + plan:** cumple el GDD, se guarda con datos, se prueba con funciones puras y se puede mostrar.

### 3.4 El trabajo: puestos y peones

Un modelo mixto, con lo mejor de los dos juegos:
- **Puestos (como Farthest Frontier, por persona):**
  - cada edificio tiene cupos;
  - el juego los **llena solo** con los desocupados, primero la comida, dejando siempre algunos libres;
  - lo que fija el jugador no se toca: subir, bajar o fijar a alguien.
- **Quién ocupa un cupo:** se elige por puntaje: cerca de su casa, con experiencia en el oficio, por rasgos y por recuerdos (quien vio un lobo en el bosque norte no va de leñador ahí esa semana).
- **Peones** (los adultos sin puesto): construyen, acarrean, y talan o pican lo que el jugador marca.
- **Prioridades:** cada obra o edificio tiene baja, normal, alta o urgente. El intendente suma urgencia sola (comida y leña antes del invierno).
- **Reparto justo:** cada obra tiene un tope de peones. Una obra urgente lleva más, pero nunca a todos.
- **Reservas** (la idea de RimWorld): quien toma un trabajo reserva el objeto en el origen y el lugar en el destino, con dueño y vencimiento.

### 3.5 Los objetos y el acarreo

- **Todo objeto está en algún lugar:**
  - en un **depósito** (almacén, granero, casa, taller, obra), con su capacidad;
  - en una **pila** en el suelo;
  - o **en manos** de alguien.
- **Ley de conservación:** la suma de todo solo cambia por producción o consumo. Una prueba lo controla en cada partida emulada.
- **Acarreo:** los depósitos piden lo que les falta y ofrecen lo que les sobra; el tablero empareja los pedidos por cercanía.
- **Carga:** cada persona carga un peso máximo, y cargada camina más lento.
- **Después**, en su módulo y como dice el GDD:
  - la carretilla (más carga);
  - los bueyes para troncos y piedra (como Manor Lords);
  - los caminos (más rápido);
  - el mercado, que reparte a las casas de su radio (como los dos juegos).
- **Las casas guardan su comida y su leña.** La familia las abastece, o el mercado cuando exista.

### 3.6 Las necesidades

| Necesidad | Baja con | Sube con | Si se descuida |
|---|---|---|---|
| Hambre | el tiempo, el trabajo pesado y el frío | comer lo más cercano accesible; la variedad suma ánimo | rinde menos, se enferma, muere |
| Sed | el tiempo y el calor | agua de un lago, de un pozo (la capa de agua subterránea) o de la casa; **la salobre enferma** | igual |
| Calor | la estación y el clima de verdad (helada, nieve, lluvia, vendaval) | casa con leña, fuego, ropa | tiembla, rinde menos, hipotermia |
| Descanso | el trabajo, más de noche | dormir en casa (o al raso, peor) | rinde menos, se lastima |
| Salud | enfermedad, heridas, hambre y frío críticos | curandera, comer y abrigarse bien | muere |

Los números van en una tabla de balance (`src/people/balance.gd`), con pruebas. Las cuentas son funciones puras.

### 3.7 La rutina del día

No es un horario que obliga: es la hora dentro del puntaje.
- **El día típico del GDD sale solo:** a la mañana pesa trabajar, al mediodía el fogón, a la noche dormir.
- **Los rasgos lo corren:** el madrugador sale antes; el noctámbulo hace mejor guardia.
- **Los edictos lo cambian:** jornada larga, toque de queda en la Bruma, fiestas de estación.

### 3.8 Ánimo, recuerdos, vínculos y vida

- **Ánimo** = las necesidades + los recuerdos (que se van borrando) + los rasgos + lo de la aldea (variedad de comida, templo, fiestas; la "aprobación" de Manor Lords).
  - Con ánimo bajo rinde menos y se pelea.
  - Con una semana mala se va (la deserción del GDD).
- **Recuerdos:** los últimos 10, con fecha y peso. Cambian puntajes por un tiempo.
- **Vínculos:**
  - amistades en el fogón y rencillas en el trabajo;
  - dos que pelearon rinden menos juntos;
  - el que perdió a un hermano no quiere ser miliciano.
- **Vida:**
  - parejas e hijos (si hay lugar en la casa y comida);
  - los niños crecen (Nerea);
  - la vejez, la muerte y el funeral;
  - la Crónica de cada uno.

### 3.9 Escala: 300 aldeanos

- **Simulación por distancia:** la MISMA lógica, cambia cada cuánto piensa.
  - completo, cerca;
  - reducido cada 8 cuadros, con todo el tiempo juntado (`SimStep.Lod`);
  - estadístico, para las otras islas (módulo 15).
  - Nunca dos lógicas distintas para lo mismo.
- **Dibujo por distancia:**
  - **cerca:** esqueleto único y `AnimationTree` (caminar, correr, cargar, más el cansancio, el frío y las heridas encima);
  - **a media distancia:** menos detalle;
  - **lejos:** MultiMesh con la animación horneada. Como los modelos de bloques tienen cada vértice pegado a un solo hueso, no hace falta VAT (cada vértice en cada cuadro): alcanza con una textura de huesos (`BoneBake`), exacta y mucho más chica. Medido: de lejos se ve igual que de cerca (0,2 a 0,4 de 255).
  - **Las animaciones caminan en el lugar** (`BoneBake.in_place`): las de Mixamo traen el avance de la cadera, y el cuerpo se adelantaba hasta 1,4 m y volvía de golpe en cada paso.
- **Presupuesto:** con 300 a ×5, la simulación usa como mucho 3 ms por cuadro y los caminos 2 ms.
  - Los caminos de casa al trabajo se reusan.
  - Los caminos largos son lo más caro (hasta 3,3 ms, medido).

### 3.10 Guardar

Regla 10:
- `People`, `TaskBoard` y `Stocks` guardan todo lo de 3.2: también el plan con su paso, las reservas y lo que cada uno lleva.
- Los caminos no se guardan: se vuelven a pedir al cargar.
- La sonda de guardado compara persona por persona.

### 3.11 Cómo se prueba cada paso

- **Funciones puras con tests:** el puntaje, las necesidades, el plan, el tablero y los depósitos.
- **Invariantes que se controlan siempre:**
  - nada se pierde (conservación);
  - ninguna reserva sin dueño;
  - nadie más de un rato sin hacer nada y sin un porqué;
  - nadie dentro del agua.
- **Simulación sin dibujo:** el jugador emulado (portado del viejo) juega días y años sin ventana. Prueba de equilibrio: "los 8 náufragos pasan el primer invierno con una estrategia razonable".
- **Sonda con fotos y FPS a ×1 y ×5,** con 8, 100 y 300 aldeanos.

---

## 4. Cómo se organiza el código

```
src/people/
  person.gd          los datos de una persona (y su save_state / load_state)
  people.gd          el registro: ids, familias, hogares (se anota en SaveFlow)
  people_sim.gd      el bucle: necesidades, decisiones y planes, con SimStep y LOD
  needs.gd           las cuentas de las necesidades (puras)
  decider.gd         el puntaje de las opciones y el porqué (puro)
  plan.gd            los pasos y su limpieza (puro)
  balance.gd         los números de balance (tablas)
  people_view.gd     el dibujo por distancia (esqueleto cerca, VAT + MultiMesh lejos)
src/work/
  task_board.gd      los trabajos, las prioridades, el reparto y las reservas
  stocks.gd          dónde está cada objeto, capacidades y conservación
  steward.gd         el intendente: reservas objetivo por estación
```

Los nombres son en inglés y los comentarios en castellano (regla 7).

---

## 5. La hoja de ruta, de a una

Cada paso termina con:
- pruebas;
- sonda con fotos;
- FPS a ×1 y ×5;
- su sección en el guardado;
- el jugador emulado jugando todo lo que ya existe.

| Paso | Qué | Se ve en el juego |
|---|---|---|
| **7.1** ✔ (2-dic) | Persona, registro y guardado; `PeopleSim` sobre la base de `NavWalkers`; jugador emulado mínimo, que corre días sin ventana | Los 8 náufragos en el campamento, con nombre y rasgo (el paseo se sacó el 3-dic: nadie deambula solo) |
| **7 pulido** ✔ (2-dic) | Pies en el suelo que se ve (TerrainFacets); caminos por teselas (300 a ×5 sin esperas); velocidad por edad; la vida con su barrita al recibir daño (F3) y la muerte que deja todo limpio; sin nombres arriba; destinos que no llegan se cambian; espacio propio | La base del aldeano, sin errores conocidos |
| **7.2** ✔ (2-dic) | Dibujo por distancia: esqueleto único con caminar y parado; lejos, textura de huesos y MultiMesh (cargar, con los objetos en 9.1) | 300 a más de 100 FPS, igual de cerca que de lejos |
| **8.1** ✔ (3-dic) | Necesidades y puntaje con el arranque de Manor Lords: carpas, pilas de comida variada, un pozo; comer, beber, dormir; la carta del aldeano con el porqué (ver 5.1) | Se ve cada decisión y su razón. Medido: un día con 2 comidas y 2–3 tragos por persona, los 8 en las carpas de noche; lo salvado alcanza 9 días y la partida emulada de 12 días cuadra las raciones |
| **9.1** ✔ (3-dic) | **La primera orden del jugador: Cosechar** (la herramienta de Farthest Frontier, tecla H): arrastrar un recuadro sobre árboles, piedras y matas de bayas; los peones libres van, talan, pican o juntan, y lo llevan a las pilas del campamento. Objetos, carga, reservas y conservación (ver 5.2) | Se marca, van, traen. Las bayas son comida: lo salvado deja de ser lo único |
| **9.2** ✔ (3-dic, con el arte de la referencia del usuario) | Obras: el jugador pone una obra (choza, almacén); los peones llevan el material y construyen; prioridad de obra y tope de constructores; inalcanzable avisado | Se construye lo que el jugador pone |
| **9 pulido** ✔ (3-dic) | Lo que se ve al trabajar, mirado de cerca: el árbol cae y deja tocón, astillas en cada golpe, la roca con su forma (se pica desde el borde y se rodea), se achica y se parte en piedritas, la piedra al hombro que se ve, la obra que se levanta de abajo hacia arriba, la choza que se rodea con su planta, la mata juntada sin bayas, la ronda del pozo | El ciclo entero, cuadro por cuadro (`sonda_aldeano_cerca.gd`) |
| **9.3** ✔ (3-dic, con el arte de la referencia del usuario) | Puestos: "+" y "−" en cada edificio (por persona) y la ventana de oficios; los cupos se llenan solos como ayuda (decisión C) sin tocar lo que fija el jugador; recolectora y leñador con su zona de trabajo (como Manor Lords) | Los primeros oficios |
| **8.2** (en curso, 3-dic: el frío, la barra de arriba, los avisos y los ajustes gráficos hechos) | La rutina del día y el clima de verdad: la hora, los rasgos, el frío según la helada, la nieve y la lluvia. **Va después del 9** (3-dic): primero lo que manda el jugador | El día típico del GDD |
| **10** | Economía: casas que se abastecen, granero, intendente de reservas, carretilla; después bueyes y mercado | La aldea guarda para el invierno |
| **11** | Estaciones e invierno: siembra, cosecha, leña | Se pasa (o no) el primer invierno |
| **11.5** | Vida y ánimo: recuerdos, vínculos, parejas, hijos, Nerea que crece, vejez, funerales, la Crónica | Aldeanos con alma |
| **12** | Amenazas: huir y refugiarse, milicia | Los lobos y los saqueadores |

**El orden cambió el 3 de diciembre:** el usuario marcó que en los dos juegos el jugador le indica a la gente qué hacer y que yo iba "muy allá" con lo que hacían solos. Primero va lo que manda el jugador (9.1 a 9.3); la rutina y el clima (8.2) después.

---

## 5.1 El paso 8.1, como quedó con el usuario (2 de diciembre)

Lo verificado en los dos juegos:
- **Manor Lords:** se arranca con familias SIN casa que viven en carpas, un buey y unas pocas pilas de recursos en el suelo. La comida temprana sale de cazar y recolectar. El agua sale de un POZO, que se ubica con la capa de agua subterránea. La comida es de varios tipos y la variedad suma aprobación.
- **Farthest Frontier:** las provisiones del arranque se gastan (y se pudren). Cada aldeano tiene sed y hambre: toma de pozos y manantiales y come de su casa o del depósito más cercano. Sin agua limpia se deshidrata y se enferma. La variedad de la comida cuida la salud.

Decisiones del usuario: arranque como Manor Lords; agua de un pozo; muchas comidas; **la barrita de vida solo cuando ataca un enemigo** (como la opción "solo unidades en combate" de Farthest Frontier).

**El paso 8.1:**
- **El arranque:**
  - los 8 llegan sin casa y arman **carpas** en el claro;
  - lo que se salvó del naufragio queda en **pilas** en el suelo (Manor Lords), una por comida: galleta de barco, pescado salado, queso y manzanas, unas 145 raciones, ~10 días;
  - las pilas se achican al comerlas.
- **El agua:** un **pozo viejo** de los Fareros, en el mejor lugar de agua subterránea dulce cerca del claro (la capa del suelo del módulo 1); los lagos de agua dulce sirven de reserva. Del mar no se toma: es salado. Después, los pozos que construya el jugador (9.3).
- **Tres necesidades:** saciedad (hambre), hidratación (sed) y descanso; el calor, con el clima, en el 8.2.
  - Bajan por hora de juego; más rápido caminando.
  - Sin comer o sin tomar se pierde vida (sin barrita: se ve en la carta) y se puede morir. La vida vuelve solo comido y tomado, y más rápido durmiendo.
  - Cansado, camina más lento. El ánimo sale de las necesidades y de la variedad.
- **La variedad:** cada uno elige la comida que menos comió últimamente; la variedad suma ánimo.
- **El puntaje:**
  - comer, beber, dormir, pasear y quedarse en el campamento, cada uno con su curva;
  - lo urgente corta lo que no importa (y la sed fuerte despierta);
  - la ración se **reserva** al decidir, así nadie se queda con la de otro;
  - si se interrumpe, la ración vuelve a la pila: nada se pierde.
- **Dormir:** de noche en su carpa (no se lo ve: está adentro). Se levanta con el día, descansado.
- **La carta del aldeano:**
  - se abre con un clic sobre alguien: nombre, edad, rasgos, necesidades y vida, qué hace y por qué (las tres mejores opciones), lo último que comió;
  - un anillo marca al elegido y la cámara lo puede seguir.
- **Animaciones nuevas:** comer, tomar del pozo y agarrar de la pila, cerca y lejos.
- **Lo que no entra:**
  - conseguir más comida (recolectar, cazar, pescar: 9.x): cuando se acaba lo salvado, pasan hambre;
  - lo que se pudre con la lluvia (10);
  - el buey (el ganado llega por barco: 15).

## 5.2 El paso 9.1: Cosechar, la primera orden del jugador (3 de diciembre)

Como la herramienta Cosechar de Farthest Frontier (ver la sección 1):
- **La herramienta:** el botón "Cosechar" o la tecla H; se arrastra un recuadro sobre lo que se quiere y queda marcado, con un ícono encima. Arrastrar con Mayús desmarca. Clic derecho o Esc sale de la herramienta.
- **Qué se cosecha:**
  - árboles (pino, roble, abedul): se talan y desaparecen; dan un tronco;
  - rocas grandes: se pican y desaparecen; dan piedra (la piedra se acaba, como en Farthest Frontier);
  - matas de bayas: se juntan sin destruir la mata (vuelve a dar en la estación siguiente); dan bayas, que son comida.
- **Quién va:** los peones, es decir los adultos y ancianos sin puesto (todos, hasta que existan los puestos en el 9.3). Los chicos no trabajan.
- **Cómo decide:** "cosechar" es una opción con su puntaje, por encima de esperar y por debajo del hambre o la sed fuertes. Elige lo marcado más cercano que nadie haya reservado y lo reserva al decidir. Plan: ir, trabajar (talar, picar o juntar, mirando lo que trabaja), llevarlo a la pila de su tipo en el campamento y dejarlo.
- **Las pilas nuevas:** troncos, piedras y bayas, junto a las de lo salvado. Las bayas se comen como cualquier comida: suman a la variedad.
- **Conservación:** lo que hay en las pilas + lo que está en las manos + lo comido = lo salvado + lo cosechado. Interrumpido, lo que lleva vuelve a una pila y la reserva se suelta.
- **Se guarda** (sección "cosecha"): las marcas, lo talado y picado, las matas juntadas (con el día en que vuelven a dar) y lo que lleva cada uno.
- **Queda para después:** cargar de a más con la carretilla (10). El tocón quedó en el pulido del 3-dic (`FellingView`).

## 5.3 El paso 9.3: los puestos (3 de diciembre)

- **Los edificios:** la cabaña del leñador (zona de 24 m, tala árboles) y la choza de la recolectora (zona de 30 m, junta bayas), cada uno con 2 puestos y su pila al costado.
- **El cupo:** en automático el juego lo llena (decisión C), primero la comida, dejando siempre 2 peones libres; "+" y "−" lo fijan; "Automático" lo devuelve. Va el adulto libre más cerca; chicos y ancianos no tienen puesto (`Jobs`).
- **El trabajo:** el que tiene puesto junta lo de su zona, marcado o no, y lo deja en la pila de su edificio; no hace de peón. Con la zona vacía espera en su puesto y lo dice. La zona se puede mover hasta 60 m del edificio (el "retarget" de Farthest Frontier).
- **Lo que se ve:** el panel del edificio con los retratos, "+" y "−", automático, lo que queda en la zona, su pila y mover la zona; la zona en el suelo con hachitas o canastas sobre lo que va a juntar; la ventana de oficios (P); la carta del aldeano con su retrato y su oficio.
- **Queda para después:** que los peones lleven lo de las pilas de los oficios al depósito, elegir a mano quién va a un puesto, demoler, más oficios.

## 6. Las decisiones (aprobadas el 2 de diciembre de 2026)

**Quedó así:** A, trabajo por persona; B, 1 año de juego son 5 años de vida; C, los cupos se llenan solos y lo que fija el jugador no se toca.

**A. ¿Trabajo por persona o por familia?**
- **Recomiendo por persona** (como Farthest Frontier), con familias que viven juntas y comparten casa, comida e hijos.
  - El GDD pide que **cada uno** importe: "un aldeano que vio morir a su hermano no quiere ser miliciano".
  - Por familia (como Manor Lords) el individuo se pierde.

**B. ¿A qué velocidad se envejece?**
- Un año de juego son 28 días, casi 3 horas a ×1. Si un año de juego fuera un año de vida, Nerea no crecería nunca en una partida, y el GDD dice que puede llegar a ser la primera Farera.
- **Recomiendo que 1 año de juego sean 5 años de vida.**
  - Un bebé es adulto en unos 3 años de juego (~9 h a ×1, ~2 h a ×5).
  - La vejez llega pasados los 55 años de vida, y en la carta las edades se leen humanas.

**C. ¿Los cupos se llenan solos?**
- **Recomiendo que sí:** el juego llena con los desocupados, primero la comida, dejando algunos peones libres. Lo que vos fijás no se toca.
  - Es lo que destrabó la partida emulada 1.
  - En Farthest Frontier, subir cupos a mano es lo más pesado según sus jugadores.

---

*Fuentes de la sección 1: wiki de Manor Lords (Hooded Horse), guías de Gamepressure, Dot Esports, GameSpot y PC Gamer, foros de Crate Entertainment y el sitio oficial de Farthest Frontier. Las cifras exactas de esos juegos cambian con los parches; acá se tomaron las ideas, no los números.*
