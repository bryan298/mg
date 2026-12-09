# La auditoría de Gemini, por fases (8-dic)

Gemini revisó el commit `e4bd538` y encontró 10 errores reales sin inventar ninguno (`revision_gemini.md`, todos
arreglados el 8-dic). Este documento es el plan para que siga auditando todo, de lo básico (el aldeano) a lo demás.
Una fase por vez: el informe vuelve, Claude verifica cada hallazgo contra el código (con una prueba cuando hace falta),
arregla lo real y recién ahí va la fase siguiente.

**Cómo pedirle una fase (lo que pega el usuario):**

```text
Leé docs/AUDITORIA_GEMINI.md entero y hacé la FASE N. Seguí las reglas de la sección 0 al pie de la letra.
```

---

## 0. Las reglas (valen para todas las fases)

1. **SOLO LECTURA.** No edites, no crees ni borres archivos del proyecto, no hagas commit ni push, no cambies de rama.
   La única excepción es el informe de la fase: `revision_gemini_fase_N.md` en la raíz del repo.
2. **Antes de opinar, leé:** `CLAUDE.md`, `docs/ARQUITECTURA.md` y, de `docs/ALDEANOS.md`, las secciones que nombre la fase.
3. **Es Godot 4.7.2 y GDScript 2.0.** No supongas APIs de Godot 3 (yield, KinematicBody, onready sin @…). Si no sabés
   si una función existe, buscala en el repo o decilo.
4. **Cada hallazgo cita archivo:línea y copia el código exacto.** Si no podés citar el código, no es un hallazgo.
5. **"Seguro" solo si podés citar la causa Y el efecto** (dónde falla y por dónde llega el caso). Si falta un eslabón, es
   "sospecha". "No encontré nada" es una respuesta válida: preferimos 3 hallazgos reales a 20 dudosos.
6. **Nada de lo que ya está en `revision_gemini.md`** (arreglado). Si encontrás un pariente de alguno, sí.
7. **Si podés correr Godot,** podés correr las pruebas y las sondas que ya existen
   (`SALMAR_TMP=/tmp/salmar_gemini tools/pruebas.sh <filtro>`), pero sin agregar archivos al repo: la prueba nueva la
   escribe Claude al verificar.
8. **El formato de cada hallazgo:**
   - título corto;
   - archivo:línea y el código citado;
   - qué falla, con un escenario concreto (qué hace el jugador o qué pasa en la aldea, y qué sale mal);
   - seguro / sospecha;
   - gravedad: **alta** (mata gente, traba la aldea, pierde la partida), **media** (algo no funciona como dice),
     **baja** (se ve mal, texto, rendimiento menor);
   - la clase de error (de la lista de abajo, u otra si es nueva);
   - cómo se comprobaría: una prueba GUT o una sonda que lo muestre.
9. **Al final del informe:** lo que revisaste y estaba bien (para saber qué quedó cubierto).

### Las clases de error que ya aparecieron (buscá sus parientes)

- **Bucle de decisión:** un paso termina en el acto y la decisión vuelve a elegir lo mismo, en cada cuadro (el vigía
  con la torre en demolición). Mirá los pasos que hacen `_next(p)` sin avanzar el tiempo y si `Decider` los vuelve a
  elegir.
- **No se llega:** un destino al que el camino no llega. ¿El paso queda de lado (`_unreachable_work`) o se hace igual
  desde lejos? (el vigía subía a la torre a 12 m de la escalera). Revisá cada paso de trabajo que termina en un lugar.
- **Predicado equivocado:** `hidden()`, `resting()`, `out_of_reach()`, `walking`, `fallen`, `carried_by` e `in_cradle`
  significan cosas distintas desde que no hay carpas. Un lugar que usa uno por otro deja a alguien visible para un
  animal pero sordo a su aviso (el gruñido del jabalí), o alcanzable donde no debería.
- **Estado que no se guarda:** lo que vive solo en memoria (`PeopleSim` no tiene `save_state`; hay `restore_*` que lo
  rearman) y se pierde al cargar (las mantas).
- **Resto de algo que ya no existe:** código que todavía usa lo que se sacó (las carpas en `_bed_near`).
- **Dato con dos nombres:** un archivo que se busca con un nombre y existe con otro (el fantasma del ayuntamiento,
  el medallón de la torre).
- **Ficha o texto que miente:** la interfaz dice algo que no pasa, o falta decir lo que pasa.
- **Ventana entre pensar y actuar:** algo que se revisa cada tanto (THINK_S) y otra cosa que actúa en cada cuadro sin
  revisarlo (el colmillo del jabalí).
