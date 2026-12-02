class_name RivalUnit
extends Node3D
## Gente de Los del Segundo Barco (SALMAR_GUERRA.md, fase 3): aldeanos que van y vienen
## entre sus edificios, y soldados que montan guardia en formación frente a su cuartel.
## Mismo modelo y animaciones que los aldeanos de Salmar; los soldados, con túnica
## granate y capacete (la milicia de Salmar va de azul glasto).
##
## En paz no están en "enemy_soldiers": la milicia de Salmar no los ataca y ellos solo
## pelean contra bandidos y lobos. En guerra (RivalLord.at_war) entran al grupo y
## también pelean contra la milicia de Salmar que se acerque a su lugar.

const MODEL_M := Villager3D.VILLAGER_MODEL_MALE
const MODEL_F := "res://assets/characters/aldeana_salmar.glb"
const ANIM_IDLE := "Idle_3"
const ANIM_WALK := "Walking_4"
const ANIM_RUN := "Run_5"
const ANIM_WORK := "Building_6"
const WALK := 1.3
const RUN := 3.2
const GUARD_RADIUS := 22.0     ## el soldado sale a pelear si el enemigo entra a esta distancia de su lugar
const LEASH := 30.0            ## y vuelve si se alejó tanto
const FLEE_RADIUS := 12.0      ## el aldeano corre al fogón si un enemigo se acerca tanto
const FAR_HIDE := 170.0        ## más lejos de la cámara: sin animación ni modelo (rinde)

static var _packed := {}

var role := "aldeano"          ## "aldeano" | "soldado"
var kind := ""                 ## lanceros | arqueros | espadachines (soldado)
var unit_name := ""
var gender := "male"
var weapon := "fists"
var armor := "none"
var health := 60.0
var max_health := 60.0
var is_alive := true
var post := Vector3.ZERO       ## su lugar en la formación (soldado) o su casa (aldeano)
var facing := Vector2(0, 1)
var lord: Node = null          ## RivalLord

var _model: Node3D = null
var _anim: AnimationPlayer = null
var _world: Node = null
var _goal := Vector3.INF
var _wait := 0.0
var _scan := 0.0
var _enemy: Node3D = null
var _attack_cd := 0.0
var _lod := 0.0
var _hidden := false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("rival_units")
	_world = get_node_or_null("/root/Main/WorldGenerator")
	_rng.seed = hash(unit_name)
	_scan = _rng.randf() * 0.4
	_build()
	_snap()
	if role == "soldado":
		rotation.y = atan2(facing.x, facing.y)

func set_war(on: bool) -> void:
	if role != "soldado": return
	if on: add_to_group("enemy_soldiers")
	elif is_in_group("enemy_soldiers"): remove_from_group("enemy_soldiers")

# ── Modelo ──────────────────────────────────────────────────────────────────

func _build() -> void:
	var path := Villager3D.model_for(gender, 30.0, armor if role == "soldado" else "none")
	if not _packed.has(path):
		_packed[path] = load(path) if ResourceLoader.exists(path) else null
	var packed: PackedScene = _packed[path]
	if packed == null: return
	_model = packed.instantiate()
	_model.scale = Vector3.ONE * Villager3D.MODEL_SCALE
	add_child(_model)
	# Túnica granate para los soldados (los de Salmar van de glasto); los aldeanos,
	# con la ropa de cualquier pueblo.
	VillagerOutfit.apply(_model, "", gender, "rival|" + unit_name, role == "soldado", "granate" if role == "soldado" else "")
	_anim = _find_anim(_model)
	if _anim:
		for lib_name in _anim.get_animation_library_list():
			var lib := _anim.get_animation_library(lib_name)
			for an in lib.get_animation_list():
				var a := lib.get_animation(an)
				if an in [ANIM_IDLE, ANIM_WALK, ANIM_RUN, ANIM_WORK] or an in VillagerVisual.LOOPED:
					a.loop_mode = Animation.LOOP_LINEAR
				_strip_root_motion(a)
	if role == "soldado" and WeaponMeshes.attach_blocky(_model, weapon, RivalLord.COLOR) != null:
		pass   # arma de bloques en la mano y escudo granate
	elif role == "soldado":
		var w := WeaponMeshes.create_weapon(weapon)
		if w:
			var sk := _find_skeleton(_model)
			if sk and sk.find_bone("mixamorigRightHand") >= 0:
				var ba := BoneAttachment3D.new()
				ba.bone_name = "mixamorigRightHand"
				sk.add_child(ba)
				ba.add_child(w)
				w.scale = Vector3.ONE * 0.9
			else:
				w.position = Vector3(0.2, 0.9, 0.1)
				add_child(w)
	_play(ANIM_IDLE)

