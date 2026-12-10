# Auditoría Salmar — Fase 16: Las fuentes de comida (medirlas y buscar otras)

- **Rama auditada:** `reinicio` (árbol de trabajo en commit `7c5d4aa`, solo lectura salvo este informe).
- **Motor:** Godot 4.7.2 / GDScript 2.0.
- **Sondas ejecutadas (una sola vez, fuera del repo):**
  - `tools/sondas/medir_comida.gd` (`semilla=1234`, `paso=fijo`, 3 días de campamento, días 8–10).
  - `SALMAR_TMP=/tmp/salmar_gemini SALMAR_AGENTE=gem_ tools/sondas/aldea.sh 84 muestra:77 muestra:314 muestra:1234 muestra:4242` (4 partidas de 84 días en paralelo, 842 s, `0` errores de script; los registros `.md`/`.log` y los libros de cuentas `auto.json` de esa misma corrida).
- **Alcance:** Parte A (medición por fuente, tabla de personas alimentadas por trabajador y estación, balance de las cuatro aldeas a los días 28, 56 y 84, fuentes que sobran o no sirven y 10 errores `seguro` en formato Regla 8); Parte B (investigación histórica y de diseño para aldea medieval costera de clima frío, con las 5 mejores candidatas ordenadas, 6 secundarias y 4 descartadas en voz alta por ser comida gratis o redundantes; todos los números propuestos llevan **`PROPUESTO`**).

---

# PARTE A. Medir lo que hay

## A.1. Referencia: cuánto come una persona por día

| Medición | Raciones/pers/día | Saciedad/pers/día | Origen |
|---|---:|---:|---|
| Campamento (8 aldeanos, días 8–10, comida del naufragio) | **2,04** (1,63 sentadas; 1,38 tragos) | ~72,1 | **`[medir_comida.gd]`** (semilla 1234, 0 muertes) |
| Aldeano en reposo/campamento (8 h duerme ×0,5, 14 h quieto ×1,0, 2 h camina ×1,3) | 1,95 (de saciedad 37) | **72,1** | **`[código]`** (`people_balance.gd:413-418`, `needs.gd:33-40`) |
| Trabajador activo (8 h duerme, 10 h trabaja, 6 h camina) | 2,06 (de saciedad 37) | **76,3** | **`[código]`** (`SATIETY_PER_HOUR = 3,5`; `gloton` ×1,15) |
| Trabajador de caminatas largas (8 h duerme, 6 h trabaja, 10 h camina) | 2,18 (de saciedad 37) | **80,5** | **`[código]`** |
| **Promedio medido en las 4 aldeas activas (9.047 personas-día)** | **2,31** (rango 2,29–2,32) | **77,8** (rango 77,0–79,8) | **`[corrida 84d]`** (`Ledger` de `77`, `314`, `1234`, `4242`) |
| Estimación de `Stocks.days_left` (`SATIETY_PER_HOUR * 24`) | 2,27 (de saciedad 37) | **84,0** | **`[código]`** (`stocks.gd:542`, +8 % conservador) |

**Claves del consumo y la podredumbre (`[código]`):**
- **Año:** 4 estaciones de `7` días = `28` días (`src/core/clock.gd:21-26`); 1 día = `24` h de juego (`20 s`/h = `480 s`/día; la noche es solo visual y acelera `NIGHT_PACE`).
- **Sin sobrecosto invernal de hambre:** la saciedad baja igual en las cuatro estaciones (un trabajador activo gasta `~77,8` saciedad/día = `~2.178` saciedad/año en las 4 aldeas).
- **Podredumbre estacional (`Climate.SEASON_C = [11, 19, 9, -2] °C`, `PeopleBalance.rot_factor` en `people_balance.gd:133-147`):**
  - Primavera (+11 °C): **`0,758×`** al aire (`0,379×` bajo techo `HOME_ROT = 0,5`; `1,213×` bajo lluvia).
  - Verano (+19 °C): **`1,320×`** al aire (`0,660×` bajo techo; `2,111×` bajo lluvia).
  - Otoño (+9 °C): **`0,660×`** al aire (`0,330×` bajo techo; `1,056×` bajo lluvia).
  - Invierno (−2 °C): **`0,080×`** al aire (`0,040×` bajo techo) — el hielo congela la podredumbre ×16,5 respecto al verano.

---

## A.2. Ficha completa fuente por fuente

*(Semivida = días en que se pudre la mitad de una pila; «Ver aire / techo» y «Inv aire / techo» calculados de `people_balance.gd:98-147`. Todo edificio con `CAPPED_JOBS` o taller frena cuando su pila llega a `24` (`Crafts.FULL`), salvo la granja.)*

### 1. Provisiones del naufragio (no renovables: `galleta`, `manzanas`; renovables: `pescado`, `queso`)
- **Productor:** ninguno al inicio (`PeopleBalance.FOODS`: `85` galleta + `70` pescado salado + `50` queso + `50` manzanas = `255` raciones = `9.375` saciedad ≈ 14–16 días para los 8 iniciales). En `muestra=1` se inyectan además `3.100` raciones (`1.900` galleta, `900` pescado salado, `300` queso → `3.355` totales; `partida_emulada.gd:2426`).
- **Parámetros:** `galleta` (`sacia 35`, `sed 0`, `vida 240 d` → Ver `182/364 d`); `manzanas` (`sacia 25`, `sed +6`, `vida 24 d` → Ver `18/36 d`).
- **Nota:** ni `galleta` ni `manzanas` tienen edificio productor; sus pilas fijas del campamento y de cada `granero` quedan vacías el resto de la partida.

### 2. Recolección de bayas (`recolectora` + peones marcados)
- **Oficio / puestos / obra:** `choza de la recolectora` (`3 madera`, `45 s`, **2 puestos**, zona `50 m`, sin nivel de ayuntamiento). También las juntan peones si el jugador marca matas.
- **Insumos:** ninguno (solo matas en pie; `HARVEST.bayas`: `n = 4`, `s = 4,8 s` por mata).
- **Saciedad / sed / vida:** `sacia 22`, `sed +4`, `vida 6 d` (Ver `4,5 d` aire / `9,1 d` techo; Inv `75 / 150 d`).
- **Producción (`[código]`):** cada mata cuidada en zona vuelve a los `BERRY_TENDED_DAYS = 3` días (`harvest.gd:17`, vs `7` días sin puesto), dando `4 / 3 = 1,33` rac/mata/día en Prim–Oto y **`0` en Invierno** (`harvest.gd:156`). El cuello de botella son las matas dentro de los `50 m` (típicamente `6–15` matas → `8–20` bayas/día para toda la choza = `176–440` sac/día).
- **Distancia y riesgos:** hasta `50 m` dentro de zona (`~15–45 m` ida y vuelta); en verano/otoño se pudre rápido si queda al aire; las matas del bosque exponen al recolector a lobos y jabalíes (aunque `Decider` evita las que están dentro de zonas peligrosas).

### 3. Pesca (`pescador` → `pescado_fresco`)
- **Oficio / puestos / obra:** `choza del pescador` (`4 madera`, `50 s`, **2 puestos**, zona `22 m`, exige `costa ≥ 2` lugares de pesca, sin nivel de ayuntamiento).
- **Insumos:** ninguno (orilla de mar o lago). Cada pesca (`HARVEST.pesca`): `s = 26 s`, `n = 3` en Prim–Oto, **`FISH_WINTER_N = 1`** en Invierno (`people_balance.gd:399`).
- **Saciedad / sed / vida:** `sacia 40`, `sed 0`, **`vida 2,0 d`** (Ver **`1,5 d` aire / `3,0 d` techo**; bajo lluvia veraniega `0,95 d`!).
- **Agotamiento y regeneración (`harvest.gd:18-24, 160-175`):** cada lugar de pesca tiene `FISH_STOCK = 20` peces, descansa `FISH_REST_H = 3 h` tras cada pesca y repone **`FISH_REGEN_DAY = 2,0` peces/lugar/día**. En lago, **en invierno se hiela (`0`)** (`harvest.gd:159`); en mar sigue abierto.
- **Producción (`[código]` vs `[corrida 84d]`):**
  - *Pico con caladeros llenos (`[código]`):* ~6 viajes/día × `3` = **`18` peces/día/trabajador** (`720` sac/día = `9,25` pers) hasta vaciar los `20` peces/lugar.
  - *Régimen estacionario (`[código]`):* limitado por `2,0 × S` peces/día para toda la choza (`S` lugares en `22 m`, espaciados `5 m` → típicamente `4–8` lugares = `8–16` peces/día total). Con `S = 6`: `12` peces/día (`6,2` pers con 1 pescador; `3,1` pers/trab con 2). En invierno en mar: tope de tiempo `~6` peces/día/trab (`3,1` pers); en lago: **`0`**.
  - *Medido en las 4 aldeas (`[corrida 84d]`):* solo `46`, `414`, `432` y `248` pescados en 84 días (`0,68`, `4,06`, `4,04` y `2,56` peces/día-puesto en promedio anual — `1,3–2,1` pers/trabajador), y en **invierno** produjeron **`1, 0, 0, 0` pescados en 3 inviernos** (lagos helados o costas lejanas bloqueadas por helada `cant_return`). Además se pudrió el **13 %–44 %** (promedio **28 %**).
- **Distancia y riesgos:** costa muchas veces a `100–230 m` del campamento (`226 m` en semilla 77); frío/helada en orilla abierta; pudrición extrema si no hay `granero` a `≤ 80 m` (`PERISH_HAUL_M`) o `saladero`/`ahumadero`.

### 4. Caza (`cazador` → `carne` + `piel`)
- **Oficio / puestos / obra:** `cabaña del cazador` (`8 madera`, `55 s`, **1 puesto**, zona `55 m`, requiere Ayuntamiento N1).
- **Insumos:** **1 arco** (`BOW_SHOTS = 120` tiros) + **flechas** (`QUIVER = 10`, ~`1–3` por ciervo, ~`4` por jabalí). El naufragio da `2` arcos y `24` flechas (`SHIPWRECK_GEAR`); después exige `arquería` (`1 madera → 18 flechas`; `1 tablón + 1 lino → 1 arco`).
- **Saciedad / sed / vida:** `sacia 50`, `sed 0`, **`vida 3,0 d`** (Ver **`2,3 d` aire / `4,5 d` techo**).
- **Producción sostenible (`[código]`, `wildlife.gd:20, 30, 34`, `hunting.gd:14, 37`):**
  - *1 manchón de ciervos* (`tope 8`, `LIMIT = 3`, `r = 0,0625`, `SEASON_BIRTHS = [1,6, 1,2, 0,8, 0,4]`, `YIELD = 24 carne + 1 piel`): en equilibrio `N = 4`, nacen `0,125 × SB` ciervos/día = **`3,50` ciervos/año = `84` carne/año = `3,0` carne/día** (`150` sac/día = **`1,93` pers/año**; por estación: Prim `3,08`, Ver `2,31`, Oto `1,54`, Inv `0,77`).
  - *Si el jugador activa jabalí* (`tope 6`, `LIMIT = 2`, `r = 0,05`, `YIELD = 50 carne + 2 piel`): suma `+2,10` jabalíes/año = `+105` carne/año (`+2,41` pers/año), a cambio de alto riesgo de heridas/caída (`vida 90`, carga contra el cazador).
  - *Lobo defendido:* `3` carne + `1` piel (incidental).
- **Medido en las 4 aldeas (`[corrida 84d]`):** `96`, `144`, `120` y `96` de carne en todo el año 1 (`4–6` ciervos), y **`0` carne en los Años 2 y 3 en las 4 aldeas** por el bug **`H16-01`** (los ex-cazadores se fueron con los 2 arcos del naufragio en el bolsillo). De lo cazado se pudrió el **23 %–57 %** (promedio **40 %**), porque cada ciervo vuelca `24` trozos perecederos de golpe lejos del campamento.
- **Riesgos:** lobos (no sale si hay lobos cerca), carga de jabalí (heridas/muerte), agotamiento del manchón si se baja el límite, caminata cargando presa (`CARRY_SLOW = 0,72` / `0,60`).

