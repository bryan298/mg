# Revisión Fase 15 — Las muertes del invierno, una por una

**Rama auditada:** `gemini/arreglos-fases-7-10` (árbol de trabajo tal como está, sin tocar archivos del repo).
**Motor:** Godot 4.7.2 (GDScript 2.0).
**Fuentes auditadas:**
- Referencia solicitada: `/tmp/salmar_v13b/salmar_aldea/muestra_{77,314,1234,4242}.{md,log}`.
- Corrida de verificación y trazas completas (`traza=1 pobres=1 lejos=1`, 84 días, paso fijo, `errores de script: 0`) en `/tmp/salmar_gemini/salmar_aldea/` (`SALMAR_TMP=/tmp/salmar_gemini SALMAR_AGENTE=gem_`), más corrida dirigida `quien=Quiteria` (24 días, semilla 77) y coordenadas exactas de obras extraídas de los guardados `auto.json`/`aldea.json` generados por esa misma corrida.
- **Reproducibilidad comprobada:** las secciones `## Muertes` de las cuatro semillas en `/tmp/salmar_gemini` coinciden **100 % byte a byte** con `/tmp/salmar_v13b/salmar_aldea/` (las mismas 55 muertes totales: **53 de frío, sed o hambre** y **2 de vejez** — Ilda Corvo día 43 en semilla 77 e Ilda Corvo día 34 en semilla 314, excluidas del recuento de esta fase).

---

## Resumen ejecutivo

| Semilla | Muertes (frío / sed / hambre) | Con comida (`rac > 0`) | En hambruna (`rac = 0`) | Primaria `(a)` decisión | Primaria `(b)` la aldea | Primaria `(c)` otra cosa | Tocadas por H13-08 (`_urgent`) |
|---|---:|---:|---:|---:|---:|---:|---:|
| **1234** | **1** (0 / 1 / 0) | 1 | 0 | 0 | 1 | 0 | 0 |
| **314** | **3** (1 / 1 / 1) | 3 | 0 | 0 | 3 | 0 | 2 |
| **4242** | **10** (5 / 2 / 3) | 10 | 0 | 8 | 2 | 0 | 7 |
| **77 (d24–d79)** | **9** (7 / 2 / 0) | 9 | 0 | 4 | 5 | 0 | 6 |
| **77 (d80–d84)** | **30** (10 / 4 / 16) | 0 | 30 | 13 | 17 | 0 | 5 |
| **Total 4 semillas** | **53** (23 / 10 / 20) | **23** | **30** | **25 (47.2 %)** | **28 (52.8 %)** | **0 (0 %)** | **20 (37.7 %)** |

**Conclusiones principales:**
1. **Con comida disponible (`23` muertes en las 4 semillas):** **12** tienen como causa primaria un **error de decisión de la simulación `(a)`** y **11** tienen como causa primaria **la aldea mal armada por el jugador emulado `(b)`** (y en 9 de esas 11 también intervino un co-factor `(a)`).
2. **En la hambruna de semilla 77 (`30` muertes días 80–84, `0 raciones`):** el colapso a `0 raciones` el día 79 es un **bug del jugador emulado (`E-01`, `partida_emulada.gd:1839-1863`)** que dejó la semilla con solo 99 celdas de comida (contra 307–415 en las otras tres semillas). Sin embargo, solo **15** de esas 30 murieron de hambre directa en sus casas del pueblo (`(b)`); otras **2** murieron por el aislamiento de `choza 13` (`(b)`), y **13** murieron **prematuramente de frío o sed** por bugs de simulación (`(a)`: `Homes.plan` mudando gente/enfermos en pleno invierno a `choza 13` con `leña 0.0`, `decider.gd:444` mandando gente a 240 m por leña teniendo 3.4–4.0 atados en casa, y `nearest_water`/`_urgent`/tala a 200 m).
3. **Interacción `(a)` + `(b)`:** la mayoría de las muertes con comida nacen del choque entre **un diseño urbano defectuoso del jugador emulado** (`choza 13` aislada a 158–232 m sin pozo ni comida, un **segundo pescador** a 179–267 m sin casa al lado, y una leñera a 241 m del pueblo) y **8 reglas de simulación rotas o incompletas** (`R-01` a `R-08`).
4. **Enmascaramiento de causas (`R-09`):** `Needs.harm` (`src/people/needs.gd:49-54`) aplica el daño en orden fijo `"hambre"` → `"sed"` → `"frío"`. Al menos **6 muertes** cuyo desgaste principal fue congelarse durante 8–12 h de caminata salieron registradas como `"hambre"` o `"sed"` (disparando falsas fallas vigiladas).

---

## Pregunta 1. Las 53 muertes de frío, sed o hambre, una por una

> **Criterio de clasificación:** cada muerte recibe **una clasificación primaria** (`(a)`, `(b)` o `(c)`) para que los totales sumen exactamente 53, más los **co-factores** cuando una regla `(a)` y una distancia `(b)` se combinan. Se marca **`Seguro`** solo cuando causa y efecto están probados en traza y código; si falta un tramo previo en la traza (p. ej. qué tarea exacta llevó a Aldo/Leandro al norte el día 51 en semilla 77), ese tramo se declara explícitamente como **`Sospecha`**.

### Semilla 1234 (1 muerte)

| # | Día · Nombre | Causa rep. | Casa (estado al morir) | Últimas 24 horas (traza y distancias) | Clasificación |
|---:|---|---|---|---|---|
| 1 | **d54 Nerea** | sed *(1489 rac)* | choza 8 (`leña 0.2`, `desp 8/16`, `agua 3/6`) | `d53 11h–14h`: acarreaba troncos (`acarrear 0.59`) a **`obra 46 pescador`** (`pos (177.7, 404.8)`, **231 m** de choza 8, 261.7 m del campamento, iniciada el día 40 sin casa cercana). `16:32` contrajo resfrío afuera (`vel 0.87 m/s`). Desde `d53 22h` en `(235, 398)` (a **178 m** de choza 8) caminó 10 h en `calor 0` (`-9°C`), quedó sin agua (`d54 03h`) y sin comida (`05h`), y murió a **28 m** de su casa (`d54 07h`). | **`(b)`** (`E-03`: 2.º pescador a 261.7 m sin casa). Co-factores `(a)`: `R-08` (acarrear a 231 m en invierno), `R-09` (reportada como `sed`, desgaste principal: frío). **Seguro.** |

---

### Semilla 314 (3 muertes; excluida Ilda Corvo d34 vejez)

Las 3 muertes ocurren tras colocar el jugador emulado el **segundo pescador `obra 49`** el día 42 en `(361.9, 798.7)`, a **267.1 m** del campamento y sin casa al lado (ni camino posible: *"muy largo: hasta 300 m"*).

| # | Día · Nombre | Causa rep. | Casa (estado al morir) | Últimas 24 horas (traza y distancias) | Clasificación |
|---:|---|---|---|---|---|
| 2 | **d53 Yago** | frío *(1895 rac)* | choza 8 (`leña 3.4`, `desp 2/12`, `agua 1/6`) | `d52 15h`: salió a **`construir`** (`0.60`) **`obra 49 pescador`** (**299 m** desde choza 8 `(430.1, 507.9)`). `d53 02h` en `(367, 769)` (`calor 31`) eligió `va a buscar grano` (`236 m`); a `03h` en `(384, 726)` (`calor 9 < 15`) **`_urgent` (H13-08) cortó `"comer"`**, quedó parado (`movió 0 m` entre `03h` y `04h`; falla `03:42: 16 s helado pensando`), caminó 221 m helado, enfermó (`10:38`) y murió a **41 m** de choza 8. | **`(b)`** (`E-03`: 2.º pescador a 299 m sin casa). Co-factores `(a)`: `R-01` (H13-08), `R-08` (construir a 299 m en invierno). **Seguro.** |
| 3 | **d55 Pelayo** | hambre *(1749 rac)* | choza 47 (`leña 3.9`, `desp 6/12`, `agua 0/6`) | `d54 23h`: salió a **`construir`** (`0.60`) **`obra 49 pescador`** (**333 m** desde choza 47 `(458.3, 479.6)`). `d55 02h` en `(384, 729)` (**259 m** de choza 47, `calor 1`) volvió a casa; enfermó (`05:02`, `vel 0.87`), agotó agua (`06h`) y comida (`07h`) durante las 11 h de regreso y murió a **75 m** de choza 47 (`12:35`). | **`(b)`** (`E-03`: 2.º pescador a 333 m sin casa). Co-factores `(a)`: `R-08`, `R-09` (reportada como `hambre`, principal: frío). **Seguro.** |
| 4 | **d83 Gaspar** | sed *(512 rac)* | choza 11 (`leña 1.5`, `desp 1/12`, `agua 4/6`) | `d82 16h–20h`: salió de choza 11 `(503.4, 613.1)` (`calor 90`) a **`trabajar de pescador`** en **`obra 49`** (**233 m** de choza 11). `d83 01h` en `(363, 775)` (`calor 27, com 19`) caminó 24 m a la pila de `pescado fresco` (`(364, 800)`). A `02h`, **a 0 m de la pila**, `calor` cayó a `5 < 15` y **`_urgent` (H13-08) cortó `"comer"` sin comer** y lo mandó **230 m** de vuelta; caminó 11 h helado, enfermó (`12:14`) y murió a **10 m** de la puerta (`13:26`, `vida 1`). | **`(b)`** (`E-03`: puesto a 233 m sin casa). Co-factor **decisivo** `(a)`: `R-01` (H13-08 a 0 m del pescado le costó ~14 HP de hambre cuando murió a 10 m de casa), `R-09`. **Seguro.** |

---

### Semilla 4242 (10 muertes; todas con 1022–2590 raciones)

Distancias de **`choza 13`** (`(436.8, 571.4)`, `158.0 m` del campamento, casa del pescador): comida (`deposito#1`/nabos campamento/`granero#19`) a **157–204 m** (> `HOME_STOCK_M = 70 m`, así que `despensa 0/12` en Invierno 1); `curandera#27` a **201.0 m**; `lenera#29` a **10.0 m** (desde día 19); pozo a **214 m** hasta el día 40 (`pozo#42` a **6.9 m** recién desde día 40 tras disentería).

