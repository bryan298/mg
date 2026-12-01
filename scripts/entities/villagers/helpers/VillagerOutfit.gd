class_name VillagerOutfit
extends RefCounted
## Ropa del aldeano por oficio y género, sobre el modelo único con materiales por prenda.
##
## El modelo (villager_salmar.glb) trae una superficie por prenda: "tunica",
## "pantalon", "Cinturon", "guantes", "piel", "barba" y "Material.001" (el gorro de
## lana). Acá cada aldeano recibe:
##   - colores de tela por oficio, con un poco de azar propio (siempre el mismo para
##     el mismo nombre: no cambia de ropa al cargar la partida);
##   - un sombrero por oficio colgado del hueso de la cabeza (paja en el campo,
##     capacete para el vigía y la milicia);
##   - si es mujer: su malla propia (vestido, delantal, cofia) teñida por oficio; con el
##     modelo del aldeano, mentón y manos del color de la piel, cofia
##     de lino y falda;
##   - un tono de piel propio.
## Los materiales se cachean por color: veinte aldeanos con la misma túnica comparten
## un solo material y el render los agrupa.

const HAT_STRAW := "res://assets/characters/accesorios/sombrero_paja.glb"
const HAT_HELMET := "res://assets/characters/accesorios/capacete.glb"
const SKIRT := "res://assets/characters/accesorios/falda.glb"

const BONE_HEAD := "mixamorigHead"
const BONE_HIPS := "mixamorigHips"

## Telas que un pueblo medieval podía teñir (sRGB): lana cruda, pardos de nogal,
## rubia (rojizo), glasto (azul), gualda con glasto (verde), agallas (negro).
const CLOTH: Dictionary = {
	"crudo": Color(0.70, 0.63, 0.50), "lino": Color(0.84, 0.81, 0.73),
	"pardo": Color(0.38, 0.27, 0.18), "ocre": Color(0.64, 0.49, 0.25),
	"rojizo": Color(0.50, 0.22, 0.15), "glasto": Color(0.26, 0.34, 0.47),
	"verde": Color(0.29, 0.37, 0.21), "gris": Color(0.42, 0.41, 0.38),
	"negro": Color(0.17, 0.15, 0.14),
	"granate": Color(0.44, 0.12, 0.13),   ## Los del Segundo Barco (RivalUnit)
}
## Tono de piel: multiplica la textura de la cara ("piel"). FACE_SKIN es el color medio
## de esa textura: con él se pintan, del mismo tono, las manos y el mentón de las mujeres.
const SKIN_TONES: Array = [1.0, 0.92, 0.82, 0.70]
const FACE_SKIN := Color(0.77, 0.53, 0.43)
## Cueros para los guantes de los hombres (antes todos amarillos).
const LEATHER: Array = [Color(0.55, 0.40, 0.19), Color(0.37, 0.26, 0.16), Color(0.62, 0.52, 0.35)]

