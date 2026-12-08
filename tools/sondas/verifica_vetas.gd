extends SceneTree
## Las vetas de hierro de una isla (7-dic, Deposits): cuántas hay, a qué distancia del campamento y si se puede poner
## una mina al lado de cada una (BuildTool.check en un anillo alrededor). No corre la partida: arma la isla y mira.
## Uso: Godot --headless --path . --audio-driver Dummy -s tools/sondas/verifica_vetas.gd -- semilla=77
var m = null
var t = null
var frames := 0

func _initialize() -> void:
	change_scene_to_file("res://src/main/main.tscn")

func _process(_d: float) -> bool:
	frames += 1
	if frames > 3000: print("VETAS: TIMEOUT"); quit(); return false
	m = current_scene
	if m == null or not "build_tool" in m or m.sites == null or not ("nav" in m) or m.nav == null or m.nav.pending > 0 or m.nav.tiles <= 0: return false
	t = root.get_node("/root/Game").terrain
	var veins: Array = m.sites.deposits.list.filter(func(d): return String(d.tipo) == "hierro")
	var ok := 0
	m.build_tool.tipo = "mina_hierro"
	for d in veins:
		var at: Vector3 = d.pos
		var spot := ""
		for ring in [6.5, 8.5, 10.5, 12.5]:
			for k in 16:
				var q: Vector3 = at + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * ring
				q.y = t.ground_height(q.x, q.z)
				if String(m.build_tool.check(q, true)) == "":
					spot = "%.0f m" % ring
					break
			if spot != "": break
		if spot == "":
			var whys := {}
			for ring in [5.0, 9.0, 13.0]:
				for k in 8:
					var q: Vector3 = at + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * ring
					q.y = t.ground_height(q.x, q.z)
					var w := String(m.build_tool.check(q, true))
					whys[w] = int(whys.get(w, 0)) + 1
			print("   por qué: ", whys)
		if spot != "": ok += 1
		print("VETA en (%.0f, %.0f): %d de mineral, a %.0f m del campamento, mina: %s" % [at.x, at.z, int(d.queda), Vector2(at.x - t.spawn.x, at.z - t.spawn.z).length(), spot if spot != "" else "NO SE PUEDE"])
	print("VETAS: %d, con lugar para la mina %d" % [veins.size(), ok])
	var bands := {}
	for n in root.get_node("/root/Game").harvest.nodes:
		if n.tipo != "roca": continue
		var b := int(Vector2(n.pos.x - t.spawn.x, n.pos.z - t.spawn.z).length() / 50.0) * 50
		bands[b] = int(bands.get(b, 0)) + 1
	var keys := bands.keys()
	keys.sort()
	print("ROCAS por distancia (cada 50 m): ", keys.map(func(k): return "%d:%d" % [k, bands[k]]))
	quit()
	return false