| # | Día · Nombre | Causa rep. | Casa (estado al morir) | Últimas 24 horas (traza y distancias) | Clasificación |
|---:|---|---|---|---|---|
| 5 | **d25 Benita** | frío *(2590 rac)* | choza 13 (`leña 1.3`, `desp 0/12`, `agua 4/6`) | Llegó herida de frío (`vida 42`) a choza 13; `d24 11h–15h` calentó solo hasta `calor 56` (`WARM_TO_GO_OUT = 55`) y salió a caminar **157 m** por nabos (`(489, 426)`). A `22h` llegó (`calor 18, vida 34`), comió solo **1 nabo** (`com 0 → 22`) y **`_urgent` (H13-08) cortó `"comer"` a mitad de la sentada** (`calor 7 < 15`, soltando los otros 2 nabos) mandándola **153 m** atrás con `vida 34` → murió congelada a 82 m de choza 13 (`d25 03h`). | **`(b)`** (`E-02`: choza 13 a 157 m de comida sin despensa). Co-factores `(a)`: `R-01` (H13-08 mid-meal), `R-06` (`WARM_TO_GO_OUT = 55`). **Seguro.** |
| 6 | **d26 Íñigo** | hambre *(2530 rac)* | choza 13 (`leña 1.2`, `desp 0/12`, `agua 3/6`) | Enfermó de resfrío (`d25 16:44`); calentó en choza 13 solo hasta `calor 57` (`WARM_TO_GO_OUT = 55`) y salió `d25 20h` enfermo (`vel 0.92 → 0.78`) a caminar **158 m** a nabos. Caminó 8 h hasta quedar a **12 m** (`d26 03h: calor 18, vida 76`) y **~7 m** (`04h`), donde `calor` bajó de `15` → **`_urgent` (H13-08) cortó `"comer"` a 7 m de los nabos** y lo mandó **140 m atrás** con `com 0, agua 11, calor 8` → murió a 37 m de casa (`11:50`). | **`(a)`** (`R-01`: H13-08 a 7 m de la comida + `R-06`: `WARM_TO_GO_OUT = 55`). Co-factor `(b)`: `E-02` (choza 13 a 158 m); `R-09`. **Seguro.** |
| 7 | **d27 Elvira** | sed *(2490 rac)* | choza 8 (`leña 1.7`, `desp 2/12`, `agua 0/6`; vivía en choza 13) | Enferma en choza 13 (`vida 44`), calentó solo hasta `calor 54` y salió `d26 14h` (`vel 0.94 → 0.80`) a caminar **157 m** a nabos. Caminó 8 h hasta `(488, 430)` — **~4 m de los nabos `(489, 426)`** (`21h: destino a 19 m` → `22h: movió 16 m`), donde `calor` cayó a `9 < 15` → **`_urgent` (H13-08) cortó `"comer"` a 4 m** y la mandó 42 m a su nueva `choza 8` (mudada al morir Íñigo, `agua 0/6`); llegó con `vida 8, agua 0, calor 1` y murió de sed calentándose adentro (`03:22`, `pozo#10` a 33.8 m). | **`(a)`** (`R-01`: H13-08 a 4 m de la comida + `R-06`: `WARM_TO_GO_OUT = 55`). Co-factor `(b)`: `E-02` (choza 13 a 157 m). **Seguro.** |
| 8 | **d29 Aldo** | frío *(2376 rac)* | choza 13 (`leña 6.0`, `desp 0/12`, `agua 4/6`) | **Bucle doble de H13-08:** `d28 01h–03h` (sano, `vida 100`) caminó 120 m desde choza 13 hacia nabos hasta quedar a **37 m** (`calor 19`); a `04h` (`calor 11 < 15`) **`_urgent` (H13-08) cortó `"comer"`** y lo mandó **119 m de vuelta**, donde contrajo resfrío (`05:22`, bajó a `vida 47`). Calentó a `60`, bebió del lago (11 m) y repitió el viaje de **167 m** enfermo (`15h–d29 01h`), llegó con `vida 17`, comió solo 1 nabo (`com 0 → 18`), salió a dormir (`dormir 0.95`) 141 m atrás y murió a 90 m (`06h`). | **`(a)`** (`R-01`: bucle de ida y vuelta H13-08 + `R-06`). Co-factor `(b)`: `E-02` (choza 13 a 158 m). **Seguro.** |
| 9 | **d53 Hortensia** | frío *(1782 rac)* | choza 13 (`leña 0.1`, `desp 4/12`, `agua 6/6`) | Enferma de resfrío en choza 13 **con comida (`4/12`) y agua (`6/6`) adentro**. `curarse` (`0.74 > guardar_cama 0.60`) la mandó caminar **201 m** en invierno a `curandera#27` `(541.2, 399.7)`. Llegó a 9 m (`d52 22h`), comió solo 1 nabo (`23h`, `com 4 → 16`, cortada por frío), y caminó **172 m** de vuelta enferma (`vel 0.87`) en `calor 0` hasta morir a **14 m** de choza 13 (`d53 11h`). | **`(a)`** (`R-02`: `curarse` a 201 m en invierno + `R-01` mid-meal). Co-factor `(b)`: `E-02` (choza 13 a 201 m de curandera). **Seguro.** |
| 10 | **d53 Caetano** | frío *(1802 rac)* | choza 15 (`leña 2.1`, `desp 1/12`, `agua 2/6`) | `d52 16h–21h`: salió de choza 15 `(516.3, 386.1)` a **`construir`** **`obra 45 pescador`** (`(458.0, 598.7)`, **220 m** de choza 15, puesto día 44 sin casa). `22h–23h` fue por pescado fresco junto a `obra 12` (`(430, 573)`, 204 m de choza 15); a `d53 00h` `se sienta a comer` (`calor 23, destino a 4 m`) → a `01h`, **sin haber comido (`movió 0 m`)**, `calor` cayó a `13 < 15` y **`_urgent` (H13-08) cortó `"comer"`**, mandándolo **204 m** atrás; enfermó (`02:49`) y murió a **22 m** de choza 15 (`11h`). | **`(b)`** (`E-03`: 2.º pescador a 220 m sin casa). Co-factor **decisivo** `(a)`: `R-01` (H13-08 sentado a comer a 0 m), `R-08`. **Seguro.** |
| 11 | **d58 Nuño** | sed *(1538 rac)* | choza 13 (`leña 0.0`, `desp 0/12`, `agua 0/6`; **`pozo#42` a 6.9 m!**) | `d57 14h–17h` salió por grano (`159 m`), cortado por H13-08 (`18h`, 41 m de casa), volvió a la puerta de choza 13 a `d57 21h` (`en (436, 574)`, `vida 59, calor 0, aire 4°C`). Desde **`d57 21h` hasta `d58 04:42` (7.7 h)** quedó **atrapado en bucle infinito en su puerta (`movió 0 m, destino a 0 m`)**: `_cold_home_with_wood_out` lo echa de `abrigarse` a los `3 s` (`aire 4° < 8°`, `leña 0`), pero `warms_there(4°, casa_fria) == true` hace que `abrigarse (1.50)` vuelva a ganar a `abastecer (0.67)` y `beber (1.08)`. A `d58 00h` eligió `va a tomar agua del pozo` (`6 m`), cortado al instante por `_urgent` → murió de sed en la puerta a **6.9 m del pozo** (`04:42`). | **`(a)`** (`R-03`: bucle infinito `_cold_home_with_wood_out` vs `warms_there` + `R-01` H13-08 a 6 m del pozo). **Seguro.** |
| 12 | **d58 Urraca** | hambre *(1495 rac)* | choza 13 (`leña 0.0`, `desp 0/12`, `agua 0/6`; `pozo#42` 6.9 m, `lenera#29` 10 m, comida 160 m) | Niña (`vel 1.10 → 0.99`, no puede buscar leña ni a 10 m). Llegó a choza 13 (`d57 22h`, `calor 8, vida 31, com 17`). Entre `d57 22h` y `d58 10h` (**12 horas**), en casa sin leña con aire `3–4°C`, `warmed_up` (`not _by_own_fire`) la sacaba cada `50 s` con `calor 2–4` y `abrigarse (1.48)` la volvía a encerrar sin dejarla salir a comer (`com` bajó a `0`, perdió 28 HP; Nuño, el adulto de la casa, no trajo leña a 10 m por el bucle `R-03`). Recién a `11h` (`vida 3`, aire `13°C`) bebió y murió a `12:32` (`vida 1 → 0`) iniciando la caminata de 160 m por grano. | **`(a)`** (`R-03`: niña atrapada 12 h en bucle de casa sin leña con `warms_there == true` + adulto paralizado por `R-03`). Co-factor `(b)`: `E-02` (comida a 160 m). **Seguro.** |
| 13 | **d78 Elio** | hambre *(1249 rac)* | choza 13 (**`leña 4.8`, `desp 10/12`, `agua 9/6`**) | Casa **totalmente abastecida** (`pozo#42` a 6.9 m, `lenera#29` a 10 m). Contrajo resfrío (`d77 08:38`); **`curarse` (`0.74 > guardar_cama 0.60`)** lo sacó de su cama cálida para caminar **201 m** en invierno a `curandera#27`. Llegó `d78 01h` y **esperó sentado afuera al frío 2 h (`01h–02h`, `calor 42 → 15`)**; a `03h` `_urgent` lo mandó **208 m de vuelta** enfermo (`vel 0.87`, 12 h) → congelado (`05h`), sin agua (`06h`), sin comida (`09h`), murió a 63 m de casa (`13:41`). | **`(a)`** (`R-02`: `curarse` a 201 m en invierno + espera al aire libre). Co-factor: `R-09` (reportada como `hambre`, principal: frío). **Seguro.** |
| 14 | **d82 Olalla** | frío *(1022 rac)* | choza 13 (**`leña 5.4`, `desp 5/12`, `agua 3/6`**) | Caso idéntico a Elio: casa **totalmente abastecida**. Enferma de resfrío, **`curarse` (`0.74 > guardar_cama 0.60`)** la sacó a caminar **201 m** en `-4°C` hacia `curandera#27`. A `d81 22h` (a 32 m de la curandera, `calor 15`) `_urgent` cortó `curarse` y la mandó **167 m de vuelta** enferma (`vel 0.87`) → caminó 10 h en `calor 0` y murió a **0 m de su puerta** (`d82 09h`, `en (436, 574), vida 3`). | **`(a)`** (`R-02`: `curarse` a 201 m en invierno). **Seguro.** |

---

### Semilla 77 — Grupo I: 9 muertes CON comida en las pilas (días 24–79; excluida Ilda Corvo d43 vejez)

Distancias clave en semilla 77:
- **`choza 13`** (`(483.1, 197.1)`, `231.8 m` del campamento): `pozo#18` a **173.3 m** (`pozo#11` a 225.8 m), comida (`deposito#1`/`granero#20`) a **201.4–222.7 m**, `curandera#28` a **212.9 m**, `lenera#32` (desde día 31) a **10.0 m** (pero a **241.0 m** del pueblo!).
- **`pozo#18`** (`(600.7, 324.5)`): puesto el día 12 tras disentería de Lope en el lago este; queda a **161.8 m** del campamento y **173.3 m** de `choza 13`.
- Obras lejanas: `pescador#12` (231.9 m), `salina#33` (271.4 m), `horno_tejas#38` (159.6 m), `pescador#49` (260.4 m, día 77).

