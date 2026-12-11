class_name PeopleView
extends Node3D
## El dibujo de la gente por distancia (docs/ALDEANOS.md, 3.9). Lee los datos (People) y lo
## que hace cada uno (PeopleSim); nunca decide nada.
##   - CERCA: los NEAR_MAX más cercanos a la cámara (a menos de NEAR_IN m) con su modelo de
##     bloques y esqueleto de verdad (AnimationPlayer): es lo que después lleva los pies sobre
##     el terreno y las capas de cansancio y frío. Sin nombres arriba (pedido del usuario: el
##     nombre va en la carta del aldeano, paso 8.1); la vida, en HealthBars.
##   - LEJOS: todos los demás, con UN MultiMesh por modelo (chico, adulto o anciano, por sexo)
##     y la animación horneada en una textura de huesos (BoneBake + people_far.gdshader).
## Las dos capas usan el mismo tiempo de animación por persona (el de juego), así al pasar de
## una a otra no salta la pose; y el mismo aspecto (pelo, piel y ropa de cada uno).

const MODELS := {
	"m_nino": "res://assets/characters/aldeano_nino_bloques.glb", "f_nino": "res://assets/characters/aldeana_nino_bloques.glb",
	"m_adulto": "res://assets/characters/aldeano_bloques.glb", "f_adulto": "res://assets/characters/aldeana_bloques.glb",
	"m_anciano": "res://assets/characters/aldeano_anciano_bloques.glb", "f_anciano": "res://assets/characters/aldeana_anciano_bloques.glb",
}
const ANIM_WALK := "Walking_4"
const ANIM_IDLE := "Idle_3"
const ANIM_TAKE := "Take_2"        ## agarrar de la pila, subir el balde (paso 8.1)
const ANIM_EAT := "comer"          ## comer, tomar
const ANIM_CHOP := "talar"         ## talar y picar (9.1)
const ANIM_FISH := "pescar"        ## con la caña tendida, esperando que pique (11b)
const ANIM_REEL := "sacar"         ## el tirón al sacar el pez (11b)
const ANIM_RAKE := "rastrillar"    ## tirar la sal con el rastrillo en los estanques (11d)
## La siembra (parte 3, docs/referencias/fase11/siembra_4_trabajo.jpg): arar con la azada (panel 2),
## tirar la semilla al voleo (3), la hoz agachado (4) y arrancar en cuclillas (6). Trillar es el golpe
## de talar con el mayal (8).
const ANIM_DIG := "cavar"
const ANIM_SOW := "sembrar"
const ANIM_REAP := "cosechar"
const ANIM_PULL := "arrancar"
const REAPED := ["trigo", "lino"]   ## los que se cortan con la hoz; los demás se arrancan
const RAKE_LEN: float = 1.55       ## el rastrillo: del puño a la cabeza (baja hasta el fondo del estanque: _show_rake)
const REEL_S: float = 0.6          ## al final de pescar, el tirón
const ROD_LEN: float = 2.1         ## la caña, desde el puño
const ROD_TILT: float = 0.62       ## cuánto sube la caña hacia adelante (rad)
const ANIM_SIT := "sentado"         ## el herido sentado a la mesa de la curandera (12d)
const ANIM_GRIEF := "duelo"         ## arrodillado junto a la tumba (11.5·4d; si el modelo no la trae, quieto)
const BELL_PULL_EVERY: float = 1.15   ## la campana (12c-3): cada cuánto tira de la soga
const BELL_PULL_S: float = 0.8
## Las de los oficios que hizo Gemini (lote 2A, 10-dic): martillar al construir, vendar al curar, la mesa al carnear y salar
const ANIM_BUILD := "Building_6"
const ANIM_HEAL := "curar"
const ANIM_TABLE := "mesa_trabajo"
## Y las del cuerpo entero (las 9 nuevas de Gemini): el cuerpo va derecho y la animación lo acuesta, lo cuelga o lo agacha
const ANIM_SLEEP := "dormir"              ## durmiendo en el suelo o en su manta
const ANIM_FALLEN := "caido"              ## herido en el suelo
const ANIM_CARRIED := "cargado_herido"    ## el herido al hombro de quien lo rescata
const ANIM_PUSH := "empujar_carretilla"   ## caminando con la carretilla (las manos en las manijas)
const ANIM_CARRY_WALK := "caminar_cargado"   ## caminando con algo al hombro (o al herido)
const ANIM_WARM := "calentarse"           ## frotándose las manos, afuera
const ANIMS := [ANIM_WALK, ANIM_IDLE, ANIM_TAKE, ANIM_EAT, ANIM_CHOP, ANIM_FISH, ANIM_REEL, ANIM_RAKE, ANIM_DIG, ANIM_SOW, ANIM_REAP, ANIM_PULL, ANIM_GRIEF, ANIM_SIT,
	ANIM_BUILD, ANIM_HEAL, ANIM_TABLE, ANIM_SLEEP, ANIM_FALLEN, ANIM_CARRIED, ANIM_PUSH, ANIM_CARRY_WALK, ANIM_WARM]
const LOOPED := [ANIM_WALK, ANIM_IDLE, ANIM_EAT, ANIM_CHOP, ANIM_GRIEF, ANIM_SIT, ANIM_BUILD, ANIM_HEAL, ANIM_TABLE,
	ANIM_SLEEP, ANIM_FALLEN, ANIM_CARRIED, ANIM_PUSH, ANIM_CARRY_WALK, ANIM_WARM]   ## agarrar se hace una vez
const WALKING_ANIMS := [ANIM_WALK, ANIM_PUSH, ANIM_CARRY_WALK]   ## las que van al paso de la persona (el mismo largo de paso: Gemini)
## Si un modelo no trae una animación, la de antes (los modelos de antes del 10-dic, o una entrega a medias)
const FALLBACK := {ANIM_GRIEF: ANIM_IDLE, ANIM_BUILD: ANIM_CHOP, ANIM_HEAL: ANIM_REAP, ANIM_TABLE: ANIM_CHOP,
	ANIM_SLEEP: ANIM_IDLE, ANIM_FALLEN: ANIM_IDLE, ANIM_CARRIED: ANIM_IDLE, ANIM_PUSH: ANIM_WALK, ANIM_CARRY_WALK: ANIM_WALK, ANIM_WARM: ANIM_IDLE}
const PUSH_AHEAD_ANIM: float = 1.38   ## la carretilla con la animación de empujar: el eje a esto de los pies (como la puso Gemini)
## Las que pegan un golpe (astillas, el polvo de la obra): el momento se mide al cargar el modelo (AnimProbe.hit_phase)
const HITTING := [ANIM_CHOP, ANIM_BUILD]
const NEAR_MAX: int = 24           ## cuántos con esqueleto, como mucho
## Lo que llevan (9.1), de cerca: el tronco o la piedra al hombro, la canasta o la ración en la
## mano. Colgado del hueso, así sigue al cuerpo; el ajuste se calcula sobre la pose de caminar.
const SHOULDER_BONE := "mixamorigRightShoulder"
const HAND_BONE := "mixamorigRightHand"
const SHOULDER_UP := Vector3(0.0, 0.13, 0.0)   ## lo del hombro, arriba del hueso del hombro (en el esqueleto)
## Con caminar_cargado (Gemini, render_aldeanos_v6_gifs.py): en la punta del hombro (donde empieza el brazo derecho), 7 cm a
## la derecha (−X del cuerpo) y 13 cm arriba, en metros de un aldeano a 0,88; con el giro del cuerpo, no el de la clavícula
const GEMINI_SHOULDER_BONE := "mixamorigRightArm"
const GEMINI_SHOULDER_AT := Vector3(-0.07, 0.13, 0.0) / 0.88
const CARRY_COLORS := {"madera": Color("6b4a2e"), "leña": Color("c9a46b"), "piedra": Color("c7bda9"), "bayas": Color("94603a"),
	"galleta": Color("dcb878"), "pescado": Color("a9aeab"), "queso": Color("eec35c"), "manzanas": Color("b8312a"), "carne": Color("a33b32"), "piel": Color("8a6440"), "hierbas": Color("6f8a3a"),
	"carbon": Color("2b2a2c"), "huevos": Color("e8d2b0"), "leche": Color("f2efe6")}   # 7-dic: la carbonera y los corrales
const NEAR_IN: float = 38.0        ## a menos de esto de la cámara, pasa a la capa de cerca
const NEAR_OUT: float = 46.0       ## y vuelve a la de lejos recién pasado esto (que no parpadee)
const TURN_RATE: float = 8.0       ## qué tan rápido gira hacia donde camina (por segundo)
const SHIVER_M: float = 0.018      ## cuánto tiembla el que tirita de frío (paso 8.2)
const STALL_TIDY_EVERY: float = 11.0   ## el mercader que atiende (10·4): cada tanto se agacha a acomodar …
const STALL_TIDY_S: float = 4.7        ## … lo que dura agarrar entero (se agacha y se levanta)
## En qué parte del golpe pega el hacha, el pico o el martillo (medido en "talar": la mano baja
## de 1,7 a 0,8 m entre los 0,35 y los 0,55 s de su segundo). Ahí saltan las astillas.
const HIT_AT: float = 0.52

signal hit(p: Person)              ## un golpe que pega, de alguien que se ve de cerca (FellingView)

var people: People = null
var sim: PeopleSim = null
var terrain: TerrainData = null
var force_tier := ""               ## para las sondas: "cerca" o "lejos" para todos
var stats := {"near": 0, "far": 0, "us": 0, "frames": 0, "bake_ms": 0}
var _state := {}                   ## id → Pose

## Cómo se dibuja cada uno (lo que cambia por día, guardado; la animación y el giro, cada cuadro).
class Pose extends RefCounted:
	var anim := ANIM_IDLE
	var t := 0.0
	var yaw := 0.0
	var day := -1
	var key := ""
	var code := 0
	var s := 1.0
	var rate := 1.0
	var px := INF
	var pz := INF
	var y := 0.0
	var tri: Array = []        ## la cara del suelo donde está parado (para no buscarla cada vez)
	var d := 0.0
	var hidden := false        ## adentro de la carpa: no se dibuja
	var play := 1.0            ## a qué velocidad va la animación quieta (agarrar de la pila, más rápido)
	var looped := true         ## la animación va en bucle (todas menos agarrar)
	var last_ph := -1.0        ## por dónde iba el golpe en el cuadro anterior (para saber cuándo pega)
var _take_end: float = 4.7         ## dónde termina "agarrar" (el largo de la animación)
var _grief_ok := false             ## algún modelo trae el gesto de duelo (11.5·4d)
var _anim_ok := {}                 ## modelo → {animación: true}, las que trae (si no, FALLBACK; una por modelo: el revisor)
var _hit_at := {}                  ## animación → fase del golpe (AnimProbe.hit_phase, al cargar el modelo)
var _anim_len := {}                ## animación → largo (s)
var _neck_h := {}                  ## modelo → altura del cuello sobre los pies, en reposo (en unidades del modelo)
var _chop_len: float = 1.0         ## lo que dura un golpe ("talar")
var _near := {}                    ## id → cuerpo {node, anim, mesh, key, code}
var _game_delta := 0.0             ## el delta de este cuadro (lo suave del gesto del cazador, 12b)
var _game_t := 0.0                 ## el tiempo del juego (s): la boya, la onda y tiritar se quedan quietos en pausa (el revisor, 10b)
var _pool := {}                    ## clave de modelo → cuerpos libres
var _scenes := {}
var _travel := {}                  ## clave de modelo → m/s (en unidades del modelo) a los que camina sin patinar
var _bakes := {}                   ## clave de modelo → BoneBake.bake(...)
var _model_h := {}                 ## clave de modelo → su alto (para igualar chico y adulto)
var _mm := {}                      ## clave de modelo → MultiMeshInstance3D
var _mats := {}                    ## "clave|aspecto" → materiales teñidos de cada superficie
var _bufs := {}                    ## clave de modelo → los números del MultiMesh (se reusan)

func setup(p_people: People, p_sim: PeopleSim, p_terrain: TerrainData) -> void:
	people = p_people
	sim = p_sim
	terrain = p_terrain
	people.changed.connect(rebuild)
	people.removed.connect(func(id: int):
		_release(id)
		_state.erase(id))
	rebuild()

func rebuild() -> void:
	for id in _near.keys(): _release(id)
	_state.clear()

## La animación del cuerpo entero, que pisa a la del paso (puro; las de Gemini, 10-dic): tendido, al hombro de quien lo
## rescata, durmiendo en el suelo, empujando la carretilla o caminando con algo al hombro. `want`: la del paso.
static func body_anim(want: String, walking: bool, fallen: bool, carried: bool, sleeps_ground: bool, barrow: bool, loaded: bool) -> String:
	if fallen: return ANIM_CARRIED if carried else ANIM_FALLEN
	if sleeps_ground and not walking: return ANIM_SLEEP
	if walking and barrow: return ANIM_PUSH
	if walking and loaded: return ANIM_CARRY_WALK
	return want

## ¿El modelo `key` trae la animación `anim`? (las de cada modelo: una entrega a medias no revienta en _acquire)
func _has_anim(key: String, anim: String) -> bool:
	return bool((_anim_ok.get(key, {}) as Dictionary).get(anim, false))

## ¿Camina con algo al hombro? Lo que de verdad se dibuja ahí (_place_near): el herido, o lo que lleva si va al hombro; el
## mercader lleva su canasto en la mano (stall_carry) y con el buey la carga va en la rastra (el revisor: caminaban
## "cargados" con la mano arriba vacía o con el canasto a la altura de la cabeza).
func _loaded(p: Person) -> bool:
	if p.carry == "herido": return true
	if p.ox >= 0 or p.barrow >= 0 or p.carry.begins_with("presa_"): return false
	var kind := stall_carry(p.carry, p.carry_n) if _is_merchant(p) else p.carry
	return shoulder_kind(kind, p.carry_n) != ""

