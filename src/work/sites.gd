class_name Sites
extends RefCounted
## Las obras (paso 9.2 de docs/ALDEANOS.md; datos con su guardado, sección "obras"). Como en
## Farthest Frontier y Manor Lords: el JUGADOR pone la obra; los peones le llevan el material
## de las pilas (uno por viaje, reservado al decidir: nadie lleva de más) y, cuando tiene todo,
## la levantan entre varios (hasta `constructores` a la vez). Terminada, queda "lista".
## Lo entregado sale de las pilas y queda en la obra: la conservación lo cuenta.
## Las reservas no se guardan (al cargar, quien iba a una obra decide de nuevo).

signal finished(id: int)
signal upgraded(id: int, level: int)   ## una casa terminó su mejora (la casa que crece, 5.23)
signal changed(id: int)
signal removed(id: int)            ## se canceló la obra

## Lo que se puede construir: cómo se llama, qué pide, cuánto trabajo (s de juego de UNA persona),
## su radio (para la malla y para pararse al lado) y cuántos trabajan a la vez.
const BUILDINGS := {
	"deposito": {"nombre": "depósito", "fem": false, "pide": {"madera": 4}, "trabajo": 60.0, "radio": 2.6, "constructores": 3,
		"guarda": ["madera", "piedra"],   ## el Stockyard de Farthest Frontier: troncos y piedras al aire libre
		## Su gente (la tanda de almacenes, 10-dic; el patio de Farthest Frontier): va a buscar los troncos y la piedra a
		## las pilas del leñador y la cantera, como el almacén (Storage). Sin tope (`tope` 0), como siempre. El
		## automático le da gente al final (Jobs.LAST): lo cosechado igual llega solo.
		"almacena": ["madera", "piedra"], "tope": 0, "puestos": 2, "oficio": ["acopiador", "acopiadora"], "oficios": "acopiadores",
		## sus pilas, adentro del corral (local: +Z es el frente abierto), y la cerca (atrás y a los
		## costados: 5,4 × 4,2 m) para recortarla de la malla
		"pilas": [["madera", Vector3(-1.3, 0.0, -0.6)], ["piedra", Vector3(1.4, 0.0, -0.6)]], "ancho": 5.4, "fondo": 4.2, "abierto": 2.1},
	## La choza: la primera casa, de troncos con techo de paja (tools/blender/salmar_obras.py,
	## según la referencia del usuario). Duermen ahí hasta `camas` personas en vez de en las
	## carpas. Mientras se levanta se ve su armazón con la escalera.
	## `solido`: las paredes (ancho × fondo, m) que se recortan de la malla al terminarla; el
	## círculo de 2,4 m dejaba afuera las esquinas de una casa de 5,6 × 4,5 m y se pasaba por ellas.
	## El radio de la choza (10-dic, PROPUESTO): 4.5 m, para que entre el patio con cerca de las casas de
	## Gemini (lote 0 v2: 8.8 × 8 m la choza, 9.4 × 8.6 la de piedra). Era 2.4, la cabaña sola: pegadas,
	## los patios se pisaban y la cerca caía sobre el camino. El barrio queda más abierto (decisión del usuario).
	## "puerta": a cuántos m del centro queda la puerta (door_of), donde estaba con el radio viejo: la gente
	## entra a la cabaña, no a la cerca; el camino llega al borde del patio (sides_of).
	"choza": {"nombre": "choza", "fem": true, "pide": {"madera": 6}, "trabajo": 90.0, "radio": 4.5, "puerta": 3.1, "constructores": 3, "camas": 4, "armazon": "armazon_choza",
		"solido": [5.5, 4.4]},
	## Los primeros oficios (paso 9.3), como la Woodcutter's Lodge y la Forager Shack de Farthest
	## Frontier: `puestos` (el máximo de trabajadores), `oficio` (cómo se llama el que trabaja: él y ella),
	## `zona` (el radio en m donde trabajan: no salen de ahí), `cosecha` (qué juntan: un tipo de
	## Harvest) y su pila al costado, donde dejan lo que juntan.
	"lenador": {"nombre": "cabaña del leñador", "fem": true, "pide": {"madera": 5}, "trabajo": 70.0, "radio": 2.2, "constructores": 3,
		"puestos": 2, "oficio": ["leñador", "leñadora"], "oficios": "leñadores", "zona": 24.0, "cosecha": "arbol",
		"pilas": [["madera", Vector3(3.0, 0.0, -0.4)]], "solido": [3.6, 3.0]},
	"recolectora": {"nombre": "choza de la recolectora", "fem": true, "pide": {"madera": 3}, "trabajo": 45.0, "radio": 1.9, "constructores": 2,
		"puestos": 2, "oficio": ["recolector", "recolectora"], "oficios": "recolectores", "zona": 50.0, "cosecha": "bayas",   # era 30: la mejor zona cerca del pueblo tenía 3 a 7 matas y quedaba vacía a media mañana del primer día (la auditoría del 7-dic)
		"pilas": [["bayas", Vector3(2.6, 0.0, -0.3)]], "solido": [3.0, 3.0]},
	## La cabaña del cazador (paso 12b; docs/referencias/fase12/caza_1_cazador.jpg): el cazador sale a su
	## zona, caza un ciervo de un manchón que esté por encima del límite (Hunting.LIMIT), lo trae al hombro
	## y lo carnea en la mesa (`mesa`): la carne a su pila y la piel apilada. `caza`: su oficio no cosecha
	## nodos fijos, la presa se mueve (WildlifeRun).
	# La torre de vigía (8-dic, Watchtower; docs/AYUNTAMIENTO.md): un vigía con arco y flechas le tira desde arriba a los
	# lobos y jabalíes; cuántas se pueden poner lo dice el nivel del ayuntamiento (TownHall.towers_allowed). Medidas del
	# modelo (salmar_empalizada.py, medidas.json): el "Puesto" del arquero a 4 m, el pie de la escalera adelante (+Z).
	"torre_vigia": {"nombre": "torre de vigía", "fem": true, "pide": {"madera": 12, "piedra": 4}, "trabajo": 70.0, "radio": 1.8, "constructores": 2,
		"puestos": 1, "oficio": ["vigía", "vigía"], "oficios": "vigías", "vigia": true, "alcance": 30.0,
		"puesto_arquero": Vector3(0.0, 4.0, -0.1), "escalera": Vector3(0.45, 0.0, 2.3), "solido": [2.82, 3.41], "armazon": "armazon_torre_vigia"},
	"cazador": {"nombre": "cabaña del cazador", "fem": true, "pide": {"madera": 8}, "trabajo": 55.0, "radio": 2.6, "constructores": 2,
		"puestos": 1, "oficio": ["cazador", "cazadora"], "oficios": "cazadores", "zona": 55.0, "caza": true, "mesa": Vector3(2.25, 0.0, 1.45),
		"pilas": [["carne", Vector3(-2.55, 0.0, 0.55)], ["piel", Vector3(3.75, 0.0, 3.0)],
			["arco", Vector3(-2.75, 0.0, 1.8), Vector3(-1.0, 0.0, 0.0)], ["flechas", Vector3(-2.65, 0.0, 2.85), Vector3(-1.0, 0.0, 0.0)]],   # 7-dic (Archery): los arcos y las flechas, al costado izquierdo, mirando afuera
		"solido": [3.3, 3.7], "armazon": "armazon_cazador"},   # tools/blender/salmar_caza.py: la mesa bajo el alero (a la derecha), el secadero adelante; bajo el alero se camina
	## La choza de la curandera (paso 12d; docs/referencias/fase12/salud_4_curandero.jpg): cura a los heridos
	## a su mesa (`mesa`) o en sus camas (`camas_cura`, adentro: `camas_pos`), y junta hierbas de su huerta
	## (`huerta`) de primavera a otoño. `cura`: su oficio (Healing). `camas_cura`: las de los pacientes ("camas" a secas la haría una casa). Los lugares, del modelo (salmar_curandera.py).
	"curandera": {"nombre": "choza de la curandera", "fem": true, "pide": {"madera": 8}, "trabajo": 60.0, "radio": 2.6, "constructores": 2,
		"puestos": 1, "oficio": ["curandero", "curandera"], "oficios": "curanderos", "cura": true, "camas_cura": 2,
		"camas_pos": [Vector3(-1.3, 0.0, -0.5), Vector3(0.95, 0.0, -0.5)], "mesa": Vector3(1.05, 0.0, 3.32), "huerta": Vector3(-3.95, 0.0, 0.9),
		"pilas": [["hierbas", Vector3(-2.5, 0.0, 2.95)]], "solido": [4.48, 3.98], "armazon": "armazon_curandera"},   # salmar_curandera.py: la mesa adelante a la derecha, la huerta cercada a la izquierda
	## La curtiduría (12e; docs/ALDEANOS.md 5.21, panel TANNERY de la referencia 2): como la de Farthest
	## Frontier, con una piel y dos baldes de agua hace un abrigo de piel (Clothing). El curtidor trae el
	## agua para las tinas ("agua_tinas", su propia clave: "agua" es la de las casas) y las pieles de la
	## pila del cazador, y curte en el caballete (`mesa`); los abrigos quedan en su pila.
	"curtiduria": {"nombre": "curtiduría", "fem": true, "pide": {"madera": 6}, "trabajo": 70.0, "radio": 3.0, "constructores": 2,
		"puestos": 1, "oficio": ["curtidor", "curtidora"], "oficios": "curtidores", "curte": true, "mesa": Vector3(0.0, 0.0, 2.35),
		"pilas": [["abrigo", Vector3(1.0, 0.0, 0.55)]], "solido": [4.8, 1.4], "solido_c": [0.0, -0.9], "armazon": "armazon_curtiduria"},   # salmar_curtiduria.py: el caballete adelante en el medio, las tinas y la pared atrás
	## La choza del pescador (paso 11b): su zona tiene que tener costa (lugares de pesca: `costa`);
	## el pescador pesca con caña en la orilla y deja el pescado en su pila. Todo el año.
	"pescador": {"nombre": "choza del pescador", "fem": true, "pide": {"madera": 4}, "trabajo": 50.0, "radio": 2.3, "constructores": 2,
		"puestos": 2, "oficio": ["pescador", "pescadora"], "oficios": "pescadores", "zona": 22.0, "cosecha": "pesca", "costa": 2,
		"pilas": [["pescado_fresco", Vector3(2.7, 0.0, -0.2)]], "solido": [3.0, 2.6]},
	## La leñera (paso 11a; desde el paso 11 como la cabaña del leñador de Manor Lords, decisión del
	## usuario, docs/ALDEANOS.md 5.12): el hachero tala un árbol de su zona, lo parte ahí mismo
	## (`convierte`: el tronco, en SPLIT_GIVES atados) y lleva la leña a su pila. Los troncos de las
	## pilas quedan para las obras. Trabaja hasta su meta (`meta`, o la sugerida por las casas que hay:
	## `firewood_goal`) y vuelve cuando baja, como los límites de Farthest Frontier.
	"lenera": {"nombre": "leñera", "fem": true, "pide": {"madera": 3}, "trabajo": 40.0, "radio": 2.0, "constructores": 2,
		"puestos": 2, "oficio": ["hachero", "hachera"], "oficios": "hacheros", "zona": 24.0, "cosecha": "arbol",
		"convierte": {"de": "madera", "a": "leña"},
		"pilas": [["leña", Vector3(2.5, 0.0, -0.2)]], "solido": [2.8, 2.2]},
	## La salina (paso 11d): estanques de agua de mar en la orilla, casi al nivel del agua (`mar`:
	## lo comprueba ShorePlanner.salt_site). El sol los seca (Sites.evaporate) y el salinero rastrilla
	## la costra de sal desde el borde (`rastrillo`, mirando a `mira`, local) y la lleva a su pila.
	## La piedra, para los bordes de los estanques: su primer uso.
	## Como la referencia del usuario (docs/referencias/fase11/sal_11d_descripcion.md): seis
	## estanques en grilla de 2 × 3 con la compuerta hacia el mar (atrás, −Z local: BuildTool la
	## gira sola hacia el agua) y la casilla a un costado. Se rastrilla desde el lado de tierra,
	## frente a cada columna (`rastrillos`), mirando al estanque de adelante.
	"salina": {"nombre": "salina", "fem": true, "pide": {"madera": 3, "piedra": 2}, "trabajo": 60.0, "radio": 3.3, "constructores": 2,
		"puestos": 2, "oficio": ["salinero", "salinera"], "oficios": "salineros", "salina": true, "mar": true,
		"rastrillos": [Vector3(-2.2, 0.0, 2.25), Vector3(-0.6, 0.0, 2.25), Vector3(1.0, 0.0, 2.25)], "mira_z": 0.75,
		"pilas": [["sal", Vector3(2.9, 0.0, 2.3)]], "solido": [6.6, 3.4]},
	## La granja (la siembra, docs/SIEMBRA.md): el puesto de los labradores, que atienden los campos de
	## su área (`area`, m), el de más prioridad primero; guarda lo cosechado en sus pilas y trilla el
	## trigo en su era (`era`, local). En invierno el automático deja solo WINTER_FARMERS (decisión 3).
	## El modelo (siembra, parte 3, docs/referencias/fase11/siembra_1_granja.jpg): la casa de 4,2 ×
	## 3,4 m con la cumbrera a lo largo del frente y, pegado al hastial izquierdo, el alero abierto
	## con la era (`era`, donde se trilla) y el grano bajo techo atrás; adelante los nabos y las
	## habas, las gavillas esperando junto al alero y el lino contra la pared derecha.
	"granja": {"nombre": "granja", "fem": true, "pide": {"madera": 6}, "trabajo": 90.0, "radio": 3.6, "constructores": 3,
		"puestos": 4, "oficio": ["labrador", "labradora"], "oficios": "labradores", "granja": true, "area": 45.0, "era": Vector3(-3.3, 0.0, 0.5),
		"armazon": "armazon_granja",
		"pilas": [["nabo", Vector3(0.8, 0.0, 2.9)], ["habas", Vector3(2.3, 0.0, 2.9)], ["gavilla", Vector3(-3.4, 0.0, 2.9)], ["grano", Vector3(-3.6, 0.0, -0.9)], ["lino", Vector3(3.3, 0.0, 0.2)]],
		"solido": [4.2, 3.4]},
	## El saladero (11e, panel 5 de la referencia de la sal): un galpón abierto cerca de la orilla. El
	## saladero trae la sal de a una bolsa y la guarda adentro (en "sal", como los estanques de la
	## salina), y sala en la mesa (`mesa`, local) el pescado fresco de la pila más cerca; el pescado
	## salado queda en su pila.
	## Los talleres (Crafts, docs/ALDEANOS.md 5.23): el que trabaja trae lo que pide la receta de la pila
	## más cerca (`de`, `n_de`), lo trabaja en su mesa `s` segundos y deja lo que sale (`a`, `n_a`) en
	## la pila del taller. Sin `de` (la cantera, el barrero) saca directamente. Paran con la pila llena.
	## Las medidas (radio, solido, mesa, pilas) son las de sus modelos (salmar_talleres_a.py y _b.py).
	"molino": {"nombre": "molino", "fem": false, "pide": {"madera": 5, "piedra": 3}, "trabajo": 60.0, "radio": 2.3, "constructores": 2,
		"puestos": 1, "oficio": ["molinero", "molinera"], "oficios": "molineros", "mesa": Vector3(0.0, 0.0, 0.72),
		"taller": {"de": "grano", "n_de": 2, "a": "harina", "n_a": 2, "s": 25.0, "que": "muele el grano", "va": "va a buscar grano para moler"},
		"pilas": [["harina", Vector3(2.35, 0.0, -0.3)]], "solido": [3.48, 2.51], "solido_c": [0.0, -0.54], "armazon": "armazon_molino"},
	"panaderia": {"nombre": "panadería", "fem": true, "pide": {"madera": 5, "piedra": 4}, "trabajo": 70.0, "radio": 2.8, "constructores": 2,
		"puestos": 1, "oficio": ["panadero", "panadera"], "oficios": "panaderos", "mesa": Vector3(-0.45, 0.0, 1.75),
		"taller": {"de": "harina", "n_de": 2, "a": "pan", "n_a": 3, "s": 30.0, "que": "amasa y hornea el pan", "va": "va a buscar harina para el pan", "con": "leña", "n_con": 1},
		"pilas": [["pan", Vector3(-3.05, 0.0, 0.95)]], "solido": [5.02, 3.06], "solido_c": [0.07, -0.26], "armazon": "armazon_panaderia"},
	"tejedor": {"nombre": "telar", "fem": false, "pide": {"madera": 5}, "trabajo": 55.0, "radio": 2.3, "constructores": 2,
		"puestos": 1, "oficio": ["tejedor", "tejedora"], "oficios": "tejedores", "mesa": Vector3(0.0, 0.0, 0.3),
		"taller": {"de": "lino", "n_de": 2, "a": "tela", "n_a": 1, "s": 40.0, "que": "teje el lino", "va": "va a buscar lino para tejer"},
		"pilas": [["tela", Vector3(-2.35, 0.0, -0.4)]], "solido": [3.4, 1.46], "solido_c": [0.0, -0.83], "armazon": "armazon_tejedor"},
	"sastre": {"nombre": "sastrería", "fem": true, "pide": {"madera": 4}, "trabajo": 45.0, "radio": 2.2, "constructores": 2,
		"puestos": 1, "oficio": ["sastre", "costurera"], "oficios": "sastres", "mesa": Vector3(-0.35, 0.0, 1.75),
		"taller": {"de": "tela", "n_de": 1, "a": "ropa", "n_a": 1, "s": 35.0, "que": "corta y cose una túnica", "va": "va a buscar tela"},
		"pilas": [["ropa", Vector3(2.45, 0.0, -0.4)]], "solido": [3.44, 2.84], "solido_c": [0.0, -0.3], "armazon": "armazon_sastre"},
	"zapatero": {"nombre": "zapatería", "fem": true, "pide": {"madera": 4}, "trabajo": 45.0, "radio": 2.0, "constructores": 2,
		"puestos": 1, "oficio": ["zapatero", "zapatera"], "oficios": "zapateros", "mesa": Vector3(0.32, 0.0, 1.5),
		"taller": {"de": "piel", "n_de": 1, "a": "zapatos", "n_a": 2, "s": 40.0, "que": "corta el cuero y cose zapatos", "va": "va a buscar una piel"},
		"pilas": [["zapatos", Vector3(2.4, 0.0, -0.5)]], "solido": [3.14, 2.64], "solido_c": [0.0, -0.3], "armazon": "armazon_zapatero"},
	"aserradero": {"nombre": "aserradero", "fem": false, "pide": {"madera": 6}, "trabajo": 60.0, "radio": 3.2, "constructores": 2,
		"puestos": 2, "oficio": ["aserrador", "aserradora"], "oficios": "aserradores", "mesa": Vector3(0.35, 0.0, 0.79),
		"taller": {"de": "madera", "n_de": 1, "a": "tablones", "n_a": 3, "s": 30.0, "que": "asierra el tronco en tablones", "va": "va a buscar un tronco para aserrar", "herramienta": "hacha"},
		"pilas": [["tablones", Vector3(3.3, 0.0, -0.2)]], "solido": [4.7, 1.69], "solido_c": [-0.7, -0.19], "armazon": "armazon_aserradero"},
	"horno_tejas": {"nombre": "horno de tejas", "fem": false, "pide": {"madera": 3, "piedra": 6}, "trabajo": 70.0, "radio": 3.3, "constructores": 2,
		"puestos": 1, "oficio": ["tejero", "tejera"], "oficios": "tejeros", "mesa": Vector3(0.0, 0.0, 1.17),
		"taller": {"de": "arcilla", "n_de": 2, "a": "tejas", "n_a": 4, "s": 40.0, "que": "moldea y cuece las tejas", "va": "va a buscar arcilla", "con": "leña", "n_con": 2},
		"pilas": [["tejas", Vector3(3.8, 0.0, -0.3)]], "solido": [5.66, 2.72], "solido_c": [-0.06, -0.32], "armazon": "armazon_horno_tejas"},
	"cantera": {"nombre": "cantera", "fem": true, "pide": {"madera": 4}, "trabajo": 50.0, "radio": 5.0, "constructores": 2,
		"puestos": 2, "oficio": ["cantero", "cantera"], "oficios": "canteros", "rocas": true, "yacimiento": "piedra", "mesa": Vector3(-0.6, 0.0, -0.17),
		"taller": {"de": "", "a": "piedra", "n_a": 1, "s": 30.0, "que": "corta un bloque de piedra"},
		"pilas": [["piedra", Vector3(4.5, 0.0, 0.7)]], "solido": [6.02, 3.73], "solido_c": [0.01, -2.14], "armazon": "armazon_cantera"},
	"barrero": {"nombre": "barrero", "fem": false, "pide": {"madera": 2}, "trabajo": 30.0, "radio": 3.0, "constructores": 2,
		"puestos": 1, "oficio": ["barrero", "barrera"], "oficios": "barreros", "orilla": true, "yacimiento": "arcilla", "mesa": Vector3(0.15, 0.0, 1.17),
		"taller": {"de": "", "a": "arcilla", "n_a": 2, "s": 25.0, "que": "saca arcilla del pozo", "herramienta": "pala"},
		"pilas": [["arcilla", Vector3(2.7, 0.0, -0.3)]], "solido": [3.23, 3.54], "solido_c": [-0.13, -0.73], "armazon": "armazon_barrero"},
	"saladero": {"nombre": "saladero", "fem": false, "pide": {"madera": 4}, "trabajo": 55.0, "radio": 2.3, "constructores": 2,
		"puestos": 1, "oficio": ["saladero", "saladera"], "oficios": "saladeros",
		"sala": {"de": "pescado_fresco", "a": "pescado", "con": "sal"}, "mesa": Vector3(-0.7, 0.0, 2.0),
		"pilas": [["pescado", Vector3(2.8, 0.0, -0.2)]], "solido": [3.6, 2.8]},
	## El secadero de pescado al viento (10-dic, la primera de las fuentes nuevas: docs/FUENTES_COMIDA.md; Drying): bastidores
	## de palos al aire, sin paredes ni techo (un lugar de trabajo, no una casa). El secador cuelga una tanda de pescado
	## fresco y el tiempo lo seca: sin sal ni leña, pero bloquea el pescado dos días (Drying.DRY_H) y apuesta contra la lluvia y el calor.
	## El modelo y la pila son de muestra (el puesto de pescado y la pila del salado) hasta el lote 12 de Gemini. PROPUESTOS.
	"secadero": {"nombre": "secadero", "fem": false, "pide": {"madera": 4}, "trabajo": 40.0, "radio": 2.4, "constructores": 2,
		"puestos": 1, "oficio": ["secador", "secadora"], "oficios": "secadores", "secadero": true, "mesa": Vector3(0.0, 0.0, 1.4),
		"pilas": [["pescado_seco", Vector3(2.6, 0.0, -0.3)]], "solido": [3.4, 2.4], "modelo": "puesto_pescado", "armazon": "armazon_puesto"},
	## La nasa de anguilas (10-dic, la tercera de las fuentes nuevas: docs/FUENTES_COMIDA.md; Traps): una obra menor en la
	## orilla de un lago, sin puesto: la revisa el pescador cuya zona la cubre. Lo que saca va a su pila. El modelo es de
	## muestra (la estaca del cementerio) hasta el lote 12 de Gemini (nasa.glb: Sumergida, Levantada, Rota). PROPUESTOS.
	"nasa": {"nombre": "nasa", "fem": true, "pide": {"madera": 2, "lino": 1}, "trabajo": 15.0, "radio": 1.0, "constructores": 1,
		"nasa": true, "pilas": [["anguila", Vector3(0.0, 0.0, -1.6)]], "modelo": "estaca_cementerio"},
	## El ahumadero (7-dic; docs/ALDEANOS.md 5.45; referencia docs/referencias/ahumadero/ahumadero_1.jpg; el modelo,
	## tools/blender/salmar_ahumadero.py): un cobertizo abierto, no una casa (decisión del usuario). Como el de Farthest
	## Frontier, ahuma carne y pescado fresco con leña (dos recetas: `recetas`, Crafts.recipes); lo ahumado dura como el
	## queso y va al granero. El ahumador hace lo que más se pudre primero (Decider: Stocks.rot_rate). De a 4 por viaje: con 2, la
	## emulación de 84 días mostró que caminaba el doble de lo que ahumaba (el pescador a 61 m). Números PROPUESTOS.
	"ahumadero": {"nombre": "ahumadero", "fem": false, "pide": {"madera": 6, "piedra": 2}, "trabajo": 60.0, "radio": 3.0, "constructores": 2,
		"puestos": 1, "oficio": ["ahumador", "ahumadora"], "oficios": "ahumadores", "mesa": Vector3(0.0, 0.0, 1.51),
		"taller": {"de": "carne", "n_de": 4, "a": "carne_ahumada", "n_a": 4, "s": 50.0, "que": "cuelga la carne y la ahuma", "va": "va a buscar carne para ahumar", "con": "leña", "n_con": 2, "fuego": "el fogón"},
		"recetas": [{"de": "carne", "n_de": 4, "a": "carne_ahumada", "n_a": 4, "s": 50.0, "que": "cuelga la carne y la ahuma", "va": "va a buscar carne para ahumar", "con": "leña", "n_con": 2, "fuego": "el fogón"},
			{"de": "pescado_fresco", "n_de": 4, "a": "pescado_ahumado", "n_a": 4, "s": 50.0, "que": "cuelga el pescado y lo ahuma", "va": "va a buscar pescado fresco para ahumar", "con": "leña", "n_con": 2, "fuego": "el fogón"}],
		"pilas": [["carne_ahumada", Vector3(-3.35, 0.0, 0.05)], ["pescado_ahumado", Vector3(3.45, 0.0, 0.05)]], "solido": [3.87, 2.77], "armazon": "armazon_ahumadero",
		"humo": Vector3(0.0, 4.52, -0.42)},   # la boca de la chimenea (el vacío "Humo" del modelo): humea con fuego en el fogón
	## El gallinero (7-dic, pedido del usuario; referencia docs/referencias/animales/gallinero_1.jpg; el modelo,
	## tools/blender/salmar_gallinero.py; las gallinas, salmar_gallina.py): el gallinerito en patas en su patio cercado,
	## no una casa. Las gallinas vienen con el edificio (Livestock.initial_flock; después se comprarán) y ponen de la
	## primavera al otoño; el gallinero junta los huevos (`Mesa`, los nidales) y en invierno les lleva grano al comedero.
	"gallinero": {"nombre": "gallinero", "fem": false, "pide": {"madera": 4}, "trabajo": 40.0, "radio": 2.6, "constructores": 2,
		"puestos": 1, "oficio": ["gallinero", "gallinera"], "oficios": "gallineros", "mesa": Vector3(-1.14, 0.0, 0.17),
		"animales": {"especie": "gallina", "inicial": 6, "da": "huevos", "por_dia": 0.5, "lote": 4, "come": "grano", "come_por_dia": 0.25,
			"patio": [-2.0, -1.5, 2.0, 1.5], "comedero": Vector3(1.3, 0.0, -0.95), "puerta": Vector3(1.25, 0.0, 1.75), "que": "junta los huevos de los nidales"},
		"pilas": [["huevos", Vector3(2.62, 0.0, 2.38)]], "solido": [1.72, 1.26], "solido_c": [-0.9, -0.61], "armazon": "armazon_gallinero"},   # salmar_gallinero.py (medidas.json): el gallinerito atrás a la izquierda; la portera adelante a la derecha
	## El corral de cabras con su quesería (7-dic, pedido del usuario; referencia docs/referencias/animales/cabras_1.jpg;
	## el modelo, tools/blender/salmar_cabras.py; las cabras, salmar_cabra.py): la cerca de travesaños con el alero de
	## atrás y la mesa del queso en una esquina. Las cabras vienen con el edificio (Livestock) y dan leche de la
	## primavera al otoño; la cabrera las ordeña (`ordene`) y hace queso con sal en la mesa (`taller`: la sal se guarda
	## adentro como la leña del horno). En invierno comen grano del comedero (10-dic, decisión del usuario: antes gavillas,
	## que se pudrían en la reserva antes del invierno; 1 grano = media gavilla). Números PROPUESTOS.
	"corral_cabras": {"nombre": "corral de cabras", "fem": false, "pide": {"madera": 6}, "trabajo": 50.0, "radio": 3.2, "constructores": 2,
		"puestos": 1, "oficio": ["cabrero", "cabrera"], "oficios": "cabreros", "mesa": Vector3(2.03, 0.0, 1.71),
		"animales": {"especie": "cabra", "inicial": 4, "da": "leche", "por_dia": 0.75, "lote": 3, "come": "grano", "come_por_dia": 1.0,
			"patio": [-2.7, -1.47, 1.14, 2.2], "comedero": Vector3(-2.0, 0.0, -1.52), "ordene": Vector3(-0.15, 0.0, 0.55), "puerta": Vector3(-0.95, 0.0, 2.5), "que": "ordeña las cabras"},
		"taller": {"de": "leche", "n_de": 4, "a": "queso", "n_a": 2, "s": 45.0, "que": "cuaja la leche y prensa el queso", "va": "va a buscar la leche", "con": "sal", "n_con": 1, "fuego": "la quesería"},
		"pilas": [["leche", Vector3(3.85, 0.0, 1.95), Vector3(1.0, 0.0, 0.0)], ["queso", Vector3(3.85, 0.0, 0.95), Vector3(1.0, 0.0, 0.0)]],   # afuera de la cerca de la derecha, junto a la quesería
		"solido": [4.06, 0.72], "solido_c": [-1.02, -2.13], "armazon": "armazon_corral_cabras"},   # salmar_cabras.py (medidas.json): el alero de atrás a la izquierda; la mesa del queso adelante a la derecha
	## La arquería (7-dic, pedido del usuario; referencia docs/referencias/defensa/arqueria_1.jpg; el modelo,
	## tools/blender/salmar_arqueria.py; investigación en docs/investigacion/defensa_ff.md): el flechero de Farthest
	## Frontier. Un alero abierto con el banco y la prensa, el estante de duelas y la mesa de las plumas. Dos recetas
	## (Archery): de un tronco, 18 flechas; de un tablón y un atado de lino (la cuerda, guardado adentro), un arco. Hace
	## lo que más falta contra su `meta` (en Farthest Frontier el jugador elige la proporción). Números PROPUESTOS.
	"arqueria": {"nombre": "arquería", "fem": true, "pide": {"madera": 4, "tablones": 2}, "trabajo": 50.0, "radio": 3.0, "constructores": 2,
		"puestos": 1, "oficio": ["flechero", "flechera"], "oficios": "flecheros", "mesa": Vector3(-1.25, 0.0, 1.6),
		"taller": {"de": "madera", "n_de": 1, "a": "flechas", "n_a": 18, "s": 40.0, "que": "talla las flechas y les ata las plumas", "va": "va a buscar un tronco para las flechas", "meta": 36},
		"recetas": [{"de": "madera", "n_de": 1, "a": "flechas", "n_a": 18, "s": 40.0, "que": "talla las flechas y les ata las plumas", "va": "va a buscar un tronco para las flechas", "meta": 36},
			{"de": "tablones", "n_de": 1, "a": "arco", "n_a": 1, "s": 60.0, "que": "curva la duela y le pone la cuerda", "va": "va a buscar un tablón para el arco", "con": "lino", "n_con": 1, "fuego": "la arquería", "meta": 4}],
		"pilas": [["arco", Vector3(0.35, 0.0, 2.2)], ["flechas", Vector3(2.3, 0.0, 1.25)]], "solido": [4.06, 2.85], "solido_c": [-0.31, 0.05], "armazon": "armazon_arqueria"},   # salmar_arqueria.py (medidas.json): el banco adelante a la izquierda; las pilas afuera del alero, adelante
	## La mina de hierro (7-dic, pedido del usuario; referencia docs/referencias/hierro/mina_1.jpg; el modelo,
	## tools/blender/salmar_mina_hierro.py): la cara de roca con herrumbre, el socavón, el pozo con el torno y el alero de
	## las herramientas. Va junto a una veta de hierro (`veta`, Deposits: las de la semilla) y saca de a un trozo de
	## mineral hasta que la veta se agota (poquito: 40 a 60); agotada se ve sin herrumbre ni soga, con yuyos
	## (SitesView._show_mine). Como las de Manor Lords y Farthest Frontier; la mina profunda, después.
	"mina_hierro": {"nombre": "mina de hierro", "fem": true, "pide": {"madera": 6}, "trabajo": 60.0, "radio": 4.0, "constructores": 2,
		"puestos": 2, "oficio": ["minero", "minera"], "oficios": "mineros", "veta": true, "yacimiento": "hierro", "mesa": Vector3(0.75, 0.0, -0.77),
		"taller": {"de": "", "a": "mineral", "n_a": 1, "s": 40.0, "que": "pica la veta de hierro", "herramienta": "pico"},
		"pilas": [["mineral", Vector3(2.3, 0.0, 1.35)]], "solido": [6.29, 2.06], "solido_c": [0.02, -1.93], "armazon": "armazon_mina_hierro"},   # salmar_mina_hierro.py (medidas.json): la roca, el socavón y el alero atrás; el pozo adelante se camina
	## El horno de metales (7-dic, pedido del usuario; referencia docs/referencias/hierro/horno_1.jpg; el modelo,
	## tools/blender/salmar_horno_metales.py): el horno de reducción de Manor Lords (la fundición de Farthest Frontier),
	## de barro y piedra bajo un techo abierto, con los fuelles y el yunque. 2 de mineral y 1 bolsa de carbón (guardada
	## adentro, como la leña de los hornos) dan 1 lingote. Números PROPUESTOS.
	"horno_metales": {"nombre": "horno de metales", "fem": false, "pide": {"piedra": 6, "madera": 3, "arcilla": 4}, "trabajo": 70.0, "radio": 2.8, "constructores": 2,
		"puestos": 1, "oficio": ["fundidor", "fundidora"], "oficios": "fundidores", "mesa": Vector3(0.0, 0.0, 1.0),
		"taller": {"de": "mineral", "n_de": 2, "a": "lingote", "n_a": 1, "s": 60.0, "que": "funde el mineral y martilla el lingote", "va": "va a buscar mineral de hierro", "con": "carbon", "n_con": 1, "fuego": "el horno de metales"},
		"pilas": [["lingote", Vector3(2.75, 0.0, 1.3)]], "solido": [3.76, 2.76], "solido_c": [-0.35, -0.51], "armazon": "armazon_horno_metales",
		"humo": Vector3(0.0, 2.02, -0.25)},   # salmar_horno_metales.py (medidas.json): la boca de arriba del horno humea con carbón adentro y su fundidor
	## La carbonera (7-dic, pedido del usuario; referencia docs/referencias/carbonera/carbonera_1.jpg; el modelo,
	## tools/blender/salmar_carbonera.py): el montículo de leña tapado con tierra que arde solo (Charcoal), en el
	## suelo tiznado, con un alero de ramas abierto para las herramientas; no es una casa. Va junto a la leñera:
	## apila 12 atados, la tapa, arde 12 horas y da 6 bolsas de carbón, que calientan las casas el doble por bulto
	## (PeopleBalance.CHARCOAL_HEAT). Etapas en el modelo (Etapa_vacia, _cono, _tapada, _abierta). Números PROPUESTOS.
	"carbonera": {"nombre": "carbonera", "fem": true, "pide": {"madera": 3}, "trabajo": 40.0, "radio": 3.2, "constructores": 2,
		"puestos": 1, "oficio": ["carbonero", "carbonera"], "oficios": "carboneros", "carbonera": true, "mesa": Vector3(0.0, 0.0, 1.76),
		"pilas": [["carbon", Vector3(-2.3, 0.0, 1.55)]], "solido": [3.93, 5.09], "solido_c": [0.39, -0.92], "armazon": "armazon_carbonera",
		"humo": Vector3(0.0, 1.3, 0.0)},   # salmar_carbonera.py (medidas.json): el montículo y el alero atrás a la derecha; la boca de arriba (el vacío "Humo") humea mientras está tapada
	## El pozo (10c, como el de Manor Lords): donde hay agua dulce debajo (`well_why_not`); terminado,
	## toman y llenan el balde ahí como en el pozo viejo del campamento (`water_points`).
	"pozo": {"nombre": "pozo", "fem": false, "pide": {"piedra": 4, "madera": 1}, "trabajo": 50.0, "radio": 1.3, "constructores": 2,
		"pozo": true, "modelo": "pozo_aldea", "armazon": "armazon_pozo"},   # el del barrio, no el viejo del campamento (docs/referencias/fase10)
	## El granero (10c; con su gente desde 5.35, como Manor Lords): guarda toda la comida de despensa (`almacena`)
	## hasta `tope`, una pila por comida: adelante las cuatro de siempre, al costado izquierdo y atrás las otras
	## seis (el tercer dato de una pila: hacia dónde se para el que saca o deja). Sus despenseros la van a buscar
	## a las pilas de la granja, el cazador, el pescador… (Storage) y los vecinos llenan ahí su despensa. Bajo
	## techo (`techo` en sus pilas): lo fresco se pudre más despacio.
	## El ayuntamiento (8-dic, TownHall; docs/AYUNTAMIENTO.md): uno por aldea, cinco niveles por mejora (como la casa);
	## desbloquea edificios, deja crecer las casas y da torres de arquero. El modelo, el de su nivel (TownHall.model).
	"ayuntamiento": {"nombre": "casa comunal", "fem": true, "pide": {"madera": 10, "piedra": 4}, "trabajo": 90.0, "radio": 3.6, "constructores": 3,
		"solido": [6.4, 4.2], "armazon": "armazon_ayuntamiento"},
	"granero": {"nombre": "granero", "fem": false, "pide": {"madera": 6, "piedra": 2}, "trabajo": 80.0, "radio": 2.3, "constructores": 3,
		"granero": true, "techo": true, "armazon": "armazon_granero",
		"puestos": 2, "oficio": ["despensero", "despensera"], "oficios": "despenseros", "tope": 200,
		"almacena": ["galleta", "pescado", "queso", "manzanas", "nabo", "habas", "bayas", "carne", "pan", "pescado_fresco", "carne_ahumada", "pescado_ahumado",
			"huevos", "leche", "grano", "harina", "hierbas", "gavilla"],   # lo que no tenía dónde guardarse (la tanda de almacenes, 10-dic)
		"pilas": [["galleta", Vector3(-2.7, 0.0, 2.7)], ["pescado", Vector3(-1.35, 0.0, 2.7)], ["queso", Vector3(1.35, 0.0, 2.7)], ["manzanas", Vector3(2.7, 0.0, 2.7)],
			["nabo", Vector3(-3.25, 0.0, 0.9), Vector3(-1.0, 0.0, 0.0)], ["habas", Vector3(-3.25, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)], ["bayas", Vector3(-3.25, 0.0, -0.9), Vector3(-1.0, 0.0, 0.0)],
			["carne", Vector3(-1.35, 0.0, -2.7), Vector3(0.0, 0.0, -1.0)], ["pan", Vector3(0.0, 0.0, -2.7), Vector3(0.0, 0.0, -1.0)], ["pescado_fresco", Vector3(1.35, 0.0, -2.7), Vector3(0.0, 0.0, -1.0)],
			["carne_ahumada", Vector3(-2.7, 0.0, -2.7), Vector3(0.0, 0.0, -1.0)], ["pescado_ahumado", Vector3(2.7, 0.0, -2.7), Vector3(0.0, 0.0, -1.0)],   # adelante de a dos, con la escalerita en el medio; lo ahumado (7-dic), en las esquinas de atrás (al costado derecho tapaba las carretillas: el revisor)
			# Las seis nuevas (la tanda de almacenes, 10-dic), dentro del círculo de las de antes (3,8 m): dos más al costado
			# izquierdo (la columna, de a 0,9 m como en el almacén) y cuatro al derecho, por fuera de las carretillas y lejos
			# de donde se para el que las busca (Barrows.stand_point, a 3,45 m en el medio)
			["huevos", Vector3(-3.25, 0.0, 1.8), Vector3(-1.0, 0.0, 0.0)], ["leche", Vector3(-3.25, 0.0, -1.8), Vector3(-1.0, 0.0, 0.0)],
			["grano", Vector3(3.25, 0.0, 1.95), Vector3(1.0, 0.0, 0.0)], ["harina", Vector3(3.25, 0.0, 1.0), Vector3(1.0, 0.0, 0.0)],
			["hierbas", Vector3(3.25, 0.0, -1.1), Vector3(1.0, 0.0, 0.0)], ["gavilla", Vector3(3.25, 0.0, -1.95), Vector3(1.0, 0.0, 0.0)]],
		"solido": [3.6, 3.0]},
	## El almacén (5.35, pedido del usuario; como el Storehouse de Manor Lords): guarda lo que no es comida y
	## usan las casas, las obras y los talleres (`almacena`), hasta `tope`, una pila por cosa bajo el alero del
	## frente. Sus almaceneros la van a buscar a las pilas de los talleres, con las dos carretillas (Storage).
	## El modelo, de la referencia del usuario (docs/referencias/almacen/almacen_1_edificio.jpg; salmar_talleres_b.py).
	"almacen": {"nombre": "almacén", "fem": false, "pide": {"madera": 8, "piedra": 2}, "trabajo": 90.0, "radio": 3.4, "constructores": 3,
		"techo": true, "modelo": "almacen", "puestos": 2, "oficio": ["almacenero", "almacenera"], "oficios": "almaceneros", "tope": 200,
		"almacena": ["leña", "tablones", "tejas", "piel", "abrigo", "tela", "ropa", "zapatos", "carbon", "lingote",
			"sal", "lino", "arcilla", "mineral", "arco", "flechas"],   # lo que no tenía dónde guardarse (la tanda de almacenes, 10-dic)
		"pilas": [["leña", Vector3(-2.8, 0.0, 0.05)], ["tablones", Vector3(-2.0, 0.0, 0.05)], ["tejas", Vector3(-1.2, 0.0, 0.05)], ["piel", Vector3(-0.4, 0.0, 0.05)],
			["abrigo", Vector3(0.4, 0.0, 0.05)], ["tela", Vector3(1.2, 0.0, 0.05)], ["ropa", Vector3(2.0, 0.0, 0.05)], ["zapatos", Vector3(2.8, 0.0, 0.05)],   # en el piso del galpón, adelante de los estantes: el que saca o deja se para afuera
			["carbon", Vector3(-2.8, 0.0, -2.95), Vector3(0.0, 0.0, -1.0)], ["lingote", Vector3(2.8, 0.0, -2.95), Vector3(0.0, 0.0, -1.0)],   # el carbón y los lingotes (7-dic), atrás en las esquinas, como lo ahumado en el granero
			# Las seis nuevas (la tanda de almacenes, 10-dic): atrás, entre el carbón y los lingotes, de a 0,8 m como las de adelante
			["sal", Vector3(-2.0, 0.0, -2.95), Vector3(0.0, 0.0, -1.0)], ["lino", Vector3(-1.2, 0.0, -2.95), Vector3(0.0, 0.0, -1.0)],
			["arcilla", Vector3(-0.4, 0.0, -2.95), Vector3(0.0, 0.0, -1.0)], ["mineral", Vector3(0.4, 0.0, -2.95), Vector3(0.0, 0.0, -1.0)],
			["arco", Vector3(1.2, 0.0, -2.95), Vector3(0.0, 0.0, -1.0)], ["flechas", Vector3(2.0, 0.0, -2.95), Vector3(0.0, 0.0, -1.0)]],
		"solido": [6.8, 3.0], "solido_c": [0.0, -0.9], "armazon": "armazon_almacen"},   # el galpón (tools/blender/salmar_talleres_b.py, storehouse): 6,8 × 3,0, el medio 0,9 m atrás
	## El corral de los bueyes (10·3, panel 2 de docs/referencias/fase10/logistica_1_bueyes.jpg): una
	## cerca de travesaños con la tranquera al frente, el cobertizo de paja atrás, el pasto y el
	## bebedero (tools/blender/salmar_obras.py). Dos lugares (Oxen): al terminarlo, los bueyes de la
	## estaca del campamento se mudan. La cerca se recorta de la malla como la del depósito.
	"corral": {"nombre": "corral", "fem": false, "pide": {"madera": 8}, "trabajo": 70.0, "radio": 3.0, "constructores": 3,
		"corral": true, "armazon": "armazon_corral", "ancho": 6.4, "fondo": 5.2, "abierto": 1.8,
		"puestos": 2, "oficio": ["boyero", "boyera"], "oficios": "boyeros"},   # un boyero por buey (10·3b): sin nada que arrastrar, ayuda como peón
	# El puesto de mercado (10·4a; docs/ALDEANOS.md 5.18, referencia logistica_3_mercado.jpg): guarda
	# comida, leña y agua como una despensa grande (Market) y su mercader lo llena desde las pilas. El
	# mostrador, adelante como en la referencia (el pulido del mercado: en el medio lo tapaba el toldo
	# desde la cámara), se recorta de la malla ("solido", corrido "solido_c" hacia el frente); el
	# mercader atiende atrás, bajo el toldo.
	"puesto": {"nombre": "puesto de mercado", "fem": false, "pide": {"madera": 5}, "trabajo": 45.0, "radio": 1.8, "constructores": 2,
		"mercado": true, "armazon": "armazon_puesto", "solido": [2.3, 0.6], "solido_c": [0.0, 0.55],
		"puestos": 1, "oficio": ["mercader", "mercadera"], "oficios": "mercaderes"},
	## La campana (12c-3; docs/ALDEANOS.md 5.21, panel ALARM de la referencia 3): un poste con la campana.
	## Tocarla (el botón de su ficha) manda a todos adentro; el más cerca la toca desde la soga (`toca`).
	"campana": {"nombre": "campana", "fem": true, "pide": {"madera": 4}, "trabajo": 30.0, "radio": 0.9, "constructores": 2,
		"campana": true, "toca": Vector3(0.55, 0.0, 1.25), "armazon": "armazon_campana", "solido": [0.9, 0.9]},   # salmar_campana.py: la soga adelante a la derecha
	# El cementerio (11.5·4b; docs/ALDEANOS.md 5.19): se traza del tamaño que quiera el jugador
	# (CemeteryTool, Cemetery.spec): lo que pide, el trabajo, el radio, el ancho y el fondo van en la obra.
	# Lo de acá es lo de uno de 6 × 2 tumbas, para el menú. Lo arma CemeteryView (el muro por tramos).
	"cementerio": {"nombre": "cementerio", "fem": false, "pide": {"piedra": 17, "madera": 2}, "trabajo": 113.0, "radio": 5.995, "constructores": 4,
		"cementerio": true, "modelo": "", "ancho": 9.24, "fondo": 7.64, "abierto": 1.6},
	# La fosa común (11.5·4b', pedido del usuario el 4-dic): el pozo cercado por tres lados donde van los
	# cuerpos que no son de la aldea, sin nombre ni luto. Se llena a la vista y lleno se tapa.
	"fosa": {"nombre": "fosa común", "fem": true, "pide": {"madera": 3}, "trabajo": 40.0, "radio": 2.6, "constructores": 2,
		"fosa": true, "modelo": "fosa_comun", "ancho": 4.0, "fondo": 3.0, "abierto": 4.0},
	# La empalizada y el portón (7-dic, Walls; WallTool los traza, WallsView los dibuja): lo que pide, el trabajo y el
	# radio de cada tramo salen de su largo (Walls.spec, en la obra, como el cementerio); acá, lo de un módulo de 2 m.
	"empalizada": {"nombre": "empalizada", "fem": true, "pide": {"madera": 3}, "trabajo": 12.0, "radio": 1.4,
		"constructores": 3, "muro": true, "modelo": ""},
	"porton": {"nombre": "portón", "pide": {"madera": 12}, "trabajo": 40.0, "radio": 1.9, "constructores": 2,
		"muro": true, "modelo": ""},
	# El mercado por área (7-dic, Marketplace; MarketTool lo traza, MarketsView lo dibuja): su forma, lo que pide y el
	# trabajo salen de los puestos que entran (market_spec, en la obra); acá, lo de uno chico.
	"mercado": {"nombre": "mercado", "pide": {"madera": 12}, "trabajo": 60.0, "radio": 6.0, "constructores": 4,
		"mercado_area": true, "modelo": ""},
}
const UNREACHABLE_HOURS: float = 6.0   ## una obra a la que no se llega se deja de lado este rato
const BUILD_CHUNK: float = 10.0    ## cada cuánto el constructor vuelve a decidir (s de juego)
const REACH: float = 0.7
## Lo que se agranda la planta de una casa al recortarla: la malla redondea el contorno a celdas
## de 0,5 m y simplifica las esquinas (medido: hasta 0,5 m para adentro en la choza). Con esto
## el camino no roza la pared.
const FOSA_CAP: int = 24          ## los cuerpos que entran en una fosa común (11.5·4b'); llena, se tapa
const FENCE_T: float = 1.0   ## el ancho de un tramo de cerca para la malla (dos celdas: con una sola, el contorno simplificado la dejaba casi pasar)
const SOLID_PAD: float = 0.5