### 5. Siembra (`granja` + campos → `nabo`, `habas`, `trigo/gavilla` → `grano`)
- **Oficio / puestos / obra:** `granja` (`6 madera`, `90 s`, **4 puestos**; `1` en automático en invierno para trilla; área `45 m`; requiere Ayuntamiento N1). Campos de `3×3` a `10×10` celdas de `4 m` (gratis en material, cuestan tierra fértil y semillas: inicio `10` de trigo/nabo/habas y `6` de lino; `SEED_KEEP = 0,15` se aparta de cada cosecha).
- **Trabajo por campo `7×7` (49 celdas, `FIELD_S = {arar: 5, sembrar: 3, cosechar: 4} s/celda`):** arar `245 s` (0,51 d-hombre), sembrar `147 s` (0,31 d-h), cosechar `196 s` (0,41 d-h) + acarreos ≈ **`1,8–2,5` días-hombre/campo/año** (más `~1,8` d-h de trilla para `~95` gavillas de trigo a `10 s`/gavilla). Un labrador atiende cómodamente **2 a 3 campos `7×7`** por año.
- **Rinde por campo `7×7` (suelo medio `0,65`, salud clima `0,92`, neto tras `15 %` semilla, `[código]`):**
  - **Nabo** (Prim, `6 d`, helada `0,0`, sequía `0,4`, suelo `−0,03`, `sacia 25`, `sed +2`, `vida 30 d` → Ver `22,7/45,5 d`): **`~149` nabos/año** (`3.725` sac/año → `1,72` pers/campo).
  - **Habas** (Prim, `8 d`, helada **`0,8`**, sequía `0,3`, suelo **`+0,02`**, `sacia 35`, `sed −2`, `vida 120 d` → Ver `91/182 d`): **`~112` habas/año** (`3.920` sac/año → `1,80` pers/campo).
  - **Trigo → Grano** (Oto→Ver, `10 d` sin contar invierno, helada `0,2`, sequía `0,4`, suelo **`−0,08`**, `rinde 4` gavillas/celda × `2` grano/gavilla; gavilla `vida 10 d` al aire, grano `sacia 40`, `sed −4`, **`vida 200 d`** → Ver `152/303 d`): **`~100` gavillas → `199` grano/año** (`7.960` sac/año → **`3,66` pers/campo**).
- **Medido en las 4 aldeas (`[corrida 84d]`):** fue el motor real de producción propia (`59 %–77 %` de toda la comida producida: `1.216–2.793` raciones por aldea en 84 d), pero casi todo en `nabo` y `habas` (`737–1.706` nabos, `479–1.144` habas) y muy poco `grano` (`0`, `188`, `94`, `196`), porque las rotaciones con trigo perdían un ciclo (`H16-04`) y los campos de expansión eran solo nabo/habas.
- **Riesgos:** helada tardía (destroza habas), sequía, cansancio por repetir cultivo (`−20 %/año` hasta `−60 %`), degradación del suelo, gracia de cosecha (`2 d` enteros, luego `−25 %/día`), lluvia pudriendo `gavillas` al aire (`10 d`), y en invierno tierra helada (`0` siembra/arado).

### 6. Cadena del pan (`molino` + `panaderia` → `harina` → `pan`)
- **Oficios / puestos / obras:** `molino` (`5 madera, 3 piedra`, 1 puesto, `2 grano → 2 harina` en `25 s`) + `panadería` (`5 madera, 4 piedra`, 1 puesto, `2 harina + 1 leña → 3 pan` en `30 s`), ambos en Ayuntamiento N2.
- **Efecto sobre el trigo (`[código]`):** `2 grano` (`80` saciedad, `vida 200 d`) + `1 leña` → **`3 pan` (`135` saciedad, `sed +2`, `vida 8 d` → Ver `6,1/12,1 d`)**: multiplica la saciedad del grano por **`+68,8 %`** (un campo `7×7` de trigo pasa de `3,66` a **`6,17` personas/año**) a cambio de **2 trabajadores**, **1/3 de atado de leña por pan** y pasar de `200 d` a **`8 d` de vida**.
- **Capacidad de taller (`[código]`):** 1 molinero (~14 tandas/d) procesa `~28 grano/d` (`28` harina/d); 1 panadero (~10 tandas/d con carga de leña) hornea `~30 panes/d` (`1.350` sac/d → `~17` pers en capacidad de horno, limitado en realidad por los campos de trigo y el tope de pila `24`).
- **Medido en las 4 aldeas (`[corrida 84d]`):** **`0, 9, 12 y 6` panes en 84 días!** Porque los aldeanos se comieron el **92 %–97 % del grano crudo** antes de que el molino lo muela (`H16-06`), y el mercado jamás reparte pan (`H16-03`).

### 7. Conservación (`salina` + `saladero` → `pescado`; `ahumadero` → `carne_ahumada` / `pescado_ahumado`)
- **`salina` + `saladero` (Ayuntamiento N2):**
  - `salina` (`3 madera, 2 piedra`, 2 puestos, costa salobre plana `ShorePlanner.salt_site`): `SALT_PER_HOUR = 0,2` sacos/h a 20 °C sin lluvia ni niebla ni noche (`0` con `≤ 4 °C`, lluvia o noche; la lluvia disuelve lo acumulado).
  - `saladero` (`4 madera`, 1 puesto): `1 pescado_fresco (40 sac, 2 d)` + `1/6 sal` → **`1 pescado salado (45 sac, sed −8, 160 d)`** (`+12,5 %` saciedad y `×80` duración).
  - **Medido en las 4 aldeas (`[corrida 84d]`):** **`0` sal y `0` pescado salado** en las 4 semillas (`314`, `1234`, `4242` no tuvieron lugar de salina a `<160 m`; en `77` quedó a `310 m` y dio `0` sacos en 19 días con gente).
- **`ahumadero` (Ayuntamiento N3 — muy tardío!):**
  - `6 madera, 2 piedra`, 1 puesto: `4 carne` o `4 pescado_fresco` + **`2 leña`** (`50 s`) → `4 ahumados` (misma saciedad `50` / `40`, **`vida 60 d`** → `×20` / `×30` duración). Cuesta **`0,5` atados de leña por ración** (compite duro con la calefacción invernal).
  - **Medido en las 4 aldeas (`[corrida 84d]`):** **`0, 4, 0, 0` raciones ahumadas** en 84 días (sin insumo a `<60 m` o sin construir a tiempo).

### 8. Ganadería (`gallinero` → `huevos`; `corral_cabras` → `leche` / `queso`)
- **`gallinero` (`4 madera`, `40 s`, 1 puesto, Ayuntamiento N2, `sites.gd:180-184`, `livestock.gd`):**
  - Trae `6` gallinas. Dan `0,5` huevo/gallina/día en Prim–Oto (`3,0` huevos/día × 21 d = **`63` huevos/año**), `0` en Invierno.
  - `huevos`: `sacia 15`, `sed 0`, `vida 14 d` (Ver `10,6/21,2 d`). Total bruto: **`945` saciedad/año** (**`0,43` personas** — menos de medio aldeano!).
  - **Consumo invernal:** `6 × 0,25 × 7 = 10,5 grano` (`420` sac en grano o `709` sac en pan). **Neto anual:** `+525` sac (`+0,24` pers) vs grano, o **`+236` sac (`+0,11` pers)** vs pan. Sin grano muere 1 gallina cada 2 días (`STARVE_DAYS = 2`).
  - **Medido (`[corrida 84d]`):** `0, 12, 0, 0` huevos en 84 días; murieron **13 de 24 gallinas** de hambre (`6/6` en semilla 1234, dejando `12` huevos atrapados adentro por **`H16-05`**).
- **`corral_cabras` (`6 madera`, `50 s`, 1 puesto, Ayuntamiento N2, `sites.gd:190-196`, `livestock.gd`):**
  - Trae `4` cabras. Dan `0,75` leche/cabra/día en Prim–Oto (`3,0` leche/día × 21 d = **`63` leche/año**), `0` en Invierno.
  - `leche`: `sacia 20`, `sed +8`, `vida 2,0 d` (`piso = 4` reservado para quesería). Receta queso: `4 leche + 1 sal (45 s) → 2 queso` (`sacia 40`, `sed 0`, `vida 60 d`). Total bruto: **`1.260` saciedad/año** (`~31` quesos + `15–16` sal = **`0,58` personas** — tampoco alimenta al cabrero!).
  - **Consumo invernal:** `4 × 0,5 × 7 = 14 gavillas` (= `28 grano` = `1.120` sac en grano, o **`1.890` sac en pan!**). **Neto anual:** **`+140` sac (`+0,06` pers) vs grano** y **`−630` sac (`−0,29` pers — DESTRUYE COMIDA!) vs pan**, además de gastar `15–16` sacos de sal.
  - **Medido (`[corrida 84d]`):** **`0` puestos** en las 4 aldeas (bloqueado por la falta de `salina`).

---

## A.3. Tabla central: ¿a cuántas personas alimenta 1 trabajador por estación?

*(Referencia: 1 aldeano activo consume **`77,8` saciedad/día** según las 4 aldeas de 84 días; contra `Stocks.days_left` = `84,0`, las cifras bajan ~7 %. Salvo donde dice `[corrida 84d]`, las cifras salen de `[código]`.)*

| Fuente (oficio / cadena) | Saciedad / rac | Vida aire (Ver / Inv) | Primavera | Verano | Otoño | Invierno | Prom. anual / trab. | Medido `[corrida 84d]` (prom. anual) | Origen y cuello de botella |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| **Bayas** (`recolectora`, 1 trab., 10 matas en 50 m) | 22 | 4,5 d / 75 d | **3,8** | **3,8** | **3,8** | **0,0** | **2,8** | *~4,0–6,0* *(mezclado con peones)* | `[código]` (si trabajan 2, cada uno rinde la mitad: `1,9` Prim–Oto) |
| **Pesca pico** (`pescador`, 1 trab., caladero lleno) | 40 | 1,5 d / 25 d | **9,3** | **9,3** | **9,3** | **3,1** *(mar)* / **0,0** *(lago)* | *(transitorio)* | — | `[código]` dura hasta vaciar `20` peces/lugar |
| **Pesca estacionaria** (`pescador`, 1 trab., `S = 6` lugares) | 40 | 1,5 d / 25 d | **6,2** | **6,2** | **6,2** | **3,1** *(mar)* / **0,0** *(lago)* | **5,4** *(mar)* / **4,6** *(lago)* | **1,3 – 2,1** *(Inv: **0,0**)* | `[código]` (`2×S` peces/d; con 2 trab. = mitad c/u); `[corrida 84d]` pierde 28 % podrido y lagos helados |
| **Caza — ciervo** (`cazador`, 1 manchón `N = 4`) | 50 | 2,3 d / 38 d | **3,1** | **2,3** | **1,5** | **0,8** | **1,9** | **~0,9** *(Año 1)* / **0,0** *(Años 2–3)* | `[código]` techo logístico manada; `[corrida 84d]` rota por `H16-01` + 40 % podrido |
| **Caza — ciervo + jabalí** (`cazador`, si activa jabalí `N = 3`) | 50 | 2,3 d / 38 d | **+3,9** (7,0) | **+2,9** (5,2) | **+1,9** (3,5) | **+1,0** (1,7) | **4,3** | *(no activado)* | `[código]` alto riesgo heridas/muerte + pudrición masiva |
| **Siembra — Nabo** (`granja`, 1 campo `7×7`, anualizado) | 25 | 22,7 d / 375 d | *(siembra)* | *(cosecha)* | — | *(0)* | **1,7 / campo** (~**4–5 / lab.**) | **~3,5 – 4,5 / lab.** *(mezcla nabo+habas)* | `[código]` 1 labrador atiende ~2,5–3 campos `7×7` |
| **Siembra — Habas** (`granja`, 1 campo `7×7`, anualizado) | 35 | 90,9 d / 1500 d | *(siembra)* | *(cosecha)* | — | *(0)* | **1,8 / campo** (~**4–5 / lab.**) | *(incluido arriba)* | `[código]` frágil a helada (`0,8`), repone suelo (`+0,02`) |
| **Siembra — Trigo → Grano** (`granja`, 1 campo `7×7`, anualizado) | 40 | 152 d / 2500 d | *(crece)* | *(cosecha)* | *(siembra)* | *(trilla)* | **3,7 / campo** (~**8–10 / lab.**) | **~0,6 – 1,3 / granja** *(solo 1 cosecha/84 d)* | `[código]` gasta suelo (`−0,08`); `[corrida 84d]` solo 1 campo de trigo |
| **Trigo → Harina → Pan** (1 campo `7×7` + cuota molino/panadería) | 45 | 6,1 d / 100 d | — | — | — | — | **6,2 / campo** *(+69 % sobre grano)* | **< 0,1** *(0–12 panes en 84 d)* | `[código]` exige leña (`0,33/pan`) y 2 talleres; `[corrida 84d]` casi sin uso (`H16-06`, `H16-03`) |
| **Saladero** (añadido sobre `pescado_fresco`, con `salina`) | 45 | 121 d / 2000 d | *(+12,5 % sac)* | *(+12,5 % sac)* | *(+12,5 % sac)* | *(sin sal nueva)* | **conserva** (×80 vida) | **0,0** *(0 sal en 4 aldeas)* | `[código]` + `[corrida 84d]` |
| **Ahumadero** (añadido sobre carne/pescado, `0,5` leña/rac) | 50 / 40 | 45,5 d / 750 d | *(+0 % sac)* | *(+0 % sac)* | *(+0 % sac)* | *(+0 % sac)* | **conserva** (×20–30 vida) | **0,0** *(4 rac en 1/4 aldeas)* | `[código]` + `[corrida 84d]` |
| **Gallinero** (`gallinero`, 6 gallinas, 1 trab.) | 15 | 10,6 d / 175 d | **0,58** | **0,58** | **0,58** | **0,0** *(come grano)* | **0,43 bruto** (**+0,24 neto** vs grano / **+0,11** vs pan) | **0,00 – 0,03** *(13/24 muertas)* | `[código]` + `[corrida 84d]`: **no alimenta ni a su trabajador** |
| **Corral de cabras** (`corral_cabras`, 4 cabras, 1 trab., leche o queso) | 20 / 40 | 1,5 d / 45,5 d *(queso)* | **0,77** | **0,77** | **0,77** | **0,0** *(come gavillas)* | **0,58 bruto** (**+0,06 neto** vs grano / **−0,29** vs pan!) | **0,0** *(0 puestos en 4 aldeas)* | `[código]`: **destruye comida neta frente al pan** |