## ¿Duerme o reposa en el suelo o en su manta? (lo que antes se dibujaba tendido de costado)
static func _sleeps_on_ground(p: Person, cur: Dictionary) -> bool:
	return not p.walking and (cur.get("suelo", false) == true or cur.get("raso", false) == true) and String(cur.get("k", "")) in ["dormir", "reposar"]

## Qué se trabaja en un paso "trabajar" (para el hacha o el pico): "roca" si el texto lo dice.
static func harvest_type(st: Dictionary) -> String:
	return "roca" if "pica" in String(st.get("que", "")) else "arbol"

## Qué animación le toca (puro): caminando, caminar; agarrando, agarrar; comiendo, comer; al
## pozo, primero sube el balde (agarrar) y después toma (comer); si no, quieto.
static func anim_for(walking: bool, st: Dictionary, step_t: float) -> String:
	if walking: return ANIM_WALK
	match st.get("k", ""):
		"tomar", "despensa": return ANIM_TAKE
		"comer": return ANIM_EAT
		"beber":
			if st.has("casa"): return ANIM_EAT   # en casa (10b): solo el trago, no hay balde que subir
			return ANIM_TAKE if step_t < PeopleBalance.PULL_S else ANIM_EAT
		"llenar": return ANIM_TAKE   # sube el balde del pozo o lo hunde en el lago (10b)
		"trabajar":
			if st.get("anim") == ANIM_FISH:   # pescar: esperando con la caña y, al final, el tirón
				return ANIM_REEL if step_t > SaveGame.num(st, "s") - REEL_S else ANIM_FISH
			return ANIM_TAKE if st.get("anim") == ANIM_TAKE else ANIM_CHOP
		"dejar", "entregar", "guardar", "guardar_sal", "piedra_camino", "cargar_horno", "plantar": return ANIM_TAKE
		"buey": return ANIM_TAKE   # le pone o le saca el yugo y engancha la rastra (10·3b)
		"levantar": return ANIM_TAKE   # se carga el cuerpo al hombro (11.5·4c)
		"cazar": return ANIM_IDLE   # la caza (12b): agachado y con el arco, lo pone Archer sobre el quieto
		"pelear": return ANIM_CHOP   # se defiende del lobo a golpes (12c)
		"rescatar", "acostar": return ANIM_TAKE   # levanta al caído, lo acuesta
		"tocar_campana": return ANIM_REEL if fmod(step_t, BELL_PULL_EVERY) < BELL_PULL_S else ANIM_IDLE   # tira de la soga, una y otra vez (12c-3)
		"curarse": return ANIM_SIT   # sentado a la mesa de la curandera (12d)
		"abrigarse": return ANIM_WARM   # se frota las manos (Gemini, 10-dic); adentro de su casa no se ve
		"curar": return ANIM_HEAL   # le venda la herida (el gesto de Gemini, 10-dic)
		"huerta": return ANIM_REAP   # agachada: junta hierbas
		"cargar_presa": return ANIM_TAKE   # se carga el ciervo al hombro
		"carnear": return ANIM_TABLE   # el cuchillo sobre la mesa (el gesto de Gemini, 10-dic)
		"enterrar": return ANIM_DIG if int(st.get("lugar", -1)) >= 0 else ANIM_TAKE   # cava con la pala; en la fosa común, lo echa
		"apisonar": return ANIM_REAP if int(st.get("nivel", 0)) >= 2 else ANIM_DIG   # el camino (13a): la pala, de arriba abajo; el empedrado (13c), agachado con el martillo, como el panel UPGRADING
		"campo":   # la siembra (parte 3): cada tarea con su gesto
			match String(st.get("tarea", "")):
				"arar": return ANIM_DIG
				"sembrar": return ANIM_SOW
				"cosechar": return ANIM_REAP if String(st.get("cultivo", "")) in REAPED else ANIM_PULL
			return ANIM_CHOP
		"construir": return ANIM_BUILD   # martilla (el gesto de Gemini, 10-dic)
		"salar": return ANIM_TABLE   # sala sobre la mesa (el gesto de Gemini, 10-dic)
		"partir", "trillar", "taller": return ANIM_CHOP   # trillar: el golpe por arriba, con el mayal   # salar (11e): el golpe de trabajo que se repite, con las manos vacías (el revisor: con agarrar se quedaba agachado quieto)
		"rastrillar": return ANIM_RAKE
		"secadero": return ANIM_TAKE   # 10-dic: cuelga y descuelga el pescado de los palos, con las manos
		"nasa": return ANIM_TAKE   # 10-dic: levanta la nasa y saca las anguilas, o remienda el mimbre
		"carbonera":   # 7-dic: apila los atados, tapa con la pala, vigila (cada tanto tapa un respiradero) y rastrilla el carbón
			match String(st.get("accion", "")):
				"apilar": return ANIM_TAKE
				"prender": return ANIM_DIG
				"abrir": return ANIM_RAKE
				"vigilar": return ANIM_DIG if fmod(step_t, 8.0) >= 6.0 else ANIM_IDLE
			return ANIM_IDLE
		"esperar":   # el mercader detrás del mostrador (10·4, panel 3): cada tanto acomoda la mercadería
			if st.get("duelo", false) == true: return ANIM_GRIEF   # arrodillado junto a la tumba (11.5·4d)
			if String(st.get("que", "")).begins_with("atiende el puesto") and fmod(step_t, STALL_TIDY_EVERY) >= STALL_TIDY_EVERY - STALL_TIDY_S: return ANIM_TAKE
	return ANIM_IDLE

## La herramienta de Gemini para lo que hace (puro; ToolGrips): la del oficio, si tiene la suya, o la de los gestos que
## Gemini armó con algo en la mano (sembrar con la bolsa, arrancar el nabo, curar con la venda). "" si no hay (el mayal,
## que Gemini no hizo, sigue con el de antes).
static func pro_tool(tool: String, st: Dictionary) -> String:
	var k := String(st.get("k", ""))
	if k == "campo":
		match String(st.get("tarea", "")):
			"sembrar": return _pro("bolsa_semillas")
			"cosechar": if tool == "" and String(st.get("cultivo", "")) == "nabo": return _pro("nabo")   # las habas no (el revisor)
	if k == "curar": return _pro("venda")
	return _pro(tool) if tool != "" else ""

static func _pro(kind: String) -> String:
	return kind if ToolGrips.has(kind) else ""

## La herramienta del trabajo del campo (puro): la azada para arar, la hoz para cortar el trigo y el
## lino, el mayal para trillar; nada para sembrar (la bolsa va al hombro) ni para arrancar.
static func farm_tool(st: Dictionary) -> String:
	match String(st.get("k", "")):
		"trillar": return "mayal"
		"campo":
			match String(st.get("tarea", "")):
				"arar": return "azada"
				"cosechar": return "hoz" if String(st.get("cultivo", "")) in REAPED else ""
	return ""

## Qué modelo le toca: sexo y etapa ("f_nino").
static func model_key(p: Person, day: float) -> String:
	return "%s_%s" % [p.sex, p.stage(day)]

## El aspecto en un número para el shader (puro): pelo·64 + piel·8 + ropa.
static func look_code(look: Array) -> int:
	return int(look[0]) * 64 + int(look[1]) * 8 + int(look[2])

func _process(delta: float) -> void:
	_game_t += delta
	_game_delta = delta
	var t0 := Time.get_ticks_usec()
	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam else Vector3.INF
	var day: int = Clock.day
	var list: Array = people.all()
	# 1. Estado de cada uno: lo que cambia una vez por día (modelo, aspecto, tamaño, paso) se
	#    guarda; la animación y el giro avanzan con el tiempo de juego (el mismo en las capas)
	var near_cand: Array = []
	for p in list:
		var st: Pose = _state.get(p.id)
		if st == null:
			st = Pose.new()
			st.t = float(p.id) * 0.37
			_state[p.id] = st
		if st.day != day:
			st.day = day
			st.key = model_key(p, day)
			st.code = look_code(p.look_now(day))
			var a := Person.age_scale(p.age(day))
			_scene(st.key)
			st.s = PeopleBalance.MODEL_SCALE * a * height_fix(st.key)
			# El paso acompaña la velocidad: el modelo, a su tamaño, camina a `_travel` × escala
			# (por m/s: la velocidad de cada cuadro la pone p.speed, que baja cansado)
			st.rate = 1.0 / maxf(_travel[st.key] * st.s * p.build.x, 0.1)
		var walking: bool = p.walking
		var cur: Dictionary = {} if walking else p.current_step()   # quien camina, camina: no hace falta mirar el paso
		var want := ANIM_WALK if walking else anim_for(false, cur, p.step_t)
		want = body_anim(want, walking, p.fallen >= 0.0, p.carried_by >= 0, _sleeps_on_ground(p, cur), p.barrow >= 0, _loaded(p))
		while FALLBACK.has(want) and not _has_anim(st.key, want): want = FALLBACK[want]   # el modelo no la trae: la de antes
		if st.anim != want:
			st.anim = want
			st.t = 0.0
		# Agarrar se hace una vez, sin volver a empezar, y entera en lo que dura el paso (de la
		# pila es más rápido que subir el balde): se agacha Y se levanta
		st.play = _take_end / maxf(SaveGame.num(cur, "s", _take_end), 0.5) if want == ANIM_TAKE and cur.get("k") in ["tomar", "dejar", "trabajar", "guardar", "entregar", "despensa", "llenar", "guardar_sal", "piedra_camino"] else 1.0
		if want == ANIM_TAKE: st.t = minf(st.t + delta * st.play, _take_end)
		else: st.t += delta * (st.rate * p.speed if walking and want in WALKING_ANIMS else 1.0)
		if walking and p.heading != Vector3.ZERO:
			st.yaw = lerp_angle(st.yaw, atan2(p.heading.x, p.heading.z), clampf(delta * TURN_RATE, 0.0, 1.0))
		elif not walking:
			var f := Plan.facing(cur)   # mira la pila o el pozo mientras agarra o toma
			if f != Vector2.INF and Vector2(f.x - p.position.x, f.y - p.position.z).length() > 0.2:
				st.yaw = lerp_angle(st.yaw, atan2(f.x - p.position.x, f.y - p.position.z), clampf(delta * TURN_RATE * 0.6, 0.0, 1.0))
		st.hidden = p.in_cradle or (not walking and p.hidden())   # el bebé, en su cuna (11.5·3); adentro, lo mismo que la simulación (Person.hidden: el que se refugia, repone o está en cama de la curandera; antes solo dormir y abrigarse, y se los veía en la puerta)
		st.looped = want != ANIM_TAKE
		var pos: Vector3 = p.position
		if absf(pos.x - st.px) > 0.005 or absf(pos.z - st.pz) > 0.005:
			st.px = pos.x
			st.pz = pos.z
			st.y = _ground(pos, st)   # el suelo que se ve
		var dx: float = pos.x - cam_pos.x
		var dz: float = pos.z - cam_pos.z
		st.d = sqrt(dx * dx + dz * dz) if cam else 0.0
		if force_tier == "" and not st.hidden and st.d < (NEAR_OUT if _near.has(p.id) else NEAR_IN): near_cand.append(p)
	# 2. Quiénes van cerca: los más cercanos, hasta NEAR_MAX
	var want_near := {}
	if force_tier == "cerca":
		for p in list:
			if not _state[p.id].hidden: want_near[p.id] = true
	elif force_tier == "":
		near_cand.sort_custom(func(a, b): return _state[a.id].d < _state[b.id].d)
		for i in mini(near_cand.size(), NEAR_MAX): want_near[near_cand[i].id] = true
	for id in _near.keys():
		if not want_near.has(id) or people.get_person(id) == null: _release(id)
	# 3. Cerca: esqueletos. 4. Lejos: un MultiMesh por modelo
	var far_by_key := {}
	var shown := 0
	for p in list:
		var st: Pose = _state[p.id]
		if st.hidden: continue   # durmiendo en su carpa
		shown += 1
		if want_near.has(p.id):
			var body: Dictionary = _near.get(p.id, {})
			var ncode: int = st.code + (SICK_CODE if p.sick != "" else 0)   # enfermo (12f): la cara verdosa, solo de cerca
			if not body.is_empty() and (body.key != st.key or body.code != ncode):
				_release(p.id)
				body = {}
			if body.is_empty(): body = _acquire(p, st.key, ncode)
			_place_near(p, body, cam_pos)
			if st.anim in HITTING:
				var len_a: float = _anim_len.get(st.anim, _chop_len)
				var at: float = _hit_at.get(st.anim, HIT_AT)
				var ph := fposmod(st.t, len_a) / len_a
				if st.last_ph >= 0.0 and st.last_ph < at and ph >= at: hit.emit(p)
				st.last_ph = ph
			else:
				st.last_ph = -1.0
		else:
			if not far_by_key.has(st.key): far_by_key[st.key] = []
			far_by_key[st.key].append(p)
	for key in MODELS:
		_draw_far(key, far_by_key.get(key, []))
	stats.near = _near.size()
	stats.far = shown - _near.size()
	stats.us += Time.get_ticks_usec() - t0
	stats.frames += 1

## La altura del suelo que se ve bajo una persona (TerrainFacets), empezando por su última cara.
func _ground(pos: Vector3, st: Pose) -> float:
	if terrain == null: return pos.y
	if terrain.facets == null: return terrain.ground_height(pos.x, pos.z)
	var r := terrain.facets.height_hint(pos.x, pos.z, st.tri)
	st.tri = r[1]
	return terrain.ground_height(pos.x, pos.z) if is_nan(r[0]) else r[0]

## Dónde y cómo se dibuja (el paso acompaña la velocidad: `st.rate`, guardado por día).
func _transform(p: Person, st: Pose) -> Transform3D:
	var s: float = st.s
	if p.fallen >= 0.0: return _fallen_transform(p, st)   # tendido o al hombro de quien lo rescata (12c)
	var cur: Dictionary = p.current_step()
	if (cur.get("suelo", false) == true or cur.get("raso", false) == true) and String(cur.get("k", "")) in ["dormir", "reposar"] and not p.walking and not _has_anim(st.key, ANIM_SLEEP): return _fallen_transform(p, st)   # duerme en el suelo (7-dic) o en su manta (8-dic): tendido, como el caído
	var up := p.perched_at()
	if up != Vector3.INF:   # arriba de la torre de vigía (8-dic, Watchtower)
		return Transform3D(Basis(Vector3.UP, st.yaw).scaled(Vector3(s * p.build.y, s * p.build.x, s * p.build.y)), up)
	return Transform3D(Basis(Vector3.UP, st.yaw).scaled(Vector3(s * p.build.y, s * p.build.x, s * p.build.y)), Vector3(p.position.x, st.y, p.position.z))