## [{id, tipo, pos: Vector3, yaw: float, llego: {kind: n}, trabajo: float, estado: "obra"|"lista"}]
var sites: Array = []
var _by_id := {}                   ## id → Dictionary: búsqueda en O(1) para get_site (fase 10 de Gemini)
var next_id: int = 1
## El día de juego con su hora (lo pone Main): cuándo se terminó cada obra (`lista_dia`, 12-dic), para que se vea más
## vieja con los años (BuildingAge, solo se ve). Sin él (las pruebas), no se anota y la obra se ve siempre nueva.
var now_days: Callable = Callable()
var _incoming := {}                ## id → {kind: n} reservado en camino
var _haulers := {}                 ## persona → [id, kind, n]
var barrows := Barrows.new()       ## las carretillas del depósito y el granero (10·2): quién tiene cada una
var _builders := {}                ## id → {persona: true}
var _building := {}                ## persona → id
var _blocked := {}                 ## id → hora de juego (día × 24 + hora) hasta la que no se llega
var burned: float = 0.0            ## la leña quemada en las casas desde el arranque (la conservación)
var burned_charcoal: float = 0.0   ## y el carbón (7-dic), en bolsas
var deposits := Deposits.new()     ## los yacimientos de piedra, arcilla y hierro (7-dic): lo que queda vive en el suelo
var _firewood_coming := {}         ## casa → bultos (atados o bolsas) que vienen en camino (11a: que no salgan todos los vecinos a la vez)
var _heat_coming := {}             ## casa → el calor de esos bultos, en atados de leña (7-dic: una bolsa de carbón vale CHARCOAL_HEAT)
var _firewood_carriers := {}       ## persona → [casa, bultos, calor]
var _rakers := {}                  ## persona → salina adonde va a rastrillar un saco (11d)
var _food_coming := {}             ## casa → raciones que vienen en camino a su despensa (10a)
var _food_carriers := {}           ## persona → [casa, raciones]
var _pantry_held := {}             ## persona → [casa, tipo]: la ración de la despensa que va a comer
var _pantry_rot_h := 0.0           ## horas juntadas para lo que se pudre en las despensas
var _water_held := {}              ## persona → casa donde va a tomar un trago (10b)
var _water_coming := {}            ## casa → tragos que vienen en camino
var _water_carriers := {}          ## persona → [casa, tragos]
var _granary_carriers := {}        ## persona → [granero, tipo, raciones] que trae del campamento (10c)
const PANTRY_ROT_EVERY: float = 0.25
## Cambió la despensa de una casa (10a). Aparte de `changed`, que rehace los puestos y el dibujo:
## comer en casa pasa a cada rato.
signal pantry_changed(id: int)
## Los puestos con quien pueda trabajarlos ahora: obra → cuántos (lo pone PeopleSim cada cuadro, como
## `occupied`; null: no se sabe, y se toma como que sí). El reparto del mercado mira esto (10·4b).
var staffed = null
## Las casas donde vive alguien (casa → true), lo pone PeopleSim cada paso: una casa vacía no
## quema leña ni avisa. null: no se sabe (las pruebas sueltas), queman todas.
var occupied = null
var season: int = 0                 ## la estación de hoy (la pone PeopleSim): desde el otoño las casas guardan para el invierno (5.30)
## Cuántos duermen sin casa (lo pone PeopleSim): las casas que se levantan para ellos cuentan para la
## leña del invierno (paso 11).
var homeless := 0

