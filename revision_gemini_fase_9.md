# Revisión de código — Fase 9: La interfaz

- **Proyecto:** Salmar (Godot 4.7.2, GDScript 2.0)
- **Rama auditada:** `reinicio` (estado actual del árbol de trabajo, incluyendo arreglos ya aplicados de `revision_gemini.md` y fases 1–8)
- **Alcance:** `src/ui/` completo (`top_bar.gd`, `toolbar.gd`, `build_menu.gd`, `site_card.gd`, `villager_card.gd`, `field_card.gd`, `road_card.gd`, `professions_window.gd`, `ledger_window.gd`, `notices.gd`, `pause_menu.gd`, `saves_panel.gd`, `title_screen.gd`, `debug_panel.gd`, `harvest_tool.gd`, `field_tool.gd`, `grave_tip.gd`, `portraits.gd`, `ui_style.gd`, `menus.gd`, `zone_ring.gd`) y verificación exhaustiva de todos los `load(` y `ResourceLoader.exists(` con rutas construidas en `src/`.
- **Nota de no repetición:** Los fallos de herramientas de construcción y paneles ya documentados en Fase 7 (`build_tool.gd`, `wall_tool.gd`, `market_tool.gd`, mejoras de casas/ayuntamiento en `site_card.gd` y desbloqueos en `build_menu.gd`) no se repiten aquí.

---

## Resumen de hallazgos

| ID | Severidad | Certeza | Archivo | Clase de error | Resumen |
|---|---|---|---|---|---|
| F9-01 | **Alta** | Seguro | `src/ui/top_bar.gd:180-184` | Estado obsoleto / código inalcanzable | El bucle que sincroniza el estado pulsado de `_speed_btns` quedó después de `return _mood_faces[kind]` dentro de `_face()`. |
| F9-02 | **Alta** | Seguro | `src/ui/professions_window.gd:9-12, 109-199` | Desbordamiento de UI / controles inaccesibles | 31 filas de oficios (~1 800 px) en un `VBoxContainer` sin `ScrollContainer` ni tope de alto; la mitad inferior sale fuera de la pantalla. |
| F9-03 | **Media** | Seguro | `src/ui/site_card.gd:743-744, 842, 1114-1117` | Texto de UI engañoso / dato oculto | `stall_text` muestra `"0 de 0"` en rubros que el puesto del mercado por área no vende y nunca muestra la ropa del puesto de `"panos"`. |
| F9-04 | **Media** | Seguro | `src/ui/site_card.gd:941-961` | Falso diagnóstico en UI | `store_pickup_note` corta con `break` en el primer almacén/granero de `sites.sites` aunque exista un segundo almacén cercano y con gente. |
| F9-05 | **Media** | Seguro | `src/ui/site_card.gd:730, 1021, 1398` y `src/ui/professions_window.gd:47-55` | Botón que permite acción inválida | Los botones `+` permiten asignar más boyeros que bueyes (incluso en un corral vacío), burlando `can_add` de `_refresh_oxen`. |
| F9-06 | **Media** | Seguro | `src/ui/toolbar.gd:14` y `src/ui/ledger_window.gd:248` | Tabla de íconos incompleta | 10 bienes de `PeopleBalance.FOODS` / `ITEMS` faltan en `Toolbar.ITEM_ICON` pese a existir sus PNGs; el Libro Mayor los dibuja como `sack`. |
| F9-07 | **Baja** | Seguro | `src/ui/professions_window.gd:43, 103-107` | Métrica inconsistente con la simulación | `ProfessionsWindow` cuenta enfermos/caídos como `"Peones libres"` y reporta demoliciones como `"Construyen ahora"`. |
| F9-08 | **Baja** | Seguro | `src/world/mourning_view.gd:8-9` y `src/ui/toolbar.gd:127` | Activos faltantes con fallback | `cinta_luto.glb`, `luto_burbuja.png` y `cards/puesto.png` no existen en `assets/` (el código cae a fallbacks). |

Totales: **8 hallazgos confirmados (`Seguro`)** — 2 Alta, 4 Media, 2 Baja.

---

## Respuestas directas a las preguntas de Fase 9

### 1. Cada texto que dice algo de la aldea, ¿es verdad en todos los casos?
No en todos los casos. Además de los hallazgos detallados abajo (F9-03, F9-04 y F9-07), se verificaron estos matices:
- **Puestos de mercado por área (`SiteCard.stall_text`, F9-03):** miente/confunde en puestos especializados (`"panos"` muestra `"Guarda 0 de 0 raciones, 0 de 0 atados de leña (o bolsas de carbón) y 0 de 0 tragos de agua"`, ocultando la ropa que sí almacena).
- **Nota de acarreo a almacén/granero (`SiteCard.store_pickup_note`, F9-04):** con 2 almacenes o 2 graneros, puede decir `"queda lejos del almacén: hacé otro cerca"` o `"el almacén no tiene gente"` cuando el segundo almacén está al lado y sí está retirando la pila.
- **Ventana de oficios (`ProfessionsWindow`, F9-07):** `"Peones libres"` incluye adultos enfermos y caídos (a diferencia de `SiteCard:261` y `PeopleSim._check_stalled:2377`), y `"Construyen ahora"` incluye a quienes están demoliendo y omite a quienes construyen caminos (`apisonar`/`piedra_camino`).
- **Tooltip de leña en `TopBar` (`src/ui/top_bar.gd:121`):** dice `"Leña: en las pilas y en las casas"`, aunque `Sites.firewood_total(stocks)` (`src/work/sites.gd:612-617`) suma además el carbón (multiplicado por `PeopleBalance.CHARCOAL_HEAT`), el combustible en puestos de mercado y la carga de las carboneras (detalle menor de redacción).
- **Concordancia en `FieldCard.status_text` (`src/ui/field_card.gd:121`):** `"Espera %s para arar (los %s se siembran en %s)."` produce `"los trigo se siembran"`, `"los lino se siembran"` y `"los habas se siembran"`.