## El cuello de quien carga al herido, en el mundo: el de su esqueleto si se ve de cerca; si no, a la altura del cuello del
## modelo en reposo (`_neck_h`).
func _neck_of(carrier: Person, cs: float) -> Vector3:
	var body: Dictionary = _near.get(carrier.id, {})
	if not body.is_empty():
		var sks: Array = (body.node as Node).find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty():
			var sk: Skeleton3D = sks[0]
			var b := sk.find_bone("mixamorigNeck")
			if b >= 0: return sk.global_transform * sk.get_bone_global_pose(b).origin
	var key: String = (_state[carrier.id] as Pose).key if _state.has(carrier.id) else ""
	return carrier.position + Vector3.UP * float(_neck_h.get(key, 1.3)) * cs

## El caído (12c): tendido de costado en el suelo; o, si lo están rescatando, cruzado boca abajo sobre los
## hombros del que lo lleva (como el lobo al hombro del panel FIGHTING BACK de la referencia 3).
const HIP_UP: float = 0.95         ## m de los pies a la cadera (el medio del cuerpo, sobre el hombro)
func _fallen_transform(p: Person, st: Pose) -> Transform3D:
	var s: float = st.s
	var loc := Basis.from_scale(Vector3(s * p.build.y, s * p.build.x, s * p.build.y))
	var carrier: Person = people.get_person(p.carried_by) if p.carried_by >= 0 else null
	if carrier and _has_anim(st.key, ANIM_CARRIED):   # Gemini: derecho, girado 90° y apoyado en el cuello de quien lo lleva
		var cyaw: float = (_state[carrier.id] as Pose).yaw if _state.has(carrier.id) else (atan2(carrier.heading.x, carrier.heading.z) if carrier.heading.length() > 0.01 else 0.0)   # el giro de su cuerpo (el revisor: con heading, parado mirando otra cosa, quedaba torcido)
		var back := -Vector3(sin(cyaw), 0.0, cos(cyaw))
		var cs: float = (_state[carrier.id] as Pose).s if _state.has(carrier.id) else s
		var neck := _neck_of(carrier, cs)
		return Transform3D(Basis(Vector3.UP, cyaw + PI * 0.5) * loc, neck + (back * 0.20 + Vector3.UP * 0.10) * cs / ToolGrips.GEMINI_BODY)
	if not carrier and _has_anim(st.key, ANIM_FALLEN):   # Gemini: derecho; la animación lo acuesta
		return Transform3D(Basis(Vector3.UP, st.yaw) * loc, Vector3(p.position.x, st.y, p.position.z))
	if carrier:
		var cyaw := atan2(carrier.heading.x, carrier.heading.z) if carrier.heading.length() > 0.01 else 0.0
		var rot := Basis(Vector3.UP, cyaw + PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5)
		var shoulder := carrier.position + Vector3.UP * 1.42 * Person.age_scale(carrier.age(float(Clock.day)))
		return Transform3D(rot * loc, shoulder - rot.y * HIP_UP * s)
	var lie := Basis(Vector3.UP, st.yaw) * Basis(Vector3.BACK, PI * 0.5)
	return Transform3D(lie * loc, Vector3(p.position.x, st.y + 0.2 * s, p.position.z))

# ── Cerca ────────────────────────────────────────────────────────────────────

func _acquire(p: Person, key: String, code: int) -> Dictionary:
	var pool: Array = _pool.get(key, [])
	var body: Dictionary = pool.pop_back() if not pool.is_empty() else _new_body(key)
	body.code = code
	var node: Node3D = body.node
	node.visible = true
	_tint(body, key, code)
	var st: Pose = _state[p.id]
	var ap: AnimationPlayer = body.anim
	ap.play(st.anim)
	ap.seek(fposmod(st.t, ap.get_animation(st.anim).length), true)
	_near[p.id] = body
	return body

func _release(id: int) -> void:
	var body: Dictionary = _near.get(id, {})
	if body.is_empty(): return
	var arc: Archer = body.get("archer")
	if arc:   # el cuerpo vuelve al montón: sin el gesto del cazador (el revisor: el próximo aparecía agachado)
		arc.crouch = 0.0
		arc.aim = 0.0
		arc.draw = 0.0
	_near.erase(id)
	var st: Pose = _state.get(id)
	var ap: AnimationPlayer = body.anim
	if st != null and ap.current_animation == st.anim: st.t = ap.current_animation_position
	(body.node as Node3D).visible = false
	if body.get("linea") != null: (body.linea as Node3D).visible = false   # la línea de pescar se va con él
	if body.get("rastrillo") != null: (body.rastrillo as Node3D).visible = false   # y el rastrillo (11d)
	var hold: ToolHold = body.get("tool_hold")
	if hold:   # y la herramienta de Gemini: el próximo que lo use no arranca con la del anterior (ni con la punta de su caña: el revisor)
		hold.kind = ""
		hold.tip = Vector3.INF
	if not _pool.has(body.key): _pool[body.key] = []
	_pool[body.key].append(body)

func _new_body(key: String) -> Dictionary:
	var node: Node3D = _scene(key).instantiate()
	add_child(node)
	var sks: Array = node.find_children("*", "Skeleton3D", true, false)
	if key.ends_with("_anciano"):   # el anciano encorvado, sobre cualquier animación (11.5·1)
		if not sks.is_empty(): (sks[0] as Skeleton3D).add_child(Stoop.new())
	var archer: Archer = null
	if not sks.is_empty():   # el cazador agachado y con el arco (12b): quieto en 0 para todos los demás
		archer = Archer.new()
		archer.body = node
		(sks[0] as Skeleton3D).add_child(archer)
	var body := {"node": node, "anim": node.find_children("*", "AnimationPlayer", true, false)[0],
		"mesh": node.find_children("*", "MeshInstance3D", true, false)[0], "key": key, "code": -1, "carry": "", "archer": archer}
	_add_carry_slots(body)   # antes que ToolHold, que usa el lugar del hombro (después no lo encontraba y el tronco seguía colgado del hueso: el usuario lo vio)
	if not sks.is_empty():   # la herramienta de Gemini en la mano (ToolGrips): el último, después de Stoop y Archer (lo de _add_carry_slots son enganches, no modificadores)
		var hold := ToolHold.new()
		hold.anim = body.anim
		(sks[0] as Skeleton3D).add_child(hold)
		body["tool_hold"] = hold
		var sh: MeshInstance3D = body.get("hombro")
		var sb := (sks[0] as Skeleton3D).find_bone(GEMINI_SHOULDER_BONE)
		if sh and sb >= 0 and _has_anim(key, ANIM_CARRY_WALK):   # con caminar_cargado, lo del hombro lo pone ToolHold donde lo puso Gemini (la mano lo sujeta ahí)
			sh.top_level = true
			hold.shoulder = [sh, sb, GEMINI_SHOULDER_AT]
	return body

## Dos lugares para lo que lleva: el hombro (tronco, piedra) y la mano (canasta, ración). El
## ajuste se mide con el cuerpo en la pose de caminar (la de reposo del modelo va inclinada).
func _add_carry_slots(body: Dictionary) -> void:
	var sks: Array = (body.node as Node).find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return
	var sk: Skeleton3D = sks[0]
	var ap: AnimationPlayer = body.anim
	ap.play(ANIM_WALK)
	ap.seek(0.0, true)
	for slot in [["hombro", SHOULDER_BONE], ["mano", HAND_BONE]]:
		var bi := sk.find_bone(slot[1])
		if bi < 0: continue
		var att := BoneAttachment3D.new()
		att.bone_name = slot[1]
		sk.add_child(att)
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		att.add_child(mi)
		var pose := sk.get_bone_global_pose(bi)
		var want := Transform3D(Basis(), pose.origin + (SHOULDER_UP if slot[0] == "hombro" else Vector3(0.0, -0.08, 0.04)))
		mi.transform = pose.affine_inverse() * want
		mi.visible = false
		body[slot[0]] = mi
	_add_hunter_gear(body, sk)
	_add_bandage(body, sk)
	_add_coat(body, sk)
	_add_apron(body, sk)

## La venda (12d; panel WOUNDED de docs/referencias/fase12/salud_4_curandero.jpg): blanca, en el antebrazo
## izquierdo (en la canilla la tapaba la falda de las mujeres), mientras le dure la cura y no haya sanado.
const BANDAGE_BONE := "mixamorigLeftForeArm"
func _add_bandage(body: Dictionary, sk: Skeleton3D) -> void:
	var bi := sk.find_bone(BANDAGE_BONE)
	if bi < 0: return
	var att := BoneAttachment3D.new()
	att.bone_name = BANDAGE_BONE
	sk.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = _bandage_mesh()
	mi.visible = false
	att.add_child(mi)
	# A medio antebrazo: el largo del hueso es el origen de la mano (Mixamo: va a lo largo de su +Y), en las unidades del esqueleto
	var fore := sk.get_bone_rest(sk.find_bone("mixamorigLeftHand")).origin.length() if sk.find_bone("mixamorigLeftHand") >= 0 else 0.28
	mi.position = Vector3(0.0, fore * 0.5, 0.0)   # a media muñeca y codo (el hueso va a lo largo de su +Y)
	mi.scale = Vector3.ONE * (fore / 0.28) * 0.72
	body["venda"] = mi

func _show_bandage(body: Dictionary, p: Person) -> void:
	var mi: MeshInstance3D = body.get("venda")
	if mi == null: return
	mi.visible = p.wounded and p.treated_until > float(Clock.day) + Clock.hour / 24.0 and p.health < 95.0

## El abrigo de piel (12e; panel CLOTHES de docs/referencias/fase12/caza_2_cuero_ropa.jpg): la capa de
## cuero sin mangas (como la del panel) sobre la espalda y los hombros, abierta adelante, con el cuello de
## pelo, pegada a la columna (Spine2). Las mangas no van: el brazo de arriba queda adentro de los hombros
## del torso de bloques y el antebrazo gira, y las cajas salían de costado. Las medidas van
## en largos de la columna hasta el cuello (`L`): así le queda igual al chico y al grande. No toca el script
## de los personajes (en conflicto entre ramas): es un agregado, como la venda.
const COAT_BONE := "mixamorigSpine2"
func _add_coat(body: Dictionary, sk: Skeleton3D) -> void:
	var bi := sk.find_bone(COAT_BONE)
	var ni := sk.find_bone("mixamorigNeck")
	if bi < 0 or ni < 0: return
	var length := sk.get_bone_rest(ni).origin.length()
	var att := BoneAttachment3D.new()
	att.bone_name = COAT_BONE
	sk.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = _coat_mesh()
	mi.scale = Vector3.ONE * length
	mi.visible = false
	att.add_child(mi)
	body["abrigo"] = mi

func _show_coat(body: Dictionary, p: Person) -> void:
	var mi: MeshInstance3D = body.get("abrigo")
	if mi == null: return
	mi.visible = Clothing.wearing(p.coat_until, float(Clock.day) + Clock.hour / 24.0)

## El abrigo, en unidades de largo de columna (+Y arriba por la columna, +Z el pecho, −Z la espalda), abierto
## adelante como el del panel CLOTHES: la espalda, el canesú sobre los hombros, dos solapas con el borde de
## pelo (se ve la túnica y el delantal en el medio) y el cuello de pelo sobre los hombros.
const COAT_W: float = 2.85       ## ancho
const COAT_TOP: float = 1.22     ## los hombros
const COAT_BOTTOM: float = -2.25 ## el ruedo (pasando la cadera)
const COAT_BACK: float = -0.95   ## la espalda del torso de bloques (arriba sobresale más que abajo)
const COAT_FRONT: float = 1.3    ## el pecho (el torso de bloques es hondo)
const COAT_FLAP: float = 0.7     ## ancho de cada solapa
func _coat_mesh() -> Mesh:
	if _carry_meshes.has("abrigo"): return _carry_meshes.abrigo
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leather := Color("7b4a2a").srgb_to_linear()
	var leather_d := Color("5e3720").srgb_to_linear()
	var fur := Color("c2a684").srgb_to_linear()
	var fur_d := Color("94795b").srgb_to_linear()
	var h := COAT_TOP - COAT_BOTTOM
	var depth := COAT_FRONT - COAT_BACK
	_box_into(st, Vector3(0.0, COAT_BOTTOM + h * 0.5, COAT_BACK - 0.07), Vector3(COAT_W, h, 0.14), leather)   # la espalda
	_box_into(st, Vector3(0.0, COAT_TOP + 0.04, (COAT_BACK + COAT_FRONT) * 0.5), Vector3(COAT_W, 0.16, depth + 0.16), leather)   # el canesú, sobre los hombros
	for sx in [-1.0, 1.0]:
		var x: float = sx * (COAT_W * 0.5 - COAT_FLAP * 0.5)
		_box_into(st, Vector3(x, COAT_BOTTOM + 0.35 + (h - 0.35) * 0.5, COAT_FRONT + 0.06), Vector3(COAT_FLAP, h - 0.35, 0.12), leather)   # la solapa
		_box_into(st, Vector3(sx * (COAT_W * 0.5 - COAT_FLAP - 0.05), COAT_BOTTOM + 0.35 + (h - 0.35) * 0.5, COAT_FRONT + 0.1), Vector3(0.16, h - 0.35, 0.14), fur_d)   # el borde de pelo
		_box_into(st, Vector3(sx * (COAT_W * 0.5 + 0.06), COAT_BOTTOM + h * 0.5, (COAT_BACK + COAT_FRONT) * 0.5), Vector3(0.12, h, depth + 0.1), leather_d)   # el costado
	_box_into(st, Vector3(0.0, COAT_BOTTOM + 0.1, COAT_BACK - 0.06), Vector3(COAT_W + 0.08, 0.22, 0.18), leather_d)   # el ruedo de atrás
	# El cuello de pelo, mullido, sobre los hombros alrededor del cuello
	for k in 10:
		var a := float(k) / 10.0 * TAU
		var pos := Vector3(sin(a) * 0.9, COAT_TOP + 0.2 + (0.06 if cos(a) < 0.0 else 0.0), cos(a) * 0.85 + (COAT_BACK + COAT_FRONT) * 0.5)
		_box_into(st, pos, Vector3(0.5, 0.36, 0.42), fur if k % 2 == 0 else fur_d)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	st.set_material(mat)
	var m := st.commit()
	_carry_meshes["abrigo"] = m
	return m