signal out_of_firewood(id: int)    ## una casa se quedó sin leña (para avisar)
signal limit_changed(id: int, stopped: bool, have: float)   ## un edificio paró o volvió por su meta (10·1, para avisar)

func _rebuild_index() -> void:
	_by_id.clear()
	for s in sites: _by_id[int(s.id)] = s

func get_site(id: int) -> Dictionary:
	if _by_id.size() != sites.size(): _rebuild_index()
	if _by_id.has(id):
		var hit: Dictionary = _by_id[id]
		if int(hit.get("id", -1)) == id: return hit
	for s in sites:
		_by_id[int(s.id)] = s
		if int(s.id) == id: return s
	return {}

## El jugador pone una obra. Devuelve su id.
func place(tipo: String, pos: Vector3, yaw: float = 0.0) -> int:
	if not BUILDINGS.has(tipo): return -1
	var id := next_id
	next_id += 1
	var s := {"id": id, "tipo": tipo, "pos": pos, "yaw": yaw, "llego": {}, "trabajo": 0.0, "estado": "obra", "prioridad": 0,
		"cupo": 0, "auto": true}
	sites.append(s)
	_by_id[id] = s
	changed.emit(id)
	return id

## El jugador fija cuántos trabajan (los "+" y "−" del panel): deja de ser automático.
func set_cupo(id: int, n: int) -> void:
	var s := get_site(id)
	if s.is_empty() or int(BUILDINGS[s.tipo].get("puestos", 0)) <= 0: return
	s.cupo = clampi(n, 0, int(BUILDINGS[s.tipo].puestos))
	s.auto = false
	changed.emit(id)

## Hasta dónde se puede llevar la zona de trabajo de un edificio (paso 9.3, el "retarget" de
## Farthest Frontier: cuando se agota lo de alrededor, se lleva la zona sin mover el edificio).
const ZONE_MOVE_MAX: float = 60.0

## El centro de la zona de trabajo: donde la puso el jugador, o el edificio.
static func zone_center(s: Dictionary) -> Vector3:
	return s.get("zona_c", s.pos)

## El jugador lleva la zona de trabajo a `pos` (hasta ZONE_MOVE_MAX del edificio). Devuelve
## dónde quedó.
func set_zone(id: int, pos: Vector3) -> Vector3:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].has("zona"): return Vector3.INF
	var d := Vector3(pos.x - s.pos.x, 0.0, pos.z - s.pos.z)
	if d.length() > ZONE_MOVE_MAX: d = d.normalized() * ZONE_MOVE_MAX
	var c: Vector3 = s.pos + d
	c.y = pos.y
	if d.length() < 1.0: s.erase("zona_c")   # de vuelta al edificio
	else: s["zona_c"] = c
	changed.emit(id)
	return zone_center(s)

## Vuelve a automático (el juego lo llena solo: Jobs).
func set_auto(id: int, on: bool) -> void:
	var s := get_site(id)
	if s.is_empty(): return
	s.auto = on
	changed.emit(id)

## El nombre con su artículo, para los textos (puro): "el depósito", "la choza"; con `prep` "a"
## o "de", contraído como corresponde ("al depósito", "de la choza").
static func named(tipo: String, prep: String = "") -> String:
	var info: Dictionary = BUILDINGS[tipo]
	var fem: bool = info.get("fem", false)
	var art := "la" if fem else "el"
	if prep == "a": art = "a la" if fem else "al"
	elif prep == "de": art = "de la" if fem else "del"
	return "%s %s" % [art, info.nombre]

## La leña de una casa (paso 11a): cuántos atados tiene (0 si no es casa). Para decidir, el calor (heat_of).
static func firewood_of(s: Dictionary) -> float:
	return float(s.get("lena", 0.0))

## El carbón de una casa o de un puesto (7-dic): cuántas bolsas.
static func charcoal_of(s: Dictionary) -> float:
	return float(s.get("carbon", 0.0))

## El calor que guarda (7-dic): la leña más el carbón, en atados de leña (una bolsa vale CHARCOAL_HEAT). Es lo
## que se mira para todo lo que decide (cuánto le queda, si arde el fuego, cuándo ir a buscar).
static func heat_of(s: Dictionary) -> float:
	return firewood_of(s) + charcoal_of(s) * PeopleBalance.CHARCOAL_HEAT

## Los bultos que ocupa (7-dic): atados más bolsas. El tope de la casa (firewood_cap) es de bultos: con carbón,
## guarda el doble de calor.
static func fuel_bundles(s: Dictionary) -> float:
	return firewood_of(s) + charcoal_of(s)

## Cuánto de `kind` ("leña" o "carbon") guarda (7-dic).
static func fuel_of(s: Dictionary, kind: String) -> float:
	return charcoal_of(s) if kind == "carbon" else firewood_of(s)

## La meta de leña de una leñera (paso 11): la que fijó el jugador (`meta`) o, si no, la sugerida
## por las casas que hay (lo que pide un invierno cada una, más la reserva).
static func firewood_goal(s: Dictionary, homes: int) -> int:
	if int(s.get("meta", -1)) >= 0: return int(s.meta)
	return suggested_firewood(homes)

## La meta sugerida (puro): FIREWOOD_WINTER_PER_HOME por casa, más FIREWOOD_RESERVE.
static func suggested_firewood(homes: int) -> int:
	return maxi(homes, 0) * PeopleBalance.FIREWOOD_WINTER_PER_HOME + PeopleBalance.FIREWOOD_RESERVE

## Para cuántos días de invierno alcanza la leña (puro, paso 11; el barril de Manor Lords): con las
## casas que hay quemando al frío de un invierno (Climate.SEASON_C). INF sin casas.
static func winter_days(have: float, homes: int) -> float:
	if homes <= 0: return INF
	return have / (float(homes) * Climate.burn_rate(float(Climate.SEASON_C[3])) * 24.0)

## El aviso de una zona agotada (puro, paso 11; el "no hay árboles en la zona" de Farthest Frontier):
## "" si el edificio no trabaja en una zona.
static func zone_empty_warning(tipo: String) -> String:
	var info: Dictionary = BUILDINGS.get(tipo, {})
	if not info.has("zona"): return ""
	if info.get("caza", false): return ""   # el cazador (12b): no cosecha nodos (su panel dice las manadas)
	var what: String = {"arbol": "árboles", "bayas": "matas de bayas", "pesca": "peces"}.get(String(info.cosecha), "nada")
	var who := named(tipo)
	return "%s%s no tiene más %s en su zona: llevá la zona a otro lado (Mover zona)." % [who.substr(0, 1).to_upper(), who.substr(1), what]

## El aviso del otoño (puro, paso 11): si lo que hay no alcanza para el invierno, cuántos días alcanza
## y qué hacer (`advice`, de firewood_advice); "" si alcanza, si no es otoño o si no hay casas.
static func winter_firewood_warning(have: float, homes: int, season: int, advice: String = ADVICE_OK) -> String:
	if season != 2 or homes <= 0: return ""
	var days := winter_days(have, homes)
	if days >= float(GameClock.DAYS_PER_SEASON): return ""
	if have < 1.0: return "Se viene el invierno y no hay leña guardada. " + advice
	return "Se viene el invierno: la leña alcanza para %s de los %d de invierno. %s" % [
		"un día" if int(days) <= 1 else "%d días" % int(days), GameClock.DAYS_PER_SEASON, advice]

const ADVICE_OK := "La leñera tala y parte hasta su meta."

## Qué hacer para que haya leña (puro, paso 11; el revisor: el aviso decía "la leñera tala" aunque
## no la hubiera). `lenera` es la mejor leñera de la aldea ({} si no hay), `suggested` la meta que
## pide el invierno y `trees` si le quedan árboles en su zona.
static func firewood_advice(lenera: Dictionary, suggested: int, trees: bool) -> String:
	if lenera.is_empty(): return "Poné una leñera junto al bosque."
	if String(lenera.get("estado", "")) != "lista": return "La leñera todavía no está terminada."
	if int(lenera.get("cupo", 0)) <= 0: return "La leñera no tiene hacheros."
	if not trees: return "A la leñera no le quedan árboles en su zona: llevala más adentro del bosque."
	if int(lenera.get("meta", -1)) >= 0 and int(lenera.meta) < suggested: return "La meta de la leñera (%d) es menos de lo que pide el invierno (%d)." % [int(lenera.meta), suggested]
	return ADVICE_OK

## El consejo para la aldea de hoy: el de la leñera que mejor anda (si una tala hasta su meta, no hay
## nada que decir). `harvest` dice si quedan árboles en la zona de cada una.
func firewood_advice_now(harvest, day: int, now: float) -> String:
	var suggested := suggested_firewood(homes_count())
	var best := ""
	for s in sites:
		if String(s.tipo) != "lenera": continue
		var info: Dictionary = BUILDINGS.lenera
		var trees: bool = harvest == null or harvest.nearest_in(zone_center(s), float(info.zona), String(info.cosecha), s.pos, day, now) >= 0
		var a := firewood_advice(s, suggested, trees)
		if a == ADVICE_OK: return a
		if best == "" or String(s.estado) == "lista": best = a
	return best if best != "" else firewood_advice({}, suggested, false)

## Las casas que van a quemar leña este invierno (la meta de la leñera, los días que alcanza y el
## aviso del otoño; paso 11): las que tienen gente y, mientras haya quien duerma sin casa, las vacías
## y las que se están levantando para ellos (una cada `camas`). Una casa de más no cuenta: vacía no
## quema (el revisor); y la que está en obra sí, o la leñera paraba en la reserva mientras se
## levantaban las chozas (el año emulado del paso 11).
func homes_count() -> int:
	var n := 0
	var beds := homeless
	for s in sites:
		if not BUILDINGS[s.tipo].has("camas"): continue
		if is_home(s) and lived(int(s.id)): n += 1
		elif beds > 0:
			n += 1
			beds -= beds_of(s)
	return n

## Cuánto hay de algo en toda la aldea (las metas por edificio, 10·1): en las pilas, en las despensas
## de las casas con gente (lo de una casa vacía no lo come nadie: el revisor) y, con `hands`
## ({tipo: n}), lo que va en la mano (si no, el que sacaba para su despensa lo hacía arrancar).
func product_total(kind: String, stocks: Stocks, hands: Dictionary = {}) -> float:
	var n := float(stocks.amount(kind)) if stocks else 0.0
	for s in sites:
		if (is_home(s) and lived(int(s.id))) or bool(BUILDINGS[s.tipo].get("mercado", false)): n += float(pantry_of(s).get(kind, 0))   # y la del puesto de mercado (10·4): si no, el que paró por su meta arrancaba de nuevo
	return n + float(hands.get(kind, 0))

## La meta de un edificio (10·1): prenderla o apagarla y fijar "parar en" y "volver bajo".
func set_limit(id: int, on: bool, tope: int, minimo: int) -> void:
	var s := get_site(id)
	if s.is_empty() or not Limits.has_limit(String(s.tipo)): return
	var pair := Limits.clamp_pair(tope, minimo)
	var old_top := int(Limits.of(s).tope)
	s["limite"] = {"on": on, "tope": int(pair[0]), "minimo": int(pair[1])}
	# Apagada, o con el tope más alto, vuelve a trabajar (si ya se pasa del nuevo, check_limits lo
	# para otra vez; el revisor: subir el tope de uno parado lo dejaba esperando hasta el mínimo)
	if not on or int(pair[0]) > old_top: s.erase("parado")
	changed.emit(id)

## ¿Está parado por su meta?
## La campana (12c-3): suena mientras el jugador no diga "Ya pasó". `tocando` (sin guardar) es si alguien
## está tirando de la soga ahora (el dibujo la balancea).
func set_ringing(id: int, on: bool) -> void:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].get("campana", false) or bool(s.get("suena", false)) == on: return
	s["suena"] = on
	s["tocada"] = false   # la próxima vez, alguien corre a tocarla otra vez
	s["tocador"] = -1
	if on: s["suena_desde"] = _now_hours()   # se guarda (fase 4 de Gemini): PeopleSim._bell_since lo lee, así cargar no reinicia BELL_MAX_H
	else: s.erase("suena_desde")
	if not on: s["tocando"] = false
	changed.emit(id)

## La hora de juego de ahora (día × 24 + hora), sin nombrar el autoload `Clock`: el jugador emulado se carga con `-s`
## y compila sites.gd antes de que existan los autoloads; con `Clock.` no compilaba y la corrida de aldeas
## (`aldea.sh`) no arrancaba, desde 212bae8 (el 9-dic). 0 sin reloj (una prueba sin árbol).
static func _now_hours() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var clk = tree.root.get_node_or_null("Clock") if tree else null
	return float(clk.day) * 24.0 + float(clk.hour) if clk else 0.0

func ringing(id: int) -> bool:
	var s := get_site(id)
	return not s.is_empty() and bool(s.get("suena", false)) and String(s.estado) == "lista"

## La campana que está sonando (la primera), o -1.
func ringing_bell() -> int:
	for s in sites:
		if bool(s.get("suena", false)) and String(s.estado) == "lista": return int(s.id)
	return -1

## ¿Hay alguna campana terminada? (para el aviso de los lobos: "tocá la campana")
func has_bell() -> bool:
	return sites.any(func(s): return bool(BUILDINGS[s.tipo].get("campana", false)) and String(s.estado) == "lista")

## Donde se para el que toca la campana, en el mundo.
static func ring_spot(s: Dictionary) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(BUILDINGS[s.tipo].get("toca", Vector3.ZERO))

## La cabaña del cazador caza jabalíes (12c-2; como Farthest Frontier, solo si se lo pide el jugador).
func set_boar_hunt(id: int, on: bool) -> void:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].get("caza", false): return
	s["jabali"] = on
	changed.emit(id)

## Qué hace un taller de dos o más recetas (10-dic, decisión del usuario; Crafts.choices): lo que sale de la elegida
## ("pescado_ahumado", "arco", "leche"…) o "" para automático (la que más se pudre o más falta, como hasta ahora).
func set_recipe(id: int, receta: String) -> void:
	var s := get_site(id)
	if s.is_empty() or (receta != "" and not receta in Crafts.choices(String(s.tipo))): return
	if receta == "": s.erase("receta")
	else: s["receta"] = receta
	changed.emit(id)

## Las obras que talan árboles (la cabaña del leñador y la leñera) replantan lo talado de su zona si
## lo pide el jugador (como el guardabosques de Farthest Frontier): el que no tiene qué talar planta
## un retoño en un lugar talado y a los Harvest.SPROUT_GROW_DAYS días es un árbol otra vez.
static func can_replant(tipo: String) -> bool:
	return String(BUILDINGS.get(tipo, {}).get("cosecha", "")) == "arbol"

func set_replant(id: int, on: bool) -> void:
	var s := get_site(id)
	if s.is_empty() or not can_replant(String(s.tipo)): return
	s["replantar"] = on
	changed.emit(id)

static func stopped(s: Dictionary) -> bool:
	return bool(s.get("parado", false))

## Revisa las metas (PeopleSim, cada LIMIT_EVERY s): para el que llegó al tope y vuelve el que bajó
## del mínimo; avisa con `limit_changed` y devuelve los cambios [[obra, parado], …]. `hands`: lo que
## va en la mano, por tipo. Cada producto se suma una vez.
func check_limits(stocks: Stocks, hands: Dictionary = {}) -> Array:
	var out: Array = []
	var totals := {}
	for s in sites:
		if not s.has("limite") or String(s.estado) != "lista": continue
		var lim := Limits.of(s)
		var was := stopped(s)
		if not bool(lim.on):
			if was: s.erase("parado")
			continue
		var kind := Limits.product_of(String(s.tipo))
		if not totals.has(kind): totals[kind] = product_total(kind, stocks, hands)
		var have: float = totals[kind]
		var now := Limits.stays_stopped(have, int(lim.tope), int(lim.minimo), was)
		if now == was: continue
		if now: s["parado"] = true
		else: s.erase("parado")
		changed.emit(int(s.id))
		limit_changed.emit(int(s.id), now, have)
		out.append([int(s.id), now])
	return out

## La leña que hay: en las pilas y guardada en las casas (lo que cuenta para el invierno).
func firewood_total(stocks: Stocks) -> float:
	var n := float(stocks.amount("leña")) + float(stocks.amount("carbon")) * PeopleBalance.CHARCOAL_HEAT if stocks else 0.0
	for s in sites:
		if is_store(s): n += heat_of(s)   # también la del puesto de mercado (10·4): va para las casas; el carbón, por su calor (7-dic)
		elif bool(BUILDINGS[s.tipo].get("carbonera", false)): n += float(s.get("carga", 0))   # la leña apilada en la carbonera (7-dic, el revisor): sale como carbón con el mismo calor
	return n

## La meta de leña de una leñera, la cambia el jugador (− y + del panel). -1 vuelve a la sugerida.
func set_firewood_goal(id: int, goal: int) -> void:
	var s := get_site(id)
	if s.is_empty(): return
	if goal < 0: s.erase("meta")
	else: s.meta = clampi(goal, 0, PeopleBalance.FIREWOOD_GOAL_MAX)
	changed.emit(id)

## ¿Es una casa terminada (tiene camas)?
static func is_home(s: Dictionary) -> bool:
	return not s.is_empty() and s.estado == "lista" and BUILDINGS[s.tipo].has("camas")

## ¿Guarda comida, leña y agua? Las casas y el puesto de mercado terminados (10·4).
static func is_store(s: Dictionary) -> bool:
	return is_home(s) or (not s.is_empty() and s.estado == "lista" and bool(BUILDINGS[s.tipo].get("mercado", false)))

## Cuánto guarda cada uno (puro): la casa lo de siempre; el puesto de mercado, más (10·4).
static func food_cap(tipo: String) -> int:
	return PeopleBalance.MARKET_FOOD if bool(BUILDINGS.get(tipo, {}).get("mercado", false)) else PeopleBalance.HOME_FOOD
static func firewood_cap(tipo: String) -> float:
	return float(PeopleBalance.MARKET_FIREWOOD) if bool(BUILDINGS.get(tipo, {}).get("mercado", false)) else PeopleBalance.HOME_FIREWOOD
static func water_cap(tipo: String) -> int:
	return PeopleBalance.MARKET_WATER if bool(BUILDINGS.get(tipo, {}).get("mercado", false)) else PeopleBalance.HOME_WATER

## Guarda leña en una casa (o en el puesto de mercado), hasta lo que entra. Devuelve cuánta entró (lo
## que no, vuelve a la pila). La del puesto no se quema: `burn` es solo de las casas.
func store_firewood(id: int, n: int) -> int:
	return store_fuel(id, "leña", n)

## Guarda `n` bultos de `kind` ("leña" o "carbon", 7-dic) en una casa o en el puesto, hasta el tope de bultos.
## Devuelve cuántos entraron.
func store_fuel(id: int, kind: String, n: int) -> int:
	var s := get_site(id)
	if not is_store(s) or n <= 0 or not PeopleBalance.is_fuel(kind): return 0
	var room := int(floor(firewood_cap(String(s.tipo)) - fuel_bundles(s)))
	var put := clampi(n, 0, maxi(room, 0))
	if put <= 0: return 0
	if kind == "carbon": s["carbon"] = charcoal_of(s) + put
	else: s["lena"] = firewood_of(s) + put
	changed.emit(id)
	return put

## Pasan `hours` horas con ese aire: cada casa quema lo suyo (Climate.burn_rate). Avisa cuando una
## se queda sin leña.
func burn(hours: float, air_c: float, day: int = -1) -> void:
	var rate := Climate.burn_rate(air_c) * hours
	if rate <= 0.0: return
	for s in sites:
		if not is_home(s): continue
		if occupied is Dictionary and not (occupied as Dictionary).has(int(s.id)): continue   # vacía: no la prende nadie
		if heat_of(s) <= 0.0:   # hacía falta prender y no había: el día queda anotado (la casa que crece, 5.23)
			# Solo con frío de verdad (bajo HOME_COLD_C, donde una casa sin leña es un problema). Las noches de verano
			# bajan de BURN_FROM y queman un poco, y con eso ninguna casa subía en verano (la auditoría del 7-dic)
			if day >= 0 and air_c < PeopleBalance.HOME_COLD_C: note_cold(s, day)
			continue
		# Primero la leña; lo que falta, del carbón (7-dic: una bolsa da CHARCOAL_HEAT de calor)
		var had := firewood_of(s)
		var used: float = minf(had, rate)
		s["lena"] = had - used
		burned += used
		var left := rate - used
		if left > 0.0 and charcoal_of(s) > 0.0:
			var coal: float = minf(charcoal_of(s), left / PeopleBalance.CHARCOAL_HEAT)
			s["carbon"] = charcoal_of(s) - coal
			burned_charcoal += coal
			if charcoal_of(s) <= 0.0001: s["carbon"] = 0.0
		if firewood_of(s) <= 0.0001: s["lena"] = 0.0
		if heat_of(s) <= 0.0001:
			s["lena"] = 0.0
			s["carbon"] = 0.0
			out_of_firewood.emit(int(s.id))
			changed.emit(int(s.id))

