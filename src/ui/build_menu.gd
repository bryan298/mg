class_name BuildMenu
extends RefCounted
## El menú de construir por categorías (8-dic, pedido del usuario; referencia docs/referencias/menu_construir/
## menu_construir_1.jpg), como Manor Lords: 38 edificios en una sola grilla se salieron de la pantalla dos veces. Lo
## que sale de los datos: en qué pestaña va cada edificio y la nota con lo que hace (la de un taller sale de su
## receta, para que no diga algo que el taller no hace). El dibujo lo arma Toolbar. Esto es puro (test_menu_construir).

## [clave, nombre, edificios]: el orden de las pestañas y, adentro, el de las tarjetas.
const CATEGORIES := [
	["vivienda", "Vivienda", ["choza"]],
	["comida", "Comida", ["recolectora", "cazador", "pescador", "granja", "molino", "panaderia", "gallinero", "corral_cabras", "saladero", "secadero", "nasa", "ahumadero"]],
	["materiales", "Materiales", ["lenador", "lenera", "aserradero", "cantera", "barrero", "salina", "horno_tejas", "carbonera", "mina_hierro", "horno_metales"]],   # la salina, acá desde el 10-dic (la nasa no entraba en Comida)
	["talleres", "Talleres", ["curtiduria", "tejedor", "sastre", "zapatero"]],
	["almacenes", "Almacenes y transporte", ["deposito", "almacen", "granero", "mercado", "corral"]],
	["aldea", "Aldea", ["ayuntamiento", "pozo", "curandera", "campana", "cementerio", "fosa"]],
	["defensa", "Defensa", ["arqueria", "torre_vigia", "empalizada", "porton"]],
]

## Lo que hace cada uno que no es un taller (los talleres: su receta, `blurb`).
const BLURB := {
	"choza": "Casa de troncos para una familia. Guarda leña, comida y agua, y crece a casa.",
	"recolectora": "Junta bayas y hierbas en su zona.",
	"cazador": "Caza en su zona: carne y pieles.",
	"pescador": "Pesca desde su muelle. Va en la orilla.",
	"granja": "Siembra y cosecha los campos que trazás cerca.",
	"gallinero": "Las gallinas ponen huevos. En invierno comen grano.",
	"corral_cabras": "Las cabras dan leche y la cabrera hace queso con sal.",
	"salina": "Saca sal del mar en sus estanques. Va en la orilla del mar.",
	"saladero": "Sala el pescado para que dure el invierno.",
	"secadero": "Seca el pescado al viento frío, sin sal ni leña. La lluvia y el calor lo arruinan.",
	"nasa": "Atrapa anguilas en la orilla de un lago, sobre todo en otoño. La revisa el pescador; se gasta y se repara con lino.",
	"curtiduria": "Curte las pieles en sus tinas y cose abrigos para el invierno.",
	"lenador": "Tala los árboles de su zona y trae troncos.",
	"lenera": "Tala y parte los troncos en atados de leña para las casas.",
	"cantera": "Pica piedra de un yacimiento. Se agota.",
	"barrero": "Saca arcilla de un yacimiento. Se agota.",
	"carbonera": "Quema leña tapada y la hace carbón, que calienta el doble.",
	"mina_hierro": "Saca mineral de una veta de hierro. Se agota.",
	"deposito": "Pilas para lo que se cosecha y lo que piden las obras. Trae carretillas.",
	"almacen": "Guarda leña, tablones, telas y ropa cerca de las casas. Sus almaceneros lo traen.",
	"granero": "Guarda la comida cerca de las casas. Su gente la trae de las pilas lejanas.",
	"mercado": "Trazás el área: los mercaderes reparten comida, leña y ropa a toda la aldea.",
	"corral": "Los bueyes arrastran troncos y piedra a las obras con su boyero.",
	"pozo": "Agua limpia para las casas de cerca.",
	"curandera": "Cura a los heridos y a los enfermos con hierbas.",
	"campana": "Al tocarla, todos se meten en sus casas.",
	"cementerio": "Una tumba para cada muerto: la familia hace su duelo.",
	"fosa": "Fosa común: entierra muchos cuerpos, sin lápidas.",
	"ayuntamiento": "El centro de la aldea. Sube de nivel desde su ficha y cada nivel deja construir más cosas y tener una torre de arquero más.",
	"torre_vigia": "Un vigía con arco y flechas le tira desde arriba a los lobos y jabalíes que se acerquen.",
	"empalizada": "Muro de troncos que se traza punto por punto: frena a los animales.",
	"porton": "Puerta en la empalizada: la gente pasa, los animales no.",
}