func _bandage_mesh() -> Mesh:
	if _carry_meshes.has("venda"): return _carry_meshes.venda
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color("efeae0").srgb_to_linear()
	var fold := Color("d9d2c3").srgb_to_linear()
	_box_along(st, Vector3(0.0, -0.09, 0.0), Vector3(0.0, 0.09, 0.0), 0.235, white)   # la venda, alrededor del antebrazo (más ancha que el brazo de bloques)
	_box_along(st, Vector3(0.0, -0.025, 0.0), Vector3(0.0, 0.025, 0.0), 0.245, fold)   # una vuelta marcada
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	st.set_material(mat)
	var m := st.commit()
	_carry_meshes["venda"] = m
	return m

## Dónde va lo que `id` lleva sobre los hombros (12b: el ciervo cargado lo dibuja WildlifeView ahí): en el
## medio de los dos hombros, apenas detrás de la nuca (salmar_fauna.py lo probó a 1,42 m y 0,16 m atrás),
## mirando para donde va. INF si no existe.
const SHOULDERS_UP: float = 1.42
const SHOULDERS_BACK: float = 0.16
func shoulder_xf(id: int) -> Transform3D:
	var p := people.get_person(id) if people else null
	if p == null: return Transform3D(Basis(), Vector3.INF)
	var st: Pose = _state.get(id)
	var yaw: float = st.yaw if st else (atan2(p.heading.x, p.heading.z) if p.heading.length() > 0.01 else 0.0)
	var s := Person.age_scale(p.age(float(Clock.day)))
	var back := Vector3(sin(yaw), 0.0, cos(yaw)) * -SHOULDERS_BACK * s
	var y: float = st.y if st else p.position.y
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.position.x, y, p.position.z) + Vector3.UP * SHOULDERS_UP * s + back)

## El arco (en la mano izquierda) y el carcaj (en la espalda) del cazador (12b; panel THE HUNTER de
## docs/referencias/fase12/caza_1_cazador.jpg). Escondidos salvo en quien es cazador (_show_hunter).
const BOW_HAND := "mixamorigLeftHand"
const QUIVER_BONE := "mixamorigSpine2"
const BOW_LEN: float = 1.35
const BOW_BEND: float = 0.15       ## cuánto se curva el arco en reposo (del agarre a la línea de las puntas)
const BOW_BEND_TENSE: float = 0.1  ## y cuánto más, tensado
func _add_hunter_gear(body: Dictionary, sk: Skeleton3D) -> void:
	for e in [["arco", BOW_HAND], ["carcaj", QUIVER_BONE]]:
		var bi := sk.find_bone(String(e[1]))
		if bi < 0: continue
		var att := BoneAttachment3D.new()
		att.bone_name = String(e[1])
		sk.add_child(att)
		var mi := MeshInstance3D.new()
		mi.mesh = _bow_mesh(0.0) if e[0] == "arco" else _quiver_mesh()
		mi.visible = false
		att.add_child(mi)
		if e[0] == "arco": mi.top_level = true   # se pone en el mundo (_place_bow): vertical, no a lo largo de la mano
		body[e[0]] = mi
		body[e[0] + "_att"] = att
	var strings: Array = []   # la cuerda: dos tramos de las puntas del arco a la mano derecha (o derecha, sin tensar)
	for k in 2:
		var c := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.012, 0.012, 1.0)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("e9e1cf")
		sm.roughness = 0.7
		bm.material = sm
		c.mesh = bm
		c.top_level = true
		c.visible = false
		sk.add_child(c)
		strings.append(c)
	body["cuerda"] = strings

## Lo que ve del cazador (12b): el carcaj si es cazador; el arco en la mano mientras caza (no con el
## ciervo al hombro); el gesto (Archer) según el paso, suavizado: agachado al acechar, el arco arriba y la
## cuerda tirando hasta la mejilla al apuntar.
var pose_override := {}             ## id → Vector3(agachado, arco, cuerda): las sondas fijan el gesto del cazador (12b)
func _show_hunter(body: Dictionary, p: Person, delta: float) -> void:
	var forced: bool = pose_override.has(p.id)
	var hunter: bool = forced or (p.job >= 0 and _is_hunter(p) and p.bow_shots > 0)   # 7-dic (Archery): el arco y el carcaj, si tiene arco
	var bow: MeshInstance3D = body.get("arco")
	var quiver: MeshInstance3D = body.get("carcaj")
	var watching: bool = String(p.current_step().get("k", "")) == "vigilar" and not p.walking   # el vigía arriba de la torre, con el arco en la mano (revisión de Gemini, 8-dic)
	var hunting: bool = forced or (hunter and p.carry == "" and (watching or p.plan.slice(p.step).any(func(x): return String(x.get("k", "")) == "cazar")))
	if quiver: quiver.visible = hunter
	var arc: Archer = body.get("archer")
	var want: Vector3 = pose_override[p.id] if forced else (hunt_pose(p.current_step(), p.step_t) if hunting else Vector3.ZERO)
	if bow:
		bow.visible = hunting
		var strings: Array = body.get("cuerda", [])
		for c in strings: (c as Node3D).visible = hunting
		if hunting:
			var tense := (arc.draw if arc else want.z) > 0.5
			if bool(body.get("arco_tenso", false)) != tense:
				body.arco_tenso = tense
				bow.mesh = _bow_mesh(1.0 if tense else 0.0)
			_place_bow(body, bow, arc.aim if arc else want.y, arc.draw if arc else want.z, 1.0 if tense else 0.0)
	if arc == null: return
	var k := clampf(delta * 3.5, 0.0, 1.0)
	arc.crouch = lerpf(arc.crouch, want.x, k)
	arc.aim = lerpf(arc.aim, want.y, clampf(delta * 6.0, 0.0, 1.0))
	arc.draw = want.z if want.z < arc.draw else lerpf(arc.draw, want.z, clampf(delta * 5.0, 0.0, 1.0))   # al soltar, la cuerda vuelve de golpe
	if not hunting and arc.crouch < 0.01: arc.crouch = 0.0
	if not hunting and arc.aim < 0.01: arc.aim = 0.0

## El gesto del cazador en este paso (puro): Vector3(agachado, arco arriba, cuerda tensa), cada uno 0 … 1.
static func hunt_pose(st: Dictionary, step_t: float) -> Vector3:
	match String(st.get("k", "")):
		"ir": return Vector3(1.0, 0.3, 0.0) if String(st.get("anim", "")) == "acechar" else Vector3.ZERO   # agachado, el arco listo adelante
		"cazar":
			match String(st.get("fase", "")):
				"apuntar": return Vector3(0.55, 1.0, clampf((step_t - 0.35) / (Hunting.DRAW_S - 0.6), 0.0, 1.0))
				_: return Vector3(1.0, 0.3, 0.0)   # esperando agachado que la manada se calme
		"vigilar":   # el vigía en la torre (8-dic): parado, el arco listo; con algo a tiro, tensa hasta soltar
			if st.get("apunta", false) == true: return Vector3(0.0, 1.0, clampf((float(st.get("tiro", 0.0)) - 0.35) / (Hunting.DRAW_S - 0.6), 0.0, 1.0))
			return Vector3(0.0, 0.3, 0.0)
	return Vector3.ZERO

func _is_hunter(p: Person) -> bool:
	var s: Dictionary = sim.sites.get_site(p.job) if sim and sim.sites else {}
	var info: Dictionary = Sites.BUILDINGS.get(String(s.tipo), {}) if not s.is_empty() else {}
	return bool(info.get("caza", false)) or bool(info.get("vigia", false))   # el vigía también lleva arco y carcaj (revisión de Gemini, 8-dic)

## El arco en el puño izquierdo, en el mundo: siempre de pie, con el vientre hacia adelante (para donde
## mira) y la cuerda hacia el cuerpo; apuntando, un poco ladeado como los arqueros. La cuerda va de punta
## a punta y, tensando, hasta la mano derecha (sigue a la mano: el tiro y la mejilla se ven juntos).
func _place_bow(body: Dictionary, bow: MeshInstance3D, aim: float, draw: float, bent: float) -> void:
	var att: Node3D = body.get("arco_att")
	var node: Node3D = body.node
	if att == null: return
	var face := node.global_transform.basis.orthonormalized()
	var b := face * Basis(Vector3.BACK, -0.22 * aim) * Basis(Vector3.RIGHT, -0.12 * (1.0 - aim))   # ladeado al apuntar; colgando, la punta de arriba un poco adelante
	var grip_z := BOW_BEND + BOW_BEND_TENSE * bent
	bow.global_transform = Transform3D(b, att.global_position - b * Vector3(0.0, 0.0, grip_z))
	var strings: Array = body.get("cuerda", [])
	if strings.size() < 2: return
	var top: Vector3 = bow.global_transform * Vector3(0.0, BOW_LEN * 0.5, 0.0)
	var bot: Vector3 = bow.global_transform * Vector3(0.0, -BOW_LEN * 0.5, 0.0)
	var nock := (top + bot) * 0.5
	var hand: MeshInstance3D = body.get("mano")
	if hand and draw > 0.05: nock = nock.lerp(hand.get_parent().global_position, clampf(draw * 1.3, 0.0, 1.0))
	_stretch(strings[0], top, nock)
	_stretch(strings[1], nock, bot)