## Un día en que la casa necesitó leña y no tuvo (se guardan los últimos 4: la casa que crece mira 3).
static func note_cold(s: Dictionary, day: int) -> void:
	var days: Array = s.get("sin_lena", [])
	if days.has(day): return
	days.append(day)
	s["sin_lena"] = days.slice(maxi(days.size() - 4, 0))

## Alguien de la casa comió `kind` (la variedad de la casa que crece, 5.23): el día de juego con su hora.
func note_meal(id: int, kind: String, now_days: float) -> void:
	var s := get_site(id)
	if not is_home(s): return
	if not s.has("comidas"): s["comidas"] = {}
	s.comidas[kind] = now_days

## La foto de una casa para HouseLevels.check (puro con lo que se le pasa): `residents` las personas que
## viven ahí; `now_days` el día con su hora.
static func house_snapshot(s: Dictionary, residents: Array, now_days: float) -> Dictionary:
	var meals := {}
	var raw: Dictionary = s.get("comidas", {})
	for k in raw: meals[k] = now_days - float(raw[k])
	var today := int(floor(now_days))
	var cold := 0
	for d in s.get("sin_lena", []): if int(d) > today - 3: cold += 1
	var adults := 0
	var clothed := 0
	var shod := 0
	for p in residents:
		if p.age(now_days) < PeopleBalance.ADULT_AGE: continue
		adults += 1
		if Clothing.wearing(p.tunic_until, now_days) or Clothing.wearing(p.coat_until, now_days): clothed += 1
		if Clothing.wearing(p.shoes_until, now_days): shod += 1
	return {"nivel": level_of(s), "comidas": meals, "dias_sin_lena_3d": cold, "adultos": adults, "con_ropa": clothed, "con_zapatos": shod}

## `who` sale a buscar `n` atados para su casa: los demás vecinos ya los cuentan (se borra al
## guardarlos o si se interrumpe: release).
func expect_firewood(home: int, n: int, who: int, heat: float = -1.0) -> void:
	release(who)
	var h := float(n) if heat < 0.0 else heat   # sin decir, son atados de leña (7-dic: el carbón dice su calor)
	_firewood_coming[home] = int(_firewood_coming.get(home, 0)) + n
	_heat_coming[home] = float(_heat_coming.get(home, 0.0)) + h
	_firewood_carriers[who] = [home, n, h]

## Los atados que vienen en camino a una casa.
func firewood_coming(home: int) -> int:
	return int(_firewood_coming.get(home, 0))

## El calor que viene en camino a una casa (7-dic), en atados de leña: es lo que se suma a heat_of para decidir.
func heat_coming(home: int) -> float:
	return float(_heat_coming.get(home, 0.0))

## ¿Vive alguien en esta casa? (si no se sabe, sí)
func lived(id: int) -> bool:
	return not (occupied is Dictionary) or (occupied as Dictionary).has(id)

## Cuántos días alcanza la leña de una casa con ese aire (INF si no quema).
static func firewood_days(s: Dictionary, air_c: float) -> float:
	var r := Climate.burn_rate(air_c) * 24.0
	return INF if r <= 0.0 else heat_of(s) / r

# ── La despensa de la casa (10a) ──────────────────────────────────────────────

## Lo que hay en la despensa de una casa: tipo → raciones.
static func pantry_of(s: Dictionary) -> Dictionary:
	return s.get("despensa", {})

static func pantry_total(s: Dictionary) -> int:
	var n := 0
	var d := pantry_of(s)
	for k in d: n += int(d[k])
	return n

## Las raciones de `kind` que nadie fue a buscar todavía para comer.
func pantry_free(id: int, kind: String) -> int:
	var s := get_site(id)
	if s.is_empty(): return 0
	var held := 0
	for who in _pantry_held:
		if int(_pantry_held[who][0]) == id and String(_pantry_held[who][1]) == kind: held += 1
	return maxi(int(pantry_of(s).get(kind, 0)) - held, 0)

## Tipo → raciones libres de la despensa (para elegir qué comer).
func pantry_free_all(id: int) -> Dictionary:
	var out := {}
	var s := get_site(id)
	for k in pantry_of(s):
		var n := pantry_free(id, k)
		if n > 0: out[k] = n
	return out

## Guarda comida en la despensa, hasta HOME_FOOD. Devuelve cuánta entró.
func store_food(id: int, kind: String, n: int) -> int:
	var s := get_site(id)
	if not is_store(s) or n <= 0 or not PeopleBalance.FOODS.has(kind): return 0
	var put := clampi(n, 0, maxi(food_room_of(s, season) - pantry_total(s), 0))   # para el invierno, de más (5.30)
	if put <= 0: return 0
	var d: Dictionary = pantry_of(s).duplicate()
	d[kind] = int(d.get(kind, 0)) + put
	s["despensa"] = d
	pantry_changed.emit(id)
	return put

## `who` va a comer una ración de `kind` de la despensa (la suelta `release`).
func reserve_pantry(id: int, kind: String, who: int) -> bool:
	release(who)
	if pantry_free(id, kind) <= 0: return false
	_pantry_held[who] = [id, kind]
	return true

## Saca una ración de la despensa. false si ya no hay.
## Sin reserva ahí (la segunda ración de "hasta llenarse", o el que come adentro), solo de lo que nadie reservó: si no,
## se llevaba la que otro de la casa iba a buscar (fase 5 de Gemini, 8-dic).
func take_food(id: int, kind: String, who: int) -> bool:
	var mine: bool = _pantry_held.has(who) and int(_pantry_held[who][0]) == id and String(_pantry_held[who][1]) == kind
	_pantry_held.erase(who)
	var s := get_site(id)
	var d: Dictionary = pantry_of(s).duplicate()
	if s.is_empty() or int(d.get(kind, 0)) <= 0: return false
	if not mine and pantry_free(id, kind) <= 0: return false
	d[kind] = int(d[kind]) - 1
	if int(d[kind]) <= 0: d.erase(kind)
	s["despensa"] = d
	pantry_changed.emit(id)
	return true

## Saca hasta `n` de `kind` (un tipo de comida, "leña" o "agua") de una despensa: lo que el mercader
## carga para llevar a una casa (10·4b). Devuelve cuánto sacó (la comida que otro reservó para comer no
## se toca).
func withdraw(id: int, kind: String, n: int) -> int:
	var s := get_site(id)
	if s.is_empty() or n <= 0: return 0
	var got := 0
	match kind:
		"leña":
			got = mini(n, int(floor(firewood_of(s))))
			if got > 0: s["lena"] = firewood_of(s) - got
		"carbon":   # 7-dic: el mercader lleva carbón del puesto a una casa
			got = mini(n, int(floor(charcoal_of(s))))
			if got > 0: s["carbon"] = charcoal_of(s) - got
		"agua":
			got = mini(n, water_free(id))
			if got > 0:
				s["agua_lago"] = maxi(lake_water_of(s) - got, 0)   # sale primero la del lago (12f)
				s["agua"] = water_of(s) - got
		_:
			got = mini(n, pantry_free(id, kind))
			if got > 0:
				var d: Dictionary = pantry_of(s).duplicate()
				d[kind] = int(d[kind]) - got
				if int(d[kind]) <= 0: d.erase(kind)
				s["despensa"] = d
	if got > 0: pantry_changed.emit(id)
	return got

## `who` sale a buscar `n` raciones de `kind` para la despensa de su casa: los demás ya las
## cuentan (y lo que trae: así el otro trae otra cosa).
func expect_food(home: int, n: int, who: int, kind: String = "") -> void:
	release(who)
	_food_coming[home] = int(_food_coming.get(home, 0)) + n
	_food_carriers[who] = [home, n, kind]

## La despensa como va a quedar: lo que hay más lo que viene en camino, por tipo.
func pantry_with_coming(home: int) -> Dictionary:
	var out: Dictionary = pantry_of(get_site(home)).duplicate()
	for who in _food_carriers:
		var f: Array = _food_carriers[who]
		if int(f[0]) == home and f.size() > 2 and String(f[2]) != "": out[f[2]] = int(out.get(f[2], 0)) + int(f[1])
	return out

func food_coming(home: int) -> int:
	return int(_food_coming.get(home, 0))

## Toda la comida guardada en las despensas (para la cuenta de la conservación y los días que alcanza).
func stored_food() -> int:
	var n := 0
	for s in sites: n += pantry_total(s) + int(s.get("colgado", 0))   # y el pescado colgado en los secaderos (10-dic, Drying)
	return n

## Lo que se pudre en las despensas: como al aire (PeopleBalance.rot_per_day) por HOME_ROT, de a una
## ración entera; `spoil` (tipo, n) lo cuenta (Stocks.spoil_elsewhere). Lo que alguien fue a buscar no.
## Se junta el tiempo y se cuenta cada PANTRY_ROT_EVERY horas (no en cada cuadro: el revisor).
func rot_pantries(hours: float, air_c: float, spoil: Callable) -> void:
	if hours <= 0.0: return
	_pantry_rot_h += hours
	if _pantry_rot_h < PANTRY_ROT_EVERY: return
	hours = _pantry_rot_h
	_pantry_rot_h = 0.0
	var held := {}   # casa → tipo → raciones que alguien fue a buscar (una vez, no por cada tipo)
	for who in _pantry_held:
		var h: Array = _pantry_held[who]
		if not held.has(h[0]): held[h[0]] = {}
		held[h[0]][h[1]] = int(held[h[0]].get(h[1], 0)) + 1
	for s in sites:
		var d: Dictionary = pantry_of(s)
		if d.is_empty(): continue
		var acc: Dictionary = s.get("podre", {})
		var changed_any := false
		var mine: Dictionary = held.get(int(s.id), {})
		for k in d.keys():
			var free := maxi(int(d[k]) - int(mine.get(k, 0)), 0)
			var a: float = float(acc.get(k, 0.0)) + PeopleBalance.rot_per_day(k, free, air_c) * PeopleBalance.HOME_ROT * hours / 24.0
			var gone := 0
			while a >= 1.0 and gone < free:
				a -= 1.0
				gone += 1
			acc[k] = minf(a, 0.999)
			if gone > 0:
				d[k] = int(d[k]) - gone
				if int(d[k]) <= 0: d.erase(k)
				spoil.call(k, gone)
				changed_any = true
		s["podre"] = acc
		if changed_any:
			s["despensa"] = d
			pantry_changed.emit(int(s.id))

# ── El agua de la casa (10b) ───────────────────────────────────────────────────

static func water_of(s: Dictionary) -> int:
	return int(s.get("agua", 0))

## De esa agua, cuánta se trajo del lago (12f: sin hervir; la disentería). Nunca más que el agua.
static func lake_water_of(s: Dictionary) -> int:
	return clampi(int(s.get("agua_lago", 0)), 0, water_of(s))

## Los tragos que nadie fue a buscar todavía.
func water_free(id: int) -> int:
	var s := get_site(id)
	if s.is_empty(): return 0
	var held := 0
	for who in _water_held:
		if int(_water_held[who]) == id: held += 1
	return maxi(water_of(s) - held, 0)

## Guarda agua en la casa, hasta HOME_WATER. Devuelve cuánta entró (la que no, se tira: es agua).
func store_water(id: int, n: int, lake := false) -> int:
	var s := get_site(id)
	if not is_store(s) or n <= 0: return 0
	var put := clampi(n, 0, maxi(water_room_of(s, season) - water_of(s), 0))   # para el invierno, de más (5.30)
	if put <= 0: return 0
	if lake: s["agua_lago"] = lake_water_of(s) + put   # del lago (12f)
	s["agua"] = water_of(s) + put
	pantry_changed.emit(id)
	return put

## `who` va a tomar un trago en su casa (lo suelta `release`).
func reserve_water(id: int, who: int) -> bool:
	release(who)
	if water_free(id) <= 0: return false
	_water_held[who] = id
	return true

## Saca un trago. false si ya no hay.
func take_water(id: int, who: int) -> bool:
	return take_water_from(id, who) >= 0

## Un trago del agua de la casa: -1 si no quedaba, 1 si era del lago, 0 si del pozo. En el barril se
## mezcla: mientras quede agua del lago, el trago es de esa (12f).
func take_water_from(id: int, who: int) -> int:
	var mine: bool = _water_held.has(who) and int(_water_held[who]) == id
	_water_held.erase(who)
	var s := get_site(id)
	if s.is_empty() or water_of(s) <= 0: return -1
	if not mine and water_free(id) <= 0: return -1   # el trago que reservó otro de la casa, no (fase 5 de Gemini)
	var lake := lake_water_of(s) > 0
	if lake: s["agua_lago"] = lake_water_of(s) - 1
	s["agua"] = water_of(s) - 1
	pantry_changed.emit(id)
	return 1 if lake else 0

## `who` sale a llenar el balde para su casa: los demás de la casa ya lo cuentan.
func expect_water(home: int, n: int, who: int) -> void:
	release(who)
	_water_coming[home] = int(_water_coming.get(home, 0)) + n
	_water_carriers[who] = [home, n]

func water_coming(home: int) -> int:
	return int(_water_coming.get(home, 0))

# ── El saladero (11e) ───────────────────────────────────────────────────────

## Dónde está la era de trillar de la granja, en el mundo.
static func floor_of(s: Dictionary) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(BUILDINGS[s.tipo].get("era", Vector3.ZERO))

## Dónde está la mesa de salar del saladero, en el mundo.
static func table_of(s: Dictionary) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(BUILDINGS[s.tipo].get("mesa", Vector3.ZERO))

## Para cuántos pescados alcanza la sal guardada en el saladero (las bolsas, en "sal").
static func salt_for_fish(s: Dictionary) -> int:
	return floori(salt_in(s) * PeopleBalance.SALT_FISH_PER_SACK + 0.0001)

## El saladero guarda `sacks` bolsas de sal.
func store_salt(id: int, sacks: int) -> void:
	var s := get_site(id)
	if s.is_empty() or sacks <= 0: return
	s["sal"] = salt_in(s) + float(sacks)
	changed.emit(id)

## Gasta la sal de `fish` pescados (o de los que alcance); devuelve cuántos se salan.
func use_salt(id: int, fish: int) -> int:
	var s := get_site(id)
	if s.is_empty() or fish <= 0: return 0
	var n := mini(fish, salt_for_fish(s))
	s["sal"] = maxf(salt_in(s) - float(n) / float(PeopleBalance.SALT_FISH_PER_SACK), 0.0)
	if n > 0: changed.emit(id)
	return n

# ── El pozo y el granero (10c) ──────────────────────────────────────────────

## ¿Se puede cavar un pozo con este suelo? (puro) "" si sí; si no, por qué, dicho para el jugador.
static func well_why_not(soil: Dictionary) -> String:
	if float(soil.get("salt", 0.0)) > SoilPlanner.BRACKISH: return "el agua sale salobre: más lejos del mar"
	if float(soil.get("groundwater", 0.0)) < PeopleBalance.WELL_MIN_WATER: return "no hay agua debajo"
	return ""

## Donde se toma agua además del pozo viejo y los lagos: los pozos terminados, con el mismo
## formato que Main.water_sources ({uso, mira, nombre}).
func water_points() -> Array:
	var out: Array = []
	for s in sites:
		if s.estado != "lista" or not BUILDINGS[s.tipo].get("pozo", false): continue
		var front := Basis(Vector3.UP, float(s.yaw)) * Vector3(0.0, 0.0, radius_of(s) + 0.6)
		out.append({"uso": s.pos + front, "mira": s.pos, "nombre": "del pozo", "obra": int(s.id)})
	return out

## Un peón sale a llevar `n` raciones de `kind` al granero `id`: los demás ya las cuentan.
func expect_granary(id: int, kind: String, n: int, who: int) -> void:
	release(who)
	_granary_carriers[who] = [id, kind, n]

## Lo que viene en camino al almacén o granero `id`, de todas las cosas (Storage.room).
func store_coming(id: int) -> int:
	var n := 0
	for who in _granary_carriers:
		var g: Array = _granary_carriers[who]
		if int(g[0]) == id: n += int(g[2])
	return n

## Lo que viene en camino al granero `id` de `kind`.
func granary_coming(id: int, kind: String) -> int:
	var n := 0
	for who in _granary_carriers:
		var g: Array = _granary_carriers[who]
		if int(g[0]) == id and String(g[1]) == kind: n += int(g[2])
	return n

# ── Las salinas (11d) ────────────────────────────────────────────────────────

## Los sacos de sal sin rastrillar en los estanques de una salina.
static func salt_in(s: Dictionary) -> float:
	return float(s.get("sal", 0.0))

## Pasan `hours` horas: los estanques de cada salina terminada juntan sal (`rate_of`: salina →
## sacos por hora; PeopleBalance.salt_rate) y la lluvia (`wash`, 0 … 1) disuelve lo que había.
## Los animales de corral (7-dic, Livestock): pasan `hours` horas en la estación `season`. Devuelve los que se
## murieron de hambre: [[id del corral, cuántos]].
func tend(hours: float, season: int) -> Array:
	var out: Array = []
	if hours <= 0.0: return out
	for s in sites:
		if String(s.estado) != "lista" or not Livestock.is_pen(String(s.tipo)): continue
		var died := Livestock.tick(s, hours, season)
		if died > 0:
			out.append([int(s.id), died])
			changed.emit(int(s.id))
	return out

## El secadero (10-dic, Drying): pasan `hours` horas con este tiempo sobre lo colgado de cada uno. Devuelve los pescados
## que se perdieron enteros (la tanda arruinada del todo), para contarlos como podridos.
func dry_racks(hours: float, air_c: float, rain: float, gale: float) -> int:
	if hours <= 0.0: return 0
	var lost := 0
	for s in sites:
		if String(s.estado) != "lista" or not bool(BUILDINGS[s.tipo].get("secadero", false)) or int(s.get("colgado", 0)) <= 0: continue
		var before := Drying.stage(s)
		var dmg := floori(float(s.get("dano", 0.0)) * 4.0)
		lost += Drying.tick(s, hours, air_c, rain, gale)
		if Drying.stage(s) != before or floori(float(s.get("dano", 0.0)) * 4.0) != dmg: changed.emit(int(s.id))
	return lost

## Las nasas (10-dic, Traps): pasan `hours` horas en la estación `season` con esta lluvia; `now`, la hora de juego al
## final. Devuelve las anguilas que se pudrieron adentro (nunca fueron comida: no se cuentan como podridas de las pilas).
func tend_traps(hours: float, season: int, rain: float, now: float) -> int:
	if hours <= 0.0: return 0
	var lost := 0
	for s in sites:
		if String(s.estado) != "lista" or not bool(BUILDINGS[s.tipo].get("nasa", false)): continue
		var before := [Traps.inside(s), Traps.broken(s)]
		lost += Traps.tick(s, hours, season, rain, now)
		if [Traps.inside(s), Traps.broken(s)] != before: changed.emit(int(s.id))
	return lost

## Las chozas del pescador terminadas cuya zona cubre la nasa (10-dic, Traps): las que la revisan.
func trap_huts(nasa: Dictionary) -> Array:
	var out: Array = []
	for s in sites:
		var info: Dictionary = BUILDINGS[s.tipo]
		if String(s.estado) != "lista" or String(info.get("cosecha", "")) != "pesca": continue
		var c := zone_center(s)
		if Vector2(c.x - float(nasa.pos.x), c.z - float(nasa.pos.z)).length() <= float(info.zona): out.append(int(s.id))
	return out

## ¿La cubre la zona de alguna choza del pescador terminada? Si no, nadie la revisa.
func trap_tended(nasa: Dictionary) -> bool:
	return not trap_huts(nasa).is_empty()

func evaporate(hours: float, rate_of: Callable, wash: float = 0.0) -> void:
	if hours <= 0.0: return
	for s in sites:
		if s.estado != "lista" or not BUILDINGS[s.tipo].has("salina"): continue
		var before := salt_in(s)
		var now_s := before + float(rate_of.call(s)) * hours
		if wash > 0.0: now_s *= maxf(1.0 - PeopleBalance.SALT_WASH * clampf(wash, 0.0, 1.0) * hours, 0.0)
		s["sal"] = clampf(now_s, 0.0, PeopleBalance.SALT_CAP)
		if floori(before) != floori(float(s.sal)): changed.emit(int(s.id))

## Los sacos que se pueden ir a rastrillar (enteros, sin los que ya va a buscar alguien).
func rake_free(id: int) -> int:
	var s := get_site(id)
	if s.is_empty(): return 0
	var going := 0
	for who in _rakers:
		if int(_rakers[who]) == id: going += 1
	return maxi(floori(salt_in(s)) - going, 0)

## `who` va a rastrillar un saco a esa salina (lo suelta `release`).
func reserve_rake(id: int, who: int) -> bool:
	release(who)
	if rake_free(id) <= 0: return false
	_rakers[who] = id
	return true

## Rastrilla un saco: sale de los estanques. false si no queda (la lluvia lo disolvió).
func rake(id: int, who: int) -> bool:
	_rakers.erase(who)
	var s := get_site(id)
	if s.is_empty() or salt_in(s) < 1.0: return false
	s["sal"] = salt_in(s) - 1.0
	changed.emit(id)
	return true

## Dónde se para el salinero (al borde de los estanques, frente a la columna `k`) y adónde mira.
static func rake_count(s: Dictionary) -> int:
	return maxi((BUILDINGS[s.tipo].get("rastrillos", []) as Array).size(), 1)
static func rake_spot(s: Dictionary, k: int = 0) -> Vector3:
	var spots: Array = BUILDINGS[s.tipo].get("rastrillos", [Vector3.ZERO])
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(spots[clampi(k, 0, spots.size() - 1)])
static func rake_look(s: Dictionary, k: int = 0) -> Vector3:
	var spots: Array = BUILDINGS[s.tipo].get("rastrillos", [Vector3.ZERO])
	var at: Vector3 = spots[clampi(k, 0, spots.size() - 1)]
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(at.x, 0.0, float(BUILDINGS[s.tipo].get("mira_z", 0.0)))

## El modelo que la dibuja (el nombre del .glb).
static func model_of(tipo: String) -> String:
	return BUILDINGS[tipo].get("modelo", tipo)

## Lo de cada obra que puede cambiar de una a otra: el cementerio se traza del tamaño que quiera el
## jugador (11.5·4b), y lo que pide, el trabajo, el radio, el ancho y el fondo van en su obra. Si la obra
## no lo tiene, lo de su tipo.
static func radius_of(s: Dictionary) -> float:
	return float(s.get("radio", BUILDINGS[s.tipo].radio))
static func pide_of(s: Dictionary) -> Dictionary:
	return s.get("pide", BUILDINGS[s.tipo].pide)
static func work_of(s: Dictionary) -> float:
	return float(s.get("obra_trabajo", BUILDINGS[s.tipo].trabajo))

## Pone un cementerio de `cols` × `rows` tumbas (11.5·4b). Devuelve su id.
func place_cemetery(pos: Vector3, yaw: float, cols: int, rows: int) -> int:
	var id := place("cementerio", pos, yaw)
	var s := get_site(id)
	for k in Cemetery.spec(cols, rows): s[k] = Cemetery.spec(cols, rows)[k]
	s["tumbas"] = {}
	changed.emit(id)
	return id

# ── La empalizada y el portón (7-dic, Walls) ───────────────────────────────

signal wall_gone(obstacle: Array)   ## un tramo TERMINADO se reemplazó (un portón lo cortó): su caja sale de la malla
var _wall_trace: int = 0            ## el número del último trazo (los tramos de un mismo trazo se avisan juntos)

## Un trazo nuevo (para `traza`): los tramos que se ponen juntos llevan el mismo número.
func next_trace() -> int:
	for x in sites: _wall_trace = maxi(_wall_trace, int(x.get("traza", 0)))   # una partida de antes del contador
	_wall_trace += 1
	return _wall_trace

