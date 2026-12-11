# La auditoría de Gemini, por fases (8-dic)

Gemini revisó el commit `e4bd538` y encontró 10 errores reales sin inventar ninguno (`revision_gemini.md`, todos
arreglados el 8-dic). Este documento es el plan para que siga auditando todo, de lo básico (el aldeano) a lo demás.
Una fase por vez: el informe vuelve, Claude verifica cada hallazgo contra el código (con una prueba cuando hace falta),
arregla lo real y recién ahí va la fase siguiente.

**Cómo pedirle una fase (lo que pega el usuario):**

```text
Leé docs/AUDITORIA_GEMINI.md entero y hacé la FASE N. Seguí las reglas de la sección 0 al pie de la letra.
```

**Estado (9-dic, a la noche): la auditoría número 1 está cerrada.** Las 15 fases están hechas, verificadas contra el
código y arregladas. El detalle de cada una está en `SALMAR_DEVLOG.md` (8 y 9 de diciembre), y las decisiones de diseño
del invierno, en `docs/ALDEANOS.md` 5.58. Quedó afuera:
- el arte (la sección Arte, al final);
- E-02 a E-06 de la fase 15: dónde pone casas, pozos y leñeras el jugador emulado;
- dos decisiones del usuario: R-06 (sale de casa con 55 de calor) y la espera de la curandera.

Si se vuelve a auditar, es la número 2, sobre esta base. Las reglas de la sección 0 y las clases de error siguen valiendo.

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
- **Código que no corre:** líneas debajo de un `return`, o una función metida en medio de otra, que dejan las últimas
  líneas de la de afuera colgando de la nueva (`world_changed`, 8-dic). Godot lo compila sin quejarse.
- **Prueba que no prueba:** pasa con cualquier código porque mira la forma (`has_method`, que exista un campo, cuántas
  llamadas hubo) y no lo que pasa en la aldea; o una sonda con un chequeo que no puede dar falso.
- **Contador que baja:** el libro de cuentas resta "lo de ahora contra lo de antes" y descarta lo negativo; un contador
  que puede bajar (lo que hay hoy en las obras) tapa lo demás ese día.
- **Dos en el mismo cuadro:** dos personas deciden en el mismo cuadro y las dos toman lo mismo porque la reserva o la
  caché se actualiza después (el doble rescate).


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
9. **Lo que salió mal en las fases 7 a 10 (revisión del 8-dic), para no repetirlo:**
   - **Una función nueva va FUERA de la otra.** `_walk_touches_areas` quedó metida en medio de `world_changed`, y sus
     dos últimas líneas quedaron debajo del `return`: Godot lo compila y nunca corren. Después de insertar una función,
     releé la de arriba entera.
   - **La prueba mira lo que hace el juego, no la forma del código.** Contar llamadas, mirar que exista un índice o
     `has_method` no prueba el arreglo: rompé tu arreglo a propósito y la prueba tiene que caer.
   - **"Da lo mismo" se demuestra.** En una optimización, compará la versión vieja contra la nueva con muchos casos al
     azar (`git show <commit>:<ruta>`, sin `class_name`, cargada con `preload`). "Las mismas mudanzas" no era cierto:
     el desempate había cambiado.
   - **Un contador nuevo del libro de cuentas solo sube.** Si es "lo que hay hoy" en vez de "lo que pasó", al bajar
     tapa lo demás.
   - **Una regla más estricta también es una decisión de diseño:** una casa una familia entre familias, menos botes o
     dónde no se puede construir. Describila con opciones y no la tomes.
   - **Los textos que comparan contra la simulación usan lo que la simulación devuelve:** `"al lado"`, no `"cerca"`.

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

## FASE 12. ¿Las pruebas y las sondas prueban algo?

