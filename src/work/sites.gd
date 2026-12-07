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
		## sus pilas, adentro del corral (local: +Z es el frente abierto), y la cerca (atrás y a los
		## costados: 5,4 × 4,2 m) para recortarla de la malla
		"pilas": [["madera", Vector3(-1.3, 0.0, -0.6)], ["piedra", Vector3(1.4, 0.0, -0.6)]], "ancho": 5.4, "fondo": 4.2, "abierto": 2.1},
	## La choza: la primera casa, de troncos con techo de paja (tools/blender/salmar_obras.py,
	## según la referencia del usuario). Duermen ahí hasta `camas` personas en vez de en las
	## carpas. Mientras se levanta se ve su armazón con la escalera.
	## `solido`: las paredes (ancho × fondo, m) que se recortan de la malla al terminarla; el
	## círculo de 2,4 m dejaba afuera las esquinas de una casa de 5,6 × 4,5 m y se pasaba por ellas.
	"choza": {"nombre": "choza", "fem": true, "pide": {"madera": 6}, "trabajo": 90.0, "radio": 2.4, "constructores": 3, "camas": 4, "armazon": "armazon_choza",
		"solido": [5.5, 4.4]},
	## Los primeros oficios (paso 9.3), como la Woodcutter's Lodge y la Forager Shack de Farthest
	## Frontier: `puestos` (el máximo de trabajadores), `oficio` (cómo se llama el que trabaja: él y ella),
	## `zona` (el radio en m donde trabajan: no salen de ahí), `cosecha` (qué juntan: un tipo de
	## Harvest) y su pila al costado, donde dejan lo que juntan.
	"lenador": {"nombre": "cabaña del leñador", "fem": true, "pide": {"madera": 5}, "trabajo": 70.0, "radio": 2.2, "constructores": 3,
		"puestos": 2, "oficio": ["leñador", "leñadora"], "oficios": "leñadores", "zona": 24.0, "cosecha": "arbol",
		"pilas": [["madera", Vector3(3.0, 0.0, -0.4)]], "solido": [3.6, 3.0]},
	"recolectora": {"nombre": "choza de la recolectora", "fem": true, "pide": {"madera": 3}, "trabajo": 45.0, "radio": 1.9, "constructores": 2,
		"puestos": 2, "oficio": ["recolector", "recolectora"], "oficios": "recolectores", "zona": 30.0, "cosecha": "bayas",
		"pilas": [["bayas", Vector3(2.6, 0.0, -0.3)]], "solido": [3.0, 3.0]},
	## La cabaña del cazador (paso 12b; docs/referencias/fase12/caza_1_cazador.jpg): el cazador sale a su
	## zona, caza un ciervo de un manchón que esté por encima del límite (Hunting.LIMIT), lo trae al hombro
	## y lo carnea en la mesa (`mesa`): la carne a su pila y la piel apilada. `caza`: su oficio no cosecha
	## nodos fijos, la presa se mueve (WildlifeRun).
	"cazador": {"nombre": "cabaña del cazador", "fem": true, "pide": {"madera": 8}, "trabajo": 55.0, "radio": 2.6, "constructores": 2,
		"puestos": 1, "oficio": ["cazador", "cazadora"], "oficios": "cazadores", "zona": 55.0, "caza": true, "mesa": Vector3(2.25, 0.0, 1.45),
		"pilas": [["carne", Vector3(-2.55, 0.0, 0.55)], ["piel", Vector3(3.75, 0.0, 3.0)]], "solido": [3.3, 3.7], "armazon": "armazon_cazador"},   # tools/blender/salmar_caza.py: la mesa bajo el alero (a la derecha), el secadero adelante; bajo el alero se camina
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
		"puestos": 2, "oficio": ["cantero", "cantera"], "oficios": "canteros", "rocas": true, "mesa": Vector3(-0.6, 0.0, -0.17),
		"taller": {"de": "", "a": "piedra", "n_a": 1, "s": 30.0, "que": "corta un bloque de piedra"},
		"pilas": [["piedra", Vector3(4.5, 0.0, 0.7)]], "solido": [6.02, 3.73], "solido_c": [0.01, -2.14], "armazon": "armazon_cantera"},
	"barrero": {"nombre": "barrero", "fem": false, "pide": {"madera": 2}, "trabajo": 30.0, "radio": 3.0, "constructores": 2,
		"puestos": 1, "oficio": ["barrero", "barrera"], "oficios": "barreros", "orilla": true, "mesa": Vector3(0.15, 0.0, 1.17),
		"taller": {"de": "", "a": "arcilla", "n_a": 2, "s": 25.0, "que": "saca arcilla del pozo", "herramienta": "pala"},
		"pilas": [["arcilla", Vector3(2.7, 0.0, -0.3)]], "solido": [3.23, 3.54], "solido_c": [-0.13, -0.73], "armazon": "armazon_barrero"},
	"saladero": {"nombre": "saladero", "fem": false, "pide": {"madera": 4}, "trabajo": 55.0, "radio": 2.3, "constructores": 2,
		"puestos": 1, "oficio": ["saladero", "saladera"], "oficios": "saladeros",
		"sala": {"de": "pescado_fresco", "a": "pescado", "con": "sal"}, "mesa": Vector3(-0.7, 0.0, 2.0),
		"pilas": [["pescado", Vector3(2.8, 0.0, -0.2)]], "solido": [3.6, 2.8]},
	## El pozo (10c, como el de Manor Lords): donde hay agua dulce debajo (`well_why_not`); terminado,
	## toman y llenan el balde ahí como en el pozo viejo del campamento (`water_points`).
	"pozo": {"nombre": "pozo", "fem": false, "pide": {"piedra": 4, "madera": 1}, "trabajo": 50.0, "radio": 1.3, "constructores": 2,
		"pozo": true, "modelo": "pozo_aldea", "armazon": "armazon_pozo"},   # el del barrio, no el viejo del campamento (docs/referencias/fase10)
	## El granero (10c): una pila por cada comida que dura, adelante; los peones lo llenan desde el
	## campamento (Granary) y los vecinos llenan ahí su despensa. Bajo techo (`techo` en sus pilas).
	"granero": {"nombre": "granero", "fem": false, "pide": {"madera": 6, "piedra": 2}, "trabajo": 80.0, "radio": 2.3, "constructores": 3,
		"granero": true, "techo": true, "armazon": "armazon_granero",
		"pilas": [["galleta", Vector3(-2.7, 0.0, 2.7)], ["pescado", Vector3(-1.35, 0.0, 2.7)], ["queso", Vector3(1.35, 0.0, 2.7)], ["manzanas", Vector3(2.7, 0.0, 2.7)]],   # de a dos, con la escalerita en el medio
		"solido": [3.6, 3.0]},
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
var next_id: int = 1
var _incoming := {}                ## id → {kind: n} reservado en camino
var _haulers := {}                 ## persona → [id, kind, n]
var barrows := Barrows.new()       ## las carretillas del depósito y el granero (10·2): quién tiene cada una
var _builders := {}                ## id → {persona: true}
var _building := {}                ## persona → id
var _blocked := {}                 ## id → hora de juego (día × 24 + hora) hasta la que no se llega
var burned: float = 0.0            ## la leña quemada en las casas desde el arranque (la conservación)
var _firewood_coming := {}         ## casa → atados que vienen en camino (11a: que no salgan todos los vecinos a la vez)
var _firewood_carriers := {}       ## persona → [casa, atados]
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
## Cuántos duermen sin casa (lo pone PeopleSim): las casas que se levantan para ellos cuentan para la
## leña del invierno (paso 11).
var homeless := 0