## Una caja de largo 1 (en z) estirada de `a` a `b`.
static func _stretch(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	if d.length() < 0.001: return
	var z := d.normalized()
	var basis := Basis.looking_at(z, Vector3.UP if absf(z.y) < 0.99 else Vector3.RIGHT)
	n.global_transform = Transform3D(basis.scaled_local(Vector3(1.0, 1.0, d.length())), (a + b) * 0.5)

## El arco (12b), por tramos facetados: dos palas que se curvan desde el agarre envuelto; la cuerda
## clara de punta a punta. `tense`: 0 en reposo, 1 tensado (la cuerda atrás y las palas más curvas).
func _bow_mesh(tense: float) -> Mesh:
	var key := "arco_%d" % roundi(tense)
	if _carry_meshes.has(key): return _carry_meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color("6e4a2a").srgb_to_linear()
	var grip := Color("3d2a1a").srgb_to_linear()
	var bend := BOW_BEND + BOW_BEND_TENSE * tense
	var pts: Array = []
	for i in 9:
		var u := float(i) / 8.0 * 2.0 - 1.0          # de una punta (−1) a la otra (+1)
		pts.append(Vector3(0.0, u * BOW_LEN * 0.5, bend * (1.0 - u * u)))   # +z: hacia adelante (el vientre del arco)
	for i in 8: _box_along(st, pts[i], pts[i + 1], 0.034 - 0.012 * absf(float(i) - 3.5) / 3.5, wood)
	_box_along(st, Vector3(0.0, -0.07, bend), Vector3(0.0, 0.07, bend), 0.05, grip)   # la cuerda va aparte (_place_bow): llega a la mano
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	st.set_material(mat)
	var m := st.commit()
	_carry_meshes[key] = m
	return m

## El carcaj de cuero a la espalda (12b), con las plumas de las flechas asomando.
func _quiver_mesh() -> Mesh:
	if _carry_meshes.has("carcaj"): return _carry_meshes.carcaj
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leather := Color("5e3d22").srgb_to_linear()
	var shaft := Color("b89a6a").srgb_to_linear()
	var feather := Color("d8d2c4").srgb_to_linear()
	var tilt := Basis(Vector3.BACK, 0.45)   # cruzado en la espalda, de la cadera derecha al hombro izquierdo
	var back := Vector3(0.0, 0.0, -0.17)
	_box_along(st, back + tilt * Vector3(0, -0.3, 0), back + tilt * Vector3(0, 0.22, 0), 0.11, leather)
	for k in 5:
		var off := Vector3((k - 2) * 0.022, 0.0, (k % 2) * 0.02 - 0.01)
		_box_along(st, back + tilt * (Vector3(0, 0.22, 0) + off), back + tilt * (Vector3(0, 0.36, 0) + off), 0.012, shaft)
		_box_along(st, back + tilt * (Vector3(0, 0.33, 0) + off), back + tilt * (Vector3(0, 0.41, 0) + off), 0.026, feather)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	st.set_material(mat)
	var m := st.commit()
	_carry_meshes["carcaj"] = m
	return m

## El delantal oscuro del mercader (10·4, panel 3 de logistica_3_mercado.jpg): como el de la aldeana
## del modelo (salmar_personaje_bloques.py, "delantal" en la cadera y "delantal_pecho"), pegado a los
## mismos huesos, y solo a la vista en quien atiende un puesto (_place_near), sea él o ella.
func _add_apron(body: Dictionary, sk: Skeleton3D) -> void:
	var parts: Array = []
	for piece in [["mixamorigHips", Vector3(0.0, -0.19, 0.205), Vector3(0.32, 0.33, 0.03)], ["mixamorigSpine2", Vector3(0.0, 0.06, 0.168), Vector3(0.24, 0.18, 0.025)]]:   # apenas adelante y más grande que el de la aldeana, que queda tapado
		var bi := sk.find_bone(piece[0])
		if bi < 0: continue
		var att := BoneAttachment3D.new()
		att.bone_name = piece[0]
		sk.add_child(att)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = piece[2]
		bm.material = _apron_mat()
		mi.mesh = bm
		var pose := sk.get_bone_global_pose(bi)
		mi.transform = pose.affine_inverse() * Transform3D(Basis(), pose.origin + (piece[1] as Vector3))
		mi.visible = false
		att.add_child(mi)
		parts.append(mi)
	body["delantal"] = parts
	body["con_delantal"] = false

var _apron_material: StandardMaterial3D = null
func _apron_mat() -> StandardMaterial3D:
	if _apron_material == null:
		_apron_material = StandardMaterial3D.new()
		_apron_material.albedo_color = Color("4a3f36").srgb_to_linear()   # el pardo oscuro de la referencia
		_apron_material.roughness = 0.95
	return _apron_material

func _show_apron(body: Dictionary, on: bool) -> void:
	if bool(body.get("con_delantal", false)) == on: return
	body["con_delantal"] = on
	for mi in body.get("delantal", []): (mi as MeshInstance3D).visible = on

## ¿Atiende un puesto de mercado? (su puesto de trabajo es uno; 10·4). Los puestos se cuentan una vez
## por segundo, no por persona y por cuadro (get_site recorre todas las obras).
var _stall_ids := {}
var _stall_t := -INF
func _is_merchant(p: Person) -> bool:
	if p.job < 0 or sim == null or sim.sites == null: return false
	if absf(_game_t - _stall_t) > 1.0:
		_stall_t = _game_t
		_stall_ids.clear()
		for s in sim.sites.sites:
			if Market.is_stall(s): _stall_ids[int(s.id)] = true
	return _stall_ids.has(int(p.job))

## Cómo lleva el mercader lo suyo (puro; panel 3 de logistica_3_mercado.jpg): la comida, en el canasto
## grande colgado de la mano, con lo que trae a la vista ("canasto:<comida>"); la leña, el atado grande a
## la espalda; el agua, en el balde como todos. Lo demás, como cualquiera.
static func stall_carry(kind: String, n: int = 2) -> String:
	if kind == "pescado_fresco": return kind   # el fresco (a su casa) va en su canasta de pescador
	if Stocks.is_food(kind) and n >= 2: return "canasto:" + kind   # una sola ración (la que va a comer) va en la mano, como cualquiera
	if kind == "leña": return "atado_espalda"
	return kind

## Muestra lo que lleva (o nada): tronco o piedra al hombro, canasta o ración en la mano; y
## mientras tala o pica, el hacha o el pico en la mano.
func _show_carry(body: Dictionary, kind: String, n: int, tool: String = "") -> void:
	if tool != "":
		kind = tool
		n = 1
	var want := "%s:%s:%s:%s" % [kind, shoulder_kind(kind, n), carried_as(kind, n), tool]   # lo que se dibuja (el revisor: 4 y 6 daban la misma)
	if body.get("carry", "") == want: return
	body.carry = want
	var sh: MeshInstance3D = body.get("hombro")
	var hd: MeshInstance3D = body.get("mano")
	if sh == null or hd == null: return
	var on_sh := shoulder_kind(kind, n)
	sh.visible = on_sh != ""
	hd.visible = kind != "" and not sh.visible
	if sh.visible: sh.mesh = _carry_mesh(on_sh)
	if hd.visible: hd.mesh = _tool_mesh(kind) if kind in ["hacha", "pico", "martillo", "caña", "rastrillo", "azada", "hoz", "mayal", "pala", "cuchillo"] else _carry_mesh(carried_as(kind, n))   # el pescado, en su canasta; el agua, en el balde

## El hacha o el pico (9.1): el mango sale del puño hacia adelante y la cabeza va en la punta.
func _tool_mesh(kind: String) -> Mesh:
	if _carry_meshes.has(kind): return _carry_meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color("7a5634").srgb_to_linear()
	var iron := Color("5b5b5e").srgb_to_linear()
	if kind == "caña":   # la caña de pescar (11b): un palo largo y fino que sube hacia adelante, más fino en la punta
		var dir := Vector3(0.0, sin(ROD_TILT), cos(ROD_TILT))
		for k in 4:
			_box_along(st, dir * (ROD_LEN * k / 4.0 - 0.25), dir * (ROD_LEN * (k + 1) / 4.0 - 0.25), 0.034 - 0.006 * k, wood)
		_box_along(st, dir * -0.25, dir * 0.12, 0.05, Color("4a3220").srgb_to_linear())   # el mango, más oscuro
	elif kind == "rastrillo":   # el rastrillo del salinero (11d): recto a lo largo de +z (lo apunta _show_rake), el peine con dientes
		var dark := Color("5a3e24").srgb_to_linear()
		_box_along(st, Vector3(0.0, 0.0, -0.3), Vector3(0.0, 0.0, RAKE_LEN), 0.032, wood)
		_box_into(st, Vector3(0.0, 0.02, RAKE_LEN), Vector3(0.5, 0.05, 0.06), dark)   # el travesaño
		for k in 7:
			_box_along(st, Vector3(-0.21 + k * 0.07, 0.0, RAKE_LEN), Vector3(-0.21 + k * 0.07, -0.12, RAKE_LEN + 0.02), 0.018, dark)
	elif kind == "azada":   # la azada de arar (la siembra, panel 2): mango largo y la hoja para abajo en la punta
		_box_along(st, Vector3(0.0, 0.0, -0.25), Vector3(0.0, 0.0, 1.02), 0.034, wood)
		_box_into(st, Vector3(0.0, -0.1, 1.02), Vector3(0.18, 0.22, 0.03), iron)
	elif kind == "hoz":     # la hoz (panel 4): el mango corto y la hoja en media luna hacia arriba
		var steel := Color("8c8f94").srgb_to_linear()
		_box_along(st, Vector3(0.0, 0.0, -0.08), Vector3(0.0, 0.0, 0.24), 0.034, Color("4a3220").srgb_to_linear())
		var arc := [Vector3(0.0, 0.0, 0.24), Vector3(0.0, 0.06, 0.38), Vector3(0.0, 0.17, 0.45), Vector3(0.0, 0.28, 0.4), Vector3(0.0, 0.33, 0.28), Vector3(0.0, 0.3, 0.17)]
		for k in arc.size() - 1: _box_along(st, arc[k], arc[k + 1], 0.024 - 0.002 * k, steel)
	elif kind == "pala":   # la pala de cavar la tumba (11.5·4c): el mango con su travesaño arriba y la hoja de hierro en la punta, en línea
		_box_along(st, Vector3(0.0, 0.0, -0.3), Vector3(0.0, 0.0, 0.9), 0.034, wood)
		_box_into(st, Vector3(0.0, 0.0, -0.3), Vector3(0.16, 0.035, 0.035), wood)   # el travesaño del puño
		_box_into(st, Vector3(0.0, 0.0, 1.03), Vector3(0.2, 0.03, 0.26), iron)       # la hoja
		_box_into(st, Vector3(0.0, 0.0, 0.9), Vector3(0.07, 0.05, 0.06), iron)       # el cubo donde entra el mango
	elif kind == "cuchillo":   # el cuchillo de carnear (12b): el mango y la hoja corta, adelante del puño
		_box_along(st, Vector3(0.0, 0.0, -0.06), Vector3(0.0, 0.0, 0.07), 0.032, Color("4a3220").srgb_to_linear())
		_box_into(st, Vector3(0.0, -0.005, 0.16), Vector3(0.012, 0.045, 0.18), Color("b8bcc0").srgb_to_linear())
	elif kind == "mayal":   # el mayal (panel 8): el mango largo y el palo corto atado en la punta, colgando
		_box_along(st, Vector3(0.0, 0.0, -0.3), Vector3(0.0, 0.0, 0.86), 0.034, wood)
		_box_into(st, Vector3(0.0, 0.0, 0.89), Vector3(0.05, 0.05, 0.06), iron)
		_box_along(st, Vector3(0.0, 0.0, 0.92), Vector3(0.0, -0.3, 1.26), 0.045, Color("5a3e24").srgb_to_linear())
	else:
		_box_into(st, Vector3(0.0, 0.0, 0.32), Vector3(0.045, 0.045, 0.78), wood)   # el mango, de 0.78 m
	if kind in ["caña", "rastrillo", "azada", "hoz", "mayal", "pala", "cuchillo"]: pass   # la pala tiene su hoja (el revisor: le caía la barra del pico encima)
	elif kind == "hacha":
		_box_into(st, Vector3(0.0, -0.08, 0.66), Vector3(0.035, 0.2, 0.14), iron)   # la hoja, para abajo
	elif kind == "martillo":
		_box_into(st, Vector3(0.0, 0.0, 0.7), Vector3(0.09, 0.16, 0.09), wood)       # un mazo de madera
	else:
		_box_into(st, Vector3(0.0, 0.0, 0.68), Vector3(0.04, 0.42, 0.05), iron)     # el pico, de punta a punta
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	st.set_material(mat)
	var m := st.commit()
	_carry_meshes[kind] = m
	return m

## Una caja fina de `a` a `b` (un tramo de la caña).
static func _box_along(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	var basis := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
	var h := Vector3(w, w, d.length()) * 0.5
	var c := (a + b) * 0.5
	var faces := [
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)], [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)], [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)], [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]]
	for f in faces:
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(c + basis * ((f[k] as Vector3) * h))

## La caña y la línea de pescar (11b). La caña va en el mundo, en el puño, apuntando hacia el
## agua que mira y levantada ROD_TILT: puesta en el hueso de la mano quedaba para atrás (la mano
## gira mucho al levantar los brazos). La línea baja con una curva desde la punta hasta la boya.
## `st` es el paso de pescar (sin él, se esconde). Una por cuerpo de cerca.
## El rastrillo del salinero (11d): como la caña, se pone en el mundo y no en la mano (la mano de
## la animación lo apuntaba al cielo): desde el puño hasta el fondo del estanque de adelante, así
## sigue a los brazos cuando estiran y tiran la sal.
func _show_rake(body: Dictionary, st: Dictionary) -> void:
	var rk: MeshInstance3D = body.get("rastrillo")
	if st.is_empty():
		if rk: rk.visible = false
		return
	var hd: MeshInstance3D = body.get("mano")
	if hd == null: return
	if rk == null:
		rk = MeshInstance3D.new()
		rk.name = "Rastrillo"
		rk.mesh = _tool_mesh("rastrillo")
		add_child(rk)
		body["rastrillo"] = rk
	rk.visible = true
	var hand: Vector3 = hd.global_transform.origin
	var to := Vector3(SaveGame.num(st, "mx"), 0.0, SaveGame.num(st, "mz"))
	var fwd := Vector3(to.x - hand.x, 0.0, to.z - hand.z)
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var floor_y: float = (terrain.ground_height(hand.x, hand.z) if terrain else hand.y - 1.0) + 0.1   # el fondo de los estanques
	var tilt := asin(clampf((hand.y - floor_y) / RAKE_LEN, 0.15, 0.95))
	var dir := (fwd * cos(tilt) + Vector3.DOWN * sin(tilt)).normalized()
	rk.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), hand)   # su +z, hacia el estanque

## `pro`: va la caña de Gemini (ToolHold); la de antes no se dibuja y el sedal sale de `pro_tip`, su punta (sin ella, el
## primer cuadro, no hay sedal).
func _show_line(body: Dictionary, st: Dictionary, pro: bool = false, pro_tip: Vector3 = Vector3.INF) -> void:
	var line: MeshInstance3D = body.get("linea")
	if st.is_empty():
		if line: line.visible = false
		return
	var hd: MeshInstance3D = body.get("mano")
	if hd == null: return
	if line == null:
		line = MeshInstance3D.new()
		line.name = "LineaDePescar"
		line.mesh = ImmediateMesh.new()
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		line.material_override = m
		add_child(line)
		body["linea"] = line
		var bob := MeshInstance3D.new()   # la boya: roja arriba, blanca abajo
		var sph := SphereMesh.new()
		sph.radius = 0.06
		sph.height = 0.12
		sph.radial_segments = 8
		sph.rings = 4
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color("c8352a")
		bm.roughness = 0.6
		sph.material = bm
		bob.mesh = sph
		bob.name = "Boya"
		line.add_child(bob)
		var rod := MeshInstance3D.new()   # la caña
		rod.name = "Cana"
		rod.mesh = _tool_mesh("caña")
		line.add_child(rod)
		var ring := MeshInstance3D.new()   # el anillo en el agua donde cae la línea (la referencia)
		ring.name = "Onda"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.16
		tm.outer_radius = 0.19
		tm.rings = 16
		tm.ring_segments = 3
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = Color(0.9, 0.95, 1.0, 0.55)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.material = rm
		ring.mesh = tm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		line.add_child(ring)
	line.visible = true
	var to := Vector3(SaveGame.num(st, "mx"), 0.0, SaveGame.num(st, "mz"))
	var hand: Vector3 = hd.global_transform.origin
	to.y = maxf(terrain.water_level_at(to.x, to.z), terrain.ground_height(to.x, to.z)) if terrain else hand.y - 1.5
	var fwd := Vector3(to.x - hand.x, 0.0, to.z - hand.z)
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var rod_node := line.get_child(1) as Node3D
	rod_node.global_transform = Transform3D(Basis.looking_at(-fwd, Vector3.UP), hand)   # su +z mira al agua
	rod_node.visible = not pro
	if pro and pro_tip == Vector3.INF:   # la caña de Gemini todavía no se puso (el primer cuadro): el sedal, el próximo
		line.visible = false
		return
	var tip: Vector3 = pro_tip if pro else rod_node.global_transform * (Vector3(0.0, sin(ROD_TILT), cos(ROD_TILT)) * (ROD_LEN - 0.25))
	var im := line.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for k in 9:   # cae con una curva
		var f := k / 8.0
		var q := tip.lerp(to, f)
		q.y -= sin(f * PI) * 0.35
		im.surface_set_color(Color(0.12, 0.10, 0.08))
		im.surface_add_vertex(q)
	im.surface_end()
	(line.get_child(0) as Node3D).global_position = to + Vector3(0.0, 0.02 + sin(_game_t * 4.0) * 0.015, 0.0)
	var ring := line.get_child(2) as Node3D   # se abre despacio y vuelve a empezar
	var k := fmod(_game_t * 0.7, 1.0)
	ring.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * (0.6 + k * 1.6)), to + Vector3(0.0, 0.01, 0.0))

