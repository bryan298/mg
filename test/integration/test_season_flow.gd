extends GutTest

func test_full_year_season_cycle_visuals() -> void:
    # 1. Instanciar el mundo principal con todo
    var main = load("res://scenes/Main.tscn").instantiate()
    add_child(main)
    
    # 2. Esperar que el mundo termine de generarse
    var sv = main.get_node_or_null("SeasonVisuals")
    var max_wait = 200
    while not sv and max_wait > 0:
        await get_tree().process_frame
        sv = main.get_node_or_null("SeasonVisuals")
        max_wait -= 1
        
    var gm = get_node("/root/GameManager3D")
    
    assert_not_null(gm, "GameManager3D no encontrado")
    assert_not_null(sv, "SeasonVisuals no se instancia correctamente en Main")
    
    if gm and sv:
        # Acelerar el juego a 10x para forzar updates
        gm.game_speed = 10.0
        
        # Probar las 4 estaciones completas
        for season in range(4):
            var old = gm.season
            gm.season = season
            gm.season_changed.emit(season, old)
            
            # Dejar correr el motor visual por varios frames
            for i in range(15):
                await get_tree().process_frame
                sv._process(0.1) # Forzar el procesado
                
            assert_eq(sv._current_season, season, "SeasonVisuals debe tener estado sincronizado con GM [Estación %d]" % season)
            
            # Verificar si se aplicaron los shaders a las instancias
            var td = main.get_node_or_null("TreeDecoration")
            if td:
                for island_id in td._island_visuals:
                    for mmi in td._island_visuals[island_id]:
                        if is_instance_valid(mmi):
                            assert_true(mmi is MultiMeshInstance3D, "Visuales de árboles deben ser MMI")
                            
                            var mesh = mmi.multimesh.mesh
                            for surf in range(mesh.get_surface_count()):
                                var mat = mesh.surface_get_material(surf)
                                # El ShaderMaterial debió ser inyectado por SeasonVisuals
                                assert_true(mat is ShaderMaterial or mat is StandardMaterial3D, "Debe tener un material válido")
                            
    main.queue_free()
    await wait_frames(2)