signal out_of_firewood(id: int)    ## una casa se quedó sin leña (para avisar)
signal limit_changed(id: int, stopped: bool, have: float)   ## un edificio paró o volvió por su meta (10·1, para avisar)

func get_site(id: int) -> Dictionary:
	for s in sites:
		if s.id == id: return s
	return {}

## El jugador pone una obra. Devuelve su id.
func place(tipo: String, pos: Vector3, yaw: float = 0.0) -> int:
	if not BUILDINGS.has(tipo): return -1
	var id := next_id
	next_id += 1
	sites.append({"id": id, "tipo": tipo, "pos": pos, "yaw": yaw, "llego": {}, "trabajo": 0.0, "estado": "obra", "prioridad": 0,
		"cupo": 0, "auto": true})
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

## La leña de una casa (paso 11a): cuánta tiene (0 si no es casa).
static func firewood_of(s: Dictionary) -> float:
	return float(s.get("lena", 0.0))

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
	if not on: s["tocando"] = false
	changed.emit(id)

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
	var n := float(stocks.amount("leña")) if stocks else 0.0
	for s in sites:
		if is_store(s): n += firewood_of(s)   # también la del puesto de mercado (10·4): va para las casas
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
	var s := get_site(id)
	if not is_store(s) or n <= 0: return 0
	var room := int(floor(firewood_cap(String(s.tipo)) - firewood_of(s)))
	var put := clampi(n, 0, maxi(room, 0))
	s["lena"] = firewood_of(s) + put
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
		var had := firewood_of(s)
		if had <= 0.0:   # hacía falta prender y no había: el día queda anotado (la casa que crece, 5.23)
			if day >= 0: note_cold(s, day)
			continue
		var used: float = minf(had, rate)
		s["lena"] = had - used
		burned += used
		if s.lena <= 0.0001:
			s["lena"] = 0.0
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
func expect_firewood(home: int, n: int, who: int) -> void:
	release(who)
	_firewood_coming[home] = int(_firewood_coming.get(home, 0)) + n
	_firewood_carriers[who] = [home, n]