---

## A.4. Las cuatro aldeas de 84 días (días 28, 56 y 84)

### Qué NO dicen los registros `.md`/`.log` de `aldea.sh` (qué falta registrar)

Si se leen únicamente `muestra_<sem>.md` y `muestra_<sem>.log`, **NO es posible** contestar la pregunta de la fase para los días 28 y 56, porque faltan estos registros en `tools/sondas/partida_emulada.gd`:
1. **Sin corte por tipo de comida en los días 28 y 56:** `## Lo cosechado, lo comido y lo podrido` (`partida_emulada.gd:1250`) solo imprime `produced`, `eaten`, `used` y `spoiled` una vez al final (día 84 o muerte). La tabla diaria solo imprime el total `raciones` en pilas.
2. **Sin inventario por tipo de comida que sobró** (ni en los días 28/56 ni al día 84): no separa qué quedó en pilas vs qué quedó en despensas de casas y puestos de mercado (por eso `aldea.sh` reporta `raciones = 820 / 1092 / 958` al día 84, mientras el `Ledger` guarda `874 / 1144 / 1012` incluyendo despensas).
3. **Sin separación entre comida inicial (`255` del naufragio + `3.100` de `muestra=1`) y comida producida:** dificulta ver de un vistazo si la aldea se sostiene sola.
4. **Sin desglose de producción ni podredumbre por estación ni por edificio:** `podre=1` existe como bandera opcional (`_trace_rot`), pero no corre en `aldea.sh` por defecto; tampoco se vuelca `SiteOutput` por edificio/estación.

Afortunadamente, la misma corrida autoguarda `auto.json` con el libro de cuentas diario (`Ledger`, `secciones.cuentas.dias`, días 1 a 84 — o 1 a 81 en semilla 77). Todas las tablas siguientes salen **directamente de esa misma corrida (`auto.json` + `.md`)**, separando **Inicial (`galleta`, `pescado`, `queso`, `manzanas`, dado que se produjeron `0` salados y `0` quesos en las 4 aldeas)** de **Producción propia**.

### Resumen comparativo de las 4 aldeas (días 28, 56 y 84)

| Semilla | Corte | Gente | Comido acum. (rac) | % Inicial (naufr.+muestra) | % Producido propio | Podrido acum. (rac) | % Podrido de lo salido | Sobró `hay` (pilas+desp.) | Sobró `aldea.sh` (pilas) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **77** | Día 28 | 26 | 1.245 | 66,8 % | 33,2 % | 291 | 18,9 % | 2.279 | 2.210 |
| **77** | Día 56 | 34 | 3.173 | 69,1 % | 30,9 % | 445 | 12,3 % | 794 | 746 |
| **77** | **Día 81*** | **0** *(extinta)* | **5.088** | **58,8 %** | **41,2 %** | **501** | **9,0 %** | **0** | **0** |
| **314** | Día 28 | 28 | 1.272 | 57,7 % | 42,3 % | 423 | 25,0 % | 2.442 | 2.410 |
| **314** | Día 56 | 30 | 3.192 | 51,3 % | 48,7 % | 618 | 16,2 % | 1.551 | 1.498 |
| **314** | **Día 84** | **31** | **5.256** | **47,3 %** | **52,7 %** | **858** | **14,0 %** | **874** | **820** |
| **1234** | Día 28 | 28 | 1.285 | 49,6 % | 50,4 % | 327 | 20,3 % | 2.458 | 2.415 |
| **1234** | Día 56 | 31 | 3.330 | 47,6 % | 52,4 % | 536 | 13,9 % | 1.626 | 1.571 |
| **1234** | **Día 84** | **32** | **5.436** | **44,4 %** | **55,6 %** | **783** | **12,6 %** | **1.144** | **1.092** |
| **4242** | Día 28 | 25 | 1.203 | 70,6 % | 29,4 % | 356 | 22,8 % | 2.433 | 2.384 |
| **4242** | Día 56 | 29 | 3.070 | 50,9 % | 49,1 % | 620 | 16,8 % | 1.638 | 1.587 |
| **4242** | **Día 84** | **32** | **5.112** | **49,1 %** | **50,9 %** | **882** | **14,7 %** | **1.012** | **958** |

*\*En semilla `77` murieron los 36 habitantes entre los días 79 y 81 (por hambre y frío al llegar las raciones a `0` el día 77).*

### Qué parte de lo comido vino de cada fuente (%, acumulado a días 28 / 56 / 84)

| Fuente | Semilla 77 (d28 / d56 / d81) | Semilla 314 (d28 / d56 / d84) | Semilla 1234 (d28 / d56 / d84) | Semilla 4242 (d28 / d56 / d84) |
|---|---|---|---|---|
| **Galleta** *(inicial)* | 37,2 / 40,8 / 35,8 % | 15,8 / 17,7 / 24,3 % | 32,1 / 32,2 / 30,8 % | 35,4 / 29,8 / 31,0 % |
| **Pescado salado** *(inicial)* | 14,5 / 18,2 / 16,6 % | 17,9 / 23,0 / 16,6 % | 5,3 / 6,1 / 7,8 % | 21,7 / 12,7 / 12,1 % |
| **Queso** *(inicial)* | 11,5 / 8,7 / 5,4 % | 20,2 / 9,1 / 5,5 % | 8,6 / 7,9 / 4,9 % | 9,6 / 6,9 / 5,0 % |
| **Manzanas** *(inicial)* | 3,7 / 1,4 / 0,9 % | 3,8 / 1,5 / 0,9 % | 3,7 / 1,4 / 0,9 % | 3,9 / 1,5 / 0,9 % |
| **Nabo** *(siembra)* | 10,3 / 5,5 / 13,6 % | 19,5 / 15,6 / 20,9 % | 16,5 / 19,6 / 19,7 % | 10,6 / 17,8 / 18,1 % |
| **Habas** *(siembra)* | 0,0 / 7,2 / 9,3 % | 5,0 / 13,3 / 14,8 % | 7,9 / 10,5 / 14,3 % | 1,4 / 10,1 / 13,2 % |
| **Bayas** *(recolectora+peones)* | 16,6 / 15,3 / 16,1 % | 9,1 / 7,3 / 6,8 % | 10,6 / 9,3 / 11,3 % | 13,1 / 12,0 / 12,2 % |
| **Pescado fresco** *(pescador)* | 0,6 / 0,6 / 0,8 % | 3,9 / 4,6 / 5,1 % | 8,2 / 7,2 / 6,8 % | 1,6 / 1,6 / 2,7 % |
| **Grano crudo** *(trigo trillado)* | 0,0 / 0,0 / 0,0 % | 0,0 / 5,6 / 3,4 % | 0,0 / 2,6 / 1,6 % | 0,0 / 5,9 / 3,7 % |
| **Carne fresca** *(cazador)* | 5,7 / 2,2 / 1,4 % | 4,8 / 1,9 / 1,2 % | 7,2 / 2,8 / 1,7 % | 2,7 / 1,5 / 0,9 % |
| **Pan** *(molino+panadería)* | 0,0 / 0,0 / 0,0 % | 0,0 / 0,3 / 0,2 % | 0,0 / 0,4 / 0,2 % | 0,0 / 0,2 / 0,1 % |
| **Huevos** *(gallinero)* | 0,0 / 0,0 / 0,0 % | 0,0 / 0,0 / 0,2 % | 0,0 / 0,0 / 0,0 % | 0,0 / 0,0 / 0,0 % |
| **Pescado ahumado** *(ahumadero)* | 0,0 / 0,0 / 0,0 % | 0,0 / 0,0 / 0,1 % | 0,0 / 0,0 / 0,0 % | 0,0 / 0,0 / 0,0 % |
| **Carne ahumada / Leche / Salado nuevo** | 0 % | 0 % | 0 % | 0 % |

### Podrido y sobrante por fuente al día 84 (y tasa de merma de lo producido)

| Alimento | Semilla 77 (d81: podr. / sobró) | Semilla 314 (d84: podr. / sobró) | Semilla 1234 (d84: podr. / sobró) | Semilla 4242 (d84: podr. / sobró) | Merma promedio sobre lo producido |
|---|---|---|---|---|---|
| **Carne fresca** | 25 / 0 *(de 96)* | 82 / 0 *(de 144)* | 28 / 0 *(de 120)* | 49 / 0 *(de 96)* | **40,4 %** (184 / 456) |
| **Pescado fresco** | 6 / 0 *(de 46)* | 137 / 5 *(de 414)* | 65 / 0 *(de 432)* | 108 / 0 *(de 248)* | **27,7 %** (316 / 1.140) |
| **Nabo** | 43 / 0 *(de 737)* | 225 / 379 *(de 1.706)* | 185 / 297 *(de 1.555)* | 220 / 439 *(de 1.590)* | **12,0 %** (673 / 5.588) |
| **Bayas** | 57 / 0 *(de 876)* | 19 / 0 *(de 376)* | 44 / 0 *(de 660)* | 66 / 0 *(de 688)* | **7,2 %** (186 / 2.600) |
| **Habas** | 6 / 0 *(de 479)* | 9 / 7 *(de 796)* | 24 / 344 *(de 1.144)* | 16 / 149 *(de 839)* | **1,7 %** (55 / 3.258) |
| **Galleta / Pescado sal. / Queso / Manz.** *(iniciales)* | 161 / 126 / 73 / 4 *(sobró 0)* | 231 / 99 / 54 / 2 *(sobró 477 / 0 / 6 / 0)* | 169 / 184 / 81 / 3 *(sobró 141 / 362 / 0 / 0)* | 174 / 154 / 92 / 3 *(sobró 228 / 196 / 0 / 0)* | Merma de stock masivo inicial en 3 años |