## Pone un tramo de empalizada o un portón de `a` a `b` (Walls.spec: lo que pide, el trabajo y el radio, en la obra).
## Con `done`, ya terminado (lo que queda de un tramo terminado que cortó un portón): sin aviso de "se terminó".
## Devuelve su id. Se arma entero antes de avisar (el revisor: place() avisaba sin las puntas todavía).
func place_wall(tipo: String, a: Vector3, b: Vector3, traza: int = 0, done := false, day: float = NAN) -> int:
	if not Walls.is_wall(tipo): return -1
	var id := next_id
	next_id += 1
	var s := {"id": id, "tipo": tipo, "pos": a.lerp(b, 0.5), "yaw": Walls.yaw_of(a, b), "llego": {}, "trabajo": 0.0, "estado": "obra",
		"prioridad": 0, "cupo": 0, "auto": true, "traza": traza}
	var sp := Walls.spec(tipo, a, b)
	for k in sp: s[k] = sp[k]
	if done:
		s.estado = "lista"
		s.llego = (sp.pide as Dictionary).duplicate()
		s.trabajo = float(sp.obra_trabajo)
		s["sin_aviso"] = true
		if not is_nan(day): s["lista_dia"] = day   # el pedazo de una empalizada ya hecha: tan vieja como ella
		else: _stamp(s)
	sites.append(s)
	_by_id[id] = s
	changed.emit(id)
	return id

## Los tramos de muro y portón que hay, como los pide Walls (puro con la lista): [[id, a, b, tipo], …]. Con `done`,
## solo los terminados.
static func wall_list(list: Array, done := false) -> Array:
	var out: Array = []
	for s in list:
		if not Walls.is_wall(String(s.tipo)) or not s.has("a"): continue
		if done and String(s.estado) != "lista": continue
		out.append([int(s.id), s.a, s.b, String(s.tipo)])
	return out

## Las líneas que frenan a la gente (PeopleSim): solo los tramos de empalizada terminados (por el portón se pasa).
func wall_lines() -> Array:
	return wall_list(sites, true).filter(func(w): return String(w[3]) == "empalizada").map(func(w): return [w[1], w[2]])

## Las líneas que frenan a los animales (WildlifeRun): los muros y los portones terminados (uno a medio hacer es un hueco).
func barrier_lines() -> Array:
	return wall_list(sites, true).map(func(w): return [w[1], w[2]])

## Pone un portón sobre el tramo `id` centrado en la fracción `t` (Walls.gate_cut): el tramo se reemplaza por sus
## pedazos. A medio hacer, se cancela (lo que le llevaron vuelve a las pilas: `back`, como al cancelar una obra) y los
## pedazos empiezan de cero; terminado, los pedazos de muro quedan terminados (su caja sale de la malla: `wall_gone`, y
## entran las nuevas) y el portón es la obra nueva. Devuelve {ids, back, at} o {} si no entra.
func cut_for_gate(id: int, t: float) -> Dictionary:
	var s := get_site(id)
	if s.is_empty() or String(s.tipo) != "empalizada" or not s.has("a") or demolishing(s): return {}   # la que se desarma, no (el revisor del 8-dic)
	var pieces := Walls.gate_cut(s.a, s.b, t)
	if pieces.is_empty(): return {}
	var done := String(s.estado) == "lista"
	var traza := int(s.get("traza", 0))
	var back := {}
	if done:
		sites.erase(s)
		_by_id.erase(id)
		removed.emit(id)
		wall_gone.emit(Walls.obstacle(s.a, s.b))
	else:
		back = cancel(id)
	var ids: Array = []
	for p in pieces: ids.append(place_wall(String(p[0]), p[1], p[2], traza, done and String(p[0]) == "empalizada", float(s.get("lista_dia", NAN))))
	if done:   # los troncos del pedazo que ocupa el portón vuelven a la pila (el revisor: se perdían)
		var kept := 0
		for i in ids:
			if String(get_site(i).tipo) == "empalizada": kept += int(pide_of(get_site(i)).get("madera", 0))
		var left := int(pide_of(s).get("madera", 0)) - kept
		if left > 0: back = {"madera": left}
	return {"ids": ids, "back": back, "at": s.pos}

## El mercado por área (7-dic, Marketplace): lo de su obra que sale de la forma (puro).
static func market_spec(poly: Array) -> Dictionary:
	var n := Marketplace.slots(poly).size()
	var c := Marketplace.center(poly)
	var r := 0.0
	for q in poly: r = maxf(r, Walls.length_of(c, q))
	return {"puntos": poly, "puestos_n": n, "pide": Marketplace.cost(poly, n), "obra_trabajo": 20.0 + 15.0 * n, "radio": r}

## Pone un mercado con la forma `poly` (los puntos en el suelo). Devuelve su id.
func place_market(poly: Array) -> int:
	var id := next_id
	next_id += 1
	var c := Marketplace.center(poly)
	var s := {"id": id, "tipo": "mercado", "pos": c, "yaw": 0.0, "llego": {}, "trabajo": 0.0, "estado": "obra", "prioridad": 0, "cupo": 0, "auto": true}
	var sp := market_spec(poly)
	for k in sp: s[k] = sp[k]
	sites.append(s)
	_by_id[id] = s
	changed.emit(id)
	return id

## Abre el mercado `id` terminado (5.51): un puesto de verdad en cada lugar (`puesto`, terminado, con `mercado_de`,
## `rubro` y `lugar`), a la altura `heights[i]`. Una sola vez (`abierto`). Devuelve los ids de los puestos.
func open_market(id: int, rubros: Array, heights: Array = []) -> Array:
	var m := get_site(id)
	if m.is_empty() or not m.has("puntos") or bool(m.get("abierto", false)) or String(m.estado) != "lista": return []
	m["abierto"] = true
	var ids: Array = []
	var slots := market_slots(m)
	var base := {"tipo": "puesto"}
	var order: Array = []   # uno de cada rubro primero: el automático llena los puestos por id (el revisor: con pocos, todos a verduras)
	var by_r := {}
	for i in slots.size(): by_r[String(rubros[i]) if i < rubros.size() else "verduras"] = (by_r.get(String(rubros[i]) if i < rubros.size() else "verduras", []) as Array) + [i]
	while order.size() < slots.size():
		for r in Marketplace.RUBROS:
			if by_r.has(r) and not (by_r[r] as Array).is_empty(): order.append((by_r[r] as Array).pop_front())
	for i in order:
		var sid := next_id
		next_id += 1
		var c: Vector3 = slots[i][0]
		var st_d := {"id": sid, "tipo": "puesto", "pos": Vector3(c.x, float(heights[i]) if i < heights.size() else float(m.pos.y), c.z),
			"yaw": Marketplace.yaw_of(slots[i][1]), "llego": {}, "pide": {}, "trabajo": work_of(base), "estado": "lista",   # sin costo propio: su madera la pagó el área (si no, la cuenta de troncos daba 5 de más por puesto)
			"prioridad": 0, "cupo": 0, "auto": true, "mercado_de": id, "rubro": String(rubros[i]) if i < rubros.size() else "verduras", "lugar": i}
		_stamp(st_d)
		sites.append(st_d)
		_by_id[sid] = st_d
		ids.append(sid)
	for sid in ids: changed.emit(sid)
	return ids

## Los puestos de un mercado por área (5.51).
func stalls_of_market(id: int) -> Array:
	return sites.filter(func(x): return int(x.get("mercado_de", -1)) == id)

## Los lugares de los puestos de un mercado (Marketplace.slots de su forma; no se guardan: salen de los puntos).
static func market_slots(s: Dictionary) -> Array:
	return Marketplace.slots(s.puntos) if s.has("puntos") else []

## ¿Faltan tramos de este trazo? (para avisar una vez, cuando se termina el último)
func trace_left(traza: int) -> int:
	if traza <= 0: return 0
	return sites.filter(func(x): return int(x.get("traza", 0)) == traza and String(x.tipo) == "empalizada" and String(x.estado) != "lista").size()

## Los metros de empalizada de un trazo (para el aviso).
func trace_length(traza: int) -> float:
	var l := 0.0
	for x in sites:
		if int(x.get("traza", 0)) == traza and String(x.tipo) == "empalizada": l += float(x.get("largo", 0.0))
	return l

## Cuánto le falta a `p` para tocar la obra (puro): del borde de su círculo, o del costado de un muro.
static func edge_dist(s: Dictionary, p: Vector3) -> float:
	if Walls.is_wall(String(s.tipo)) and s.has("a"): return Walls.dist_to(s.a, s.b, p) - Walls.THICK * 0.5
	if s.has("puntos"):   # el mercado (7-dic): desde su borde; adentro, negativo
		var d := INF
		for i in s.puntos.size(): d = minf(d, Walls.dist_to(s.puntos[i], s.puntos[(i + 1) % s.puntos.size()], p))
		return -d if Marketplace.inside(s.puntos, p) else d
	return Vector2(s.pos.x - p.x, s.pos.z - p.z).length() - radius_of(s)

## Lo que tapa una obra, como círculos [centro, radio, qué] (para las herramientas que no pisan obras y los cuerpos):
## la obra entera, o un muro de a un círculo por metro (un muro de 12 m no tapa un círculo de 12). `gates`: los portones
## también (un camino sí puede pasar por un portón).
static func blockers_of(s: Dictionary, pad: float, what: String, gates := true) -> Array:
	if s.has("puntos"):   # el mercado (7-dic): su borde, de a metro y medio
		var out_m: Array = []
		for i in s.puntos.size():
			var a: Vector3 = s.puntos[i]
			var b: Vector3 = s.puntos[(i + 1) % s.puntos.size()]
			var k := maxi(int(ceil(Walls.length_of(a, b) / 1.5)), 1)
			for j in k: out_m.append([a.lerp(b, float(j) / k), pad + 0.5, what])
		return out_m
	if not (Walls.is_wall(String(s.tipo)) and s.has("a")): return [[s.pos, radius_of(s) + pad, what]]
	if String(s.tipo) == "porton" and not gates: return []
	var out: Array = []
	var l := Walls.length_of(s.a, s.b)
	var n := maxi(int(ceil(l)), 1)
	for i in n + 1: out.append([(s.a as Vector3).lerp(s.b, float(i) / n), Walls.THICK * 0.5 + pad, what if String(s.tipo) == "porton" or what != "una obra" else "un muro"])
	return out

## Se empieza a cavar la tumba `plot` para `dead` (11.5·4c): el lugar queda tomado y se ve la fosa
## abierta (CemeteryView, mientras el muerto no esté enterrado). false si el lugar ya era de otro.
## Tampoco en uno marcado para demoler (fase 6 de Gemini, 8-dic): el que ya iba con el cuerpo lo deja ahí y otro lo
## lleva a otro lado (Burials no elige la que se desarma); si no, la tumba trababa la demolición para siempre.
func open_grave(id: int, plot: int, dead: int) -> bool:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].get("cementerio", false) or String(s.estado) != "lista" or demolishing(s): return false
	if plot < 0 or plot >= Cemetery.capacity(int(s.get("columnas", Cemetery.COLS.x)), int(s.get("filas", Cemetery.ROWS.x))): return false
	if not s.has("tumbas"): s["tumbas"] = {}
	if int(s.tumbas.get(plot, dead)) != dead: return false
	s.tumbas[plot] = dead
	changed.emit(id)
	return true

## La fosa empezada para `dead` que quedó sin terminar (lo interrumpieron) se tapa: el lugar vuelve a
## estar libre.
func close_grave(dead: int) -> void:
	for s in sites:
		if not s.has("tumbas"): continue
		for plot in (s.tumbas as Dictionary).keys():
			if int(s.tumbas[plot]) == dead:
				s.tumbas.erase(plot)
				changed.emit(int(s.id))

## Un cuerpo más en la fosa común `id` (11.5·4c). false si no hay o está llena.
func throw_in_pit(id: int) -> bool:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].get("fosa", false) or String(s.estado) != "lista" or int(s.get("cuerpos", 0)) >= FOSA_CAP or demolishing(s): return false   # la que se desarma, no (fase 6)
	s["cuerpos"] = int(s.get("cuerpos", 0)) + 1
	changed.emit(id)
	return true

## Prioridad: 0 normal, 1 alta (van primero, como en Farthest Frontier).
func set_priority(id: int, p: int) -> void:
	var s := get_site(id)
	if s.is_empty(): return
	s.prioridad = clampi(p, 0, 1)
	changed.emit(id)

## Cancela una obra que no se terminó. Devuelve lo que ya le habían llevado ({kind: n}) para
## que vuelva a las pilas; quien iba en camino, al llegar, no la encuentra y lo devuelve él.
func cancel(id: int) -> Dictionary:
	var s := get_site(id)
	if s.is_empty() or s.estado == "lista": return {}
	var back: Dictionary = s.llego.duplicate()
	sites.erase(s)
	_by_id.erase(id)
	_incoming.erase(id)
	_builders.erase(id)
	_blocked.erase(id)
	for who in _haulers.keys():
		if _haulers[who][0] == id: _haulers.erase(who)
	for who in _building.keys():
		if _building[who] == id: _building.erase(who)
	removed.emit(id)
	return back

# ── Demoler una obra terminada (8-dic, pedido del usuario; docs/ALDEANOS.md 5.52) ──────────────
# Como en Manor Lords, todo lo que costó vuelve (la wiki de Hooded Horse: "refund all construction resources";
# DEMOLISH_REFUND, PROPUESTO). Como en la referencia del usuario (docs/referencias/demoler/demoler_1.jpg), no
# desaparece de un clic: se marca y los peones la desarman con maza y barreta (es un trabajo de obra más: next_build y
# work la toman, DEMOLISH_SHARE del trabajo de levantarla). Mientras la desarman sigue en pie y sigue sirviendo; al
# terminar, `demolish_ready` y quien orquesta (Main.demolish_site) suelta a la gente, vacía sus pilas, la saca de la
# malla y deja lo que tenía en las pilas más cerca. Lo guardado que todavía existe vuelve (la comida, la leña y el carbón
# de la casa, la leña apilada en la carbonera); lo que ya se contó gastado al guardarlo se pierde con ella (la sal del
# saladero, la leña del horno, el comedero), y también lo que no se juntó (los huevos, la leche) y los animales.

const DEMOLISH_REFUND: float = 1.0   ## lo que vuelve de lo que costó (PROPUESTO: todo, como Manor Lords)
const DEMOLISH_SHARE: float = 0.5    ## el trabajo de desarmarla, por el de levantarla (PROPUESTO)

signal demolish_ready(id: int)       ## la terminaron de desarmar: quien orquesta la saca (Main.demolish_site)
signal demolished(s: Dictionary)     ## se sacó (ya fuera de la lista): lo que la dibuja o la anota la suelta

## Por qué no se puede demoler (puro; "" si se puede).
static func demolish_why_not(s: Dictionary) -> String:
	if s.is_empty(): return "ya no está"
	if String(s.get("estado", "")) != "lista": return "todavía es una obra: se cancela"
	if String(s.get("tipo", "")) == TownHall.TIPO: return "es el ayuntamiento: no se desarma (como el centro del pueblo de Farthest Frontier)"
	if s.has("mercado_de"): return "es un puesto del mercado: se demuele el mercado entero"
	if not (s.get("tumbas", {}) as Dictionary).is_empty(): return "tiene tumbas"
	if int(s.get("cuerpos", 0)) > 0: return "tiene cuerpos adentro"
	return ""

## El trabajo de desarmarla (s de juego, puro).
static func demolish_work(s: Dictionary) -> float:
	return maxf(work_of(s) * DEMOLISH_SHARE, BUILD_CHUNK)

## ¿Está marcada para demoler?
static func demolishing(s: Dictionary) -> bool:
	return not s.is_empty() and s.has("demoler")

## Lo que deja (puro). `back`: lo que vuelve a las pilas ({tipo: n}); `lost`: lo que se pierde (para la ficha y el
## aviso; ya contaba como gastado o no existía); `resto`: lo que no llega a un atado entero de leña o a una bolsa de
## carbón ({"leña": f, "carbon": f}: se cuenta quemado, como lo que se quema en la casa). Lo que le llevaron a una
## mejora a medias no está acá: lo devuelve cancel_upgrade.
static func demolish_yield(s: Dictionary, refund: float = DEMOLISH_REFUND) -> Dictionary:
	var back := {}
	var lost := {}
	var built: Dictionary = s.get("llego", {})
	for k in built:
		var n := int(built[k])
		var r := clampi(int(floor(float(n) * refund + 0.0001)), 0, n)
		if r > 0: back[k] = int(back.get(k, 0)) + r
		if n - r > 0: lost[k] = int(lost.get(k, 0)) + n - r
	var pantry := pantry_of(s)
	for k in pantry:
		if int(pantry[k]) > 0: back[k] = int(back.get(k, 0)) + int(pantry[k])
	if int(s.get("colgado", 0)) > 0: back["pescado_fresco"] = int(back.get("pescado_fresco", 0)) + int(s.colgado)   # lo colgado del secadero (10-dic) vuelve
	var wood := firewood_of(s) + (float(s.get("carga", 0)) if bool(BUILDINGS[s.tipo].get("carbonera", false)) else 0.0)
	var coal := charcoal_of(s)
	if int(floor(wood)) > 0: back["leña"] = int(back.get("leña", 0)) + int(floor(wood))
	if int(floor(coal)) > 0: back["carbon"] = int(back.get("carbon", 0)) + int(floor(coal))
	var sal := int(floor(salt_in(s)))
	if sal > 0: lost["sal"] = sal
	if int(s.get("combustible", 0)) > 0:   # lo cargado en el horno: leña, carbón o la sal de la quesería (la receta dice cuál)
		var fuel := "leña"
		for r in Crafts.recipes(String(s.tipo)):
			if Crafts.needs_fuel(r): fuel = String(r.con)
		lost["combustible:" + fuel] = int(s.get("combustible", 0))
	if int(floor(float(s.get("comedero", 0.0)))) > 0: lost["comedero"] = int(floor(float(s.get("comedero", 0.0))))
	if Livestock.is_pen(String(s.tipo)) and Livestock.count(s) > 0: lost["animales"] = Livestock.count(s)
	return {"back": back, "lost": lost, "resto": {"leña": wood - floor(wood), "carbon": coal - floor(coal)}}

## Marca una obra terminada para demoler (o la desmarca con `on` falso). false si no se puede.
func mark_demolish(id: int, on: bool = true) -> bool:
	var s := get_site(id)
	if not on:
		if not s.has("demoler"): return false
		s.erase("demoler")
		s.erase("demoler_trabado")
		s.erase("aviso_demoler")
		_builders.erase(id)
		for who in _building.keys():
			if _building[who] == id: _building.erase(who)
		changed.emit(id)
		return true
	if demolish_why_not(s) != "" or s.has("demoler") or s.has("mejora"): return false   # la mejora a medias se cancela antes (la ficha)
	s["demoler"] = 0.0
	s.erase("demoler_trabado")
	s.erase("aviso_demoler")
	s["prioridad"] = 0   # no hereda la de cuando se construyó (como la mejora); el jugador se la da desde la ficha
	s.erase("aviso_peones")
	s.erase("aviso_lento")
	changed.emit(id)
	return true

## Saca de la lista la obra `id` terminada (con sus puestos, si es el mercado) y devuelve lo que deja:
## {ids, sites, back, lost, resto} (demolish_yield sumado, más lo de una mejora a medias). {} si no se puede.
## La gente, las pilas, la malla y el aviso los hace quien orquesta (Main.demolish_site): acá solo la lista y
## lo que se anota por obra.
func demolish(id: int) -> Dictionary:
	var s := get_site(id)
	if demolish_why_not(s) != "": return {}
	var gone: Array = [s]
	if bool(BUILDINGS[s.tipo].get("mercado_area", false)): gone += stalls_of_market(id)
	var back := {}
	var lost := {}
	var resto := {"leña": 0.0, "carbon": 0.0}
	for x in gone:
		if x.has("mejora"): _add_counts(back, cancel_upgrade(int(x.id)))
		var y := demolish_yield(x)
		_add_counts(back, y.back)
		_add_counts(lost, y.lost)
		for k in resto: resto[k] = float(resto[k]) + float(y.resto[k])
	var ids: Array = gone.map(func(x): return int(x.id))
	for x in gone:
		sites.erase(x)
		_by_id.erase(int(x.id))
		_forget_site(int(x.id))
	for x in gone:
		demolished.emit(x)
		removed.emit(int(x.id))
	return {"ids": ids, "sites": gone, "back": back, "lost": lost, "resto": resto}

static func _add_counts(into: Dictionary, add: Dictionary) -> void:
	for k in add: into[k] = int(into.get(k, 0)) + int(add[k])

## Lo que se anota por obra, de una que ya no está (lo de cada persona lo suelta `release`, al interrumpirla).
func _forget_site(id: int) -> void:
	for d in [_incoming, _builders, _blocked, _firewood_coming, _heat_coming, _food_coming, _water_coming]: d.erase(id)
	for d in [_building, _rakers, _water_held]:
		for who in d.keys():
			if int(d[who]) == id: d.erase(who)
	for d in [_haulers, _firewood_carriers, _food_carriers, _pantry_held, _water_carriers, _granary_carriers]:
		for who in d.keys():
			if int((d[who] as Array)[0]) == id: d.erase(who)

## Lo que quedó de lado vuelve a probarse (fase 3 de Gemini, 8-dic): cambió lo que tapa el paso (un portón, una obra
## demolida) y la malla ya está al día.
func clear_unreachable() -> void:
	_blocked.clear()

## No se llega (encerrada, del otro lado del agua): se deja de lado hasta `until` (horas de
## juego). Devuelve true la primera vez (para avisar una sola vez).
func mark_unreachable(id: int, until: float) -> bool:
	var first: bool = not _blocked.has(id)
	_blocked[id] = until
	return first

func blocked(id: int, now: float) -> bool:
	if not _blocked.has(id): return false
	if now >= float(_blocked[id]):
		_blocked.erase(id)
		return false
	return true

# ── La casa que crece (5.23): la mejora es una obra sobre la casa habitada ──────
# Mientras se mejora, la casa sigue siendo casa (la familia duerme, come y se calienta ahí); la mejora lleva
# su propio material y su propio trabajo (`mejora`: {nivel, llego, trabajo}) y pasa por los mismos caminos
# que una obra: los peones le llevan lo que pide y la levantan. Al terminar, la casa sube de nivel.

## ¿Se está haciendo algo ahí? (una obra o la mejora de una casa)
static func in_works(s: Dictionary) -> bool:
	return not s.is_empty() and (s.estado == "obra" or s.has("mejora"))

## Lo que pide lo que se está haciendo (la obra, o la mejora de la casa).
static func asks_of(s: Dictionary) -> Dictionary:
	if s.has("mejora") and Storage.can_grow(s): return (Storage.UPGRADE_COST[String(s.tipo)] as Dictionary).duplicate()   # el granero y el almacén grandes (la tanda de almacenes)
	if s.has("mejora"): return TownHall.upgrade_cost(int(s.mejora.nivel)) if String(s.tipo) == TownHall.TIPO else HouseLevels.upgrade_cost(int(s.mejora.nivel))
	return pide_of(s)

## Lo que ya le llegó.
static func got_of(s: Dictionary) -> Dictionary:
	return s.mejora.llego if s.has("mejora") else s.llego

## El trabajo que pide, y el hecho.
static func work_need(s: Dictionary) -> float:
	if s.has("mejora") and Storage.can_grow(s): return Storage.UPGRADE_SECONDS
	if s.has("mejora") and String(s.tipo) == TownHall.TIPO: return TownHall.upgrade_seconds(int(s.mejora.nivel))
	return HouseLevels.upgrade_seconds(int(s.mejora.nivel)) if s.has("mejora") else work_of(s)
static func work_done(s: Dictionary) -> float:
	return float(s.mejora.trabajo) if s.has("mejora") else float(s.trabajo)

## El nivel de una casa (1 la choza; lo que no es casa, 1).
static func level_of(s: Dictionary) -> int:
	return int(s.get("nivel", 1))

## Las camas de una casa, por su nivel (lo demás, lo de su tipo).
static func beds_of(s: Dictionary) -> int:
	if not BUILDINGS[s.tipo].has("camas"): return 0
	return HouseLevels.beds(level_of(s)) if String(s.tipo) == "choza" else int(BUILDINGS[s.tipo].camas)

## Cuánta comida guarda (la casa, por su nivel).
static func food_cap_of(s: Dictionary) -> int:
	if String(s.get("tipo", "")) == "choza": return HouseLevels.pantry(level_of(s))
	return food_cap(String(s.get("tipo", "")))