## Los atados que vienen en camino a una casa.
func firewood_coming(home: int) -> int:
	return int(_firewood_coming.get(home, 0))

## ¿Vive alguien en esta casa? (si no se sabe, sí)
func lived(id: int) -> bool:
	return not (occupied is Dictionary) or (occupied as Dictionary).has(id)

## Cuántos días alcanza la leña de una casa con ese aire (INF si no quema).
static func firewood_days(s: Dictionary, air_c: float) -> float:
	var r := Climate.burn_rate(air_c) * 24.0
	return INF if r <= 0.0 else firewood_of(s) / r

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
	var put := clampi(n, 0, maxi(food_cap_of(s) - pantry_total(s), 0))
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
func take_food(id: int, kind: String, who: int) -> bool:
	_pantry_held.erase(who)
	var s := get_site(id)
	var d: Dictionary = pantry_of(s).duplicate()
	if s.is_empty() or int(d.get(kind, 0)) <= 0: return false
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
	for s in sites: n += pantry_total(s)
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
	var put := clampi(n, 0, maxi(water_cap(String(s.tipo)) - water_of(s), 0))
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
	_water_held.erase(who)
	var s := get_site(id)
	if s.is_empty() or water_of(s) <= 0: return -1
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

## Se empieza a cavar la tumba `plot` para `dead` (11.5·4c): el lugar queda tomado y se ve la fosa
## abierta (CemeteryView, mientras el muerto no esté enterrado). false si el lugar ya era de otro.
func open_grave(id: int, plot: int, dead: int) -> bool:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].get("cementerio", false) or String(s.estado) != "lista": return false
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
	if s.is_empty() or not BUILDINGS[s.tipo].get("fosa", false) or String(s.estado) != "lista" or int(s.get("cuerpos", 0)) >= FOSA_CAP: return false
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
	_incoming.erase(id)
	_builders.erase(id)
	_blocked.erase(id)
	for who in _haulers.keys():
		if _haulers[who][0] == id: _haulers.erase(who)
	for who in _building.keys():
		if _building[who] == id: _building.erase(who)
	removed.emit(id)
	return back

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
	if s.has("mejora"): return HouseLevels.upgrade_cost(int(s.mejora.nivel))
	return pide_of(s)

## Lo que ya le llegó.
static func got_of(s: Dictionary) -> Dictionary:
	return s.mejora.llego if s.has("mejora") else s.llego

## El trabajo que pide, y el hecho.
static func work_need(s: Dictionary) -> float:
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

## El modelo de lo que se ve: la casa, el de su nivel.
static func model_for(s: Dictionary) -> String:
	if String(s.tipo) == "choza": return HouseLevels.model(level_of(s))
	return model_of(String(s.tipo))

