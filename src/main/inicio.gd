extends Node
## La escena de arranque (8-dic, pedido del usuario; docs/ALDEANOS.md 5.53): la que abre el juego. Pide la portada y, si
## hay una partida guardada que se puede leer, la deja lista de fondo (así "Continuar" sigue ahí sin volver a cargar);
## después abre el mundo (main.tscn). Las sondas abren main.tscn directo: sin portada.

func _ready() -> void:
	Game.show_title = true
	for e in SaveStore.list():
		if not bool(e.ok): continue
		var r := SaveStore.read(String(e.slot))
		if r.ok: Game.pending_load = {"data": r.data, "slot": String(e.slot), "from_backup": r.from_backup, "main_error": r.error if r.from_backup else ""}
		break
	get_tree().change_scene_to_file.call_deferred(SaveFlow.MAIN_SCENE)