## Con cuánta comida guardada o menos la casa va a buscar más (HOME_FOOD_LOW en la choza; la casa más
## grande repone antes, en proporción a su despensa: más gente, más reserva. El revisor: la despensa de
## 16 o 20 no se usaba porque nadie llenaba arriba de 5 + 4).
static func food_low_of(s: Dictionary) -> int:
	return int(round(float(PeopleBalance.HOME_FOOD_LOW) * float(food_cap_of(s)) / float(PeopleBalance.HOME_FOOD)))

# ── Guardar para el invierno (5.30) ───────────────────────────────────────────

## ¿En esta estación las casas guardan para el invierno? (puro) Desde el otoño, y en invierno.
static func stocks_up(season_n: int) -> bool:
	return season_n >= PeopleBalance.STOCK_UP_SEASON

## Cuánta comida entra en la despensa en esta estación (puro): una casa guarda de más para el invierno;
## el puesto y los demás depósitos, lo de siempre.
static func food_room_of(s: Dictionary, season_n: int) -> int:
	var cap := food_cap_of(s)
	if not (is_home(s) and stocks_up(season_n)): return cap
	return int(round(float(cap) * PeopleBalance.WINTER_FOOD_MULT))

## Cuántos tragos entran en la casa en esta estación (puro), como la despensa.
static func water_room_of(s: Dictionary, season_n: int) -> int:
	var cap := water_cap(String(s.get("tipo", "")))
	if not (is_home(s) and stocks_up(season_n)): return cap
	return int(round(float(cap) * PeopleBalance.WINTER_WATER_MULT))

## Si la casa sale a llenar hasta el tope (puro): en el otoño, para llegar al frío con todo adentro. En el
## invierno ya no: gasta lo guardado y sale recién con lo de siempre (HOME_*_LOW), con lugar de más para
## cuando sale (food_room_of). El revisor del 6-dic: seguía llenando hasta el tope todo el invierno, lo
## guardado no se gastaba nunca y la casa salía helada tan seguido como antes.
static func fills_up(season_n: int) -> bool:
	return stocks_up(season_n) and season_n < 3

## Con cuánta comida o menos la casa va a buscar más (puro): lo de siempre (food_low_of); llenando para
## el invierno (el otoño, fills_up), apenas entra una carga entera (FOOD_CARRY): la llena hasta el tope.
static func food_low_for(s: Dictionary, season_n: int) -> int:
	if not (is_home(s) and fills_up(season_n)): return food_low_of(s)
	return maxi(food_room_of(s, season_n) - PeopleBalance.FOOD_CARRY, food_low_of(s))

## Con cuántos tragos o menos la casa va a buscar agua (puro), como la despensa.
static func water_low_for(s: Dictionary, season_n: int) -> int:
	if not (is_home(s) and fills_up(season_n)): return PeopleBalance.HOME_WATER_LOW
	return maxi(water_room_of(s, season_n) - PeopleBalance.WATER_CARRY, PeopleBalance.HOME_WATER_LOW)

## El modelo de lo que se ve: la casa, el de su nivel.
static func model_for(s: Dictionary) -> String:
	if String(s.tipo) == "choza": return HouseLevels.model(level_of(s))
	if String(s.tipo) == TownHall.TIPO: return TownHall.model(level_of(s))   # el ayuntamiento, el de su nivel (8-dic)
	if s.has("rubro"): return "puesto_" + String(s.rubro)   # un puesto del mercado por área (5.51): el modelo de su rubro
	return model_of(String(s.tipo))

## Empieza la mejora de una casa al nivel que sigue. false si no se puede (no es casa, ya se mejora, es
## del último nivel). Los requisitos los mira quien la pide (la ficha, con HouseLevels.check).
func start_upgrade(id: int) -> bool:
	var s := get_site(id)
	if not is_home(s) or String(s.tipo) != "choza" or s.has("mejora") or demolishing(s): return false   # la que se desarma no se mejora (el revisor del 8-dic)
	var nx := HouseLevels.next_level(level_of(s))
	if nx < 0 or (nx > TownHall.house_level_allowed(town_level()) and not unlock_all): return false   # la casa crece hasta lo que deja el ayuntamiento (8-dic)
	s["mejora"] = {"nivel": nx, "llego": {}, "trabajo": 0.0}
	s["prioridad"] = 0   # no hereda la de cuando se construyó (el revisor); el jugador se la da desde la ficha
	s.erase("aviso_peones")   # ni los avisos de obra trabada de entonces
	s.erase("aviso_lento")
	changed.emit(id)
	return true

# ── El ayuntamiento (8-dic, TownHall) ────────────────────────────────────────

## El nivel del ayuntamiento de la aldea: el del terminado (0 si no hay o todavía es obra).
func town_level() -> int:
	var best := 0
	for s in sites:
		if String(s.tipo) == TownHall.TIPO and String(s.estado) == "lista": best = maxi(best, level_of(s))
	return best

## El ayuntamiento (terminado o en obra), o {}.
func town_hall() -> Dictionary:
	for s in sites:
		if String(s.tipo) == TownHall.TIPO: return s
	return {}

## Las torres de arquero que hay (terminadas o en obra): el tope las cuenta todas.
func towers_count() -> int:
	var n := 0
	for s in sites: if String(s.tipo) == TownHall.TOWER: n += 1
	return n

## Todo desbloqueado (las sondas y la partida emulada, que arman edificios sin ayuntamiento: Main lo prende con
## GraphicsSettings.under_probe; la sonda del ayuntamiento lo apaga). En el juego, siempre false.
var unlock_all := false
## La gente de la aldea (Main): para lo que pide la casa comunal (2 chozas con gente). Sin ella (las pruebas), no se mira.
var town_people: Callable = Callable()

## Por qué no se puede poner `tipo` ahora (""/el motivo): el nivel del ayuntamiento, el tope de torres, uno solo.
func build_locked(tipo: String) -> String:
	if unlock_all: return ""
	if tipo == TownHall.TIPO and not town_hall().is_empty(): return "Ya hay un ayuntamiento: se mejora desde su ficha."
	if tipo == TownHall.TIPO and town_people.is_valid():   # la casa comunal pide chozas con gente (8-dic: primero la choza, como Farthest Frontier)
		for r in TownHall.requirements(town_photo(town_people.call(), 0, 0.0), 1):
			if not bool(r[2]): return "Pide %s." % String(r[1])
	return TownHall.locked_text(tipo, town_level(), towers_count())

## La foto de la aldea para TownHall.requirements (lee las casas y la gente; `herbs`: las hierbas en las pilas).
## Las casas con gente y su nivel, el pozo terminado, los tipos de comida que se comieron en la aldea en los últimos 3
## días (lo anota cada casa: `comidas`), si se comió pan, y si en TODAS las casas con gente los adultos tienen ropa y
## no les faltó leña en 3 días (lo mismo que mira la casa para crecer: HouseLevels, `house_snapshot`).
func town_photo(people: Array, herbs: int, now_days: float) -> Dictionary:
	var residents := {}
	for p in people:
		if int(p.home) >= 0: (residents.get_or_add(int(p.home), []) as Array).append(p)
	var by_level := {}
	var kinds := {}
	var lived := 0
	var dressed_warm := true
	for s in sites:
		if not is_home(s) or String(s.estado) != "lista" or not residents.has(int(s.id)): continue
		lived += 1
		by_level[level_of(s)] = int(by_level.get(level_of(s), 0)) + 1
		var snap := house_snapshot(s, residents[int(s.id)], now_days)
		for k in HouseLevels.eaten_kinds(snap.comidas): kinds[k] = true
		if int(snap.adultos) > int(snap.con_ropa) or int(snap.dias_sin_lena_3d) > 0: dressed_warm = false
	var well := sites.any(func(x): return String(x.tipo) == "pozo" and String(x.estado) == "lista")
	return {"casas_con_gente": lived, "casas_por_nivel": by_level, "pozo": well, "comidas": kinds.size(), "hierbas": herbs,
		"ropa_y_lena": lived > 0 and dressed_warm, "pan": kinds.has(HouseLevels.BREAD)}

## Empieza la mejora del ayuntamiento al nivel que sigue. false si no se puede (no está terminado, ya se mejora, se
## desarma, es el último). Los requisitos los mira quien la pide (la ficha, con TownHall.can_upgrade).
func start_town_upgrade(id: int) -> bool:
	var s := get_site(id)
	if s.is_empty() or String(s.tipo) != TownHall.TIPO or String(s.estado) != "lista" or s.has("mejora") or demolishing(s): return false
	var nx := level_of(s) + 1
	if nx > TownHall.MAX_LEVEL: return false
	s["mejora"] = {"nivel": nx, "llego": {}, "trabajo": 0.0}
	s["prioridad"] = 0
	s.erase("aviso_peones")
	s.erase("aviso_lento")
	changed.emit(id)
	return true

## Empieza la mejora del granero o del almacén (la tanda de almacenes, como los grandes de Manor Lords): el tope pasa a
## Storage.BIG_CAP. false si no se puede (no es uno, no está terminado, ya se mejora o ya es grande, se desarma).
func start_store_upgrade(id: int) -> bool:
	var s := get_site(id)
	if not Storage.can_grow(s) or String(s.estado) != "lista" or s.has("mejora") or Storage.is_big(s) or demolishing(s): return false
	s["mejora"] = {"nivel": 2, "llego": {}, "trabajo": 0.0}
	s["prioridad"] = 0
	s.erase("aviso_peones")
	s.erase("aviso_lento")
	changed.emit(id)
	return true

## Prende o apaga lo que guarda un granero, almacén o depósito (la tanda de almacenes, como las casillas de Manor Lords
## y Farthest Frontier). Lo apagado no se trae más; lo que ya estaba se queda. false si no es algo que guarda.
func set_store_kind(id: int, kind: String, on: bool) -> bool:
	var s := get_site(id)
	if not Storage.is_store(s) or not (kind in Storage.kinds_of(s)): return false
	var off: Array = (s.get("no_guarda", []) as Array).duplicate()
	if on: off.erase(kind)
	elif not (kind in off): off.append(kind)
	if off.is_empty(): s.erase("no_guarda")
	else: s["no_guarda"] = off
	changed.emit(id)
	return true

## Cancela la mejora: devuelve lo que le habían llevado (para que vuelva a la pila) y la casa queda como estaba.
func cancel_upgrade(id: int) -> Dictionary:
	var s := get_site(id)
	if s.is_empty() or not s.has("mejora"): return {}
	var back: Dictionary = (s.mejora.llego as Dictionary).duplicate()
	s.erase("mejora")
	_incoming.erase(id)
	_builders.erase(id)
	for who in _haulers.keys():
		if _haulers[who][0] == id: _haulers.erase(who)
	for who in _building.keys():
		if _building[who] == id: _building.erase(who)
	changed.emit(id)
	return back

## Cuánto le falta de `kind` contando lo que ya viene en camino.
func missing(id: int, kind: String) -> int:
	var s := get_site(id)
	if not in_works(s): return 0
	var want: int = int(asks_of(s).get(kind, 0))
	return want - int(got_of(s).get(kind, 0)) - int(_incoming.get(id, {}).get(kind, 0))

## ¿Tiene todo lo que pide? (ya se puede levantar)
func supplied(id: int) -> bool:
	var s := get_site(id)
	if not in_works(s): return false
	var asks := asks_of(s)
	for k in asks:
		if int(got_of(s).get(k, 0)) < int(asks[k]): return false
	return true

## El viaje de material que toca: [obra, kind] de una obra a la que le falte algo que hay libre
## en las pilas (`available`: kind → libres); las de prioridad alta primero, después la más
## cerca de `from`. Las que no se alcanzan (`now`: horas de juego) quedan de lado. [] si no hay.
## `held`: lo que esperan los bueyes ({obra: {kind: n}}, Oxen.hold, 10·3b), que no se lleva a mano.
## `danger(pos)`: la obra junto a los lobos o a un jabalí espera (nadie le lleva nada ni la levanta: 6-dic).
## `pile_m(kind, obra_pos)`: a cuántos m queda la pila libre más cerca de eso, o INF si no hay: eso no se lleva y se
## busca otra cosa u otra obra. De lo que le falta a la obra elegida se lleva primero lo de la pila más cerca (sin
## `pile_m`, en el orden de lo que pide).
func next_haul(from: Vector3, available: Dictionary, now: float = 0.0, held: Dictionary = {}, only_homes := false, danger: Callable = Callable(), pile_m: Callable = Callable()) -> Array:
	var best: Array = []
	var best_d := INF
	for s in sites:
		if not in_works(s) or blocked(s.id, now): continue
		if danger.is_valid() and bool(danger.call(s.pos)): continue
		if only_homes and (not BUILDINGS[s.tipo].has("camas") or s.has("mejora")): continue   # solo las casas nuevas (el del puesto parado: las casas primero, 5-dic)
		for k in asks_of(s):
			if missing(s.id, k) - int(held.get(int(s.id), {}).get(k, 0)) <= 0 or int(available.get(k, 0)) <= 0: continue
			if pile_m.is_valid() and float(pile_m.call(k, s.pos)) == INF: continue
			var d: float = from.distance_squared_to(s.pos) - float(s.get("prioridad", 0)) * 1.0e8
			if d < best_d:
				best_d = d
				best = [s.id, k]
	# De esa obra, lo de la pila más cerca. En el orden de lo que pide, las tejas de un horno lejos (que salen de a
	# cuatro: siempre había alguna libre) se llevaban de a una todo el día y la piedra, a 30 m, no tenía turno nunca: la
	# mejora de la casa no terminaba (la auditoría del 7-dic)
	if not best.is_empty() and pile_m.is_valid():
		var bs := get_site(int(best[0]))
		var near_m := INF
		for k in asks_of(bs):
			if missing(int(bs.id), k) - int(held.get(int(bs.id), {}).get(k, 0)) <= 0 or int(available.get(k, 0)) <= 0: continue
			var km := float(pile_m.call(k, bs.pos))
			if km < near_m:
				near_m = km
				best = [bs.id, k]
	return best

## Reserva `n` de `kind` en camino a la obra (`n` > 1 con la carretilla, 10·2: lo que falta como mucho).
func reserve_haul(id: int, kind: String, who: int, n: int = 1) -> bool:
	release(who)
	var k := mini(maxi(n, 1), missing(id, kind))
	if k <= 0: return false
	if not _incoming.has(id): _incoming[id] = {}
	_incoming[id][kind] = int(_incoming[id].get(kind, 0)) + k
	_haulers[who] = [id, kind, k]
	return true

## Lo que venía en camino a las obras, al cargar (fase 4 de Gemini, 8-dic): `_incoming` no se guarda (si el plan de
## alguien no llega a la carga, la obra esperaría para siempre); sale de los planes cargados. Por persona, desde su
## paso: el "entregar" que le queda, con lo que lleva en la mano o, si todavía no lo agarró, el "tomar" de antes (el
## tipo de esa pila y cuántas). Sin esto, con 6 que faltaban y 6 en camino, al cargar volvían a faltar 6 y salían más
## a buscarlos. Acotado a lo que falta, como reserve_haul (que no se usa: soltaría lo que la persona ya tenía).
func restore_hauls(people: People, stocks: Stocks) -> void:
	if people == null: return
	for p in people.all():
		if p.plan.is_empty() or _haulers.has(p.id): continue
		var kind := ""
		var n := 0
		for j in range(maxi(p.step, 0), p.plan.size()):
			var st: Dictionary = p.plan[j]
			var k := String(st.get("k", ""))
			if k == "tomar":
				var i := SaveGame.whole(st, "pila", -1)
				if stocks and i >= 0 and i < stocks.piles.size():
					kind = String(stocks.piles[i].tipo)
					n = maxi(SaveGame.whole(st, "n", 1), 1)
			elif k == "entregar":
				if kind == "" and p.carry != "":
					kind = p.carry
					n = maxi(p.carry_n, 1)
				var id := SaveGame.whole(st, "obra", -1)
				if kind != "" and in_works(get_site(id)) and missing(id, kind) > 0:
					var got := mini(n, missing(id, kind))
					if not _incoming.has(id): _incoming[id] = {}
					_incoming[id][kind] = int(_incoming[id].get(kind, 0)) + got
					_haulers[p.id] = [id, kind, got]
				break

## Cuánto recibió la obra en la última entrega (con la carretilla puede sobrar: vuelve a la pila).
var last_taken := 0

## Llega el material a la obra. false si ya no lo necesitaba (se canceló, se completó).
func deliver(id: int, kind: String, n: int, who: int) -> bool:
	var had: Array = _haulers.get(who, [])
	release(who)
	var s := get_site(id)
	if not in_works(s): return false
	var want: int = int(asks_of(s).get(kind, 0))
	var got: Dictionary = got_of(s)
	# Lo que entra: con su reserva ahí, hasta lo que pide; sin ella (la reserva se perdió, o la soltó), lo que no
	# esperan otros. Lo de más vuelve a la pila (PeopleSim, last_taken). Antes, sin reserva y con algo de más, no
	# dejaba nada (fase 5 de Gemini, 8-dic: volvía con los 4 troncos y la obra seguía pidiendo 2).
	var room := want - int(got.get(kind, 0))
	if not (had.size() >= 2 and had[0] == id and String(had[1]) == kind): room -= int(_incoming.get(id, {}).get(kind, 0))
	last_taken = mini(n, room)
	if last_taken <= 0: return false
	got[kind] = int(got.get(kind, 0)) + last_taken
	changed.emit(id)
	return true

## La obra lista para levantar que toca (prioridad alta primero, después la más cerca), con
## lugar para otro constructor (-1 si ninguna).
## `gone`: lo cosechado (Harvest.gone): la obra con su lugar sin limpiar no se levanta (6-dic).
func next_build(from: Vector3, now: float = 0.0, only_homes := false, gone: Dictionary = {}, danger: Callable = Callable()) -> int:
	var best := -1
	var best_d := INF
	for s in sites:
		var tear := demolishing(s)   # la que se desarma (8-dic) es un trabajo de obra más; la desarmada del todo ya no
		if tear and float(s.demoler) >= demolish_work(s) - 0.001: continue
		if not tear and (not supplied(s.id) or not cleared(s, gone)): continue
		if blocked(s.id, now): continue
		if danger.is_valid() and bool(danger.call(s.pos)): continue
		if only_homes and (tear or not BUILDINGS[s.tipo].has("camas") or s.has("mejora")): continue
		if _builders.get(s.id, {}).size() >= int(BUILDINGS[s.tipo].constructores): continue
		var d: float = from.distance_squared_to(s.pos) - float(s.get("prioridad", 0)) * 1.0e8
		if d < best_d:
			best_d = d
			best = s.id
	return best

func reserve_build(id: int, who: int) -> bool:
	release(who)
	var s := get_site(id)
	if s.is_empty() or not (supplied(id) or demolishing(s)): return false
	if not _builders.has(id): _builders[id] = {}
	if _builders[id].size() >= int(BUILDINGS[s.tipo].constructores): return false
	_builders[id][who] = true
	_building[who] = id
	return true

## Anota en `s` que se terminó ahora (con el reloj de Main; sin él, nada).
func _stamp(s: Dictionary) -> void:
	if now_days.is_valid(): s["lista_dia"] = float(now_days.call())

## `who` trabajó `seconds` en la obra. Devuelve true si con eso quedó terminada.
func work(id: int, seconds: float, who: int) -> bool:
	release(who)
	var s := get_site(id)
	if demolishing(s):   # la desarman (8-dic): al llegar al trabajo de desarmarla, quien orquesta la saca (una sola vez)
		var need := demolish_work(s)
		var was: bool = float(s.demoler) >= need - 0.001
		s.demoler = minf(float(s.demoler) + seconds, need)
		changed.emit(id)
		if not was and float(s.demoler) >= need - 0.001:
			_builders.erase(id)
			demolish_ready.emit(id)
		return false   # no se terminó una obra (stats.built)
	if s.is_empty() or not supplied(id): return false
	if s.has("mejora"):   # la mejora de una casa (5.23): al terminar sube de nivel; su material queda en la casa (la cuenta)
		s.mejora.trabajo = minf(float(s.mejora.trabajo) + seconds, work_need(s))
		var up: bool = float(s.mejora.trabajo) >= work_need(s) - 0.001
		var lvl := int(s.mejora.nivel)
		if up:
			for k in s.mejora.llego: s.llego[k] = int(s.llego.get(k, 0)) + int(s.mejora.llego[k])
			s.erase("mejora")
			s["nivel"] = lvl
			_stamp(s)   # mejorada, obra nueva: se ve nueva otra vez (el usuario, 12-dic)
			_builders.erase(id)
		changed.emit(id)
		if up: upgraded.emit(id, lvl)
		return up
	s.trabajo = minf(float(s.trabajo) + seconds, work_of(s))
	var done: bool = s.trabajo >= work_of(s) - 0.001
	if done:   # primero el estado y después el aviso: quien escucha ve la obra ya lista
		s.estado = "lista"
		_stamp(s)
		_builders.erase(id)
	changed.emit(id)
	if done: finished.emit(id)
	return done

## Qué tan avanzada está (0 … 1).
func progress(id: int) -> float:
	var s := get_site(id)
	if s.is_empty(): return 0.0
	return clampf(work_done(s) / maxf(work_need(s), 0.001), 0.0, 1.0)

func release(who: int) -> void:
	_rakers.erase(who)
	_pantry_held.erase(who)
	_water_held.erase(who)
	if _water_carriers.has(who):
		var w: Array = _water_carriers[who]
		_water_carriers.erase(who)
		_water_coming[w[0]] = maxi(int(_water_coming.get(w[0], 0)) - int(w[1]), 0)
	_granary_carriers.erase(who)
	if _food_carriers.has(who):
		var f: Array = _food_carriers[who]
		_food_carriers.erase(who)
		_food_coming[f[0]] = maxi(int(_food_coming.get(f[0], 0)) - int(f[1]), 0)
	if _firewood_carriers.has(who):
		var f: Array = _firewood_carriers[who]
		_firewood_carriers.erase(who)
		_firewood_coming[f[0]] = maxi(int(_firewood_coming.get(f[0], 0)) - int(f[1]), 0)
		_heat_coming[f[0]] = maxf(float(_heat_coming.get(f[0], 0.0)) - float(f[2] if f.size() > 2 else f[1]), 0.0)
	if _haulers.has(who):
		var h: Array = _haulers[who]
		_haulers.erase(who)
		var inc: Dictionary = _incoming.get(h[0], {})
		inc[h[1]] = maxi(int(inc.get(h[1], 0)) - (int(h[2]) if h.size() > 2 else 1), 0)
	if _building.has(who):
		var id: int = _building[who]
		_building.erase(who)
		if _builders.has(id): _builders[id].erase(who)

## Dónde se para quien lleva o construye: al borde, del lado de donde viene.
func stand_point(id: int, from: Vector3) -> Vector3:
	var s := get_site(id)
	if s.has("puntos"):   # el mercado (7-dic): afuera del borde más cerca de donde viene
		var best := Vector3.INF
		var best_d := INF
		for i in s.puntos.size():
			var a: Vector3 = s.puntos[i]
			var b: Vector3 = s.puntos[(i + 1) % s.puntos.size()]
			var q := a.lerp(b, clampf(Walls.project_t(a, b, from), 0.1, 0.9))
			var d := Walls.length_of(q, from)
			if d < best_d:
				best_d = d
				best = q
		var out := Vector3(from.x - best.x, 0.0, from.z - best.z)
		return best + (out.normalized() if out.length() > 0.01 else Vector3.BACK) * (REACH + 0.3)
	if Walls.is_wall(String(s.tipo)) and s.has("a"):   # un muro (7-dic): al costado, frente al punto del muro más cerca (no a 6 m del medio)
		var q: Vector3 = (s.a as Vector3).lerp(s.b, clampf(Walls.project_t(s.a, s.b, from), 0.08, 0.92))
		var along := Vector3(s.b.x - s.a.x, 0.0, s.b.z - s.a.z).normalized()
		var side := Vector3(-along.z, 0.0, along.x)
		if side.dot(Vector3(from.x - q.x, 0.0, from.z - q.z)) < 0.0: side = -side
		return q + side * (Walls.THICK * 0.5 + REACH)
	var c: Vector3 = s.pos
	var d := Vector3(from.x - c.x, 0.0, from.z - c.z)
	d = d.normalized() if d.length() > 0.01 else Vector3.BACK
	return c + d * (radius_of(s) + REACH)

