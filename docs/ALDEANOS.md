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
- **Simulación sin dibujo:** el jugador emulado (portado del viejo) juega días y años sin ventana. Prueba de equilibrio: "los 8 náufragos pasan el primer invierno con una estrategia razonable". **Decidido por el usuario el 5-dic: la comida del primer año, "como Farthest Frontier normal"** (con una jugada razonable se pasa el invierno; se muere solo si se juega mal): lo salvado del naufragio alcanza medio año de juego (255 raciones), el ciervo da 24 de carne, el jabalí 50 y el pescador 3 por rato. Investigación y números en `docs/investigacion/comida_ff_ml.md`; seis años emulados sin un muerto.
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
| **8.2** ✔ (3-dic: el frío, la barra de arriba, los avisos, los ajustes gráficos y la plaza al atardecer, con el arte de la referencia del usuario) | La rutina del día y el clima de verdad: la hora, los rasgos, el frío según la helada, la nieve y la lluvia. **Va después del 9** (3-dic): primero lo que manda el jugador | El día típico del GDD |
| **10** (10a la despensa, 10b el agua y 10c vivir cerca del trabajo con el pozo y el granero ✔, 3-dic, con el arte de la referencia del usuario; falta el intendente, la carretilla, los bueyes y el mercado) | Economía: casas que se abastecen, granero, intendente de reservas, carretilla; después bueyes y mercado | La aldea guarda para el invierno |
| **11a** ✔ (3-dic, con el arte de la referencia del usuario) | La leñera parte troncos; cada casa guarda y quema leña según el frío; sin leña no abriga, avisa y muestra el copo; los vecinos la van a buscar | Las casas abrigan en invierno |
| **11b** ✔ (3-dic, con el arte de la referencia del usuario) | La pesca: lugares de pesca en la orilla, la choza del pescador, pescar con caña, el pescado fresco | Hay comida en invierno |
| **11c** ✔ (3-dic, con el arte de la referencia del usuario) | La comida se pudre según cuánto dura, el calor y la lluvia; se come primero lo que antes se pudre; el aviso de la mañana y los paneles lo dicen | Juntar no alcanza: hay que conservar |
| **11d** ✔ (3-dic, con el arte de la referencia del usuario) | Las salinas en la orilla del mar: el sol seca los estanques, el salinero rastrilla la sal; con lluvia no da | Hay sal para conservar |
| **11e** ✔ (3-dic, con el arte de la referencia del usuario) | El saladero: trae la sal de a una bolsa y la guarda adentro, sala el pescado fresco en la mesa y deja pescado salado, que dura 80 veces más | El pescado de hoy sirve para el invierno |
| **11f** (3-dic, en curso; diseño en `docs/SIEMBRA.md`) | La siembra y la cosecha: la granja con su área y su cupo que sigue a la estación, campos que se trazan, arar, sembrar, crecer, cosechar de a franjas, la semilla apartada, la trilla en invierno, el suelo que se gasta y se repone, el cansancio, el clima por cultivo. Hecho: la lógica pura (`Farming`, `FieldSoil`, `Fields`, el catálogo `CROPS`), la granja con los campos en la simulación (los labradores de a franjas, la semilla, la trilla, el cupo por estación) y, con las siete referencias del usuario (4-dic), el arte y la interfaz: la granja con su obra y sus pilas (J), los campos y los cultivos en cada etapa con el clima (`FieldsView`), trazar un campo (C), el panel del campo y el de la granja, los avisos con ícono, «Cosechar ya» y los gestos del trabajo; con pruebas y sondas. Queda: pasar el primer invierno (paso 11, la leña) | La aldea siembra lo que va a comer en invierno |
| **11** (4-dic, en curso; decidido con el usuario, sección 5.12) | El primer invierno: la leñera tala en su zona y parte en el lugar (como el leñador de Manor Lords), una casa quema la mitad, la leñera con una meta que se para al llegar (los límites de Farthest Frontier), la leña arriba con «alcanza para N días» (el barril de Manor Lords) y el aviso de otoño | Se pasa (o no) el primer invierno |
| **11.5** | Vida y ánimo: recuerdos, vínculos, parejas, hijos, Nerea que crece, vejez, funerales (la Crónica la descartó el usuario el 4-dic: no está en Manor Lords ni en Farthest Frontier) | Aldeanos con alma |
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

## 5.4 El paso 11a: la leña (3 de diciembre)

- **La leñera** (F, 3 troncos, 2 puestos de hachero o hachera): sin zona; toma un tronco de la pila más cerca, lo parte en el tajo y deja 3 atados en su pila (la leña no tiene pila en el campamento). Espera en su puesto sin troncos, con leña de sobra (12 por casa más 6 en las pilas) o si los troncos libres son los que les faltan a las obras.
- **La casa:** guarda hasta 8 atados y los quema según el aire de afuera (nada a 15 °C o más; 2,5 por día a 0 °C; hasta 4 con helada fuerte). Con leña abriga +20 °C y humea; sin leña, +9 (las paredes solas), no humea, avisa arriba y, con frío, muestra el medallón del copo encima.
- **Abastecer:** los que viven ahí, con 4 atados o menos (contando los que ya traen otros vecinos), van a la pila de leña más cerca y traen 2; vacía y con frío (bajo 8 °C) le gana a su puesto, y con la casa fría va antes que calentarse adentro, que ahí no sirve. Lo que no entra vuelve a la pila más cerca. Una casa sin gente no quema ni avisa.
- **Conservación:** pilas + manos + guardado en las casas + quemado = lo partido; y cada tronco partido se cuenta como gastado.
- **Queda para después:** que el intendente suba sola la prioridad de la leña antes del invierno (10), que el mercado la reparta, la ropa, el fuego de la plaza.

## 5.5 El paso 11b: la pesca (diseño, 3 de diciembre)

En invierno no hay bayas: la pesca es la comida que sigue entrando sin sembrar (en Farthest Frontier se pesca todo el año). Como el leñador y la recolectora, va por un edificio de oficio con su zona.
- **Los lugares de pesca** (`ShorePlanner`, puro): tierra firme al borde del agua (mar o lago) desde donde se ve agua honda a un lance (hasta 6 m); uno cada 5 m. Son una cosa más de `Harvest` (tipo "pesca"), AGREGADOS AL FINAL de sus nodos (se guardan por índice: intercalarlos corría lo talado de las partidas guardadas). Se mide cuánto tarda en recorrer la isla al armarla.
- **La choza del pescador** (tecla, 4 troncos, 2 puestos de pescador o pescadora, zona de ~22 m): solo en la costa (su zona tiene que tener lugares de pesca). Su pila de pescado al costado.
- **Pescar:** el pescador va a un lugar de su zona, se para mirando al agua con la caña (animación "pescar"), espera un rato (20–35 s de juego; en invierno más) y saca un pez (animación "sacar"). El lugar descansa unas horas (los peces se espantan). Lleva el pescado en la canasta a la pila de la choza.
- **El pescado fresco:** una comida nueva (sacia 40, sin sed), sin pila en el campamento (la suya es la de la choza). Suma a la variedad. (Que se pudra es del 11c: sección 5.6.)
- **Lo que se ve:** la caña con su línea hasta el agua y la boya; el panel de la choza con "En su zona: N lugares de pesca"; la zona dorada con medallones de pez sobre el agua; el pescado en su pila; el arte, con la referencia del usuario (`docs/referencias/prompt_11b_pesca.md`).
- **Se comprueba:** la conservación (pilas + manos + comido = lo salvado + lo cosechado, ahora con pescado), guardar y cargar (los lugares descansando, lo que lleva), la sonda de la pesca con fotos de cerca, la partida emulada con una choza de pescador, y el revisor independiente antes de cerrar.

## 5.6 El paso 11c: la comida que se pudre (3 de diciembre)

El GDD ("comida que se pudre según el edificio y la estación; la sal común conserva") y Farthest Frontier: lo que se junta no dura para siempre, y por eso importan la sal, el ahumadero y el granero. Este paso es el primero: que se pudra y que se note. La sal (salinas, salar el pescado) y los edificios que guardan mejor vienen después.
- **Cada comida tiene su vida** (`PeopleBalance.FOODS[k].vida`): en cuántos días se pudre la mitad de una pila al aire a 15 °C. Pescado fresco 2, bayas 6, manzanas 24, queso 60, pescado salado 160 (la sal lo conserva), galleta de barco 240.
- **El tiempo la apura o la frena** (`PeopleBalance.rot_factor`): cada 10 °C más, el doble de rápido (y la mitad con 10 menos), entre ×0,25 y ×3; helado (≤ 0 °C) casi nada (×0,08), con un deshielo parejo hasta 3 °C; mojado por la lluvia, hasta un 60 % más (todas las pilas están al aire).
- **De a una ración entera** (`Stocks.rot`, cada paso del bucle con el aire y lo mojado): cada pila junta en fracciones lo que le toca (`podre`, se guarda) y pierde de a una, siempre de las libres. Lo que alguien reservó para comer no se pudre en el camino.
- **La cuenta:** lo podrido se lleva aparte (`Stocks.spoiled`, se guarda). La conservación es ahora pilas + manos + comido + podrido = lo salvado + lo cosechado.
- **Comen primero lo que antes se pudre:** a igual variedad (lo que menos comió), el pescado fresco antes que la galleta; si siguen empatadas, la pila más llena.
- **Lo que se ve:** el aviso de cada mañana ("Se pudrieron 5 pescados frescos y 2 bayas.", en rojo desde 4); el panel de la obra dice cuánto se pudre de su pila por día (en rojo desde 3); la barra de arriba lo dice en el globo de las raciones. Las cantidades se dicen contadas ("un pescado", "5 pescados frescos": `Stocks.count_words`).
- **El arte** con la referencia del usuario (`docs/referencias/fase11/pudre_11c.jpg`): las manchas de su color en la comida de cada pila (en el overlay de la nieve, solo sobre la malla "Comida"), las moscas sobre las que se pudren rápido (nunca de noche ni con helada) y el ícono del pescado podrido con moscas en el panel y arriba. El pescado salado, la bolsa de sal y tapar las pilas con la lluvia van con el paso de la sal.

## 5.7 El paso 11d: las salinas (3 de diciembre)

El GDD: "Salinas (en la franja de marea) → sal común: conservar comida". La sal es lo que va a hacer que la pesca y lo que se pudre tengan salida (el saladero es el 11e). Como la referencia del usuario (`docs/referencias/fase11/sal_11d_descripcion.md`).
- **La salina** (tecla N, 3 troncos y 2 piedras: el primer uso de la piedra; 2 puestos de salinero o salinera): seis estanques con bordes de ladrillo y la compuerta hacia el mar, y la casilla de paja a un costado. Va en la orilla del MAR (un lago no sirve), a menos de 6 m del agua y casi a su nivel (`ShorePlanner.salt_site`); se gira sola con la compuerta hacia el agua (`ShorePlanner.sea_dir`).
- **El sol la seca** (`PeopleBalance.salt_rate`, `Sites.evaporate`): de día, con calor (nada con 4 °C o menos, todo a 20 °C, hasta ×1,4 con más), menos con niebla y algo más con viento, según la sal del suelo de la costa (`SoilPlanner`). Nada con lluvia, nieve o helada, y la lluvia disuelve lo que había. Los estanques guardan hasta 8 sacos.
- **Rastrillar** (paso "rastrillar"): el salinero va al borde de los estanques, frente a la costra, la tira con el rastrillo (animación "rastrillar"), se lleva el saco a la pila de la salina. Reserva el saco al decidir (dos no van por el mismo); si la lluvia lo disolvió en el camino, no hay y vuelve a decidir. Sin sal espera y dice por qué ("con lluvia no se seca y la sal se disuelve", "con frío no evapora", "los estanques se están secando").
- **Lo que se ve:** cada estanque con agua, a medio secar o con la costra según la sal que hay (`SitesView.pond_state`); con escarcha en invierno (el overlay de la nieve); el panel ("En los estanques: 3 sacos de sal para rastrillar. Con este tiempo, unos 7 sacos por día." o "Ahora no da sal: …"); la sal arriba, con su bolsa; los salineros en la ventana de oficios con el rastrillo.
- **Lo que se midió:** en las cuatro semillas probadas (1234, 7, 99, 42) la primera orilla de mar plana queda a 230–270 m del campamento, que va tierra adentro junto al agua dulce. Caminar eso es medio día de juego, y la gente vuelve al campamento a comer, tomar y dormir: la salina anda pero no rinde hasta que se pueda vivir y comer cerca del trabajo (las casas que se abastecen, paso 10).

## 5.8 El paso 10a: la despensa de la casa (3 de diciembre)

Por qué ahora: el 11d midió que los oficios lejos del campamento (la salina, a ~250 m del pozo y las pilas) no rinden, porque la gente vuelve al campamento a cada comida. Farthest Frontier lo resuelve con la casa: cada una guarda comida y la familia come ahí. La sección 3.6 ya lo pedía ("comer lo más cercano accesible").
- **La despensa** (`Sites`, como la leña): cada casa guarda hasta HOME_FOOD raciones, por tipo (así cuenta la variedad). Se guarda.
- **Llenarla** (opción "abastecer", la misma de la leña): con la despensa por debajo de HOME_FOOD_LOW, uno de la casa va a la pila con comida más cercana, toma FOOD_CARRY raciones de lo que menos tiene la casa y las guarda. Lo que ya traen los vecinos cuenta (no salen todos a la vez).
- **Comer:** primero DÓNDE y después QUÉ: con hambre, de la despensa de su casa si tiene y no queda más de HOME_EAT_SLACK m más lejos que la pila; ahí, lo que menos comió de lo que hay. Si no, de la pila. Mismo plan: ir, agarrar y comer (en la puerta de la casa).
- **Lo que se pudre** en la casa, bajo techo, a la mitad (HOME_ROT).
- **La cuenta:** pilas + manos + despensas + comido + podrido = lo salvado + lo cosechado. Todas las sondas y pruebas suman las despensas.
- **Lo que se ve:** el panel de la casa con la despensa ("8 / 12" y qué hay).
- **Después (10b y 10c):** el agua en casa (baldes) y mudarse cerca del trabajo.

## 5.9 El paso 10b: el agua en casa (3 de diciembre)

La otra mitad de lo que hace volver a la gente al campamento: la sed aprieta antes que el hambre. En Farthest Frontier cada casa guarda agua que la familia trae del pozo.
- **El agua de la casa** (`Sites`, como la leña y la despensa): hasta HOME_WATER tragos; se guarda con la partida. No se pudre (en invierno, tampoco se congela: por ahora).
- **Traerla** (opción "agua"): con HOME_WATER_LOW o menos (contando la que viene en camino), uno de la casa va al agua más cercana (el pozo o un lago dulce; nunca el mar), llena el balde (paso "llenar", la misma animación de sacar agua) y trae WATER_CARRY tragos; "guardar" los deja en la casa. Lo que no entra se tira (es agua).
- **Tomar:** primero DÓNDE: si la casa tiene agua y no queda más de HOME_EAT_SLACK m más lejos que el agua más cercana, toma en casa (paso "beber" con la casa: saca un trago reservado, como la despensa).
- **Se lleva** el balde de madera en la mano (arte nuevo, chico, procedural como la canasta).
- **El panel de la casa:** "Agua [balde] 3 / 6".
- **Con 10a y 10b,** el que vive en una choza lejos del pozo hace un viaje por el agua y otro por la comida cada tanto, en vez de volver a cada trago y a cada comida.

## 5.10 El paso 10c: vivir cerca del trabajo (3 de diciembre)

Lo que falta para que un oficio lejos rinda: que el que trabaja ahí duerma ahí. Investigado:
- **Farthest Frontier no lo tiene.** No hay manera de que la gente viva cerca de su trabajo y en sus foros es una queja de siempre: hay jugadores que desalojan las casas una vez por año para que se reacomoden.
- **Manor Lords lo resuelve al revés:** para un trabajo lejos se levantan casas al lado y se pone a trabajar ahí a las familias que viven ahí.

Acá van las dos cosas, solas (el jugador no tiene que desalojar a nadie):
- **Cada uno tiene su lugar de todos los días** (`Homes.anchor`): el que tiene puesto, su edificio; el peón, los chicos y los ancianos, el campamento (las pilas, el pozo, la plaza). Lo que importa es la distancia de su cama (la puerta de su casa o su carpa) a ese lugar.
- **El puesto lo toma el que vive más cerca** (`Jobs`, como Manor Lords y como ya pedía la sección 3.4): el adulto libre cuya casa queda más cerca del edificio; el que duerme en carpa cuenta desde donde está. Así, una salina al lado de una choza con gente se llena con los vecinos.
- **Mudarse** (`Homes.plan`, puro):
  - **De la carpa a una casa:** a una cama libre, la más cerca de su lugar, si no le suma más de HOME_REACH m de camino comparado con su carpa (un peón no se va a vivir a 250 m del campamento: le costaría medio día por día). Primero los que más cerca quedan.
  - **De casa en casa:** a una cama libre que le ahorre MOVE_GAIN m o más, o cambiando de casa con otro si entre los dos ahorran MOVE_GAIN m o más. Con menos no vale el trastorno, y así nadie se muda de acá para allá.
  - Nunca de una casa a una carpa.
  - Lo que hay en la casa (leña, despensa, agua) es de la casa: queda para los que viven ahí.
  - No se muda el que está adentro durmiendo o calentándose en su casa: se muda al salir. El que duerme en una carpa sí, al terminarse una casa (se despierta y va a la nueva); mientras tanto, abriga lo que abriga la carpa donde está.
  - Se revisa al terminarse una casa (en el acto), cuando cambian los puestos o la gente, y cada tanto.
- **El que vive aparte** (su cama a más de NEIGHBOR_M m del campamento) no va a la plaza al atardecer (llegaba de noche y volvía de madrugada) y, sin nada que hacer, espera en su casa y no en el campamento.
- **Lo que se ve:** el aviso ("Se mudan a la choza: Zoila y Ciriaco, cerca de su puesto en la salina." o "Zoila se muda a otra choza, cerca de la salina: le ahorra unos 250 m de camino."); la carta del aldeano dice dónde vive y a cuánto de su trabajo ("Vive en la choza, a 14 m de su puesto."); el panel de la casa ya tiene las caras de los que viven ahí.
- **Después (11.5):** las familias se mudan juntas; el lugar de una familia es el de los que trabajan.
- **Se comprueba:** pruebas puras de `Homes` (de la carpa a la casa, el que no se va lejos, mudarse, cambiar, no ir y venir, el que está adentro), el puesto para el vecino, la plaza y la espera del que vive aparte; la sonda `sonda_mudanza.gd` con la salina en la costa: un día viviendo en el campamento y cuatro viviendo al lado, contando los sacos de sal y en qué se les va el día.
- **Lo que mostró la sonda (3-dic): mudarse sola no alcanza.** Semilla 1234: la salina a 283 m del campamento y la choza a 12 m de la salina, pero el agua dulce más cerca de la choza queda a 163 m y la comida a 276 m. Caminando a 30 m por hora de juego, llenar la despensa (4 raciones por viaje, 550 m ida y vuelta) les lleva más de medio día cada vez. Sacos por día: viviendo en el campamento, 3; viviendo al lado, 0, 8, 1 y 0 (el 84 % del día caminando a buscar comida y agua). En promedio rinde lo mismo, y alguna noche los agarra lejos y no duermen en la choza (9567 de 11103 muestras).
- **Cerrado el 3-dic a la noche con el pozo y el granero (decisión del usuario: "Sí, pozo y granero"):**
  - **Pozo** (Z, 4 piedras y 1 tronco): solo donde el agua de abajo llega a WELL_MIN_WATER y no es salobre (`Sites.well_why_not`: "no hay agua debajo", "el agua sale salobre: más lejos del mar"). Terminado, es una fuente de agua más (`Sites.water_points`), igual que el pozo viejo: ahí toman y llenan el balde.
  - **Granero** (O, 6 troncos y 2 piedras): una pila por cada comida que dura (galleta, pescado salado, queso, manzanas), bajo techo (se pudre a HOME_ROT y no le llega la lluvia). Los peones libres lo llenan (`Granary.next_haul`, opción "granero" del Decider, después de lo que pidió el jugador): de a GRANARY_CARRY, de lo que más le falta hasta GRANARY_KEEP, desde la pila más cerca que quede a GRANARY_MIN_M m o más (más cerca no vale el viaje; nunca de otro granero); lo que viene en camino cuenta. Los vecinos llenan ahí su despensa y comen ahí: lo de una pila lejos del campamento se come al lado de la pila (`Decider.eats_at_camp`; antes sacaban la comida del granero y caminaban 276 m para sentarse en el campamento).
  - **Medido (sonda_mudanza, semilla 1234):** el granero a 8 m de la choza y el pozo a 32 m (el primer lugar no salobre, sal 0,33). Sacos de sal por día: en el campamento 3; al lado, 0 el día de la mudanza (granero y despensa vacíos) y 7, 11 y 4 después (7,3 por día). Caminando: 31–36 % del día (antes 84–92 %). Del día 2 en adelante duermen siempre en la choza. El granero llegó a 38 raciones. Ahora lo que frena es la salina misma (esperan a que los estanques se sequen), no el camino.
- **Lo que faltaba para cerrar el 10c (lo que se decidió):** que la casa lejos se abastezca cerca, como en Farthest Frontier (las casas toman del depósito o del mercado más cercano y los peones llevan las cosas hasta ahí) y en Manor Lords (el pozo y el granero del barrio). Es lo que la fila 10 ya pedía: un **pozo** que el jugador pone (hoy solo existe el pozo viejo del campamento) y un **granero** o depósito de comida que los peones llenan (hoy el depósito guarda solo madera y piedra). Con eso la sonda tiene que poner el pozo y el granero al lado de la choza y medir otra vez.

## 5.11 El paso 11e: el saladero (3 de diciembre)

El pescado fresco dura 2 días; el salado, 160. El saladero (tecla U, 4 troncos, un puesto) lo convierte, como el ahumadero de Farthest Frontier pero con la sal de las salinas (la referencia del usuario, panel 5 de la de la sal: un galpón abierto con barriles y bolsas de sal, la mesa de salar y un secadero en A).
- **El ciclo:** sin sal guardada, el saladero va a la pila de sal más cerca, trae UNA bolsa al hombro y la guarda adentro (`s["sal"]`, el mismo campo que los estanques de la salina; se guarda con la partida). Con sal, trae de la pila de pescado fresco más cerca hasta SALT_BATCH pescados (nunca más de los que alcanza a salar), los sala en la mesa (SALT_S) y deja el pescado salado en su pila. Una bolsa sala SALT_FISH_PER_SACK pescados; un fresco da un salado.
- **Espera y dice por qué** (`Decider.salt_wait`): "no hay pescado fresco para salar" o "no hay sal: que rastrillen en la salina".
- **La cuenta de la comida:** salar no es comida nueva. `Stocks.produced_food` resta lo que se volvió otra comida (`used` de tipos de comida), así la conservación de todas las sondas sigue cerrando; la sal que entra al saladero cuenta como gastada (`Stocks.consumed`).
- **Lo que se ve:** la bolsa de sal al hombro (también la de los salineros, 11d), salar en la mesa, el panel ("Sal para 6 pescados. Pescado fresco para salar: 5.") y la fila de los saladeros en la ventana de oficios.
- **Medido** (`sonda_saladero.gd`, con una pila de 20 pescados frescos y 3 bolsas de sal cerca): el saladero trajo 2 bolsas y saló 10 pescados; la gente se comió 9 de los frescos (lo que antes se pudre se come primero); ni el pescado ni la sal se perdieron.

## 5.12 El paso 11: el primer invierno (decidido con el usuario el 4 de diciembre)

**Por qué morían.** El año emulado con la siembra (`partida_emulada.gd semilla=1234 dias=28 siembra=1`) alimenta a los 8, pero 5 a 8 mueren de frío entre el día 23 y el 26. En 28 días se talan 39 troncos: unos 27 van a las obras y solo 7 se parten en leña. Cuatro causas: una choza quemaba ~2,8 atados por día de invierno (calentarla un invierno costaba 9–10 troncos, más que construirla: 6); un árbol da un tronco; la leña pasaba por cinco manos (talar, llevar, apilar, partir, llevar a la casa) y la leñera cedía los troncos a cualquier obra trabada; con 6 adultos y cinco puestos no quedaba ningún peón.

**Cómo lo hacen los dos juegos.** En Manor Lords la cabaña del leñador saca leña directo de los árboles (aparte del campamento maderero, que da tablones), una casa quema ~1 por mes (el doble en invierno) y un barril arriba dice para cuántos meses alcanzan la comida y la leña; pasar gente de los campos a la leña lo hace el jugador. En Farthest Frontier la leña sale de partir troncos y cada producto tiene un mínimo y un máximo: el edificio se para al llegar al máximo y vuelve debajo del mínimo; los puestos también los mueve el jugador. Ninguno mueve gente solo.

**Lo que decidió el usuario:**
1. **La leñera tala sola:** tiene su zona (como el leñador), tala ahí y parte en el lugar; lleva los atados a su pila. Los troncos de las pilas quedan para las obras.
2. **Una casa quema la mitad:** ~1,4 atados por día de invierno; un invierno, unos 4 troncos por casa.
3. **Prepararse para el invierno, como los dos juegos, sin mover gente solo:** la leña arriba con «alcanza para N días» (el barril de Manor Lords); la leñera con una meta, sugerida por lo que piden las casas que hay y que se cambia con − y +, que se para al llegar y vuelve cuando baja (los límites de Farthest Frontier; además evita pelar el bosque); y un aviso en otoño si lo guardado no alcanza.
4. **Arrancan sin leña.** Se mide con el año emulado; si el primer invierno sigue muy justo, unos atados de las tablas del naufragio son la palanca más simple, a proponer con los números.

**Cómo quedó (4 de diciembre, tarde).** Las casas que cuentan para la leña (`Sites.homes_count`: la meta, los días de la barra y el aviso) son las que tienen gente y, mientras alguien duerma sin casa, las vacías y las que están en obra para ellos; sin las de obra, la leñera se paraba en la reserva mientras se levantaban las chozas. Cuando a un oficio con gente se le agota la zona (lo que no vuelve: un árbol talado) hay un aviso, una vez por edificio, con el botón Mover zona (`Sites.zone_empty_warning`, `Harvest.exhausted`); sin él, el leñador se quedaba en su puesto y las chozas no se terminaban. El aviso de otoño dice lo que de verdad frena a la leñera (`Sites.firewood_advice`): que no hay, que no está terminada, que no tiene hacheros, que no le quedan árboles o que su meta es menos de lo que pide el invierno. Con eso el año emulado pasa el invierno **sin muertes de frío** (23 a 30 atados en la pila todo el invierno, se queman 23,5). Lo que se acaba ahora es la comida, el día 26: queda para decidir con el usuario (sin tocar todavía la leña del naufragio, que no hizo falta).

## 5.13 El paso 10: la logística (decidido con el usuario el 4 de diciembre)

**Lo que se investigó** (Manor Lords 0.8.117 y Farthest Frontier 1.1, notas de parche y guías oficiales): ninguno de los dos tiene un intendente que decida solo; los dos fueron sumando, parche a parche, transportistas dedicados y topes automáticos por edificio. Y en los dos la queja más repetida es la misma: la gente pierde el tiempo caminando y deja el trabajo para llevar comida y leña a su casa.
- **Manor Lords:** los troncos solo los mueven bueyes, y cada buey necesita un guía humano (un peón libre, o alguien del edificio al que está asignado; aviso de "no hay guía"). Se compran para un corral (un lugar por buey; un buey sin lugar se escapa) y la carreta de buey lleva varios troncos por viaje. El almacén y el granero tienen lugares de carretilla (2, y 6 al mejorarlos): quien sale de ahí carga varias cosas. Los puestos del mercado los arman las familias del almacén y del granero. Límite de producción y reserva por taller.
- **Farthest Frontier:** no hay bueyes; un taller de carros arma carros con carretero que llevan lo pesado y lejano. El mercado tiene vendedores que llevan comida y leña a las casas de su radio (~13 casillas) y les da atractivo. Mínimo y máximo de producción por edificio (la guía oficial lo recomienda para la leña del invierno) y por depósito.

**Lo que decidió el usuario:**
1. **Bueyes como Manor Lords:** un corral; uno o dos bueyes salvados del naufragio; un peón (o alguien del edificio) guía al buey, que arrastra varios troncos o piedras por viaje. A mano se sigue pudiendo, de a uno.
2. **La carretilla del depósito, como Manor Lords:** el depósito y el granero tienen 2 carretillas; el peón que sale con una lleva 4 cosas por viaje y la devuelve.
3. **Mercado con repartidores, como Farthest Frontier:** 1–2 puestos de mercader que llevan comida, leña y agua a las despensas de las casas de su radio; los vecinos dejan de ir solos. Sin dinero todavía: es reparto.
4. **Metas por edificio, como Farthest Frontier, en vez de intendente:** se generaliza la meta de la leñera a mínimo y máximo en los que producen (pescador, recolectora, salina, saladero, leñador): paran al llegar al máximo y vuelven bajo el mínimo.

## 5.14 El paso 11.5: la vida (decidido con el usuario el 4 de diciembre)

**Lo que se investigó:** Manor Lords no tiene nacimientos ni edades: llegan familias por la aprobación y las casas libres; cuando muere alguien la familia hace 30 días de luto y los cuerpos sin enterrar bajan la aprobación. Farthest Frontier tiene nacimientos (gente sana, feliz y con casa de sobra) e inmigración (los grupos grandes se aceptan o no), los niños trabajan desde la adolescencia y los ancianos se lastiman y enferman más y mueren de viejos; el cementerio guarda 4 por casilla y sin lugar los cuerpos traen ratas. Banished: una pareja se forma solo si hay una casa vacía, y la familia de un muerto queda triste unos años, menos si hay tumba. **Ninguno tiene personas con historia** (Manor Lords: nombres sin rasgos; Farthest Frontier: un informe anual de números): la Crónica es de Salmar.

**Lo que decidió el usuario:**
1. **Nacen y llegan por mar:** hijos, y cada tanto una familia en bote. **Simple, sin escándalo** (pedido del usuario al ver la referencia): un aviso dice que va a llegar una familia en barco; el bote llega a la orilla, bajan y caminan hasta la aldea, y listo. Sin aceptar ni rechazar.
2. **Parejas automáticas al haber casa, como Banished:** dos adultos sin pareja se juntan apenas hay una casa con lugar; con lugar en la casa, comida y ánimo, tienen hijos.
3. **Edades como Farthest Frontier** (con la decisión B: 1 año de juego son 5 de vida): los niños no trabajan hasta los 16; los ancianos trabajan igual pero se lastiman más, y pueden morir de viejos.
4. **Cementerio, funeral y luto:** tumbas que se ven; cuando alguien muere, los suyos lo llevan y hay un funeral corto con los cercanos; la familia queda de luto (menos si tiene tumba); sin cementerio el luto dura más y baja el ánimo de toda la aldea. Todo queda en la Crónica.

**El cementerio de Farthest Frontier, a fondo (investigado el 4-dic, a pedido del usuario; versiones 1.0 a 1.1.1):**
- **El edificio:** se traza como un campo (de 3×3 a 10×10 casillas), 4 muertos por casilla (36 a 400); lo levantan los constructores (12,5 de trabajo por casilla, de 10 a 100 de piedra según el tamaño); sin trabajadores, sin mantenimiento ni mejoras; atractivo neutral para las casas de al lado; no da espiritualidad. Las tumbas no se liberan nunca y no muestran el nombre (los jugadores lo piden); se puede reubicar pagando oro. La cripta (nivel 4) guarda cientos en 9 casillas.
- **El trabajo:** no hay sepulturero: llevan los cuerpos los peones, y el entierro va al final de la fila (con pocos peones, puede tardar un año). No levantan cuerpos con una amenaza cerca. No hay cortejo ni funeral visible.
- **Sin enterrar:** el cuerpo queda años, atrae ratas (peste), depredadores y enfermedad; no hay aviso propio.
- **El luto:** "los que pierden a los suyos guardan luto; un cementerio ayuda a sobrellevarlo" (la necesidad "Familia"); ni la duración ni el peso están publicados. Confirmado en el parche 1.0: el duelo lleva a la taberna y la bebida a peleas.
- **Avisos:** la muerte dice el motivo; desde la 1.0 "Murió de vejez" va aparte, menos alarmante. El informe anual separa las causas.
- **Lo que piden los jugadores:** tumbas que se borren con los años (como Banished), nombres en las lápidas, sepulturero, fosa común. **Banished:** la familia sufre menos si había tumba libre; vivir cerca alegra un poco; las lápidas se borran en una generación. **Manor Lords:** la familia de la iglesia hace de sepulturera; 30 días de luto en la casa del muerto (no suma familia), con ícono y contador; cuerpos sin enterrar bajan la aprobación.
- **Lo que decidió el usuario para la pieza 7 (4 de diciembre, noche):**
  1. **Llevan el cuerpo los peones, como Farthest Frontier:** el entierro es una tarea más en la fila de los peones, sin cortejo ni funeral. Esto reemplaza el "los suyos lo llevan" de la decisión 4.
  2. **Las tumbas quedan para siempre:** cada tumba ocupa su lugar. El cementerio se traza como un campo y se agranda cuando hace falta.
  3. **La lápida lleva el nombre y los años:** al pasar el mouse se ve quién era, cuándo vivió y de qué murió; la Crónica lo enlaza.
  4. **El luto dura 3 días con tumba y 6 sin ella:** la familia anda con el ánimo bajo y algo más lenta. Sin cementerio, además baja un poco el ánimo de toda la aldea.