## Oficio → túnicas posibles y qué lleva en la cabeza ("straw", "helmet" o colores de gorro).
const JOB_LOOK: Dictionary = {
	"farmer":          {"tunic": ["crudo", "ocre", "pardo"], "hat": "straw"},
	"forager":         {"tunic": ["verde", "crudo"], "hat": "straw"},
	"fisher":          {"tunic": ["glasto", "gris", "crudo"], "cap": ["gris"]},
	"cook":            {"tunic": ["lino", "crudo"], "cap": ["lino"]},
	"salter":          {"tunic": ["lino", "crudo"], "hat": "straw"},
	"miller":          {"tunic": ["lino", "crudo"], "cap": ["lino"]},
	"baker":           {"tunic": ["lino", "crudo"], "cap": ["lino"]},
	"lumberjack":      {"tunic": ["verde", "rojizo", "pardo"], "cap": ["rojizo", "verde"]},
	"sawyer":          {"tunic": ["ocre", "pardo"], "cap": ["ocre", "pardo"]},
	"hunter":          {"tunic": ["verde", "pardo"], "cap": ["verde", "pardo"]},
	"tanner":          {"tunic": ["pardo", "rojizo"], "cap": ["pardo"]},
	"smoker":          {"tunic": ["pardo", "gris"], "cap": ["gris"]},
	"miner":           {"tunic": ["gris", "negro"], "cap": ["gris", "pardo"]},
	"blacksmith":      {"tunic": ["negro", "pardo"], "cap": ["negro"]},
	"smelter_worker":  {"tunic": ["negro", "gris"], "cap": ["negro"]},
	"charcoal_burner": {"tunic": ["negro", "gris"], "cap": ["negro"]},
	"tool":            {"tunic": ["gris", "pardo"], "cap": ["pardo"]},
	"herbalist":       {"tunic": ["verde", "glasto"], "cap": ["verde"]},
	"watchman":        {"tunic": ["glasto"], "hat": "helmet"},
}
const ANY_TUNIC: Array = ["crudo", "pardo", "ocre", "rojizo", "glasto", "verde", "gris"]
const ANY_CAP: Array = ["rojizo", "pardo", "verde", "glasto", "gris", "ocre"]
const PANTS: Array = ["pardo", "gris", "glasto", "negro", "rojizo"]
const BELTS: Array = ["pardo", "ocre", "crudo"]
const SKIRTS: Array = ["pardo", "glasto", "rojizo", "verde", "ocre", "gris"]
## Delantal de la aldeana (modelo propio): casi siempre lino o lana cruda.
const APRONS: Array = ["lino", "lino", "crudo", "ocre"]

static var _mat_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _hidden: StandardMaterial3D = null