**Lectura crítica del balance anual (sin el colchón de `muestra=1`):**
En el **Año 3 (días 57–84)**, con 30–36 personas, la producción propia fue de `1.168 / 1.630 / 1.846 / 1.650` raciones frente a un consumo de `1.915 / 2.064 / 2.106 / 2.042` raciones + `56–262` podridas. **Ninguna de las cuatro aldeas había alcanzado todavía autosuficiencia alimentaria al año 3** (todas seguían quemando ~450–800 raciones/año de la reserva inicial de 3.100; la semilla 77, al producir menos campos y solo 46 peces, se quedó en 0 el día 77 y murió entera).

---

## A.5. Fuentes que sobran y fuentes que no sirven

### Fuentes que sobran (o facilitan de más si se explotan)
1. **Pico inicial de pesca antes del agotamiento (`pescador`, `[código]`):** con `n = 3` y `s = 26 s`, antes de vaciar `FISH_STOCK = 20`, 1 pescador a orilla cercana rinde **~18 peces/día (`9,3` personas)**. El tope `FISH_REGEN_DAY = 2,0/lugar/día` del 10-dic lo frena en régimen estacionario (`4–8` personas por choza según cuántos lugares entren en `22 m`), pero una choza en buena bahía de mar con 1 solo pescador sigue alimentando **~5–6 personas todo el año** sin pedir tierra, semilla, herramienta ni leña — el riesgo real que la equilibra hoy es la pudrición (`2 d`) y la distancia al campamento.
2. **Recolección masiva de bayas marcando con peones (`Harvest.bayas`):** cosechar una mata tarda solo `4,8 s` (`0,24 h`) y da `4` raciones (`88` saciedad). En las 4 aldeas, con solo `12–13` días de `recolectora` (en `314`, `1234`, `4242`), se cosecharon `376–688` bayas (hasta `876` en `77`), casi todo levantado por peones marcados. No rompe el invierno (da `0`), pero en Prim–Oto vuelve casi innecesaria la `choza de la recolectora` salvo por acortar el rebrote de `7 d` a `3 d`.
3. **Techo teórico de `trigo → pan` por labrador-año (`[código]`):** un labrador de `granja` puede llevar 2–3 campos `7×7` de trigo (`~10` pers/lab en grano, hasta **`~16–18` pers/lab en pan** si la cadena anda). Hoy NO facilita el juego porque lo frenan la degradación del suelo (`−0,08`), los 2 talleres (`molino` + `panaderia` + leña) y los errores `H16-03`, `H16-04` y `H16-06`; pero si se arreglan esos errores, conviene medir si `rinde = 4` gavillas (`8` grano → `12` panes por celda!) no vuelve demasiado fácil la etapa media-tardía.

### Fuentes que NO sirven (cuestan más de lo que dan o quedan muertas)
1. **`corral_cabras` — DESTRUYE COMIDA NETA (`[código]`):** con `4` cabras y 1 trabajador da `63` leche/año (`~31` quesos con `15–16` sacos de sal) = `1.260` saciedad/año (**`0,58` personas bruto** — no alimenta ni al cabrero). En invierno come `14` gavillas = `28` grano = `1.120` saciedad en grano o **`1.890` saciedad en pan** → **balance neto de `+0,06` pers contra grano y `−0,29` pers contra pan**. Además gasta sal, un edificio, un trabajador y corre riesgo de inanición (`H16-06`). En las 4 aldeas ni se construyó (`0`). Solo sirve hoy como lujo tardío para variedad de casas si sobra trigo y sal.
2. **`gallinero` — Rinde menos de medio trabajador y muere de hambre (`[código]` + `[corrida 84d]`):** `6` gallinas y 1 trabajador dan `63` huevos/año (`sacia 15`) = `945` saciedad/año (**`0,43` personas bruto**; **`+0,24` neto vs grano**, **`+0,11` neto vs pan**). En las 4 aldeas dio `0, 12, 0, 0` huevos en 84 días y murieron `13` de `24` gallinas por falta de grano en invierno.
3. **`salina` + `saladero` — Estranguladas por geografía y clima (`[corrida 84d]`):** `0` sacos de sal y `0` pescados salados en las 4 aldeas. En `314`, `1234` y `4242` no existió un solo sitio válido para `salina` a menos de `160 m` del campamento; en `77` quedó a `310 m` (sin camino posible por pendiente/distancia) y falló con 19 días con gente y `0` sacos (acumuló apenas `1,256` sacos en estanques al día 81 por lluvia/frío/distancia). Sin sal también quedan bloqueados `saladero` y `corral_cabras`.
4. **`molino` + `panaderia` — Desplazados por el consumo directo de `grano` (`[corrida 84d]`):** entre las 4 aldeas se comieron `456` raciones de grano crudo y solo se molieron `22` (`4,6 %`), produciendo apenas `0, 9, 12 y 6` panes en 84 días; encima el mercado jamás reparte pan (`H16-03`).
5. **`ahumadero` — Tarde y casi inutilizado (`[corrida 84d]`):** se desbloquea recién en Ayuntamiento N3 (`town_hall.gd:29`), cuando la carne y el pescado fresco llevan dos años pudriéndose (`40 %` y `28 %` de merma), y pide `0,5` atados de leña por ración. Produjo `0, 4, 0, 0` raciones en 84 días.
6. **`cazador` — Roto después del año 1 (`[corrida 84d]`):** por el bug **`H16-01`** dio `0` carne en Años 2 y 3 en las 4 aldeas; y aun arreglado, `1` solo manchón de ciervos da apenas `1,9` personas/año bruto (`~1,1` neto si se pudre el 40 % sin conservación).

---

## A.6. Errores encontrados (formato Regla 8)

### H16-01 — El cazador se lleva el arco y las flechas al cambiar de oficio (o morir) y deja sin armas a la cabaña
- **Dónde:** `src/work/archery.gd:11`, `src/people/people_sim.gd:779-788`, `src/work/jobs.gd:108-129`, `src/people/people_sim.gd:3509-3521`.
  ```gdscript
  # src/work/archery.gd:11
  ## Lo que lleva cada uno vive en la persona: `bow_shots` (los tiros que le quedan al arco; 0: no tiene) y `arrows`.

  # src/people/people_sim.gd:779-788
			match p.carry:
				"arco":
					p.bow_shots = Archery.BOW_SHOTS
					stocks.consumed("arco", 1)
					if p.carry_n > 1: stocks.put_back("arco", p.carry_n - 1, p.position)
				"flechas":
					var put := mini(p.carry_n, maxi(Archery.QUIVER - p.arrows, 0))
					p.arrows += put
					stocks.consumed("flechas", put)
					if p.carry_n - put > 0: stocks.put_back("flechas", p.carry_n - put, p.position)

  # src/work/jobs.gd:108-112 y 125-129
		for k in extra:
			changes.append([here[k].id, s.id, -1])
			here[k].job = -1
			free.append(here[k])
		by_job[s.id] = here.slice(extra)
  ...
		var take := mini(missing, free.size())
		for k in take:
			changes.append([free[k].id, -1, s.id])
			free[k].job = s.id
  ```
- **Qué falla (escenario concreto):** el jugador construye la `cabaña del cazador` (que recibe los `2` arcos y `24` flechas del naufragio). El cazador toma `1` arco y `10` flechas (`stocks.consumed` los saca de la pila y pasan a `p.bow_shots`/`p.arrows`). Cuando el jugador baja el cupo a 0 en invierno o para construir (o cambia la asignación automática al mudarse alguien más cerca), `Jobs.assign` saca a ese cazador y luego asigna a otro aldeano que vive más cerca, **sin devolver el arco ni las flechas a la pila** y **sin preferir a quien ya lleva arco**. Dos cambios de cazador vacían los 2 arcos del naufragio y 20 flechas; la caza queda muerta hasta construir `arquería` (que además pide tablones y lino). Lo mismo ocurre si un cazador muere (`people_sim.gd:3509-3521` no devuelve el equipo). **Comprobado en las 4 aldeas de 84 días:** `0` carne producida en Años 2 y 3 en todas; al día 84 en `auto.json` figuran ex-cazadores en otros oficios con arcos intactos (`314`: Teodric en `horno_metales` con `111` tiros y `1` flecha, Leonor en `granero` con `120` tiros y `10` flechas; `1234`: Aldo en `granero` `116/6`, Fruela en `curandera` `118/8`; `4242`: Fruela peón `115/5`, Delfina peón `120/10`), mientras la cabaña tiene `0` arcos y el nuevo cazador espera con `"no tiene arco: los hace la arquería"`.
- **Seguridad:** **seguro**.
- **Gravedad:** **alta** (anula toda la caza y la producción de pieles/abrigos en las 4 aldeas a partir del año 2).
- **Clase de error:** Estado retenido fuera de inventario / pérdida de estado al cambiar de rol.
- **Cómo se comprobaría:** prueba GUT donde un cazador se equipa 1 arco y 10 flechas de la pila de `cazador`, se baja el cupo a 0 y se asigna otro adulto más cerca de la cabaña; verificar si la cabaña queda con `0` arcos mientras el primer aldeano conserva `bow_shots == 120` y `arrows == 10` siendo peón.

---

### H16-02 — `warmed_up` encierra al aldeano 2,5 horas junto al fuego aunque ya tenga calor suficiente y se esté muriendo de hambre o sed
- **Dónde:** `src/people/people_sim.gd:1524-1530` y `1535-1537` (con `WARM_UP_MAX_S = 50.0` y `WARM_TO_GO_OUT = 55.0` en `src/people/people_balance.gd:437-442`).
  ```gdscript
  # src/people/people_sim.gd:1524-1530
  func warmed_up(p: Person, spent: float, cap: float) -> bool:
  	var warmth := Needs.value(p, Needs.WARMTH)
  	if warmth >= PeopleBalance.WARM_ENOUGH: return true
  	if spent < cap: return false
  	if not _by_own_fire(p) or spent >= cap * PeopleBalance.WARM_HEARTH_MAX: return true
  	if _needs_outside(p): return warmth >= _warmth_to_go_out(p)
  	return false

  # src/people/people_sim.gd:1535-1537
  func _warmth_to_go_out(p: Person) -> float:
  	var need := PeopleBalance.WARM_TO_GO_OUT
  	if sites == null or Needs.value(p, Needs.THIRST) >= PeopleBalance.URGENT or sites.water_free(p.home) > 0: return need
  ```
- **Qué falla (escenario concreto):** un aldeano con hambre o sed extrema entra a su choza con fuego (con despensa o agua vacías adentro) a calentarse (`abrigarse`). La guarda `if spent < cap: return false` (`cap = 50 s` = 2,5 horas de juego) corre **antes** de comprobar `_needs_outside(p)`. Aunque ya haya recuperado `calor = 75` (muy por encima de `WARM_TO_GO_OUT = 55`), queda encerrado sin poder salir a comer o tomar hasta cumplir las 2,5 h o llegar a `WARM_ENOUGH = 85`. Además, cuando por fin pasa `cap`, `_warmth_to_go_out` solo rebaja el umbral para un pozo cercano (`THIRST < URGENT`) y nunca para comida cercana (`SATIETY < URGENT`). **Comprobado en `muestra_314`:** dos muertes con comida y pozo a mano — día 52: `Sancho` murió de sed (`se calienta en su choza, calor 27, agua 0/6`); día 56: `Nuño` murió de hambre con `1.518` raciones en las pilas (`se calienta en su choza, calor 75, siente 28°, 8° afuera, despensa 0/12`).
- **Seguridad:** **seguro**.
- **Gravedad:** **alta** (mata aldeanos de hambre y sed adentro de casas calientes con comida y agua disponibles).
- **Clase de error:** Espera sin salida.
- **Cómo se comprobaría:** prueba GUT sobre `sim.warmed_up(p, 20.0, PeopleBalance.WARM_UP_MAX_S)` con `p` adentro de su choza con fuego, `calor = 75.0`, `saciedad = 0.0`, despensa vacía: hoy devuelve `false` pese a superar `WARM_TO_GO_OUT = 55.0`.

---