| # | Día · Nombre | Causa rep. | Casa (estado al morir) | Últimas 24 horas (traza y distancias) | Clasificación |
|---:|---|---|---|---|---|
| 15 | **d24 Quiteria** | frío *(2480 rac)* | choza 6 (`leña 3.9`, `desp 10/12`, `agua 0/6`, en el pueblo) | *(Traza `quien=Quiteria`)* `d23 14h` salió de choza 6 (`calor 81`, con abrigo) a `cosechar` un árbol marcado a **150 m SE** (`(550, 526)`). A `19:30` (`calor 50, com 24, sed 28`), `EVENING +0.3` + `nearest_water(water, from)` la mandó **74 m MÁS LEJOS de casa** al lago SE (`(582, 593)`, **221 m** de choza 6!). A `22:30` (`calor 15 >= FREEZING`) eligió `va a buscar nabos` (`191 m`), quedó parada 1.5 h (`22:30–00:04`, cortada por H13-08 a `23:30` con `calor 5`), caminó 221 m a `-11.3°C`, enfermó (`04:29`) y murió a **16 m** de su puerta (`09:53`). | **`(a)`** (`R-07`: `nearest_water` + `EVENING` alejándola 74 m en helada + `R-08` tala a 150 m + `R-01` H13-08). Co-factor `(b)`: `E-06` (árboles marcados en invierno). **Seguro.** |
| 16 | **d51 Rodrigo** | frío *(1382 rac)* | choza 39 (`leña 0.0`, `desp 6/12`, `agua 0/6`; vivía en choza 13 hasta d51 05h) | `d50 00h–04h` caminó 220 m de choza 13 al pueblo a comer; `05h–12h` fue a `cosechar` a `(582, 357)` (186 m de choza 13), enfermó volviendo (`15:17`). `d51 00h–04h` calentó en choza 13 (`leña 2.7`) solo hasta `calor 56` (`WARM_TO_GO_OUT = 55`) y salió enfermo a caminar **173 m** a `pozo#18`. Al salir (`d51 05h`), **`Homes.plan` lo mudó en invierno a `choza 39` recién terminada con `leña 0.0`** (220 m), dejando `warms_there == false` → nunca pudo volver a calentarse y murió congelado a 53 m del pozo (`10:47`). | **`(a)`** (`R-04`: `Homes.plan` mudando a un enfermo en invierno a casa con `leña 0.0` + `R-06` `WARM_TO_GO_OUT = 55`). Co-factor `(b)`: `E-02`/`E-04` (choza 13 a 173 m del pozo). **Seguro.** |
| 17 | **d51 Bermudo** | sed *(1372 rac)* | choza 13 (`leña 2.0`, `desp 0/12`, `agua 0/6`) | Enfermo en choza 13, caminó 9 h (**218 m**) al pueblo para comer habas (`d50 19h–d51 05h`). Al terminar (`d51 06h`, `en (413, 407)`), tenía **`agua 3`, `calor 13`** y **`pozo#11` a 12 m**, pero `abrigarse (1.40) > beber (1.08)` lo mandó caminar **218 m** de vuelta (`vel 0.87`, 13 h) sin beber a 12 m → murió de sed a 67 m de choza 13 (`15:44`). | **`(b)`** (`E-02`/`E-04`: choza 13 a 218 m de comida y 173 m del pozo). Co-factor `(a)`: `R-01b` (`FREEZING_SCORE` impide beber a 12 m antes de caminar 218 m). **Seguro.** |
| 18 | **d52 Dorotea** | frío *(1345 rac)* | choza 13 (`leña 0.8`, `desp 0/12`, `agua 0/6`) | Salió de choza 13 (`d51 20h`, `calor 91+, vida 71`) a caminar **218 m** por galleta al pueblo (`despensa 0/12`). Caminó 7 h hasta `(419, 388)` — **a ~18 m de la galleta y ~15 m de `pozo#11`** (`d52 03h: destino a 28 m` → `04h: calor 10 < 15`) → **`_urgent` (H13-08) cortó `"comer"`** y la mandó **199 m atrás** con `com 0, agua 13, vida 63` → murió congelada a 90 m de casa (`09:35`). | **`(b)`** (`E-02`: choza 13 a 218 m de comida sin despensa). Co-factor `(a)`: `R-01` (H13-08 a 18 m de la comida). **Seguro.** |
| 19 | **d52 Aldo** | frío *(1320 rac)* | choza 8 (`leña 3.6`, `desp 0/12`, `agua 2/6`, en el pueblo) | Estaba en `(522, 205)` (**233 m** al NE de choza 8, junto a `salina#33` a 271 m y `pescador#12` a 232 m — *`Sospecha`: obra/tala/salina lejana*). A `d52 04h` ya volvía (`va a comer a su choza`, `calor 27`); a `06h` (`calor < 15`), **`_urgent` cortó `"comer"` pese a que iba a su propia choza cálida**, dejándolo parado (`falla 06:02: 14 s sin nada que hacer`, `06:05: 15 s helado pensando`), perdió calor (`15 → 3 → 0`), enfermó (`11:44`) y murió a **21 m** de choza 8 (`16:14`). | **`(a)`** (`R-08` desplazamiento a 233 m en invierno + `R-01c` `_urgent` cortando `va a comer a su choza`). Co-factor `(b)`: `E-03` (obras a 232–271 m). **Seguro** en corte/vuelta; **Sospecha** en tarea previa a `04h`. |
| 20 | **d52 Leandro** | frío *(1309 rac)* | choza 15 (`leña 3.1`, `desp 0/12`, `agua 0/6`, en el pueblo) | Estaba en `(468, 247)` (**196 m** al N de choza 15, rumbo sur desde `lenera#32`/`pescador#12` — *`Sospecha`: obra/leña/tala al norte*). A `d52 05:56` falla `16 s helado pensando` / `17 s sin nada que hacer`, enfermó (`06:29`, `vel 0.87`), caminó 11 h helado 181 m de regreso y murió a **19 m** de choza 15 (`17:53`). | **`(b)`** (`E-03`/`E-05`: obras/leñera a 232–241 m del pueblo). Co-factor `(a)`: `R-08` + pausa LOD 16 s. **Seguro** en posición/regreso; **Sospecha** en tarea previa a `06h`. |
| 21 | **d57 Nerea** | frío *(1073 rac)* | choza 13 (`leña 0.0`, `desp 0/12`, `agua 0/6`) | Enferma en choza 13 sin leña ni agua. `d56 20h` (`calor 66, agua 0, vida 75`) caminó **10 h (174 m)** hasta `pozo#18` `(600.7, 324.5)`; bebió `d57 06h` con `calor 8, vida 33`. A `07h` (`calor 0, vida 22`, `warms_there == false` por `leña 0`) salió hacia pescado salado (`143 m`); a `09h` al subir el aire (`6°C`), `warms_there` pasó a `true` → `_urgent` (H13-08) cortó `"comer"` hacia choza 13 vacía → murió en el camino. | **`(b)`** (`E-02`/`E-04`: choza 13 a 173 m del pozo y 201 m de comida). Co-factor `(a)`: `R-01` (H13-08 a `09h`). **Seguro.** |
| 22 | **d57 Teresa** | sed *(1047 rac)* | choza 13 (`leña 0.0`, `desp 0/12`, `agua 0/6`) | Niña enferma (`vel 0.75 → 0.64` = **12 m/h**) en choza 13 sin leña, comida ni agua. Salió `d57 02h` (`calor 53`) a caminar **218 m** por galleta (`18 h` solo de ida). A `08h` (tras 76 m, `calor 0, agua 3, vida 86`), el aire subió lo justo para `warms_there == true` sin leña → **`_urgent` (H13-08) cortó `"comer"`** y la mandó **76 m atrás** (8 h a `0.64 m/s`) a choza 13 vacía → llegó con `vida 7, agua 0` y murió de sed adentro (`17:05`). | **`(b)`** (`E-02`/`E-04`: niña enferma en choza 13 a 218 m de comida y 173 m de pozo). Co-factor fuerte `(a)`: `R-01` (H13-08 devolviéndola a choza vacía). **Seguro.** |
| 23 | **d79 Delfina** | frío *(31 rac)* | choza 39 (`leña 5.6`, `desp 2/12`, `agua 2/6`, en el pueblo) | Mercadera (`puesto 24`, rubro verduras en `mercado 9`, casa 39 en el pueblo). `d78 07h–18h` fue al norte (`oficio 0.6`: `Market.delivery_job` sin límite de rango y `EMPTY_FIRST = 100000` hacia `choza 13` a **256 m**, única casa sin comida ese día). A `d78 18h` en `(503, 247)`, `EVENING +0.3` + `nearest_water(water, from)` la desvió **163 m al SE** a `pozo#18` `(600.7, 324.5)` (**222 m** de choza 39). A `d79 01h`, **a 0 m del pozo (`en (600, 326), movió 8 m`)**, `calor` bajó a `10 < 15` → **`_urgent` (H13-08) cortó `"beber"` SIN BEBER (`agua 0`)** y la mandó **222 m atrás** → enfermó (`02:29`) y murió congelada (`07:38`). | **`(a)`** (`R-07`: mercado sin rango + `nearest_water` alejándola + **`R-01` H13-08 a 0 m del pozo**). Co-factor `(b)`: `E-02`/`E-04`. **Seguro.** |

---

### Semilla 77 — Grupo II: 30 muertes DURANTE LA HAMBRUNA (días 80–84, `0 raciones`)

#### II-A. 15 muertes prematuras de frío/sed/caminatas lejanas en días 80–83 (murieron mucho antes de las ~50 h que tarda el hambre sola)