### 2. ¿Un botón deja hacer lo que no se puede?
Sí:
- **`SiteCard` (`+`) y `ProfessionsWindow` (`+`) en un corral de bueyes (F9-05):** permiten asignar hasta 2 boyeros incluso si el corral tiene 0 o 1 buey, contradiciendo el bloqueo explícito `can_add := cupo < mini(top, mine.size())` del propio panel `_refresh_oxen`.
- **`TopBar` botones de velocidad (F9-01):** no bloquean ni hacen algo ilegal en el reloj, pero al tener `toggle_mode = true` sin actualización de estado (por el código inalcanzable), pulsar dos veces el mismo botón lo deja visualmente apagado mientras la velocidad sigue activa, y pulsar varios deja múltiples botones encendidos a la vez.
- **`ProfessionsWindow` (F9-02):** el problema inverso — unos 15 oficios existentes quedan inaccesibles fuera de pantalla por falta de `ScrollContainer`.
- En el resto de botones auditados (`RoadCard` mejorar/cancelar, `FieldCard` rotación/cosechar ya/quitar, `SiteCard` cancelar/demoler/prioridad/límites/campana, `SavesPanel` guardar/cargar/borrar, `PauseMenu` y `TitleScreen`), los controles validan correctamente el estado o tienen confirmación de doble clic (salvo lo ya reportado en Fase 7 sobre mejoras/herramientas).

### 3. Auditoría exhaustiva de `load(` y `ResourceLoader.exists(` con rutas construidas

Se inspeccionaron **todas** las llamadas a `load(` y `ResourceLoader.exists(` en todo `src/` y se comprobó en disco la existencia de cada archivo resultante:

| Origen | Plantilla / origen de nombres | Casos comprobados | Faltantes en `assets/` | Impacto real |
|---|---|---:|---|---|
| `src/ui/site_card.gd:229-230` | `Toolbar.BUILDING_ICONS % (Sites.model_for(s) si choza/ayuntamiento else tipo)` | 46 (`choza`, `casa`, `casa_piedra`, `ayuntamiento_1..5` + resto de `BUILDINGS`) | **0** | OK (las 4 variantes de `puesto_<rubro>` se resuelven como `puesto.png` por el `if`). |
| `src/ui/site_card.gd:424` | `STORE_ICON` (11), `FOOD_ICON` (19), `SEED_ICON` (4) | 34 | **0** | OK (todos los ítems de `granero.almacena` y `almacen.almacena` están mapeados y existen). |
| `src/ui/site_card.gd:1860-1862` | `Toolbar.CARD_ICONS % tipo` para `TownHall.LEVELS[*].desbloquea` | 31 | **0** | OK. |
| `src/ui/toolbar.gd:365-367, 512-514` | `Toolbar.CARD_ICONS % tipo` y fallback `BUILDING_ICONS % tipo` para 41 `BUILDINGS` | 41 + 41 | **1** (`cards/puesto.png`) | Fallback a `assets/ui/buildings/puesto.png` (ver F9-08). |
| `src/ui/toolbar.gd:14`, `ledger_window.gd:248`, `site_card.gd:237` | `Toolbar.ICONS % ITEM_ICON[k]` | 27 valores en `ITEM_ICON`; 4 claves de `pide`/`costo` | **0** archivos faltantes, pero **10 claves omitidas** en `ITEM_ICON` | En `LedgerWindow`, 10 bienes caen al ícono genérico `sack` pese a existir sus PNGs (ver F9-06). |
| `src/ui/top_bar.gd:96, 101, 209, 276, 463` | `icon_season_0..3`, `w_<WeatherState.condition()>` (7 climas), `UIStyle.theme_tex` | 4 + 7 + 3 | **0** | OK. |
| `src/ui/professions_window.gd:9-12, 203` | `Toolbar.ICONS % icon` para las 31 filas de `ROWS` | 31 | **0** | OK. |
| `src/ui/notices.gd:73-126` | `HUD_ICON % ...`, `RES_ICON % ...`, `LIMIT_ICONS` | 35+ | **0** | OK. |
| `src/ui/ledger_window.gd:95-96, 242, 307, 319, 338` | Columnas, causas de muerte, estaciones, ánimo | 20+ | **0** | OK (excepto el efecto de F9-06 en la tabla de producción). |
| `src/ui/field_card.gd:13-14, 182, 449` | `ICON` (5) y `REASON_ICON` (5) | 10 | **0** | OK. |
| `src/ui/villager_card.gd:249, 342-351` | `Cinzel.ttf` y `NEED_ICONS` (6) | 7 | **0** | OK. |
| `src/ui/harvest_tool.gd:35-37`, `saves_panel.gd:133`, `ui_style.gd:65, 241` | Texturas de shader, población y tema | 17 | **0** | OK. |
| `src/world/sites_view.gd:139, 548` y `src/ui/build_tool.gd:106` | `MODELS % Sites.model_for(s)` (todos los `BUILDINGS` con `modelo != ""`, niveles de casa/ayuntamiento, 4 `puesto_<rubro>`, 29 `armazon`) | 76+ | **0** | OK (`cementerio`, `empalizada`, `porton` y `mercado` declaran `"modelo": ""` y los dibujan sus vistas dedicadas; `fosa` usa `"fosa_comun"`). |
| `src/world/walls_view.gd`, `cemetery_view.gd`, `roads_view.gd`, `pens_view.gd`, `wildlife_view.gd`, `people_view.gd` | Piezas 3D de muros, cementerio, caminos, corrales, fauna y personajes | 25+ | **0** | OK. |
| `src/world/camp_view.gd:50, 109, 239` | `pila_<model_key(kind)>.glb` para los 37 bienes de `PeopleBalance.FOODS` + `ITEMS` | 37 | **1** (`pila_agua.glb`) | Sin efecto en juego normal porque el agua no genera pilas en el suelo (ver F9-08). |
| `src/world/mourning_view.gd:8-9, 60, 110` | `cinta_luto.glb` y `luto_burbuja.png` | 2 | **2** (`cinta_luto.glb`, `luto_burbuja.png`) | Siempre usa los fallbacks procedurales `_ribbon_node()` y `_bubble()` (ver F9-08). |