static func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var f := _find_anim(c)
		if f: return f
	return null

static func _find_skeleton(n: Node) -> Skeleton3D:
	var found := n.find_children("*", "Skeleton3D", true, false)
	return found[0] if not found.is_empty() else null

## Como VillagerVisual: sin el avance del hueso raíz (lo mueve el código).
static func _strip_root_motion(anim: Animation) -> void:
	for i in anim.get_track_count():
		if anim.track_get_type(i) != Animation.TYPE_POSITION_3D: continue
		if not "hips" in str(anim.track_get_path(i)).to_lower(): continue
		for k in anim.track_get_key_count(i):
			var v: Vector3 = anim.track_get_key_value(i, k)
			anim.track_set_key_value(i, k, Vector3(0, v.y, 0))

func _play(anim_name: String) -> void:
	if _anim == null or _hidden: return
	if _anim.current_animation == anim_name: return
	for lib_name in _anim.get_animation_library_list():
		var full: String = anim_name if lib_name == "" else "%s/%s" % [lib_name, anim_name]
		if _anim.has_animation(full):
			_anim.play(full, 0.2)
			return

# ── Cada cuadro ─────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if not is_alive: return
	_lod -= delta
	if _lod <= 0.0:
		_lod = 0.5
		_update_lod()
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.4
		_enemy = _find_enemy()
	if role == "soldado":
		_soldier(delta)
	else:
		_villager(delta)

func _update_lod() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or _model == null: return
	var far := cam.global_position.distance_to(global_position) > FAR_HIDE
	if far == _hidden: return
	_hidden = far
	_model.visible = not far
	if _anim:
		if far: _anim.pause()
		else: _anim.play()

func _snap() -> void:
	if _world and _world.has_method("get_height"):
		position.y = _world.get_height(global_position.x, global_position.z)

func _walk(to: Vector3, delta: float, speed: float) -> bool:
	var d := Vector3(to.x - global_position.x, 0, to.z - global_position.z)
	var dist := d.length()
	if dist < 0.4: return true
	var step := minf(speed * delta, dist)
	global_position += d / dist * step
	_snap()
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 8.0 * delta)
	_play(ANIM_RUN if speed > WALK + 0.5 else ANIM_WALK)
	return false

func _face(dir: Vector3, delta: float) -> void:
	if Vector2(dir.x, dir.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 8.0 * delta)

func _villager(delta: float) -> void:
	# Con un enemigo cerca, al fogón corriendo.
	if _enemy and lord and global_position.distance_to(_enemy.global_position) < FLEE_RADIUS:
		var seat: Vector3 = lord.seat
		_walk(seat + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)), delta, RUN)
		return
	if _wait > 0.0:
		_wait -= delta
		return
	if _goal == Vector3.INF:
		_goal = _pick_errand()
	if _walk(_goal, delta, WALK):
		_goal = Vector3.INF
		_wait = _rng.randf_range(4.0, 11.0)
		# En la puerta: trabaja (martillo, hacha o azada), come o se sienta un rato.
		var r := _rng.randf()
		if r < 0.25: _play(ANIM_WORK)
		elif r < 0.4: _play(VillagerVisual.ANIM_TALAR)
		elif r < 0.55: _play(VillagerVisual.ANIM_CAVAR)
		elif r < 0.7: _play(VillagerVisual.ANIM_SENTADO)
		elif r < 0.8: _play(VillagerVisual.ANIM_COMER)
		else: _play(ANIM_IDLE)