**Por qué:** el 8-dic las 77 sondas y las 1101 pruebas pasaron con seis errores adentro (líneas de `world_changed`
debajo de un `return`, el encierro con una choza en el hueco, el libro de cuentas al cancelar, la demolición frenada por
una presa, la nota del almacén y "Boyeros 2/0"). De las siete sondas que fallaban, seis medían mal. Y las pruebas de la
fase 10 seguían pasando con el arreglo roto a propósito. Si la red de pruebas tiene huecos, todo lo demás se apoya en
algo flojo.
**Qué:** `test/unit/*.gd`, `test/integration/`, `tools/sondas/sonda_*.gd` (con `reloj_sonda.gd`), `tools/pruebas.sh` y
`tools/sondas/sondas_fijo.sh`.
**Excepción a la regla 1, solo en esta fase:** para comprobar si una prueba cae podés romper código en una COPIA fuera del
repo (`cp -Rc . /tmp/gemini_copia/repo` y trabajar ahí, con `SALMAR_TMP=/tmp/gemini_copia`). Nunca en el repo.
**Preguntas:**
1. **Pruebas que pasan con cualquier código:** las que miran la forma (`has_method`, `"x" in obj`, `is Array`, que exista
   un índice), cuentan llamadas, comparan algo consigo mismo o contra lo que la misma prueba fijó; las que se saltean
   (`if not has_method(...): return`); las que no tienen `assert`; las de tolerancia que acepta todo (pedir menos de
   700 px cuando la pantalla mide 720). Para cada una: qué debería comprobar en su lugar.
2. **Chequeos de sondas que nunca pueden fallar:** `_check(..., true)`; un `or` que siempre da verdadero; `all()` sobre
   una lista vacía (da verdadero); chequear lo que la misma sonda forzó a mano; una espera que se corta por tiempo y
   chequea igual; una sonda que termina (`quit()`, TIMEOUT) antes de llegar a sus chequeos sin contarlo como falla.
2b. **Pruebas que a veces fallan:** el 8-dic `test_una_caza_entera` (test_caza) y `test_la_gente_no_atraviesa_el_muro`
   (test_muros) fallaron 3 veces en 10 corridas de la suite, sin cambios entre una y otra. Sospecha: `Person.rng` es un
   `RandomNumberGenerator.new()` sin semilla (`src/people/person.gd`), y las pruebas que arman gente con `Person.new()`
   tiran otros tiros en cada corrida. Buscá todas las que dependen de eso (o de otro azar sin semilla) y decí cuáles.
3. **Lo que ninguna prueba toca:** las funciones de `src/` que ninguna prueba ni sonda ejercita. Primero las de la
   simulación (`people_sim.gd`, los casos del `match` de los pasos, `decider.gd`, `sites.gd`, `stocks.gd`, `main.gd`), con
   el riesgo de cada una.
4. **Mutación:** elegí 10 arreglos del `SALMAR_DEVLOG.md` (de las fases 1 a 10 de la auditoría). En la copia, deshacé cada
   uno y corré las pruebas: ¿cae alguna? Tabla: arreglo, ¿cae?, qué prueba. Los que no hacen caer nada son huecos.
**El informe:** además de los hallazgos, la tabla de mutación y la lista de funciones sin prueba, ordenadas por riesgo.

## FASE 13. Los puntajes del aldeano, cruzados

**Por qué:** ya pasó que tres tareas le ganaban a traer leña con frío, y sigue abierto el caso de Delfina: murió de
hambre con 1945 raciones en las pilas.
**Qué:** `src/people/decider.gd` (cada `*_score` y el orden en que se prueban), `people_balance.gd` (las constantes),
`needs.gd`, y en `people_sim.gd` `_decide`, `_urgent`, `URGENT_KEEP` y `_keeps`.
**Leé de ALDEANOS.md:** 5.1, 5.12, 5.20, 5.55 y lo que diga de prioridades.
**Preguntas:**
1. **Una tabla de quién le gana a quién:** filas = situaciones (hambre a 20, sed a 15, frío con calor a 25 en invierno a
   −3 °C, cansancio, herido, enfermo, de noche, lobos cerca, invierno sin leña en casa, un caído cerca); columnas = las
   tareas que se ofrecen ahí, con su puntaje calculado con los números del código. Referencias: traer leña con frío
   (`Decider.firewood_score(3, −3)` ≈ 0,557) y esperar en el puesto (0,42).
2. **Inversiones:** una tarea que no salva la vida le gana a una necesidad que mata (comer, beber, abrigarse, curarse,
   escapar). Cada una con los números: "con saciedad 18, `x_score` da 0,61 y comer da 0,58".
3. **Planes que no se cortan:** un plan elegido con un puntaje y protegido (`URGENT_KEEP`, `_bringing_home`, `_keeps`)
   que sigue cuando aparece algo que mata.
4. **Delfina:** con lo que dice `docs/POR_MEDIR.md` (la traza `quien=Delfina`), ¿por qué rama de la decisión alguien
   puede morir de hambre con comida en las pilas? Hacé la lista de caminos posibles, cada uno citado.