---

## Hallazgos detallados

### [F9-01] `TopBar`: el sincronizado de botones de velocidad quedó después de `return` dentro de `_face()` (código inalcanzable)

- **Severidad:** Alta
- **Certeza:** Seguro
- **Clase de error:** Estado obsoleto / código muerto en la interfaz
- **Archivo y líneas:** `src/ui/top_bar.gd:159-184` y `src/ui/top_bar.gd:256-265`

```gdscript
# src/ui/top_bar.gd:159-184
func _face(kind: String) -> Texture2D:
	if _mood_faces.has(kind): return _mood_faces[kind]
...
	_mood_faces[kind] = ImageTexture.create_from_image(img)
	return _mood_faces[kind]
	for sp in _speed_btns:
		(_speed_btns[sp] as Button).set_pressed_no_signal(is_equal_approx(Clock.speed, float(sp)))
```

```gdscript
# src/ui/top_bar.gd:256-265
	for e in [[0.0, "⏸", "Pausa (Espacio)"], [1.0, "×1", "Normal (1)"], [2.0, "×2", "Rápido (2)"], [4.0, "×4", "Muy rápido (3)"]]:
		var sp: float = e[0]
		var b := Button.new()
		b.text = e[1]
		b.tooltip_text = e[2]
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(36, 32)
		UIStyle.style_button_dark(b)
		b.pressed.connect(func(): Clock.set_speed(sp))
		row.add_child(b)
		_speed_btns[sp] = b
```

- **Qué falla (escenario concreto):**
  El bloque `for sp in _speed_btns:` pertenecía al final de `_refresh()` (que termina en la línea 141), pero al insertar `village_parts()` y `_face()` entre medio quedó colgado **después de `return _mood_faces[kind]` dentro de `_face()`**, por lo que **nunca se ejecuta**.
  Como cada botón de velocidad tiene `toggle_mode = true` y no pertenecen a un `ButtonGroup`:
  1. Al iniciar la partida, ningún botón aparece pulsado aunque el reloj corra a `×1`.
  2. Si el jugador hace clic en `×2` y luego en `×4`, **ambos botones quedan encendidos a la vez**.
  3. Si el jugador hace clic dos veces en `×2`, el botón queda visualmente apagado mientras la simulación sigue corriendo a `×2`.
  4. Si el jugador pausa con `Espacio` o cambia la velocidad con las teclas `1`/`2`/`3`, desde `PauseMenu` o desde `DebugPanel`, los botones de `TopBar` jamás reflejan la velocidad real del juego.

- **Cómo comprobarlo:**
  Prueba GUT instanciando `TopBar`, llamando a `Clock.set_speed(2.0)` y ejecutando `_refresh()`: comprobar `assert_true((bar._speed_btns[2.0] as Button).button_pressed)` y `assert_false((bar._speed_btns[1.0] as Button).button_pressed)`. Hoy ambas fallan tras hacer clic en `×1` y luego cambiar a `×2`.

---

### [F9-02] `ProfessionsWindow`: 31 filas de oficios sin `ScrollContainer` ni límite de altura se salen de la pantalla

- **Severidad:** Alta
- **Certeza:** Seguro
- **Clase de error:** Desbordamiento de layout / controles inaccesibles
- **Archivo y líneas:** `src/ui/professions_window.gd:9-12` y `src/ui/professions_window.gd:109-199`