- **Doc que contradice al código** (`docs/*.md` y los comentarios `##`).
- **Tiempo que se pierde:** un camino de la simulación que no cuenta parte del tiempo (lejos de la cámara, el tiempo
  caminado no gastaba las necesidades). Buscá todo lo que reparte `delta` y fijate que cada segundo cuente una vez.
- **Texto usado como dato:** decidir por lo que dice un texto para el jugador (`que.begins_with("guarda leña")`): el día
  que el texto cambia (carbón) la regla se rompe. Buscá `begins_with(` y `contains(` sobre textos de pasos.
- **Espera sin salida:** un paso que se rebobina o espera mientras dure algo externo (lobos cerca) sin salida por hambre,
  sed o tiempo máximo.
- **Puntajes cruzados:** un puntaje fijo (0,95, 0,97…) o un "le gana por 0,05" que en algún rango de las necesidades le
  gana a lo que un comentario dice que no; y un plan que no se corta (`URGENT_KEEP`, `_bringing_home`) elegido así.


---

## 0b. Cuando el usuario pide que también ARREGLES (no solo revisar)

Las reglas de la sección 0 siguen valiendo, salvo la 1. Además:

1. **Una rama propia:** `git checkout -b gemini/arreglos-fases-N-M` desde `reinicio` actualizada. Nunca commitees en
   `reinicio` ni hagas push: el usuario y Claude lo revisan y lo juntan.
2. **Verificá antes de arreglar:** releé cada hallazgo contra el código de AHORA. Desde que escribiste el informe se
   arreglaron las fases 1 a 6 y algunos pueden estar resueltos o tener otra forma. Lo que no sea real o ya esté resuelto
   no se toca; decilo.
3. **Una prueba GUT por arreglo**, que falle con el código viejo y pase con el nuevo (`test/unit/test_revision_faseN.gd`).
   Antes de terminar: `tools/pruebas.sh` entero, todas en verde, y las sondas del área
   (`tools/sondas/sondas_fijo.sh <sonda>`, sin fallas nuevas).
4. **No facilites el juego:** si un arreglo hace al juego más fácil (más horas sin lobos, comida que no se pudre, avisos
   que resuelven por el jugador), no lo hagas o preguntá. Las decisiones de diseño son del usuario: si un hallazgo pide
   una, describila con opciones y no la tomes.
5. **Los cambios grandes que ya hay, a usar y no a duplicar:**
   - el veto por persona (`PeopleSim._veto_for` / `vetoed`: "o<obra>", "h<caído>", "p<pila>", "c<presa>");
   - la marca `lejos` y `_far_step`;
   - `world_changed()`;
   - `Plan._keep_extras`: si agregás un campo a un paso, agregalo ahí también o se pierde al cargar.
6. **El estilo del repo:**
   - comentarios en español, con el porqué;
   - un `#` a mitad de línea en GDScript se come lo que sigue;
   - un patrón de `match` no puede partirse en dos líneas;
   - nada de APIs de Godot 3.
7. **Commits:** uno por fase, con un mensaje que diga qué y por qué. Anotá lo hecho en `SALMAR_DEVLOG.md`, en una entrada
   "Las fases N a M de la auditoría, arregladas por Gemini", y lo que cambia la simulación en `docs/POR_MEDIR.md`.
8. **Al terminar, un informe** `arreglos_gemini_fases_N_M.md` con, por hallazgo: real o no, qué cambiaste
   (archivo:línea), la prueba y los resultados de las pruebas y las sondas.

---

## FASE 1. El aldeano: la vida básica

**Qué:** comer, beber, dormir, abrigarse, el ánimo, la salud, y cómo decide qué hacer.
**Archivos:** `src/people/person.gd`, `needs.gd`, `mood.gd`, `plan.gd`, `decider.gd`, `people_balance.gd`, y en
`people_sim.gd` cómo avanza cada paso del plan (`_decide`, los `match` de los pasos, `_next`, `interrupt`).
**Leé de ALDEANOS.md:** la tabla de la sección 5 y los pasos 5.1 (las necesidades), 5.8 y 5.9 (la despensa y el agua
en casa), 5.12 (el primer invierno), 5.20 (el ánimo) y 5.55 (calentarse junto al fuego).
**Preguntas:**
- ¿Hay necesidades que bajan y ningún plan las sube en algún caso (sin casa, de noche, en invierno, herido, viejo,
  niño)? ¿Alguien puede morir de hambre o de sed con comida o agua a mano? (Hay un caso abierto: Delfina, semilla 1234,
  murió de hambre con 1945 raciones en las pilas; ver `docs/POR_MEDIR.md`.)