| # | Día · Nombre | Causa rep. | Casa al morir (y casa previa si mudó) | Últimas 24 horas (traza y distancias) | Clasificación |
|---:|---|---|---|---|---|
| 24 | **d80 Marina** | sed | choza 13 (`leña 0.0`, `desp 0`, `agua 0`) | Comió galleta (`com 99`) el día 79 (`06h`). `d80 05h` salió enferma de choza 13 hacia `pozo#18` (173 m); tras caminar **128 m** (`10h: en (563, 308)`, 40 m del pozo, `agua 0, calor 16`), a `11h` (`calor 10 < 15`) **`_urgent` (H13-08) cortó `"beber"`** y la mandó **128 m atrás** a choza 13 vacía → murió de sed adentro (`21h`). | **`(a)`** (`R-01`: H13-08). Co-factor `(b)`: `E-02`/`E-04` (pozo a 173 m). **Seguro.** |
| 25 | **d81 Caetano** | frío | choza 13 (`leña 0.0`, `desp 0`, `agua 0`) | Enfermo en choza 13, calentó hasta `calor 55` (`WARM_TO_GO_OUT`) y salió `d80 13h` a caminar **173 m** a `pozo#18`; tardó 10 h (`vida 52 → 8`), bebió a `23h` y murió congelado a `d81 01h` iniciando los 173 m de regreso. | **`(b)`** (`E-02`/`E-04`: choza 13 a 173 m del pozo sin leña). Co-factor `(a)`: `R-06`. **Seguro.** |
| 26 | **d81 Mencía** | sed | choza 17 (`leña 3.4`, `desp 0`, `agua 3/6`, pueblo) | Salió de choza 17 a `cosechar` a **190 m E** (`(610, 453)`). `d80 19h` en `(599, 435)`, `nearest_water(water, from)` la desvió **109 m al N** hacia `pozo#18` (alejándola a **190 m** de choza 17, que tenía `agua 3/6`!). A `23h` (`calor 1`), **`_urgent` (H13-08) cortó `"beber"`** a 42 m del pozo y la mandó **190 m atrás** → murió a 27 m de choza 17 (`d81 07h`). | **`(a)`** (`R-07`: `nearest_water` alejándola + `R-08` tala a 190 m + `R-01` H13-08). Co-factor `(b)`: `E-04`/`E-06`. **Seguro.** |
| 27 | **d81 Aldonza** | frío | choza 15 (`leña 2.4`, `desp 0`, `agua 4/6`, pueblo) | Anciana (`vel 1.10`) en choza 15 **con `leña 3.4`** (`<= FIREWOOD_LOW = 4.0`). `d80 20h`: **`decider.gd:444` la mandó 240 m al N** hacia `lenera#32` (`(479.3, 187.8)`). Tras caminar 185 m (`d81 00h`, `calor 3`), `_urgent` cortó `abastecer` (porque su casa tenía `leña > 0`!) y la mandó **185 m atrás** → enfermó (`vel 0.64`) y murió congelada a 70 m (`09h`). | **`(a)`** (`R-05`: `decider.gd:444` buscando leña a 240 m teniendo 3.4 atados). Co-factor `(b)`: `E-05` (`lenera#32` a 241 m). **Seguro.** |
| 28 | **d81 Leonor** | frío | choza 13 (`leña 0.0`) ← **evictada de choza 15 (`leña 4.0`)** `d81 03h` | `d80 19h` salió a `cosechar` a 190 m E (`(611, 435)`), cortada por H13-08 yendo al pozo (`d81 01h → 02h`), volvió al pueblo con `vida 21`. Mientras volvía (`d81 03h`), **`Homes.plan` la mudó en invierno de choza 15 (`leña 4.0`) a choza 13 (`leña 0.0`, 232 m N)** → murió congelada buscando leña para choza 13 (`d81 10h+`). | **`(a)`** (`R-04`: `Homes.plan` mudanza invernal a choza sin leña + `R-08` tala a 190 m + `R-01` H13-08). Co-factor `(b)`: `E-02`/`E-06`. **Seguro.** |
| 29 | **d81 Bermudo** | sed | choza 39 (`leña 2.5`, `desp 0`, `agua 0`, pueblo) | `d80 12h` salió de choza 39 `(400, 420)` con `calor 53` a `cosechar` un árbol marcado a **209 m ENE** (`(600, 359)`), tardó 8 h, taló y cargó tronco (`142 m`). `d81 01h` (`calor 2`) `_urgent` lo mandó **156 m atrás** → enfermó (`05h`), llegó con `vida 6, agua 0, calor 2` y murió de sed calentándose adentro (`11h`, `pozo#11` a 12.8 m). | **`(a)`** (`R-08`: `cosechar` a 209 m en invierno + `R-06`). Co-factor `(b)`: `E-06` (árboles marcados a 209 m en invierno). **Seguro.** |
| 30 | **d81 Urraca** | hambre | choza 13 (`leña 0.0`, `desp 0`, `agua 0`) | `d80 02h–23h` recorrió **604 m** en cadena (`173 m` a `pozo#18` → `213 m` al mercado a comer → `218 m` vuelta a choza 13, llegó con `calor 0, vida 50`). `d81 08h` salió otra vez hacia `pozo#18` (`173 m`), cortada por H13-08 a `12h` al subir el aire → murió a 25 m de choza 13 (`13h`). | **`(b)`** (`E-02`/`E-04`: choza 13 a 173–218 m de agua y comida). Co-factor `(a)`: `R-01` (H13-08). **Seguro.** |
| 31 | **d81 Elio** | sed | choza 36 (`leña 2.6`, `desp 0`, `agua 0`, pueblo) | En choza 36 **con `leña 3.7`** (`<= 4.0`). `d80 23h`: **`decider.gd:444` lo mandó 246 m al N** a `lenera#32`. A `d81 04h` en `(477, 203)` (**232 m** de casa, `calor 0`), `_urgent` cortó `abastecer` y lo mandó **232 m atrás** → enfermó y murió congelado/sediento a 54 m de choza 36 (`14h+`). | **`(a)`** (`R-05`: `decider.gd:444` buscando leña a 246 m teniendo 3.7 atados). Co-factor `(b)`: `E-05`; `R-09`. **Seguro.** |
| 32 | **d81 Tirso** | frío | choza 13 (`leña 0.0`) ← **evictado de choza 15 (`leña 4.0`)** `d81 03h` | Evictado por **`Homes.plan` (`d81 03h`)** desde choza 15 (`leña 4.0`) a choza 13 (`leña 0.0`, 232 m N). `d81 08h` en el pueblo (`(418, 407)`) salió por leña (`227 m`); a `10h` (`en (417, 397)`, **16 m de `pozo#11`**) fue a beber y a `11h` **`_urgent` (H13-08) cortó `"beber"` a 15 m del pozo** y lo mandó **208 m al N** a choza 13 sin leña → murió congelado a 24 m de choza 13 (`23h`). | **`(a)`** (`R-04`: mudanza invernal a choza sin leña + `R-01`: H13-08 a 15 m del pozo). Co-factor `(b)`: `E-02`. **Seguro.** |
| 33 | **d82 Sancha** | frío | choza 13 (`leña 0.0`) ← **evictada de choza 6 (`leña 2.7`)** `d81 14h` | Salió a `cosechar` a 180 m E (`(612, 396)`), volvió a choza 6 (`d81 09h`, `vida 52`). A `d81 14h`, **`Homes.plan` la mudó de choza 6 (`leña 2.7`) a choza 13 (`leña 0.0`, 232 m N)** → caminó 205 m al N por leña, llegó con `calor 0, vida 9`, salió hacia `pozo#18` (`157 m`) y murió congelada (`d82 02h`). | **`(a)`** (`R-04`: mudanza invernal a choza sin leña + `R-08` tala lejos). Co-factor `(b)`: `E-02`/`E-04`. **Seguro.** |
| 34 | **d82 Ximena** | frío | choza 13 (`leña 0.0`) ← **evictada de choza 10 (`leña 5.9`)** `d82 04h` | En choza 10 **con `leña 4.0`**. `d81 16h`: **`decider.gd:444` la mandó 238 m al N** en `-11°C` a `lenera#32`; se congeló en el camino (`22h`, `vida 78 → 18`, enfermó) y volvió al pueblo (`d82 04h`), donde **`Homes.plan` la mudó a choza 13 (`leña 0.0`)** → a `05h` volvió a salir `237 m` por leña con `calor 0, vida 9` y murió congelada. | **`(a)`** (`R-05`: leña a 238 m teniendo 4.0 atados + `R-04`: mudanza invernal a choza sin leña). Co-factor `(b)`: `E-05`/`E-02`. **Seguro.** |
| 35 | **d82 Fabián** | frío | choza 13 (`leña 0.0`) ← **evictado enfermo de choza 6 (`leña 2.7`)** `d81 14h` | Vivía en choza 6 (`leña 2.7`). Mientras esperaba en `curandera#28` (a 20 m de choza 6), a **`d81 14h`, `Homes.plan` lo mudó enfermo a choza 13 (`leña 0.0`, 212 m N)**. A `17h` caminó **192 m** enfermo para acostarse (`calor 0, vida 53` al llegar), salió a `pozo#18` (`172 m`) con `calor 0` y murió congelado (`08h`). | **`(a)`** (`R-04`: `Homes.plan` mudando a un enfermo en invierno a choza con `leña 0.0`). Co-factor `(b)`: `E-02`/`E-04`. **Seguro.** |
| 36 | **d82 Yago** | frío | choza 13 (`leña 0.0`) ← **evictado de choza 10 (`leña 5.9`)** `d82 07h` | En choza 10 **con `leña 3.6`**. `d81 23h`: **`decider.gd:444` lo mandó 222 m al N** a `lenera#32`, congeló a medio camino (`d82 03h`), volvió al pueblo (`vida 26`), donde **`Homes.plan` (`07h`) lo mudó a choza 13 (`leña 0.0`)** → volvió a salir `227 m` por leña con `calor 0` y murió congelado (`10h`). | **`(a)`** (`R-05`: leña a 222 m teniendo 3.6 + `R-04`: mudanza invernal). Co-factor `(b)`: `E-05`/`E-02`. **Seguro.** |
| 37 | **d82 Teodric Vane** | frío | choza 13 (`leña 0.0`) ← **evictado de choza 19 (`leña 3.7`)** `d82 09h` | Anciano (`vel 1.10`) en choza 19 **con `leña 3.8`**. `d81 22h`: **`decider.gd:444` lo mandó 242 m al N** a `lenera#32`; congeló a medio camino (`d82 05h`, `calor 0`), volvió 111 m, a `09h` **`Homes.plan` lo mudó a choza 13 (`leña 0.0`)** y murió congelado a 19 m del pueblo (`10h`). | **`(a)`** (`R-05`: leña a 242 m teniendo 3.8 + `R-04`: mudanza invernal). Co-factor `(b)`: `E-05`/`E-02`. **Seguro.** |
| 38 | **d83 Lope** | frío | choza 13 (`leña 0.0`) ← **evictado enfermo de choza 6 (`leña 2.7`)** `d82 09h` | Enfermo en cama en choza 6 (`calor 100, vida 80`). `d82 08h` salió 25 m al pozo a beber; en ese instante (`09h`), **`Homes.plan` lo mudó enfermo en `-4°C` a choza 13 (`leña 0.0`, 217 m N)** → caminó **217 m** enfermo (`10h → 21h`) hasta llegar con `calor 0, vida 28` y murió congelado acostado en la cama sin leña (`d83 00h`). | **`(a)`** (`R-04`: `Homes.plan` mudando a un enfermo en invierno a choza con `leña 0.0`). Co-factor `(b)`: `E-02`. **Seguro.** |

#### II-B. 15 muertes directas de hambre en el pueblo por `0 raciones` (días 81–84)

Todas vivían en casas del pueblo con `pozo#11` a **6.9–33.8 m** y leña adentro (`1.0–3.7` atados al morir o al iniciar el día 82), y murieron por llevar **48+ horas con `comida 0`** debido al bug `E-01` de `_village_fields()` en `partida_emulada.gd` (solo 99 celdas de comida en toda la aldea):

| # | Día · Nombre | Causa | Casa (dist. `pozo#11`) | Resumen de últimas 24 h | Clasificación |
|---:|---|---|---|---|---|
| 39 | **d81 Fruela** | hambre | choza 17 (19.5 m, `leña 2.9`) | `d80 21h` vuelta corta de 107 m helado (`vida 90 → 31`), calentó en casa, visita de 18 m a curandera, se apagó en casa sin comida (`d81 18h`). | **`(b)`** (`E-01`: hambruna 0 rac). **Seguro.** |
| 40 | **d82 Benita** | hambre | choza 10 (25.7 m, `leña 3.1`) | En cama (`calor 100, agua 85`, `vida 59 → 1`) en casa cálida del pueblo; muerte pura por hambre. | **`(b)`** (`E-01`). **Seguro.** |
| 41 | **d82 Olalla** | hambre | choza 6 (33.8 m, `leña 1.0`) | Calentándose en casa (`calor 33, agua 81`, bebió en `pozo#11` a 18 m); muerte por hambre sin comida en la isla. | **`(b)`** (`E-01`). **Seguro.** |
| 42 | **d82 Dorotea** | hambre | choza 39 (12.8 m, `leña 1.1`) | Niña (`calor 54, agua 48`) yendo a beber a 12 m tras >33 h con `comida 0` (`vida 66 → 0`). | **`(b)`** (`E-01`). **Seguro.** |
| 43 | **d82 Gaspar** | hambre | choza 19 (6.9 m, `leña 2.8`) | En cama (`calor 100, agua 81`) en casa cálida; acelerado el día 81 por viaje de leña (`vida 59`), luego 30 h muriendo de hambre. | **`(b)`** (`E-01`). **Seguro.** |
| 44 | **d82 Elvira** | hambre | choza 17 (19.5 m, `leña 1.6`) | En cama (`calor 100, agua 50`, `vida 55 → 1`) en casa cálida; muerte pura por hambre. | **`(b)`** (`E-01`). **Seguro.** |
| 45 | **d82 Jimena** | hambre | choza 19 (6.9 m, `leña 2.7`) | En cama (`calor 100, agua 54`, `vida 51 → 1`) en casa cálida; muerte pura por hambre. | **`(b)`** (`E-01`). **Seguro.** |
| 46 | **d82 Guiomar** | hambre | choza 8 (20.3 m, `leña 3.7`) | En cama (`calor 100, agua 75`) muriendo de hambre; acelerada por viaje de 211 m a `lenera#32` (`d81 21h`, `vida 100 → 27`, co-factor `(a)` `R-05`). | **`(b)`** (`E-01`; co-factor `(a)` `R-05`). **Seguro.** |
| 47 | **d82 Velasco** | hambre | choza 10 (25.7 m, `leña 2.0`) | Enterrando vecinos (59 m), bebió en pozo (17 m), calentándose en casa (`calor 25, agua 89`); 40+ h con `comida 0`. | **`(b)`** (`E-01`). **Seguro.** |
| 48 | **d83 Nuño** | hambre | choza 17 (19.5 m, `leña 1.0`) | En cama (`calor 100, agua 58`, `vida 49 → 1`) en casa cálida; muerte pura por hambre. | **`(b)`** (`E-01`). **Seguro.** |
| 49 | **d83 Brisa** | hambre | choza 36 (17.2 m, `leña 0.5`) | 48+ h con `comida 0` (`d82 00h vida 65`); además `d82 15h` salió 246 m a `lenera#32` (co-factor `(a)` `R-05`), murió de hambre (`calor 14`) a `d83 01h`. | **`(b)`** (`E-01`; co-factor `(a)` `R-05`). **Seguro.** |
| 50 | **d83 Teresa** | hambre | choza 39 (12.8 m, `leña 0.1`) | Niña calentándose en casa (`calor 37, agua 61`, `vida 54 → 0`); muerte pura por hambre. | **`(b)`** (`E-01`). **Seguro.** |
| 51 | **d83 Martín** | hambre | choza 36 (17.2 m, `leña 0.0`) | Niño en casa (`calor 72, agua 81`, `vida 78 → 0`); muerte pura por hambre. | **`(b)`** (`E-01`). **Seguro.** |
| 52 | **d83 Fermina** | hambre | choza 36 (17.2 m, `leña 0.0`) | Niña en casa (`calor 35, agua 70`, `vida 81 → 1`); muerte pura por hambre. | **`(b)`** (`E-01`). **Seguro.** |
| 53 | **d84 Zoila** | hambre | choza 8 (20.3 m, `leña 2.1`) | Niña, última sobreviviente, durmiendo en casa (`calor 53, agua 65`, `vida 54 → 2`); muerte pura por hambre. | **`(b)`** (`E-01`). **Seguro.** |