```gdscript
# src/ui/professions_window.gd:9-12
const ROWS := [
	["lenador", "axe", "Leñadores"], ["recolectora", "basket", "Recolectores"], ["lenera", "firewood", "Hacheros"],
	["pescador", "fish", "Pescadores"], ["salina", "salt_sack", "Salineros"], ["saladero", "salted_fish", "Saladeros"],
	["ahumadero", "smoked_meat", "Ahumadores"], ["gallinero", "eggs", "Gallineros"], ["corral_cabras", "milk", "Cabreros"],
	["arqueria", "bow", "Flecheros"], ["mina_hierro", "iron_ore", "Mineros"], ["horno_metales", "iron_ingot", "Fundidores"],
	["carbonera", "charcoal", "Carboneros"], ["granja", "sheaf", "Labradores"], ["corral", "ox", "Boyeros"],
	["torre_vigia", "shield", "Vigías"], ["puesto", "market", "Mercaderes"], ["cazador", "bow", "Cazadores"],
	["curandera", "herbs", "Curanderos"], ["curtiduria", "leather", "Curtidores"], ["molino", "flour", "Molineros"],
	["panaderia", "bread", "Panaderos"], ["tejedor", "cloth", "Tejedores"], ["sastre", "clothes", "Sastres"],
	["zapatero", "shoes", "Zapateros"], ["aserradero", "planks", "Aserradores"], ["barrero", "clay", "Barreros"],
	["horno_tejas", "tiles", "Tejeros"], ["cantera", "stone", "Canteros"], ["granero", "food", "Despenseros"],
	["almacen", "planks", "Almaceneros"],
]
```

```gdscript
# src/ui/professions_window.gd:109-158
func _build() -> void:
	var holder := VBoxContainer.new()
	holder.name = "VentanaOficios"
	holder.anchor_left = 0.5
	holder.anchor_right = 0.5
	holder.offset_top = 90.0
	holder.offset_left = -260.0
	holder.offset_right = 260.0
...
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	body.add_child(box)
...
	for r in ROWS:
		box.add_child(_make_row(r[0], r[1], r[2]))
	_busy = _label("", 13, UIStyle.INK_SOFT)
	_busy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_busy)
```

```gdscript
# src/ui/professions_window.gd:165-169
func _make_row(tipo: String, icon: String, title: String) -> Control:
	var f := PanelContainer.new()
	f.add_theme_stylebox_override("panel", UIStyle.field(8.0))
	f.custom_minimum_size = Vector2(0, 46)
```

- **Qué falla (escenario concreto):**
  Todas las filas de `ROWS` (31 en total) se crean como hijos directos de `box` (`VBoxContainer`) sin envolver la lista en un `ScrollContainer` ni ocultar oficios sin edificios construidos. Cada fila mide al menos `46 px` de alto + `8 px` de separación = `54 px` (`31 × 54 = 1 674 px`), más la cabecera (`~48 px`), la fila `"Peones libres"` (`~54 px`), márgenes del pergamino y el pie `_busy` ≈ **`1 820 px` de alto total**, empezando en `y = 90 px`.
  En cualquier pantalla de `1280×720` o `1920×1080` (espacio vertical disponible: `630 px` o `990 px`), entre **15 y 22 oficios** (desde Mercaderes, Cazadores, Curanderos, Molineros, Panaderos, Sastres, Zapateros, Aserradores, Canteros hasta Despenseros y Almaceneros, más el resumen `"Construyen ahora · acarrean"`) se cortan fuera del borde inferior de la ventana y **no se pueden ver ni pulsar con el mouse**.

- **Cómo comprobarlo:**
  Prueba GUT o sonda abriendo `ProfessionsWindow` (`P`) en un viewport de `1920×1080`: medir `win._panel.get_combined_minimum_size().y + win._panel.offset_top` (> `1800 px`, muy por encima de `1080 px`) y verificar que los botones `+`/`−` de `"almacen"` o `"granero"` tienen `get_global_rect().position.y > 1080`.

---

### [F9-03] `SiteCard.stall_text`: muestra `"0 de 0"` en rubros que el puesto no vende y oculta por completo el inventario del puesto de `"panos"`

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Texto de UI engañoso / omisión de información
- **Archivo y líneas:** `src/ui/site_card.gd:743-745`, `src/ui/site_card.gd:842`, `src/ui/site_card.gd:1114-1117` y `src/work/market.gd:52-55`

```gdscript
# src/ui/site_card.gd:743-745
	elif info.get("mercado", false):   # el puesto de mercado (10·4a): lo que guarda (el panel con el reparto, en la parte c)
		_zone_text.text = stall_text(Market.have(s), Market.caps(s), Market.homes_of(s, sites).size() if done else -1, s.has("mercado_de"))
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
```

```gdscript
# src/ui/site_card.gd:842
	_pile_text.visible = not bool(info.get("corral", false)) and not bool(info.get("mercado", false)) and not bool(info.get("vigia", false)) and not Storage.is_store(s)   # el corral y el puesto no tienen pila (lo suyo es arrastrar o repartir); el almacén y el granero lo dicen en su grilla
```