### H16-03 — El puesto de mercado `"verduras y pan"` nunca trae ni reparte `pan` y frena el abastecimiento propio de las casas
- **Dónde:** `src/people/people_balance.gd:111`, `src/work/market.gd:25, 87, 399`, `src/work/marketplace.gd:174`, `src/people/decider.gd:528`.
  ```gdscript
  # src/people/people_balance.gd:111
  	"pan": {"nombre": "pan", "uno": "un pan", "varios": "panes", "sacia": 45.0, "inicial": 0, "sed": 2.0, "lleno": 24, "campamento": false, "vida": 8.0},   ## los talleres: de la panadería (su pila es la de ella); dura una semana

  # src/work/market.gd:25, 87, 399
  const MIN_SHELF_DAYS: float = 10.0
  ...
  		if Stocks.is_food(kind) and float(PeopleBalance.FOODS[kind].get("vida", 999.0)) >= MIN_SHELF_DAYS:
  ...
  		if not lasts.has(kind): lasts[kind] = Stocks.is_food(kind) and float(PeopleBalance.FOODS[kind].get("vida", 999.0)) >= MIN_SHELF_DAYS

  # src/work/marketplace.gd:174
  const RUBRO_NAME := {"verduras": "verduras y pan", "pescado": "pescado y carne", "lena": "leña y carbón", "panos": "paños y cuero"}

  # src/people/decider.gd:528
  		if ps > 0.0 and have_food > 0 and Market.covers(ctx_s, home, "comida", now, have_food, Sites.food_low_for(home, GameClock.season_of(day))): ps = 0.0
  ```
- **Qué falla (escenario concreto):** el jugador levanta molino, panadería y mercado con puesto de `"verduras y pan"` para llevar pan a las casas y cumplir el requisito `"pan"` (comido en los últimos 3 días) de Casa N3 (`house_levels.gd:65`) y Ayuntamiento N5 (`town_hall.gd:34`). Como `"pan"` tiene `vida = 8.0 < MIN_SHELF_DAYS (10.0)`, tanto `Market.supply()` como `Market.food_choices()` lo descartan siempre: el mercader nunca lo busca ni lo reparte. Peor aún: como el puesto sí tiene nabos, habas o grano (`vida ≥ 10`), `Market.covers(..., "comida")` devuelve `true` y apaga el mandado de despensa de los vecinos (`decider.gd:528`), por lo que las casas cubiertas por el mercado casi nunca meten pan en su despensa.
- **Seguridad:** **seguro**.
- **Gravedad:** **alta** (o **media-alta**: rompe una cadena clave de progresión a Casa N3 y Ayuntamiento N5 y contradice el nombre visible del puesto).
- **Clase de error:** Ficha o texto que miente / constantes contradictorias.
- **Cómo se comprobaría:** prueba GUT con una pila de `20` panes cerca de un puesto de rubro `"verduras"`: `Market.supply(stocks, sites).verduras` da `0` y `Market.food_choices(stall, stocks)` devuelve `[]`.

---

### H16-04 — La rotación pierde un año agrícola entero cuando a un cultivo de primavera le sigue `trigo`
- **Dónde:** `src/work/farming.gd:77-85, 118-122, 198-209`.
  ```gdscript
  # src/work/farming.gd:77-85
  static func next_task(f: Dictionary, season: int, seeds: float) -> String:
  	var stage := String(f.stage)
  	if stage == "maduro": return "cosechar"
  	if f.get("rest", false): return ""   # ya dio su cultivo este año
  	var crop := planned(f)

  # src/work/farming.gd:119-121
  	if season == 0:   # empieza el año: el barbecho que duró todo el año anterior termina; lo que descansaba arranca
  		if not f.get("rest", false): out.barbecho = fallow_done(f)
  		f.rest = false

  # src/work/farming.gd:198-209
  static func finish_year(f: Dictionary, what: String) -> void:
  	...
  	f.slot = (int(f.slot) + 1) % maxi((f.plan as Array).size(), 1)
  	...
  	f.rest = true   # el que sigue espera a la primavera
  ```
- **Qué falla (escenario concreto):** un jugador configura un campo con la rotación clásica de 3 hojas `["nabo", "habas", "trigo"]` (o incluso `["trigo", "nabo", "habas"]`, como `VILLAGE_FIELDS[3]` en `partida_emulada.gd:1282`). Al cosechar las habas en verano del Año 2, `finish_year` pasa al slot `"trigo"` (siembra de otoño, `siembra = 2`) y deja `f.rest = true`. Al entrar el otoño del Año 2 (`season == 2`), `season_change` no limpia `f.rest` (solo lo limpia en `season == 0`), así que `next_task` bloquea arar y sembrar el trigo ese otoño. El campo pasa todo el Año 3 sin dar ninguna cosecha (recién ara en verano 3 y siembra trigo en otoño 3) y cosecha recién en verano del Año 4. Aunque `docs/SIEMBRA.md:15` dice «un cultivo por campo por año», el trigo sembrado en otoño del Año 2 es la cosecha del Año 3, no una segunda cosecha del Año 2: el campo pierde 1 de cada 4 años (25 % de rinde) en silencio.
- **Seguridad:** **seguro**.
- **Gravedad:** **media**.
- **Clase de error:** Doc que contradice al código / error de calendario.
- **Cómo se comprobaría:** prueba GUT como `test_tres_anos` en `test_siembra.gd` pero con plan `["nabo", "habas", "trigo"]` durante 4 años (112 días): comprobar que el Año 3 produce `0` cosechas y la rotación de 3 años tarda 4 años.

---

### H16-05 — Al morir el último animal del corral, los huevos o leche ya puestos quedan atrapados para siempre
- **Dónde:** `src/work/livestock.gd:107-112`.
  ```gdscript
  # src/work/livestock.gd:107-112
  static func task(s: Dictionary, season: int, own: int, feed_free: int) -> String:
  	var sp := info(String(s.get("tipo", "")))
  	if sp.is_empty() or count(s) <= 0: return ""
  	if float(s.get("producto", 0.0)) >= float(sp.lote) and own < Crafts.FULL: return "recoger"
  	if season >= 2 and float(s.get("comedero", 0.0)) <= float(feed_cap(s)) - 1.0 and feed_free > 0: return "alimentar"
  	return ""
  ```
- **Qué falla (escenario concreto):** un gallinero sin trabajador durante verano/otoño acumula `12` huevos en los nidales (`producto = 12.0`). Llega el invierno sin grano y mueren las `6` gallinas (`animales = 0`). Cuando el jugador asigna un trabajador para recoger los `12` huevos que ya están en los nidales, `count(s) <= 0` devuelve `""` antes de revisar `producto >= sp.lote` y los huevos nunca se recogen. **Comprobado en `muestra_1234` (`auto.json`, obra 53):** `gallinero` terminó con `animales = 0`, `producto = 12.0` y falla de sonda (`FALLÓ: 3 días con gente · lo más que tuvo en su pila: 0`).
- **Seguridad:** **seguro**.
- **Gravedad:** **media**.
- **Clase de error:** Orden de guardas invertido.
- **Cómo se comprobaría:** prueba GUT con `var g := {"tipo": "gallinero", "animales": 0, "producto": 12.0}`: `Livestock.task(g, 0, 0, 0)` devuelve `""` en vez de `"recoger"`.

---

### H16-06 — La granja trilla todas las `gavillas` sin tope de distancia ni reserva para cabras, y el `grano` crudo sin piso deja sin comida a gallinas y molino
- **Dónde:** `src/people/decider.gd:236-238`, `src/work/livestock.gd:111`, `src/people/people_balance.gd:116`.
  ```gdscript
  # src/people/decider.gd:236-238
			if farm_job.is_empty():
				thresh_pile = stocks.pile_of("gavilla", job_site.pos)
				if thresh_pile >= 0 and ctx_sites and ctx_sites.blocked(int(job_site.id), now): thresh_pile = -1

  # src/work/livestock.gd:111
	if season >= 2 and float(s.get("comedero", 0.0)) <= float(feed_cap(s)) - 1.0 and feed_free > 0: return "alimentar"

  # src/people/people_balance.gd:116
	"grano": {"nombre": "grano", "uno": "una ración de grano", "varios": "raciones de grano", "sacia": 40.0, "inicial": 0, "sed": -4.0, "lleno": 24, "campamento": false, "vida": 200.0},
  ```
- **Qué falla (escenario concreto):** apenas se cosecha el trigo en verano, los labradores trillan **todas** las `gavillas` de cualquier pila del mapa (`pile_of` sin `near_pile`, a diferencia de todos los talleres que sí respetan `CRAFT_REACH = 60 m`) sin dejar reserva para los `corral_cabras`, cuyo comedero recién se empieza a cargar en otoño (`season >= 2`) y solo guarda `FEED_DAYS = 3` días (`6` gavillas de las `14` que necesita todo el invierno). A continuación, como `grano` es comida libre sin piso ni prioridad de molienda, los aldeanos lo comen directamente antes del invierno. **Comprobado en las 4 aldeas de 84 días:** los vecinos comieron el **92 %–97 %** del grano crudo (`180/188` en 314, `86/94` en 1234, `190/196` en 4242), dejando solo `0–12` panes y matando de hambre a **`13` de `24` gallinas** en invierno por falta de grano en las pilas.
- **Seguridad:** **seguro**.
- **Gravedad:** **media** (bloquea de hecho la cadena del pan y mata los corrales en invierno).
- **Clase de error:** Competencia de insumos sin reserva / alcance omitido (`near_pile`).
- **Cómo se comprobaría:** prueba GUT con una granja, un corral de cabras y `14` gavillas en verano (`season = 1`): comprobar que la granja trilla las `14` gavillas antes del otoño (incluso a `> 60 m`) dejando `0` para las cabras.

---

### H16-07 — Carteles y razones rotos en `gallinero` y `corral_cabras` (`sin_insumo` permanente, sin cartel `lleno` y `pen_why` ignorado)
- **Dónde:** `src/work/site_status.gd:59, 72-80`, `src/people/decider.gd:258-261, 282-304, 1578-1588`, `src/people/people_balance.gd:395`.
  ```gdscript
  # src/work/site_status.gd:72-80
  static func missing_input(s: Dictionary, stocks: Stocks, sites: Sites = null) -> bool:
  	if stocks == null or not Crafts.is_craft(String(s.get("tipo", ""))): return false
  	var whys: Array = []
  	for rc in Crafts.chosen(s):
  		var why := String(Decider.craft_try(rc, s, stocks, Callable(), sites).why)
  		if why == "": return false
  		whys.append(why)
  	var why := Crafts.combined_why(whys)
  	return why.begins_with("no hay ") or why == Decider.far_input_why()

  # src/people/decider.gd:1578-1588
  static func full_output(stocks: Stocks, site: Dictionary, at: int = Crafts.FULL) -> Dictionary:
  	var tipo := String(site.get("tipo", ""))
  	var info: Dictionary = Sites.BUILDINGS.get(tipo, {})
  	var outs: Array = []
  	if tipo in PeopleBalance.CAPPED_JOBS:
  		var piles: Array = info.get("pilas", [])
  		if not piles.is_empty(): outs = [String(piles[0][0])]
  	elif info.has("taller") or info.has("recetas"):
  		for rc in Crafts.chosen(site):   # las que hace: la elegida en la ficha (10-dic) o todas
  			if not (rc as Dictionary).is_empty() and not outs.has(String(rc.a)): outs.append(String(rc.a))
  	if outs.is_empty(): return {}

  # src/people/decider.gd:258-261 y 302-303
		elif Livestock.is_pen(String(job_site.tipo)) and not info.has("taller"):   # el gallinero sin nada que hacer: dice por qué
			idle_why = pen_why
			wait_help = pen_why.begins_with("su pila está llena") or pen_why.begins_with("no hay ")
			scores["puesto"] = JOB_IDLE_SCORE
  ...
			idle_why = (Crafts.combined_why(whys) if not made.is_empty() else Crafts.MILK_ONLY_WHY) if pick.is_empty() else ""
			wait_help = (pick.is_empty() and short and not made.is_empty()) or (made.is_empty() and pen_why.begins_with("su pila está llena"))
  ```