Si podés correr Godot, un script fuera del repo (`-s /tmp/puntajes.gd --path .`) que imprima la tabla vale más que
calcularla a mano.

## FASE 14. Dos personas en el mismo cuadro

**Por qué:** de esta clase salieron el doble rescate (dos fueron a buscar al mismo caído) y la sospecha del 8-dic: la
grilla de lugares ocupados (`_taken_grid`) no se actualiza cuando a alguien le cambian el plan desde `assign` o `_fail`.
**Qué:** las reservas (`Sites`: obras, acarreos, `_incoming`, comida y leña en camino; `Stocks`: `reserve`, `_held`;
`Harvest`, `Fields`, `Roads._held`, `Oxen` y `Barrows`, `Burials`, las presas con `por`, las mantas y las camas, las
despensas); las cachés por cuadro de `PeopleSim` (`_rescues_for`, `_taken_grid`, `_hold_frame`, `_water_sources`,
`fallen_people`); y en `main.gd` las señales con varios que las escuchan y los `call_deferred`.
**Preguntas:**
1. ¿Hay algo que dos personas pueden tomar a la vez porque la reserva llega después, o porque leen una caché vieja del
   mismo cuadro?
2. ¿Algo que se reserva y no se suelta nunca: en `_fail`, `interrupt`, `leave`, al morir, al demoler o al cargar?
3. ¿Una señal cuyo resultado cambia según el orden en que se conectaron los que la escuchan?
4. ¿Un `call_deferred` que llega cuando lo que nombra ya no existe (la obra demolida, la persona que se fue)?


## FASE 15. Las muertes del invierno, una por una

**Por qué:** desde que caminar lejos de la cámara gasta hambre, sed, calor y descanso (antes era gratis: el arreglo de la
fase 1), la corrida de las cuatro aldeas de 84 días (`tools/sondas/aldea.sh 84 muestra:77 muestra:314 muestra:1234
muestra:4242`) da muchas más muertes: casi todas de frío ("tiene frío: va a su choza", afuera, calor 0, con leña en la casa)
o de sed y hambre con el pozo o las pilas a mano (las vigiladas). Hay que saber cuáles son errores de decisión (se
arreglan) y cuáles son la aldea mal armada (el jugador emulado: no se arreglan en la simulación).
**Qué:** los registros de la última corrida en `/tmp/salmar_v13b/salmar_aldea/` (`muestra_<semilla>.md`: la sección
"Muertes" y la tabla por día; `muestra_<semilla>.log`: los avisos y la traza). Con paso fijo la partida sale igual cada vez:
para seguir a alguien, `SALMAR_TMP=/tmp/salmar_gemini SALMAR_AGENTE=gem_ EXTRA="quien=<Nombre>" tools/sondas/aldea.sh 84
muestra:<semilla>` (copia el árbol a `/tmp`, no toca el repo; las líneas `QUIEN` dicen cada hora qué hacía, sus
necesidades, dónde estaba y la leña, la despensa y el agua de su casa). Leé también `src/people/people_sim.gd` `_urgent`
(el corte por frío y por hambre), `warmed_up`, y `docs/ALDEANOS.md` 5.32 y 5.55.
**Excepción a la regla 1, solo en esta fase:** podés correr `aldea.sh` como está arriba, en tu carpeta de `/tmp`.
**Preguntas:**
1. Por cada muerte de frío, sed o hambre: las últimas 24 horas de esa persona. ¿Por qué murió? Clasificala:
   - **(a) error de decisión:** una regla del código la llevó a eso. Citá la regla (archivo:línea) y el momento de la
     traza donde decidió mal.
   - **(b) la aldea:** el pozo, la leña o la comida quedaban lejos de su casa y el camino la mataba aunque decidiera bien.
     Decí las distancias.
   - **(c) otra cosa.**
2. Las (a), agrupadas por regla, con cuántas muertes explica cada una y una prueba GUT que la mostraría.
3. Las (b): qué hizo mal el jugador emulado (`tools/sondas/partida_emulada.gd`: dónde puso el pozo, la leñera, las
   casas). Eso se arregla en el jugador emulado, no en la simulación.
4. Un caso aparte: el corte por frío que interrumpe ir a comer o a tomar (`_urgent`, H13-08 de la fase 13). ¿Cuántas
   muertes salen de ese ir y volver?

---

## FASE 16. Las fuentes de comida: medirlas y buscar otras (auditoría número 2)