```gdscript
# src/ui/site_card.gd:1114-1117
static func stall_text(have: Dictionary, caps: Dictionary, homes: int = -1, area := false) -> String:
	var t := "Guarda %d de %d raciones, %d de %d atados de leña (o bolsas de carbón) y %d de %d tragos de agua." % [int(have.comida), int(caps.comida), int(have["leña"]), int(caps["leña"]), int(have.agua), int(caps.agua)]
	if homes < 0: return t
	return t + "\n" + homes_words(homes, area)
```

```gdscript
# src/work/market.gd:52-55
static func caps(s: Dictionary) -> Dictionary:
	var t := String(s.tipo)
	var g := goods_of(s)
	return {"comida": Sites.food_cap(t) if g.has("comida") else 0, "leña": int(Sites.firewood_cap(t)) if g.has("leña") else 0, "agua": Sites.water_cap(t) if g.has("agua") else 0}
```

- **Qué falla (escenario concreto):**
  En un mercado por área (`mercado_de`), cada puesto tiene un `rubro` (`verduras`, `pescado`, `lena` o `panos`; `Marketplace.RUBRO_GOODS`).
  - Al hacer clic en un puesto de `"panos"` (que guarda `abrigo`, `ropa` y `zapatos` en pilas propias de `Stocks`), `Market.caps(s)` devuelve `{"comida": 0, "leña": 0, "agua": 0}`. La ficha imprime literalmente:
    `"Guarda 0 de 0 raciones, 0 de 0 atados de leña (o bolsas de carbón) y 0 de 0 tragos de agua."`
    Además, como la línea `842` oculta `_pile_text` para cualquier edificio con `mercado == true`, el jugador **no puede ver en ningún lugar de la ficha** cuántos abrigos, túnicas ni zapatos tiene el puesto.
  - En los puestos de `"lena"` (`comida: 0, agua: 0`), `"pescado"` (`leña: 0, agua: 0`) y `"verduras"` (`leña: 0`), la ficha también imprime `"0 de 0"` para los bienes ajenos a su rubro.

- **Cómo comprobarlo:**
  Prueba GUT creando un puesto con `s["rubro"] = "panos"` y `s["mercado_de"] = 1`, llamando a `SiteCard.stall_text(Market.have(s), Market.caps(s), 4, true)`: devuelve `"Guarda 0 de 0 raciones, 0 de 0 atados de leña (o bolsas de carbón) y 0 de 0 tragos de agua.\nAbastece a toda la aldea (4 casas), las más cerca primero."` y no refleja las existencias de `Market.clothes_piles(s, stocks)`.

---

### [F9-04] `SiteCard.store_pickup_note`: `break` en el primer almacén/granero muestra falso aviso de lejanía o falta de personal cuando hay un segundo almacén cerca

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Falso diagnóstico en texto de interfaz
- **Archivo y líneas:** `src/ui/site_card.gd:938-964`

```gdscript
# src/ui/site_card.gd:938-964
	for i in own:
		var kind := String(stocks.piles[i].tipo)
		var what := String(Stocks.catalog(kind).get("nombre", kind))
		for st in sites.sites:
			if String(st.estado) != "lista" or not Storage.is_store(st): continue
			var why := Storage.skip_why(st, stocks, sites, i)
			if why == "no la guarda" or why == "otro almacén": continue
			if why == "insumo": parts.append("%s quedan para el taller de al lado" % what if what.ends_with("s") else "%s queda para el taller de al lado" % what)
			elif why == "lejos":
				parts.append("queda lejos %s (a más de %d m): hacé otro cerca" % [Sites.named(String(st.tipo), "de"), roundi(Storage.PERISH_HAUL_M if Storage.urgency(stocks.piles[i]) > 0.0 else Storage.HAUL_MAX_M)])
				short = parts[parts.size() - 1]
			elif why == "":
				var workers := 0
				if people:
					for p in people.all():
						if int(p.job) == int(st.id): workers += 1
				var who := "los almaceneros" if String(st.tipo) == "almacen" else "los despenseros"
				if workers > 0:
					parts.append("%s llevan %s %s" % [who, what, Sites.named(String(st.tipo), "a")])
					short = "%s lo llevan %s" % [who, Sites.named(String(st.tipo), "a")]
				else:
					parts.append("%s no tiene gente: nadie lleva %s" % [Sites.named(String(st.tipo)), what])
					short = "%s no tiene gente: nadie lo lleva" % Sites.named(String(st.tipo))   # sin capitalize: en Godot pone mayúscula a cada palabra
			break
```

- **Qué falla (escenario concreto):**
  El jugador construye un primer almacén (`st1`) en el barrio oeste y, más adelante, un taller (por ejemplo una leñera o un aserradero) y un segundo almacén (`st2`, con almaceneros) en el barrio este, a más de `Storage.HAUL_MAX_M` de `st1`.
  Al abrir la ficha del taller del barrio este, el bucle `for st in sites.sites:` evalúa primero `st1` (porque se construyó antes), obtiene `why == "lejos"`, agrega `"queda lejos del almacén (a más de … m): hacé otro cerca"` y ejecuta `break` en la línea `961` sin mirar `st2`. La ficha afirma que el taller quedó lejos y pide construir otro almacén, exactamente cuando el jugador ya tiene `st2` al lado retirándole la producción. Lo mismo ocurre si `st1` está cerca pero sin trabajadores y `st2` está cerca con trabajadores: informa `"el almacén no tiene gente: nadie lo lleva"`.