---

## Pregunta 2. Las `(a)` agrupadas por regla (errores de decisión de la simulación)

Las **25 muertes primarias `(a)`** (más múltiples co-factores en muertes `(b)`) se agrupan en **8 reglas de simulación** (`R-01` a `R-08`), más **1 problema de diagnóstico** (`R-09`).

---

### R-01 — Corte por frío (`_urgent`) interrumpe ir a comer/tomar incluso a metros del objetivo, a mitad de una comida o yendo a la propia casa (H13-08)

- **Archivo y líneas:** `src/people/people_sim.gd:1585-1596` (y `src/people/decider.gd:1452-1457`).
```gdscript
# src/people/people_sim.gd:1585-1596
	if Needs.value(p, Needs.WARMTH) < PeopleBalance.FREEZING and tent_of(p) != Vector3.INF and Decider.warms_there(air_c, _home_of(p), _weather, p.traits):
		var warming := false
		var mine := int(_home_of(p).get("id", -1))
		for st in p.plan:
			if st.get("k") in ["abrigarse", "dormir"] and st.get("suelo", false) != true: warming = true   # dormir en el suelo no calienta (7-dic)
			elif st.get("k") == "guardar" and SaveGame.whole(st, "casa", -2) == mine and ((_fuel_trip(st) and Sites.heat_of(_home_of(p)) <= 0.0) or p.carry != ""): warming = true
		if not warming: return true
```
- **Muertes explicadas:** **4 primarias** (Íñigo 4242 d26, Elvira 4242 d27, Aldo 4242 d29, Marina 77 d80) + **1 primaria conjunta con R-07** (Delfina 77 d79) + **15 co-factores verificados** = **20 muertes tocadas** (ver desglose completo en Pregunta 4), más **1 caso afín (`R-01b`)** donde `FREEZING_SCORE` impidió beber a 12 m del pozo antes de caminar 218 m (Bermudo 77 d51).
- **Qué falla (escenario concreto):**
  1. Un aldeano hambriento o sediento camina 150–200 m hasta una pila o pozo; cuando está a **0–18 m** (Íñigo a 7 m, Elvira a 4 m, Delfina a 0 m del pozo, Gaspar a 0 m del pescado, Dorotea a 18 m, Tirso a 15 m, Caetano ya sentado a comer), `calor` cruza `< 15`, `_urgent` cancela `"comer"`/`"beber"` y lo devuelve 140–230 m atrás sin comer ni beber.
  2. Si ya está comiendo varias raciones de nabos (`meal_portions = 3`, `people_sim.gd:979-982`), `_urgent` corta el paso `"comer"` tras la 1.ª ración y devuelve las otras 2 a la pila (`Benita 4242`, `Aldo 4242`, `Hortensia 4242`), en vez de gastar 7 s (`2 × EAT_MORE_S`) en terminarlas.
  3. Si el plan es `va a comer a su choza` (`despensa` de su propia casa, `Aldo 77 d52`), `_urgent` tampoco reconoce que ya camina hacia su propia choza cálida y corta el plan haciéndolo frenar y volver a pedir camino.
- **Certeza:** `Seguro`. **Severidad:** `alta`. **Clase de error:** `Regla rota o incompleta` / `Desincronización de estado`.
- **Prueba GUT:** colocar un aldeano con `saciedad = 0`, `calor = 14`, casa con leña a `150 m` y una pila de nabos a `8 m`, con `plan = [ir(pila), tomar, comer]`; llamar `sim._urgent(p)` y comprobar que hoy devuelve `true` (abortando la comida a 8 m para caminar 150 m en vacío), mientras debería devolver `false` si está a pocos metros de comer/beber, ya comiendo (`k == "comer"` / `"beber"`), o yendo a comer a su propia casa.

---

### R-02 — `curarse` saca a enfermos de resfrío de casas cálidas y abastecidas para caminar hasta 260 m en invierno y esperar al aire libre

- **Archivo y líneas:** `src/people/decider.gd:616-621`, `src/work/healing.gd:24-28, 39-40`, `src/people/decider.gd:969-973`.
```gdscript
# src/work/healing.gd:24-28, 39-40
const WAIT_S: float = 90.0          ## el herido espera sentado a la mesa a lo sumo tanto
const REACH_M: float = 260.0        ## va a la curandera si la choza está a menos de esto
const SCORE: float = 0.74           ## ir a curarse: antes que trabajar, después del hambre o la sed fuertes
const CARE_UNTIL: float = 17.0      ## a la mesa se va hasta esta hora (después ella deja de atender: la tarde y la plaza)
...
static func needs_care(wounded: bool, health: float, treated_until: float, now: float, sick := false) -> bool:
	return ((wounded and health < TREAT_BELOW) or sick) and treated_until <= now

# src/people/decider.gd:616-619
	if hour < Healing.CARE_UNTIL and not p.in_cradle and Healing.needs_care(p.wounded, p.health, p.treated_until, now_days, p.sick != "") and p.carry == "":
		care_site = ctx.get("care_hut", func(_x): return {}).call(p)
		if not care_site.is_empty():
			scores["curarse"] = Healing.SCORE
```
- **Muertes explicadas:** **3 primarias** — las tres en casas con comida/agua/leña en semilla 4242 (**Hortensia d53**, **Elio d78** con `leña 4.8, desp 10/12, agua 9/6`, **Olalla d82** con `leña 5.4, desp 5/12, agua 3/6`).
- **Qué falla (escenario concreto):** un enfermo de resfrío (`vel 0.87–1.02 m/s` = 17–20 m/h) que está a salvo en su cama cálida con comida y agua recibe `curarse = 0.74 > guardar_cama = 0.60` incluso con `-4°C` afuera y la curandera a **201 m** (`< REACH_M = 260 m`). Al salir antes de las 17 h tarda ~10 h en llegar (cuando ya es de noche), se sienta **afuera** en la mesa de la curandera (sin abrigo de techo!) esperando hasta `90 s` (`4.5 h`), cae a `calor 15` y `_urgent` lo manda **208 m de vuelta** congelándose hasta morir (Elio murió a 63 m; Olalla a 0 m de su puerta).
- **Certeza:** `Seguro`. **Severidad:** `alta`. **Clase de error:** `Regla rota o incompleta`.
- **Prueba GUT:** crear un aldeano con `p.sick = "resfrio"`, `home` con leña en `(0,0,0)`, `care_hut` a `190 m` y `air = -4.0`; llamar `Decider.choose(p, ctx)` y verificar que hoy elige `"curarse"` (`0.74`) por encima de `"guardar_cama"` (`0.60`) pese a que el viaje de ida y vuelta (380 m a `0.87 m/s` = 22 h) garantiza hipotermia letal.

---

### R-03 — Bucle infinito en la puerta de una casa sin leña con aire 3–8 °C (`_cold_home_with_wood_out` contradice a `warms_there`) + niños encerrados 12 h

- **Archivo y líneas:** `src/people/people_sim.gd:1482-1491, 1512-1518, 1562-1567` vs `src/people/decider.gd:456-458, 1488-1490` y `src/world/climate.gd:21, 34, 73-76`.
```gdscript
# src/people/people_sim.gd:1487-1490 y 1562-1567
			var futile := p.step_t >= PeopleBalance.WARM_RECHECK_S and _cold_home_with_wood_out(p)
			if futile or warmed_up(p, p.step_t, SaveGame.num(st, "s", PeopleBalance.WARM_UP_MAX_S)):
				stats["warmed"] = stats.get("warmed", 0) + 1
				_next(p)
...
func _cold_home_with_wood_out(p: Person) -> bool:
	if sites == null or stocks == null or p.home < 0 or air_c >= PeopleBalance.HOME_COLD_C: return false
	if not Decider.is_laborer(p, Clock.day): return false
	var s := sites.get_site(p.home)
	if not Sites.is_home(s) or Sites.heat_of(s) + sites.heat_coming(p.home) > 0.0: return false
	return Decider.fuel_pile(stocks, p.position) >= 0

# src/people/decider.gd:456-458
				if have <= 0.0 and air < PeopleBalance.HOME_COLD_C and not warms_there(air, home, ctx.get("weather", {}), p.traits):
					scores["abastecer"] = wood_first_score(a, float(scores.abrigarse))
					wood_first = true
```
- **Muertes explicadas:** **2 primarias** (**Nuño 4242 d58** y **Urraca 4242 d58**).
- **Qué falla (escenario concreto):** en una choza sin leña (`SHELTER_C["casa_fria"] = 9.0`) cuando `air_c` está entre **3.0 °C y 8.0 °C** (para Nuño: `4°C`), adentro se sienten `4 + 9 = 13°C >= COMFORT_LOW (12°C)` → `Climate.warmth_rate(13) = +2.0/h > 0` → `Decider.warms_there` devuelve **`true`**.
  - En `decider.gd:456`, como `warms_there == true`, `wood_first` **no se activa**: `abrigarse = 1.50` le gana a `abastecer = 0.67` y a `beber = 1.08`.
  - El adulto entra a `abrigarse`, pero a los **`WARM_RECHECK_S = 3 s`**, `people_sim.gd:1487` llama `_cold_home_with_wood_out(p)`, que **NO verifica `not warms_there`** (solo `air_c < 8°C` y `leña == 0`), así que `futile == true` lo echa a la puerta sin calentarse.
  - Afuera (`4°C`, enfriando a `-7.2/h`) vuelve a decidir `abrigarse = 1.50`, repite cada 3 s durante **7.7 horas** (`movió 0 m, destino a 0 m`) y muere de sed en la puerta con `pozo#42` a **6.9 m** (`Nuño`).
  - Al mismo tiempo, `Urraca` (niña de la misma casa, `is_laborer == false`) queda atrapada 12 horas en el ciclo `warmed_up` (`not _by_own_fire`, cada `50 s` sale con `calor 2–4` y `abrigarse = 1.48` la vuelve a meter) sin poder salir a comer hasta tener `vida 1`, mientras el adulto que debía traer leña a 10 m está paralizado en la puerta por el bucle anterior.
- **Certeza:** `Seguro`. **Severidad:** `alta`. **Clase de error:** `Predicado inconsistente` / `Bucle infinito`.
- **Prueba GUT:** casa con `leña = 0`, pila de leña libre en el mapa, `air_c = 4.0`, adulto con `calor = 0, hidratacion = 10` y pozo a 6 m. Correr `think()` durante 10 min de juego: hoy el aldeano oscila `ir(0 m) ↔ abrigarse(3 s)` con `calor` clavado en `0` sin buscar leña ni beber. (`_cold_home_with_wood_out` debe exigir `not Decider.warms_there(...)` para coincidir con `decider.gd:456`).

---

### R-04 — `Homes.plan` muda aldeanos (incluso enfermos) en pleno invierno desde casas cálidas con leña hacia una casa vacía con `leña 0.0` a >200 m