static func _box_into(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)], [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)], [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)], [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]]
	for f in faces:
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(c + (f[k] as Vector3) * h)

var _carry_meshes := {}
func _carry_mesh(kind: String) -> Mesh:
	if _carry_meshes.has(kind): return _carry_meshes[kind]
	if kind == "leña":   # un atado de leña partida al hombro, atado con soga (11a)
		var bundle := _firewood_mesh()
		_carry_meshes[kind] = bundle
		return bundle
	if kind == "balde":   # el balde de agua (10b): duelas de madera, dos aros y el agua arriba
		var bk := _bucket_mesh()
		_carry_meshes[kind] = bk
		return bk
	if kind.begins_with("cuerpo_"):   # el muerto en su mortaja, al hombro (11.5·4c)
		var shroud := _shroud_mesh(float(kind.substr(7)) / 100.0)
		_carry_meshes[kind] = shroud
		return shroud
	if kind == "saco":   # el saco de comida al hombro (10c, panel 6 de docs/referencias/fase10)
		var sack := _sack_mesh()
		_carry_meshes[kind] = sack
		return sack
	if kind in ["gavilla", "lino", "semillas"]:   # la siembra (panel 3 y 7 de siembra_4_trabajo.jpg)
		var fm := _bundle_mesh(kind)
		_carry_meshes[kind] = fm
		return fm
	if kind == "canasta_pescado":   # la canasta de mimbre con pescados (11b, panel 5 de la referencia)
		var fb := _fish_basket_mesh()
		_carry_meshes[kind] = fb
		return fb
	if kind.begins_with("canasto:"):   # el canasto del mercader con lo que lleva al puesto (10·4, panel 3)
		var mb := _market_basket_mesh(kind.substr(8))
		_carry_meshes[kind] = mb
		return mb
	if kind == "atado_espalda":   # el atado grande de leña del mercader, a la espalda (10·4, panel 3)
		var bb := _back_bundle_mesh()
		_carry_meshes[kind] = bb
		return bb
	if kind == "piedra":   # una piedra de verdad (la del suelo, gris), no una caja del color de la piel
		var stone := _stone_mesh()
		if stone:
			_carry_meshes[kind] = stone
			return stone
	var mat := StandardMaterial3D.new()
	mat.albedo_color = CARRY_COLORS.get(kind, CARRY_COLORS["bayas"]).srgb_to_linear()
	mat.roughness = 0.9
	var m: PrimitiveMesh
	match kind:
		"madera":   # un tronco de 1,1 m a lo largo del cuerpo (de adelante hacia atrás)
			var c := CylinderMesh.new()
			c.top_radius = 0.09
			c.bottom_radius = 0.1
			c.height = 1.1
			c.radial_segments = 7
			c.rings = 1
			m = c
		"canasta":
			var c := CylinderMesh.new()
			c.top_radius = 0.15
			c.bottom_radius = 0.11
			c.height = 0.17
			c.radial_segments = 8
			c.rings = 1
			m = c
		_:
			var b := BoxMesh.new()
			b.size = Vector3(0.13, 0.08, 0.1)
			m = b
	m.material = mat
	if kind == "madera":   # acostado: el eje del cilindro (Y) va hacia adelante (Z)
		var am := ArrayMesh.new()
		var arr := m.get_mesh_arrays()
		var rot := Basis(Vector3.RIGHT, PI * 0.5)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in vs.size():
			vs[i] = rot * vs[i]
			ns[i] = rot * ns[i]
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		arr[Mesh.ARRAY_TANGENT] = null
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, mat)
		_carry_meshes[kind] = am
		return am
	_carry_meshes[kind] = m
	return m

## El atado de leña al hombro (panel 3 de docs/referencias/fase11/lena_11a.jpg): seis leños
## partidos en pirámide, a lo largo del cuerpo como el tronco, con la corteza a los costados, las
## puntas claras y dos vueltas de soga. Sobre el hombro derecho y AFUERA de la cabeza (que en
## estos aldeanos es un cubo grande: el punto del hombro queda adentro de ella). El tronco se ve
## porque es largo y asoma; el atado de antes, chico y centrado ahí, no se veía nunca.
func _firewood_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut := Color("dcbb86").srgb_to_linear()
	var face := Color("b98a52").srgb_to_linear()
	var barks := [Color("6b4a2e").srgb_to_linear(), Color("57391f").srgb_to_linear()]
	var rope := Color("9a8158").srgb_to_linear()
	var w := 0.085
	var cx := -0.28            # el derecho es −x (el modelo mira a +z); afuera de la cabeza
	var cy := -0.04            # apoyado sobre el hombro
	var rows := [[-1.0, 0.0, 1.0], [-0.5, 0.5], [0.0]]
	var k := 0
	for r in rows.size():
		for x in rows[r]:
			var c := Vector3(cx + float(x) * w * 1.02, cy + float(r) * w * 0.92, (0.035 if k % 2 else -0.035))
			_split_into(st, c, Vector3(w, w * 0.9, 0.72), barks[k % 2], face if r == 2 else barks[(k + 1) % 2], cut)
			k += 1
	for z in [-0.17, 0.17]:   # la soga: una vuelta alrededor de todo el atado
		_box_into(st, Vector3(cx, cy + w * 0.92, z), Vector3(w * 3.25, w * 2.95, 0.035), rope)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	st.set_material(mat)
	return st.commit()

## Un leño partido como caja: las dos puntas (±z) del color del corte, arriba `top` (la cara
## partida o la corteza) y los costados y abajo de corteza.
static func _split_into(st: SurfaceTool, c: Vector3, size: Vector3, bark: Color, top: Color, cut: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)], [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)], [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)], [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]]
	var cols := [cut, cut, bark, bark, top, bark]
	for i in faces.size():
		for q in [0, 1, 2, 0, 2, 3]:
			st.set_color(cols[i])
			st.add_vertex(c + (faces[i][q] as Vector3) * h)

## La canasta de mimbre con pescados, en la mano a la cadera (11b): tablitas de mimbre en ronda,
## el fondo y el borde, y tres pescados plateados de lomo oscuro asomando con las colas afuera.
## Cómo se lleva en la mano (puro): el pescado en su canasta, el agua en el balde, varias cosas en
## una canasta, una sola como es.
## Lo que va al hombro (puro): el tronco, la piedra, la leña y la bolsa de sal; y la comida que se lleva al granero
## (10c: GRANARY_CARRY raciones o más), en un saco de arpillera. Las manzanas van en canasta, en la
## mano (la referencia). "" si va en la mano.
static func shoulder_kind(kind: String, n: int) -> String:
	if kind == "cuerpo": return "cuerpo_%d" % clampi(int(round(float(n) / 10.0)) * 10, 40, 100)   # el muerto al hombro (11.5·4c); `n`: su tamaño en %
	if kind in ["madera", "piedra", "leña", "gavilla", "lino", "semillas", "atado_espalda"]: return kind   # la siembra: la gavilla y el lino al hombro, la bolsa de semillas al sembrar; el atado grande del mercader (10·4)
	if kind.begins_with("canasto:"): return ""   # el canasto del mercader va en la mano (10·4)
	if kind == "grano": return "saco"   # el grano trillado, en su bolsa
	if kind == "sal": return "saco"   # la bolsa de sal al hombro (11d y 11e, panel 3 de la referencia de la sal)
	if kind == "carbon": return "saco"   # la bolsa de carbón al hombro (7-dic, panel 3 de la referencia de la carbonera)
	if Stocks.is_food(kind) and n >= PeopleBalance.GRANARY_CARRY and kind != "manzanas": return "saco"
	return ""

## El muerto en su mortaja al hombro (11.5·4c; como en Farthest Frontier, lo lleva uno solo): la
## mortaja del suelo (salmar_mortaja.py) de largo sobre el hombro derecho, afuera de la cabeza como el
## saco, las piernas adelante y la cabeza atrás, un poco caída. `k`: su tamaño (un chico, menos).
const SHROUD := "res://assets/props/mortaja.glb"
const SHROUD_TILT: float = -0.2      ## rad: la cabeza (atrás) más baja que los pies
func _shroud_mesh(k: float) -> Mesh:
	var am := ArrayMesh.new()
	if not ResourceLoader.exists(SHROUD): return am
	var scene: Node = (load(SHROUD) as PackedScene).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0] if not scene.find_children("*", "MeshInstance3D", true, false).is_empty() else null
	if mi != null:
		var xf := Transform3D(Basis(Vector3.RIGHT, SHROUD_TILT) * Basis.from_scale(Vector3(k, k, k)), Vector3(-0.42, -0.16, -0.05 * k))   # afuera de la cabeza (un cubo grande: con -0.3 la atravesaba)
		for i in mi.mesh.get_surface_count():
			var st := SurfaceTool.new()
			st.append_from(mi.mesh, i, xf)
			st.set_material(mi.mesh.surface_get_material(i) if mi.get_surface_override_material(i) == null else mi.get_surface_override_material(i))
			st.commit(am)
	scene.free()
	return am

## El saco de arpillera al hombro (10c): panzón abajo, atado arriba con una vuelta de soga, sobre el
## hombro derecho y afuera de la cabeza, como el atado de leña.
func _sack_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var jute := Color("b39466").srgb_to_linear()
	var jute_d := Color("957a52").srgb_to_linear()
	var rope := Color("7d6644").srgb_to_linear()
	var cx := -0.33           # afuera de la cabeza (un cubo grande), como el atado de leña
	var cy := 0.04
	_box_into(st, Vector3(cx, cy, -0.06), Vector3(0.36, 0.32, 0.58), jute)             # el cuerpo, cruzado sobre el hombro: pesado
	_box_into(st, Vector3(cx, cy - 0.04, -0.4), Vector3(0.32, 0.28, 0.18), jute_d)     # la panza, colgando atrás
	_box_into(st, Vector3(cx, cy + 0.02, 0.24), Vector3(0.14, 0.12, 0.12), jute_d)     # el cuello, adelante
	_box_into(st, Vector3(cx, cy + 0.02, 0.21), Vector3(0.16, 0.14, 0.035), rope)      # la soga
	_box_into(st, Vector3(cx, cy + 0.03, 0.32), Vector3(0.18, 0.09, 0.05), jute)       # la boca, abierta
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	st.set_material(mat)
	return st.commit()

## Lo que se lleva al hombro de la siembra: la gavilla (los tallos dorados con las espigas adelante y
## la atadura al medio), el atado de lino (más largo y fino, verde ceniza) y la bolsa de semillas
## (chica, colgando del hombro). Sobre el hombro derecho y afuera de la cabeza, como la leña.
func _bundle_mesh(kind: String) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rope := Color("7d6644").srgb_to_linear()
	var cx := -0.3
	if kind == "semillas":
		var cloth := Color("a8987c").srgb_to_linear()
		_box_into(st, Vector3(cx, -0.16, 0.02), Vector3(0.2, 0.22, 0.2), cloth)            # la bolsa, colgando
		_box_into(st, Vector3(cx, -0.03, 0.02), Vector3(0.1, 0.06, 0.1), Color("8a7a60").srgb_to_linear())   # la boca
		_box_into(st, Vector3(cx + 0.06, 0.08, 0.0), Vector3(0.03, 0.22, 0.03), rope)      # la correa
	else:
		var stalk := Color("d9b25a").srgb_to_linear() if kind == "gavilla" else Color("9aa88a").srgb_to_linear()
		var stalk_d := Color("c49a44").srgb_to_linear() if kind == "gavilla" else Color("84937a").srgb_to_linear()
		var ear := Color("e8b84a").srgb_to_linear() if kind == "gavilla" else Color("8f7a4e").srgb_to_linear()
		var length := 0.9 if kind == "gavilla" else 1.05
		var thick := 0.045 if kind == "gavilla" else 0.032
		var zf := 0.14 + length * 0.5   # los cortes, adelante del hombro …
		var zb := 0.14 - length * 0.5   # … y las espigas atrás, por arriba (panel 7): no le tapan la cara
		var ring := [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0.5, 0.87), Vector2(-0.5, 0.87), Vector2(0.5, -0.87), Vector2(-0.5, -0.87)]
		for i in ring.size():   # los tallos, juntos en los cortes y abiertos hacia las espigas
			var o: Vector2 = ring[i]
			var front := Vector3(cx + o.x * thick, o.y * thick, zf)
			var back := Vector3(cx + o.x * thick * 2.4, o.y * thick * 2.4 + 0.03, zb)
			_box_along(st, front, back, thick, stalk if i % 2 == 0 else stalk_d)
			_box_along(st, back, back + (back - front).normalized() * 0.15 + Vector3(o.x, o.y + 0.4, 0.0) * 0.05, thick * 1.7, ear)   # la espiga (o la cápsula)
		_box_into(st, Vector3(cx, 0.0, zf - 0.22), Vector3(thick * 4.2, thick * 4.0, 0.05), rope)   # la atadura, cerca de los cortes
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	st.set_material(mat)
	return st.commit()

static func carried_as(kind: String, n: int) -> String:
	if kind == "pescado_fresco": return "canasta_pescado"
	if kind == "agua": return "balde"
	if kind.begins_with("canasto:"): return kind   # el canasto del mercader, con lo que trae (10·4)
	return "canasta" if n > 1 else kind