**Por qué:** el usuario quiere saber, fuente por fuente, cuánta comida da cada una, cuánto cuesta y si alguna sobra o no
sirve. También quiere ideas de fuentes nuevas que **no le faciliten el juego**. Regla del usuario: el juego es de
escasez y de decisiones; no se suman ayudas. Una fuente nueva tiene que pedir un precio: trabajo, tierra, distancia,
riesgo, estación, que se pudra o que compita con otra cosa. Nunca "más comida gratis" ni algo que borre el hambre del
invierno. Los números de equilibrio los decide el usuario: todo número tuyo va marcado PROPUESTO.

**Qué leer:**
- **Las comidas:** `src/people/people_balance.gd` (`FOODS`: cuánto sacia, sed, vida al aire; y cómo se pudre).
- **Quién la produce:**
  - `src/work/sites.gd` (`BUILDINGS`: los oficios con `cosecha` y `recetas`);
  - `src/world/harvest.gd` (bayas, árboles, la pesca y cómo vuelven);
  - `src/work/hunting.gd`, `src/work/wildlife.gd` y `src/world/wildlife_planner.gd` (la caza);
  - `src/work/farming.gd`, `src/work/fields.gd` y `docs/SIEMBRA.md` (los campos);
  - `src/work/livestock.gd` (huevos, leche, queso);
  - `src/work/crafts.gd` (molino, panadería, ahumadero, saladero, salina);
  - `src/work/stocks.gd` (pilas y despensas).
- **Cómo y cuánto come la gente:** `src/people/decider.gd` y `docs/ALDEANOS.md` 5.37 (comer hasta llenarse).
- **Lo que ya se pensó:**
  - `docs/PLAN_COMIDA_PUESTOS.md`;
  - `docs/investigacion/comida_ff_ml.md`, cómo resuelven la comida Farthest Frontier y Manor Lords, las referencias del
    juego (no repitas lo que ya está ahí: sumá);
  - `docs/investigacion/invierno.md`.

**Excepción a la regla 1, solo en esta fase:**
- Podés correr `tools/sondas/medir_comida.gd` (tres días del campamento) y UNA corrida de las cuatro aldeas, como en la
  fase 15: `SALMAR_TMP=/tmp/salmar_gemini SALMAR_AGENTE=gem_ tools/sondas/aldea.sh 84 muestra:77 muestra:314
  muestra:1234 muestra:4242`. Copia el árbol a `/tmp` y no toca el repo.
- Una sola vez: la máquina es compartida.

**Parte A. Medir lo que hay.** Por cada fuente:
- quién la produce (oficio, puestos), qué pide (tierra, herramienta, otra comida, leña, sal) y cuánto da por trabajador y
  por día en cada estación;
- cuánto sacia, cuánto dura al aire y guardada, y cuánto se camina para traerla;
- sus riesgos: lobos, jabalíes, frío, lluvia, que se agote y cuánto tarda en volver.

Con eso:
1. Una tabla: **a cuántas personas alimenta un trabajador** de esa fuente, por estación. Comparalo con lo que come una
   persona por día (`FOODS` y el decider). Si el número sale del código y no de una corrida, decilo.
2. En las cuatro aldeas, a los días 28, 56 y 84: qué parte de lo comido vino de cada fuente, cuánto se pudrió y cuánto
   sobró. Si los registros no lo dicen, decí qué falta registrar.
3. Las fuentes que **sobran** (alimentan a muchos por poco: facilitan el juego), las que **no sirven** (nadie las usa,
   o cuestan más de lo que dan) y los **errores** que encuentres. Para los errores, el formato de la regla 8.

**Parte B. Investigar otras fuentes.** Una aldea medieval de la costa, en un clima frío con invierno duro. Por cada
candidata:
- qué era de verdad, con la fuente histórica;
- cómo sería en el juego: el oficio o la obra, la estación, lo que pide y con qué sistema existente se arma (Harvest,
  Crafts, Livestock, la podredumbre, las estaciones);
- **por qué no facilita el juego:** qué precio pide y qué decisión nueva le da al jugador;
- qué arte haría falta (modelos, animaciones) y números PROPUESTOS.

Ordená las 5 mejores y descartá en voz alta las que son comida gratis. Ideas para empezar (no es la lista, buscá más):
- la huerta de la casa (las casas nuevas ya traen surcos en el patio: lote 0 v2);
- marisqueo con la marea;
- nasas y anguilas;
- setas de otoño;
- colmenas y miel;
- cerdos en el bosque (la montanera con bellotas) y la matanza;
- caza menor con lazos;
- aves acuáticas;
- frutos secos y harina de bellota en el hambre;
- cebada y cerveza;
- manzanos y sidra;
- manteca;
- algas.