## Empieza la mejora de una casa al nivel que sigue. false si no se puede (no es casa, ya se mejora, es
## del último nivel). Los requisitos los mira quien la pide (la ficha, con HouseLevels.check).
func start_upgrade(id: int) -> bool:
	var s := get_site(id)
	if not is_home(s) or String(s.tipo) != "choza" or s.has("mejora"): return false
	var nx := HouseLevels.next_level(level_of(s))
	if nx < 0: return false
	s["mejora"] = {"nivel": nx, "llego": {}, "trabajo": 0.0}
	s["prioridad"] = 0   # no hereda la de cuando se construyó (el revisor); el jugador se la da desde la ficha
	s.erase("aviso_peones")   # ni los avisos de obra trabada de entonces
	s.erase("aviso_lento")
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
func next_haul(from: Vector3, available: Dictionary, now: float = 0.0, held: Dictionary = {}, only_homes := false, danger: Callable = Callable()) -> Array:
	var best: Array = []
	var best_d := INF
	for s in sites:
		if not in_works(s) or blocked(s.id, now): continue
		if danger.is_valid() and bool(danger.call(s.pos)): continue
		if only_homes and (not BUILDINGS[s.tipo].has("camas") or s.has("mejora")): continue   # solo las casas nuevas (el del puesto parado: las casas primero, 5-dic)
		for k in asks_of(s):
			if missing(s.id, k) - int(held.get(int(s.id), {}).get(k, 0)) <= 0 or int(available.get(k, 0)) <= 0: continue
			var d: float = from.distance_squared_to(s.pos) - float(s.get("prioridad", 0)) * 1.0e8
			if d < best_d:
				best_d = d
				best = [s.id, k]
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
	if int(got.get(kind, 0)) + n > want and not (had.size() >= 2 and had[0] == id): return false
	last_taken = mini(n, want - int(got.get(kind, 0)))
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
		if not supplied(s.id) or blocked(s.id, now) or not cleared(s, gone): continue
		if danger.is_valid() and bool(danger.call(s.pos)): continue
		if only_homes and (not BUILDINGS[s.tipo].has("camas") or s.has("mejora")): continue
		if _builders.get(s.id, {}).size() >= int(BUILDINGS[s.tipo].constructores): continue
		var d: float = from.distance_squared_to(s.pos) - float(s.get("prioridad", 0)) * 1.0e8
		if d < best_d:
			best_d = d
			best = s.id
	return best

func reserve_build(id: int, who: int) -> bool:
	release(who)
	var s := get_site(id)
	if s.is_empty() or not supplied(id): return false
	if not _builders.has(id): _builders[id] = {}
	if _builders[id].size() >= int(BUILDINGS[s.tipo].constructores): return false
	_builders[id][who] = true
	_building[who] = id
	return true

## `who` trabajó `seconds` en la obra. Devuelve true si con eso quedó terminada.
func work(id: int, seconds: float, who: int) -> bool:
	release(who)
	var s := get_site(id)
	if s.is_empty() or not supplied(id): return false
	if s.has("mejora"):   # la mejora de una casa (5.23): al terminar sube de nivel; su material queda en la casa (la cuenta)
		s.mejora.trabajo = minf(float(s.mejora.trabajo) + seconds, work_need(s))
		var up: bool = float(s.mejora.trabajo) >= work_need(s) - 0.001
		var lvl := int(s.mejora.nivel)
		if up:
			for k in s.mejora.llego: s.llego[k] = int(s.llego.get(k, 0)) + int(s.mejora.llego[k])
			s.erase("mejora")
			s["nivel"] = lvl
			_builders.erase(id)
		changed.emit(id)
		if up: upgraded.emit(id, lvl)
		return up
	s.trabajo = minf(float(s.trabajo) + seconds, work_of(s))
	var done: bool = s.trabajo >= work_of(s) - 0.001
	if done:   # primero el estado y después el aviso: quien escucha ve la obra ya lista
		s.estado = "lista"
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
	for e in BUILDINGS[s.tipo].get("pilas", []):
		var local: Vector3 = e[1]
		var c: Vector3 = s.pos + b * local
		var use: Vector3 = s.pos + b * (local + Vector3(0.0, 0.0, 1.7))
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

## Hasta dónde llega la huella de `tipo` desde su centro (puro): para esconder los tocones de lo talado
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
	if lacking != "": return "le falta %s y no queda en las pilas" % lacking
	if free_peons <= 0 or prioritized: return ""
	return "los peones están con otras obras; dale prioridad desde su ficha"

## Cuánto viene en camino de `kind` (para el panel).
func incoming(id: int, kind: String) -> int:
	return int(_incoming.get(id, {}).get(kind, 0))

## Dónde se duerme en una casa terminada: la puerta (adelante, +Z del modelo).
static func door_of(s: Dictionary) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(0.0, 0.0, radius_of(s) + 0.7)