func _bucket_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color("8a6038").srgb_to_linear()
	var wood_d := Color("6a4626").srgb_to_linear()
	var iron := Color("3c3a38").srgb_to_linear()
	var water := Color("3f7f8c").srgb_to_linear()
	var c := Vector3(0.0, -0.2, 0.05)
	for k in 10:   # las duelas, un poco más anchas arriba
		var a := k * TAU / 10.0
		var p0 := c + Vector3(cos(a) * 0.105, -0.11, sin(a) * 0.105)
		var p1 := c + Vector3(cos(a) * 0.125, 0.1, sin(a) * 0.125)
		_box_along(st, p0, p1, 0.045, wood if k % 2 else wood_d)
	_box_into(st, c + Vector3(0, -0.11, 0), Vector3(0.2, 0.02, 0.2), wood_d)   # el fondo
	for y in [-0.06, 0.06]:   # los dos aros de hierro
		for k in 10:
			var a0 := k * TAU / 10.0
			var a1 := (k + 1) * TAU / 10.0
			var r: float = 0.118 + y * 0.09
			_box_along(st, c + Vector3(cos(a0) * r, y, sin(a0) * r), c + Vector3(cos(a1) * r, y, sin(a1) * r), 0.014, iron)
	_box_into(st, c + Vector3(0, 0.08, 0), Vector3(0.21, 0.015, 0.21), water)   # el agua
	_box_along(st, c + Vector3(-0.12, 0.1, 0), c + Vector3(0.0, 0.2, 0), 0.016, wood_d)   # el asa, hasta la mano
	_box_along(st, c + Vector3(0.0, 0.2, 0), c + Vector3(0.12, 0.1, 0), 0.016, wood_d)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	st.set_material(mat)
	return st.commit()

## El canasto del mercader (10·4, panel 3 de logistica_3_mercado.jpg): colgado de la mano como el
## balde, más grande que la canasta de cualquiera, de mimbre en dos tonos con dos aros trenzados y el asa
## en arco, y arriba, en montón, lo que lleva: nabos morados con la hoja, quesos en rueda, manzanas,
## galletas, pescados salados, habas o grano.
func _market_basket_mesh(food: String) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wicker := Color("b08a52").srgb_to_linear()
	var wicker_d := Color("80602f").srgb_to_linear()
	var band := Color("6a4c26").srgb_to_linear()
	var c := Vector3(-0.05, -0.25, 0.04)   # afuera de la pierna derecha (el derecho es −x)
	var h := 0.2
	for k in 12:   # las varas, más abierto arriba
		var a := k * TAU / 12.0
		var p0 := c + Vector3(cos(a) * 0.13, -h * 0.5, sin(a) * 0.13)
		var p1 := c + Vector3(cos(a) * 0.165, h * 0.5, sin(a) * 0.165)
		_box_along(st, p0, p1, 0.05, wicker if k % 2 else wicker_d)
	_box_into(st, c + Vector3(0, -h * 0.5, 0), Vector3(0.24, 0.025, 0.24), wicker_d)   # el fondo
	for y in [-0.03, h * 0.5]:   # los aros trenzados: el del medio y el borde
		for k in 12:
			var a0 := k * TAU / 12.0
			var a1 := (k + 1) * TAU / 12.0
			var r: float = 0.148 + (y + 0.03) * 0.17 + 0.012
			_box_along(st, c + Vector3(cos(a0) * r, y, sin(a0) * r), c + Vector3(cos(a1) * r, y, sin(a1) * r), 0.024, band)
	var arc := [Vector3(-0.165, h * 0.5, 0.0), Vector3(-0.13, h * 0.5 + 0.12, 0.0), Vector3(-0.05, h * 0.5 + 0.2, 0.0), Vector3(0.05, h * 0.5 + 0.2, 0.0), Vector3(0.13, h * 0.5 + 0.12, 0.0), Vector3(0.165, h * 0.5, 0.0)]
	for k in arc.size() - 1: _box_along(st, c + arc[k], c + arc[k + 1], 0.026, wicker_d)   # el asa, de donde lo agarra
	var top := c + Vector3(0, h * 0.5, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(food)
	match food:
		"nabo":
			for k in 6:
				var a := k * TAU / 6.0 + 0.3
				var q := top + Vector3(cos(a) * 0.08, 0.02 + (k % 2) * 0.03, sin(a) * 0.08)
				_gem(st, q, 0.055, Color("7c3a78").srgb_to_linear(), Color("efe5d0").srgb_to_linear())
				_box_along(st, q + Vector3(0, 0.04, 0), q + Vector3(cos(a) * 0.03, 0.14, sin(a) * 0.03), 0.025, Color("4d8a2e").srgb_to_linear())   # la hoja
		"queso":
			for k in 3:   # tres ruedas, la de arriba corrida
				var q := top + Vector3(-0.04 + k * 0.04, 0.03 + k * 0.05, -0.03 + (k % 2) * 0.06)
				_box_into(st, q, Vector3(0.15, 0.06, 0.15), Color("e8b445").srgb_to_linear())
				_box_into(st, q, Vector3(0.1, 0.058, 0.19), Color("d9a238").srgb_to_linear())   # la rueda, octogonal
				_box_into(st, q, Vector3(0.19, 0.058, 0.1), Color("d9a238").srgb_to_linear())
		"manzanas":
			for k in 9:
				var a := k * 2.4
				var r := 0.03 + 0.03 * (k % 3)
				_gem(st, top + Vector3(cos(a) * r * 1.6, 0.03 + floorf(k / 4.0) * 0.035, sin(a) * r * 1.6), 0.04, Color("b8312a").srgb_to_linear(), Color("8e2420").srgb_to_linear())
		"galleta":
			for k in 7:
				var a := k * 1.9
				_box_into(st, top + Vector3(cos(a) * 0.06, 0.02 + k * 0.018, sin(a) * 0.06), Vector3(0.09, 0.022, 0.09), Color("d9b46e").srgb_to_linear() if k % 2 else Color("c49a52").srgb_to_linear())
		"pescado":
			for k in 3:
				var a := k * 2.1 + 0.4
				var q := top + Vector3(cos(a) * 0.04, 0.04 + k * 0.02, sin(a) * 0.04)
				var d := Vector3(cos(a + 1.2), 0.25, sin(a + 1.2)).normalized()
				_box_along(st, q - d * 0.13, q + d * 0.13, 0.05, Color("d7a27a").srgb_to_linear())   # abierto y salado
				_box_into(st, q + d * 0.16, Vector3(0.05, 0.05, 0.02), Color("8c8f8c").srgb_to_linear())   # la cola
		"bayas":   # las bayas que lleva a su casa (al puesto no van: se pudren)
			for k in 12:
				var a := rng.randf() * TAU
				var r := rng.randf() * 0.1
				_gem(st, top + Vector3(cos(a) * r, 0.02 + (0.1 - r) * 0.4, sin(a) * r), 0.032, Color("8e1c2a").srgb_to_linear(), Color("5c1220").srgb_to_linear())
		_:   # habas, grano y lo demás: un montón de granos
			var col := Color("7d8a3c") if food == "habas" else (Color("d8b453") if food == "grano" else Color("94603a"))
			for k in 14:
				var a := rng.randf() * TAU
				var r := rng.randf() * 0.11
				_gem(st, top + Vector3(cos(a) * r, 0.015 + (0.11 - r) * 0.5, sin(a) * r), 0.03, col.srgb_to_linear(), col.darkened(0.25).srgb_to_linear())
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	st.set_material(mat)
	return st.commit()

## Una cosa redonda facetada (nabo, manzana, grano): ocho caras, arriba `col` y abajo `under`.
static func _gem(st: SurfaceTool, c: Vector3, r: float, col: Color, under: Color) -> void:
	var ring := [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)]
	for k in 4:
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % 4]
		for v in [c + Vector3(0, r * 0.9, 0), c + b, c + a]:
			st.set_color(col)
			st.add_vertex(v)
		for v in [c + Vector3(0, -r * 0.9, 0), c + a, c + b]:
			st.set_color(under)
			st.add_vertex(v)

## El atado grande de leña del mercader, a la espalda (10·4, panel 3 de logistica_3_mercado.jpg): leños
## partidos atravesados en cuatro hileras, dos sogas alrededor y las correas por arriba de los hombros.
## Detrás de la espalda y debajo de la cabeza (un cubo grande).
func _back_bundle_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut := Color("dcbb86").srgb_to_linear()
	var face := Color("b98a52").srgb_to_linear()
	var barks := [Color("6b4a2e").srgb_to_linear(), Color("57391f").srgb_to_linear()]
	var rope := Color("9a8158").srgb_to_linear()
	var cx := 0.06             # el medio de la espalda (el hueso es el hombro derecho)
	var w := 0.088
	var k := 0
	for row in 4:
		for col in 3:
			var c := Vector3(cx + (0.03 if (row + col) % 2 else -0.03), -0.42 + row * w * 0.96, -0.23 - col * w * 1.02)
			_split_into_x(st, c, Vector3(0.5, w, w * 0.95), barks[k % 2], face if row == 3 else barks[(k + 1) % 2], cut)
			k += 1
	for x in [-0.15, 0.15]:   # las dos sogas, alrededor de todo el atado
		_box_into(st, Vector3(cx + x, -0.42 + w * 1.45, -0.23 - w * 1.02), Vector3(0.035, w * 4.15, w * 3.2), rope)
	for x in [-0.12, 0.12]:   # las correas, por arriba de los hombros hasta el pecho
		_box_along(st, Vector3(cx + x, -0.08, -0.2), Vector3(cx + x, -0.06, 0.02), 0.03, rope)
		_box_along(st, Vector3(cx + x, -0.06, 0.02), Vector3(cx + x, -0.26, 0.06), 0.03, rope)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	st.set_material(mat)
	return st.commit()

## Un leño partido acostado a lo largo de X (atravesado): las puntas (±x) del color del corte.
static func _split_into_x(st: SurfaceTool, c: Vector3, size: Vector3, bark: Color, top: Color, cut: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)], [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)], [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)], [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]]
	var cols := [cut, cut, bark, bark, top, bark]
	for i in faces.size():
		for q in [0, 1, 2, 0, 2, 3]:
			st.set_color(cols[i])
			st.add_vertex(c + (faces[i][q] as Vector3) * h)

func _fish_basket_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wicker := Color("a8824e").srgb_to_linear()
	var wicker_d := Color("7a5a32").srgb_to_linear()
	var silver := Color("b8c0c6").srgb_to_linear()
	var back := Color("4a5c6a").srgb_to_linear()
	var c := Vector3(0.0, -0.12, 0.06)
	for k in 10:   # las paredes
		var a := k * TAU / 10.0
		var r := 0.14
		var p := c + Vector3(cos(a) * r, 0.0, sin(a) * r)
		_box_along(st, p + Vector3(0, -0.08, 0), p + Vector3(cos(a) * 0.025, 0.09, sin(a) * 0.025), 0.06, wicker if k % 2 else wicker_d)
	_box_into(st, c + Vector3(0, -0.085, 0), Vector3(0.24, 0.02, 0.24), wicker_d)   # el fondo
	for k in 3:   # los pescados
		var a := k * 2.1 + 0.4
		var p := c + Vector3(cos(a) * 0.04, 0.09, sin(a) * 0.04)
		var d := Vector3(cos(a + 1.2), 0.35, sin(a + 1.2)).normalized()
		_box_along(st, p - d * 0.12, p + d * 0.12, 0.05, silver)
		_box_along(st, p - d * 0.1 + Vector3(0, 0.02, 0), p + d * 0.1 + Vector3(0, 0.02, 0), 0.03, back)
		_box_into(st, p + d * 0.15, Vector3(0.05, 0.05, 0.02), back)   # la cola
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	st.set_material(mat)
	return st.commit()

## La piedra que se lleva al hombro: la piedrita del suelo (piedra_chica_a) agrandada, con su
## material de roca. Se mira contra la cabeza: tiene que leerse gris, no piel.
func _stone_mesh() -> Mesh:
	var path := "res://assets/ground/salmar/piedra_chica_a.glb"
	if not ResourceLoader.exists(path): return null
	var n: Node = (load(path) as PackedScene).instantiate()
	var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
	var out: Mesh = null
	if not mis.is_empty():
		var src: Mesh = (mis[0] as MeshInstance3D).mesh
		var am := ArrayMesh.new()
		var k := 1.0   # 0,41 × 0,2 × 0,39 m
		# Afuera del hombro derecho (el derecho es −x en el modelo, que mira a +z): en el hueso
		# quedaba adentro de la cabeza, que es ancha
		var off := Vector3(-0.21, 0.1, 0.0)
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in vs.size(): vs[i] = vs[i] * k + off
			arr[Mesh.ARRAY_VERTEX] = vs
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("a9a7ab") if si == 0 else Color("858388")   # el gris lila de las rocas del suelo
			mat.roughness = 0.95
			am.surface_set_material(si, mat)
		out = am
	n.free()
	return out