- **Cómo comprobarlo:**
  Prueba GUT con dos `almacen` terminados (`st1` a 200 m de una `lenera`, `st2` a 10 m con 1 almacenero asignado) y una pila de `leña` de la leñera: llamar a `card.store_pickup_note(lenera)` devuelve `" — queda lejos del almacén (...): hacé otro cerca."` en lugar de indicar que los almaceneros de `st2` la llevan.

---

### [F9-05] `SiteCard` y `ProfessionsWindow`: los botones `+` permiten asignar más boyeros que bueyes en un corral

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Botón que permite acción no válida / incoherencia entre controles
- **Archivo y líneas:** `src/ui/site_card.gd:729-730`, `src/ui/site_card.gd:1021`, `src/ui/site_card.gd:1396-1399`, `src/ui/professions_window.gd:47-55` y `src/work/sites.gd:366-371`

```gdscript
# src/ui/site_card.gd:729-730
	_minus.disabled = cupo <= 0
	_plus.disabled = cupo >= max_n
```

```gdscript
# src/ui/site_card.gd:1021
	var can_add := cupo < mini(top, mine.size())   # más boyeros que bueyes no sirve (el revisor)
```

```gdscript
# src/ui/site_card.gd:1396-1399
	_plus = _sign_button("+", "Uno más (lo fija: deja de ser automático)")
	_plus.name = "Mas"
	_plus.pressed.connect(func(): sites.set_cupo(selected, int(sites.get_site(selected).get("cupo", 0)) + 1))
```

```gdscript
# src/ui/professions_window.gd:47-55
static func raise(sites: Sites, tipo: String) -> bool:
	for s in sites.sites:
		if String(s.tipo) != tipo or s.estado != "lista": continue
		var info: Dictionary = Sites.BUILDINGS[tipo]
		if int(s.get("cupo", 0)) < int(info.puestos):
			sites.set_cupo(int(s.id), int(s.get("cupo", 0)) + 1)
			return true
	return false
```

```gdscript
# src/work/sites.gd:366-371
func set_cupo(id: int, n: int) -> void:
	var s := get_site(id)
	if s.is_empty() or int(BUILDINGS[s.tipo].get("puestos", 0)) <= 0: return
	s.cupo = clampi(n, 0, int(BUILDINGS[s.tipo].puestos))
	s.auto = false
	changed.emit(id)
```

- **Qué falla (escenario concreto):**
  El jugador construye un segundo corral (que nace con 0 bueyes, o un corral con 1 buey). En la sección de bueyes (`_refresh_oxen`, línea `1021`), el código impide explícitamente superar el número de bueyes (`# más boyeros que bueyes no sirve (el revisor)`), deshabilitando `"Asignar guía"`.
  Sin embargo, en la misma ficha `SiteCard`, el botón `+` (`_plus`) sigue habilitado hasta `max_n = 2`, y en `ProfessionsWindow` el botón `+` de `"Boyeros"` también sube `cupo` hasta `info.puestos = 2`. Al pulsarlo, `Sites.set_cupo` sube `cupo` a 1 o 2 en un corral sin bueyes, sacando peones libres para ocupar puestos de boyero que no tienen ningún buey que guiar.

- **Cómo comprobarlo:**
  Prueba GUT con un `corral` terminado y `oxen.in_pen(id).is_empty()`: comprobar que en `SiteCard` `_plus.disabled` es `false` y que pulsar `_plus` o llamar a `ProfessionsWindow.raise(sites, "corral")` devuelve `true` y deja `s.cupo == 1` pese a no haber ningún buey en ese corral.

---

### [F9-06] `Toolbar.ITEM_ICON`: 10 bienes con PNG dedicado faltan en la tabla y se muestran como `sack` en `LedgerWindow`

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Tabla de íconos incompleta
- **Archivo y líneas:** `src/ui/toolbar.gd:14` y `src/ui/ledger_window.gd:246-250`

```gdscript
# src/ui/toolbar.gd:14
const ITEM_ICON := {"madera": "wood", "piedra": "stone", "arcilla": "clay", "leña": "firewood", "bayas": "berries", "sal": "salt_sack", "pescado_fresco": "fish", "tablones": "planks", "tejas": "tiles", "piel": "hide", "abrigo": "leather", "hierbas": "herbs", "harina": "flour", "pan": "bread", "tela": "cloth", "ropa": "clothes", "zapatos": "shoes", "carne": "raw_meat", "carne_ahumada": "smoked_meat", "pescado_ahumado": "smoked_fish", "huevos": "eggs", "leche": "milk", "arco": "bow", "flechas": "arrows", "mineral": "iron_ore", "lingote": "iron_ingot", "carbon": "charcoal"}
```

```gdscript
# src/ui/ledger_window.gd:246-250
	for t in order:
		var ic := _icon(Toolbar.ICONS % String(Toolbar.ITEM_ICON.get(t, "sack")), 30)
		ic.tooltip_text = UIStyle.first_upper(String(Stocks.catalog(t).get("nombre", t)))
		grid.add_child(ic)
```