## Hasta dónde tapa una obra los lugares de pesca (puro): el círculo que contiene su planta con
## el margen de la malla (la media diagonal: un círculo del radio dejaba lugares adentro de las
## paredes en las esquinas, lo encontró el revisor); sin planta (el depósito, con su cerca), 1,5
## veces el radio. El cementerio, del tamaño que se trazó (`s`): su media diagonal y el margen.
static func cover_radius(tipo: String, s: Dictionary = {}) -> float:
	var info: Dictionary = BUILDINGS[tipo]
	if info.get("cementerio", false): return (radius_of(s) if not s.is_empty() else float(info.radio)) + 0.6
	if info.has("solido"):
		return Vector2(float(info.solido[0]) * 0.5 + SOLID_PAD, float(info.solido[1]) * 0.5 + SOLID_PAD).length() + 0.3 + solid_center(info).length()
	return float(info.radio) * 1.5 + 0.6

## ¿Alguna pila del edificio (o el lugar desde donde se usa) cae en el agua? (puro) `s`: {tipo,
## pos, yaw}. La pila del pescador queda a 2,7 m y el control del radio de la obra no la veía.
static func piles_on_water(s: Dictionary, t: TerrainData) -> bool:
	for e in yard_piles(s):
		var c: Vector3 = (e[1] as Transform3D).origin
		var u: Vector3 = e[2]
		if t.is_water(c.x, c.z) or t.is_water(u.x, u.z): return true
	return false

## Las pilas que agrega un edificio terminado: [[kind, xf, uso, techo]] (el uso, adelante de cada
## pila; `techo`: bajo techo, como las del granero, se pudren a HOME_ROT).
static func yard_piles(s: Dictionary) -> Array:
	var out: Array = []
	var b := Basis(Vector3.UP, float(s.yaw))
	if String(s.get("rubro", "")) == "panos":   # el puesto de paños (5.51): abrigos, túnicas y zapatos sobre el mostrador; se toman de adelante
		for k in Marketplace.CLOTHES.size():
			var local := Vector3(-0.7 + 0.7 * k, 0.0, 0.3)
			out.append([Marketplace.CLOTHES[k], Transform3D(b, s.pos + b * local), s.pos + b * (local + Vector3(0.0, 0.0, 1.7)), true])
		return out
	for e in BUILDINGS[s.tipo].get("pilas", []):
		var local: Vector3 = e[1]
		var c: Vector3 = s.pos + b * local
		var face: Vector3 = e[2] if e.size() > 2 else Vector3(0.0, 0.0, 1.0)   # hacia dónde se para el que saca o deja (adelante, si no dice)
		var use: Vector3 = s.pos + b * (local + face * 1.7)
		out.append([e[0], Transform3D(b, c), use, bool(BUILDINGS[s.tipo].get("techo", false))])
	return out

## Dónde está el medio de lo que se recorta de la malla, en coordenadas del edificio (puro): en el
## centro, salvo que diga otra cosa ("solido_c": [x, z]; el mostrador del puesto de mercado, 10·4).
static func solid_center(info: Dictionary) -> Vector3:
	var o = info.get("solido_c", [0.0, 0.0])
	return Vector3(float(o[0]), 0.0, float(o[1]))

## La cerca de un edificio terminado, para recortarla de la malla: atrás, a los costados y el frente
## a los dos lados del hueco por donde se entra (las pilas del depósito, los bueyes del corral).
## Cada tramo es un rectángulo girado como el edificio (NavBuilder.shape_of, "caja") de FENCE_T de
## ancho: más que una celda de la malla (0,5 m), así ningún camino lo atraviesa. Antes eran postes
## de 0,45 m cada 0,9 m y la malla, que los recorta sin el radio del agente, dejaba pasar entre dos:
## los bueyes entraban al corral por la cerca, al lado de la tranquera (sonda_bueyes, 4-dic).
static func fence_obstacles(s: Dictionary) -> Array:
	var info: Dictionary = BUILDINGS[s.tipo]
	if info.get("muro", false):   # la empalizada (7-dic): su caja a lo largo; el portón, nada (la gente pasa por ahí)
		return [] if String(s.tipo) == "porton" or not s.has("a") else [Walls.obstacle(s.a, s.b)]
	if info.get("mercado_area", false):   # el mercado (7-dic; fase 7 de Gemini): una vez abierto cada puesto pone su caja (sin duplicar ni tapar el mostrador)
		if bool(s.get("abierto", false)): return []
		var stall_info: Dictionary = BUILDINGS["puesto"]
		var shx: float = float(stall_info.solido[0]) * 0.5 + SOLID_PAD
		var shz: float = float(stall_info.solido[1]) * 0.5 + SOLID_PAD
		var sc: Vector3 = solid_center(stall_info)
		var out_m: Array = []
		for sl in market_slots(s):
			var syaw := Marketplace.yaw_of(sl[1])
			var c: Vector3 = Vector3(sl[0].x, float(s.pos.y), sl[0].z) + Basis(Vector3.UP, syaw) * sc
			out_m.append([c, Vector2(shx, shz).length(), c, shx, shz, syaw, "caja"])
		return out_m
	if info.has("solido"):   # una casa: su planta, girada como el edificio (NavBuilder.shape_of, "caja")
		var hx: float = float(info.solido[0]) * 0.5 + SOLID_PAD
		var hz: float = float(info.solido[1]) * 0.5 + SOLID_PAD
		var c: Vector3 = s.pos + Basis(Vector3.UP, float(s.yaw)) * solid_center(info)   # el mostrador del puesto va adelante (10·4)
		return [[c, Vector2(hx, hz).length(), c, hx, hz, float(s.yaw), "caja"]]
	if not info.has("ancho"): return [[s.pos, radius_of(s)]]
	var b := Basis(Vector3.UP, float(s.yaw))
	var w: float = float(s.get("ancho", info.ancho)) * 0.5   # el cementerio, del tamaño que se trazó
	var d: float = float(s.get("fondo", info.fondo)) * 0.5
	var t := FENCE_T * 0.5
	var gap: float = info.get("abierto", 0.0) * 0.5
	var out: Array = []
	# [centro en coordenadas del edificio, medio largo en x, medio largo en z]
	var parts: Array = [[Vector3(0, 0, -d), w + t, t], [Vector3(-w, 0, 0), t, d + t], [Vector3(w, 0, 0), t, d + t]]
	var half_front := (w + t - gap) * 0.5
	if half_front > 0.0:
		for sgn in [-1.0, 1.0]: parts.append([Vector3(sgn * (gap + half_front), 0, d), half_front, t])
	for e in parts:
		var c: Vector3 = s.pos + b * (e[0] as Vector3)
		out.append([c, Vector2(float(e[1]), float(e[2])).length(), c, float(e[1]), float(e[2]), float(s.yaw), "caja"])
	return out

## ── Limpiar el lugar (decisión del usuario, 6-dic: como Farthest Frontier) ─────────────────────────
## La obra que el jugador pone a mano marca para talar los árboles y las rocas que caen en su huella y no
## se levanta hasta que no quede ninguno en pie (el acarreo, sí: el material llega mientras tanto). Los
## talan los peones libres, que van a lo marcado (Decider, "cosechar"). Como los caminos (13a): la obra
## anota todo lo que la tapa (`talar`) y lo que marcó ella (`marcados`); si se cancela, desmarca solo lo
## suyo que ninguna otra obra necesita. Las sondas y el jugador emulado siguen poniendo en lugar limpio
## (BuildTool.check sin `clearing`), así las mediciones del año no cambian.
const CLEAR_MARGIN: float = 1.3   ## m alrededor de la planta: la tierra pisada (el decal de SitesView, +2,6 m)
const PILE_CLEAR: float = 1.0     ## m alrededor de cada pila del edificio

## ¿Cae en la huella de una obra de `tipo` puesta en `pos` con `yaw`? (puro): la planta con su margen,
## girada como el edificio, y el lugar de cada pila. `r`: el radio de lo que se prueba (el tronco, la roca).
static func clearing_hit(tipo: String, pos: Vector3, yaw: float, p: Vector3, r: float) -> bool:
	var info: Dictionary = BUILDINGS[tipo]
	if Vector2(p.x - pos.x, p.z - pos.z).length() < float(info.radio) + r: return true   # lo que el chequeo de siempre no dejaba (el revisor: la huella sola era más chica en la cantera)
	var hx := (float(info.get("ancho", info.get("solido", [float(info.radio) * 2.0])[0])) + CLEAR_MARGIN * 2.0) * 0.5
	var hz := (float(info.get("fondo", info.get("solido", [0.0, float(info.radio) * 2.0])[1])) + CLEAR_MARGIN * 2.0) * 0.5
	var back := Basis(Vector3.UP, -yaw)
	for c in [Vector3.ZERO, solid_center(info)]:   # la tierra pisada (centrada) y la planta, corrida si el edificio la corre (solido_c)
		var loc: Vector3 = back * Vector3(p.x - pos.x, 0.0, p.z - pos.z) - c
		if absf(loc.x) < hx + r and absf(loc.z) < hz + r: return true
	for e in info.get("pilas", []):
		var at: Vector3 = pos + Basis(Vector3.UP, yaw) * (e[1] as Vector3)
		if Vector2(p.x - at.x, p.z - at.z).length() < PILE_CLEAR + r: return true
	return false

## Hasta dónde llega la huella de `tipo` desde su centro (puro): para esconder las piedritas de lo picado
## (FellingView; el revisor: con el radio de la planta asomaban en las esquinas y bajo la pila).
static func clearing_radius(tipo: String) -> float:
	var info: Dictionary = BUILDINGS[tipo]
	var hx := (float(info.get("ancho", info.get("solido", [float(info.radio) * 2.0])[0])) + CLEAR_MARGIN * 2.0) * 0.5
	var hz := (float(info.get("fondo", info.get("solido", [0.0, float(info.radio) * 2.0])[1])) + CLEAR_MARGIN * 2.0) * 0.5
	var out := maxf(float(info.radio), Vector2(hx, hz).length() + solid_center(info).length())
	for e in info.get("pilas", []): out = maxf(out, (e[1] as Vector3).length() + PILE_CLEAR)
	return out

## Anota lo que tapa el lugar de la obra (`all`) y lo que marcó ella (`mine`, lo que no estaba marcado).
func set_clearing(id: int, all: Array, mine: Array) -> void:
	var s := get_site(id)
	if s.is_empty(): return
	s["talar"] = all.map(func(x): return int(x))
	s["marcados"] = mine.map(func(x): return int(x))
	changed.emit(id)

## Lo que tapa su lugar y sigue en pie, y de eso lo que nadie marcó (puro): {en_pie, sin_marcar}.
static func clearing_left(s: Dictionary, gone: Dictionary, marked: Dictionary) -> Dictionary:
	var up := 0
	var unmarked := 0
	for t in s.get("talar", []):
		if gone.has(int(t)): continue
		up += 1
		if not marked.has(int(t)): unmarked += 1
	return {"en_pie": up, "sin_marcar": unmarked}

## ¿Está limpio su lugar? (puro; sin `talar`, sí).
static func cleared(s: Dictionary, gone: Dictionary) -> bool:
	for t in s.get("talar", []):
		if not gone.has(int(t)): return false
	return true

## Lo que dice la ficha y el aviso (puro).
static func clearing_text(standing: int, unmarked: int) -> String:
	var what := "un árbol o roca" if standing == 1 else "%d árboles o rocas" % standing
	if unmarked > 0: return "%s en su lugar que nadie marcó para talar: marcalos con el hacha" % ("un árbol o roca" if unmarked == 1 else "%d árboles o rocas" % unmarked)
	return "espera que talen %s de su lugar" % what

## Al cancelar la obra `id`: lo que marcó ella y tapa también a otra obra pasa a ser de esa (si no, al
## cancelar la otra quedaba marcado sin dueño: el revisor). Devuelve lo que no necesita ninguna (los
## caminos pueden adoptarlo después: Roads.adopt_marks; lo que quede, se desmarca).
func release_marks(id: int) -> Array:
	var s := get_site(id)
	if s.is_empty(): return []
	var mine: Array = s.get("marcados", [])
	s["marcados"] = []
	var out := adopt_marks(mine, id)
	return out

## Lo que otro (un camino que se quita, una obra que se cancela) deja de necesitar: la obra a la que
## también tapa lo adopta (queda en sus `marcados`). Devuelve lo que no adoptó nadie.
func adopt_marks(ids: Array, except: int = -1) -> Array:
	var out: Array = []
	for t in ids:
		var who: Dictionary = {}
		for o in sites:
			if int(o.id) != except and String(o.estado) == "obra" and int(t) in o.get("talar", []): who = o
		if who.is_empty():
			out.append(int(t))
		elif not int(t) in who.get("marcados", []):
			who["marcados"] = (who.get("marcados", []) as Array) + [int(t)]
	return out

## Lo que tapa a las obras y sigue en pie (solo las de prioridad alta, con `only_priority`): los peones lo
## talan antes que lo demás que haya marcado (el año emulado del 6-dic: dos chozas puestas con el clic en
## lotes con árboles quedaron 16 días al 0 %, detrás de cada mata de bayas marcada, y la gente se heló en
## las carpas aunque el jugador les había dado prioridad).
func obra_clearing(gone: Dictionary, only_priority: bool = false) -> Array:
	var out: Array = []
	for s in sites:
		if String(s.estado) != "obra" or (only_priority and int(s.get("prioridad", 0)) <= 0): continue
		for t in s.get("talar", []):
			if not gone.has(int(t)): out.append(int(t))
	return out

## Lo que tapa a las casas sin terminar y sigue en pie (los del puesto parado ayudan a limpiarlas, como a
## levantarlas: el revisor; si no, con todos con puesto la choza del bosque no se empezaba nunca).
func house_clearing(gone: Dictionary) -> Array:
	var out: Array = []
	for s in sites:
		if String(s.estado) != "obra" or not BUILDINGS[s.tipo].has("camas"): continue
		for t in s.get("talar", []):
			if not gone.has(int(t)): out.append(int(t))
	return out

## Cuántos trabajan ahora en la obra (para el panel).
func builders_of(id: int) -> int:
	return _builders.get(id, {}).size()

## ¿Por qué una obra no avanza? (puro; "" si avanza o va a avanzar): sin nadie construyéndola ni nada en
## camino, y sin peones libres (los únicos que construyen; los del puesto parado, solo casas mientras alguien
## duerma sin cama). Lo más criticado de Farthest Frontier: cosas que no se hacen sin que se sepa por qué
## (el año emulado del 5-dic: la choza del pescador, puesta el día 5, seguía al 0 % el día 18).
static func stalled_why(done: bool, builders: int, coming: int, free_peons: int, home_helped: bool) -> String:
	if done or builders > 0 or coming > 0 or free_peons > 0 or home_helped: return ""
	return "nadie la construye: no hay peones libres (todos tienen puesto)"

## La obra que lleva días sin avanzar aunque haya peones (puro; "" si no): están con otras obras, más cerca o
## con prioridad (el año del 5-dic: la leñera, puesta el día 4, seguía al 0 % a fin de año, y nadie lo dijo).
const SLOW_OBRA_H: float = 72.0   ## tres días de juego sin que llegue nada ni se trabaje
## `lacking`: un material que le falta y que no queda libre en ninguna pila ("" si no): eso es lo que la frena.
## `standing` / `unmarked`: los árboles o rocas que tapan su lugar y siguen en pie, y de esos los que nadie
## marcó (6-dic: la obra puesta a mano espera a que limpien su lugar).
## `stuck`: de lo que sigue en pie, lo que nadie va a talar ahora (junto a los lobos o el jabalí, o donde no se
## llega): el revisor, el aviso decía "están con otra cosa".
static func slow_why(hours_still: float, free_peons: int, prioritized: bool, lacking: String = "", standing: int = 0, unmarked: int = 0, stuck: int = 0) -> String:
	if hours_still < SLOW_OBRA_H: return ""
	if unmarked > 0: return clearing_text(standing, unmarked)
	if stuck > 0 and stuck >= standing: return clearing_text(standing, 0) + "; nadie va a talarlos: están junto a los lobos o el jabalí, o no se llega"
	if standing > 0: return clearing_text(standing, 0) + ("; los talan los peones libres y no hay ninguno" if free_peons <= 0 else "; los peones libres están con otra cosa")
	if lacking != "": return "le %s %s y no queda en las pilas" % ["faltan" if lacking.ends_with("s") else "falta", lacking]   # "le faltan troncos" (la partida jugada del 10-dic)
	if free_peons <= 0 or prioritized: return ""
	return "los peones están con otras obras; dale prioridad desde su ficha"

## Cuánto viene en camino de `kind` (para el panel).
func incoming(id: int, kind: String) -> int:
	return int(_incoming.get(id, {}).get(kind, 0))

## Dónde se duerme en una casa terminada: la puerta (adelante, +Z del modelo).
static func door_of(s: Dictionary) -> Vector3:
	var info: Dictionary = BUILDINGS.get(s.tipo, {})
	# la casa con patio: la de la cabaña (10-dic); una obra con radio propio (muros, mercado, las pruebas) sigue la regla
	var d: float = float(info.puerta) if info.has("puerta") and not s.has("radio") else radius_of(s) + 0.7
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(0.0, 0.0, d)

## Los cuatro lados a los que se pega un camino (pedido del usuario, 6-dic; puro): el medio de cada
## lado de su planta, girada como el edificio, a 0,7 m del borde como la puerta: [adelante (la puerta),
## un costado, atrás, el otro costado]. Los costados y atrás salen del medio de la planta de verdad
## (`solido_c`: la de la cantera está 2,14 m atrás; el revisor del 6-dic: los costados quedaban corridos
## adelante y el cementerio, a 2-3 m del muro). Nunca adentro de lo que Roads.check ve como la obra (un
## círculo de `radius_of` + CLEAR): ahí ningún camino llega, así que el lado se corre hacia afuera lo justo.
## La gente sigue entrando por la puerta: el camino solo la acerca (RoadRoutes sale en la punta del
## camino y la navegación sigue desde ahí hasta la puerta). Los lados que no sirven (sobre una pila o la
## huerta) los dice `side_open`: acá están los cuatro, así el índice (el `lado` del camino) no cambia.
static func sides_of(s: Dictionary) -> Array:
	var info: Dictionary = BUILDINGS[s.tipo]
	var r := radius_of(s)
	var hx := r
	var hz := r
	var c := Vector3.ZERO
	if info.has("solido"):
		hx = float(info.solido[0]) * 0.5
		hz = float(info.solido[1]) * 0.5
		c = solid_center(info)
	elif info.has("ancho"):
		hx = float(s.get("ancho", info.ancho)) * 0.5   # el cementerio, del tamaño que se trazó
		hz = float(s.get("fondo", info.fondo)) * 0.5
	var reach := r + Roads.CLEAR + SIDE_MARGIN
	var b := Basis(Vector3.UP, float(s.yaw))
	var door := door_of(s)
	# adelante, la puerta; si la puerta queda adentro del círculo (la casa con patio, "puerta"), enfrente del
	# patio, donde estaría la puerta de una obra de ese radio (con el margen de 0,7: la curva del camino que
	# llega justo al círculo se metía y la herramienta decía "pisa una obra"); la gente sigue a pie hasta la puerta
	var front: Vector3 = door if Vector2(door.x - s.pos.x, door.z - s.pos.z).length() >= reach else s.pos + b * Vector3(0.0, 0.0, r + 0.7)
	var out: Array = [front]
	for e in [[Vector3(1.0, 0.0, 0.0), hx], [Vector3(0.0, 0.0, -1.0), hz], [Vector3(-1.0, 0.0, 0.0), hx]]:
		var dir: Vector3 = e[0]
		var along := c.dot(dir)
		var t := float(e[1]) + 0.7
		var rr := r + 0.7 if info.has("puerta") else reach   # la casa con patio: con margen, como el frente (si no, la curva del camino que llega pisa la obra)
		var need := -along + sqrt(maxf(along * along - c.length_squared() + rr * rr, 0.0))   # el t que lo deja justo en el círculo
		out.append(s.pos + b * (c + dir * maxf(t, need)))
	return out

const SIDE_MARGIN: float = 0.05            ## m afuera del círculo de Roads.check, para que el camino que llega al lado no lo pise
const HERB_GARDEN := Vector2(2.6, 2.0)     ## la huerta cercada de la curandera, ancho × fondo (CUR_GARDEN de salmar_curandera.py)

## ¿Se ofrece el lado `k` de `sides_of`? (puro) La puerta, siempre; un costado o atrás no, si cae sobre
## una pila del edificio (a menos de PILE_CLEAR) o sobre la huerta de la curandera (el revisor del 6-dic:
## el costado +X quedaba a 0,3-0,4 m de la pila de la leñera, el saladero, el pescador… y el camino
## salía verde porque Roads.check solo ve el círculo de la obra).
static func side_open(s: Dictionary, k: int) -> bool:
	if k == 0: return true
	var sides := sides_of(s)
	if k < 0 or k >= sides.size(): return false
	var info: Dictionary = BUILDINGS[s.tipo]
	var back := Basis(Vector3.UP, -float(s.yaw))
	var loc: Vector3 = back * (Vector3(sides[k]) - Vector3(s.pos))
	for e in info.get("pilas", []):
		var pile: Vector3 = e[1]
		if Vector2(loc.x - pile.x, loc.z - pile.z).length() < side_pile_clear(): return false
	if info.has("huerta"):
		var g: Vector3 = info.huerta
		if absf(loc.x - g.x) < HERB_GARDEN.x * 0.5 + Roads.CLEAR and absf(loc.z - g.z) < HERB_GARDEN.y * 0.5 + Roads.CLEAR: return false
	return true

## El lado de `sides_of` más cerca de `p`, en planta (puro): 0 adelante, 1 y 3 los costados, 2 atrás.
## Lo que un lado tiene que quedar de una pila (puro): PILE_CLEAR, o que la pila no quede debajo del camino
## que llega (medio ancho del camino y 0,2 m de la pila). El costado 3 de la panadería quedaba a 1,21 m de su
## pila: un camino de 1,3 m de medio ancho la pisaba. No PILE_CLEAR + medio ancho (2,3 m): cerraba los dos
## costados del depósito (a 2,1 y 2,2 m), y el camino que llega no los pisa.
static func side_pile_clear() -> float:
	return maxf(PILE_CLEAR, Roads.HALF + 0.2)

## Solo los que se ofrecen (`side_open`).
static func side_near(s: Dictionary, p: Vector3) -> int:
	var sides := sides_of(s)
	var best := 0
	for k in range(1, sides.size()):
		if not side_open(s, k): continue
		if Vector2(sides[k].x - p.x, sides[k].z - p.z).length() < Vector2(sides[best].x - p.x, sides[best].z - p.z).length(): best = k
	return best

## Lo que quedó entregado en las obras (para la conservación).
func delivered(kind: String) -> int:
	var n := 0
	for s in sites:
		n += int(s.llego.get(kind, 0))
		if s.has("mejora"): n += int(s.mejora.llego.get(kind, 0))   # lo que va llegando para la mejora de una casa (5.23)
	return n

# ── Guardar y cargar (sección "obras") ──────────────────────────────────────