## 5.15 El orden del 10 y el 11.5: de lo fácil a lo difícil (pedido del usuario, 4 de diciembre)

Con las ocho referencias del usuario (`docs/referencias/fase10/logistica_1..4_*.jpg`, `docs/referencias/fase11/vida_5..8_*.jpg`). El usuario pidió empezar por lo más fácil y partir lo complicado en piezas chicas, trabajadas con calma; **el mercado es extenso e importante y va bien trabajado**. Cada pieza, terminada y verificada en el juego, con su revisor y su commit:

| # | Pieza | Qué | Referencia |
|---|---|---|---|
| 1 | **10·1 Metas por edificio** ✔ (4-dic) | mínimo y máximo en el pescador, la recolectora, la salina, el saladero y el leñador (paran al llegar al máximo y vuelven bajo el mínimo); el panel ("Parar en / Volver bajo", la barra, automático), el aviso y sus íconos | logística 4, paneles 1, 5 y 6 |
| 2 | **11.5·1 Las edades a la vista** ✔ (4-dic) | niño, adolescente, adulto, anciano encorvado con bastón, por sexo; Nerea que crece; los chicos trabajan desde los 16; los ancianos se lastiman más y mueren de viejos (el bebé en brazos va con la pieza 5, cuando nacen) | vida 5 |
| 3 | **11.5·2 Llegan por mar** ✔ (4-dic) | con camas libres y comida, una vez por estación: el aviso, el bote de remos que llega a la playa más cerca, baja una familia (una pareja y hasta dos hijos) y camina a la aldea; el bote queda varado | vida 6, paneles 4 |
| 4 | **10·2 La carretilla** ✔ (4-dic) | dos en el depósito y dos en el granero; quien sale con una lleva lo de cuatro viajes a mano (si a mano serían dos o más); empujarla, cargada o vacía, y estacionada; el panel y el aviso | logística 2 y 4 (panel 3) |
| 5 | **11.5·3 Parejas y bebés** ✔ (4-dic) | la pareja que se junta y se muda, la familia que vive junta, los hijos, la cuna a la puerta, la familia en la carta, los avisos (5.16) | vida 6 y 8 |
| 6 | **10·3 Los bueyes** ✔ (4-dic), en tres partes | (a) el buey y su corral; (b) arrastrar troncos y piedra con su guía; (c) el panel y el aviso de "sin guía" | logística 1 y 4 (panel 2) |
| 7 | **11.5·4 La muerte** ✔ (4-dic), en cuatro partes (con la investigación del cementerio de Farthest Frontier; decidida por el usuario el 4-dic, en 5.14 y 5.19) | (a) el cuerpo en su mortaja y el registro de los muertos; (b) el cementerio que se traza y se construye, y la fosa común; (c) el entierro: lo lleva un peón, cava y lo entierra, con la lápida (sin cortejo, eligió el usuario); (d) el luto de la familia, la casa de luto y la visita a la tumba | vida 7 |
| 8 | **10·4 El mercado**, en partes y con calma (a ✔ 4-dic; b y c ✔ 5-dic) | (a) los puestos con su obra y el mercader que los llena desde el depósito; (b) el reparto a las casas de su radio (despensa, leña, agua) y que los vecinos dejen de ir solos; (c) el radio a la vista, el panel y los avisos; (d) medirlo con el año emulado | logística 3 y 4 (panel 4) |
| 9 | ~~**11.5·5 La Crónica**~~ **descartada por el usuario (4-dic, noche)** | ni el libro ni una página por aldeano: "Manor Lords y Farthest Frontier no tienen eso" | — |
| 10 | **11.5·6 Que el ánimo tenga consecuencias** ✔ (5-dic; pedido del usuario el 4-dic a la noche) | el ánimo de días, el trabajo un poco más lento en los extremos, las llegadas por mar según el ánimo de la aldea, la familia desesperada que avisa y se va; el medallón arriba con sus razones (5.20) | fase 12, interfaz 5 ("Village mood") |
| 11 | **12 La fauna, la caza, las amenazas y la salud** (pedido del usuario el 4-dic a la noche), en partes (a, b, c y d ✔ 5-dic) | ver 5.21: (a) la fauna; (b) el cazador; (c) los lobos, el caído y el rescate; (d) la curandera, las hierbas y curar heridas; después la enfermedad, la campana, el jabalí y la curtiduría | fase 12, 1 a 5 |

## 5.16 La pieza 5, parejas y bebés: cómo se arma (4 de diciembre)

Dentro de lo que decidió el usuario (5.14, punto 2: "dos adultos sin pareja se juntan apenas hay una casa con lugar; con lugar en la casa, comida y ánimo, tienen hijos"; referencia `vida_6_familias.jpg`, paneles 1 a 3). Los números son propuestos y se ajustan al medirlos con el año emulado:
- **Quiénes se juntan:** un hombre y una mujer adultos sin pareja, de 18 a 50 años, con no más de 15 de diferencia (con 12, de los ocho náufragos de la semilla 1234 no se juntaba nadie), que no sean de la misma familia (padres e hijos, hermanos). Cada mañana, a lo sumo una pareja por día (la aldea cambia de a poco), y solo si hay una casa con lugar para los dos: una terminada con dos camas libres, o la de uno de ellos con una cama libre (el otro se muda). Aviso con el corazón: "Ana y Bruno se juntaron: viven en la choza junto al pozo."
- **La familia vive junta:** la pareja y sus hijos comparten un número de familia, y el reparto de camas (`Homes`) los muda juntos: una familia entra a una casa solo si caben todos, y no se separa para ahorrar camino. Los solteros siguen como hasta ahora. Las familias que llegan por mar (pieza 3) también: llegan solo si hay una casa donde quepan juntas.
- **Los hijos:** una pareja que vive en la misma casa, con una cama libre en ella, la mujer de 18 a 42, comida guardada para cinco días contando uno más y el ánimo de los dos de 50 para arriba: cada mañana una chance (12 %), como mucho uno por estación, hasta cuatro hijos en la casa. Aviso con el bebé: "Nació Lucía, hija de Ana y Bruno."
- **El bebé:** hasta los 2 años (unos 11 días de juego) está en su cuna, que aparece a la puerta de la casa con él adentro (panel 2). No camina, no se elige, ocupa una cama y no tiene necesidades propias (lo cuidan los suyos). A los 2 empieza a caminar como chico.
- **La carta:** la pareja, los hijos con su edad y, en el chico, de quién es hijo.

## 5.17 La pieza 6, los bueyes: cómo se arma (4 de diciembre)

Dentro de lo que decidió el usuario (5.13, punto 1: "como Manor Lords, con guía; uno o dos salvados del naufragio"; referencias `logistica_1_bueyes.jpg` y el panel 2 de `logistica_4_interfaz.jpg`). En Manor Lords los troncos de una obra los llevan los bueyes, cada uno con un guía. Acá, en tres partes:
- **6a El buey y su corral:**
  - Del naufragio se salvan dos bueyes, atados a una estaca al lado del campamento.
  - El corral es un edificio nuevo: pide madera, tiene una cerca, un cobertizo con techo de paja, el pasto y el bebedero, y dos lugares. Al terminarlo, los bueyes van a vivir ahí.
  - Quietos, pastan, se echan y miran. No comen de las pilas ni se enferman: el campo les alcanza.
  - El buey nuevo se arma en `tools/blender/salmar_buey.py`, facetado como la referencia (el de `salmar_animales.py` era de cajas).
- **6b Arrastrar con su guía:**
  - El corral tiene un puesto de boyero por buey.
  - Cuando una obra necesita 6 troncos o piedras o más, el boyero va al buey, lo lleva a la pila, carga la rastra (hasta 8), la arrastra hasta la obra, descarga y lo devuelve. El guía camina adelante con la soga y el buey atrás tirando de la rastra cargada, como en el panel 3.
  - A mano o con la carretilla se sigue llevando lo chico.
- **6c El panel y el aviso:**
  - En el panel del corral, cada buey con su guía: "Arrastrando troncos" o "Sin guía", y el cupo para asignar o liberar.
  - Si una obra espera material y hay un buey sin guía, sale el aviso con el buey y el signo: "El buey no tiene guía".

## 5.18 La pieza 8, el mercado: cómo se arma (4 de diciembre, noche)

Dentro de lo que decidió el usuario (5.13, punto 3: "mercado con repartidores, como Farthest Frontier: 1–2 puestos de mercader que llevan comida, leña y agua a las despensas de las casas de su radio; los vecinos dejan de ir solos. Sin dinero todavía: es reparto"). La referencia es `logistica_3_mercado.jpg` (y el panel 4 de `logistica_4_interfaz.jpg`). El usuario pidió el mercado "bien trabajado": va en cuatro partes chicas, cada una terminada en el juego antes de la siguiente. Los números son propuestos y se miden en la parte d.

**La idea en una línea:** el puesto es una despensa grande con un mercader. Él la llena desde las pilas y la reparte a las casas de su radio, y esas casas no mandan a los suyos a buscar mientras al puesto le quede.

- **8a El puesto y su mercader:**
  - **El puesto de mercado** es un edificio nuevo, chico: pide 5 de madera y tiene un puesto de mercader. Se levanta como los demás, de abajo hacia arriba (los postes, el armazón, el toldo), que es el panel 2. Modelo en `salmar_obras.py`: cuatro postes, el mostrador, el toldo a rayas rojas y crema, canastos, atados de leña y baldes.
  - **Lo que guarda el puesto:** comida hasta 24 raciones (de las que haya), leña hasta 12 atados y agua hasta 12 tragos (tres baldes). Se guarda en el puesto igual que en una casa ("despensa", "lena" y "agua" en su obra), así cuenta en las raciones de la barra y la comida se pudre como en una despensa. La leña no se quema: no es una casa.
  - **El puesto se ve casi vacío, a medias o lleno** (panel 1): cada cosa, con su parte del modelo según lo que haya.
  - **El mercader lo llena desde las pilas**, empezando por lo que más le falta:
    - comida, en un canasto de 6 raciones (de la pila con más; con eso la comida de las casas sale variada);
    - leña, de a 4 atados a la espalda;
    - agua, un balde de 4 tragos del pozo o del lago más cerca.
  - Con todo lleno, **atiende detrás del mostrador** (panel 3).
  - Se guarda.
- **8b El reparto:**
  - **Las casas de su radio** (30 m del puesto, propuesto) son las que abastece. Cuando una de esas casas queda baja de comida, leña o agua (las mismas marcas con que hoy sale uno de la casa: 5 raciones, 4 atados, 2 tragos), el mercader le lleva desde el puesto lo que le falta, en el canasto o el atado (panel 4).
  - **Los vecinos dejan de ir solos:** una casa cubierta por un puesto que tiene esa cosa no manda a nadie a buscarla. Si al puesto se le acabó, van como siempre (nadie se queda sin comer por esperar al mercader).
  - Con dos puestos, cada casa la abastece el más cerca que tenga.
- **8c Lo que se ve y se avisa:**
  - **El radio a la vista** al poner el puesto y al elegirlo, con las casas que cubre marcadas (panel 5).
  - **El panel del puesto** (panel 4 de la interfaz): el mercader con su cara, cuántas casas abastece y lo que lleva (comida, leña y agua, con su número).
  - **Los avisos:** "El mercado abastece 5 casas" al terminarlo; "Al puesto le falta leña" cuando no hay de dónde llenarlo.
- **8d Medirlo:** el año emulado pone un puesto junto a las casas, y se compara cuánto camina la gente por mandados y cuánto trabaja, con y sin mercado.

**Notas del pulido de la parte a (4 de diciembre, noche; rama `claude/pulido-mercado`):**
- **Ya está, para la parte b:**
  - **Con las pilas sin comida libre, se come del puesto** (`Market.stall_to_eat`; en el Decider, el plan "comer" con `take_home` sobre el puesto). No vale para un puesto que quedó de lado (`blocked`), y el hambre corta la espera y despierta también por lo del puesto (`PeopleSim._food_left`). Sin eso se pasaba hambre al lado del puesto lleno. Vale también con la parte b: los que duermen en carpa y las casas fuera del radio no reciben reparto.
  - **Adelante del mostrador** hay lugares para pararse (`Market.FRONT`, `front_spots`): los usa el que viene a comer, y los puede usar el reparto.
  - **El mostrador va adelante** (`Sites` "solido_c"; el mercader atiende en `Market.COUNTER`, z −0,5). En el medio lo tapaba el toldo desde la cámara.
  - **El puesto al que no se llega queda de lado** (`PeopleSim._unreachable_work`, paso "guardar" en un puesto; el Decider mira `blocked`). Antes el mercader iba y volvía con el canasto para siempre.
  - **La comida variada:** `Market.food_choices` da la lista en orden. Primero va lo que menos tiene el puesto, como `pantry_pick`, sin los tipos que quedan más de HOME_EAT_SLACK m más lejos que el más cerca; si empatan, lo que más sobra. Si el primero queda lejos para la hora, se prueba el que sigue. Con la regla vieja, con 200 galletas y 20 quesos nunca traía queso.
  - **La pila:** la que da más por metro caminado, no la más cerca a secas. La más cerca mandaba a buscar una sola ración.
  - **Cómo se ve:** el canasto en la mano con lo que trae (antes salía el saco al hombro), el atado grande a la espalda, el balde y el delantal del mercader. Detrás del mostrador, cada tanto se agacha a acomodar.
- **Para decidir con el usuario (parte b o d):**
  - **La leña:** con las pilas vacías, la del puesto no la saca nadie. La comida ya tiene arreglo; la leña necesita un paso nuevo, "sacar leña del puesto", o que el reparto la cubra. Sin eso, una casa fuera del radio se queda fría con 12 atados en el puesto.
  - **Bayas y pescado fresco:** no van al puesto porque se pudren en días. Al principio, que es cuando más se junta eso, el puesto queda casi vacío. Hay dos salidas: dejarlo así, o que el reparto lleve lo fresco directo de la pila a la casa, sin pasar por el puesto.
  - **El mínimo de 6 por pila** no crece con la gente: con 30 aldeanos no alcanza para los que van solos. Una opción es que el mínimo sea lo que comen en un día los que el puesto no cubre.
  - **Los tiempos:** con el puesto lleno espera entre 20 y 40 s antes de volver a mirar. Para el reparto conviene que lo despierte una casa que queda baja, como hace `_back_to_work` con las metas.
  - **El aviso de comida** (`Stocks.camp_warning`) cuenta lo del puesto como "despensas de las casas". El texto tendría que nombrarlo.
  - **La malla recorta solo el mostrador:** la mesa del fondo, las bolsas, la leña y los baldes se atraviesan. Si molesta al mirarlo, hacen falta varios rectángulos por edificio (`Sites.fence_obstacles`).

## 5.19 La pieza 7, la muerte: cómo se arma (4 de diciembre, noche)

Con lo que decidió el usuario (5.14): llevan el cuerpo los peones, las tumbas quedan para siempre, la lápida lleva el nombre y los años, y el luto dura 3 días con tumba y 6 sin ella. Referencia `vida_7_cementerio.jpg`; el cortejo (panel 4) no va, porque el usuario eligió los peones. En cuatro partes:
- **7a El cuerpo y el registro:**
  - Al morir, el cuerpo queda donde murió, envuelto en su mortaja (modelo nuevo). El aviso de siempre (la cruz si fue de viejo).
  - Cada muerto queda en un registro, la sección "muertos", que guarda nombre, sexo, nacimiento, día y causa de la muerte, dónde está el cuerpo y su tumba. Es lo que después lee la Crónica.
  - Mientras no tenga tumba, el cuerpo se ve donde quedó.
- **7b El cementerio:**
  - Se traza como un campo: un rectángulo de 6×6 a 16×16 m.
  - Lo levantan los constructores: primero las estacas con la soga y después el muro de piedra bajo con su tranquera (panel 2). Pide piedra según el perímetro.
  - Adentro, lugares de tumba de 1,2×2,4 m en filas.
  - Uno lleno muestra el aviso "El cementerio está lleno: trazá otro".
- **7b' La fosa común, para los enemigos** (pedido del usuario el 4 de diciembre, noche: "la fosa para los cadáveres de los enemigos, que es otro edificio, como Farthest Frontier"):
  - En Farthest Frontier no hay un edificio así. Según sus jugadores, los asaltantes muertos no se entierran: desaparecen cuando termina el ataque. Acá va como idea propia.
  - Es un edificio aparte: un pozo cercado de 4×3 m donde los peones echan los cuerpos que no son de la aldea, sin nombre ni lápida y sin luto. Se va llenando a la vista (la tierra sube) y cuando está lleno se tapa; para seguir, se cava otra.
  - El registro distingue al enemigo del aldeano: el aldeano va al cementerio y el enemigo a la fosa, nunca al revés.
  - Hoy no hay enemigos en el juego: los lobos y los asaltantes son solo la causa de un daño. Cuando lleguen los ataques, sus muertos ya tienen adónde ir.
- **7c El entierro:**
  - Llevar un cuerpo es una tarea de peón, al final de la fila como en Farthest Frontier: después de acarrear y construir, antes de esperar. **Cambiado el 6-dic (5.27):** recién muerto sigue al final de la fila, pero con las horas que el cuerpo lleva en el suelo pasa adelante (en una aldea de 30 nadie enterraba a nadie).
  - El peón va al cuerpo, lo carga al hombro, lo lleva al primer lugar libre del cementerio más cerca, cava (la fosa con la pala, panel 3), lo baja y lo tapa.
  - Queda el montículo con la cruz de madera y flores; con los días se asienta y crece el pasto.
  - Al pasar el mouse por la tumba se ve: "Ilda Corvo · 23–71 años · de vejez", con los años de vida que da la decisión B.
- **7d El luto:**
  - La familia (pareja, hijos y padres) queda de luto 3 días si el muerto tiene tumba, y 6 si no.
  - De luto, el ánimo baja 15 y caminan un 10 % más lento.
  - En la casa, la cinta negra en la puerta y la gota arriba (panel 5). En la carta, "de luto por X (2 días más)".
  - A veces, el de luto va a sentarse un rato a la tumba.
  - Sin cementerio, mientras haya cuerpos sin enterrar, toda la aldea tiene 5 menos de ánimo.
  - Los números son propuestos y se miden con el año emulado.

## 5.20 La pieza 10, que el ánimo tenga consecuencias (5 de diciembre)

Pedido del usuario el 4 de diciembre a la noche ("que el ánimo tenga consecuencias"), con la investigación de la aprobación de Manor Lords y la felicidad de Farthest Frontier (`docs/investigacion/animo_mercado.md`) y el panel "Village mood" de `docs/referencias/fase12/interfaz_5_caza_salud_animo.jpg`.
- **De qué está hecho:** el ánimo del momento (`Needs.mood`) es MOOD_BASE (85) más sus razones (`Needs.mood_parts`): el hambre, la sed, el cansancio, la comida variada, las heridas, el frío, el luto y los muertos sin enterrar. Sumadas dan exactamente el ánimo: lo que dice el medallón es lo que pesa.
- **El ánimo de días** (`Person.mood_avg`) sigue al del momento despacio (24 horas de juego): un mal rato no cambia nada (lo que en Manor Lords son los recuerdos). Las consecuencias leen ese.
- **Las bandas, calibradas con el año emulado** (un día normal da entre 40 y 58; el final del invierno, unos 30), no copiadas de la investigación: desesperado bajo 20, desanimado bajo 35, tranquilo, contento desde 55, animado desde 75.
- **Las consecuencias, chicas y solo en los extremos** (el ánimo ya está hecho de hambre y cansancio, que frenan y matan solos: penalizar fuerte al que tiene hambre era un espiral de muerte):
  - el desanimado trabaja al 93 % y el desesperado al 85 %, solo en los pasos de trabajo (no al caminar, comer ni dormir). El ánimo alto no acelera, como en Manor Lords;
  - la aldea desanimada no atrae botes; contenta, llegan antes (×1,5 la chance diaria);
  - un adulto que pasa 3 días desesperado avisa que piensa irse (con sus dos peores razones) y, si sigue igual 2 días más, se va con su pareja y sus hijos chicos (los grandes se quedan: son su propia familia). A lo sumo una familia cada 5 días y nunca quedando menos de 6. Se repone con margen (desde 25 deja de pensarlo).
- **Lo que se ve:** el medallón arriba, al lado de la gente, con la cara (contenta, neutra o triste) y la banda; su globo dice el ánimo, las razones con su signo y lo que causa ("Llegan náufragos por mar antes", "Los desanimados trabajan más lento", "Una familia puede irse"). La carta dice la banda y "piensa en irse de la isla".
- Los números son propuestos y se miden con el año emulado (el registro anota el ánimo de días promedio y el mínimo de cada día).

## 5.21 El paso 12: la fauna, la caza, las amenazas y la salud (5 de diciembre, madrugada)

Pedido del usuario el 4 de diciembre a la noche: "las amenazas podemos comenzar como Farthest Frontier, que usa lobos o cerdos agresivos", "cazar para obtener piel y carne, para crear ropa", "cómo es el enfrentamiento entre un aldeano y un lobo, o un puesto de cazador contra un lobo, y si recibe daño o se enferma quién lo cura", "bien pulido y exacto, como el buey". Investigación: `docs/investigacion/caza_pieles_ropa.md` y `docs/investigacion/amenazas_salud.md`. Referencias: `docs/referencias/fase12/` (1 el cazador, 2 el cuero y la ropa, 3 los lobos, 4 el curandero, 5 la interfaz).

**La idea en una línea:** una sola fauna con lugares fijos en el mapa (manchones de ciervos, guaridas de jabalíes y de lobos), cada lugar con su población que crece sola hasta un tope; el cazador la caza con arco desde su cabaña y trae carne y pieles; los lobos y los jabalíes defienden su lugar y lastiman al que se acerca; el herido cae, alguien lo rescata y lo cura.

**Lo que se toma y lo que no:**
- De Farthest Frontier: las guaridas visibles que reponen, el jabalí que no ataca salvo que lo provoquen, el cazador como primera defensa, el arco a distancia, el cadáver que se lleva a la cabaña y se carnea ahí, la piel que va a la ropa que abriga, el herido que cae y se rescata.
- De Manor Lords: la manada con tope y crecimiento logístico (sin crías por debajo de 2) y el límite de caza que deja una reserva, respetado por cada cazador que reserva su presa.
- No: los lobos que reaparecen sin fin, los heridos que quedan en el suelo mientras otros pasan de largo, el recurso que solo sirve para vender, la caja negra (todo se ve: la manada, el tope, el límite, la cuenta regresiva del caído).

### En partes, cada una terminada en el juego antes de la siguiente

**12a La fauna** (la base de todo lo demás; esta parte solo trae los lugares, la población y el ciervo: el lobo y el jabalí se suman en la 12c sobre la misma base):
- **Los lugares** salen de la semilla y del terreno, con su propio azar (regla 13: no gastan el de nadie, así el bosque y `regresion.sh` no se mueven) y no se guardan: se recalculan igual al cargar. Manchones de ciervos en los claros al borde del bosque, guaridas de jabalí en el bosque espeso, guaridas de lobos lejos (entre las rocas o el bosque más hondo). Ninguno cerca del campamento del arranque: los ciervos desde 60 m, las guaridas más allá de donde trabaja hoy el jugador emulado (hasta 160 m para el pescador).
- **Cada lugar tiene su población**: arranca con algunos, crece sola cada día hasta su tope (crías por día = r × N × (1 − N/tope); sin crías con menos de 2) y se ve en el mapa.
- **Cómo andan:**
  - El ciervo pasta y camina dentro de su manchón; se alerta cuando alguien se acerca (cabeza alta) y huye corriendo si se acerca más, o si cae uno de la manada; después vuelve despacio.
  - El jabalí hoza cerca de su guarida; no ataca, salvo al que se le acerca demasiado (gruñe primero) o lo hiere.
  - El lobo: de día echado junto a la guarida; al atardecer y de noche recorre su territorio; ataca al que entra.
  - Caminan por la malla de caminos (no atraviesan casas ni el agua) y apoyan las patas en el suelo que se ve.
- **Los modelos nuevos**, al nivel del buey (facetados, esqueleto, patas con IK sin patinar): ciervo, cierva, jabalí y lobo, con sus animaciones (pastar, alerta, huir, hozar, acechar, gruñir, atacar, aullar, echado, morir, muerto, cargado). La guarida de lobos es una cueva de rocas facetadas con huesos (panel WOLF DEN).

**12b El cazador:**
- **La cabaña del cazador**: pide madera, tiene un puesto de cazador y su zona de caza (el círculo, panel HUNTING GROUND). Se levanta por etapas (el armazón, la cabaña con las astas, el secadero de carne con su fuego, la mesa y las pieles apiladas).
- **Caza:** elige un ciervo de su zona cuya manada esté por encima del límite (deja una reserva para que se recupere) y lo reserva. Camina hasta acercarse; el último tramo va agachado y despacio (acechar); a tiro, tensa el arco, apunta y suelta (la flecha se ve volar). Acierta más cuanto más cerca. Si erra, la manada huye y él espera y vuelve a intentar (pocas veces); si acierta, la manada huye y el ciervo cae.
- **Lo trae:** se lo carga sobre los hombros, lo lleva a la cabaña, lo carnea en la mesa y queda carne en su pila y la piel apilada.
- **La carne fresca** se pudre en días, como el pescado fresco; el saladero también la sala.
- **El jabalí** solo si se lo pide en el panel (como Farthest Frontier): da más carne y dos pieles, pero se defiende.
- **El panel:** la manada de cada manchón de su zona (cuántos, el tope y el límite), lo que tiene guardado y si caza jabalíes.

**12c Los lobos atacan** (y el jabalí, sobre la misma base):
- **El ataque:** el lobo que ve a alguien en su territorio lo acecha y lo ataca; los de la manada se suman. Muerde cada tanto: aparece la barrita de vida (ya existe, `HealthBars`).
- **El aldeano:** suelta lo que hace y corre a la casa más cercana (refugio). Si lo alcanzan y tiene herramienta en la mano (el hacha, el pico), se defiende a golpes. Los lobos no lo siguen más allá de su territorio.
- **El cazador defiende:** si un lobo ataca a alguien cerca de su zona, deja lo que hace y le tira. Un lobo muerto da piel y poca carne.
- **El herido:** con poca vida camina más lento; si queda en el suelo (caído), arranca una cuenta regresiva visible. El más cercano que esté libre y fuera de peligro lo levanta y lo lleva a su casa a reponerse.
- **La campana** (panel ALARM de la referencia 3): un poste con la campana; tocarla manda a todos a sus casas y el cazador sale. Va en una parte propia, después del ataque.

**12c-2 El jabalí** (5 de diciembre, de madrugada; los "cerdos agresivos" del pedido):
- **El revolcadero** en el bosque espeso (bosque ahí y alrededor), a 110–300 m del campamento y a más de 45 m de los ciervos y los lobos: el barro con su charco, la tierra hozada, la cama de ramas y hojas y un tronco embarrado donde se rascan. La piara crece como la de ciervos (pare varias crías por año), hasta 6.
- **Cómo anda:** de día hoza con el hocico en la tierra y se mueve de a pocos metros; de noche se echa en el revolcadero.
- **No ataca de entrada** (Farthest Frontier desde la 0.9.6: "non-hostile by default"):
  - al que se le acerca a 12 m le GRUÑE (plantado de frente, la crin erizada, castañeteando), y los de su piara también;
  - el que lo oye se aleja a paso ligero, sin correr;
  - si se le sigue acercando (6 m) o no se va (6 s), carga; el que carga corre detrás hasta 6 m afuera de su lugar y da colmillazos;
  - el cargado huye corriendo para afuera; con poca vida cae, y el jabalí lo suelta.
- **Nadie lo pelea con el hacha:** un jabalí tiene casi el doble de vida que un lobo y pega más fuerte y más lento (Farthest Frontier: 210 y 45 cada 0,8 s contra 80–135 y 28 cada 0,6 s del lobo). La prueba de distribución lo dice: plantado con el hacha, cae una de cada dos veces; corriendo, casi nunca.
- **El peligro filtra los destinos:** nadie va a trabajar a su lugar; el leñador elige el árbol seguro más cerca en vez de quedarse parado.
- **El cazador lo caza solo si se lo piden** (la casilla "Cazar jabalíes" de su cabaña, como Farthest Frontier). Deja 2 por guarida. Le tira desde 22 m; herido, el jabalí carga contra él: le sigue tirando mientras viene y, si lo alcanza, retrocede tirándole de cerca (más lento y acertando menos). Da 30 de carne y 2 pieles, y al hombro pesa más (camina a 0,6 de su paso).
- Los números son PROPUESTOS.

**12c-3 La campana** (5 de diciembre, de madrugada; panel ALARM de la referencia 3):
- **El poste de la campana:** una obra chica (4 de madera): un poste de tronco sobre un pie de piedras, el brazo con su riostra, la campana de bronce y la soga hasta la mano (`salmar_campana.py`).
- **Tocarla** es del jugador, con el botón de su ficha ("Tocar la campana" / "Ya pasó"), como la campana de Farthest Frontier:
  - el adulto libre más cerca corre a la soga y la toca: la campana se balancea mientras suena;
  - todos se meten en la casa o la carpa más cerca, como ante los lobos, y se quedan adentro mientras suene; los que están cuidando a un caído o peleando, no;
  - el cazador no se esconde: sale a defender el lugar donde hay lobos o un jabalí cargando, como cuando muerden a alguien;
  - con "Ya pasó", todos vuelven a lo suyo.
- **El aviso:** cuando los lobos acechan a alguien o un jabalí carga, y hay campana, el aviso dice "tocá la campana".
- Se guarda si está sonando.
- Los números son PROPUESTOS.