- **Qué falla (escenario concreto):** tres fallos en el mismo subsistema:
  1. Un `corral_cabras` sano con 4 cabras y sal ordeña de a `3` jarros (`lote = 3`), mientras la receta de queso pide `4` (`n_de = 4`). Mientras junta el 4.º jarro (y todo el invierno), `SiteStatus.missing_input` obtiene `"no hay leche en las pilas"` y enciende el cartel de alerta **`sin_insumo`** ("No tiene lo que necesita para trabajar") sobre un corral perfectamente sano casi todo el año.
  2. Ni `gallinero` (no está en `CAPPED_JOBS` ni es taller) ni `corral_cabras` en modo `"leche"` (`Crafts.chosen` devuelve `[]`) entran en `Decider.full_output`, aunque ambos paran al llegar a `24` (`livestock.gd:110, 124`): nunca muestran el cartel `FULL` ni disparan el aviso de puesto lleno (`main.gd:1272-1275`).
  3. En `corral_cabras`, `Decider` descarta `pen_why`: en invierno sin gavillas, en modo queso dice `"no hay leche en las pilas"` mientras las cabras se mueren de hambre; en modo `"leche"`, incluso sin cabras o sin gavillas, dice siempre `"no hace queso: en su ficha está elegida la leche"` y no activa `wait_help` (y las líneas 260 y 303 deciden con `pen_why.begins_with(...)`, texto usado como dato).
- **Seguridad:** **seguro**.
- **Gravedad:** **media**.
- **Clase de error:** Ficha o texto que miente + Texto usado como dato + Regla incompleta.
- **Cómo se comprobaría:** pruebas GUT sobre: (a) `SiteStatus.missing_input(corral_cabras, stocks)` con `3` de leche y `5` de sal → hoy da `true`; (b) `Decider.full_output(stocks, gallinero)` con `24` huevos en su pila → hoy da `{}`; (c) `Decider.choose` de cabrera en invierno con `receta = "leche"`, `0` gavillas y `comedero = 0` → hoy explica `MILK_ONLY_WHY` en vez de `"no hay gavillas para las cabras"`.

---

### H16-08 — La ficha y los medallones de la `choza del pescador` ignoran caladeros agotados y en descanso
- **Dónde:** `src/world/harvest.gd:160-161, 261-277`, `src/ui/site_card.gd:770, 866, 880`.
  ```gdscript
  # src/world/harvest.gd:160-161
	if now >= 0.0 and rested.has(id) and now < float(rested[id]): return false   # el lugar de pesca descansa
	if now >= 0.0 and nodes[id].tipo == "pesca" and fish_left(id, now) < 1.0: return false   # se pescó de más: vuelven de a poco (10-dic)

  # src/world/harvest.gd:261-277
  func ids_in(center: Vector3, radius: float, tipo: String, day: int) -> Array:
  	...
  		if ready(id, day) and Vector2(node.pos.x - center.x, node.pos.z - center.z).length() <= radius: out.append(id)
  	return out

  func left_in(center: Vector3, radius: float, tipo: String, day: int) -> int:
  	...
  		if node.tipo != tipo or not ready(id, day): continue
  ```
- **Qué falla (escenario concreto):** tras días pescando, todos los lugares de pesca en los `22 m` de una choza llegan a `fish_left < 1.0` (`FISH_STOCK` agotado). El pescador deja de pescar y se va a ayudar como peón (`decider.gd:461, 1475`: `"los peces de su zona se acabaron por un tiempo"`). El jugador abre la ficha de la choza para ver qué pasa, pero `site_card.gd:770, 866, 880` llama a `ids_in` y `left_in` sin pasar `now` (`now = -1.0`), por lo que la ficha dice `"En su zona: 6 lugares de pesca."` y pinta todos los medallones como activos.
- **Seguridad:** **seguro**.
- **Gravedad:** **media**.
- **Clase de error:** Ficha o texto que miente.
- **Cómo se comprobaría:** prueba GUT sobre `Harvest`: agotar `FISH_STOCK` de un nodo `"pesca"` en hora `now = 10.0`; `ready(id, 1, 10.0)` da `false` y `why_none(..., 10.0)` da `"agotado"`, pero `left_in(..., 1)` y `ids_in(..., 1)` siguen contándolo como listo.

---

### H16-09 — Comer una segunda ración de una sentada (`"hasta llenarse"`) borra la comida más vieja del historial de variedad
- **Dónde:** `src/people/people_sim.gd:978-981`, `src/people/needs.gd:77-78`.
  ```gdscript
  # src/people/people_sim.gd:978-981
			var ate: String = p.carry
			var seconds := SaveGame.whole(st, "mas", 0) > 0   # la segunda o tercera de la misma sentada
			Needs.eat(p, ate)
			if seconds and not p.meals.is_empty(): p.meals.pop_back()   # una sentada es una comida para la variedad (el revisor)

  # src/people/needs.gd:77-78
	p.meals.append(kind)
	while p.meals.size() > PeopleBalance.MEALS_REMEMBERED: p.meals.pop_front()
  ```
- **Qué falla (escenario concreto):** un aldeano ya tiene `6` comidas en `p.meals` (`MEALS_REMEMBERED = 6`, por ejemplo 3 tipos distintos) y se sienta a comer 2 nabos seguidos hasta llenarse (`seconds = true` en el segundo). En la segunda ración, `Needs.eat(p, "nabo")` agrega `"nabo"` al final (llega a `7`) y **borra la comida más vieja** con `pop_front()` (vuelve a `6`); acto seguido, la línea `981` hace `p.meals.pop_back()` borrando el segundo nabo y dejando `p.meals` con **solo 5 comidas** (y potencialmente 1 tipo menos de variedad, bajando el ánimo del aldeano).
- **Seguridad:** **seguro**.
- **Gravedad:** **baja**.
- **Clase de error:** Efecto secundario por orden de operaciones.
- **Cómo se comprobaría:** prueba GUT con `p.meals = ["queso", "pescado", "bayas", "habas", "carne", "nabo"]`; simular el bloque de `seconds = true` llamando `Needs.eat(p, "nabo")` y `p.meals.pop_back()`: comprobar que `"queso"` se perdió y `p.meals.size() == 5` en lugar de conservar las 6 comidas intactas.

---

### H16-10 — El aviso de bienes mojados promete que un granero guarda las `hierbas` de la curandera, pero el granero tiene prohibido retirarlas
- **Dónde:** `src/people/people_balance.gd:155`, `src/main/main.gd:302-304`, `src/work/storage.gd:144, 153-156, 226`.
  ```gdscript
  # src/people/people_balance.gd:155
  const EXPOSED := ["tablones", "piel", "abrigo", "tela", "ropa", "zapatos", "lino", "harina", "sal", "hierbas", "arco", "flechas", "carbon"]

  # src/main/main.gd:302-304
		for e in stocks.take_wet_news():
			var shelter := "almacén" if Sites.BUILDINGS.almacen.get("almacena", []).has(String(e[0])) else ("granero" if Sites.BUILDINGS.granero.get("almacena", []).has(String(e[0])) else "")
			if not _restoring: Events.say(Stocks.wet_words(String(e[0]), int(e[1]), shelter), "warning")

  # src/work/storage.gd:144, 153-156, 226
	if info.get("cura", false): kinds.append("hierbas")
  ...
  static func next_to_user(at: Vector3, users: Array) -> bool:
  	for u in users:
  		if Vector2(at.x - (u as Vector3).x, at.z - (u as Vector3).z).length() < INPUT_NEAR_M: return true
  ...
	if next_to_user(pile.uso, users.get(kind, [])): return "insumo"
  ```
- **Qué falla (escenario concreto):** llueve sobre la pila al aire libre de la `choza de la curandera` y se arruinan hierbas. El juego avisa al jugador: `"Se mojaron X atados de hierbas a la intemperie: un granero los guarda."` El jugador construye un granero al lado, pero `Storage._skip` rechaza siempre esa pila por `"insumo"` (está a `3,87 m < INPUT_NEAR_M = 30 m` de la curandera; comportamiento verificado como intencional en `test/unit/test_tanda_almacenes.gd:252-254`). El aviso promete algo que el granero jamás puede cumplir.
- **Seguridad:** **seguro**.
- **Gravedad:** **baja**.
- **Clase de error:** Ficha o texto que miente.
- **Cómo se comprobaría:** prueba GUT verificando que `Stocks.wet_words("hierbas", 2, "granero")` promete el granero mientras `Storage.next_haul` sobre la pila de `curandera` devuelve `{}` por `_skip == "insumo"`.

---

# PARTE B. Investigar otras fuentes de comida (aldea medieval costera de clima frío)

**Regla de diseño que guía toda esta parte:** Salmar es un juego de escasez y decisiones difíciles. **Ninguna fuente nueva puede dar comida gratis ni borrar el hambre del invierno.** Toda candidata útil debe exigir un precio claro (mano de obra, tierra, madera/bosque, lino, sal, leña, distancia, riesgo de frío/heridas/lobos, pudrición rápida o pérdida de producción en otro oficio) y crear una **decisión nueva** que hoy no existe. No repetimos el análisis de *Farthest Frontier* y *Manor Lords* de `docs/investigacion/comida_ff_ml.md`: sumamos encima. **Todo número de equilibrio abajo es `PROPUESTO`.**

---

## B.1. Las 5 mejores candidatas (ordenadas)

### 1. Cerdos en el bosque (montanera / *pannage*) y matanza de otoño
- **Qué era de verdad (fuentes históricas):** en la Europa medieval atlántica y nórdica, el cerdo no competía por el grano del pan: se soltaba en robledales y hayedos en otoño para engordar con bellotas y hayucos (*pannage* / montanera) y se sacrificaba en masa en noviembre (*Blōtmōnaþ* anglosajón, "mes de la sangre", retratado en el calendario de *Très Riches Heures du Duc de Berry*) antes del hielo para salar o ahumar tocino y jamones; solo quedaban pocas cerdas reproductoras para pasar el invierno. El *Domesday Book* (1086) medía directamente la riqueza de los bosques señoriales en *porci* (cuántos cerdos mantenían en montanera). *Fuentes: Domesday Book (1086); C.M. Woolgar et al., Food in Medieval England (Oxford Univ. Press, 2006); Christopher Dyer, Standards of Living in the Later Middle Ages (Cambridge Univ. Press, 1989).*
- **Cómo sería en Salmar:** obra `porqueriza` (`6 madera`, 1 puesto, Ayuntamiento N2) con **zona de bosque** (`45 m`, como `recolectora`, mirando los árboles en pie de `Harvest`) + `Livestock` extendido con un botón de **matanza de otoño** (o meta de piara que sacrifica el excedente en otoño).
  - *Prim–Ver:* los cerdos hozan en el bosque; nacen crías solo si hay `≥ 2` adultos.
  - *Otoño (montanera):* engordan proporcionalmente a **cuántos árboles maduros sigan en pie** en su zona (`≥ 15` árboles para engorde pleno **`PROPUESTO`**). Al cerrar el otoño, el jugador decide cuántos sacrificar (`1 cerdo engordado → 28 carne de cerdo + 1 piel/grasa` **`PROPUESTO`**) y cuántos dejar vivos (`mínimo 2` para no extinguir la piara).
  - *Invierno:* cada cerdo que queda vivo come **`0,6 nabo` o `0,4 grano`/día** del comedero (`2,8–4,2` raciones por animal en los 7 días de invierno **`PROPUESTO`**) — si no hay comida, mueren de hambre como en `Livestock`.
- **Por qué NO facilita el juego (precio y decisión nueva):**
  1. **Tensión directa bosque vs. madera/leña:** talar el bosque cerca de la aldea para casas o leña arruina la montanera (hoy el bosque solo sirve para talar y replantar; esto le da valor vivo al bosque viejo).
  2. **Cuello de botella de conservación en otoño:** matar 3–4 cerdos en otoño vuelca `~80–110` carnes de vida corta (`3 d`) justo cuando el campo y la leñera están al tope; sin `saladero`/`ahumadero` + sal o leña preparados de antemano, la mitad se pudre.
  3. **Inversión vs. hambre:** matar la piara entera te salva un invierno pero te deja sin crías al año siguiente; guardar demasiados te come nabos/grano en invierno; y los cerdos en bosque abierto atraen **lobos**.