## Qué viste este aldeano (lógica pura: la usan apply() y los tests).
static func look_for(job: String, gender: String, seed_text: String, is_militia: bool, tunic_override: String = "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var spec: Dictionary = JOB_LOOK.get(job, {})
	var female := gender == "female"
	var out := {
		"tunic": _pick(rng, spec.get("tunic", ANY_TUNIC)),
		"pants": _pick(rng, PANTS),
		"belt": _pick(rng, BELTS),
		"skin": SKIN_TONES[rng.randi() % SKIN_TONES.size()],
		"leather": LEATHER[rng.randi() % LEATHER.size()],
		"shade": [0.9, 1.0, 1.08][rng.randi() % 3],   # tres tonos por tela: varía sin romper la caché
		"hat": spec.get("hat", ""),
		"cap": _pick(rng, spec.get("cap", ANY_CAP)),
		"female": female,
		"skirt": _pick(rng, SKIRTS) if female else "",
		"apron": _pick(rng, APRONS) if female else "",
	}
	if female:
		# Cofia de lino o lana cruda; también bajo el sombrero o el capacete.
		out.cap = "lino" if rng.randf() < 0.7 else "crudo"
	if is_militia:
		out.hat = "helmet"
		out.tunic = "glasto"   # los colores de Salmar, los del estandarte del cuartel
	if tunic_override != "" and CLOTH.has(tunic_override):
		out.tunic = tunic_override
	return out

static func _skin_color(tone: float) -> Color:
	return Color(FACE_SKIN.r * tone, FACE_SKIN.g * tone, FACE_SKIN.b * tone)

static func _pick(rng: RandomNumberGenerator, options: Array) -> String:
	return options[rng.randi() % options.size()]

## Viste el modelo instanciado. Se puede llamar de nuevo (cambio de oficio, milicia):
## quita lo anterior antes de poner lo nuevo.
static func apply(model: Node3D, job: String, gender: String, seed_text: String, is_militia: bool = false, tunic_override: String = "") -> void:
	if model == null:
		return
	var body := _find_body(model)
	if body == null or body.mesh == null:
		return
	var look := look_for(job, gender, seed_text, is_militia, tunic_override)
	var shade: float = look.shade
	# La aldeana con malla propia trae vestido, delantal y cofia: no lleva la falda
	# agregada (esa es para una mujer dibujada con el modelo del aldeano).
	var own_dress := false
	for i in body.mesh.get_surface_count():
		var m0 := body.mesh.surface_get_material(i)
		if m0 and m0.resource_name == "delantal":
			own_dress = true
	for i in body.mesh.get_surface_count():
		var base := body.mesh.surface_get_material(i)
		var surf := base.resource_name if base else ""
		var col = null
		match surf:
			"tunica": col = (CLOTH[look.tunic] as Color) * shade
			"pantalon": col = CLOTH[look.pants]
			"Cinturon": col = CLOTH[look.belt]
			"guantes": col = _skin_color(look.skin) if look.female else look.leather
			"piel": col = Color(look.skin, look.skin, look.skin)   # multiplica la textura
			"Material.001":
				if look.hat != "":
					body.set_surface_override_material(i, _hidden_material())
					continue
				col = (CLOTH[look.cap] as Color) * shade
			# Malla de la aldeana: el vestido es "tunica" (color del oficio).
			"delantal": col = CLOTH[look.apron]
			"cofia": col = (CLOTH[look.cap] as Color) * shade   # bajo el sombrero también: es la cofia
			"piel_lisa": col = _skin_color(look.skin)
			"barba":
				# Bajo la barba el modelo no tiene cara: ocultarla deja ver el interior de la
				# túnica (parecía un bigote del color de la ropa). Pintada de piel, es el mentón.
				if look.female:
					col = _skin_color(look.skin)
		if col == null:
			body.set_surface_override_material(i, null)
		else:
			body.set_surface_override_material(i, _tinted(base, surf, col))
	_clear_accessories(model)
	var sk := _find_skeleton(model)
	if sk == null:
		return
	if look.hat == "straw":
		_attach(sk, BONE_HEAD, HAT_STRAW, "Outfit_Hat", null)
	elif look.hat == "helmet":
		_attach(sk, BONE_HEAD, HAT_HELMET, "Outfit_Hat", null)
	if look.female and not own_dress:
		_attach(sk, BONE_HIPS, SKIRT, "Outfit_Skirt", CLOTH[look.skirt])

static func _tinted(base: Material, surf: String, col: Color) -> Material:
	var key := "%s|%s" % [surf, col.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m: StandardMaterial3D
	if base is StandardMaterial3D:
		m = (base as StandardMaterial3D).duplicate()
	else:
		m = StandardMaterial3D.new()
		m.roughness = 0.9
	m.albedo_color = col
	_mat_cache[key] = m
	return m

static func _hidden_material() -> StandardMaterial3D:
	## Descarta todos los píxeles (también en la sombra): ocultar una superficie sin
	## tocar la malla compartida por todos los aldeanos.
	if _hidden == null:
		_hidden = StandardMaterial3D.new()
		_hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_hidden.albedo_color = Color(1, 1, 1, 0)
		_hidden.alpha_scissor_threshold = 0.5
	return _hidden

static func _attach(sk: Skeleton3D, bone: String, path: String, node_name: String, tint) -> void:
	if sk.find_bone(bone) < 0:
		return
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path) if ResourceLoader.exists(path) else null
	var packed: PackedScene = _scene_cache[path]
	if packed == null:
		return
	var ba := BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_name = bone
	sk.add_child(ba)
	var inst := packed.instantiate()
	ba.add_child(inst)
	if tint != null:
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			for i in m.mesh.get_surface_count():
				m.set_surface_override_material(i, _tinted(m.mesh.surface_get_material(i), node_name, tint))

static func _clear_accessories(model: Node3D) -> void:
	for n in model.find_children("Outfit_*", "BoneAttachment3D", true, false):
		n.get_parent().remove_child(n)
		n.queue_free()

static func _find_body(model: Node3D) -> MeshInstance3D:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.get_parent() is BoneAttachment3D:
			continue
		if mi.mesh and mi.mesh.get_surface_count() >= 5:
			return mi
	return null

static func _find_skeleton(model: Node3D) -> Skeleton3D:
	var found := model.find_children("*", "Skeleton3D", true, false)
	return found[0] if not found.is_empty() else null