- **Archivo y líneas:** `src/work/homes.gd:82-115, 147-201`.
```gdscript
# src/work/homes.gd:147, 163-173
	var housed: Array = people.filter(func(p): return lives.has(p.id) and not in_family.has(p.id) and (not movable.is_valid() or bool(movable.call(p))))
...
		for p in housed:
			...
			for h in homes:   # una cama libre (no en la casa de una familia)
				var hid := int(h.id)
				if hid == p.home or int(free[hid]) <= 0 or family_house.has(hid): continue
				var g := c_now - float(dhp[hid])
				if g > best_gain:
					best_gain = g
					best = [p, hid]
```
- **Muertes explicadas:** **6 primarias** (**Rodrigo 77 d51**, **Leonor 77 d81**, **Tirso 77 d81**, **Sancha 77 d82**, **Fabián 77 d82**, **Lope 77 d83**) + **3 co-factores determinantes** (**Ximena 77 d82**, **Yago 77 d82**, **Teodric Vane 77 d82**) = **9 muertes en semilla 77**.
- **Qué falla (escenario concreto):** `Homes.plan` no mira la estación, ni si la persona está enferma (`p.sick != ""`), ni si la casa destino tiene `leña == 0.0` mientras la casa actual tiene fuego (`2.7–5.9` atados). En semilla 77:
  - `Rodrigo` (enfermo en `choza 13` con `leña 2.7`) salió a beber el `d51 04h` → a `05h` fue mudado a `choza 39` recién terminada con `leña 0.0` y murió congelado.
  - Entre `d81 03h` y `d82 09h` (`-4°C` a `-11°C`), al morir los habitantes de `choza 13` (`leña 0.0`, 232 m al norte), `Homes.plan` fue evictando a **8 sobrevivientes** en cuanto salían 15 m al pozo o a la curandera (`Leonor`, `Tirso`, `Sancha`, `Fabián`, `Ximena`, `Yago`, `Teodric Vane`, `Lope`) desde casas del pueblo con `2.7–5.9` atados de leña hacia `choza 13` vacía y congelada. En particular, `Fabián` y `Lope` estaban **enfermos de resfrío**: Lope salió 25 m al pozo desde `choza 6` (`leña 2.7`), fue mudado a `choza 13` (`217 m`, `leña 0.0`), caminó 11 h enfermo en `-4°C` y murió congelado en la cama.
- **Certeza:** `Seguro`. **Severidad:** `alta`. **Clase de error:** `Regla rota o incompleta`.
- **Prueba GUT:** crear una persona con `p.sick = "resfrio"` (o sana en invierno `season == 3`) viviendo en `choza A` (`leña = 4.0`, a 200 m de su puesto) y una `choza B` vacía (`leña = 0.0`, a 10 m de su puesto). Llamar `Homes.plan(...)`: hoy muda a la persona a `choza B` sin leña en pleno invierno.

---

### R-05 — `decider.gd:444` quita el límite de distancia `HOME_STOCK_M (70 m)` para leña con `air < 8°C` incluso cuando la casa TIENE 3–4 atados (contradice a `_urgent`)

- **Archivo y líneas:** `src/people/decider.gd:441-445` vs `src/people/people_sim.gd:1595` (y `src/people/people_balance.gd:227-228, 347`).
```gdscript
# src/people/decider.gd:441-445
			wood_pile = fuel_pile(stocks, from if air < PeopleBalance.HOME_COLD_C else Sites.door_of(home))
			if wood_pile >= 0 and air >= PeopleBalance.HOME_COLD_C and Vector2(stocks.piles[wood_pile].uso.x - Sites.door_of(home).x, stocks.piles[wood_pile].uso.z - Sites.door_of(home).z).length() > PeopleBalance.HOME_STOCK_M: wood_pile = -1
			if wood_pile >= 0:
				scores["abastecer"] = a

# src/people/people_sim.gd:1595
			elif st.get("k") == "guardar" and SaveGame.whole(st, "casa", -2) == mine and ((_fuel_trip(st) and Sites.heat_of(_home_of(p)) <= 0.0) or p.carry != ""): warming = true
```
- **Muertes explicadas:** **5 primarias** (**Aldonza 77 d81** con `leña 3.4`, **Elio 77 d81** con `leña 3.7`, **Ximena 77 d82** con `leña 4.0`, **Yago 77 d82** con `leña 3.6`, **Teodric Vane 77 d82** con `leña 3.8`) + **2 co-factores en hambruna** (**Guiomar 77 d82**, **Brisa 77 d83**).
- **Qué falla (escenario concreto):** `decider.gd:444` ignora `HOME_STOCK_M (70 m)` siempre que `air < 8°C`, **sin comprobar que la casa esté sin leña (`have <= 0.0` o `< 1.0`)**. Al agotarse la leña en las leñeras del pueblo (`obra 7` y `obra 14`), cualquier casa con `≤ 4.0` atados (suficiente para 2–3 días!) manda a sus habitantes a caminar **222–246 m** en `-1°C` a `-11°C` hasta `lenera#32` (puesta junto a `choza 13`). Como la casa SÍ tiene leña (`Sites.heat_of > 0`), `people_sim.gd:1595` **corta el viaje a mitad cuando `calor < 15`** y los devuelve 100–232 m helados con las manos vacías hasta congelarse.
- **Certeza:** `Seguro`. **Severidad:** `alta`. **Clase de error:** `Predicado inconsistente`.
- **Prueba GUT:** casa con `leña = 3.5` (en `(0,0,0)`), `air = -5.0`, única pila de leña a `220 m`. Llamar `Decider.choose(p, ctx)`: hoy `scores` incluye `"abastecer"` hacia la pila a 220 m (que luego `_urgent` abortará a mitad de camino), cuando el permiso para superar `HOME_STOCK_M` en frío solo tiene sentido con la casa casi vacía (`have < MARKET_COLD_SELF` o `<= 0.0`).

---

### R-06 — `WARM_TO_GO_OUT = 55` deja salir sin calor suficiente para viajes largos o estando enfermo

- **Archivo y líneas:** `src/people/people_sim.gd:1512-1518` y `src/people/people_balance.gd:404`.
```gdscript
# src/people/people_sim.gd:1512-1518
func warmed_up(p: Person, spent: float, cap: float) -> bool:
	var warmth := Needs.value(p, Needs.WARMTH)
	if warmth >= PeopleBalance.WARM_ENOUGH: return true
	if spent < cap: return false
	if not _by_own_fire(p) or spent >= cap * PeopleBalance.WARM_HEARTH_MAX: return true
	if _needs_outside(p): return warmth >= PeopleBalance.WARM_TO_GO_OUT
	return false
```
- **Muertes explicadas:** **0 exclusiva**, **co-factor directo en 6 muertes** (Benita 4242 d25, Íñigo 4242 d26, Elvira 4242 d27, Aldo 4242 d29, Rodrigo 77 d51, Caetano 77 d81; más Bermudo 77 d81 saliendo a cosechar con `calor 53`).
- **Qué falla (escenario concreto):** un enfermo (`vel 0.87–0.94 m/s`) en una casa a `157–173 m` de la comida/pozo sale con `calor = 55–57` en vez de esperar 1.5 h más junto al fuego hasta `WARM_ENOUGH = 85`. En `-8°C`, caminar 157 m enfermo consume ~50–60 puntos de calor, garantizando cruzar `< FREEZING (15)` justo antes de llegar y disparar el bucle H13-08.
- **Certeza:** `Seguro`. **Severidad:** `media`. **Clase de error:** `Umbral fijo sin contexto`.
- **Prueba GUT:** aldeano enfermo en casa con fuego (`despensa = 0`), comida a 160 m, `air = -8.0`; `warmed_up(p, 55.0, 50.0)` devuelve `true` con `calor = 55`, y al simular la caminata de 160 m llega a `calor < 15` antes de alcanzar la comida.

---

### R-07 — Mercado por área sin rango máximo (`EMPTY_FIRST = 100000`) + `nearest_water`/`EVENING +0.3` alejando del hogar en helada

- **Archivo y líneas:** `src/work/market.gd:177-179, 236, 346-352` y `src/people/decider.gd:1503-1508, 1628-1636`.
```gdscript
# src/work/market.gd:177-179, 346-347
static func reaches(sites: Sites, stall: Dictionary, door: Vector3) -> bool:
	if stall.has("mercado_de"): return not sites.get_site(int(stall.mercado_de)).is_empty()
...
			if stall.has("mercado_de"):   # el área (5.51, como Manor Lords): la más cerca primero; antes, la que se quedó sin nada
				need = (EMPTY_FIRST if bool(c[4]) else 0.0) - far + float(c[3]) * 0.001

# src/people/decider.gd:1507 y 1628-1636
	if h < 80.0 and hour >= PeopleBalance.EVENING[0] and hour < PeopleBalance.EVENING[1]: v += 0.3
...
static func nearest_water(water: Array, from: Vector3) -> Dictionary:
	var best: Dictionary = water[0]
	var best_d := INF
	for w in water:
		var d: float = from.distance_to(w.uso) * (0.85 if String(w.get("nombre", "")) == "del pozo" else 1.0)
```
- **Muertes explicadas:** **3 primarias** (**Quiteria 77 d24**, **Delfina 77 d79** [conjunta con R-01], **Mencía 77 d81**).
- **Qué falla (escenario concreto):**
  1. Un mercado por área (`mercado 9`) no tiene límite de distancia y `EMPTY_FIRST = 100000` pone a `choza 13` (a **256 m**!) delante de toda casa del pueblo, enviando a la mercadera (`Delfina`, casa 39) 256 m al norte en `-7°C`.
  2. Cuando un aldeano está lejos de casa en invierno y se dispara la sed (a menudo empujada por `EVENING +0.3` a las 18–19 h), `nearest_water(water, from)` solo mide distancia desde `from` sin sumar la distancia de vuelta a casa: mandó a `Quiteria` **74 m más lejos** al lago SE (`149 m → 221 m` de choza 6), a `Delfina` **163 m al SE** a `pozo#18` (`222 m` de choza 39), y a `Mencía` **109 m al N** hacia `pozo#18` (`190 m` de choza 17, que tenía `agua 3/6` adentro!).
- **Certeza:** `Seguro`. **Severidad:** `alta`. **Clase de error:** `Regla rota o incompleta`.
- **Prueba GUT:** (a) `Market.delivery_job` con `choza A` a `20 m` (`despensa = 1`) y `choza B` a `250 m` (`despensa = 0`) con `air = -5.0`: hoy manda al mercader 250 m en helada; (b) `Decider.choose` con aldeano en `(150, 0)`, casa con agua en `(0, 0)`, lago en `(220, 0)` y `air = -2.0`, `hour = 19.0`, `calor = 50, hidratacion = 28`: hoy lo aleja hasta `(220, 0)` en vez de volver a `(0, 0)`.

---

### R-08 — Tareas de peón (`cosechar`, `acarrear`, `construir`) sin cota de distancia en invierno + `FREEZING = 15` demasiado tardío lejos de casa

- **Archivo y líneas:** `src/people/decider.gd:497-507, 529-535, 1452-1457` y `src/people/people_balance.gd:397`.
```gdscript
# src/people/decider.gd:506-507, 532-535
		if node < 0: node = harvest.nearest_free(from, day, now, danger)
		if node >= 0: scores["cosechar"] = HARVEST_SCORE + (0.03 if for_obra == 2 else 0.0)
...
		haul = sites.next_haul(from, stocks.free_all(), now, ctx.get("ox_hold", {}), false, risky, pile_m)
		if not haul.is_empty(): scores["acarrear"] = HAUL_SCORE + 0.03 * float(sites.get_site(haul[0]).get("prioridad", 0))
		site_build = sites.next_build(from, now, false, harvest.gone if harvest else {}, risky)
		if site_build >= 0: scores["construir"] = BUILD_SCORE + 0.03 * float(sites.get_site(site_build).get("prioridad", 0))

# src/people/decider.gd:1455-1456
	var v := 0.45 + (PeopleBalance.FIND_WARMTH - w) / PeopleBalance.FIND_WARMTH * 0.55
	if warms and w < PeopleBalance.FREEZING: v = PeopleBalance.FREEZING_SCORE + 0.1 * (1.0 - w / PeopleBalance.FREEZING)
```
- **Muertes explicadas:** **2 primarias** (**Aldo 77 d52** [con `R-01c`], **Bermudo 77 d81** cosechando a 209 m) + **co-factor en 9 muertes** (Nerea 1234, Yago 314, Pelayo 314, Caetano 4242, Quiteria 77, Leandro 77, Mencía 77, Leonor 77, Sancha 77).
- **Qué falla (escenario concreto):** a diferencia de `IDLE_HELP_M = 70 m` (que sí frena a los de puesto parado) y `HOME_STOCK_M = 70 m`, los peones en invierno aceptan talar/acarrear/construir a **150–333 m** de su casa. Además, `warm_score` solo pasa a emergencia (`1.40`) por debajo de `FREEZING = 15` sin tener en cuenta la distancia a casa: iniciar la vuelta desde `200–259 m` recién con `calor 15` requiere 9–13 h de caminata en `-6°C` a `-11°C` y mata por hipotermia antes de llegar.
- **Certeza:** `Seguro` (para la regla y las 9 trazas completas; `Sospecha` sobre cuál fue la tarea previa exacta en `Aldo 77 d52` y `Leandro 77 d52`). **Severidad:** `media`. **Clase de error:** `Regla rota o incompleta`.
- **Prueba GUT:** peón con `home` en `(0,0,0)`, árbol marcado o sitio en obra a `220 m`, `calor = 55`, `air = -6.0`: hoy `Decider.choose` lo manda a trabajar a 220 m, y estando a `220 m` con `calor = 25` sigue prefiriendo comer/trabajar sobre `abrigarse` (`< FREEZING = 15`).