- **Arte necesario:** modelo de `porqueriza` (cobertizo bajo con valla de troncos y barro), modelo low-poly de cerdo medieval peludo y oscuro (claramente distinto del jabalí, con animaciones: caminar, hozar, dormir, arreo) e ícono/pila de tocino o carne salada.
- **Números `PROPUESTO`:** piara inicial `4` (tope `8`); 3–4 cerdos sacrificados al año = `84–112` carne (`sacia 50`, `vida 3 d` fresca / `90 d` salada o `60 d` ahumada) ≈ **`2,0–2,6` personas/año bruto** (y menos tras forraje invernal de las 2–3 madres y merma/leña/sal de conservación).

### 2. Marisqueo intermareal en bajamar (mejillones, lapas y berberechos)
- **Qué era de verdad (fuentes históricas):** los concheros (*shell middens*) medievales de Escocia, Orcadas, Islandia, Noruega, Gales y el Cantábrico prueban que recoger mejillones, lapas y berberechos en la zona intermareal era un recurso crítico de subsistencia en costas frías — no exigía barcos ni redes, pero era físicamente duro, de bajo aporte calórico por kilo, propenso a intoxicaciones en verano, expuesto a hipotermia en agua helada y fácil de agotar por años si se raspaban todas las rocas. *Fuentes: James H. Barrett (ed.), Cod and Herring: The Archaeology and History of Medieval Sea Fishing (Oxbow Books, 2016); Nicky Milner et al., estudios arqueológicos de middens del Atlántico Norte; C.M. Woolgar (2006).*
- **Cómo sería en Salmar:** nuevo recurso costero en `Harvest` (`marisco`) colocado por `ShorePlanner` solo en **costas rocosas de mar** (no en playas limpias ni lagos). Recolectable por peones marcados o por `choza de mariscador` (`3 madera`, 1–2 puestos, zona `35 m` **`PROPUESTO`**).
  - **Ventana de marea baja:** solo cosechable en 2 franjas del día (`~4–5 h` cada una ligadas al reloj, **`PROPUESTO`**) y **cerrado durante temporal (`gale > 0,45`)**.
  - **Riesgo térmico real:** trabajar en la orilla húmeda aplica `wet` al cálculo de `Climate.felt` (`mojado` + viento costero → en otoño tardío e invierno sin abrigo de piel provoca caída rápida de calor y **resfrío**).
  - **Agotamiento lento:** cada roca guarda `8–10` recogidas y tarda **`14–21` días** (2–3 estaciones!) en repoblarse si se raspa entera **`PROPUESTO`**.
- **Por qué NO facilita el juego (precio y decisión nueva):**
  1. **No se acumula para el invierno:** `marisco` tiene `vida = 1,0–1,5 d` (`PROPUESTO`), `sacia = 18` (`sed +2`): si no se come en el día o se ahúma/sala de inmediato, se pudre entero (y comerlo en verano cerca de podrirse puede sumar riesgo de disentería).
  2. **Salva una hambruna de invierno al costo de congelación/enfermedad:** en invierno el mar no se hiela, pero mandar aldeanos a las rocas mojadas a `−4 °C` sin abrigo dispara los resfríos (satura la `curandera` y quema hierbas).
  3. **Sobreexplotación irreversible a corto plazo:** raspar toda la costa el Año 1 para no sembrar te deja sin reserva costera de emergencia el Año 2.
- **Arte necesario:** racimos de mejillones/lapas sobre rocas costeras (`HarvestView` lleno / raspado), cesta de marisco, ícono `marisco`, animación de agacharse raspando roca.
- **Números `PROPUESTO`:** `n = 3` por roca, `s = 18 s`, `sacia = 18`, `vida = 1,2 d`; 1 mariscador rinde ~`8–12` rac/día en bajamar (`144–216` sac/día = **`1,8–2,8` personas** mientras duren las rocas, cayendo a `~0,8–1,2` en invierno por pausas de frío y sin poder acumular excedente).

### 3. Secadero de pescado al viento frío (*hjell* / *stockfish*) *(propuesta propia investigada)*
- **Qué era de verdad (fuentes históricas):** en Noruega, Islandia y las Feroe desde la Alta Edad Media (base del comercio hanseático de Bergen), el bacalao y pescado blanco de fines de invierno y primavera se colgaba en bastidores abiertos de madera (*hjell*) para deshidratarlo al **viento frío y seco (0 a +8 °C)** **sin sal ni leña**. El método era brillante en costas sin salinas, pero brutalmente caprichoso: la lluvia persistente o el calor (>10–12 °C) pudrían todo el bastidor en días, y la helada severa (<−3 °C) estropeaba la carne. *Fuentes: James H. Barrett (2016); Arnved Nedkvitne, The German Hansa and Bergen, 1100–1600 (Böhlau, 2014); Mark Kurlansky, Cod (1997).*
- **Cómo sería en Salmar:** edificio `secadero` (`4 madera`, 1 puesto, Ayuntamiento N1/N2, sin exigir costa salobre plana como `salina`, basta estar cerca del pescador) con mecánica híbrida entre `Charcoal` (carga y espera) y `Sites.evaporate` (sensible al clima):
  - El trabajador cuelga `12 pescado_fresco` (`PROPUESTO`) en los bastidores; tardan **`3 días`** en secarse con `air_c` entre **`0 °C` y `10 °C`** y sin lluvia (el viento `gale` acelera un `+30 %`), produciendo **`10 pescado_seco`** (`merma 17 %` al secar, `sacia 38`, `sed −6`, **`vida 180 d`** **`PROPUESTO`**).
  - **Si llueve fuerte (`rain > 0,3`) o sube el calor (`air_c > 12 °C`)** mientras cuelga, la tanda acumula daño y **se pudre parcialmente o entera en los palos** (como la sal disuelta en `salina`, pero perdiendo pescado ya capturado!).
- **Por qué NO facilita el juego (precio y decisión nueva):**
  1. **Cierra el hueco real medido en Parte A sin regalar nada:** en 3 de 4 semillas no había `salina` a `<160 m` y se pudría hasta el `44 %` del pescado fresco; el secadero da una tercera vía de conservación *propiamente nórdica/costera*.
  2. **Triángulo real de conservación (3 precios distintos):**
     - `saladero`: pide **verano seco y salina costera**, da `+12,5 %` saciedad y `160 d`, sin gastar leña.
     - `ahumadero`: funciona **todo el año y bajo lluvia**, pero quema **`0,5` leña por ración**.
     - `secadero`: funciona en **otoño/primavera fríos sin sal ni leña**, pero bloquea el pescado 3 días, pierde ~17 % de raciones y **apuesta contra la lluvia y los días templados**.
- **Arte necesario:** bastidores triangulares de troncos (*hjell*) con 3 estados visuales (vacío / pescado fresco colgado / pescado seco encogido), ícono `pescado_seco`.
- **Números `PROPUESTO`:** capacidad `12` pescados/tanda, `3 d` de secado, salida `10` `pescado_seco` (`sacia 38`, `sed −6`, `vida 180 d`), `−25 %` de la tanda por cada 6 h de lluvia o aire `> 12 °C`.

### 4. Huerta de la casa (*toft / croft*, aprovechando los patios del Lote 0 v2 — SOLO versión activa)
- **Qué era de verdad (fuentes históricas):** las parcelas traseras campesinas (*tofts* y *crofts* en Inglaterra y el norte europeo) cultivaban coles, puerros, cebollas, guisantes y hierbas de olla (*pottage*) trabajadas por la propia familia. Nunca sustituían al cereal de campo abierto, pero aportaban frescura, variedad y un pequeño colchón de verano/otoño a costa de horas de trabajo doméstico y agua. *Fuentes: Christopher Dyer, "Gardens and Garden Produce in the Later Middle Ages", en Woolgar et al. (2006); implementación activa en Manor Lords (`docs/investigacion/comida_ff_ml.md`).*
- **Cómo sería en Salmar:** mejora opcional activable en la ficha de la casa (desde **Casa N2** o patio cercado del **Lote 0 v2**; **no gratis en choza N1**): cuesta **`2 madera` + `3 semilla` de nabo/habas** (`PROPUESTO`) abrirla.
  - **Trabajo real de los habitantes:** en primavera y verano, los adultos (o ancianos) de esa casa deben dedicar **`~1,5–2 h/día`** a regar/desherbar/cosechar (una tarea en `Decider` con prioridad entre necesidades y oficio, quitando tiempo efectivo de su puesto o de peón) + **`1 trago de agua` de la casa cada 2 días** (`PROPUESTO`).
  - **Producción:** da `verduras` (o `coles/puerros`, `sacia 20`, `sed +4`, `vida 10 d`, helada `0,7` **`PROPUESTO`**) directamente a la despensa de esa casa: `~1,5–2,0` rac/día en Ver–Oto temprano (`~25–35 %` de lo que come una familia de 4–6 personas), **`0` en Invierno**, más **+1 tipo de comida para variedad** (ayuda a sostener el requisito de variedad de Casa N2/N3).
- **Por qué NO facilita el juego (precio y decisión nueva):**
  1. **Quita productividad al oficio del habitante:** si ponés huerta en la casa del leñador o del labrador de primavera, llega tarde al campo o corta menos leña; conviene ponerla en casas de oficios estacionales o con ancianos/menos carga.
  2. **Consume agua doméstica:** obliga a tener pozo cerca o el mercader/vecino hace el doble de viajes de agua.
  3. **No resuelve el invierno:** se hiela en otoño tardío y dura solo `10 d` — sirve para aliviar el verano y sumar variedad, jamás para reemplazar campos ni granero.
- **Arte necesario:** el Lote 0 v2 ya incluye cercas y surcos traseros; solo faltan las etapas de las matas en el surco (sembrado / brotes / coles-puerros / helado) y el ícono `verduras`.
- **Números `PROPUESTO`:** costo de activar `2 madera + 3 semilla`, consumo `0,5 agua/día`, trabajo `~1,5 h/día` en Prim–Ver, rinde `~25–35` raciones/año por casa (`~0,35` personas/año neto por casa, o `~25–30 %` de una familia en Ver–Oto).

### 5. Nasas y anguilas en lagos y desembocaduras (*eel weirs / wicker traps*)
- **Qué era de verdad (fuentes históricas):** la anguila (*Anguilla anguilla*) era uno de los alimentos más valiosos y grasos de la Europa medieval: el *Domesday Book* (1086) contabiliza cientos de miles de anguilas al año en rentas de molinos y pesquerías, y Beda (*Historia Ecclesiastica*, 731, IV.19) explica el nombre de Ely por la abundancia de anguilas en sus marismas. Se pescaban con **nasas cónicas de mimbre** en orillas de agua dulce y estuarios, con su gran pico en **otoño durante noches lluviosas** (migración hacia el mar, *silver eel run*), y exigían fabricar/reparar las nasas y revisarlas a menudo antes de que la captura muriera y se pudriera dentro. *Fuentes: Domesday Book (1086); Beda, Historia Ecclesiastica (731); Richard C. Hoffmann, Fishers' Craft and Lettered Art (Univ. of Toronto Press, 1997).*
- **Cómo sería en Salmar:** obra menor `nasa` (`2 madera + 1 lino`, **`PROPUESTO`**) colocada en orilla de **lago o desembocadura**, atendida por el `pescador` (sin crear un edificio gigante aparte, o un puesto `trampista` de 1 plaza). Usa mecánica tipo `Livestock.producto` con desgaste (`durabilidad = 10` recogidas, luego pide `1 lino` para repararla **`PROPUESTO`**):
  - *Prim–Ver:* pica poco (`0,5` anguilas/nasa/día).
  - *Otoño:* pica fuerte (`1,5–2,0`/nasa/día, y **`×1,5` con lluvia** **`PROPUESTO`**).
  - *Invierno:* **lago helado = `0`**.
  - Si no se revisa en `2 días`, las anguilas atrapadas **se pudren dentro de la nasa** (como `producto` con podredumbre).