## Va a la puerta de algún edificio de su aldea (o da una vuelta por el fogón).
func _pick_errand() -> Vector3:
	if lord == null or lord.buildings.is_empty(): return post
	var b: Dictionary = lord.buildings[_rng.randi() % lord.buildings.size()]
	var p: Vector3 = b.pos
	var to_seat := Vector3(lord.seat.x - p.x, 0, lord.seat.z - p.z)
	var off := to_seat.normalized() * 4.0 if to_seat.length() > 1.0 else Vector3(3, 0, 0)
	return p + off + Vector3(_rng.randf_range(-1.5, 1.5), 0, _rng.randf_range(-1.5, 1.5))

func _soldier(delta: float) -> void:
	var at_post := Vector2(global_position.x - post.x, global_position.z - post.z).length()
	if _enemy and at_post < LEASH:
		var to := _enemy.global_position - global_position
		var reach := CombatData.get_weapon_range(weapon)
		if to.length() > reach:
			_walk(_enemy.global_position, delta, RUN)
		else:
			_face(to, delta)
			_play(VillagerVisual.melee_anim(weapon))   # tajo o estocada
			if _attack_cd <= 0.0: _attack(_enemy)
		return
	if not _walk(post, delta, WALK if at_post < 6.0 else RUN):
		return
	_face(Vector3(facing.x, 0, facing.y), delta)
	_play(ANIM_IDLE)

func _attack(t: Node3D) -> void:
	var spd: float = float(CombatData.WEAPONS.get(weapon, {}).get("attack_speed", 0.8))
	_attack_cd = 1.0 / maxf(spd, 0.2)
	var t_armor: String = String(t.get("armor")) if "armor" in t else "none"
	var dmg := CombatData.calculate_damage(weapon, t_armor, randf() < 0.08)
	var to_me := global_position - t.global_position
	var fm := Army.flank_mult(Vector2(Army.facing_of(t).x, Army.facing_of(t).z), Vector2(to_me.x, to_me.z))
	dmg *= fm
	if Army.current and t is Villager3D and t.is_militia:
		Army.current.on_member_hit(t, fm)
	if weapon == "bow":
		ArrowShooter.shoot(self, t, dmg, self)
	elif t.has_method("take_damage"):
		t.take_damage(dmg)

## Bandidos y lobos siempre; en guerra, también la milicia de Salmar que se acerque.
func _find_enemy() -> Node3D:
	var center := post if role == "soldado" else global_position
	var radius := GUARD_RADIUS if role == "soldado" else FLEE_RADIUS
	var best: Node3D = null
	var best_d := radius
	var groups := ["bandits", "wolves"]
	for g in groups:
		for e in get_tree().get_nodes_in_group(g):
			if not (e is Node3D) or not is_instance_valid(e): continue
			if "is_alive" in e and not e.is_alive: continue
			var d: float = (e as Node3D).global_position.distance_to(center)
			if d < best_d: best = e; best_d = d
	if lord and bool(lord.get("at_war")):
		for v in get_tree().get_nodes_in_group("villagers"):
			if not (v is Villager3D) or not v.is_alive or not v.is_militia: continue
			var d: float = (v as Node3D).global_position.distance_to(center)
			if d < best_d: best = v; best_d = d
	return best

func take_damage(amount: float, _attacker: Node = null) -> void:
	if not is_alive: return
	var def: float = float(CombatData.ARMORS.get(armor, {}).get("defense", 0))
	health -= maxf(amount - def, 1.0)
	if health <= 0.0:
		_die()

func _die() -> void:
	is_alive = false
	health = 0.0
	if is_in_group("enemy_soldiers"): remove_from_group("enemy_soldiers")
	if lord and lord.has_method("on_unit_died"): lord.on_unit_died(self)
	if _anim:
		_play("Dead_1")
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.6)
	tw.tween_callback(queue_free)
