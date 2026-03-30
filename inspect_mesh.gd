extends SceneTree

func _init():
    var packed = load('res://assets/characters/medieval_villager_female.glb')
    var node = packed.instantiate()
    var meshes = []
    _get_meshes(node, meshes)
    for m in meshes:
        print('Mesh: ', m.name)
        if m.mesh:
            print('  Surface count: ', m.mesh.get_surface_count())
            for i in m.mesh.get_surface_count():
                var mat = m.mesh.surface_get_material(i)
                if mat:
                    print('  Mat ', i, ': ', mat.resource_path)
                else:
                    print('  Mat ', i, ': null')
    quit()

func _get_meshes(node: Node, arr: Array):
    if node is MeshInstance3D:
        arr.append(node)
    for c in node.get_children():
        _get_meshes(c, arr)