- **Qué falla (escenario concreto):**
  De los 37 bienes definidos en `PeopleBalance.FOODS` y `PeopleBalance.ITEMS`, **10 no figuran en `Toolbar.ITEM_ICON`** aunque todos tienen íconos propios ya presentes en `assets/ui/icons/resources/` (y de hecho 9 de ellos sí están mapeados en `SiteCard.FOOD_ICON`, `site_card.gd:28`):
  - `galleta` → existe `icon_biscuit_resource.png`
  - `pescado` → existe `icon_salted_fish_resource.png`
  - `queso` → existe `icon_cheese_resource.png`
  - `manzanas` → existe `icon_apple_resource.png`
  - `nabo` → existe `icon_turnip_resource.png`
  - `habas` → existe `icon_bean_pod_resource.png`
  - `grano` → existe `icon_grain_sack_resource.png` / `icon_wheat_grain_resource.png`
  - `agua` → existe `icon_water_resource.png`
  - `gavilla` → existe `icon_sheaf_resource.png`
  - `lino` → existe `icon_flax_resource.png`

  Al abrir el Libro Mayor (`L`), pestaña `"Lo que se hace y se gasta"`, cada una de estas filas (pescado salado, queso, nabos, habas, grano, gavillas, lino, manzanas, galleta) aparece con el mismo ícono genérico de bolsa (`icon_sack_resource.png`), haciendo indistinguibles los bienes a simple vista sin pasar el mouse por cada fila.

- **Cómo comprobarlo:**
  Prueba GUT iterando `PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys()` y verificando `assert_true(Toolbar.ITEM_ICON.has(k))` (falla para los 10 bienes listados arriba, cuyos PNG existen en `assets/ui/icons/resources/`).

---

### [F9-07] `ProfessionsWindow`: cuenta enfermos y caídos como `"Peones libres"` y suma demoliciones en `"Construyen ahora"`

- **Severidad:** Baja
- **Certeza:** Seguro
- **Clase de error:** Texto de UI desalineado con la simulación
- **Archivo y líneas:** `src/ui/professions_window.gd:41-44` y `src/ui/professions_window.gd:103-107` (comparado con `src/ui/site_card.gd:261`)

```gdscript
# src/ui/professions_window.gd:41-44
static func summary(sites: Sites, people: People, day: float) -> Dictionary:
	var list: Array = people.all() if people else []
	var idle := list.filter(func(p): return p.job < 0 and p.stage(day) != "nino").size()
	var rows := {}
```

```gdscript
# src/ui/professions_window.gd:103-107
	var building := 0
	var hauling := 0
	for p in people.all():
		if p.activity == "construir": building += 1
		elif p.activity == "acarrear": hauling += 1
	_busy.text = "Construyen ahora: %d  ·  acarrean: %d" % [building, hauling]
```

```gdscript
# src/ui/site_card.gd:261 (referencia correcta)
		var free := people.all().filter(func(p): return p.job < 0 and p.stage(day) != "nino" and not p.in_cradle and p.sick == "" and p.fallen < 0.0).size()   # como los cuenta el aviso (PeopleSim._check_stalled; fase 2 de Gemini, 8-dic)
```

- **Qué falla (escenario concreto):**
  1. Si los únicos 2 peones sin oficio están enfermos en cama o caídos tras un ataque de lobo, `SiteCard` y el aviso de obra trabada indican correctamente que no hay peones libres (`0`), pero `ProfessionsWindow` muestra `"Peones libres: 2"`, llevando al jugador a creer que tiene mano de obra ociosa disponible para asignar o construir.
  2. Cuando un aldeano está demoliendo un edificio (su `activity` también es `"construir"`), el pie de `ProfessionsWindow` lo cuenta en `"Construyen ahora"`; en cambio, quienes apisonan o empedran caminos (`activity` de camino) no aparecen en ninguno de los dos contadores.

- **Cómo comprobarlo:**
  Prueba GUT con 1 adulto sin oficio (`job = -1`) y `p.sick = "resfrio"` (o `p.fallen = 1.0`): `ProfessionsWindow.summary(sites, people, 10.0).idle` devuelve `1` mientras el filtro de `SiteCard:261` devuelve `0`.

---

### [F9-08] Activos inexistentes referenciados por `load(` / `ResourceLoader.exists(` en `MourningView`, `Toolbar` y `CampView`

- **Severidad:** Baja
- **Certeza:** Seguro
- **Clase de error:** Rutas de recursos faltantes (cubiertas por fallbacks o no alcanzadas)
- **Archivo y líneas:** `src/world/mourning_view.gd:8-9, 60, 110`, `src/ui/toolbar.gd:127, 365-367` y `src/world/camp_view.gd:50, 109, 239`

```gdscript
# src/world/mourning_view.gd:8-9, 60, 110
const RIBBON := "res://assets/buildings/salmar/cinta_luto.glb"
const BUBBLE := "res://assets/ui/luto_burbuja.png"
...
		var ribbon: Node3D = (load(RIBBON) as PackedScene).instantiate() if ResourceLoader.exists(RIBBON) else _ribbon_node()
...
	if ResourceLoader.exists(BUBBLE):
		_bubble_tex = load(BUBBLE)
```