func save_state() -> Dictionary:
	return {"siguiente": next_id, "obras": sites.map(func(s): return {"id": s.id, "tipo": s.tipo, "pos": [s.pos.x, s.pos.y, s.pos.z],
		"giro": s.yaw, "llego": s.llego.duplicate(), "trabajo": s.trabajo, "estado": s.estado, "prioridad": s.get("prioridad", 0),
		"cupo": s.get("cupo", 0), "auto": s.get("auto", true), "zona": ([s.zona_c.x, s.zona_c.y, s.zona_c.z] if s.has("zona_c") else null),
		"lena": snappedf(firewood_of(s), 0.001), "carbon": snappedf(charcoal_of(s), 0.001), "sal": snappedf(salt_in(s), 0.001), "despensa": pantry_of(s).duplicate(), "podre": s.get("podre", {}).duplicate(), "agua": water_of(s), "agua_lago": lake_water_of(s), "meta": int(s.get("meta", -1)), "limite": (s.get("limite", {}) as Dictionary).duplicate(), "parado": stopped(s), "columnas": int(s.get("columnas", 0)), "filas": int(s.get("filas", 0)), "tumbas": (s.get("tumbas", {}) as Dictionary).duplicate(), "cuerpos": int(s.get("cuerpos", 0)), "jabali": bool(s.get("jabali", false)), "replantar": bool(s.get("replantar", false)), "suena": bool(s.get("suena", false)), "tocada": bool(s.get("tocada", false)), "tocador": int(s.get("tocador", -1)), "suena_desde": snappedf(float(s.get("suena_desde", -1.0)), 0.001), "agua_tinas": int(s.get("agua_tinas", 0)), "combustible": int(s.get("combustible", 0)), "yac": int(s.get("yac", -1)), "animales": Livestock.count(s), "producto": snappedf(float(s.get("producto", 0.0)), 0.001), "comedero": snappedf(float(s.get("comedero", 0.0)), 0.001), "hambre": snappedf(float(s.get("hambre", 0.0)), 0.001), "carga": int(s.get("carga", 0)), "arde_hasta": snappedf(float(s.get("arde_hasta", -1.0)), 0.001), "abierta": bool(s.get("abierta", false)),
		"nivel": level_of(s), "mejora": (s.mejora as Dictionary).duplicate(true) if s.has("mejora") else null, "comidas": (s.get("comidas", {}) as Dictionary).duplicate(), "sin_lena": (s.get("sin_lena", []) as Array).duplicate(), "aviso_nivel": int(s.get("aviso_nivel", 0)), "no_guarda": (s.get("no_guarda", []) as Array).duplicate(),
		"talar": (s.get("talar", []) as Array).duplicate(), "marcados": (s.get("marcados", []) as Array).duplicate(),
		"a": ([s.a.x, s.a.y, s.a.z] if s.has("a") else null), "b": ([s.b.x, s.b.y, s.b.z] if s.has("b") else null), "traza": int(s.get("traza", 0)),
		"puntos": ((s.puntos as Array).map(func(q): return [q.x, q.y, q.z]) if s.has("puntos") else null),
		"abierto": bool(s.get("abierto", false)), "mercado_de": int(s.get("mercado_de", -1)), "rubro": String(s.get("rubro", "")), "lugar": int(s.get("lugar", -1)),
		"cambia_a": String(s.get("cambia_a", "")), "cambia_dia": int(s.get("cambia_dia", -1)), "ocioso": int(s.get("ocioso", 0)), "no_cambia_hasta": int(s.get("no_cambia_hasta", -1)),
		"receta": String(s.get("receta", "")),
		"colgado": int(s.get("colgado", 0)), "secado": snappedf(float(s.get("secado", 0.0)), 0.001), "dano": snappedf(float(s.get("dano", 0.0)), 0.001),   # el secadero (10-dic)
		"atrapado": snappedf(float(s.get("atrapado", 0.0)), 0.001), "desde": snappedf(float(s.get("desde", -1.0)), 0.01), "uso": int(s.get("uso", 0)), "podridas": int(s.get("podridas", 0)),   # la nasa (10-dic)
		"demoler": (snappedf(float(s.demoler), 0.01) if s.has("demoler") else null),   # y cuándo se terminó (12-dic, BuildingAge):
		"lista_dia": (snappedf(float(s.lista_dia), 0.01) if s.has("lista_dia") else null)}), "quemado": snappedf(burned, 0.001), "carbon_quemado": snappedf(burned_charcoal, 0.001), "yacimientos": deposits.save(), "trazos": _wall_trace}

func load_state(d: Dictionary) -> void:
	sites.clear()
	_by_id.clear()
	_incoming.clear()
	_haulers.clear()
	barrows.clear()
	_firewood_coming.clear()
	_heat_coming.clear()
	_firewood_carriers.clear()
	_rakers.clear()
	_food_coming.clear()
	_food_carriers.clear()
	_pantry_held.clear()
	_water_held.clear()
	_water_coming.clear()
	_water_carriers.clear()
	_granary_carriers.clear()
	_builders.clear()
	_building.clear()
	_blocked.clear()
	next_id = maxi(SaveGame.whole(d, "siguiente", 1), 1)
	burned = maxf(SaveGame.num(d, "quemado", 0.0), 0.0)
	burned_charcoal = maxf(SaveGame.num(d, "carbon_quemado", 0.0), 0.0)
	_wall_trace = maxi(SaveGame.whole(d, "trazos", 0), 0)
	if d.has("yacimientos"): deposits.load_from(d.yacimientos)   # las viejas no lo tienen: quedan las vetas de la semilla, enteras
	for sd in d.get("obras", []):
		if not sd is Dictionary or not BUILDINGS.has(SaveGame.text(sd, "tipo")): continue
		var p = sd.get("pos")
		if not (p is Array and p.size() == 3): continue
		var tipo := SaveGame.text(sd, "tipo")
		var inst := {}   # el cementerio (11.5·4b): lo que depende de su tamaño sale de columnas × filas
		if bool(BUILDINGS[tipo].get("muro", false)):   # la empalizada y el portón (7-dic): de sus puntas
			var pa = sd.get("a")
			var pb = sd.get("b")
			if not (pa is Array and pa.size() == 3 and pb is Array and pb.size() == 3): continue
			var wa := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
			var wb := Vector3(float(pb[0]), float(pb[1]), float(pb[2]))
			if Walls.length_of(wa, wb) < 0.5: continue
			inst = Walls.spec(tipo, wa, wb)
			inst["traza"] = maxi(SaveGame.whole(sd, "traza", 0), 0)
		elif bool(BUILDINGS[tipo].get("mercado_area", false)):   # el mercado (7-dic): de su forma
			var raw = sd.get("puntos")
			if not raw is Array: continue
			var poly: Array = []
			for q in raw: if q is Array and q.size() == 3: poly.append(Vector3(float(q[0]), float(q[1]), float(q[2])))
			if Marketplace.shape_why(poly) != "": continue
			inst = market_spec(poly)
		elif bool(BUILDINGS[tipo].get("cementerio", false)):
			inst = Cemetery.spec(clampi(SaveGame.whole(sd, "columnas", Cemetery.COLS.x), Cemetery.COLS.x, Cemetery.COLS.y), clampi(SaveGame.whole(sd, "filas", Cemetery.ROWS.x), Cemetery.ROWS.x, Cemetery.ROWS.y))
		var pide: Dictionary = inst.get("pide", BUILDINGS[tipo].pide)
		var cap := pide.duplicate()   # lo que puede tener adentro: lo que pidió la obra y, la casa, lo de cada mejora que ya terminó (5.23; el revisor: se perdía al cargar)
		if tipo == "choza":
			for n in range(HouseLevels.FIRST_LEVEL + 1, clampi(SaveGame.whole(sd, "nivel", 1), HouseLevels.FIRST_LEVEL, HouseLevels.LAST_LEVEL) + 1):
				var c := HouseLevels.upgrade_cost(n)
				for k in c: cap[k] = int(cap.get(k, 0)) + int(c[k])
		elif tipo == TownHall.TIPO:   # el ayuntamiento (8-dic): lo de cada mejora terminada también queda adentro
			for n in range(2, clampi(SaveGame.whole(sd, "nivel", 1), 1, TownHall.MAX_LEVEL) + 1):
				var c := TownHall.upgrade_cost(n)
				for k in c: cap[k] = int(cap.get(k, 0)) + int(c[k])
		elif Storage.UPGRADE_COST.has(tipo) and SaveGame.whole(sd, "nivel", 1) >= 2:   # el granero o el almacén grande (la tanda de almacenes): su material también
			var sc: Dictionary = Storage.UPGRADE_COST[tipo]
			for k in sc: cap[k] = int(cap.get(k, 0)) + int(sc[k])
		var llego := {}
		var l = sd.get("llego", {})
		if l is Dictionary:
			for k in l:
				if cap.has(k): llego[k] = clampi(int(l[k]), 0, int(cap[k]))
		var id := SaveGame.whole(sd, "id", next_id)
		var loaded_s := {"id": id, "tipo": tipo, "pos": Vector3(float(p[0]), float(p[1]), float(p[2])), "yaw": SaveGame.num(sd, "giro"),
			"llego": llego, "trabajo": clampf(SaveGame.num(sd, "trabajo"), 0.0, float(inst.get("obra_trabajo", BUILDINGS[tipo].trabajo))),
			"estado": "lista" if SaveGame.text(sd, "estado") == "lista" else "obra", "prioridad": clampi(SaveGame.whole(sd, "prioridad", 0), 0, 1),
			"cupo": clampi(SaveGame.whole(sd, "cupo", 0), 0, int(BUILDINGS[tipo].get("puestos", 0))), "auto": sd.get("auto", true) != false}
		# Cuándo se terminó (12-dic, BuildingAge). Una partida de antes no lo tiene: como si fuera del primer día, tan vieja
		# como la aldea (con el día de hoy, todas se verían recién hechas al cargar)
		if loaded_s.estado == "lista": loaded_s["lista_dia"] = SaveGame.num(sd, "lista_dia", 1.0)
		sites.append(loaded_s)
		_by_id[id] = loaded_s
		sites[sites.size() - 1]["lena"] = clampf(SaveGame.num(sd, "lena", 0.0), 0.0, firewood_cap(tipo))
		var coal := clampf(SaveGame.num(sd, "carbon", 0.0), 0.0, maxf(firewood_cap(tipo) - float(sites[sites.size() - 1].lena), 0.0))   # 7-dic; las viejas no lo tienen
		if coal > 0.0: sites[sites.size() - 1]["carbon"] = coal
		if SaveGame.whole(sd, "yac", -1) >= 0 and Deposits.kind_of(tipo) != "": sites[sites.size() - 1]["yac"] = SaveGame.whole(sd, "yac", -1)   # su yacimiento (7-dic)
		if Livestock.is_pen(tipo):   # los corrales (7-dic): cuántos animales quedan, lo que dieron sin recoger, el comedero y el hambre
			var sp := Livestock.info(tipo)
			sites[sites.size() - 1]["animales"] = clampi(SaveGame.whole(sd, "animales", Livestock.initial_flock(tipo)), 0, 999)
			sites[sites.size() - 1]["producto"] = clampf(SaveGame.num(sd, "producto", 0.0), 0.0, float(int(sp.lote) * Livestock.PRODUCT_CAP))
			sites[sites.size() - 1]["comedero"] = maxf(SaveGame.num(sd, "comedero", 0.0), 0.0)
			sites[sites.size() - 1]["hambre"] = clampf(SaveGame.num(sd, "hambre", 0.0), 0.0, Livestock.STARVE_DAYS)
		if bool(BUILDINGS[tipo].get("nasa", false)):   # la nasa (10-dic, Traps): lo de adentro, desde cuándo, cuánto se gastó
			if SaveGame.num(sd, "atrapado", 0.0) > 0.0: sites[sites.size() - 1]["atrapado"] = clampf(SaveGame.num(sd, "atrapado", 0.0), 0.0, 999.0)
			if SaveGame.num(sd, "desde", -1.0) >= 0.0: sites[sites.size() - 1]["desde"] = SaveGame.num(sd, "desde", -1.0)
			if SaveGame.whole(sd, "uso", 0) > 0: sites[sites.size() - 1]["uso"] = clampi(SaveGame.whole(sd, "uso", 0), 0, Traps.LIFE)
			if SaveGame.whole(sd, "podridas", 0) > 0: sites[sites.size() - 1]["podridas"] = clampi(SaveGame.whole(sd, "podridas", 0), 0, 99999)
		if bool(BUILDINGS[tipo].get("secadero", false)):   # el secadero (10-dic, Drying): lo colgado, cuánto se secó y cuánto se arruinó
			sites[sites.size() - 1]["colgado"] = clampi(SaveGame.whole(sd, "colgado", 0), 0, Drying.LOAD)
			if SaveGame.num(sd, "secado", 0.0) > 0.0: sites[sites.size() - 1]["secado"] = clampf(SaveGame.num(sd, "secado", 0.0), 0.0, 1.0)
			if SaveGame.num(sd, "dano", 0.0) > 0.0: sites[sites.size() - 1]["dano"] = clampf(SaveGame.num(sd, "dano", 0.0), 0.0, 1.0)
		if bool(BUILDINGS[tipo].get("carbonera", false)):   # la carbonera (7-dic): la leña apilada, hasta cuándo arde y si quedó abierta
			sites[sites.size() - 1]["carga"] = clampi(SaveGame.whole(sd, "carga", 0), 0, Charcoal.LOAD)
			if SaveGame.num(sd, "arde_hasta", -1.0) >= 0.0 and int(sites[sites.size() - 1].carga) > 0: sites[sites.size() - 1]["arde_hasta"] = SaveGame.num(sd, "arde_hasta")
			if sd.get("abierta", false) == true: sites[sites.size() - 1]["abierta"] = true
		if tipo == "mercado" and sd.get("abierto", false) == true: sites[sites.size() - 1]["abierto"] = true   # el mercado por área (5.51)
		if tipo == "puesto" and SaveGame.whole(sd, "mercado_de", -1) >= 0 and Marketplace.RUBROS.has(SaveGame.text(sd, "rubro")):   # y sus puestos
			sites[sites.size() - 1]["mercado_de"] = SaveGame.whole(sd, "mercado_de", -1)
			sites[sites.size() - 1]["rubro"] = SaveGame.text(sd, "rubro")
			sites[sites.size() - 1]["lugar"] = SaveGame.whole(sd, "lugar", 0)
			sites[sites.size() - 1]["pide"] = {}   # sin costo propio (la madera la pagó el área)
			sites[sites.size() - 1]["ocioso"] = maxi(SaveGame.whole(sd, "ocioso", 0), 0)   # el reacomodo (el revisor: se perdía a mitad del día)
			if SaveGame.whole(sd, "no_cambia_hasta", -1) >= 0: sites[sites.size() - 1]["no_cambia_hasta"] = SaveGame.whole(sd, "no_cambia_hasta", -1)
			if Marketplace.RUBROS.has(SaveGame.text(sd, "cambia_a")) and SaveGame.text(sd, "cambia_a") != SaveGame.text(sd, "rubro"):
				sites[sites.size() - 1]["cambia_a"] = SaveGame.text(sd, "cambia_a")
				sites[sites.size() - 1]["cambia_dia"] = SaveGame.whole(sd, "cambia_dia", 0)
		for key in ["talar", "marcados"]:   # lo que tapa su lugar y lo que marcó ella (6-dic)
			var ids = sd.get(key, [])
			if ids is Array and not (ids as Array).is_empty(): sites[sites.size() - 1][key] = (ids as Array).map(func(x): return int(x))
		for k in inst: sites[sites.size() - 1][k] = inst[k]
		if bool(BUILDINGS[tipo].get("cementerio", false)):   # las tumbas: lugar → muerto (los lugares fuera de la grilla, no)
			var graves := {}
			var t = sd.get("tumbas", {})
			if t is Dictionary:
				for k in t:
					var i := int(str(k).to_int())
					if i >= 0 and i < Cemetery.capacity(int(inst.columnas), int(inst.filas)): graves[i] = int(t[k])
			sites[sites.size() - 1]["tumbas"] = graves
		if bool(BUILDINGS[tipo].get("fosa", false)): sites[sites.size() - 1]["cuerpos"] = clampi(SaveGame.whole(sd, "cuerpos", 0), 0, FOSA_CAP)
		if bool(BUILDINGS[tipo].get("caza", false)) and sd.get("jabali", false) == true: sites[sites.size() - 1]["jabali"] = true   # caza jabalíes (12c-2)
		if can_replant(tipo) and sd.get("replantar", false) == true: sites[sites.size() - 1]["replantar"] = true   # replanta su zona
		if SaveGame.text(sd, "receta") in Crafts.choices(tipo): sites[sites.size() - 1]["receta"] = SaveGame.text(sd, "receta")   # la receta elegida (10-dic); "" o una que ya no existe: automático
		if bool(BUILDINGS[tipo].get("curte", false)): sites[sites.size() - 1]["agua_tinas"] = clampi(SaveGame.whole(sd, "agua_tinas", 0), 0, Clothing.WATER_CAP)   # el agua de las tinas (12e)
		if Crafts.needs_fuel(Crafts.recipe(tipo)): sites[sites.size() - 1]["combustible"] = clampi(SaveGame.whole(sd, "combustible", 0), 0, Crafts.FUEL_CAP)   # la leña del horno (5.23)
		if tipo == TownHall.TIPO:   # el ayuntamiento (8-dic): su nivel y la mejora en curso
			var th: Dictionary = sites[sites.size() - 1]
			th["nivel"] = clampi(SaveGame.whole(sd, "nivel", 1), 1, TownHall.MAX_LEVEL)
			var tmj = sd.get("mejora", null)
			var t_up := SaveGame.whole(tmj, "nivel", 0) if tmj is Dictionary else 0
			if th.estado == "lista" and t_up == int(th.nivel) + 1 and t_up <= TownHall.MAX_LEVEL:
				var tcost := TownHall.upgrade_cost(t_up)
				var tgot := {}
				var traw = tmj.get("llego", {})
				if traw is Dictionary:
					for k in traw:
						if tcost.has(String(k)): tgot[String(k)] = clampi(int(traw[k]), 0, int(tcost[String(k)]))
				th["mejora"] = {"nivel": t_up, "llego": tgot, "trabajo": clampf(SaveGame.num(tmj, "trabajo"), 0.0, TownHall.upgrade_seconds(t_up))}
		if BUILDINGS[tipo].has("almacena"):   # lo que el jugador apagó en la ficha (la tanda de almacenes): solo lo de su lista
			var offs = sd.get("no_guarda", [])
			if offs is Array:
				var kept: Array = []
				for k in offs:
					if String(k) in (BUILDINGS[tipo].almacena as Array) and not (String(k) in kept): kept.append(String(k))
				if not kept.is_empty(): sites[sites.size() - 1]["no_guarda"] = kept
		if Storage.UPGRADE_COST.has(tipo):   # el granero y el almacén grandes (la tanda de almacenes): su nivel y la mejora en curso
			var st: Dictionary = sites[sites.size() - 1]
			if st.estado == "lista" and SaveGame.whole(sd, "nivel", 1) >= 2: st["nivel"] = 2
			var smj = sd.get("mejora", null)
			if st.estado == "lista" and not st.has("nivel") and smj is Dictionary and SaveGame.whole(smj, "nivel", 0) == 2:
				var scost: Dictionary = Storage.UPGRADE_COST[tipo]
				var sgot := {}
				var sraw = smj.get("llego", {})
				if sraw is Dictionary:
					for k in sraw:
						if scost.has(String(k)): sgot[String(k)] = clampi(int(sraw[k]), 0, int(scost[String(k)]))
				st["mejora"] = {"nivel": 2, "llego": sgot, "trabajo": clampf(SaveGame.num(smj, "trabajo"), 0.0, Storage.UPGRADE_SECONDS)}
		if tipo == "choza":   # la casa que crece (5.23): su nivel, la mejora en curso y lo que comió y la leña que le faltó (los requisitos)
			var ss: Dictionary = sites[sites.size() - 1]
			ss["nivel"] = clampi(SaveGame.whole(sd, "nivel", 1), HouseLevels.FIRST_LEVEL, HouseLevels.LAST_LEVEL)
			var mj = sd.get("mejora", null)
			ss["aviso_nivel"] = clampi(SaveGame.whole(sd, "aviso_nivel", 0), 0, HouseLevels.LAST_LEVEL)   # el aviso de "puede crecer" no se repite al cargar
			var up_lvl := SaveGame.whole(mj, "nivel", 0) if mj is Dictionary else 0
			if ss.estado == "lista" and HouseLevels.valid(up_lvl) and up_lvl == HouseLevels.next_level(int(ss.nivel)):   # solo sobre una casa terminada (el revisor)
				var cost := HouseLevels.upgrade_cost(up_lvl)
				var got := {}
				var raw_got = mj.get("llego", {})
				if raw_got is Dictionary:
					for k in raw_got:
						if cost.has(String(k)): got[String(k)] = clampi(int(raw_got[k]), 0, int(cost[String(k)]))
				ss["mejora"] = {"nivel": up_lvl, "llego": got, "trabajo": clampf(SaveGame.num(mj, "trabajo"), 0.0, HouseLevels.upgrade_seconds(up_lvl))}
			var meals = sd.get("comidas", {})
			if meals is Dictionary:
				var mm := {}
				for k in meals: mm[String(k)] = SaveGame.num(meals, String(k))
				ss["comidas"] = mm
			var cold = sd.get("sin_lena", [])
			if cold is Array: ss["sin_lena"] = cold.map(func(x): return int(x))
		if bool(BUILDINGS[tipo].get("campana", false)) and sd.get("suena", false) == true:   # la campana sonando (12c-3): ya tocada, nadie la vuelve a tocar al cargar
			sites[sites.size() - 1]["suena"] = true
			sites[sites.size() - 1]["tocada"] = sd.get("tocada", false) == true
			# El que corría a la soga o la tocaba (fase 4 de Gemini, 8-dic): sin él, al cargar mandaban a otro o le
			# reiniciaban los 14 s. PeopleSim lo suelta si su plan cargado ya no toca la campana. Y desde cuándo suena.
			if sd.get("tocada", false) != true: sites[sites.size() - 1]["tocador"] = SaveGame.whole(sd, "tocador", -1)
			var since := SaveGame.num(sd, "suena_desde", -1.0)
			if since >= 0.0: sites[sites.size() - 1]["suena_desde"] = since
		var goal := SaveGame.whole(sd, "meta", -1)   # la meta de la leñera (paso 11); -1: la sugerida
		if goal >= 0: sites[sites.size() - 1]["meta"] = clampi(goal, 0, PeopleBalance.FIREWOOD_GOAL_MAX)
		var lim = sd.get("limite", {})   # la meta de un edificio que produce (10·1)
		if lim is Dictionary and not (lim as Dictionary).is_empty() and Limits.has_limit(tipo):
			var dflt: Array = Limits.DEFAULT.get(tipo, [40, 20])   # lo sugerido de cada edificio si falta (el revisor)
			var pair := Limits.clamp_pair(SaveGame.whole(lim, "tope", int(dflt[0])), SaveGame.whole(lim, "minimo", int(dflt[1])))
			sites[sites.size() - 1]["limite"] = {"on": lim.get("on", false) == true, "tope": int(pair[0]), "minimo": int(pair[1])}
			if sd.get("parado", false) == true and lim.get("on", false) == true: sites[sites.size() - 1]["parado"] = true
		sites[sites.size() - 1]["sal"] = clampf(SaveGame.num(sd, "sal", 0.0), 0.0, PeopleBalance.SALT_CAP)
		var store: bool = BUILDINGS[tipo].has("camas") or bool(BUILDINGS[tipo].get("mercado", false))   # las casas y el puesto de mercado (10·4)
		if store:
			sites[sites.size() - 1]["agua"] = clampi(SaveGame.whole(sd, "agua", 0), 0, water_room_of(sites[sites.size() - 1], PeopleBalance.STOCK_UP_SEASON))   # con lo guardado para el invierno (5.30)
			sites[sites.size() - 1]["agua_lago"] = clampi(SaveGame.whole(sd, "agua_lago", 0), 0, int(sites[sites.size() - 1]["agua"]))
		var pantry = sd.get("despensa", {})
		if pantry is Dictionary and store:
			var food := {}
			var room := food_room_of(sites[sites.size() - 1], PeopleBalance.STOCK_UP_SEASON)   # la casa, por su nivel (el nivel ya está puesto: el revisor), con lo guardado para el invierno (5.30)
			for k in pantry:
				if not PeopleBalance.FOODS.has(k): continue
				var n := clampi(int(pantry[k]), 0, room)
				if n > 0:
					food[k] = n
					room -= n
			sites[sites.size() - 1]["despensa"] = food
			var acc = sd.get("podre", {})
			if acc is Dictionary:
				var a := {}
				for k in acc:
					if food.has(k): a[k] = clampf(float(acc[k]), 0.0, 0.999)
				sites[sites.size() - 1]["podre"] = a
		var dm = sd.get("demoler")   # a medio desarmar (8-dic): solo una terminada que se puede demoler
		if (dm is float or dm is int) and demolish_why_not(sites[sites.size() - 1]) == "": sites[sites.size() - 1]["demoler"] = clampf(float(dm), 0.0, demolish_work(sites[sites.size() - 1]))
		var zc = sd.get("zona")
		if zc is Array and zc.size() == 3 and BUILDINGS[tipo].has("zona"): sites[sites.size() - 1]["zona_c"] = Vector3(float(zc[0]), float(zc[1]), float(zc[2]))
		next_id = maxi(next_id, id + 1)
	for s in sites: changed.emit(s.id)