- ¿Algún paso puede no terminar nunca (espera sin tope, un camino que se pide y nunca llega)?
- ¿Algún paso termina en el acto y lo vuelven a elegir (bucle de decisión)?
- ¿Los puntajes de `Decider` pueden empatar o dar un orden que deja a alguien haciendo lo menos urgente?
- Un niño o un anciano: ¿hacen algo que no deberían (trabajos, cargar)?

## FASE 2. Los predicados y los cambios de estado

**Qué:** cada uso de `hidden()`, `resting()`, `out_of_reach()`, `walking`, `fallen`, `carried_by` e `in_cradle` en
todo `src/`.
**Preguntas:** para cada lugar donde se usan, ¿es el que corresponde? Hacé una tabla: el archivo:línea, cuál usa, cuál
debería usar y por qué. Los casos que importan son quién ve a quién (lobo, jabalí, alarma, campana) y quién puede tocar
o lastimar a quién.

## FASE 3. Llegar y no llegar

**Qué:** caminos, destinos y lo que pasa cuando no se llega.
**Archivos:** `src/nav/*`, en `people_sim.gd` `_on_path`, `_unreachable_work` y `_fail`, y `src/work/sites.gd`
(`mark_unreachable`, `blocked`).
**Preguntas:**
- Para cada paso de un plan que termina en un lugar, ¿qué pasa si el camino no llega? ¿Queda de lado, o lo hace desde
  lejos? Hacé la lista de pasos y la respuesta de cada uno.
- ¿Algo que queda "de lado un rato" vuelve alguna vez? ¿Puede quedar de lado para siempre?
- ¿Un camino viejo sigue sirviendo si cambió el mundo (una empalizada nueva, una obra encima, un árbol talado)?

## FASE 4. Guardar y cargar

**Qué:** todo lo que tiene estado.
**Archivos:** `src/core/save_*.gd`, `src/main/main.gd` (lo que se anota con `partidas.add` y los `restore_*`), y cada
`save_state` / `load_state` de `src/`.
**Preguntas:**
- Para cada variable de estado de `PeopleSim`, `WildlifeRun`, `OxenRun`, `Sites`, `Stocks`, `Market` y las demás:
  ¿se guarda, se rearma al cargar o se pierde? Hacé una tabla. Lo que se pierde, ¿cambia algo que el jugador vea o que
  la aldea haga (como las mantas)?
- ¿Algún `load_state` confía en algo que todavía no se cargó (el orden de `partidas.add`)?
- Una partida guardada en la mitad de algo (una obra, una mejora, una demolición, un entierro, un rescate, una cacería,
  un buey cargado): ¿sigue bien al cargar?

## FASE 5. La economía: pilas, reservas y oficios

**Qué:** lo que se junta, se guarda, se reparte y se fabrica.
**Archivos:** `src/people/stocks.gd`, `src/work/storage.gd`, `market.gd`, `marketplace.gd`, `crafts.gd`, `farming.gd`,
`fields.gd`, `jobs.gd`, `limits.gd`, `homes.gd`, y `src/world/harvest.gd`.
**Leé de ALDEANOS.md:** los pasos del almacén, el granero, el mercado y los talleres.
**Preguntas:**
- Reservas: ¿algo se reserva y no se suelta nunca (alguien muere, cambia de plan, la obra se cancela o se demuele)?
- ¿Algo se puede contar dos veces o perderse (una pila que se borra con cosas adentro, dos que toman lo mismo)?
- El almacén y el granero, siempre juntos: ¿qué pasa con cada uno solo, lleno, demolido?
- ¿Por qué alguien podría pasar hambre con comida en las pilas? (Delfina, FASE 1.)

## FASE 6. Los peligros

**Qué:** lobos, jabalíes, ciervos, la caza, las peleas, las heridas, la enfermedad, la muerte y el entierro.
**Archivos:** `src/work/wildlife.gd`, `wildlife_run.gd`, `fight.gd`, `hunting.gd`, `archery.gd`, `watchtower.gd`,
`walls.gd`, `healing.gd`, `sickness.gd`, `cemetery.gd`; `src/people/deaths.gd`, `burials.gd`, `mourning.gd`; en
`people_sim.gd` la alarma, la campana, el rescate y `boar_gore`/`boar_grunt`.
**Preguntas:**
- Lo que hace un animal en cada cuadro contra lo que revisa cada tanto: ¿hay ventanas (clase de error)?
- ¿Alguien puede quedar herido y que nadie lo rescate nunca? ¿Un muerto sin enterrar para siempre?
- La empalizada y el portón: ¿un animal o una persona la cruza por algún lado?