## Los cuatro lados a los que se pega un camino (pedido del usuario, 6-dic; puro): el medio de cada
## lado de su planta, girada como el edificio, a 0,7 m del borde como la puerta: [adelante (la puerta),
## un costado, atrás, el otro costado]. Nunca más cerca del centro que la puerta: Roads.check ve la obra
## como un círculo de `radius_of` + CLEAR y un camino que llega a un lado no puede pisarla. La gente
## sigue entrando por la puerta: el camino solo la acerca (RoadRoutes sale en la punta del camino y la
## navegación sigue desde ahí hasta la puerta).
static func sides_of(s: Dictionary) -> Array:
	var info: Dictionary = BUILDINGS[s.tipo]
	var r := radius_of(s)
	var hx := r
	var hz := r
	if info.has("solido"):
		hx = float(info.solido[0]) * 0.5
		hz = float(info.solido[1]) * 0.5
	elif info.has("ancho"):
		hx = float(s.get("ancho", info.ancho)) * 0.5   # el cementerio, del tamaño que se trazó
		hz = float(s.get("fondo", info.fondo)) * 0.5
	var ax := maxf(hx, r) + 0.7
	var az := maxf(hz, r) + 0.7
	var b := Basis(Vector3.UP, float(s.yaw))
	return [door_of(s), s.pos + b * Vector3(ax, 0.0, 0.0), s.pos + b * Vector3(0.0, 0.0, -az), s.pos + b * Vector3(-ax, 0.0, 0.0)]

## El lado de `sides_of` más cerca de `p`, en planta (puro): 0 adelante, 1 y 3 los costados, 2 atrás.
static func side_near(s: Dictionary, p: Vector3) -> int:
	var sides := sides_of(s)
	var best := 0
	for k in range(1, sides.size()):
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
		"lena": snappedf(firewood_of(s), 0.001), "sal": snappedf(salt_in(s), 0.001), "despensa": pantry_of(s).duplicate(), "podre": s.get("podre", {}).duplicate(), "agua": water_of(s), "agua_lago": lake_water_of(s), "meta": int(s.get("meta", -1)), "limite": (s.get("limite", {}) as Dictionary).duplicate(), "parado": stopped(s), "columnas": int(s.get("columnas", 0)), "filas": int(s.get("filas", 0)), "tumbas": (s.get("tumbas", {}) as Dictionary).duplicate(), "cuerpos": int(s.get("cuerpos", 0)), "jabali": bool(s.get("jabali", false)), "suena": bool(s.get("suena", false)), "tocada": bool(s.get("tocada", false)), "agua_tinas": int(s.get("agua_tinas", 0)), "combustible": int(s.get("combustible", 0)),
		"nivel": level_of(s), "mejora": (s.mejora as Dictionary).duplicate(true) if s.has("mejora") else null, "comidas": (s.get("comidas", {}) as Dictionary).duplicate(), "sin_lena": (s.get("sin_lena", []) as Array).duplicate(), "aviso_nivel": int(s.get("aviso_nivel", 0)),
		"talar": (s.get("talar", []) as Array).duplicate(), "marcados": (s.get("marcados", []) as Array).duplicate()}), "quemado": snappedf(burned, 0.001)}