- **Por qué NO facilita el juego (precio y decisión nueva):**
  1. **Compite por el `lino`:** cada nasa nueva o reparada gasta `lino` (el mismo lino que hace falta para ropa de casas N2/N3 y cuerdas de arcos).
  2. **Choque de calendario en otoño:** rinde justo en el pico de lluvia fría de otoño, cuando compiten la cosecha de habas, la siembra de trigo, el corte de leña y el `ahumadero` (la anguila fresca tiene `vida = 2,5 d`, así que sin ahumadero o sal se pudre en días).
  3. **Riesgo de resfrío:** revisar nasas en orilla bajo lluvia fría de otoño moja y enfría al pescador.
- **Arte necesario:** nasa cónica de varas atada a una estaca en la orilla (sumergida / levantada), íconos `anguila` y `anguila_ahumada`, animación de tirar de la cuerda.
- **Números `PROPUESTO`:** `sacia 45` (muy calórica), `vida 2,5 d` fresca / `60 d` ahumada (`4 anguilas + 2 leña`), máximo `3` nasas atendibles por 1 pescador → ~`25–40` anguilas/año en otoño (`~0,6–1,0` personas/año bruto por pescador como complemento de alto valor calórico antes del invierno).

---

## B.2. Otras candidatas viables (rol secundario o con reservas, ordenadas #6 a #11)

| # | Candidata | Realidad histórica (fuente) | Encaje en Salmar (sistema y estación) | Por qué NO facilita el juego | Arte y números `PROPUESTO` |
|---|---|---|---|---|---|
| **6** | **Cebada y cerveza (*ale*)** | Bebida diaria segura ("pan líquido"), hecha por *brewsters*; sin lúpulo se agriaba en 3–5 días (Judith M. Bennett, *Ale, Beer, and Brewsters in England*, 1996). | Nuevo cultivo `cebada` en `Farming` (Prim, `7 d`, tolera frío mejor que habas) + taller `cerveceria` (`Crafts`: `3 cebada + agua + 1 leña → 4 cerveza`). | **Compite por tierra fértil** contra trigo/habas y **convierte grano duradero (`200 d`) en bebida perecedera (`5 d`)** quemando leña. No suma comida neta: compra **hidratación sin disentería + ánimo + variedad** (posible requisito de Casa N3/Taberna). | Cultivo de cebada (espiga más corta/clara), cuba y caldera de `cerveceria`, jarra de cerveza. `sacia 15`, `sed +35`, `vida 5 d` **`PROPUESTO`**. |
| **7** | **Setas de otoño en bosque profundo** | Recolección forestal otoñal (*estovers*) en Europa nórdica/oriental; alto valor estacional pero riesgo tóxico (Łuczaj et al., etnomicología europea). | `Harvest` efímero que **solo brota en otoño tras lluvia** en claros de **bosque espeso** (mismo bioma que lobos y jabalíes). | Empuja recolectores a **territorio de lobos y jabalíes** bajo lluvia fría en el peor pico de trabajo (otoño); `vida = 3 d` (o exige secado con fuego); pequeño riesgo de malestar si las junta un peón no especializado. | Racimos de setas junto a troncos (`HarvestView`), cesta de setas. `n = 3`, `sacia 20`, `vida 3 d` **`PROPUESTO`** (`~1,2–1,8` pers solo en otoño). |
| **8** | **Colmenas, miel y cera (*skeps*)** | Colmenas de paja (*skeps*) en lindes; muy poca miel por colmena (`3–5 kg/año`), pero la **cera** era clave para velas y la miel servía en medicina (Eva Crane, *World History of Beekeeping*, 1999). | `colmenar` (`Livestock` adaptado, 1 puesto, Prim–Ver cerca de bayas/bosque; `0` en Inv). Da poca `miel` + `cera`. | **No alimenta a la aldea** (`~0,2` pers/año): su razón de existir es dar **`miel` que no se pudre** (variedad + cura/ánimo) y **`cera`** (velas para casas N3/Ayuntamiento). Cosechar de más en otoño mata la colmena en invierno. | 3–4 colmenas de paja bajo alero, abejas en partículas, tarro de miel y bloque de cera. `miel`: `sacia 20`, `vida 360 d`; `~18–24` tarros/año **`PROPUESTO`**. |
| **9** | **Caza menor con lazos (conejos/liebres)** | Trampas de lazo campesinas en lindes del bosque cuando faltaba arco o caza mayor (Richard Almond, *Medieval Hunting*, 2003; Gaston Fébus, *Livre de la Chasse*, 1387). | Trampas (`1 madera + 1 lino`) en lindes (`Harvest`/trampa, todo el año, menos en nieve profunda). Atendidas por `cazador` o `trampista`. | **Gasta `lino`** en reposición, rinde poco (`4–6` carne por captura), y **si un lobo pasa cerca se roba la presa y rompe el lazo**. Sirve de puente si te quedás sin flechas o sin ciervos cerca, nunca reemplaza la caza mayor. | Lazo de estacas en el suelo, liebre low-poly pequeña. `~6–10` carne/estación por línea de 4 trampas **`PROPUESTO`**. |
| **10** | **Avellanas y harina de bellota de hambruna** | Durante la Gran Hambruna (1315–1317) se molió bellota lixiviada con agua hirviendo y ceniza para quitar taninos tóxicos, con sabor y moral pésimos (William Chester Jordan, *The Great Famine*, 1996). | `Harvest` otoñal de robledales: `avellanas` (rinde bajo, duran `180 d`) y botón de emergencia **`moler bellotas`** (pide mucha mano de obra + agua + leña para lavar taninos). | **Compite 1:1 con la montanera de cerdos** (el mismo robledal); las bellotas quitan ánimo (`−10` moral) y sacian poco (`18`), pero salvan vidas en hambruna sin ser jamás comida deseable. | Saco de nueces / bellotas, paso de lavado en caldera. `avellanas`: `sacia 25`, `vida 180 d`; `pan de bellota`: `sacia 18`, `ánimo −10` **`PROPUESTO`**. |
| **11** | **Aves marinas y huevos de acantilado (*fowling*)** *(propuesta propia)* | Recolección primaveral de huevos y captura de aves marinas con cuerdas en acantilados de St Kilda, Feroe, Islandia y Noruega (John Baldwin, *Sea Bird Fowling in Scotland and Faroe*, 1974). | `Harvest` en acantilados costeros (solo **primavera** para huevos; **primavera/otoño** para paso migratorio de aves con redes de lino/flechas). | **Riesgo real de caída/herida (`wounded`/`fallen`)** que activa la `curandera` y quita trabajadores; ventana estacional muy breve; gasta cuerda de lino o flechas. | Nidos en risco costero, siluetas de gansos/alcatraces, cuerda en acantilado. `~20–30` huevos/aves por estación con `5–8 %` riesgo de herida **`PROPUESTO`**. |

---

## B.3. Descartadas en voz alta (por ser "comida gratis" o redundantes)

1. **DESCARTADA — Huerta doméstica pasiva (sin trabajo del aldeano ni agua/semilla):**
   Si las casas del Lote 0 v2 generaran verduras solas solo por existir, cada casa nueva imprimiría comida proporcional a la población sin costar mano de obra, tierra de siembra ni logística. Rompería la escasez de golpe. **Solo tiene lugar en Salmar en su versión activa (#4 arriba)**, cobrando horas reales de trabajo a los vecinos, agua de la casa y semilla.
2. **DESCARTADA — Manzanos / huertos frutales y sidra como fuente principal:**
   Aunque históricamente reales en Inglaterra y Normandía (Woolgar 2006), los huertos perennes en city-builders suelen degenerar en "campos que no se aran ni se siembran ni agotan el suelo" (comida gratis a largo plazo tras plantar una vez). En una isla costera fría y salobre como Salmar son además ecológicamente marginales frente a pesca, nabos, cebada y cerdos. Solo tendrían sentido muy adelante si tardaran **2–3 años de juego sin dar fruto**, exigieran poda invernal, perdieran toda la floración con una helada tardía y pidieran prensa + barriles para sidra — demasiado costo de sistemas para no mejorar las decisiones centrales. *(Mejor dejar las `manzanas` como fruto del naufragio o comercio marítimo futuro.)*
3. **DESCARTADA — Manteca (como cadena separada hoy):**
   La manteca salada era histórica en Noruega e Islandia (*smjör*), pero hoy Salmar ya tiene `corral_cabras` → `leche` + `sal` → `queso` (`vida 60 d`, `sacia 40`) que encima pierde comida neta frente al pan. Agregar `leche + sal → manteca` sin vacas con pastura/heno propios ni una cocina que diferencie grasas solo duplicaría al queso sin dar una decisión nueva al jugador.
4. **DESCARTADA como comida regular — Algas comestibles (*dulse* / *Palmaria palmata*):**
   Aunque hay evidencia sólida de consumo medieval en Islandia, Escocia e Irlanda (leyes *Grágás*; Buckley et al., *Nature Communications*, 2023), poner algas cosechables en la playa todo el año **borraría el hambre del invierno** con costo casi nulo. Descartada como comida normal; si algún día entran las algas en Salmar, su mejor papel histórico (como en las Hébridas y Bretaña medieval) es como **abono costero para recuperar fertilidad del suelo** (cargando algas húmedas desde la costa hasta los campos), o a lo sumo *famine food* de emergencia extrema (`sacia 10`, mucha sed, fuerte castigo de ánimo **`PROPUESTO`**).

---

# Lo que revisaste y estaba bien (Regla 9)

- **Modelo de consumo y saciedad (`src/people/needs.gd`, `src/people/people_balance.gd`, `tools/sondas/medir_comida.gd`):** las cifras de `medir_comida.gd` (`2,04` rac/pers/día en campamento) y las 9.047 personas-día de las 4 aldeas (`2,31` rac/pers/día = `77,8` saciedad/día) coinciden casi al milímetro con la fórmula del código (`76,3–80,5` saciedad/día) y con el margen conservador de `Stocks.days_left` (`84,0`). No se encontraron fugas ni duplicaciones de raciones en el paso de comer ni en el libro de cuentas (`0` fallas de cuadre en las 4 partidas).
- **Motor de podredumbre (`PeopleBalance.rot_factor`, `Stocks.rot`, `Sites.rot_pantries`):** la dependencia exponencial con temperatura (`ROT_DOUBLE_C = 10`), congelamiento invernal (`ROT_FROZEN = 0,08`), penalización por lluvia (`+60 %`) y protección bajo techo (`HOME_ROT = 0,5`) están implementadas de forma limpia, coherente y consistente entre pilas, graneros, despensas y puestos de mercado.
- **Tope y regeneración de pesca (`src/world/harvest.gd`):** la lógica de `FISH_STOCK = 20`, `FISH_REST_H = 3 h`, `FISH_REGEN_DAY = 2,0/día`, `FISH_WINTER_N = 1` y lagos congelados en invierno funciona correctamente en la simulación (el único fallo encontrado es visual en la ficha, `H16-08`).
- **Reserva de leche para la quesería (`Livestock.recipe_floor`, `Livestock.refloor`, `Stocks.keep_of`):** el piso de `4` jarros de leche evita que la gente se tome la leche antes de cuajar el queso y se libera correctamente al elegir `"leche"` en la ficha (verificado en `test_corrales.gd`).
- **Reserva de semillas en campos (`Fields.next_job`, `Farming.harvest_cells`):** el apartado de `SEED_KEEP = 15 %`, la reserva de semilla para campos ya empezados (`_sowing_started`), la tolerancia diferenciada a helada y sequía por cultivo, la gracia de lo maduro (`GRACE_DAYS = 2`, `−25 %/día`) y el aviso del día previo al invierno (`winter_warning`) están sólidos y probados.
- **Libro de cuentas (`src/work/ledger.gd`):** registra día a día sin errores `hecho`, `usado`, `comido`, `podrido` y `hay` (incluyendo despensas y puestos de mercado), y los 4 autoguardados cuadraron con los resúmenes finales de `partida_emulada.gd`.
- **Cero errores de script:** en las 4 partidas de 84 días (`333` días simulados en total, `54–58` edificios por aldea) hubo **`0` errores de script** de GDScript.