**12d La curandera, las hierbas y la enfermedad** (después de ver el 12c en el juego).
**12e La curtiduría y la ropa** (5 de diciembre, de mañana): como Farthest Frontier, una sola obra hace el abrigo con una piel y dos baldes de agua; cada uno usa uno, que dura dos años de juego y abriga 6 °C afuera, en la carpa o en una casa sin leña. Es una ventaja, no una necesidad nueva. El curtidor trae el agua para las tinas y las pieles de la pila del cazador; el que no tiene abrigo va a buscarlo (en otoño e invierno, si ya tiene frío, antes que trabajar; primero los adultos). Quedan para después: el cuero, el sastre y el calzado (el panel TAILOR'S HUT), y la ropa de lino.
- **Decidido por el usuario (5-dic):** los ocho del naufragio y los que llegan por mar arrancan con abrigo, como los inmigrantes de Farthest Frontier (les dura los dos años de juego del abrigo; el bebé que nace en la isla, no).

**12f La enfermedad** (5 de diciembre, de mañana; paneles SICK y TREATING de `salud_4_curandero.jpg`, ALERTS de `interfaz_5_caza_salud_animo.jpg`). Pocas enfermedades, cada una con su causa y su defensa a la vista (punto 5 de la investigación), ni ignorable como en Manor Lords ni opaca como en Farthest Frontier (punto 7):
- **La disentería**, por tomar agua del lago: directo, o la de la casa que alguien trajo del lago (la casa recuerda cuántos baldes vinieron del lago y esos se toman primero). La defensa: el pozo. El aviso lo dice: "Bran se enfermó de disentería: tomó agua del lago. Un pozo cerca de las casas lo evita."
- **El resfrío**, por pasar horas con frío: se juntan las horas con frío (adentro o afuera) y al calor se sueltan; pasadas tres, cada hora más puede resfriarlo. Los dos primeros días (el naufragio) no se resfría nadie: no hay con qué defenderse todavía. La defensa: el abrigo de piel, la leña y una casa. La causa dice dónde: "pasó frío en la carpa, sin abrigo", "en su casa sin leña", "afuera, sin abrigo".
- **El enfermo** no trabaja (conserva su puesto), no rescata ni toca la campana: hace cama en su casa o en la carpa, se levanta a comer y a tomar (con hambre o sed fuertes, aunque esté acostado), camina más lento y se le ve la cara verdosa. De día va a la mesa de la curandera: ella lo atiende y se le pasa antes (con una hierba, le queda la mitad; sin hierba, tres cuartos). La disentería dura dos días; el resfrío, tres. Al pasársele, el aviso lo dice.
- **La carta** dice qué tiene, por qué y cuánto le falta: "con disentería (tomó agua del lago): le falta un día · la atendió la curandera con hierbas".
- **El azar es suyo** (regla 13): sale de la semilla, la persona y el momento; no mueve el de nadie.
- **Decidido por el usuario (5-dic): la enfermedad no mata** (con hambre, sed o frío se muere de eso, como siempre). Tampoco se contagia en esta versión. Las chances son PROPUESTAS: 3 % por trago de agua del lago; 15 % por hora de frío pasadas tres; dos días de gracia al llegar.
- **Las tasas de base** (el año emulado, antes de la enfermedad, semillas 1234 y 77, horas de gente sumadas por día para 8 personas):
  - los tragos: casi todos del pozo viejo del campamento (13 a 18 por día) y, con chozas, del agua de la casa traída del pozo (10 a 16); del lago, 0 o 1 por día; nadie trajo agua del lago a una casa;
  - las horas con frío: 11 a 41 los primeros tres días (el naufragio), cero de la primavera al otoño, y en invierno 11 a 48 por día con chozas y leña (1,5 a 6 horas por persona) o 10 a 130 en la carpa;
  - o sea: hoy la disentería es rara (aparece cuando se trabaja lejos del pozo) y el resfrío es del invierno. Los números de arriba se ajustan con el año emulado con la enfermedad puesta.

**Los números son propuestos** y se miden con el año emulado (cuántos ataques, heridos y muertos por año, con la aldea quieta y creciendo hacia las guaridas).

### Cómo quedó (5 de diciembre, madrugada; el detalle en el devlog)

- **12d, hecho:** la choza de la curandera con su huerta de hierbas (de primavera a otoño), la cura a su mesa (con una hierba, más rápido) y sus dos camas para los caídos (reservadas); la venda en el antebrazo; la carta dice la herida. Lo que cura es la rapidez con que se repone: con hambre, sed o frío no se cura nadie. La enfermedad va aparte (es una causa nueva de bajas en un invierno que ya mata).
- **12a, 12b y 12c, hechos.** La fauna (cuatro manchones de ciervos, dos guaridas de lobos en claros del bosque), el cazador con su cabaña, su gesto de arquero y la carne y la piel, y los lobos: el acecho, la huida a una casa, la pelea con el hacha, el caído que se desangra y el rescate al hombro a la cama más cerca; el cazador sale a defender.
- **Decidido por el usuario (6-dic):**
  1. **El lobo muerto:** queda como está: el cazador lo trae y le saca la piel y algo de carne (no va a la fosa común, que queda para los asaltantes).
  2. **Lo de los lobos, en números:** más peligrosos, en un punto intermedio entre como estaban y "más peligrosos". El usuario propuso además que la manada pueda matar, no solo voltear: en el peor caso (tres lobos alcanzan a un desarmado lejos de una casa), la mitad de las veces lo matan y la otra mitad queda caído, a punto de morir (a confirmar cómo escala con menos lobos). Los números finales, medidos, en 5.24.
  3. **Las obras entre árboles:** se talan al trazar, como Farthest Frontier. Corrección de la premisa: la herramienta ya no dejaba poner una obra con un TRONCO adentro de su círculo ("hay árboles o rocas: cosechalos primero", desde el 3-dic), pero mira solo el tronco: las copas y las esquinas del edificio quedan entre los árboles. Ahora, al ponerla a mano, lo que cae en su huella se marca para talar y la obra espera a que esté limpio. Detalle en 5.24.

### Lo que hay que resolver antes del 12b y el 12c (anotado el 5 de diciembre)

- **El enfrentamiento sale de la aritmética, no de un azar suelto.** Un lobo corre a unos 5,5 m/s y un aldeano a 1,5 (no hay animación de correr): corriendo no escapa nadie. Lo que decide es: el lobo primero acecha despacio (da tiempo a huir si se lo ve a tiempo); no persigue más allá de su territorio (más un margen); muerde cada tanto con una chance de acertar; y **suelta al caído** (gana y se vuelve). Así "herido o caído, casi nunca muerto en el acto" sale de la cadencia, del daño y de la regla de soltar. Va en una función pura con su semilla y una prueba de distribución (mil peleas: con hacha contra un lobo, desarmado contra uno, contra tres).
- **El peligro filtra los destinos, no solo hace huir.** Si no, la cosecha marcada, el acarreo, el entierro, el rescate y el cazador mismo mandan gente al territorio una y otra vez. Una sola consulta (como `blocked`), que el Decider usa al elegir adónde ir.
- **El lobo muerto:** 5.19 dice que la fosa común es para los enemigos. Propuesta: el lobo muerto lo despelleja el cazador (la piel) y no va a la fosa; la fosa queda para los asaltantes, que son gente. **A confirmar con el usuario.**
- **Las animaciones del cazador** (acechar agachado, tensar y soltar el arco, carnear) no van al script de los personajes: ese script ya está en conflicto entre dos ramas (el luto y la cosecha). Van como un modificador del esqueleto, como `Stoop` (el anciano encorvado), y hay que verificar que `BoneBake` (los de lejos) lo tome.
- **El rendimiento:** la población es la verdad; los animales que se dibujan y caminan uno por uno tienen tope. `sonda_rendimiento` con todo al tope antes de cerrar.
- **La regla del tiempo (11):** las decisiones y las mordidas van en segundos de juego con sub-pasos: a velocidad 30, un cuadro no puede saltearse la alerta ni dar tres mordidas juntas.

## 5.22 El paso 13: los caminos (5 de diciembre)

Pedido del usuario: "los caminos, que se construyan como Manor Lords, tengan la funcionalidad y que se puedan mejorar como Farthest Frontier". Investigación en `docs/investigacion/caminos_ml_ff.md`; referencias pedidas en `docs/referencias/prompt_13_caminos.md` (van en `docs/referencias/fase13/`).

**Lo que hacen los dos juegos.** Manor Lords: se traza con puntos y curvas suaves, gratis e instantáneo, un solo tipo (tierra); los edificios se conectan al camino; acelera sobre todo a la carretilla y al buey; no dice cuánto. Farthest Frontier: los constructores hacen el camino de tierra (solo trabajo) y despejan lo que haya debajo; se mejora a empedrado pintando encima (5 de piedra por tramo); el empedrado da solo ~8 % más que la tierra y por eso muchos juegan sin caminos (la queja más repetida).

**Decidido por el usuario (5-dic):**
1. **Se traza como Manor Lords y se construye como obra:** con la herramienta Caminos se ponen puntos y la curva sale suave por ellos; encaja en la punta de otro camino (un cruce) y en la puerta de un edificio. Lo trazado es un plano: los peones lo apisonan (solo trabajo, sin material) y recién ahí es camino de tierra.
2. **Tres niveles, cada uno se nota:** tierra (+25 % de velocidad), grava (+40 %, poca piedra) y empedrado (+60 %, más piedra). La ficha del camino dice cuánto acelera. Mejorar es una obra: los peones llevan la piedra y trabajan.
3. **Un árbol o una roca en el trazado se marca solo para talar** (como Farthest Frontier); ese tramo queda en obra hasta que se despeja, y el aviso lo dice.
4. **Ningún edificio exige camino por ahora.** Los caminos dan velocidad a la gente, la carretilla y el buey.

**Cómo se arma** (los números son PROPUESTOS):
- **Tramos de unos 10 m.** Un camino se parte en tramos; cada uno tiene su nivel, su estado (en obra o listo) y su trabajo. Así un camino largo se usa a medida que se hace y se mejora de a pedazos, como el "por segmento" de Farthest Frontier; un tramo que se está mejorando sigue andando con el nivel que tenía (el error de Farthest Frontier: el que se mejoraba frenaba más que uno de tierra).
- **Ancho 2,6 m** (dos personas); la curva, una Catmull-Rom centrípeta por los puntos (sin lazos ni picos).
- **Dónde no se puede:** el agua, mucha pendiente, encima de una obra, de un campo o del campamento. Los árboles y las rocas sí (se marcan).
- **Trabajo y piedra por cada 10 m:** tierra 20 s de trabajo; grava 2 de piedra y 30 s; empedrado 5 de piedra y 50 s.
- **Las rutas honestas:** cada viaje compara ir directo con ir por la red de caminos (el tiempo de llegar al camino, el camino a su velocidad, y salir); va por el camino solo si llega antes. Sin tocar la malla de navegación: la red es un grafo propio (puro, con pruebas).
- **La velocidad por tramo:** caminando por un tramo listo, la persona (y la carretilla y el buey que lleva) va a la velocidad de su nivel.
- **Se ve:** una franja facetada sobre el terreno, como los campos, con el pasto sacado debajo: tierra con huellas de carro, grava con piedritas, empedrado con piedras y cordón. Lo trazado y no hecho, una línea de estacas.
- **Se guarda** con la partida.

**En partes, cada una terminada en el juego antes de la siguiente:**
- **13a Trazar y apisonar** (hecho el 5-dic): la herramienta (la R, como Manor Lords, y el botón de la barra; con construir o campos prendidos la R sigue girando lo que se pone, porque la C ya era de los campos), la curva, el encaje, lo que no se puede, los árboles marcados, la obra por tramos que hacen los peones, cómo se ve, la ficha, el guardado. Cómo quedó:
  - `Roads` (src/work/roads.gd, puro): la red con sus cruces; un cruce en el medio de otro camino lo parte y cada mitad hereda de los tramos que pisa (el nivel más bajo, la meta más alta). Lo que pisa se revisa en el medio y en los dos bordes cada metro; cruzar otro camino por el medio no se puede (se empieza o se termina en él).
  - El trabajo es de los peones libres, después de cosechar, acarrear y construir (`Decider.ROAD_SCORE` 0,54): primero se tala lo que tapa el tramo.
  - `RoadsView` + `RoadMask`: lo hecho va PINTADO en el terreno (una textura sobre la isla, medio metro por píxel, que lee el shader del terreno), no una cinta encima. El usuario, viendo la cinta: "feo cuando se conecta uno a otro; que se difumine con el césped; el final, que no sea recto". Así el borde se come con ruido y se pierde en el pasto (que además se ralea en la orilla), dos caminos son una sola mancha (en un cruce de tres, un disco más ancho y sin huellas), la punta sin salida se angosta y termina redonda, y la luz sigue saliendo de cada cara del terreno (facetado). En invierno, nieve pisada: más fina y más gris que la del prado. Lo planeado, estacas y una línea de puntos clara, como el panel 4 de la referencia.
  - La ficha (`RoadCard`) dice cómo va y no promete velocidad hasta 13b. Un aviso por camino cuando pasa un día sin avanzar y hay un porqué que el jugador arregla (los árboles que nadie marcó, enseguida).
- **13b Usarlos** (hecho el 5-dic): la ruta honesta por la red y la velocidad por tramo; la carretilla y el buey van con quien los lleva, así que también aceleran. Cómo quedó:
  - `PathWalk.advance_time`: cada pedazo del recorrido con su factor (tierra ×1,25, grava ×1,4, empedrado ×1,6). Avanza por tiempo, así que da lo mismo de una vez que de a cuadros.
  - `RoadRoutes.best` (puro): entra en el punto del camino más cerca de donde está, sigue la red con Dijkstra sobre los cruces (el tiempo de cada tramo, por su nivel) y sale en el punto más cerca de donde va. Va por el camino solo si llega antes (5 % y 2 s de margen), contando entrar y salir.
  - `PeopleSim`: un viaje por el camino son dos pedidos a la navegación (hasta la entrada y desde la salida) y el camino en el medio, sin tocar el plan; la caza y la huida van por el campo, y un viaje de menos de 25 m va derecho.
  - La ficha dice cuánto acelera.
  - Medido en el juego (`sonda_caminos`): por un camino recto de 60 m va por él y camina a 1,375 m/s en vez de 1,1. Los caminos curvos y cortos de la sonda no convenían: en línea recta se llegaba antes, y la ruta honesta iba derecho, como tiene que ser.
  - Lo que gana el año entero se mide con 13d, cuando el jugador emulado trace caminos.
- **13c Mejorarlos** (hecho el 6-dic): grava y empedrado con la piedra y el trabajo, la ficha con la mejora y su avance. Cómo quedó:
  - Se pide el nivel que sigue para el camino entero desde la ficha (de a uno, como el panel 2: de tierra a empedrado son dos mejoras) y se hace tramo por tramo: cada tramo acelera apenas se termina. Para mejorar solo un pedazo, se lo separa con un cruce (el "tramo a tramo" de Farthest Frontier queda así; si hace falta pintar la mejora encima, va después).
  - Cada tramo espera su piedra (`Roads.stone_for`: grava 2 y empedrado 5 cada 10 m, al menos una) en una pila al costado; los peones libres la traen de la pila (o con la carretilla) y recién con toda trabajan. Las obras van primero: un camino toma solo la piedra que sobra (`Decider.road_stone_free`, PROPUESTO).
  - La piedra vuelve a la pila al quitar el camino, cancelar la mejora o partir un tramo que la esperaba (`Roads.returned`); la puesta queda en `Roads.spent`.
  - Se ve pintado en el terreno: la grava clara con piedritas y piedras sueltas en la orilla; el empedrado con su junta, su relieve y el cordón. El nivel va en dos canales de `RoadMask` (con uno solo, entre tierra y empedrado aparecía grava). Los cruces redondean la esquina de adentro con una unión suave de los brazos del nivel más alto (antes un disco, que con el cordón hinchaba el camino); en un cruce mezclado, la tierra llega hasta el borde del empedrado.
- **13d El jugador emulado traza caminos** (hecho el 6-dic): `partida_emulada.gd caminos=1`. Lo que salió:
  - **Dos arreglos del juego que encontró el jugador emulado:**
    - los caminos no se hacían nunca en el primer año: apisonar va después de cosechar, acarrear y construir, y siempre hay algo de eso. Ahora tienen PRIORIDAD ALTA en su ficha, como las obras (`Roads.set_priority`, `Decider.ROAD_PRIORITY` 0,04: antes que lo normal, no antes que una obra con prioridad), y el aviso de un camino que no avanza dice "los peones están con otras cosas; dale prioridad desde su ficha";
    - casi nadie los usaba: la ruta honesta miraba solo el camino más cerca del origen y, si ese no llegaba al destino, iba derecho aunque otro sí llegara. Ahora prueba los tres más cerca de cada punta (`RoadRoutes.ENTRIES`).
  - **El jugador emulado** traza a la puerta de cada obra, llegando de frente, saliendo del borde del campamento o de un camino que ya existe (arma una red), por la ruta de la navegación o rodeando el edificio, y sin rodeos de más del 25 %; lee los avisos de los caminos (prioridad, sacar a uno de un puesto); manda a grava el de la granja si sobra piedra. Cuenta la piedra cada día (cuadra) y cuánto ahorran los viajes por camino (`ahorro_camino_s`).
  - **La medición del año no muestra ganancia:** en el primer año la aldea es chica (todo a menos de 70 m). Trazados temprano, les sacan peones a las obras cuando más hacen falta y los usan entre 0 y 64 viajes por año; trazados con las obras terminadas (día 16 a 19, otoño e invierno), nadie los usa. El ruido del año (la misma semilla, de 0 a 124 raciones al final, o de 0 a 4 muertos según la carga de la máquina) es mucho más grande que lo que pueden dar. **Decidido por el usuario (6-dic): queda así**, como en los dos juegos: los caminos son de la aldea que crece; no se tocan la velocidad ni la prioridad para que rindan en el primer año, y se miden en el año 2 con el ahorro directo (`ahorro_camino_s`).

## 5.23 Los talleres y la casa que crece (6 de diciembre)

Pedido del usuario (6-dic): "el pan, la ropa de lino y la casa que crece, el calzado, la construcción: el aserradero, el horno de tejas y la cantera", con una hora y agentes en paralelo. Lo que tienen Manor Lords y Farthest Frontier y nosotros no: las cadenas de producción y la vivienda que sube de nivel.

**Los talleres (hecho):** un solo sistema, con la receta como dato del edificio (`Sites.BUILDINGS[tipo].taller`: de, n_de, a, n_a, s, que, va, herramienta; desde el 7-dic un taller puede tener varias, `recetas`: el ahumadero, 5.45) y lo puro en `Crafts` (con pruebas). El que trabaja trae lo que pide de la pila más cerca, lo trabaja en su mesa y deja lo que sale en la pila del taller; para con su pila llena (`Crafts.FULL`, 24) y dice por qué espera.
| Taller | Pide | Da | Por tanda |
|---|---|---|---|
| molino | grano (el de la trilla) | harina | 2 → 2, 25 s |
| panadería | harina | pan (comida: sacia 45, dura una semana) | 2 → 3, 30 s |
| telar | lino (de los campos) | tela | 2 → 1, 40 s |
| sastrería | tela | ropa | 1 → 1, 35 s |
| zapatería | piel (del cazador) | zapatos | 1 → 2, 40 s |
| aserradero | tronco | tablones | 1 → 3, 30 s |
| barrero | nada | arcilla | → 2, 25 s |
| horno de tejas | arcilla | tejas | 2 → 4, 40 s |
| cantera | nada | piedra | → 1, 30 s |
Todos los números son PROPUESTOS. Las cuentas cierran: lo que se convierte va a `used` y lo que sale a `produced` (la comida y los troncos de la partida emulada cuadran); la cantera y el barrero cuentan como cosechado.

**El pulido (hecho, 6-dic tarde):**
- **Dónde se ponen:** la cantera, con rocas a menos de 35 m (`Crafts.ROCKS_M`); el barrero, a la orilla de un lago de agua dulce, a menos de 22 m (`Crafts.SHORE_M`). Si no, la herramienta de construir dice por qué no (`Crafts.place_why`).
- **Los hornos queman leña:** la panadería gasta 1 por tanda y el horno de tejas 2 (`con`/`n_con` en la receta). El que trabaja carga el horno (paso `cargar_horno`, de a 3, hasta 6 adentro) y sin leña espera y lo dice ("no hay leña para el horno"). La leña del horno se suma a `sites.burned`, así que la cuenta de la leña sigue cerrando.
- **La ropa de lino y los zapatos se usan:** como el abrigo de 12e, el adulto que no tiene va a buscarlos a la pila y se los pone; duran 28 días (`Clothing.GARMENTS`). La túnica abriga +2 °C; con abrigo manda el abrigo. La ficha del aldeano dice qué lleva puesto.
- **Los medallones** de los nueve talleres, la casa y la casa de piedra (`assets/ui/buildings/`, grupo `fase14` de `salmar_iconos.py`, con un encuadre que llena el disco igual en todos). A 60 px el sastre y el zapatero casi no se distinguen; en el menú los separa el nombre.

**La casa que crece (hecha):** `HouseLevels` (puro, 24 pruebas): choza (1) → casa (2: 6 tablones, 8 tejas, 2 piedras, 80 s) → casa de piedra (3: 10 piedras, 10 tejas, 4 tablones, 120 s); camas 4/6/8, calor con leña +0/+2/+4 °C, despensa 12/16/20. Sube de a un nivel si tiene cubierto (PROPUESTO): al 2, comida variada (2 tipos en 3 días), leña (ningún día sin leña cuando hacía falta) y ropa (todos los adultos con ropa o abrigo); al 3, además pan, zapatos y 3 tipos de comida. En el juego:
- **Lo que se anota por casa:** el día de cada comida que se come ahí (`note_meal`) y los días en que hacía falta prender y no había leña (`note_cold`, los últimos 4). `Sites.house_snapshot` arma la foto que lee `HouseLevels.check`.
- **El aviso:** cuando una casa tiene lo que pide, "La casa de X puede crecer a casa: tiene lo que pide (mirá su ficha)", una vez por casa y por nivel. La mejora la pide el jugador, como en Farthest Frontier.
- **La ficha:** "PARA SER CASA" con cada requisito en ✓ o ✗, el costo y el botón Mejorar (apagado si no puede). Mientras se mejora, "MEJORANDO A CASA" con el material que llegó y "Cancelar la mejora", que pide confirmar y devuelve lo entregado a las pilas.
- **La mejora es una obra sobre la casa habitada** (`s.mejora`: nivel, llego, trabajo): los peones le llevan el material y la levantan como a una obra nueva, con la familia adentro (sigue siendo casa). Al terminar, el material queda en la casa (la cuenta cierra), sube el nivel, cambia el modelo, se reacomoda la gente con las camas de más y avisa "La casa terminó su mejora: ahora es casa, con 6 camas".
- **La despensa más grande se usa:** la casa repone antes (`Sites.food_low_of`: con 5 raciones o menos la choza, 7 la casa, 8 la de piedra; más gente, más reserva) y el mercader la llena hasta su tope (12/16/20).
- **La mejora es una obra más:** arranca sin prioridad y la ficha deja dársela; los caminos no se llevan su piedra; avisa si se traba (sin aserradero o sin horno de tejas, por ejemplo) y los bueyes le arrastran la piedra.
- **Se guarda** el nivel, la mejora a medias, las comidas, los días sin leña y el aviso ya dado; una partida de antes carga como choza. Lo que llegó en cada mejora terminada queda en la casa también después de cargar (la cuenta de la piedra cierra).
- Pruebas: `test_casa_crece_juego` (13) y `sonda_casa_crece` (de la choza a la casa en el juego, con fotos).

## 5.24 Las decisiones del paso 12, en el juego (6 de diciembre)

Las tres decisiones de 5.21. La 1 (el lobo muerto da piel y carne) queda como estaba.

**3. La obra limpia su lugar (hecho):**
- **El hueco que había:** `BuildTool.check` rechazaba una obra con un tronco adentro de su `radio`, pero la casa ocupa más que ese círculo (la choza: 5,5 × 4,4 m de planta y su tierra pisada). Medido con `sonda_obra_bosque`: de 660 lugares que el chequeo dejaba alrededor del campamento, 82 tenían árboles o rocas dentro de la huella de la casa (hasta 4).
- **Ahora, al ponerla a mano** (el clic, `place_at(pos, clear)`): lo que cae en su huella se marca para talar. La huella es la planta más 1,3 m por lado (la tierra pisada) y el lugar de cada pila (`Sites.clearing_hit`). El fantasma ya no se pone rojo por los árboles; la ayuda dice cuántos se van a talar.
- **La obra espera** hasta que no quede nada en pie (`Sites.cleared`, en `next_build`). El material llega mientras tanto. Los talan los peones libres, que van a lo marcado.
- **La ficha** dice "espera que talen N árboles o rocas de su lugar" (y "Material listo" en vez de "Levantándose"). Si el jugador desmarca uno, dice que nadie lo marcó. El aviso de obra lenta da la misma razón y agrega si no hay peones libres.
- **Cancelarla** desmarca lo que marcó ella, salvo lo que tapa a otra obra o lo que el jugador había marcado antes. Es la regla de los caminos (`talar` y `marcados` en la obra; se guardan).
- **Las sondas y el jugador emulado** siguen poniendo en lugar limpio (`check` sin `clearing`), así el año medido no cambia.
- **Anotado:** el cementerio trazado sigue con la regla de antes. La prioridad de la obra no apura su tala. Lo que tapa una obra junto a los lobos o donde no se llega espera (nadie va): el aviso de obra lenta lo dice.
- Pruebas: `test_obra_tala` (9) y `sonda_obra_bosque`. La sonda va en bosque cerrado, por el clic: 4 abedules marcados, talados, la casa levantada con el lugar limpio (trabajo 0 hasta el último) y otra obra cancelada que desmarca lo suyo.

- **Lo que encontró el revisor, arreglado:**
  - la huella era más chica que el círculo que antes se rechazaba, en los edificios con la planta corrida (la cantera: la pared de atrás quedaba afuera). Ahora cubre el círculo de siempre, la tierra pisada y la planta en su lugar (`solido_c`);
  - las marcas de las obras y las de los caminos no se veían: cancelar una obra desmarcaba un árbol que también tapaba a un camino, y quitar el camino, uno de la obra. Ahora se pasan (`Sites.release_marks` / `adopt_marks`, `Roads.adopt_marks`), también entre dos obras;
  - los del puesto parado que ayudan a levantar las casas no talaban: con todos con puesto, la choza del bosque no se empezaba nunca. Ahora también talan lo que tapa a una casa (`Sites.house_clearing`, `Harvest.nearest_among`);
  - el aviso de obra lenta decía "los peones están con otra cosa" cuando lo que tapa la obra está junto a los lobos o no se llega: ahora lo dice;
  - el tocón quedaba dibujado adentro de la choza (en las esquinas): se esconde en toda la planta.

**2. Los lobos (hecho):** más peligrosos, en un punto intermedio, y que puedan matar (confirmado por el usuario el 6-dic: 50 % con tres, 25 % con dos, 10 % con uno, nunca al que pelea con la herramienta).
- **La manada remata al que cae** (`Fight.FINISH`, `finish_chance`): la chance es por los lobos que lo están atacando (`WildlifeRun.attackers`). Al que pelea no lo rematan nunca: con la herramienta en la mano, o el cazador que salió a defender (con el arco; ahora sigue tirando cuando lo muerden, antes huía a la primera mordida). El que caza ciervos y se topa con la manada huye: no pelea con ella. A los chicos sí: nunca pelean. Al que sueltan lo dejan a punto de morir (`NEAR_DEATH`: 10 de vida, unas 5 horas para levantarlo; antes quedaba con unos 17, unas 8 horas). El aviso: "Fulano murió (lo mató la manada de lobos)".
- **Cuánto voltean:** muerden cada 1,15 s (antes 1,3). **Cuánto alcanzan:** persiguen 27 m más allá de su territorio de noche y 12 de día (antes 22 y 10). La velocidad del acecho no se tocó: el que los ve a tiempo y corre sigue llegando sano (Ana, en `sonda_lobos`, con vida 100).
- **Un error de antes, arreglado:** en el juego a nadie que corriera lo mordían NUNCA. El lobo apuntaba a donde estaba la presa en su último pensamiento (cada 0,4 s), frenaba al llegar y se quedaba a 1,5 m, apenas fuera de su alcance (1,4). `Fight.simulate` sí lo mordía (al que corre, con la mitad de acierto). Ahora, a la presa que huye la alcanza de un salto (`Fight.LUNGE`, 1,8 m). Por eso "sin muertes por lobos" del año emulado no probaba nada: ni siquiera había mordidas en las huidas.
- **Medido** en `Fight.simulate` (2.000 peleas por caso; antes → después):

| Caso | Cae | Muere | Vida del caído vivo |
|---|---|---|---|
| 1 lobo, con el hacha | 7 % → 9 % | 0 → 0 | 17 → 10 |
| 1 lobo, desarmado, persecución corta (6 s) / larga (15 s) | 0 / 18 % → 0 / 34 % | 0 → 0 / 3 % | 17 → 10 |
| 2 lobos, desarmado, corta / larga | 4 / 95 % → 11 / 99 % | 0 → 3 / 25 % | 17 → 10 |
| 3 lobos, desarmado, corta / larga | 42 / 99,9 % → 60 / 100 % | 0 → 30 / 50 % | 17 → 10 |
| 3 lobos, con el hacha | 100 % → 100 % | 0 → 0 | 17 → 10 |

- **En el juego** (`sonda_lobos`, caso nuevo): Dora, desarmada junto a la guarida y lejos de una casa; la manada la alcanza, la voltea y la remata o la deja a punto de morir, con el aviso y la cuenta de horas. Pruebas: `test_pelea` (7: las bandas corridas un punto, la manada que remata según cuántos son, la chance, y que al que pelea no lo rematan) y `test_lobos` (3 nuevas: en el juego, con los tres lobos encima, la rematan o la dejan a punto de morir, y al que pelea con el hacha o el arco no; el cazador que defiende sigue tirando). La sonda con otras semillas: con la 1234 y la 77 la manada al caer era de 3 (la chance sale de la manada entera); la sonda está armada para la 1234 (con otras, los lobos no siempre llegan a la escena).
- **Lo que encontró el revisor de los lobos, arreglado:** al que ya se metió en la casa lo podían seguir mordiendo hasta que el lobo volvía a pensar (0,4 s) y, si caía, lo sacaban y lo podían rematar; un lobo podía ponerse a acechar a alguien que acababa de morir en el mismo cuadro; la lápida decía "de lo mató la manada de lobos" (ahora "de la manada de lobos"); el tocón de lo talado asomaba en las esquinas y bajo la pila.
- **Para saber:** de noche nadie va a rescatar cerca de una guarida (el Decider no entra al territorio de noche), así que al que dejan a punto de morir de noche cerca de la guarida casi siempre se lo encuentra muerto al alba. El salto del lobo mide la distancia sin mirar las paredes; como las casas son obstáculos de la malla y el lobo persigue del mismo lado, no se vio, pero queda anotado.
- **Anotado:** el jabalí tiene la misma forma de perseguir (`_tusk_step` usa `Fight.REACH`); no se tocó porque nadie le huye corriendo (se aleja y él carga desde cerca), pero conviene medirlo.

## 5.25 La aldea entera: el jugador emulado juega años y construye todo (6 de diciembre)

Pedido del usuario: "medilo y además medí todo: construí todos los edificios, jugá como un jugador, que tenga muchos aldeanos, que cada cosa sea funcional, hacé una aldea con sus calles".

**El jugador emulado, dos modos nuevos** (`tools/sondas/partida_emulada.gd`; los de antes no cambian):
- **`aldea=1`, la partida orgánica:** el primer año es el de siempre (siembra, caza, mercado, caminos). Desde el día 29 juega la aldea: planea una calle que sale del campamento con lotes a los dos lados (las casas mirándola) y otra que la cruza para los talleres; pone los 28 tipos de edificio en su orden (`VILLAGE_PLAN`); deja camas de más para que llegue gente; reparte a la gente cada mañana (lo de comer y la leña primero, peones de sobra para las obras, y los talleres por turno, solo los que tienen con qué trabajar); traza los campos de comer que hacen falta para la gente que hay; manda a crecer las casas que pueden; toca la campana si avisan lobos.
- **`muestra=1`, la aldea de muestra:** lo mismo desde el día 2, con manos y despensa de sobra: 3.100 raciones de más, troncos, piedra, semilla para varios campos y siete parejas que llegan en bote (por el camino de siempre). Mide que cada cosa funcione, no si la aldea se alimenta sola.
- **Los lotes se ponen como con el clic** (`place_at(q, true)`): la tala al trazar se ejercita de verdad.
- **De cada edificio dice una de tres cosas:** funcionó; no le tocó (sin gente o sin lo que pide); o FALLÓ (con gente y con lo que pide, y no dio nada). Mide con lo producido, no con la pila. Además, las cuentas de los bienes nuevos (harina, tela, ropa, zapatos, tablones, tejas, arcilla) tienen que cerrar cada día.
- **La corrida larga:** el registro se vuelca cada día; la velocidad baja sola si caen los cuadros por segundo (≈ 1 s de juego por cuadro, como la partida de base); la partida se guarda en su mejor momento (ranura «aldea» de las sondas) y `sonda_aldea_fotos` la carga, compara la huella y saca las fotos.
- Scripts de la sesión: `aldea.sh <días> <modo:semilla>…` (en paralelo, sobre una copia quieta).

**Lo medido — el año con caza y los lobos nuevos** (4 semillas, 28 días): "todo bien" en las cuatro, pero con 0 ataques y 0 mordidas: las guaridas quedan lejos (268 m en la 1234) y el primer año no las toca. No dice nada de los lobos nuevos.

**Lo medido — con este jugador emulado, la partida orgánica no pasa del segundo año** (4 corridas con el primer año de base, semillas 1234 y 77; otras 2 en las que el jugador cambiaba el primer año salieron peor). Vale para este jugador (una granja, cuatro labradores, la semilla del naufragio): no prueba que ningún jugador pueda.
- El día 28 siguen los 8 vivos con 40 a 110 raciones. En la segunda primavera se acaban (día 33–35) y mueren de hambre entre el 35 y el 42; en una corrida llegaron raspando a la cosecha (4 raciones el día 35) y cayeron en el segundo invierno.
- **La cuenta:** en 40 días la aldea produjo 412 raciones (nabos 171, habas 123, pescado 54, bayas 64) y comió 621. La diferencia la cubrió lo salvado del naufragio (250): el primer año "pasa" porque arranca con comida de regalo.
- **Por qué no alcanza** (reglas de hoy, no errores):
  - cada campo da UNA cosecha por año (se siembra solo en su estación) y el año dura 28 días: un campo de 7 × 7 da unos 170 nabos o 120 habas con suelo 0,75 (con suelo 0,5, la mitad);
  - una persona come 2,2 raciones por día: 62 por año. Un campo alimenta a dos o tres;
  - la semilla del naufragio alcanza para UN campo de nabos y UNO de habas (10 de cada una; un campo pide 7,35);
  - las distancias mandan: una hora de juego son 23 m caminando. La pescadora que vive en el campamento, a 100 m de su choza, pesca una vez por día (54 pescados en 35 días);
  - cuatro labradores por granja, y la granja solo trabaja campos a 45 m o menos.
- Con eso, cada labrador alimenta a dos o tres personas: no sobra para tener oficios. **Es una decisión de equilibrio del usuario** (las opciones, en el devlog).

**Defectos del juego que encontró, arreglados (cada uno con su prueba):**
- **Lo que tapa una obra se tala primero** (e1c4720). Dos chozas puestas con el clic en lotes con árboles quedaron 16 días al 0 %, aunque el jugador les dio prioridad: los peones talaban "lo marcado más cerca" (una mata de bayas a 150 m contaba igual). La gente se heló en las carpas. Ahora va primero lo que tapa una obra, y antes que todo lo de una obra con prioridad (`Sites.obra_clearing`).
- **Con sed fuerte, el agua cercana va antes que la comida lejana** (e1c4720). Una se murió de sed dos veces yendo a buscar pescado a 100 m con el pozo al lado: el hambre le ganaba a la sed por poco y el viaje largo no se corta (`Decider.WATER_FIRST_M`).
- **El bote no llega a una playa cuyo camino cruza un revolcadero o una guarida** (a295bea). En la semilla 1234 trece familias llegaron por mar y el jabalí que había entre la playa y el campamento mató a casi todas (33 de 38 muertes). `Arrivals.path_crosses`.
- **No se pone ni se levanta una obra junto a los lobos o a un revolcadero** (75e8cae). El jugador podía dejar un lote a metros de una guarida y los peones iban ahí. Ahora la herramienta lo rechaza a menos de 8 m de la zona de peligro ("es el territorio de los lobos: nadie iría", "hay un revolcadero de jabalí: nadie iría"); una obra que quedó ahí no se acarrea ni se levanta, y sale un aviso (`Wildlife.danger_place`, `BuildTool.DANGER_MARGIN`).

**Defectos del jugador emulado, arreglados:** trazaba campos hasta a 56 m de la granja, que solo trabaja hasta 45 (en la semilla 77, dos de cuatro quedaban sin tocar; la herramienta del juego sí lo impide: "lejos de una granja"); le daba prioridad a siete caminos con las chozas sin hacer.

**Anotado:** un enfermo murió de sed en plena hambruna (un caso); en invierno el jugador no empieza obras.

**El jabalí en la aldea de muestra: arreglado en 5.27.** Lo que decía este punto estaba mal medido: los caminos de la casa al trabajo no pasan por ningún revolcadero (se midió con 27 m de radio y el jabalí sale al cruce hasta 20). Lo que mataba era otra cosa: ver 5.27.

**Lo medido — la aldea de muestra** (3 semillas, 84 días, con la despensa llena; la tabla es de la primera corrida, con reloj):

| Semilla | Lo más que hubo | Edificios | Tipos puestos | Funcionaron | Calles |
|---|---|---|---|---|---|
| 77 | 30 personas (día 46) | 39 | 28 de 28 | 23 (4 no les tocó, la fosa no aplica) | la principal y los dos ramales |
| 314 | 24 | 37 | 26 | 21 (1 falló) | la principal y los dos ramales |
| 1234 | 27 | 32 | 21 | 16 (3 fallaron) | la principal y un ramal (el otro, mucha pendiente) |

- **Lo que funcionó en la 77:** depósito, las ocho chozas, leñador, recolectora (864 bayas), cazador (192 de carne), curandera (22 atendidos, 23 curados), curtiduría (6 abrigos), pescador (585 pescados), leñera, salina (21 de sal), las dos granjas (411 nabos, 402 habas, 80 de lino, 56 gavillas), molino (10 de harina), telar (24 de tela), sastrería (24 de ropa), zapatería, aserradero, cantera (30 piedras), barrero, saladero (60 salados), los dos pozos (2.720 tragos), granero, corral (los dos bueyes viven en él) y el puesto de mercado (125 repartos).
- **Lo que no llegó a funcionar:** la panadería y el horno de tejas, la campana (no hubo lobos a la vista) y el cementerio. Sin tejas, ninguna casa creció.
- **La corrida final** (con paso fijo, 5.26: repetible, es la que queda de referencia; `tools/sondas/aldea.sh 84 muestra:77 muestra:314 muestra:1234 aldea:1234`): 31 personas en la 77 (día 50; 36 edificios de 27 tipos, 20 funcionando), 30 en la 314 (38 edificios de 26 tipos, 20 funcionando) y 28 en la 1234 (30 edificios de 20 tipos, 17 funcionando). La orgánica de la 1234 duró hasta el día 78: 8 vivos y 90 raciones el día 28, 9 vivos y 0 raciones el día 56, nueve muertes de hambre.
- **A revisar, sin trazar todavía.** Los números son de la corrida final; la primera, con reloj, mostró lo mismo con otros números:
  - ~~**el cementerio, sin una sola tumba**~~ (47 y 44 muertes, el cementerio terminado): arreglado en 5.27;
  - **talleres que con gente y con lo que piden no dieron nada:** el horno de tejas en la 314 (16 días; en la primera corrida, 21, y 31 en la 1234), la zapatería y la curtiduría en la 1234 (6 y 30 días) y, en la primera corrida, la panadería en la 314 (8 días). Solos, en `sonda_talleres`, andan (8 de arcilla, 4 tejas, 8 zapatos). La sospecha para los hornos es la leña (la aldea la tiene en cero y "lo que pide a mano" no la cuenta); para la zapatería y la curtiduría no hay hipótesis. En la orgánica de la 1234, además, la cabaña del cazador: 17 días con gente y nada.
- **La casa del pescador funciona:** con una choza al lado de la suya, 585 pescados en la partida; viviendo en el campamento, a 100 m, eran 54 en 35 días. El juego ya muda solo a cada uno a la casa más cerca de su trabajo.
- **El guardado de una aldea grande anda:** la partida cargada tiene la misma huella que la guardada (30 personas, 37 edificios, 10 caminos, 2.170 raciones). Fotos en `sonda_aldea_fotos`.
- **Con la comida resuelta, mata el frío:** de 15 a 31 muertes de frío por partida (24, 15 y 30 en la corrida final), adentro de la choza y con la leña en cero. En tres años la leñera dio 93 atados para ocho casas (hacen falta unos 160 por año): la quemaron toda antes del segundo invierno. Cada invierno se muere media aldea con casi 2.000 raciones en las pilas. **Ojo con la lectura:** el jugador emulado puso UNA leñera para ocho casas y no sumó otra. Eso muestra que este jugador no escala la leña, no que la leña esté mal equilibrada: falta medir con dos o tres leñeras antes de tocar un número.
- **El jabalí:** 17 muertes en la 314 y 9 en la 77 en la corrida final (14 y 23 en las dos anteriores de la 314): arreglado en 5.27 (ninguna después).
- **Regla vigilada abierta — de sed con el pozo a mano y de hambre con las pilas llenas:** 18 de sed y 14 de hambre entre las tres aldeas de muestra en la corrida final (21 y 17 en la primera). Lo que dice el registro de esas 32: la mayoría con frío (24 con menos de 8 °C afuera; 19 con la leña de su casa en cero) y en la calle: yendo al pozo, volviendo a la choza porque tienen frío, llevando leña. No es que se queden adentro (como decía la primera versión de este punto): van y vienen entre calentarse en una casa sin leña y salir a tomar o a comer, y no llegan. Dos pistas aparte: dos murieron de hambre "reponiéndose en la choza de la curandera", sin frío y con más de 1.600 raciones (¿quién le da de comer al que está en cama?); y en la primera corrida de la 314, cuatro de la misma casa (la choza 10) murieron de hambre entre el día 18 y el 25 con más de 2.300 raciones.

## 5.26 Las pruebas y las emulaciones, más rápidas (6 de diciembre)

Pedido del usuario: "las pruebas y emulaciones duran demasiado; ¿qué proponés, sin perder calidad?". Aprobó empezar por el paso fijo, el corte temprano y las pruebas en paralelo, validando primero que el paso fijo dé lo mismo.

- **El paso fijo** (`Godot --headless --fixed-fps 30 … -- paso=fijo`): las emulaciones estaban atadas al reloj (30 cuadros por segundo de reloj, cada cuadro un segundo de juego). Con paso fijo cada cuadro avanza exactamente ese mismo segundo y no espera: corre tan rápido como dé la máquina. Para que además salga igual con la misma semilla, en ese modo (`SimStep.FIXED`) nada de la simulación depende del reloj real ni de un hilo: la fila de caminos atiende por cantidad y no por microsegundos (`PathQueue`); la malla de navegación se hornea y se rehace en el mismo cuadro; y ni el mapa de navegación ni cada región se ponen al día en hilos (`NavBuilder`). El juego con ventana no cambia.
- **Lo que costó llegar a "sale igual"** (tres tropiezos, los tres de la herramienta y no del juego):
  - Godot se queda con `--fixed-fps` y el juego no lo ve: el modo no se activaba. Por eso se avisa además con `paso=fijo`;
  - con el horneado todavía en hilos, la misma semilla daba tablas distintas desde el primer día;
  - con el mapa ya sin hilos pero las REGIONES todavía en hilos (Godot las actualiza aparte: `region_set_use_async_iterations`), dos de cuatro semillas seguían saliendo distintas (la 4242 terminaba con 37 raciones o con 100) y, peor, la partida salía más mala que con el reloj: en la 77 la cabaña del leñador quedó al 0 % todo el año y tres murieron de frío. Era la mezcla (el mapa en el cuadro, las regiones en hilos), no el juego: con las regiones también en el cuadro, las cuatro vuelven a "todo bien".
  - **La regla que deja:** antes de creerle a un cambio del paso fijo, correr las cuatro semillas DOS veces y comparar los registros. Una sola semilla repetida no alcanza (la 314 ya salía igual tres veces con el error adentro).
- **Medido, con el código final:**
  - el año de base, cuatro semillas en paralelo: 120 s (antes, 6 a 7 minutos). Las cuatro "todo bien" con 8 vivos; raciones el día 28: 93, 34, 64 y 73 (semillas 1234, 77, 314 y 4242);
  - **repetible:** las cuatro semillas, corridas dos veces, dan el mismo registro línea por línea (sin las columnas que miden el reloj: cuadros por segundo y milisegundos por camino). Con el reloj, la 314 daba entre 0 y 109 raciones con el mismo código y hacían falta dos o tres corridas para creerle a una diferencia;
  - **contra el reloj** (el mismo código, una corrida de las cuatro semillas con `RELOJ=1`, 382 s): también "todo bien" con 8 vivos, las mismas obras terminadas en cada semilla (la granja, la recolectora, el leñador, la leñera, el pescador donde lo hay y las dos chozas) y lo cosechado casi igual (en la 1234: nabos 171 y 171, habas 127 y 127, madera 75 y 78, leña 63 y 60). Las raciones del día 28 caen en el mismo rango (paso fijo 93, 34, 64 y 73; reloj 106, 61, 69 y 42); lo que más cambia entre una corrida y otra es la suerte del cazador. Igualdad día por día no se puede pedir: el reloj no da dos corridas iguales;
  - la aldea de tres años (84 días), cuatro partidas en paralelo (tres de muestra con 30 personas y una orgánica): 398 s, 6 min 38 s. Con reloj eran de 30 a 50 minutos la tanda. **También repetible:** las cuatro, corridas dos veces, dan el mismo registro línea por línea (de 750 a 1.241 líneas cada una).
- **El corte temprano:** la partida termina cuando no queda nadie (antes seguía 40 días con la aldea muerta).
- **Las pruebas en paralelo** (`tools/pruebas.sh`): los 72 archivos repartidos en 6 procesos, cada uno con su carpeta de partidas. Las 773 en 22 s (en una sola pasada, unos 10 minutos: se acumula algo entre pruebas, a revisar). `tools/pruebas.sh lobos caza` corre solo esas (3 s).
- **Los scripts, en el repo:** `tools/sondas/anio.sh` (el año, con paso fijo; `RELOJ=1` como antes), `tools/sondas/aldea.sh` (la aldea, años), `tools/sondas/lote.sh` (el cierre: pruebas, sondas, regresión y rendimiento) y `tools/pruebas.sh`.
- **Lo que sigue** (propuesto, sin hacer): arrancar las emulaciones desde una partida guardada (el fin del primer año por semilla); y separar las sondas de lógica (sin ventana, con paso fijo y esperas en tiempo de juego: segundos) de las de fotos (con ventana, solo cuando cambia lo que se ve). Hoy las 70 sondas esperan en tiempo real: 18 minutos de a cuatro.

## 5.27 El jabalí y el cementerio, arreglados (6 de diciembre, noche)

Pedido del usuario: "arreglá el camino del jabalí y el cementerio" (lo que quedó a revisar en 5.25).

**El jabalí: lo que de verdad mataba.** Lo que se había anotado en 5.25 (los caminos de la casa al trabajo pasan por un revolcadero) estaba mal medido: se tomó un radio de 27 m y el jabalí sale al cruce hasta 20 (su revolcadero de 14 m + `suelta` 6). Con el radio bueno, ningún camino de una casa a un edificio o a una pila pasa por un revolcadero, en ninguna de las dos semillas, y a 45 m de los revolcaderos no hay ni un edificio, ni una pila, ni un campo. El jugador emulado ahora anota, en cada aviso del jabalí o de los lobos, qué había decidido hacer esa persona y a cuántos metros estaba (`_beast_context`; solo lee: la partida sale igual). Con eso, en las 26 muertes de la 77 y la 314:
- **todas fueron de alguien tendido que se desangró:** el jabalí lo volteaba y nadie llegaba a levantarlo;
- **el primero de cada cadena** iba a tomar agua, a comer, a su choza, a cosechar o a trabajar, desde otro lugar (un árbol marcado, la obra), y pasaba a 5–19 m del centro del revolcadero: el camino que da la malla iba por el medio;
- **los demás iban a levantarlo** (en la 77, días 50 a 52: nueve, uno detrás del otro). El rescate solo esperaba si el jabalí ya estaba gruñendo o cargando, no si hozaba al lado del caído; y el que iba a levantar a alguien no hacía caso del gruñido (lo había decidido un revisor: "si se da vuelta, el caído se desangra").

Los arreglos:
- **El camino rodea las zonas** (`SafeRoute`, en `src/nav/`; las zonas, `Wildlife.engage_zones`: el revolcadero + `suelta` y el territorio de los lobos + 6 m, solo con animales). Si el camino entra a una zona y ni el que sale ni adonde va están adentro, se prueba rodearla por los dos lados (tres puntos sobre un círculo 6 m más grande: antes, al costado y después) y queda el más corto que no entre en ninguna zona nueva; con varias, cada rodeo se mete en el tramo donde la cruzaba. Si ninguno sirve, o es de más de 2,5 veces el derecho y 40 m, queda el de siempre. Un camino de la aldea que pasa por una zona no se usa (se va por el campo, rodeándola). El registro cuenta los rodeos. Solo los caminos de las personas: los animales, los bueyes y el bote van derecho.
- **El rescate espera que el jabalí se aparte del caído** (`WildlifeRun.boar_guarding`): no se va mientras un jabalí que puede gruñir o cargar (no el que huye ni el herido que se repone echado) ande a menos de 20 m del caído y el caído esté adentro de lo que defiende.
- **El que va a levantar a un caído se aparta si el jabalí le gruñe**; el que ya lo lleva al hombro sigue a su paso (soltarlo ahí sería peor). El rescate vuelve a salir cuando el jabalí se aparta.
- **El aviso de por qué nadie va** (pedido del usuario, 6-dic): una vez por caída, "Nadie se acerca a levantar a Olalla: hay un jabalí al lado. Esperan a que se aparte (le quedan unas 19 horas).", con lo que puede hacer el jugador: si hay cabaña del cazador sin «Cazar jabalíes», que lo marque; con los lobos, la campana. Si al que iba le gruñen: "Leo iba a levantar a Ana y un jabalí le gruñó: esperan un rato…". Vuelve a poder avisar cuando alguien va. La sonda del jabalí lo ve salir (foto `jabali_08_nadie_va.png`).

**Lo que encontró el revisor (todo arreglado, con su prueba; las tres primeras, con mutación):**
- **`_send_rescuer` se salteaba la espera.** Es el que despierta al más cercano para que vaya a levantar a un caído: no miraba al jabalí y además cortaba al que se estaba alejando, así que la cadena seguía abierta por ahí. Ahora usa la misma compuerta que el que decide y no corta ni al que se aleja ni al que lleva un muerto.
- **Ir y alejarse sin fin.** La compuerta mide el jabalí contra el caído (20 m), pero el gruñido sale por la distancia al que va (12 m): con el jabalí en el medio, el que iba se alejaba y volvía a elegir el rescate (seis gruñidos en 150 s). Ahora, si al que iba le gruñen, ese caído espera hora y media de juego (`PeopleSim.RESCUE_WAIT_H`; el jabalí hoza de 18 a 50 s en un lugar y una hora de juego son 15 s).
- **El que llevaba al herido a una cama del otro lado cruzaba el revolcadero** y caían los dos. Ahora el que está adentro sale por el borde más cerca y el que va adentro (a levantar a un caído, el cazador por su presa) rodea hasta el borde del lado de adonde va y entra por ahí (`SafeRoute.rim`); los dos, solo desde más allá de la mitad del radio (cerca del centro ningún lado es mejor, y daba la vuelta hasta un borde cualquiera: lo vio la sonda del jabalí), y solo en los revolcaderos: en la guarida de los lobos el que va a levantar a un caído o a defender no da la vuelta (solo se midió con el jabalí). El que huye o se aparta de un animal va derecho para donde lo mandaron, lejos del animal: saliendo por el borde más cerca podía ir para el lado del lobo, y la manada ya no alcanzaba a Dora en la sonda de los lobos. Con zonas que se pisan (una guarida a 45 m de un revolcadero), ese borde se busca afuera de la otra zona, y si igual el camino terminara en una zona que el derecho no tocaba, se usa el rodeo de siempre: con la prueba al azar del revisor (3.000 caminos entre cinco zonas que se pisan), ninguno cruza una zona sin avisar ni entra a una nueva.
- **El rodeo se aplicaba también a los animales, los bueyes y el bote**, que comparten la consulta de la malla (un lobo rodeaba su propia guarida): ahora solo a las personas (`PeopleSim._person_query`).
- **El costo:** se miraba el camino metro a metro, y eso corre para cada camino de cada persona. Ahora son cuentas de segmento contra círculo: un camino de 300 m que no cruza nada pasó de 0,37 ms a 0,009 ms; uno que rodea un revolcadero, de 1,5 ms a 0,055 ms.
- **El aviso del cementerio lleno** contaba como esperando al cuerpo que ya llevaba alguien al último lugar (y el jugador emulado trazaba otro antes de tiempo), y volvía a salir al cargar la partida.
- Detalles: los comentarios del puntaje (a la casa a medio llenar, de 0,52 a 0,58, sí le gana), un mensaje de prueba, y "sin rodeo" cuando quedan más zonas que las que se rodean.

**El cementerio: nadie enterraba.** Con la aldea de muestra guardada (1234, día 79) y la lista de lo que decide cada uno hora por hora: el cementerio terminado, alcanzable, con 12 lugares y 0 tumbas; entre 19 y 23 cuerpos esperando, todos con lugar; y un solo peón con "enterrar" en su lista, al que le ganaba acarrear para una obra con prioridad (0,59 contra 0,52). Enterrar era lo último del peón (decisión del 4-dic, como Farthest Frontier: 5.19, 7c), y en una aldea de 30 siempre hay algo que acarrear, construir o cosechar.
- **El que espera pasa adelante** (`Burials.score_for`): recién muerto sigue al final de la fila (0,52); sube 0,01 por hora de juego que lleva en el suelo el cuerpo que más espera, hasta 0,605. Pasa a cosechar (0,55) pasadas las 3 horas, a acarrear (0,56) pasadas las 4, a construir (0,57) pasadas las 5 y a una obra con prioridad (0,60) pasadas las 8. Nunca a lo de la casa (agua, despensa: 0,62) ni a las necesidades. Se cambia en `Burials.RISE_PER_H` y `Burials.URGENT_SCORE`.
- **El cuerpo junto al jabalí ya no traba a los demás:** antes se elegía el más cerca y, si estaba en una zona peligrosa, nadie enterraba a ninguno.
- **El aviso "El cementerio está lleno: trazá otro."** estaba decidido (5.19, 7b) y no se había hecho: sale una vez cuando hay cuerpos de la aldea esperando y ningún cementerio terminado tiene lugar.
- **El jugador emulado traza otro cementerio** cuando le sale ese aviso (también en invierno), y el registro anota los cuerpos sin enterrar de cada día.

**Medido** con el código final (la aldea de 84 días, `aldea.sh 84 muestra:77 muestra:314 muestra:1234 aldea:1234`; antes es la corrida de referencia de 5.25). Se corrió antes del último ajuste (el cazador va derecho a su presa), que solo cambia las cacerías de un animal que está adentro de una zona; el jugador emulado no manda a cazar jabalíes.

| Aldea | Muertes por jabalí | Caídos | Tumbas | Lo más que hubo sin enterrar | Muertes en total | Vivos al final | Caminos que rodearon una zona |
|---|---|---|---|---|---|---|---|
| 77 | 9 → 0 | 10 → 0 | 0 → 14 (2 cementerios) | 25 | 37 → 34 | 2 → 11 | 2 |
| 314 | 17 → 0 | 47 → 0 | 0 → 23 (2) | 11 | 47 → 31 | 2 → 8 | 26 |
| 1234 | 0 → 0 | 0 → 0 | 0 → 22 (2) | 22 | 44 → 44 | 3 → 3 | 0 |

- **Nadie más cayó:** sin el primero que pasaba por el medio del revolcadero no hubo a quién ir a levantar, y no arrancó ninguna cadena. Las reglas del rescate (la espera, apartarse, salir por su lado) no llegaron a usarse en estas tres partidas: las cubren las pruebas, la sonda y los escenarios del revisor.
- **El frío sube** (77: 24 → 30; 314: 15 → 22): son los que ya no mata el jabalí, que mueren en el invierno como los demás (la leña, 5.25). En la 1234, que no tenía muertes por jabalí, enterrar no le costó nada a la aldea: 44 muertes antes y después, 32 de frío contra 30, un edificio más. Los edificios y lo más que llegó a haber de gente quedan igual en las tres (31, 30 y 28 personas).
- **Lo que queda sin enterrar** es de dos cosas: el cementerio que traza el jugador emulado es chico (12 lugares) y el segundo tarda en levantarse con la aldea diezmada (en la 77, de 7 a 9 adultos y sin piedra: 14 cuerpos esperaron 12 días); y la última helada (días 77 a 84) mata a casi todos y no queda quién entierre. Cuando hay cementerio con lugar, la pila baja a cero en pocos días.
- **El año de base no cambia:** las cuatro semillas, "todo bien", con las mismas raciones que antes (93, 34, 64 y 73).
- **Pruebas:** 789 (16 nuevas: `test_rodeo`, y en `test_entierro` y `test_jabali`), con mutación: sin el puntaje que sube, sin el `risky`, sin `boar_guarding`, con el rescatador que no se aparta, sin la compuerta de `_send_rescuer`, sin la espera o sin el enganche del rodeo en los pedidos, fallan. La prueba al azar del revisor (3.000 caminos entre cinco zonas que se pisan): ninguno cruza una zona sin avisar ni entra en una nueva. La sonda del jabalí suma una fase: alguien va de un lado al otro del revolcadero con la malla de verdad y pasa a 23,9 m del centro (la zona es de 20) sin que le gruñan. Las sondas del área (entierro, muerte, cementerio, luto, jabalí, lobos, caza, ánimo) sin fallas.

## 5.28 Cinco temas en paralelo, un agente por cada uno (6 de diciembre, noche)

Pedido del usuario: "arrancá con los cinco, un agente para cada uno, y solo tenés 20 minutos". Cada agente trabajó en su propia copia del juego (`SALMAR_TMP` y `SALMAR_AGENTE`, que ahora respetan `aldea.sh`, `anio.sh` y `pruebas.sh` para correr en paralelo sin pisarse). Sin commits.

- **La leña (aplicado).** El frío era culpa del jugador emulado, no del equilibrio de la leña: ponía una sola leñera, con un hachero fuera del otoño, y en la 77 esa leñera agotó su zona el día 22 (sin árboles a menos de 60 m; lo partido quedó en 99 del día 28 al 56) y no puso otra. Ahora (`_village_firewood`, `_firewood_short`, y en `_staff_village` dos hacheros por leñera desde el verano y la leña antes que la granja si no alcanza para el invierno) pone una leñera cada 3 casas, junto al bosque. Hasta el día 56: muertes de frío 14 → 2 (314) y 23 → 4 (77); vivos el día 56, 12 → 32 y 6 → 23; leña partida 168 → 324 y 99 → 210. Queda: la zona agotada de la primera leñera de la 77 (un jugador mejor la mudaría). El primer año de la partida orgánica no cambia (`_play_village` empieza el día 29).
- **Los talleres que no producen (diagnóstico, sin cambios).** El horno de tejas de la 314 tiene leña (3; pide 2): la arcilla está en el barrero, a 123 m; el tejero va a buscarla y la suelta para ir a tomar o a comer, y en 9 días coció una vez. La panadería, sin leña en las pilas. La zapatería y la curtiduría, probablemente lo mismo (la piel a 60 m), sin medir. Es de diseño: que el taller se ponga junto a su insumo, que el juego le acarree el insumo, o que no se pierda lo empezado. Además, el contador "con lo que pide a mano" del jugador emulado no mira la leña ni la distancia (cuenta de más).
- **La sed y el hambre con frío (un arreglo chico, ver abajo).** De 23 muertes de sed o hambre en tres semillas, 2 eran de gente llevando leña a una casa fría con la sed en cero: la regla "primero la leña" valía lo que la emergencia del helado (1,45) aunque la casa sin leña no calienta, y le ganaba a tomar (1,38). `Decider.wood_first_score`: vale lo que abrigarse ahí + 0,05 (aplicado; la prueba de Brisa, `test_invierno_enfermo`, ahora la ve tomar el agua de su casa primero y traer la leña después). Medido: el año de base, igual; la aldea de muestra hasta el día 56, idéntica a la de antes en las dos semillas (1234 y 314): no empeora nada, y las dos muertes que corrige caían más tarde. Lo grande queda sin tocar: con leña en la casa, el helado le gana a la sed y al hambre en cero (`test_helado_primero_se_calienta`; la nota del 5-dic: mandar al helado a tomar afuera ya mató gente de frío), y el corte por frío interrumpe el viaje a tomar.
- **El equilibrio de la comida (medido, sin cambios). Decidido por el usuario (6-dic): no se tocan los rindes ni lo que se come; hay más fuentes de comida y van a venir más.** Con la partida orgánica, 56 días: (A) los cultivos rinden el doble (`PeopleBalance.CROPS[...].rinde`: trigo 4 → 8, nabo 6 → 12, habas 4,5 → 9): 16 y 9 vivos el día 56 (semillas 1234 y 77), 271 y 32 raciones, ninguna muerte de hambre; (B) se come un 25 % menos (`SATIETY_PER_HOUR` 3,5 → 2,625): 16 y 9 vivos, 111 y 10 raciones. Sin cambios: 9 vivos y 0 raciones (1234), todos muertos el día 52 (77). La A es la única que equilibra el primer año (581 raciones contra 496 comidas); la B solo atrasa el hambre. En el año 2 de A·77 igual entraron 389 contra 599: 56 días cortan justo antes de la crisis.
- **Las sondas a tiempo de juego (piloto, aplicado).** `tools/sondas/reloj_sonda.gd`: `Reloj.ms()` da los milisegundos reales de siempre, y con `paso=fijo` cuenta cuadros (× 1000/fps): el mismo tiempo de juego sin esperarlo. Convertidas: talleres (90 → 36 s), enfermedad (58 → 32 s) y luto (75 → 31 s), con los mismos OK; `tools/sondas/sondas_fijo.sh` las corre así (`RELOJ=1`, con reloj). El techo ahora es la sincronización vertical (2× a 60 Hz); las otras 63 se convierten igual, comparando los OK por nombre.

## 5.29 La segunda tanda: construir girando libre, el imán al camino y lo medido (6 de diciembre, noche)

Pedido del usuario: la tanda propuesta (medir la aldea, talleres, lobos, frío contra sed, sondas) y además "poder rotar mis construcciones" (solo giraban de a 90°), que al acercarlas a un camino "se imanten" y que un camino que termina en una construcción se imante a cualquiera de sus cuatro lados, "como Manor Lords". Ocho agentes en paralelo, cada uno en su copia; sin commits.

- **Manor Lords (investigado en los foros de Steam, 2024):** se gira manteniendo el clic izquierdo y moviendo el mouse a los costados (libre, sin pasos); el imán al camino es una casilla marcada por defecto ("Snap to Roads") y los jugadores se quejan de que no se apaga del todo y de que cerca del camino el giro se vuelve torpe; el camino se une a los puntos de conexión del edificio, que pueden ser varios (el palenque tiene 4); piden una guía de 90°/45°.
- **Girar libre e imán al camino (aplicado; `src/ui/build_tool.gd`, `test_giro_iman`, `sonda_giro_iman`):** la rueda gira de a 5° (sin zoom mientras se construye), R lleva al siguiente ángulo recto, y clic apretado + arrastrar en horizontal gira libre y pone al soltar, como Manor Lords. A menos de 5 m de un camino la puerta mira al camino y queda a 1,5 m de su borde; se despega al alejarse; con Ctrl (o Cmd) no se imanta. Queda: los 5 m cuentan desde el centro (una obra grande pisa el camino antes de imantarse).
- **El pulido del construir (aplicado; `BuildTool.road_snap`, `BuildTool.hook_angle`, `BuildTool.angle_text`, `test_giro_iman`, `sonda_giro_iman`):** el imán mide desde el BORDE de la obra (`Sites.radius_of`), no desde su centro: una obra de radio 5,5 ahora se imanta antes de pisar el camino (medido desde el centro, se ponía roja primero). Mientras se gira, el aviso dice el giro ("Giro 37°") y, a menos de 3° de un múltiplo de 45°, el giro se engancha en él (el arrastre y la rueda; con Alt o Ctrl, no), la guía que piden los jugadores de Manor Lords. Probado en el juego: imantada, arrastrar la despega y la gira (a 2° de 90° se engancha); el clic derecho a mitad del arrastre vuelve al giro y al imán de antes (antes dejaba el giro arrastrado como el del jugador: con Ctrl volvía ese y no el que había elegido) y soltar el izquierdo después no pone ni selecciona nada; R lleva de 37° a 90° y de 90° a 180°. Pruebas: 807, todas bien.
- **El camino que termina en cualquier lado (aplicado; `Sites.sides_of`, `Sites.side_near`, `road_tool.gd`, `Roads.snap`, `test_caminos_lados`, `sonda_caminos_lado`):** se pega al medio del lado más cerca del mouse (adelante, atrás o un costado), a 0,7 m del borde como la puerta. La gente sigue entrando por la puerta (no se vio en el juego caminar del camino a la puerta).
- **La aldea con la leña arreglada (medido, 84 días):** muertes 34 → 25, 31 → 26 y 44 → 28 (semillas 77, 314 y 1234); vivos al final 11 → 18, 8 → 18 y 3 → 13; de frío, 84 → 41 entre las tres. Ahora, en la 314 y la 1234, el hambre y la sed (con comida y agua a mano, afuera, yendo a buscarlas) matan más que el frío: 33 contra 21. En la 77 el tercer invierno se queda sin leña desde el día 80 aunque tiene tres leñeras (la producción). El segundo cementerio se traza pero no llega a terminarse (menos manos libres con más hacheros).
- **Talleres junto a su insumo (aplicado en el jugador emulado):** el horno de tejas junto al barrero, la curtiduría y la zapatería junto al cazador (`_place_near_input`); tejas 0 → 20 (314) y 16 (1234), zapatos con menos días; el contador "a mano" mira la leña y la distancia (`_could_work`). La panadería junto al molino hizo caer el pan de 21 a 0: queda en la calle, como antes.
- **Los lobos, medidos (`sonda_lobos_aldea`):** 22 volteados, 8 rematados (36 %, dentro de lo esperado para el 50 % con la manada entera); al que peleaba con el hacha no lo remataron; el aviso salió las 14 veces. **Decidido por el usuario (6-dic): queda así.** Los 14 que cayeron junto a la guarida (6–19 m de la boca) murieron sin que nadie fuera: el rescate espera a que los lobos se vayan y no se van nunca de su guarida; caer ahí es morir, y el aviso lo dice. Arreglado: de noche, al borde del territorio, ya no se despierta a nadie que después no va (y lo dice).
- **El frío contra la sed (medido, sin cambios):** con la leña arreglada quedan pocas (hasta el día 56, en la 1234: 2 de frío, 3 de sed, 5 de hambre). Ninguna de dos opciones (tomar o comer le gana al helado con la sed baja; comer y tomar de la casa antes de calentarse) las baja; la primera pasa muertes de sed a frío. Lo de fondo: que las casas lleguen al invierno con agua y comida guardadas.
- **Las sondas a tiempo de juego (aplicado):** 55 convertidas (todas las de lógica salvo jabalí, que tiene chequeos nuevos, y las de fotos o de medir cuadros), con los mismos OK; con paso fijo se apaga la sincronización vertical. Con la máquina libre, por ejemplo, lobos 112 → 20 s, entierro 66 → 17 s, frío 66 → 18 s; con la máquina saturada, alguna va más lenta que con reloj. `tools/sondas/sondas_fijo.sh` las corre de a cuatro.
- **El disco:** las copias de los agentes (600 MB cada una) llenaron el disco al 99 %; se borraron al terminar. Para la próxima tanda, clonar con `cp -c` (APFS: casi no ocupan).
- **Pruebas:** 804, todas bien, con lo de las dos tandas junto.

## 5.30 La tercera tanda: guardar para el invierno, replantar, el pan y el cementerio (6 de diciembre, noche)

Pedido del usuario: guardar agua y comida en las casas para el invierno ("investigá a fondo cómo lo hacen Manor Lords o Farthest Frontier y cuál conviene"), resembrar en la zona del leñador "como Farthest Frontier", un cementerio más grande ("investigá cómo lo hace Farthest Frontier"), la panadería, pulir el construir y las sondas. **La comida, decidido: no se tocan los rindes ni lo que se come** (hay más fuentes y va a haber más). Nueve agentes (tres investigan, seis implementan); copias con `cp -c` (clones de APFS: no llenan el disco). Sin commits.

**Lo investigado:**
- **Agua y comida en las casas:** en Manor Lords el mercado reparte comida y leña y en invierno se consume sin viajar (no hay sed; el pozo es un requisito); en Farthest Frontier la casa guarda la leña y la comida (un jugador dice hasta 10 por aldeano), el agua de pozo es limpia, el jugador fija reservas, y la queja principal es la nuestra: se mueren de frío adentro con el depósito lleno. Conviene el otoño de Farthest Frontier (llenar la casa con una meta) con el invierno de Manor Lords (consumir sin viajar).
- **Replantar:** en Farthest Frontier el campamento de leñadores mejorado también planta (prioridades talar/plantar, "solo maduros"), los árboles crecen de a poco; en Banished el Forester tarda 2 años; en Manor Lords el Forester's Hut solo planta en un área. Se critica que talen los retoños.
- **El cementerio:** en Farthest Frontier se traza del tamaño que uno quiere (unas 4 tumbas por casilla; 80–100 en 5×5), no se puede agrandar (es lo más pedido) y después llegó la cripta. Recomendado: el primero grande y el segundo al 75 %.

**Lo hecho (aplicado):**
- **Las casas guardan para el invierno:** de 17 muertes de sed o hambre hasta el día 56, 16 fueron con la casa vacía (despensa 0 y agua 0). Desde el otoño la casa sale a llenarse apenas le entra una carga entera y guarda de más (despensa ×1,5, tinas ×2: `PeopleBalance.STOCK_UP_SEASON`, `WINTER_FOOD_MULT`, `WINTER_WATER_MULT`; `Sites.stocks_up`, `food_room_of`, `water_room_of`); el mercader también llena desde el otoño. Hasta el día 56: sed y hambre 17 → 7; el frío sube 5 → 13 (sin medir por qué); muertes 22 → 20 y vivos 49 → 54 en las dos semillas. Falta lo del invierno de Manor Lords: salir solo con menos de 2 raciones o la tina vacía, sin que el frío corte ese viaje; y un fuego común.
- **Replantar:** la casilla "Replantar" en la cabaña del leñador y la leñera; los leñadores plantan retoños donde talaron, en su zona (nunca en caminos, campos ni obras), se ven crecer y a los 14 días (medio año) son árboles otra vez (vuelve su obstáculo a la malla); no se tala un retoño; se guarda. El jugador emulado la prende. Falta: hoy plantan solo cuando no hay qué talar (sin prioridad talar/plantar como Farthest Frontier).
- **El pan:** la causa no era el lugar sino la leña del horno: el viaje a buscarla era el único mandado sin "vuelve antes de acostarse"; salía a las 17, la noche lo cortaba y la leña volvía a la pila: el horno en 0. Ahora, si no alcanza, espera y lo dice. Sobre la misma partida: 0 → 3 panes en 3 días. Vale también para el horno de tejas.
- **El cementerio del jugador emulado:** traza el primero del tamaño máximo (11×5 = 55 tumbas, 15,2 × 14,8 m) y el siguiente al 75 %. En la 314: 15 enterrados, lo más sin enterrar 14 → 8; en la 77 el de 55 pide 30 piedras y no llegó a terminarse hasta el día 83 (0 enterrados). Falta: un primero mediano (24–36 tumbas) cuando hay poca piedra; y que el juego avise antes de llenarse.
- **Construir, pulido:** el imán se mide desde el borde de la obra; el giro se engancha a los múltiplos de 45° (con Alt, Ctrl o Cmd no) y el aviso dice "Giro 37°"; arreglado: cancelar con el clic derecho a mitad de un arrastre dejaba el giro arrastrado.
- **Las sondas:** 59 a tiempo de juego (también la del jabalí: 241 → 63 s); el lote corre así las convertidas (18 → 11 min de sondas con la máquina cargada; `RELOJ=1` como antes).
- **Pruebas:** 824, todas bien, con todo junto.

**Medido con todo junto** (84 días; contra la corrida que solo tenía la leña arreglada, 5.29): muertes en tres años 25 → 5 (77), 26 → 20 (314) y 28 → 30 (1234); vivos al final 18 → 38, 18 → 20 y 13 → 11; tumbas 5 de 5, 16 y 13. La 1234 empeora un poco: más muertes de frío (12 → 16), como en la medición de guardar para el invierno (que más salidas en otoño suben el frío): a revisar.
### 5.31 La revisión de lo hecho rápido (6 de diciembre, noche)

Pedido del usuario: "revisá todo lo que hicimos desde que te dije que lo hiciéramos rápido y si está bien hecho". Tres revisores independientes (construir y caminos; la simulación; las sondas y los guiones), cada hallazgo verificado antes de tocarlo. Cada defecto lleva una prueba que pasa con el código de ahora y falla con la copia de antes de los arreglos (corridas una por una; las que usan algo nuevo, como las horas de reloj del caído, no compilan con el de antes).

**Arreglado:**
- **El invierno (lo más serio).** Tres cosas nuevas de 5.30 le ganaban a traer leña con frío:
  - Replantar valía como trabajar (0,6): con la casa en dos atados y −3° plantaba en vez de ir por leña (0,59). Ahora `Decider.PLANT_SCORE` 0,43, apenas más que esperar en el puesto.
  - Desde el otoño la casa salía a llenar apenas le entraba una carga, también en invierno: lo guardado no se gastaba nunca, salía helada tan seguido como antes, y con el umbral de llenar las ganas subían (4 raciones: 0,46 → 0,56; agua con 2: 0,42 → 0,57, más que la leña 3/8 con −3°, 0,557). Ahora llena hasta el tope solo en el otoño (`Sites.fills_up`); en invierno gasta lo guardado y sale con lo de siempre, con las ganas de siempre, y la leña con frío va antes.
  - Probé también bajar las ganas de llenar de más en el otoño, y apagaba lo que pidió el usuario: el día 21 el agua de las casas quedaba en 3,4 / 4,1 / 3,7 de 6 contra 7,3 / 6,0 / 4,0, y la despensa en 10,1 / 9,9 / 4,3 contra 11,9 / 11,0 / 6,0. Se dejaron como estaban: en el otoño, llenar de más puede ganarle a la leña con frío.
  - El mercader medía la falta contra el tope de invierno y llevaba agua antes que leña a la casa helada (0,83 contra 0,75). Ahora la mide contra el tope de siempre.
  - Helado, el viaje a buscar comida o agua para su casa no se cortaba (contaba como "abrigarse", una regla pensada para la leña). Ahora se corta a la ida; de vuelta, cargado, sigue a su casa.
- **Replantar:**
  - Plantaba a 4 m de una choza (la puerta a 3,1) y entre las tumbas del cementerio de 11×5: medía con el radio de la planta y no con la huella. Ahora usa la de `FellingView`, más un metro.
  - Buscar dónde plantar costaba 10 ms por decisión con 299 talados: lo caro se miraba en todos. Ahora va del más cerca al más lejos y lo mira hasta el primero que sirve: 0,8 ms, el mismo lugar (medido con el guion del revisor).
  - Un lugar del otro lado del agua ahora queda de lado un rato, como el resto del trabajo.
- **El aviso de por qué nadie levanta al caído:**
  - De noche decía "esperan a que se vayan", y esperan la mañana.
  - Las horas eran de día: a las 2:48 decía "menos de una hora" y el caído vivió tres horas y media más. Ahora son de reloj (`PeopleSim.bleed_hours_left`).
  - Se repetía cada vez que se mandaba a alguien que después no iba, y en una partida de verdad salió cinco veces en cinco horas. Ahora sale una vez por motivo y se recuerda cada dos horas con las horas al día.
  - Sin nadie que pueda ir a 140 m no decía nada. Ahora lo dice.
- **El imán, en la punta del camino:** más allá de la punta, la obra iba al costado y saltaba 11,8 m de un lado al otro con el mouse sobre el eje. Ahora va adelante, mirando la punta.
- **Las sondas y los guiones:**
  - El chequeo "murió de frío en su choza con leña" estaba roto desde 5.30: la traza sumó despensa y agua.
  - En la de muestra, la leñera salía dos veces, el día 2 y el 4.
  - Una leñera nueva podía caer encima de la zona de otra. Ahora la pone a 1,5 zonas.
  - El resumen del lote daba por buena una sonda cortada por el tope o caída sin líneas de falla. `lobos_aldea` salía con 1 en cada lote y nadie lo veía; ahora, sin partida guardada, sale con 0 y lo dice, como `aldea_fotos`.
  - Las comillas de `rm -rf`, una clave que no existía, "del la guarida", una entrada muerta y los encabezados que decían /tmp.

**Medido** (la aldea de muestra, 84 días, paso fijo; antes de la revisión → con el código final):

| Aldea | Muertes | Frío | Sed | Hambre | Vivos al final | Fallas vigiladas |
|---|---|---|---|---|---|---|
| 77 | 5 → 12 | 2 → 10 | 1 → 0 | 2 → 1 | 38 → 27 | 3 → 2 |
| 314 | 20 → 18 | 7 → 6 | 3 → 9 | 10 → 3 | 20 → 25 | 15 → 12 |
| 1234 | 30 → 23 | 16 → 10 | 7 → 5 | 7 → 8 | 11 → 14 | 14 → 13 |
| Total | 55 → 53 | 25 → 26 | 11 → 14 | 19 → 12 | 69 → 66 | 32 → 27 |

- No empeoró ni mejoró en total: con paso fijo cada cambio reparte de nuevo la partida, y entre dos corridas que solo diferían en el jugador emulado las muertes ya se movían en 3.
- El otoño guarda y el invierno gasta (línea `CASAS` nueva del jugador emulado). Al final del primer otoño: despensa 11,9 / 11,0 / 6,0 de 12 y agua 7,3 / 6,0 / 4,0 de 6; a los tres días de invierno, 5,1 / 5,2 / 5,2 y 2,7 / 2,3 / 2,5.
- Replantar planta: 47, 50 y 42 retoños el primer año.
- Verificado en las partidas guardadas: la primera leñera es la del día 4 (ya no la del día 2 con 0 casas), y las demás quedan a 38 m o más entre sí.
- **Lo que más mata ahora es el reparto, y ya estaba:** casas sin leña, comida ni agua mientras las pilas tienen de sobra. En la 77, 8 de los 10 muertos de frío son de los tres últimos días, en tres casas con la leña en 0 y entre 69 y 91 atados en las pilas. En la 1234 de antes de la revisión eran 12 de 16, con 82 a 88 atados en las pilas. Es lo mismo que las fallas vigiladas de siempre: hambre con raciones en las pilas y sed con el pozo a mano. Falta averiguar por qué esas casas no van a buscar.

**Abierto al cerrar la revisión:**
- El reparto: casas sin leña, comida ni agua con las pilas llenas (5.32).
- Los lados del camino sobre la pila del taller, el de la curandera sobre la huerta, y los lados corridos de la cantera, la curtiduría y el telar (`sides_of` no usaba el centro del sólido).

**Después, decidido por el usuario** ("dejemos los 9 puntos según tu recomendación"):
- **Quedan como están:** plantar en invierno; en el otoño, llenar de más puede ganarle a la leña con frío (es lo que hace que se llene); la leña antes que dormir de 19:30 a 20; el jugador emulado, la leña antes que la granja principal cuando falta.
- **Cambiados:**
  - Con la obra pegada al camino, ni la rueda ni la R la giran: la rueda hace zoom y el aviso dice "Pegada al camino · Ctrl la suelta".
  - El imán suelta la obra si su lugar no sirve y el del mouse sí (`BuildTool.snap_wins`). Si no sirve ninguno, manda el imán, como antes.
  - Frente a la puerta imantada gana el camino, si el clic está sobre él o más cerca de su borde que de la puerta (`Roads._road_beats_door`).
  - La rueda gira el cementerio de a 15°, como la R.
  - El jugador emulado traza el cementerio más grande que entre a menos de 60 m del campamento; recién si ninguno entra, busca más lejos.
- **Los lados del camino, arreglados:**
  - Un lado sobre una pila o sobre la huerta de la curandera ya no se ofrece (`Sites.side_open`); la puerta, siempre. Sobre una pila quiere decir a menos de `PILE_CLEAR` o debajo del camino que llega (a menos de 1,5 m, `side_pile_clear`).
  - Se cierran costados de 14 obras y el de la panadería. Los del depósito quedan: sus pilas están a 2,1 m y el camino no las pisa.
  - `sides_of` sigue devolviendo los cuatro, así el `lado` de los caminos guardados no cambia.
  - Los lados salen del medio de la planta (`solid_center`), a 0,7 m del borde.
  - **Queda abierto:** donde el círculo que `Roads.check` ve como la obra es más grande que la planta (el cementerio, la cantera), los lados quedan justo afuera de ese círculo, a 1,4–2,5 m del muro. Para llegar a 0,7 m, `Roads.check` tendría que ver la planta y no un círculo.

### 5.32 El reparto: por qué las casas se quedan sin nada con las pilas llenas (6 de diciembre, noche)

Pedido del usuario: seguir con lo que más mataba después de la revisión. Herramientas nuevas del jugador emulado (solo leen):
- la traza `pobres=1`: en invierno, cada hora, cada casa sin leña, comida o agua, con quién vive ahí, qué hace, sus porqués y a cuántos metros están la leña y la comida;
- la línea `CASAS` de cada día: lo que guardan las casas y los retoños plantados.

**Lo que pasa** (las tres aldeas, en las casas sin leña, de día):
- **La leña queda lejos.** La pila más cerca estaba a 84–145 m (mediana). A paso de adulto (1,5 m/s, y una hora de día dura 20 s) se hacen 30 m por hora de juego: ir y volver por dos atados son entre 6 y 10 horas.
- **La mitad de la gente de esas casas está enferma** (resfrío: entre el 43 y el 53 % de las horas). Por diseño, el enfermo no va por leña hasta que la casa está en 0. En la casa 13 de la 77 eran tres de cuatro.
- **El sano que queda hace todo, y comer lo mandaba lejos.** Elegía la comida que menos había comido entre todas las pilas, sin mirar la distancia: seis horas yendo a buscar pescado fresco con nabos a 36 m.
- **`too_late` empeora la leña lejana.** Con la pila lejos, mientras la casa tiene algo de leña nadie sale, porque el viaje no termina antes de acostarse. Recién con la casa en 0 va alguien, y son diez horas con helada.

**Arreglado:**
- **Comer (el juego):** con frío (el aire por debajo de `HOME_COLD_C`), la variedad se elige entre las pilas que no quedan más de `HOME_EAT_SLACK` (25 m) más lejos que la más cerca, como ya hacía la despensa (`Decider.near_foods`). Con buen tiempo, entre todas, como antes. La primera versión lo hacía siempre, y `sonda_pudre` mostró que entonces nadie iba a la costa a comer el pescado antes de que se pudriera (7 podridos, 0 comidos): se perdía comida.
- **El jugador emulado:** pone cada leñera nueva junto a la casa que tiene la leña más lejos (`_worst_served_home`). Alejarla de las otras leñeras (5.31) la llevaba lejos de las casas (en la 1234, de 77 a 97 m de media): se sacó.

**Medido** (la aldea de muestra, 84 días, paso fijo; antes de estos dos arreglos → después):

| Aldea | Muertes | Frío | Sed | Hambre | Vivos al final | De cada casa a la leñera más cerca |
|---|---|---|---|---|---|---|
| 77 | 12 → 11 | 10 → 6 | 0 → 1 | 1 → 4 | 27 → 32 | 48 → 33 m |
| 314 | 16 → 16 | 7 → 4 | 6 → 9 | 2 → 2 | 25 → 31 | 57 → 35 m |
| 1234 | 27 → 21 | 10 → 4 | 8 → 7 | 9 → 10 | 10 → 19 | 97 → 45 m |
| Total | 55 → 48 | 27 → 14 | 14 → 17 | 12 → 16 | 62 → 82 | ninguna casa a más de 80 m (antes, 5) |

- Contra el principio de la revisión (5.31): muertes 55 → 48, de frío 25 → 14, vivos al final 69 → 82.
- La leña quedó cerca de las casas y la aldea termina más grande, con la mitad de las muertes de frío. Con comer siempre entre lo cercano (la primera versión) los vivos daban 80 y el frío 22, pero el pescado de la costa se pudría.
- **Lo que queda:**
  - Las muertes de sed y hambre se juntan en pocas casas (en la 314, siete en la choza 10; en la 1234, seis en la 16 y cuatro en la 13), casas que en invierno quedan con el agua y la comida en 0.
  - Su gente entra en un círculo: sale, se enfría, vuelve a calentarse (abrigarse vale 1,4–1,5), y mientras tanto suben la sed y el hambre.
  - Son las fallas vigiladas de siempre: sed con el pozo a mano y hambre con raciones en las pilas.

**Para decidir:**
- Un trabajo de peón que lleve la leña de las leñeras a una pila junto a las casas, como el granero con la comida. El juego no lo tiene, y es lo que haría servir una leñera lejos.
- Qué hacer con `too_late` para la leña con frío.
- El círculo del invierno, con alguna de estas salidas: pozos junto a las casas (el jugador emulado pone uno solo por disentería), que con frío traer agua le gane a calentarse cuando la casa no tiene, o más tinas.

### 5.33 Las líneas a los que trabajan (6 de diciembre, noche, pedido del usuario)

"En Manor Lords, cuando le das a una estructura y tiene aldeanos trabajando, aparece una línea blanca desde la estructura hasta la cabeza del aldeano: es solo visual, para saber dónde está". En las guías y los foros no se encontró escrita; se hizo como la describió el usuario.
- **Qué se ve:** con una obra elegida (su ficha abierta), un arco blanco desde arriba de la obra hasta la coronilla de cada uno de los que trabajan ahí (`job`). Se dibuja cada cuadro, así que sigue al que camina. Al cerrar la ficha, se van. Solo se ven: no cambian nada.
- **Arco y no línea recta** ("es curvada y bien bonita, no recta y fea": el usuario). Es una curva de Bézier cuadrática que sube en el medio 0,28 m por metro de distancia (entre 1,5 y 14 m) y cae sobre la cabeza (`SiteCard.arc_points`).
- **Cómo se dibuja** (`SiteCard`):
  - un núcleo blanco con un halo suave y un borde oscuro tenue (blanca sola, sobre la nieve no se leía);
  - más fina en las puntas que en el medio, como una pincelada, y aparece de a poco desde la obra;
  - una cinta de frente a la cámara, del mismo ancho en pantalla a cualquier distancia (una línea de 1 píxel casi no se veía);
  - sin prueba de profundidad: se ve a través de las casas y las lomas, que es para lo que sirve;
  - la altura de la cabeza es la de las barras de vida, ahora en `Person.head_height` (la usan las dos).
- **Probado:**
  - `test_lineas_trabajo`, la parte pura: una por trabajador, desde arriba de la obra hasta la cabeza; la de un chico, más abajo; el arco empieza y termina donde debe, sube lo que debe y siempre avanza.
  - `sonda_lineas_trabajo`: una cabaña del leñador con dos leñadores. Sin elegir, ninguna línea; elegida, dos; el arco sigue al que camina; al cerrar, ninguna. Con fotos.

### 5.34 Investigado: el almacén y el granero en Manor Lords y Farthest Frontier (6 de diciembre, noche)

Pedido del usuario: "estudiá e investigá cómo funcionan en Manor Lords y qué hacen los aldeanos asignados", antes de hacer el almacén.

Niveles de confianza: [P] nota de parche o dicho del desarrollador; [W] wiki o guía; [J] reporte de un jugador.

**Manor Lords** (versión 0.8, Updates 4 y 5, enero y diciembre de 2025):
- **Almacén (Storehouse):** guarda todo lo que no es comida, salvo los troncos (leña, tablones, pieles, cuero, ropa, armas…) [W][P].
  - Capacidad: 250, y 2.500 el grande [W].
  - Gente: 3 familias, y 6 el grande [P]; desde el Update 5, 2 y 6 carretillas [P].
  - Filtros por recurso [W].
- **Granero:** guarda la comida de la despensa (carne, verduras, bayas, pan, manzanas, miel) y la cerveza [W]. Los cultivos pueden ir al granero, pero normalmente quedan en la granja [W]. Gente y carretillas, como el almacén [P].
- **Cada taller guarda lo que produce:** el campamento de tala los troncos, la granja los cultivos [P].
- **La gente del almacén va a buscar lo producido a los talleres;** el productor no lo lleva [W]. Lo hace con carretillas de hasta 10, lentas fuera del camino [W].
- **Sin almacén o sin gente, el taller se llena y para:** "Generic Storage Full" [W][J].
- **Los insumos los busca cada taller** (el granero dejó de abastecer al molino en el Update 5) [P].
- **A las casas llega todo por el mercado:** cada familia de almacén o granero arma y surte un puesto [P]. La leña la va a buscar alguien de la casa al puesto más cerca [W]. Desde el Update 4, las casas también recargan leña directo del almacén y comen directo del granero, para suavizar el suministro [P].
- **Se elogia:** nada se teletransporta; dónde se pone cada edificio y los caminos importan.
- **Se critica** [J]:
  - almaceneros ociosos con talleres llenos;
  - carreras largas;
  - puestos que guardan poco;
  - hacen falta muchas familias para distribuir.

**Farthest Frontier:** almacenes sin trabajadores: Storehouse (bienes y herramientas), Root Cellar (comida), Granary (grano y harina) y Stockyard (materiales pesados) [W][P].
- Lleva el productor, o los peones según límites mínimos y máximos [J]. Un jugador midió que los del ahumadero pasan más del 40 % del tiempo acarreando [J]. Por eso el estudio anunció para la v1.2 una "Labor Office" con peones dedicados a mover bienes [P].
- Los grocers del mercado reparten a las casas de su radio [P].

**Lo que sirve para Salmar:** que la gente del almacén salga a buscar (el que produce no deja su puesto), que todo se lleve a la vista, que el taller lleno avise por qué paró, y una sola regla para que las cosas lleguen a las casas.

Fuentes, entre otras:
- notas del Update 4: https://mp1st.com/title-updates-and-patches/manor-lords-new-update-for-january-10-2025-patch-notes
- notas del Update 5: https://www.thesixthaxis.com/2025/12/19/manor-lords-update-adds-new-maps-and-game-modes/
- consejos del desarrollador: https://steamcommunity.com/app/1363080/discussions/0/4355620138223514996
- Farthest Frontier, desarrollador sobre los grocers: https://forums.crateentertainment.com/t/the-state-of-early-access-update-02/122168
- Farthest Frontier, adelanto de la v1.2: https://forums.crateentertainment.com/t/v1-2-patch-preview/160751

### 5.35 El almacén y el granero con su gente: el diseño (6 de diciembre, noche, aprobado por el usuario)

El usuario: "hacelo así, almacén y granero juntos, dejalo bien hecho y bien medido". Viene de la investigación de 5.34 (como Manor Lords: la gente del almacén sale a buscar y el productor no deja su puesto).

**Cómo encuentra cada uno lo que usa** (revisado antes de diseñar): todos buscan la pila libre más cerca de la cosa (`Stocks.pile_of(tipo, junto al taller)`), nunca la de un proveedor fijo. Esto vale para:
- las casas (leña, despensa) y el que come;
- los talleres (`taller.de` y el combustible `taller.con`), el curtidor (piel), el saladero (pescado fresco y sal) y la era (gavillas);
- el mercader (`Market.source_pile`, que hoy no saca de los graneros).

La semilla de la granja es una cuenta aparte (`Stocks.seeds`): llevarse los nabos y las habas no la toca. Un taller ya para con su pila llena (`Crafts.FULL`: "su pila está llena: espera que se lleven"). Lo que se deja en un lugar (`dejar`) va a la pila más cerca de esa cosa a donde está parado el que la deja.

**El almacén (nuevo, `almacen`):**
- **Qué guarda:** lo que no es comida y usan las casas, las obras y los talleres: leña, tablones, tejas, pieles, abrigos, tela, ropa y zapatos. Los troncos y la piedra siguen en el depósito. La arcilla, el lino, la harina, la sal, las gavillas y el grano quedan en su taller, como en Manor Lords.
- **Su gente y lo que entra:** 2 puestos (almacenero y almacenera) y 2 carretillas. Guarda hasta 200 en total (Manor Lords, 250). Pide 8 troncos y 2 piedras (propuesto).
- **Lo que hace su gente:** va a buscar a las pilas de los talleres, la más cargada primero y, si empatan, la más cerca. Lo trae a la pila de su tipo en el almacén, con la carretilla si conviene.
- **No se lleva:**
  - lo de otro almacén o de un granero (no pasan cosas entre almacenes);
  - lo que está a menos de 10 m;
  - el insumo que un taller tiene al lado (a menos de 30 m de un taller terminado que lo usa: la piel junto a la curtiduría, la tela junto al sastre). Así no se deshace lo de poner cada taller junto a su insumo (5.28: tejas 0 → 20).
- **Lo que viene en camino cuenta** para el lugar que queda (de todos los tipos), así dos no traen lo mismo.

**El granero (cambia):**
- **Qué guarda:** toda la comida de despensa: galleta, pescado salado, queso, manzanas, nabos, habas, bayas, carne, pan y pescado fresco. Hasta 200 en total.
- **Su gente:** 2 puestos propios (despensero y despensera), que trabajan como los del almacén.
- **Lo que cambia:** los peones libres ya no lo llenan (el módulo `Granary` de 10c se borró), y ya no se queda con 10 de cada cosa.
- **Lo fresco se conserva mejor:** bajo techo, el pescado fresco y la carne se pudren más despacio. Cambia cuánta comida se pierde, así que se mide antes y después.

**Las mismas reglas para los dos:**
- **Productores:** el que cosecha sigue dejando en la pila más cerca de su tipo, y si esa es la del almacén, la deja ahí. Con el almacén o el granero lleno, va a la otra pila de su tipo (`Stocks.drop_pile` con `owner_full`; si no hay otra, entra igual: nada se pierde). Antes de esto la medición mostró un granero con 214 de 200.
- **El que trae para el almacén** deja en la pila exacta (`Plan.drop` con `pila`).
- **El mercader** saca también de los almacenes y del granero, que es para lo que están. Se saca la exclusión en `source_pile`, `food_choices` y `wait_why`. Como los del almacén nunca sacan de un almacén ni de un puesto, no hay ida y vuelta.
- **La ficha** (como `almacen_3_interfaz.jpg`): "Guardado N / 200" con su barra de bronce, una grilla de casilleros (ícono y cantidad, cinco por fila para que la del granero entre en la pantalla), quién lo llena o por qué espera, sus carretillas y su gente. La ficha de un taller dice si los almaceneros se llevan lo de su pila. Avisos: "El almacén está lleno: hacé otro." y "no tiene almaceneros" (de día, una vez hasta que baje del 90 %).
- **Las partidas viejas:** al cargar, el granero suma al final las pilas que le faltan; el índice de una pila es su id y nunca se reordena.

**Lista de control:**
- pruebas de la lógica pura:
  - qué se lleva y de dónde;
  - el tope con lo que viene en camino;
  - que no saque de almacenes ni de puestos;
  - que deje el insumo junto a su taller;
  - que el mercader saque del granero;
- el viaje con la carretilla, en el bucle;
- las pilas nuevas del granero no chocan con la escalera ni con las carretillas (`clearing_radius`, `side_open`, foto);
- partidas guardadas (`sondas_med5_mue_*`): cargan y el granero suma sus pilas;
- el jugador emulado pone el almacén cerca de las casas y le da gente al almacén y al granero (`_staff_village`);
- el primer año de la partida `aldea` sale igual línea por línea;
- medir en dos pasos: primero solo el granero con su gente, después con el almacén. Se mira:
  - de cada casa a la leña más cerca;
  - las horas de casas pobres (`pobres=1`);
  - abrigos, tejas y pan;
  - lo podrido;
  - las horas del almacenero sin nada que hacer con talleres llenos;
  - un taller a 120 m o más (que lo lejano también se traiga);
- el lote antes de creerle a la aldea;
- **el modelo del almacén:** hecho con la referencia del usuario (`docs/referencias/almacen/almacen_1_edificio.jpg`): galpón de tablas con techo de tejas, frente abierto, estantes con pieles, telas, abrigos y zapatos, y el alero de las carretillas al costado. La ficha sigue `almacen_3_interfaz.jpg`. La referencia del granero (prompt 2) no llegó: el granero conserva su modelo.

### 5.36 El almacén y el granero, hechos (6 de diciembre, noche)

**Hecho y verificado en el juego** (pruebas, sondas `almacen`, `granero`, `mudanza`, `lineas_trabajo` y `talleres`, con fotos):
- el almacén con sus dos almaceneros y sus dos carretillas, y el granero con sus dos despenseros: traen de las pilas de los talleres (`Storage`, `src/work/storage.gd`);
- el modelo del almacén (de la referencia del usuario), su medallón y su ficha;
- los avisos de lleno y de sin gente;
- el mercader saca de los dos;
- las partidas viejas cargan y el granero suma sus pilas.

**Encontrado al probar, arreglado:**
- **La ficha de un taller se cortaba entera.** Los 11 talleres (aserradero, horno, sastre, molino, panadería, cantera…) caían en la rama de los que cosechan, sin `cosecha`. La ficha quedaba con los textos y el anillo del edificio anterior. Ya estaba antes del almacén. Ahora dice su receta (`SiteCard.workshop_text`) y, en rojo, si no hay su insumo o su leña en ninguna pila.
- **El tope se pasaba (214 de 200):** el que cosecha al lado dejaba en sus pilas. Ahora `Stocks.drop_pile` no elige la pila de una obra llena si hay otra de su tipo, y "llena" cuenta lo que los almaceneros ya traen (`Stocks.coming_of` = `Sites.store_coming`). El tope viaja en cada pila (`add_pile(..., cap)`).
  - Es firme al decidir y blando al llegar: el que ya caminó hasta la pila deja ahí aunque se haya llenado mientras tanto (`drop_pile(..., false)`); si no, lo que traía aparecía en otra pila lejos.
- **La nota "los almaceneros lo llevan" no seguía su regla** (el revisor): en el cazador decía que se llevaban las pieles que la curtiduría de al lado usa. Ahora va cosa por cosa con la misma regla que ellos (`Storage.skip_why`, que también usa `next_haul`).
- **El jugador emulado no hacía otro granero** cuando el suyo se llenaba: `_more_stores`, como pide el aviso. **Escrito pero sin correr todavía:** la emulación final empieza por una prueba corta de esto.
- **La ficha del granero tapaba su título** con diez casilleros: cinco por fila.
- **Borrado el módulo `Granary`** (el peón libre de 10c): ya no lo usaba nadie.

**Lo medido, PRELIMINAR** (una sola corrida de 84 días por semilla, 77, 314 y 1234 sumadas; antes de los arreglos del tope, de la nota y del segundo granero):

| | Muertes | Frío | Hambre | Sed | Vivos al final | Botes | Leña a la casa (prom.) | Fallas |
|---|---|---|---|---|---|---|---|---|
| Antes | 48 | 14 | 16 | 17 | 82 | 47 | 53 m | 33 |
| Solo el granero con su gente | 38 | 12 | 11 | 12 | 82 | 45 | 58 m | 23 |
| Granero + almacén | 34 | 17 | 9 | 7 | 78 | 41 | 46 m | 16 |

- Bajan el hambre y la sed, y la leña queda más cerca de las casas.
- Con el almacén llegaron menos botes (41 contra 47) y terminaron menos vivos: parte de las muertes de menos es gente que no llegó. No alcanza para decir que el almacén salva vidas; lo dirá la emulación final.
- El frío no bajó (14 → 17, dentro del ruido de ±3 por corrida): queda para mirar casa por casa.
- Los almaceneros pasaron unas 300 horas esperando "no hay nada que traer" o "queda lejos para volver antes de la noche"; el granero se llenó en dos de tres semillas.
- El año 1 de la partida `aldea` sale igual línea por línea (sin contar los tiempos y la fila nueva del almacén, que no llegó a ponerse).

**Decisión del usuario (6-dic, noche):** no se emulan años mientras se audita estructura por estructura; solo funcionamiento. Al final se emula todo junto. Por eso no se repitió la medición después de los arreglos: queda para esa emulación final.

### 5.37 Cómo comen y toman: hasta llenarse (6 de diciembre, noche, decisión del usuario)

El usuario preguntó cuánto dura el día y pidió corregir el tiempo y la velocidad del hambre y la sed "según Manor Lords o Farthest Frontier".
- **Lo investigado** (estimaciones de jugadores y wikis de la comunidad, no números oficiales):
  - Farthest Frontier: un día de 5 s, meses de 30 días, un año de unos 30 min a ×1; unas 24 raciones por aldeano por año; con hambre van a la comida más cerca y comen en su casa. Su desarrollador dijo que el largo del día está atado a todo el equilibrio (cultivos, lo que se pudre, el desgaste de los zapatos).
  - Manor Lords: un año de unas 3,5 a 4 h a ×1; 1 ración por familia por mes, que se descuenta sola; nadie camina a comer; si falta, baja la aprobación y nadie se muere.
  - Salmar: un día de 6 min 10 s (14 h de luz de 20 s y 10 de noche de 9 s); un año de 2 h 53 min.
- **Lo que se copia es una regla, no un número:** en los dos, comer no corta un trabajo a la mitad.
- **Nuestro ritmo no era el problema:** con la panza llena, caminando, el hambre tarda unas 15 h en ponerse fuerte, y eso alcanza para el día de trabajo. El problema era que comían de a una ración (22 a 50 puntos): arrancaban el día entre 45 y 60 y hacían unos cuatro viajes por día.
- **Decidido y hecho:**
  - **Comen hasta llenarse de una sentada:** en la pila o la despensa agarran juntas las raciones que los llevan a 75 (`MEAL_FULL`), hasta 3 (`MEAL_MAX`; `PeopleSim.meal_portions`), y se sientan a comerlas. La primera tarda 14 s (`EAT_S`) y las que siguen 3,5 (`EAT_MORE_S`): a 14 cada una, dos manzanas de noche eran dos horas y media. Si se llenan antes, la que sobra vuelve a la pila. Una sentada cuenta una vez para la variedad.
  - **Toman hasta llenarse:** si después del trago siguen por debajo de 60 (`DRINK_FULL`), toman otro, hasta 2.
  - **La sed baja 3 por hora** (era 4). El agua no toca el equilibrio de la comida.
  - El día y la velocidad del hambre no se tocan.
- **Se valida en la emulación final.** Cambia cómo come todo el pueblo; el usuario decidió no emular años hasta terminar la auditoría. Los números (75, 3, 60, 2, 3,5 s) son PROPUESTOS.
- **Sondas que lo notaron:** la del campamento (ahora toman 1,5 tragos por día: se ajustó a "uno a tres"), la de la choza (las dos horas y media comiendo) y la de los bueyes (su salto del reloj a la mañana no hacía dormir al boyero).

### 5.38 La auditoría de la cabaña del cazador (6 de diciembre, noche)

El usuario: "construí una choza de cazador, nunca cazaron; decía que se habían ido los venados". La sonda de auditoría (`tools/sondas/auditoria_cazador.gd`, fuera del lote) pone la cabaña donde la pondría un jugador (`lugar=aldea`) o en el lugar bueno (`lugar=borde`: a ~40 m del manchón más cerca del campamento), con el granero y el almacén con su gente, tres días de verano, y anota paso por paso lo que hace el cazador, con sus necesidades.

**Lo que estaba mal, arreglado:**
- **El aviso mentía.** Cinco razones distintas terminaban en "los animales se alejaron". Ahora `Hunting.wait_why` dice la verdadera: los ciervos pastan fuera de la zona (el caso del usuario: el manchón tocaba el borde de la zona y sus ciervos pastaban afuera), huyeron, otro cazador ya va por ellos, están junto a los lobos, o es tarde para volver antes de la noche. La ficha cuenta cuántos pastan de verdad adentro de la zona y pide moverla, en rojo, si son cero.
- **El ciervo cazado fuera de la zona se perdía para siempre.** El ciervo huyó, cayó a 82 m (la zona es de 55), el hambre le cortó el viaje y el cazador solo buscaba cuerpos dentro de su zona. Ahora cada cuerpo sabe de qué cabaña es (`cabana`, se guarda) y su cazador lo busca donde esté.
- **Ninguna caza llegaba a la mesa.** La caza dura unas 8 horas y salía con la comida en 45: el hambre o la sed fuertes le cortaban el viaje y soltaba el ciervo (una vez a 10 m de la mesa). Ahora con la presa al hombro o carneando sigue si le alcanzan el hambre y la sed para llegar a la mesa y carnear sin bajar de 8 (`_hunt_to_finish`, `Hunting.KEEP_CARRYING_TO`, PROPUESTO). Si la mesa queda lejos, la suelta a tiempo para ir a comer y la vuelve a buscar. La cuenta usa las horas de juego de verdad (`GameClock.hours_for`: de noche carnear son 5 horas, no 2 y cuarto).
- **"Es tarde" contaba el carneado.** Solo podía salir antes de las 11 y casi nunca salía. Ahora solo cuenta ir, tirar y traerla; **en su propia mesa carnea aunque sea de noche.** Ir a buscar lo cazado lejos sí mira la hora (si no vuelve con él antes de la noche, no sale).
- **Perseguía a la manada fuera de su zona el día entero:** al errar, la manada huye y él la seguía afuera. Ahora, si la presa se va más de 15 m fuera de su zona (`Hunting.CHASE_MARGIN`, PROPUESTO), vuelve.
- **La carne se pudría en la cabaña** mientras los despenseros traían galleta del campamento. Ahora el almacén y el granero traen primero lo que se pudre en menos de 10 días y está al aire (`Storage.urgency`: pescado fresco, carne, bayas y pan).
- **La ficha se estiraba** a media pantalla con la nota de la pila larga: ahora corta la línea.

**Medido** (tres días de verano, semilla 1234):

| | Salidas | Cazados | Carne | Pieles | Lo más bajo de su comida |
|---|---|---|---|---|---|
| Antes, en la aldea (semilla 1234) | 2 | 1 (nunca carneado) | 0 | 0 | 0 |
| Ahora, bien puesta, semilla 1234 | 3 | 3 | 72 | 3 | 22 |
| Ahora, bien puesta, semilla 77 | 3 | 3 | 72 | 3 | 3 |
| Ahora, bien puesta, semilla 314 | 2 | 1 | 24 | 1 | 0 (vida 98) |
| Ahora, en la aldea, semilla 77 | 2 | 2 | 48 | 2 | 14 |
| Ahora, en la aldea, semilla 314 | 2 | 2 | 48 | 2 | 12 |

- Sin el cambio de "es tarde", bien puesta caza 2 en vez de 3.
- Comer hasta llenarse, medido en el campamento (8 personas, 3 días): 49 raciones contra 48 de antes, 40 sentadas contra 48, y lo más bajo del hambre 36 contra 14.

- Bien puesta: 17 de carne llegaron al granero, una piel al almacén, y con la curtiduría al lado las pieles se quedan para ella (el curtidor ya tomó una). El manchón queda en su reserva de 3 y el cazador para solo.

**Abierto, para decidir con el usuario:**
- **Sale a cazar con la comida a mitad de camino** (entre 45 y 55): en dos mapas volvió con el hambre en 0 o 3. Propuesto: que coma antes de salir cuando la caza va a ser larga.
- **El lugar pesa mucho.** Con el manchón a 130 m de donde el cazador come, toma agua y duerme, se le va el día caminando y se le corre el horario de sueño. Recomendado: que la zona de una cabaña nueva se ponga sola sobre el manchón más cerca, y que la vista previa avise si la cabaña queda lejos del agua y la comida.
- **La carne se pudre** (3 días al aire, unos 6 por noche en la cabaña). Farthest Frontier tiene el ahumadero; acá el saladero sala solo pescado.
- **Que el que trabaja lejos viva cerca de su trabajo** (es de todos los oficios, no solo del cazador).

### 5.39 La noche solo visual y el descanso sin cama (7 de diciembre, mañana, decisión del usuario)

El usuario, al leer el informe de la auditoría: "El gran problema es la noche, ¿cierto? Manor Lords y Farthest Frontier no descansan". La investigación (`docs/investigacion/noche_y_descanso.md`) lo confirmó: Farthest Frontier no tiene noche y la de Manor Lords es cosmética (la gente sigue trabajando). Él eligió hacer las tres cosas.

**Cómo quedó:**
- **Todas las horas duran lo mismo para la simulación:** 20 s de juego por hora, de día y de noche (`GameClock.SECONDS_PER_DAY_HOUR`). La noche se sigue VIENDO pasar rápido (9 s por hora a ×1): de noche el motor corre `NIGHT_PACE` = 20/9 veces más rápido (`Engine.time_scale`, `GameClock._apply_pace`). El día entero sigue durando 6 min 10 s a la vista. Para que los cuadros más largos no rompan nada, `SimStep.split` los parte en pasos de 0,25 s como mucho.
- **Se trabaja, se caza y se camina igual de noche.** Lo que es de verdad de noche sigue mirando el reloj: la sal no se seca, los lobos rondan su territorio, los animales descansan, la luz y las fogatas. El atardecer y la plaza (`EVENING`) quedan como estaban.
- **Se duerme por cansancio, no por la hora:** con el descanso bajo `SLEEP_AT` (25), a cualquier hora; se levanta con `WAKE_REST` (85). El noctámbulo aguanta un poco más y el madrugador se levanta un poco antes.
- **La cama no es obligatoria:** duerme en su cama si le queda a `BED_NEAR_M` (45 m) o menos, o si hace frío (`HOME_COLD_C`: dormir afuera con frío mata). Si no, se echa donde está (paso `dormir` con `suelo`): se lo ve acostado, el descanso sube al `GROUND_REST` (80 %) de una cama y no cuenta como calentarse. Se guarda y se carga igual.
- Los tres números (25, 45 m, 80 %) son PROPUESTOS.

**Lo que se sacó (el código viejo de la noche):** todas las reglas de "es tarde, no vuelve antes de acostarse" que había agregado la auditoría de la noche anterior y las de antes: `Decider.too_late`, `trip_fits`, `drag_fits`, la hora de acostarse (`BEDTIME`), el "de noche no" del cazador, la curandera, la ropa, el luto y la plaza, el `fits` del almacén, el puesto de mercado y los bueyes, los avisos "es tarde para…" de los talleres, la leñera, el saladero y la curtiduría, y las horas de distinto largo (`seconds_per_hour`, `real_seconds_per_hour`). Las reglas de DISTANCIA siguen (no ir a comer a más de `MEAL_FAR_M`, la despensa y el agua de la casa solo de `HOME_STOCK_M`, el del puesto parado solo a casas a `IDLE_HELP_M`, los topes del almacén).

**Medido** (la aldea entera, 84 días, el jugador emulado):

| | Gente día 28 / 56 / 84 | Lo más que llegó | Muertes |
|---|---|---|---|
| Semilla 77, antes de la auditoría | 25 / 6 / 11 | 31 | 34 (30 de frío) |
| Semilla 77, después de la auditoría (noche vieja) | 28 / 32 / 30 | 31 | 4 |
| Semilla 77, noche nueva | 27 / 35 / 33 | 36 | 6 (3 de frío, 2 de sed, 1 de vejez) |
| Semilla 314, antes de la auditoría | 24 / 12 / 8 | 30 | 31 |
| Semilla 314, después de la auditoría (noche vieja) | 29 / 42 / 44 | 54 | 10 (8 de hambre) |
| Semilla 314, noche nueva | 29 / 44 / 52 | 52 | 0 en los 84 días (la comida se acaba hacia el día 86) |

- En la 314 las 8 muertes de hambre del final **se corrieron, no desaparecieron**: con la noche vieja la comida se acabó el día 83; ahora el día 84 quedan 195 raciones para 52 personas y bajan unas 130 por día, así que se acaba hacia el 86. Es la comida del invierno para una aldea de 50, no la noche.
- En la 77, las 2 de sed y 3 de frío son del último día del invierno (día 83, −7°), con ocho personas en cama por resfrío y las casas sin agua ni comida: es el círculo del invierno que ya estaba abierto, no la noche.
**Verificación:** compilan los 294 scripts; 890 pruebas bien (3 menos: las que probaban "es tarde"); el lote de 76 sondas con regresión de fotos 0 de 14 y 120 FPS. Dos sondas suponían la regla vieja ("con la última luz, todos a dormir"): la de la plaza ahora mira que la ronda se desarme y la de la choza que nadie cansado quede levantado. `giro_iman` falló una vez en el primer lote (la R volvió a imantarse; causa sin confirmar, no depende de la noche: corre a las 10 y la herramienta no mide tiempo); sola pasó 4 de 4 y el lote final sobre el código definitivo salió con las 76 sondas bien.
- En la 77 el horno de tejas y el saladero siguen sin producir, pero ya no por la noche (con la noche vieja la tejera caminaba a su choza a dormir). La traza `oficio=` muestra que el horno nunca tiene trabajo: cada vez que su gente va al puesto, espera con "lo que necesita queda a más de 130 m" (el jugador emulado lo puso junto al barrero, lejos de la leña), y su gente cambia seguido. Del saladero, la causa es probable, no segura: ese aviso aparece solo 6 horas, contra unas 120 durmiendo, en cama con resfrío o calentándose. Queda para decidir: que el jugador emulado ponga esos talleres cerca de sus dos insumos, o que el almacén les acerque la leña.

### 5.40 El fuego de la casa cura el frío juntado (7 de diciembre, decisión del usuario)

Con la noche nueva los resfríos del invierno se triplicaron (5.39). El usuario pidió investigar cómo es el invierno en Manor Lords y Farthest Frontier (`docs/investigacion/invierno.md`): en los dos se sigue trabajando, y el frío que mata es el de la CASA sin leña. En Farthest Frontier el desarrollador lo dijo así: los que mueren de frío están en casas sin leña. Acá, en cambio, la mitad de los resfríos eran de gente que entraba a su casa CON leña, con el frío juntado afuera, y se enfermaba mientras se calentaba.

**Cómo quedó:**
- **Adentro de una casa con fuego no se resfría nadie** (`Sickness.exposed`). En la carpa y en la casa sin leña, sí, como antes.
- **Al lado del fuego el frío juntado se va rápido:** 4 horas por hora (`Sickness.COLD_DECAY_HEARTH`, PROPUESTO) en vez de 0,5. El tope de 8 horas se va en 2, antes de que termine el rato de calentarse (`WARM_UP_MAX_S`, 2,5 h). Sin esto, la persona salía caliente pero con el frío juntado casi entero, y el resfrío solo cambiaba de lugar: de la casa al camino.
- `PeopleSim.shelter_of` dice dónde pasa el frío cada uno (afuera, carpa, casa con fuego, casa sin leña). Lo usan lo que siente, el resfrío y el texto del aviso, así no se contradicen.

**Medido** (84 días, el jugador emulado):

| | Resfríos | Muertes | Gente día 28 / 56 / 84 | Raciones el día 84 |
|---|---|---|---|---|
| 77, noche vieja | 37 | 4 | 28 / 32 / 30 | 703 |
| 77, noche nueva | 116 | 6 | 27 / 35 / 33 | 737 |
| 77, con el fuego | 25 | 2 (de frío en la carpa, día 27) | 27 / 30 / 31 | 1010 |
| 314, noche vieja | 54 | 10 | 29 / 42 / 44 | 0 |
| 314, noche nueva | 81 | 0 | 29 / 44 / 52 | 195 |
| 314, con el fuego | 28 | 3 (2 de frío en la carpa, días 81 y 82; 1 de vejez) | 29 / 41 / 55 | 123 |

- Los resfríos bajaron a menos que con la noche vieja, y ya no hay ninguno "adentro de su casa con leña".
- En la 77 se fueron las muertes del final del invierno (las de sed y frío del día 83) y el saladero llegó a producir, aunque poco (lo más que tuvo en su pila fue 1); el horno de tejas sigue sin producir (5.39).
- Las muertes que quedan son de gente que pasa el invierno en una CARPA a −10° (la 314 llegó a 58 personas y no hay casa para todos). Es lo de Manor Lords: el que no tiene casa se congela.
- En la 77 llegaron menos botes (10 contra 12; el último, el día 32 contra el 68): la llegada pide camas libres, comida y ánimo, y no está claro cuál faltó. Con dos semillas, la diferencia de gente puede ser ruido.

### 5.41 Crecer sin quitarle la cama a nadie y con comida para el invierno (7 de diciembre, decisión del usuario)

Después de 5.40 quedaban dos cosas en la emulación de 84 días: la aldea de la semilla 314 crecía hasta 58 personas y se quedaba sin comida al final del invierno, y dos personas morían de frío en una carpa a −10°.

**Lo que se encontró** (semilla 314): el día 73 nacieron dos bebés con la aldea sin camas libres (la cuenta pasó de 0 a −2). Un nacimiento pedía una cama libre en la casa de los padres, sin contar a los que esperaban en carpa. Una familia de cuatro, llegada en bote el día 58, esperaba en la carpa una casa donde entraran juntos; los bebés ocuparon las camas sueltas y dos de esa familia murieron de frío en el invierno. Las llegadas ya contaban a los de la carpa; los nacimientos no. Y los dos pedían 5 días de comida todo el año, también en el otoño, justo antes de una estación sin cosecha.

**Cómo quedó:**
- **Nace un bebé solo si la aldea entera tiene una cama libre**, contando a los que duermen en carpa (`Families.birth_today`, `village_beds`): la misma cuenta que las llegadas.
- **Desde el otoño hasta la primavera, nacimientos y llegadas piden la comida que falta hasta la primavera** (`Families.food_days_needed`): 14 días el primero del otoño, 7 el primero del invierno, nunca menos de los 5 de siempre. En primavera y verano, lo de siempre.

**Medido** (84 días, el jugador emulado):

| | Gente día 28 / 56 / 84 | Nacidos | Botes | Muertes | Resfríos | Raciones el día 84 |
|---|---|---|---|---|---|---|
| 77, con el fuego (5.40) | 27 / 30 / 31 | 5 | 10 | 2 | 25 | 1010 |
| 77, con comida y camas | 26 / 31 / 32 | 3 | 11 | 1 | 17 | 1043 |
| 314, con el fuego (5.40) | 29 / 41 / 55 | 12 | 16 | 3 | 28 | 123 |
| 314, con comida y camas | 26 / 41 / 49 | 8 | 15 | 1 | 24 | 594 |

- La 314 llega a 49 personas en vez de 55, pero termina el invierno con 594 raciones en vez de 123: crece más despacio y sin quedarse sin comida. Después del día 6 (cuando todavía no hay casas), ningún día tuvo más gente que camas.
- Queda una muerte por semilla, las dos de frío en una carpa:
  - la 314, en el primer invierno (día 25), cuando todavía no hay casas para todos;
  - la 77, el día 52: una pareja llegada en verano (día 37) pasó 15 días en la carpa y él murió de frío en el segundo invierno. **Verificado con la traza nueva `casas=<desde>-<hasta>` de la emulación:**
    1. el día 37 había dos camas libres en la choza 29, pero a 70 m de su lugar (el campamento: no tenían puesto). En verano una familia sale de la carpa solo a una casa que no le quede más de 25 m más lejos que la carpa (`HOME_REACH_WARM`): su límite era 33 m;
    2. a la mañana siguiente nació un bebé en esa choza. La regla nueva lo dejó: había 3 camas libres y 2 esperando. Las dos camas que quedaban, una en la choza 10 y otra en la 29: una pareja necesita dos en la misma casa;
    3. en el otoño el límite sube a 60 m más que la carpa (67 m), pero ya ninguna casa tenía dos camas, y la choza 29 igual quedaba a 70.

**Verificación:** 294 scripts, 892 pruebas bien (nuevas: la comida según la estación, el nacimiento con alguien esperando cama, el bote en otoño sin comida para el invierno), y las sondas de familias, llegadas y ánimo.

### 5.42 Con frío, a cualquier casa; y el que nace no le quita la casa a la familia de la carpa (7 de diciembre, decisión del usuario)

Sale de lo verificado al final de 5.41: la pareja de la semilla 77 no se mudó en verano por el límite de distancia, un bebé partió las dos camas que necesitaba y en el otoño el límite (60 m más que la carpa) seguía dejando afuera la única casa con lugar.

**Cómo quedó:**
- **En otoño e invierno, de la carpa a cualquier casa** (`Homes.reach_for` devuelve INF). En primavera y verano sigue el límite de 25 m más que la carpa (`HOME_REACH_WARM`), para que el recolector no viva lejos de sus matas. La aldea crece hacia afuera y las casas nuevas quedan cada vez más lejos del campamento.
- **El que nace no le quita la casa a una familia que espera en la carpa** (`Families.room_for_waiting`, `FamiliesRun.waiting_groups`): con el bebé ya en su cama, a cada familia de la carpa le tiene que quedar una casa donde entrar junta (de la más grande a la más chica, cada una en la casa más justa). Reemplaza la cuenta de camas sueltas de 5.41, que dejaba nacer con 3 libres para 2 aunque las 3 estuvieran repartidas. No es "nadie nace mientras alguien esté en carpa": eso frenaría los nacimientos todo el verano por uno que no se muda por la distancia.
- **La traza `casas=<desde>-<hasta>` de la emulación** (`tools/sondas/partida_emulada.gd`): cada 6 horas de juego, las camas libres de cada casa, los que están en carpa, hasta dónde llega cada uno y a qué distancia le queda cada casa con lugar, y cada mudanza.

**Medido** (84 días, el jugador emulado):

| | Gente día 28 / 56 / 84 | Nacidos | Botes | Muertes | Resfríos | Raciones el día 84 |
|---|---|---|---|---|---|---|
| 77, con comida y camas (5.41) | 26 / 31 / 32 | 3 | 11 | 1 (de frío en carpa) | 17 | 1043 |
| 77, ahora | 26 / 31 / 32 | 1 | 12 | 1 (de vejez) | 21 | 911 |
| 314, con comida y camas (5.41) | 26 / 41 / 49 | 8 | 15 | 1 (de frío en carpa) | 24 | 594 |
| 314, ahora | 28 / 38 / 40 | 4 | 13 | 1 (de vejez) | 13 | 712 |

- **Ninguna muerte de frío en las dos semillas**; la única de cada una es de vejez.
- **El costo: la aldea crece más despacio** (la 314 termina con 40 en vez de 49; nacen la mitad). El cuello de botella son las casas: "días sin camas libres para una familia" fueron 63 de 84 en la 77 y 51 en la 314. El jugador emulado levanta otra choza cuando le quedan pocas camas libres, sin mirar si hay una familia esperando en la carpa; un jugador de verdad vería la carpa. Queda para decidir: que el jugador emulado (y el aviso del juego) cuente a la familia que espera.

### 5.43 El aviso de la carpa y el jugador emulado que lo lee (7 de diciembre, decisión del usuario)

Con 5.42 la aldea dejó de perder gente de frío pero crecía más despacio, y el juego no decía por qué.

**Cómo quedó:**
- **El aviso** (`Families.waiting_text`, `Main._check_waiting`, de hora en hora): cuando alguien duerme en la carpa y no hay una casa donde entre con los suyos, una vez: "5 personas duermen en la carpa: falta una casa con 2 camas libres juntas para una familia. Hacé otra choza." (o "Una persona duerme en la carpa sin casa…"), con el ícono de las casas. Se apaga cuando hay casa y vuelve a salir si vuelve a faltar. No antes de la primera casa terminada: al principio la carpa es lo esperado. Usa la misma cuenta que el nacimiento (`room_for_waiting`), así el aviso y la regla nunca se contradicen.
- **El jugador emulado lo lee** (`_village_houses` de `partida_emulada.gd`): levanta otra choza cuando una familia no entra junta en ninguna casa, aunque haya camas sueltas, también en invierno y también pasadas las 30 personas (el tope de la muestra era para que la comida alcanzara los tres años; ahora eso lo cuidan los nacimientos y las llegadas, 5.41).
- **La sonda `sonda_carpa.gd`**: una choza con una cama libre y una pareja en la carpa → avisa una vez, con el texto y el ícono; con otra choza terminada se apaga; si vuelve a faltar, avisa otra vez. Foto: el aviso arriba de la lista.

**Medido:** la emulación de 84 días salió idéntica a la de 5.42: el aviso no saltó nunca en las dos semillas. Con las reglas de 5.42 (con frío, a cualquier casa; el que nace no le quita la casa a la familia de la carpa) ninguna familia quedó sin una casa donde entrar. Lo que frena el crecimiento de la muestra es el tope de 30 personas del jugador emulado y que los nacimientos piden una cama libre en la casa de los padres; no una familia esperando.

### 5.44 En invierno, el del puesto parado ayuda como peón (7 de diciembre, decisión del usuario)

En Manor Lords el jugador pasa a otra cosa, a mano, a las familias de los campos parados en invierno. Acá se hace solo (`Decider.winter_helper`): en invierno, el que tiene el puesto parado (la granja con la tierra helada, la recolectora sin nada en su zona, la leñera en su meta, el taller sin insumos) es peón: acarrea, construye y cosecha lo marcado. Los servicios no: la curandera, el mercader, el almacén y el granero, y el boyero (ya ayudaba todo el año). Prueba: la recolectora parada en invierno lleva madera a un depósito; en verano no deja su puesto.

**Medido** (84 días; en los días de invierno, la foto de cada día):

| | Esperando en su puesto | En obras y cosecha | Gente día 84 | Muertes | Resfríos |
|---|---|---|---|---|---|
| 77, antes | 28 | 39 | 32 | 1 (vejez) | 21 |
| 77, ahora | 25 | 38 | 29 | 2 (sed, vejez) | 17 |
| 314, antes | 31 | 30 | 40 | 1 (vejez) | 13 |
| 314, ahora | 41 | 23 | 48 | 1 (vejez) | 31 |

- **El efecto es chico:** en invierno casi no hay trabajo de peón (obras, acarreo, cosecha marcada), así que la mayoría sigue esperando en su puesto ("la tierra está helada", "hay leña para el invierno"): sin trabajo, el peón también espera.
- Las diferencias entre corridas (la 314 con más gente y más resfríos; la muerte de sed de la 77, el día 83, calentándose en su choza con el agua de la casa en 0) no se pueden atribuir con dos semillas: cualquier cambio en las decisiones lleva la aldea por otro camino. Los resfríos de la 314 subieron con más gente y más trabajo afuera en invierno: es lo que ataca la recomendación que queda, que el abrigo proteja más afuera.

### 5.45 El ahumadero (7 de diciembre, pedido del usuario; referencia docs/referencias/ahumadero/ahumadero_1.jpg)

Como el de Farthest Frontier: ahuma carne y pescado fresco con leña, y lo ahumado dura como el queso. **No es una casa** (decisión del usuario): un cobertizo abierto con techo de tejuelas y chimenea, paredes bajas de varas, el fogón en el medio, la carne colgada a la izquierda y el pescado a la derecha, de una vara bajo el alero del frente para que se vea desde la cámara del juego (el primer modelo los tapaba con el techo).

**Cómo quedó:**
- **Dos recetas en un taller** (`Crafts.recipes`, `recipe_for`, `combined_why`; `Decider.craft_try`): el ahumador elige la que anda y más pierde por día en la pila de lo que pide (`Stocks.rot_rate`: con lo mismo, el pescado, que dura 2 días contra 3). Los nueve talleres de antes tienen una sola y no cambian. Sin nada que ahumar: "no hay carne ni pescado fresco en las pilas".
- **Receta:** 4 de carne o pescado fresco + 2 atados de leña → 4 ahumados, en 50 s de juego (2,5 h). Con 2 por viaje, la traza mostró que caminaba el doble de lo que ahumaba. **Carne ahumada** y **pescado ahumado**: sacian como lo fresco, duran 60 días, van al granero (dos pilas nuevas en sus esquinas de atrás). Todo PROPUESTO.
- La chimenea humea con leña en el fogón y su ahumador. Menú de obras, ventana de oficios (ahumadores), íconos del edificio, de la carne ahumada y del pescado ahumado (`tools/blender/salmar_ahumadero.py`, `salmar_iconos.py`).
- **Partidas viejas:** el granero de una partida guardada recibe las dos pilas nuevas solo al cargar. Como eso corre los índices de las pilas que se crearon después, el paso "tomar" ahora mira que la pila sea la de cuando se decidió (su centro) y si no, decide de nuevo.
- **El jugador emulado** lo pone "entre" el pescador y el granero (`_place_between`): a no más de 110 m del granero y lo más cerca posible del pescado.

**Lo medido antes** (`podre=1` en la emulación): el pescado fresco se pudría casi todo en la pila del pescador (semilla 77: 275 de ~300, con el granero a 166 m; lo que se pudre solo se acarrea 80 m).

**Medido** (84 días, el jugador emulado):

| | Pescado fresco podrido | Carne podrida | Ahumado comido | Lo que hizo el ahumadero |
|---|---|---|---|---|
| 77, sin ahumadero | 336 | 69 | 0 | — |
| 77, con ahumadero | 300 | 59 | 50 | 52 en 24 días con gente (a 61 m del pescador) |
| 314, sin ahumadero | 374 | 147 | 0 | — |
| 314, con ahumadero | 303 | 140 | 88 | 88 en 25 días con gente (a 9 m del pescador) |

- **Funciona, pero salva poco** (un 10–20 % del pescado que se pudría). La traza de la 77 dice por qué: el ahumador pasa 89 horas yendo a buscar pescado y 50 volviendo, 51 buscando leña, y su choza y su agua le quedan lejos (duerme en el suelo, va a tomar agua a su choza, pasa frío); ahuma 29. Y el jugador emulado le pone gente la mitad de los días.
- Lo que más pesa no es el ahumadero: es que el pescador queda lejos de todo y que el que trabaja lejos vive lejos de su trabajo (lo abierto de 5.38). Un jugador de verdad lo pondría pegado al pescador, con leña al lado.
- **Revisor independiente:** encontró que el jugador emulado no le ponía gente (la medición no medía nada), que se reservaba 1 y se sacaban 2, que las pilas del granero tapaban las carretillas y lo de los índices de las partidas viejas; todo arreglado, con prueba (la de la pila verificada sacando el arreglo: sin él, agarra pan creyendo que son tablones).

### 5.46 La carbonera y el carbón en las casas (7 de diciembre, pedido del usuario; referencia docs/referencias/carbonera/carbonera_1.jpg)

El usuario la pidió en vez de los incendios y las plagas (que quedan para más adelante). Se adelanta a la herrería: hasta que haya metal, **el carbón calienta las casas**. Investigado (`docs/referencias/prompt_carbonera.md`): en Manor Lords 1 de leña da 2 de carbón y las casas lo queman igual (duplica el combustible); en Farthest Frontier el carbón es para fundir.

**El realista** (decisión del usuario): dos atados de leña dan una bolsa de carbón (no se gana calor) y una bolsa calienta como dos atados (`PeopleBalance.CHARCOAL_HEAT`). Lo que se gana es **viajes**, que es lo que medimos que pesa: el que lleva carbón a su casa lleva el doble de calor por viaje, y la casa guarda el doble (su tope, `firewood_cap`, es de **bultos**: atados más bolsas).

**Cómo quedó:**
- **La casa y el puesto** guardan `lena` y `carbon`. Todo lo que decide mira el **calor** (`Sites.heat_of`: la leña más el carbón por dos): cuánto le queda, si arde el fuego, si humea, si está fría, cuándo ir a buscar, el aviso. Se quema primero la leña (`burn`). Lo que viene en camino se cuenta en bultos (para el tope) y en calor (para decidir: `heat_coming`). La ficha dice "4 / 8 · 4 de carbón".
- **Quién lo trae:** el que va a buscar para su casa y el mercader van a la pila de carbón salvo que la de leña quede a menos de la mitad de camino (`Decider.fuel_pile`, `Market.fuel_source`); el mercader reparte carbón primero. El almacén guarda carbón (una pila atrás a la izquierda).
- **La carbonera** (`Charcoal`): el montículo **arde solo, con su propio reloj** (un paso de horas del que trabaja no se podía cortar y lo dejaba sin comer). El carbonero apila la leña de a 4 alrededor del palo hasta 12 (se ve el cono), la tapa con tierra y la prende (se ve el montículo tapado, humeando), la vigila mientras arde 12 horas (vueltas de una hora que cortan el hambre y la sed) y la abre y rastrilla las 6 bolsas a su pila (se ve abierta). Con la pila llena no empieza otra; sin leña, "no hay leña para la carbonera". La leña de al lado es para el montículo (el del almacén no se la lleva). Todo PROPUESTO.
- **Arte**, de la imagen del usuario (`tools/blender/salmar_carbonera.py`): el suelo tiznado, el montículo en sus cuatro etapas (`Etapa_vacia`, `_cono`, `_tapada`, `_abierta`), el alero de ramas abierto con la escalera, la pala y el rastrillo; armazón; pila de bolsas y canastos. Íconos del edificio y del carbón (la bolsa con los terrones, como el panel 6). Menú de obras y ventana de oficios (carboneros).
- **El jugador emulado** la pone junto a la leñera y le pone gente cuando arde, está a medio apilar o hay leña libre. **No se midió** (pedido del usuario: la emulación de semillas se corre una sola vez cuando se juntan varias cosas).

**Verificado:** `test_carbon.gd` (5 pruebas, comprobadas rompiendo dos reglas: sin la preferencia por el carbón y con el tope en calor fallan) y `sonda_carbonera` (10 chequeos: el cono, el montículo tapado humeando, 6 bolsas de 12 atados, abierta; fotos).

**Revisor independiente** (dos hallazgos, arreglados con prueba):
- La leña apilada en el montículo no contaba en la leña del invierno mientras ardía (la leñera veía una falta que no había). Ahora cuenta (`firewood_total`), y la cuenta de la leña del jugador emulado suma lo apilado y lo que se hizo carbón; además, ahora cuadra el carbón.
- El carbonero se podía llevar toda la leña de la pila y dejar las casas sin. Ahora deja la misma reserva que el mercader (`Market.PILE_FLOOR_FIREWOOD`, 6 atados); la prueba falla sin el arreglo.

### 5.47 El gallinero y el corral de cabras (7 de diciembre, pedido del usuario; referencias docs/referencias/animales/)

Gallinas y cabras, "por tener" (el usuario): **más adelante se compran con dinero**, como en Manor Lords (el gallinero y el corral de cabras cuestan 25 de riqueza de la región). Por ahora los animales **vienen con el edificio**, y eso se decide en un solo lugar (`Livestock.initial_flock`): cuando haya dinero, se cambia ahí. No se reproducen.

**Cómo quedó** (`Livestock`, puro con pruebas; todo PROPUESTO):
- **Como los de verdad:** las gallinas ponen y las cabras dan leche de la primavera al otoño; en invierno las gallinas casi no ponen y las cabras se secan. **Lo que llega al invierno es el queso**, la leche del verano guardada.
- **El gallinero** (6 gallinas, medio huevo cada una por día, 1 puesto): el gallinero junta los huevos de los nidales de a 4 (sin recoger se juntan hasta tres lotes). **Huevos**: sacian 15, duran 14 días; no van al granero (no le queda lugar adelante ni al costado de las carretillas).
- **El corral de cabras** (4 cabras, tres cuartos de leche cada una por día, 1 puesto): la cabrera ordeña de a 3 y hace queso en la mesa del corral: 4 de leche y 1 de sal → 2 quesos (la sal se guarda adentro como la leña de los hornos: `Crafts`, con `fuel_word`). **Leche**: sacia 20, da algo de agua y se corta en 2 días. El queso es el que ya había (el del naufragio).
- **La leche de una tanda queda para el queso** (8-dic, decisión del usuario: "que la gente no saque de la pila del corral lo que necesita la receta, como ya se hace con la leña de los puestos"). En la pila propia de un corral, lo que pide una tanda de su receta (`Livestock.recipe_floor`: 4 jarros de leche) es un piso (`Stocks.keep_of`): nadie lo come, ni lo lleva a la despensa, al mercado, al almacén o a una obra; lo de más, sí. La cabrera lo saca para su receta (`free_of`/`pile_of` con su obra). El piso se corta igual que el resto. Los huevos no son insumo de ninguna receta: siguen libres. Medido con la sonda de los corrales, tres días: antes 13 jarros ordeñados, 9 tomados y 2 quesos; ahora 13, 2 tomados (lo que pasaba del piso), 8 al queso (4 quesos) y 3 esperando la tanda.
- **En invierno comen** del comedero (`comedero`: tres días de comida): grano las gallinas, gavillas las cabras; desde el otoño se lo llenan. **Sin comer, juntan hambre y a los dos días se muere uno** (aviso). Es una presión: el grano compite con el pan y las gavillas con la trilla.
- **Arte**, de las imágenes del usuario (`salmar_gallinero.py`, `salmar_gallina.py`, `salmar_cabras.py`, `salmar_cabra.py`): el gallinerito en patas con su patio cercado de varas; el corral de travesaños con el alero de atrás (comedero y bebedero) y la mesa del queso; la gallina y la cabra animadas, con el método de la fauna (caminan sin patinar a 0,24 y 0,6 m/s). **Se ven en su patio** (`PensView`), cada una de su color, caminando, picoteando o pastando; si se muere una, falta una. Íconos de los dos edificios, de los huevos y de la leche; menú de obras y ventana de oficios.
- **El jugador emulado** los pone en un lote (el corral, con la salina hecha) y les pone gente cuando hay algo que juntar, desde el otoño, o con leche para el queso. **No se midió.**

**Verificado:** `test_corrales.gd` (4 pruebas, comprobadas rompiendo dos reglas) y `sonda_corrales` (10 chequeos: se ven las 6 gallinas y las 4 cabras, junta los huevos, ordeña y hace queso con sal, en invierno les llevan grano y gavillas, sin comida se muere una y se ve una menos; fotos).

### 5.48 Los yacimientos que se agotan, la mina de hierro y el horno de metales (7 de diciembre, pedido del usuario)

El usuario: "el mineral de metal, las minas que tienen poquito metal; después las canteras de metal; el horno de metales, que necesita carbón y el material crudo para hacer un lingote", y "de un solo, minas de arcilla, de piedra, que tienen una cantidad límite antes de agotarse". Investigado: en Manor Lords una veta normal de hierro trae unas 200 unidades y se agota, la rica unas 3000 y solo con la mina profunda no se agota; la cantera y el barrero también se agotan. En Farthest Frontier las minas van sobre un yacimiento y la fundición hace barras con mineral y carbón (`docs/referencias/prompt_mina_hierro.md`, `prompt_horno_metales.md`).

**Cómo quedó** (`Deposits`, puro con pruebas; todo PROPUESTO):
- **Lo que queda vive en el suelo**, no en el edificio: una segunda cantera sobre las mismas rocas saca del mismo yacimiento (si viviera en el edificio, poner otra lo renovaba y nunca se agotaba nada). Un yacimiento es {tipo, lugar, queda, inicial}; se guarda con las obras.
- **Piedra y arcilla:** el yacimiento nace la primera vez que la cantera o el barrero saca algo (120 piedras, 100 de arcilla; medido: una aldea de 84 días sacó 64 piedras y 54 de arcilla, así que dura más o menos una partida). Las que se pongan a menos de 35 m (la cantera: lo mismo que el radio con que ve las rocas) o 22 m (el barrero: el de la orilla) sacan del mismo; si hay uno agotado y otro con algo en ese radio, del que tiene. No se puede poner una sobre un yacimiento agotado ("las rocas de acá ya se agotaron"). Las partidas viejas: sus canteras y barreros arrancan enteros.
- **Vetas de hierro:** 5 por isla, de la semilla, junto a las rocas, a más de 70 m del campamento y a 60 entre ellas, con 40 a 60 de mineral cada una ("poquito"). Dos, por lo menos, entre 70 y 180 m (las rocas en grupo quedan lejos: la primera vez salían a 250–500 m, de 8 a 16 horas de camino) y solo donde al lado entra una mina (las rocas suelen estar en laderas: sin eso, en 3 de 15 vetas no entraba). Verificado con `tools/sondas/verifica_vetas.gd` (arma la isla y mira, no corre la partida): en las semillas 1234, 77 y 314, las 5 vetas con lugar para la mina, dos a 80–172 m.
- **Agotado:** el que trabaja ahí queda sin qué hacer y lo dice ("se agotaron las rocas de la cantera: va junto a otras rocas"); un aviso, una vez; la ficha dice cuánto queda. **No hay cómo demoler un edificio terminado** (solo se cancela una obra): la cantera agotada queda; el jugador le saca la gente.
- **Mina de hierro** (2 puestos): va junto a una veta a la que le quede algo (a menos de 14 m). El minero pica de a un trozo de mineral (40 s). **Horno de metales** (1 puesto): 2 de mineral y 1 bolsa de carbón (guardada adentro, como la leña de los hornos) dan 1 lingote. **Lingotes**: van al almacén; hoy no los usa nadie (se juntan hasta que haya herrería). La mina profunda que no se agota, para después.
- **El carbón lo comparten** el horno y las casas, sin prioridad automática (la prueba lo fija: con una sola pila, el fundidor y la casa helada van los dos).
- **El jugador emulado** pone la mina junto a la veta más cerca y el horno al lado; cuando se agota la cantera, el barrero o la mina, pone otra en otro lugar; a lo agotado no le pone gente. No se midió.
- **Arte**, de las imágenes del usuario (`docs/referencias/hierro/`; dos agentes en paralelo):
  - `salmar_horno_metales.py`: el horno de barro y piedra bajo un techo abierto, con los fuelles, el yunque en un tocón, el carbón y el mineral; armazón; pila de lingotes. Humea con carbón adentro y su fundidor.
  - `salmar_mina_hierro.py`: la mina (la cara de roca con herrumbre, el socavón, el pozo con el torno y el balde, el alero de las herramientas), que agotada se ve sin herrumbre ni soga y con yuyos (`SitesView._show_mine`); la **veta** en el mapa (`VeinsView`: rocas con franjas de herrumbre, que se ponen grises al agotarse), que es un obstáculo como las ruinas (no se construye ni se camina encima); armazón; pila de mineral.
  - Íconos de los dos edificios y nuevos del mineral (tres terrones herrumbrados) y del lingote (dos barras cruzadas), como el panel Icons. La mina y el horno, en el menú de obras.
  - Lo que difiere de la referencia: la herrumbre de la veta sale en franjas más rectas que las grietas de la imagen; el pozo de la mina no se hunde en el terreno (es un piso oscuro con un borde de tierra).
  - **Revisor independiente** de la integración: sin fallas; una observación arreglada (al armar la isla, una veta valía con lugar plano a 5 m, pero como la veta es un obstáculo la mina va a 6,4 m o más: ahora se mira desde ahí). Verificado de nuevo en las tres semillas: 5 vetas con lugar para la mina, dos a 80–176 m.

**Verificado:** `test_yacimientos.gd` (6 pruebas, comprobadas rompiendo cuatro reglas: el yacimiento en el edificio, la cantera que no gasta, la espera sin razón y el atado al agotado) y `verifica_vetas.gd` en tres semillas.

**Revisor independiente** (arreglado, con prueba): con un yacimiento agotado más cerca y otro con algo en el radio, la cantera se ataba al agotado y quedaba muerta desde el primer día (y el jugador emulado ponía otra cada tres días); el radio de la piedra era más chico que el de las rocas que ve la cantera, y con un metro de más arrancaba un yacimiento nuevo sobre las mismas rocas. De paso, "lleva la leña a el horno" dice "al horno".

### 5.49 La arquería, los arcos y las flechas del cazador (7 de diciembre, pedido del usuario; referencia docs/referencias/defensa/arqueria_1.jpg)

Antes de los muros y la torre, el usuario pidió los arcos ("¿arcos que también debe usar los cazadores? buena idea"). La investigación de Farthest Frontier está en `docs/investigacion/defensa_ff.md`.
- **La arquería** (un flechero): dos recetas en un taller (`Crafts`, con "meta": hace lo que más falta contra su meta). **Flechas:** 18 por tronco, como el flechero de Farthest Frontier desde la 0.7.6. **Arcos:** un tablón y lino para la cuerda.
- **El cazador se equipa antes de salir** (`Archery`):
  - va a la pila de arcos y a la de flechas más cerca (las de la arquería o las de su cabaña) y lleva el arco y hasta 10 flechas;
  - cada tiro gasta una flecha y un tiro del arco (`BOW_SHOTS` 120: el arco se gasta por uso, no por años);
  - sin arco o sin flechas, no caza y dice por qué. Lo cazado que espera lo trae igual.
- **Del naufragio vienen 2 arcos y 24 flechas** (`Stocks.gear_stash`): van a la primera cabaña del cazador que se termina, una sola vez. El campamento no cambia: sigue con sus siete pilas de siempre.
- Bug arreglado de paso: con dos recetas, el horno cargaba siempre la primera (`cargar_horno` buscaba `Crafts.recipe`), así que la arquería no hacía nunca arcos. Ahora usa la receta cuyo insumo lleva en la mano.
- **Verificado:** `test_arqueria.gd` (4 pruebas) y los de caza y lobos con cazadores armados.

### 5.50 La empalizada y el portón (7 de diciembre, pedido del usuario: "que los muros funcionen y se adapten bien como quiera el jugador o se unan a otro"; referencia docs/referencias/defensa/empalizada_1.jpg)

Como el muro de Farthest Frontier, que se traza de punto en punto (`Walls`, puro; `WallTool`; `WallsView`).
- **Trazar:** desde el menú de construir, cada clic pone una esquina y los tramos son rectos.
  - Las puntas se pegan a la punta de otro tramo (1,6 m) o al medio de uno (1 m: una T), con un aro que brilla.
  - Terminar sobre otro muro o sobre la primera esquina (cierra el círculo) lo traza solo; si no, Enter o doble clic. Clic derecho borra la última esquina.
  - En el fantasma se ven los metros y los troncos; en rojo, el porqué (agua, pendiente de más de 22°, encima de otro muro, una obra, un campo, el campamento, una veta).
- **Las obras:** cada lado se parte en obras de hasta 12 m, con módulos de 2 m y **3 troncos por módulo** (Farthest Frontier: 3 por casilla). Lo que pide, el trabajo y el radio van en la obra (`Walls.spec`, como el cementerio). Los árboles y las rocas del trazo quedan marcados para talar y ese tramo espera.
- **Unirse sin romper** (el revisor, antes de escribir: partir una obra que existe obligaba a mudar lo que le llevaron, el trabajo y a quien iba en camino):
  - un trazo que cruza a otro se parte en el cruce, el nuevo; el viejo queda entero;
  - las cajas de la malla se tocan (cada una sigue 25 cm más allá de sus puntas) y la malla queda cerrada.
- **Terminada, nadie la cruza:**
  - es una caja girada de 1 m de ancho en la malla (como las cercas: con una celda sola se colaba), proyectada desde la punta más baja: en una ladera no queda un hueco;
  - quien construye se para al costado, frente al punto del muro más cerca (`stand_point`), no a 6 m del medio.
- **El portón** (3 m, 12 troncos, como en Farthest Frontier) se pone con un clic sobre un tramo y lo corta en hasta tres pedazos (`Walls.gate_cut`). El portón mide siempre 3 m: si de un lado quedaría un palito, se corre a la punta.
  - Sobre un tramo terminado, los pedazos quedan terminados y su caja sale de la malla (`Sites.wall_gone`).
  - Sobre uno a medio hacer, lo que le llevaron vuelve a la pila.
  - Mientras se hace, el portón es un hueco.
- **La gente pasa por el portón; los animales no.**
  - `WildlifeRun` frena el paso que cruza un muro o un portón terminado, en cualquier movimiento: el camino de la malla, la línea recta de mientras, perseguir o cargar.
  - Corta el camino antes del muro y, si choca, pide uno nuevo.
  - Las hojas del portón se abren cuando alguien está a 2,6 m y se cierran solas.
- **Lo demás que medía las obras como círculos** ahora mide desde el costado del muro (`Sites.edge_dist`, `blockers_of`): poner una casa al lado, el campo, los cuerpos, el clic para abrir su ficha y el pasto que se saca. Un camino sí cruza un muro: sin un portón ahí, la gente rodea, y el aviso lo dice.
- **El aviso:** uno por trazo, al terminarse el último tramo ("Se terminó la empalizada (64 m)"), y otro por portón.
- **Se ve:**
  - en obra, la zanja con estacas y soga a lo largo y los módulos que se levantan de a uno;
  - terminada, los troncos aguzados, parados solos en su bordo, y un poste grueso en cada esquina (sin repetir). Los puntales en diagonal del primer modelo se sacaron: al usuario no le gustaron;
  - el portón, con su armazón mientras se hace.
  - Íconos nuevos de la empalizada y del portón, hechos de los modelos.
- **La vida y la armadura** (Farthest Frontier: empalizada 800/18, portón 650/15) quedan anotadas en la obra para cuando lleguen los saqueadores; hoy nada las daña.
- **Verificado:**
  - `test_muros.gd` (11 pruebas); `sonda_encierro` (13) y `sonda_muro_suelto` (8);
  - `sonda_empalizada` (40 comprobaciones contra la malla de verdad), que cubre:
    - un cuadrado girado de 16 m cerrado sobre la primera esquina (nadie sale ni entra);
    - el portón sobre un tramo terminado (se sale por el portón y por ningún otro lado);
    - una T que deja una mitad cerrada;
    - un trazo que cruza sin partir el viejo;
    - los troncos que vuelven;
    - un ciervo que se planta en el portón;
    - las hojas que se abren y se cierran;
    - los peones que levantan un tramo de verdad;
    - guardar y cargar.
  - Fotos en `/tmp/salmar_sondas/reinicio/empalizada/`.
  - **La pasada completa** (7-dic a la noche, pedida por el usuario):
    - 927 pruebas;
    - las 83 sondas:
      - choza y puestos fallaban: con la empalizada y el portón el menú de construir pasó a 40 entradas y se salía por arriba; ahora, con más de 36, las filas son más bajas;
      - el jabalí: la sonda no le daba el arco al cazador y le daba 120 s cuando el cazador sale de unos 180 m;
    - regresión 0 de 14, 120 FPS;
    - `anio.sh` (4 semillas, 28 días): todo bien, los 8 vivos, raciones al final 228, 54, 103 y 133.
    - El jugador emulado no levanta empalizadas: los muros los miden sus sondas, no el año.
- **La gente tampoco atraviesa un muro, nunca.** La malla la rodea, pero hay tres caminos que no pasan por la malla de ahora:
  - un camino pedido antes de que se terminara el muro;
  - uno pedido mientras la malla se rehace;
  - el camino de la aldea, que se recorre por sus puntos.
  - Por eso `PeopleSim._hits_wall` frena el paso que cruza la línea de un tramo terminado y pide otro camino (`Walls.person_blocked`).
  - El viaje por un camino que cruza un muro sin portón no va por el camino (`Walls.path_crosses`).
  - Solo sale para cualquier lado quien estaba parado sobre la línea en el momento en que se terminó (`set_wall_lines`).
- **Encerrar sin portón** (pedido del usuario: "¿qué pasa si los encerramos sin puerta?"; `sonda_encierro`, cerco alrededor del campamento con los 8 adentro):
  - nadie sale ni entra;
  - el que quiere salir se queda adentro;
  - el juego avisa una sola vez ("La empalizada cerró el campamento sin portón: los 8 de adentro no pueden salir…"). Si alguien quedó encerrado lejos del campamento, lo nombra. Con el portón avisa que ya se puede salir.
  - No se arregla solo: el portón lo pone el jugador.
  - Lo que les pasa adentro depende de lo que quedó adentro. Con el pozo y las pilas adentro (la prueba): dos días sin sed ni hambre, sin trabarse (6,5 ms por cuadro). Sin agua ni comida adentro no se probó; se espera la sed y el hambre de siempre.
  - Al poner el portón, el que quiere salir sale por ahí (pasa a 1,2 m del portón).
  - Dos encerrados en un cerco chico lejos del campamento: el aviso los nombra ("Ilda, Teodric quedaron adentro de la empalizada, sin salida").
  - Lo que encontró la sonda: el cerco pasaba por donde la gente se para a sacar agua del pozo viejo, y el que iba al pozo quedaba en la franja del muro y la malla lo soltaba del otro lado. Ahora la empalizada no pasa por donde se usa algo: la ronda alrededor del pozo, las dos filas al costado de una pila, la puerta de una obra.
- **Las puntas sueltas** (`sonda_muro_suelto`, lo pidió el revisor: mientras se levanta un cerco, los tramos terminados tienen las puntas al aire):
  - el recorte de la malla no suma el radio del aldeano, y la simplificación del contorno se comía las esquinas de la caja: 14 de 33 caminos rozaban la línea junto a la punta, y ahí el freno de la gente la dejaba trabada (540 choques sin llegar);
  - la caja de la malla ahora es más ancha que el muro (0,95 m de cada lado) y sigue 0,85 m más allá de cada punta: 0 de 33 a 0° y a 35°. Por el portón quedan 1,3 m de paso;
  - la línea que frena a los animales sigue solo 0,25 m más allá de la punta (el poste);
  - de red: quien choca tres veces seguidas con un muro en el mismo paso deja ese destino y decide otra cosa (`WALL_HITS_MAX`).
- **Revisor independiente** (con sondas propias), arreglado:
  - un ciervo que chocaba dos veces seguidas contra el muro quedaba quieto para siempre;
  - el lobo mordía y el jabalí corneaba a través de la empalizada (la distancia alcanzaba). Tampoco carga contra alguien que está detrás de un muro;
  - el portón sobre un tramo a medio hacer perdía los árboles a talar y los pedazos se levantaban entre los troncos;
  - la esquina de una T saltaba a la punta;
  - un portón con un muro llegando a su medio no tenía paso. Ahora no se pone, y tampoco se traza un muro que llegue al medio de un portón;
  - al cortar un tramo terminado se borraban de la malla todas las cajas con ese centro. Ahora se borra solo esa (`NavBuilder.remove_obstacle_entry`);
  - los troncos del pedazo que ocupa el portón se perdían. Ahora vuelven a la pila;
  - el replante, los tocones y los lugares de pesca miraban un círculo del tipo. Ahora miran a lo largo;
  - los postes se rehacían una vez por tramo al cargar.
- **Falta:** la torre de vigía (el modelo ya está: `torre_vigia.glb` con el lugar del arquero y el pie de la escalera) y demoler una obra terminada (un muro mal puesto hoy queda para siempre; en Farthest Frontier se demuele).

### 5.51 El mercado por área: la lógica (7 de diciembre, noche; el usuario: "sí, y bien hecha")

La forma, la herramienta y los modelos ya están (`Marketplace`, `MarketTool`, `MarketsView`, `salmar_mercado.py`). La lógica reusa el puesto de hoy (`Market`, 10·4): ya está probado y medido en la aldea de 3 años.
- **Cada puesto del área es un puesto de verdad:**
  - una obra tipo `puesto` con `mercado_de` (el área), `rubro` y su lugar (`Marketplace.slots`);
  - se crean, terminados, cuando se termina el área;
  - tienen su mercader (un puesto de trabajo cada uno, que llena `Jobs` como siempre).
  - El puesto suelto de antes queda para las partidas viejas; el menú ya traza el área.
- **Los cuatro rubros**, cada uno con su modelo:
  - **verduras:** la comida que no es pescado ni carne, y el agua (los baldes);
  - **pescado:** el pescado y la carne;
  - **leña:** la leña y el carbón;
  - **paños:** abrigos, túnicas y zapatos. No se reparten: el puesto tiene sus pilas y la gente que necesita ropa ya va a la pila más cerca (`Decider`, 12e y 5.23). El mercader las llena desde la curtiduría, la sastrería, la zapatería y el almacén.
    Esas pilas no reciben lo que deja cualquiera (`Stocks.drop_skip`): las llena su mercader. Las de un puesto que deja de ser de paños se cierran (`cerrada`): no reciben nada y al cargar no se rearman; si vuelve a ser de paños, se reabren.
- **Qué rubro le toca a cada puesto sale de lo que hay en la aldea** (como Manor Lords: el jugador no lo elige; `Marketplace.assign_rubros`).
  - El reparto propuesto: verduras 40 %, leña 25 %, pescado 20 % y paños 15 %. Un rubro sin nada en la aldea no lleva puestos, y sus lugares pasan a los demás.
  - Lo que se cuenta (`Market.supply`) es lo que un mercader puede sacar de las pilas que no son de un puesto (lo libre menos las 6 que se dejan en cada pila de comida o leña), más lo que ya está en los mostradores. Si no se contaba lo de los mostradores, el puesto de paños que se llevó toda la ropa dejaba el rubro en cero y lo cambiaban con la mercadería puesta (el segundo revisor).
  - Se abren intercalados: uno de cada rubro primero. El que pone mercaderes llena los puestos en orden; si se abrían en el orden de los lugares, con poca gente todos quedaban en verduras (el revisor).
  - **El reacomodo** (`Marketplace.rebalance`, puro; una vez por día):
    - cada hora se cuenta si el puesto no tuvo nada que traer ni repartir (`ocioso`);
    - un puesto vacío que pasó 18 horas así cambia al rubro al que más le faltan puestos;
    - si un rubro tiene de qué y le faltan puestos (un rubro que no había al abrir), el que menos tiene del rubro que más sobra deja de traer (`cambia_a`), reparte lo que le queda y cambia cuando se vacía: no tira mercadería. "Vacío" cuenta lo que ya le traen: si no, cambiaba con el mercader en camino.
    - Si en 2 días no se vació (sin mercader, ropa que nadie viene a buscar, leña con las casas calientes), vuelve a lo suyo (`GIVE_UP`) y por 3 días no lo vuelven a elegir (`REST_DAYS`).
    - Para cambiar no se elige uno sin mercader que tenga mercadería: nadie la reparte y no se vaciaría nunca.
    - El agua no cuenta para "vacío": sale del pozo, y al cambiar a un rubro sin agua se tira. Antes el de verduras con agua sola no podía cambiar nunca (el asesor).
    - El informe de la partida cuenta los cambios, los pedidos y los abandonados.
    - `cambia_a`, el día en que empezó y las horas de ocio se guardan.
    - Antes se miraba solo si el puesto había quedado vacío; un puesto que vendía todo lo que traía cambiaba de rubro (el revisor).
- **Hasta dónde llega: a toda la aldea, sin rango** (el usuario, 8-dic: "pensé que había quedado como Manor Lords, sin rango, y que se abastece a las más cercanas primero"). Primero lo hice con un corte de 30 m desde el borde, y eso contradecía la investigación: en Manor Lords los 80 m de los archivos del juego ordenan quién recibe primero, no cortan.
  - El mercader de cada puesto reparte a las casas que están bajo su marca (`Market.delivery_job`):
    - primero la que se quedó sin nada de algo (sin comida, sin agua, o sin leña con frío);
    - después, la más cerca;
    - en la misma casa, lo que más le falta.
  - Cada casa, de cada cosa, la recibe del puesto más cerca de su rubro que la tenga y no esté bloqueado. Si dos del mismo rubro la cubrían, iban los dos a la misma casa; y el de al lado con solo agua le dejaba la casa sin comida (los revisores).
  - Las casas que el mercado abastece no mandan a nadie a buscar mientras les quede la mitad de su marca (`Market.AREA_WAIT`); con menos (o sin leña con frío), van ellas. Antes esperaban mientras les quedara algo; sin rango, eso dejaba a las lejanas, que el mercader atiende últimas, cerca de cero (el asesor, 8-dic: las despensas de la 314 andaban más bajas que con el puesto suelto).
  - "La que se quedó sin nada va primero" (`EMPTY_FIRST`) y la mitad de la marca los propuse yo (el usuario había pedido "sin rango, las más cercanas primero"); el usuario los aprobó el 8-dic ("déjalas").
  - Lo que cuesta es lo que camina el mercader: el mercado en el medio de las casas rinde más. El jugador lo ve en cómo se llenan las casas.
  - El puesto sin casas con gente lo dice en su ficha, en vez de "lleno".
  - La ficha del puesto del área no dibuja anillo: dice "Abastece a toda la aldea (N casas), las más cerca primero".
  - El puesto suelto de las partidas viejas sigue con su radio de 30 m (`Market.RADIUS`).
- **Se ve:** cada puesto con su modelo y su mercadería en tres niveles (`Nivel_comida`, `Nivel_lena` y `Nivel_carbon`, `Nivel_ropa`). Al cambiar de rubro cambia el modelo (y sus niveles se vuelven a buscar: si no, quedaban apuntando a los del modelo borrado).
- **Un aviso por mercado** al abrir (cuántos puestos y de qué), no uno por puesto.
- **El informe de la partida** cuenta los repartos por rubro (`repartos_<rubro>`) y el área como fila propia.

### 5.52 Demoler una obra terminada (8 de diciembre, pedido del usuario; referencia docs/referencias/demoler/demoler_1.jpg)

Lo pidió el usuario entre "lo básico que falta": hasta acá solo se podía cancelar una obra a medio hacer, y una casa o un taller mal puesto quedaba para siempre.

- **Cómo en los dos juegos.** En Manor Lords todo edificio se demuele y devuelve todo lo que costó (wiki de Hooded Horse); algunas cosas del arranque no se demuelen. De Farthest Frontier no encontré fuente seria.
- **Cómo acá (como la referencia del usuario):**
  - Desde la ficha, el botón rojo de la maza y la barreta; la confirmación dice lo que vuelve, lo que se pierde, quién vive y quién trabaja ahí (✓ ✕).
  - La obra queda marcada con el medallón rojo y la desarman los peones como un trabajo de obra más (`next_build`/`work`), en la mitad del trabajo de levantarla (`DEMOLISH_SHARE` 0,5, PROPUESTO). Se ve bajar de arriba hacia abajo. Mientras la desarman sigue en pie y sirviendo; se puede apurar (prioridad) o cancelar (✕).
  - Al terminar (`Main.demolish_site`): los que vivían ahí se mudan (o a la carpa) y los que trabajaban quedan libres; deja lo que hacía solo el que estaba adentro o el que en lo que le queda del plan iba a ella o a sus pilas. Sus pilas se vacían a las de al lado y se cierran (los índices de Stocks no se mueven). Lo que costó vuelve entero a la pila más cerca (`DEMOLISH_REFUND` 1, PROPUESTO, como Manor Lords). Sale de la malla; los bueyes de un corral van a otro o a la estaca.
  - **Lo guardado:** vuelve lo que todavía existe (la comida de la despensa, la leña y el carbón de la casa, la leña apilada en la carbonera, lo del mostrador). Se pierde lo que ya se había contado gastado al guardarlo (la sal del saladero, lo cargado en el horno, el comedero), lo que no se juntó (huevos, leche) y los animales. La leña o el carbón que no llega a un atado entero se cuenta quemado.
- **No se puede:** una obra a medias (se cancela), un puesto suelto del mercado (se demuele el mercado entero, con sus puestos), un cementerio con tumbas o una fosa con cuerpos, una casa con la mejora a medias (primero se cancela). Tampoco si lo que deja no tiene otra pila abierta donde ir (se perdería): la ficha lo dice antes de marcarla ("no hay otra pila donde dejar tablones").
- Lo que se desarma no recibe muertos, no se mejora y no se le pone un portón (el revisor).
- Se guarda a medio desarmar; una guardada justo al terminar se termina al cargar. Pruebas: `test_demoler` (12); sonda `sonda_demoler` (19 verificaciones, con fotos).

### 5.53 El menú de construir por categorías, como Manor Lords (8 de diciembre, pedido del usuario; referencia docs/referencias/menu_construir/menu_construir_1.jpg)

- 38 edificios en una sola grilla se salían de la pantalla. La primera versión (pestañas detrás del mazo) no era lo que el usuario esperaba: "yo creí que el menú iba a quedar así, como Manor Lords". Quedó como la referencia:
  - **La barra de construir**, abajo al centro y siempre a la vista (ya no hay botón del mazo): madera con esquinas de hierro y siete medallones (Vivienda, Comida, Materiales, Talleres, Almacenes y transporte, Aldea, Defensa).
  - **Al tocar uno**, arriba se abre la hoja de esa pestaña: marco de madera, la viga con el nombre y las flechas ‹ › a la de al lado, y una tarjeta cuadrada por edificio con su retrato, su nombre y lo que pide (señalada, el borde dorado). Tocar el mismo medallón, Esc o elegir un edificio la cierra; la barra queda.
  - **La nota**, al costado de la tarjeta señalada: lo que hace (la de un taller sale de su receta: `BuildMenu.blurb`), lo que avisa y lo que pide.
  - **El candado** (panel 4) solo para lo que de verdad no se puede: la mina, si a ninguna veta de hierro le queda nada (`BuildMenu.locked_why`). Si pide un material que no hay y que nadie hace, la nota lo dice ("Pide tablones y no hay: hace falta el aserradero") pero no bloquea: como en Manor Lords, la obra se pone y espera (`BuildMenu.waits_for`).
- Las pestañas viven en `BuildMenu.CATEGORIES`; `test_menu_construir` mira que cada edificio esté en una sola y ninguno afuera. Los siete medallones, los 38 retratos cuadrados (grupo `tarjetas`, en `assets/ui/buildings/cards/`) y el candado salen del pipeline de íconos (`salmar_iconos.py`).
- Las sondas que eligen un edificio tocan el medallón de su pestaña (`Toolbar.cat_button_of`).

### 5.54 La portada y las partidas con nombre (8 de diciembre, pedido del usuario; referencia docs/referencias/inicio/inicio_1.jpg)

- **El juego abre `src/main/inicio.tscn`:** pide la portada y deja de fondo la última partida guardada que se pueda leer. La portada es la isla de verdad: desde el mar hacia el naufragio, a la hora dorada (solo la luz: la hora del juego no cambia), girando despacio, con el reloj quieto, sin autoguardado ni F5/F9 y sin la interfaz del juego. A la izquierda la tabla con el cartel y las placas: Continuar (saca la portada y la partida de fondo sigue como estaba), Nueva partida (el mapa chico de la isla de la semilla, generado en otro hilo; la semilla y "Al azar"), Cargar, Ajustes, Salir.
- **Las partidas con nombre:** cada una guarda el nombre que le puso el jugador y cuánta gente tenía, con una foto chica al lado. La lista (`SavesPanel`) muestra foto, nombre, estación y año, gente y borrar (con un segundo clic). El nombre se convierte en ranura sin tildes ni espacios (`SaveStore.slot_for_name`), sin pisar el autoguardado.
- **Esc con nada abierto: la pausa** (Seguir, Guardar, Cargar, Ajustes, Volver a la portada), con el reloj quieto; vuelve a la velocidad de antes. Si hay una ficha o una herramienta abierta, Esc es de ella.
- Las sondas abren `main.tscn` directo y no ven la portada. Pruebas: `test_partidas_menu`; sonda `sonda_inicio` (11 verificaciones, con fotos).

### 5.55 El viaje de leña con la casa con fuego (8 de diciembre)

- En los años emulados quedaba una sola muerte de frío de verdad (Ximena, semilla 4242, día 83): helada, salió a buscar leña a una pila a 220 m con 3 atados en su casa; el corte por helado no la frenaba porque todo viaje de leña a su casa estaba eximido. Llegó con el calor en cero y murió en su puerta. Lo encontró un agente con una traza por persona (`quien=<nombre>` en la partida emulada).
- La regla escrita era "el viaje de leña a su casa FRÍA" (5.40: el frío que mata es el de la casa sin leña). Ahora se exime solo si su casa no tiene fuego o si ya vuelve cargado (`PeopleSim._urgent`); con fuego en casa, helado vuelve a calentarse y la leña la busca después. `test_invierno_guardar` lo fija.
- **Calentarse hasta entrar en calor (decidido por el usuario el 8-dic: "sí, aplicalo"):** una friolenta que salía de su casa a −11 °C con el calor a 20–30 no llegaba al pozo a 15–30 m y volvía a calentarse una y otra vez (Aldonza, semilla 77, murió de sed). Ahora, junto a su fuego, se queda hasta `WARM_ENOUGH` (85), no el rato fijo (`WARM_UP_MAX_S`, que sigue para la carpa y la casa sin fuego). Con sed o hambre fuertes y nada adentro, sale cuando tiene calor para ir y volver (`WARM_TO_GO_OUT` 55, PROPUESTO); nunca más de cuatro ratos (`WARM_HEARTH_MAX`). `PeopleSim.warmed_up`, `test_invierno_enfermo`. Desde el 10-dic, para el agua, el calor de ir y volver se calcula con la distancia al pozo y el 55 queda de techo (5.60, "Lo de a mano antes de volver").
- Quedaban sin tocar (propuestas del agente): no salir a trabajar lejos con el aire bajo cero; no buscar leña lejos mientras la casa tenga. Hechas el 9-dic con la cuenta del calor, no con un tope fijo: 5.58.

### 5.56 Las cuentas de la aldea (8 de diciembre, pedido del usuario; referencia docs/referencias/cuentas/cuentas_1.jpg)

- **El libro de cuentas** (`Ledger`): al cambiar de día anota el que terminó: la gente (chicos, adultos, ancianos), quién nació, llegó, murió y de qué, o se fue, y lo que se hizo, se usó, se comió, se pudrió y se quemó, con lo que hay en las pilas. Nadie tiene que avisarle: los nacimientos, las llegadas y las partidas salen de comparar la gente con la del día antes (nace el que tiene padres y menos de un año de vida; el que sale y está entre los muertos murió, si no, se fue), y lo de los bienes, de los contadores que ya llevaban Stocks y Sites. La foto de partida (al estar el mundo listo) hace que los del naufragio no cuenten como llegados. Guarda 12 años de días; lo más viejo se suma aparte. Se guarda en la sección "cuentas".
- **La ventana** (`LedgerWindow`, su botón del libro o Tab), como la referencia: el libro de cuero colgado de su viga con la ✕ y tres señaladores. **Gente**: la curva día por día con las estaciones pintadas y, de la estación elegida, nacieron / llegaron / murieron / se fueron, chicos-adultos-ancianos y de qué se murió. **Producción**: la tabla de cada cosa (hecho, usado, comido, podrido, quemado, hay, con la flechita contra la estación de antes). **Muertes**: las causas de toda la partida con su ícono y su barra, y los últimos que murieron. Abajo, la vara con las cuatro estaciones del año (una estación son 7 días: la semana del juego). Solo informa.
- Íconos nuevos del pipeline: el libro con la pluma y el bastón de la vejez. Pruebas: `test_cuentas`; sonda `sonda_cuentas` (11, con fotos).

### 5.57 El ayuntamiento, las mantas al raso y la torre de vigía (8 de diciembre, pedido del usuario; plan y decisiones en docs/AYUNTAMIENTO.md; referencia docs/referencias/ayuntamiento/ayuntamiento_1.jpg)

- **El ayuntamiento** (`TownHall`): cinco niveles (casa comunal, salón del pueblo, ayuntamiento, gran ayuntamiento, salón del concejo). Sin él solo se puede sobrevivir (choza, depósito, recolectora, leñador, leñera, pescador, pozo, fosa); cada nivel desbloquea su lista y una torre de vigía más, y deja crecer las casas (casa con el 3, de piedra con el 4). Uno por aldea, no se demuele. La mejora se pide desde su ficha (panel 9): las estrellas, las torres, lo que cumple con ✓ y lo que falta con ✗, el costo en el botón y los retratos de lo que desbloquea el que sigue. Lo bloqueado sale en el menú con el candado, su motivo y el número del nivel que pide (panel 10). Las sondas corren con todo desbloqueado (`Sites.unlock_all`, que Main prende con `GraphicsSettings.under_probe`) hasta que el jugador emulado aprenda a hacer y mejorar el ayuntamiento.
- **Sin carpas: mantas al raso.** Los del naufragio duermen al raso sobre su manta (el jergón de la curandera), en un lugar propio alrededor de cada carpa vieja (`CampPlanner.mantas`, hasta 18 por lugar, lejos de las pilas, el pozo y el centro; las que caen sobre un árbol o una roca se sacan, sin agrandar el claro de las carpas viejas, para no correr los ids de los árboles guardados); el reparto lo lleva `PeopleSim.manta_of` y al cargar el que ya está acostado se queda con la suya. Se acuestan en ronda alrededor del centro del campamento. Al raso se los ve y los lobos también: el abrigo es 2 (como la carpa) pero les pega la lluvia y el viento, dormir sin casa resta 10 de ánimo, y la alarma de los lobos los despierta. Para el descanso cuentan como antes los de la carpa (`Person.resting`). Sin ninguna casa, el refugio de la alarma y de la campana es su manta, a la vista: los lobos no salen de su territorio.
- **La torre de vigía** (`Watchtower`): un vigía con arco y flechas (los de la arquería, que pasó al nivel 1 con la torre) sube al puesto del modelo y le tira a todo lobo o jabalí a 30 m o menos, con un poco más de puntería que el cazador; de a turnos cortos, como el mercader, para que el hambre, la sed, el frío y el sueño lo bajen. Arriba no lo alcanzan (`Person.out_of_reach`), y ni la alarma ni la campana lo bajan. Lo que mata queda para la cabaña del cazador más cerca. En el menú, en Defensa, con su retrato; en la ventana de oficios, "Vigías".
- El revisor encontró ocho cosas y todas se arreglaron: el vigía bajaba con la alarma y la campana, los del raso no recibían la alarma, la huida a una carpa que ya no existe, el reparto de mantas al cargar, hacia dónde mira el que duerme y el tiro a medias al cargar, el borde del campamento, un comentario fuera de lugar.
- **El arte** (paneles 1–5, 7, 10 y 11 de la referencia): `tools/blender/salmar_ayuntamiento.py` arma los cinco niveles y la obra a medio hacer (`ayuntamiento_1..5.glb`, `armazon_ayuntamiento.glb`), todos en la misma planta de 6,4 × 4,2 m (se mejora en el lugar) y con menos de 3.000 triángulos; del 3 al 5 la puerta va en la pared larga del frente (con la planta fija, un hastial al frente no entraba). Al subir de nivel la vista cambia el modelo, como la casa. Ícono del nivel 3 (panel 11), un medallón por nivel para la ficha y el retrato de la casa comunal en el menú (`salmar_iconos.py ayuntamiento` y `tarjeta:ayuntamiento`).
- Pruebas: `test_ayuntamiento`, `test_torre_vigia`, `test_campamento` (las mantas), y las viejas que esperaban la carpa pasaron al raso; sonda `sonda_torre` (30, con fotos: el menú con candados, las mantas, las dos chozas que pide la casa comunal, su obra a medio hacer, el vigía arriba, la ficha y los cinco niveles en el juego).
- La segunda revisión (el núcleo del ayuntamiento, la ficha y las mantas en la vista) encontró que la casa ofrecía crecer aunque el ayuntamiento no la dejaba (ahora la ficha dice "✗ Pide el ayuntamiento de nivel 3" y el aviso espera a que se pueda), los textos de la mejora que decían "casa", que al terminar la casa comunal no se avisaba lo que desbloquea, y el equipo del naufragio que no probaba la arquería si la cabaña no lo recibía. Arreglado. La casa comunal pide de verdad 2 chozas con gente (`Sites.town_people`); el claro de las carpas viejas no se agrandó (los ids de los árboles guardados no se corren) y las mantas que caen sobre un árbol se sacan (`CampPlanner.off_nodes`). Lo que cambia la simulación, en `docs/POR_MEDIR.md`.


### 5.58 El frío lejos de casa: volver a tiempo (9 de diciembre; la fase 15 de la auditoría de Gemini, decisiones del usuario)

Las muertes del invierno, una por una (`revision_gemini_fase_15.md`): casi todas eran gente que se helaba volviendo a su
casa con leña y comida adentro, por decisiones del aldeano, no por falta de recursos. Todas estas reglas son de decisión: no
se movió ningún número de equilibrio.
- **Vuelve con el calor justo** (R-08, opción B que eligió el usuario). La cuenta es una sola, `Decider.returns_from`:
  ¿le alcanza el calor para ir y volver a su refugio llegando con FREEZING? Usa la tasa de afuera caminando, con lo que
  lleva puesto, en línea recta. La usan tres cosas:
  - El corte (`PeopleSim._freezing`) lo manda a casa cuando ya no le alcanzaría, no recién con 15 de calor. A 150 m y
    −9 °C, 15 de calor era morir en el camino.
  - El peón no elige, de lo que pidió el jugador, lo que no le dejaría volver: hace lo de más cerca, o se queda. La obra
    lejana espera a que afloje el frío. No es un tope fijo: cambia con la helada y el abrigo. A −9 °C sin abrigo, saliendo
    con 90, llega a unos 66 m; con abrigo, a 96; a −3 °C con abrigo, a 178. Lo lejano no se hace en invierno: lo pagan la
    producción y el jugador, que lo arregla con abrigos o con casas cerca del trabajo.
  - El que tiene puesto lejos no va ese día, y el jugador lo ve en un aviso: "X no va al aserradero: con esta helada no
    llegaría a volver a su casa". Uno por edificio y por día, y solo cuando decide si ir: el que trabajó y vuelve porque
    se le acaba el calor no lo dispara.
  - Cuenta el camino entero: el acarreo y la piedra de un camino pasan por la pila. El leñador y la recolectora miran lo
    de su zona; el cazador, la presa; el peón, el cuerpo que va a enterrar.
  - Todavía no cuenta un rato de trabajo: al límite, llega y lo corta enseguida. Propuesta pendiente: exigir que le
    alcance para una hora de trabajo además de ir y volver.
- **Termina de comer o de tomar si llega** (R-01; el H13-08 de la fase 13). El corte no lo saca del camino a la pila o al
  pozo si le alcanza para llegar, terminar (agarrar, comer o tomar, quieto) y volver a su refugio con algo de calor.
  Incluye la despensa de su casa y el puesto.
- **La casa sin leña que calienta no es inútil** (R-03). Entre 3 y 8 °C las paredes solas abrigan: abrigarse ahí no lo
  echa a la puerta. Pero sin fuego sube +2 por hora, así que el hambre o la sed fuertes le ganan, y el corte no interrumpe
  ese viaje.
- **Leña de lejos, solo con la casa en cero** (R-05). Con algo de leña en casa, la de más de 70 m no se busca con frío. Es
  lo único que el corte no interrumpe a mitad de camino.
- **En invierno nadie se muda de una casa con fuego a una sin leña** (R-04). Tampoco la familia, si alguno vive con fuego,
  salvo que otro duerma en la manta: la casa fría abriga más que la manta.
- **El resfriado hace cama en su casa caliente** (R-02) si el calor no le alcanza para ir a la curandera, esperar su
  rato a la mesa (hasta 4,5 h, al raso) y volver. Con helada fuerte eso es casi siempre: el resfrío no empeora y se cura
  solo, más lento. El herido va siempre.
- **La causa de muerte es el daño mayor** (R-09). Antes el orden fijo (hambre, sed, frío) anotaba "de sed" al que se heló.
- Pendientes de decidir: R-06 (sale de casa con 55 de calor; el 10-dic, con sed y el pozo cerca, sale con lo del viaje: 5.60), si la curandera atiende antes (la espera de 4,5 h es la
  de peor caso) y el margen de trabajo de arriba. Sin cubrir: el mercader y los bueyes (sus repartos no miran el frío).

### 5.59 Lo que guarda cada puesto, la pesca de invierno y los pedreros (9 de diciembre, decisiones del usuario después de jugar su primera partida; plan e investigación en docs/PLAN_COMIDA_PUESTOS.md)

- **Cada puesto guarda 24,** como el "Generic Storage Full" de Manor Lords.
  - Con su pila llena, su gente deja de trabajar y espera en el puesto hasta que se la lleven. La vacían el granero (la comida), el almacén (lo que guarda), la despensa, el mercado, los peones que la llevan a una obra y el que come ahí.
  - Es el mismo número (`Crafts.FULL`) que ya tenían los talleres, la carbonera y los corrales. Ahora también lo tienen el leñador, la recolectora, el pescador, el cazador, la salina y el saladero (`PeopleBalance.CAPPED_JOBS`).
  - La leñera no: ya la para su meta de leña para el invierno (13 por casa más 6), y con 24 en su pila no llegaba a esa reserva (el revisor).
  - El cazador no sale a cazar, pero carnea lo que ya cazó. La granja no tiene tope: la cosecha no espera.
  - **El aviso:** una vez por edificio, y vuelve a avisar recién si la pila bajó a la mitad (con el 90 %, cada viaje del granero, que se lleva 6, lo rearmaba). Dice "lleno" o "llena" según el edificio, que no hace más hasta que se la lleven, y quién la vacía: "un granero cerca", "un almacén cerca" o "cuando alguien la usa".
- **En invierno sale un tercio del pescado:** cada pesca da 1 en vez de 3 y tarda lo mismo que en verano (`FISH_WINTER_N`, `Harvest.take`). Antes tardaba 1,35 veces más. Tardar el triple dejaba al pescador 3 a 5 horas sentado al frío por pesca, y el corte del frío lo cortaba (el revisor). El lago se hiela, el mar no.
- **Pedreros:**
  - 6 grupos de 5 a 8 rocas en el pasto; el primero, entre el claro del campamento y 150 m. Cada roca sigue dando 1 piedra.
  - Llevan su propio azar, así el resto de la isla queda igual.
  - **Solo en partidas nuevas:** el reparto de la vegetación tiene versión (`VegetationPlanner.VERSION` 2, guardada en `mundo.vegetacion`). Una partida de antes se rearma con la 1, sin pedreros, porque lo cosechado se guarda por número y las rocas nuevas lo correrían.
- **Lo que el usuario descartó:** cocinar el pescado y la carne. Se comen como están, como en Manor Lords.

### 5.60 La tanda de los 21 detalles: almacenes, carteles, avisos y reglas (10 de diciembre; el usuario: "Sí, arrancá")

Cinco partes trabajadas en paralelo (A almacenes, B intemperie, C carteles y producción, D reglas, E información), juntadas a mano y revisadas por dos revisores independientes. Los números marcados PROPUESTO los decide el usuario. Reemplaza en parte el diseño de la 5.35.

**Almacenamiento (A y B)**
- **Qué guarda cada uno:** la ficha del almacén, del granero y del depósito tiene un interruptor por cosa (`no_guarda`, `Storage.accepts`). Lo apagado no se lleva ahí.
- **El depósito tiene gente:** 2 acopiadores para troncos y piedra.
  - Sus puestos se llenan los últimos (`Jobs.LAST`) y no tiene tope.
  - Sin nada que traer, ayudan como peones (`store_idle_helps`).
  - Lo cosechado le llega solo aunque no tenga gente: por eso nunca muestra "lleno" ni "sin gente".
- **Más grandes por mejora:** el tope pasa de 200 a 400 (`Storage.BIG_CAP`) con una obra de 80 s. El granero pide 6 tablones y 4 piedras; el almacén, 8 tablones y 4 piedras. PROPUESTO.
- **Todo tiene dónde guardarse:** 12 cosas que no tenían lugar.
  - El granero suma huevos, leche, grano, harina, hierbas y gavilla.
  - El almacén suma sal, lino, arcilla, mineral, arcos y flechas.
- **A la intemperie:** 13 cosas que no son comida se mojan en una pila sin techo cuando llueve (`PeopleBalance.EXPOSED`: tablones, piel, abrigo, tela, ropa, zapatos, lino, harina, sal, hierbas, arco, flechas y carbón).
  - Con la pila del todo mojada se pierde la mitad cada 10 días (`EXPOSED_HALF_DAYS`, PROPUESTO).
  - El aviso del día dice qué se mojó y si lo guarda el granero o el almacén.
  - Medido: llueve poco (0,3 a 0,6 días mojados por invierno), así que casi no se nota.
- **El radio de acarreo a la vista:** al ubicar un almacén o un granero se ven sus anillos: 130 m para lo que se acarrea y, en el granero, 80 m para lo que se pudre.

**Carteles y producción (C)**
- **Un cartel sobre el edificio con un problema** (`SiteStatus`), uno solo, por prioridad: lleno, no llegan, sin gente, sin insumo, parado.
  - Se recalcula cada segundo de tiempo real, también en pausa. De hora en hora llegaba tarde: con la pausa puesta se sumaba un pescador y "sin gente" seguía ahí (el revisor).
  - "Sin insumo" mira la receta elegida, no todas.
  - Un puesto vacío muestra "sin gente" aunque el jugador haya puesto el cupo en 0, como en Manor Lords y Farthest Frontier. El revisor sospechó que molestaba; se decidió seguir a los juegos de referencia.
  - La ficha lo dice en palabras (`SiteStatus.words`). Para el almacén y el granero lleno dice "Lleno: hacé otro o mejoralo", porque nadie se lo lleva.
  - Íconos provisorios: "no llegan" (`icon_warning`) y "sin insumo" (`icon_sack`). Falta arte propio.
- **Cuánto produjo cada edificio** (`SiteOutput`, sección "produccion" del guardado): esta estación y la anterior.
  - Cuenta solo lo que deja en su pila **su gente**. El peón que cosechó lo marcado con H y lo dejó en la pila del leñador no suma como si lo hubiera talado el leñador (el revisor).
  - La granja cuenta el grano y no también la gavilla de la que sale (`STEP_KINDS`).
  - Lo cargado de una partida, lo devuelto y lo movido por una demolición no cuentan.

**Avisos e información (E)**
- Un clic en "ver »" de un aviso lleva la cámara adonde pasó (`Events.say(texto, tipo, lugar)`). El lugar es el del momento: un enfermo que caminó desde entonces ya no está ahí.
- El historial guarda los últimos 60 avisos y junta un aviso repetido con el anterior. No se guarda con la partida.
- En la barra de arriba: "El invierno llega en N días" y una insignia cuando hay pocos peones.
- En la ficha del aldeano, qué le suma y qué le resta al ánimo.
- La lista de la gente (F2 o el botón Gente).
- ◀ ▶ en la ficha de un edificio, para pasar al anterior o al siguiente del mismo tipo. Se actualiza si se hace o se demuele otro con la ficha abierta.
- La ayuda de teclas, en el menú de pausa.

**Reglas (D)**
- **Elegir la receta** (`Crafts.choices`, guardada en `receta`):
  - el ahumadero hace carne o pescado ahumado;
  - la arquería, flechas o arcos;
  - el corral de cabras, solo leche o también queso.

  Sin elegir ("automático") hace todas, como antes.
- **El que espera en su puesto ayuda como peón todo el año** (`wait_help`): el taller sin insumo, el corral con la pila de leche llena y el pescador con la pesca agotada.
- **La pesca se agota:** 20 peces por lugar y vuelven 2 por día (`FISH_STOCK`, `FISH_REGEN_DAY`, PROPUESTOS). Baja bastante lo que da un pescador: para que siga rindiendo hace falta otro lugar de pesca.
- **Reserva para las obras:** un taller no usa lo que necesita una obra que espera material (`Decider.works_need`).
  - No cuentan las obras que nadie va a abastecer: las bloqueadas y las que están junto a lobos, como en `Sites.next_haul`.
  - Si no, una obra junto a una guarida dejaba parado al aserradero (el revisor).

**Lo de a mano antes de volver (el arreglo que pidieron las aldeas)**
- **Lo que pasó:** con la tanda, la 314 y la 4242 tuvieron 7 muertes que antes no tenían, todas reglas vigiladas rotas: de sed "con el pozo a mano" y de hambre "con raciones en las pilas".
  - La búsqueda por partes señaló a `wait_help`: cambia la historia de la aldea y destapa dos huecos de las reglas del frío.
  - Lo mostró la traza de Fermina (4242, días 24 y 25): resfriada, llegada por mar en invierno, vivía a 160 m de la comida.
- **Hueco 1, en la pila:** se sentó a comer con el agua en 9. Como ni saliendo ya llegaba a casa con calor, "volver a tiempo" (`far_cold`, 1,4) le cortó la comida, y caminó 9 horas sin comer ni tomar.
  - **Ahora:** si lo que le falta con hambre o sed fuertes está a 25 m o menos (`AT_HAND_M`) y le alcanza el calor para llegar y terminar con 15 (`Decider.meal_fits`), primero eso: son minutos contra horas (`Decider.at_hand_first`).
  - El asiento se cuenta por lo más lejos que puede quedar (`seat_slack`: la ronda del campamento, si la pila es de ahí).
  - El paso lleva la marca `a_mano` y el corte del frío exime solo esos pasos, si todavía le alcanza (`PeopleSim._meal_at_hand`). Así no se corta y vuelve a elegir.
  - Helado (bajo 15), como siempre: primero calentarse.
- **Hueco 2, junto a su fuego:** con sed y sin agua en la casa, salía recién con 55 de calor. El pozo estaba a 8 m de su puerta, y se murió de sed calentándose: "abrigarse" no se corta por sed.
  - **Ahora:** sale con el calor que pide el viaje al pozo y de vuelta, con 55 de techo (`PeopleSim._warmth_to_go_out`).
  - A −3 °C, con el pozo a 8 m, son unos 26 de calor: 16 m a pie y el balde son 0,7 horas de juego afuera.
  - Con el pozo lejos o con mucho frío, sigue en 55. El hambre sin comida en la casa no cambió.
- **El revisor de este arreglo** encontró que la primera versión empeoraba la vida a −10 °C con 17 a 40 de calor: iba a la pila, se helaba antes de comer, la cortaban y volvía más fría. Además eximía cualquier plan de comer y medía el asiento distinto que el corte.
  - De ahí salieron `meal_fits`, la marca `a_mano` y `seat_slack`.
  - La re-revisión dio igual o mejor que sin el arreglo en todos los casos, salvo una franja angosta: a −3 °C con calor entre 35,2 y 35,4 cruzaba los 30 en el camino, caminaba más lento (`COLD_SPEED`) y la cortaban. Ahora `meal_fits` cuenta ya la velocidad con frío si tiene 30 o más.
  - **Come lo justo:** la cortan en cuanto el hambre o la sed pasan de 25, o sea después de una ración o de un trago. Lo que agarró de más vuelve a la pila. No come hasta llenarse (la regla del 6-dic) porque cada ración son 0,8 horas más de frío antes de un viaje que ya llega helado. Queda a decisión del usuario.
  - Queda menor: `_warmth_to_go_out` cuenta la línea recta, así que vuelve a la puerta con 11 a 14 de calor, no con 15. Afuera nunca baja de 0, porque lo cubre `_meal_before_freezing`.
- **Las pruebas:** seis en `test_revision_fase15` y la de `test_invierno_enfermo` actualizada. Las mutaciones caen.
- **Lo que quedó:** con el arreglo, las 4 aldeas dieron 127 personas y 18 muertes (antes 131 y 15). Las de sed bajaron de 6 a 2, pero las de hambre subieron de 2 a 7. Casi todas salen de la "casa del pescador" que hacía el jugador emulado, a 96–217 m del granero, ocupada por recién llegados que no pescan.
  - **Decisión del usuario (10-dic, "camino 2"):** una casa así es problema del jugador, como lo decidido el 7-dic, así que el juego no reparte las casas por cercanía.
  - El jugador emulado ya no la hace: `partida_emulada.gd`, `casapesca=aldea` la vuelve a hacer.
  - Medirlo queda en POR_MEDIR, junto con lo próximo.

**Las revisiones**
- **El revisor 1 (reglas y almacenes)** encontró:
  - el depósito siempre "lleno" (0 ≥ 0);
  - "sin insumo" que ignoraba la receta elegida;
  - la reserva que contaba obras bloqueadas;
  - el pescador sin peces y el corral con leche que no ayudaban;
  - el aviso de lo mojado que solo nombraba el almacén;
  - un comentario corrido.
- **El revisor 2 (interfaz)** encontró:
  - el cartel sin palabras;
  - la producción contada de más;
  - el cartel que llegaba tarde;
  - los ◀ ▶ que no se actualizaban.
- Cada arreglo tiene su prueba, y se comprobó que la prueba cae si el arreglo se deshace (`test_tanda_estado`, `test_tanda_reglas`).
- **Las sondas del mercado y de la curandera** se rompieron con los pedreros de la 5.59, y no por la tanda. Los pedreros suman nodos al `Harvest` y el azar de la aldea se desfasa en pocas horas.
  - **Mercado:** a las 16 h justas el pescadero acababa de vaciar su puesto para repartir. La sonda ahora mira si el puesto llegó a tener pescado.
  - **Curandera:** el herido llegó a la cama cuando a ella le apuraban el hambre y el sueño, y lo curó tarde. Ahora la sonda le llena las necesidades antes, porque lo que prueba es la cama.
  - **Queda como comportamiento:** la curandera come y duerme antes de curar a un herido en su cama, y si tarda más que las 8 horas de reposo, el herido se levanta sin curar.

### 5.61 Los modelos de Gemini: aldeanos, herramientas, animales y edificios (lotes 2 a 9) (10 de diciembre; el usuario: "quiero que se vean tal cual las hizo Gemini")

Gemini rehízo los modelos en Blender y los entrega por lotes (contrato en `docs/CONTRATO_GEMINI.md`). Los lotes 0 y 1 (la
casa y las viviendas) los descartó el usuario: hay que rediseñarlos.

- **Lote 2A, los 6 aldeanos:** con 28 animaciones cada uno. Tienen el mismo esqueleto y las mismas posiciones de reposo,
  un hueso por vértice y los mismos materiales que se tiñen.
  - Gemini rehízo también las 19 de siempre (dijo "intactas", y lo eran respecto de su versión anterior, no del juego).
    Con sus herramientas se ven como en sus GIF, así que entran como las hizo.
- **Lote 2B, las 18 herramientas:** en `assets/props/herramientas/`. Las ubica `ToolHold` (el último modificador del
  esqueleto) con la regla de agarre de Gemini (`ToolGrips.GRIPS`).
  - La regla se arma con las manos, el antebrazo y el adelante del cuerpo, y se recalcula en cada cuadro.
  - Cada regla dice para qué gestos sirve (`anims`). Con otro gesto, o con lo que Gemini no hizo (el mayal), va la de
    antes, la que el juego arma por código.
  - La caña lleva el sedal desde su punta.
- **Las animaciones nuevas, conectadas:**
  - martillar (`Building_6`) al construir, `curar` al curar y `mesa_trabajo` al carnear y salar;
  - `duelo` junto a la tumba;
  - `dormir` en el suelo y en la manta, y `caido` (el cuerpo va derecho y la animación lo acuesta);
  - `cargado_herido`, apoyado en el cuello del que lo rescata y girado 90°;
  - `caminar_cargado`, con lo del hombro donde lo puso Gemini y sujetado con la mano;
  - `empujar_carretilla`, con la carretilla a 1,38 m;
  - `calentarse` afuera.
  - Si un modelo no trae alguna, va la de antes (`FALLBACK`, por modelo).
- **El golpe** (astillas y el polvo de la obra) lo mide el juego al cargar el modelo (`AnimProbe.hit_phase`): con el
  talar de Gemini, 0,475; con su martillar, 0,425.
- **Lotes 5 a 9, los edificios:** 57 modelos, entre ellos:
  - el ayuntamiento en sus 5 niveles, la campana, la empalizada, el portón y la torre;
  - la producción, los talleres, la industria y los corrales;
  - el mercado, el cementerio, el muelle, la guarida, el revolcadero y la ruina del faro.

  Cada uno conserva todos los nodos con nombre que el código busca (`Puesto`, `Escalera`, `Hoja_izq`/`Hoja_der`,
  `Campana`/`Soga`/`Toca`, los `Nivel_*` y el `Andamio` de los puestos, las etapas de la carbonera, la mina, la tumba y
  la fosa), a menos de 5 cm de donde estaban. Tienen la misma planta y de 3 a 5 veces más detalle; el ayuntamiento suma
  una `Luz`, que el juego deja apagada (solo prende la de las casas). Se compararon modelo por modelo con
  `sonda_modelo` (antes y después) y en la aldea entera con `sonda_vitrina`. Cambios de estilo de Gemini: la torre es
  más alta (el vigía sigue a 4 m), el revolcadero perdió el tronco caído y el muelle se ve recién sobre el agua.
- **Lotes 3 y 4, los animales:** lobo, jabalí, buey, cabra, ciervo, cierva y gallina. Tienen los mismos esqueletos y las
  mismas animaciones con retoques (sobre todo el paso). El lobo y el jabalí suman `sentado` y `sentarse`, que el juego
  todavía no usa. Siguen los materiales que tiñe el corral (`Pluma` y `Pelaje`).
- **Cómo se verificó:**
  - `sonda_gemini` repite cada GIF de Gemini en el juego, con los mismos modelos, giros, fase y herramienta, para
    ponerlo al lado de su cuadro;
  - las sondas de cada oficio en el juego de verdad;
  - un revisor independiente, cuyos 8 hallazgos están arreglados: el herido enterrado de lejos, el cuello alto, el
    mercader y el buey "cargados", las habas con nabo, la pala en el aire, la caña del cuerpo reusado y el hombro que
    giraba con la clavícula;
  - la suite y el lote de cierre (sin cambios en las fotos de regresión, 84 FPS).
- **Para más adelante (decisión del usuario, 10-dic):** 5 de las 28 animaciones no se conectaron porque el juego no tiene ese momento:
  - `Run_5`, correr al huir;
  - `Dead_1`, caer al morir;
  - `shot_arrow`, el cazador sigue con su propio sistema de poses (`Archer`);
  - `tajo` y `estocada`, al pelear se usa el golpe de talar.
- **Queda menor:** `cargado_herido` (1 s) no sigue el paso del que lo carga, así que el rebote no coincide.
  `BoneBake` hornea 23 animaciones en vez de 14 (de 5,8 a 9,3 MB de texturas, los 6 modelos).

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