**El informe:** `revision_gemini_fase_16.md` en la raíz del repo, con la parte A (tabla y hallazgos) y la parte B
(candidatas ordenadas). Al final, lo que revisaste y estaba bien.

---

## FASE 17. La cadena del grano, de punta a punta (auditoría número 2)

**Por qué:** en las cuatro aldeas de 84 días el grano se come crudo el 80–90 % y sale muy poco pan (0, 6, 21 y 36 panes
en tres años; la fase 16 midió que el pan rinde +69 % sobre el grano). Desde el 10-dic hay reglas nuevas: el trigo se
siembra el mismo otoño en que se cosecha lo anterior, las cabras comen grano, y con molino y panadería listos todo el
grano queda para el molino (`FoodReserve.held`). Hay que saber si la cadena funciona como dice o si algo la frena.
**Qué:** `src/work/farming.gd` (siembra, cosecha, `finish_year`, el descanso del campo), `src/work/fields.gd`, la trilla
(`"trillar"` en `src/people/decider.gd` y `src/people/people_sim.gd`), el molino y la panadería (`Sites.BUILDINGS`,
`src/work/crafts.gd`), `src/work/food_reserve.gd`, `Stocks.held_back` y `Stocks.feed_back` (`src/people/stocks.gd`), y en
el Decider qué come cada uno (`nearest_food`, `last_resort_food`). Docs: `docs/SIEMBRA.md` y `docs/ALDEANOS.md` (lo que
nombre el grano, el molino y el pan).
**Preguntas:**
1. Seguí un grano desde la siembra hasta la boca: siembra, crecimiento, cosecha (gavillas), trilla, pila de grano,
   molino (harina), panadería (pan), mercado y despensa. ¿En qué paso se pierde o se frena, y por qué? Citá la regla.
2. ¿Por qué se come el grano crudo antes de que llegue al molino? ¿Es una decisión del Decider (lo que tiene más cerca o
   lo que más sacia) o es que el molino y la panadería casi nunca están listos y con gente en las aldeas emuladas?
3. ¿La reserva del molino (`FoodReserve.held`) puede dejar a alguien con hambre teniendo grano a mano? ¿Y al revés: el
   molino sin grano porque se lo comieron o se lo llevaron las cabras?
4. ¿La trilla queda lejos? Los talleres solo traen insumos a `Storage.HAUL_MAX_M` (`Decider.near_pile`); la trilla no
   tiene ese tope y el que trilla puede caminar mucho con las gavillas.
5. ¿El trigo sembrado en otoño puede quedar sin cosechar o pisar el descanso del campo?

**El informe:** `revision_gemini_fase_17.md`.

---

## FASE 18. El hierro: yacimientos, mina y horno de metales (auditoría número 2)

**Por qué:** la cadena del hierro existe (7-dic) pero ninguna aldea emulada la usa, así que nadie la vio andar de punta
a punta. Hoy el lingote solo se pide para el salón del concejo (ayuntamiento nivel 5: 4 lingotes); no hay herramientas
que se gasten. Hay que saber si la cadena funciona y, aparte, qué le falta para tener sentido en el juego.
**Qué:** `src/work/deposits.gd` (los yacimientos que se agotan: piedra, arcilla y hierro), `"mina_hierro"` y
`"horno_metales"` en `Sites.BUILDINGS` (`src/work/sites.gd`), `src/work/crafts.gd` (el taller con `"con": "carbon"`), la
carbonera (`src/work/charcoal.gd`), `src/work/town_hall.gd` (el nivel 5) y el almacén (`"almacena"`). La memoria
`salmar-yacimientos-hierro`, si la ves en `.claude/memoria/`.
**Preguntas:**
1. ¿Se puede llegar a un lingote en una partida normal? Contá lo que hace falta: qué nivel del ayuntamiento desbloquea
   cada edificio, cuánto mineral da una veta, cuánto carbón pide, cuántos trabajadores y cuántos días.
2. ¿Qué pasa cuando la veta se agota: el minero queda parado diciendo por qué, la mina se puede demoler, el mineral
   que quedó se puede usar?
