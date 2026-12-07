class_name GraphicsSettings
extends Node
## Los ajustes gráficos (3-dic, después de que la PC con Windows del usuario se apagó jugando):
## la calidad (baja, media, alta) y el tope de cuadros por segundo. Se guardan en
## user://salmar/ajustes.cfg y se aplican al arrancar y al cambiarlos.
## Sin tope, la placa dibuja todos los cuadros que puede (con un monitor de 144 Hz o con la
## sincronización apagada en el driver, al 100 % todo el tiempo): por eso arranca en 60.
## La calidad alta es la de siempre (sombras de 8192, SSAO completo, MSAA ×4); la media y la baja
## achican las sombras y sacan lo caro (SSAO, MSAA, desenfoque, brillo).

const PATH := "user://salmar/ajustes.cfg"
const QUALITIES := ["baja", "media", "alta"]
const FPS_CAPS := [30, 60, 120, 0]   ## 0: sin tope
## Cada calidad (puro): tamaño del mapa de sombras, filtro (RenderingServer.SHADOW_QUALITY_*),
## SSAO (y a media resolución), MSAA, desenfoque de la cámara y brillo.
const PRESETS := {
	"baja": {"sombras": 2048, "filtro": 1, "ssao": false, "ssao_medio": true, "msaa": 0, "dof": false, "brillo": false},
	"media": {"sombras": 4096, "filtro": 2, "ssao": true, "ssao_medio": true, "msaa": 1, "dof": true, "brillo": true},
	"alta": {"sombras": 8192, "filtro": 3, "ssao": true, "ssao_medio": false, "msaa": 2, "dof": true, "brillo": true},
}

var quality := "alta"
var fps_cap: int = 60
var atmosphere: Atmosphere = null
var camera_rig: RtsCamera = null

signal changed

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK: return
	var q := String(cfg.get_value("graficos", "calidad", quality))
	if q in QUALITIES: quality = q
	var f := int(cfg.get_value("graficos", "tope_fps", fps_cap))
	if f in FPS_CAPS: fps_cap = f

func save_settings() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	var cfg := ConfigFile.new()
	cfg.set_value("graficos", "calidad", quality)
	cfg.set_value("graficos", "tope_fps", fps_cap)
	cfg.save(PATH)

func set_quality(q: String) -> void:
	if not q in QUALITIES: return
	quality = q
	apply()
	save_settings()

func set_fps_cap(f: int) -> void:
	if not f in FPS_CAPS: return
	fps_cap = f
	apply()
	save_settings()

## Aplica todo: el tope y la calidad. Corriendo una sonda (tools/sondas), calidad baja y tope de
## PROBE_FPS (pedido del usuario el 4-dic: varias sesiones corren sondas a la vez y la máquina se
## saturaba y se calentaba); con SALMAR_GRAFICOS=alta, la calidad que se pida y sin tope: lo usan
## la regresión de fotos (su base es de calidad alta) y la sonda de rendimiento (mide los cuadros).
func apply() -> void:
	var q := quality
	var cap := fps_cap
	if under_probe():
		var full := probe_full()
		q = quality if full else "baja"
		cap = 0 if full or SimStep.FIXED else PROBE_FPS   # con paso fijo no se espera al reloj: sin tope
	Engine.max_fps = cap
	# Con paso fijo tampoco se espera a la pantalla: la sincronización vertical topaba las sondas a 60 cuadros
	# por segundo (2× a 30 fps de paso). Solo con `paso=fijo`: el juego normal la sigue teniendo.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if SimStep.FIXED else DisplayServer.VSYNC_ENABLED)
	var p: Dictionary = PRESETS[q]
	RenderingServer.directional_shadow_atlas_set_size(int(p.sombras), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(p.filtro))
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, bool(p.ssao_medio), 0.5, 2, 50.0, 300.0)
	var vp := get_viewport()
	if vp: vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(p.msaa)]
	if atmosphere and atmosphere.env:
		atmosphere.env.ssao_enabled = bool(p.ssao)
		atmosphere.env.glow_enabled = bool(p.brillo)
	if camera_rig: camera_rig.dof_enabled = bool(p.dof)
	changed.emit()

const PROBE_FPS: int = 30   ## el tope de las sondas (salvo SALMAR_GRAFICOS=alta)

## ¿Una sonda que pidió los gráficos de verdad? (SALMAR_GRAFICOS=alta)
static func probe_full() -> bool:
	return OS.get_environment("SALMAR_GRAFICOS").to_lower() in ["alta", "alto"]

## ¿Lo está corriendo una sonda? (`-s tools/sondas/…`)
static func under_probe() -> bool:
	for a in OS.get_cmdline_args():
		if "tools/sondas/" in a: return true
	return false

## Cómo se dice un tope (para el panel).
static func cap_text(f: int) -> String:
	return "Sin límite" if f == 0 else "%d" % f