func _place_near(p: Person, body: Dictionary, cam_pos: Vector3) -> void:
	var st: Pose = _state[p.id]
	var xf := _transform(p, st)
	if not p.walking and Needs.value(p, Needs.WARMTH) < PeopleBalance.COLD:   # tirita (paso 8.2)
		var k := _game_t * 47.0 + float(p.id)
		xf.origin += xf.basis.x.normalized() * sin(k) * SHIVER_M
	(body.node as Node3D).transform = xf
	var cur := p.current_step() if not p.walking else {}
	var tool := ""
	if cur.get("k") == "trabajar" and cur.get("anim") == ANIM_CHOP:
		tool = "pico" if harvest_type(cur) == "roca" else "hacha"
	elif cur.get("k") == "trabajar" and cur.get("anim") == ANIM_FISH:
		tool = "caña"
	elif cur.get("k") == "construir":
		tool = "martillo"
	elif cur.get("k") == "taller":   # los talleres: la herramienta de su receta (el martillo; la pala en el barrero)
		tool = String(cur.get("herramienta", "martillo"))
	elif cur.get("k") == "partir":
		tool = "hacha"
	elif cur.get("k") == "rastrillar":
		tool = "rastrillo"
	elif cur.get("k") == "carbonera":   # 7-dic: la pala para tapar y vigilar, el rastrillo para abrir; apilando, las manos con la leña
		tool = {"prender": "pala", "vigilar": "pala", "abrir": "rastrillo"}.get(String(cur.get("accion", "")), "")
	elif cur.get("k") in ["campo", "trillar"]:   # la siembra: la azada, la hoz o el mayal
		tool = farm_tool(cur)
	elif cur.get("k") == "enterrar" and int(cur.get("lugar", -1)) >= 0 and p.carry == "":   # cava la tumba (11.5·4c)
		tool = "pala"
	elif cur.get("k") == "apisonar":   # apisona el camino (13a) o echa la grava; el empedrado se asienta con el martillo (13c)
		tool = "martillo" if int(cur.get("nivel", 0)) >= 2 else "pala"
	elif cur.get("k") == "carnear":   # carnea en la mesa (12b)
		tool = "cuchillo"
	elif cur.get("k") == "huerta":   # corta las hierbas con el cuchillo (12d, panel THE HEALER)
		tool = "cuchillo"
	elif cur.get("k") == "pelear":   # se defiende del lobo con lo que tenía en la mano (12c)
		tool = String(cur.get("herramienta", "hacha"))
	# La herramienta de Gemini (ToolGrips): la pone ToolHold en cada cuadro siguiendo las manos, y la de antes no se dibuja (la
	# caña sí pasa: el sedal y la boya salen de la punta de la de Gemini, _show_line)
	var pro := pro_tool(tool, cur)
	if pro != "" and not ToolGrips.fits(pro, st.anim): pro = ""   # con otro gesto, la de antes (ToolGrips: `anims`)
	var hold: ToolHold = body.get("tool_hold")
	if hold:
		hold.body_scale = st.s
		hold.height_scale = st.s * p.build.x
		hold.kind = pro
	if pro != "" and tool != "caña": tool = ""
	var merchant := _is_merchant(p)
	_show_apron(body, merchant)   # el mercader (10·4); a la aldeana le tapa el delantal crema de su modelo (el revisor: sin esto no se la distinguía)
	if cur.get("k") == "salar": _show_carry(body, "", 0)   # el pescado ya está en la mesa (11e): sala con las manos
	elif cur.get("k") == "campo" and String(cur.get("tarea", "")) == "sembrar": _show_carry(body, "" if pro != "" else "semillas", 1 if pro == "" else 0)   # la bolsa de semillas: la de Gemini en la mano, o al hombro
	elif p.barrow >= 0 or p.ox >= 0: _show_carry(body, "", 0)   # con la carretilla (10·2) o el buey (10·3b), lo que lleva va en la caja o en la rastra
	elif p.carry.begins_with("presa_") or p.carry == "herido": _show_carry(body, "", 0)   # el ciervo al hombro lo dibuja WildlifeView (12b); el herido se dibuja a sí mismo (12c)
	else: _show_carry(body, stall_carry(p.carry, p.carry_n) if merchant else p.carry, p.carry_n, "" if tool in ["caña", "rastrillo"] else tool)   # la caña y el rastrillo no van en la mano: se apuntan en el mundo
	_show_line(body, cur if tool == "caña" else {}, pro == "caña", hold.tip if hold and pro == "caña" else Vector3.INF)
	_show_rake(body, cur if tool == "rastrillo" else {})
	_show_barrow(body, p, xf)   # la carretilla (10·2)
	_show_hunter(body, p, _game_delta)   # el arco, el carcaj y el gesto del cazador (12b)
	_show_bandage(body, p)   # la venda del curado (12d)
	_show_coat(body, p)   # el abrigo de piel (12e)
	var ap: AnimationPlayer = body.anim
	if ap.current_animation != st.anim:
		ap.play(st.anim, 0.2)
		if st.anim == ANIM_TAKE: ap.seek(st.t, true)
	var pace: float = p.speed * float(p.current_step().get("lento", 1.0))   # agachado (12b), los pasos más cortos
	ap.speed_scale = st.rate * pace if st.anim in WALKING_ANIMS else st.play

## Tiñe pelo, piel y ropa con el aspecto de la persona (materiales compartidos por aspecto). Con SICK_CODE
## sumado, la piel va verdosa: está enfermo (12f; el panel SICK de la referencia).
const SICK_CODE: int = 512
const SICK_SKIN := Color("86a64a")
const SICK_MIX: float = 0.55
func _tint(body: Dictionary, key: String, code: int) -> void:
	var mi: MeshInstance3D = body.mesh
	var ck := "%s|%d" % [key, code]
	if not _mats.has(ck):
		var sick := code >= SICK_CODE
		var look := code % SICK_CODE
		var hair: int = look / 64
		var skin: int = (look / 8) % 8
		var clothes: int = look % 8
		var mats: Array = []
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i)
			var role := BoneBake.role_of(base.resource_name if base else "")
			if role == BoneBake.ROLE_KEEP or not base is BaseMaterial3D:
				mats.append(null)
				continue
			var m: BaseMaterial3D = base.duplicate()
			var skin_c: Color = PeopleBalance.SKIN[skin].lerp(SICK_SKIN, SICK_MIX) if sick else PeopleBalance.SKIN[skin]
			m.albedo_color = [Color.WHITE, skin_c, PeopleBalance.HAIR[hair], PeopleBalance.CLOTHES[clothes]][role]
			mats.append(m)
		_mats[ck] = mats
	var list: Array = _mats[ck]
	for i in list.size(): mi.set_surface_override_material(i, list[i])

## Lo que hay que escalar un modelo para que mida lo que el adulto de su sexo (el de chico es un
## 3,5 % más alto por la cabeza: sin esto, a los 16 se achicaba de golpe; el revisor).
func height_fix(key: String) -> float:
	var adult := key.substr(0, 2) + "adulto"
	if not _model_h.has(key) or not _model_h.has(adult): _scene(adult)
	return float(_model_h.get(adult, 1.0)) / maxf(float(_model_h.get(key, 1.0)), 0.001)

func _scene(key: String) -> PackedScene:
	if not _scenes.has(key):
		var sc: PackedScene = load(MODELS[key])
		# Caminar y estar quieto van en bucle (el modelo las trae sin bucle), y caminar va en el
		# lugar (BoneBake.in_place): el avance lo pone la persona, no la animación
		var probe: Node = sc.instantiate()
		_travel[key] = 1.0
		var mis: Array = probe.find_children("*", "MeshInstance3D", true, false)
		_model_h[key] = (mis[0] as MeshInstance3D).mesh.get_aabb().size.y if not mis.is_empty() else 1.0
		var nsk: Array = probe.find_children("*", "Skeleton3D", true, false)
		var naps: Array = probe.find_children("*", "AnimationPlayer", true, false)
		if not nsk.is_empty() and not naps.is_empty() and (naps[0] as AnimationPlayer).has_animation(ANIM_CARRY_WALK):   # el cuello del que carga, caminando cargado (en reposo daba 15 cm de más: el revisor)
			var ys := AnimProbe.heights(nsk[0], (naps[0] as AnimationPlayer).get_animation(ANIM_CARRY_WALK), "mixamorigNeck", 12)
			var tot := 0.0
			for y in ys: tot += y
			if ys.size() > 0: _neck_h[key] = tot / float(ys.size())
		for ap in probe.find_children("*", "AnimationPlayer", true, false):
			for a in ANIMS:
				if not (ap as AnimationPlayer).has_animation(a): continue
				if a == ANIM_GRIEF: _grief_ok = true
				if not _anim_ok.has(key): _anim_ok[key] = {}
				_anim_ok[key][a] = true
				var anim := (ap as AnimationPlayer).get_animation(a)
				_anim_len[a] = maxf(anim.length, 0.1)
				if a in HITTING and not _hit_at.has(a):
					var sks: Array = probe.find_children("*", "Skeleton3D", true, false)
					if not sks.is_empty(): _hit_at[a] = AnimProbe.hit_phase(AnimProbe.heights(sks[0], anim, HAND_BONE), HIT_AT)
				anim.loop_mode = Animation.LOOP_LINEAR if a in LOOPED else Animation.LOOP_NONE
				if a == ANIM_TAKE: _take_end = anim.length - 0.05
				if a == ANIM_CHOP: _chop_len = maxf(anim.length, 0.1)
				var v := BoneBake.in_place(anim)
				if a == ANIM_WALK: _travel[key] = v
		probe.free()
		_scenes[key] = sc
	return _scenes[key]

# ── Lejos ────────────────────────────────────────────────────────────────────

func _draw_far(key: String, list: Array) -> void:
	var mmi: MultiMeshInstance3D = _mm.get(key)
	if list.is_empty():
		if mmi: mmi.multimesh.visible_instance_count = 0
		return
	if mmi == null: mmi = _make_far(key)
	var mm := mmi.multimesh
	if mm.instance_count < list.size():
		mm.instance_count = ((list.size() + 63) / 64) * 64
		_bufs.erase(key)
	var buf: PackedFloat32Array = _bufs.get(key, PackedFloat32Array())
	if buf.size() != mm.instance_count * 16:
		buf.resize(mm.instance_count * 16)
	var rows_of: Dictionary = _bakes[key].rows
	var o := 0
	for p in list:
		var st: Pose = _state[p.id]
		var c := cos(st.yaw)
		var sn := sin(st.yaw)
		var sh: float = st.s * p.build.y   # ancho
		var sv: float = st.s * p.build.x   # alto
		var info: Array = rows_of[st.anim]
		var count: int = info[1]
		var f := fposmod(st.t * BoneBake.FPS, float(count)) if st.looped else clampf(st.t * BoneBake.FPS, 0.0, float(count) - 1.001)
		var a := int(f)
		# Basis(UP, yaw) con escala: x = (c, 0, -s)·ancho, y = (0, 1, 0)·alto, z = (s, 0, c)·ancho
		buf[o] = c * sh; buf[o + 1] = 0.0; buf[o + 2] = sn * sh; buf[o + 3] = p.position.x
		buf[o + 4] = 0.0; buf[o + 5] = sv; buf[o + 6] = 0.0; buf[o + 7] = st.y
		buf[o + 8] = -sn * sh; buf[o + 9] = 0.0; buf[o + 10] = c * sh; buf[o + 11] = p.position.z
		if p.fallen >= 0.0:   # el caído (pocos): su transformada entera, la de cerca (al hombro del que lo carga; si no, enterrado: el revisor)
			var fx := _transform(p, st)
			for r in 3:
				buf[o + r * 4] = fx.basis.x[r]; buf[o + r * 4 + 1] = fx.basis.y[r]; buf[o + r * 4 + 2] = fx.basis.z[r]; buf[o + r * 4 + 3] = fx.origin[r]
		buf[o + 12] = float(int(info[0]) + a)
		buf[o + 13] = float(int(info[0]) + (a + 1) % count)
		buf[o + 14] = float(st.code) + minf(f - a, 0.999)
		buf[o + 15] = 0.0
		o += 16
	_bufs[key] = buf
	mm.buffer = buf
	mm.visible_instance_count = list.size()

func _make_far(key: String) -> MultiMeshInstance3D:
	var t0 := Time.get_ticks_msec()
	var bake := BoneBake.bake(_scene(key), ANIMS, self, Stoop.ANGLE if key.ends_with("_anciano") else 0.0)
	stats.bake_ms += Time.get_ticks_msec() - t0
	_bakes[key] = bake
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = bake.mesh
	mm.instance_count = 64
	mm.visible_instance_count = 0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/people/people_far.gdshader")
	mat.set_shader_parameter("bones", bake.texture)
	mat.set_shader_parameter("hair_colors", PeopleBalance.HAIR.map(func(c): return Vector3(c.srgb_to_linear().r, c.srgb_to_linear().g, c.srgb_to_linear().b)))
	mat.set_shader_parameter("skin_colors", PeopleBalance.SKIN.map(func(c): return Vector3(c.srgb_to_linear().r, c.srgb_to_linear().g, c.srgb_to_linear().b)))
	mat.set_shader_parameter("clothes_colors", PeopleBalance.CLOTHES.map(func(c): return Vector3(c.srgb_to_linear().r, c.srgb_to_linear().g, c.srgb_to_linear().b)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Lejos_" + key
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	_mm[key] = mmi
	return mmi

# ── La carretilla (paso 10·2) ───────────────────────────────────────────────

## Quien tiene una carretilla: caminando la empuja (los brazos a las manijas: BarrowPush), y quieto
## (cargando, descargando, sacándola o dejándola) la apoya en sus patas adelante y usa las manos.
## Lo que lleva va en la caja, no en la mano (_place_near). La carretilla es hija del cuerpo: el pool
## la esconde con él.
func _show_barrow(body: Dictionary, p: Person, xf: Transform3D) -> void:
	var has := p.barrow >= 0
	var n: Node3D = body.get("barrow")
	if not has and n == null: return
	var push: BarrowPush = body.get("push")
	if n == null:
		n = BarrowLook.make(body.node)
		body["barrow"] = n
		var sks: Array = (body.node as Node).find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty():
			push = BarrowPush.new()
			(sks[0] as Skeleton3D).add_child(push)
			body["push"] = push
		body["barrow_prev"] = xf.origin
		body["barrow_spin"] = 0.0
	n.visible = has
	var anim_push: bool = _has_anim(String(body.key), ANIM_PUSH)   # la animación de Gemini pone las manos en las manijas
	if push: push.active = has and p.walking and not anim_push
	if not has: return
	BarrowLook.show_load(n, p.carry)   # lo que lleva va en la caja (_place_near no lo pone en la mano)
	var fwd := xf.basis.z
	var feet := xf.origin
	var far_m: float = PUSH_AHEAD_ANIM if anim_push else BarrowLook.PUSH_AHEAD
	var ahead := feet + Vector3(fwd.x, 0.0, fwd.z).normalized() * far_m
	var gy := terrain.ground_height(ahead.x, ahead.z) if terrain else feet.y
	var world := BarrowLook.pushed(feet, fwd, gy, far_m)
	if not p.walking: world = BarrowLook.resting(feet, fwd, gy)
	var moved := Vector2(feet.x - body.barrow_prev.x, feet.z - body.barrow_prev.z).length()
	body.barrow_prev = feet
	if p.walking and moved < 2.0: body.barrow_spin = float(body.barrow_spin) + moved / BarrowLook.WHEEL_R
	BarrowLook.spin(n, body.barrow_spin)
	n.transform = xf.affine_inverse() * world   # hija del cuerpo, que ya lleva la escala y el giro de la persona