func load_state(d: Dictionary) -> void:
	sites.clear()
	_incoming.clear()
	_haulers.clear()
	barrows.clear()
	_firewood_coming.clear()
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
	for sd in d.get("obras", []):
		if not sd is Dictionary or not BUILDINGS.has(SaveGame.text(sd, "tipo")): continue
		var p = sd.get("pos")
		if not (p is Array and p.size() == 3): continue
		var tipo := SaveGame.text(sd, "tipo")
		var inst := {}   # el cementerio (11.5·4b): lo que depende de su tamaño sale de columnas × filas
		if bool(BUILDINGS[tipo].get("cementerio", false)):
			inst = Cemetery.spec(clampi(SaveGame.whole(sd, "columnas", Cemetery.COLS.x), Cemetery.COLS.x, Cemetery.COLS.y), clampi(SaveGame.whole(sd, "filas", Cemetery.ROWS.x), Cemetery.ROWS.x, Cemetery.ROWS.y))
		var pide: Dictionary = inst.get("pide", BUILDINGS[tipo].pide)
		var cap := pide.duplicate()   # lo que puede tener adentro: lo que pidió la obra y, la casa, lo de cada mejora que ya terminó (5.23; el revisor: se perdía al cargar)
		if tipo == "choza":
			for n in range(HouseLevels.FIRST_LEVEL + 1, clampi(SaveGame.whole(sd, "nivel", 1), HouseLevels.FIRST_LEVEL, HouseLevels.LAST_LEVEL) + 1):
				var c := HouseLevels.upgrade_cost(n)
				for k in c: cap[k] = int(cap.get(k, 0)) + int(c[k])
		var llego := {}
		var l = sd.get("llego", {})
		if l is Dictionary:
			for k in l:
				if cap.has(k): llego[k] = clampi(int(l[k]), 0, int(cap[k]))
		var id := SaveGame.whole(sd, "id", next_id)
		sites.append({"id": id, "tipo": tipo, "pos": Vector3(float(p[0]), float(p[1]), float(p[2])), "yaw": SaveGame.num(sd, "giro"),
			"llego": llego, "trabajo": clampf(SaveGame.num(sd, "trabajo"), 0.0, float(inst.get("obra_trabajo", BUILDINGS[tipo].trabajo))),
			"estado": "lista" if SaveGame.text(sd, "estado") == "lista" else "obra", "prioridad": clampi(SaveGame.whole(sd, "prioridad", 0), 0, 1),
			"cupo": clampi(SaveGame.whole(sd, "cupo", 0), 0, int(BUILDINGS[tipo].get("puestos", 0))), "auto": sd.get("auto", true) != false})
		sites[sites.size() - 1]["lena"] = clampf(SaveGame.num(sd, "lena", 0.0), 0.0, firewood_cap(tipo))
		for key in ["talar", "marcados"]:   # lo que tapa su lugar y lo que marcó ella (6-dic)
			var ids = sd.get(key, [])
			if ids is Array and not (ids as Array).is_empty(): sites[sites.size() - 1][key] = (ids as Array).map(func(x): return int(x))
		for k in inst: sites[sites.size() - 1][k] = inst[k]
		if not inst.is_empty():   # las tumbas: lugar → muerto (los lugares fuera de la grilla, no)
			var graves := {}
			var t = sd.get("tumbas", {})
			if t is Dictionary:
				for k in t:
					var i := int(str(k).to_int())
					if i >= 0 and i < Cemetery.capacity(int(inst.columnas), int(inst.filas)): graves[i] = int(t[k])
			sites[sites.size() - 1]["tumbas"] = graves
		if bool(BUILDINGS[tipo].get("fosa", false)): sites[sites.size() - 1]["cuerpos"] = clampi(SaveGame.whole(sd, "cuerpos", 0), 0, FOSA_CAP)
		if bool(BUILDINGS[tipo].get("caza", false)) and sd.get("jabali", false) == true: sites[sites.size() - 1]["jabali"] = true   # caza jabalíes (12c-2)
		if bool(BUILDINGS[tipo].get("curte", false)): sites[sites.size() - 1]["agua_tinas"] = clampi(SaveGame.whole(sd, "agua_tinas", 0), 0, Clothing.WATER_CAP)   # el agua de las tinas (12e)
		if Crafts.needs_fuel(Crafts.recipe(tipo)): sites[sites.size() - 1]["combustible"] = clampi(SaveGame.whole(sd, "combustible", 0), 0, Crafts.FUEL_CAP)   # la leña del horno (5.23)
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
			sites[sites.size() - 1]["agua"] = clampi(SaveGame.whole(sd, "agua", 0), 0, water_cap(tipo))
			sites[sites.size() - 1]["agua_lago"] = clampi(SaveGame.whole(sd, "agua_lago", 0), 0, int(sites[sites.size() - 1]["agua"]))
		var pantry = sd.get("despensa", {})
		if pantry is Dictionary and store:
			var food := {}
			var room := food_cap_of(sites[sites.size() - 1])   # la casa, por su nivel (el nivel ya está puesto: el revisor)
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
		var zc = sd.get("zona")
		if zc is Array and zc.size() == 3 and BUILDINGS[tipo].has("zona"): sites[sites.size() - 1]["zona_c"] = Vector3(float(zc[0]), float(zc[1]), float(zc[2]))
		next_id = maxi(next_id, id + 1)
	for s in sites: changed.emit(s.id)