```gdscript
# src/ui/toolbar.gd:127, 365-367
const CARD_ICONS := "res://assets/ui/buildings/cards/%s.png"
...
	var path := CARD_ICONS % tipo
	if not ResourceLoader.exists(path): path = BUILDING_ICONS % tipo   # sin retrato todavía: el medallón
	if ResourceLoader.exists(path): icon.texture = load(path)
```

- **Qué falla (escenario concreto):**
  1. `res://assets/buildings/salmar/cinta_luto.glb` y `res://assets/ui/luto_burbuja.png` **no existen** en el repositorio: el duelo sobre las casas y la burbuja de luto siempre caen al fallback procedural (`_ribbon_node()` y `_bubble()`).
  2. `res://assets/ui/buildings/cards/puesto.png` **no existe** (es el único de los 41 edificios de `Sites.BUILDINGS` sin tarjeta en `assets/ui/buildings/cards/`). En `Toolbar` (`366` y `513`) hay fallback a `assets/ui/buildings/puesto.png`, y `puesto` no está en `TownHall.LEVELS[*].desbloquea` (que en `site_card.gd:1860-1862` **no** tiene fallback), por lo que hoy no rompe ninguna tarjeta visible, pero cualquier incorporación futura de `puesto` a `desbloquea` mostraría un hueco vacío.
  3. `res://assets/buildings/salmar/pila_agua.glb` **no existe** (de los 37 bienes de `PeopleBalance`, los otros 36 sí tienen `pila_<model_key>.glb`). En la partida normal el agua no crea pilas en el suelo, así que `CampView` nunca lo carga, pero conviene saber que es la única excepción del catálogo.

- **Cómo comprobarlo:**
  Comprobar en disco o en GUT con `ResourceLoader.exists(...)` las cuatro rutas anteriores: todas devuelven `false`.

---

## Lo que se revisó y estaba bien

- **`VillagerCard` (`src/ui/villager_card.gd`) y `Portraits` (`src/ui/portraits.gd`):** el retrato, las 6 barras de necesidades (con todos sus íconos verificados en disco), la actividad, la casa, la ropa, el ánimo con causas desglosadas y la limpieza de cámara/re-renderizado de retratos funcionan sin referencias rotas ni texto contradictorio.
- **`FieldCard` (`src/ui/field_card.gd`) y `FieldTool` (`src/ui/field_tool.gd`):** la rueda anual (`YearWheel`) cachea las texturas en `_tex` evitando fugas o cuadros blancos en `_draw`; los 5 íconos de cultivo y 5 de causa existen en disco; el botón `"Cosechar ya"` valida correctamente cuándo se puede cosechar; `"Quitar campo"` pide confirmación de doble clic; `FieldTool` maneja correctamente el soltado del mouse sobre paneles (`_process:376`) y exige una granja antes de activar `C`.
- **`RoadCard` (`src/ui/road_card.gd`):** botón de mejora deshabilitado cuando `Roads.can_upgrade` es falso, botón de cancelar mejora con confirmación de doble clic, y limpieza correcta de la selección al desaparecer el tramo.
- **`Notices` (`src/ui/notices.gd`):** todos los íconos de `HUD_ICON`, `RES_ICON` y `LIMIT_ICONS` existen en disco; el apilado respeta el grupo `Notices.BELOW` para no tapar el título ni la cruz de `SiteCard`, `FieldCard` o `RoadCard`; el clic centra la cámara en el lugar del aviso.
- **`SavesPanel` (`src/ui/saves_panel.gd`), `PauseMenu` (`src/ui/pause_menu.gd`) y `TitleScreen` (`src/ui/title_screen.gd`):** el borrado pide segundo clic de confirmación, las partidas corruptas (`not e.ok`) deshabilitan el botón de carga, los slots reservados (`autosave`/`quicksave`) no se sobreescriben al guardar desde la lista y las ventanas cierran/pausan correctamente.
- **`GraveTip` (`src/ui/grave_tip.gd`), `HarvestTool` (`src/ui/harvest_tool.gd`), `ZoneRing` (`src/ui/zone_ring.gd`), `UIStyle` (`src/ui/ui_style.gd`), `Menus` (`src/ui/menus.gd`) y `DebugPanel` (`src/ui/debug_panel.gd`):** todas las rutas de shaders, fuentes (`Cinzel.ttf`) y texturas de tema (`ui_aro_acero.png`, `ui_divisor.png`, `ui_engranaje.png`) existen en `assets/`; `DebugPanel` sí sincroniza correctamente sus propios `_speed_buttons`, `_weather_buttons` y `_soil_buttons` en `_process()`.
- **Modelos 3D y retratos de edificios (`SitesView`, `BuildTool`, `SiteCard._portrait`, `TownHall.LEVELS`):** los 41 tipos de `Sites.BUILDINGS` (con sus 3 niveles de casa, 5 niveles de ayuntamiento, 4 rubros de puesto, 29 armazones y piezas de muros/cementerio) existen todos en disco sin `GLB` ni medallones rotos (el arreglo en `SiteCard:229` evita pedir `puesto_<rubro>.png` y el arreglo en `BuildTool:105` evita pedir `ayuntamiento.glb`).