3. ¿El horno de metales puede quedarse sin carbón a mitad de un lingote, o comerse el carbón que las casas necesitan
   para el invierno (la reserva de leña de las casas, `Market.PILE_FLOOR_FIREWOOD`)?
4. Diseño, sin código: ¿para qué más podría servir el hierro sin facilitar el juego? (Herramientas que se gastan,
   como en Farthest Frontier y Manor Lords; rejas de arado; clavos para las mejoras.) Para cada idea, el precio que
   pediría y qué decisión le daría al jugador.

**El informe:** `revision_gemini_fase_18.md`.

---

## FASE 19. El ayuntamiento y los niveles de las casas (auditoría número 2)

**Por qué:** casi todo se desbloquea por el nivel del ayuntamiento (8-dic) y las casas suben de choza a casa con
requisitos de variedad de comida. Nadie revisó si el camino completo se puede recorrer ni si hay algo que queda trabado.
**Qué:** `src/work/town_hall.gd` (`LEVELS`: lo que pide cada nivel, sus requisitos y lo que desbloquea),
`src/work/house_levels.gd` (los niveles de las casas, `requisitos`, `variedad`), la mejora en `src/work/sites.gd`
(`"mejora"`, `level_of`), lo que muestran `src/ui/build_menu.gd`, `src/ui/toolbar.gd` y `src/ui/site_card.gd`
(`store_grow_text` y la ficha del ayuntamiento), y el guardado del nivel.
**Preguntas:**
1. Para cada nivel del ayuntamiento: ¿lo que pide se puede conseguir con lo que desbloquearon los niveles anteriores?
   (Un nivel que pide algo que solo se hace con un edificio del mismo nivel o de uno más alto traba la partida.)
2. Lo mismo para las casas: ¿cada requisito de variedad se puede cubrir con las comidas que ya están desbloqueadas?
3. ¿Qué pasa si después de subir de nivel deja de cumplirse un requisito (se mueren, se acaba una comida)? ¿Baja, se
   queda o se traba algo?
4. ¿La ficha y los menús dicen siempre qué falta para el nivel que sigue, y con las mismas cuentas que el código?
5. Demoler o mejorar a mitad de obra: ¿se pierde lo entregado o queda una obra a medias que no se puede terminar?

**El informe:** `revision_gemini_fase_19.md`.

---

## FASE 20. Las partidas largas: años 4 a 10 (auditoría número 2)

**Por qué:** todas las corridas miran tres años (84 días). Nadie sabe si una aldea que llega viva al año 3 se estabiliza
o colapsa después: los yacimientos y la pesca se agotan, el bosque se tala, la gente envejece y se muere de vieja, las
familias crecen. Desde el 10-dic hay además una reserva de grano y la siembra del trigo en otoño.
**Qué:** `tools/sondas/aldea.sh`, `tools/sondas/partida_emulada.gd` (el jugador emulado: qué construye y cuándo), y lo
que la partida larga gasta y no repone: `Harvest` (la pesca y las matas, con su `left_in`), `Deposits`, la tala, la edad
(`Person.born_for`, las muertes de viejo) y los nacimientos (`src/people/families_run.gd`).
**Excepción a la regla 1, solo en esta fase:** podés correr `aldea.sh` en tu carpeta de `/tmp`, por ejemplo
`SALMAR_TMP=/tmp/salmar_gemini SALMAR_AGENTE=gem_ tools/sondas/aldea.sh 168 muestra:314 muestra:4242` (seis años, dos
semillas; 84 días con cuatro semillas tardan unos 14 minutos). Copia el árbol a `/tmp` y no toca el repo.
**Preguntas:**
1. Año por año (cada 28 días): gente, nacimientos, muertes y de qué, comida guardada, leña, lo que queda en las vetas, la
   pesca y el bosque. ¿Se estabiliza, crece o colapsa? ¿En qué año y por qué?
2. ¿Hay algo que se agota sin que nada lo reponga y que mata a la aldea tarde o temprano? ¿Es una regla del juego (se
   discute con el usuario) o un error (se arregla)?
3. ¿Hay algo que crece sin tope: listas, diccionarios, registros, pilas sueltas, cuerpos, nodos? Medí la memoria y los
   cuadros por segundo a lo largo de la partida si podés.
4. ¿Qué hace el jugador emulado mal en una partida larga (no repone casas, no planta, no mueve la leñera) y qué parte del
   colapso es suya y no del juego? Eso se arregla en el jugador emulado.

**El informe:** `revision_gemini_fase_20.md`.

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