---

### R-09 *(Diagnóstico, no letal por sí misma)* — `Needs.harm` aplica daño en orden fijo `"hambre"` → `"sed"` → `"frío"` y enmascara muertes por frío

- **Archivo y líneas:** `src/people/needs.gd:49-54` y `src/people/people_sim.gd:457-460`.
```gdscript
# src/people/needs.gd:49-54
static func harm(p: Person, hours: float) -> Dictionary:
	var out := {}
	if value(p, SATIETY) <= 0.0: out["hambre"] = PeopleBalance.STARVE_PER_HOUR * hours
	if value(p, THIRST) <= 0.0: out["sed"] = PeopleBalance.DEHYDRATE_PER_HOUR * hours
	if value(p, WARMTH) <= 0.0: out["frío"] = PeopleBalance.FREEZE_PER_HOUR * hours * (1.3 if "friolento" in p.traits else 1.0)
	return out

# src/people/people_sim.gd:457-460
		var harm := Needs.harm(p, hours)
		for cause in harm:
			hurt(p, harm[cause], cause)
			if p.health <= 0.0: return
```
- **Muertes distorsionadas (6):** `Nerea` (1234 d54, reportada `sed`), `Pelayo` (314 d55, `hambre`), `Gaspar` (314 d83, `sed`), `Íñigo` (4242 d26, `hambre`), `Elio` (4242 d78, `hambre`), `Elio` (77 d81, `sed`).
- **Qué falla:** en las 6, el aldeano pasó 7–11 h caminando con `calor 0` (`-6 HP/h`), perdiendo 60–85 % de su vida por frío; pero como `hambre` y `sed` se evalúan antes que `frío` en `for cause in harm:`, si el golpe que cruza `health <= 0` cae en `hambre` (`-2/h`) o `sed` (`-4/h`), la muerte queda registrada como hambre o sed (y hace fallar las reglas vigiladas de la sonda con 1749 raciones o pozo a mano).
- **Certeza:** `Seguro`. **Severidad:** `baja`. **Clase de error:** `Orden dependiente / diagnóstico engañoso`.
- **Prueba GUT:** persona con `health = 1.0`, `saciedad = 0`, `hidratacion = 0`, `calor = 0`: `harm()` da `hambre = 0.2`, `sed = 0.4`, `frío = 0.6`, pero `think()` mata por `"hambre"` o `"sed"` antes de aplicar `"frío"` (el daño mayor) en el mismo tick.

---

## Pregunta 3. Las `(b)` — qué hizo mal el jugador emulado (`tools/sondas/partida_emulada.gd`)

Las **28 muertes primarias `(b)`** (y el contexto geométrico de la mayoría de las `(a)`) provienen de **6 fallas del jugador emulado** en `tools/sondas/partida_emulada.gd`, que **deben arreglarse en el jugador emulado y NO en la simulación**.

### Tabla de distancias exactas medidas en las 4 aldeas (`auto.json` de cada semilla)