## Lo que hace cada material que pide una obra (para avisar si todavía nadie lo hace).
const MAKER := {"tablones": "aserradero", "tejas": "horno_tejas", "arcilla": "barrero", "carbon": "carbonera", "lingote": "horno_metales", "mineral": "mina_hierro"}

## Por qué NO se puede construir ("" si se puede; puro con los datos): solo lo imposible de verdad, la tarjeta sale con
## el candado (panel 4 de la referencia). Hoy: la mina, si a ninguna veta de hierro le queda nada.
static func locked_why(tipo: String, sites) -> String:
	if sites == null: return ""
	var town: String = sites.build_locked(tipo) if sites.has_method("build_locked") else ""   # el ayuntamiento (8-dic): el nivel, el tope de torres
	if town != "": return town
	if bool(Sites.BUILDINGS.get(tipo, {}).get("veta", false)):
		var ever := false
		for d in sites.deposits.list:
			if String(d.tipo) != "hierro": continue
			if int(d.queda) > 0: return ""
			if int(d.inicial) > 0: ever = true
		return "Las vetas de hierro de la isla se agotaron." if ever else "No hay vetas de hierro en esta isla."
	return ""

## Lo que avisa la nota sin bloquear (puro con los datos): pide un material que no hay en las pilas y que nadie hace
## (ni un edificio terminado ni una obra): "Pide tablones y no hay: hace falta el aserradero". La obra se puede poner
## igual y espera el material, como en Manor Lords.
static func waits_for(tipo: String, sites, stocks) -> String:
	if sites == null or stocks == null: return ""
	var missing: PackedStringArray = []
	var pide: Dictionary = Sites.BUILDINGS.get(tipo, {}).get("pide", {})
	for k in pide:
		var have := int(stocks.amount(k))
		if not MAKER.has(k) or have >= int(pide[k]): continue   # alcanza lo que hay (el revisor: con 1 de 2 callaba y esperaba para siempre)
		var maker := String(MAKER[k])
		if sites.sites.any(func(x): return String(x.tipo) == maker): continue
		missing.append("%s y %s: hace falta %s" % [_name(k), "no hay" if have <= 0 else "no alcanzan", Sites.named(maker)])
	if missing.is_empty(): return ""
	return "Pide %s. La obra se puede poner: espera hasta que haya." % "; pide ".join(missing)

## La pestaña de un edificio ("" si no está en ninguna).
static func category_of(tipo: String) -> String:
	for c in CATEGORIES:
		if (c[2] as Array).has(tipo): return String(c[0])
	return ""

## El nombre de una pestaña.
static func category_name(key: String) -> String:
	for c in CATEGORIES:
		if String(c[0]) == key: return String(c[1])
	return ""

## Los edificios de una pestaña.
static func buildings_of(key: String) -> Array:
	for c in CATEGORIES:
		if String(c[0]) == key: return c[2]
	return []

## Lo que hace (puro). Un taller: "Hace harina con grano." (con su combustible), una línea por receta.
static func blurb(tipo: String) -> String:
	if BLURB.has(tipo): return BLURB[tipo]
	var lines: PackedStringArray = []
	for r in Crafts.recipes(tipo):
		var a := _name(String(r.get("a", "")))
		var de := String(r.get("de", ""))
		var con := String(r.get("con", ""))
		var line := "Hace %s" % a
		if de != "": line += " con %s" % _name(de)
		if con != "": line += (" y " if de != "" else " con ") + _name(con)
		lines.append(line + ".")
	return " ".join(lines)

## El nombre de una cosa en la nota, sin cantidades ("pan con harina y leña", no "panes con sacos de harina").
const PLAIN := {"leña": "leña", "carbon": "carbón"}
static func _name(kind: String) -> String:
	return String(PLAIN.get(kind, Stocks.catalog(kind).get("nombre", kind)))