## FASE 7. Obras: construir, mejorar, demoler

**Qué:** el ciclo de una obra, las casas y el ayuntamiento, los caminos, los bueyes y las carretillas.
**Archivos:** `src/work/sites.gd`, `demolition.gd`, `house_levels.gd`, `town_hall.gd`, `roads.gd`, `road_routes.gd`,
`oxen.gd`, `oxen_run.gd`, `barrows.gd`; `src/ui/build_tool.gd`.
**Preguntas:**
- Cada transición (puesta → con materiales → construyéndose → lista → mejorándose → demoliéndose → borrada, y cancelar
  en cada una): ¿qué pasa con los materiales, los peones, los que trabajan o viven ahí y sus reservas?
- ¿Se puede hacer desde la interfaz algo que las reglas no dejan (los candados del ayuntamiento, la huella, el agua)?

## FASE 8. Familias y población

**Qué:** nacer, crecer, emparejarse, llegar, irse, el duelo.
**Archivos:** `src/people/families.gd`, `families_run.gd`, `arrivals.gd`, `arrivals_run.gd`, `mourning.gd`,
`src/work/homes.gd`, y en `src/world` las cunas.
**Preguntas:** edades (un niño con puesto, un bebé fuera de la cuna), casas (mudanzas, una casa llena, demolida), y
que las cuentas (`src/work/ledger.gd`) anoten lo que pasa de verdad.

## FASE 9. La interfaz

**Qué:** fichas, menús, avisos y herramientas.
**Archivos:** `src/ui/*`.
**Preguntas:** cada texto que dice algo de la aldea, ¿es verdad en todos los casos? ¿Un botón deja hacer lo que no se
puede? ¿Un ícono, un retrato o un modelo que se busca con un nombre que no existe (buscá todos los `load(` y
`ResourceLoader.exists(` con nombres armados y fijate si los archivos existen para cada caso)?

## FASE 10. Rendimiento

**Qué:** lo que corre en cada cuadro, sobre todo a ×5 con mucha gente.
**Preguntas:** bucles sobre toda la gente adentro de otro bucle sobre toda la gente; caminos pedidos sin necesidad;
decisiones repetidas (bucle de decisión); señales que rearman algo pesado. Para cada uno, cuánto crece con 100 y 300
personas.

## FASE 11. Lo que dicen los docs contra lo que hace el código

**Qué:** `docs/ALDEANOS.md`, `docs/AYUNTAMIENTO.md`, `docs/ARQUITECTURA.md` y los comentarios `##` de las funciones.
**Preguntas:** cada afirmación concreta ("el que duerme al raso no…", "la casa pide…", "sale con 55…"): ¿el código la
cumple? Hacé la lista de las que no.

---

## Arte (aparte de las fases)

Los modelos 3D y las animaciones también se los podemos dar. Ahí NO es solo lectura: trabaja en su propia rama.

```text
Vas a trabajar en el arte de Salmar (Godot 4.7.2), rama `reinicio`. No tocás la lógica del juego.

Leé primero: CLAUDE.md, .claude/memoria/arte-nuevo.md (la guía de estilo y lo que ya está hecho) y las imágenes de docs/referencias/.

Reglas:
1. Solo podés tocar tools/blender/ y los archivos de assets/ de la pieza que trabajes. Nunca src/, test/, tools/sondas/ ni tools/contrato_modelo.py.
2. Los modelos los genera un script de tools/blender/: cambiás el script y regenerás el .glb con él. Nunca edites un .glb a mano.
3. Antes de entregar corré `python3 tools/contrato_modelo.py --cambiados` y pegá la salida. Con alguna FALLA el modelo no está terminado; si creés que la FALLA está mal, decímelo, no la esquives.
4. Estilo low-poly facetado "de bloques", con caras planas. Nada liso ni realista.
5. Trabajá en una rama `gemini/arte-<pieza>`. No commitees en `reinicio` ni hagas push.

Primer paso, sin cambiar nada: renderizá los edificios y decime cuáles 3 se apartan más de las referencias, con la foto y el porqué. Proponé cómo mejorar UNO y esperá mi OK.

Cuando lo hagas, entregá: render de antes y después desde la misma cámara y la salida del chequeo del contrato.
```