| Semilla | Casa / obra crítica | Dist. al campamento | Pozo más cerca | Leñera más cerca | Comida más cerca (granero/dep./merc.) | Curandera | Obra lejana sin casa asociada |
|---|---|---:|---:|---:|---:|---:|---|
| **77** | `choza 13` (pescador) | **231.8 m** | `pozo#18` **173.3 m** (`pozo#11` 225.8 m) | `lenera#32` 10.0 m (**241.0 m** del pueblo!) | `deposito#1` **201.4 m** (`granero#20` 222.7 m) | **212.9 m** | `salina#33` **271.4 m**, `pescador#49` **260.4 m**, `horno_tejas#38` **159.6 m** |
| **77** | Chozas del pueblo (`6,8,10,15,17,19,36,39`) | 36.9–77.7 m | `pozo#11` **6.9–33.8 m** | `lenera#14` **48.9–68.5 m** | **7.0–25.3 m** | 16.9–32.7 m | *(leñera#32 a 237–246 m las atrajo en Invierno 3)* |
| **314** | `choza 11` (1.er pescador) | 112.6 m | `pozo#24` 6.8 m | `lenera#23` 10.0 m | `granero#25` 95.7 m | 97.9 m | **`pescador#49` a 267.1 m** (233 m de choza 11, **299 m** de choza 8, **333 m** de choza 47) |
| **1234** | `choza 8` (pueblo) | 36.9 m | `pozo#16` 33.8 m | `lenera#7` 35.7 m | `granero#17` 25.3 m | 57.0 m | **`pescador#46` a 261.7 m** (**231 m** de choza 8), `mina_hierro#51` 170.1 m |
| **4242** | `choza 13` (1.er pescador) | **158.0 m** | **214 m** hasta d40 (`pozo#42` 6.9 m desde d40) | `lenera#29` 10.0 m (desde d19; antes **212 m**) | `deposito#1` **182.5 m** (`nabos` camp. **157 m**) | **201.0 m** | **`pescador#45` a 179.1 m** (**220 m** de choza 15) |

---

### E-01 — `_village_fields()` se clava para siempre en la primera granja sin espacio y mata de hambre a toda la semilla 77 (15 muertes primarias `(b)`)

- **Archivo y líneas:** `tools/sondas/partida_emulada.gd:1816-1824, 1839-1863`.
```gdscript
# tools/sondas/partida_emulada.gd:1839-1863
	var target: Dictionary = {}
	for fm in farms:
		if int(per_farm.get(int(fm.id), 0)) < FARM_CELLS - 20 and (target.is_empty() or int(per_farm.get(int(fm.id), 0)) < int(per_farm.get(int(target.id), 0))): target = fm
	if target.is_empty(): return
	...
	for side in [7, 6, 5]:   # limpio, del más grande al más chico
		var q := _field_spot(target.pos, side, side)
		...
	for side in [7, 6]:   # despejando
		var c := _field_spot_clearing(target.pos, side)
```
- **Qué hizo mal:** en semilla 77, `granja 1` (`obra 2`) solo pudo alojar `campo 1` (7×7 = **49 celdas**) y `campo 2` (lino); alrededor no cabía ningún otro campo. `granja 2` (`obra 16`, terminada el día 15) recibió `campo 3` (5×5 = 25) y `campo 4` (5×5 = 25) = **50 celdas**. Desde el día 17 al 84, `per_farm[2] (49) < per_farm[16] (50)`, por lo que `target` eligió **siempre `obra 2`**, falló los dos bucles y retornó **sin probar nunca `obra 16`** (que tenía 146 celdas libres de capacidad) ni intentar `5×5` despejando ni construir una 3.ª granja. Además, `L1816-1824` busca trigo solo alrededor de `farms[0]`, así que semilla 77 jamás tuvo trigo. Resultado: **99 celdas de comida** (contra 415 en 314, 307 en 1234 y 381 en 4242), solo 409 nabos + 233 habas cosechados (vs 1279–1435 nabos + 766–846 habas) → `0 raciones` el día 79 → **15 muertes directas de hambre** (extinción total `gente=0` el día 84).
- **Certeza:** `Seguro`. **Severidad:** `alta`. **Clase de error:** `Bucle / selección bloqueada en el jugador emulado`.

---

### E-02 — `_fisher_house()` planta `choza 13` aislada a 158–232 m sin pozo ni comida cerca (7 muertes primarias `(b)` + co-factor en 17 más)

- **Archivo y líneas:** `tools/sondas/partida_emulada.gd:1314-1321, 1479-1494`.
```gdscript
# tools/sondas/partida_emulada.gd:1314-1315, 1479-1489
	if not jobs_sites.has("pescador") and clock.day >= village_from + 4:   # sin costa a 160 m: más lejos, con su casa al lado
		var far_at := _job_spot("pescador", "pesca", 2, 280)
...
func _fisher_house() -> void:
	...
	var at := _spot_around("choza", hut.pos, 7, 40)
```
- **Qué hizo mal:** en las semillas donde la costa queda lejos (77: **226 m**; 4242: **169 m**), el jugador emulado pone `pescador` y una única `choza 13` al lado **sin construir junto a ella un pozo ni un granero/puesto de comida**. Al quedar toda la comida a **157–223 m** (> `HOME_STOCK_M = 70 m`), sus residentes **no pueden llenar la despensa** (`despensa 0/12`) y en invierno deben hacer caminatas de 315–440 m ida y vuelta solo para comer o beber. Explica **7 muertes primarias `(b)`** (`Benita 4242`, `Bermudo/Dorotea/Nerea/Teresa/Caetano/Urraca` en 77) y fue el escenario que disparó 17 muertes `(a)` más (8 de las 10 muertes de 4242 y 15 de las 39 de 77 fueron residentes de `choza 13`).
- **Certeza:** `Seguro`. **Severidad:** `alta`.

---

### E-03 — `VILLAGE_PLAN` pone un SEGUNDO pescador a 179–267 m al final del otoño y SIN casa al lado (6 muertes primarias `(b)`)

- **Archivo y líneas:** `tools/sondas/partida_emulada.gd:1287, 1480, 1582, 1637`.
```gdscript
# tools/sondas/partida_emulada.gd:1287, 1480, 1637
	["pescador", 24, 13, "lugar", ""], ...
...
func _fisher_house() -> void:
	if fisher_house >= 0 or ...: return
...
			"pescador": at = _job_spot(tipo, "pesca", 2, 280)
```
- **Qué hizo mal:** el 2.º pescador del plan (`obra 46` a **261.7 m** en 1234 día 40; `obra 49` a **267.1 m** en 314 día 42; `obra 45` a **179.1 m** en 4242 día 44; `obra 49` a **260.4 m** en 77 día 77) se coloca **sin casa** (porque `fisher_house >= 0` impide poner una segunda) y **al final del otoño**, dejando a los peones construyéndolo/acarreando troncos y luego al pescador trabajando a **220–333 m** de su casa en pleno invierno! Explica el **100 % de las muertes de semilla 1234 (1/1: Nerea)**, el **100 % de las muertes de semilla 314 (3/3: Yago, Pelayo, Gaspar)**, **Caetano (4242 d53)** y (con `salina#33` a 271 m) **Leandro (77 d52)**.
- **Certeza:** `Seguro`. **Severidad:** `alta`.

---

### E-04 — `_play_well()` solo pone pozos reactivamente tras disentería y en la posición del enfermo

- **Archivo y líneas:** `tools/sondas/partida_emulada.gd:381-405`.
```gdscript
# tools/sondas/partida_emulada.gd:381-386
func _play_well() -> void:
	if wells.size() >= 2: return
	var at := Vector3.INF
	for p in m.people.all():
		if p.sick == "disenteria": at = p.position
```
- **Qué hizo mal:** nunca pone un pozo junto a `choza 13` al construirla. En 4242, `pozo#42` recién se construyó el día 40 (dejando todo el Invierno 1 sin pozo cerca de `choza 13`). En 77, Lope enfermó junto al lago este (`(600.7, 324.5)`), así que `pozo#18` quedó **161.8 m** al ENE del campamento y **173.3 m** al SE de `choza 13` — en medio de la nada, dejando a `choza 13` a 173 m del agua toda la partida y actuando como trampa para `Rodrigo`, `Nerea`, `Delfina`, `Marina`, `Caetano`, `Mencía`, `Urraca`, `Fabián`.
- **Certeza:** `Seguro`. **Severidad:** `media`.

---

### E-05 — `_village_firewood()` pone una leñera a 241 m del pueblo junto a `_worst_served_home` (`choza 13`)

- **Archivo y líneas:** `tools/sondas/partida_emulada.gd:1964-1974, 1996`.
```gdscript
# tools/sondas/partida_emulada.gd:1964-1974, 1996
func _worst_served_home(leneras: Array) -> Vector3:
	...
		for l in leneras: best = minf(best, Vector2(sd.pos.x - l.pos.x, sd.pos.z - l.pos.z).length())
		if best > worst: ...
...
	var at := _job_spot("lenera", "arbol", 8, 160, _worst_served_home(leneras))
```
- **Qué hizo mal:** para acercar leña a 1 choza aislada (`choza 13`), puso `lenera#32` a **241 m al norte** del pueblo en semilla 77 (y `lenera#29` a 157 m en 4242). En semilla 77, cuando se agotó la leña local en Invierno 3, esa pila aislada a 241 m (combinada con `R-05`) atrajo a 7 habitantes del pueblo a caminar 222–246 m hacia el norte y congelarse (`Aldonza`, `Elio`, `Ximena`, `Yago`, `Teodric`, `Guiomar`, `Brisa`).
- **Certeza:** `Seguro`. **Severidad:** `media`.

---

### E-06 — `_play_harvest()` marca árboles para talar en pleno invierno sin tope de distancia

- **Archivo y líneas:** `tools/sondas/partida_emulada.gd:651-665`.
```gdscript
# tools/sondas/partida_emulada.gd:651-665
	if not first:
		...
		if want > 0:
			var near: Array = []
			for i in m.harvest.nodes.size():
				if m.harvest.nodes[i].tipo == "arbol" and not h.gone.has(i) and not h.marked.has(i):
					near.append([Vector2(h.nodes[i].pos.x, h.nodes[i].pos.z).distance_to(c), i])
			near.sort_custom(func(a, b): return a[0] < b[0])
			var got: int = h.mark(near.slice(0, want + 2).map(func(e): return e[1]), true)
```
- **Qué hizo mal:** al agotarse los árboles cercanos alrededor del campamento, marca árboles cada vez más lejos (150–210 m) incluso en los días de helada (semilla 77 días 21, 50, 51, 78, 81), enviando peones a talar en pleno invierno (`Quiteria d24` a 150 m, `Rodrigo d51` a 186 m, `Mencía d81` a 190 m, `Bermudo d81` a 209 m, `Leonor d81` a 190 m, `Sancha d82` a 180 m).
- **Certeza:** `Seguro`. **Severidad:** `media`.

---

## Pregunta 4. Caso aparte: el corte por frío que interrumpe ir a comer o a tomar (`PeopleSim._urgent`, H13-08)

**Cuántas muertes salen de ese corte / ir y volver:**
En las 4 semillas de 84 días, el corte por frío de `PeopleSim._urgent` (`src/people/people_sim.gd:1585-1596`) interrumpiendo un plan activo de `"comer"` o `"beber"` está **directamente verificado en la traza en 20 de las 53 muertes (37.7 %)** — y en **15 de las 23 muertes con comida disponible (65.2 %!)**.

Desglose exacto de las **20 muertes** (más 1 caso afín):

1. **5 muertes donde H13-08 es la causa primaria directa (o conjunta):**
   - **Íñigo (4242 d26, hambre):** cortado a **~7 m** de los nabos (`d26 03h: destino a 12 m` → `04h: calor 8`), devuelto **140 m** con `com 0, agua 11`.
   - **Elvira (4242 d27, sed):** cortada a **~4 m** de los nabos (`d26 21h: destino a 19 m` → `22h: en (488, 430), calor 9`), devuelta 42 m a choza 8 sin agua.
   - **Aldo (4242 d29, frío):** **bucle clásico de ida y vuelta** — cortado a **37 m** de los nabos estando sano (`d28 04h`, `vida 100`), devuelto 119 m (contrajo resfrío y bajó a `vida 47`), repitió el viaje de 167 m enfermo, cortado otra vez tras 1 nabo (`d29 01h–03h`) y murió volviendo.
   - **Delfina (77 d79, frío):** *(conjunta con R-07)* cortada **literalmente a 0 m del pozo** (`d79 01h: en (600, 326), movió 8 m`, `calor 10`), devuelta **222 m** con `agua 0`.
   - **Marina (77 d80, sed):** tras caminar 128 m al pozo, cortada a **40 m** del agua (`d80 11h: calor 10, agua 0`) y devuelta **128 m** a choza 13 vacía.

2. **2 muertes donde H13-08 fue co-factor decisivo a 0–4 m del alimento (muriendo a 10–22 m de casa):**
   - **Gaspar (314 d83, sed):** cortado a **0 m** del pescado fresco (`d83 02h: en (364, 800), calor 5`), devuelto 230 m sin comer; murió a **10 m** de su casa (`vida 1`, cuando comer le habría ahorrado ~14 HP de hambre).
   - **Caetano (4242 d53, frío):** ya en `se sienta a comer` (`d53 00h: en (430, 573), destino a 4 m`), cortado a `01h` (`movió 0 m, calor 13`) sin comer y devuelto 204 m; murió a **22 m** de casa.

3. **2 muertes con corte a mitad de la comida (tras solo 1 nabo de 3):**
   - **Benita (4242 d25, frío):** `d24 22h` `come nabos` → cortada tras 1 nabo (`com 0 → 22`, `calor 7`) soltando los otros 2.
   - **Hortensia (4242 d53, frío):** `d52 23h` `come nabos` → cortada tras 1 nabo (`com 4 → 16`, `calor 0`) al iniciar vuelta de 172 m.

4. **10 muertes donde H13-08 agravó el bucle / impidió comer o beber en el camino o junto al pozo:**
   - **Dorotea (77 d52, frío):** cortada a **18 m** de la galleta (y ~15 m de `pozo#11`) y devuelta 199 m con `com 0`.
   - **Nuño (4242 d58, sed):** cortado yendo al grano (`d57 18h`) y luego cortado a **6 m del pozo** (`d58 00h → 01h`, `movió 0 m`) para volver al bucle de puerta `R-03`.
   - **Tirso (77 d81, frío):** cortado a **15 m** de `pozo#11` (`d81 10h → 11h`) y mandado 208 m al norte a choza 13 sin leña.
   - **Mencía (77 d81, sed):** cortada a **42 m** de `pozo#18` (`d80 23h`) y devuelta 190 m.
   - **Teresa (77 d57, sed):** cortada tras caminar 76 m hacia comida al subir el aire (`d57 08h`), devuelta 76 m a choza 13 sin leña ni agua.
   - **Nerea (77 d57, frío):** cortada yendo a pescado salado (`d57 09h`) al subir el aire, devuelta a choza 13 vacía.
   - **Urraca (77 d81, hambre):** cortada yendo a `pozo#18` (`d81 12h`) al subir el aire, devuelta a choza 13 vacía.
   - **Leonor (77 d81, frío):** cortada yendo al pozo (`d81 02h`), devuelta 123 m.
   - **Quiteria (77 d24, frío):** cortada tras elegir `va a buscar nabos` en `(582, 593)` (`d23 23h → d24 00h`, perdiendo 1.5 h parada en `(582, 593)`).
   - **Yago (314 d53, frío):** cortado yendo a `va a buscar grano` (`d53 03h`, quedando parado 16 s `pensando` antes de retomar camino a casa).

5. **1 muerte donde `_urgent` cortó `"comer"` cuando el aldeano YA iba caminando a su propia choza cálida:**
   - **Aldo (77 d52, frío):** iba `va a comer a su choza` (`d52 04h–05h`); al cruzar `calor < 15` (`06h`), `_urgent` canceló el plan para sustituirlo por `tiene frío: va a su choza` (el mismo destino), causándole una pausa de 15 s (`pensando`, `calor 15 → 3`).

*(Caso afín no contabilizado en las 20 de `_urgent`: **Bermudo 77 d51**, que al terminar de comer con `agua 3, calor 13` y `pozo#11` a **12 m** recibió `abrigarse = 1.40 > beber = 1.08` por `decider.gd:1456` y marchó 218 m de vuelta sin beber esos 12 m).*

**Por qué ese ir y volver es tan letal:**
1. No hay **margen de finalización**: si ya está en `"comer"`/`"beber"` (o a `< 25–35 m` de la comida/pozo, o a menos metros del destino que de su casa), dar media vuelta desperdicia todo el calor ya gastado en la ida **sin recuperar hambre ni sed** y duplica la exposición al frío.
2. En el sentido inverso, cuando `choza 13` no tiene leña y el aire sube de `2°C` a `3°C` a media mañana, `Decider.warms_there` pasa repentinamente de `false` a `true` (porque `3 + 9 = 12°C` da `+2/h`), haciendo que `_urgent` corte a quien iba a comer/beber para encerrarlo en una casa sin leña, sin comida y sin agua (`Teresa`, `Nerea`, `Tirso`, `Urraca`).

---

## Lo que revisaste y estaba bien

1. **Determinismo y paso fijo:** correr las 4 semillas de 84 días en `/tmp/salmar_gemini` con `traza=1 pobres=1 lejos=1` produjo exactamente las mismas 55 muertes (al minuto) y `0 errores de script` respecto a `/tmp/salmar_v13b/salmar_aldea/`.
2. **Gasto de necesidades caminando lejos de la cámara (`_walk_only` + `lod.walked`, `src/people/people_sim.gd:295-303`):** funciona de forma consistente y no pierde tiempo ni necesidades; de hecho, fue lo que sacó a la luz los viajes letales de 200–330 m que antes eran invisibles.
3. **Protección térmica adentro de una casa con leña (`Climate.HEARTH_C = 20.0`, `src/world/climate.gd:26, 63`):** ninguna de las 53 muertes ocurrió por congelarse adentro de una casa con leña; todas las muertes de frío adentro ocurrieron con `leña 0.0` (`Lope 77 d83`).
4. **Comer y beber adentro sin salir (`_eat_drink_inside`, `src/people/people_sim.gd:1533-1558`):** funciona correctamente cuando la casa tiene despensa y agua; los habitantes de las casas del pueblo con despensa y pozo a `< 35 m` sobrevivieron los 3 inviernos completos en las semillas 1234, 314 y 4242 salvo cuando salieron a >180 m por `obra 46/49/45`, `curarse` o `lenera#32`.
5. **Casas del pueblo en las 4 semillas:** en las 4 semillas las chozas sobre la calle quedaron bien servidas (pozo a 6.9–33.8 m, comida a 7.0–32.9 m, leñera local a 23–68 m, curandera a 17–57 m). En semilla 1234 (sin `choza 13` lejana porque `obra 9` quedó a 104.5 m con `choza 11` a 98.3 m bien abastecida por mercado a 23.5 m, pozo a 17 m y leñera a 10 m) murieron **0 residentes** por su vivienda en 84 días (la única muerte fue Nerea acarreando al 2.º pescador a 231 m).
6. **Alertas `lleva 16 s de juego helado sin ir a calentarse (pensando)` en `## Fallas`:** verificado en `tools/sondas/partida_emulada.gd:598-609` que a `×30` con `FAR_EVERY = 8`, `idle_since` suma `FAR_EVERY * game_dt` al umbral (`L608`), mientras `freezing_since` compara contra `15.0` fijo (`L601`), por lo que la mayoría de esas alertas de 16 s son efecto del muestreo LOD de `partida_emulada.gd` (aunque cuando coinciden con un corte innecesario de `_urgent`, como en `Aldo 77 d52` y `Yago 314 d53`, suman segundos valiosos parados a la intemperie).
